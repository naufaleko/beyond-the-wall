--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SpecialWeaponsConfig = require(Shared:WaitForChild("WeaponsController"):WaitForChild("Config"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))
local DuelGyroController = require(script.Parent:WaitForChild("DuelGyroController"))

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
local COLOR_PRIMARY_BG = Color3.fromRGB(14, 12, 10)
local COLOR_SURFACE = ShdUiTheme.Colors.Surface
local COLOR_TEXT = ShdUiTheme.Colors.TextPrimary
local COLOR_SUBTEXT = ShdUiTheme.Colors.TextSecondary
local COLOR_ACCENT = ShdUiTheme.Colors.SignalOrange
local COLOR_ACCENT_INK = ShdUiTheme.Colors.OrangeInk
local COLOR_PARRY = Color3.fromRGB(255, 244, 204)
local COLOR_BORDER = ShdUiTheme.Colors.HairlineBright

-- Positions live in ui/MobileHudLayout; only behaviour tuning stays here
local STANCE_HOLD_SEC = 0.28

type RoundBtnVisual = {
	Icon: Frame,
	IconColor: Color3,
	SubLabel: TextLabel,
	InnerStroke: UIStroke?,
}

local buttonVisuals: { [TextButton]: RoundBtnVisual } = setmetatable({}, { __mode = "k" }) :: any

local function setRoundButtonVisual(
	btn: TextButton,
	stroke: UIStroke,
	subText: string?,
	iconColor: Color3,
	strokeColor: Color3,
	strokeThickness: number?,
	strokeTransparency: number?,
	bgColor: Color3?,
	bgTransparency: number?
)
	local vis = buttonVisuals[btn]
	if vis then
		if subText ~= nil then
			vis.SubLabel.Text = subText
		end
		vis.SubLabel.TextColor3 = iconColor
		-- Called every frame, so repaint the icon only on a real change
		if vis.IconColor ~= iconColor then
			vis.IconColor = iconColor
			ShdIcons.SetColor(vis.Icon, iconColor)
		end
		if vis.InnerStroke then
			vis.InnerStroke.Color = strokeColor
		end
	elseif subText ~= nil then
		btn.Text = subText
	end
	stroke.Color = strokeColor
	if strokeThickness ~= nil then
		stroke.Thickness = strokeThickness
	end
	if strokeTransparency ~= nil then
		stroke.Transparency = strokeTransparency
	end
	if bgColor ~= nil then
		btn.BackgroundColor3 = bgColor
	end
	if bgTransparency ~= nil then
		btn.BackgroundTransparency = bgTransparency
	end
end

