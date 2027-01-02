--!strict
--!native

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local PerformanceTierClient = require(script.Parent:WaitForChild("ui"):WaitForChild("PerformanceTierClient"))

local UserGameSettings = UserSettings():GetService("UserGameSettings")

export type SmoothCameraControllerImpl = {
	__index: SmoothCameraControllerImpl,
	new: (
		character: Model,
		isRagdolledProvider: () -> boolean,
		canRotateCharacterProvider: (() -> boolean)?
	) -> SmoothCameraController,
	Start: (self: SmoothCameraController) -> (),
	SetAimLockActive: (self: SmoothCameraController, active: boolean) -> (),
	SetAdsActive: (self: SmoothCameraController, active: boolean) -> (),
	SetDuelLockTarget: (self: SmoothCameraController, target: Model?) -> (),
	SetCharacterTerminalActive: (self: SmoothCameraController, active: boolean) -> (),
	IsCharacterTerminalActive: (self: SmoothCameraController) -> boolean,
	SetUserSensitivityScale: (self: SmoothCameraController, mult: number) -> (),
	AddTouchLookDelta: (self: SmoothCameraController, dx: number, dy: number) -> (),
	AdjustShoulderZoom: (self: SmoothCameraController, deltaSteps: number) -> (),
	AddRecoilKick: (
		self: SmoothCameraController,
		pitchRad: number,
		yawRad: number,
		shakeStrength: number?,
		fovPunchDeg: number?
	) -> (),
	AddHitFlinch: (self: SmoothCameraController, hitDirWorld: Vector3, intensity: number) -> (),
	GetShoulderPitch: (self: SmoothCameraController) -> number,
	IsShoulderCamActive: (self: SmoothCameraController) -> boolean,
	Destroy: (self: SmoothCameraController) -> (),
	_stepFlinch: (self: SmoothCameraController, dt: number) -> (),
	_getFlinchCFrame: (self: SmoothCameraController) -> CFrame,
	_undoAppliedFlinch: (self: SmoothCameraController, camera: Camera) -> (),
	_applyPostCameraFlinch: (self: SmoothCameraController) -> (),
	_getTargetPosition: (self: SmoothCameraController) -> Vector3?,
	_enterShoulderCam: (self: SmoothCameraController, camera: Camera) -> (),
	_exitShoulderCam: (self: SmoothCameraController, camera: Camera) -> (),
	_stepShoulderCamera: (self: SmoothCameraController, camera: Camera, dt: number, basePos: Vector3) -> (),
	_stepDuelCamera: (self: SmoothCameraController, camera: Camera, dt: number, basePos: Vector3, target: Model) -> (),
	_stepTerminalCamera: (self: SmoothCameraController, camera: Camera, dt: number, basePos: Vector3) -> (),
	_stepCamera: (self: SmoothCameraController, dt: number) -> (),
}

export type SmoothCameraController = typeof(setmetatable(
	{} :: {
		Character: Model,
		Humanoid: Humanoid?,
		RootPart: BasePart?,
		UpperTorso: BasePart?,
		LowerTorso: BasePart?,
		IsRagdolledProvider: () -> boolean,
		CanRotateCharacterProvider: (() -> boolean)?,
		AnchorPart: Part,
		CurrentPosition: Vector3,
		AimLockActive: boolean,
		ShoulderUsedAimLock: boolean,
		PreShoulderMouseBehavior: Enum.MouseBehavior,
		AdsActive: boolean,
		AdsBlend: number,
		ScopeBlend: number,
		BreathSteadyBlend: number,
		SwayClock: number,
		DuelLockTarget: Model?,
		InDuelCamMode: boolean,
		TerminalActive: boolean,
		InTerminalMode: boolean,
		TerminalProgress: number,
		TerminalOriginYaw: number,
		TerminalOriginHorizDist: number,
		TerminalOriginHeightOffset: number,
		TerminalOriginLookOffset: Vector3,
		TerminalOriginFov: number,
		TerminalViewYawBias: number,
		TerminalViewDistMult: number,
		TerminalViewHeightBias: number,
		TerminalViewNormX: number,
		UserSensitivityScale: number,
		PendingTouchDelta: Vector2,
		InShoulderMode: boolean,
		OverrodeAutoRotate: boolean,
		ShoulderYaw: number,
		ShoulderPitch: number,
		ShoulderDistance: number,
		CurrentDistance: number,
		CurrentFov: number,
		RecoilPitch: number,
		RecoilYaw: number,
		ShakeIntensity: number,
		ShakeClock: number,
		FovPunch: number,
		FlinchPitch: number,
		FlinchYaw: number,
		FlinchRoll: number,
		FlinchPitchVel: number,
		FlinchYawVel: number,
		FlinchRollVel: number,
		FlinchAppliedCF: CFrame,
		CameraRayParams: RaycastParams,
		BindingName: string,
		PostBindingName: string,
		IsBound: boolean,
		IsDestroyed: boolean,
	},
	{} :: SmoothCameraControllerImpl
))

local SmoothCameraController = {} :: SmoothCameraControllerImpl
SmoothCameraController.__index = SmoothCameraController

local WALK_XZ_SMOOTH = 16.0
local WALK_Y_SMOOTH = 8.5
local RAGDOLL_XZ_SMOOTH = 8.5
local RAGDOLL_Y_SMOOTH = 6.5
local TELEPORT_SNAP_DISTANCE = 25.0
local STANDING_EYE_OFFSET = Vector3.new(0.0, 1.5, 0.0)
local RAGDOLL_FOCUS_OFFSET = Vector3.new(0.0, 0.45, 0.0)

-- GTA V / RE4 over-the-right-shoulder framing parameters (elevated to clear bulky R15 shoulder/arm armor in ADS)
local DEFAULT_FOV = 70.0
local ADS_FOV = 54.0
local SHOULDER_DEFAULT_DIST = 6.5
local SHOULDER_MIN_DIST = 4.4
local SHOULDER_MAX_DIST = 9.5
local SHOULDER_ADS_DIST = 4.35
local SHOULDER_RIGHT_HIP = 2.05
local SHOULDER_RIGHT_ADS = 1.90
local SHOULDER_UP_HIP = 0.34
local SHOULDER_UP_ADS = 0.56
local MIN_PITCH_RAD = math.rad(-62.0)
local MAX_PITCH_RAD = math.rad(68.0)
local BASE_MOUSE_SENS = 0.0036
local WALL_CLIP_MARGIN = 0.38

