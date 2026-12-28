--!strict
--!native

local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local Types = require(script.Parent.Types)
local TraumaHelpers = require(script.Parent.TraumaHelpers)

type InternalState = Types.InternalState
type HitReactionController = Types.HitReactionController
type HitReactionHost = Types.HitReactionHost

local ReactionSteps = {}

local function applySymmetricLegCurl(
	host: HitReactionHost,
	primarySide: number,
	primaryHipX: number,
	primaryHipZ: number,
	primaryKneeX: number,
	secondaryHipX: number,
	secondaryHipZ: number,
	secondaryKneeX: number,
	primaryAlpha: number,
	secondaryAlpha: number
)
	local pPrefix = if primarySide == -1 then "Left" else "Right"
	local sPrefix = if primarySide == -1 then "Right" else "Left"
	host.BlendOverlayAbsolute(pPrefix .. "Hip", CFrame.Angles(primaryHipX, 0.0, primarySide * primaryHipZ), primaryAlpha)
	host.BlendOverlayAbsolute(pPrefix .. "Knee", CFrame.Angles(primaryKneeX, 0.0, 0.0), primaryAlpha)
	host.BlendOverlayAbsolute(sPrefix .. "Hip", CFrame.Angles(secondaryHipX, 0.0, -primarySide * secondaryHipZ), secondaryAlpha)
	host.BlendOverlayAbsolute(sPrefix .. "Knee", CFrame.Angles(secondaryKneeX, 0.0, 0.0), secondaryAlpha)
end

function ReactionSteps.pickClutchArms(self: HitReactionController, woundLimb: string): (number, number)
	local holdingTool = self.Character:FindFirstChildOfClass("Tool") ~= nil
	local leftAvail = not self.LeftArmWounded
	local rightAvail = (not self.RightArmWounded) and (not holdingTool)

	if not leftAvail and not rightAvail then
		return 0, 0
	end

	if woundLimb == "Head" then
		if leftAvail and rightAvail then
			return -1, 1
		end
		return (if leftAvail then -1 else 1), 0
	end

	local hitArmSide = TraumaHelpers.getArmWoundSide(woundLimb)
	if hitArmSide == -1 then
		return (if rightAvail then 1 else 0), 0
	elseif hitArmSide == 1 then
		return (if leftAvail then -1 else 0), 0
	end

	local preferred = if self.ActiveWoundOffset.X > 0.06 then 1 else -1
	local primary = 0
	local secondary = 0

	if preferred == -1 then
		if leftAvail then
			primary = -1
			if rightAvail then
				secondary = 1
			end
		elseif rightAvail then
			primary = 1
		end
	else
		if rightAvail then
			primary = 1
			if leftAvail then
				secondary = -1
			end
		elseif leftAvail then
			primary = -1
		end
	end

	local state = self.Host.GetInternalState()
	local wantsTwoHands = (self.VitalityRatio <= 0.55)
		or self.IsAgonyCurling
		or (state == "FullRagdoll" and TraumaHelpers.getLegWoundSide(woundLimb) ~= 0)
	if not wantsTwoHands then
		secondary = 0
	end

	return primary, secondary
end

function ReactionSteps.applyArmReach(
	self: HitReactionController,
	sideSign: number,
	woundPart: BasePart,
	woundLimb: string,
	alpha: number,
	shiver: number
): boolean
	if sideSign == 0 or alpha <= 0.01 then
		return false
	end
	if self:IsArmWounded(sideSign) then
		return false
	end
	local armIK = self.Host.GetArmIK()
	if not armIK then
		return false
	end

	local targetPart = woundPart
	local targetLimb = woundLimb
	local rawOffset = self.ActiveWoundOffset
	local rawNormal = self.ActiveWoundNormal

	-- If the original wound limb was severed off, clutch the parent torso/stump area instead of empty space
	if woundPart:GetAttribute("LimbSevered") == true then
		local armSide = TraumaHelpers.getArmWoundSide(woundLimb)
		local upperTorso = self.Host.GetUpperTorso()
		if upperTorso and upperTorso.Parent then
			targetPart = upperTorso
			targetLimb = "UpperTorso"
			if armSide ~= 0 then
				rawOffset = Vector3.new(armSide * 0.78, 0.35, -0.25)
				rawNormal = Vector3.new(armSide * 0.5, 0.0, -0.86).Unit
			else
				rawOffset = Vector3.new(0.0, 0.25, -0.35)
				rawNormal = Vector3.new(0.0, 0.0, -1.0)
			end
		else
			return false
		end
	end

	local reachOffset, reachNormal = TraumaHelpers.resolveReachableWoundOffset(
		targetLimb,
		rawOffset,
		rawNormal,
		sideSign
	)
	local shCF, elCF, wrCF = armIK:SolveReach(sideSign, targetPart, reachOffset, reachNormal, shiver)
	if not shCF or not elCF or not wrCF then
		return false
	end

	local prefix = if sideSign == -1 then "Left" else "Right"
	self.Host.BlendOverlayAbsolute(prefix .. "Shoulder", shCF, alpha)
	self.Host.BlendOverlayAbsolute(prefix .. "Elbow", elCF, alpha)
	self.Host.BlendOverlayAbsolute(prefix .. "Wrist", wrCF, alpha)
	return true
