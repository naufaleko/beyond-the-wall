--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

type GuardDirection = DuelConfig.GuardDirection

export type MobileControlsCallbacks = {
	IsDuelLockedOn: () -> boolean,
	GetDuelGuard: () -> GuardDirection,
	IsDuelEnemyBroken: () -> boolean,
	IsDuelParryWindow: () -> boolean,
	OnFreeFlowLight: () -> (),
	OnFreeFlowHeavy: () -> (),
	OnDuelToggleLock: () -> (),
	OnDuelSetGuard: (dir: GuardDirection) -> (),
	OnDuelLight: () -> (),
	OnDuelHeavyOrParry: () -> (),
	OnDuelDodge: () -> (),
	OnGunFireHeld: (held: boolean) -> (),
	OnGunToggleAds: () -> boolean,
	OnGunReload: () -> (),
	OnTouchLookDelta: (dx: number, dy: number) -> (),
	OnMonsterFocusScan: (() -> ())?,
	GetMonsterScanRemaining: (() -> number)?,
	OnQuickDodge: (() -> ())?,
	OnSprintChanged: ((active: boolean) -> ())?,
	OnToggleCrouch: (() -> ())?,
	OnToggleProne: (() -> ())?,
}

export type MobileControlsClient = {
	Destroy: (self: MobileControlsClient) -> (),
}

local MobileControlsClient = {}

local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local COLOR_BG = ShdUiTheme.Colors.Obsidian
local COLOR_SURFACE = ShdUiTheme.Colors.Surface
local COLOR_TEXT = ShdUiTheme.Colors.TextPrimary
local COLOR_ACCENT = ShdUiTheme.Colors.SignalOrange
local COLOR_ACCENT_INK = ShdUiTheme.Colors.OrangeInk
local COLOR_PARRY = Color3.fromRGB(255, 244, 204)
local COLOR_BORDER = ShdUiTheme.Colors.Hairline

-- Positions live in ui/MobileHudLayout; only behaviour tuning stays here
local STANCE_HOLD_SEC = 0.28

local function makeRoundButton(
	parent: Instance,
	name: string,
	label: string,
	slot: string?,
	primary: boolean
): (TextButton, UIStroke)
	local btn = Instance.new("TextButton")
	btn.Name = name
	if slot then
		MobileHudLayout.PlaceThumb(btn, slot)
	end
	btn.BackgroundColor3 = if primary then COLOR_ACCENT else COLOR_BG
	btn.BackgroundTransparency = if primary then 0.04 else 0.14
	btn.TextColor3 = if primary then COLOR_ACCENT_INK else COLOR_TEXT
	btn.Font = ShdUiTheme.Fonts.Heavy
	btn.TextSize = if primary then 13 else 11
	btn.TextWrapped = true
	btn.Text = label
	btn.AutoButtonColor = true
	btn.ZIndex = 5
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if primary then 1.8 else 1.2
	stroke.Color = if primary then COLOR_ACCENT else COLOR_BORDER
	stroke.Parent = btn

	return btn, stroke
end

-- Variasi B compact Mini Guard Wheel for right-thumb slide or tap direction switching
local function buildMiniGuardWheel(
	parent: Instance,
	onGuardSelect: (dir: GuardDirection) -> ()
): (Frame, { [GuardDirection]: TextButton }, { [GuardDirection]: UIStroke })
	local wheel = Instance.new("Frame")
	wheel.Name = "MiniGuardWheel_VariasiB"
	MobileHudLayout.PlaceThumb(wheel, "GuardWheel")
	wheel.BackgroundColor3 = COLOR_BG
	wheel.BackgroundTransparency = 0.24
	wheel.ZIndex = 5
	wheel.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = wheel

	local outerStroke = Instance.new("UIStroke")
	outerStroke.Thickness = 2.0
	outerStroke.Color = COLOR_BORDER
	outerStroke.Parent = wheel

	local sectorDefs: { { Dir: GuardDirection, Label: string, Pos: UDim2 } } = {
		{ Dir = "Top", Label = "TOP", Pos = UDim2.new(0.5, 0, 0.25, 0) },
		{ Dir = "Left", Label = "L", Pos = UDim2.new(0.25, 0, 0.72, 0) },
		{ Dir = "Right", Label = "R", Pos = UDim2.new(0.75, 0, 0.72, 0) },
	}

	local btns: { [GuardDirection]: TextButton } = {} :: any
	local strokes: { [GuardDirection]: UIStroke } = {} :: any

	for _, def in sectorDefs do
		local b = Instance.new("TextButton")
		b.Name = "GuardPad_" .. def.Dir
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = def.Pos
		b.Size = UDim2.fromOffset(48, 44)
		b.BackgroundColor3 = COLOR_SURFACE
		b.BackgroundTransparency = 0.12
		b.TextColor3 = COLOR_TEXT
		b.Font = ShdUiTheme.Fonts.Mono
		b.TextSize = 14
		b.Text = def.Label
		b.ZIndex = 6
		b.Parent = wheel

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = b

		local s = Instance.new("UIStroke")
		s.Thickness = 1.2
		s.Color = COLOR_BORDER
		s.Parent = b

		b.Activated:Connect(function()
			onGuardSelect(def.Dir)
		end)

		btns[def.Dir] = b
		strokes[def.Dir] = s
	end

	-- Also allow smooth continuous thumb sliding across the wheel without lifting finger
	local activeSlideTouch: InputObject? = nil
	local function resolveSlidePoint(pos: Vector3)
		local absPos = wheel.AbsolutePosition
		local absSize = wheel.AbsoluteSize
		local cx = absPos.X + absSize.X * 0.5
		local cy = absPos.Y + absSize.Y * 0.5
		local dx = pos.X - cx
		local dy = pos.Y - cy
		if math.sqrt(dx * dx + dy * dy) < 10.0 then
			return
		end
		if dy < -8.0 and math.abs(dy) >= math.abs(dx) * 0.75 then
			onGuardSelect("Top")
		elseif dx < 0.0 then
			onGuardSelect("Left")
		else
			onGuardSelect("Right")
		end
	end

	wheel.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			activeSlideTouch = input
			resolveSlidePoint(input.Position)
		end
	end)
	wheel.InputChanged:Connect(function(input: InputObject)
		if activeSlideTouch == input then
			resolveSlidePoint(input.Position)
		end
	end)
	wheel.InputEnded:Connect(function(input: InputObject)
		if activeSlideTouch == input then
			activeSlideTouch = nil
		end
	end)

	return wheel, btns, strokes