-- Underdamped spring (zeta ~0.42) so a hit reads as a sharp punch with one small rebound, not a wobble
local FLINCH_STIFFNESS = 210.0
local FLINCH_DAMPING = 12.2
local FLINCH_MAX_ANGLE = 0.20
local FLINCH_SUBSTEP = 1.0 / 120.0
local FLINCH_PITCH_KICK = 1.15
local FLINCH_YAW_KICK = 0.75
local FLINCH_ROLL_KICK = 1.55

local function isFiniteNumber(n: number): boolean
	return typeof(n) == "number" and n == n and math.abs(n) < math.huge
end

local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < math.huge
		and math.abs(v.Y) < math.huge
		and math.abs(v.Z) < math.huge
end

local function getSafeMouseSensitivity(): number
	local ok, val = pcall(function()
		return UserGameSettings.MouseSensitivity
	end)
	if ok and typeof(val) == "number" and val == val then
		return math.clamp(val, 0.1, 4.0)
	end
	return 1.0
end

local function setSafeMouseDeltaSensitivity(mult: number)
	pcall(function()
		UserInputService.MouseDeltaSensitivity = math.clamp(mult, 0.25, 2.5)
	end)
end

local function getSafeCameraYInvert(): number
	local ok, val = pcall(function()
		return UserGameSettings:GetCameraYInvertValue()
	end)
	if ok and typeof(val) == "number" and (val == 1 or val == -1) then
		return val
	end
	return 1.0
end

function SmoothCameraController.new(
	character: Model,
	isRagdolledProvider: () -> boolean,
	canRotateCharacterProvider: (() -> boolean)?
): SmoothCameraController
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	local lowerTorso = character:FindFirstChild("LowerTorso") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	local startPos = if rootPart
		then rootPart.Position + STANDING_EYE_OFFSET
		else Vector3.new(0.0, 5.0, 0.0)

	local anchor = Instance.new("Part")
	anchor.Name = "AJU_SmoothCameraAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1.0
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.CFrame = CFrame.new(startPos)
	anchor.Parent = Workspace.CurrentCamera

	local camRayParams = RaycastParams.new()
	camRayParams.FilterType = Enum.RaycastFilterType.Exclude
	camRayParams.FilterDescendantsInstances = { character }
	camRayParams.IgnoreWater = true

	local self = setmetatable({
		Character = character,
		Humanoid = humanoid,
		RootPart = rootPart,
		UpperTorso = upperTorso,
		LowerTorso = lowerTorso,
		IsRagdolledProvider = isRagdolledProvider,
		CanRotateCharacterProvider = canRotateCharacterProvider,
		AnchorPart = anchor,
		CurrentPosition = startPos,
		AimLockActive = false,
		ShoulderUsedAimLock = false,
		PreShoulderMouseBehavior = Enum.MouseBehavior.Default,
		AdsActive = false,
		AdsBlend = 0.0,
		ScopeBlend = 0.0,
		BreathSteadyBlend = 0.0,
		SwayClock = 0.0,
		DuelLockTarget = nil,
		InDuelCamMode = false,
		TerminalActive = false,
		InTerminalMode = false,
		TerminalProgress = 0.0,
		TerminalOriginYaw = 0.0,
		TerminalOriginHorizDist = 8.0,
		TerminalOriginHeightOffset = 1.5,
		TerminalOriginLookOffset = Vector3.zero,
		TerminalOriginFov = DEFAULT_FOV,
		TerminalViewYawBias = 0.0,
		TerminalViewDistMult = 1.0,
		TerminalViewHeightBias = 0.26,
		TerminalViewNormX = 0.5,
		UserSensitivityScale = PerformanceTierClient.GetLookSensitivityScale(),
		PendingTouchDelta = Vector2.zero,
		InShoulderMode = false,
		OverrodeAutoRotate = false,
		ShoulderYaw = 0.0,
		ShoulderPitch = 0.0,
		ShoulderDistance = SHOULDER_DEFAULT_DIST,
		CurrentDistance = SHOULDER_DEFAULT_DIST,
		CurrentFov = DEFAULT_FOV,
		RecoilPitch = 0.0,
		RecoilYaw = 0.0,
		ShakeIntensity = 0.0,
		ShakeClock = 0.0,
		FovPunch = 0.0,
		FlinchPitch = 0.0,
		FlinchYaw = 0.0,
		FlinchRoll = 0.0,
		FlinchPitchVel = 0.0,
		FlinchYawVel = 0.0,
		FlinchRollVel = 0.0,
		FlinchAppliedCF = CFrame.identity,
		CameraRayParams = camRayParams,
		BindingName = "AJU_SmoothCam_" .. tostring(math.floor(os.clock() * 1000)) .. "_" .. tostring(math.random(1000, 9999)),
		PostBindingName = "",
		IsBound = false,
		IsDestroyed = false,
	}, SmoothCameraController)
	self.PostBindingName = self.BindingName .. "_PostFlinch"

	return self
end

function SmoothCameraController:SetAimLockActive(active: boolean)
	self.AimLockActive = active
	if not active then
		self.AdsActive = false
	end
end

function SmoothCameraController:SetAdsActive(active: boolean)
	self.AdsActive = active
end

function SmoothCameraController:SetDuelLockTarget(target: Model?)
	self.DuelLockTarget = target
end

function SmoothCameraController:SetCharacterTerminalActive(active: boolean)
	self.TerminalActive = active
	if active then
		self.AdsActive = false
	end
end

function SmoothCameraController:IsCharacterTerminalActive(): boolean
	return self.TerminalActive
end

function SmoothCameraController:SetUserSensitivityScale(mult: number)
	if not isFiniteNumber(mult) then
		return
	end
	self.UserSensitivityScale = math.clamp(mult, 0.40, 1.60)
	PerformanceTierClient.SetLookSensitivityPct(math.floor(self.UserSensitivityScale * 100.0 + 0.5))