end

function ReactionSteps.stepMortalCollapse(self: HitReactionController, dt: number): boolean
	local isDeadNow = self.IsDead or self.Character:GetAttribute(LimbConfig.IsDeadAttribute) == true
	if not self.IsMortallyDying and not isDeadNow then
		return false
	end

	self.GroundTorquesModified = true
	self.WoundClutchBlend = 0.0
	self.ClutchPrimarySide = 0
	self.ClutchSecondarySide = 0

	if isDeadNow then
		self.Host.HoldCurrentDeadPose(0.0)
		return true
	end

	self.MortalFadeElapsed += dt
	local duration = math.max(LimbConfig.MortalCollapseDuration, 0.5)
	local progress = math.clamp(self.MortalFadeElapsed / duration, 0.0, 1.0)
	local remain = math.exp(-3.2 * progress) * (1.0 - TraumaHelpers.quintic01((progress - 0.72) / 0.28))
	self.Host.HoldCurrentDeadPose(remain)
	return true
end

function ReactionSteps.stepGroundAgonyOrWrithe(self: HitReactionController, dt: number, state: InternalState): boolean
	if TraumaHelpers.isBeingCarriedOrTreated(self.Character) then
		self.WoundClutchBlend = 0.0
		return false
	end
	if state ~= "FullRagdoll" then
		if self.GroundTorquesModified then
			self.GroundTorquesModified = false
		end
		return false
	end

	local woundLimb = self.ActiveWoundLimb
	local legSide = TraumaHelpers.getLegWoundSide(woundLimb)
	local isHeadClutch = (woundLimb == "Head") and (self.IsBleeding or self.HeadshotForcedGround)
	local torsoRef = self.Host.GetUpperTorso() or self.Host.GetRootPart()
	local isActuallyDown = not torsoRef or not torsoRef.Parent or torsoRef.CFrame.UpVector.Y <= 0.65
	local isLegWrithe = (legSide ~= 0) and self.IsBleeding and isActuallyDown
	local isAgony = self.IsAgonyCurling

	if not isAgony and not isLegWrithe and not isHeadClutch then
		if self.GroundTorquesModified then
			self.GroundTorquesModified = false
			self.Host.RestoreDefaultJointTuning(nil)
		end
		self.WoundClutchBlend = math.max(0.0, self.WoundClutchBlend - dt * 5.0)
		return false
	end

	local t = self.Clock
	local shiver = math.sin(t * 20.0) * 0.022
	local pulse = 0.5 + 0.5 * math.sin(t * 3.8)
	self.WoundClutchBlend = math.min(1.0, self.WoundClutchBlend + dt * 5.5)

	local muscleScale = if isAgony
		then math.clamp(0.32 + 0.68 * (self.VitalityRatio / math.max(LimbConfig.CriticalCurlThresholdRatio, 0.05)), 0.32, 1.0)
		else math.clamp(0.55 + 0.45 * self.VitalityRatio, 0.55, 1.0)

	self.GroundTorquesModified = true
	if isAgony or isLegWrithe then
		self.Host.WriteGroupTuning("Core", nil, false, 36.0 + 62.0 * muscleScale, 10000, 26.0 + 48.0 * muscleScale, 12.0 + 14.0 * muscleScale, 10000, 350)
	end
	self.Host.WriteGroupTuning("UpperLimbs", nil, false, 32.0 + 72.0 * muscleScale, 6000, 24.0 + 54.0 * muscleScale, 8.0 + 10.0 * muscleScale, 6000, 200)

	if self.LeftArmWounded then
		local isKin, mT, mF, aS, aD, lS, lD = TraumaHelpers.computeArmWoundTuning(self.LeftArmStrength)
		self.Host.WriteGroupTuning("UpperLimbs", -1, isKin, mT, mF, aS, aD, lS, lD)
	end
	if self.RightArmWounded then
		local isKin, mT, mF, aS, aD, lS, lD = TraumaHelpers.computeArmWoundTuning(self.RightArmStrength)
		self.Host.WriteGroupTuning("UpperLimbs", 1, isKin, mT, mF, aS, aD, lS, lD)
	end

	if isAgony then
		local curlPitch = -(0.56 + 0.16 * pulse)
		local headShake = math.sin(t * 5.2) * 0.18 + shiver
		self.Host.BlendOverlayAbsolute("Waist", CFrame.Angles(curlPitch, math.sin(t * 2.4) * 0.14, shiver * 0.5), 0.85)
		self.Host.BlendOverlayAbsolute("Neck", CFrame.Angles(-0.36 - 0.10 * pulse, headShake, shiver), 0.85)

		self.Host.WriteGroupTuning("LowerLimbs", nil, false, 28.0 + 46.0 * muscleScale, 8000, 20.0 + 36.0 * muscleScale, 10.0 + 10.0 * muscleScale, 8000, 260)
		local primaryLeg = if legSide ~= 0 then legSide else -1
		local kick = math.sin(t * 4.4) * 0.16
		applySymmetricLegCurl(
			self.Host,
			primaryLeg,
			1.12 + 0.12 * pulse,
			0.14,
			-1.62 - 0.10 * pulse,
			0.68 + kick,
			0.18,
			-1.12 - kick * 0.8,
			0.82,
			0.72
		)
	elseif isLegWrithe then
		self.Host.WriteGroupTuning("LowerLimbs", nil, false, 28.0 + 48.0 * muscleScale, 8000, 20.0 + 38.0 * muscleScale, 10.0 + 10.0 * muscleScale, 8000, 260)
		self.Host.BlendOverlayAbsolute("Waist", CFrame.Angles(-0.34 - 0.08 * pulse, legSide * 0.16, 0.0), 0.72)
		self.Host.BlendOverlayAbsolute("Neck", CFrame.Angles(-0.24, -legSide * 0.18 + shiver, 0.0), 0.70)
		local kick = math.sin(t * 4.8) * 0.22
		applySymmetricLegCurl(
			self.Host,
			legSide,
			1.18 + 0.10 * pulse,
			0.12,
			-1.65,
			0.32 + kick,
			0.14,
			-0.68 - kick * 0.6,
			0.84,
			0.55
		)
	end

	if woundLimb then
		local woundInst = self.Character:FindFirstChild(woundLimb)
		if woundInst and woundInst:IsA("BasePart") then
			local pSide, sSide = self:_pickClutchArms(woundLimb)
			self.ClutchPrimarySide = pSide
			self.ClutchSecondarySide = sSide
			self:_applyArmReach(pSide, woundInst, woundLimb, self.WoundClutchBlend * 0.90, shiver)
			if sSide ~= 0 then
				self:_applyArmReach(sSide, woundInst, woundLimb, self.WoundClutchBlend * 0.82, -shiver)
			end
		end
	end

	return true