local function makeRoundButton(
	parent: Instance,
	name: string,
	label: string,
	slot: string?,
	primary: boolean,
	iconKind: string?
): (TextButton, UIStroke)
	local btn = Instance.new("TextButton")
	btn.Name = name
	if slot then
		MobileHudLayout.PlaceThumb(btn, slot)
	end
	btn.BackgroundColor3 = if primary then COLOR_PRIMARY_BG else COLOR_BG
	btn.BackgroundTransparency = if primary then 0.22 else 0.34
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.ZIndex = 5
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if primary then 1.8 else 1.2
	stroke.Color = if primary then COLOR_ACCENT else COLOR_BORDER
	stroke.Transparency = if primary then 0.08 else 0.56
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	local innerStroke: UIStroke? = nil
	if primary then
		local inner = Instance.new("Frame")
		inner.Name = "InnerRing"
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		inner.Position = UDim2.fromScale(0.5, 0.5)
		inner.Size = UDim2.new(1, -8, 1, -8)
		inner.BackgroundTransparency = 1
		inner.ZIndex = 5
		inner.Parent = btn
		local ic = Instance.new("UICorner")
		ic.CornerRadius = UDim.new(1, 0)
		ic.Parent = inner
		local is = Instance.new("UIStroke")
		is.Thickness = 1.0
		is.Color = COLOR_ACCENT
		is.Transparency = 0.62
		is.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		is.Parent = inner
		innerStroke = is
	end

	local iconCol = if primary then COLOR_ACCENT else COLOR_TEXT
	local icon, subLbl = ShdIcons.Decorate(btn, iconKind or "Atk", label, iconCol, if primary then 27 else 20)
	subLbl.TextColor3 = if primary then COLOR_ACCENT else COLOR_SUBTEXT
	if primary then
		subLbl.Position = UDim2.new(0.5, 0, 1, -7)
	end

	buttonVisuals[btn] = {
		Icon = icon,
		IconColor = iconCol,
		SubLabel = subLbl,
		InnerStroke = innerStroke,
	}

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
	outerStroke.Thickness = 1.4
	outerStroke.Color = COLOR_BORDER
	outerStroke.Transparency = 0.52
	outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerStroke.Parent = wheel

	local sectorDefs: { { Dir: GuardDirection, Icon: string, Pos: UDim2 } } = {
		{ Dir = "Top", Icon = "Up", Pos = UDim2.new(0.5, 0, 0.25, 0) },
		{ Dir = "Left", Icon = "Left", Pos = UDim2.new(0.25, 0, 0.72, 0) },
		{ Dir = "Right", Icon = "Right", Pos = UDim2.new(0.75, 0, 0.72, 0) },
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
		b.Text = ""
		b.ZIndex = 6
		b.Parent = wheel
		local padIcon = ShdIcons.Create(b, def.Icon, 22, COLOR_TEXT, 7)
		b:GetPropertyChangedSignal("TextColor3"):Connect(function()
			ShdIcons.SetColor(padIcon, b.TextColor3)
		end)

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = b

		local s = Instance.new("UIStroke")
		s.Thickness = 1.1
		s.Color = COLOR_BORDER
		s.Transparency = 0.45
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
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
		local char = localPlayer.Character
		if char and (char:GetAttribute("MobileSprintRequested") == true) ~= active then
			char:SetAttribute("MobileSprintRequested", active)
		end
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

	-- 1. Melee Unlocked (Free-Flow & Special Melee) Cluster
	local meleeFreeFrame = Instance.new("Frame")
	meleeFreeFrame.Name = "MeleeFreeFlowCluster"
	meleeFreeFrame.Size = UDim2.fromScale(1, 1)
	meleeFreeFrame.BackgroundTransparency = 1
	meleeFreeFrame.Visible = false
	meleeFreeFrame.Parent = gui

	local ffLightBtn = makeRoundButton(meleeFreeFrame, "FreeFlowLight", "ATK", "Primary", true, "Atk")
	local ffHeavyBtn, ffHeavyStroke = makeRoundButton(meleeFreeFrame, "FreeFlowHeavy", "HEAVY", "Secondary", false, "Skill")
	local ffLockBtn = makeRoundButton(meleeFreeFrame, "FreeFlowLockOn", "LOCK", "Reload", false, "Lock")
	local ffDodgeBtn = makeRoundButton(meleeFreeFrame, "FreeFlowDodge", "DODGE", "Dodge", false, "Dodge")

	local holdingSpecialMeleeLocal = false
	local specialSkillTouch: InputObject? = nil

	local function fireSpecialWeaponInput(action: string)
		local existing = localPlayer:FindFirstChild("ShdSpecialWeaponInput")
		if existing and existing:IsA("BindableEvent") then
			existing:Fire(action)
			return
		end
		local created = Instance.new("BindableEvent")
		created.Name = "ShdSpecialWeaponInput"
		created.Parent = localPlayer
		created:Fire(action)
	end

	ffLightBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		if holdingSpecialMeleeLocal then
			fireSpecialWeaponInput("PrimaryAttack")
		else
			callbacks.OnFreeFlowLight()
		end
	end)
	ffHeavyBtn.Activated:Connect(function()
		if holdingSpecialMeleeLocal then
			return
		end
		setMobileSprintActive(false)
		callbacks.OnFreeFlowHeavy()
	end)
	ffHeavyBtn.InputBegan:Connect(function(input: InputObject)
		if not holdingSpecialMeleeLocal then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			specialSkillTouch = input
			setMobileSprintActive(false)
			fireSpecialWeaponInput("SkillPress")
		end
	end)
	ffHeavyBtn.InputEnded:Connect(function(input: InputObject)
		if input == specialSkillTouch then
			specialSkillTouch = nil
			fireSpecialWeaponInput("SkillRelease")
		end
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

	local wheel, wheelBtns, wheelStrokes = buildMiniGuardWheel(duelFrame, callbacks.OnDuelSetGuard)
	local duelGyro = DuelGyroController.new(callbacks.OnDuelSetGuard)
	local duelGyroBtn, duelGyroStroke = makeRoundButton(duelFrame, "DuelGyroToggle", "GYRO", nil, false, "Gyro")
	MobileHudLayout.PlaceTopRight(duelGyroBtn, "DuelGyro")
	local duelParryBtn, duelParryStroke = makeRoundButton(duelFrame, "DuelParryHeavy", "PARRY", "Secondary", false, "Parry")
	local duelLightBtn, duelLightStroke = makeRoundButton(duelFrame, "DuelLight", "ATK", "Primary", true, "Atk")
	local duelDodgeBtn, duelDodgeStroke = makeRoundButton(duelFrame, "DuelDodge", "DODGE", "Dodge", false, "Dodge")
	local duelUnlockBtn = makeRoundButton(duelFrame, "DuelUnlock", "FREE", "Reload", false, "Unlock")

	duelGyroBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		duelGyro:NotifyTapImpulse()
		if duelGyro:IsSupported() then
			duelGyro:SetEnabled(not duelGyro:IsEnabled())
		end
	end)
	duelParryBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		duelGyro:NotifyTapImpulse()
		callbacks.OnDuelHeavyOrParry()
	end)
	duelLightBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		duelGyro:NotifyTapImpulse()
		callbacks.OnDuelLight()
	end)
	duelDodgeBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		duelGyro:NotifyTapImpulse()
		callbacks.OnDuelDodge()
	end)
	duelUnlockBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		duelGyro:NotifyTapImpulse()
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

	local gunFireBtn = makeRoundButton(gunFrame, "GunFire", "FIRE", "Primary", true, "Fire")
	local gunAdsBtn, gunAdsStroke = makeRoundButton(gunFrame, "GunAds", "ADS", "Secondary", false, "Ads")
	local gunReloadBtn, gunReloadStroke = makeRoundButton(gunFrame, "GunReload", "RLD", "Reload", false, "Reload")
	local gunDodgeBtn = makeRoundButton(gunFrame, "GunQuickDodge", "DODGE", "Dodge", false, "Dodge")
	local gunSteadyBtn, gunSteadyStroke = makeRoundButton(gunFrame, "GunScopeSteady", "STEADY", "Steady", false, "Steady")
	gunSteadyBtn.Visible = false

	local steadyTouch: InputObject? = nil
	local steadyPressedAt = 0.0
	local steadyToggledLatch = false
	local function syncMobileHoldBreath(active: boolean)
		if (localPlayer:GetAttribute("MobileHoldBreath") == true) ~= active then
			localPlayer:SetAttribute("MobileHoldBreath", active)
		end
		setRoundButtonVisual(
			gunSteadyBtn,
			gunSteadyStroke,
			nil,
			if active then COLOR_ACCENT else COLOR_TEXT,
			if active then COLOR_ACCENT else COLOR_BORDER,
			if active then 1.6 else 1.2,
			if active then 0.12 else 0.56,
			if active then COLOR_PRIMARY_BG else COLOR_BG,
			if active then 0.22 else 0.34
		)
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
	local mobileThrowBtn, mobileThrowStroke = makeRoundButton(gui, "MobileThrowPrimary", "THROW", "Primary", true, "Throw")
	mobileThrowBtn.ZIndex = 14
	mobileThrowBtn.Visible = false

	local mobileThrowCancelBtn = makeRoundButton(gui, "MobileThrowCancel", "CANCEL", "Secondary", false, "Cancel")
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
		setRoundButtonVisual(
			gunAdsBtn,
			gunAdsStroke,
			nil,
			if active then COLOR_ACCENT else COLOR_TEXT,
			if active then COLOR_ACCENT else COLOR_BORDER,
			if active then 1.6 else 1.2,
			if active then 0.12 else 0.56,
			if active then COLOR_PRIMARY_BG else COLOR_BG,
			if active then 0.22 else 0.34
		)
	end)
	gunReloadBtn.Activated:Connect(function()
		setMobileSprintActive(false)
		callbacks.OnGunReload()
	end)

	-- 4. Always-accessible Monster Focus Scan & Unarmed Dodge buttons outside SafeShelter (>= 44px tap targets)
	local scanBtn, scanStroke = makeRoundButton(gui, "MonsterFocusScanBtn", "SCAN", nil, false, "Scan")
	MobileHudLayout.PlaceTopRight(scanBtn, "Scan")
	-- The top row is square, only the thumb arc is round
	local scanCorner = scanBtn:FindFirstChildOfClass("UICorner")
	if scanCorner then
		scanCorner.CornerRadius = UDim.new(0, 0)
	end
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
		false,
		"Dodge"
	)
	unarmedDodgeBtn.Visible = false

	local stanceBtn, stanceStroke = makeRoundButton(gui, "MobileStanceBtn", "STANCE", "Stance", false, "Stance")
	stanceBtn.ClipsDescendants = true
	stanceBtn.Visible = false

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
	sprintPill.FontFace = ShdUiTheme.Fonts.Mono
	sprintPill.TextSize = 13
	sprintPill.TextColor3 = COLOR_TEXT
	sprintPill.Text = "SPRINT"
	sprintPill.ZIndex = 6
	sprintPill.Parent = sprintGuide
	local pillPad = Instance.new("UIPadding")
	pillPad.PaddingLeft = UDim.new(0, 18)
	pillPad.Parent = sprintPill
	local pillIcon = ShdIcons.Create(sprintPill, "Up", 14, COLOR_TEXT, 7)
	pillIcon.Position = UDim2.new(0, -4, 0.5, 0)
	sprintPill:GetPropertyChangedSignal("TextColor3"):Connect(function()
		ShdIcons.SetColor(pillIcon, sprintPill.TextColor3)
	end)

	local pillCorner = Instance.new("UICorner")
	pillCorner.CornerRadius = UDim.new(0, 4)
	pillCorner.Parent = sprintPill

	local pillStroke = Instance.new("UIStroke")
	pillStroke.Thickness = 1.2
	pillStroke.Color = COLOR_BORDER
	pillStroke.Transparency = 0.45
	pillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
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
		local sprintThresholdPx = math.clamp(vp.Y * 0.18, 68.0, 132.0)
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
				pillStroke.Color = COLOR_PARRY
			else
				sprintPill.BackgroundColor3 = COLOR_BG
				sprintPill.TextColor3 = COLOR_TEXT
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

			if mobileSprinting and (hidden or isMobileSprintBlocked()) then
				setMobileSprintActive(false)
				sprintGuide.Visible = false
			end

			local tool = getEquippedTool()
			local holdingSpecialMelee = tool ~= nil and MeleeConfig.IsSpecialMeleeBlade(tool)
			local holdingBlade = tool ~= nil and MeleeConfig.IsDuelBlade(tool)
			local holdingGun = tool ~= nil and WeaponConfig.IsBallisticGun(tool)
			local lockedOn = holdingBlade and callbacks.IsDuelLockedOn()
			holdingSpecialMeleeLocal = holdingSpecialMelee and not lockedOn

			if (not holdingSpecialMeleeLocal or hidden) and specialSkillTouch ~= nil then
				specialSkillTouch = nil
				fireSpecialWeaponInput("SkillRelease")
			end

			meleeFreeFrame.Visible = holdingBlade and not lockedOn
			duelFrame.Visible = holdingBlade and lockedOn
			if (localPlayer:GetAttribute("ShdDuelHudActive") == true) ~= duelFrame.Visible then
				-- Squad banners stay away while the guard pads are in use
				localPlayer:SetAttribute("ShdDuelHudActive", duelFrame.Visible)
			end
			gunFrame.Visible = holdingGun

			if meleeFreeFrame.Visible then
				if holdingSpecialMelee and tool then
					local wId = tool:GetAttribute("WeaponId")
					local spCfg = if typeof(wId) == "string" then SpecialWeaponsConfig.weapons[wId] else nil
					local char = localPlayer.Character
					local readyAt = if char then char:GetAttribute("WeaponSlamReadyAt") else nil
					local rem = if typeof(readyAt) == "number" then readyAt - os.clock() else 0
					if rem > 0.05 then
						setRoundButtonVisual(
							ffHeavyBtn,
							ffHeavyStroke,
							string.format("%.0fs", math.ceil(rem)),
							ShdUiTheme.Colors.TextMuted,
							COLOR_BORDER,
							1.2,
							0.62,
							COLOR_BG,
							0.42
						)
					else
						local isHold = spCfg ~= nil and spCfg.skill ~= nil and spCfg.skill.kind == "solarWave"
						local accent = if spCfg and spCfg.primaryColor then spCfg.primaryColor else COLOR_ACCENT
						setRoundButtonVisual(
							ffHeavyBtn,
							ffHeavyStroke,
							if isHold then "HOLD" else "SKILL",
							accent,
							accent,
							1.5,
							0.18,
							COLOR_BG,
							0.28
						)
					end
				else
					setRoundButtonVisual(
						ffHeavyBtn,
						ffHeavyStroke,
						"HEAVY",
						COLOR_TEXT,
						COLOR_BORDER,
						1.2,
						0.56,
						COLOR_BG,
						0.34
					)
				end
			end

			if not holdingGun and fireTouch ~= nil then
				fireTouch = nil
				fireLastPos = nil
				callbacks.OnGunFireHeld(false)
			end
			if not holdingGun and adsActiveLocal then
				adsActiveLocal = false
				setRoundButtonVisual(gunAdsBtn, gunAdsStroke, nil, COLOR_TEXT, COLOR_BORDER, 1.2, 0.56, COLOR_BG, 0.34)
			elseif holdingGun then
				local liveAds = localPlayer:GetAttribute("ShdIsAiming") == true
				if adsActiveLocal ~= liveAds then
					adsActiveLocal = liveAds
					setRoundButtonVisual(
						gunAdsBtn,
						gunAdsStroke,
						nil,
						if liveAds then COLOR_ACCENT else COLOR_TEXT,
						if liveAds then COLOR_ACCENT else COLOR_BORDER,
						if liveAds then 1.6 else 1.2,
						if liveAds then 0.12 else 0.56,
						if liveAds then COLOR_PRIMARY_BG else COLOR_BG,
						if liveAds then 0.22 else 0.34
					)
				end
			end
			if mobileSprinting and isMobileSprintBlocked() then
				setMobileSprintActive(false)
				sprintGuide.Visible = false
			end

			local gyroSupported = duelGyro:IsSupported()
			local gyroActive = duelFrame.Visible and not hidden and gyroSupported and duelGyro:IsEnabled()
			duelGyro:SetActive(gyroActive)

			if duelFrame.Visible then
				-- Hide manual guard wheel when gyro flick owns stance so the right thumb has more room.
				wheel.Visible = not gyroActive
				if not gyroSupported then
					setRoundButtonVisual(duelGyroBtn, duelGyroStroke, "N/A", ShdUiTheme.Colors.TextMuted, COLOR_BORDER, 1.2, 0.65, COLOR_BG, 0.42)
				elseif duelGyro:IsEnabled() then
					setRoundButtonVisual(duelGyroBtn, duelGyroStroke, "GYRO", COLOR_ACCENT, COLOR_ACCENT, 1.6, 0.14, COLOR_PRIMARY_BG, 0.24)
				else
					setRoundButtonVisual(duelGyroBtn, duelGyroStroke, "OFF", COLOR_TEXT, COLOR_BORDER, 1.2, 0.56, COLOR_BG, 0.34)
				end

				local curGuard = callbacks.GetDuelGuard()
				for _, dir in DuelConfig.Directions do
					local isCur = (dir == curGuard)
					wheelBtns[dir].BackgroundColor3 = if isCur then COLOR_PRIMARY_BG else COLOR_SURFACE
					wheelBtns[dir].TextColor3 = if isCur then COLOR_ACCENT else COLOR_TEXT
					wheelStrokes[dir].Color = if isCur then COLOR_ACCENT else COLOR_BORDER
				end

				local char = localPlayer.Character
				local guardBroken = char ~= nil and char:GetAttribute(ATTR.GuardBroken) == true
				local inParry = callbacks.IsDuelParryWindow()
				local enemyBroken = callbacks.IsDuelEnemyBroken()
				if guardBroken then
					setRoundButtonVisual(duelParryBtn, duelParryStroke, "BROKEN", ShdUiTheme.Colors.CriticalRed, ShdUiTheme.Colors.CriticalRed, 1.6, 0.12, ShdUiTheme.Colors.CriticalBg, 0.22)
					setRoundButtonVisual(duelDodgeBtn, duelDodgeStroke, "DODGE", COLOR_ACCENT, COLOR_ACCENT, 1.6, 0.12, COLOR_PRIMARY_BG, 0.22)
				elseif inParry then
					setRoundButtonVisual(duelParryBtn, duelParryStroke, "PARRY", COLOR_PARRY, COLOR_PARRY, 2.0, 0.04, COLOR_PRIMARY_BG, 0.16)
					setRoundButtonVisual(duelDodgeBtn, duelDodgeStroke, "DODGE", COLOR_TEXT, COLOR_BORDER, 1.2, 0.56, COLOR_BG, 0.34)
				else
					setRoundButtonVisual(duelParryBtn, duelParryStroke, "PARRY", COLOR_TEXT, COLOR_BORDER, 1.2, 0.56, COLOR_BG, 0.34)
					setRoundButtonVisual(duelDodgeBtn, duelDodgeStroke, "DODGE", COLOR_TEXT, COLOR_BORDER, 1.2, 0.56, COLOR_BG, 0.34)
				end

				if enemyBroken then
					setRoundButtonVisual(duelLightBtn, duelLightStroke, "COMBO", COLOR_PARRY, COLOR_PARRY, 2.0, 0.04, COLOR_PRIMARY_BG, 0.16)
				else
					setRoundButtonVisual(duelLightBtn, duelLightStroke, "ATK", COLOR_ACCENT, COLOR_ACCENT, 1.8, 0.08, COLOR_PRIMARY_BG, 0.22)
				end
			end

			if gunFrame.Visible and tool then
				local stats = WeaponConfig.ReadFromTool(tool)
				local ammoAttr = tool:GetAttribute(ATTR.AmmoInMag)
				local reloading = tool:GetAttribute(ATTR.IsReloading) == true
				local ammo = if typeof(ammoAttr) == "number" then math.floor(ammoAttr) else stats.MagSize
				setRoundButtonVisual(
					gunReloadBtn,
					gunReloadStroke,
					if reloading then "RLD" else string.format("%d/%d", ammo, stats.MagSize),
					if ammo == 0 then COLOR_ACCENT else COLOR_TEXT,
					if ammo == 0 then COLOR_ACCENT else COLOR_BORDER,
					if ammo == 0 then 1.5 else 1.2,
					if ammo == 0 then 0.18 else 0.56,
					COLOR_BG,
					0.34
				)
				local adsVis = buttonVisuals[gunAdsBtn]
				if adsVis then
					adsVis.SubLabel.Text = if stats.DirectScope then "SCOPE" else "ADS"
				end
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
					setRoundButtonVisual(stanceBtn, stanceStroke, "PRONE", COLOR_ACCENT, COLOR_ACCENT, 1.5, 0.16, COLOR_PRIMARY_BG, 0.26)
				elseif isCrouch then
					setRoundButtonVisual(stanceBtn, stanceStroke, "CROUCH", ShdUiTheme.Colors.PostureCyan, ShdUiTheme.Colors.PostureCyan, 1.5, 0.22, COLOR_BG, 0.28)
				else
					setRoundButtonVisual(stanceBtn, stanceStroke, "STANCE", COLOR_TEXT, COLOR_BORDER, 1.2, 0.56, COLOR_BG, 0.34)
				end
			end

			if callbacks.OnMonsterFocusScan then
				scanBtn.Visible = char ~= nil and not terminalOpen and not inSafe
				if scanBtn.Visible then
					local rem = if callbacks.GetMonsterScanRemaining then callbacks.GetMonsterScanRemaining() else 0
					if rem > 0.05 then
						setRoundButtonVisual(scanBtn, scanStroke, string.format("%.0fs", math.ceil(rem)), ShdUiTheme.Colors.PostureCyan, ShdUiTheme.Colors.PostureCyan, 1.4, 0.24, COLOR_BG, 0.36)
					else
						setRoundButtonVisual(scanBtn, scanStroke, "SCAN", COLOR_TEXT, COLOR_BORDER, 1.2, 0.56, COLOR_BG, 0.34)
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
		duelGyro:Destroy()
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
