--!strict
--!native

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local PerformanceConfig = require(Shared:WaitForChild("PerformanceConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local ProceduralArmIK = require(Shared:WaitForChild("ProceduralArmIK"))
local ProceduralFootIK = require(Shared:WaitForChild("ProceduralFootIK"))
local AlsObserver = require(Shared:WaitForChild("AlsController"):WaitForChild("AlsObserver"))
local WeaponAnimations = require(Shared:WaitForChild("WeaponAnimations"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local ProceduralActionAnim = require(SurvivalShared:WaitForChild("ProceduralActionAnim"))
local ProceduralMeleeAnim = require(SurvivalShared:WaitForChild("ProceduralMeleeAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local Types = require(script.Parent.Types)
local Helpers = require(script.Parent.Helpers)

type RagdollMode = Types.RagdollMode
type InternalState = Types.InternalState
type JointGroup = Types.JointGroup
type JointGroupTuning = Types.JointGroupTuning
type LimpSide = Types.LimpSide
type ControllerOwnerMode = Types.ControllerOwnerMode
type BetaFeatureSupport = Types.BetaFeatureSupport
type TrackedJoint = Types.TrackedJoint
type ActiveRagdollControllerImpl = Types.ActiveRagdollControllerImpl
type ActiveRagdollController = Types.ActiveRagdollController

local SURVIVAL_ATTR = Helpers.SURVIVAL_ATTR
local WAKEUP_FACE_UP_ATTR = Helpers.WAKEUP_FACE_UP_ATTR
local WAKEUP_ROLL_DIR_ATTR = Helpers.WAKEUP_ROLL_DIR_ATTR
local WAKEUP_DURATION_ATTR = Helpers.WAKEUP_DURATION_ATTR
local WAKEUP_YAW_ATTR = Helpers.WAKEUP_YAW_ATTR
local WAKEUP_SEQ_ATTR = Helpers.WAKEUP_SEQ_ATTR
local LEFT_ARM_PARTS = Helpers.LEFT_ARM_PARTS
local RIGHT_ARM_PARTS = Helpers.RIGHT_ARM_PARTS
local IS_CLIENT = Helpers.IS_CLIENT
local CLIENT_GAME_SETTINGS = Helpers.CLIENT_GAME_SETTINGS
local LIMP_CYCLE_ORDER = Helpers.LIMP_CYCLE_ORDER
local ALS_LOOP_CLIP_KEYS = Helpers.ALS_LOOP_CLIP_KEYS
local LOWER_BODY_ACTION_URL_SET = Helpers.LOWER_BODY_ACTION_URL_SET

local getClientPerfSpec = Helpers.getClientPerfSpec
local isClientRobloxShiftLocked = Helpers.isClientRobloxShiftLocked
local isTerminalScanTrack = Helpers.isTerminalScanTrack
local resolveStanceClipKey = Helpers.resolveStanceClipKey
local wrapAngleRad = Helpers.wrapAngleRad
local shortestAngleDelta = Helpers.shortestAngleDelta
local yawFromFlatVector = Helpers.yawFromFlatVector
local resolveJointLegSide = Helpers.resolveJointLegSide
local computeWorstPartHealthRatio = Helpers.computeWorstPartHealthRatio
local hasAnySeveredPart = Helpers.hasAnySeveredPart
local computeLegHealthInjury = Helpers.computeLegHealthInjury
local isPlayerSteering = Helpers.isPlayerSteering
local isFiniteNumber = Helpers.isFiniteNumber
local isFiniteVector = Helpers.isFiniteVector
local isSameCFrame = Helpers.isSameCFrame
local sampleOrganicWave = Helpers.sampleOrganicWave
local resolveJointPart = Helpers.resolveJointPart
local resolveJointGroup = Helpers.resolveJointGroup
local probeProperty = Helpers.probeProperty
local isArmJointOnSide = Helpers.isArmJointOnSide
local isTacticalDownedAction = Helpers.isTacticalDownedAction

return function(ActiveRagdollController: ActiveRagdollControllerImpl)
function ActiveRagdollController:_ensureAlsLoopTrack(
	clip: WeaponAnimations.BlenderAnimClipSpec
): AnimationTrack?
	local animator = self:_getAnimator()
	if not animator then
		return nil
	end
	local track = self:_loadBlenderTrack(animator, clip, false)
	if not track then
		return nil
	end
	local resolved = track :: AnimationTrack
	resolved.Priority = clip.Priority
	resolved.Looped = true
	if not resolved.IsPlaying then
		local initW = if clip.Key == "ALS_Idle" then 1.0 else 0.001
		local okPlay = pcall(function()
			resolved:Play(clip.FadeInSec, initW, 1.0)
		end)
		if not okPlay then
			return nil
		end
		self.AlsLoopWeights[clip.Key] = initW
	end
	self.AlsLoopTracks[clip.Key] = resolved
	return resolved
end

function ActiveRagdollController:_playAlsTransitionClip(clipKey: string, speed: number?): boolean
	local clip = WeaponAnimations.GetClip(clipKey)
	if not clip then
		return false
	end
	local animator = self:_getAnimator()
	if not animator then
		return false
	end
	if self.AlsTransitionTrack and self.AlsTransitionTrack.IsPlaying then
		pcall(function()
			(self.AlsTransitionTrack :: AnimationTrack):Stop(0.06)
		end)
	end
	local track = self:_loadBlenderTrack(animator, clip, false)
	if not track then
		return false
	end
	local resolved = track :: AnimationTrack
	resolved.Priority = clip.Priority
	resolved.Looped = false
	local safeSpeed = math.clamp(if typeof(speed) == "number" then speed else 1.0, 0.5, 1.8)
	local okPlay = pcall(function()
		resolved:Play(clip.FadeInSec, 1.0, safeSpeed)
	end)
	if not okPlay then
		return false
	end
	self.AlsTransitionTrack = resolved
	self.AlsTransitionKey = clip.Key
	self.AlsTransitionRemaining = clip.BaseDurationSec / safeSpeed
	return true
end

function ActiveRagdollController:_stopAlsLocomotionLayer(fadeOutSec: number?)
	local fade = if typeof(fadeOutSec) == "number" then math.max(fadeOutSec, 0.0) else 0.10
	if self.AlsTransitionTrack then
		local tr = self.AlsTransitionTrack
		self.AlsTransitionTrack = nil
		self.AlsTransitionKey = ""
		self.AlsTransitionRemaining = 0.0
		pcall(function()
			if tr.IsPlaying then
				tr:Stop(fade)
			end
		end)
	end
	for key, track in self.AlsLoopTracks do
		pcall(function()
			if track.IsPlaying then
				track:Stop(fade)
			end
		end)
		self.AlsLoopTracks[key] = nil
		self.AlsLoopWeights[key] = nil
	end
	self.AlsLockedIdleActive = false
	self.AlsTurnActive = false
	self.AlsPeakMoveSpeed = 0.0
	self.AlsSmoothedWarpYaw = 0.0
	self.AlsLeanPitch = 0.0
	self.AlsBankRoll = 0.0
	if self.AlsControllingRootYaw then
		self.AlsControllingRootYaw = false
		if self.IsLocalOwner and self.Character.Parent then
			self.Character:SetAttribute("AlsManualRootYaw", false)
		end
	end
	if self.AlsOwnsAutoRotate then
		self.AlsOwnsAutoRotate = false
		local hum = self.Humanoid
		if self.IsLocalOwner and hum and hum.Parent and hum.Health > 0 and self.InternalState == "ActiveWalk" and not self.IsCatchStepping then
			hum.AutoRotate = self.OriginalAutoRotate
		end
	end
	self:_releaseShiftLockSprintOverride()
end

function ActiveRagdollController:_releaseShiftLockSprintOverride()
	if not self.AlsShiftLockSprintOverride then
		return
	end
	self.AlsShiftLockSprintOverride = false
	if
		self.IsLocalPlayer
		and IS_CLIENT
		and CLIENT_GAME_SETTINGS ~= nil
		and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	then
		local eq = self.Character:FindFirstChildOfClass("Tool")
		local holdingGun = eq ~= nil and not MeleeConfig.IsMeleeBlade(eq) and WeaponConfig.IsBallisticGun(eq)
		if not holdingGun then
			(CLIENT_GAME_SETTINGS :: UserGameSettings).RotationType = Enum.RotationType.CameraRelative
		end
	end
end

function ActiveRagdollController:_hasLowerBodyCombatOverride(): boolean
	if self.FinisherActive or self:_hasLowerBodyWorldOverride() then
		return true
	end
	if self.BlenderActiveClipKey ~= nil and self.BlenderActiveTrack ~= nil and self.BlenderActiveTrack.IsPlaying then
		local activeClip = WeaponAnimations.GetClip(self.BlenderActiveClipKey)
		if activeClip and activeClip.DrivesLowerBody then
			return true
		end
	end
	local animator = self:_getAnimator()
	if animator then
		for _, playing in animator:GetPlayingAnimationTracks() do
			if playing.Priority ~= Enum.AnimationPriority.Core and playing.Priority.Value >= Enum.AnimationPriority.Action.Value then
				local anim = playing.Animation
				if anim and LOWER_BODY_ACTION_URL_SET[anim.AnimationId] then
					return true
				end
			end
		end
	end
	return false
end

function ActiveRagdollController:_stepAlsLocomotionLayer(dt: number)
	local alsCfg = RagdollConfig.AlsLocomotion
	if not alsCfg.Enabled or self.IsLocalPlayer or self.Character:GetAttribute("ALSStance") ~= nil then
		if next(self.AlsLoopTracks) ~= nil or self.AlsControllingRootYaw or self.AlsOwnsAutoRotate then
			self:_stopAlsLocomotionLayer(0.08)
		end
		return
	end

	local safeDt = math.clamp(dt, 1.0 / 240.0, 0.10)
	local healthyAlsActive = self.InternalState == "ActiveWalk"
		and not self.IsCrawling
		and not (self.IsActiveWalkLimpTuned and self.EffectiveLimpSide ~= "None")
		and not self.FinisherActive

	if not healthyAlsActive then
		if next(self.AlsLoopTracks) ~= nil or self.AlsControllingRootYaw or self.AlsOwnsAutoRotate then
			self:_stopAlsLocomotionLayer(0.08)
		end
		return
	end

	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not rootPart or not rootPart.Parent or not humanoid or humanoid.Health <= 0 then
		return
	end
	local terminalOpen = self.IsLocalPlayer
		and IS_CLIENT
		and Players.LocalPlayer ~= nil
		and Players.LocalPlayer:GetAttribute("ShdTerminalOpen") == true

	local equippedTool = self.Character:FindFirstChildOfClass("Tool")
	local holdingMelee = equippedTool ~= nil and MeleeConfig.IsMeleeBlade(equippedTool)
	local holdingFirearm = equippedTool ~= nil and not holdingMelee and WeaponConfig.IsBallisticGun(equippedTool)
	local duelLocked = holdingMelee
		and (self.DuelLocked or self.Character:GetAttribute(SURVIVAL_ATTR.DuelLockedOn) == true)
	local loco = self.WeaponLoco
	local reloadPend = if self.IsLocalPlayer and IS_CLIENT and Players.LocalPlayer ~= nil
		then Players.LocalPlayer:GetAttribute("ShdReloadPendingUntil")
		else nil
	local firearmCombatActive = holdingFirearm
		and (
			loco.TriggerActive
			or loco.AdsActive
			or self.FirearmReloadElapsed > 0.0
			or (equippedTool ~= nil and equippedTool:GetAttribute(SURVIVAL_ATTR.IsReloading) == true)
			or (typeof(reloadPend) == "number" and os.clock() < reloadPend)
		)
	local isSprinting = (self.Character:GetAttribute(SURVIVAL_ATTR.IsSprinting) == true) and not firearmCombatActive
	local isWalkToggled = self.Character:GetAttribute(SURVIVAL_ATTR.IsWalkToggled) == true
	local isMobileAnalogWalk = self.Character:GetAttribute("MobileAnalogWalk") == true
	local wantsWalkGait = isWalkToggled or isMobileAnalogWalk
	local rawShiftLocked = self.IsLocalPlayer
		and IS_CLIENT
		and not holdingFirearm
		and not duelLocked
		and isClientRobloxShiftLocked(self.AlsShiftLockSprintOverride)
	if self.AlsShiftLockSprintOverride and (not rawShiftLocked or not isSprinting) then
		self:_releaseShiftLockSprintOverride()
	end
	local shiftLocked = rawShiftLocked and not isSprinting
	local lookingMode = ((holdingFirearm or rawShiftLocked) and not isSprinting) or duelLocked
	self.AlsRotationMode = if lookingMode then "LookingDirection" else "VelocityDirection"

	local fwdSpeed = -self.SmoothedLocalVel.Z
	local rightSpeed = self.SmoothedLocalVel.X
	local planarSpeed = math.sqrt(fwdSpeed * fwdSpeed + rightSpeed * rightSpeed)
	local isGrounded = self:_isCharacterGrounded()
	local moveDir = humanoid.MoveDirection
	local moveFlat = Vector3.new(moveDir.X, 0.0, moveDir.Z)
	local moveDirMag = moveFlat.Magnitude
	local isSteering = if self.IsLocalOwner then moveDirMag >= 0.08 else planarSpeed >= 1.05

	-- Compute Hip Orientation Warping (-sin(2*theta) * maxWarp) for Looking-Direction 8-way diagonals on both Owner & Observers
	local lowerOverride = self:_hasLowerBodyCombatOverride()
	local moveAlpha = if isGrounded and not lowerOverride
		then math.clamp((planarSpeed - 0.65) / 2.2, 0.0, 1.0)
		else 0.0
	local targetWarpYaw = 0.0
	if lookingMode and moveAlpha > 0.02 and planarSpeed > 0.45 then
		local invSpd = 1.0 / planarSpeed
		local fwdN = fwdSpeed * invSpd
		local rightN = rightSpeed * invSpd
		local maxWarpRad = math.rad(alsCfg.MaxOrientationWarpDeg)
		targetWarpYaw = math.clamp(-2.0 * fwdN * rightN, -1.0, 1.0) * maxWarpRad * moveAlpha
	end
	local warpAlpha = 1.0 - math.exp(-alsCfg.OrientationWarpSmoothRate * safeDt)
	self.AlsSmoothedWarpYaw += (targetWarpYaw - self.AlsSmoothedWarpYaw) * warpAlpha
	if math.abs(targetWarpYaw) < 0.001 and math.abs(self.AlsSmoothedWarpYaw) < 0.002 then
		self.AlsSmoothedWarpYaw = 0.0
	end

	-- Velocity / acceleration torso lean & turn banking
	local targetLeanPitch = 0.0
	local targetBankRoll = 0.0
	if isGrounded and not lowerOverride and moveAlpha > 0.02 then
		local speedNorm = math.clamp(fwdSpeed / math.max(alsCfg.JogSpeed, 1.0), -0.65, 1.45)
		local fwdAccel = -self.SmoothedLocalAccel.Z
		local extraSprintLean = if isSprinting and fwdSpeed > 8.0 then alsCfg.SprintExtraLeanRad else 0.0
		targetLeanPitch = math.clamp(
			-(speedNorm * 0.055 + extraSprintLean + math.max(0.0, fwdAccel) * alsCfg.AccelLeanPitchGain),
			-alsCfg.MaxLeanPitchRad,
			alsCfg.MaxLeanPitchRad * 0.55
		)
		targetBankRoll = math.clamp(
			self.SmoothedYawRate * math.clamp(planarSpeed / 14.0, 0.0, 1.15) * alsCfg.TurnBankRollGain * 3.2,
			-alsCfg.MaxBankRollRad,
			alsCfg.MaxBankRollRad
		)
	end
	local leanAlpha = 1.0 - math.exp(-10.5 * safeDt)
	self.AlsLeanPitch += (targetLeanPitch - self.AlsLeanPitch) * leanAlpha
	self.AlsBankRoll += (targetBankRoll - self.AlsBankRoll) * leanAlpha
	if math.abs(targetLeanPitch) < 0.001 and math.abs(self.AlsLeanPitch) < 0.0015 then
		self.AlsLeanPitch = 0.0
	end
	if math.abs(targetBankRoll) < 0.001 and math.abs(self.AlsBankRoll) < 0.0015 then
		self.AlsBankRoll = 0.0
	end

	-- Non-owner Observers receive replicated ALS Animator tracks automatically; never double-play or touch WalkSpeed/AutoRotate
	if not self.IsLocalOwner then
		return
	end

	self:_setAnimateScriptEnabled(false)
	if terminalOpen then
		local animator = self:_getAnimator()
		if animator then
			local idleTrack = self.AlsLoopTracks.ALS_Idle
			for _, playing in animator:GetPlayingAnimationTracks() do
				if
					playing ~= idleTrack
					and not isTerminalScanTrack(playing)
					and playing.Priority ~= Enum.AnimationPriority.Core
					and playing.Priority.Value >= Enum.AnimationPriority.Movement.Value
				then
					playing:Stop(0.06)
				end
			end
		end
	end

	-- Authoritative 3-Gait WalkSpeed sync for LocalPlayer when no world/medical/carry slow-walk owns speed
	local treatedAttr = self.Character:GetAttribute(SURVIVAL_ATTR.BeingTreatedBy)
	local isBeingTreated = typeof(treatedAttr) == "string" and treatedAttr ~= ""
	local actorAction = self.Character:GetAttribute(SURVIVAL_ATTR.DownedActorAction)
	local hasDownedAction = typeof(actorAction) == "string" and actorAction ~= ""
	local isCarrying = self.Character:GetAttribute(SURVIVAL_ATTR.IsCarrying) == true
	local isProneStance = self.Character:GetAttribute("SurvivalProneToggled") == true
	local isCrouchStance = not isProneStance and (isWalkToggled == true)

	if
		self.IsLocalPlayer
		and not isBeingTreated
		and not hasDownedAction
		and not isCarrying
		and not self.WasWorldSpeedModified
		and not self.IsCatchStepping
	then
		local desiredSpeed = if isProneStance
			then 4.5
			elseif isCrouchStance then 7.2
			elseif isSprinting then alsCfg.SprintSpeed
			else alsCfg.JogSpeed
		if math.abs(humanoid.WalkSpeed - desiredSpeed) > 0.08 then
			humanoid.WalkSpeed = desiredSpeed
		end
	end

	-- Scale Roblox default Running footstep volume & cadence by stance (silent belly crawl, quiet crouch)
	local runSound = rootPart:FindFirstChild("Running")
	if runSound and runSound:IsA("Sound") then
		local baseVolAttr = runSound:GetAttribute("BaseDefaultVolume")
		local baseVol = if typeof(baseVolAttr) == "number"
			then baseVolAttr
			else (function()
				local v = math.max(0.1, runSound.Volume)
				runSound:SetAttribute("BaseDefaultVolume", v)
				return v
			end)()
		local targetVol = if isProneStance then 0.0 elseif isCrouchStance then (baseVol * 0.32) else baseVol
		local targetPitch = if isProneStance then 0.65 elseif isCrouchStance then 0.74 else 1.0
		if math.abs(runSound.Volume - targetVol) > 0.01 then
			runSound.Volume = targetVol
		end
		if math.abs(runSound.PlaybackSpeed - targetPitch) > 0.01 then
			runSound.PlaybackSpeed = targetPitch
		end
	end

	-- Dual-Mode Root Heading Control: Firearm / Shift-Lock Looking-Direction, Idle Aim-Offset / Turn-in-Place & Camera-Relative Velocity-Direction
	local currentRootYaw = yawFromFlatVector(rootPart.CFrame.LookVector, 0.0)
	local inDodgeMove = self.DuelDodgeDir ~= "None" and self.DuelDodgeElapsed < self.DuelDodgeDuration
	local inMeleeCommit = self.MeleeDashActive or self.MeleeSwingActive or self.DuelAttackActive
	local lowerWorldOverride = self:_hasLowerBodyWorldOverride()
	local wantsManualRootYaw = false

	if
		(holdingFirearm or rawShiftLocked)
		and self.IsLocalPlayer
		and IS_CLIENT
		and not inDodgeMove
		and not inMeleeCommit
		and not terminalOpen
		and not lowerWorldOverride
		and not isBeingTreated
	then
		local cam = Workspace.CurrentCamera
		local camYaw = if cam then yawFromFlatVector(cam.CFrame.LookVector, currentRootYaw) else currentRootYaw
		if isSprinting and (isSteering or planarSpeed > 1.5) then
			-- Velocity-Direction Sprint: switch Shift-Lock RotationType to MovementRelative while sprinting so Roblox C++ does not snap root to camera
			wantsManualRootYaw = true
			if rawShiftLocked and CLIENT_GAME_SETTINGS ~= nil then
				self.AlsShiftLockSprintOverride = true
				(CLIENT_GAME_SETTINGS :: UserGameSettings).RotationType = Enum.RotationType.MovementRelative
			end
			self.AlsLockedIdleActive = false
			self.AlsTurnActive = false
			local wishYaw = if moveDirMag > 0.08 then yawFromFlatVector(moveFlat, currentRootYaw) else currentRootYaw
			if rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
				local stepAlpha = 1.0 - math.exp(-alsCfg.RootHeadingTurnRate * safeDt)
				local nextYaw = wrapAngleRad(currentRootYaw + shortestAngleDelta(currentRootYaw, wishYaw) * stepAlpha)
				rootPart.CFrame = CFrame.new(rootPart.Position) * CFrame.Angles(0.0, nextYaw, 0.0)
			end
		elseif holdingFirearm and not isSteering and planarSpeed < 1.15 and not firearmCombatActive then
			self:_releaseShiftLockSprintOverride()
			-- Stationary Firearm Looking-Direction Idle: lock feet up to +-68 deg (+-42 deg in ADS) then trigger ALS_TurnInPlace_L90/R90
			wantsManualRootYaw = true
			if not self.AlsLockedIdleActive then
				self.AlsLockedIdleActive = true
				self.AlsLockedIdleYaw = currentRootYaw
				self.AlsTurnActive = false
			end

			local threshDeg = if loco.AdsActive then 42.0 else alsCfg.TurnInPlaceThresholdDeg
			local deltaToCam = shortestAngleDelta(self.AlsLockedIdleYaw, camYaw)
			if not self.AlsTurnActive and math.abs(deltaToCam) > math.rad(threshDeg) and isGrounded then
				local turnLeft = deltaToCam > 0.0
				local stepMag = math.min(math.abs(deltaToCam), math.rad(alsCfg.TurnInPlaceStepDeg))
				self.AlsTurnStartYaw = currentRootYaw
				self.AlsTurnTargetYaw = wrapAngleRad(self.AlsLockedIdleYaw + (if turnLeft then stepMag else -stepMag))
				self.AlsLockedIdleYaw = self.AlsTurnTargetYaw
				self.AlsTurnElapsed = 0.0
				self.AlsTurnDuration = 0.52
				self.AlsTurnActive = true
				self:_playAlsTransitionClip(if turnLeft then "ALS_TurnInPlace_L90" else "ALS_TurnInPlace_R90", 1.0)
			end

			local desiredIdleYaw = self.AlsLockedIdleYaw
			if self.AlsTurnActive then
				self.AlsTurnElapsed += safeDt
				local u = math.clamp(self.AlsTurnElapsed / math.max(self.AlsTurnDuration, 0.15), 0.0, 1.0)
				local s = u * u * (3.0 - 2.0 * u)
				desiredIdleYaw = wrapAngleRad(
					self.AlsTurnStartYaw + shortestAngleDelta(self.AlsTurnStartYaw, self.AlsTurnTargetYaw) * s
				)
				if u >= 1.0 then
					self.AlsTurnActive = false
				end
			end
			if rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
				local holdAlpha = 1.0 - math.exp(-26.0 * safeDt)
				local nextYaw = wrapAngleRad(currentRootYaw + shortestAngleDelta(currentRootYaw, desiredIdleYaw) * holdAlpha)
				rootPart.CFrame = CFrame.new(rootPart.Position) * CFrame.Angles(0.0, nextYaw, 0.0)
			end
		else
			-- Moving in Looking-Direction, Shift-Locked, or actively firing/ADS/reloading: track root yaw smoothly to camera
			self:_releaseShiftLockSprintOverride()
			wantsManualRootYaw = true
			self.AlsLockedIdleActive = false
			if self.AlsTurnActive then
				self.AlsTurnActive = false
				if self.AlsTransitionKey == "ALS_TurnInPlace_L90" or self.AlsTransitionKey == "ALS_TurnInPlace_R90" then
					if self.AlsTransitionTrack and self.AlsTransitionTrack.IsPlaying then
						pcall(function()
							(self.AlsTransitionTrack :: AnimationTrack):Stop(0.08)
						end)
					end
					self.AlsTransitionTrack = nil
					self.AlsTransitionKey = ""
					self.AlsTransitionRemaining = 0.0
				end
			end
			if rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
				local snapAlpha = 1.0 - math.exp(-alsCfg.SnapToAimTurnRate * safeDt)
				local nextYaw = wrapAngleRad(currentRootYaw + shortestAngleDelta(currentRootYaw, camYaw) * snapAlpha)
				rootPart.CFrame = CFrame.new(rootPart.Position) * CFrame.Angles(0.0, nextYaw, 0.0)
			end
		end
	else
		self:_releaseShiftLockSprintOverride()
		self.AlsLockedIdleActive = false
		self.AlsTurnActive = false
		-- Velocity-Direction (Unarmed / Free-Flow Melee without Shift-Lock): follow camera-relative MoveDirection smoothly
		if
			self.IsLocalPlayer
			and IS_CLIENT
			and not duelLocked
			and not inDodgeMove
			and not inMeleeCommit
			and not terminalOpen
			and not lowerWorldOverride
			and not isBeingTreated
			and not self.IsCatchStepping
		then
			if humanoid.AutoRotate ~= self.OriginalAutoRotate then
				humanoid.AutoRotate = self.OriginalAutoRotate
			end
			if isSteering and moveDirMag > 0.08 and rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
				local wishYaw = yawFromFlatVector(moveFlat, currentRootYaw)
				local stepAlpha = 1.0 - math.exp(-alsCfg.RootHeadingTurnRate * safeDt)
				local nextYaw = wrapAngleRad(currentRootYaw + shortestAngleDelta(currentRootYaw, wishYaw) * stepAlpha)
				rootPart.CFrame = CFrame.new(rootPart.Position) * CFrame.Angles(0.0, nextYaw, 0.0)
			end
		end
	end

	if wantsManualRootYaw ~= self.AlsControllingRootYaw then
		self.AlsControllingRootYaw = wantsManualRootYaw
		self.Character:SetAttribute("AlsManualRootYaw", wantsManualRootYaw)
	end
	if wantsManualRootYaw then
		humanoid.AutoRotate = false
		self.AlsOwnsAutoRotate = true
	elseif self.AlsOwnsAutoRotate then
		self.AlsOwnsAutoRotate = false
		if not self.IsCatchStepping then
			humanoid.AutoRotate = self.OriginalAutoRotate
		end
	end

	-- Advance one-shot ALS transition timer (TurnInPlace, StopPlant, JumpStart, Land)
	if terminalOpen and self.AlsTransitionTrack then
		local transitionTrack = self.AlsTransitionTrack
		self.AlsTransitionTrack = nil
		self.AlsTransitionKey = ""
		self.AlsTransitionRemaining = 0.0
		if transitionTrack.IsPlaying then
			pcall(function()
				transitionTrack:Stop(0.06)
			end)
		end
	end
	if self.AlsTransitionRemaining > 0.0 then
		self.AlsTransitionRemaining = math.max(0.0, self.AlsTransitionRemaining - safeDt)
		-- Cancel StopPlant or Land immediately as soon as the character resumes intentional movement
		if (self.AlsTransitionKey == "ALS_StopPlant" or self.AlsTransitionKey == "ALS_Land") and isSteering and planarSpeed > 2.2 then
			if self.AlsTransitionTrack and self.AlsTransitionTrack.IsPlaying then
				pcall(function()
					(self.AlsTransitionTrack :: AnimationTrack):Stop(0.08)
				end)
			end
			self.AlsTransitionTrack = nil
			self.AlsTransitionKey = ""
			self.AlsTransitionRemaining = 0.0
		elseif self.AlsTransitionRemaining <= 0.0 then
			self.AlsTransitionTrack = nil
			self.AlsTransitionKey = ""
		end
	end

	-- Airborne state transitions: JumpStart -> FallLoop -> Land
	local humState = humanoid:GetState()
	local isAirborne = not isGrounded
		or self.IsFreefalling
		or humState == Enum.HumanoidStateType.Jumping
		or humState == Enum.HumanoidStateType.Freefall
	if isAirborne then
		local wantsJumpTakeoff = humState == Enum.HumanoidStateType.Jumping
			or humanoid.Jump
			or rootPart.AssemblyLinearVelocity.Y > 5.5
		if not self.AlsWasAirborne then
			self.AlsWasAirborne = true
			self.AlsAirborneElapsed = 0.0
			self.AlsPeakMoveSpeed = 0.0
			if wantsJumpTakeoff and not lowerOverride and not terminalOpen then
				self:_playAlsTransitionClip("ALS_JumpStart", 1.0)
			end
		else
			self.AlsAirborneElapsed += safeDt
			if
				self.AlsAirborneElapsed < 0.10
				and self.AlsTransitionKey ~= "ALS_JumpStart"
				and wantsJumpTakeoff
				and not lowerOverride
				and not terminalOpen
			then
				self:_playAlsTransitionClip("ALS_JumpStart", 1.0)
			end
		end
	elseif self.AlsWasAirborne then
		local airDur = self.AlsAirborneElapsed
		self.AlsWasAirborne = false
		self.AlsAirborneElapsed = 0.0
		if self.AlsTransitionKey == "ALS_JumpStart" and self.AlsTransitionTrack and self.AlsTransitionTrack.IsPlaying then
			pcall(function()
				(self.AlsTransitionTrack :: AnimationTrack):Stop(0.06)
			end)
			self.AlsTransitionTrack = nil
			self.AlsTransitionKey = ""
			self.AlsTransitionRemaining = 0.0
		end
		if airDur >= 0.15 and not lowerOverride and not terminalOpen then
			self:_playAlsTransitionClip("ALS_Land", 1.0)
		end
	end

	-- Track peak planar speed and fire ALS_StopPlant when braking from a Jog or Sprint
	local nowClock = os.clock()
	if terminalOpen then
		self.AlsPeakMoveSpeed = 0.0
	elseif isGrounded and planarSpeed >= 3.5 then
		self.AlsPeakMoveSpeed = math.max(self.AlsPeakMoveSpeed, planarSpeed)
	elseif isGrounded and not isSteering and planarSpeed <= alsCfg.StopPlantBrakeSpeed then
		if
			self.AlsPeakMoveSpeed >= alsCfg.StopPlantMinPeakSpeed
			and nowClock >= self.AlsStopPlantCooldownUntil
			and not lowerOverride
			and self.AlsTransitionKey == ""
		then
			self.AlsStopPlantCooldownUntil = nowClock + alsCfg.StopPlantCooldownSec
			self:_playAlsTransitionClip("ALS_StopPlant", 1.0)
		end
		self.AlsPeakMoveSpeed = 0.0
	elseif not isSteering then
		self.AlsPeakMoveSpeed = math.max(0.0, self.AlsPeakMoveSpeed - safeDt * 6.0)
	end

	-- Compute target weights across the 8 looped ALS Layer-0 clips
	local targetWeights: { [string]: number } = {
		ALS_Idle = 1.0,
		ALS_Walk_Fwd = 0.0,
		ALS_Run_Fwd = 0.0,
		ALS_Run_Bwd = 0.0,
		ALS_Strafe_L = 0.0,
		ALS_Strafe_R = 0.0,
		ALS_Sprint_Fwd = 0.0,
		ALS_FallLoop = 0.0,
	}
	local targetSpeeds: { [string]: number } = {}

	local strideScale = math.clamp(self:_getAvatarLegScale(), 0.58, 1.75)
	local invStrideScale = 1.0 / strideScale
	local isProne = self.Character:GetAttribute("SurvivalProneToggled") == true
	local isCrouch = not isProne and (isWalkToggled == true)

	local curStance = if isProne then "Prone" elseif isCrouch then "Crouch" else "Stand"
	local prevStance = self.AlsPrevStanceMode or "Stand"
	if curStance ~= prevStance then
		self.AlsPrevStanceMode = curStance
		if self.IsLocalOwner and not lowerWorldOverride and not isAirborne and not isDodgeMove and not inMeleeCommit then
			local stanceTransitionClips: { [string]: string } = {
				["Stand->Crouch"] = "Stance_StandToCrouch",
				["Crouch->Stand"] = "Stance_CrouchToStand",
				["Stand->Prone"] = "Stance_StandToProne",
				["Prone->Stand"] = "Stance_ProneToStand",
				["Crouch->Prone"] = "Stance_CrouchToProne",
				["Prone->Crouch"] = "Stance_ProneToCrouch",
			}
			local transKey = stanceTransitionClips[prevStance .. "->" .. curStance]
			if transKey then
				self:_playAlsTransitionClip(transKey, 1.0)
			end
		end
	end

	if lowerWorldOverride then
		-- Keep ALS_Idle warm underneath kneeling/splint Action2+ clips so crossfade back to standing/walking never freezes
		self.AlsGaitName = "Idle"
	elseif isAirborne then
		self.AlsGaitName = "Airborne"
		targetWeights.ALS_FallLoop = math.clamp(self.AlsAirborneElapsed / 0.14, 0.25, 1.0)
	elseif isProne or isCrouch then
		targetWeights.ALS_Idle = 0.0
		local holdingLongGun = equippedTool ~= nil
			and (
				equippedTool.Name == "FrontierRifle"
				or equippedTool.Name == "HeavySniper"
				or equippedTool.Name == "BlockShotgun"
				or equippedTool.Name == "BlockSMG"
			)
		local stanceKey, stanceSpeed = resolveStanceClipKey(rootPart.CFrame, humanoid.MoveDirection, planarSpeed, isProne, holdingLongGun)
		targetWeights[stanceKey] = 1.0
		targetSpeeds[stanceKey] = stanceSpeed
		self.AlsGaitName = if isProne then "Prone" else "Crouch"
	elseif planarSpeed < 0.55 and not isSteering then
		self.AlsGaitName = "Idle"
	else
		local activeMoveW = math.clamp((planarSpeed - 0.35) / 1.85, 0.0, 1.0)
		if isSteering and activeMoveW < 0.25 then
			activeMoveW = 0.25
		end
		if not lookingMode then
			-- Velocity-Direction: continuous 3-gait forward blend (Walk 8.5 -> Jog 16.0 -> Sprint 22.0)
			if isSprinting and planarSpeed > 11.5 then
				self.AlsGaitName = "Sprint"
				local spBlend = math.clamp((planarSpeed - 13.5) / 5.5, 0.35, 1.0)
				targetWeights.ALS_Sprint_Fwd = activeMoveW * spBlend
				targetWeights.ALS_Run_Fwd = activeMoveW * (1.0 - spBlend)
				targetSpeeds.ALS_Sprint_Fwd = math.clamp((planarSpeed * invStrideScale) / 21.5, 0.65, 1.48)
				targetSpeeds.ALS_Run_Fwd = math.clamp((planarSpeed * invStrideScale) / 15.5, 0.65, 1.50)
			elseif wantsWalkGait or planarSpeed <= 10.8 then
				self.AlsGaitName = "Walk"
				targetWeights.ALS_Walk_Fwd = activeMoveW
				targetSpeeds.ALS_Walk_Fwd = math.clamp((planarSpeed * invStrideScale) / 8.5, 0.45, 1.48)
			else
				self.AlsGaitName = "Jog"
				local jogBlend = math.clamp((planarSpeed - 10.2) / 3.8, 0.0, 1.0)
				targetWeights.ALS_Walk_Fwd = activeMoveW * (1.0 - jogBlend)
				targetWeights.ALS_Run_Fwd = activeMoveW * jogBlend
				targetSpeeds.ALS_Walk_Fwd = math.clamp((planarSpeed * invStrideScale) / 8.5, 0.60, 1.52)
				targetSpeeds.ALS_Run_Fwd = math.clamp((planarSpeed * invStrideScale) / 15.5, 0.65, 1.45)
			end
		else
			-- Looking-Direction: 4-Way Directional Blendspace (Fwd / Bwd / Strafe_L / Strafe_R)
			self.AlsGaitName = if wantsWalkGait or planarSpeed <= 10.2 then "Walk" else "Jog"
			local dirVec = if planarSpeed > 0.45
				then Vector3.new(rightSpeed / planarSpeed, 0.0, fwdSpeed / planarSpeed)
				elseif moveDirMag > 0.08 then (function()
					local loc = rootPart.CFrame:VectorToObjectSpace(moveFlat.Unit)
					return Vector3.new(loc.X, 0.0, -loc.Z)
				end)()
				else Vector3.new(0.0, 0.0, 1.0)
			local fwdN = dirVec.Z
			local rightN = dirVec.X
			local rF = math.max(0.0, fwdN) ^ 1.35
			local rB = math.max(0.0, -fwdN) ^ 1.35
			local rR = math.max(0.0, rightN) ^ 1.35
			local rL = math.max(0.0, -rightN) ^ 1.35
			local sum = math.max(rF + rB + rR + rL, 1e-4)
			local wFwd = (rF / sum) * activeMoveW
			local wBwd = (rB / sum) * activeMoveW
			local wRight = (rR / sum) * activeMoveW
			local wLeft = (rL / sum) * activeMoveW

			if planarSpeed <= 10.5 then
				targetWeights.ALS_Walk_Fwd = wFwd
				targetSpeeds.ALS_Walk_Fwd = math.clamp((planarSpeed * invStrideScale) / 8.5, 0.45, 1.48)
			else
				local jogBlend = math.clamp((planarSpeed - 10.0) / 3.6, 0.0, 1.0)
				targetWeights.ALS_Walk_Fwd = wFwd * (1.0 - jogBlend)
				targetWeights.ALS_Run_Fwd = wFwd * jogBlend
				targetSpeeds.ALS_Walk_Fwd = math.clamp((planarSpeed * invStrideScale) / 8.5, 0.62, 1.50)
				targetSpeeds.ALS_Run_Fwd = math.clamp((planarSpeed * invStrideScale) / 15.5, 0.65, 1.45)
			end
			local dirRate = if planarSpeed <= 10.5
				then math.clamp((planarSpeed * invStrideScale) / 11.2, 0.45, 1.24)
				else math.clamp((planarSpeed * invStrideScale) / 15.0, 0.65, 1.45)
			targetWeights.ALS_Run_Bwd = wBwd
			targetWeights.ALS_Strafe_R = wRight
			targetWeights.ALS_Strafe_L = wLeft
			targetSpeeds.ALS_Run_Bwd = dirRate
			targetSpeeds.ALS_Strafe_R = dirRate
			targetSpeeds.ALS_Strafe_L = dirRate
		end
	end

	if terminalOpen then
		for key in targetWeights do
			targetWeights[key] = 0.0
		end
		targetWeights.ALS_Idle = 1.0
		table.clear(targetSpeeds)
		self.AlsGaitName = "Idle"
	end

	-- Apply ALS loop weights smoothly; keep dormant directional tracks stopped at 0 weight so Animator stays light
	for _, key in ALS_LOOP_CLIP_KEYS do
		local desiredW = targetWeights[key] or 0.0
		local existingTrack = self.AlsLoopTracks[key]
		if desiredW > 0.012 then
			local clip = WeaponAnimations.GetClip(key)
			local tr = if existingTrack and existingTrack.IsPlaying
				then existingTrack
				elseif clip then self:_ensureAlsLoopTrack(clip)
				else nil
			if tr then
				local clampedW = math.clamp(desiredW, 0.01, 1.0)
				local prevW = self.AlsLoopWeights[key]
				if prevW == nil or math.abs(prevW - clampedW) > 0.015 then
					self.AlsLoopWeights[key] = clampedW
					pcall(function()
						tr:AdjustWeight(clampedW, 0.09)
					end)
				end
				local spd = targetSpeeds[key]
				if spd then
					pcall(function()
						tr:AdjustSpeed(spd)
					end)
				end
			end
		elseif existingTrack then
			if existingTrack.IsPlaying then
				pcall(function()
					existingTrack:Stop(0.12)
				end)
			end
			self.AlsLoopTracks[key] = nil
			self.AlsLoopWeights[key] = nil
		end
	end
end

function ActiveRagdollController:_stepAlsPostWeaponPass(dt: number, worldActionActive: boolean)
	local alsCfg = RagdollConfig.AlsLocomotion
	if not alsCfg.Enabled or self.IsLocalPlayer or self.Character:GetAttribute("ALSStance") ~= nil then
		if self.AlsObserver then
			self.AlsObserver:release()
		end
		if self.FootIK then
			self.FootIK:ResetTerrainState()
		end
		self.AlsRootYawInitialized = false
		self.AlsSmoothedRootTurnSpeed = 0.0
		return
	end
	if
		self.InternalState ~= "ActiveWalk"
		or self.IsCrawling
		or (self.Humanoid and (self.Humanoid.Sit or self.Humanoid.SeatPart ~= nil))
		or self.Character:GetAttribute("IsDrivingVehicle") == true
		or (self.IsActiveWalkLimpTuned and self.EffectiveLimpSide ~= "None")
		or self:_hasLowerBodyWorldOverride()
		or self:_hasLowerBodyCombatOverride()
	then
		if self.AlsObserver then
			self.AlsObserver:release()
		end
		if self.FootIK then
			self.FootIK:ResetTerrainState()
		end
		self.AlsRootYawInitialized = false
		self.AlsSmoothedRootTurnSpeed = 0.0
		return
	end

	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not rootPart or not rootPart.Parent or not humanoid or humanoid.Health <= 0 then
		return
	end

	local safeDt = math.clamp(dt, 1.0 / 240.0, 0.10)
	local curRootYaw = yawFromFlatVector(rootPart.CFrame.LookVector, 0.0)
	if not self.AlsRootYawInitialized then
		self.AlsPrevRootYaw = curRootYaw
		self.AlsRootYawInitialized = true
		self.AlsSmoothedRootTurnSpeed = 0.0
	else
		local rawTurnSpd = math.abs(shortestAngleDelta(self.AlsPrevRootYaw, curRootYaw)) / safeDt
		self.AlsPrevRootYaw = curRootYaw
		local turnRateAlpha = 1.0 - math.exp(-(if rawTurnSpd > self.AlsSmoothedRootTurnSpeed then 24.0 else 16.0) * safeDt)
		self.AlsSmoothedRootTurnSpeed += (rawTurnSpd - self.AlsSmoothedRootTurnSpeed) * turnRateAlpha
	end

	local joints = self.JointsByName
	local warpYaw = self.AlsSmoothedWarpYaw
	local leanPitch = self.AlsLeanPitch
	local bankRoll = self.AlsBankRoll
	local hasTool = self.Character:FindFirstChildOfClass("Tool") ~= nil

	-- Evaluate healthy Terrain Foot Locking & Slope Pelvis Drop on Client (and offline Studio tests) within LOD radius
	local runTerrainIk = alsCfg.TerrainFootIkEnabled and (IS_CLIENT or not RunService:IsRunning())
	if self.AlsGaitName == "Prone" then
		runTerrainIk = false
		warpYaw = 0.0
		leanPitch = 0.0
		bankRoll = 0.0
	end
	if runTerrainIk and IS_CLIENT and not self.IsLocalPlayer then
		local maxDist = getClientPerfSpec().ObserverFootIkMaxDist
		local cam = Workspace.CurrentCamera
		if maxDist <= 0 or (cam and (cam.CFrame.Position - rootPart.Position).Magnitude > maxDist) then
			runTerrainIk = false
		end
	end

	-- Players solve their own legs on their client; repeat that solve here so their stops and steps look the same
	local runAlsObserver = runTerrainIk and IS_CLIENT and not self.IsLocalPlayer and Players:GetPlayerFromCharacter(self.Character) ~= nil
	if runAlsObserver then
		runTerrainIk = false
	elseif self.AlsObserver then
		self.AlsObserver:release()
	end

	local rootExtraOffset = CFrame.Angles(leanPitch * 0.36, warpYaw, bankRoll * 0.50)
	local pelvisDropY = 0.0
	local localPelvisDelta = Vector3.zero

	if runTerrainIk then
		if not self.FootIK and self.LowerTorso then
			self.FootIK = ProceduralFootIK.new(self.Character, rootPart, self.LowerTorso)
		end
		local footIK = self.FootIK
		if footIK then
			local baseRoot = self:_readCurrentFrameTransform(joints.Root) * rootExtraOffset
			local lHipB = self:_readCurrentFrameTransform(joints.LeftHip)
			local lKneeB = self:_readCurrentFrameTransform(joints.LeftKnee)
			local lAnkleB = self:_readCurrentFrameTransform(joints.LeftAnkle)
			local rHipB = self:_readCurrentFrameTransform(joints.RightHip)
			local rKneeB = self:_readCurrentFrameTransform(joints.RightKnee)
			local rAnkleB = self:_readCurrentFrameTransform(joints.RightAnkle)

			local standToFloor = math.max(humanoid.HipHeight, 0.25) + rootPart.Size.Y * 0.5
			local nominalFloorY = rootPart.Position.Y - standToFloor
			local fwd = -self.SmoothedLocalVel.Z
			local right = self.SmoothedLocalVel.X
			local planarSpeed = math.sqrt(fwd * fwd + right * right)
			local isGrounded = self:_isCharacterGrounded()
			local moveDir = humanoid.MoveDirection
			local moveDirMag = Vector3.new(moveDir.X, 0.0, moveDir.Z).Magnitude
			local isSteering = self.IsLocalOwner and moveDirMag >= 0.08
			local inSteppingTransition = self.AlsTurnActive
				or self.AlsTransitionKey == "ALS_TurnInPlace_L90"
				or self.AlsTransitionKey == "ALS_TurnInPlace_R90"
				or self.AlsTransitionKey == "ALS_JumpStart"
				or (self.AlsTransitionKey == "ALS_StopPlant" and self.AlsTransitionRemaining > 0.12)
			-- Actual CFrame yaw speed catches direct-CFrame Shift-Lock & Firearm ADS camera pans (where AssemblyAngularVelocity.Y == 0)
			local spinningRootInPlace = self.AlsSmoothedRootTurnSpeed > 0.16
			local idlePlantTarget = if isGrounded
					and not isSteering
					and planarSpeed < 0.85
					and not inSteppingTransition
					and not spinningRootInPlace
				then 1.0
				else 0.0

			local ikRes = footIK:StepHealthyTerrainIK(
				dt,
				nominalFloorY,
				baseRoot,
				lHipB,
				lKneeB,
				lAnkleB,
				rHipB,
				rKneeB,
				rAnkleB,
				isGrounded,
				planarSpeed,
				alsCfg.MaxPelvisSlopeDropStuds,
				alsCfg.StanceLockHeightThreshold,
				alsCfg.StanceUnlockHeightThreshold,
				alsCfg.StanceMaxLockDriftStuds,
				idlePlantTarget
			)
			pelvisDropY = ikRes.PelvisOffsetY
			localPelvisDelta = ikRes.LocalPelvisDelta

			-- Apply multiplicative delta offsets (WasAbsoluteOverride = false) so base ALS Animator poses are always preserved
			if ikRes.LeftBlend > 0.004 then
				local lHipT = lHipB:Lerp(ikRes.LeftHip, ikRes.LeftBlend)
				local lKneeT = lKneeB:Lerp(ikRes.LeftKnee, ikRes.LeftBlend)
				local lAnkleT = lAnkleB:Lerp(ikRes.LeftAnkle, ikRes.LeftBlend)
				self:_applyOverlayOffset(joints.LeftHip, lHipB:Inverse() * lHipT)
				self:_applyOverlayOffset(joints.LeftKnee, lKneeB:Inverse() * lKneeT)
				self:_applyOverlayOffset(joints.LeftAnkle, lAnkleB:Inverse() * lAnkleT)
			end
			if ikRes.RightBlend > 0.004 then
				local rHipT = rHipB:Lerp(ikRes.RightHip, ikRes.RightBlend)
				local rKneeT = rKneeB:Lerp(ikRes.RightKnee, ikRes.RightBlend)
				local rAnkleT = rAnkleB:Lerp(ikRes.RightAnkle, ikRes.RightBlend)
				self:_applyOverlayOffset(joints.RightHip, rHipB:Inverse() * rHipT)
				self:_applyOverlayOffset(joints.RightKnee, rKneeB:Inverse() * rKneeT)
				self:_applyOverlayOffset(joints.RightAnkle, rAnkleB:Inverse() * rAnkleT)
			end
		end
	elseif self.FootIK then
		self.FootIK:ResetTerrainState()
	end

	if math.abs(pelvisDropY) > 0.002 or math.abs(warpYaw) > 0.002 or math.abs(leanPitch) > 0.002 or math.abs(bankRoll) > 0.002 then
		self:_applyOverlayOffset(
			joints.Root,
			rootExtraOffset * CFrame.new(localPelvisDelta)
		)
	end

	if runAlsObserver then
		if not self.AlsObserver then
			self.AlsObserver = AlsObserver.new(self.Character)
		end
		self.AlsObserver:step(dt, not self:_isCharacterGrounded())
	end

	-- Unarmed upper-body counter-warp, acceleration lean, and subtle camera look gaze (skip when upper-body medical/world action animates torso)
	if not hasTool and not worldActionActive and not self:_hasActiveBlenderWorldOverride() then
		if math.abs(warpYaw) > 0.002 or math.abs(leanPitch) > 0.002 or math.abs(bankRoll) > 0.002 then
			self:_applyOverlayOffset(
				joints.Waist,
				CFrame.Angles(leanPitch * 0.64, -warpYaw, bankRoll * 0.50)
			)
		end
		local neckGazeYaw = 0.0
		local neckGazePitch = 0.0
		if self.IsLocalPlayer and IS_CLIENT then
			local cam = Workspace.CurrentCamera
			local upper = self.UpperTorso
			if cam and upper and upper.Parent then
				local lCam = upper.CFrame:VectorToObjectSpace(cam.CFrame.LookVector)
				if lCam.Magnitude > 1e-3 then
					lCam = lCam.Unit
					-- Only apply gentle unarmed head look when camera is roughly ahead (not looking straight back at camera)
					if -lCam.Z > -0.25 then
						neckGazeYaw = math.clamp(math.atan2(-lCam.X, math.max(-lCam.Z, 0.15)) * 0.52, -0.68, 0.68)
						local horiz = math.max(0.10, math.sqrt(lCam.X * lCam.X + lCam.Z * lCam.Z))
						neckGazePitch = math.clamp(math.atan2(lCam.Y, horiz) * 0.45, -0.42, 0.42)
					end
				end
			end
		end
		if
			math.abs(neckGazeYaw) > 0.003
			or math.abs(neckGazePitch) > 0.003
			or math.abs(leanPitch) > 0.002
			or math.abs(bankRoll) > 0.002
		then
			self:_applyOverlayOffset(
				joints.Neck,
				CFrame.Angles(-leanPitch * 0.42 + neckGazePitch, neckGazeYaw, -bankRoll * 0.50)
			)
		end
	end
end

end