end

function ReactionSteps.stepImpactRecoil(self: HitReactionController, dt: number, state: InternalState): boolean
	if self.ImpactTimer <= 0.0 then
		return false
	end
	self.ImpactTimer = math.max(0.0, self.ImpactTimer - dt)

	if state == "FullRagdoll" or self.Host.IsCrawling() then
		return false
	end

	local normT = 1.0 - (self.ImpactTimer / math.max(self.ImpactDuration, 0.05))
	local env = if normT < 0.25
		then TraumaHelpers.quintic01(normT / 0.25)
		else (1.0 - TraumaHelpers.quintic01((normT - 0.25) / 0.75))
	if env <= 0.01 then
		return false
	end

	local dir = self.ImpactLocalDir
	local yawTwist = math.clamp(-dir.X * 0.34, -0.34, 0.34) * env
	local rollTilt = math.clamp(-dir.X * 0.22, -0.22, 0.22) * env
	local pitchSnap = if self.ImpactHitBack then -0.32 * env else 0.28 * env

	if self.ImpactRegion == "Torso" then
		self.Host.ApplyOverlayOffset("Waist", CFrame.Angles(pitchSnap, yawTwist, rollTilt))
		self.Host.ApplyOverlayOffset("Neck", CFrame.Angles(-pitchSnap * 0.85, -yawTwist * 0.45, -rollTilt * 0.5))
		if not self.LeftArmWounded then
			self.Host.ApplyOverlayOffset("LeftShoulder", CFrame.Angles(0.24 * env, 0.0, -0.22 * env))
		end
		if not self.RightArmWounded and self.Character:FindFirstChildOfClass("Tool") == nil then
			self.Host.ApplyOverlayOffset("RightShoulder", CFrame.Angles(0.24 * env, 0.0, 0.22 * env))
		end
	elseif self.ImpactRegion == "Arm" then
		self.Host.ApplyOverlayOffset("Waist", CFrame.Angles(pitchSnap * 0.45, -self.ImpactSideSign * 0.28 * env, rollTilt * 0.6))
		self.Host.ApplyOverlayOffset("Neck", CFrame.Angles(-0.14 * env, self.ImpactSideSign * 0.22 * env, 0.0))
	elseif self.ImpactRegion == "Leg" then
		self.Host.ApplyOverlayOffset("Waist", CFrame.Angles(-0.22 * env, -self.ImpactSideSign * 0.16 * env, -self.ImpactSideSign * 0.18 * env))
		self.Host.ApplyOverlayOffset("Neck", CFrame.Angles(-0.18 * env, 0.0, self.ImpactSideSign * 0.10 * env))
	end

	return true
