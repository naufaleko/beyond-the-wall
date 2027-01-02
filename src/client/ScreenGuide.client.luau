--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local OnboardingConfig = require(SurvivalShared:WaitForChild("OnboardingConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local TutorialConfig = require(SurvivalShared:WaitForChild("TutorialConfig"))

local UiFolder = script.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local OnboardingUi = UiFolder:WaitForChild("onboarding")
local HighlightOverlay = require(OnboardingUi:WaitForChild("HighlightOverlay"))
local InputLabels = require(OnboardingUi:WaitForChild("InputLabels"))

type OnboardingSync = OnboardingConfig.OnboardingSync
type ScreenGuide = OnboardingConfig.ScreenGuide
type HighlightOverlayHandle = HighlightOverlay.HighlightOverlay

type OpenScreenInfo = {
	Key: string,
	Family: "Bench" | "Terminal" | "Map" | "Store" | "Bounty",
	Host: LayerCollector,
}

type FallbackAction = {
	Mode: "TabPrompt" | "WrongMachine",
	Targets: { string },
	Title: string,
	Purpose: string,
	Action: string,
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local isMobile = UiPlatform.IsMobileLayout()

local ATTR = SurvivalTypes.Attributes
local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local ACCENT = C.SignalOrange
local SURFACE = C.Obsidian
local UPDATE_INTERVAL_SEC = 0.10
local TARGET_SEARCH_INTERVAL_SEC = 0.50

local BENCH_TAB_LABELS: { [string]: string } = table.freeze({
	smelt = "Smelt",
	mold = "Mold",
	special = "Special",
	weapons = "Weapons",
	ammo = "Ammo",
	gadgets = "Tools",
	upgrades = "Upgrade 3D",
})

local TERMINAL_TAB_LABELS: { [string]: string } = table.freeze({
	Body = "Armor",
	Arsenal = "Bag",
	Stats = "Stats",
	Mastery = "Mastery",
	Squad = "Squad",
	Settings = "Settings",
})

local BAG_TAB_LABELS: { [string]: string } = table.freeze({
	Items = "Bag",
	Weapons = "Weapons",
	Loot = "Locker",
})

local actionRemote: RemoteEvent? = nil
local syncState: OnboardingSync? = nil
local hasPostLoadSync = false
local seenSet: { [string]: boolean } = {}

local currentScreenKey: string? = nil
local currentHost: LayerCollector? = nil
local guideOpen = false
local guideStepIndex = 1
local guideMode: "Full" | "TabPrompt" | "WrongMachine" = "Full"
local guideNeedsScroll = false
local dismissedForOpenSession: { [string]: boolean } = {}
local dismissedTabPromptKey = ""
local lastFinishedGuideKey: string? = nil

local cachedTarget: GuiObject? = nil
local cachedTargetStepKey = ""
local nextTargetSearchAt = 0.0
local lastScrolledTarget: GuiObject? = nil
local lastScrolledStepKey = ""

local overlay: HighlightOverlayHandle? = nil
local guideBtnHost: LayerCollector? = nil
local guideBtn: TextButton? = nil
local mapHintBanner: Frame? = nil
local mapHintLbl: TextLabel? = nil

local function clearTargetCache()
	cachedTarget = nil
	cachedTargetStepKey = ""
	nextTargetSearchAt = 0.0
	lastScrolledTarget = nil
	lastScrolledStepKey = ""
end

local function resolveCachedTarget(host: LayerCollector, stepKey: string, targetNames: { string }, nowClock: number): GuiObject?
	if #targetNames == 0 then
		clearTargetCache()
		return nil
	end
	if cachedTargetStepKey ~= stepKey then
		cachedTargetStepKey = stepKey
		cachedTarget = HighlightOverlay.FindFirstVisibleTarget(host, targetNames)
		nextTargetSearchAt = nowClock + TARGET_SEARCH_INTERVAL_SEC
		return cachedTarget
	end
	if cachedTarget and HighlightOverlay.IsObjectVisible(cachedTarget, host) then
		return cachedTarget
	end
	cachedTarget = nil
	if nowClock >= nextTargetSearchAt then
		nextTargetSearchAt = nowClock + TARGET_SEARCH_INTERVAL_SEC
		cachedTarget = HighlightOverlay.FindFirstVisibleTarget(host, targetNames)
	end
	return cachedTarget
end

local function getWaitingTutorialStep(): (string?, string?)
	local st = syncState
	if not st or not st.Active then
		return nil, nil
	end
	local lesson = OnboardingConfig.Lessons[st.LessonIndex]
	local step = if lesson then lesson.Steps[st.StepIndex] else nil
	if not step then
		return nil, nil
	end
	return step.Signal, step.Id
end

local function getWaitingTutorialGuide(): (string?, string?)
	local sig, stepId = getWaitingTutorialStep()
	if not sig or string.sub(sig, 1, 6) ~= "Guide:" then
		return nil, nil
	end
	return string.sub(sig, 7), stepId
end

local function findEnabledGui(name: string): LayerCollector?
	local inst = playerGui:FindFirstChild(name)
	if inst and (inst:IsA("ScreenGui") or inst:IsA("SurfaceGui")) and inst.Enabled then
		return inst
	end
	return nil
end

-- Workbench has priority over Terminal because WorkbenchClient also sets ShdTerminalOpen.
local function detectOpenScreen(): OpenScreenInfo?
	if localPlayer:GetAttribute("ShdWorkbenchOpen") == true then
		local host = findEnabledGui("ShdArtisanWorkbenchGui")
		if host then
			local rawCat = localPlayer:GetAttribute("SelectedWorkbenchCategory")
			local cat = if typeof(rawCat) == "string" and rawCat ~= "" then rawCat else "special"
			local key = "Bench." .. cat
			if OnboardingConfig.ScreenGuides[key] then
				return { Key = key, Family = "Bench", Host = host }
			end
		end
	end

	if localPlayer:GetAttribute("ShdMapOpen") == true then
		local host = findEnabledGui("ShdTacticalBigMapHUD")
		if host then
			return { Key = "Map", Family = "Map", Host = host }
		end
	end

	if localPlayer:GetAttribute("ShdStoreOpen") == true then
		-- Only attach to the Store surface, not the NPC shoulder dialogue bubble.
		local host = findEnabledGui("ShdQuartermasterStore3D_Surface")
		if host then
			return { Key = "Store", Family = "Store", Host = host }
		end
	end

	local bountyHost = findEnabledGui("OutlawBoardGui")
	if bountyHost then
		return { Key = "Bounty", Family = "Bounty", Host = bountyHost }
	end

	if localPlayer:GetAttribute("ShdTerminalOpen") == true then
		local host = findEnabledGui("ShdTerminalPanel_Surface") or findEnabledGui("ShdCharacterTerminalHUD")
		if host then
			local rawTab = localPlayer:GetAttribute("SelectedTerminalTab")
			local tab = if typeof(rawTab) == "string" and rawTab ~= "" then rawTab else "Body"
			if tab == "Arsenal" then
				local rawBag = localPlayer:GetAttribute("SelectedInventoryBagTab")
				local bagTab = if typeof(rawBag) == "string" and rawBag ~= "" then rawBag else "Items"
				local key = "Bag." .. bagTab
				if OnboardingConfig.ScreenGuides[key] then
					return { Key = key, Family = "Terminal", Host = host }
				end
			else
				local key = "Terminal." .. tab
				if OnboardingConfig.ScreenGuides[key] then
					return { Key = key, Family = "Terminal", Host = host }
				end
			end
		end
	end

	return nil
end

local function resolveBenchMachineName(benchKey: string): string
	if benchKey == "Bench.smelt" then
		return "Smelter"
	elseif benchKey == "Bench.mold" then
		return "Molding Press"
	end
	return "Workbench"
end

-- Returns either a wrong-machine explanation or a tab-switch highlight when the tutorial wants another screen in this menu.
local function getMenuFallback(info: OpenScreenInfo): FallbackAction?
	local wantedKey = getWaitingTutorialGuide()
	if not wantedKey or wantedKey == info.Key then
		return nil
	end

	if info.Family == "Bench" and string.sub(wantedKey, 1, 6) == "Bench." then
		local curMachine = resolveBenchMachineName(info.Key)
		local wantedMachine = resolveBenchMachineName(wantedKey)
		if curMachine ~= wantedMachine then
			if lastFinishedGuideKey == info.Key then
				return {
					Mode = "WrongMachine",
					Targets = {},
					Title = "Next: " .. wantedMachine,
					Purpose = "You are done with the " .. curMachine .. ".",
					Action = "Close this screen and follow the orange path to the " .. wantedMachine .. ".",
				}
			end
			return {
				Mode = "WrongMachine",
				Targets = {},
				Title = "Wrong machine",
				Purpose = "This is the " .. curMachine .. ". Your current training step uses the " .. wantedMachine .. ".",
				Action = "Close this screen and follow the orange path to the " .. wantedMachine .. ".",
			}
		end
		local cat = string.sub(wantedKey, 7)
		local tabLabel = BENCH_TAB_LABELS[cat] or cat
		return {
			Mode = "TabPrompt",
			Targets = { "WorkbenchTabBtn_" .. cat },
			Title = "Switch to " .. tabLabel,
			Purpose = "Your current training step is on the " .. tabLabel .. " tab.",
			Action = "Select the highlighted " .. tabLabel .. " button.",
		}
	elseif info.Family == "Terminal" then
		if string.sub(wantedKey, 1, 9) == "Terminal." then
			local tab = string.sub(wantedKey, 10)
			local tabLabel = TERMINAL_TAB_LABELS[tab] or tab
			return {
				Mode = "TabPrompt",
				Targets = { "TabBtn_" .. tab, "MobTab_" .. tab },
				Title = "Switch to " .. tabLabel,
				Purpose = "Your current training step is on the " .. tabLabel .. " tab.",
				Action = "Select the highlighted " .. tabLabel .. " button.",
			}
		elseif string.sub(wantedKey, 1, 4) == "Bag." then
			local bagTab = string.sub(wantedKey, 5)
			if string.sub(info.Key, 1, 4) == "Bag." then
				local tabLabel = BAG_TAB_LABELS[bagTab] or bagTab
				return {
					Mode = "TabPrompt",
					Targets = { "BagTab_" .. bagTab },
					Title = "Switch to " .. tabLabel,
					Purpose = "Your current training step is on the " .. tabLabel .. " tab.",
					Action = "Select the highlighted " .. tabLabel .. " button.",
				}
			else
				return {
					Mode = "TabPrompt",
					Targets = { "TabBtn_Arsenal", "MobTab_Arsenal" },
					Title = "Switch to Bag",
					Purpose = "Your current training step is inside your Bag.",
					Action = "Select the highlighted Bag button.",
				}
			end
		end
	end

	return nil
end

local function destroyOverlay()
	clearTargetCache()
	if overlay then
		overlay:Destroy()
		overlay = nil
	end
end

local function destroyGuideButton()
	if guideBtn and guideBtn.Parent then
		guideBtn:Destroy()
	end
	guideBtn = nil
	guideBtnHost = nil
end

local function destroyMapHint()
	if mapHintBanner and mapHintBanner.Parent then
		mapHintBanner:Destroy()
	end
	mapHintBanner = nil
	mapHintLbl = nil
end

local function updateMapWaypointHint(info: OpenScreenInfo)
	local waitingSig = getWaitingTutorialStep()
	local shouldShow = (info.Key == "Map") and (waitingSig == "Waypoint") and (not guideOpen)
	if not shouldShow then
		destroyMapHint()
		return
	end
	if not mapHintBanner or mapHintBanner.Parent ~= info.Host then
		destroyMapHint()
		local banner = Instance.new("Frame")
		banner.Name = "__MapWaypointHint"
		banner.AnchorPoint = Vector2.new(0.5, 0)
		banner.Position = UDim2.new(0.5, 0, 0, if isMobile then ShdUiTheme.GetSafeTopInsetY(4) else 56)
		banner.Size = UDim2.fromOffset(0, 40)
		banner.AutomaticSize = Enum.AutomaticSize.X
		banner.BackgroundColor3 = SURFACE
		banner.BackgroundTransparency = 0.06
		banner.BorderSizePixel = 0
		banner.Active = false
		banner.ZIndex = 170
		banner.Parent = info.Host
		ShdUiTheme.AddCorner(banner, 6)
		ShdUiTheme.AddStroke(banner, ACCENT, 1.5, 0.12)

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 14)
		pad.PaddingRight = UDim.new(0, 14)
		pad.Parent = banner

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(0, 40)
		lbl.AutomaticSize = Enum.AutomaticSize.X
		lbl.BackgroundTransparency = 1
		lbl.FontFace = F.Bold
		lbl.TextSize = 14
		lbl.TextColor3 = C.TextPrimary
		lbl.ZIndex = 171
		lbl.Parent = banner

		mapHintBanner = banner
		mapHintLbl = lbl
	end
	if mapHintLbl then
		mapHintLbl.Text = if InputLabels.IsTouch()
			then "Select a place on the map, then tap SET WAYPOINT."
			else "Select a place on the map, then press F to set a waypoint."
	end
end

local function markScreenSeen(screenKey: string)
	local seenId = "Guide:" .. screenKey
	if not seenSet[seenId] then
		seenSet[seenId] = true
		if actionRemote then
			actionRemote:FireServer("MarkSeen", seenId)
		end
	end
end

local function finishCurrentGuide()
	local key = currentScreenKey
	guideOpen = false
	destroyOverlay()
	if not key then
		return
	end
	dismissedForOpenSession[key] = true
	lastFinishedGuideKey = key
	markScreenSeen(key)

	local wantedKey, stepId = getWaitingTutorialGuide()
	if wantedKey == key and stepId and actionRemote then
		actionRemote:FireServer("Signal", "Guide:" .. key, stepId)
	end
end

local function closeGuideEarly()
	local key = currentScreenKey
	local wasFallback = (guideMode == "TabPrompt" or guideMode == "WrongMachine")
	guideOpen = false
	destroyOverlay()
	if not key then
		return
	end
	if wasFallback then
		local wantedKey = getWaitingTutorialGuide()
		dismissedTabPromptKey = (wantedKey or "") .. ":" .. key
	else
		dismissedForOpenSession[key] = true
		markScreenSeen(key)
	end
end

local function ensureOverlay(host: LayerCollector): HighlightOverlayHandle
	if overlay and overlay.Host == host and overlay:IsAlive() then
		return overlay
	end
	destroyOverlay()
	overlay = HighlightOverlay.new(host, {
		OnBack = function()
			if guideStepIndex > 1 then
				guideStepIndex -= 1
				guideNeedsScroll = true
			end
		end,
		OnNext = function()
			local key = currentScreenKey
			local guide = if key then OnboardingConfig.ScreenGuides[key] else nil
			if not guide then
				finishCurrentGuide()
				return
			end
			if guideStepIndex < #guide.Steps then
				guideStepIndex += 1
				guideNeedsScroll = true
			else
				finishCurrentGuide()
			end
		end,
		OnClose = function()
			closeGuideEarly()
		end,
	})
	return overlay :: HighlightOverlayHandle
end

-- Converts Roblox's raw TopbarInset into host-local coordinates when MobileStageTopBar has not published its slot yet.
local function computeMobileTerminalGuideBounds(host: LayerCollector): (number, number, number)
	local topBar = host:FindFirstChild("MobileStageTopBar", true)
	if topBar then
		local gx = topBar:GetAttribute("GuideSlotX")
		local gy = topBar:GetAttribute("GuideSlotY")
		local gw = topBar:GetAttribute("GuideSlotW")
		if typeof(gx) == "number" and typeof(gy) == "number" and typeof(gw) == "number" then
			return gx, gy, gw
		end
	end
	local hostPos = Vector2.zero
	if host:IsA("GuiBase2d") then
		hostPos = host.AbsolutePosition
	end
	local minX = 8
	local maxY = 58
	local ok, inset = pcall(function()
		return GuiService.TopbarInset
	end)
	if ok and typeof(inset) == "Rect" then
		minX = math.max(8, math.ceil(inset.Min.X - hostPos.X) + 8)
		maxY = math.max(58, math.ceil(inset.Max.Y - hostPos.Y))
	end
	return minX, maxY + 6, 72
end

-- Places Guide in each screen's reserved header or toolbar space, always outside Roblox's TopbarInset on mobile.
local function placeGuideButton(btn: TextButton, info: OpenScreenInfo)
	if info.Family == "Bench" then
		btn.Size = UDim2.fromOffset(84, 44)
		btn.AnchorPoint = Vector2.new(1, 0)
		local yOff = 14
		local headerBar = info.Host:FindFirstChild("HeaderBar", true)
		if headerBar and headerBar:IsA("GuiObject") and info.Host:IsA("GuiBase2d") then
			yOff = math.max(10, math.round(headerBar.AbsolutePosition.Y - info.Host.AbsolutePosition.Y) + 3)
		end
		btn.Position = UDim2.new(1, -124, 0, yOff)
	elseif info.Family == "Map" then
		btn.Size = UDim2.fromOffset(84, 44)
		btn.AnchorPoint = Vector2.new(1, 1)
		btn.Position = UDim2.new(1, if isMobile then -298 else -304, 1, -4)
	elseif info.Family == "Store" then
		btn.Size = UDim2.fromOffset(84, 44)
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = if isMobile then UDim2.new(1, -228, 0, 30) else UDim2.new(1, -288, 0, 48)
	elseif info.Family == "Bounty" then
		btn.Size = UDim2.fromOffset(84, 44)
		btn.AnchorPoint = Vector2.new(1, 0)
		btn.Position = UDim2.new(1, -20, 0, 20)
	elseif info.Host.Name == "ShdTerminalPanel_Surface" then
		btn.Size = UDim2.fromOffset(84, 44)
		btn.AnchorPoint = Vector2.new(1, 0)
		btn.Position = UDim2.new(1, -8, 0, 8)
	else
		local gx, gy, gw = computeMobileTerminalGuideBounds(info.Host)
		btn.AnchorPoint = Vector2.new(0, 0)
		btn.Size = UDim2.fromOffset(gw, 44)
		btn.Position = UDim2.fromOffset(gx, gy)
	end
end

local function ensureGuideButton(info: OpenScreenInfo)
	if guideBtn and guideBtnHost == info.Host and guideBtn.Parent == info.Host then
		placeGuideButton(guideBtn, info)
		guideBtn.Visible = not guideOpen
		return
	end
	destroyGuideButton()

	local btn = Instance.new("TextButton")
	btn.Name = "__ScreenGuideOpenBtn"
	btn.Size = UDim2.fromOffset(84, 44)
	btn.BackgroundColor3 = SURFACE
	btn.BackgroundTransparency = 0.06
	btn.BorderSizePixel = 0
	btn.FontFace = F.Heavy
	btn.TextSize = 15
	btn.TextColor3 = C.TextPrimary
	btn.Text = "Guide"
	btn.AutoButtonColor = true
	btn.ZIndex = 175
	btn.Visible = not guideOpen
	placeGuideButton(btn, info)
	btn.Parent = info.Host
	ShdUiTheme.AddStroke(btn, C.HairlineBright, 1, 0.5)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 24)
	pad.Parent = btn
	local icon = ShdIcons.Create(btn, "Info", 18, C.TextSecondary, 176)
	-- The padding shifts children too, so the icon goes back to the left of the word
	icon.Position = UDim2.new(0, -6, 0.5, 0)

	local lastBtnClickAt = 0.0
	local function openManualGuide()
		local now = os.clock()
		if (now - lastBtnClickAt) < 0.16 then
			return
		end
		lastBtnClickAt = now
		if currentScreenKey and OnboardingConfig.ScreenGuides[currentScreenKey] then
			guideMode = "Full"
			guideStepIndex = 1
			guideOpen = true
			guideNeedsScroll = true
			btn.Visible = false
		end
	end
	btn.Activated:Connect(openManualGuide)
	btn.MouseButton1Click:Connect(openManualGuide)

	guideBtn = btn
	guideBtnHost = info.Host
end

local function renderActiveOverlay(info: OpenScreenInfo, nowClock: number)
	if not guideOpen then
		destroyOverlay()
		return
	end

	local ov = ensureOverlay(info.Host)
	if guideMode == "TabPrompt" or guideMode == "WrongMachine" then
		local fb = getMenuFallback(info)
		if not fb then
			guideOpen = false
			destroyOverlay()
			return
		end
		ov:SetContent({
			StepCounter = "Training step",
			Title = fb.Title,
			Purpose = fb.Purpose,
			Action = fb.Action,
			ShowBack = false,
			NextLabel = "",
			ShowClose = true,
		})
		local targetKey = fb.Mode .. ":" .. info.Key .. ":" .. fb.Title
		local target = resolveCachedTarget(info.Host, targetKey, fb.Targets, nowClock)
		local shouldScroll = guideNeedsScroll or target ~= lastScrolledTarget or targetKey ~= lastScrolledStepKey
		if target then
			lastScrolledTarget = target
			lastScrolledStepKey = targetKey
		end
		ov:UpdateTarget(target, shouldScroll, nowClock)
		guideNeedsScroll = false
		return
	end

	local guide: ScreenGuide? = OnboardingConfig.ScreenGuides[info.Key]
	if not guide or #guide.Steps == 0 then
		guideOpen = false
		destroyOverlay()
		return
	end

	guideStepIndex = math.clamp(guideStepIndex, 1, #guide.Steps)
	local step = guide.Steps[guideStepIndex]
	local isLast = guideStepIndex >= #guide.Steps

	ov:SetContent({
		StepCounter = string.format("%d of %d", guideStepIndex, #guide.Steps),
		Title = step.Title,
		Purpose = step.Purpose,
		Action = step.Action,
		ShowBack = guideStepIndex > 1,
		NextLabel = if isLast then "Got it" else "Next",
		ShowClose = true,
	})

	local targetKey = string.format("Step:%s:%d", info.Key, guideStepIndex)
	local target = resolveCachedTarget(info.Host, targetKey, step.Targets, nowClock)
	local shouldScroll = guideNeedsScroll or target ~= lastScrolledTarget or targetKey ~= lastScrolledStepKey
	if target then
		lastScrolledTarget = target
		lastScrolledStepKey = targetKey
	end
	ov:UpdateTarget(target, shouldScroll, nowClock)
	guideNeedsScroll = false
end

local function stepScreenGuide(nowClock: number)
	local info = detectOpenScreen()
	if not info then
		if currentScreenKey ~= nil then
			currentScreenKey = nil
			currentHost = nil
			guideOpen = false
			lastFinishedGuideKey = nil
			table.clear(dismissedForOpenSession)
			dismissedTabPromptKey = ""
			destroyOverlay()
			destroyGuideButton()
			destroyMapHint()
		end
		return
	end

	local screenChanged = (info.Key ~= currentScreenKey) or (info.Host ~= currentHost)
	if screenChanged and info.Key ~= lastFinishedGuideKey then
		lastFinishedGuideKey = nil
	end
	local wantedKey = getWaitingTutorialGuide()
	local fb = getMenuFallback(info)
	local fbDismissKey = (wantedKey or "") .. ":" .. info.Key

	if screenChanged then
		currentScreenKey = info.Key
		currentHost = info.Host
		destroyOverlay()
		destroyMapHint()
		guideOpen = false
		guideStepIndex = 1
		guideNeedsScroll = true

		local isTutorialTarget = (wantedKey == info.Key)
		local isUnseen = hasPostLoadSync and (not seenSet["Guide:" .. info.Key])

		if fb ~= nil and fb.Mode == "WrongMachine" and dismissedTabPromptKey ~= fbDismissKey then
			guideMode = "WrongMachine"
			guideOpen = true
		elseif (isUnseen or isTutorialTarget) and not dismissedForOpenSession[info.Key] then
			guideMode = "Full"
			guideOpen = true
		elseif fb ~= nil and dismissedTabPromptKey ~= fbDismissKey then
			guideMode = fb.Mode
			guideOpen = true
		end
	elseif not guideOpen then
		-- Also open automatically if the tutorial advances onto this screen or another tab/machine.
		local isUnseen = hasPostLoadSync and (not seenSet["Guide:" .. info.Key])
		if fb ~= nil and fb.Mode == "WrongMachine" and dismissedTabPromptKey ~= fbDismissKey then
			guideMode = "WrongMachine"
			guideOpen = true
			guideNeedsScroll = true
		elseif (wantedKey == info.Key or isUnseen) and not dismissedForOpenSession[info.Key] then
			guideMode = "Full"
			guideStepIndex = 1
			guideOpen = true
			guideNeedsScroll = true
		elseif fb ~= nil and dismissedTabPromptKey ~= fbDismissKey then
			guideMode = fb.Mode
			guideOpen = true
			guideNeedsScroll = true
		end
	end

	ensureGuideButton(info)
	renderActiveOverlay(info, nowClock)
	updateMapWaypointHint(info)
end

localPlayer.CharacterRemoving:Connect(function()
	currentScreenKey = nil
	currentHost = nil
	guideOpen = false
	lastFinishedGuideKey = nil
	table.clear(dismissedForOpenSession)
	dismissedTabPromptKey = ""
	destroyOverlay()
	destroyGuideButton()
	destroyMapHint()
end)

local lastTick = 0.0
RunService.Heartbeat:Connect(function()
	local nowClock = os.clock()
	if (nowClock - lastTick) < UPDATE_INTERVAL_SEC then
		return
	end
	lastTick = nowClock
	stepScreenGuide(nowClock)
end)

InputLabels.OnPreferredInputChanged(function()
	if mapHintLbl and mapHintBanner and mapHintBanner.Parent then
		mapHintLbl.Text = if InputLabels.IsTouch()
			then "Select a place on the map, then tap SET WAYPOINT."
			else "Select a place on the map, then press F to set a waypoint."
	end
end)

localPlayer:GetAttributeChangedSignal(ATTR.ProfileLoaded):Connect(function()
	if localPlayer:GetAttribute(ATTR.ProfileLoaded) == true and not hasPostLoadSync and actionRemote then
		actionRemote:FireServer("RequestSync")
	end
end)

-- Connect to TutorialSync so ScreenGuide stays aligned with seen state and active tutorial steps.
task.spawn(function()
	local survRemotes = SurvivalRemotes.WaitForClientRemotes(15.0)
	if not survRemotes then
		return
	end
	local syn, act = TutorialConfig.WaitForRemotes(survRemotes.Folder, 12.0)
	if not syn or not act then
		return
	end
	actionRemote = act

	syn.OnClientEvent:Connect(function(rawPayload: unknown)
		if typeof(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: OnboardingSync
		syncState = payload
		local wanted = getWaitingTutorialGuide()
		localPlayer:SetAttribute("TutorialWantedGuide", wanted or "")
		if localPlayer:GetAttribute(ATTR.ProfileLoaded) == true then
			hasPostLoadSync = true
		end
		table.clear(seenSet)
		for _, id in payload.Seen do
			seenSet[id] = true
		end
	end)

	act:FireServer("RequestSync")
end)
