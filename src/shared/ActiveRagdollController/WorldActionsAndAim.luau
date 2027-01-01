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
local getFreeFlowTargetRoot = Helpers.getFreeFlowTargetRoot
local isFirearmReloadClipKey = Helpers.isFirearmReloadClipKey
local isAnyFirearmActionClipKey = Helpers.isAnyFirearmActionClipKey

local REVIVE_STAND_DIST = 2.1
local DOWNED_APPROACH_ARRIVE_DIST = 1.2
local DOWNED_APPROACH_TIMEOUT_SEC = 0.9

local function getValidDownedActionTarget(character: Model, actorAction: string): Model?
	if actorAction ~= "Revive" and actorAction ~= "Rob" and actorAction ~= "Reattach" then
		return nil
	end
	if actorAction == "Reattach" and character:GetAttribute("SurvivalReattachIsSelf") == true then
		return nil
	end
	local targetObj = character:FindFirstChild("DownedActionTarget")
	if not targetObj or not targetObj:IsA("ObjectValue") then
		return nil
	end
	local victim = targetObj.Value
	if typeof(victim) ~= "Instance" or not victim:IsA("Model") or not victim:IsDescendantOf(Workspace) then
		return nil
	end
	return victim
end

-- Shared unanchored approach + upright yaw alignment used by finishers and downed triage/rob/reattach
local function stepStandGoalMotion(
	self: ActiveRagdollController,
	dt: number,
	targetModel: Model?,
	standPos: Vector3,
	lookPoint: Vector3,
	inApproach: boolean,
	shouldMove: boolean,
	stopDist: number,
	dampFactor: number
)
	local rootPart = self.RootPart
	if not rootPart or not rootPart.Parent then
		return
	end

	local toStand = standPos - rootPart.Position
	local flatStand = Vector3.new(toStand.X, 0.0, toStand.Z)
	local distToStand = flatStand.Magnitude
	local toLook = lookPoint - rootPart.Position
	local flatLook = Vector3.new(toLook.X, 0.0, toLook.Z)

	local facingVec = if inApproach and distToStand > 1.25 then flatStand else flatLook
	if facingVec.Magnitude > 0.10 and rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
		local targetRot = CFrame.lookAt(Vector3.zero, facingVec.Unit, Vector3.yAxis)
		rootPart.CFrame = CFrame.new(rootPart.Position) * rootPart.CFrame.Rotation:Lerp(targetRot, 1.0 - math.exp(-22.0 * dt))
	end

	local hum = self.Humanoid
	if shouldMove and distToStand > stopDist then
		local moveDir = flatStand / distToStand
		local desiredSpeed = if inApproach
			then math.clamp(distToStand * 9.5 + 6.5, 8.5, MedicalConfig.Finisher.ApproachSpeed + 1.0)
			else math.min(distToStand * 9.0, 12.0)
		local blk = Workspace:Raycast(rootPart.Position + Vector3.new(0, 0.4, 0), moveDir * 2.0, self.FloorRayParams)
		if blk and blk.Instance.CanCollide then
			if not targetModel or not blk.Instance:IsDescendantOf(targetModel) then
				desiredSpeed *= math.clamp((blk.Distance - 1.0) / 0.9, 0.0, 1.0)
			end
		end
		if hum and hum.Health > 0 and inApproach then
			hum:Move(moveDir, false)
		end
		local curVel = rootPart.AssemblyLinearVelocity
		rootPart.AssemblyLinearVelocity = Vector3.new(moveDir.X * desiredSpeed, curVel.Y, moveDir.Z * desiredSpeed)
	else
		if hum and hum.Health > 0 and inApproach then
			hum:Move(Vector3.zero, false)
		end
		local curVel = rootPart.AssemblyLinearVelocity
		rootPart.AssemblyLinearVelocity = Vector3.new(curVel.X * dampFactor, curVel.Y, curVel.Z * dampFactor)
	end
end

return function(ActiveRagdollController: ActiveRagdollControllerImpl)
function ActiveRagdollController:_resetDownedApproachState()
	if self.DownedApproachDroveMove then
		self.DownedApproachDroveMove = false
		local hum = self.Humanoid
		if
			self.IsLocalOwner
			and hum
			and hum.Parent
			and hum.Health > 0
			and not (self.OwnerMode == "LocalPlayer" and isPlayerSteering())
		then
			hum:Move(Vector3.zero, false)
		end
	end
	self.DownedApproachAction = ""
	self.DownedApproachTarget = nil
	self.DownedApproachStartedAt = 0.0
	self.DownedApproachArrived = false
end

-- Shared owner+observer approach evaluation using replicated DownedActionTarget, distance latch, and timeout
function ActiveRagdollController:_evalDownedActionApproach(
	actorAction: string
): (boolean, Model?, Vector3?, Vector3?)
	local victim = getValidDownedActionTarget(self.Character, actorAction)
	local rootPart = self.RootPart
	if not victim or not rootPart or not rootPart.Parent then
		if self.DownedApproachAction ~= "" or self.DownedApproachTarget ~= nil or self.DownedApproachDroveMove then
			self:_resetDownedApproachState()
		end
		return false, nil, nil, nil
	end

	local standPos, lookPoint = MedicalConfig.ComputeFinisherStandGoal(
		rootPart.Position,
		victim,
		"UpperTorso",
		REVIVE_STAND_DIST,
		false
	)
	if not standPos or not lookPoint then
		if self.DownedApproachAction ~= "" or self.DownedApproachTarget ~= nil or self.DownedApproachDroveMove then
			self:_resetDownedApproachState()
		end
		return false, nil, nil, nil
	end

	local now = os.clock()
	if self.DownedApproachAction ~= actorAction or self.DownedApproachTarget ~= victim then
		self.DownedApproachAction = actorAction
		self.DownedApproachTarget = victim
		self.DownedApproachStartedAt = now
		self.DownedApproachArrived = false
		if actorAction == "Reattach" then
			self.WasReattachActionActive = false
		end
	end

	if not self.DownedApproachArrived then
		local dx = standPos.X - rootPart.Position.X
		local dz = standPos.Z - rootPart.Position.Z
		local distToStand = math.sqrt(dx * dx + dz * dz)
		if distToStand <= DOWNED_APPROACH_ARRIVE_DIST or (now - self.DownedApproachStartedAt) >= DOWNED_APPROACH_TIMEOUT_SEC then
			self.DownedApproachArrived = true
		end
	end

	return not self.DownedApproachArrived, victim, standPos, lookPoint
end
-- Follow the average hand position so the grip fits every avatar, without passing arm swing on to the dragged body
function ActiveRagdollController:_easeDragGrip(dt: number, carrySide: number)
	local rootPart = self.RootPart
	if not self.IsLocalOwner or not rootPart or not rootPart.Parent then
		return
	end
	local grip = rootPart:FindFirstChild("SurvivalCarryHandPoint")
	local hand = self.Character:FindFirstChild(if carrySide == -1 then "LeftHand" else "RightHand")
	if not grip or not grip:IsA("Attachment") or not hand or not hand:IsA("BasePart") then
		return
	end
	local palm = hand.CFrame:PointToWorldSpace(Vector3.new(0.0, -hand.Size.Y * 0.40, 0.0))
	-- AlignPosition trails its target by velocity / Responsiveness, so aim that far ahead
	local vel = rootPart.AssemblyLinearVelocity
	local lead = Vector3.new(vel.X, 0.0, vel.Z) / MedicalConfig.DownedActions.CarryGripResponsiveness
	local target = rootPart.CFrame:PointToObjectSpace(palm + lead)
	grip.Position = grip.Position:Lerp(target, 1.0 - math.exp(-MedicalConfig.DownedActions.CarryGripEaseRate * dt))
end