end

function ReactionSteps.stepStandingWoundClutch(self: HitReactionController, dt: number, state: InternalState): boolean
	local woundLimb = self.ActiveWoundLimb
	local inActiveMeleeCombat = TraumaHelpers.isHoldingMeleeTool(self.Character)
		and (state == "ActiveWalk" or self.Character:GetAttribute("SurvivalDuelLockedOn") == true)
	local inFloorGetup = state == "Recovering"
		and self.Host.IsRecoveringFromRagdoll()
		and self.Host.GetRecoveryAlpha() < 0.84
	local painUntil = self.Character:GetAttribute("SurvivalPainStumbleUntil")
	local inPainStumble = typeof(painUntil) == "number" and Workspace:GetServerTimeNow() < painUntil
	local isShotNpcWounded = self.Character:GetAttribute("IsInjuryNPC") == true
		and (self.IsBleeding or self.VitalityRatio < 0.96 or inPainStumble)
	local canClutch = (self.IsBleeding or inPainStumble or isShotNpcWounded)
		and (not inActiveMeleeCombat or inPainStumble)
		and not inFloorGetup
		and not self.IsMortallyDying
		and not self.IsAgonyCurling
		and not self.Host.IsCrawling()
		and state ~= "FullRagdoll"
		and woundLimb ~= nil
		and TraumaHelpers.getLegWoundSide(woundLimb) == 0

	if not canClutch then
		self.WoundClutchBlend = math.max(0.0, self.WoundClutchBlend - dt * 5.0)
		if self.WoundClutchBlend <= 0.01 then
			self.WoundClutchBlend = 0.0
			self.ClutchPrimarySide = 0
			self.ClutchSecondarySide = 0
		end
		return false
	end

	self.WoundClutchBlend = math.min(1.0, self.WoundClutchBlend + dt * 4.5)
	local woundName = woundLimb :: string
	local woundInst = self.Character:FindFirstChild(woundName)
	if not woundInst or not woundInst:IsA("BasePart") then
		return false
	end

	local pSide, sSide = self:_pickClutchArms(woundName)
	if state == "Recovering" and self.Host.IsRecoveringFromRagdoll() then
		local isFloorPhase, faceUp, propSide, floorBraceBlend = self.Host.GetWakeupFloorBraceInfo()
		if isFloorPhase and floorBraceBlend > 0.05 then
			if faceUp then
				if pSide == propSide then
					pSide = sSide
					sSide = 0
				elseif sSide == propSide then
					sSide = 0
				end
			else
				return false
			end
		end
	end

	self.ClutchPrimarySide = pSide
	self.ClutchSecondarySide = sSide
	if pSide == 0 and sSide == 0 then
		return false
	end

	local weakness = 1.0 - math.clamp(self.VitalityRatio, 0.0, 1.0)
	local shiver = math.sin(self.Clock * 19.0) * (0.014 + 0.016 * weakness)
	local blend = self.WoundClutchBlend

	if state ~= "Recovering" then
		local hunchPitch = -(0.10 + 0.16 * weakness) * blend
		self.Host.ApplyOverlayOffset("Waist", CFrame.Angles(hunchPitch, 0.0, 0.0))
		if self.Host.GetWeaponAimPitch() == nil then
			self.Host.ApplyOverlayOffset("Neck", CFrame.Angles(-(0.08 + 0.12 * weakness) * blend, 0.0, shiver * 0.6))
		end
	end

	local applied = false
	if pSide ~= 0 then
		applied = self:_applyArmReach(pSide, woundInst, woundName, blend * 0.92, shiver) or applied
	end
	if sSide ~= 0 then
		applied = self:_applyArmReach(sSide, woundInst, woundName, blend * 0.76, -shiver) or applied
	end
	return applied
