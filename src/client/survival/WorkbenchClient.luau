--!strict

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local SurvivalUiFolder = script.Parent:WaitForChild("ui")
local WorkbenchPcLayout = require(SurvivalUiFolder:WaitForChild("WorkbenchPcLayout"))
local WorkbenchMobileLayout = require(SurvivalUiFolder:WaitForChild("WorkbenchMobileLayout"))

type BackpackSnapshot = SurvivalTypes.BackpackSnapshot
type RecipeCategory = WorkbenchConfig.RecipeCategory
type ThrowableKind = WorkbenchConfig.ThrowableKind
type WorkbenchRecipeDef = WorkbenchConfig.WorkbenchRecipeDef

local ATTR = SurvivalTypes.Attributes
local COLORS = ShdUiTheme.Colors
local FONTS = ShdUiTheme.Fonts

local ECHO_AMBER = Color3.fromRGB(255, 178, 44)
local ECHO_AMBER_BRIGHT = Color3.fromRGB(255, 224, 138)
local GRAVITY_Y = -46.0

local WorkbenchClient = {}

local started = false

local function getIntAttr(inst: Instance, name: string, fallback: number): number
	local raw = inst:GetAttribute(name)
	if typeof(raw) == "number" and raw == raw then
		return math.max(0, math.floor(raw))
	end
	return fallback
end

local function playUiClickSfx(pitch: number, volume: number)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.PlaybackSpeed = pitch
	s.Volume = volume
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 1.0)
end

local function playWorldImpactSfx(pos: Vector3, soundId: string, pitch: number, volume: number)
	local anchor = Instance.new("Part")
	anchor.Name = "ThrowableSfxAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = pos
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = Workspace

	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.PlaybackSpeed = pitch
	s.Volume = volume
	s.RollOffMaxDistance = 95
	s.RollOffMinDistance = 8
	s.Parent = anchor
	s:Play()
	Debris:AddItem(anchor, 2.2)
end

local function spawnImpactRing(pos: Vector3, color: Color3, endRadius: number, durationSec: number)
	local ring = Instance.new("Part")
	ring.Name = "ShdTacticalImpactRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Size = Vector3.new(0.14, 1.2, 1.2)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local diam = math.max(2.0, endRadius * 2.0)
	local tw = TweenService:Create(
		ring,
		TweenInfo.new(durationSec, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.08, diam, diam),
			Transparency = 1.0,
		}
	)
	tw:Play()
	Debris:AddItem(ring, durationSec + 0.1)
end

local function spawnVisualProjectileArc(startPos: Vector3, startVel: Vector3, kind: ThrowableKind)
	local prop = Instance.new("Part")
	prop.Name = "VisualThrowable_" .. kind
	if kind == "AcidVial" then
		prop.Size = Vector3.new(0.42, 0.72, 0.42)
		prop.Color = COLORS.AcidLime
		prop.Material = Enum.Material.Neon
	else
		prop.Size = Vector3.new(0.38, 0.58, 0.38)
		prop.Color = Color3.fromRGB(168, 176, 188)
		prop.Material = Enum.Material.Metal
	end
	prop.Anchored = true
	prop.CanCollide = false
	prop.CanQuery = false
	prop.CanTouch = false
	prop.CastShadow = false
	prop.CFrame = CFrame.new(startPos)
	prop.Parent = Workspace

	local pos = startPos
	local vel = startVel
	local spin = 0.0
	local elapsed = 0.0
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= 3.2 or not prop.Parent then
			if conn then
				conn:Disconnect()
			end
			if prop.Parent then
				prop:Destroy()
			end
			return
		end
		local nextVel = vel + Vector3.new(0, GRAVITY_Y * dt, 0)
		local stepVec = (vel + nextVel) * (0.5 * dt)
		local hit = Workspace:Raycast(pos, stepVec)
		if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide) then
			if conn then
				conn:Disconnect()
			end
			prop:Destroy()
			return
		end
		pos += stepVec
		vel = nextVel
		spin += dt * 14.0
		prop.CFrame = CFrame.new(pos) * CFrame.Angles(spin, spin * 0.6, 0)
	end)
end

local function computeCrosshairAimPoint(localPlayer: Player): Vector3
	local cam = Workspace.CurrentCamera
	if not cam then
		return Vector3.zero
	end
	local vp = cam.ViewportSize
	local ray = cam:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.46)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludes: { Instance } = {}
	if localPlayer.Character then
		table.insert(excludes, localPlayer.Character)
	end
	local zf = Workspace:FindFirstChild("SurvivalSandboxZones")
	if zf then
		table.insert(excludes, zf)
	end
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = false

	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 140.0, params)
	return if hit then hit.Position else (ray.Origin + ray.Direction * 85.0)
end

local function isOtherModalOpen(playerGui: PlayerGui): boolean
	local limbHud = playerGui:FindFirstChild("LimbHealthHUD")
	if limbHud and limbHud:IsA("ScreenGui") and limbHud.Enabled then
		for _, child in limbHud:GetChildren() do
			if child:IsA("GuiObject") and child.Visible and child.Size.X.Scale >= 0.45 then
				return true
			end
		end
	end
	local convoy = playerGui:FindFirstChild("ConvoyDispatchGui")
	if convoy and convoy:IsA("ScreenGui") and convoy.Enabled then
		return true
	end
	return false
end

