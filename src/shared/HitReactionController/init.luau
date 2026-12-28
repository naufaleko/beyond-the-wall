--!strict
--!native

local Shared = script.Parent
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local Types = require(script.Types)
local TraumaHelpers = require(script.TraumaHelpers)
local ReactionSteps = require(script.ReactionSteps)

export type BulletImpactPayload = Types.BulletImpactPayload
export type StumbleModifiers = Types.StumbleModifiers
export type HitReactionHost = Types.HitReactionHost
export type HitReactionControllerImpl = Types.HitReactionControllerImpl
export type HitReactionController = Types.HitReactionController

type RagdollMode = Types.RagdollMode
type InternalState = Types.InternalState

local HitReactionController = {} :: HitReactionControllerImpl
HitReactionController.__index = HitReactionController

local controllersByCharacter: { [Model]: HitReactionController } = {}

function HitReactionController.new(host: HitReactionHost): HitReactionController
	return setmetatable({
		Host = host,
		Character = host.Character,
		IsLocalOwner = host.IsLocalOwner,
		Connections = {},
		TrackedArmParts = {},
		Initialized = false,
		IsDestroyed = false,
		Clock = 0.0,

		VitalityRatio = 1.0,
		IsBleeding = false,
		IsAgonyCurling = false,
		IsMortallyDying = false,
		IsDead = false,
		ActiveWoundLimb = nil,
		ActiveWoundOffset = Vector3.zero,
		ActiveWoundNormal = Vector3.new(0.0, 0.0, -1.0),

		LeftArmWounded = false,
		RightArmWounded = false,
		LeftArmStrength = 1.0,
		RightArmStrength = 1.0,

		TorsoShieldTimer = 0.0,
		ImpactTimer = 0.0,
		ImpactDuration = 0.24,
		ImpactLocalDir = Vector3.new(0.0, 0.0, 1.0),
		ImpactRegion = "Torso",
		ImpactSideSign = 0,
		ImpactHitBack = false,

		WoundClutchBlend = 0.0,
		ClutchPrimarySide = 0,
		ClutchSecondarySide = 0,
		MortalFadeElapsed = 0.0,
		GroundTorquesModified = false,
		HeadshotForcedGround = false,

		GazeThreatTimer = 0.0,
		GazeThreatWorldPos = nil,
		GazeSmoothedYaw = 0.0,
		GazeSmoothedPitch = 0.0,
	}, HitReactionController)
end

function HitReactionController.TriggerForCharacter(
	character: Model,
	limbName: string,
	bulletDir: Vector3,
	hitPos: Vector3,
	shooterPos: Vector3?,
	impactPayload: BulletImpactPayload?
)
	local ctrl = controllersByCharacter[character]
	if ctrl and not ctrl.IsDestroyed and ctrl.Initialized then
		ctrl:TriggerBulletHit(limbName, bulletDir, hitPos, shooterPos, impactPayload)
	end
end

function HitReactionController.TriggerStumbleImpulse(character: Model, worldPush: Vector3, strength: number)
	local ctrl = controllersByCharacter[character]
	if ctrl and not ctrl.IsDestroyed and ctrl.Initialized then
		ctrl.Host.AddStumbleImpulse(worldPush, strength)
	end
end

function HitReactionController:Initialize()
	if self.IsDestroyed or self.Initialized then
		return
	end
	self.Initialized = true
	controllersByCharacter[self.Character] = self
	self:_bindListeners()
	self:_refreshArmInjuryState()
	self:_syncTraumaFromAttributes()
end

function HitReactionController:Destroy()
	if self.IsDestroyed then
		return
	end
	self.IsDestroyed = true
	self.Initialized = false
	if controllersByCharacter[self.Character] == self then
		controllersByCharacter[self.Character] = nil
	end
	for _, conn in self.Connections do
		conn:Disconnect()
	end
	table.clear(self.Connections)
	table.clear(self.TrackedArmParts)
end