function ActiveRagdollController:_stepProceduralWorldActions(dt: number): boolean
	local function restoreCarryArmTorque(applyPreset: boolean)
		local prevSide = self.CarryArmTorqueSide
		if prevSide == 0 then
			return
		end
		self.CarryArmTorqueSide = 0
		if not applyPreset then
			return
		end
		for _, joint in self.Joints do
			if joint.Group == "UpperLimbs" and isArmJointOnSide(joint.Constraint.Name, prevSide) then
				local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
					self:_resolveJointParams(self.CurrentMode, joint)
				self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
			end
		end
	end

	if self.InternalState == "FullRagdoll" or self.InternalState == "Recovering" or self.IsCrawling then
		self.FinisherActive = false
		self.BlenderFinisherClipStarted = false
		self:_resetDownedApproachState()
		self.WorldLeftArmYieldRemaining = 0.0
		self.WorldOverlayActionKey = ""
		if self.BlenderOverlayTrack and self.BlenderOverlayTrack.IsPlaying then
			pcall(function()
				(self.BlenderOverlayTrack :: AnimationTrack):Stop(0.05)
			end)
		end
		self.BlenderOverlayTrack = nil
		if self.CarveMonsterActive then
			self.CarveMonsterActive = false
			if self.IsLocalOwner and IS_CLIENT then
				self.Character:SetAttribute("LocalCarvingMonster", false)
			end
		end
		self.WasWorldSpeedModified = false
		self:_stopBlenderWorldLoopTrack(0.05)
		self:_setCarveCleaverPropActive(false)
		self:_setEquippedToolHidden(false)
		self:_stopBlenderStanceLayer(0.05)
		self:_stopBlenderCombatAnim(0.05)
		self:_disableAjuIKControls()
		restoreCarryArmTorque(false)
		if self.WasProceduralWorldAction then
			self.WasProceduralWorldAction = false
			self:_releaseBulletOnlyJoints()
		end
		return false
	end

	if self.WorldLeftArmYieldRemaining > 0.0 then
		self.WorldLeftArmYieldRemaining = math.max(0.0, self.WorldLeftArmYieldRemaining - dt)
		if self.WorldLeftArmYieldRemaining <= 0.0 then
			self.WorldOverlayActionKey = ""
		end
	end

	local function clearWorldActionVisualsAndSpeed()
		self:_stopBlenderWorldLoopTrack(0.12)
		if
			self.BlenderActiveClipKey
			and (
				string.sub(self.BlenderActiveClipKey, 1, 4) == "Med_"
				or self.BlenderActiveClipKey == "Limb_ReattachSelf"
				or self.BlenderActiveClipKey == "Limb_ReattachAlly"
				or (self.BlenderActiveClipKey == "Carry_PickUp" and self.CarryPickUpRemaining <= 0.0)
			)
		then
			self:_stopBlenderCombatAnim(0.10)
		end
		self:_setCarveCleaverPropActive(false)
		self:_setEquippedToolHidden(false)
		if self.WasWorldSpeedModified then
			self.WasWorldSpeedModified = false
			if
				self.IsLocalOwner
				and self.Humanoid
				and self.Humanoid.Health > 0
				and self.InternalState == "ActiveWalk"
				and not self.IsCrawling
				and self.EffectiveLimpSide == "None"
			then
				self.Humanoid.WalkSpeed = self.OriginalWalkSpeed
			end
		end
	end

	self.ActionClock += dt
	local joints = self.JointsByName
	local rootPart = self.RootPart
	local legsHealthy = self.InternalState == "ActiveWalk"
		and self.EffectiveLimpSide == "None"
		and not self.HealthLeftBroken
		and not self.HealthRightBroken
		and not self.HealthLeftSevered
		and not self.HealthRightSevered

	local function applyActionPose(
		pose: ProceduralActionAnim.ActionPose,
		skipNeckForIK: boolean?,
		dominantHandIkWeight: number?,
		dominantIsLeft: boolean?,
		rightFootIkWeight: number?
	)
		self:_applyOverlayOffset(joints.Root, pose.RootOffset)
		self:_applyOverlayOffset(joints.Waist, pose.WaistOffset)
		if skipNeckForIK ~= true then
			self:_applyOverlayOffset(joints.Neck, pose.NeckOffset)
		end
		local handYield = math.clamp(dominantHandIkWeight or 0.0, 0.0, 1.0)
		local rArmAlpha = if dominantIsLeft == false then 0.96 * (1.0 - handYield * 0.90) else 0.96
		local lArmAlpha = if dominantIsLeft == true then 0.96 * (1.0 - handYield * 0.90) else 0.96
		if rArmAlpha > 0.02 then
			self:_blendOverlayAbsolute(joints.RightShoulder, pose.RightShoulder, rArmAlpha)
			self:_blendOverlayAbsolute(joints.RightElbow, pose.RightElbow, rArmAlpha)
			self:_blendOverlayAbsolute(joints.RightWrist, pose.RightWrist, rArmAlpha)
		end
		if lArmAlpha > 0.02 then
			self:_blendOverlayAbsolute(joints.LeftShoulder, pose.LeftShoulder, lArmAlpha)
			self:_blendOverlayAbsolute(joints.LeftElbow, pose.LeftElbow, lArmAlpha)
			self:_blendOverlayAbsolute(joints.LeftWrist, pose.LeftWrist, lArmAlpha)
		end
		if legsHealthy and pose.LegBlend > 0.02 then
			self:_blendOverlayAbsolute(joints.LeftHip, pose.LeftHip, pose.LegBlend)
			self:_blendOverlayAbsolute(joints.LeftKnee, pose.LeftKnee, pose.LegBlend)
			self:_blendOverlayAbsolute(joints.LeftAnkle, pose.LeftAnkle, pose.LegBlend)
			local rLegAlpha = pose.LegBlend * (1.0 - math.clamp(rightFootIkWeight or 0.0, 0.0, 1.0) * 0.92)
			if rLegAlpha > 0.02 then
				self:_blendOverlayAbsolute(joints.RightHip, pose.RightHip, rLegAlpha)
				self:_blendOverlayAbsolute(joints.RightKnee, pose.RightKnee, rLegAlpha)
				self:_blendOverlayAbsolute(joints.RightAnkle, pose.RightAnkle, rLegAlpha)
			end
		end
		self:_releaseBulletOnlyJoints()
	end

	-- 1. Priority: Active Finisher with true Neck-Side Approach + For Honor multi-hit milestones + AJU native IKControl
	if self.FinisherActive then
		self:_resetDownedApproachState()
		self:_stopBlenderWorldLoopTrack(0.06)
		self:_setCarveCleaverPropActive(false)
		self:_setEquippedToolHidden(false)
		restoreCarryArmTorque(true)
		local finSpec = MedicalConfig.GetFinisherSpec(self.FinisherStyle)
		local finStyle: ProceduralActionAnim.FinisherStyle = finSpec.Style

		if self.FinisherHitStopRemaining > 0.0 then
			self.FinisherHitStopRemaining = math.max(0.0, self.FinisherHitStopRemaining - dt)
		else
			self.FinisherElapsed += dt
			local strikeElapsed = self.FinisherElapsed - self.FinisherApproachSec
			local nextHit = finSpec.Hits[self.FinisherNextHitIdx]
			if nextHit and strikeElapsed >= nextHit.DelaySec then
				self.FinisherNextHitIdx += 1
				if nextHit.HitStopSec > 0.01 then
					self.FinisherHitStopRemaining = nextHit.HitStopSec
				end
			end
		end

		if self.FinisherElapsed >= self.FinisherDuration then
			self.FinisherActive = false
			self.FinisherTarget = nil
			self.BlenderFinisherClipStarted = false
			self.WasProceduralWorldAction = false
			self.OverLeanElapsed = 0.0
			self.SupportFailureElapsed = 0.0
			self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.65)
			self:_stopBlenderCombatAnim(0.16)
			self:_disableAjuIKControls()
			self:_releaseBulletOnlyJoints()
			if
				self.IsLocalOwner
				and self.Humanoid
				and self.Humanoid.Health > 0
				and self.InternalState == "ActiveWalk"
				and not self.IsCrawling
				and self.EffectiveLimpSide == "None"
				and self.Humanoid.WalkSpeed <= 2.5
			then
				self.Humanoid.WalkSpeed = self.OriginalWalkSpeed
			end
			return false
		end

		local inApproach = self.FinisherElapsed < self.FinisherApproachSec
		local strikeDur = math.max(self.FinisherDuration - self.FinisherApproachSec, 0.45)
		local strikeElapsedNow = math.max(0.0, self.FinisherElapsed - self.FinisherApproachSec)
		local strikeAlpha = math.clamp(strikeElapsedNow / strikeDur, 0.0, 1.0)
		local stopDist = finSpec.StopDist

		local standPos: Vector3? = nil
		local lookPoint: Vector3? = nil
		if self.FinisherTarget and self.FinisherTarget.Parent and rootPart and rootPart.Parent then
			standPos, lookPoint = MedicalConfig.ComputeFinisherStandGoal(
				rootPart.Position,
				self.FinisherTarget,
				self.FinisherTargetPartName,
				stopDist,
				finStyle == "GunExec"
			)
		end

		-- Walk cleanly all the way to the exact side-of-neck (or chest) stand point before & during early strike
		if self.IsLocalOwner and rootPart and rootPart.Parent and standPos and lookPoint then
			stepStandGoalMotion(
				self,
				dt,
				self.FinisherTarget,
				standPos,
				lookPoint,
				inApproach,
				inApproach or strikeAlpha < 0.24,
				0.26,
				0.35
			)
		end

		local leftHanded = self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left"

		-- Drive AJU native IKControls: Head LookAt victim's neck/chest + Hand/Foot impact precision
		local headIkActive = false
		local handIkWeight = 0.0
		local footIkWeight = 0.0
		if lookPoint then
			local headIK, headAtt = self:_ensureAjuHeadLookIK()
			if headIK and headAtt then
				headAtt.WorldPosition = lookPoint
				headIK.Weight = 0.85
				headIK.Enabled = true
				headIkActive = true
			end
		end

		if not inApproach and lookPoint and self.FinisherTarget and self.FinisherTarget.Parent and finStyle ~= "GunExec" then
			local victimModel = self.FinisherTarget
			local vHeadInst = victimModel:FindFirstChild("Head")
			local vHeadPos = if vHeadInst and vHeadInst:IsA("BasePart") then vHeadInst.Position else lookPoint
			local vTorsoInst = victimModel:FindFirstChild("UpperTorso") or victimModel:FindFirstChild("HumanoidRootPart")
			local vTorsoPos = if vTorsoInst and vTorsoInst:IsA("BasePart") then vTorsoInst.Position else lookPoint

			local handTargetPos: Vector3? = nil
			local footTargetPos: Vector3? = nil

			for _, hit in finSpec.Hits do
				local eff = hit.Effect
				-- Restrict Position Hand IK strictly to point-impacts (FleshStab / PommelBash) so sweeping sword slashes never stall on one point
				if eff == "FleshStab" or eff == "PommelBash" then
					local winStart = hit.DelaySec - 0.14
					local winEnd = hit.DelaySec + 0.10
					if strikeElapsedNow >= winStart and strikeElapsedNow <= winEnd then
						local frac = math.clamp((strikeElapsedNow - winStart) / math.max(winEnd - winStart, 0.05), 0.0, 1.0)
						local w = math.sin(frac * math.pi) * 0.80
						if w > handIkWeight then
							handIkWeight = w
							if eff == "FleshStab" then
								handTargetPos = vTorsoPos + Vector3.new(0, 0.68, 0)
							else
								handTargetPos = vHeadPos + Vector3.new(0, 0.34, 0)
							end
						end
					end
				elseif eff == "StompFirst" or eff == "StompLethal" or eff == "PuntKick" then
					local lead = if eff == "PuntKick" then 0.12 else 0.14
					local winStart = hit.DelaySec - lead
					local winEnd = hit.DelaySec + 0.10
					if strikeElapsedNow >= winStart and strikeElapsedNow <= winEnd then
						local frac = math.clamp((strikeElapsedNow - winStart) / math.max(winEnd - winStart, 0.05), 0.0, 1.0)
						local peak = if eff == "PuntKick" then 0.80 else 0.86
						local w = math.sin(frac * math.pi) * peak
						if w > footIkWeight then
							footIkWeight = w
							footTargetPos = if eff == "PuntKick"
								then vTorsoPos + Vector3.new(0, 0.22, 0)
								else vHeadPos + Vector3.new(0, 0.22, 0)
						end
					end
				elseif eff == "BootPullout" then
					-- Plant right boot accurately onto victim's chest before kicking off
					if strikeAlpha >= 0.54 and strikeAlpha <= 0.78 then
						local frac = math.clamp((strikeAlpha - 0.54) / 0.24, 0.0, 1.0)
						footIkWeight = math.max(footIkWeight, math.sin(frac * math.pi) * 0.82)
						footTargetPos = vTorsoPos + Vector3.new(0, 0.28, 0)
					end
				end
			end

			if handIkWeight > 0.02 and handTargetPos then
				local handIK, handAtt = self:_ensureAjuHandIK(leftHanded)
				if handIK and handAtt then
					handAtt.WorldPosition = handTargetPos
					handIK.Weight = handIkWeight
					handIK.Enabled = true
				else
					handIkWeight = 0.0
				end
			elseif self.AjuHandIK then
				self.AjuHandIK.Weight = 0.0
				self.AjuHandIK.Enabled = false
			end

			if footIkWeight > 0.02 and footTargetPos and legsHealthy then
				local footIK, footAtt = self:_ensureAjuFootIK()
				if footIK and footAtt then
					footAtt.WorldPosition = footTargetPos
					footIK.Weight = footIkWeight
					footIK.Enabled = true
				else
					footIkWeight = 0.0
				end
			elseif self.AjuFootIK then
				self.AjuFootIK.Weight = 0.0
				self.AjuFootIK.Enabled = false
			end
		else
			if self.AjuHandIK then
				self.AjuHandIK.Weight = 0.0
				self.AjuHandIK.Enabled = false
			end
			if self.AjuFootIK then
				self.AjuFootIK.Weight = 0.0
				self.AjuFootIK.Enabled = false
			end
		end

		if inApproach then
			local planarSpeed = 0.0
			if rootPart and rootPart.Parent then
				local v = rootPart.AssemblyLinearVelocity
				planarSpeed = math.sqrt(v.X * v.X + v.Z * v.Z)
			end
			applyActionPose(ProceduralActionAnim.EvaluateFinisherApproach(self.ActionClock, finStyle, leftHanded, planarSpeed), headIkActive)
		else
			-- Native Blender AnimationTrack + AJU Overdamped Active-Physics when a clip exists for this finisher style
			local finClip = WeaponAnimations.GetFinisherClip(finStyle)
			if finClip then
				if not self.BlenderFinisherClipStarted then
					self.BlenderFinisherClipStarted = true
					local speed = math.clamp(finClip.BaseDurationSec / strikeDur, 0.45, 2.2)
					local finLeftHanded = if finStyle == "GunExec"
							or finStyle == "UnarmedDoubleStomp"
							or finStyle == "UnarmedPuntKick"
						then false
						else leftHanded
					self:_playBlenderCombatAnim(finClip, finLeftHanded, speed, strikeElapsedNow * speed)
				end
				if self:_isBlenderCombatAnimActive(finClip.Key) then
					self:_setCombatActivePhysics(true)
					self:_setBlenderCombatAnimFrozen(self.FinisherHitStopRemaining > 0.0)
					self:_releaseBulletOnlyJoints()
					self.WasProceduralWorldAction = true
					return true
				end
			end

			local aimDownPitchRad: number? = nil
			if finStyle == "GunExec" and lookPoint and rootPart and rootPart.Parent then
				local shoulderPos = (self.UpperTorso or rootPart).Position + Vector3.new(0, 0.45, 0)
				local delta = lookPoint - shoulderPos
				local horiz = math.max(0.4, math.sqrt(delta.X * delta.X + delta.Z * delta.Z))
				aimDownPitchRad = math.atan2(delta.Y, horiz)
			end
			applyActionPose(
				ProceduralActionAnim.EvaluateFinisher(strikeAlpha, finStyle, leftHanded, aimDownPitchRad),
				headIkActive,
				handIkWeight,
				leftHanded,
				footIkWeight
			)
		end
		self.WasProceduralWorldAction = true
		return true
	end

	-- Disable finisher limb IK controls whenever not actively executing a finisher
	if self.AjuHandIK and self.AjuHandIK.Enabled then
		self.AjuHandIK.Weight = 0.0
		self.AjuHandIK.Enabled = false
	end
	if self.AjuFootIK and self.AjuFootIK.Enabled then
		self.AjuFootIK.Weight = 0.0
		self.AjuFootIK.Enabled = false
	end
	if not self.DuelLocked and self.AjuHeadLookIK and self.AjuHeadLookIK.Enabled then
		self.AjuHeadLookIK.Weight = 0.0
		self.AjuHeadLookIK.Enabled = false
	end

	-- 2. Drag-by-Collar Carry pose while dragging a downed body (Carry_PickUp lead-in -> Carry_WalkLoop + live-tunable DragCarryTuner arm physics)
	local isCarryingNow = self.Character:GetAttribute(SURVIVAL_ATTR.IsCarrying) == true
	if isCarryingNow and not self.WasCarryingBody then
		self.WasCarryingBody = true
		if self.BlenderActiveClipKey ~= "Carry_PickUp" then
			local pickClip = WeaponAnimations.GetCarryClip("PickUp")
			local carryArmInit = self.Character:GetAttribute(SURVIVAL_ATTR.CarryArmSide)
			local pickLeft = carryArmInit == "Left"
			if pickClip and not self.HealthLeftSevered and not self.HealthRightSevered then
				if self.IsLocalOwner then
					if self:_playBlenderCombatAnim(pickClip, pickLeft, 1.75, 0.0) then
						self.CarryPickUpRemaining = 0.40
					end
				else
					self:_tryAdoptReplicatedBlenderAnim(pickClip, pickLeft)
					self.CarryPickUpRemaining = 0.40
				end
			end
		end
	elseif not isCarryingNow and self.WasCarryingBody then
		self.WasCarryingBody = false
		self.CarryPickUpRemaining = 0.0
		if self.BlenderWorldLoopKey == "Carry_WalkLoop" then
			self:_stopBlenderWorldLoopTrack(0.10)
		end
		if self.BlenderActiveClipKey == "Carry_PickUp" then
			self:_stopBlenderCombatAnim(0.08)
		end
	end
	if self.CarryPickUpRemaining > 0.0 then
		self.CarryPickUpRemaining = math.max(0.0, self.CarryPickUpRemaining - dt)
	end

	if isCarryingNow then
		self.WasCarryPickUpHold = false
		self.WasReattachActionActive = false
		self:_resetDownedApproachState()
		self:_setCarveCleaverPropActive(false)
		self:_setEquippedToolHidden(false)
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.35)
		local carryArmAttr = self.Character:GetAttribute(SURVIVAL_ATTR.CarryArmSide)
		local carrySide = if carryArmAttr == "Left" then -1 else 1
		self:_easeDragGrip(dt, carrySide)
		if self.CarryArmTorqueSide ~= 0 and self.CarryArmTorqueSide ~= carrySide then
			restoreCarryArmTorque(true)
		end
		local upperEff = self:_getEffectiveTuning("ActiveWalk", "UpperLimbs")
		local carryTuning = ProceduralActionAnim.GetDragCarryTuning()
		local carryTorque = math.clamp(carryTuning.MaxTorque, 50.0, upperEff.MaxTorque)
		local rawStrength = math.clamp(carryTuning.AngularStrength, 20.0, 4000.0)
		-- Respect Improved AnimationConstraint Beta normalized scale (AGENTS.md 2.3: never set 50..500 on Beta joints)
		local carryStrength = if self.BetaSupport
			then math.clamp(rawStrength / 920.0, 0.08, 1.35)
			else rawStrength
		local carryDamping = if self.BetaSupport
			then 1.0
			else math.clamp(math.floor(rawStrength * 0.06 + 0.5), 10.0, 140.0)
		for _, joint in self.Joints do
			if joint.Group == "UpperLimbs" and isArmJointOnSide(joint.Constraint.Name, carrySide) then
				-- Keep IsKinematic=false so the dragging arm follows the live tuner's MaxTorque & AngularStrength
				self:_writeConstraintTuning(
					joint,
					false,
					carryTorque,
					upperEff.MaxForce,
					carryStrength,
					carryDamping,
					upperEff.LinearStrength,
					upperEff.LinearDamping
				)
			end
		end
		self.CarryArmTorqueSide = carrySide

		local planarSpeed = 0.0
		if rootPart and rootPart.Parent then
			local v = rootPart.AssemblyLinearVelocity
			planarSpeed = math.sqrt(v.X * v.X + v.Z * v.Z)
		end

		local walkClip = WeaponAnimations.GetCarryClip("WalkLoop")
		if walkClip and not self.HealthLeftSevered and not self.HealthRightSevered then
			if self.CarryPickUpRemaining > 0.0 then
				if not self.IsLocalOwner and self.BlenderActiveClipKey ~= "Carry_PickUp" then
					local pickClip = WeaponAnimations.GetCarryClip("PickUp")
					if pickClip then
						self:_tryAdoptReplicatedBlenderAnim(pickClip, carrySide == -1)
					end
				end
				if self:_isBlenderCombatAnimActive("Carry_PickUp") then
					self:_releaseBulletOnlyJoints()
					self.WasProceduralWorldAction = true
					return true
				end
			end
			local loopTrack, ready = self:_ensureBlenderWorldLoopTrack(walkClip, carrySide == -1)
			if ready and loopTrack then
				if self.BlenderWorldLoopOwned then
					local speedRatio = if planarSpeed < 0.25
						then 0.0
						else math.clamp(planarSpeed / math.max(MedicalConfig.DownedActions.CarryWalkSpeed, 1.0), 0.35, 1.45)
					pcall(function()
						loopTrack:AdjustSpeed(speedRatio)
					end)
				end
				local pitchDeltaRad = math.rad(carryTuning.ShoulderPitchDeg - (-48.0))
				if math.abs(pitchDeltaRad) > 0.005 then
					local dragShoulder = if carrySide == -1 then joints.LeftShoulder else joints.RightShoulder
					self:_applyOverlayOffset(dragShoulder, CFrame.Angles(pitchDeltaRad, 0.0, 0.0))
				else
					self:_releaseBulletOnlyJoints()
				end
				self.WasProceduralWorldAction = true
				return true
			end
		end

		self:_stopBlenderWorldLoopTrack(0.06)
		applyActionPose(ProceduralActionAnim.EvaluateDragCarry(self.ActionClock, planarSpeed, carrySide == -1))
		self.WasProceduralWorldAction = true
		return true
	end

	restoreCarryArmTorque(true)

	-- 3. Kneeling triage / satchel rummage / collar grab / limb stitch pose while holding Revive, Rob, CarryPickUp, or Reattach
	local rawActorAction = self.Character:GetAttribute(SURVIVAL_ATTR.DownedActorAction)
	local actorAction = if typeof(rawActorAction) == "string" then rawActorAction else ""
	if actorAction == "" or actorAction ~= self.LocalCancelledDownedAction then
		if self.LocalCancelledDownedAction ~= "" and actorAction ~= self.LocalCancelledDownedAction then
			self.LocalCancelledDownedAction = ""
		end
	end
	if actorAction ~= "Reattach" then
		self.WasReattachActionActive = false
	end
	if actorAction ~= "CarryPickUp" then
		self.WasCarryPickUpHold = false
	end

	if isTacticalDownedAction(actorAction) and actorAction ~= self.LocalCancelledDownedAction then
		local isApproaching, approachTarget, approachStandPos, approachLookPoint =
			self:_evalDownedActionApproach(actorAction)
		if isApproaching and approachTarget and approachStandPos and approachLookPoint then
			clearWorldActionVisualsAndSpeed()
			if self.IsLocalOwner and not (self.OwnerMode == "LocalPlayer" and isPlayerSteering()) then
				stepStandGoalMotion(
					self,
					dt,
					approachTarget,
					approachStandPos,
					approachLookPoint,
					true,
					true,
					0.26,
					math.exp(-18.0 * dt)
				)
				self.DownedApproachDroveMove = true
			end
			if self.WasProceduralWorldAction then
				self.WasProceduralWorldAction = false
				self:_releaseBulletOnlyJoints()
			end
			return false
		end

		if approachTarget and approachStandPos and approachLookPoint and self.IsLocalOwner then
			local playerSteered = self.OwnerMode == "LocalPlayer" and isPlayerSteering()
			if self.DownedApproachDroveMove then
				self.DownedApproachDroveMove = false
				local hum = self.Humanoid
				if hum and hum.Parent and hum.Health > 0 and not playerSteered then
					hum:Move(Vector3.zero, false)
				end
			end
			if not playerSteered then
				-- Latched kneel: face the victim's chest and damp horizontal velocity without chasing drift
				stepStandGoalMotion(
					self,
					dt,
					approachTarget,
					approachStandPos,
					approachLookPoint,
					false,
					false,
					0.26,
					math.exp(-18.0 * dt)
				)
			end
		end

		self:_setCarveCleaverPropActive(false)
		self:_setEquippedToolHidden(true, false)
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.35)

		local rightSevered = hasAnySeveredPart(self.Character, RIGHT_ARM_PARTS)
		local leftSevered = hasAnySeveredPart(self.Character, LEFT_ARM_PARTS)
		local bothArmsIntact = not leftSevered and not rightSevered
		local anyArmIntact = not leftSevered or not rightSevered
		local bothLegsIntact = not self.HealthLeftSevered and not self.HealthRightSevered

		if (actorAction == "Revive" or actorAction == "Rob") and bothLegsIntact and bothArmsIntact then
			local downedLoopClip = WeaponAnimations.GetDownedLoopClip(actorAction)
			if downedLoopClip then
				local _, ready = self:_ensureBlenderWorldLoopTrack(downedLoopClip, false)
				if ready then
					self:_releaseBulletOnlyJoints()
					self.WasProceduralWorldAction = true
					return true
				end
			end
		elseif actorAction == "CarryPickUp" and bothLegsIntact and anyArmIntact then
			self:_stopBlenderWorldLoopTrack(0.08)
			local pickClip = WeaponAnimations.GetCarryClip("PickUp")
			local useLeftPick = rightSevered or (self.HitReaction ~= nil and self.HitReaction:IsArmWounded(1) and not leftSevered)
			if pickClip then
				if self.IsLocalOwner then
					if not self.WasCarryPickUpHold then
						local holdDur = MedicalConfig.DownedActions.CarryHoldSec
						local speed = math.clamp(pickClip.BaseDurationSec / math.max(holdDur, 0.20), 0.5, 2.5)
						if self:_playBlenderCombatAnim(pickClip, useLeftPick, speed, 0.0) then
							self.WasCarryPickUpHold = true
						end
					end
				elseif self.BlenderActiveClipKey ~= pickClip.Key or self.BlenderActiveTrack == nil or not self.BlenderActiveTrack.IsPlaying then
					self:_tryAdoptReplicatedBlenderAnim(pickClip, useLeftPick)
					self.WasCarryPickUpHold = true
				end
				self:_releaseBulletOnlyJoints()
				self.WasProceduralWorldAction = true
				return true
			end
		elseif actorAction == "Reattach" and not self.IsCrawling then
			self:_stopBlenderWorldLoopTrack(0.08)
			local isSelfReattach = self.Character:GetAttribute("SurvivalReattachIsSelf") == true
			local isMobileReattach = self.Character:GetAttribute("SurvivalReattachIsMobile") == true
			local canPlayReattach = if isSelfReattach
				then anyArmIntact
				else (bothLegsIntact and bothArmsIntact)
			if canPlayReattach then
				local reattachClip = WeaponAnimations.GetLimbReattachClip(isSelfReattach)
				if reattachClip then
					local useLeftReattach = isSelfReattach
						and (rightSevered or (self.HitReaction ~= nil and self.HitReaction:IsArmWounded(1) and not leftSevered))
					if
						self.IsLocalOwner
						and self.Humanoid
						and self.Humanoid.Health > 0
						and (self.InternalState == "ActiveWalk" or self.InternalState == "Stumble")
					then
						local capSpeed = if isSelfReattach then math.max(2.0, self.OriginalWalkSpeed * 0.25) else 1.5
						self.Humanoid.WalkSpeed = math.min(self.Humanoid.WalkSpeed, capSpeed)
						self.WasWorldSpeedModified = true
					end
					if self.IsLocalOwner then
						if not self.WasReattachActionActive then
							local reqDur = if isMobileReattach
								then MedicalConfig.LimbReattach.MobileHoldSec
								elseif isSelfReattach then MedicalConfig.LimbReattach.SelfAttachHoldSec
								else MedicalConfig.LimbReattach.AttachHoldSec
							local speed = math.clamp(reattachClip.BaseDurationSec / math.max(reqDur, 0.20), 0.5, 3.5)
							if self:_playBlenderCombatAnim(reattachClip, useLeftReattach, speed, 0.0) then
								self.WasReattachActionActive = true
							end
						end
					elseif self.BlenderActiveClipKey ~= reattachClip.Key or self.BlenderActiveTrack == nil or not self.BlenderActiveTrack.IsPlaying then
						self:_tryAdoptReplicatedBlenderAnim(reattachClip, useLeftReattach)
						self.WasReattachActionActive = true
					end
					self:_releaseBulletOnlyJoints()
					self.WasProceduralWorldAction = true
					return true
				end
			end
		else
			self:_stopBlenderWorldLoopTrack(0.10)
		end

		local fallbackKind: ProceduralActionAnim.KneelActionKind = if actorAction == "Rob"
			then "Rob"
			elseif actorAction == "Reattach" then "Reattach"
			else "Revive"
		applyActionPose(ProceduralActionAnim.EvaluateKneelAction(self.ActionClock, fallbackKind))
		self.WasProceduralWorldAction = true
		return true
	elseif self.DownedApproachAction ~= "" or self.DownedApproachTarget ~= nil or self.DownedApproachDroveMove then
		self:_resetDownedApproachState()
	end

	-- 3B. Grounded HZD Monster Carve loop while holding [E] on a slain beast
	local isCarvingMonster = self.CarveMonsterActive
		or (not self.IsLocalOwner and self.Character:GetAttribute(SURVIVAL_ATTR.CarvingMonster) == true)
	if isCarvingMonster and (self.InternalState == "ActiveWalk" or self.InternalState == "Stumble") then
		local carveClip = WeaponAnimations.GetSurvivalWorldClip("CarveMonster")
		if carveClip then
			self:_setEquippedToolHidden(true, true)
			self:_setCarveCleaverPropActive(true)
			self.OverLeanElapsed = 0.0
			self.SupportFailureElapsed = 0.0
			self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.40)
			if
				self.IsLocalOwner
				and self.Humanoid
				and self.Humanoid.Health > 0
				and not self.IsCrawling
			then
				self.Humanoid.WalkSpeed = math.min(self.Humanoid.WalkSpeed, 1.5)
				self.WasWorldSpeedModified = true
			end
			self:_ensureBlenderWorldLoopTrack(carveClip)
			self:_releaseBulletOnlyJoints()
			self.WasProceduralWorldAction = true
			return true
		end
	end

	-- 3C. Tactical Medical Item application (Bandage / Splint / FieldMedkit) with slow-walk & Dodge-cancel
	local medItem = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionItem)
	local medEndsAt = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionEndsAt)
	local medSeq = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionSeq)
	local nowSrv = Workspace:GetServerTimeNow()
	local medRem = if typeof(medEndsAt) == "number" then (medEndsAt - nowSrv) else 0.0
	local medSeqNum = if typeof(medSeq) == "number" then medSeq else 0
	if
		typeof(medItem) == "string"
		and medItem ~= ""
		and medRem > 0.02
		and (medSeqNum == 0 or medSeqNum ~= self.LastCancelledMedicalSeq)
	then
		self:_stopBlenderWorldLoopTrack(0.08)
		self:_setCarveCleaverPropActive(false)
		self:_setEquippedToolHidden(true, false)
		self.FirearmReloadElapsed = 0.0
		if
			self.IsLocalOwner
			and self.Humanoid
			and self.Humanoid.Health > 0
			and (self.InternalState == "ActiveWalk" or self.InternalState == "Stumble")
			and not self.IsCrawling
		then
			local speedMult = MedicalConfig.ActionAnim.WalkSpeedMult[medItem] or 0.58
			local cappedSpeed = math.max(2.0, self.OriginalWalkSpeed * speedMult)
			if self.InternalState == "ActiveWalk" and self.EffectiveLimpSide == "None" then
				self.Humanoid.WalkSpeed = cappedSpeed
			else
				self.Humanoid.WalkSpeed = math.min(self.Humanoid.WalkSpeed, cappedSpeed)
			end
			self.WasWorldSpeedModified = true
		end
		local medClip = WeaponAnimations.GetMedicalClip(medItem)
		if medClip then
			if medClip.DrivesLowerBody then
				self.OverLeanElapsed = 0.0
				self.SupportFailureElapsed = 0.0
				self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.40)
			end
			if self.IsLocalOwner then
				if self.ActiveMedicalSeq ~= medSeqNum then
					local totalDur = MedicalConfig.ActionAnim.Durations[medItem] or medClip.BaseDurationSec
					local elapsed = math.clamp(totalDur - medRem, 0.0, math.max(0.0, totalDur - 0.05))
					local speed = math.clamp(medClip.BaseDurationSec / math.max(totalDur, 0.25), 0.5, 2.0)
					if self:_playBlenderCombatAnim(medClip, false, speed, elapsed * speed) then
						self.ActiveMedicalSeq = medSeqNum
					end
				end
			elseif self.BlenderActiveClipKey ~= medClip.Key or self.BlenderActiveTrack == nil or not self.BlenderActiveTrack.IsPlaying then
				self:_tryAdoptReplicatedBlenderAnim(medClip)
				self.ActiveMedicalSeq = medSeqNum
			end
			self:_releaseBulletOnlyJoints()
			self.WasProceduralWorldAction = true
			return true
		end
	end

	clearWorldActionVisualsAndSpeed()

	-- 4. Holding a severed limb in hand while carrying it back to the owner
	local carryLimbRegion = self.Character:GetAttribute(SURVIVAL_ATTR.CarryingLimbRegion)
	if typeof(carryLimbRegion) == "string" and carryLimbRegion ~= "" then
		local planarSpeed = 0.0
		if rootPart and rootPart.Parent then
			local v = rootPart.AssemblyLinearVelocity
			planarSpeed = math.sqrt(v.X * v.X + v.Z * v.Z)
		end
		applyActionPose(ProceduralActionAnim.EvaluateHoldLimb(self.ActionClock, planarSpeed))
		self.WasProceduralWorldAction = true
		return true
	end

	-- 5. Menu [M] SHD Terminal active (3rd-person only): hold right hand to ear comms while local player stays idle
	if not self.IsLocalOwner and self.Character:GetAttribute(SURVIVAL_ATTR.InMenuTerminal) == true then
		local joints = self.JointsByName
		local earTarget = CFrame.new(0.46, 0.88, -0.06) * CFrame.Angles(math.rad(12), math.rad(-28), math.rad(18))
		local earPole = Vector3.new(0.68, -0.35, -0.38).Unit
		local rShCF, rElCF, rWrCF = self.ArmIK:SolveGripInTorso(1, earTarget, earPole)
		if rShCF and rElCF and rWrCF then
			self:_blendOverlayAbsolute(joints.RightShoulder, rShCF, 0.35)
			self:_blendOverlayAbsolute(joints.RightElbow, rElCF, 0.35)
			self:_blendOverlayAbsolute(joints.RightWrist, rWrCF, 0.35)
		end
		if joints.Neck then
			self:_blendOverlayAbsolute(joints.Neck, CFrame.Angles(math.rad(-4), math.rad(-7), math.rad(3)), 0.25)
		end
		self.WasProceduralWorldAction = true
		return true
	end

	if self.WasProceduralWorldAction then
		self.WasProceduralWorldAction = false
		self:_releaseBulletOnlyJoints()
		if self.FootIK then
			self.FootIK:Reset()
		end
	end
	return false