end

function SmoothCameraController:AddTouchLookDelta(dx: number, dy: number)
	if not isFiniteNumber(dx) or not isFiniteNumber(dy) then
		return
	end
	self.PendingTouchDelta += Vector2.new(dx, dy)
end

function SmoothCameraController:AdjustShoulderZoom(deltaSteps: number)
	local lp = Players.LocalPlayer
	if lp and lp:GetAttribute("ShdScopeZoomActive") == true then
		-- Keep fixed 6.0x (16 deg FOV) optic magnification while scoped so scroll wheel never alters shoulder distance underneath
		return
	end
	self.ShoulderDistance = math.clamp(self.ShoulderDistance - deltaSteps * 0.75, SHOULDER_MIN_DIST, SHOULDER_MAX_DIST)
end

function SmoothCameraController:AddRecoilKick(
	pitchRad: number,
	yawRad: number,
	shakeStrength: number?,
	fovPunchDeg: number?
)
	self.RecoilPitch = math.clamp(self.RecoilPitch + pitchRad, -0.05, 0.22)
	self.RecoilYaw = math.clamp(self.RecoilYaw + yawRad, -0.10, 0.10)
	self.ShakeIntensity = math.clamp(self.ShakeIntensity + (shakeStrength or 0.25), 0.0, 1.35)
	self.FovPunch = math.clamp(self.FovPunch + (fovPunchDeg or 1.2), 0.0, 6.0)
end

-- hitDirWorld is the bullet/blade travel direction; the view is shoved along it (front hit snaps the head back)
function SmoothCameraController:AddHitFlinch(hitDirWorld: Vector3, intensity: number)
	if self.IsDestroyed or not isFiniteVector(hitDirWorld) or hitDirWorld.Magnitude < 1e-4 then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local strength = math.clamp(if intensity == intensity then intensity else 1.0, 0.0, 2.0)
	local localDir = camera.CFrame:VectorToObjectSpace(hitDirWorld.Unit)

	-- Always add a small upward jolt so even side hits register as an impact, then bias by direction
	local pitchKick = (0.35 + math.max(localDir.Z, 0.0) * 0.65 - localDir.Y * 0.4) * FLINCH_PITCH_KICK
	local yawKick = -localDir.X * FLINCH_YAW_KICK
	local rollKick = -localDir.X * FLINCH_ROLL_KICK + (math.random() * 2.0 - 1.0) * 0.25

	self.FlinchPitchVel += pitchKick * strength
	self.FlinchYawVel += yawKick * strength
	self.FlinchRollVel += rollKick * strength
end

function SmoothCameraController:_stepFlinch(dt: number)
	local remaining = dt
	while remaining > 1e-5 do
		local h = math.min(remaining, FLINCH_SUBSTEP)
		remaining -= h

		self.FlinchPitchVel += (-FLINCH_STIFFNESS * self.FlinchPitch - FLINCH_DAMPING * self.FlinchPitchVel) * h
		self.FlinchYawVel += (-FLINCH_STIFFNESS * self.FlinchYaw - FLINCH_DAMPING * self.FlinchYawVel) * h
		self.FlinchRollVel += (-FLINCH_STIFFNESS * self.FlinchRoll - FLINCH_DAMPING * self.FlinchRollVel) * h

		self.FlinchPitch = math.clamp(self.FlinchPitch + self.FlinchPitchVel * h, -FLINCH_MAX_ANGLE, FLINCH_MAX_ANGLE)
		self.FlinchYaw = math.clamp(self.FlinchYaw + self.FlinchYawVel * h, -FLINCH_MAX_ANGLE, FLINCH_MAX_ANGLE)
		self.FlinchRoll = math.clamp(self.FlinchRoll + self.FlinchRollVel * h, -FLINCH_MAX_ANGLE, FLINCH_MAX_ANGLE)
	end

	-- Snap to rest once negligible so idle frames skip the CFrame multiply entirely
	if
		math.abs(self.FlinchPitch) + math.abs(self.FlinchYaw) + math.abs(self.FlinchRoll) < 1e-4
		and math.abs(self.FlinchPitchVel) + math.abs(self.FlinchYawVel) + math.abs(self.FlinchRollVel) < 1e-3
	then
		self.FlinchPitch = 0.0
		self.FlinchYaw = 0.0
		self.FlinchRoll = 0.0
		self.FlinchPitchVel = 0.0
		self.FlinchYawVel = 0.0
		self.FlinchRollVel = 0.0
	end
end

function SmoothCameraController:_getFlinchCFrame(): CFrame
	if self.FlinchPitch == 0.0 and self.FlinchYaw == 0.0 and self.FlinchRoll == 0.0 then
		return CFrame.identity
	end
	return CFrame.Angles(self.FlinchPitch, self.FlinchYaw, self.FlinchRoll)
end

-- Roblox CameraModule reads camera.CFrame.LookVector each frame, so a flinch left baked in would accumulate as drift
function SmoothCameraController:_undoAppliedFlinch(camera: Camera)
	if self.FlinchAppliedCF ~= CFrame.identity then
		camera.CFrame = camera.CFrame * self.FlinchAppliedCF:Inverse()
		self.FlinchAppliedCF = CFrame.identity
	end
end

function SmoothCameraController:_applyPostCameraFlinch()
	if self.IsDestroyed then
		return
	end
	if self.InTerminalMode then
		if self.TerminalActive then
			-- Override priority-201 firearm/duel cursor lock while 3D Character Terminal is open
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
		return
	end
	if self.InShoulderMode then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local flinchCF = self:_getFlinchCFrame()
	if flinchCF ~= CFrame.identity then
		camera.CFrame = camera.CFrame * flinchCF
		self.FlinchAppliedCF = flinchCF
	end
end

function SmoothCameraController:GetShoulderPitch(): number
	return self.ShoulderPitch + self.RecoilPitch
end

function SmoothCameraController:IsShoulderCamActive(): boolean
	return self.InShoulderMode
end