function HitReactionController:_bindListeners()
	local char = self.Character
	local traumaAttrs = {
		LimbConfig.VitalityRatioAttribute,
		LimbConfig.IsBleedingAttribute,
		LimbConfig.IsAgonyCurlAttribute,
		LimbConfig.IsMortallyDyingAttribute,
		LimbConfig.IsDeadAttribute,
		LimbConfig.WoundLimbAttribute,
		LimbConfig.WoundOffsetAttribute,
		LimbConfig.WoundNormalAttribute,
	}
	for _, attrName in traumaAttrs do
		table.insert(
			self.Connections,
			char:GetAttributeChangedSignal(attrName):Connect(function()
				if not self.IsDestroyed then
					self:_syncTraumaFromAttributes()
				end
			end)
		)
	end

	table.insert(
		self.Connections,
		char:GetAttributeChangedSignal("SurvivalMeleeHand"):Connect(function()
			if not self.IsDestroyed then
				self:_refreshArmInjuryState()
			end
		end)
	)
	for partName in LimbConfig.ArmNameSet do
		local part = char:FindFirstChild(partName)
		if part and part:IsA("BasePart") and not self.TrackedArmParts[part] then
			self.TrackedArmParts[part] = true
			table.insert(
				self.Connections,
				part:GetAttributeChangedSignal("LimbHealth"):Connect(function()
					if not self.IsDestroyed then
						self:_refreshArmInjuryState()
					end
				end)
			)
		end
	end
end

function HitReactionController:_syncTraumaFromAttributes()
	local char = self.Character
	local vitAttr = char:GetAttribute(LimbConfig.VitalityRatioAttribute)
	local bleedAttr = char:GetAttribute(LimbConfig.IsBleedingAttribute)
	local curlAttr = char:GetAttribute(LimbConfig.IsAgonyCurlAttribute)
	local dyingAttr = char:GetAttribute(LimbConfig.IsMortallyDyingAttribute)
	local deadAttr = char:GetAttribute(LimbConfig.IsDeadAttribute)
	local woundLimbAttr = char:GetAttribute(LimbConfig.WoundLimbAttribute)
	local woundOffsetAttr = char:GetAttribute(LimbConfig.WoundOffsetAttribute)
	local woundNormalAttr = char:GetAttribute(LimbConfig.WoundNormalAttribute)

	local prevBleed = self.IsBleeding
	local prevCurl = self.IsAgonyCurling
	local prevDying = self.IsMortallyDying
	local prevDead = self.IsDead

	self.VitalityRatio = if typeof(vitAttr) == "number" then math.clamp(vitAttr, 0.0, 1.0) else 1.0
	self.IsBleeding = bleedAttr == true
	self.IsAgonyCurling = curlAttr == true
	self.IsDead = deadAttr == true
	self.IsMortallyDying = dyingAttr == true or self.IsDead

	self.ActiveWoundLimb = if typeof(woundLimbAttr) == "string" and woundLimbAttr ~= "" then woundLimbAttr else nil
	self.ActiveWoundOffset = if typeof(woundOffsetAttr) == "Vector3" and TraumaHelpers.isFiniteVector(woundOffsetAttr)
		then woundOffsetAttr
		else Vector3.zero
	self.ActiveWoundNormal = if typeof(woundNormalAttr) == "Vector3"
			and TraumaHelpers.isFiniteVector(woundNormalAttr)
			and woundNormalAttr.Magnitude > 0.05
		then woundNormalAttr.Unit
		else Vector3.new(0.0, 0.0, -1.0)

	if self.IsMortallyDying and not prevDying then
		self.MortalFadeElapsed = 0.0
	elseif not self.IsMortallyDying then
		self.MortalFadeElapsed = 0.0
	end

	-- Full cleanup when healed via Reset All HP (never disrupt an in-progress floor getup recovery)
	if not self.IsBleeding and prevBleed then
		self.WoundClutchBlend = 0.0
		self.ClutchPrimarySide = 0
		self.ClutchSecondarySide = 0
		self.TorsoShieldTimer = 0.0
		self.ImpactTimer = 0.0
		self.HeadshotForcedGround = false
		self.GazeThreatTimer = 0.0
		self.GazeThreatWorldPos = nil
		local curState = self.Host.GetInternalState()
		if self.GroundTorquesModified then
			self.GroundTorquesModified = false
			if curState ~= "Recovering" then
				self.Host.RestoreDefaultJointTuning(nil)
			end
		end
		if curState ~= "Recovering" then
			self.Host.ReleaseUnusedOverlays()
		end
	end

	if prevBleed ~= self.IsBleeding or prevCurl ~= self.IsAgonyCurling or prevDying ~= self.IsMortallyDying or prevDead ~= self.IsDead then
		self.Host.NotifyStatusChanged()
	end
