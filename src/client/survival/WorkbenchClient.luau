--!strict

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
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
local ShdWeapon3dStage = require(SurvivalUiFolder:WaitForChild("ShdWeapon3dStage"))

type BackpackSnapshot = SurvivalTypes.BackpackSnapshot
type RecipeCategory = WorkbenchConfig.RecipeCategory
type ThrowableKind = WorkbenchConfig.ThrowableKind
type WorkbenchRecipeDef = WorkbenchConfig.WorkbenchRecipeDef

local ATTR = SurvivalTypes.Attributes
local COLORS = ShdUiTheme.Colors
local FONTS = ShdUiTheme.Fonts

local ECHO_AMBER = Color3.fromRGB(255, 178, 44)
local ECHO_AMBER_BRIGHT = Color3.fromRGB(255, 224, 138)
local GRAVITY_Y = -64.0
local SHOCK_COLOR = Color3.fromRGB(80, 190, 255)

local function toKind(raw: unknown): ThrowableKind
	return if raw == "AcidVial" then "AcidVial" elseif raw == "ShockBomb" then "ShockBomb" else "DecoyCan"
end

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
	if kind == "AcidVial" then
		return
	end
	local prop = Instance.new("Part")
	prop.Name = "VisualThrowable_" .. kind
	if kind == "ShockBomb" then
		-- Charged orb for Stormburst Bomb
		prop.Shape = Enum.PartType.Ball
		prop.Size = Vector3.new(0.54, 0.54, 0.54)
		prop.Color = SHOCK_COLOR
		prop.Material = Enum.Material.Neon
	else
		-- Simple cylinder canister (tabung) for Decoy Can
		prop.Shape = Enum.PartType.Cylinder
		prop.Size = Vector3.new(0.68, 0.36, 0.36)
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