function SmoothCameraController:_getTargetPosition(): Vector3?
	local isRagdolled = self.IsRagdolledProvider()

	if isRagdolled then
		local torso = self.UpperTorso or self.LowerTorso or self.RootPart
		if torso and torso.Parent then
			return torso.Position + RAGDOLL_FOCUS_OFFSET
		end
	else
		local rootPart = self.RootPart
		if rootPart and rootPart.Parent then
			return rootPart.Position + STANDING_EYE_OFFSET
		end
	end

	return nil
end

function SmoothCameraController:_enterShoulderCam(camera: Camera)
	self.InShoulderMode = true
	-- Remember the cursor state so a throwable-only aim can hand it back on exit
	self.PreShoulderMouseBehavior = UserInputService.MouseBehavior
	self.ShoulderUsedAimLock = self.AimLockActive
	-- Seed yaw/pitch from current camera look vector for a smooth zero-snap transition
	local look = camera.CFrame.LookVector
	self.ShoulderYaw = math.atan2(-look.X, -look.Z)
	self.ShoulderPitch = math.clamp(math.asin(math.clamp(look.Y, -0.99, 0.99)), MIN_PITCH_RAD, MAX_PITCH_RAD)
	self.CurrentDistance = math.clamp((camera.CFrame.Position - self.CurrentPosition).Magnitude, SHOULDER_MIN_DIST, SHOULDER_MAX_DIST)
	self.CurrentFov = camera.FieldOfView
	self.RecoilPitch = 0.0
	self.RecoilYaw = 0.0
	self.ShakeIntensity = 0.0
	self.FovPunch = 0.0
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	setSafeMouseDeltaSensitivity(1.0)
	camera.CameraType = Enum.CameraType.Scriptable
end

function SmoothCameraController:_exitShoulderCam(camera: Camera)
	if not self.InShoulderMode then
		return
	end
	self.InShoulderMode = false
	-- Gun aim manages its own cursor lock; grenade aim has to release the one it took
	if not self.ShoulderUsedAimLock then
		UserInputService.MouseBehavior = if self.PreShoulderMouseBehavior == Enum.MouseBehavior.LockCenter
			then Enum.MouseBehavior.LockCenter
			else Enum.MouseBehavior.Default
	end
	self.AdsBlend = 0.0
	self.ScopeBlend = 0.0
	self.BreathSteadyBlend = 0.0
	self.RecoilPitch = 0.0
	self.RecoilYaw = 0.0
	self.ShakeIntensity = 0.0
	self.FovPunch = 0.0
	if self.OverrodeAutoRotate then
		self.OverrodeAutoRotate = false
		local humanoid = self.Humanoid
		if humanoid and humanoid.Parent and humanoid.Health > 0 and not self.IsRagdolledProvider() then
			humanoid.AutoRotate = true
		end
	end
	camera.FieldOfView = DEFAULT_FOV
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = self.AnchorPart
end