end

function ReactionSteps.stepGazeLookAt(self: HitReactionController, dt: number, state: InternalState): boolean
	local cfg = RagdollConfig.Euphoria
	if self.GazeThreatTimer > 0.0 then
		self.GazeThreatTimer = math.max(0.0, self.GazeThreatTimer - dt)
		if self.GazeThreatTimer <= 0.0 then
			self.GazeThreatWorldPos = nil
		end
	end

	local blocked = self.IsMortallyDying
		or self.IsAgonyCurling
		or state == "FullRagdoll"
		or (state == "Recovering" and self.Host.IsRecoveringFromRagdoll() and self.Host.GetRecoveryAlpha() < 0.84)
		or (self.ActiveWoundLimb == "Head" and self.IsBleeding)

	local targetPos: Vector3? = nil
	local weight = 0.0
	local isThreatGaze = false

	if not blocked then
		local wallActive, wallPos, wallBlend = self.Host.GetWallBraceTarget()
		if self.GazeThreatTimer > 0.0 and self.GazeThreatWorldPos ~= nil then
			targetPos = self.GazeThreatWorldPos
			weight = math.clamp(self.GazeThreatTimer / 0.55, 0.0, 1.0)
			isThreatGaze = true
		elseif wallActive and wallBlend > 0.25 then
			targetPos = wallPos
			weight = wallBlend * 0.62
		elseif self.IsBleeding and self.ActiveWoundLimb ~= nil and self.WoundClutchBlend > 0.35 and state ~= "Recovering" then
			local woundInst = self.Character:FindFirstChild(self.ActiveWoundLimb)
			if woundInst and woundInst:IsA("BasePart") then
				targetPos = woundInst.Position
				weight = self.WoundClutchBlend * 0.42
			end
		end

		if self.Host.GetWeaponAimPitch() ~= nil then
			weight = 0.0
		end
	end

	local desiredYaw = 0.0
	local desiredPitch = 0.0
	local refPart = self.Host.GetUpperTorso() or self.Host.GetRootPart()
	if targetPos and weight > 0.01 and refPart and refPart.Parent then
		local eyePos = refPart.Position + refPart.CFrame.UpVector * 1.15
		local localToTarget = refPart.CFrame:VectorToObjectSpace(targetPos - eyePos)
		if localToTarget.Magnitude > 0.15 then
			local rawYaw: number
			if localToTarget.Z > 0.20 then
				local shoulderSign = if localToTarget.X >= 0.0 then -1.0 else 1.0
				rawYaw = shoulderSign * cfg.GazeMaxYawRad
			else
				rawYaw = math.clamp(math.atan2(-localToTarget.X, -localToTarget.Z), -cfg.GazeMaxYawRad, cfg.GazeMaxYawRad)
			end
			local horizDist = math.max(0.25, math.sqrt(localToTarget.X * localToTarget.X + localToTarget.Z * localToTarget.Z))
			local rawPitch = math.clamp(math.atan2(localToTarget.Y, horizDist), -cfg.GazeMaxPitchRad, cfg.GazeMaxPitchRad)
			desiredYaw = rawYaw * weight
			desiredPitch = rawPitch * weight
		end
	end

	local hadGaze = math.abs(self.GazeSmoothedYaw) > 0.004 or math.abs(self.GazeSmoothedPitch) > 0.004
	local alpha = 1.0 - math.exp(-cfg.GazeSmoothRate * dt)
	self.GazeSmoothedYaw += (desiredYaw - self.GazeSmoothedYaw) * alpha
	self.GazeSmoothedPitch += (desiredPitch - self.GazeSmoothedPitch) * alpha

	if math.abs(self.GazeSmoothedYaw) > 0.004 or math.abs(self.GazeSmoothedPitch) > 0.004 then
		self.Host.ApplyOverlayOffset("Neck", CFrame.Angles(self.GazeSmoothedPitch, self.GazeSmoothedYaw, 0.0))
		if isThreatGaze and state ~= "Recovering" then
			self.Host.ApplyOverlayOffset("Waist", CFrame.Angles(0.0, self.GazeSmoothedYaw * 0.18, 0.0))
		end
		return true
	elseif hadGaze then
		self.GazeSmoothedYaw = 0.0
		self.GazeSmoothedPitch = 0.0
		self.Host.ReleaseUnusedOverlays()
	end
	return false
end

return ReactionSteps
