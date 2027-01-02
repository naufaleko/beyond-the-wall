--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MasteryConfig = require(SurvivalShared:WaitForChild("MasteryConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type PlayerVitalHudOptions = {
	IsTerminalOpen: (() -> boolean)?,
}

export type PlayerVitalHudClient = {
	Destroy: (self: PlayerVitalHudClient) -> (),
}

type OtherHeadTracker = {
	Player: Player,
	Gui: BillboardGui?,
	LvlLbl: TextLabel?,
	XpLbl: TextLabel?,
	XpBar: any,
	Stroke: UIStroke?,
	LastLevel: number?,
	LastXp: number?,
	RefreshQueued: boolean,
	Connections: { RBXScriptConnection },
	CharConnections: { RBXScriptConnection },
}

local ATTR = SurvivalTypes.Attributes
local localPlayer = Players.LocalPlayer

local ORANGE = ShdUiTheme.Colors.SignalOrange
local ORANGE_BRIGHT = ShdUiTheme.Colors.OrangeHover
local AMBER = Color3.fromRGB(242, 169, 34)
local GOLD = Color3.fromRGB(247, 201, 72)
local BG_DARK = Color3.fromRGB(13, 14, 16)
local TRACK_BG = Color3.fromRGB(41, 42, 44)
local DOWNED_BG = Color3.fromRGB(74, 30, 12)

local PlayerVitalHudClient = {}

local function formatCommaInt(value: number): string
	local n = math.floor(value + 0.5)
	local s = tostring(n)
	local formatted = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
	while formatted ~= s do
		s = formatted
		formatted = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
	end
	return formatted
end

function PlayerVitalHudClient.new(remotes: SurvivalRemoteBundle, options: PlayerVitalHudOptions?): PlayerVitalHudClient
	local opts: PlayerVitalHudOptions = options or {}
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local isMobile = UiPlatform.IsMobileLayout()
	local safeTopY = ShdUiTheme.GetSafeTopInsetY()
	local connections: { RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}
	local otherTrackers: { [Player]: OtherHeadTracker } = {}
	local destroyed = false

	-- Replace Roblox's default health bar with the custom orange SHD operator card
	local function disableDefaultHealthBar()
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end)
	end
	disableDefaultHealthBar()

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ShdPlayerVitalHudGui"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 24
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	-- Option 1: SHD Squad Mirror Card (orange primary, full-width bottom XP bar + Gold readout)
	local cardW = if isMobile then 268 else 304
	local cardH = if isMobile then 108 else 120
	local avatarSize = if isMobile then 46 else 54

	local card = Instance.new("Frame")
	card.Name = "PlayerVitalCard"
	card.AnchorPoint = Vector2.new(0, 0)
	-- Shown only while [Tab] Character Terminal is open, positioned cleanly beneath the tab bar
	card.Position = UDim2.fromOffset(if isMobile then 10 else 22, if isMobile then 66 else math.max(14, safeTopY))
	card.Size = UDim2.fromOffset(cardW, cardH)
	card.BackgroundColor3 = BG_DARK
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Parent = screenGui
	local cardStroke = ShdUiTheme.AddStroke(card, ShdUiTheme.Colors.HairlineBright, 1, 0.75)
	ShdUiTheme.AddLeftAccent(card, ORANGE, 4)

	local topRow = Instance.new("Frame")
	topRow.Position = UDim2.fromOffset(12, 9)
	topRow.Size = UDim2.new(1, -22, 0, avatarSize)
	topRow.BackgroundTransparency = 1
	topRow.Parent = card

	local avatarWrap = Instance.new("Frame")
	avatarWrap.Size = UDim2.fromOffset(avatarSize, avatarSize)
	avatarWrap.BackgroundColor3 = Color3.fromRGB(30, 31, 33)
	avatarWrap.BorderSizePixel = 0
	avatarWrap.Parent = topRow
	ShdUiTheme.AddStroke(avatarWrap, ShdUiTheme.Colors.HairlineBright, 1, 0.55)

	local avatarImg = Instance.new("ImageLabel")
	avatarImg.Size = UDim2.fromScale(1, 1)
	avatarImg.BackgroundTransparency = 1
	avatarImg.ScaleType = Enum.ScaleType.Crop
	avatarImg.Image = ""
	avatarImg.Parent = avatarWrap

	task.spawn(function()
		local ok, url = pcall(function()
			return Players:GetUserThumbnailAsync(
				localPlayer.UserId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100
			)
		end)
		if ok and not destroyed and avatarImg.Parent and typeof(url) == "string" then
			avatarImg.Image = url
		end
	end)

	local lvlBadge = Instance.new("TextLabel")
	lvlBadge.Name = "LevelBadge"
	lvlBadge.AnchorPoint = Vector2.new(1, 1)
	lvlBadge.Position = UDim2.new(1, 5, 1, 5)
	lvlBadge.Size = UDim2.fromOffset(if isMobile then 40 else 44, 18)
	lvlBadge.BackgroundColor3 = ORANGE
	lvlBadge.BorderSizePixel = 0
	lvlBadge.FontFace = ShdUiTheme.Fonts.Mono
	lvlBadge.TextSize = 13
	lvlBadge.TextColor3 = BG_DARK
	lvlBadge.Text = "LV 1"
	lvlBadge.ZIndex = 3
	lvlBadge.Parent = avatarWrap
	ShdUiTheme.AddStroke(lvlBadge, BG_DARK, 1.0, 0.0)

	local identity = Instance.new("Frame")
	identity.Position = UDim2.fromOffset(avatarSize + 12, 0)
	identity.Size = UDim2.new(1, -(avatarSize + 12), 1, 0)
	identity.BackgroundTransparency = 1
	identity.Parent = topRow

	local callsignLbl = Instance.new("TextLabel")
	callsignLbl.Size = UDim2.new(1, -68, 0, 20)
	callsignLbl.BackgroundTransparency = 1
	callsignLbl.FontFace = ShdUiTheme.Fonts.Display
	callsignLbl.TextSize = if isMobile then 16 else 18
	callsignLbl.TextXAlignment = Enum.TextXAlignment.Left
	callsignLbl.TextTruncate = Enum.TextTruncate.AtEnd
	callsignLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	callsignLbl.Text = string.upper(localPlayer.DisplayName)
	callsignLbl.Parent = identity

	local statusLbl = Instance.new("TextLabel")
	statusLbl.AnchorPoint = Vector2.new(1, 0)
	statusLbl.Position = UDim2.fromScale(1, 0)
	statusLbl.Size = UDim2.fromOffset(66, 20)
	statusLbl.BackgroundTransparency = 1
	statusLbl.FontFace = ShdUiTheme.Fonts.Mono
	statusLbl.TextSize = 12
	statusLbl.TextXAlignment = Enum.TextXAlignment.Right
	statusLbl.TextColor3 = ORANGE_BRIGHT
	statusLbl.Text = "ACTIVE"
	statusLbl.Parent = identity

	local hpMetaRow = Instance.new("Frame")
	hpMetaRow.Position = UDim2.fromOffset(0, if isMobile then 20 else 22)
	hpMetaRow.Size = UDim2.new(1, 0, 0, 14)
	hpMetaRow.BackgroundTransparency = 1
	hpMetaRow.Parent = identity

	local hpTitle = Instance.new("TextLabel")
	hpTitle.Size = UDim2.fromOffset(30, 14)
	hpTitle.BackgroundTransparency = 1
	hpTitle.FontFace = ShdUiTheme.Fonts.Mono
	hpTitle.TextSize = 12
	hpTitle.TextXAlignment = Enum.TextXAlignment.Left
	hpTitle.TextColor3 = ShdUiTheme.Colors.TextMuted
	hpTitle.Text = "HP"
	hpTitle.Parent = hpMetaRow

	local hpValueLbl = Instance.new("TextLabel")
	hpValueLbl.AnchorPoint = Vector2.new(1, 0)
	hpValueLbl.Position = UDim2.fromScale(1, 0)
	hpValueLbl.Size = UDim2.fromOffset(100, 14)
	hpValueLbl.BackgroundTransparency = 1
	hpValueLbl.FontFace = ShdUiTheme.Fonts.Mono
	hpValueLbl.TextSize = if isMobile then 13 else 14
	hpValueLbl.TextXAlignment = Enum.TextXAlignment.Right
	hpValueLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	hpValueLbl.Text = "100 / 100"
	hpValueLbl.Parent = hpMetaRow

	local hpBar = ShdUiTheme.CreateSegmentedBar(
		identity,
		"PlayerHpBoxes",
		UDim2.fromOffset(0, if isMobile then 35 else 39),
		UDim2.new(1, 0, 0, if isMobile then 12 else 14),
		10,
		ORANGE,
		4
	)

	local divider = Instance.new("Frame")
	divider.Position = UDim2.fromOffset(12, avatarSize + 18)
	divider.Size = UDim2.new(1, -22, 0, 1)
	divider.BackgroundColor3 = ShdUiTheme.Colors.Hairline
	divider.BackgroundTransparency = 0.65
	divider.BorderSizePixel = 0
	divider.Parent = card

	local xpMetaRow = Instance.new("Frame")
	xpMetaRow.Position = UDim2.fromOffset(12, avatarSize + 23)
	xpMetaRow.Size = UDim2.new(1, -22, 0, 20)
	xpMetaRow.BackgroundTransparency = 1
	xpMetaRow.Parent = card

	local xpValueLbl = Instance.new("TextLabel")
	xpValueLbl.Size = UDim2.new(1, -98, 1, 0)
	xpValueLbl.BackgroundTransparency = 1
	xpValueLbl.FontFace = ShdUiTheme.Fonts.Mono
	xpValueLbl.TextSize = if isMobile then 12 else 13
	xpValueLbl.TextXAlignment = Enum.TextXAlignment.Left
	xpValueLbl.TextColor3 = AMBER
	xpValueLbl.Text = "XP 0 / 120 (0%)"
	xpValueLbl.Parent = xpMetaRow

	local goldChip = Instance.new("Frame")
	goldChip.AnchorPoint = Vector2.new(1, 0.5)
	goldChip.Position = UDim2.new(1, 0, 0.5, 0)
	goldChip.Size = UDim2.fromOffset(if isMobile then 84 else 92, 20)
	goldChip.BackgroundColor3 = Color3.fromRGB(48, 38, 14)
	goldChip.BackgroundTransparency = 0.25
	goldChip.BorderSizePixel = 0
	goldChip.Parent = xpMetaRow
	ShdUiTheme.AddStroke(goldChip, GOLD, 1.0, 0.45)

	local coinIcon = ShdIcons.Create(goldChip, "Coin", 14, GOLD, 3)
	coinIcon.Position = UDim2.new(0, 11, 0.5, 0)

	local goldLbl = Instance.new("TextLabel")
	goldLbl.Position = UDim2.fromOffset(18, 0)
	goldLbl.Size = UDim2.new(1, -23, 1, 0)
	goldLbl.BackgroundTransparency = 1
	goldLbl.FontFace = ShdUiTheme.Fonts.Mono
	goldLbl.TextSize = if isMobile then 12 else 13
	goldLbl.TextXAlignment = Enum.TextXAlignment.Right
	goldLbl.TextColor3 = GOLD
	goldLbl.Text = "150 G"
	goldLbl.Parent = goldChip

	-- Segmented amber XP bar at the bottom of the [Tab] operator card
	local xpBar = ShdUiTheme.CreateSegmentedBar(
		card,
		"PlayerXpBoxes",
		UDim2.new(0, 12, 1, if isMobile then -16 else -18),
		UDim2.new(1, -22, 0, if isMobile then 8 else 10),
		12,
		AMBER,
		4
	)

	-- =========================================================================
	-- OTHER PLAYERS OVERHEAD BILLBOARD (LV + XP bar + +XP / LEVEL UP popup)
	-- Local player's own Level/XP popup lives in the 3D Waist HUD instead.
	-- =========================================================================
	local function clearTrackerCharConns(t: OtherHeadTracker)
		for _, c in t.CharConnections do
			c:Disconnect()
		end
		table.clear(t.CharConnections)
		if t.Gui then
			t.Gui:Destroy()
			t.Gui = nil
		end
		t.LvlLbl = nil
		t.XpLbl = nil
		t.XpBar = nil
		t.Stroke = nil
	end

	local function spawnOtherXpPopup(t: OtherHeadTracker, text: string, isLevelUp: boolean)
		local bb = t.Gui
		if not bb or not bb.Parent then
			return
		end
		local color = if isLevelUp then GOLD else AMBER
		local pop = Instance.new("TextLabel")
		pop.AnchorPoint = Vector2.new(0.5, 1)
		pop.Position = UDim2.new(0.5, 0, 0, 12)
		pop.Size = UDim2.fromOffset(160, 20)
		pop.BackgroundTransparency = 1
		pop.FontFace = ShdUiTheme.Fonts.Mono
		pop.TextSize = if isLevelUp then 14 else 13
		pop.TextColor3 = color
		pop.TextStrokeColor3 = Color3.new(0, 0, 0)
		pop.TextStrokeTransparency = 0.2
		pop.Text = text
		pop.Parent = bb

		TweenService:Create(
			pop,
			TweenInfo.new(if isLevelUp then 1.8 else 1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 0, -18), TextTransparency = 1, TextStrokeTransparency = 1 }
		):Play()
		task.delay(if isLevelUp then 1.85 else 1.3, function()
			if pop.Parent then
				pop:Destroy()
			end
		end)

		if isLevelUp and t.Stroke then
			local st = t.Stroke
			st.Color = GOLD
			task.delay(1.1, function()
				if not destroyed and st.Parent then
					st.Color = ORANGE
				end
			end)
		end
	end

	local function refreshOtherTracker(t: OtherHeadTracker, allowPopup: boolean)
		local plr = t.Player
		local char = plr.Character
		local lvRaw = (if char then char:GetAttribute(ATTR.AgentLevel) else nil) or plr:GetAttribute(ATTR.AgentLevel)
		local xpRaw = (if char then char:GetAttribute(ATTR.AgentXp) else nil) or plr:GetAttribute(ATTR.AgentXp)
		local nextRaw = (if char then char:GetAttribute(ATTR.AgentNextXp) else nil) or plr:GetAttribute(ATTR.AgentNextXp)
		local lv = math.max(1, math.floor(if typeof(lvRaw) == "number" then lvRaw else (t.LastLevel or 1)))
		local curXp = math.max(0, math.floor(if typeof(xpRaw) == "number" then xpRaw else (t.LastXp or 0)))
		local nextXp = if typeof(nextRaw) == "number" and nextRaw > 0
			then math.floor(nextRaw)
			elseif lv >= MasteryConfig.MaxAgentLevel then 0
			else MasteryConfig.GetAgentXpForNextLevel(lv)

		local popupMsg: string? = nil
		local isLvlUp = false
		if allowPopup and t.LastLevel ~= nil and t.LastXp ~= nil then
			if lv > t.LastLevel then
				popupMsg = string.format("LEVEL UP! LV %d", lv)
				isLvlUp = true
			elseif curXp > t.LastXp then
				popupMsg = string.format("+%d XP", curXp - t.LastXp)
			end
		end
		t.LastLevel = lv
		t.LastXp = curXp

		if t.LvlLbl then
			t.LvlLbl.Text = string.format("LV %d", lv)
		end
		if nextXp <= 0 then
			if t.XpLbl then
				t.XpLbl.Text = "MAX"
			end
			if t.XpBar then
				t.XpBar.SetRatio(1, GOLD)
			end
		else
			local pct = math.clamp(curXp / nextXp, 0, 1)
			if t.XpLbl then
				t.XpLbl.Text = string.format("%s/%s XP", formatCommaInt(curXp), formatCommaInt(nextXp))
			end
			if t.XpBar then
				t.XpBar.SetRatio(pct, AMBER)
			end
		end
		if popupMsg then
			spawnOtherXpPopup(t, popupMsg, isLvlUp)
		end
	end

	local function scheduleOtherRefresh(t: OtherHeadTracker, allowPopup: boolean)
		if t.RefreshQueued then
			return
		end
		t.RefreshQueued = true
		task.defer(function()
			t.RefreshQueued = false
			if not destroyed and otherTrackers[t.Player] == t then
				refreshOtherTracker(t, allowPopup)
			end
		end)
	end

	local function ensureOtherHeadBillboard(t: OtherHeadTracker, char: Model)
		local head = char:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then
			return
		end
		if t.Gui then
			t.Gui:Destroy()
			t.Gui = nil
		end

		local bb = Instance.new("BillboardGui")
		bb.Name = "ShdOtherLevelXpHeadGui"
		bb.Adornee = head
		bb.Size = UDim2.fromOffset(162, 42)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 2.75, 0)
		bb.AlwaysOnTop = false
		bb.LightInfluence = 0
		bb.MaxDistance = 42
		bb.ResetOnSpawn = false
		bb.Parent = head

		local panel = Instance.new("Frame")
		panel.AnchorPoint = Vector2.new(0.5, 1)
		panel.Position = UDim2.new(0.5, 0, 1, 0)
		panel.Size = UDim2.fromOffset(152, 32)
		panel.BackgroundColor3 = BG_DARK
		panel.BackgroundTransparency = 0.16
		panel.BorderSizePixel = 0
		panel.Parent = bb
		t.Stroke = ShdUiTheme.AddStroke(panel, ORANGE, 1.1, 0.30)
		ShdUiTheme.AddLeftAccent(panel, ORANGE, 3)

		local top = Instance.new("Frame")
		top.Position = UDim2.fromOffset(8, 2)
		top.Size = UDim2.new(1, -14, 0, 15)
		top.BackgroundTransparency = 1
		top.Parent = panel

		local lv = Instance.new("TextLabel")
		lv.Size = UDim2.fromOffset(44, 15)
		lv.BackgroundTransparency = 1
		lv.FontFace = ShdUiTheme.Fonts.Mono
		lv.TextSize = 12
		lv.TextXAlignment = Enum.TextXAlignment.Left
		lv.TextColor3 = ORANGE_BRIGHT
		lv.Text = "LV 1"
		lv.Parent = top

		local xpTxt = Instance.new("TextLabel")
		xpTxt.AnchorPoint = Vector2.new(1, 0)
		xpTxt.Position = UDim2.fromScale(1, 0)
		xpTxt.Size = UDim2.new(1, -46, 1, 0)
		xpTxt.BackgroundTransparency = 1
		xpTxt.FontFace = ShdUiTheme.Fonts.Mono
		xpTxt.TextSize = 12
		xpTxt.TextXAlignment = Enum.TextXAlignment.Right
		xpTxt.TextColor3 = AMBER
		xpTxt.Text = "0/120 XP"
		xpTxt.Parent = top

		local barObj = ShdUiTheme.CreateSegmentedBar(
			panel,
			"OtherXpBoxes",
			UDim2.fromOffset(8, 20),
			UDim2.new(1, -14, 0, 7),
			8,
			AMBER,
			3
		)

		t.Gui = bb
		t.LvlLbl = lv
		t.XpLbl = xpTxt
		t.XpBar = barObj
		refreshOtherTracker(t, false)
	end

	local function bindOtherCharacter(t: OtherHeadTracker, char: Model)
		clearTrackerCharConns(t)
		ensureOtherHeadBillboard(t, char)
		table.insert(
			t.CharConnections,
			char.ChildAdded:Connect(function(child: Instance)
				if child.Name == "Head" and child:IsA("BasePart") then
					ensureOtherHeadBillboard(t, char)
				end
			end)
		)
		table.insert(t.CharConnections, char:GetAttributeChangedSignal(ATTR.AgentLevel):Connect(function()
			scheduleOtherRefresh(t, true)
		end))
		table.insert(t.CharConnections, char:GetAttributeChangedSignal(ATTR.AgentXp):Connect(function()
			scheduleOtherRefresh(t, true)
		end))
		table.insert(t.CharConnections, char:GetAttributeChangedSignal(ATTR.AgentNextXp):Connect(function()
			scheduleOtherRefresh(t, false)
		end))
	end

	local function trackOtherPlayer(plr: Player)
		if plr == localPlayer or otherTrackers[plr] then
			return
		end
		local t: OtherHeadTracker = {
			Player = plr,
			Gui = nil,
			LvlLbl = nil,
			XpLbl = nil,
			XpBar = nil,
			Stroke = nil,
			LastLevel = nil,
			LastXp = nil,
			RefreshQueued = false,
			Connections = {},
			CharConnections = {},
		}
		otherTrackers[plr] = t

		table.insert(t.Connections, plr.CharacterAdded:Connect(function(c: Model)
			bindOtherCharacter(t, c)
		end))
		table.insert(t.Connections, plr.CharacterRemoving:Connect(function()
			clearTrackerCharConns(t)
		end))
		table.insert(t.Connections, plr:GetAttributeChangedSignal(ATTR.AgentLevel):Connect(function()
			scheduleOtherRefresh(t, true)
		end))
		table.insert(t.Connections, plr:GetAttributeChangedSignal(ATTR.AgentXp):Connect(function()
			scheduleOtherRefresh(t, true)
		end))
		table.insert(t.Connections, plr:GetAttributeChangedSignal(ATTR.AgentNextXp):Connect(function()
			scheduleOtherRefresh(t, false)
		end))
		if plr.Character then
			bindOtherCharacter(t, plr.Character)
		end
	end

	local function untrackOtherPlayer(plr: Player)
		local t = otherTrackers[plr]
		if not t then
			return
		end
		otherTrackers[plr] = nil
		clearTrackerCharConns(t)
		for _, c in t.Connections do
			c:Disconnect()
		end
		table.clear(t.Connections)
	end

	for _, plr in Players:GetPlayers() do
		trackOtherPlayer(plr)
	end
	table.insert(connections, Players.PlayerAdded:Connect(trackOtherPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(untrackOtherPlayer))

	-- Floating XP / Level-Up popup on the top-left HUD card for the local player
	local function spawnHudXpPopup(text: string, isLevelUp: boolean)
		local color = if isLevelUp then GOLD else AMBER
		local hudPop = Instance.new("TextLabel")
		hudPop.AnchorPoint = Vector2.new(1, 0)
		hudPop.Position = UDim2.new(1, 0, 1, 4)
		hudPop.Size = UDim2.fromOffset(180, 22)
		hudPop.BackgroundTransparency = 1
		hudPop.FontFace = ShdUiTheme.Fonts.Mono
		hudPop.TextSize = if isLevelUp then 15 else 14
		hudPop.TextXAlignment = Enum.TextXAlignment.Right
		hudPop.TextColor3 = color
		hudPop.TextStrokeColor3 = Color3.new(0, 0, 0)
		hudPop.TextStrokeTransparency = 0.25
		hudPop.Text = text
		hudPop.ZIndex = 6
		hudPop.Parent = card

		TweenService:Create(
			hudPop,
			TweenInfo.new(if isLevelUp then 1.8 else 1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.new(1, 0, 1, -24), TextTransparency = 1, TextStrokeTransparency = 1 }
		):Play()
		task.delay(if isLevelUp then 1.85 else 1.3, function()
			if hudPop.Parent then
				hudPop:Destroy()
			end
		end)

		if isLevelUp then
			cardStroke.Color = GOLD
			task.delay(1.1, function()
				if not destroyed then
					cardStroke.Color = ShdUiTheme.Colors.HairlineBright
				end
			end)
		end
	end

	local lastGold = 0
	local lastLevel: number? = nil
	local lastXp: number? = nil
	local lastNextXp = MasteryConfig.GetAgentXpForNextLevel(1)

	local function refreshVisibility()
		local mapOpen = localPlayer:GetAttribute("ShdMapOpen") == true
		local workbenchOpen = localPlayer:GetAttribute("ShdWorkbenchOpen") == true
			or localPlayer:GetAttribute("ShdStoreOpen") == true
		local termOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
			or (if opts.IsTerminalOpen then opts.IsTerminalOpen() else false)
		local tab = localPlayer:GetAttribute("SelectedTerminalTab")
		-- Arsenal and Mastery fill the phone; Stats already shows level and XP, and the card would cover the face
		local hideForWideTab = isMobile and (tab == "Arsenal" or tab == "Mastery" or tab == "Stats")
		screenGui.Enabled = termOpen and not mapOpen and not workbenchOpen and not hideForWideTab
	end

	local function applyXpDisplay(level: number, xp: number, nextXp: number, allowPopup: boolean)
		local safeLvl = math.max(1, math.floor(level))
		local safeXp = math.max(0, math.floor(xp))
		local safeNext = if nextXp > 0
			then math.floor(nextXp)
			elseif safeLvl >= MasteryConfig.MaxAgentLevel then 0
			else MasteryConfig.GetAgentXpForNextLevel(safeLvl)

		local gainedMsg: string? = nil
		local isLvlUp = false
		if allowPopup and lastLevel ~= nil and lastXp ~= nil then
			if safeLvl > lastLevel then
				gainedMsg = string.format("LEVEL UP! LV %d", safeLvl)
				isLvlUp = true
			elseif safeXp > lastXp then
				gainedMsg = string.format("+%d XP", safeXp - lastXp)
			end
		end

		lastLevel = safeLvl
		lastXp = safeXp
		lastNextXp = safeNext

		lvlBadge.Text = string.format("LV %d", safeLvl)
		if safeNext <= 0 then
			xpValueLbl.Text = "XP MAX"
			xpBar.SetRatio(1, GOLD)
		else
			local pct = math.clamp(safeXp / safeNext, 0, 1)
			local pctInt = math.floor(pct * 100 + 0.5)
			xpValueLbl.Text = string.format("XP %s / %s (%d%%)", formatCommaInt(safeXp), formatCommaInt(safeNext), pctInt)
			xpBar.SetRatio(pct, AMBER)
		end
		if gainedMsg then
			spawnHudXpPopup(gainedMsg, isLvlUp)
		end
	end

	local function refreshGold()
		local attr = localPlayer:GetAttribute(ATTR.GoldBalance)
		local g = if typeof(attr) == "number" then attr else lastGold
		lastGold = math.max(0, math.floor(g))
		goldLbl.Text = formatCommaInt(lastGold) .. " G"
	end

	local function refreshHealth()
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local maxHp = if hum and hum.MaxHealth > 0 then hum.MaxHealth else 100
		local curHp = if hum then math.max(0, hum.Health) else maxHp
		if char then
			local maxVit = char:GetAttribute(ATTR.MaxVitality)
			if typeof(maxVit) == "number" and maxVit > 0 then
				maxHp = maxVit
			end
			local vitRatio = char:GetAttribute(LimbConfig.VitalityRatioAttribute)
			if typeof(vitRatio) == "number" then
				curHp = math.clamp(vitRatio, 0, 1) * maxHp
			end
		end

		local ratio = math.clamp(curHp / math.max(1, maxHp), 0, 1)
		local downedState = if char then char:GetAttribute(ATTR.DownedState) else nil
		local isDowned = (downedState ~= nil and downedState ~= "" and downedState ~= "None") or curHp <= 0
		hpValueLbl.Text = string.format("%d / %d", math.floor(curHp + 0.5), math.floor(maxHp + 0.5))
		hpBar.SetRatio(ratio, if isDowned or ratio < 0.33 then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.TextPrimary)
		if isDowned then
			statusLbl.Text = "DOWNED"
			statusLbl.TextColor3 = ORANGE_BRIGHT
			card.BackgroundColor3 = DOWNED_BG
		elseif ratio <= 0.30 then
			statusLbl.Text = "LOW HP"
			statusLbl.TextColor3 = ORANGE_BRIGHT
			card.BackgroundColor3 = BG_DARK
		else
			statusLbl.Text = "ACTIVE"
			statusLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
			card.BackgroundColor3 = BG_DARK
		end
	end

	local function refreshFromAttributes(allowPopup: boolean)
		local lvAttr = localPlayer:GetAttribute(ATTR.AgentLevel)
		local xpAttr = localPlayer:GetAttribute(ATTR.AgentXp)
		local nextAttr = localPlayer:GetAttribute(ATTR.AgentNextXp)
		local lv = if typeof(lvAttr) == "number" then lvAttr else (lastLevel or 1)
		local xp = if typeof(xpAttr) == "number" then xpAttr else (lastXp or 0)
		local nextXp = if typeof(nextAttr) == "number" then nextAttr else lastNextXp
		applyXpDisplay(lv, xp, nextXp, allowPopup)
	end

	local function clearCharConnections()
		for _, c in charConnections do
			c:Disconnect()
		end
		table.clear(charConnections)
	end

	local function bindCharacter(char: Model)
		clearCharConnections()
		refreshFromAttributes(false)
		refreshHealth()
		refreshVisibility()

		table.insert(
			charConnections,
			char.ChildAdded:Connect(function(child: Instance)
				if child:IsA("Humanoid") then
					table.insert(charConnections, child.HealthChanged:Connect(refreshHealth))
					table.insert(charConnections, child:GetPropertyChangedSignal("MaxHealth"):Connect(refreshHealth))
					refreshHealth()
				end
			end)
		)

		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			table.insert(charConnections, hum.HealthChanged:Connect(refreshHealth))
			table.insert(charConnections, hum:GetPropertyChangedSignal("MaxHealth"):Connect(refreshHealth))
		end

		table.insert(charConnections, char:GetAttributeChangedSignal(LimbConfig.VitalityRatioAttribute):Connect(refreshHealth))
		table.insert(charConnections, char:GetAttributeChangedSignal(ATTR.MaxVitality):Connect(refreshHealth))
		table.insert(charConnections, char:GetAttributeChangedSignal(ATTR.DownedState):Connect(refreshHealth))
	end

	table.insert(
		connections,
		localPlayer.CharacterAdded:Connect(function(char: Model)
			disableDefaultHealthBar()
			bindCharacter(char)
		end)
	)
	if localPlayer.Character then
		bindCharacter(localPlayer.Character)
	end

	local xpRefreshQueued = false
	local function scheduleXpRefresh(allowPopup: boolean)
		if xpRefreshQueued then
			return
		end
		xpRefreshQueued = true
		task.defer(function()
			xpRefreshQueued = false
			if not destroyed then
				refreshFromAttributes(allowPopup)
			end
		end)
	end

	table.insert(connections, localPlayer:GetAttributeChangedSignal(ATTR.GoldBalance):Connect(refreshGold))
	table.insert(connections, localPlayer:GetAttributeChangedSignal(ATTR.AgentLevel):Connect(function()
		scheduleXpRefresh(true)
	end))
	table.insert(connections, localPlayer:GetAttributeChangedSignal(ATTR.AgentXp):Connect(function()
		scheduleXpRefresh(true)
	end))
	table.insert(connections, localPlayer:GetAttributeChangedSignal(ATTR.AgentNextXp):Connect(function()
		scheduleXpRefresh(false)
	end))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("ShdMapOpen"):Connect(refreshVisibility))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("ShdWorkbenchOpen"):Connect(refreshVisibility))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("ShdTerminalOpen"):Connect(refreshVisibility))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("SelectedTerminalTab"):Connect(refreshVisibility))

	table.insert(
		connections,
		remotes.MasterySync.OnClientEvent:Connect(function(snapshot: any)
			if typeof(snapshot) ~= "table" then
				return
			end
			local lv = if typeof(snapshot.AgentLevel) == "number" then snapshot.AgentLevel else (lastLevel or 1)
			local xp = if typeof(snapshot.AgentXp) == "number" then snapshot.AgentXp else (lastXp or 0)
			local nextXp = if typeof(snapshot.AgentNextXp) == "number" then snapshot.AgentNextXp else lastNextXp
			applyXpDisplay(lv, xp, nextXp, lastLevel ~= nil)
		end)
	)

	table.insert(
		connections,
		remotes.BountySync.OnClientEvent:Connect(function(_wanted: number, _bounty: number, goldBal: number)
			if typeof(goldBal) == "number" then
				lastGold = math.max(0, math.floor(goldBal))
				goldLbl.Text = formatCommaInt(lastGold) .. " G"
			end
		end)
	)

	refreshGold()
	refreshFromAttributes(false)
	refreshHealth()
	refreshVisibility()
	task.defer(function()
		if not destroyed then
			pcall(function()
				remotes.MasteryAction:FireServer("RequestSync")
			end)
		end
	end)

	local self: PlayerVitalHudClient = {
		Destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			clearCharConnections()
			for plr in otherTrackers do
				untrackOtherPlayer(plr)
			end
			for _, c in connections do
				c:Disconnect()
			end
			table.clear(connections)
			screenGui:Destroy()
		end,
	}

	return self
end

return PlayerVitalHudClient