function SmoothCameraController:_stepShoulderCamera(camera: Camera, dt: number, basePos: Vector3)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end

	local lp = Players.LocalPlayer
	local scopeActive = self.AdsActive and lp ~= nil and lp:GetAttribute("ShdScopeZoomActive") == true
	local scopeTarget = if scopeActive then 1.0 else 0.0
	self.ScopeBlend += (scopeTarget - self.ScopeBlend) * (1.0 - math.exp(-18.0 * dt))
	if self.ScopeBlend < 0.002 then
		self.ScopeBlend = 0.0
	end
	if lp then
		lp:SetAttribute("ShdScopeBlend", self.ScopeBlend)
	end

	local holdingBreath = scopeActive and lp ~= nil and lp:GetAttribute("ShdHoldingBreath") == true
	local steadyTarget = if holdingBreath then 1.0 else 0.0
	self.BreathSteadyBlend += (steadyTarget - self.BreathSteadyBlend) * (1.0 - math.exp(-10.0 * dt))
	if self.ScopeBlend > 0.02 then
		self.SwayClock += dt
	end

	local adsTarget = if self.AdsActive then 1.0 else 0.0
	local adsAlpha = 1.0 - math.exp(-12.0 * dt)
	self.AdsBlend += (adsTarget - self.AdsBlend) * adsAlpha

	local mouseDelta = UserInputService:GetMouseDelta()
	local touchDelta = self.PendingTouchDelta
	self.PendingTouchDelta = Vector2.zero
	local delta = mouseDelta + touchDelta
	self.UserSensitivityScale = PerformanceTierClient.GetLookSensitivityScale()
	local sensScale = getSafeMouseSensitivity() * self.UserSensitivityScale
	local fovSensRatio = math.clamp(
		math.tan(math.rad(self.CurrentFov * 0.5)) / math.tan(math.rad(DEFAULT_FOV * 0.5)),
		0.16,
		1.0
	)
	local baseAdsMul = 1.0 - self.AdsBlend * 0.30
	local adsSensMul = baseAdsMul + (fovSensRatio - baseAdsMul) * self.ScopeBlend
	local sens = BASE_MOUSE_SENS * sensScale * adsSensMul
	local ySign = getSafeCameraYInvert()

	self.ShoulderYaw -= delta.X * sens
	self.ShoulderPitch = math.clamp(self.ShoulderPitch - delta.Y * sens * ySign, MIN_PITCH_RAD, MAX_PITCH_RAD)

	-- Decay firearm recoil, camera shake, and FOV punch smoothly back to zero
	local recoilDecay = math.exp(-15.5 * dt)
	self.RecoilPitch *= recoilDecay
	self.RecoilYaw *= recoilDecay
	self.ShakeIntensity *= math.exp(-13.5 * dt)
	if self.ShakeIntensity < 0.003 then
		self.ShakeIntensity = 0.0
	end
	self.FovPunch *= math.exp(-15.0 * dt)
	if self.FovPunch < 0.01 then
		self.FovPunch = 0.0
	end
	self.ShakeClock += dt * 46.0

	-- Organic figure-8 sniper optic breath sway, stabilized by 88% when holding breath (Shift / Mobile STEADY)
	local swayAmp = (1.0 - 0.88 * self.BreathSteadyBlend) * self.ScopeBlend
	local swayPitch = if swayAmp > 0.005 then math.sin(self.SwayClock * 1.48) * math.rad(0.30) * swayAmp else 0.0
	local swayYaw = if swayAmp > 0.005 then math.cos(self.SwayClock * 0.94) * math.rad(0.22) * swayAmp else 0.0

	local effectiveYaw = self.ShoulderYaw + self.RecoilYaw + swayYaw
	local effectivePitch = math.clamp(self.ShoulderPitch + self.RecoilPitch + swayPitch, MIN_PITCH_RAD, MAX_PITCH_RAD)
	local rotCF = CFrame.Angles(0.0, effectiveYaw, 0.0) * CFrame.Angles(effectivePitch, 0.0, 0.0)

	-- Smoothly face upright character toward shoulder camera yaw (Scriptable camera bypasses RotationType)
	local allowRotate = if self.CanRotateCharacterProvider then self.CanRotateCharacterProvider() else true
	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if allowRotate and rootPart and rootPart.Parent and humanoid and humanoid.Health > 0 and not humanoid.Sit and humanoid.SeatPart == nil then
		if rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
			humanoid.AutoRotate = false
			self.OverrodeAutoRotate = true
			local targetRot = CFrame.Angles(0.0, effectiveYaw, 0.0)
			local yawAlpha = 1.0 - math.exp(-20.0 * dt)
			rootPart.CFrame = CFrame.new(rootPart.Position) * rootPart.CFrame.Rotation:Lerp(targetRot, yawAlpha)
		end
	elseif self.OverrodeAutoRotate then
		self.OverrodeAutoRotate = false
		if humanoid and humanoid.Parent and humanoid.Health > 0 and not self.IsRagdolledProvider() then
			humanoid.AutoRotate = true
		end
	end

	local isVehPassenger = lp ~= nil and lp:GetAttribute("IsVehiclePassenger") == true
	local vehSideSign = 1.0
	local vehDistBonus = 0.0
	local rightOffset = SHOULDER_RIGHT_HIP + (SHOULDER_RIGHT_ADS - SHOULDER_RIGHT_HIP) * self.AdsBlend
	local upOffset = SHOULDER_UP_HIP + (SHOULDER_UP_ADS - SHOULDER_UP_HIP) * self.AdsBlend
	if isVehPassenger then
		local seatIdxRaw = lp:GetAttribute("VehicleSeatIndex")
		vehSideSign = if seatIdxRaw == 3 then -1.0 else 1.0
		-- Push camera clear outside the fender and above the roof luggage rack so aiming is unobstructed
		rightOffset = vehSideSign * (4.25 + (3.85 - 4.25) * self.AdsBlend)
		upOffset = 1.65 + (1.75 - 1.65) * self.AdsBlend
		vehDistBonus = 2.0 + (1.4 - 2.0) * self.AdsBlend
	end
	local desiredDist = self.ShoulderDistance + (SHOULDER_ADS_DIST - self.ShoulderDistance) * self.AdsBlend + vehDistBonus
	self.CurrentDistance += (desiredDist - self.CurrentDistance) * (1.0 - math.exp(-14.0 * dt))

	local activeRayParams = self.CameraRayParams
	if isVehPassenger and humanoid and humanoid.SeatPart then
		local vehModel = humanoid.SeatPart:FindFirstAncestorOfClass("Model")
		if vehModel and vehModel.Parent and vehModel.Parent:IsA("Model") then
			vehModel = vehModel.Parent
		end
		if vehModel then
			local tempParams = RaycastParams.new()
			tempParams.FilterType = self.CameraRayParams.FilterType
			tempParams.IgnoreWater = self.CameraRayParams.IgnoreWater
			local list = table.clone(self.CameraRayParams.FilterDescendantsInstances)
			table.insert(list, vehModel)
			tempParams.FilterDescendantsInstances = list
			activeRayParams = tempParams
		end
	end

	local rawScopeFov = if lp then lp:GetAttribute("ShdScopeTargetFov") else nil
	local scopeFov = if typeof(rawScopeFov) == "number" and rawScopeFov == rawScopeFov
		then math.clamp(rawScopeFov, 10.0, 40.0)
		else 16.0
	local baseDesiredFov = DEFAULT_FOV + (ADS_FOV - DEFAULT_FOV) * self.AdsBlend
	local desiredFov = baseDesiredFov + (scopeFov - baseDesiredFov) * self.ScopeBlend
	local fovSpeed = if self.ScopeBlend > 0.05 or scopeActive then 20.0 else 14.0
	self.CurrentFov += (desiredFov - self.CurrentFov) * (1.0 - math.exp(-fovSpeed * dt))
	camera.FieldOfView = self.CurrentFov + self.FovPunch * (1.0 - 0.55 * self.ScopeBlend)

	-- Prevent the shoulder pivot itself from clipping into an adjacent wall
	local desiredPivot = basePos + rotCF.RightVector * rightOffset + Vector3.new(0.0, upOffset, 0.0)
	local pivotVec = desiredPivot - basePos
	local safePivot = desiredPivot
	if pivotVec.Magnitude > 0.05 then
		local sideHit = Workspace:Raycast(basePos, pivotVec, activeRayParams)
		if sideHit and sideHit.Instance.CanCollide then
			safePivot = sideHit.Position - pivotVec.Unit * math.min(WALL_CLIP_MARGIN, pivotVec.Magnitude * 0.5)
		end
	end

	-- Pull camera cleanly forward if walls or terrain sit behind the player
	local backVec = -rotCF.LookVector * self.CurrentDistance
	local shoulderCamPos = safePivot + backVec
	local backHit = Workspace:Raycast(safePivot, backVec, activeRayParams)
	if backHit and backHit.Instance.CanCollide then
		local hitDist = (backHit.Position - safePivot).Magnitude
		shoulderCamPos = safePivot - rotCF.LookVector * math.max(0.55, hitDist - WALL_CLIP_MARGIN)
	end

	-- Blend smoothly into 1st-person optic axis at character eye level when sniper scope zoom is active
	local headPart = self.Character:FindFirstChild("Head")
	local eyeAnchor = if headPart and headPart:IsA("BasePart") then headPart.Position else (basePos + Vector3.new(0.0, 0.35, 0.0))
	local scopeEyePos = eyeAnchor + rotCF.LookVector * 0.42
	local camPos = shoulderCamPos:Lerp(scopeEyePos, self.ScopeBlend)

	-- Layer tactile positional jitter + subtle roll shake when firing
	local shakeCF = CFrame.identity
	if self.ShakeIntensity > 0.003 then
		local s = self.ShakeIntensity
		local sc = self.ShakeClock
		local jx = math.sin(sc * 1.13) * 0.14 * s
		local jy = math.cos(sc * 1.67) * 0.11 * s
		local jz = math.sin(sc * 0.89) * 0.18 * s
		local jRoll = math.sin(sc * 1.37) * math.rad(1.65) * s
		shakeCF = CFrame.new(jx, jy, jz) * CFrame.Angles(0.0, 0.0, jRoll)
	end

	local flinchCF = self:_getFlinchCFrame()
	camera.CFrame = CFrame.new(camPos) * rotCF * shakeCF * flinchCF
	self.FlinchAppliedCF = flinchCF
	self.AnchorPart.CFrame = CFrame.new(basePos)