local function spawnShockBlast(pos: Vector3)
	local function fx(shape: Enum.PartType, size: Vector3, cf: CFrame, transparency: number): Part
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = cf
		p.Color = SHOCK_COLOR
		p.Material = Enum.Material.Neon
		p.Transparency = transparency
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = Workspace
		return p
	end

	local radius = WorkbenchConfig.ShockRadiusStuds
	local dome = fx(Enum.PartType.Ball, Vector3.one * 2, CFrame.new(pos), 0.2)
	local light = Instance.new("PointLight")
	light.Color = SHOCK_COLOR
	light.Brightness = 8
	light.Range = radius * 2
	light.Parent = dome
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(dome, info, { Size = Vector3.one * radius * 2, Transparency = 1 }):Play()
	TweenService:Create(light, info, { Brightness = 0 }):Play()
	Debris:AddItem(dome, 0.5)
	spawnImpactRing(pos, SHOCK_COLOR, radius, 0.6)

	-- Jagged lightning arcs, re-rolled a few times so they crackle
	task.spawn(function()
		local rng = Random.new()
		for _ = 1, 5 do
			for _ = 1, 9 do
				local from = pos + Vector3.new(0, 1, 0)
				local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.1, 0.8), rng:NextNumber(-1, 1)).Unit
				for _ = 1, 4 do
					local to = from + dir * radius * 0.22 + rng:NextUnitVector() * 1.4
					local seg = fx(Enum.PartType.Block, Vector3.new(0.14, 0.14, (to - from).Magnitude), CFrame.lookAt((from + to) * 0.5, to), 0.05)
					Debris:AddItem(seg, 0.09)
					from = to
				end
			end
			task.wait(0.09)
		end
	end)

	playWorldImpactSfx(pos, "rbxasset://sounds/impact_explosion_03.mp3", 1.5, 0.8)
	playWorldImpactSfx(pos, "rbxasset://sounds/electronicpingshort.wav", 0.4, 0.9)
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
	local latestOwnedMods: { [string]: boolean } = {}
	local latestWeaponMods: { [string]: SurvivalTypes.WeaponModLoadout } = {}

	local workbenchOpen = false
	local openedAtClock = -10.0
	local activeBenchPart: BasePart? = nil
	local activeCategory: string = "special"
	local selectedRecipeId = "Craft_TwinKatanas"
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

	-- PUBG-style Throwable Arm + Over-The-Shoulder POV + Hold-to-Charge Distance + Parabolic Arc
	local throwableArmed = false
	local throwableHolding = false
	local throwCharge = 0.0
	local throwReleaseUntil = 0.0
	local throwAnimWeight = 0.0
	local throwWindupBlend = 0.0

	local THROW_AIM_ACTION = "ShdPubgThrowableAimAction"
	local THROW_GRAVITY_Y = -64.0
	local THROW_CHARGE_DURATION = 1.15
	local TRAJ_SEGMENTS = 32
	local TRAJ_DT = 0.055

	local trajFolder: Folder? = nil
	local trajDashes: { Part } = {}
	local trajRing: Part? = nil
	local trajPip: Part? = nil
	local heldPropModel: Model? = nil
	local heldPropKind: ThrowableKind? = nil

	-- Clean centered SHD Throwable Aim Crosshair
	local throwCrosshairGui = Instance.new("ScreenGui")
	throwCrosshairGui.Name = "ShdThrowableCrosshairHUD"
	throwCrosshairGui.IgnoreGuiInset = true
	throwCrosshairGui.ResetOnSpawn = false
	throwCrosshairGui.DisplayOrder = 22
	throwCrosshairGui.Enabled = false
	throwCrosshairGui.Parent = playerGui

	local chCenter = Instance.new("Frame")
	chCenter.AnchorPoint = Vector2.new(0.5, 0.5)
	chCenter.Position = UDim2.fromScale(0.5, 0.5)
	chCenter.Size = UDim2.fromOffset(40, 40)
	chCenter.BackgroundTransparency = 1
	chCenter.Parent = throwCrosshairGui

	local chTicks: { Frame } = {}
	local tickSpecs = {
		{ Pos = UDim2.new(0.5, 0, 0.5, -11), Size = UDim2.fromOffset(2, 8) },
		{ Pos = UDim2.new(0.5, 0, 0.5, 11), Size = UDim2.fromOffset(2, 8) },
		{ Pos = UDim2.new(0.5, -11, 0.5, 0), Size = UDim2.fromOffset(8, 2) },
		{ Pos = UDim2.new(0.5, 11, 0.5, 0), Size = UDim2.fromOffset(8, 2) },
		{ Pos = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(3, 3) },
	}
	for _, spec in tickSpecs do
		local t = Instance.new("Frame")
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = spec.Pos
		t.Size = spec.Size
		t.BackgroundColor3 = COLORS.SignalOrange
		t.BorderSizePixel = 0
		t.Parent = chCenter
		ShdUiTheme.AddStroke(t, COLORS.Obsidian, 1, 0.15)
		table.insert(chTicks, t)
	end

	local chHint = Instance.new("TextLabel")
	chHint.AnchorPoint = Vector2.new(0.5, 0)
	chHint.Position = UDim2.new(0.5, 0, 0.5, 36)
	chHint.Size = UDim2.fromOffset(280, 18)
	chHint.BackgroundTransparency = 1
	chHint.Font = FONTS.Mono
	chHint.TextSize = 11
	chHint.TextColor3 = COLORS.TextPrimary
	chHint.Text = "HOLD LMB: CHARGE DISTANCE  |  RMB / [G]: CANCEL"
	ShdUiTheme.StyleWorldText(chHint, 0.15)
	chHint.Parent = throwCrosshairGui

	-- Sleek power charge bar directly under crosshair while holding LMB / THROW
	local chBarBg = Instance.new("Frame")
	chBarBg.AnchorPoint = Vector2.new(0.5, 0)
	chBarBg.Position = UDim2.new(0.5, 0, 0.5, 25)
	chBarBg.Size = UDim2.fromOffset(92, 6)
	chBarBg.BackgroundColor3 = COLORS.Obsidian
	chBarBg.BackgroundTransparency = 0.25
	chBarBg.BorderSizePixel = 0
	chBarBg.Visible = false
	chBarBg.Parent = throwCrosshairGui
	ShdUiTheme.AddCorner(chBarBg, 3)
	ShdUiTheme.AddStroke(chBarBg, COLORS.Hairline, 1, 0.35)

	local chBarFill = Instance.new("Frame")
	chBarFill.Size = UDim2.fromScale(0, 1)
	chBarFill.BackgroundColor3 = COLORS.SignalOrange
	chBarFill.BorderSizePixel = 0
	chBarFill.Parent = chBarBg
	ShdUiTheme.AddCorner(chBarFill, 3)

	local function destroyHeldProp()
		if heldPropModel then
			heldPropModel:Destroy()
			heldPropModel = nil
		end
		heldPropKind = nil
	end

	-- Simple geometric held throwable prop: round Ball (Acid Vial) or Cylinder tabung (Decoy Can)
	local function ensureHeldProp(kind: ThrowableKind)
		local char = localPlayer.Character
		local rightHand = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("RightLowerArm")) else nil
		if not char or not rightHand or not rightHand:IsA("BasePart") then
			destroyHeldProp()
			return
		end
		if heldPropModel and heldPropModel.Parent and heldPropKind == kind then
			return
		end
		destroyHeldProp()
		local m = Instance.new("Model")
		m.Name = "ShdHeldThrowableProp"

		local body = Instance.new("Part")
		body.Name = "Body"
		body.CanCollide = false
		body.CanQuery = false
		body.CanTouch = false
		body.CastShadow = false
		body.Massless = true
		body.Anchored = false

		if kind ~= "DecoyCan" then
			body.Shape = Enum.PartType.Ball
			body.Size = Vector3.new(0.54, 0.54, 0.54)
			body.Color = if kind == "ShockBomb" then SHOCK_COLOR else COLORS.AcidLime
			body.Material = Enum.Material.Neon
			body.CFrame = rightHand.CFrame * CFrame.new(0, -0.22, -0.14)
			body.Parent = m

			local cap = Instance.new("Part")
			cap.Name = "Cork"
			cap.Shape = Enum.PartType.Cylinder
			cap.Size = Vector3.new(0.16, 0.22, 0.22)
			cap.Color = Color3.fromRGB(48, 42, 36)
			cap.Material = Enum.Material.SmoothPlastic
			cap.CanCollide = false
			cap.CanQuery = false
			cap.CanTouch = false
			cap.CastShadow = false
			cap.Massless = true
			cap.CFrame = body.CFrame * CFrame.new(0, 0.28, 0) * CFrame.Angles(0, 0, math.rad(90))
			cap.Parent = m
			local cw = Instance.new("WeldConstraint")
			cw.Part0 = body
			cw.Part1 = cap
			cw.Parent = cap
		else
			body.Shape = Enum.PartType.Cylinder
			body.Size = Vector3.new(0.68, 0.36, 0.36)
			body.Color = Color3.fromRGB(76, 84, 96)
			body.Material = Enum.Material.Metal
			body.CFrame = rightHand.CFrame * CFrame.new(0, -0.22, -0.14) * CFrame.Angles(0, 0, math.rad(90))
			body.Parent = m

			local band = Instance.new("Part")
			band.Name = "AccentBand"
			band.Shape = Enum.PartType.Cylinder
			band.Size = Vector3.new(0.14, 0.38, 0.38)
			band.Color = COLORS.SignalOrange
			band.Material = Enum.Material.Neon
			band.CanCollide = false
			band.CanQuery = false
			band.CanTouch = false
			band.CastShadow = false
			band.Massless = true
			band.CFrame = body.CFrame
			band.Parent = m
			local bw = Instance.new("WeldConstraint")
			bw.Part0 = body
			bw.Part1 = band
			bw.Parent = band
		end

		local handWeld = Instance.new("WeldConstraint")
		handWeld.Part0 = rightHand
		handWeld.Part1 = body
		handWeld.Parent = body

		m.Parent = char
		heldPropModel = m
		heldPropKind = kind
	end

	local function computeParabolicAimTarget(root: BasePart): (Vector3, Vector3)
		local startPos = root.Position + Vector3.new(0, 1.35, 0) + root.CFrame.LookVector * 1.2
		local cam = Workspace.CurrentCamera
		local aimDir = if cam then cam.CFrame.LookVector else root.CFrame.LookVector
		-- Clamp downward pitch slightly so throwing straight at your own feet still produces a clean lob
		aimDir = Vector3.new(aimDir.X, math.clamp(aimDir.Y, -0.55, 0.78), aimDir.Z).Unit
		return startPos, aimDir
	end

	local function ensureTrajectoryVisuals()
		if trajFolder and trajFolder.Parent then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "ShdThrowableTrajectoryPreview"
		folder.Parent = Workspace
		trajFolder = folder
		table.clear(trajDashes)

		for i = 1, TRAJ_SEGMENTS do
			local dash = Instance.new("Part")
			dash.Name = "ArcDash_" .. tostring(i)
			dash.Anchored = true
			dash.CanCollide = false
			dash.CanQuery = false
			dash.CanTouch = false
			dash.CastShadow = false
			dash.Material = Enum.Material.Neon
			dash.Color = COLORS.SignalOrange
			dash.Transparency = 1
			dash.Size = Vector3.new(0.14, 0.14, 0.9)
			dash.Parent = folder
			table.insert(trajDashes, dash)
		end

		local ring = Instance.new("Part")
		ring.Name = "LandingRing"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = COLORS.SignalOrange
		ring.Transparency = 1
		ring.Size = Vector3.new(0.08, 6.0, 6.0)
		ring.Parent = folder
		trajRing = ring

		local pip = Instance.new("Part")
		pip.Name = "LandingPip"
		pip.Shape = Enum.PartType.Ball
		pip.Anchored = true
		pip.CanCollide = false
		pip.CanQuery = false
		pip.CanTouch = false
		pip.CastShadow = false
		pip.Material = Enum.Material.Neon
		pip.Color = COLORS.TextPrimary
		pip.Transparency = 1
		pip.Size = Vector3.new(0.55, 0.55, 0.55)
		pip.Parent = folder
		trajPip = pip
	end

	local function hideTrajectoryVisuals()
		for _, dash in trajDashes do
			if dash.Parent then
				dash.Transparency = 1
			end
		end
		if trajRing and trajRing.Parent then
			trajRing.Transparency = 1
		end
		if trajPip and trajPip.Parent then
			trajPip.Transparency = 1
		end
	end

	local refreshGadgetHud: () -> ()
	local setThrowableArmed: (boolean) -> ()

	local function executeActualThrow()
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local targetPoint = computeCrosshairAimPoint(localPlayer)
		if root and root:IsA("BasePart") then
			local startPos, aimDir = computeParabolicAimTarget(root)
			-- Send far point along camera LookVector so server computes exact identical parabolic aimDir
			targetPoint = startPos + aimDir * 100.0
		end
		local finalCharge = math.clamp(throwCharge, 0.0, 1.0)
		throwCharge = 0.0
		throwReleaseUntil = os.clock() + 0.28
		destroyHeldProp()
		playUiClickSfx(1.12, 0.24)
		throwableAction:FireServer("Throw", targetPoint, finalCharge)
		setThrowableArmed(false)
	end

	setThrowableArmed = function(armed: boolean)
		if armed then
			local decoyCnt = getIntAttr(localPlayer, ATTR.ThrowableDecoyCount, 1)
			local acidCnt = getIntAttr(localPlayer, ATTR.ThrowableAcidCount, 0)
			if (decoyCnt + acidCnt + getIntAttr(localPlayer, WorkbenchConfig.ShockCountAttribute, 0)) <= 0 then
				playUiClickSfx(0.75, 0.18)
				return
			end
		end
		throwableArmed = armed
		throwCharge = 0.0

		if not armed then
			throwableHolding = false
			hideTrajectoryVisuals()
			destroyHeldProp()
			throwCrosshairGui.Enabled = false
			chBarBg.Visible = false
			localPlayer:SetAttribute("ShdThrowableMobileHold", false)
			ContextActionService:UnbindAction(THROW_AIM_ACTION)
		else
			ensureTrajectoryVisuals()
			local rawKind = localPlayer:GetAttribute(ATTR.ActiveThrowableKind)
			ensureHeldProp(toKind(rawKind))
			throwCrosshairGui.Enabled = true
			chHint.Visible = not stripSpec.Compact

			ContextActionService:BindActionAtPriority(
				THROW_AIM_ACTION,
				function(_actionName: string, inputState: Enum.UserInputState, inputObj: InputObject)
					if not throwableArmed or workbenchOpen then
						return Enum.ContextActionResult.Pass
					end
					if inputObj.UserInputType == Enum.UserInputType.MouseButton2 then
						if inputState == Enum.UserInputState.Begin then
							playUiClickSfx(0.85, 0.18)
							setThrowableArmed(false)
						end
						return Enum.ContextActionResult.Sink
					end
					if inputObj.UserInputType == Enum.UserInputType.MouseButton1 then
						if inputState == Enum.UserInputState.Begin then
							throwableHolding = true
							throwCharge = 0.0
							playUiClickSfx(1.25, 0.16)
							return Enum.ContextActionResult.Sink
						elseif inputState == Enum.UserInputState.End and throwableHolding then
							throwableHolding = false
							executeActualThrow()
							return Enum.ContextActionResult.Sink
						end
					end
					return Enum.ContextActionResult.Pass
				end,
				false,
				Enum.ContextActionPriority.High.Value + 120,
				Enum.UserInputType.MouseButton1,
				Enum.UserInputType.MouseButton2
			)
		end
		localPlayer:SetAttribute("ShdThrowableArmed", armed)
		if refreshGadgetHud then
			refreshGadgetHud()
		end
	end

	local function toggleThrowableArmed()
		if workbenchOpen then
			return
		end
		playUiClickSfx(if throwableArmed then 0.9 else 1.25, 0.20)
		setThrowableArmed(not throwableArmed)
	end

	local function triggerCycleThrowable()
		if workbenchOpen then
			return
		end
		playUiClickSfx(1.35, 0.20)
		throwableAction:FireServer("CycleKind")
	end

	-- Mobile CANCEL button sync (clears throwableArmed cleanly without throwing)
	localPlayer:GetAttributeChangedSignal("ShdThrowableArmed"):Connect(function()
		if localPlayer:GetAttribute("ShdThrowableArmed") ~= true and throwableArmed then
			setThrowableArmed(false)
		end
	end)

	-- Mobile THROW button hold/release bridge
	localPlayer:GetAttributeChangedSignal("ShdThrowableMobileHold"):Connect(function()
		local held = localPlayer:GetAttribute("ShdThrowableMobileHold") == true
		if not throwableArmed then
			throwableHolding = false
			hideTrajectoryVisuals()
			return
		end
		if held then
			throwableHolding = true
			throwCharge = 0.0
		elseif throwableHolding then
			throwableHolding = false
			executeActualThrow()
		end
	end)

	-- Upper-Body-Only Procedural Throw Animation (AJU AnimationConstraint.Transform on PreSimulation)
	RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		local inRelease = now < throwReleaseUntil
		local wantActive = (throwableArmed or inRelease) and not workbenchOpen
		local targetW = if wantActive then 1.0 else 0.0
		local rate = if targetW > throwAnimWeight then 16.0 else 11.0
		throwAnimWeight += (targetW - throwAnimWeight) * (1.0 - math.exp(-rate * math.min(dt, 0.1)))
		if throwAnimWeight < 0.005 then
			throwAnimWeight = 0.0
			return
		end

		local targetWindup = if throwableHolding then 1.0 else 0.0
		throwWindupBlend += (targetWindup - throwWindupBlend) * (1.0 - math.exp(-14.0 * math.min(dt, 0.1)))

		local char = localPlayer.Character
		if not char then
			return
		end
		local waist = char:FindFirstChild("Waist", true)
		local rSh = char:FindFirstChild("RightShoulder", true)
		local rEl = char:FindFirstChild("RightElbow", true)
		local lSh = char:FindFirstChild("LeftShoulder", true)
		local lEl = char:FindFirstChild("LeftElbow", true)

		local w = throwAnimWeight
		local wind = throwWindupBlend
		local waistCF, rShCF, rElCF, lShCF, lElCF: CFrame

		if inRelease then
			-- Crisp overhand follow-through whip
			local rem = math.clamp((throwReleaseUntil - now) / 0.28, 0, 1)
			local whip = 1.0 - rem
			waistCF = CFrame.Angles(math.rad(-8 * whip), math.rad(18 * rem - 18 * whip), 0)
			rShCF = CFrame.Angles(math.rad(115 * rem + 22 * whip), math.rad(-20 * rem + 14 * whip), math.rad(-14 * rem))
			rElCF = CFrame.Angles(math.rad(65 * rem + 10 * whip), 0, 0)
			lShCF = CFrame.Angles(math.rad(55 * rem - 15 * whip), math.rad(15 * rem), 0)
			lElCF = CFrame.Angles(math.rad(25 * rem + 35 * whip), 0, 0)
		else
			-- Blend cleanly between Armed Ready (wind=0) and PUBG Cocked-Back Aim (wind=1)
			waistCF = CFrame.Angles(math.rad(-4 * wind), math.rad(6 + 20 * wind), 0)
			rShCF = CFrame.Angles(math.rad(54 + 64 * wind), math.rad(-8 - 16 * wind), math.rad(-6 - 14 * wind))
			rElCF = CFrame.Angles(math.rad(62 + 10 * wind), 0, 0)
			lShCF = CFrame.Angles(math.rad(28 + 44 * wind), math.rad(10 + 12 * wind), math.rad(8 * wind))
			lElCF = CFrame.Angles(math.rad(36 - 16 * wind), 0, 0)
		end

		if waist and waist:IsA("AnimationConstraint") then
			waist.Transform = waist.Transform:Lerp(waistCF, w * 0.85)
		end
		if rSh and rSh:IsA("AnimationConstraint") then
			rSh.Transform = rSh.Transform:Lerp(rShCF, w)
		end
		if rEl and rEl:IsA("AnimationConstraint") then
			rEl.Transform = rEl.Transform:Lerp(rElCF, w)
		end
		if lSh and lSh:IsA("AnimationConstraint") then
			lSh.Transform = lSh.Transform:Lerp(lShCF, w * 0.90)
		end
		if lEl and lEl:IsA("AnimationConstraint") then
			lEl.Transform = lEl.Transform:Lerp(lElCF, w * 0.90)
		end
	end)

	-- Live Hold-to-Charge Distance + Parabolic 1:1 Trajectory Arc & Landing Ring Renderer
	RunService.RenderStepped:Connect(function(dt: number)
		if not throwableArmed or workbenchOpen then
			hideTrajectoryVisuals()
			throwCrosshairGui.Enabled = false
			chBarBg.Visible = false
			return
		end

		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local rawKind = localPlayer:GetAttribute(ATTR.ActiveThrowableKind)
		local kind: ThrowableKind = toKind(rawKind)
		local col = if kind == "AcidVial" then COLORS.AcidLime elseif kind == "ShockBomb" then SHOCK_COLOR else COLORS.SignalOrange
		ensureHeldProp(kind)

		throwCrosshairGui.Enabled = true
		for _, t in chTicks do
			t.BackgroundColor3 = col
		end

		if not throwableHolding or not char or not root or not root:IsA("BasePart") then
			throwCharge = 0.0
			chBarBg.Visible = false
			hideTrajectoryVisuals()
			return
		end

		-- Ramp throw power from short lob (0.0) to full-power throw (1.0) while holding LMB / THROW
		throwCharge = math.clamp(throwCharge + math.min(dt, 0.1) / THROW_CHARGE_DURATION, 0.0, 1.0)
		chBarBg.Visible = true
		chBarFill.BackgroundColor3 = col
		chBarFill.Size = UDim2.fromScale(math.max(0.05, throwCharge), 1)

		ensureTrajectoryVisuals()
		local speed = if kind == "AcidVial" then WorkbenchConfig.AcidThrowSpeed elseif kind == "ShockBomb" then WorkbenchConfig.ShockThrowSpeed else WorkbenchConfig.DecoyThrowSpeed
		local ringDiam = if kind == "AcidVial" then (WorkbenchConfig.AcidSplashRadiusStuds * 0.65) elseif kind == "ShockBomb" then WorkbenchConfig.ShockRadiusStuds else 5.5
		local chargeMult = 0.42 + 0.78 * throwCharge
		local lobUpY = 12.0 + 12.0 * throwCharge

		local startPos, aimDir = computeParabolicAimTarget(root)
		local vel = aimDir * (speed * chargeMult) + Vector3.new(0, lobUpY, 0)

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local ignores: { Instance } = { char }
		if trajFolder then
			table.insert(ignores, trajFolder)
		end
		local zf = Workspace:FindFirstChild("ZoneFallbackVisuals")
		if zf then
			table.insert(ignores, zf)
		end
		params.FilterDescendantsInstances = ignores

		local curPos = startPos
		local hitPoint: Vector3? = nil
		local hitNormal = Vector3.yAxis
		local usedCount = 0

		for i = 1, TRAJ_SEGMENTS do
			local nextVel = vel + Vector3.new(0, THROW_GRAVITY_Y * TRAJ_DT, 0)
			local nextPos = curPos + (vel + nextVel) * (0.5 * TRAJ_DT)
			local segVec = nextPos - curPos
			local hit = Workspace:Raycast(curPos, segVec, params)
			local endPos = if hit then hit.Position else nextPos
			local actualVec = endPos - curPos
			local segLen = actualVec.Magnitude

			local dash = trajDashes[i]
			if dash and segLen > 0.05 then
				dash.Color = col
				dash.Size = Vector3.new(0.14, 0.14, math.max(0.25, segLen * 0.72))
				dash.CFrame = CFrame.lookAt(curPos + actualVec * 0.5, endPos)
				dash.Transparency = math.clamp(0.10 + (i / TRAJ_SEGMENTS) * 0.40, 0.10, 0.55)
				usedCount = i
			end

			if hit then
				hitPoint = hit.Position
				hitNormal = hit.Normal
				break
			end
			curPos = nextPos
			vel = nextVel
		end

		for i = usedCount + 1, #trajDashes do
			trajDashes[i].Transparency = 1
		end

		local landPos = hitPoint or curPos
		if trajRing then
			trajRing.Color = col
			trajRing.Size = Vector3.new(0.08, ringDiam, ringDiam)
			local upRef = if math.abs(hitNormal:Dot(Vector3.yAxis)) > 0.95 then Vector3.xAxis else Vector3.yAxis
			local rightVec = upRef:Cross(hitNormal).Unit
			local fwdVec = hitNormal:Cross(rightVec).Unit
			trajRing.CFrame = CFrame.fromMatrix(landPos + hitNormal * 0.06, hitNormal, rightVec, fwdVec)
			trajRing.Transparency = 0.44
		end
		if trajPip then
			trajPip.Color = col
			trajPip.Position = landPos + hitNormal * 0.35
			trajPip.Transparency = 0.10
		end
	end)

	throwBtn.Activated:Connect(toggleThrowableArmed)
	swapBtn.Activated:Connect(triggerCycleThrowable)

	refreshGadgetHud = function()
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
		local kind: ThrowableKind = toKind(rawKind)
		local shockCnt = getIntAttr(localPlayer, WorkbenchConfig.ShockCountAttribute, 0)
		local curCnt = if kind == "AcidVial" then acidCnt elseif kind == "ShockBomb" then shockCnt else decoyCnt
		local capCnt = (WorkbenchConfig.ThrowableCaps :: { [string]: number })[kind]

		swapBtn.Text = stripSpec.SwapText
		if kind == "AcidVial" then
			throwNameLbl.Text = if throwableArmed then "[ARMED] Acid Vial" else stripSpec.ThrowAcidLabel
			throwSubLbl.Text = if throwableArmed
				then (if stripSpec.Compact then "HOLD THROW" else "HOLD LMB TO AIM  |  RMB CANCEL")
				else string.format("Armor Softener (Decoy: %d)", decoyCnt)
			throwBtnStroke.Color = if throwableArmed then COLORS.AcidLime elseif curCnt > 0 then COLORS.AcidLime else COLORS.Hairline
			throwBtnStroke.Thickness = if throwableArmed then 2.4 else 1.4
			throwQtyLbl.TextColor3 = if curCnt > 0 then COLORS.AcidLime else COLORS.TextMuted
		else
			throwNameLbl.Text = if throwableArmed then "[ARMED] Decoy Can" else stripSpec.ThrowDecoyLabel
			throwSubLbl.Text = if throwableArmed
				then (if stripSpec.Compact then "HOLD THROW" else "HOLD LMB TO AIM  |  RMB CANCEL")
				else string.format("Sound Lure (Acid: %d)", acidCnt)
			throwBtnStroke.Color = if throwableArmed then COLORS.OrangeGlow elseif curCnt > 0 then COLORS.SignalOrange else COLORS.Hairline
			throwBtnStroke.Thickness = if throwableArmed then 2.4 else 1.4
			throwQtyLbl.TextColor3 = if curCnt > 0 then COLORS.SignalOrange else COLORS.TextMuted
		end
		if kind == "ShockBomb" then
			throwNameLbl.Text = if throwableArmed then "[ARMED] Stormburst" else "[G] Stormburst"
			throwSubLbl.Text = if throwableArmed then "HOLD TO AIM" else "EMP Blast"
			throwBtnStroke.Color = SHOCK_COLOR
			throwQtyLbl.TextColor3 = SHOCK_COLOR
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

	-- 1x1 transparent modal button unlocks mouse cursor without blocking 3D drag-orbit in center
	local backdropBtn = Instance.new("TextButton")
	backdropBtn.Name = "ModalCursorUnlockBackdrop"
	backdropBtn.Size = UDim2.fromOffset(1, 1)
	backdropBtn.BackgroundTransparency = 1
	backdropBtn.BorderSizePixel = 0
	backdropBtn.AutoButtonColor = false
	backdropBtn.Modal = true
	backdropBtn.Text = ""
	backdropBtn.Parent = benchGui

	local mainCard = Instance.new("Frame")
	mainCard.Name = "ForgeSchematicPanel"
	mainCard.AnchorPoint = Vector2.new(0, 0)
	mainCard.Position = UDim2.fromScale(0, 0)
	mainCard.Size = UDim2.fromScale(1, 1)
	mainCard.BackgroundColor3 = COLORS.Obsidian
	mainCard.BackgroundTransparency = 1
	mainCard.BorderSizePixel = 0
	mainCard.Parent = benchGui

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

	local hiddenDockGuis: { [ScreenGui]: boolean } = {}
	local function setBottomDockHidden(hidden: boolean)
		if hidden then
			table.clear(hiddenDockGuis)
			for _, child in playerGui:GetChildren() do
				if child:IsA("ScreenGui") and child ~= benchGui then
					local n = string.lower(child.Name)
					if string.find(n, "weaponstrip", 1, true) or string.find(n, "weaponhud", 1, true) or string.find(n, "extractiongadget", 1, true) then
						if child.Enabled then
							hiddenDockGuis[child] = true
							child.Enabled = false
						end
					end
				end
			end
		else
			for guiInst in hiddenDockGuis do
				if guiInst.Parent then
					guiInst.Enabled = true
				end
			end
			table.clear(hiddenDockGuis)
		end
	end

	local WORKBENCH_BLOCK_ACTION = "ShdWorkbenchSinkControls"
	local function setWorkbenchInputLock(locked: boolean)
		localPlayer:SetAttribute("ShdTerminalOpen", locked)
		if locked then
			ContextActionService:BindActionAtPriority(
				WORKBENCH_BLOCK_ACTION,
				function()
					return Enum.ContextActionResult.Sink
				end,
				false,
				Enum.ContextActionPriority.High.Value + 500,
				Enum.KeyCode.W,
				Enum.KeyCode.A,
				Enum.KeyCode.S,
				Enum.KeyCode.D,
				Enum.KeyCode.Space,
				Enum.KeyCode.Tab,
				Enum.KeyCode.M,
				Enum.KeyCode.C,
				Enum.KeyCode.Q,
				Enum.KeyCode.F,
				Enum.KeyCode.R,
				Enum.KeyCode.V,
				Enum.KeyCode.LeftShift,
				Enum.KeyCode.LeftControl,
				Enum.KeyCode.Up,
				Enum.KeyCode.Down,
				Enum.KeyCode.Left,
				Enum.KeyCode.Right
			)
		else
			ContextActionService:UnbindAction(WORKBENCH_BLOCK_ACTION)
		end
	end

	local function closeWorkbench()
		if not workbenchOpen then
			return
		end
		cancelHoldForge()
		ShdWeapon3dStage.ExitRoom()
		setBottomDockHidden(false)
		setWorkbenchInputLock(false)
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
			local attr = if tKind == "AcidVial" then ATTR.ThrowableAcidCount elseif tKind == "ShockBomb" then WorkbenchConfig.ShockCountAttribute else ATTR.ThrowableDecoyCount
			local cap = (WorkbenchConfig.ThrowableCaps :: { [string]: number })[tKind]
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

	local batchCraftQty = 1
	local isCraftingNow = false
	local stationMode: string = "workbench" -- "workbench" | "smelt" | "mold"

	renderWorkbench = function()
		if not workbenchOpen then
			return
		end
		cancelHoldForge()
		ShdWeapon3dStage.EnterRoom()

		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local isCompact = vp.X < 840 or vp.Y < 560

		mainCard.Size = UDim2.fromScale(1, 1)
		mainCard.Position = UDim2.fromScale(0, 0)
		mainCard.BackgroundTransparency = 1
		subBlock.Visible = false

		-- Clean full-width top bar (zero tab overlap!)
		headerBar.Position = UDim2.fromOffset(14, 10)
		headerBar.Size = UDim2.new(1, -28, 0, 50)
		headerBar.BackgroundColor3 = COLORS.SmokeGlass
		headerBar.BackgroundTransparency = 0.14
		titleBlock.Position = UDim2.fromOffset(12, 10)
		titleBlock.Size = UDim2.fromOffset(if isCompact then 148 else 224, 30)
		titleBlock.Text = if stationMode == "smelt"
			then "SMELTER & DISTILLERY"
			elseif stationMode == "mold" then "MOLDING PRESS"
			else "ARTISAN WORKBENCH"

		for _, child in tabStrip:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		tabStrip.AnchorPoint = Vector2.new(0, 0.5)
		tabStrip.Position = UDim2.new(0, if isCompact then 160 else 240, 0.5, 0)
		tabStrip.Size = UDim2.new(1, -(if isCompact then 264 else 360), 0, 38)
		tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		tabLayout.Padding = UDim.new(0, 6)

		local tabMeta: { { Id: string, Label: string } }
		if stationMode == "smelt" then
			tabMeta = {
				{ Id = "smelt", Label = "SMELT & DISTILL" },
			}
			activeCategory = "smelt"
		elseif stationMode == "mold" then
			tabMeta = {
				{ Id = "mold", Label = "MOLD CASTING" },
			}
			activeCategory = "mold"
		else
			tabMeta = {
				{ Id = "special", Label = "[1] SPECIAL" },
				{ Id = "weapons", Label = "[2] WEAPONS" },
				{ Id = "ammo", Label = "[3] AMMO" },
				{ Id = "gadgets", Label = "[4] TOOLS" },
				{ Id = "upgrades", Label = "[5] UPGRADE 3D" },
			}
			if activeCategory == "smelt" or activeCategory == "mold" then
				activeCategory = "special"
			end
		end

		for idx, meta in tabMeta do
			local isAct = meta.Id == activeCategory
			local tBtn = Instance.new("TextButton")
			tBtn.LayoutOrder = idx
			tBtn.Size = UDim2.fromOffset(if isCompact then 84 else 112, 36)
			tBtn.BackgroundColor3 = if isAct then COLORS.SignalOrange else COLORS.Surface
			tBtn.BorderSizePixel = 0
			tBtn.Font = FONTS.Bold
			tBtn.TextSize = if isCompact then 11 else 12
			tBtn.TextColor3 = if isAct then COLORS.OrangeInk else COLORS.TextPrimary
			tBtn.Text = meta.Label
			tBtn.AutoButtonColor = false
			tBtn.Parent = tabStrip
			ShdUiTheme.AddCorner(tBtn, 4)
			if not isAct then
				ShdUiTheme.AddStroke(tBtn, COLORS.Hairline, 1, 0.35)
			end
			tBtn.Activated:Connect(function()
				if activeCategory == meta.Id then
					return
				end
				playUiClickSfx(1.3, 0.18)
				activeCategory = meta.Id
				batchCraftQty = 1
				expandedHintMatId = nil
				if meta.Id ~= "upgrades" then
					for _, rId in WorkbenchConfig.RecipesOrder do
						local r = WorkbenchConfig.GetRecipe(rId)
						if r and r.Category == meta.Id then
							selectedRecipeId = r.Id
							break
						end
					end
				end
				renderWorkbench()
			end)
		end

		-- Hide legacy center scroll container and render transparent Left + Right Floating Rails (Center = 100% open 3D Armory Room!)
		bodyScroll.Visible = false
		for _, oldName in { "WbLeftRail", "WbRightCard", "ArSlotPin", "ArFloatStats", "WbCenterHint" } do
			for _, ch in mainCard:GetChildren() do
				if ch.Name == oldName then
					ch:Destroy()
				end
			end
		end

		local railW = if isCompact then 206 else 258
		local rightW = if isCompact then 252 else 318

		local leftRail = Instance.new("ScrollingFrame")
		leftRail.Name = "WbLeftRail"
		leftRail.Position = UDim2.fromOffset(14, 72)
		leftRail.Size = UDim2.new(0, railW, 1, -88)
		leftRail.BackgroundColor3 = COLORS.SmokeGlass
		leftRail.BackgroundTransparency = 0.16
		leftRail.BorderSizePixel = 0
		leftRail.ScrollBarThickness = 3
		leftRail.AutomaticCanvasSize = Enum.AutomaticSize.Y
		leftRail.CanvasSize = UDim2.fromOffset(0, 0)
		leftRail.Parent = mainCard
		ShdUiTheme.AddCorner(leftRail, 5)
		ShdUiTheme.AddStroke(leftRail, COLORS.Hairline, 1, 0.35)
		local lPad = Instance.new("UIPadding")
		lPad.PaddingTop = UDim.new(0, 10)
		lPad.PaddingBottom = UDim.new(0, 10)
		lPad.PaddingLeft = UDim.new(0, 10)
		lPad.PaddingRight = UDim.new(0, 10)
		lPad.Parent = leftRail
		local lLayout = Instance.new("UIListLayout")
		lLayout.Padding = UDim.new(0, 7)
		lLayout.SortOrder = Enum.SortOrder.LayoutOrder
		lLayout.Parent = leftRail

		local rightCard = Instance.new("ScrollingFrame")
		rightCard.Name = "WbRightCard"
		rightCard.AnchorPoint = Vector2.new(1, 0)
		rightCard.Position = UDim2.new(1, -14, 0, 72)
		rightCard.Size = UDim2.new(0, rightW, 1, -88)
		rightCard.BackgroundColor3 = COLORS.SmokeGlass
		rightCard.BackgroundTransparency = 0.14
		rightCard.BorderSizePixel = 0
		rightCard.ScrollBarThickness = 3
		rightCard.AutomaticCanvasSize = Enum.AutomaticSize.Y
		rightCard.CanvasSize = UDim2.fromOffset(0, 0)
		rightCard.Parent = mainCard
		ShdUiTheme.AddCorner(rightCard, 5)
		ShdUiTheme.AddStroke(rightCard, COLORS.SignalOrange, 1.2, 0.25)
		local rPad = Instance.new("UIPadding")
		rPad.PaddingTop = UDim.new(0, 12)
		rPad.PaddingBottom = UDim.new(0, 12)
		rPad.PaddingLeft = UDim.new(0, 12)
		rPad.PaddingRight = UDim.new(0, 12)
		rPad.Parent = rightCard
		local rLayout = Instance.new("UIListLayout")
		rLayout.Padding = UDim.new(0, 8)
		rLayout.SortOrder = Enum.SortOrder.LayoutOrder
		rLayout.Parent = rightCard

		-- MODE A: 3D AR MODULAR UPGRADE IN ARMORY ROOM
		if activeCategory == "upgrades" then
			local orderedWeapons = {
				"BlockPistol", "BlockSMG", "BlockShotgun", "FrontierRifle", "HeavySniper",
				"ScrapCleaverBlade", "TacticalHatchet", "TwinKatanas", "Halberd", "Greatsword", "Warhammer",
			}
			local curSel = ShdWeapon3dStage.GetSelectedWeaponId()
			local rowOrder = 0
			for _, wId in orderedWeapons do
				if not latestOwnedWeapons[wId] then
					continue
				end
				rowOrder += 1
				local wEntry = BackpackConfig.GetWeaponEntry(wId)
				local tier = math.clamp(math.floor(latestUpgrades[wId] or 0), 0, WorkbenchConfig.MaxWeaponUpgradeTier)
				local isSel = (wId == curSel)
				local wBtn = Instance.new("TextButton")
				wBtn.LayoutOrder = rowOrder
				wBtn.Size = UDim2.new(1, 0, 0, 48)
				wBtn.BackgroundColor3 = if isSel then COLORS.SurfaceAlt else COLORS.Surface
				wBtn.BorderSizePixel = 0
				wBtn.Text = ""
				wBtn.AutoButtonColor = false
				wBtn.Parent = leftRail
				ShdUiTheme.AddCorner(wBtn, 4)
				ShdUiTheme.AddStroke(wBtn, if isSel then COLORS.SignalOrange else COLORS.Hairline, if isSel then 1.5 else 1, 0.25)

				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.fromOffset(10, 6)
				lbl.Size = UDim2.new(1, -56, 0, 18)
				lbl.BackgroundTransparency = 1
				lbl.Font = FONTS.Bold
				lbl.TextSize = 13
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = COLORS.TextPrimary
				lbl.Text = if wEntry then wEntry.DisplayName else wId
				lbl.Parent = wBtn

				local sub = Instance.new("TextLabel")
				sub.Position = UDim2.fromOffset(10, 26)
				sub.Size = UDim2.new(1, -56, 0, 16)
				sub.BackgroundTransparency = 1
				sub.Font = FONTS.Mono
				sub.TextSize = 11
				sub.TextXAlignment = Enum.TextXAlignment.Left
				sub.TextColor3 = COLORS.TextMuted
				sub.Text = if wEntry then wEntry.RoleTag else ""
				sub.Parent = wBtn

				local tTag = Instance.new("TextLabel")
				tTag.AnchorPoint = Vector2.new(1, 0.5)
				tTag.Position = UDim2.new(1, -8, 0.5, 0)
				tTag.Size = UDim2.fromOffset(36, 22)
				tTag.BackgroundColor3 = COLORS.Obsidian
				tTag.BorderSizePixel = 0
				tTag.Font = FONTS.Mono
				tTag.TextSize = 11
				tTag.TextColor3 = COLORS.SignalOrange
				tTag.Text = "T" .. tostring(tier)
				tTag.Parent = wBtn

				wBtn.Activated:Connect(function()
					playUiClickSfx(1.3, 0.16)
					ShdWeapon3dStage.SetSelectedWeaponId(wId)
					renderWorkbench()
				end)
			end

			ShdWeapon3dStage.RenderUpgradeOverlay(
				mainCard,
				rightCard,
				latestOwnedWeapons,
				latestUpgrades,
				latestOwnedMods,
				latestWeaponMods,
				latestLocker,
				workbenchAction,
				function()
					renderWorkbench()
				end
			)
			return
		end

		-- MODE B: CRAFTING & RAW PROCESSING IN 3D ARMORY ROOM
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

		for idx, r in catRecipes do
			local isSel = activeRecipe ~= nil and r.Id == activeRecipe.Id
			local _, statusBadge, canAct, badgeColor = getRecipeStockAndStatus(r)
			local row = Instance.new("TextButton")
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, 0, 0, 52)
			row.BackgroundColor3 = if isSel then COLORS.SurfaceAlt else COLORS.Surface
			row.BorderSizePixel = 0
			row.Text = ""
			row.AutoButtonColor = false
			row.Parent = leftRail
			ShdUiTheme.AddCorner(row, 4)
			ShdUiTheme.AddStroke(row, if isSel then COLORS.SignalOrange else COLORS.Hairline, if isSel then 1.5 else 1, 0.25)

			local nLbl = Instance.new("TextLabel")
			nLbl.Position = UDim2.fromOffset(10, 6)
			nLbl.Size = UDim2.new(1, -20, 0, 18)
			nLbl.BackgroundTransparency = 1
			nLbl.Font = FONTS.Bold
			nLbl.TextSize = 13
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			nLbl.TextColor3 = COLORS.TextPrimary
			nLbl.Text = r.DisplayName
			nLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nLbl.Parent = row

			local sLbl = Instance.new("TextLabel")
			sLbl.Position = UDim2.fromOffset(10, 27)
			sLbl.Size = UDim2.new(1, -20, 0, 16)
			sLbl.BackgroundTransparency = 1
			sLbl.Font = FONTS.Mono
			sLbl.TextSize = 11
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.TextColor3 = if canAct then COLORS.SafeEmerald else badgeColor
			sLbl.Text = statusBadge
			sLbl.Parent = row

			row.Activated:Connect(function()
				playUiClickSfx(1.28, 0.16)
				selectedRecipeId = r.Id
				batchCraftQty = 1
				renderWorkbench()
			end)
		end

		if activeRecipe then
			local r = activeRecipe
			local previewKey = r.TargetWeaponId or r.OutputMaterialId or r.Id
			local isMat = r.OutputKind ~= "UnlockWeapon"
			local wEntry = if r.TargetWeaponId then BackpackConfig.GetWeaponEntry(r.TargetWeaponId) else nil
			local isMelee = if wEntry then wEntry.IsMelee else false
			local isOwned = r.TargetWeaponId ~= nil and latestOwnedWeapons[r.TargetWeaponId] == true
			ShdWeapon3dStage.ShowCraftPreview(previewKey, isMelee, isMat, not isMat and not isOwned)

			local hintLbl = Instance.new("TextLabel")
			hintLbl.Name = "WbCenterHint"
			hintLbl.AnchorPoint = Vector2.new(0.5, 1)
			hintLbl.Position = UDim2.new(0.5, 0, 1, -22)
			hintLbl.Size = UDim2.fromOffset(310, 32)
			hintLbl.BackgroundColor3 = COLORS.SmokeGlass
			hintLbl.BackgroundTransparency = 0.16
			hintLbl.BorderSizePixel = 0
			hintLbl.Font = FONTS.Mono
			hintLbl.TextSize = 12
			hintLbl.TextColor3 = COLORS.TextSecondary
			hintLbl.Text = if not isMat and not isOwned then "HOLOGRAM BLUEPRINT  |  DRAG TO ROTATE 360" else "3D ARMORY PREVIEW  |  DRAG TO ROTATE 360"
			hintLbl.Parent = mainCard
			ShdUiTheme.AddCorner(hintLbl, 4)

			local title = Instance.new("TextLabel")
			title.LayoutOrder = 1
			title.Size = UDim2.new(1, 0, 0, 24)
			title.BackgroundTransparency = 1
			title.Font = FONTS.Bold
			title.TextSize = 17
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextColor3 = COLORS.TextPrimary
			title.Text = r.DisplayName
			title.Parent = rightCard

			local role = Instance.new("TextLabel")
			role.LayoutOrder = 2
			role.Size = UDim2.new(1, 0, 0, 18)
			role.BackgroundTransparency = 1
			role.Font = FONTS.Mono
			role.TextSize = 11
			role.TextXAlignment = Enum.TextXAlignment.Left
			role.TextColor3 = COLORS.SignalOrange
			role.Text = r.RoleTag
			role.Parent = rightCard

			local desc = Instance.new("TextLabel")
			desc.LayoutOrder = 3
			desc.Size = UDim2.new(1, 0, 0, 54)
			desc.BackgroundTransparency = 1
			desc.Font = FONTS.Body
			desc.TextSize = 13
			desc.TextWrapped = true
			desc.TextXAlignment = Enum.TextXAlignment.Left
			desc.TextYAlignment = Enum.TextYAlignment.Top
			desc.TextColor3 = COLORS.TextSecondary
			desc.Text = r.Summary
			desc.Parent = rightCard

			if r.RequiredPerkId then
				local gateLbl = Instance.new("TextLabel")
				gateLbl.LayoutOrder = 4
				gateLbl.Size = UDim2.new(1, 0, 0, 22)
				gateLbl.BackgroundColor3 = COLORS.Surface
				gateLbl.BorderSizePixel = 0
				gateLbl.Font = FONTS.Mono
				gateLbl.TextSize = 11
				gateLbl.TextColor3 = COLORS.AmberWarning
				gateLbl.Text = "ARTISAN GATE: " .. r.RequiredPerkId
				gateLbl.Parent = rightCard
			end

			if r.SupportsBatch or r.OutputKind == "GrantAmmo" or r.OutputKind == "GrantMaterial" then
				local bRow = Instance.new("Frame")
				bRow.LayoutOrder = 5
				bRow.Size = UDim2.new(1, 0, 0, 36)
				bRow.BackgroundTransparency = 1
				bRow.Parent = rightCard
				local bl = Instance.new("UIListLayout")
				bl.FillDirection = Enum.FillDirection.Horizontal
				bl.Padding = UDim.new(0, 6)
				bl.Parent = bRow
				for _, qtyOpt in { 1, 3, 5 } do
					local qb = Instance.new("TextButton")
					qb.Size = UDim2.fromOffset(58, 34)
					qb.BackgroundColor3 = if batchCraftQty == qtyOpt then COLORS.SignalOrange else COLORS.Surface
					qb.BorderSizePixel = 0
					qb.Font = FONTS.Bold
					qb.TextSize = 13
					qb.TextColor3 = if batchCraftQty == qtyOpt then COLORS.OrangeInk else COLORS.TextPrimary
					qb.Text = "x" .. tostring(qtyOpt)
					qb.AutoButtonColor = false
					qb.Parent = bRow
					ShdUiTheme.AddCorner(qb, 4)
					qb.Activated:Connect(function()
						batchCraftQty = qtyOpt
						renderWorkbench()
					end)
				end
			end

			local allMatsOk = true
			local matOrder = 10
			for matId, baseNeed in r.Costs do
				matOrder += 1
				local need = baseNeed * batchCraftQty
				local have = latestLocker[matId] or 0
				if have < need then
					allMatsOk = false
				end
				local mDef = BackpackConfig.GetMaterialDef(matId)
				local mRow = Instance.new("Frame")
				mRow.LayoutOrder = matOrder
				mRow.Size = UDim2.new(1, 0, 0, 32)
				mRow.BackgroundColor3 = COLORS.Surface
				mRow.BorderSizePixel = 0
				mRow.Parent = rightCard
				ShdUiTheme.AddCorner(mRow, 4)
				local ml = Instance.new("TextLabel")
				ml.Position = UDim2.fromOffset(10, 0)
				ml.Size = UDim2.new(1, -86, 1, 0)
				ml.BackgroundTransparency = 1
				ml.Font = FONTS.Body
				ml.TextSize = 13
				ml.TextXAlignment = Enum.TextXAlignment.Left
				ml.TextColor3 = COLORS.TextPrimary
				ml.Text = if mDef then mDef.DisplayName else matId
				ml.TextTruncate = Enum.TextTruncate.AtEnd
				ml.Parent = mRow
				local mq = Instance.new("TextLabel")
				mq.AnchorPoint = Vector2.new(1, 0)
				mq.Position = UDim2.new(1, -10, 0, 0)
				mq.Size = UDim2.fromOffset(72, 32)
				mq.BackgroundTransparency = 1
				mq.Font = FONTS.Mono
				mq.TextSize = 12
				mq.TextXAlignment = Enum.TextXAlignment.Right
				mq.TextColor3 = if have >= need then COLORS.SafeEmerald else COLORS.CriticalRed
				mq.Text = string.format("%d / %d", have, need)
				mq.Parent = mRow
			end

			local progTrack = Instance.new("Frame")
			progTrack.LayoutOrder = 98
			progTrack.Size = UDim2.new(1, 0, 0, 8)
			progTrack.BackgroundColor3 = COLORS.Obsidian
			progTrack.BorderSizePixel = 0
			progTrack.Parent = rightCard
			ShdUiTheme.AddCorner(progTrack, 4)
			ShdUiTheme.AddStroke(progTrack, COLORS.Hairline, 1, 0.35)

			local progFill = Instance.new("Frame")
			progFill.Size = UDim2.fromScale(0, 1)
			progFill.BackgroundColor3 = if r.Category == "mold" then COLORS.PostureCyan elseif r.Category == "smelt" then COLORS.AcidLime else COLORS.SignalOrange
			progFill.BorderSizePixel = 0
			progFill.Parent = progTrack
			ShdUiTheme.AddCorner(progFill, 4)

			local _, statusBadge, canAct = getRecipeStockAndStatus(r)
			local canForge = allMatsOk and canAct and not isCraftingNow
			local forgeBtn = Instance.new("TextButton")
			forgeBtn.LayoutOrder = 99
			forgeBtn.Size = UDim2.new(1, 0, 0, 46)
			forgeBtn.BackgroundColor3 = if canForge then COLORS.SignalOrange else COLORS.SurfaceAlt
			forgeBtn.BorderSizePixel = 0
			forgeBtn.Font = FONTS.Bold
			forgeBtn.TextSize = 14
			forgeBtn.TextColor3 = if canForge then COLORS.OrangeInk else COLORS.TextMuted
			forgeBtn.Text = if isOwned
				then "ALREADY OWNED"
				elseif isCraftingNow then "PROCESSING..."
				elseif canForge then (if r.Category == "smelt" then string.format("SMELT / DISTILL x%d", batchCraftQty) elseif r.Category == "mold" then string.format("CAST MOLD x%d", batchCraftQty) elseif batchCraftQty > 1 then string.format("CRAFT x%d", batchCraftQty) else "FORGE BLUEPRINT")
				else statusBadge
			forgeBtn.AutoButtonColor = false
			forgeBtn.Parent = rightCard
			ShdUiTheme.AddCorner(forgeBtn, 4)
			forgeBtn.Activated:Connect(function()
				if not canForge or isCraftingNow then
					return
				end
				isCraftingNow = true
				local durSec = if r.Category == "special" then 1.45 elseif r.Category == "mold" then 1.20 elseif r.Category == "smelt" then 1.10 elseif r.Category == "weapons" then 1.25 else 0.75
				local actionWord = if r.Category == "smelt" then "DISTILLING / SMELTING..." elseif r.Category == "mold" then "CASTING MOLD..." elseif r.Category == "special" or r.Category == "weapons" then "FORGING BLUEPRINT..." else "CRAFTING BATCH..."
				forgeBtn.Text = actionWord
				forgeBtn.BackgroundColor3 = COLORS.SurfaceAlt
				forgeBtn.TextColor3 = COLORS.SignalOrange
				playUiClickSfx(0.95, 0.22)

				local tw = TweenService:Create(
					progFill,
					TweenInfo.new(durSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = UDim2.fromScale(1, 1) }
				)
				tw:Play()
				tw.Completed:Connect(function()
					isCraftingNow = false
					if not workbenchOpen then
						return
					end
					playUiClickSfx(1.55, 0.26)
					workbenchAction:FireServer("Craft", r.Id, batchCraftQty)
				end)
			end)
		end
	end

	local function _legacyUnusedRenderBody()
		local isCompact = false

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
		if typeof(snap.OwnedWeaponMods) == "table" then
			latestOwnedMods = table.clone(snap.OwnedWeaponMods)
		end
		if typeof(snap.WeaponMods) == "table" then
			latestWeaponMods = table.clone(snap.WeaponMods)
		end
		if workbenchOpen then
			renderWorkbench()
		end
	end)

	workbenchSync.OnClientEvent:Connect(function(kind: unknown, arg1: unknown, arg2: unknown)
		if kind == "OpenWorkbench" then
			activeBenchPart = if typeof(arg1) == "Instance" and arg1:IsA("BasePart") then arg1 else nil
			if arg2 == "smelt" then
				stationMode = "smelt"
				activeCategory = "smelt"
			elseif arg2 == "mold" then
				stationMode = "mold"
				activeCategory = "mold"
			else
				stationMode = "workbench"
				if activeCategory == "smelt" or activeCategory == "mold" then
					activeCategory = "special"
				end
			end
			for _, rId in WorkbenchConfig.RecipesOrder do
				local r = WorkbenchConfig.GetRecipe(rId)
				if r and r.Category == activeCategory then
					selectedRecipeId = r.Id
					break
				end
			end
			workbenchOpen = true
			openedAtClock = os.clock()
			setBottomDockHidden(true)
			setWorkbenchInputLock(true)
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
			local tKind: ThrowableKind = toKind(arg3)
			spawnVisualProjectileArc(arg1, arg2, tKind)
		elseif kind == "DecoyImpact" and typeof(arg1) == "Vector3" then
			spawnImpactRing(arg1, ECHO_AMBER, 16.0, 0.75)
			playWorldImpactSfx(arg1, "rbxasset://sounds/impact_explosion_03.mp3", 2.1, 0.45)
		elseif kind == "ShockImpact" and typeof(arg1) == "Vector3" then
			spawnShockBlast(arg1)
		elseif kind == "AcidImpact" and typeof(arg1) == "Vector3" then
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
			elseif stationMode == "workbench" and input.KeyCode == Enum.KeyCode.One then
				activeCategory = "special"
				expandedHintMatId = nil
				renderWorkbench()
				return
			elseif stationMode == "workbench" and input.KeyCode == Enum.KeyCode.Two then
				activeCategory = "weapons"
				expandedHintMatId = nil
				renderWorkbench()
				return
			elseif stationMode == "workbench" and input.KeyCode == Enum.KeyCode.Three then
				activeCategory = "ammo"
				expandedHintMatId = nil
				renderWorkbench()
				return
			elseif stationMode == "workbench" and input.KeyCode == Enum.KeyCode.Four then
				activeCategory = "gadgets"
				expandedHintMatId = nil
				renderWorkbench()
				return
			elseif stationMode == "workbench" and input.KeyCode == Enum.KeyCode.Five then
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
		elseif input.KeyCode == Enum.KeyCode.G then
			toggleThrowableArmed()
		elseif input.KeyCode == Enum.KeyCode.Y then
			triggerCycleThrowable()
		elseif throwableArmed and (input.KeyCode == Enum.KeyCode.One or input.KeyCode == Enum.KeyCode.Two or input.KeyCode == Enum.KeyCode.Three or input.KeyCode == Enum.KeyCode.Four or input.KeyCode == Enum.KeyCode.Five or input.KeyCode == Enum.KeyCode.Escape) then
			setThrowableArmed(false)
		end
	end)

	for _, attrName in {
		ATTR.UnsecuredSalvageCount,
		ATTR.SuppressorShots,
		ATTR.ThrowableDecoyCount,
		ATTR.ThrowableAcidCount,
		ATTR.ActiveThrowableKind,
		WorkbenchConfig.ShockCountAttribute,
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