end

function MobileControlsClient.new(callbacks: MobileControlsCallbacks): MobileControlsClient
	local connections: { RBXScriptConnection } = {}
	local destroyed = false
	local touchEnabled = UserInputService.TouchEnabled

	-- Only build touch overlay when TouchEnabled is true (includes Roblox Studio Device Emulator)
	if not touchEnabled then
		local noop = {} :: MobileControlsClient
		function noop:Destroy() end
		return noop
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BeyondTheWall_MobileControls"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 22
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		gui.Parent = playerGui
	end

	local moveTouch: InputObject? = nil
	local moveOrigin = Vector2.zero
	local mobileSprinting = false
	local adsActiveLocal = false

	local function setLocalAnalogWalk(active: boolean)
		local char = localPlayer.Character
		if char and (char:GetAttribute("MobileAnalogWalk") == true) ~= active then
			char:SetAttribute("MobileAnalogWalk", active)
		end
	end

	local function setMobileSprintActive(active: boolean)
		if mobileSprinting == active then
			return
		end
		mobileSprinting = active
		if active then
			setLocalAnalogWalk(false)
		end
		if callbacks.OnSprintChanged then
			callbacks.OnSprintChanged(active)
		end
	end

	-- 1. Melee Unlocked (Free-Flow) Cluster
	local meleeFreeFrame = Instance.new("Frame")
	meleeFreeFrame.Name = "MeleeFreeFlowCluster"
	meleeFreeFrame.Size = UDim2.fromScale(1, 1)
	meleeFreeFrame.BackgroundTransparency = 1
	meleeFreeFrame.Visible = false
	meleeFreeFrame.Parent = gui

	local ffLightBtn = makeRoundButton(meleeFreeFrame, "FreeFlowLight", "ATK", "Primary", true)
	local ffHeavyBtn = makeRoundButton(meleeFreeFrame, "FreeFlowHeavy", "HEAVY", "Secondary", false)
	local ffLockBtn = makeRoundButton(meleeFreeFrame, "FreeFlowLockOn", "LOCK", "Reload", false)
	local ffDodgeBtn = makeRoundButton(meleeFreeFrame, "FreeFlowDodge", "DODGE", "Dodge", false)

	ffLightBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnFreeFlowLight()
	end)
	ffHeavyBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnFreeFlowHeavy()
	end)
	ffLockBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnDuelToggleLock()
	end)
	ffDodgeBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		if callbacks.OnQuickDodge then
			callbacks.OnQuickDodge()
		end
	end)

	-- 2. Melee Locked-On (For Honor Core + Variasi B Mini Guard Wheel) Cluster
	local duelFrame = Instance.new("Frame")
	duelFrame.Name = "MeleeDuelCluster"
	duelFrame.Size = UDim2.fromScale(1, 1)
	duelFrame.BackgroundTransparency = 1
	duelFrame.Visible = false
	duelFrame.Parent = gui

	local _wheel, wheelBtns, wheelStrokes = buildMiniGuardWheel(duelFrame, callbacks.OnDuelSetGuard)
	local duelParryBtn, duelParryStroke = makeRoundButton(duelFrame, "DuelParryHeavy", "PARRY\nHVY", "Secondary", false)
	local duelLightBtn, duelLightStroke = makeRoundButton(duelFrame, "DuelLight", "ATK", "Primary", true)
	local duelDodgeBtn = makeRoundButton(duelFrame, "DuelDodge", "DODGE", "Dodge", false)
	local duelUnlockBtn = makeRoundButton(duelFrame, "DuelUnlock", "FREE", "Reload", false)

	duelParryBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnDuelHeavyOrParry()
	end)
	duelLightBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnDuelLight()
	end)
	duelDodgeBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnDuelDodge()
	end)
	duelUnlockBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnDuelToggleLock()
	end)

	-- 3. Ballistic Gun Cluster (Fire + Aim-While-Firing Drag, ADS, Reload + Live Ammo, Right-Half Touch Look)
	local gunFrame = Instance.new("Frame")
	gunFrame.Name = "BallisticGunCluster"
	gunFrame.Size = UDim2.fromScale(1, 1)
	gunFrame.BackgroundTransparency = 1
	gunFrame.Visible = false
	gunFrame.Parent = gui

	local lookPad = Instance.new("Frame")
	lookPad.Name = "RightTouchLookPad"
	lookPad.Position = UDim2.fromScale(0.45, 0.12)
	lookPad.Size = UDim2.fromScale(0.55, 0.88)
	lookPad.BackgroundTransparency = 1
	lookPad.ZIndex = 1
	lookPad.Parent = gunFrame

	local gunFireBtn = makeRoundButton(gunFrame, "GunFire", "FIRE", "Primary", true)
	local gunAdsBtn, gunAdsStroke = makeRoundButton(gunFrame, "GunAds", "ADS", "Secondary", false)
	local gunReloadBtn = makeRoundButton(gunFrame, "GunReload", "RLD", "Reload", false)
	local gunDodgeBtn = makeRoundButton(gunFrame, "GunQuickDodge", "DODGE", "Dodge", false)
	local gunSteadyBtn, gunSteadyStroke = makeRoundButton(gunFrame, "GunScopeSteady", "STEADY", "Steady", false)
	gunSteadyBtn.Visible = false

	local steadyTouch: InputObject? = nil
	local steadyPressedAt = 0.0
	local steadyToggledLatch = false
	local function syncMobileHoldBreath(active: boolean)
		if (localPlayer:GetAttribute("MobileHoldBreath") == true) ~= active then
			localPlayer:SetAttribute("MobileHoldBreath", active)
		end
		gunSteadyBtn.BackgroundColor3 = if active then COLOR_ACCENT else COLOR_BG
		gunSteadyBtn.TextColor3 = if active then COLOR_ACCENT_INK else COLOR_TEXT
		gunSteadyStroke.Color = if active then COLOR_PARRY else COLOR_BORDER
	end

	gunSteadyBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			steadyTouch = input
			steadyPressedAt = os.clock()
			if not steadyToggledLatch then
				syncMobileHoldBreath(true)
			end
		end
	end)
	gunSteadyBtn.InputEnded:Connect(function(input: InputObject)
		if input == steadyTouch then
			steadyTouch = nil
			local heldSec = os.clock() - steadyPressedAt
			if heldSec < 0.24 then
				steadyToggledLatch = not steadyToggledLatch
				syncMobileHoldBreath(steadyToggledLatch)
			else
				steadyToggledLatch = false
				syncMobileHoldBreath(false)
			end
		end
	end)
	gunDodgeBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		if callbacks.OnQuickDodge then
			callbacks.OnQuickDodge()
		end
	end)

	local lookTouch: InputObject? = nil
	local lookLastPos: Vector3? = nil
	lookPad.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and not lookTouch then
			lookTouch = input
			lookLastPos = input.Position
		end
	end)
	lookPad.InputChanged:Connect(function(input: InputObject)
		if input == lookTouch and lookLastPos then
			local delta = input.Position - lookLastPos
			lookLastPos = input.Position
			callbacks.OnTouchLookDelta(delta.X * 1.45, delta.Y * 1.45)
		end
	end)
	lookPad.InputEnded:Connect(function(input: InputObject)
		if input == lookTouch then
			lookTouch = nil
			lookLastPos = nil
		end
	end)

	-- Aim-while-firing support on the FIRE button
	local fireTouch: InputObject? = nil
	local fireLastPos: Vector3? = nil
	gunFireBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			fireTouch = input
			fireLastPos = input.Position
			setMobileSprintActive(false)
			callbacks.OnGunFireHeld(true)
		end
	end)
	gunFireBtn.InputChanged:Connect(function(input: InputObject)
		if input == fireTouch and fireLastPos then
			local delta = input.Position - fireLastPos
			fireLastPos = input.Position
			if delta.Magnitude > 0.5 then
				callbacks.OnTouchLookDelta(delta.X * 1.35, delta.Y * 1.35)
			end
		end
	end)
	gunFireBtn.InputEnded:Connect(function(input: InputObject)
		if input == fireTouch then
			fireTouch = nil
			fireLastPos = nil
			callbacks.OnGunFireHeld(false)
		end
	end)

	-- PUBG-style Mobile THROW override button (replaces Primary FIRE/ATK button while throwable is armed)
	local mobileThrowBtn, mobileThrowStroke = makeRoundButton(gui, "MobileThrowPrimary", "THROW", "Primary", true)
	mobileThrowBtn.ZIndex = 14
	mobileThrowBtn.Visible = false

	local mobileThrowCancelBtn = makeRoundButton(gui, "MobileThrowCancel", "CANCEL", "Secondary", false)
	mobileThrowCancelBtn.ZIndex = 14
	mobileThrowCancelBtn.Visible = false

	local throwTouch: InputObject? = nil
	local throwLastPos: Vector3? = nil
	mobileThrowBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			throwTouch = input
			throwLastPos = input.Position
			setMobileSprintActive(false)
			localPlayer:SetAttribute("ShdThrowableMobileHold", true)
		end
	end)
	mobileThrowBtn.InputChanged:Connect(function(input: InputObject)
		if input == throwTouch and throwLastPos then
			local delta = input.Position - throwLastPos
			throwLastPos = input.Position
			if delta.Magnitude > 0.5 then
				callbacks.OnTouchLookDelta(delta.X * 1.35, delta.Y * 1.35)
			end
		end
	end)
	mobileThrowBtn.InputEnded:Connect(function(input: InputObject)
		if input == throwTouch then
			throwTouch = nil
			throwLastPos = nil
			localPlayer:SetAttribute("ShdThrowableMobileHold", false)
		end
	end)
	mobileThrowCancelBtn.Activated:Connect(function()
		throwTouch = nil
		throwLastPos = nil
		localPlayer:SetAttribute("ShdThrowableMobileHold", false)
		localPlayer:SetAttribute("ShdThrowableArmed", false)
	end)

	local function syncMobileThrowOverlay()
		local armed = localPlayer:GetAttribute("ShdThrowableArmed") == true
		mobileThrowBtn.Visible = armed
		mobileThrowCancelBtn.Visible = armed
		if armed then
			local isAcid = localPlayer:GetAttribute("ActiveThrowableKind") == "AcidVial"
			mobileThrowStroke.Color = if isAcid then ShdUiTheme.Colors.AcidLime else COLOR_ACCENT
		end
	end
	localPlayer:GetAttributeChangedSignal("ShdThrowableArmed"):Connect(syncMobileThrowOverlay)
	localPlayer:GetAttributeChangedSignal("ActiveThrowableKind"):Connect(syncMobileThrowOverlay)
	syncMobileThrowOverlay()

	gunAdsBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		local active = callbacks.OnGunToggleAds()
		adsActiveLocal = active
		gunAdsBtn.BackgroundColor3 = if active then COLOR_ACCENT else COLOR_BG
		gunAdsBtn.TextColor3 = if active then COLOR_ACCENT_INK else COLOR_TEXT
		gunAdsStroke.Color = if active then COLOR_PARRY else COLOR_BORDER
	end)
	gunReloadBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnGunReload()
	end)

	-- 4. Always-accessible Monster Focus Scan & Unarmed Dodge buttons outside SafeShelter (>= 44px tap targets)
	local scanBtn, scanStroke = makeRoundButton(gui, "MonsterFocusScanBtn", "SCAN", nil, false)
	MobileHudLayout.PlaceTopRight(scanBtn, "Scan", ShdUiTheme.GetSafeTopInsetY())
	scanBtn.Visible = false
	scanBtn.Activated:Connect(function()
		if callbacks.OnMonsterFocusScan then
			callbacks.OnMonsterFocusScan()
		end
	end)

	local unarmedDodgeFrame = Instance.new("Frame")
	unarmedDodgeFrame.Name = "UnarmedControlsCluster"
	unarmedDodgeFrame.AnchorPoint = Vector2.zero
	unarmedDodgeFrame.Position = UDim2.fromScale(0, 0)
	unarmedDodgeFrame.Size = UDim2.fromScale(1, 1)
	unarmedDodgeFrame.BackgroundTransparency = 1
	unarmedDodgeFrame.BorderSizePixel = 0
	unarmedDodgeFrame.Active = false
	unarmedDodgeFrame.Parent = gui

	local unarmedDodgeBtn = makeRoundButton(
		unarmedDodgeFrame,
		"UnarmedQuickDodgeBtn",
		"DODGE",
		"Dodge",
		false
	)
	unarmedDodgeBtn.Visible = false

	local stanceBtn = Instance.new("TextButton")
	stanceBtn.Name = "MobileStanceBtn"
	MobileHudLayout.PlaceThumb(stanceBtn, "Stance")
	stanceBtn.BackgroundColor3 = COLOR_BG
	stanceBtn.BackgroundTransparency = 0.14
	stanceBtn.BorderSizePixel = 0
	stanceBtn.Text = ""
	stanceBtn.AutoButtonColor = false
	stanceBtn.ClipsDescendants = true
	stanceBtn.Visible = false
	stanceBtn.ZIndex = 5
	stanceBtn.Parent = gui

	local stanceCorner = Instance.new("UICorner")
	stanceCorner.CornerRadius = UDim.new(1, 0)
	stanceCorner.Parent = stanceBtn

	local stanceStroke = Instance.new("UIStroke")
	stanceStroke.Thickness = 1.3
	stanceStroke.Color = COLOR_BORDER
	stanceStroke.Transparency = 0.2
	stanceStroke.Parent = stanceBtn

	local stanceMainLbl = Instance.new("TextLabel")
	stanceMainLbl.Name = "MainLabel"
	stanceMainLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	stanceMainLbl.Position = UDim2.new(0.5, 0, 0.42, 0)
	stanceMainLbl.Size = UDim2.new(1, -6, 0, 14)
	stanceMainLbl.BackgroundTransparency = 1
	stanceMainLbl.Font = ShdUiTheme.Fonts.Heavy
	stanceMainLbl.TextSize = 9
	stanceMainLbl.TextColor3 = COLOR_TEXT
	stanceMainLbl.Text = "STANCE"
	stanceMainLbl.ZIndex = 6
	stanceMainLbl.Parent = stanceBtn

	local stanceSubLbl = Instance.new("TextLabel")
	stanceSubLbl.Name = "SubLabel"
	stanceSubLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	stanceSubLbl.Position = UDim2.new(0.5, 0, 0.68, 0)
	stanceSubLbl.Size = UDim2.new(1, -6, 0, 10)
	stanceSubLbl.BackgroundTransparency = 1
	stanceSubLbl.Font = ShdUiTheme.Fonts.Mono
	stanceSubLbl.TextSize = 7
	stanceSubLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	stanceSubLbl.Text = "HOLD:PRN"
	stanceSubLbl.ZIndex = 6
	stanceSubLbl.Parent = stanceBtn

	local stanceHoldFill = Instance.new("Frame")
	stanceHoldFill.Name = "HoldProgressFill"
	stanceHoldFill.AnchorPoint = Vector2.new(0, 1)
	stanceHoldFill.Position = UDim2.fromScale(0, 1)
	stanceHoldFill.Size = UDim2.new(0, 0, 0, 3)
	stanceHoldFill.BackgroundColor3 = COLOR_ACCENT
	stanceHoldFill.BorderSizePixel = 0
	stanceHoldFill.Visible = false
	stanceHoldFill.ZIndex = 7
	stanceHoldFill.Parent = stanceBtn

	local stanceTouch: InputObject? = nil
	local stancePressedAt = 0.0
	local stanceHoldFired = false

	table.insert(
		connections,
		stanceBtn.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				stanceTouch = input
				stancePressedAt = os.clock()
				stanceHoldFired = false
				stanceHoldFill.Size = UDim2.new(0, 0, 0, 3)
				stanceHoldFill.Visible = callbacks.OnToggleProne ~= nil
			end
		end)
	)
	table.insert(
		connections,
		stanceBtn.InputEnded:Connect(function(input: InputObject)
			if input ~= stanceTouch then
				return
			end
			stanceTouch = nil
			stanceHoldFill.Visible = false
			if stanceHoldFired then
				return
			end
			setMobileSprintActive(false)
			local char = localPlayer.Character
			local isProne = char ~= nil and char:GetAttribute("SurvivalProneToggled") == true
			if isProne and callbacks.OnToggleProne then
				callbacks.OnToggleProne()
			elseif callbacks.OnToggleCrouch then
				callbacks.OnToggleCrouch()
			end
		end)
	)

	-- 5. PUBG Mobile 3-Zone Left-Thumbstick Drag-Up Sprint Tether & Lock Pill
	local sprintGuide = Instance.new("Frame")
	sprintGuide.Name = "PubgSprintDragGuide"
	sprintGuide.Size = UDim2.fromOffset(88, 160)
	sprintGuide.AnchorPoint = Vector2.new(0.5, 1.0)
	sprintGuide.BackgroundTransparency = 1
	sprintGuide.Visible = false
	sprintGuide.ZIndex = 4
	sprintGuide.Parent = gui

	local tetherTrack = Instance.new("Frame")
	tetherTrack.Name = "TetherTrack"
	tetherTrack.AnchorPoint = Vector2.new(0.5, 1.0)
	tetherTrack.Position = UDim2.new(0.5, 0, 1, -8)
	tetherTrack.Size = UDim2.fromOffset(3, 92)
	tetherTrack.BackgroundColor3 = COLOR_BORDER
	tetherTrack.BackgroundTransparency = 0.45
	tetherTrack.BorderSizePixel = 0
	tetherTrack.ZIndex = 4
	tetherTrack.Parent = sprintGuide

	local tetherFill = Instance.new("Frame")
	tetherFill.Name = "TetherFill"
	tetherFill.AnchorPoint = Vector2.new(0.5, 1.0)
	tetherFill.Position = UDim2.new(0.5, 0, 1, 0)
	tetherFill.Size = UDim2.new(1, 0, 0, 0)
	tetherFill.BackgroundColor3 = COLOR_ACCENT
	tetherFill.BorderSizePixel = 0
	tetherFill.ZIndex = 5
	tetherFill.Parent = tetherTrack

	local sprintPill = Instance.new("TextLabel")
	sprintPill.Name = "SprintLockPill"
	sprintPill.AnchorPoint = Vector2.new(0.5, 0.5)
	sprintPill.Position = UDim2.new(0.5, 0, 0, 16)
	sprintPill.Size = UDim2.fromOffset(82, 26)
	sprintPill.BackgroundColor3 = COLOR_BG
	sprintPill.BackgroundTransparency = 0.14
	sprintPill.Font = ShdUiTheme.Fonts.Mono
	sprintPill.TextSize = 12
	sprintPill.TextColor3 = COLOR_TEXT
	sprintPill.Text = "^ SPRINT"
	sprintPill.ZIndex = 6
	sprintPill.Parent = sprintGuide

	local pillCorner = Instance.new("UICorner")
	pillCorner.CornerRadius = UDim.new(0, 4)
	pillCorner.Parent = sprintPill

	local pillStroke = Instance.new("UIStroke")
	pillStroke.Thickness = 1.4
	pillStroke.Color = COLOR_BORDER
	pillStroke.Parent = sprintPill

	unarmedDodgeBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		if callbacks.OnQuickDodge then
			callbacks.OnQuickDodge()
		end
	end)

	local function isLeftThumbstickStart(pos: Vector3): boolean
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		if pos.X > vp.X * 0.45 or pos.Y < vp.Y * 0.28 then
			return false
		end
		if localPlayer:GetAttribute("ShdTerminalOpen") == true then
			return false
		end
		local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			local hits = pg:GetGuiObjectsAtPosition(pos.X, pos.Y)
			for _, obj in hits do
				if obj:IsA("GuiButton") and obj.Visible then
					local screenAnc = obj:FindFirstAncestorOfClass("ScreenGui")
					if screenAnc and screenAnc.Name ~= "TouchGui" then
						return false
					end
				end
			end
			local touchGui = pg:FindFirstChild("TouchGui")
			local ctrlFrame = if touchGui then touchGui:FindFirstChild("TouchControlFrame") else nil
			local stickFrame = if ctrlFrame
				then (ctrlFrame:FindFirstChild("DynamicThumbstickFrame") or ctrlFrame:FindFirstChild("ThumbstickFrame"))
				else nil
			if stickFrame and stickFrame:IsA("GuiObject") and stickFrame.Visible then
				local ap = stickFrame.AbsolutePosition
				local as = stickFrame.AbsoluteSize
				return pos.X >= ap.X and pos.X <= (ap.X + as.X) and pos.Y >= ap.Y and pos.Y <= (ap.Y + as.Y)
			end
		end
		return pos.X <= vp.X * 0.42 and pos.Y >= vp.Y * 0.36
	end

	local function resolveTouchThumbstickRadiusPx(fallbackPx: number): number
		local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			local touchGui = pg:FindFirstChild("TouchGui")
			local ctrlFrame = if touchGui then touchGui:FindFirstChild("TouchControlFrame") else nil
			local stickFrame = if ctrlFrame
				then (ctrlFrame:FindFirstChild("DynamicThumbstickFrame") or ctrlFrame:FindFirstChild("ThumbstickFrame"))
				else nil
			if stickFrame and stickFrame:IsA("GuiObject") and stickFrame.AbsoluteSize.X > 24 then
				return math.clamp(stickFrame.AbsoluteSize.X * 0.5, 46.0, 92.0)
			end
		end
		return fallbackPx
	end

	local function isMobileSprintBlocked(): boolean
		if callbacks.IsDuelLockedOn() or fireTouch ~= nil or adsActiveLocal then
			return true
		end
		if localPlayer:GetAttribute("ShdIsAiming") == true or localPlayer:GetAttribute("ShdTriggerHeld") == true then
			return true
		end
		local reloadPend = localPlayer:GetAttribute("ShdReloadPendingUntil")
		if typeof(reloadPend) == "number" and os.clock() < reloadPend then
			return true
		end
		local char = localPlayer.Character
		if not char then
			return true
		end
		local tool = char:FindFirstChildOfClass("Tool")
		if tool and tool:GetAttribute(ATTR.IsReloading) == true then
			return true
		end
		local stamAttr = char:GetAttribute(ATTR.DuelStamina)
		local minStam = if mobileSprinting
			then DuelConfig.Stamina.SprintStopFloorStamina + 0.25
			else DuelConfig.Stamina.SprintMinStartStamina
		if typeof(stamAttr) == "number" and stamAttr < minStam then
			return true
		end
		return false
	end

	local function evaluateMoveThumbstick(pos: Vector3)
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local sprintThresholdPx = math.clamp(vp.Y * 0.19, 96.0, 148.0)
		local stickRadiusPx = resolveTouchThumbstickRadiusPx(sprintThresholdPx * 0.58)
		local walkMaxPx = stickRadiusPx * 0.52
		local releaseDy = -sprintThresholdPx * 0.58

		local dx = pos.X - moveOrigin.X
		local dy = pos.Y - moveOrigin.Y
		local dist = math.sqrt(dx * dx + dy * dy)
		local inForwardCone = dy < -20.0 and math.abs(dx) <= (math.abs(dy) * 1.05 + 10.0)
		local sprintBlocked = isMobileSprintBlocked()

		if sprintBlocked then
			setMobileSprintActive(false)
		elseif not mobileSprinting then
			if inForwardCone and dy <= -sprintThresholdPx then
				setMobileSprintActive(true)
			end
		else
			local keepCone = dy <= releaseDy and math.abs(dx) <= math.max(math.abs(dy) * 1.35, 68.0)
			if not keepCone then
				setMobileSprintActive(false)
			end
		end

		local isSlowWalk = not mobileSprinting and dist > 6.0 and dist < walkMaxPx
		setLocalAnalogWalk(isSlowWalk)

		local showGuide = not sprintBlocked and (mobileSprinting or (inForwardCone and dy <= -28.0))
		sprintGuide.Visible = showGuide
		if showGuide then
			local guideHeight = sprintThresholdPx + 26.0
			sprintGuide.Size = UDim2.fromOffset(88, math.floor(guideHeight + 0.5))
			sprintGuide.Position = UDim2.fromOffset(math.floor(moveOrigin.X + 0.5), math.floor(moveOrigin.Y + 0.5))
			tetherTrack.Size = UDim2.fromOffset(3, math.max(36, math.floor(sprintThresholdPx - 24.0)))
			local progress = math.clamp(-dy / sprintThresholdPx, 0.0, 1.0)
			tetherFill.Size = UDim2.new(1, 0, if mobileSprinting then 1.0 else progress, 0)
			if mobileSprinting then
				sprintPill.BackgroundColor3 = COLOR_ACCENT
				sprintPill.TextColor3 = COLOR_ACCENT_INK
				sprintPill.Text = "SPRINT"
				pillStroke.Color = COLOR_PARRY
			else
				sprintPill.BackgroundColor3 = COLOR_BG
				sprintPill.TextColor3 = COLOR_TEXT
				sprintPill.Text = "^ SPRINT"
				pillStroke.Color = if progress > 0.72 then COLOR_ACCENT else COLOR_BORDER
			end
		end
	end

	table.insert(
		connections,
		UserInputService.TouchStarted:Connect(function(input: InputObject)
			if moveTouch == nil and input ~= lookTouch and input ~= fireTouch and isLeftThumbstickStart(input.Position) then
				moveTouch = input
				moveOrigin = Vector2.new(input.Position.X, input.Position.Y)
				evaluateMoveThumbstick(input.Position)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.TouchMoved:Connect(function(input: InputObject)
			if input == moveTouch then
				evaluateMoveThumbstick(input.Position)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.TouchEnded:Connect(function(input: InputObject)
			if input == moveTouch then
				moveTouch = nil
				sprintGuide.Visible = false
				setLocalAnalogWalk(false)
				setMobileSprintActive(false)
			end
		end)
	)

	local function getEquippedTool(): Tool?
		local char = localPlayer.Character
		if not char then
			return nil
		end
		return char:FindFirstChildOfClass("Tool")
	end

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if destroyed then
				return
			end
			if not gui.Parent then
				local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
				if pg then
					gui.Parent = pg
				end
			end

			local hidden = localPlayer:GetAttribute("ShdTerminalOpen") == true
			if gui.Enabled == hidden then
				gui.Enabled = not hidden
				if hidden and fireTouch ~= nil then
					fireTouch = nil
					fireLastPos = nil
					callbacks.OnGunFireHeld(false)
				end
			end

			local tool = getEquippedTool()
			local holdingBlade = tool ~= nil and MeleeConfig.IsDuelBlade(tool)
			local holdingGun = tool ~= nil and WeaponConfig.IsBallisticGun(tool)
			local lockedOn = holdingBlade and callbacks.IsDuelLockedOn()

			meleeFreeFrame.Visible = holdingBlade and not lockedOn
			duelFrame.Visible = holdingBlade and lockedOn
			gunFrame.Visible = holdingGun

			if not holdingGun and fireTouch ~= nil then
				fireTouch = nil
				fireLastPos = nil
				callbacks.OnGunFireHeld(false)
			end
			if not holdingGun and adsActiveLocal then
				adsActiveLocal = false
				gunAdsBtn.BackgroundColor3 = COLOR_BG
				gunAdsBtn.TextColor3 = COLOR_TEXT
				gunAdsStroke.Color = COLOR_BORDER
			elseif holdingGun then
				local liveAds = localPlayer:GetAttribute("ShdIsAiming") == true
				if adsActiveLocal ~= liveAds then
					adsActiveLocal = liveAds
					gunAdsBtn.BackgroundColor3 = if liveAds then COLOR_ACCENT else COLOR_BG
					gunAdsBtn.TextColor3 = if liveAds then COLOR_ACCENT_INK else COLOR_TEXT
					gunAdsStroke.Color = if liveAds then COLOR_PARRY else COLOR_BORDER
				end
			end
			if mobileSprinting and isMobileSprintBlocked() then
				setMobileSprintActive(false)
				sprintGuide.Visible = false
			end

			if duelFrame.Visible then
				local curGuard = callbacks.GetDuelGuard()
				for _, dir in DuelConfig.Directions do
					local isCur = (dir == curGuard)
					wheelBtns[dir].BackgroundColor3 = if isCur then COLOR_ACCENT else COLOR_SURFACE
					wheelBtns[dir].TextColor3 = if isCur then COLOR_ACCENT_INK else COLOR_TEXT
					wheelStrokes[dir].Color = if isCur then COLOR_ACCENT else COLOR_BORDER
				end

				local char = localPlayer.Character
				local guardBroken = char ~= nil and char:GetAttribute(ATTR.GuardBroken) == true
				local inParry = callbacks.IsDuelParryWindow()
				local enemyBroken = callbacks.IsDuelEnemyBroken()
				if guardBroken then
					duelParryBtn.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
					duelParryBtn.TextColor3 = ShdUiTheme.Colors.CriticalRed
					duelParryStroke.Thickness = 2.0
					duelParryBtn.Text = "GUARD\nBROKEN"
					duelDodgeBtn.BackgroundColor3 = COLOR_ACCENT
					duelDodgeBtn.TextColor3 = COLOR_ACCENT_INK
				elseif inParry then
					duelParryBtn.BackgroundColor3 = COLOR_PARRY
					duelParryBtn.TextColor3 = COLOR_ACCENT_INK
					duelParryStroke.Thickness = 3.2
					duelParryBtn.Text = "PARRY"
					duelDodgeBtn.BackgroundColor3 = COLOR_BG
					duelDodgeBtn.TextColor3 = COLOR_TEXT
				else
					duelParryBtn.BackgroundColor3 = COLOR_BG
					duelParryBtn.TextColor3 = COLOR_TEXT
					duelParryStroke.Thickness = 2.2
					duelParryBtn.Text = "PARRY\nHVY"
					duelDodgeBtn.BackgroundColor3 = COLOR_BG
					duelDodgeBtn.TextColor3 = COLOR_TEXT
				end

				if enemyBroken then
					duelLightBtn.BackgroundColor3 = COLOR_PARRY
					duelLightBtn.TextColor3 = COLOR_ACCENT_INK
					duelLightStroke.Color = COLOR_PARRY
					duelLightStroke.Thickness = 3.0
					duelLightBtn.Text = "COMBO!"
				else
					duelLightBtn.BackgroundColor3 = COLOR_ACCENT
					duelLightBtn.TextColor3 = COLOR_ACCENT_INK
					duelLightStroke.Color = COLOR_ACCENT
					duelLightStroke.Thickness = 1.8
					duelLightBtn.Text = "ATK"
				end
			end

			if gunFrame.Visible and tool then
				local stats = WeaponConfig.ReadFromTool(tool)
				local ammoAttr = tool:GetAttribute(ATTR.AmmoInMag)
				local reloading = tool:GetAttribute(ATTR.IsReloading) == true
				local ammo = if typeof(ammoAttr) == "number" then math.floor(ammoAttr) else stats.MagSize
				gunReloadBtn.Text = if reloading then "RLD..." else string.format("RLD\n%d/%d", ammo, stats.MagSize)
				gunReloadBtn.TextColor3 = if ammo == 0 then COLOR_ACCENT else COLOR_TEXT
				gunAdsBtn.Text = if stats.DirectScope then "SCOPE" else "ADS"
				local scopeOn = localPlayer:GetAttribute("ShdScopeZoomActive") == true
				gunSteadyBtn.Visible = scopeOn
				if not scopeOn and (steadyToggledLatch or localPlayer:GetAttribute("MobileHoldBreath") == true) then
					steadyToggledLatch = false
					steadyTouch = nil
					syncMobileHoldBreath(false)
				end
			elseif gunSteadyBtn.Visible or localPlayer:GetAttribute("MobileHoldBreath") == true then
				gunSteadyBtn.Visible = false
				steadyToggledLatch = false
				steadyTouch = nil
				syncMobileHoldBreath(false)
			end

			local char = localPlayer.Character
			local terminalOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
			local inSafe = char ~= nil and char:GetAttribute(ATTR.CurrentZone) == "SafeShelter"
			unarmedDodgeBtn.Visible = char ~= nil and not terminalOpen and not inSafe and not holdingBlade and not holdingGun

			local showStanceBtn = char ~= nil
				and not terminalOpen
				and (callbacks.OnToggleCrouch ~= nil or callbacks.OnToggleProne ~= nil)
			stanceBtn.Visible = showStanceBtn
			if not showStanceBtn and stanceTouch ~= nil then
				stanceTouch = nil
				stanceHoldFired = false
				stanceHoldFill.Visible = false
			elseif showStanceBtn and stanceTouch ~= nil and callbacks.OnToggleProne ~= nil then
				local elapsed = os.clock() - stancePressedAt
				local ratio = math.clamp(elapsed / STANCE_HOLD_SEC, 0, 1)
				stanceHoldFill.Size = UDim2.new(ratio, 0, 0, 3)
				if elapsed >= STANCE_HOLD_SEC and not stanceHoldFired then
					stanceHoldFired = true
					stanceHoldFill.Visible = false
					setMobileSprintActive(false)
					callbacks.OnToggleProne()
				end
			end
			if showStanceBtn and char then
				local isProne = char:GetAttribute("SurvivalProneToggled") == true
				local isCrouch = not isProne and char:GetAttribute("SurvivalIsWalkToggled") == true
				if isProne then
					stanceStroke.Color = COLOR_ACCENT
					stanceBtn.BackgroundColor3 = ShdUiTheme.Colors.OrangeDim
					stanceMainLbl.Text = "PRONE"
					stanceMainLbl.TextColor3 = COLOR_ACCENT
					stanceSubLbl.Text = "TAP:STAND"
				elseif isCrouch then
					stanceStroke.Color = ShdUiTheme.Colors.PostureCyan
					stanceBtn.BackgroundColor3 = ShdUiTheme.Colors.CyanBg
					stanceMainLbl.Text = "CROUCH"
					stanceMainLbl.TextColor3 = ShdUiTheme.Colors.PostureCyan
					stanceSubLbl.Text = "HOLD:PRN"
				else
					stanceStroke.Color = COLOR_BORDER
					stanceBtn.BackgroundColor3 = COLOR_BG
					stanceMainLbl.Text = "STANCE"
					stanceMainLbl.TextColor3 = COLOR_TEXT
					stanceSubLbl.Text = "HOLD:PRN"
				end
			end

			if callbacks.OnMonsterFocusScan then
				scanBtn.Visible = char ~= nil and not terminalOpen and not inSafe
				if scanBtn.Visible then
					local rem = if callbacks.GetMonsterScanRemaining then callbacks.GetMonsterScanRemaining() else 0
					if rem > 0.05 then
						scanBtn.Text = string.format("%.0fs", math.ceil(rem))
						scanStroke.Color = ShdUiTheme.Colors.PostureCyan
					else
						scanBtn.Text = "SCAN"
						scanStroke.Color = COLOR_BORDER
					end
				end
			end
		end)
	)

	local self = {} :: MobileControlsClient
	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		setLocalAnalogWalk(false)
		setMobileSprintActive(false)
		localPlayer:SetAttribute("MobileHoldBreath", false)
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		gui:Destroy()
	end
	return self
end

return MobileControlsClient
