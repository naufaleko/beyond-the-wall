--!strict
-- Settings tab section for Duel Gyro calibration, sensitivity, axis invert, and live 3-direction test pad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))

local ClientRoot = script.Parent.Parent.Parent
local SurvivalClient = ClientRoot:WaitForChild("survival")
local DuelGyroController = require(SurvivalClient:WaitForChild("DuelGyroController"))
local ShdIcons = require(ClientRoot:WaitForChild("ui"):WaitForChild("ShdIcons"))
local ShdUiTheme = require(ClientRoot:WaitForChild("ui"):WaitForChild("ShdUiTheme"))

type GuardDirection = DuelConfig.GuardDirection

export type GyroSettingsPanel = {
	SetTestActive: (self: GyroSettingsPanel, active: boolean) -> (),
	Refresh: (self: GyroSettingsPanel) -> (),
	Destroy: (self: GyroSettingsPanel) -> (),
}

local ShdGyroSettingsPanel = {}

local MAX_RETICLE_DEG = 26.0
local RETICLE_RADIUS_PX = 42.0

function ShdGyroSettingsPanel.Mount(parentScroll: ScrollingFrame, startLayoutOrder: number): GyroSettingsPanel
	local destroyed = false
	local testActive = false
	local activeGuard: GuardDirection? = nil
	local activeGuardUntil = 0.0
	local calibrateFlashUntil = 0.0

	-- Section header
	local hdr = Instance.new("TextLabel")
	hdr.Name = "GyroSettingsHeader"
	hdr.Size = UDim2.new(1, -4, 0, 22)
	hdr.BackgroundTransparency = 1
	hdr.FontFace = ShdUiTheme.Fonts.Heavy
	hdr.TextSize = 14
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.TextColor3 = ShdUiTheme.Colors.TextPrimary
	hdr.Text = "TILT TO GUARD (PHONE)"
	hdr.LayoutOrder = startLayoutOrder
	hdr.Parent = parentScroll

	-- 1. Sensitivity stepper row (matches SettingsControlsScroll steppers)
	local sensRow = Instance.new("Frame")
	sensRow.Name = "SettingRow_GyroSensitivity"
	sensRow.Size = UDim2.new(1, -4, 0, 58)
	sensRow.BackgroundColor3 = ShdUiTheme.Colors.Surface
	sensRow.BackgroundTransparency = 0.08
	sensRow.BorderSizePixel = 0
	sensRow.LayoutOrder = startLayoutOrder + 1
	sensRow.Parent = parentScroll
	ShdUiTheme.AddStroke(sensRow, ShdUiTheme.Colors.HairlineBright, 1, 0.42)

	local sensTitle = Instance.new("TextLabel")
	sensTitle.Position = UDim2.fromOffset(10, 7)
	sensTitle.Size = UDim2.new(1, -172, 0, 20)
	sensTitle.BackgroundTransparency = 1
	sensTitle.FontFace = ShdUiTheme.Fonts.Heavy
	sensTitle.TextSize = 14
	sensTitle.TextXAlignment = Enum.TextXAlignment.Left
	sensTitle.TextTruncate = Enum.TextTruncate.AtEnd
	sensTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
	sensTitle.Text = "Tilt sensitivity"
	sensTitle.Parent = sensRow

	local sensSub = Instance.new("TextLabel")
	sensSub.Position = UDim2.fromOffset(10, 29)
	sensSub.Size = UDim2.new(1, -172, 0, 18)
	sensSub.BackgroundTransparency = 1
	sensSub.FontFace = ShdUiTheme.Fonts.Body
	sensSub.TextSize = 13
	sensSub.TextXAlignment = Enum.TextXAlignment.Left
	sensSub.TextTruncate = Enum.TextTruncate.AtEnd
	sensSub.TextColor3 = ShdUiTheme.Colors.TextSecondary
	sensSub.Text = "Higher means a smaller tilt switches your guard"
	sensSub.Parent = sensRow

	local minusBtn = Instance.new("TextButton")
	minusBtn.Name = "Minus_GyroSensitivity"
	minusBtn.AnchorPoint = Vector2.new(1, 0.5)
	minusBtn.Position = UDim2.new(1, -112, 0.5, 0)
	minusBtn.Size = UDim2.fromOffset(44, 44)
	minusBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	minusBtn.BorderSizePixel = 0
	minusBtn.FontFace = ShdUiTheme.Fonts.Heavy
	minusBtn.TextSize = 18
	minusBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	minusBtn.Text = ""
	ShdIcons.Create(minusBtn, "Minus", 18, ShdUiTheme.Colors.TextPrimary, 3)
	minusBtn.Parent = sensRow
	ShdUiTheme.AddStroke(minusBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

	local sensValLbl = Instance.new("TextLabel")
	sensValLbl.Name = "Val_GyroSensitivity"
	sensValLbl.AnchorPoint = Vector2.new(1, 0.5)
	sensValLbl.Position = UDim2.new(1, -56, 0.5, 0)
	sensValLbl.Size = UDim2.fromOffset(52, 44)
	sensValLbl.BackgroundTransparency = 1
	sensValLbl.FontFace = ShdUiTheme.Fonts.Mono
	sensValLbl.TextSize = 15
	sensValLbl.TextXAlignment = Enum.TextXAlignment.Right
	sensValLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	sensValLbl.Text = "100%"
	sensValLbl.Parent = sensRow

	local plusBtn = Instance.new("TextButton")
	plusBtn.Name = "Plus_GyroSensitivity"
	plusBtn.AnchorPoint = Vector2.new(1, 0.5)
	plusBtn.Position = UDim2.new(1, -6, 0.5, 0)
	plusBtn.Size = UDim2.fromOffset(44, 44)
	plusBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	plusBtn.BorderSizePixel = 0
	plusBtn.FontFace = ShdUiTheme.Fonts.Heavy
	plusBtn.TextSize = 18
	plusBtn.TextColor3 = ShdUiTheme.Colors.OrangeInk
	plusBtn.Text = ""
	ShdIcons.Create(plusBtn, "Plus", 18, ShdUiTheme.Colors.TextPrimary, 3)
	plusBtn.Parent = sensRow
	ShdUiTheme.AddStroke(plusBtn, ShdUiTheme.Colors.OrangeGlow, 1, 0.15)

	-- 2. Mode & Axis Invert toggle row (3 equal 44px buttons)
	local toggleRow = Instance.new("Frame")
	toggleRow.Name = "GyroToggleRow"
	toggleRow.Size = UDim2.new(1, -4, 0, 44)
	toggleRow.BackgroundTransparency = 1
	toggleRow.LayoutOrder = startLayoutOrder + 2
	toggleRow.Parent = parentScroll

	local function makeToggleBtn(idx: number, name: string, label: string): (TextButton, UIStroke)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Position = UDim2.new((idx - 1) / 3, if idx == 1 then 0 else 4, 0, 0)
		btn.Size = UDim2.new(1 / 3, -4, 1, 0)
		btn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
		btn.BorderSizePixel = 0
		btn.FontFace = ShdUiTheme.Fonts.Bold
		btn.TextSize = 13
		btn.TextColor3 = ShdUiTheme.Colors.TextPrimary
		btn.Text = label
		btn.AutoButtonColor = false
		btn.Parent = toggleRow
		local st = ShdUiTheme.AddStroke(btn, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		return btn, st
	end

	local modeBtn, modeStroke = makeToggleBtn(1, "GyroModeBtn", "MODE: TILT+FLICK")
	local invXBtn, invXStroke = makeToggleBtn(2, "GyroInvertXBtn", "INVERT L/R: OFF")
	local invYBtn, invYStroke = makeToggleBtn(3, "GyroInvertYBtn", "INVERT UP: OFF")

	-- 3. Calibration + Live 3-Direction Test Pad card
	local testCard = Instance.new("Frame")
	testCard.Name = "GyroCalibrateTestCard"
	testCard.Size = UDim2.new(1, -4, 0, 212)
	testCard.BackgroundColor3 = ShdUiTheme.Colors.Surface
	testCard.BackgroundTransparency = 0.08
	testCard.BorderSizePixel = 0
	testCard.LayoutOrder = startLayoutOrder + 3
	testCard.Parent = parentScroll
	ShdUiTheme.AddStroke(testCard, ShdUiTheme.Colors.HairlineBright, 1, 0.38)

	-- Top status bar inside test card
	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "GyroSensorStatus"
	statusLbl.Position = UDim2.fromOffset(10, 8)
	statusLbl.Size = UDim2.new(0.58, -10, 0, 18)
	statusLbl.BackgroundTransparency = 1
	statusLbl.FontFace = ShdUiTheme.Fonts.Heavy
	statusLbl.TextSize = 13
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
	statusLbl.Text = "SENSOR: READY"
	statusLbl.Parent = testCard

	local telemetryLbl = Instance.new("TextLabel")
	telemetryLbl.Name = "GyroLiveTelemetry"
	telemetryLbl.Position = UDim2.new(0.58, 0, 0, 8)
	telemetryLbl.Size = UDim2.new(0.42, -10, 0, 18)
	telemetryLbl.BackgroundTransparency = 1
	telemetryLbl.FontFace = ShdUiTheme.Fonts.Mono
	telemetryLbl.TextSize = 13
	telemetryLbl.TextXAlignment = Enum.TextXAlignment.Right
	telemetryLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	telemetryLbl.Text = "X:+0.0  Y:+0.0"
	telemetryLbl.Parent = testCard

	-- Interactive 3-direction guard test arena
	local arena = Instance.new("Frame")
	arena.Name = "GyroGuardArena"
	arena.Position = UDim2.fromOffset(10, 32)
	arena.Size = UDim2.new(1, -20, 0, 118)
	arena.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	arena.BackgroundTransparency = 0.20
	arena.BorderSizePixel = 0
	arena.ClipsDescendants = true
	arena.Parent = testCard
	ShdUiTheme.AddStroke(arena, ShdUiTheme.Colors.HairlineBright, 1, 0.45)

	local function makeGuardZone(name: string, text: string, pos: UDim2, size: UDim2): (Frame, TextLabel, UIStroke)
		local z = Instance.new("Frame")
		z.Name = name
		z.Position = pos
		z.Size = size
		z.BackgroundColor3 = ShdUiTheme.Colors.Surface
		z.BackgroundTransparency = 0.25
		z.BorderSizePixel = 0
		z.Parent = arena
		local st = ShdUiTheme.AddStroke(z, ShdUiTheme.Colors.HairlineBright, 1.2, 0.42)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = ShdUiTheme.Fonts.Heavy
		lbl.TextSize = 14
		lbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		lbl.Text = text
		lbl.Parent = z
		return z, lbl, st
	end

	local topZone, topLbl, topStroke = makeGuardZone("ZoneTop", "TOP", UDim2.new(0.5, -52, 0, 6), UDim2.fromOffset(104, 28))
	local leftZone, leftLbl, leftStroke = makeGuardZone("ZoneLeft", "LEFT", UDim2.new(0, 8, 0.5, -10), UDim2.fromOffset(78, 34))
	local rightZone, rightLbl, rightStroke = makeGuardZone("ZoneRight", "RIGHT", UDim2.new(1, -86, 0.5, -10), UDim2.fromOffset(78, 34))

	local guardZones: { [GuardDirection]: { Frame: Frame, Label: TextLabel, Stroke: UIStroke } } = {
		Top = { Frame = topZone, Label = topLbl, Stroke = topStroke },
		Left = { Frame = leftZone, Label = leftLbl, Stroke = leftStroke },
		Right = { Frame = rightZone, Label = rightLbl, Stroke = rightStroke },
	}

	-- Center neutral ring + live moving tilt dot
	local centerRing = Instance.new("Frame")
	centerRing.Name = "NeutralRing"
	centerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	centerRing.Position = UDim2.new(0.5, 0, 0.62, 0)
	centerRing.Size = UDim2.fromOffset(64, 64)
	centerRing.BackgroundTransparency = 1
	centerRing.Parent = arena
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(1, 0)
	ringCorner.Parent = centerRing
	ShdUiTheme.AddStroke(centerRing, ShdUiTheme.Colors.HairlineBright, 1, 0.48)

	local crossH = Instance.new("Frame")
	crossH.AnchorPoint = Vector2.new(0.5, 0.5)
	crossH.Position = UDim2.fromScale(0.5, 0.5)
	crossH.Size = UDim2.fromOffset(14, 1)
	crossH.BackgroundColor3 = ShdUiTheme.Colors.HairlineBright
	crossH.BackgroundTransparency = 0.45
	crossH.BorderSizePixel = 0
	crossH.Parent = centerRing

	local crossV = Instance.new("Frame")
	crossV.AnchorPoint = Vector2.new(0.5, 0.5)
	crossV.Position = UDim2.fromScale(0.5, 0.5)
	crossV.Size = UDim2.fromOffset(1, 14)
	crossV.BackgroundColor3 = ShdUiTheme.Colors.HairlineBright
	crossV.BackgroundTransparency = 0.45
	crossV.BorderSizePixel = 0
	crossV.Parent = centerRing

	local reticleDot = Instance.new("Frame")
	reticleDot.Name = "LiveTiltDot"
	reticleDot.AnchorPoint = Vector2.new(0.5, 0.5)
	reticleDot.Position = UDim2.fromScale(0.5, 0.5)
	reticleDot.Size = UDim2.fromOffset(12, 12)
	reticleDot.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	reticleDot.BorderSizePixel = 0
	reticleDot.ZIndex = 3
	reticleDot.Parent = centerRing
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = reticleDot

	local lastGuardLbl = Instance.new("TextLabel")
	lastGuardLbl.Name = "LastGuardLabel"
	lastGuardLbl.AnchorPoint = Vector2.new(0.5, 1)
	lastGuardLbl.Position = UDim2.new(0.5, 0, 1, -4)
	lastGuardLbl.Size = UDim2.new(1, -16, 0, 16)
	lastGuardLbl.BackgroundTransparency = 1
	lastGuardLbl.FontFace = ShdUiTheme.Fonts.Mono
	lastGuardLbl.TextSize = 12
	lastGuardLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	lastGuardLbl.Text = "Tilt or flick device to test guard"
	lastGuardLbl.Parent = arena

	-- Bottom action row: Primary Calibrate Neutral (44px) + Reset (44px)
	local calibrateBtn = Instance.new("TextButton")
	calibrateBtn.Name = "CalibrateNeutralBtn"
	calibrateBtn.Position = UDim2.new(0, 10, 1, -54)
	calibrateBtn.Size = UDim2.new(0.68, -14, 0, 44)
	calibrateBtn.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	calibrateBtn.BorderSizePixel = 0
	calibrateBtn.FontFace = ShdUiTheme.Fonts.Heavy
	calibrateBtn.TextSize = 14
	calibrateBtn.TextColor3 = ShdUiTheme.Colors.OrangeInk
	calibrateBtn.Text = "CALIBRATE NEUTRAL"
	calibrateBtn.Parent = testCard
	ShdUiTheme.AddStroke(calibrateBtn, ShdUiTheme.Colors.OrangeGlow, 1, 0.15)

	local resetBtn = Instance.new("TextButton")
	resetBtn.Name = "ResetGyroBtn"
	resetBtn.Position = UDim2.new(0.68, 2, 1, -54)
	resetBtn.Size = UDim2.new(0.32, -12, 0, 44)
	resetBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	resetBtn.BorderSizePixel = 0
	resetBtn.FontFace = ShdUiTheme.Fonts.Bold
	resetBtn.TextSize = 14
	resetBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	resetBtn.Text = "RESET"
	resetBtn.Parent = testCard
	ShdUiTheme.AddStroke(resetBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

	-- Dedicated test-pad gyro instance (active only while Settings tab is open)
	local testGyro = DuelGyroController.new(function(dir: GuardDirection)
		activeGuard = dir
		activeGuardUntil = os.clock() + 0.65
	end)

	local function applyToggleStyle(btn: TextButton, stroke: UIStroke, isOn: boolean)
		btn.BackgroundColor3 = if isOn then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
		btn.TextColor3 = if isOn then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
		stroke.Color = if isOn then ShdUiTheme.Colors.OrangeGlow else ShdUiTheme.Colors.HairlineBright
		stroke.Transparency = if isOn then 0.05 else 0.35
	end

	local function refreshStatic()
		local cfg = DuelGyroController.GetSettings()
		local sample = DuelGyroController.GetLiveSample()

		sensValLbl.Text = string.format("%d%%", cfg.SensitivityPct)

		local isHybrid = (cfg.Mode == "TiltAndFlick")
		modeBtn.Text = if isHybrid then "MODE: TILT+FLICK" else "MODE: FLICK ONLY"
		applyToggleStyle(modeBtn, modeStroke, isHybrid)

		invXBtn.Text = if cfg.InvertX then "INVERT L/R: ON" else "INVERT L/R: OFF"
		applyToggleStyle(invXBtn, invXStroke, cfg.InvertX)

		invYBtn.Text = if cfg.InvertY then "INVERT UP: ON" else "INVERT UP: OFF"
		applyToggleStyle(invYBtn, invYStroke, cfg.InvertY)

		if sample.Supported then
			statusLbl.Text = if cfg.Calibrated then "SENSOR: READY (CALIBRATED)" else "SENSOR: READY"
			statusLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
		else
			statusLbl.Text = "Only works on a phone or tablet"
			statusLbl.TextColor3 = ShdUiTheme.Colors.TextMuted
		end
	end

	local function refreshLive()
		local now = os.clock()
		local sample = DuelGyroController.GetLiveSample()

		telemetryLbl.Text = string.format("X:%+.1f  Y:%+.1f", sample.RelHorizDeg, sample.RelUpDeg)

		-- Positive RelHorizDeg = Left (-X on screen); positive RelUpDeg = Top (-Y on screen)
		local normX = math.clamp(-sample.RelHorizDeg / MAX_RETICLE_DEG, -1.0, 1.0)
		local normY = math.clamp(-sample.RelUpDeg / MAX_RETICLE_DEG, -1.0, 1.0)
		reticleDot.Position = UDim2.new(0.5, math.floor(normX * RETICLE_RADIUS_PX + 0.5), 0.5, math.floor(normY * RETICLE_RADIUS_PX + 0.5))

		local litDir: GuardDirection? = if activeGuard and now <= activeGuardUntil then activeGuard else nil
		for dir, z in guardZones do
			local isLit = (litDir == dir)
			z.Frame.BackgroundColor3 = if isLit then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.Surface
			z.Frame.BackgroundTransparency = if isLit then 0.05 else 0.25
			z.Label.TextColor3 = if isLit then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextSecondary
			z.Stroke.Color = if isLit then ShdUiTheme.Colors.OrangeGlow else ShdUiTheme.Colors.HairlineBright
			z.Stroke.Transparency = if isLit then 0.0 else 0.42
		end

		if now < calibrateFlashUntil then
			lastGuardLbl.Text = "NEUTRAL POSTURE LOCKED"
			lastGuardLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
		elseif activeGuard then
			lastGuardLbl.Text = string.format("TRIGGERED GUARD: %s", string.upper(activeGuard))
			lastGuardLbl.TextColor3 = if litDir then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextPrimary
		elseif not sample.Supported then
			lastGuardLbl.Text = "Gyro test requires a mobile device with gyroscope"
			lastGuardLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		else
			lastGuardLbl.Text = "Hold comfortably, tap Calibrate, then tilt or flick"
			lastGuardLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		end
	end

	minusBtn.Activated:Connect(function()
		DuelGyroController.AdjustSensitivityPct(-10)
	end)
	plusBtn.Activated:Connect(function()
		DuelGyroController.AdjustSensitivityPct(10)
	end)
	modeBtn.Activated:Connect(function()
		local cfg = DuelGyroController.GetSettings()
		DuelGyroController.SetMode(if cfg.Mode == "TiltAndFlick" then "FlickOnly" else "TiltAndFlick")
	end)
	invXBtn.Activated:Connect(function()
		DuelGyroController.SetInvertX(not DuelGyroController.GetSettings().InvertX)
	end)
	invYBtn.Activated:Connect(function()
		DuelGyroController.SetInvertY(not DuelGyroController.GetSettings().InvertY)
	end)
	calibrateBtn.Activated:Connect(function()
		DuelGyroController.CalibrateNeutral()
		activeGuard = nil
		activeGuardUntil = 0.0
		calibrateFlashUntil = os.clock() + 1.4
		refreshStatic()
		refreshLive()
	end)
	resetBtn.Activated:Connect(function()
		DuelGyroController.SetSensitivityPct(100)
		DuelGyroController.SetInvertX(false)
		DuelGyroController.SetInvertY(false)
		DuelGyroController.SetMode("TiltAndFlick")
		DuelGyroController.ResetCalibration()
		activeGuard = nil
		activeGuardUntil = 0.0
		calibrateFlashUntil = 0.0
		refreshStatic()
		refreshLive()
	end)

	local configUnsub = DuelGyroController.OnConfigChanged(function()
		if not destroyed then
			refreshStatic()
		end
	end)

	local renderConn: RBXScriptConnection? = nil

	local function stopRenderLoop()
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
	end

	local function startRenderLoop()
		if renderConn or destroyed then
			return
		end
		renderConn = RunService.RenderStepped:Connect(function()
			if destroyed or not testActive then
				stopRenderLoop()
				return
			end
			refreshLive()
		end)
	end

	refreshStatic()
	refreshLive()

	local self = {} :: GyroSettingsPanel

	function self:SetTestActive(active: boolean)
		if destroyed then
			return
		end
		if testActive == active then
			return
		end
		testActive = active
		testGyro:SetEnabled(true)
		testGyro:SetActive(active)
		if active then
			refreshStatic()
			refreshLive()
			startRenderLoop()
		else
			stopRenderLoop()
		end
	end

	function self:Refresh()
		if destroyed then
			return
		end
		refreshStatic()
		refreshLive()
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		testActive = false
		stopRenderLoop()
		configUnsub()
		testGyro:Destroy()
	end

	return self
end

return ShdGyroSettingsPanel