end

function ActiveRagdollController:_hasReplicatedHigherActionTrack(ignoreFireRecoil: boolean): boolean
	local animator = self:_getAnimator()
	if not animator then
		return false
	end
	local pFire = WeaponAnimations.GetFirearmFireClip("BlockPistol")
	local sFire = WeaponAnimations.GetFirearmFireClip("BlockShotgun")
	local mFire = WeaponAnimations.GetFirearmFireClip("BlockSMG")
	for _, playing in animator:GetPlayingAnimationTracks() do
		-- Exclude Core (numeric Value 1000) so default locomotion tracks never masquerade as Action2+ overrides
		if playing.Priority ~= Enum.AnimationPriority.Core and playing.Priority.Value >= Enum.AnimationPriority.Action2.Value then
			if ignoreFireRecoil then
				local anim = playing.Animation
				local idStr = if anim then anim.AnimationId else ""
				local isFireTrack = (pFire ~= nil and string.find(idStr, tostring(pFire.RightAssetId), 1, true) ~= nil)
					or (sFire ~= nil and string.find(idStr, tostring(sFire.RightAssetId), 1, true) ~= nil)
					or (mFire ~= nil and string.find(idStr, tostring(mFire.RightAssetId), 1, true) ~= nil)
				if isFireTrack then
					continue
				end
			end
			return true
		end
	end
	return false
end

function ActiveRagdollController:_resetWeaponLocomotionBob(clearInputFlags: boolean)
	local loco = self.WeaponLoco
	if clearInputFlags then
		loco.AdsActive = false
		loco.TriggerActive = false
	end
	loco.AdsAlpha = 0.0
	loco.CombatLingerRemaining = 0.0
	loco.CombatReadyAlpha = 0.0
	loco.MoveAlpha = 0.0
	loco.JogAlpha = 0.0
	loco.LateralWave = 0.0
	loco.VerticalWave = 0.0
	loco.HipSignalEnv = 0.0
	loco.TurnLagYaw = 0.0
	loco.TurnLagPitch = 0.0
	loco.RemoteAimPitch = nil