end

function HitReactionController:_refreshArmInjuryState()
	local leftWorst = TraumaHelpers.computeWorstArmRatio(self.Character, LimbConfig.LeftArmNames)
	local rightWorst = TraumaHelpers.computeWorstArmRatio(self.Character, LimbConfig.RightArmNames)
	local holdingMelee = TraumaHelpers.isHoldingMeleeTool(self.Character)
	local usingLeftHand = self.Character:GetAttribute("SurvivalMeleeHand") == "Left"

	local prevLeft = self.LeftArmWounded
	local prevRight = self.RightArmWounded
	if holdingMelee and usingLeftHand then
		self.LeftArmWounded = leftWorst <= 0.15
		self.RightArmWounded = rightWorst < 0.35
	elseif holdingMelee then
		self.LeftArmWounded = leftWorst < 0.35
		self.RightArmWounded = rightWorst <= 0.15
	else
		self.LeftArmWounded = leftWorst < 0.35
		self.RightArmWounded = rightWorst < 0.35
	end
	self.LeftArmStrength = if self.LeftArmWounded then leftWorst else 1.0
	self.RightArmStrength = if self.RightArmWounded then rightWorst else 1.0

	local state = self.Host.GetInternalState()
	if state ~= "FullRagdoll" and state ~= "Recovering" and not self.Host.IsCrawling() then
		local function syncArmTuning(sideSign: number, wounded: boolean, prevWounded: boolean, strength: number)
			if wounded then
				local isKin, mT, mF, aS, aD, lS, lD = TraumaHelpers.computeArmWoundTuning(strength)
				self.Host.WriteGroupTuning("UpperLimbs", sideSign, isKin, mT, mF, aS, aD, lS, lD)
				if not prevWounded then
					self.Host.ResetArmTransforms(sideSign)
				end
			elseif prevWounded then
				self.Host.RestoreDefaultJointTuning("UpperLimbs")
				self.Host.ResetArmTransforms(sideSign)
			end
		end
		syncArmTuning(-1, self.LeftArmWounded, prevLeft, self.LeftArmStrength)
		syncArmTuning(1, self.RightArmWounded, prevRight, self.RightArmStrength)
	end
end

function HitReactionController:GetArmJointOverride(
	constraintName: string
): (boolean?, number?, number?, number?, number?, number?, number?)
	local armSide = TraumaHelpers.resolveArmJointSide(constraintName)
	if armSide == -1 and self.LeftArmWounded then
		return TraumaHelpers.computeArmWoundTuning(self.LeftArmStrength)
	elseif armSide == 1 and self.RightArmWounded then
		return TraumaHelpers.computeArmWoundTuning(self.RightArmStrength)
	end
	return nil, nil, nil, nil, nil, nil, nil
end

function HitReactionController:IsArmWounded(sideSign: number): boolean
	if sideSign == -1 then
		return self.LeftArmWounded
	elseif sideSign == 1 then
		return self.RightArmWounded
	end
	return false
end

function HitReactionController:RefreshArmInjuryState()
	if not self.IsDestroyed and self.Initialized then
		self:_refreshArmInjuryState()
	end
end

function HitReactionController:GetBusyArms(): (boolean, boolean)
	local holdingTool = self.Character:FindFirstChildOfClass("Tool") ~= nil
	local clutching = self.IsBleeding and self.WoundClutchBlend > 0.20
	local leftBusy = self.LeftArmWounded
		or (clutching and (self.ClutchPrimarySide == -1 or self.ClutchSecondarySide == -1))
	local rightBusy = holdingTool
		or self.RightArmWounded
		or (clutching and (self.ClutchPrimarySide == 1 or self.ClutchSecondarySide == 1))
	return leftBusy, rightBusy
end

function HitReactionController:IsSuppressedForCatchFall(): boolean
	return self.IsDead
		or self.IsMortallyDying
		or self.IsAgonyCurling
		or TraumaHelpers.isBeingCarriedOrTreated(self.Character)
		or (self.ActiveWoundLimb == "Head" and (self.IsBleeding or self.HeadshotForcedGround))