function WorkbenchClient.Start()
	if started then
		return
	end
	started = true

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local remotesFolder = ReplicatedStorage:WaitForChild("SurvivalSystemRemotes") :: Folder

	local backpackAction = remotesFolder:WaitForChild("BackpackAction", 30) :: RemoteEvent
	local backpackSync = remotesFolder:WaitForChild("BackpackSync", 30) :: RemoteEvent
	local workbenchAction = remotesFolder:WaitForChild(WorkbenchConfig.Remotes.WorkbenchAction, 30) :: RemoteEvent
	local workbenchSync = remotesFolder:WaitForChild(WorkbenchConfig.Remotes.WorkbenchSync, 30) :: RemoteEvent
	local throwableAction = remotesFolder:WaitForChild(WorkbenchConfig.Remotes.ThrowableAction, 30) :: RemoteEvent
	local throwableEvent = remotesFolder:WaitForChild(WorkbenchConfig.Remotes.ThrowableEvent, 30) :: RemoteEvent
	if not backpackAction or not backpackSync or not workbenchAction or not workbenchSync or not throwableAction or not throwableEvent then
		return
	end

	-- Live client mirror of player Locker & Unsecured Salvage
	local latestLocker: { [string]: number } = {}
	local latestOwnedWeapons: { [string]: boolean } = {
		ScrapCleaverBlade = true,
		BlockPistol = true,
	}
	local latestUpgrades: { [string]: number } = {}

	local workbenchOpen = false
	local openedAtClock = -10.0
	local activeBenchPart: BasePart? = nil
	local activeCategory: string = "weapons"
	local selectedRecipeId = "Craft_TacticalHatchet"
	local expandedHintMatId: string? = nil
	local lastEchoScanAt = -20.0
	local activeEchoCleanups: { () -> () } = {}

	-- Hold-to-Forge runtime state
	local holdToken = 0
	local holdTween: Tween? = nil
	local holdFillRef: Frame? = nil
	local holdBtnScaleRef: UIScale? = nil

	-- =========================================================================
	-- 1. EXTRACTION, SUPPRESSOR & [4] THROWABLE TACTICAL HUD STRIP
	-- =========================================================================
	local hudGui = Instance.new("ScreenGui")
	hudGui.Name = "ShdExtractionGadgetHud"
	hudGui.IgnoreGuiInset = true
	hudGui.ResetOnSpawn = false
	hudGui.DisplayOrder = 14
	hudGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	hudGui.Parent = playerGui

	local stripSpec = UiPlatform.Select(WorkbenchPcLayout, WorkbenchMobileLayout).StripSpec
	local safeTopY = UiPlatform.GetSafeTopInsetY()

	local stripFrame = Instance.new("Frame")
	stripFrame.Name = "TacticalGadgetStrip"
	stripFrame.AnchorPoint = stripSpec.AnchorPoint
	stripFrame.Position = stripSpec.GetPosition(safeTopY)
	stripFrame.Size = stripSpec.Size
	stripFrame.BackgroundTransparency = 1
	stripFrame.Parent = hudGui
	local function syncStripVisible()
		local covered = localPlayer:GetAttribute("ShdTerminalOpen") == true
			or (stripSpec.Compact and localPlayer:GetAttribute("ShdDownedMenuOpen") == true)
		stripFrame.Visible = not GuiService.MenuIsOpen and not covered
	end
	syncStripVisible()
	GuiService:GetPropertyChangedSignal("MenuIsOpen"):Connect(syncStripVisible)
	localPlayer:GetAttributeChangedSignal("ShdTerminalOpen"):Connect(syncStripVisible)
	localPlayer:GetAttributeChangedSignal("ShdDownedMenuOpen"):Connect(syncStripVisible)

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Vertical
	stripLayout.HorizontalAlignment = stripSpec.HorizontalAlignment
	stripLayout.VerticalAlignment = stripSpec.VerticalAlignment
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Padding = UDim.new(0, 6)
	stripLayout.Parent = stripFrame

	-- Unsecured Salvage & Gear Clank pill (only visible when carrying unsecured expedition items)
	local salvagePill = Instance.new("Frame")
	salvagePill.Name = "UnsecuredSalvagePill"
	salvagePill.LayoutOrder = 1
	salvagePill.Size = stripSpec.SalvageSize
	salvagePill.BackgroundColor3 = COLORS.SmokeGlass
	salvagePill.BackgroundTransparency = 0.12
	salvagePill.BorderSizePixel = 0
	salvagePill.Visible = false
	salvagePill.Parent = stripFrame
	ShdUiTheme.AddCorner(salvagePill, 5)
	local salvagePillStroke = ShdUiTheme.AddStroke(salvagePill, ECHO_AMBER, 1.3, 0.25)

	local salvagePillLbl = Instance.new("TextLabel")
	salvagePillLbl.Size = UDim2.new(1, -16, 1, 0)
	salvagePillLbl.Position = UDim2.fromOffset(8, 0)
	salvagePillLbl.BackgroundTransparency = 1
	salvagePillLbl.Font = FONTS.Bold
	salvagePillLbl.TextSize = stripSpec.SalvageTextSize
	salvagePillLbl.TextXAlignment = stripSpec.TextAlign
	salvagePillLbl.TextColor3 = COLORS.TextPrimary
	salvagePillLbl.Text = "Unsecured Bag: 0/8 | Quiet"
	salvagePillLbl.Parent = salvagePill

	-- Improvised Suppressor 12-shot segmented durability pill (only visible when SuppressorShots > 0)
	local suppressorPill = Instance.new("Frame")
	suppressorPill.Name = "SuppressorDurabilityPill"
	suppressorPill.LayoutOrder = 2
	suppressorPill.Size = stripSpec.SuppressorSize
	suppressorPill.BackgroundColor3 = COLORS.CyanBg
	suppressorPill.BackgroundTransparency = 0.14
	suppressorPill.BorderSizePixel = 0
	suppressorPill.Visible = false
	suppressorPill.Parent = stripFrame
	ShdUiTheme.AddCorner(suppressorPill, 5)
	ShdUiTheme.AddStroke(suppressorPill, COLORS.PostureCyan, 1.2, 0.25)

	local suppressorLbl = Instance.new("TextLabel")
	suppressorLbl.Size = UDim2.new(1, -16, 0, 16)
	suppressorLbl.Position = UDim2.fromOffset(8, 2)
	suppressorLbl.BackgroundTransparency = 1
	suppressorLbl.Font = FONTS.Bold
	suppressorLbl.TextSize = 12
	suppressorLbl.TextXAlignment = stripSpec.TextAlign
	suppressorLbl.TextColor3 = COLORS.PostureCyan
	suppressorLbl.Text = "Suppressor: 12/12"
	suppressorLbl.Parent = suppressorPill

	local segBar = Instance.new("Frame")
	segBar.Size = UDim2.new(1, -16, 0, 6)
	segBar.Position = UDim2.fromOffset(8, 21)
	segBar.BackgroundTransparency = 1
	segBar.Parent = suppressorPill

	local segLayout = Instance.new("UIListLayout")
	segLayout.FillDirection = Enum.FillDirection.Horizontal
	segLayout.Padding = UDim.new(0, 2)
	segLayout.Parent = segBar

	local suppressorSegs: { Frame } = {}
	for i = 1, WorkbenchConfig.SuppressorMaxShots do
		local seg = Instance.new("Frame")
		seg.Size = UDim2.new(1 / WorkbenchConfig.SuppressorMaxShots, -2, 1, 0)
		seg.BackgroundColor3 = COLORS.PostureCyan
		seg.BorderSizePixel = 0
		seg.Parent = segBar
		suppressorSegs[i] = seg
	end

	-- 1-Slot Contextual Throwable Row ([4] Throw + [5] Swap, 44-46px tall touch-ready!)
	local throwRow = Instance.new("Frame")
	throwRow.Name = "ThrowableControlRow"
	throwRow.LayoutOrder = 3
	throwRow.Size = stripSpec.ThrowRowSize
	throwRow.BackgroundTransparency = 1
	throwRow.Parent = stripFrame

	local swapBtn = Instance.new("TextButton")
	swapBtn.Name = "CycleThrowableBtn"
	swapBtn.Size = stripSpec.SwapSize
	swapBtn.Position = UDim2.fromOffset(0, 0)
	swapBtn.BackgroundColor3 = COLORS.Surface
	swapBtn.BackgroundTransparency = 0.08
	swapBtn.BorderSizePixel = 0
	swapBtn.AutoButtonColor = true
	swapBtn.Font = FONTS.Bold
	swapBtn.TextSize = stripSpec.SwapTextSize
	swapBtn.TextColor3 = COLORS.TextSecondary
	swapBtn.Text = stripSpec.SwapText
	swapBtn.Parent = throwRow
	ShdUiTheme.AddCorner(swapBtn, 6)
	ShdUiTheme.AddStroke(swapBtn, COLORS.Hairline, 1.2, 0.25)

	local throwBtn = Instance.new("TextButton")
	throwBtn.Name = "ThrowGadgetBtn"
	throwBtn.Size = stripSpec.ThrowBtnSize
	throwBtn.Position = stripSpec.ThrowBtnPos
	throwBtn.BackgroundColor3 = COLORS.SmokeGlass
	throwBtn.BackgroundTransparency = 0.08
	throwBtn.BorderSizePixel = 0
	throwBtn.AutoButtonColor = true
	throwBtn.Text = ""
	throwBtn.Parent = throwRow
	ShdUiTheme.AddCorner(throwBtn, 6)
	local throwBtnStroke = ShdUiTheme.AddStroke(throwBtn, COLORS.SignalOrange, 1.4, 0.2)

	local throwNameLbl = Instance.new("TextLabel")
	throwNameLbl.Size = UDim2.new(1, -54, 0, 22)
	throwNameLbl.Position = UDim2.fromOffset(10, 4)
	throwNameLbl.BackgroundTransparency = 1
	throwNameLbl.Font = FONTS.Bold
	throwNameLbl.TextSize = 14
	throwNameLbl.TextXAlignment = Enum.TextXAlignment.Left
	throwNameLbl.TextColor3 = COLORS.TextPrimary
	throwNameLbl.Text = "[4] Decoy Can"
	throwNameLbl.Parent = throwBtn

	local throwSubLbl = Instance.new("TextLabel")
	throwSubLbl.Size = UDim2.new(1, -54, 0, 16)
	throwSubLbl.Position = UDim2.fromOffset(10, 25)
	throwSubLbl.BackgroundTransparency = 1
	throwSubLbl.Font = FONTS.Body
	throwSubLbl.TextSize = 12
	throwSubLbl.TextXAlignment = Enum.TextXAlignment.Left
	throwSubLbl.TextColor3 = COLORS.TextMuted
	throwSubLbl.Text = "Sound Lure"
	throwSubLbl.Parent = throwBtn

	local throwQtyLbl = Instance.new("TextLabel")
	throwQtyLbl.Size = UDim2.fromOffset(42, 38)
	throwQtyLbl.Position = UDim2.new(1, -50, 0, 4)
	throwQtyLbl.BackgroundTransparency = 1
	throwQtyLbl.Font = FONTS.Heavy
	throwQtyLbl.TextSize = 18
	throwQtyLbl.TextXAlignment = Enum.TextXAlignment.Right
	throwQtyLbl.TextColor3 = COLORS.SignalOrange
	throwQtyLbl.Text = "1/3"
	throwQtyLbl.Parent = throwBtn

	if stripSpec.Compact then
		-- 56px button: name on top, count below, no description line
		throwSubLbl.Visible = false
		throwNameLbl.Size = UDim2.new(1, 0, 0, 18)
		throwNameLbl.Position = UDim2.fromOffset(0, 4)
		throwNameLbl.TextSize = 10
		throwNameLbl.TextXAlignment = Enum.TextXAlignment.Center
		throwQtyLbl.Size = UDim2.new(1, 0, 0, 18)
		throwQtyLbl.Position = UDim2.fromOffset(0, 22)
		throwQtyLbl.TextSize = 13
		throwQtyLbl.TextXAlignment = Enum.TextXAlignment.Center
	end

	local function triggerThrowFromClient()
		if workbenchOpen then
			return
		end
		local targetPoint = computeCrosshairAimPoint(localPlayer)
		playUiClickSfx(1.15, 0.22)
		throwableAction:FireServer("Throw", targetPoint)
	end

	local function triggerCycleThrowable()
		if workbenchOpen then
			return
		end
		playUiClickSfx(1.35, 0.20)
		throwableAction:FireServer("CycleKind")
	end

	throwBtn.Activated:Connect(triggerThrowFromClient)
	swapBtn.Activated:Connect(triggerCycleThrowable)

	local function refreshGadgetHud()
		stripFrame.Position = stripSpec.GetPosition(UiPlatform.GetSafeTopInsetY())

		local unsec = getIntAttr(localPlayer, ATTR.UnsecuredSalvageCount, 0)
		local char = localPlayer.Character
		local clank = if char then char:GetAttribute(ATTR.SprintGearClank) == true else false
		salvagePill.Visible = unsec > 0
		if unsec > 0 then
			if clank then
				salvagePill.BackgroundColor3 = COLORS.CriticalBg
				salvagePillStroke.Color = COLORS.CriticalRed
				salvagePillLbl.TextColor3 = COLORS.TextPrimary
				salvagePillLbl.Text = string.format("Unsecured Bag: %d/%d | Clank LOUD", unsec, WorkbenchConfig.MaxUnsecuredItems)
			else
				salvagePill.BackgroundColor3 = COLORS.SmokeGlass
				salvagePillStroke.Color = if unsec >= WorkbenchConfig.GearClankItemThreshold then COLORS.AmberWarning else ECHO_AMBER
				salvagePillLbl.TextColor3 = COLORS.TextPrimary
				salvagePillLbl.Text = string.format(
					"Unsecured Bag: %d/%d | %s",
					unsec,
					WorkbenchConfig.MaxUnsecuredItems,
					if unsec >= WorkbenchConfig.GearClankItemThreshold then "Heavy Load" else "Quiet Pack"
				)
			end
		end

		if unsec > 0 and stripSpec.Compact then
			salvagePillLbl.Text = string.format("BAG %d/%d%s", unsec, WorkbenchConfig.MaxUnsecuredItems, if clank then " LOUD" else "")
		end

		local supShots = getIntAttr(localPlayer, ATTR.SuppressorShots, 0)
		suppressorPill.Visible = supShots > 0
		if supShots > 0 then
			suppressorLbl.Text = string.format(if stripSpec.Compact then "SUP %d/%d" else "Suppressor: %d/%d", supShots, WorkbenchConfig.SuppressorMaxShots)
			for i, seg in suppressorSegs do
				seg.BackgroundColor3 = if i <= supShots then COLORS.PostureCyan else COLORS.TrackDark
				seg.BackgroundTransparency = if i <= supShots then 0.05 else 0.55
			end
		end

		local decoyCnt = getIntAttr(localPlayer, ATTR.ThrowableDecoyCount, 1)
		local acidCnt = getIntAttr(localPlayer, ATTR.ThrowableAcidCount, 0)
		local rawKind = localPlayer:GetAttribute(ATTR.ActiveThrowableKind)
		local kind: ThrowableKind = if rawKind == "AcidVial" then "AcidVial" else "DecoyCan"
		local curCnt = if kind == "AcidVial" then acidCnt else decoyCnt
		local capCnt = if kind == "AcidVial" then WorkbenchConfig.ThrowableCaps.AcidVial else WorkbenchConfig.ThrowableCaps.DecoyCan

		swapBtn.Text = stripSpec.SwapText
		if kind == "AcidVial" then
			throwNameLbl.Text = stripSpec.ThrowAcidLabel
			throwSubLbl.Text = string.format("Armor Softener (Decoy: %d)", decoyCnt)
			throwBtnStroke.Color = if curCnt > 0 then COLORS.AcidLime else COLORS.Hairline
			throwQtyLbl.TextColor3 = if curCnt > 0 then COLORS.AcidLime else COLORS.TextMuted
		else
			throwNameLbl.Text = stripSpec.ThrowDecoyLabel
			throwSubLbl.Text = string.format("Sound Lure (Acid: %d)", acidCnt)
			throwBtnStroke.Color = if curCnt > 0 then COLORS.SignalOrange else COLORS.Hairline
			throwQtyLbl.TextColor3 = if curCnt > 0 then COLORS.SignalOrange else COLORS.TextMuted
		end
		throwQtyLbl.Text = string.format("%d/%d", curCnt, capCnt)
	end

	-- =========================================================================
	-- 2. FOCUS SCAN [C] SALVAGE CACHE AMBER SONAR ECHOES
	-- =========================================================================
	local function clearEchoVisuals()
		for _, fn in activeEchoCleanups do
			pcall(fn)
		end
		table.clear(activeEchoCleanups)
	end

	local function triggerSalvageFocusEcho()
		local now = os.clock()
		if (now - lastEchoScanAt) < 1.8 then
			return
		end
		lastEchoScanAt = now
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return
		end

		clearEchoVisuals()
		local nowServer = Workspace:GetServerTimeNow()
		local origin = hrp.Position
		local foundCaches = 0

		for _, inst in CollectionService:GetTagged(WorkbenchConfig.SalvageCacheTag) do
			if not inst:IsA("BasePart") or not inst:IsDescendantOf(Workspace) then
				continue
			end
			local depletedUntil = inst:GetAttribute(ATTR.SalvageCacheDepletedUntil)
			if typeof(depletedUntil) == "number" and nowServer < depletedUntil then
				continue
			end
			local dist = (inst.Position - origin).Magnitude
			if dist > WorkbenchConfig.FocusEchoRangeStuds then
				continue
			end
			foundCaches += 1

			local targetAdornee: Instance = inst
			local parentFolder = inst.Parent
			if parentFolder then
				local vis = parentFolder:FindFirstChild(inst.Name .. "_Visual3D")
				if vis and vis:IsA("BasePart") then
					targetAdornee = vis
				end
			end

			local hl = Instance.new("Highlight")
			hl.Name = "ShdSalvageEchoHighlight"
			hl.Adornee = targetAdornee
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.FillColor = ECHO_AMBER
			hl.OutlineColor = ECHO_AMBER_BRIGHT
			hl.FillTransparency = 0.62
			hl.OutlineTransparency = 0.08
			hl.Parent = inst

			local bb = Instance.new("BillboardGui")
			bb.Name = "ShdSalvageEchoPing"
			bb.Adornee = inst
			bb.Size = UDim2.fromOffset(186, 42)
			bb.StudsOffset = Vector3.new(0, 2.5, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = WorkbenchConfig.FocusEchoRangeStuds + 15
			bb.Parent = inst

			local tagCard = Instance.new("Frame")
			tagCard.Size = UDim2.fromScale(1, 1)
			tagCard.BackgroundColor3 = COLORS.Obsidian
			tagCard.BackgroundTransparency = 0.14
			tagCard.BorderSizePixel = 0
			tagCard.Parent = bb
			ShdUiTheme.AddCorner(tagCard, 5)
			ShdUiTheme.AddStroke(tagCard, ECHO_AMBER, 1.3, 0.15)

			local isDropped = inst:GetAttribute("IsDroppedSatchel") == true
			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, -14, 0, 20)
			titleLbl.Position = UDim2.fromOffset(7, 3)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Font = FONTS.Bold
			titleLbl.TextSize = 13
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextColor3 = ECHO_AMBER_BRIGHT
			titleLbl.Text = if isDropped then "Dropped Satchel" else "Salvage Cache"
			titleLbl.Parent = tagCard

			local distLbl = Instance.new("TextLabel")
			distLbl.Size = UDim2.new(0, 56, 0, 20)
			distLbl.Position = UDim2.new(1, -63, 0, 3)
			distLbl.BackgroundTransparency = 1
			distLbl.Font = FONTS.Mono
			distLbl.TextSize = 13
			distLbl.TextXAlignment = Enum.TextXAlignment.Right
			distLbl.TextColor3 = COLORS.TextPrimary
			distLbl.Text = string.format("%dm", math.floor(dist + 0.5))
			distLbl.Parent = tagCard

			local hintLbl = Instance.new("TextLabel")
			hintLbl.Size = UDim2.new(1, -14, 0, 16)
			hintLbl.Position = UDim2.fromOffset(7, 22)
			hintLbl.BackgroundTransparency = 1
			hintLbl.Font = FONTS.Body
			hintLbl.TextSize = 12
			hintLbl.TextXAlignment = Enum.TextXAlignment.Left
			hintLbl.TextColor3 = COLORS.TextSecondary
			hintLbl.Text = if isDropped then "Hold [E] Recover Loot" else "Hold [E] Pry Parts"
			hintLbl.Parent = tagCard

			spawnImpactRing(inst.Position - Vector3.new(0, inst.Size.Y * 0.45, 0), ECHO_AMBER, 6.5, 1.1)

			table.insert(activeEchoCleanups, function()
				if hl.Parent then
					hl:Destroy()
				end
				if bb.Parent then
					bb:Destroy()
				end
			end)
		end

		if foundCaches > 0 then
			local scanToken = lastEchoScanAt
			task.delay(WorkbenchConfig.FocusEchoDurationSec, function()
				if lastEchoScanAt == scanToken then
					clearEchoVisuals()
				end
			end)
		end
	end

	-- =========================================================================
	-- 3. HYBRID B + C ARTISAN WORKBENCH UI (Diegetic Schematic + Hold-to-Forge)
	-- =========================================================================
	local benchGui = Instance.new("ScreenGui")
	benchGui.Name = "ShdArtisanWorkbenchGui"
	benchGui.IgnoreGuiInset = true
	benchGui.ResetOnSpawn = false
	benchGui.Enabled = false
	benchGui.DisplayOrder = 28
	benchGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	benchGui.Parent = playerGui

	-- Modal backdrop button unlocks the mouse cursor cleanly even while holding a firearm or Shift-Lock
	local backdropBtn = Instance.new("TextButton")
	backdropBtn.Name = "ModalCursorUnlockBackdrop"
	backdropBtn.Size = UDim2.fromScale(1, 1)
	backdropBtn.BackgroundColor3 = Color3.fromRGB(4, 7, 12)
	backdropBtn.BackgroundTransparency = 0.36
	backdropBtn.BorderSizePixel = 0
	backdropBtn.AutoButtonColor = false
	backdropBtn.Modal = true
	backdropBtn.Text = ""
	backdropBtn.Parent = benchGui

	local mainCard = Instance.new("Frame")
	mainCard.Name = "ForgeSchematicPanel"
	mainCard.AnchorPoint = Vector2.new(0.5, 0.5)
	mainCard.Position = UDim2.fromScale(0.5, 0.52)
	mainCard.Size = UDim2.fromOffset(960, 560)
	mainCard.BackgroundColor3 = COLORS.Obsidian
	mainCard.BackgroundTransparency = 0.04
	mainCard.BorderSizePixel = 0
	mainCard.Parent = benchGui
	ShdUiTheme.AddCorner(mainCard, 6)
	ShdUiTheme.AddStroke(mainCard, COLORS.Hairline, 1.5, 0.15)

	local topAccentBar = Instance.new("Frame")
	topAccentBar.Size = UDim2.new(1, 0, 0, 3)
	topAccentBar.BackgroundColor3 = COLORS.SignalOrange
	topAccentBar.BorderSizePixel = 0
	topAccentBar.Parent = mainCard

	local headerBar = Instance.new("Frame")
	headerBar.Name = "HeaderBar"
	headerBar.Size = UDim2.new(1, -28, 0, 58)
	headerBar.Position = UDim2.fromOffset(14, 10)
	headerBar.BackgroundTransparency = 1
	headerBar.Parent = mainCard

	local titleBlock = Instance.new("TextLabel")
	titleBlock.Size = UDim2.new(0.40, 0, 0, 30)
	titleBlock.Position = UDim2.fromOffset(0, 0)
	titleBlock.BackgroundTransparency = 1
	titleBlock.Font = FONTS.Heavy
	titleBlock.TextSize = 24
	titleBlock.TextXAlignment = Enum.TextXAlignment.Left
	titleBlock.TextColor3 = COLORS.TextPrimary
	titleBlock.Text = "Shelter Field Forge"
	titleBlock.Parent = headerBar

	local subBlock = Instance.new("TextLabel")
	subBlock.Size = UDim2.new(0.35, 0, 0, 20)
	subBlock.Position = UDim2.fromOffset(0, 31)
	subBlock.BackgroundTransparency = 1
	subBlock.Font = FONTS.Body
	subBlock.TextSize = 14
	subBlock.TextXAlignment = Enum.TextXAlignment.Left
	subBlock.TextColor3 = COLORS.TextSecondary
	subBlock.Text = "Combine city salvage with Clean-Tear organs."
	subBlock.Parent = headerBar

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseForgeBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, 0, 0, 4)
	closeBtn.Size = UDim2.fromOffset(104, 44)
	closeBtn.BackgroundColor3 = COLORS.Surface
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = FONTS.Bold
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = COLORS.TextPrimary
	closeBtn.Text = "Close [X]"
	closeBtn.Parent = headerBar
	ShdUiTheme.AddCorner(closeBtn, 5)
	ShdUiTheme.AddStroke(closeBtn, COLORS.HairlineBright, 1.2, 0.25)

	local tabStrip = Instance.new("Frame")
	tabStrip.Name = "CategoryTabs"
	tabStrip.AnchorPoint = Vector2.new(1, 0)
	tabStrip.Position = UDim2.new(1, -114, 0, 4)
	tabStrip.Size = UDim2.fromOffset(472, 44)
	tabStrip.BackgroundTransparency = 1
	tabStrip.Parent = headerBar

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabStrip

	local bodyScroll = Instance.new("ScrollingFrame")
	bodyScroll.Name = "ForgeBodyScroll"
	bodyScroll.Position = UDim2.fromOffset(14, 74)
	bodyScroll.Size = UDim2.new(1, -28, 1, -88)
	bodyScroll.BackgroundTransparency = 1
	bodyScroll.BorderSizePixel = 0
	bodyScroll.ScrollBarThickness = 5
	bodyScroll.ScrollBarImageColor3 = COLORS.SignalOrange
	bodyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bodyScroll.CanvasSize = UDim2.fromOffset(0, 0)
	bodyScroll.Parent = mainCard

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.FillDirection = Enum.FillDirection.Vertical
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Padding = UDim.new(0, 12)
	bodyLayout.Parent = bodyScroll

	local cancelHoldForge: () -> ()
	local renderWorkbench: () -> ()

	cancelHoldForge = function()
		holdToken += 1
		if holdTween then
			holdTween:Cancel()
			holdTween = nil
		end
		if holdFillRef and holdFillRef.Parent then
			TweenService:Create(
				holdFillRef,
				TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Size = UDim2.fromScale(0, 1) }
			):Play()
		end
		if holdBtnScaleRef and holdBtnScaleRef.Parent then
			TweenService:Create(
				holdBtnScaleRef,
				TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Scale = 1.0 }
			):Play()
		end
	end

	local function closeWorkbench()
		if not workbenchOpen then
			return
		end
		cancelHoldForge()
		workbenchOpen = false
		activeBenchPart = nil
		benchGui.Enabled = false
	end

	closeBtn.Activated:Connect(closeWorkbench)

	local function getRecipeStockAndStatus(recipe: WorkbenchRecipeDef): (string, string, boolean, Color3)
		local haveMats = true
		for matId, need in recipe.Costs do
			if (latestLocker[matId] or 0) < need then
				haveMats = false
				break
			end
		end

		if recipe.OutputKind == "UnlockWeapon" then
			local wId = recipe.TargetWeaponId or ""
			if latestOwnedWeapons[wId] then
				return "1 / 1", "Unlocked", false, COLORS.SafeEmerald
			end
			return "0 / 1", if haveMats then "Ready" else "Missing Parts", haveMats, if haveMats then COLORS.SignalOrange else COLORS.TextMuted
		elseif recipe.OutputKind == "GrantAmmo" then
			local ammoType = recipe.AmmoType or "Light"
			local cap = BackpackConfig.GetAmmoCap(ammoType)
			local cur = getIntAttr(localPlayer, BackpackConfig.GetReserveAttrName(ammoType), 0)
			local stockTxt = string.format("%d / %d", cur, cap)
			if cur >= cap then
				return stockTxt, "Pouch Full", false, COLORS.PostureCyan
			end
			return stockTxt, if haveMats then "Ready" else "Missing Parts", haveMats, if haveMats then COLORS.SignalOrange else COLORS.TextMuted
		elseif recipe.OutputKind == "GrantSuppressor" then
			local cur = getIntAttr(localPlayer, ATTR.SuppressorShots, 0)
			local cap = WorkbenchConfig.SuppressorMaxShots
			local stockTxt = string.format("%d / %d", cur, cap)
			if cur >= cap then
				return stockTxt, "Full (12/12)", false, COLORS.PostureCyan
			end
			return stockTxt, if haveMats then "Ready" else "Missing Parts", haveMats, if haveMats then COLORS.SignalOrange else COLORS.TextMuted
		elseif recipe.OutputKind == "GrantThrowable" then
			local tKind = recipe.ThrowableKind or "DecoyCan"
			local attr = if tKind == "AcidVial" then ATTR.ThrowableAcidCount else ATTR.ThrowableDecoyCount
			local cap = if tKind == "AcidVial" then WorkbenchConfig.ThrowableCaps.AcidVial else WorkbenchConfig.ThrowableCaps.DecoyCan
			local cur = getIntAttr(localPlayer, attr, 0)
			local stockTxt = string.format("%d / %d", cur, cap)
			if cur >= cap then
				return stockTxt, "Pouch Full", false, COLORS.PostureCyan
			end
			return stockTxt, if haveMats then "Ready" else "Missing Parts", haveMats, if haveMats then COLORS.SignalOrange else COLORS.TextMuted
		else
			local cur = getIntAttr(localPlayer, ATTR.MedicalMedkitCount, 0)
			local cap = MedicalConfig.Items.FieldMedkit.MaxCount
			local stockTxt = string.format("%d / %d", cur, cap)
			if cur >= cap then
				return stockTxt, "Pouch Full", false, COLORS.PostureCyan
			end
			return stockTxt, if haveMats then "Ready" else "Missing Parts", haveMats, if haveMats then COLORS.SignalOrange else COLORS.TextMuted
		end
	end

	local function buildMaterialRows(parent: Frame, entries: { { Id: string, Need: number } }, accentColor: Color3, emptyText: string)
		if #entries == 0 then
			local emptyBox = Instance.new("Frame")
			emptyBox.LayoutOrder = 2
			emptyBox.Size = UDim2.new(1, 0, 0, 54)
			emptyBox.BackgroundColor3 = COLORS.SmokeGlass
			emptyBox.BorderSizePixel = 0
			emptyBox.Parent = parent
			ShdUiTheme.AddCorner(emptyBox, 5)
			ShdUiTheme.AddStroke(emptyBox, COLORS.Hairline, 1, 0.45)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -20, 1, 0)
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = FONTS.Body
			lbl.TextSize = 14
			lbl.TextWrapped = true
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = COLORS.TextMuted
			lbl.Text = emptyText
			lbl.Parent = emptyBox
			return
		end

		for idx, item in entries do
			local matDef = BackpackConfig.GetMaterialDef(item.Id)
			local matName = if matDef then matDef.DisplayName else item.Id
			local originHint = if matDef and matDef.OriginHint then matDef.OriginHint else "Scout South Jakarta caches or harvest monster components."
			local have = latestLocker[item.Id] or 0
			local ok = have >= item.Need
			local isExpanded = expandedHintMatId == item.Id

			local rowWrap = Instance.new("Frame")
			rowWrap.Name = "MatWrap_" .. item.Id
			rowWrap.LayoutOrder = idx + 1
			rowWrap.Size = UDim2.new(1, 0, 0, 0)
			rowWrap.AutomaticSize = Enum.AutomaticSize.Y
			rowWrap.BackgroundTransparency = 1
			rowWrap.Parent = parent

			local wrapList = Instance.new("UIListLayout")
			wrapList.FillDirection = Enum.FillDirection.Vertical
			wrapList.SortOrder = Enum.SortOrder.LayoutOrder
			wrapList.Padding = UDim.new(0, 4)
			wrapList.Parent = rowWrap

			local rowBtn = Instance.new("TextButton")
			rowBtn.LayoutOrder = 1
			rowBtn.Size = UDim2.new(1, 0, 0, 48)
			rowBtn.BackgroundColor3 = COLORS.Surface
			rowBtn.BorderSizePixel = 0
			rowBtn.AutoButtonColor = true
			rowBtn.Text = ""
			rowBtn.Parent = rowWrap
			ShdUiTheme.AddCorner(rowBtn, 5)
			ShdUiTheme.AddStroke(rowBtn, if ok then accentColor else COLORS.CriticalRed, 1.2, if ok then 0.35 else 0.15)

			local sideStripe = Instance.new("Frame")
			sideStripe.Size = UDim2.new(0, 4, 1, -8)
			sideStripe.Position = UDim2.fromOffset(3, 4)
			sideStripe.BackgroundColor3 = if ok then accentColor else COLORS.CriticalRed
			sideStripe.BorderSizePixel = 0
			sideStripe.Parent = rowBtn
			ShdUiTheme.AddCorner(sideStripe, 2)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -118, 1, 0)
			nameLbl.Position = UDim2.fromOffset(14, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = FONTS.Bold
			nameLbl.TextSize = 14
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextColor3 = COLORS.TextPrimary
			nameLbl.Text = matName
			nameLbl.Parent = rowBtn

			local qtyLbl = Instance.new("TextLabel")
			qtyLbl.Size = UDim2.fromOffset(96, 48)
			qtyLbl.Position = UDim2.new(1, -104, 0, 0)
			qtyLbl.BackgroundTransparency = 1
			qtyLbl.Font = FONTS.Bold
			qtyLbl.TextSize = 14
			qtyLbl.TextXAlignment = Enum.TextXAlignment.Right
			qtyLbl.TextColor3 = if ok then COLORS.SafeEmerald else COLORS.CriticalRed
			qtyLbl.Text = string.format("%d / %d %s", have, item.Need, if ok then "OK" else "LOW")
			qtyLbl.Parent = rowBtn

			rowBtn.Activated:Connect(function()
				playUiClickSfx(1.25, 0.16)
				expandedHintMatId = if expandedHintMatId == item.Id then nil else item.Id
				renderWorkbench()
			end)

			if isExpanded then
				local hintBox = Instance.new("Frame")
				hintBox.LayoutOrder = 2
				hintBox.Size = UDim2.new(1, 0, 0, 0)
				hintBox.AutomaticSize = Enum.AutomaticSize.Y
				hintBox.BackgroundColor3 = COLORS.Obsidian
				hintBox.BorderSizePixel = 0
				hintBox.Parent = rowWrap
				ShdUiTheme.AddCorner(hintBox, 5)
				ShdUiTheme.AddStroke(hintBox, accentColor, 1, 0.35)

				local pad = Instance.new("UIPadding")
				pad.PaddingTop = UDim.new(0, 8)
				pad.PaddingBottom = UDim.new(0, 8)
				pad.PaddingLeft = UDim.new(0, 10)
				pad.PaddingRight = UDim.new(0, 10)
				pad.Parent = hintBox

				local hintTxt = Instance.new("TextLabel")
				hintTxt.Size = UDim2.new(1, 0, 0, 0)
				hintTxt.AutomaticSize = Enum.AutomaticSize.Y
				hintTxt.BackgroundTransparency = 1
				hintTxt.Font = FONTS.Body
				hintTxt.TextSize = 13
				hintTxt.TextWrapped = true
				hintTxt.TextXAlignment = Enum.TextXAlignment.Left
				hintTxt.TextColor3 = COLORS.TextSecondary
				hintTxt.Text = "Where to find: " .. originHint
				hintTxt.Parent = hintBox
			end
		end
	end

	renderWorkbench = function()
		if not workbenchOpen then
			return
		end
		cancelHoldForge()

		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local isCompact = vp.X < 780 or vp.Y < 560

		local targetW = math.clamp(vp.X - 28, 340, 980)
		local targetH = math.clamp(vp.Y - 40, 320, 590)
		mainCard.Size = UDim2.fromOffset(targetW, targetH)
		subBlock.Visible = not isCompact

		-- Rebuild Category Tabs
		for _, child in tabStrip:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end

		if isCompact then
			headerBar.Size = UDim2.new(1, -24, 0, 96)
			titleBlock.Size = UDim2.new(1, -112, 0, 44)
			tabStrip.AnchorPoint = Vector2.new(0, 0)
			tabStrip.Position = UDim2.fromOffset(0, 48)
			tabStrip.Size = UDim2.new(1, 0, 0, 44)
			tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			bodyScroll.Position = UDim2.fromOffset(12, 110)
			bodyScroll.Size = UDim2.new(1, -24, 1, -120)
		else
			headerBar.Size = UDim2.new(1, -28, 0, 58)
			titleBlock.Size = UDim2.new(0.40, 0, 0, 30)
			tabStrip.AnchorPoint = Vector2.new(1, 0)
			tabStrip.Position = UDim2.new(1, -112, 0, 4)
			tabStrip.Size = UDim2.fromOffset(490, 44)
			tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
			bodyScroll.Position = UDim2.fromOffset(14, 74)
			bodyScroll.Size = UDim2.new(1, -28, 1, -86)
		end

		local tabIds: { string } = {}
		for _, catId in WorkbenchConfig.CategoriesOrder do
			table.insert(tabIds, catId)
		end
		table.insert(tabIds, "upgrades")

		for idx, catId in tabIds do
			local isAct = catId == activeCategory
			local tBtn = Instance.new("TextButton")
			tBtn.LayoutOrder = idx
			tBtn.Size = if isCompact then UDim2.new(0.24, 0, 0, 44) else UDim2.fromOffset(118, 44)
			tBtn.BackgroundColor3 = if isAct then COLORS.SignalOrange else COLORS.Surface
			tBtn.BorderSizePixel = 0
			tBtn.Font = FONTS.Bold
			tBtn.TextSize = if isCompact then 12 else 13
			tBtn.TextColor3 = if isAct then COLORS.OrangeInk else COLORS.TextPrimary
			tBtn.Text = if catId == "upgrades"
				then "[4] UPGRADES"
				else ((WorkbenchConfig.CategoryLabels :: { [string]: string })[catId] or catId)
			tBtn.Parent = tabStrip
			ShdUiTheme.AddCorner(tBtn, 5)
			if not isAct then
				ShdUiTheme.AddStroke(tBtn, COLORS.Hairline, 1, 0.3)
			end
			tBtn.Activated:Connect(function()
				if activeCategory == catId then
					return
				end
				playUiClickSfx(1.3, 0.18)
				activeCategory = catId
				expandedHintMatId = nil
				if catId ~= "upgrades" then
					for _, rId in WorkbenchConfig.RecipesOrder do
						local r = WorkbenchConfig.GetRecipe(rId)
						if r and r.Category == catId then
							selectedRecipeId = r.Id
							break
						end
					end
				end
				renderWorkbench()
			end)
		end

		-- Clear body
		for _, child in bodyScroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end

		if activeCategory == "upgrades" then
			local orderedWeapons = { "ScrapCleaverBlade", "BlockPistol", "BlockShotgun", "BlockSMG", "FrontierRifle", "HeavySniper" }
			local cardIdx = 0
			for _, wId in orderedWeapons do
				if not latestOwnedWeapons[wId] then
					continue
				end
				cardIdx += 1
				local wEntry = BackpackConfig.GetWeaponEntry(wId)
				local curTier = math.clamp(math.floor(latestUpgrades[wId] or 0), 0, WorkbenchConfig.MaxWeaponUpgradeTier)
				local nextTier = curTier + 1
				local nextDef = if nextTier <= WorkbenchConfig.MaxWeaponUpgradeTier then WorkbenchConfig.GetWeaponUpgradeTier(nextTier) else nil

				local canAfford = nextDef ~= nil
				local costParts: { string } = {}
				if nextDef then
					for _, matId in BackpackConfig.MaterialsOrder do
						local need = nextDef.Costs[matId]
						if need and need > 0 then
							local have = latestLocker[matId] or 0
							if have < need then
								canAfford = false
							end
							local mDef = BackpackConfig.GetMaterialDef(matId)
							local mName = if mDef then mDef.DisplayName else matId
							table.insert(costParts, string.format("%s %d/%d", mName, have, need))
						end
					end
				end

				local card = Instance.new("Frame")
				card.LayoutOrder = cardIdx
				card.Size = UDim2.new(1, 0, 0, if isCompact then 138 else 104)
				card.BackgroundColor3 = COLORS.SmokeGlass
				card.BorderSizePixel = 0
				card.Parent = bodyScroll
				ShdUiTheme.AddCorner(card, 6)
				ShdUiTheme.AddStroke(card, if canAfford then COLORS.SignalOrange else COLORS.Hairline, 1.2, 0.25)

				local titleLbl = Instance.new("TextLabel")
				titleLbl.Position = UDim2.fromOffset(14, 10)
				titleLbl.Size = UDim2.new(1, -210, 0, 24)
				titleLbl.BackgroundTransparency = 1
				titleLbl.Font = FONTS.Bold
				titleLbl.TextSize = 16
				titleLbl.TextXAlignment = Enum.TextXAlignment.Left
				titleLbl.TextColor3 = COLORS.TextPrimary
				titleLbl.Text = string.format("%s  [Tier %d / %d]", if wEntry then wEntry.DisplayName else wId, curTier, WorkbenchConfig.MaxWeaponUpgradeTier)
				titleLbl.Parent = card

				local infoLbl = Instance.new("TextLabel")
				infoLbl.Position = UDim2.fromOffset(14, 36)
				infoLbl.Size = UDim2.new(1, -210, 0, 22)
				infoLbl.BackgroundTransparency = 1
				infoLbl.Font = FONTS.Body
				infoLbl.TextSize = 14
				infoLbl.TextXAlignment = Enum.TextXAlignment.Left
				infoLbl.TextColor3 = if nextDef then COLORS.PostureCyan else COLORS.SafeEmerald
				infoLbl.Text = if nextDef then nextDef.Summary else "Maximum Upgrade Reached (+38% Dmg, +55% Tear, +36 Pierce)"
				infoLbl.Parent = card

				local costLbl = Instance.new("TextLabel")
				costLbl.Position = UDim2.fromOffset(14, 60)
				costLbl.Size = UDim2.new(1, -210, 0, 34)
				costLbl.BackgroundTransparency = 1
				costLbl.Font = FONTS.Body
				costLbl.TextSize = 13
				costLbl.TextWrapped = true
				costLbl.TextXAlignment = Enum.TextXAlignment.Left
				costLbl.TextColor3 = if canAfford then COLORS.TextPrimary else COLORS.TextMuted
				costLbl.Text = if #costParts > 0 then ("Cost: " .. table.concat(costParts, " | ")) else "No further upgrades available."
				costLbl.Parent = card

				local upgBtn = Instance.new("TextButton")
				upgBtn.AnchorPoint = Vector2.new(1, 0.5)
				upgBtn.Position = if isCompact then UDim2.new(1, -12, 1, -28) else UDim2.new(1, -14, 0.5, 0)
				upgBtn.Size = UDim2.fromOffset(180, 44)
				upgBtn.BackgroundColor3 = if canAfford then COLORS.SignalOrange else COLORS.Surface
				upgBtn.BorderSizePixel = 0
				upgBtn.Font = FONTS.Bold
				upgBtn.TextSize = 14
				upgBtn.TextColor3 = if canAfford then COLORS.OrangeInk else COLORS.TextMuted
				upgBtn.Text = if not nextDef then "Max Tier" elseif canAfford then ("Upgrade to Tier " .. tostring(nextTier)) else "Missing Materials"
				upgBtn.Active = canAfford
				upgBtn.Parent = card
				ShdUiTheme.AddCorner(upgBtn, 5)
				if canAfford then
					upgBtn.Activated:Connect(function()
						playUiClickSfx(1.38, 0.25)
						workbenchAction:FireServer("UpgradeWeapon", wId)
					end)
				end
			end
			return
		end

		local catRecipes: { WorkbenchRecipeDef } = {}
		local activeRecipe: WorkbenchRecipeDef? = nil
		for _, rId in WorkbenchConfig.RecipesOrder do
			local r = WorkbenchConfig.GetRecipe(rId)
			if r and r.Category == activeCategory then
				table.insert(catRecipes, r)
				if r.Id == selectedRecipeId then
					activeRecipe = r
				end
			end
		end
		if not activeRecipe and #catRecipes > 0 then
			activeRecipe = catRecipes[1]
			selectedRecipeId = catRecipes[1].Id
		end
		if not activeRecipe then
			return
		end
		local sel = activeRecipe :: WorkbenchRecipeDef
		local stockTxt, statusTxt, canCraftNow, statusColor = getRecipeStockAndStatus(sel)

		local cityCosts: { { Id: string, Need: number } } = {}
		local bioCosts: { { Id: string, Need: number } } = {}
		for _, matId in BackpackConfig.MaterialsOrder do
			local need = sel.Costs[matId]
			if need and need > 0 then
				local def = BackpackConfig.GetMaterialDef(matId)
				if def and def.OriginKind == "City" then
					table.insert(cityCosts, { Id = matId, Need = need })
				else
					table.insert(bioCosts, { Id = matId, Need = need })
				end
			end
		end

		-- Centerpiece Hybrid Schematic Stage
		local stageFrame = Instance.new("Frame")
		stageFrame.Name = "HybridSchematicStage"
		stageFrame.LayoutOrder = 1
		stageFrame.Size = UDim2.new(1, 0, 0, 0)
		stageFrame.AutomaticSize = Enum.AutomaticSize.Y
		stageFrame.BackgroundColor3 = COLORS.SmokeGlass
		stageFrame.BorderSizePixel = 0
		stageFrame.Parent = bodyScroll
		ShdUiTheme.AddCorner(stageFrame, 6)
		ShdUiTheme.AddStroke(stageFrame, COLORS.Hairline, 1.2, 0.25)

		local stagePad = Instance.new("UIPadding")
		stagePad.PaddingTop = UDim.new(0, 12)
		stagePad.PaddingBottom = UDim.new(0, 12)
		stagePad.PaddingLeft = UDim.new(0, 12)
		stagePad.PaddingRight = UDim.new(0, 12)
		stagePad.Parent = stageFrame

		local stageLayout = Instance.new("UIListLayout")
		stageLayout.FillDirection = if isCompact then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		stageLayout.SortOrder = Enum.SortOrder.LayoutOrder
		stageLayout.Padding = UDim.new(0, 12)
		stageLayout.Parent = stageFrame

		-- Left Column: City Mechanical Salvage
		local leftCol = Instance.new("Frame")
		leftCol.LayoutOrder = 1
		leftCol.Size = if isCompact then UDim2.new(1, 0, 0, 0) else UDim2.new(0.35, -8, 0, 0)
		leftCol.AutomaticSize = Enum.AutomaticSize.Y
		leftCol.BackgroundTransparency = 1
		leftCol.Parent = stageFrame

		local leftList = Instance.new("UIListLayout")
		leftList.FillDirection = Enum.FillDirection.Vertical
		leftList.SortOrder = Enum.SortOrder.LayoutOrder
		leftList.Padding = UDim.new(0, 8)
		leftList.Parent = leftCol

		local leftHdr = Instance.new("TextLabel")
		leftHdr.LayoutOrder = 1
		leftHdr.Size = UDim2.new(1, 0, 0, 22)
		leftHdr.BackgroundTransparency = 1
		leftHdr.Font = FONTS.Bold
		leftHdr.TextSize = 14
		leftHdr.TextXAlignment = Enum.TextXAlignment.Left
		leftHdr.TextColor3 = COLORS.PostureCyan
		leftHdr.Text = "City Mechanical Salvage (Tap for Guide)"
		leftHdr.Parent = leftCol

		buildMaterialRows(leftCol, cityCosts, COLORS.PostureCyan, "No urban mechanical parts needed for this blueprint.")

		-- Center Forge Core (with Option C Hold-to-Forge 0.9s vs Instant Tap)
		local centerCol = Instance.new("Frame")
		centerCol.LayoutOrder = if isCompact then 3 else 2
		centerCol.Size = if isCompact then UDim2.new(1, 0, 0, 0) else UDim2.new(0.30, -8, 0, 0)
		centerCol.AutomaticSize = Enum.AutomaticSize.Y
		centerCol.BackgroundColor3 = COLORS.Surface
		centerCol.BorderSizePixel = 0
		centerCol.Parent = stageFrame
		ShdUiTheme.AddCorner(centerCol, 6)
		ShdUiTheme.AddStroke(centerCol, if canCraftNow then COLORS.SignalOrange else COLORS.Hairline, if canCraftNow then 1.8 else 1.2, 0.1)

		local cPad = Instance.new("UIPadding")
		cPad.PaddingTop = UDim.new(0, 12)
		cPad.PaddingBottom = UDim.new(0, 12)
		cPad.PaddingLeft = UDim.new(0, 12)
		cPad.PaddingRight = UDim.new(0, 12)
		cPad.Parent = centerCol

		local cList = Instance.new("UIListLayout")
		cList.FillDirection = Enum.FillDirection.Vertical
		cList.SortOrder = Enum.SortOrder.LayoutOrder
		cList.Padding = UDim.new(0, 8)
		cList.Parent = centerCol

		local outBadge = Instance.new("TextLabel")
		outBadge.LayoutOrder = 1
		outBadge.Size = UDim2.new(1, 0, 0, 22)
		outBadge.BackgroundColor3 = if sel.PermanentHoldForge then COLORS.OrangeDim else COLORS.CyanBg
		outBadge.BorderSizePixel = 0
		outBadge.Font = FONTS.Bold
		outBadge.TextSize = 12
		outBadge.TextColor3 = if sel.PermanentHoldForge then COLORS.OrangeGlow else COLORS.PostureCyan
		outBadge.Text = sel.OutputLabel
		outBadge.Parent = centerCol
		ShdUiTheme.AddCorner(outBadge, 4)

		local itemTitle = Instance.new("TextLabel")
		itemTitle.LayoutOrder = 2
		itemTitle.Size = UDim2.new(1, 0, 0, 0)
		itemTitle.AutomaticSize = Enum.AutomaticSize.Y
		itemTitle.BackgroundTransparency = 1
		itemTitle.Font = FONTS.Heavy
		itemTitle.TextSize = 20
		itemTitle.TextWrapped = true
		itemTitle.TextXAlignment = Enum.TextXAlignment.Left
		itemTitle.TextColor3 = COLORS.TextPrimary
		itemTitle.Text = sel.DisplayName
		itemTitle.Parent = centerCol

		local stockBox = Instance.new("Frame")
		stockBox.LayoutOrder = 3
		stockBox.Size = UDim2.new(1, 0, 0, 32)
		stockBox.BackgroundColor3 = COLORS.Obsidian
		stockBox.BorderSizePixel = 0
		stockBox.Parent = centerCol
		ShdUiTheme.AddCorner(stockBox, 4)

		local stockLeft = Instance.new("TextLabel")
		stockLeft.Size = UDim2.new(0.5, -8, 1, 0)
		stockLeft.Position = UDim2.fromOffset(8, 0)
		stockLeft.BackgroundTransparency = 1
		stockLeft.Font = FONTS.Body
		stockLeft.TextSize = 13
		stockLeft.TextXAlignment = Enum.TextXAlignment.Left
		stockLeft.TextColor3 = COLORS.TextMuted
		stockLeft.Text = "Current Stock"
		stockLeft.Parent = stockBox

		local stockRight = Instance.new("TextLabel")
		stockRight.Size = UDim2.new(0.5, -8, 1, 0)
		stockRight.Position = UDim2.new(0.5, 0, 0, 0)
		stockRight.BackgroundTransparency = 1
		stockRight.Font = FONTS.Bold
		stockRight.TextSize = 14
		stockRight.TextXAlignment = Enum.TextXAlignment.Right
		stockRight.TextColor3 = COLORS.TextPrimary
		stockRight.Text = stockTxt
		stockRight.Parent = stockBox

		local descLbl = Instance.new("TextLabel")
		descLbl.LayoutOrder = 4
		descLbl.Size = UDim2.new(1, 0, 0, 0)
		descLbl.AutomaticSize = Enum.AutomaticSize.Y
		descLbl.BackgroundTransparency = 1
		descLbl.Font = FONTS.Body
		descLbl.TextSize = 14
		descLbl.TextWrapped = true
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = COLORS.TextSecondary
		descLbl.Text = sel.Summary
		descLbl.Parent = centerCol

		local actionBtn = Instance.new("TextButton")
		actionBtn.Name = "PrimaryForgeActionBtn"
		actionBtn.LayoutOrder = 5
		actionBtn.Size = UDim2.new(1, 0, 0, 48)
		actionBtn.BackgroundColor3 = if not canCraftNow
			then COLORS.SurfaceAlt
			elseif sel.PermanentHoldForge then COLORS.OrangeDim
			else COLORS.SignalOrange
		actionBtn.BorderSizePixel = 0
		actionBtn.AutoButtonColor = false
		actionBtn.ClipsDescendants = true
		actionBtn.Text = ""
		actionBtn.Parent = centerCol
		ShdUiTheme.AddCorner(actionBtn, 5)
		ShdUiTheme.AddStroke(actionBtn, if canCraftNow then COLORS.SignalOrange else COLORS.Hairline, 1.4, 0.1)

		local btnScale = Instance.new("UIScale")
		btnScale.Scale = 1.0
		btnScale.Parent = actionBtn
		holdBtnScaleRef = btnScale

		local holdFill = Instance.new("Frame")
		holdFill.Name = "HoldSweepFill"
		holdFill.Size = UDim2.fromScale(0, 1)
		holdFill.BackgroundColor3 = COLORS.SignalOrange
		holdFill.BorderSizePixel = 0
		holdFill.Visible = canCraftNow and sel.PermanentHoldForge
		holdFill.Parent = actionBtn
		holdFillRef = holdFill

		local btnLabel = Instance.new("TextLabel")
		btnLabel.Size = UDim2.new(1, -16, 1, 0)
		btnLabel.Position = UDim2.fromOffset(8, 0)
		btnLabel.ZIndex = 2
		btnLabel.BackgroundTransparency = 1
		btnLabel.Font = FONTS.Bold
		btnLabel.TextSize = 14
		btnLabel.TextWrapped = true
		btnLabel.TextColor3 = if not canCraftNow
			then COLORS.TextMuted
			elseif sel.PermanentHoldForge then COLORS.TextPrimary
			else COLORS.OrangeInk
		btnLabel.Text = if not canCraftNow
			then statusTxt
			elseif sel.PermanentHoldForge then ("Hold 0.9s to Forge " .. sel.DisplayName)
			else ("Craft " .. sel.OutputLabel)
		btnLabel.Parent = actionBtn

		if canCraftNow then
			if sel.PermanentHoldForge then
				actionBtn.InputBegan:Connect(function(input: InputObject)
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						cancelHoldForge()
						holdToken += 1
						local myToken = holdToken
						playUiClickSfx(0.92, 0.20)
						TweenService:Create(
							btnScale,
							TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
							{ Scale = 0.98 }
						):Play()
						local tw = TweenService:Create(
							holdFill,
							TweenInfo.new(WorkbenchConfig.HoldToForgeDurationSec, Enum.EasingStyle.Linear),
							{ Size = UDim2.fromScale(1, 1) }
						)
						holdTween = tw
						tw:Play()
						task.delay(WorkbenchConfig.HoldToForgeDurationSec, function()
							if holdToken == myToken and workbenchOpen then
								playUiClickSfx(1.45, 0.30)
								workbenchAction:FireServer("Craft", sel.Id)
							end
						end)
					end
				end)
				actionBtn.InputEnded:Connect(function(input: InputObject)
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						cancelHoldForge()
					end
				end)
			else
				actionBtn.Activated:Connect(function()
					TweenService:Create(
						btnScale,
						TweenInfo.new(0.10, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
						{ Scale = 0.97 }
					):Play()
					task.delay(0.10, function()
						if btnScale.Parent then
							TweenService:Create(
								btnScale,
								TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
								{ Scale = 1.0 }
							):Play()
						end
					end)
					playUiClickSfx(1.35, 0.24)
					workbenchAction:FireServer("Craft", sel.Id)
				end)
			end
		end

		-- Right Column: Monster Clean-Tear Organs
		local rightCol = Instance.new("Frame")
		rightCol.LayoutOrder = if isCompact then 2 else 3
		rightCol.Size = if isCompact then UDim2.new(1, 0, 0, 0) else UDim2.new(0.35, -8, 0, 0)
		rightCol.AutomaticSize = Enum.AutomaticSize.Y
		rightCol.BackgroundTransparency = 1
		rightCol.Parent = stageFrame

		local rightList = Instance.new("UIListLayout")
		rightList.FillDirection = Enum.FillDirection.Vertical
		rightList.SortOrder = Enum.SortOrder.LayoutOrder
		rightList.Padding = UDim.new(0, 8)
		rightList.Parent = rightCol

		local rightHdr = Instance.new("TextLabel")
		rightHdr.LayoutOrder = 1
		rightHdr.Size = UDim2.new(1, 0, 0, 22)
		rightHdr.BackgroundTransparency = 1
		rightHdr.Font = FONTS.Bold
		rightHdr.TextSize = 14
		rightHdr.TextXAlignment = Enum.TextXAlignment.Left
		rightHdr.TextColor3 = COLORS.AcidLime
		rightHdr.Text = "Monster Clean-Tear Organs (Melee)"
		rightHdr.Parent = rightCol

		buildMaterialRows(rightCol, bioCosts, COLORS.AcidLime, "Standard ammunition pack uses pure mechanical salvage.")

		-- Bottom Schematic Recipe Rail
		local railFrame = Instance.new("Frame")
		railFrame.Name = "BlueprintRail"
		railFrame.LayoutOrder = 2
		railFrame.Size = UDim2.new(1, 0, 0, 0)
		railFrame.AutomaticSize = Enum.AutomaticSize.Y
		railFrame.BackgroundTransparency = 1
		railFrame.Parent = bodyScroll

		local railGrid = Instance.new("UIGridLayout")
		railGrid.CellSize = if isCompact then UDim2.new(1, 0, 0, 66) else UDim2.new(0.325, 0, 0, 72)
		railGrid.CellPadding = UDim2.fromOffset(8, 8)
		railGrid.SortOrder = Enum.SortOrder.LayoutOrder
		railGrid.Parent = railFrame

		for idx, r in catRecipes do
			local rStock, rStatus, _, rTone = getRecipeStockAndStatus(r)
			local isSel = r.Id == sel.Id

			local cardBtn = Instance.new("TextButton")
			cardBtn.Name = "RecipeCard_" .. r.Id
			cardBtn.LayoutOrder = idx
			cardBtn.BackgroundColor3 = if isSel then COLORS.SurfaceAlt else COLORS.SmokeGlass
			cardBtn.BorderSizePixel = 0
			cardBtn.AutoButtonColor = true
			cardBtn.Text = ""
			cardBtn.Parent = railFrame
			ShdUiTheme.AddCorner(cardBtn, 5)
			ShdUiTheme.AddStroke(cardBtn, if isSel then COLORS.SignalOrange else COLORS.Hairline, if isSel then 1.8 else 1.1, 0.15)

			local rTitle = Instance.new("TextLabel")
			rTitle.Size = UDim2.new(1, -104, 0, 24)
			rTitle.Position = UDim2.fromOffset(10, 6)
			rTitle.BackgroundTransparency = 1
			rTitle.Font = FONTS.Bold
			rTitle.TextSize = 14
			rTitle.TextXAlignment = Enum.TextXAlignment.Left
			rTitle.TextColor3 = COLORS.TextPrimary
			rTitle.Text = r.DisplayName
			rTitle.Parent = cardBtn

			local rStat = Instance.new("TextLabel")
			rStat.Size = UDim2.fromOffset(88, 22)
			rStat.Position = UDim2.new(1, -96, 0, 7)
			rStat.BackgroundTransparency = 1
			rStat.Font = FONTS.Bold
			rStat.TextSize = 12
			rStat.TextXAlignment = Enum.TextXAlignment.Right
			rStat.TextColor3 = rTone
			rStat.Text = rStatus
			rStat.Parent = cardBtn

			local rRole = Instance.new("TextLabel")
			rRole.Size = UDim2.new(1, -86, 0, 20)
			rRole.Position = UDim2.fromOffset(10, 36)
			rRole.BackgroundTransparency = 1
			rRole.Font = FONTS.Body
			rRole.TextSize = 12
			rRole.TextXAlignment = Enum.TextXAlignment.Left
			rRole.TextColor3 = COLORS.TextMuted
			rRole.Text = r.RoleTag
			rRole.Parent = cardBtn

			local rQty = Instance.new("TextLabel")
			rQty.Size = UDim2.fromOffset(72, 20)
			rQty.Position = UDim2.new(1, -80, 0, 36)
			rQty.BackgroundTransparency = 1
			rQty.Font = FONTS.Mono
			rQty.TextSize = 12
			rQty.TextXAlignment = Enum.TextXAlignment.Right
			rQty.TextColor3 = COLORS.TextSecondary
			rQty.Text = rStock
			rQty.Parent = cardBtn

			cardBtn.Activated:Connect(function()
				if selectedRecipeId == r.Id then
					return
				end
				playUiClickSfx(1.2, 0.16)
				selectedRecipeId = r.Id
				expandedHintMatId = nil
				renderWorkbench()
			end)
		end
	end

	-- =========================================================================
	-- 4. REMOTE, ATTRIBUTE & INPUT CONNECTIONS
	-- =========================================================================
	backpackSync.OnClientEvent:Connect(function(rawSnap: unknown)
		if typeof(rawSnap) ~= "table" then
			return
		end
		local snap = rawSnap :: BackpackSnapshot
		if typeof(snap.MonsterLoot) == "table" then
			latestLocker = table.clone(snap.MonsterLoot)
		end
		if typeof(snap.OwnedWeapons) == "table" then
			latestOwnedWeapons = table.clone(snap.OwnedWeapons)
		end
		if typeof(snap.WeaponUpgrades) == "table" then
			latestUpgrades = table.clone(snap.WeaponUpgrades)
		end
		if workbenchOpen then
			renderWorkbench()
		end
	end)

	workbenchSync.OnClientEvent:Connect(function(kind: unknown, arg1: unknown)
		if kind == "OpenWorkbench" then
			activeBenchPart = if typeof(arg1) == "Instance" and arg1:IsA("BasePart") then arg1 else nil
			workbenchOpen = true
			openedAtClock = os.clock()
			benchGui.Enabled = true
			backpackAction:FireServer("RequestSync")
			renderWorkbench()
		elseif kind == "CraftSuccess" then
			if workbenchOpen then
				renderWorkbench()
			end
		end
	end)

	throwableEvent.OnClientEvent:Connect(function(kind: unknown, arg1: unknown, arg2: unknown, arg3: unknown)
		if kind == "ThrowArc" and typeof(arg1) == "Vector3" and typeof(arg2) == "Vector3" and typeof(arg3) == "string" then
			local tKind: ThrowableKind = if arg3 == "AcidVial" then "AcidVial" else "DecoyCan"
			spawnVisualProjectileArc(arg1, arg2, tKind)
		elseif kind == "DecoyImpact" and typeof(arg1) == "Vector3" then
			spawnImpactRing(arg1, ECHO_AMBER, 16.0, 0.75)
			playWorldImpactSfx(arg1, "rbxasset://sounds/impact_explosion_03.mp3", 2.1, 0.45)
		elseif kind == "AcidImpact" and typeof(arg1) == "Vector3" then
			spawnImpactRing(arg1, COLORS.AcidLime, WorkbenchConfig.AcidSplashRadiusStuds, 0.85)
			playWorldImpactSfx(arg1, "rbxasset://sounds/glassbreak.wav", 1.1, 0.55)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if workbenchOpen then
			-- Instant 0ms keyboard tab navigation inside Workbench (emil-design-eng rule)
			if input.KeyCode == Enum.KeyCode.Backspace then
				closeWorkbench()
				return
			elseif input.KeyCode == Enum.KeyCode.E and (os.clock() - openedAtClock) > 0.40 then
				closeWorkbench()
				return
			elseif input.KeyCode == Enum.KeyCode.One then
				activeCategory = "weapons"
				expandedHintMatId = nil
				renderWorkbench()
				return
			elseif input.KeyCode == Enum.KeyCode.Two then
				activeCategory = "ammo"
				expandedHintMatId = nil
				renderWorkbench()
				return
			elseif input.KeyCode == Enum.KeyCode.Three then
				activeCategory = "gadgets"
				expandedHintMatId = nil
				renderWorkbench()
				return
			elseif input.KeyCode == Enum.KeyCode.Four then
				activeCategory = "upgrades"
				expandedHintMatId = nil
				renderWorkbench()
				return
			end
			return
		end

		if gameProcessed then
			return
		end
		if isOtherModalOpen(playerGui) then
			return
		end

		if input.KeyCode == Enum.KeyCode.C then
			triggerSalvageFocusEcho()
		elseif input.KeyCode == Enum.KeyCode.Four then
			triggerThrowFromClient()
		elseif input.KeyCode == Enum.KeyCode.Five then
			triggerCycleThrowable()
		end
	end)

	for _, attrName in {
		ATTR.UnsecuredSalvageCount,
		ATTR.SuppressorShots,
		ATTR.ThrowableDecoyCount,
		ATTR.ThrowableAcidCount,
		ATTR.ActiveThrowableKind,
		ATTR.ReserveAmmoLight,
		ATTR.ReserveAmmoShell,
		ATTR.ReserveAmmoHeavy,
		ATTR.ReserveAmmoAntiMateriel,
		ATTR.MedicalMedkitCount,
	} do
		localPlayer:GetAttributeChangedSignal(attrName):Connect(function()
			refreshGadgetHud()
			if workbenchOpen then
				renderWorkbench()
			end
		end)
	end

	local function bindChar(char: Model)
		char:GetAttributeChangedSignal(ATTR.SprintGearClank):Connect(refreshGadgetHud)
		refreshGadgetHud()
	end
	if localPlayer.Character then
		bindChar(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(function(char: Model)
		closeWorkbench()
		bindChar(char)
	end)

	RunService.RenderStepped:Connect(function()
		local aiming = localPlayer:GetAttribute("ShdIsAiming") == true
			or localPlayer:GetAttribute("ShdScopeZoomActive") == true
		local otherModal = isOtherModalOpen(playerGui)
		hudGui.Enabled = (not workbenchOpen) and (not aiming) and (not otherModal)

		if workbenchOpen then
			if otherModal then
				closeWorkbench()
				return
			end
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not hrp or not hrp:IsA("BasePart") then
				closeWorkbench()
				return
			end
			if activeBenchPart and activeBenchPart.Parent then
				if (activeBenchPart.Position - hrp.Position).Magnitude > (WorkbenchConfig.WorkbenchInteractRangeStuds + 2.5) then
					closeWorkbench()
				end
			end
		end
	end)

	refreshGadgetHud()
	task.delay(0.8, function()
		backpackAction:FireServer("RequestSync")
	end)
end

return WorkbenchClient
