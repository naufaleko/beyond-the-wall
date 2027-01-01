--!strict
-- Translates calibrated mobile wrist tilt and quick flicks via DeviceRotationChanged into 3-direction duel guard switches.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))

type GuardDirection = DuelConfig.GuardDirection

export type GyroMode = "TiltAndFlick" | "FlickOnly"

export type GyroSettings = {
	SensitivityPct: number,
	InvertX: boolean,
	InvertY: boolean,
	Mode: GyroMode,
	Calibrated: boolean,
}

export type GyroLiveSample = {
	Supported: boolean,
	Calibrated: boolean,
	RelHorizDeg: number,
	RelUpDeg: number,
	LastGuard: GuardDirection?,
	LastGuardAt: number,
}

export type DuelGyroController = {
	IsSupported: (self: DuelGyroController) -> boolean,
	IsEnabled: (self: DuelGyroController) -> boolean,
	SetEnabled: (self: DuelGyroController, enabled: boolean) -> (),
	SetActive: (self: DuelGyroController, active: boolean) -> (),
	NotifyTapImpulse: (self: DuelGyroController, durationSec: number?) -> (),
	Destroy: (self: DuelGyroController) -> (),
}

local DuelGyroController = {}

-- Angular tuning in radians; sensitivity (50%-200%) scales all thresholds smoothly.
local MIN_SENSITIVITY_PCT = 50
local MAX_SENSITIVITY_PCT = 200
local DEFAULT_SENSITIVITY_PCT = 100

local MIN_ANGULAR_SPEED_RAD = 0.32
local ACCUM_DECAY_RATE = 6.0
local FLICK_HORIZ_THRESHOLD_RAD = 0.085
local FLICK_UP_THRESHOLD_RAD = 0.10
local TILT_HORIZ_THRESHOLD_RAD = math.rad(10.5)
local TILT_UP_THRESHOLD_RAD = math.rad(12.0)
local TILT_RELEASE_RATIO = 0.55

local FLICK_COOLDOWN_SEC = 0.07
local RECOIL_WINDOW_SEC = 0.12
local RECOIL_OPPOSITE_MULT = 1.30
local DEFAULT_TAP_SUPPRESS_SEC = 0.07
local LOCK_SETTLE_SEC = 0.08
local SPIKE_RESET_RAD = 1.25

-- Full-gain horizontal combination so pure roll, pure yaw, or tilted turns map 1:1 without cancelling out.
local function combineHorizAngle(ry: number, rz: number): number
	if (ry * rz) >= 0.0 then
		local mag = math.sqrt(ry * ry + rz * rz)
		return if (ry + rz) >= 0.0 then mag else -mag
	end
	return if math.abs(ry) >= math.abs(rz) then ry else rz
end

local localPlayer = Players.LocalPlayer

local sharedSensitivityPct = DEFAULT_SENSITIVITY_PCT
local sharedInvertX = false
local sharedInvertY = false
local sharedMode: GyroMode = "TiltAndFlick"
local sharedNeutralCf: CFrame? = nil
local sharedLatestCf: CFrame? = nil
local sharedSensorSeen = UserInputService.GyroscopeEnabled
local sharedRelHorizDeg = 0.0
local sharedRelUpDeg = 0.0
local sharedLastGuard: GuardDirection? = nil
local sharedLastGuardAt = 0.0

local configListeners: { () -> () } = {}

local function fireConfigChanged()
	for _, fn in configListeners do
		task.spawn(fn)
	end
end

local function syncPlayerAttributes()
	if not localPlayer then
		return
	end
	localPlayer:SetAttribute("ShdGyroSensitivityPct", sharedSensitivityPct)
	localPlayer:SetAttribute("ShdGyroInvertX", sharedInvertX)
	localPlayer:SetAttribute("ShdGyroInvertY", sharedInvertY)
	localPlayer:SetAttribute("ShdGyroMode", sharedMode)
end

-- Seed from any existing LocalPlayer attributes on first load.
if localPlayer then
	local rawSens = localPlayer:GetAttribute("ShdGyroSensitivityPct")
	if typeof(rawSens) == "number" and rawSens == rawSens then
		sharedSensitivityPct = math.clamp(math.floor(rawSens + 0.5), MIN_SENSITIVITY_PCT, MAX_SENSITIVITY_PCT)
	end
	if localPlayer:GetAttribute("ShdGyroInvertX") == true then
		sharedInvertX = true
	end
	if localPlayer:GetAttribute("ShdGyroInvertY") == true then
		sharedInvertY = true
	end
	local rawMode = localPlayer:GetAttribute("ShdGyroMode")
	if rawMode == "FlickOnly" or rawMode == "TiltAndFlick" then
		sharedMode = rawMode
	end