end

function HitReactionController:ShouldShieldStandingStability(
	internalState: InternalState,
	leftLegStrength: number,
	rightLegStrength: number
): boolean
	if self.IsAgonyCurling or self.IsMortallyDying then
		return false
	end
	if self.TorsoShieldTimer > 0.0 then
		return true
	end
	local healthyLegs = math.min(leftLegStrength, rightLegStrength) > RagdollConfig.OverLean.CriticalSupportStrengthThreshold
	return internalState == "Stumble"
		and self.IsBleeding
		and self.VitalityRatio > LimbConfig.CriticalCurlThresholdRatio
		and healthyLegs
end

function HitReactionController:GetStumbleModifiers(hasLimp: boolean): StumbleModifiers
	if not self.IsBleeding then
		return {
			SwayScale = 1.0,
			DriftScale = 1.0,
			SpeedScale = 1.0,
			ExhaustDip = 0.0,
			AllowIdleStagger = true,
		}
	end
	local weakness = 1.0 - math.clamp(self.VitalityRatio, 0.0, 1.0)
	local dip = if self.WoundClutchBlend > 0.01 then (0.04 + 0.14 * weakness) * self.WoundClutchBlend else 0.0
	return {
		SwayScale = 0.52,
		DriftScale = if hasLimp then 0.72 else 0.35,
		SpeedScale = math.clamp(1.0 - weakness * 0.62, 0.35, 1.0),
		ExhaustDip = dip,
		AllowIdleStagger = hasLimp,
	}
end

function HitReactionController:GetLimpSpeedScale(): number
	if not self.IsBleeding then
		return 1.0
	end
	return math.clamp(0.38 + 0.62 * self.VitalityRatio, 0.38, 1.0)
end

function HitReactionController:GetRecoveryDurationScale(): number
	if not self.IsBleeding then
		return 1.0
	end
	local weakness = 1.0 - math.clamp(self.VitalityRatio, 0.0, 1.0)
	return 1.0 + weakness * 0.22
end

function HitReactionController:CanAutoRecover(): boolean
	if TraumaHelpers.isBeingCarriedOrTreated(self.Character) then
		return false
	end
	return not self.IsDead and not self.IsMortallyDying and not self.IsAgonyCurling
end

function HitReactionController:GetVitalityState(): (number, boolean, boolean, boolean)
	return self.VitalityRatio, self.IsBleeding, self.IsMortallyDying, self.IsAgonyCurling
end

function HitReactionController:OnModeChanged(newMode: RagdollMode, previousState: InternalState)
	if newMode == "FullRagdoll" then
		self.TorsoShieldTimer = 0.0
		self.GazeSmoothedYaw = 0.0
		self.GazeSmoothedPitch = 0.0
	else
		self.HeadshotForcedGround = false
		if previousState == "FullRagdoll" and self.GroundTorquesModified then
			self.GroundTorquesModified = false
		end
	end
end