end

function ActiveRagdollController:_computeWeaponWaistMotion(
	rotProfile: RagdollConfig.WeaponRotationalBobProfile,
	forwardSpeed: number,
	rightSpeed: number,
	moveAlpha: number,
	leanScale: number,
	swayScale: number
): (number, number, number)
	local loco = self.WeaponLoco
	local walkRef = math.max(self.OriginalWalkSpeed, 1.0)
	local fwdRatio = math.clamp(forwardSpeed / walkRef, -0.45, 1.15)
	local strafeRatio = math.clamp(rightSpeed / walkRef, -0.85, 0.85)
	local fwdAccel = -self.SmoothedLocalAccel.Z
	local accelPitch = math.clamp(fwdAccel * RagdollConfig.WalkMotion.AccelPitchGain, -0.045, 0.045)
	local turnNorm = math.clamp(-loco.TurnLagYaw / math.max(rotProfile.TurnLagYawRad, 0.01), -1.0, 1.0)
	local waistLean = -(fwdRatio * rotProfile.WaistForwardLeanRad + accelPitch) * moveAlpha * leanScale
	local waistBank = (
		turnNorm * rotProfile.TurnBankRad * moveAlpha
		- strafeRatio * 0.042 * moveAlpha
		+ loco.LateralWave * rotProfile.WaistStrideRollRad
	) * swayScale
	return turnNorm, waistLean, waistBank
end

function ActiveRagdollController:_stepWeaponLocomotionState(
	dt: number,
	planarSpeed: number,
	rotProfile: RagdollConfig.WeaponRotationalBobProfile,
	wantsCombatReady: boolean,
	isGrounded: boolean
): WeaponLocomotionBobState
	local loco = self.WeaponLoco
	local cfg = RagdollConfig.WeaponLocomotionBob
	if not cfg.Enabled then
		self:_resetWeaponLocomotionBob(false)
		return loco
	end

	local safeDt = math.clamp(dt, 1.0 / 240.0, 0.10)
	if loco.CombatLingerRemaining > 0.0 then
		loco.CombatLingerRemaining = math.max(0.0, loco.CombatLingerRemaining - safeDt)
	end

	local targetAds = if loco.AdsActive then 1.0 else 0.0
	local adsRate = if targetAds > loco.AdsAlpha then rotProfile.SnapInRate else rotProfile.RelaxOutRate
	loco.AdsAlpha += (targetAds - loco.AdsAlpha) * (1.0 - math.exp(-adsRate * safeDt))
	if loco.AdsAlpha < 0.002 then
		loco.AdsAlpha = 0.0
	elseif loco.AdsAlpha > 0.998 then
		loco.AdsAlpha = 1.0
	end

	local combatActive = wantsCombatReady
		or loco.AdsActive
		or loco.TriggerActive
		or loco.CombatLingerRemaining > 0.0
	local targetReady = if combatActive then 1.0 else 0.0
	local readyRate = if targetReady > loco.CombatReadyAlpha then rotProfile.SnapInRate else rotProfile.RelaxOutRate
	loco.CombatReadyAlpha += (targetReady - loco.CombatReadyAlpha) * (1.0 - math.exp(-readyRate * safeDt))
	if loco.CombatReadyAlpha < 0.002 then
		loco.CombatReadyAlpha = 0.0
		loco.RemoteAimPitch = nil
	elseif loco.CombatReadyAlpha > 0.998 then
		loco.CombatReadyAlpha = 1.0
	end

	local speedSpan = math.max(cfg.FullJogSpeedStuds - cfg.MinMoveSpeedStuds, 1.0)
	local rawMove = if isGrounded
		then math.clamp((planarSpeed - cfg.MinMoveSpeedStuds) / speedSpan, 0.0, 1.0)
		else 0.0
	local moveRate = if rawMove > loco.MoveAlpha then 10.5 else 13.5
	loco.MoveAlpha += (rawMove - loco.MoveAlpha) * (1.0 - math.exp(-moveRate * safeDt))
	if rawMove <= 0.001 and loco.MoveAlpha < 0.003 then
		loco.MoveAlpha = 0.0
	end

	local moveAlpha = loco.MoveAlpha
	loco.JogAlpha = moveAlpha * (1.0 - loco.CombatReadyAlpha)

	-- Couple sway directly to live R15 hip Transform so weapon dips never drift out of phase across speed changes or limps
	local joints = self.JointsByName
	local leftHipCF = self:_readJointBaseTransform(joints.LeftHip)
	local rightHipCF = self:_readJointBaseTransform(joints.RightHip)
	local leftHipPitch = math.asin(math.clamp(leftHipCF.LookVector.Y, -1.0, 1.0))
	local rightHipPitch = math.asin(math.clamp(rightHipCF.LookVector.Y, -1.0, 1.0))
	local rawLegDiff = rightHipPitch - leftHipPitch
	local absLegDiff = math.abs(rawLegDiff)

	-- Fast-attack / slow-release envelope keeps phase confidence at 1.0 across mid-swing zero crossings
	local envRate = if absLegDiff > loco.HipSignalEnv then 32.0 else 3.2
	loco.HipSignalEnv += (absLegDiff - loco.HipSignalEnv) * (1.0 - math.exp(-envRate * safeDt))
	if moveAlpha <= 0.01 and loco.HipSignalEnv < 0.01 then
		loco.HipSignalEnv = 0.0
	end

	loco.FallbackPhase = (loco.FallbackPhase + safeDt * planarSpeed * cfg.FallbackStrideFreqGain) % (math.pi * 2.0)
	local fbLat = math.sin(loco.FallbackPhase)
	local fbVert = math.cos(loco.FallbackPhase * 2.0)

	local hipConf = math.clamp((loco.HipSignalEnv - 0.05) / 0.14, 0.0, 1.0)
	-- Normalize sin(phi) by current peak envelope so cos(2*phi) = 1 - 2*sin^2(phi) stays zero-mean without positive DC lift at slow walk
	local phaseSin = math.clamp(rawLegDiff / math.max(loco.HipSignalEnv, 0.08), -1.0, 1.0)
	local ampScale = math.clamp(loco.HipSignalEnv / 0.52, 0.35, 1.0)
	local hipLat = phaseSin * ampScale
	local hipVert = (1.0 - 2.0 * (phaseSin * phaseSin)) * ampScale

	local targetLat = (hipLat * hipConf + fbLat * (1.0 - hipConf)) * moveAlpha
	local targetVert = (hipVert * hipConf + fbVert * (1.0 - hipConf)) * moveAlpha
	local waveAlpha = 1.0 - math.exp(-18.0 * safeDt)
	loco.LateralWave += (targetLat - loco.LateralWave) * waveAlpha
	loco.VerticalWave += (targetVert - loco.VerticalWave) * waveAlpha
	if moveAlpha <= 0.001 then
		if math.abs(loco.LateralWave) < 0.002 then
			loco.LateralWave = 0.0
		end
		if math.abs(loco.VerticalWave) < 0.002 then
			loco.VerticalWave = 0.0
		end
	end

	-- Measure CFrame heading delta directly because CameraRelative Humanoid turns often leave AssemblyAngularVelocity.Y at zero
	local headingYawRate = self.SmoothedYawRate
	local rootPart = self.RootPart
	if rootPart and rootPart.Parent then
		local look = rootPart.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0.0, look.Z)
		if flatLook.Magnitude > 1e-3 then
			flatLook = flatLook.Unit
			local sinDelta = math.clamp(loco.PrevHeadingLook:Cross(flatLook).Y, -1.0, 1.0)
			loco.PrevHeadingLook = flatLook
			headingYawRate = math.clamp(math.asin(sinDelta) / safeDt, -10.0, 10.0)
		end
	end

	local curPitch = self.WeaponAimPitch or loco.RemoteAimPitch or 0.0
	local pitchRate = math.clamp((curPitch - loco.PrevAimPitch) / safeDt, -8.0, 8.0)
	loco.PrevAimPitch = curPitch

	local adsLagScale = 1.0 - 0.60 * loco.AdsAlpha
	local targetLagYaw = math.clamp(-headingYawRate * 0.14, -1.0, 1.0) * rotProfile.TurnLagYawRad * adsLagScale
	local targetLagPitch = math.clamp(-pitchRate * 0.12, -1.0, 1.0) * (rotProfile.TurnLagYawRad * 0.65) * adsLagScale
	local lagAlpha = 1.0 - math.exp(-rotProfile.TurnLagSmoothRate * safeDt)
	loco.TurnLagYaw += (targetLagYaw - loco.TurnLagYaw) * lagAlpha
	loco.TurnLagPitch += (targetLagPitch - loco.TurnLagPitch) * lagAlpha
	if math.abs(targetLagYaw) < 0.0005 and math.abs(loco.TurnLagYaw) < 0.0008 then
		loco.TurnLagYaw = 0.0
	end
	if math.abs(targetLagPitch) < 0.0005 and math.abs(loco.TurnLagPitch) < 0.0008 then
		loco.TurnLagPitch = 0.0
	end

	return loco
end