end

local function readCurrentDeviceRotation(): CFrame?
	if sharedLatestCf then
		return sharedLatestCf
	end
	local ok, _, cf = pcall(function()
		return UserInputService:GetDeviceRotation()
	end)
	if ok and typeof(cf) == "CFrame" then
		return cf
	end
	return nil
end

local function isOppositeHorizontal(a: GuardDirection?, b: GuardDirection): boolean
	return (a == "Left" and b == "Right") or (a == "Right" and b == "Left")
end

-- DeviceRotationChanged reports angles in hardware portrait space; map into active Landscape/Portrait screen axes.
local BASIS_PORTRAIT = CFrame.identity
local BASIS_LANDSCAPE_LEFT = CFrame.Angles(0, 0, -math.pi * 0.5)
local BASIS_LANDSCAPE_RIGHT = CFrame.Angles(0, 0, math.pi * 0.5)
local BASIS_PORTRAIT_UPSIDE_DOWN = CFrame.Angles(0, 0, math.pi)

local function resolveScreenOrientation(): Enum.ScreenOrientation
	if localPlayer then
		local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			local cur = pg.CurrentScreenOrientation
			if
				cur == Enum.ScreenOrientation.LandscapeLeft
				or cur == Enum.ScreenOrientation.LandscapeRight
				or cur == Enum.ScreenOrientation.Portrait
				or cur == Enum.ScreenOrientation.PortraitUpsideDown
			then
				return cur
			end
		end
	end
	local cam = Workspace.CurrentCamera
	if cam and cam.ViewportSize.X >= cam.ViewportSize.Y then
		return Enum.ScreenOrientation.LandscapeLeft
	end
	return Enum.ScreenOrientation.Portrait
end

local function getScreenBasis(orient: Enum.ScreenOrientation): CFrame
	if orient == Enum.ScreenOrientation.LandscapeLeft then
		return BASIS_LANDSCAPE_LEFT
	elseif orient == Enum.ScreenOrientation.LandscapeRight then
		return BASIS_LANDSCAPE_RIGHT
	elseif orient == Enum.ScreenOrientation.PortraitUpsideDown then
		return BASIS_PORTRAIT_UPSIDE_DOWN
	end
	return BASIS_PORTRAIT
end

local function toScreenSpaceRotation(hwDelta: CFrame, basis: CFrame): CFrame
	return basis:Inverse() * hwDelta * basis
end

function DuelGyroController.IsDeviceSupported(): boolean
	return sharedSensorSeen or UserInputService.GyroscopeEnabled
end

function DuelGyroController.GetSettings(): GyroSettings
	return {
		SensitivityPct = sharedSensitivityPct,
		InvertX = sharedInvertX,
		InvertY = sharedInvertY,
		Mode = sharedMode,
		Calibrated = sharedNeutralCf ~= nil,
	}
end

function DuelGyroController.SetSensitivityPct(pct: number)
	local clamped = math.clamp(math.floor(pct + 0.5), MIN_SENSITIVITY_PCT, MAX_SENSITIVITY_PCT)
	if clamped == sharedSensitivityPct then
		return
	end
	sharedSensitivityPct = clamped
	syncPlayerAttributes()
	fireConfigChanged()
end

function DuelGyroController.AdjustSensitivityPct(delta: number)
	DuelGyroController.SetSensitivityPct(sharedSensitivityPct + delta)
end

function DuelGyroController.SetInvertX(invert: boolean)
	if sharedInvertX == invert then
		return
	end
	sharedInvertX = invert
	syncPlayerAttributes()
	fireConfigChanged()
end

function DuelGyroController.SetInvertY(invert: boolean)
	if sharedInvertY == invert then
		return
	end
	sharedInvertY = invert
	syncPlayerAttributes()
	fireConfigChanged()
end

function DuelGyroController.SetMode(mode: GyroMode)
	if sharedMode == mode then
		return
	end
	sharedMode = mode
	syncPlayerAttributes()
	fireConfigChanged()
end

function DuelGyroController.CalibrateNeutral(): boolean
	local cf = readCurrentDeviceRotation()
	if cf then
		sharedNeutralCf = cf
		sharedRelHorizDeg = 0.0
		sharedRelUpDeg = 0.0
		fireConfigChanged()
		return true
	end
	sharedNeutralCf = nil
	sharedRelHorizDeg = 0.0
	sharedRelUpDeg = 0.0
	fireConfigChanged()
	return false