end

function SmoothCameraController:_stepDuelCamera(camera: Camera, dt: number, basePos: Vector3, target: Model)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	self.InDuelCamMode = true

	local targetPart = target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")
	if not targetPart or not targetPart:IsA("BasePart") then
		return
	end

	local toOpponent = targetPart.Position - basePos
	local flatToOpponent = Vector3.new(toOpponent.X, 0.0, toOpponent.Z)
	if flatToOpponent.Magnitude < 0.25 then
		return
	end
	local forward = flatToOpponent.Unit
	local right = Vector3.new(-forward.Z, 0.0, forward.X)

	-- Keep player character squared up toward the locked duel opponent for readable 3-direction footwork
	local allowRotate = if self.CanRotateCharacterProvider then self.CanRotateCharacterProvider() else true
	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if allowRotate and rootPart and rootPart.Parent and humanoid and humanoid.Health > 0 and not humanoid.Sit and humanoid.SeatPart == nil then
		if rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
			humanoid.AutoRotate = false
			self.OverrodeAutoRotate = true
			local targetRot = CFrame.lookAt(Vector3.zero, forward, Vector3.yAxis)
			local yawAlpha = 1.0 - math.exp(-18.0 * dt)
			rootPart.CFrame = CFrame.new(rootPart.Position) * rootPart.CFrame.Rotation:Lerp(targetRot, yawAlpha)
		end
	end

	-- For Honor over-shoulder framing: clear view of both fighters and Variasi B arc widget
	local pivotPos = basePos + right * 1.45 + Vector3.new(0.0, 2.05, 0.0)
	local desiredCamPos = pivotPos - forward * 8.6
	local cast = Workspace:Raycast(pivotPos, desiredCamPos - pivotPos, self.CameraRayParams)
	local camPos = if cast then (cast.Position + cast.Normal * 0.45) else desiredCamPos
	local focusPos = basePos:Lerp(targetPart.Position + Vector3.new(0.0, 0.35, 0.0), 0.56)

	local targetCF = CFrame.lookAt(camPos, focusPos, Vector3.yAxis) * self:_getFlinchCFrame()
	local smoothAlpha = 1.0 - math.exp(-14.0 * dt)
	camera.CFrame = camera.CFrame:Lerp(targetCF, smoothAlpha)
	camera.FieldOfView += (66.0 - camera.FieldOfView) * (1.0 - math.exp(-10.0 * dt))
end