function HitReactionController:TriggerBulletHit(
	limbName: string,
	bulletDir: Vector3,
	hitPos: Vector3,
	shooterPos: Vector3?,
	impactPayload: BulletImpactPayload?
)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	if not TraumaHelpers.isFiniteVector(bulletDir) or bulletDir.Magnitude < 1e-4 then
		return
	end

	local dirUnit = bulletDir.Unit
	local rootPart = self.Host.GetRootPart()
	local upperTorso = self.Host.GetUpperTorso() or rootPart
	local hitPartInst = self.Character:FindFirstChild(limbName)
	local hitPart = if hitPartInst and hitPartInst:IsA("BasePart") then hitPartInst else nil
	local resolvedHitPos = if TraumaHelpers.isFiniteVector(hitPos) and hitPos.Magnitude > 1e-3
		then hitPos
		elseif hitPart then hitPart.Position
		elseif rootPart then rootPart.Position
		else Vector3.zero

	local flatDir = Vector3.new(dirUnit.X, 0.0, dirUnit.Z)
	if flatDir.Magnitude > 1e-3 then
		flatDir = flatDir.Unit
	elseif rootPart and rootPart.Parent then
		flatDir = -rootPart.CFrame.LookVector
	else
		flatDir = Vector3.new(0.0, 0.0, 1.0)
	end

	local localDir = if upperTorso and upperTorso.Parent
		then upperTorso.CFrame:VectorToObjectSpace(dirUnit)
		else Vector3.new(0.0, 0.0, 1.0)

	local isHead = limbName == "Head"
	local isTorso = limbName == "UpperTorso" or limbName == "LowerTorso"
	local legSide = TraumaHelpers.getLegWoundSide(limbName)
	local armSide = TraumaHelpers.getArmWoundSide(limbName)
	local state = self.Host.GetInternalState()

	self.ActiveWoundLimb = limbName
	if hitPart and hitPart.Parent then
		self.ActiveWoundOffset = hitPart.CFrame:PointToObjectSpace(resolvedHitPos)
		self.ActiveWoundNormal = hitPart.CFrame:VectorToObjectSpace(-dirUnit)
	end

	if not isHead and not self.IsMortallyDying and not self.IsAgonyCurling then
		if shooterPos and TraumaHelpers.isFiniteVector(shooterPos) then
			self.GazeThreatWorldPos = shooterPos
		else
			self.GazeThreatWorldPos = resolvedHitPos - dirUnit * 14.0
		end
		self.GazeThreatTimer = RagdollConfig.Euphoria.GazeThreatDuration
	end

	self.ImpactDuration = if isTorso then 0.24 else 0.22
	self.ImpactTimer = self.ImpactDuration
	self.ImpactLocalDir = localDir
	self.ImpactRegion = if isHead
		then "Head"
		elseif isTorso then "Torso"
		elseif armSide ~= 0 then "Arm"
		elseif legSide ~= 0 then "Leg"
		else "Torso"
	self.ImpactSideSign = if armSide ~= 0
		then armSide
		elseif legSide ~= 0 then legSide
		elseif localDir.X >= 0.0 then 1
		else -1
	self.ImpactHitBack = localDir.Z < -0.25

	local headshotRagdoll = if impactPayload ~= nil then impactPayload.HeadshotInstantRagdoll else true
	local distScale = if impactPayload ~= nil then math.clamp(impactPayload.DistanceMultiplier, 0.45, 1.50) else 1.0

	if isHead and headshotRagdoll then
		self.HeadshotForcedGround = true
		self.TorsoShieldTimer = 0.0
		if self.IsLocalOwner then
			if state ~= "FullRagdoll" then
				self.Host.RequestModeChange("FullRagdoll", "Headshot", "Stumble")
			end
			if hitPart and hitPart.Parent then
				local headImpact = if impactPayload ~= nil then impactPayload.ImpactScale else 12.0
				hitPart:ApplyImpulseAtPosition(dirUnit * (hitPart.Mass * headImpact), resolvedHitPos)
			end
			if rootPart and rootPart.Parent then
				local mass = rootPart.AssemblyMass
				local throwPower = if impactPayload ~= nil then impactPayload.HeadshotThrowPower else 4.4
				rootPart:ApplyImpulse((flatDir * throwPower + Vector3.new(0.0, throwPower * 0.25, 0.0)) * mass)
				local tumbleAxis = Vector3.yAxis:Cross(flatDir)
				if tumbleAxis.Magnitude > 0.05 then
					rootPart:ApplyAngularImpulse(tumbleAxis.Unit * (mass * math.clamp(throwPower * 0.43, 0.6, 3.2)))
				end
			end
		end
		return
	end

	if state == "FullRagdoll" then
		if self.IsLocalOwner then
			local joltPart = hitPart
			if not joltPart or not joltPart.Parent or joltPart:GetAttribute("LimbSevered") == true then
				local fallback = self.Character:FindFirstChild("LowerTorso") or upperTorso
				joltPart = if fallback and fallback:IsA("BasePart") then fallback else nil
			end
			if joltPart and joltPart.Parent then
				local scale = if impactPayload ~= nil
					then impactPayload.RagdollImpactScale
					else (if isTorso then 18.0 else 16.0)
				joltPart:ApplyImpulseAtPosition(dirUnit * (joltPart.Mass * scale), resolvedHitPos)
			end
		end
		return
	end

	if state == "Recovering" and self.Host.IsRecoveringFromRagdoll() then
		if self.Host.GetRecoveryAlpha() < 0.72 and self.IsLocalOwner then
			self.Host.RequestModeChange("FullRagdoll", "Shot while getting up", "Stumble")
			if hitPart and hitPart.Parent then
				local interruptScale = if impactPayload ~= nil then math.max(impactPayload.ImpactScale, 8.0) else 12.0
				hitPart:ApplyImpulseAtPosition(dirUnit * (hitPart.Mass * interruptScale), resolvedHitPos)
			end
			return
		end
	end

	local preserveWalk = impactPayload ~= nil and impactPayload.PreserveActiveWalk == true
	if isTorso then
		self.TorsoShieldTimer = 1.45
	end
	if preserveWalk then
		self.ImpactDuration = 0.22
	end

	if self.IsLocalOwner then
		if hitPart and hitPart.Parent then
			local localScale = if impactPayload ~= nil
				then impactPayload.ImpactScale
				else (if isTorso then 4.5 elseif armSide ~= 0 then 9.0 else 6.5)
			if preserveWalk then
				localScale *= 0.65
			end
			hitPart:ApplyImpulseAtPosition(dirUnit * (hitPart.Mass * localScale), resolvedHitPos)
		end

		if not self.Host.IsCrawling() and not (preserveWalk and state == "ActiveWalk") then
			local stepDuration = if impactPayload ~= nil
				then impactPayload.StepDuration
				else (if legSide ~= 0 then 0.24 else 0.22)
			local stepSpeed = if impactPayload ~= nil
				then impactPayload.StepSpeed
				else (if isTorso then 5.2 elseif legSide ~= 0 then 5.4 else 4.2)
			if stepDuration > 0.01 and stepSpeed > 0.1 then
				self.Host.TriggerMicroStaggerStep(flatDir, stepDuration, stepSpeed)
			end
		end
	end

	local kickScale = if preserveWalk then 0.55 else 1.0
	local bounceKick = (if legSide ~= 0 then 0.65 else 0.30) * distScale * kickScale
	self.Host.AddStumbleImpulse(dirUnit, 3.0 * distScale * kickScale)
	self.Host.AddSpringKick(0.0, 0.0, bounceKick)