function ActiveRagdollController:_stepWeaponAim(dt: number)
	self:_syncDuelFootwork()
	if self.InternalState == "FullRagdoll" or self.InternalState == "Recovering" or self.IsCrawling or self.Character:GetAttribute("SurvivalProneToggled") == true then
		self.MeleeSwingActive = false
		self.MeleeDashActive = false
		self.MeleeDashTarget = nil
		self.MeleeHitStopRemaining = 0.0
		self.MeleeHoldComboIndex = 0
		self.BlenderPendingFreeFlowCombo = 0
		self:_resetWeaponLocomotionBob(false)
		self:_stopBlenderStanceLayer(0.05)
		self:_stopBlenderCombatAnim(0.05)
		return
	end

	local equippedTool = self.Character:FindFirstChildOfClass("Tool")
	-- Special weapons run their own pose driver, which stands down in a duel; this layer takes over only for that time
	local inDuel = self.DuelLocked
		or (not self.IsLocalPlayer and self.Character:GetAttribute("SurvivalDuelLockedOn") == true)
	local ownDuelWeaponId = if inDuel then self:_getOwnDuelClipWeaponId() else nil
	local holdingMelee = equippedTool ~= nil and (MeleeConfig.IsMeleeBlade(equippedTool) or ownDuelWeaponId ~= nil)
	local holdingFirearm = equippedTool ~= nil and not holdingMelee and WeaponConfig.IsBallisticGun(equippedTool)

	local function isDodgeOrRollKey(clipKey: string?): boolean
		if not clipKey then
			return false
		end
		local prefix = string.sub(clipKey, 1, 10)
		return prefix == "DuelDodge_" or prefix == "DodgeRoll_"
	end

	if self.WasHoldingMeleeBlade and not holdingMelee then
		self.WasHoldingMeleeBlade = false
		self.MeleeSwingActive = false
		self.MeleeDashActive = false
		self.MeleeDashTarget = nil
		self.MeleeHitStopRemaining = 0.0
		self.MeleeHoldComboIndex = 0
		self.MeleeWasAirborne = false
		self.MeleeAirTime = 0.0
		self.MeleeLandDipElapsed = 99.0
		self.BlenderPendingFreeFlowCombo = 0
		if not holdingFirearm then
			self:_resetWeaponLocomotionBob(false)
		end
		self:_stopBlenderStanceLayer(0.12)
		if not isDodgeOrRollKey(self.BlenderActiveClipKey) then
			self:_stopBlenderCombatAnim(0.10)
		end
		self:_releaseBulletOnlyJoints()
	end

	if self.WasHoldingFirearm and not holdingFirearm then
		self.WasHoldingFirearm = false
		self.FirearmEquippedName = ""
		self.FirearmDrawElapsed = 99.0
		self.FirearmPumpElapsed = 99.0
		self.FirearmReloadElapsed = 0.0
		self:_resetWeaponLocomotionBob(true)
		if not holdingMelee then
			self:_stopBlenderStanceLayer(0.12)
		end
		if isAnyFirearmActionClipKey(self.BlenderActiveClipKey) then
			self:_stopBlenderCombatAnim(0.08)
		end
		self:_releaseBulletOnlyJoints()
	end

	-- Drive Universal Quick Dodge / Roll animation + horizontal burst even when unarmed or holding a firearm
	if not holdingMelee and self.DuelDodgeDir ~= "None" and self.DuelDodgeElapsed < self.DuelDodgeDuration then
		self.DuelDodgeElapsed += dt
		local dRatio = self.DuelDodgeElapsed / math.max(self.DuelDodgeDuration, 0.1)
		if dRatio >= 1.0 then
			self.DuelDodgeDir = "None"
			if isDodgeOrRollKey(self.BlenderActiveClipKey) then
				self:_stopBlenderCombatAnim(0.08)
			end
		else
			local rootPart = self.RootPart
			if
				self.IsLocalOwner
				and rootPart
				and rootPart.Parent
				and self.InternalState == "ActiveWalk"
				and not self.IsCrawling
				and self.EffectiveLimpSide == "None"
			then
				local rCF = rootPart.CFrame
				local dodgeVec = if self.DuelDodgeDir == "Left"
					then -rCF.RightVector
					elseif self.DuelDodgeDir == "Right" then rCF.RightVector
					elseif self.DuelDodgeDir == "Forward" then rCF.LookVector
					else -rCF.LookVector
				local flatDodge = Vector3.new(dodgeVec.X, 0.0, dodgeVec.Z)
				if flatDodge.Magnitude > 1e-3 then
					flatDodge = flatDodge.Unit
					local peakSpeed = if self.DuelDodgeStage == 2 then 36.0 else 24.0
					local dodgeSpeed = math.sin(dRatio * math.pi) * peakSpeed
					local blk = Workspace:Raycast(rootPart.Position + Vector3.new(0, 0.3, 0), flatDodge * 2.2, self.FloorRayParams)
					if blk and blk.Instance.CanCollide then
						dodgeSpeed *= math.clamp((blk.Distance - 1.2) / 1.0, 0.0, 1.0)
					end
					local curVel = rootPart.AssemblyLinearVelocity
					rootPart.AssemblyLinearVelocity = Vector3.new(flatDodge.X * dodgeSpeed, curVel.Y, flatDodge.Z * dodgeSpeed)
				end
			end
			if self.BlenderActiveTrack ~= nil and self.BlenderActiveTrack.IsPlaying then
				self:_setCombatActivePhysics(true)
				if self.DuelDodgeStage == 2 then
					self:_releaseBulletOnlyJoints()
					return
				end
			end
		end
	elseif not holdingMelee and isDodgeOrRollKey(self.BlenderActiveClipKey) then
		if self.BlenderActiveTrack == nil or not self.BlenderActiveTrack.IsPlaying then
			self:_stopBlenderCombatAnim(0.08)
		end
	end

	if not holdingMelee then
		self.LastMeleeHand = if self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left" then "Left" else "Right"
		self.MeleeHandSwapElapsed = 99.0
	end

	if equippedTool == nil then
		self:_releaseBulletOnlyJoints()
		return
	end

	-- Full-body dynamic stance (Root + Legs + Torso + Arms + Neck), jump/fall poise, landing dip, and 5-variation combo
	if holdingMelee then
		if not self.WasHoldingMeleeBlade then
			self.LastMeleeHand = if self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left" then "Left" else "Right"
			self.MeleeHandSwapElapsed = 99.0
		end
		self.WasHoldingMeleeBlade = true
		self.MeleeIdleClock += dt

		local isAirborne = not self:_isCharacterGrounded()
		if isAirborne then
			self.MeleeAirTime += dt
		else
			if self.MeleeWasAirborne and (self.MeleeAirTime >= 0.12 or os.clock() <= self.MeleePlungeLandGraceUntil) then
				self.MeleeLandDipElapsed = 0.0
			end
			self.MeleeAirTime = 0.0
		end
		self.MeleeWasAirborne = isAirborne

		local landDipAlpha = 0.0
		if self.MeleeLandDipElapsed < ProceduralMeleeAnim.LandDipDuration then
			self.MeleeLandDipElapsed += dt
			local lt = math.clamp(self.MeleeLandDipElapsed / ProceduralMeleeAnim.LandDipDuration, 0.0, 1.0)
			-- Fast squash down then smooth spring back up
			landDipAlpha = if lt < 0.25 then (lt / 0.25) else (1.0 - (lt - 0.25) / 0.75) ^ 2
		end

		local swingAlpha = 0.0
		local dashAlpha = 0.0
		local inHitStop = false
		local rootPart = self.RootPart

		-- Phase 1 (Free-Flow Gap-Closer): dash smoothly to TargetOffset while facing target, then explode into slash
		if self.MeleeDashActive then
			local dashTargetRoot = getFreeFlowTargetRoot(self.MeleeDashTarget)
			if
				not self.IsLocalOwner
				or not rootPart
				or not rootPart.Parent
				or not dashTargetRoot
				or self.InternalState ~= "ActiveWalk"
				or self.IsCrawling
				or self.EffectiveLimpSide ~= "None"
			then
				self.MeleeDashActive = false
				self.MeleeDashTarget = nil
			else
				self.MeleeDashElapsed += dt
				local toTarget = dashTargetRoot.Position - rootPart.Position
				local flatToTarget = Vector3.new(toTarget.X, 0.0, toTarget.Z)
				local distXZ = flatToTarget.Magnitude
				local dirToTarget = if distXZ > 0.1 then (flatToTarget / distXZ) else self.MeleeSwingDir
				self.MeleeSwingDir = dirToTarget

				-- FaceThis: smoothly turn hips toward the locked target throughout the dash
				if rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 and dirToTarget.Magnitude > 0.5 then
					local targetRot = CFrame.lookAt(Vector3.zero, dirToTarget, Vector3.yAxis)
					local yawAlpha = 1.0 - math.exp(-22.0 * dt)
					rootPart.CFrame = CFrame.new(rootPart.Position) * rootPart.CFrame.Rotation:Lerp(targetRot, yawAlpha)
				end

				local remainingGap = distXZ - self.MeleeDashStopDist
				local wallBlocked = false
				if remainingGap > 0.35 then
					local probeLen = math.min(remainingGap + 0.8, 3.6)
					local hit = Workspace:Raycast(rootPart.Position + Vector3.new(0, 0.3, 0), dirToTarget * probeLen, self.FloorRayParams)
					if hit and hit.Instance.CanCollide then
						local dashModel = self.MeleeDashTarget
						if not dashModel or not hit.Instance:IsDescendantOf(dashModel) then
							wallBlocked = true
						end
					end
				end

				if wallBlocked or remainingGap <= 0.45 or self.MeleeDashElapsed >= self.MeleeDashDuration then
					self.MeleeDashActive = false
					self.MeleeDashTarget = nil
					-- Skip early idle windup since dash coil already cocked the blade back
					self.MeleeSwingElapsed = self.MeleeSwingDuration * 0.12
					swingAlpha = 0.12
				else
					local remainingTime = math.max(self.MeleeDashDuration - self.MeleeDashElapsed, 0.045)
					local dashSpeed = math.clamp((remainingGap / remainingTime) * 1.25, 18.0, 62.0)
					local curVel = rootPart.AssemblyLinearVelocity
					rootPart.AssemblyLinearVelocity = Vector3.new(dirToTarget.X * dashSpeed, curVel.Y, dirToTarget.Z * dashSpeed)
					dashAlpha = math.clamp(self.MeleeDashElapsed / math.max(self.MeleeDashDuration, 0.05), 0.18, 1.0)
				end
			end
		end

		if not self.MeleeDashActive and self.MeleeSwingActive then
			if self.BlenderPendingFreeFlowCombo > 0 then
				local pendingCombo = self.BlenderPendingFreeFlowCombo
				self.BlenderPendingFreeFlowCombo = 0
				local ffClip = WeaponAnimations.GetFreeFlowAttackClip(pendingCombo)
				if ffClip then
					local leftHandedNow = self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left"
					local speed = math.clamp(ffClip.BaseDurationSec / math.max(self.MeleeSwingDuration, 0.25), 0.5, 2.2)
					local startPos = math.clamp(self.MeleeSwingElapsed * speed, 0.0, ffClip.BaseDurationSec * 0.4)
					self:_playBlenderCombatAnim(ffClip, leftHandedNow, speed, startPos)
				end
			end
			if self.MeleeHitStopRemaining > 0.0 then
				self.MeleeHitStopRemaining = math.max(0.0, self.MeleeHitStopRemaining - dt)
				inHitStop = true
			else
				self.MeleeSwingElapsed += dt
			end
			local t = self.MeleeSwingElapsed / math.max(self.MeleeSwingDuration, 0.1)
			if t >= 1.0 then
				self.MeleeSwingActive = false
				if self.MeleeComboIndex == 1 or self.MeleeComboIndex == 4 then
					self.MeleeHoldComboIndex = 1
					self.MeleeHoldElapsed = 0.0
				elseif self.MeleeComboIndex == 2 then
					self.MeleeHoldComboIndex = 2
					self.MeleeHoldElapsed = 0.0
				else
					self.MeleeHoldComboIndex = 0
					self.MeleeHoldElapsed = 99.0
				end
			else
				swingAlpha = t
			end
		elseif not self.MeleeDashActive and self.MeleeHoldComboIndex > 0 then
			self.MeleeHoldElapsed += dt
			local maxHold = ProceduralMeleeAnim.ComboHoldDuration + ProceduralMeleeAnim.ComboHoldFadeDuration
			if self.MeleeHoldElapsed >= maxHold then
				self.MeleeHoldComboIndex = 0
			end
		end

		local holdBlend = 0.0
		if self.MeleeHoldComboIndex > 0 then
			if self.MeleeHoldElapsed <= ProceduralMeleeAnim.ComboHoldDuration then
				holdBlend = 1.0
			else
				local fadeT = (self.MeleeHoldElapsed - ProceduralMeleeAnim.ComboHoldDuration)
					/ math.max(ProceduralMeleeAnim.ComboHoldFadeDuration, 0.05)
				holdBlend = 1.0 - math.clamp(fadeT, 0.0, 1.0)
			end
		end

		-- Use smoothed planar velocity for melee stance transitions so stopping glides naturally into STAND_GUARD without spring snap
		local forwardSpeed = -self.SmoothedLocalVel.Z
		local rightSpeed = self.SmoothedLocalVel.X
		local planarSpeed = math.sqrt(forwardSpeed * forwardSpeed + rightSpeed * rightSpeed)
		local verticalSpeed = 0.0
		if rootPart and rootPart.Parent then
			local v = rootPart.AssemblyLinearVelocity
			verticalSpeed = v.Y
			local look = rootPart.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0.0, look.Z)
			if flatLook.Magnitude > 1e-3 then
				flatLook = flatLook.Unit
			end

			-- Continuous multi-frame forward lunge momentum + facing align during strike arc (zero AssemblyMass)
			if
				self.IsLocalOwner
				and not self.MeleeDashActive
				and self.MeleeSwingActive
				and self.InternalState == "ActiveWalk"
				and not self.IsCrawling
				and self.EffectiveLimpSide == "None"
			then
				local driveDir = if self.MeleeSwingDir.Magnitude > 0.5 then self.MeleeSwingDir else flatLook
				if driveDir.Magnitude > 0.5 then
					-- Square hips/shoulders smoothly toward attack direction during windup & strike
					if swingAlpha < 0.45 and rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
						local targetRot = CFrame.lookAt(Vector3.zero, driveDir, Vector3.yAxis)
						local yawAlpha = 1.0 - math.exp(-16.0 * dt)
						rootPart.CFrame = CFrame.new(rootPart.Position) * rootPart.CFrame.Rotation:Lerp(targetRot, yawAlpha)
					end

					local curVel = rootPart.AssemblyLinearVelocity
					if inHitStop then
						-- Crisp momentum bite on confirmed hit-stop so blade feels heavy in target
						rootPart.AssemblyLinearVelocity = Vector3.new(curVel.X * 0.35, curVel.Y, curVel.Z * 0.35)
					else
						local driveSpeed = ProceduralMeleeAnim.EvaluateMomentumSpeed(self.MeleeComboIndex, swingAlpha, isAirborne)
						if driveSpeed > 0.05 then
							-- Anti-clip blocker probe: stop surge right at melee contact distance against walls or enemies
							local probeOrigin = rootPart.Position + Vector3.new(0.0, 0.25, 0.0)
							local blocker = Workspace:Raycast(probeOrigin, driveDir * 2.5, self.FloorRayParams)
							if blocker and blocker.Instance.CanCollide then
								local distScale = math.clamp((blocker.Distance - 1.35) / 1.15, 0.0, 1.0)
								driveSpeed *= distScale
							end
						end

						if math.abs(driveSpeed) > 0.1 then
							local curXZ = Vector3.new(curVel.X, 0.0, curVel.Z)
							local curForward = curXZ:Dot(driveDir)
							local lateralXZ = curXZ - driveDir * curForward
							local desiredForward = if driveSpeed > 0.0
								then math.max(curForward, driveSpeed)
								else math.min(curForward, driveSpeed)
							local finalXZ = driveDir * desiredForward + lateralXZ * 0.45
							local finalY = curVel.Y
							if self.MeleeComboIndex == 5 and isAirborne and not self.MeleeLungeApplied and swingAlpha >= 0.22 then
								self.MeleeLungeApplied = true
								self.MeleePlungeLandGraceUntil = os.clock() + 1.15
								finalY = math.min(curVel.Y, -18.0)
							end
							rootPart.AssemblyLinearVelocity = Vector3.new(finalXZ.X, finalY, finalXZ.Z)
						end
					end
				end
			end
		end

		-- Advance For Honor Duel state (also mirror replicated attributes automatically on ServerNPC Duelists & remote players)
		local duelLocked = self.DuelLocked
		local duelGuard = self.DuelGuard
		if not self.IsLocalPlayer then
			if self.Character:GetAttribute("SurvivalDuelLockedOn") == true then
				duelLocked = true
			end
			local repGuard = self.Character:GetAttribute("SurvivalDuelGuard")
			if repGuard == "Left" or repGuard == "Top" or repGuard == "Right" then
				duelGuard = repGuard
			end
		end

		-- Smooth 3-way exponential stance blending (Left / Top / Right) so guard switches glide cleanly without 1-frame snaps
		local guardBlendAlpha = 1.0 - math.exp(-15.0 * math.min(dt, 0.08))
		local targetWL = if duelGuard == "Left" then 1.0 else 0.0
		local targetWT = if duelGuard == "Top" then 1.0 else 0.0
		local targetWR = if duelGuard == "Right" then 1.0 else 0.0
		self.DuelGuardWeightLeft += (targetWL - self.DuelGuardWeightLeft) * guardBlendAlpha
		self.DuelGuardWeightTop += (targetWT - self.DuelGuardWeightTop) * guardBlendAlpha
		self.DuelGuardWeightRight += (targetWR - self.DuelGuardWeightRight) * guardBlendAlpha

		local duelAttackAlpha = 0.0
		local duelAttackTailRatio = 0.38
		local duelTimeLost = 0.0
		if self.DuelAttackActive then
			-- Below 15 fps the engine caps dt and track time at 1/15 s, so the swing would fall behind the server's hit
			local clock = os.clock()
			if dt > 0.066 then
				duelTimeLost = math.clamp(clock - self.DuelAttackClock - dt, 0.0, 0.25)
			end
			self.DuelAttackClock = clock
			if self.MeleeHitStopRemaining > 0.0 then
				self.MeleeHitStopRemaining = math.max(0.0, self.MeleeHitStopRemaining - dt)
				inHitStop = true
			else
				self.DuelAttackElapsed += dt + duelTimeLost
			end
			local atkDur = math.max(self.DuelAttackDuration, 0.1)
			duelAttackTailRatio = self.DuelAttackRecoveryTail / atkDur
			local dtRatio = self.DuelAttackElapsed / atkDur
			if dtRatio >= 1.0 + duelAttackTailRatio then
				self.DuelAttackActive = false
				self.DuelChainFromDir = nil
				self.DuelChainWeight = 0.0
				self:_stopBlenderCombatAnim(0.14)
			else
				duelAttackAlpha = dtRatio
			end
		end

		local duelReactionAlpha = 0.0
		if self.DuelReactionKind ~= "None" and self.DuelReactionElapsed < self.DuelReactionDuration then
			self.DuelReactionElapsed += dt
			local rRatio = self.DuelReactionElapsed / math.max(self.DuelReactionDuration, 0.08)
			if rRatio >= 1.0 then
				self.DuelReactionKind = "None"
			else
				duelReactionAlpha = rRatio
				if not self.IsLocalOwner and Players:GetPlayerFromCharacter(self.Character) ~= nil then
					local reactClip = WeaponAnimations.GetDuelReactionClip(self.DuelReactionKind)
					if reactClip and self.BlenderActiveClipKey ~= reactClip.Key then
						local reactLeft = self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left"
						self:_tryAdoptReplicatedBlenderAnim(reactClip, reactLeft)
					end
				end
			end
		end

		local duelDodgeAlpha = 0.0
		if self.DuelDodgeDir ~= "None" and self.DuelDodgeElapsed < self.DuelDodgeDuration then
			self.DuelDodgeElapsed += dt
			local dRatio = self.DuelDodgeElapsed / math.max(self.DuelDodgeDuration, 0.1)
			if dRatio >= 1.0 then
				self.DuelDodgeDir = "None"
			else
				duelDodgeAlpha = dRatio
				if
					self.IsLocalOwner
					and rootPart
					and rootPart.Parent
					and self.InternalState == "ActiveWalk"
					and not self.IsCrawling
					and self.EffectiveLimpSide == "None"
				then
					local rCF = rootPart.CFrame
					local dodgeVec = if self.DuelDodgeDir == "Left"
						then -rCF.RightVector
						elseif self.DuelDodgeDir == "Right" then rCF.RightVector
						elseif self.DuelDodgeDir == "Forward" then rCF.LookVector
						else -rCF.LookVector
					local flatDodge = Vector3.new(dodgeVec.X, 0.0, dodgeVec.Z)
					if flatDodge.Magnitude > 1e-3 then
						flatDodge = flatDodge.Unit
						local peakSpeed = if self.DuelDodgeStage == 2 then 36.0 else 24.0
						local dodgeSpeed = math.sin(dRatio * math.pi) * peakSpeed
						local blk = Workspace:Raycast(rootPart.Position + Vector3.new(0, 0.3, 0), flatDodge * 2.2, self.FloorRayParams)
						if blk and blk.Instance.CanCollide then
							dodgeSpeed *= math.clamp((blk.Distance - 1.2) / 1.0, 0.0, 1.0)
						end
						local curVel = rootPart.AssemblyLinearVelocity
						rootPart.AssemblyLinearVelocity = Vector3.new(flatDodge.X * dodgeSpeed, curVel.Y, flatDodge.Z * dodgeSpeed)
					end
				end
			end
		end

		-- Forward step-in lunge during Duel strikes; Riposte counters track & close gap automatically even when limping
		if
			self.IsLocalOwner
			and self.DuelAttackActive
			and rootPart
			and rootPart.Parent
			and self.InternalState ~= "FullRagdoll"
			and self.InternalState ~= "Recovering"
			and not self.IsCrawling
		then
			if self.DuelAttackRiposte and duelAttackAlpha >= 0.02 and duelAttackAlpha <= 0.76 then
				local stepDir = Vector3.new(rootPart.CFrame.LookVector.X, 0.0, rootPart.CFrame.LookVector.Z)
				local remainingGap = 3.2
				local targetAnchor: BasePart? = nil
				if self.DuelAttackTarget and self.DuelAttackTarget.Parent then
					local tTorso = self.DuelAttackTarget:FindFirstChild("UpperTorso")
					if tTorso and tTorso:IsA("BasePart") then
						targetAnchor = tTorso
					end
				end
				local targetRoot = targetAnchor or getFreeFlowTargetRoot(self.DuelAttackTarget)
				if targetRoot then
					local toTarget = targetRoot.Position - rootPart.Position
					local flat = Vector3.new(toTarget.X, 0.0, toTarget.Z)
					local dist = flat.Magnitude
					if dist > 0.2 then
						stepDir = flat / dist
						remainingGap = math.max(0.0, dist - 2.8)
					end
				elseif stepDir.Magnitude > 1e-3 then
					stepDir = stepDir.Unit
				end
				if stepDir.Magnitude > 0.5 then
					if rootPart.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
						local targetRot = CFrame.lookAt(Vector3.zero, stepDir, Vector3.yAxis)
						local yawAlpha = 1.0 - math.exp(-22.0 * dt)
						rootPart.CFrame = CFrame.new(rootPart.Position) * rootPart.CFrame.Rotation:Lerp(targetRot, yawAlpha)
					end
					if remainingGap > 0.20 then
						local u = math.clamp((duelAttackAlpha - 0.02) / 0.74, 0.0, 1.0)
						local peakSpeed = if self.DuelAttackHeavy then 34.0 else 30.0
						local stepSpeed = math.min(remainingGap * 9.5, math.sin(u * math.pi) * peakSpeed + 12.0)
						local blk = Workspace:Raycast(rootPart.Position + Vector3.new(0, 0.3, 0), stepDir * 2.4, self.FloorRayParams)
						if blk and blk.Instance.CanCollide then
							local tModel = self.DuelAttackTarget
							if not tModel or not blk.Instance:IsDescendantOf(tModel) then
								stepSpeed *= math.clamp((blk.Distance - 1.35) / 1.05, 0.0, 1.0)
							end
						end
						local curVel = rootPart.AssemblyLinearVelocity
						rootPart.AssemblyLinearVelocity = Vector3.new(stepDir.X * stepSpeed, curVel.Y, stepDir.Z * stepSpeed)
					end
				end
			elseif not inHitStop and self.InternalState == "ActiveWalk" and self.EffectiveLimpSide == "None" then
				local stepSpeed = ProceduralMeleeAnim.EvaluateDuelMomentumSpeed(
					self.DuelAttackComboStep,
					duelAttackAlpha,
					self.DuelAttackHeavy
				)
				if math.abs(stepSpeed) > 0.2 then
					-- Aim whip-synced lunge momentum toward locked target and taper smoothly once within close clash range
					local fLook = Vector3.new(rootPart.CFrame.LookVector.X, 0.0, rootPart.CFrame.LookVector.Z)
					local targetAnchor: BasePart? = nil
					if self.DuelAttackTarget and self.DuelAttackTarget.Parent then
						local tTorso = self.DuelAttackTarget:FindFirstChild("UpperTorso")
						if tTorso and tTorso:IsA("BasePart") then
							targetAnchor = tTorso
						else
							targetAnchor = getFreeFlowTargetRoot(self.DuelAttackTarget)
						end
					end
					if targetAnchor then
						local toTarget = targetAnchor.Position - rootPart.Position
						local flatTo = Vector3.new(toTarget.X, 0.0, toTarget.Z)
						local targetDist = flatTo.Magnitude
						if targetDist > 0.25 then
							fLook = flatTo / targetDist
						end
						if stepSpeed > 0.0 then
							-- Close the final half-step gently when slightly out, and stop stepping once close so rig never clips into foe
							stepSpeed *= math.clamp((targetDist - 3.6) / 2.2, 0.0, 1.0)
						end
					elseif fLook.Magnitude > 1e-3 then
						fLook = fLook.Unit
					end
					if math.abs(stepSpeed) > 0.2 and fLook.Magnitude > 0.5 then
						local moveDir = if stepSpeed < 0.0 then -fLook else fLook
						local moveMag = math.abs(stepSpeed)
						local blk = Workspace:Raycast(rootPart.Position + Vector3.new(0, 0.3, 0), moveDir * 2.4, self.FloorRayParams)
						if blk and blk.Instance.CanCollide then
							local tModel = self.DuelAttackTarget
							if not tModel or not blk.Instance:IsDescendantOf(tModel) then
								moveMag *= math.clamp((blk.Distance - 1.35) / 1.05, 0.0, 1.0)
							end
						end
						local curVel = rootPart.AssemblyLinearVelocity
						rootPart.AssemblyLinearVelocity = Vector3.new(moveDir.X * moveMag, curVel.Y, moveDir.Z * moveMag)
					end
				end
			end
		end

		local currentHand = if self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left" then "Left" else "Right"
		local swapDur = MedicalConfig.ArmCombat.HandSwapDurationSec
		if currentHand ~= self.LastMeleeHand then
			self.LastMeleeHand = currentHand
			self.MeleeHandSwapElapsed = 0.0
			if not self.FinisherActive and not isDodgeOrRollKey(self.BlenderActiveClipKey) then
				local swapClip = WeaponAnimations.GetMeleeHandSwapClip(currentHand == "Left")
				if swapClip then
					local swapSpeed = math.clamp(swapClip.BaseDurationSec / math.max(swapDur, 0.15), 0.5, 2.2)
					if self.IsLocalOwner then
						self:_playBlenderCombatAnim(swapClip, false, swapSpeed, 0.0)
					else
						self:_tryAdoptReplicatedBlenderAnim(swapClip, false)
					end
				end
			end
		end
		local handSwapAlpha = 0.0
		if self.MeleeHandSwapElapsed < swapDur then
			self.MeleeHandSwapElapsed += dt
			handSwapAlpha = math.clamp(self.MeleeHandSwapElapsed / math.max(swapDur, 0.1), 0.0, 1.0)
			if not self.IsLocalOwner then
				local swapClip = WeaponAnimations.GetMeleeHandSwapClip(currentHand == "Left")
				if swapClip and self.BlenderActiveClipKey ~= swapClip.Key then
					self:_tryAdoptReplicatedBlenderAnim(swapClip, false)
				end
			end
		end
		local isLeftHanded = currentHand == "Left"

		local pose = ProceduralMeleeAnim.EvaluatePose({
			IdleClock = self.MeleeIdleClock,
			PlanarSpeed = planarSpeed,
			ForwardSpeed = forwardSpeed,
			RightSpeed = rightSpeed,
			VerticalSpeed = verticalSpeed,
			IsAirborne = isAirborne,
			AirTime = self.MeleeAirTime,
			LandDipAlpha = landDipAlpha,
			DashAlpha = dashAlpha,
			SwingActive = self.MeleeSwingActive,
			SwingAlpha = swingAlpha,
			ComboIndex = self.MeleeComboIndex,
			HoldComboIndex = self.MeleeHoldComboIndex,
			HoldBlend = holdBlend,
			DuelLocked = duelLocked,
			DuelGuard = duelGuard,
			DuelGuardWeights = {
				Left = self.DuelGuardWeightLeft,
				Top = self.DuelGuardWeightTop,
				Right = self.DuelGuardWeightRight,
			},
			DuelAttackActive = self.DuelAttackActive,
			DuelAttackDir = self.DuelAttackDir,
			DuelAttackHeavy = self.DuelAttackHeavy,
			DuelAttackRiposte = self.DuelAttackRiposte,
			DuelAttackComboStep = self.DuelAttackComboStep,
			DuelAttackAlpha = duelAttackAlpha,
			DuelAttackTailRatio = duelAttackTailRatio,
			DuelChainFromDir = self.DuelChainFromDir,
			DuelChainFromHeavy = self.DuelChainFromHeavy,
			DuelChainFromStep = self.DuelChainFromStep,
			DuelChainWeight = self.DuelChainWeight,
			DuelReactionKind = self.DuelReactionKind,
			DuelReactionAlpha = duelReactionAlpha,
			DuelDodgeDir = self.DuelDodgeDir,
			DuelDodgeAlpha = duelDodgeAlpha,
			DuelDodgeStage = self.DuelDodgeStage,
			Handedness = currentHand :: "Right" | "Left",
			HandSwapAlpha = handSwapAlpha,
		})

		local joints = self.JointsByName
		local rightArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(1)
		local leftArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(-1)
		local legsHealthy = self.InternalState == "ActiveWalk"
			and self.EffectiveLimpSide == "None"
			and not self.HealthLeftBroken
			and not self.HealthRightBroken
			and not self.HealthLeftSevered
			and not self.HealthRightSevered

		-- Native AJU Head LookAt tracks locked Duel opponent cleanly when standing & facing them
		local duelHeadIkActive = false
		if duelLocked and self.DuelLockTarget and self.DuelLockTarget.Parent and self.InternalState == "ActiveWalk" then
			local oppHeadInst = self.DuelLockTarget:FindFirstChild("Head")
			local oppHead = if oppHeadInst and oppHeadInst:IsA("BasePart") and oppHeadInst:GetAttribute("LimbSevered") ~= true
				then oppHeadInst
				else self.DuelLockTarget:FindFirstChild("UpperTorso")
			if oppHead and oppHead:IsA("BasePart") then
				local headIK, headAtt = self:_ensureAjuHeadLookIK()
				if headIK and headAtt then
					headAtt.WorldPosition = oppHead.Position
					headIK.Weight = 0.65
					headIK.Enabled = true
					duelHeadIkActive = true
				end
			end
		elseif self.AjuHeadLookIK and self.AjuHeadLookIK.Enabled then
			self.AjuHeadLookIK.Weight = 0.0
			self.AjuHeadLookIK.Enabled = false
		end

		-- Layered Blender Motion Blending: Layer 1 looped Guard/Idle/Run + Layer 2/3 one-shot Attacks/Reactions/Dodges
		local blenderStanceOk = self:_stepBlenderMeleeStanceLayer(duelLocked, isLeftHanded, planarSpeed)
		local blenderActionPlaying = self.BlenderActiveTrack ~= nil
			and self.BlenderActiveTrack.IsPlaying
			and self.BlenderActiveTrack.Length > 0.01
		local meleeHigherAction = blenderActionPlaying
			or self.MeleeDashActive
			or self.BlenderPendingFreeFlowCombo > 0
			or self.MeleeSwingActive
			or self.DuelAttackActive
			or (not self.IsLocalOwner and self:_hasReplicatedHigherActionTrack(false))
		if blenderActionPlaying or blenderStanceOk then
			local wantActivePhysics = blenderActionPlaying or duelLocked
			self:_setCombatActivePhysics(wantActivePhysics)
			if blenderActionPlaying then
				self:_setBlenderCombatAnimFrozen(inHitStop)
				if duelTimeLost > 0.0 and not inHitStop and self.BlenderActiveTrackOwned then
					local swing = self.BlenderActiveTrack :: AnimationTrack
					swing.TimePosition = math.min(swing.TimePosition + duelTimeLost * self.BlenderActiveSpeed, swing.Length - 0.01)
				end
			end
			local bobCfg = RagdollConfig.WeaponLocomotionBob
			local mProf = bobCfg.Melee
			local loco = self:_stepWeaponLocomotionState(
				dt,
				planarSpeed,
				mProf,
				duelLocked or meleeHigherAction,
				not isAirborne
			)
			if
				bobCfg.Enabled
				and blenderStanceOk
				and not meleeHigherAction
				and not isAirborne
				and handSwapAlpha <= 0.01
				and self.InternalState == "ActiveWalk"
				and (loco.MoveAlpha > 0.004 or math.abs(loco.TurnLagYaw) > 0.002 or math.abs(loco.TurnLagPitch) > 0.002)
			then
				local modeScale = if duelLocked then bobCfg.DuelFootworkScale else 1.0
				local turnNorm, waistLean, waistBank = self:_computeWeaponWaistMotion(
					mProf,
					forwardSpeed,
					rightSpeed,
					loco.MoveAlpha,
					modeScale,
					modeScale
				)
				local waistYaw = (-loco.LateralWave * mProf.WaistStrideYawRad + loco.TurnLagYaw * 0.35) * modeScale
					- self.AlsSmoothedWarpYaw
				self:_applyOverlayOffset(joints.Waist, CFrame.Angles(waistLean, waistYaw, waistBank))

				local handSign = if isLeftHanded then -1.0 else 1.0
				local armSh = if isLeftHanded then joints.LeftShoulder else joints.RightShoulder
				local armWr = if isLeftHanded then joints.LeftWrist else joints.RightWrist
				local armHealthy = if isLeftHanded then not leftArmWounded else not rightArmWounded
				-- Bobbing one arm alone would pull a two-handed grip apart
				if armHealthy and ownDuelWeaponId == nil then
					local bladePitch = (loco.VerticalWave * mProf.BobPitchRad + loco.TurnLagPitch) * modeScale
					local bladeYaw = (loco.LateralWave * mProf.BobYawRad * handSign + loco.TurnLagYaw) * modeScale
					local bladeRoll = (loco.LateralWave * mProf.BobRollRad + turnNorm * mProf.TurnLagRollRad * 0.55)
						* modeScale
					self:_applyOverlayOffset(armSh, CFrame.Angles(bladePitch * 0.65, bladeYaw * 0.60, bladeRoll * 0.55))
					self:_applyOverlayOffset(armWr, CFrame.Angles(bladePitch * 0.45, bladeYaw * 0.45, bladeRoll * 0.50))
				end
			elseif math.abs(self.AlsSmoothedWarpYaw) > 0.003 and blenderStanceOk and not meleeHigherAction and self.InternalState == "ActiveWalk" then
				self:_applyOverlayOffset(joints.Waist, CFrame.Angles(0.0, -self.AlsSmoothedWarpYaw, 0.0))
			end
			if ownDuelWeaponId ~= nil and equippedTool and not leftArmWounded and not rightArmWounded then
				self:_fitTwoHandGrip(equippedTool)
			end
			self:_releaseBulletOnlyJoints()
			return
		elseif self.BlenderCombatPhysicsActive and not self.FinisherActive then
			self:_setCombatActivePhysics(false)
		end

		if pose.SwingActive or self.InternalState == "ActiveWalk" then
			self:_applyOverlayOffset(joints.Root, pose.RootOffset)
			self:_applyOverlayOffset(joints.Waist, pose.WaistOffset)
			if not duelHeadIkActive then
				self:_applyOverlayOffset(joints.Neck, pose.NeckOffset)
			end
		end

		if legsHealthy and pose.LegBlend > 0.02 then
			self:_blendOverlayAbsolute(joints.LeftHip, pose.LeftHip, pose.LegBlend)
			self:_blendOverlayAbsolute(joints.LeftKnee, pose.LeftKnee, pose.LegBlend)
			self:_blendOverlayAbsolute(joints.LeftAnkle, pose.LeftAnkle, pose.LegBlend)
			self:_blendOverlayAbsolute(joints.RightHip, pose.RightHip, pose.LegBlend)
			self:_blendOverlayAbsolute(joints.RightKnee, pose.RightKnee, pose.LegBlend)
			self:_blendOverlayAbsolute(joints.RightAnkle, pose.RightAnkle, pose.LegBlend)
		end

		if isLeftHanded then
			if not leftArmWounded then
				self:_blendOverlayAbsolute(joints.LeftShoulder, pose.LeftShoulder, 1.0)
				self:_blendOverlayAbsolute(joints.LeftElbow, pose.LeftElbow, 1.0)
				self:_blendOverlayAbsolute(joints.LeftWrist, pose.LeftWrist, 1.0)
			end
			if pose.OverrideLeftArm and not rightArmWounded then
				local offAlpha = if pose.SwingActive or isAirborne then 0.94 else 0.72
				self:_blendOverlayAbsolute(joints.RightShoulder, pose.RightShoulder, offAlpha)
				self:_blendOverlayAbsolute(joints.RightElbow, pose.RightElbow, offAlpha)
				self:_blendOverlayAbsolute(joints.RightWrist, pose.RightWrist, offAlpha)
			end
		else
			if not rightArmWounded then
				self:_blendOverlayAbsolute(joints.RightShoulder, pose.RightShoulder, 1.0)
				self:_blendOverlayAbsolute(joints.RightElbow, pose.RightElbow, 1.0)
				self:_blendOverlayAbsolute(joints.RightWrist, pose.RightWrist, 1.0)
			end

			if pose.OverrideLeftArm and not leftArmWounded then
				local leftAlpha = if pose.SwingActive or isAirborne then 0.94 else 0.72
				self:_blendOverlayAbsolute(joints.LeftShoulder, pose.LeftShoulder, leftAlpha)
				self:_blendOverlayAbsolute(joints.LeftElbow, pose.LeftElbow, leftAlpha)
				self:_blendOverlayAbsolute(joints.LeftWrist, pose.LeftWrist, leftAlpha)
			end
		end

		-- Release any joints that stopped being driven on this frame (e.g., legs when starting to walk or left arm after sprint)
		self:_releaseBulletOnlyJoints()
		return
	end

	-- Ensure Duel Head LookAt never stays active if melee is unequipped while switching weapons
	if self.AjuHeadLookIK and self.AjuHeadLookIK.Enabled then
		self.AjuHeadLookIK.Weight = 0.0
		self.AjuHeadLookIK.Enabled = false
	end

	local pitch = self.WeaponAimPitch
	local recoilEnv = 0.0
	if self.WeaponRecoilStrength > 0.005 and self.WeaponRecoilElapsed < self.WeaponRecoilDuration then
		self.WeaponRecoilElapsed += dt
		local t = math.clamp(self.WeaponRecoilElapsed / math.max(self.WeaponRecoilDuration, 0.05), 0.0, 1.0)
		-- Snappy ease-out impulse: crisp initial shot kick without slow ease-in or spring bounce
		local shape = if t < 0.12
			then (1.0 - (1.0 - t / 0.12) ^ 3)
			else ((1.0 - (t - 0.12) / 0.88) ^ 2)
		recoilEnv = shape * self.WeaponRecoilStrength
		if t >= 1.0 then
			self.WeaponRecoilStrength = 0.0
		end
	end

	local isProceduralUpper = self.InternalState == "Stumble"
		or (self.InternalState == "ActiveWalk" and self.IsActiveWalkLimpTuned and self.EffectiveLimpSide ~= "None")

	local joints = self.JointsByName
	local rightArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(1)
	local leftArmWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(-1)
	local upperTorso = self.UpperTorso
	local rootPart = self.RootPart
	local weaponName = equippedTool.Name
	local isShotgun = weaponName == "BlockShotgun"
	local isRifle = weaponName == "FrontierRifle" or weaponName == "HeavySniper"
	local isHeavySniper = weaponName == "HeavySniper"
	local isSmg = weaponName == "BlockSMG"
	local isLongGun = isShotgun or isRifle or isSmg
	local isReloading = equippedTool:GetAttribute(SURVIVAL_ATTR.IsReloading) == true

	local pumpAlpha = 0.0
	local bobCfg = RagdollConfig.WeaponLocomotionBob
	local gunProfile = bobCfg.FirearmsByWeaponId[weaponName] or bobCfg.DefaultFirearm
	local gunRot = gunProfile.Rotational
	local firearmForwardSpeed = -self.SmoothedLocalVel.Z
	local firearmRightSpeed = self.SmoothedLocalVel.X
	local firearmPlanarSpeed = math.sqrt(
		firearmForwardSpeed * firearmForwardSpeed + firearmRightSpeed * firearmRightSpeed
	)
	local firearmGrounded = self:_isCharacterGrounded()
	local loco = self.WeaponLoco

	if holdingFirearm then
		self.WasHoldingFirearm = true
		if self.FirearmDrawElapsed < 2.0 then
			self.FirearmDrawElapsed += dt
		end
		if self.FirearmPumpElapsed < 2.0 then
			self.FirearmPumpElapsed += dt
		end

		local forceCombatStance = isReloading
			or self.FirearmDrawElapsed < 0.32
			or self.FirearmPumpElapsed < 0.62
			or isProceduralUpper
			or isDodgeOrRollKey(self.BlenderActiveClipKey)
		loco = self:_stepWeaponLocomotionState(
			dt,
			firearmPlanarSpeed,
			gunRot,
			forceCombatStance,
			firearmGrounded
		)

		if not isProceduralUpper then
			-- Lower static LowerTorso weight during Tactical Jog so R15 native RunAnim pelvis bounce & hip twist come through
			local idleTrackWeight = 1.0 - (1.0 - bobCfg.JogIdleTrackMinWeight) * loco.JogAlpha
			self:_stepBlenderFirearmStanceLayer(weaponName, idleTrackWeight)
		elseif self.BlenderStanceMode == "Firearm" then
			self:_stopBlenderStanceLayer(0.10)
		end

		if isReloading then
			self.FirearmReloadElapsed += dt
		else
			self.FirearmReloadElapsed = 0.0
		end

		if (not isReloading or leftArmWounded) and isFirearmReloadClipKey(self.BlenderActiveClipKey) then
			self:CancelWeaponReload()
		elseif
			self.IsLocalOwner
			and isReloading
			and not leftArmWounded
			and not isProceduralUpper
			and not isFirearmReloadClipKey(self.BlenderActiveClipKey)
			and not isDodgeOrRollKey(self.BlenderActiveClipKey)
		then
			local rawEff = equippedTool:GetAttribute("ActiveReloadDuration")
			local effDur = if typeof(rawEff) == "number" and rawEff > 0.3
				then rawEff
				else WeaponConfig.ReadFromTool(equippedTool).ReloadTime
			if self.FirearmReloadElapsed < effDur - 0.08 then
				self:TriggerWeaponReload(weaponName, effDur, self.FirearmReloadElapsed)
			end
		end

		if isShotgun and not isReloading and self.FirearmPumpElapsed >= 0.24 and self.FirearmPumpElapsed <= 0.60 then
			local pt = self.FirearmPumpElapsed
			if pt <= 0.36 then
				local u = math.clamp((pt - 0.24) / 0.12, 0.0, 1.0)
				pumpAlpha = 1.0 - (1.0 - u) ^ 3
			elseif pt <= 0.42 then
				pumpAlpha = 1.0
			else
				local u = math.clamp((pt - 0.42) / 0.18, 0.0, 1.0)
				pumpAlpha = (1.0 - u) ^ 3
			end
		end
	end

	local reloadClip = if holdingFirearm then WeaponAnimations.GetFirearmReloadClip(weaponName) else nil
	local observerActionYield = holdingFirearm
		and not self.IsLocalOwner
		and not isProceduralUpper
		and ((isReloading and not leftArmWounded) or self:_hasReplicatedHigherActionTrack(true))
	local inFullBlenderReload = holdingFirearm
		and isReloading
		and not leftArmWounded
		and not isProceduralUpper
		and reloadClip ~= nil
		and self:_isBlenderCombatAnimActive(reloadClip.Key)
	local inBlenderEquipDraw = holdingFirearm
		and self.FirearmDrawElapsed < 0.22
		and not leftArmWounded
		and not rightArmWounded
		and not isProceduralUpper
		and self:_isBlenderCombatAnimActive("Gun_EquipDraw")

	local effectivePitch: number? = if pitch ~= nil
		then pitch
		elseif loco.RemoteAimPitch ~= nil and loco.CombatReadyAlpha > 0.01 then loco.RemoteAimPitch
		else nil

	if (inFullBlenderReload or inBlenderEquipDraw or observerActionYield) and not isDodgeOrRollKey(self.BlenderActiveClipKey) then
		if effectivePitch ~= nil and upperTorso and upperTorso.Parent then
			local cam = Workspace.CurrentCamera
			local lookDir = if self.IsLocalOwner and IS_CLIENT and cam
				then cam.CFrame.LookVector
				elseif rootPart and rootPart.Parent then (rootPart.CFrame.Rotation * CFrame.Angles(effectivePitch, 0.0, 0.0)).LookVector
				else nil
			if lookDir then
				local lHead = upperTorso.CFrame:VectorToObjectSpace(lookDir)
				if lHead.Magnitude > 1e-3 then
					lHead = lHead.Unit
					local hYaw = math.clamp(math.atan2(-lHead.X, -lHead.Z), -0.95, 0.95)
					local horiz = math.max(0.05, math.sqrt(lHead.X * lHead.X + lHead.Z * lHead.Z))
					local hPitch = math.clamp(math.atan2(lHead.Y, horiz), -0.75, 0.75)
					self:_blendOverlayAbsolute(joints.Neck, CFrame.Angles(hPitch, hYaw, 0.0), 0.55)
				end
			end
		end
		self:_releaseBulletOnlyJoints()
		return
	end

	local hasLocomotionOverlay = holdingFirearm
		and bobCfg.Enabled
		and (
			loco.MoveAlpha > 0.004
			or loco.JogAlpha > 0.004
			or loco.CombatReadyAlpha > 0.004
			or math.abs(loco.TurnLagYaw) > 0.002
			or math.abs(loco.TurnLagPitch) > 0.002
		)
	if
		not isProceduralUpper
		and effectivePitch == nil
		and recoilEnv <= 0.004
		and pumpAlpha <= 0.004
		and not hasLocomotionOverlay
	then
		self:_releaseBulletOnlyJoints()
		return
	end

	local aimPitch = effectivePitch or 0.0
	local obsUpperBlend = if self.IsLocalOwner or pitch ~= nil or isProceduralUpper
		then 1.0
		else math.clamp(math.max(loco.MoveAlpha, loco.CombatReadyAlpha, recoilEnv * 2.0, math.abs(loco.TurnLagYaw) * 12.0), 0.0, 1.0)

	-- Compute exact world-space camera look direction AND converged gun-receiver-to-crosshair aim direction
	local headWorldDir: Vector3? = nil
	local armWorldDir: Vector3? = nil
	if self.IsLocalOwner and IS_CLIENT and pitch ~= nil then
		local cam = Workspace.CurrentCamera
		if cam then
			local vp = cam.ViewportSize
			local vpRay = cam:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
			local camDir = if vpRay.Direction.Magnitude > 1e-4 then vpRay.Direction.Unit else cam.CFrame.LookVector
			headWorldDir = camDir

			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.IgnoreWater = true
			local filter: { Instance } = { self.Character }
			local bloodFx = Workspace:FindFirstChild("ClientBloodCubes")
			if bloodFx then
				table.insert(filter, bloodFx)
			end
			local severedDebris = Workspace:FindFirstChild("SeveredLimbDebris")
			if severedDebris then
				table.insert(filter, severedDebris)
			end
			rayParams.FilterDescendantsInstances = filter

			local aimHit = Workspace:Raycast(vpRay.Origin + camDir * 0.35, camDir * 240.0, rayParams)
			local hitDist = if aimHit then math.max(8.0, (aimHit.Position - vpRay.Origin).Magnitude) else 120.0
			local crosshairPoint = vpRay.Origin + camDir * hitDist

			local gunOrigin: Vector3? = nil
			if upperTorso and upperTorso.Parent then
				gunOrigin = upperTorso.CFrame:PointToWorldSpace(
					if isLongGun then Vector3.new(0.46, 0.86, -0.10) else Vector3.new(0.14, 0.96, -0.46)
				)
			elseif joints.RightShoulder and joints.RightShoulder.Constraint.Attachment0 then
				gunOrigin = joints.RightShoulder.Constraint.Attachment0.WorldPosition
			end
			if gunOrigin then
				local toCrosshair = crosshairPoint - gunOrigin
				if toCrosshair.Magnitude > 0.5 then
					armWorldDir = toCrosshair.Unit
				end
			end
		end
	end
	if not headWorldDir and rootPart and rootPart.Parent then
		headWorldDir = (rootPart.CFrame.Rotation * CFrame.Angles(aimPitch, 0.0, 0.0)).LookVector
	end
	if not armWorldDir then
		armWorldDir = headWorldDir
	end

	local headYawLocal, headPitchLocal = 0.0, aimPitch
	local armYawLocal, armPitchLocal = 0.0, aimPitch
	local torsoTiltRoll = 0.0
	if upperTorso and upperTorso.Parent then
		if headWorldDir then
			local lHead = upperTorso.CFrame:VectorToObjectSpace(headWorldDir)
			if lHead.Magnitude > 1e-3 then
				lHead = lHead.Unit
				headYawLocal = math.atan2(-lHead.X, -lHead.Z)
				local horiz = math.max(0.05, math.sqrt(lHead.X * lHead.X + lHead.Z * lHead.Z))
				headPitchLocal = math.atan2(lHead.Y, horiz)
			end
		end
		if armWorldDir then
			local lArm = upperTorso.CFrame:VectorToObjectSpace(armWorldDir)
			if lArm.Magnitude > 1e-3 then
				lArm = lArm.Unit
				armYawLocal = math.atan2(-lArm.X, -lArm.Z)
				local horiz = math.max(0.05, math.sqrt(lArm.X * lArm.X + lArm.Z * lArm.Z))
				armPitchLocal = math.atan2(lArm.Y, horiz)
			end
		end
		local localUp = upperTorso.CFrame:VectorToObjectSpace(Vector3.yAxis)
		torsoTiltRoll = math.atan2(localUp.X, math.max(0.15, localUp.Y))
	end

	local alsCfg = RagdollConfig.AlsLocomotion
	local eqToolForSprint = self.Character:FindFirstChildOfClass("Tool")
	local reloadPendForSprint = if self.IsLocalPlayer and IS_CLIENT and Players.LocalPlayer ~= nil
		then Players.LocalPlayer:GetAttribute("ShdReloadPendingUntil")
		else nil
	local combatBlocksSprint = loco.TriggerActive
		or loco.AdsActive
		or self.FirearmReloadElapsed > 0.0
		or (eqToolForSprint ~= nil and eqToolForSprint:GetAttribute(SURVIVAL_ATTR.IsReloading) == true)
		or (typeof(reloadPendForSprint) == "number" and os.clock() < reloadPendForSprint)
	local isSprintingFirearm = holdingFirearm
		and self.Character:GetAttribute(SURVIVAL_ATTR.IsSprinting) == true
		and not combatBlocksSprint
	local targetSprintAlpha = if isSprintingFirearm and loco.CombatReadyAlpha < 0.5 then (1.0 - loco.CombatReadyAlpha * 2.0) else 0.0
	local sprintRate = if targetSprintAlpha > self.AlsSprintAlpha then 12.0 else 22.0
	self.AlsSprintAlpha += (targetSprintAlpha - self.AlsSprintAlpha) * (1.0 - math.exp(-sprintRate * math.clamp(dt, 0.001, 0.1)))
	if self.AlsSprintAlpha < 0.003 then
		self.AlsSprintAlpha = 0.0
	end
	local sprintAlpha = self.AlsSprintAlpha

	local pelvisToCamYaw = 0.0
	if rootPart and rootPart.Parent and armWorldDir then
		local lRoot = rootPart.CFrame:VectorToObjectSpace(armWorldDir)
		if lRoot.Magnitude > 1e-3 then
			lRoot = lRoot.Unit
			pelvisToCamYaw = math.atan2(-lRoot.X, -lRoot.Z)
		end
	end

	if isProceduralUpper then
		-- Leave Waist free to stumble naturally (only apply firing recoil)
		if recoilEnv > 0.004 then
			self:_applyOverlayOffset(
				joints.Waist,
				CFrame.Angles(0.10 * recoilEnv, 0.12 * recoilEnv, -0.04 * recoilEnv)
			)
		end

		local headPitch = math.clamp(headPitchLocal, -0.82, 0.82) - 0.07 * recoilEnv
		local headYaw = math.clamp(headYawLocal, -1.05, 1.05) - 0.08 * recoilEnv
		local headRoll = math.clamp(-torsoTiltRoll * 0.78, -0.58, 0.58)
		self:_blendOverlayAbsolute(joints.Neck, CFrame.Angles(headPitch, headYaw, headRoll), 1.0)
	else
		-- ActiveWalk: set absolute Waist angle including ALS counter-warp & Idle Aim-Offset share
		local twoHanded = not leftArmWounded
		local stanceActive = self.BlenderStanceMode == "Firearm" or not self.IsLocalOwner
		local stanceWaistYaw = if not twoHanded
			then math.rad(-8.0)
			elseif isShotgun or isRifle then math.rad(if stanceActive then -20.0 else -30.0)
			elseif isSmg then math.rad(if stanceActive then -18.0 else -26.0)
			else math.rad(if stanceActive then -12.0 else -16.0)
		local readyMinScale = bobCfg.HipFireMoveBobScale
			+ (bobCfg.AdsMoveBobScale - bobCfg.HipFireMoveBobScale) * loco.AdsAlpha
		local sprintBobScale = 1.0 + (alsCfg.SprintFirearmBobMult - 1.0) * sprintAlpha
		local bobScale = (1.0 - (1.0 - readyMinScale) * loco.CombatReadyAlpha) * sprintBobScale
		local leanScale = (0.45 + 0.55 * (1.0 - loco.CombatReadyAlpha)) * (1.0 + 0.35 * sprintAlpha)
		local _, waistRunLean, waistBank = self:_computeWeaponWaistMotion(
			gunRot,
			firearmForwardSpeed,
			firearmRightSpeed,
			loco.MoveAlpha,
			leanScale,
			bobScale
		)
		local aimOffsetWaistYaw = math.clamp(pelvisToCamYaw * 0.46, -0.58, 0.58) * (1.0 - sprintAlpha)
		local waistStrideYaw = -loco.LateralWave * gunRot.WaistStrideYawRad * bobScale
			+ gunProfile.JogWaistYawAddRad * loco.JogAlpha
			- self.AlsSmoothedWarpYaw
			+ aimOffsetWaistYaw
		local waistAimAlpha = (if self.WorldLeftArmYieldRemaining > 0.0 and self.WorldOverlayActionKey == "PickUpDrop"
			then (1.0 - math.clamp(self.WorldLeftArmYieldRemaining / 0.14, 0.0, 0.88))
			else 1.0) * obsUpperBlend
		self:_blendOverlayAbsolute(
			joints.Waist,
			CFrame.Angles(
				-0.04 + aimPitch * (0.24 * (1.0 - 0.55 * loco.JogAlpha) * (1.0 - 0.65 * sprintAlpha)) + waistRunLean + 0.10 * recoilEnv,
				stanceWaistYaw + waistStrideYaw + 0.12 * recoilEnv,
				waistBank - 0.04 * recoilEnv
			),
			waistAimAlpha
		)
		local headMaxYaw = if sprintAlpha > 0.25 then 1.12 else 1.00
		local headPitch = math.clamp(headPitchLocal, -0.80, 0.80) - 0.07 * recoilEnv
		local headYaw = math.clamp(headYawLocal, -headMaxYaw, headMaxYaw) - 0.08 * recoilEnv
		local neckAimAlpha = (if self.WorldLeftArmYieldRemaining > 0.0 then 0.32 else 1.0) * obsUpperBlend
		self:_blendOverlayAbsolute(joints.Neck, CFrame.Angles(headPitch, headYaw, 0.0), neckAimAlpha)
	end

	if not rightArmWounded then
		local readyMinScale = bobCfg.HipFireMoveBobScale
			+ (bobCfg.AdsMoveBobScale - bobCfg.HipFireMoveBobScale) * loco.AdsAlpha
		local sprintBobScale = 1.0 + (alsCfg.SprintFirearmBobMult - 1.0) * sprintAlpha
		local bobScale = (1.0 - (1.0 - readyMinScale) * loco.CombatReadyAlpha) * sprintBobScale
		local turnNorm = math.clamp(-loco.TurnLagYaw / math.max(gunRot.TurnLagYawRad, 0.01), -1.0, 1.0)
		local baseShYaw = (math.clamp(armYawLocal, -1.05, 1.05) - 0.05 * recoilEnv) * (1.0 - 0.88 * sprintAlpha)
		local baseShPitch = math.clamp(armPitchLocal, -1.05, 1.05) * (1.0 - 0.72 * sprintAlpha)
		-- Relax vertical camera pitch extremes during Tactical Jog & Sprint so gun stays cradled across chest while Head tracks camera
		local shPitch = baseShPitch * (1.0 - 0.58 * loco.JogAlpha)
			+ gunProfile.JogPitchRad * loco.JogAlpha
			+ alsCfg.SprintFirearmExtraPitchRad * sprintAlpha
			+ loco.VerticalWave * gunRot.BobPitchRad * bobScale
			+ loco.TurnLagPitch
		local shYaw = baseShYaw * (1.0 - 0.35 * loco.JogAlpha)
			+ gunProfile.JogYawRad * loco.JogAlpha
			+ alsCfg.SprintFirearmExtraYawRad * sprintAlpha
			+ loco.LateralWave * gunRot.BobYawRad * bobScale
			+ loco.TurnLagYaw
		local rollScale = if isProceduralUpper then 0.70 else 0.50
		local rollMax = if isProceduralUpper then 0.55 else 0.35
		local shRoll = math.clamp(-torsoTiltRoll * rollScale, -rollMax, rollMax)
			+ 0.05 * recoilEnv
			+ gunProfile.JogRollRad * loco.JogAlpha
			+ (loco.LateralWave * gunRot.BobRollRad + turnNorm * gunRot.TurnLagRollRad * 0.50) * bobScale

		local oneHandReload = isReloading and (leftArmWounded or isProceduralUpper)
		local reloadCantRoll = if oneHandReload then -0.38 else (-0.16 * pumpAlpha)
		local reloadPitchLift = if oneHandReload then 0.22 else (0.07 * pumpAlpha)
		local recoilPitchKick = (if isHeavySniper then 0.30 elseif isShotgun then 0.26 elseif isSmg then 0.14 else 0.22) * recoilEnv

		local twoHandStance = not leftArmWounded and not isProceduralUpper
		if self.ArmIK and upperTorso and upperTorso.Parent then
			-- Exact 6-DOF Dual-Arm IK: place stock in right shoulder pocket & lock both GripAttachments onto the 3D mesh grips
			local handleRot = CFrame.Angles(0.0, shYaw, shRoll + reloadCantRoll)
				* CFrame.Angles(shPitch + recoilPitchKick + reloadPitchLift, 0.0, 0.0)
			local pitchSin = math.sin(shPitch)
			local downTuck = math.max(0.0, -pitchSin)
			local pocketAnchor: Vector3
			local fwdDist: number
			if not twoHandStance then
				pocketAnchor = Vector3.new(0.40, 0.42 + 0.12 * pitchSin, -0.38 - 0.06 * recoilEnv)
				fwdDist = (if isLongGun then 0.92 else 1.08) - 0.10 * downTuck - 0.08 * recoilEnv
			elseif isShotgun or isRifle then
				pocketAnchor = Vector3.new(0.48, 0.38 + 0.16 * pitchSin, -0.06 + 0.06 * recoilEnv)
				fwdDist = (if isHeavySniper then 0.78 else 0.80) - 0.16 * downTuck - 0.10 * recoilEnv - 0.04 * pumpAlpha
			elseif isSmg then
				pocketAnchor = Vector3.new(0.44, 0.36 + 0.16 * pitchSin, -0.08 + 0.04 * recoilEnv)
				fwdDist = 0.76 - 0.16 * downTuck - 0.08 * recoilEnv
			else
				pocketAnchor = Vector3.new(0.14, 0.44 + 0.14 * pitchSin, -0.46 + 0.05 * recoilEnv)
				fwdDist = 1.00 - 0.10 * downTuck - 0.10 * recoilEnv - 0.055 * loco.MoveAlpha
			end

			local torsoScale = math.clamp(upperTorso.Size.Y / 1.6, 0.55, 1.85)
			local bobOffsetInTorso = Vector3.new(
				gunProfile.JogShiftXStuds * loco.JogAlpha + loco.LateralWave * gunProfile.BobLateralStuds * bobScale,
				-(gunProfile.JogDropYStuds * loco.JogAlpha + alsCfg.SprintFirearmExtraDropY * sprintAlpha)
					+ loco.VerticalWave * gunProfile.BobVerticalStuds * bobScale,
				loco.VerticalWave * gunProfile.BobForeAftStuds * bobScale
			)
			fwdDist = math.max(0.48, fwdDist - gunProfile.JogPullInStuds * loco.JogAlpha) * torsoScale
			local desiredHandleInTorso = CFrame.new((pocketAnchor + bobOffsetInTorso) * torsoScale + handleRot.LookVector * fwdDist)
				* handleRot
			local rightGripTargetInTorso = desiredHandleInTorso * equippedTool.Grip
			local rightPole = if isLongGun and twoHandStance
				then Vector3.new(0.58, -0.76, 0.22).Unit
				else Vector3.new(0.56, -0.78, -0.12).Unit

			local rShCF, rElCF, rWrCF, actualRightGripInTorso =
				self.ArmIK:SolveGripInTorso(1, rightGripTargetInTorso, rightPole)
			if rShCF and rElCF and rWrCF then
				self:_blendOverlayAbsolute(joints.RightShoulder, rShCF, obsUpperBlend)
				self:_blendOverlayAbsolute(joints.RightElbow, rElCF, obsUpperBlend)
				self:_blendOverlayAbsolute(joints.RightWrist, rWrCF, obsUpperBlend)

				if twoHandStance and actualRightGripInTorso then
					local actualHandleInTorso = actualRightGripInTorso * equippedTool.Grip:Inverse()
					local leftGripOnHandle: CFrame
					local leftPole: Vector3
					if isShotgun then
						local pumpSlide = math.clamp(pumpAlpha * 0.36, 0.0, 0.38)
						leftGripOnHandle = CFrame.new(-0.02, -0.16, -1.51 + pumpSlide)
							* CFrame.Angles(0.0, math.rad(-8.0), math.rad(72.0))
						leftPole = Vector3.new(-0.34, -0.92, -0.18).Unit
					elseif isRifle then
						leftGripOnHandle = CFrame.new(-0.02, -0.14, -1.48)
							* CFrame.Angles(0.0, math.rad(-8.0), math.rad(72.0))
						leftPole = Vector3.new(-0.34, -0.92, -0.18).Unit
					elseif isSmg then
						leftGripOnHandle = CFrame.new(-0.02, -0.22, -1.41)
							* CFrame.Angles(0.0, math.rad(-10.0), math.rad(8.0))
						leftPole = Vector3.new(-0.36, -0.90, -0.20).Unit
					else
						leftGripOnHandle = CFrame.new(-0.06, -0.25, -0.24)
							* CFrame.Angles(0.0, math.rad(-18.0), math.rad(6.0))
						leftPole = Vector3.new(-0.42, -0.88, -0.20).Unit
					end

					local leftGripTargetInTorso = actualHandleInTorso * leftGripOnHandle
					local leftIkBlend = (1.0 - math.clamp(self.WorldLeftArmYieldRemaining / 0.14, 0.0, 1.0)) * obsUpperBlend
					if leftIkBlend > 0.02 then
						local lShCF, lElCF, lWrCF =
							self.ArmIK:SolveGripInTorso(-1, leftGripTargetInTorso, leftPole)
						if lShCF and lElCF and lWrCF then
							self:_blendOverlayAbsolute(joints.LeftShoulder, lShCF, leftIkBlend)
							self:_blendOverlayAbsolute(joints.LeftElbow, lElCF, leftIkBlend)
							self:_blendOverlayAbsolute(joints.LeftWrist, lWrCF, leftIkBlend)
						end
					end
				end
			end
		else
			local recoilElbowFlex = (if isShotgun then 0.34 elseif isSmg then 0.22 else 0.28) * recoilEnv
			local desiredBarrelCF = CFrame.Angles(0.0, shYaw, shRoll + reloadCantRoll)
				* CFrame.Angles(math.pi * 0.5 + shPitch + recoilPitchKick + reloadPitchLift, 0.0, 0.0)
			local rightShCF = CFrame.Angles(0.0, shYaw + 0.35, shRoll + 0.18)
				* CFrame.Angles(math.pi * 0.5 + shPitch - 0.65, 0.0, 0.0)
			local rightElCF = CFrame.Angles(math.clamp(0.85 + recoilElbowFlex, 0.15, 2.15), 0.0, 0.0)
			local rightWrCF = (rightShCF * rightElCF):Inverse() * desiredBarrelCF
			self:_blendOverlayAbsolute(joints.RightShoulder, rightShCF, obsUpperBlend)
			self:_blendOverlayAbsolute(joints.RightElbow, rightElCF, obsUpperBlend)
			self:_blendOverlayAbsolute(joints.RightWrist, rightWrCF, obsUpperBlend)
		end
	end

	self:_releaseBulletOnlyJoints()
end

end