function SmoothCameraController:_stepTerminalCamera(camera: Camera, dt: number, basePos: Vector3)
	local stageFolder = Workspace:FindFirstChild("ShdClientHoloStage")
	local stageProps = if stageFolder then stageFolder:FindFirstChild("ShdArmoryStageProps") else nil
	local armoryInstance = if stageProps then stageProps:FindFirstChild("ShdArmoryAvatar") else nil
	local armoryAvatar: Model? = if armoryInstance and armoryInstance:IsA("Model") then armoryInstance else nil
	local cameraCharacter: Model? = if armoryAvatar then armoryAvatar else self.Character
	local rootPart: BasePart? = self.RootPart
	if armoryAvatar then
		local clonedRoot = armoryAvatar:FindFirstChild("HumanoidRootPart")
		rootPart = if clonedRoot and clonedRoot:IsA("BasePart") then clonedRoot else nil
	end

	local rootPos = if rootPart and rootPart.Parent then rootPart.Position else (basePos - STANDING_EYE_OFFSET)
	local look = if rootPart and rootPart.Parent then rootPart.CFrame.LookVector else Vector3.new(0, 0, -1)
	local flatLook = Vector3.new(look.X, 0.0, look.Z)
	local forward = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-forward.Z, 0.0, forward.X)

	-- Measure live sole-to-hair vertical bounds so any R15 avatar height sits dead-center (50% X, 50% Y)
	local groundHit = Workspace:Raycast(rootPos + Vector3.new(0.0, 1.5, 0.0), Vector3.new(0.0, -10.0, 0.0), self.CameraRayParams)
	local soleY = if groundHit then groundHit.Position.Y else (rootPos.Y - 3.15)
	local headPart = if cameraCharacter then cameraCharacter:FindFirstChild("Head") else nil
	local headOffsetY = if headPart and headPart:IsA("BasePart") and rootPart and rootPart.Parent
		then (headPart.Position.Y - rootPart.Position.Y + headPart.Size.Y * 0.5)
		else 2.45
	local headTopY = rootPos.Y + headOffsetY + 0.52

	local bottomFrameY = soleY - 0.24
	local charMidY = (bottomFrameY + headTopY) * 0.5
	local charSpanY = math.clamp(headTopY - bottomFrameY, 5.4, 8.2)
	local stageDist = math.clamp(((charSpanY * 0.5) / 0.78) / math.tan(math.rad(25.0)), 8.7, 11.2)
	local stageLookTarget = Vector3.new(rootPos.X, charMidY, rootPos.Z)

	local lp = Players.LocalPlayer
	local rawMode = if lp then lp:GetAttribute("ShdStageViewMode") else nil
	local viewMode = if typeof(rawMode) == "string" then rawMode else "Front"

	local goalYawBias = 0.0
	local goalDistMult = 1.0
	local goalHeightBias = 0.26
	local goalNormX = 0.50
	if viewMode == "Backpack" then
		-- Face the agent head-on while the inventory is open
		goalYawBias = 0.0
		goalDistMult = if UserInputService.TouchEnabled then 0.96 else 1.0
		goalHeightBias = 0.24
		-- On PC the player card sits at the left, so the face has to stay right of it
		goalNormX = if UserInputService.TouchEnabled then 0.20 else 0.225
	elseif viewMode == "AR" then
		goalNormX = 0.21
	elseif viewMode == "MobileLeft" then
		goalYawBias = 0.0
		goalDistMult = 0.96
		goalHeightBias = 0.24
		goalNormX = 0.23
	end
	local frontDir = (forward * 0.97 + right * 0.24).Unit
	local baseFrontYaw = math.atan2(frontDir.X, frontDir.Z)

	if not self.InTerminalMode then
		self.InTerminalMode = true
		self.TerminalOriginHorizDist = stageDist * goalDistMult
		self.TerminalOriginYaw = baseFrontYaw + goalYawBias
		self.TerminalOriginHeightOffset = goalHeightBias
		self.TerminalOriginLookOffset = Vector3.zero
		self.TerminalOriginFov = 50.0
		self.TerminalViewYawBias = goalYawBias
		self.TerminalViewDistMult = goalDistMult
		self.TerminalViewHeightBias = goalHeightBias
		self.TerminalViewNormX = goalNormX
	else
		local subSmooth = 1.0 - math.exp(-9.0 * dt)
		local yawDiff = math.atan2(math.sin(goalYawBias - self.TerminalViewYawBias), math.cos(goalYawBias - self.TerminalViewYawBias))
		self.TerminalViewYawBias += yawDiff * subSmooth
		self.TerminalViewDistMult += (goalDistMult - self.TerminalViewDistMult) * subSmooth
		self.TerminalViewHeightBias += (goalHeightBias - self.TerminalViewHeightBias) * subSmooth
		self.TerminalViewNormX += (goalNormX - self.TerminalViewNormX) * subSmooth
	end

	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end

	if self.TerminalActive then
		-- The world-to-room switch is immediate; this short settle only refines the private-room framing.
		self.TerminalProgress = math.min(1.0, self.TerminalProgress + dt / 0.14)
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		setSafeMouseDeltaSensitivity(1.0)
	else
		self.TerminalProgress = math.max(0.0, self.TerminalProgress - dt / 0.12)
	end

	local p = self.TerminalProgress
	local eased = if p < 0.5 then (4.0 * p * p * p) else (1.0 - ((-2.0 * p + 2.0) ^ 3) * 0.5)

	-- Cylindrical shortest-angle orbit around the character avoids straight-line CFrame:Lerp cutting through the head
	local targetYaw = baseFrontYaw + self.TerminalViewYawBias
	local deltaYaw = math.atan2(math.sin(targetYaw - self.TerminalOriginYaw), math.cos(targetYaw - self.TerminalOriginYaw))
	local curYaw = self.TerminalOriginYaw + deltaYaw * eased
	local arcClearance = math.sin(math.pi * eased) * 0.75
	local effectiveStageDist = stageDist * self.TerminalViewDistMult
	local curHorizDist = self.TerminalOriginHorizDist + (effectiveStageDist - self.TerminalOriginHorizDist) * eased + arcClearance
	local curHeightOffset = self.TerminalOriginHeightOffset + (self.TerminalViewHeightBias - self.TerminalOriginHeightOffset) * eased

	-- Parallel lateral framing shift places avatar cleanly on the left stage for Backpack & Mobile tabs
	local vp = camera.ViewportSize
	local aspect = if vp.Y > 1 then math.clamp(vp.X / vp.Y, 1.15, 2.45) else 1.77
	local halfWidthWorld = effectiveStageDist * math.tan(math.rad(25.0)) * aspect
	local camLookHoriz = Vector3.new(-math.sin(curYaw), 0.0, -math.cos(curYaw))
	local camRightHoriz = camLookHoriz:Cross(Vector3.yAxis)
	local lateralShift = camRightHoriz * ((0.50 - self.TerminalViewNormX) * 1.72 * halfWidthWorld * eased)

	local desiredCamPos = Vector3.new(
		rootPos.X + math.sin(curYaw) * curHorizDist,
		charMidY + curHeightOffset,
		rootPos.Z + math.cos(curYaw) * curHorizDist
	) + lateralShift
	local shiftedLookTarget = stageLookTarget + lateralShift
	local cast = Workspace:Raycast(shiftedLookTarget, desiredCamPos - shiftedLookTarget, self.CameraRayParams)
	local camPos = if cast and cast.Instance.CanCollide
		then (cast.Position + cast.Normal * WALL_CLIP_MARGIN)
		else desiredCamPos

	local curLook = shiftedLookTarget + self.TerminalOriginLookOffset * (1.0 - eased)
	camera.CFrame = CFrame.lookAt(camPos, curLook, Vector3.yAxis)
	camera.FieldOfView = self.TerminalOriginFov + (50.0 - self.TerminalOriginFov) * eased
	self.AnchorPart.CFrame = CFrame.new(basePos)
end