end

function HitReactionController:_pickClutchArms(woundLimb: string): (number, number)
	return ReactionSteps.pickClutchArms(self, woundLimb)
end

function HitReactionController:_applyArmReach(
	sideSign: number,
	woundPart: BasePart,
	woundLimb: string,
	alpha: number,
	shiver: number
): boolean
	return ReactionSteps.applyArmReach(self, sideSign, woundPart, woundLimb, alpha, shiver)
end

function HitReactionController:_stepMortalCollapse(dt: number): boolean
	return ReactionSteps.stepMortalCollapse(self, dt)
end

function HitReactionController:_stepGroundAgonyOrWrithe(dt: number, state: InternalState): boolean
	return ReactionSteps.stepGroundAgonyOrWrithe(self, dt, state)
end

function HitReactionController:_stepImpactRecoil(dt: number, state: InternalState): boolean
	return ReactionSteps.stepImpactRecoil(self, dt, state)
end

function HitReactionController:_stepStandingWoundClutch(dt: number, state: InternalState): boolean
	return ReactionSteps.stepStandingWoundClutch(self, dt, state)
end

function HitReactionController:_stepGazeLookAt(dt: number, state: InternalState): boolean
	return ReactionSteps.stepGazeLookAt(self, dt, state)
end

function HitReactionController:Step(dt: number)
	if self.IsDestroyed or not self.Initialized then
		return
	end

	self.Clock += dt
	if self.TorsoShieldTimer > 0.0 then
		self.TorsoShieldTimer = math.max(0.0, self.TorsoShieldTimer - dt)
	end

	local state = self.Host.GetInternalState()

	-- Strict single-writer priority order prevents any layer from fighting another
	if self:_stepMortalCollapse(dt) then
		return
	end

	if self:_stepGroundAgonyOrWrithe(dt, state) then
		return
	end

	local touchedAny = false
	touchedAny = self:_stepImpactRecoil(dt, state) or touchedAny
	touchedAny = self:_stepStandingWoundClutch(dt, state) or touchedAny
	touchedAny = self:_stepGazeLookAt(dt, state) or touchedAny

	if not touchedAny then
		self.Host.ReleaseUnusedOverlays()
	end
end

return HitReactionController