end

function DuelGyroController.ResetCalibration()
	sharedNeutralCf = nil
	sharedRelHorizDeg = 0.0
	sharedRelUpDeg = 0.0
	sharedLastGuard = nil
	sharedLastGuardAt = 0.0
	fireConfigChanged()
end

function DuelGyroController.GetLiveSample(): GyroLiveSample
	return {
		Supported = sharedSensorSeen or UserInputService.GyroscopeEnabled,
		Calibrated = sharedNeutralCf ~= nil,
		RelHorizDeg = sharedRelHorizDeg,
		RelUpDeg = sharedRelUpDeg,
		LastGuard = sharedLastGuard,
		LastGuardAt = sharedLastGuardAt,
	}
end

function DuelGyroController.OnConfigChanged(listener: () -> ()): () -> ()
	table.insert(configListeners, listener)
	return function()
		local idx = table.find(configListeners, listener)
		if idx then
			table.remove(configListeners, idx)
		end
	end
end

function DuelGyroController.new(onGuardSelect: (dir: GuardDirection) -> ()): DuelGyroController
	local supported = sharedSensorSeen or UserInputService.GyroscopeEnabled
	local enabled = supported
	local active = false
	local destroyed = false

	local prevCf: CFrame? = nil
	local lastOrientation: Enum.ScreenOrientation? = nil
	local lastSampleAt = 0.0
	local accumHoriz = 0.0
	local accumUp = 0.0
	local nextTriggerAllowedAt = 0.0
	local lastTriggerDir: GuardDirection? = nil
	local lastTriggerAt = 0.0
	local activeTiltDir: GuardDirection? = nil
	local tapSuppressUntil = 0.0

	local function resetSamplingState(settleSec: number)
		prevCf = nil
		lastSampleAt = 0.0
		accumHoriz = 0.0
		accumUp = 0.0
		activeTiltDir = nil
		if settleSec > 0.0 then
			tapSuppressUntil = math.max(tapSuppressUntil, os.clock() + settleSec)
		end
	end

	local rotConn = UserInputService.DeviceRotationChanged:Connect(function(_input: InputObject, currentCf: CFrame)
		if destroyed then
			return
		end
		sharedLatestCf = currentCf
		if not sharedSensorSeen then
			sharedSensorSeen = true
			supported = true
			fireConfigChanged()
		elseif not supported then
			supported = true
		end

		if not active or not enabled then
			prevCf = nil
			return
		end

		local now = os.clock()
		local curOrient = resolveScreenOrientation()
		local screenBasis = getScreenBasis(curOrient)
		if lastOrientation ~= nil and lastOrientation ~= curOrient then
			-- Re-anchor neutral posture cleanly when the player flips between LandscapeLeft and LandscapeRight.
			lastOrientation = curOrient
			sharedNeutralCf = currentCf
			prevCf = currentCf
			lastSampleAt = now
			accumHoriz = 0.0
			accumUp = 0.0
			activeTiltDir = nil
			sharedRelHorizDeg = 0.0
			sharedRelUpDeg = 0.0
			return
		end
		lastOrientation = curOrient

		local lastCf = prevCf
		local dt = if lastSampleAt > 0.0 then math.clamp(now - lastSampleAt, 1 / 240, 0.1) else (1 / 60)
		prevCf = currentCf
		lastSampleAt = now

		-- Capture an initial neutral posture automatically if user has not calibrated yet.
		if not sharedNeutralCf then
			sharedNeutralCf = currentCf
		end

		local sensScale = math.clamp(sharedSensitivityPct / 100.0, 0.5, 2.0)
		local signX = if sharedInvertX then -1.0 else 1.0
		local signY = if sharedInvertY then -1.0 else 1.0

		local neutral = sharedNeutralCf
		local relHorizRad = 0.0
		local relUpRad = 0.0
		if neutral then
			local relScreenCf = toScreenSpaceRotation(neutral:Inverse() * currentCf, screenBasis)
			local rrx, rry, rrz = relScreenCf:ToEulerAnglesYXZ()
			relHorizRad = combineHorizAngle(rry, rrz) * signX
			relUpRad = rrx * signY
			sharedRelHorizDeg = math.deg(relHorizRad)
			sharedRelUpDeg = math.deg(relUpRad)
		end

		if not lastCf then
			return
		end

		local decay = math.exp(-ACCUM_DECAY_RATE * dt)
		if now < tapSuppressUntil then
			accumHoriz *= decay
			accumUp *= decay
			return
		end

		local deltaScreenCf = toScreenSpaceRotation(lastCf:Inverse() * currentCf, screenBasis)
		local rx, ry, rz = deltaScreenCf:ToEulerAnglesYXZ()

		-- Ignore orientation flips or sensor resume jumps so guard never misfires.
		if (math.abs(rx) + math.abs(ry) + math.abs(rz)) > SPIKE_RESET_RAD then
			accumHoriz = 0.0
			accumUp = 0.0
			return
		end

		local horizDelta = combineHorizAngle(ry, rz) * signX
		local upDelta = rx * signY

		local horizSpeed = math.abs(horizDelta) / dt
		local upSpeed = math.abs(upDelta) / dt

		accumHoriz = accumHoriz * decay + (if horizSpeed >= MIN_ANGULAR_SPEED_RAD then horizDelta else 0.0)
		accumUp = accumUp * decay + (if upSpeed >= MIN_ANGULAR_SPEED_RAD then upDelta else 0.0)

		if now < nextTriggerAllowedAt then
			return
		end

		local chosen: GuardDirection? = nil

		-- 1. Quick wrist flick check (works in both TiltAndFlick and FlickOnly modes).
		local inRecoilWindow = (now - lastTriggerAt) < RECOIL_WINDOW_SEC
		local absHoriz = math.abs(accumHoriz)
		local horizCandidate: GuardDirection = if accumHoriz > 0.0 then "Left" else "Right"
		local horizReq = FLICK_HORIZ_THRESHOLD_RAD / sensScale
		if inRecoilWindow and isOppositeHorizontal(lastTriggerDir, horizCandidate) then
			horizReq *= RECOIL_OPPOSITE_MULT
		end
		local upReq = FLICK_UP_THRESHOLD_RAD / sensScale

		if accumUp >= upReq and accumUp >= (absHoriz * 1.1) then
			chosen = "Top"
		elseif absHoriz >= horizReq then
			chosen = horizCandidate
		end

		-- 2. Calibrated neutral-posture tilt check (only in TiltAndFlick mode).
		if not chosen and sharedMode == "TiltAndFlick" then
			local tiltHorizReq = TILT_HORIZ_THRESHOLD_RAD / sensScale
			local tiltUpReq = TILT_UP_THRESHOLD_RAD / sensScale
			local absRelHoriz = math.abs(relHorizRad)

			local tiltDir: GuardDirection? = nil
			if relUpRad >= tiltUpReq and relUpRad >= (absRelHoriz * 1.1) then
				tiltDir = "Top"
			elseif absRelHoriz >= tiltHorizReq then
				tiltDir = if relHorizRad > 0.0 then "Left" else "Right"
			elseif
				relUpRad < (tiltUpReq * TILT_RELEASE_RATIO)
				and absRelHoriz < (tiltHorizReq * TILT_RELEASE_RATIO)
			then
				activeTiltDir = nil
			end

			if tiltDir and tiltDir ~= activeTiltDir then
				activeTiltDir = tiltDir
				chosen = tiltDir
			end
		end

		if chosen then
			accumHoriz = 0.0
			accumUp = 0.0
			lastTriggerDir = chosen
			lastTriggerAt = now
			nextTriggerAllowedAt = now + FLICK_COOLDOWN_SEC
			sharedLastGuard = chosen
			sharedLastGuardAt = now
			onGuardSelect(chosen)
		end
	end)

	local self = {} :: DuelGyroController

	function self:IsSupported(): boolean
		return supported or sharedSensorSeen or UserInputService.GyroscopeEnabled
	end

	function self:IsEnabled(): boolean
		return enabled
	end

	function self:SetEnabled(nextEnabled: boolean)
		if enabled == nextEnabled then
			return
		end
		enabled = nextEnabled
		resetSamplingState(0.0)
	end

	function self:SetActive(nextActive: boolean)
		if active == nextActive then
			return
		end
		active = nextActive
		resetSamplingState(if nextActive then LOCK_SETTLE_SEC else 0.0)
	end

	function self:NotifyTapImpulse(durationSec: number?)
		local dur = if typeof(durationSec) == "number" and durationSec > 0 then durationSec else DEFAULT_TAP_SUPPRESS_SEC
		tapSuppressUntil = math.max(tapSuppressUntil, os.clock() + dur)
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		active = false
		rotConn:Disconnect()
	end

	return self
end

return DuelGyroController