function SmoothCameraController:_stepCamera(dt: number)
	if self.IsDestroyed then
		return
	end

	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	if self.AnchorPart.Parent ~= camera then
		self.AnchorPart.Parent = camera
	end

	local safeDt = math.min(dt, 0.1)
	self:_undoAppliedFlinch(camera)
	self:_stepFlinch(safeDt)

	local targetPos = self:_getTargetPosition()
	if not targetPos or not isFiniteVector(targetPos) then
		return
	end

	local isRagdolled = self.IsRagdolledProvider()
	local current = self.CurrentPosition

	if (targetPos - current).Magnitude > TELEPORT_SNAP_DISTANCE then
		current = targetPos
	else
		local xzRate = if isRagdolled then RAGDOLL_XZ_SMOOTH elseif self.AimLockActive then 24.0 else WALK_XZ_SMOOTH
		local yRate = if isRagdolled then RAGDOLL_Y_SMOOTH elseif self.AimLockActive then 14.0 else WALK_Y_SMOOTH

		local xzAlpha = 1.0 - math.exp(-xzRate * safeDt)
		local yAlpha = 1.0 - math.exp(-yRate * safeDt)

		current = Vector3.new(
			current.X + (targetPos.X - current.X) * xzAlpha,
			current.Y + (targetPos.Y - current.Y) * yAlpha,
			current.Z + (targetPos.Z - current.Z) * xzAlpha
		)
	end

	self.CurrentPosition = current

	local holoStage = Workspace:FindFirstChild("ShdClientHoloStage")
	if holoStage and not table.find(self.CameraRayParams.FilterDescendantsInstances, holoStage) then
		local filterCopy = table.clone(self.CameraRayParams.FilterDescendantsInstances)
		table.insert(filterCopy, holoStage)
		self.CameraRayParams.FilterDescendantsInstances = filterCopy
	end

	local wantsTerminalCam = (self.TerminalActive or (self.InTerminalMode and self.TerminalProgress > 0.0001)) and (not isRagdolled)
	if wantsTerminalCam then
		if self.InShoulderMode then
			self:_exitShoulderCam(camera)
		elseif self.InDuelCamMode then
			self.InDuelCamMode = false
			if self.OverrodeAutoRotate then
				self.OverrodeAutoRotate = false
				local hum = self.Humanoid
				if hum and hum.Parent and hum.Health > 0 then
					hum.AutoRotate = true
				end
			end
		end
		self:_stepTerminalCamera(camera, safeDt, current)
		if self.TerminalActive or self.TerminalProgress > 0.0001 then
			return
		end
	end

	if self.InTerminalMode then
		self.InTerminalMode = false
		self.TerminalProgress = 0.0
		camera.FieldOfView = DEFAULT_FOV
		if isRagdolled or (not self.AimLockActive and self.DuelLockTarget == nil) then
			camera.CameraSubject = self.AnchorPart
			camera.CameraType = Enum.CameraType.Custom
		end
	end

	local lp = Players.LocalPlayer
	local throwableArmed = if lp then lp:GetAttribute("ShdThrowableArmed") == true else false
	local wantsShoulderCam = (self.AimLockActive or throwableArmed) and (not isRagdolled)
	if wantsShoulderCam then
		self.InDuelCamMode = false
		if not self.InShoulderMode then
			self:_enterShoulderCam(camera)
		end
		self.ShoulderUsedAimLock = self.ShoulderUsedAimLock or self.AimLockActive
		self:_stepShoulderCamera(camera, safeDt, current)
		return
	end

	local duelTarget = self.DuelLockTarget
	local wantsDuelCam = duelTarget ~= nil and duelTarget:IsDescendantOf(Workspace) and (not isRagdolled)
	if wantsDuelCam and duelTarget then
		if self.InShoulderMode then
			self:_exitShoulderCam(camera)
		end
		self:_stepDuelCamera(camera, safeDt, current, duelTarget)
		return
	end

	if self.InDuelCamMode then
		self.InDuelCamMode = false
		if self.OverrodeAutoRotate then
			self.OverrodeAutoRotate = false
			local hum = self.Humanoid
			if hum and hum.Parent and hum.Health > 0 then
				hum.AutoRotate = true
			end
		end
		camera.FieldOfView = DEFAULT_FOV
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = self.AnchorPart
	end

	if self.InShoulderMode then
		self:_exitShoulderCam(camera)
	end

	self.AnchorPart.CFrame = CFrame.new(current)
	setSafeMouseDeltaSensitivity(PerformanceTierClient.GetLookSensitivityScale())
	if camera.CameraSubject == self.Humanoid or camera.CameraSubject == nil then
		camera.CameraSubject = self.AnchorPart
	end
end

function SmoothCameraController:Start()
	if self.IsDestroyed or self.IsBound then
		return
	end

	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraSubject = self.AnchorPart
	end

	-- Run right before Roblox CameraModule (RenderPriority.Camera = 200) for zero-lag smoothed tracking
	RunService:BindToRenderStep(self.BindingName, Enum.RenderPriority.Camera.Value - 1, function(dt: number)
		self:_stepCamera(dt)
	end)
	-- Custom-cam flinch must layer on top of CameraModule's output (priority 200) and the aim-lock step (201)
	RunService:BindToRenderStep(self.PostBindingName, Enum.RenderPriority.Camera.Value + 2, function()
		self:_applyPostCameraFlinch()
	end)
	self.IsBound = true
end

function SmoothCameraController:Destroy()
	if self.IsDestroyed then
		return
	end
	self.IsDestroyed = true
	setSafeMouseDeltaSensitivity(1.0)

	if self.IsBound then
		self.IsBound = false
		RunService:UnbindFromRenderStep(self.BindingName)
		RunService:UnbindFromRenderStep(self.PostBindingName)
	end

	local liveCamera = Workspace.CurrentCamera
	if liveCamera then
		self:_undoAppliedFlinch(liveCamera)
	end

	if self.OverrodeAutoRotate then
		self.OverrodeAutoRotate = false
		local humanoid = self.Humanoid
		if humanoid and humanoid.Parent and humanoid.Health > 0 then
			humanoid.AutoRotate = true
		end
	end

	local camera = Workspace.CurrentCamera
	if camera then
		if self.InShoulderMode or self.InDuelCamMode or self.InTerminalMode then
			self.InShoulderMode = false
			self.InDuelCamMode = false
			self.InTerminalMode = false
			camera.FieldOfView = DEFAULT_FOV
			camera.CameraType = Enum.CameraType.Custom
		end
		if camera.CameraSubject == self.AnchorPart then
			local humanoid = self.Humanoid
			if humanoid and humanoid.Parent then
				camera.CameraSubject = humanoid
			end
		end
	end

	if self.AnchorPart and self.AnchorPart.Parent then
		self.AnchorPart:Destroy()
	end
end

return SmoothCameraController
