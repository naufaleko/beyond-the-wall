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
local StumbleBalance = require(script.Parent.StumbleBalance)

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

return function(ActiveRagdollController: ActiveRagdollControllerImpl)
function ActiveRagdollController:_requiresCrawl(): boolean
	if not RagdollConfig.Crawl.Enabled then
		return false
	end
	return (self.HealthLeftBroken and self.HealthRightBroken)
		or self.HealthLeftSevered
		or self.HealthRightSevered
end

function ActiveRagdollController:_bindLegHealthListeners()
	for partName in LimbConfig.LegNameSet do
		local part = self.Character:FindFirstChild(partName)
		if part and part:IsA("BasePart") and not self.LimpTrackedParts[part] then
			self.LimpTrackedParts[part] = true
			table.insert(
				self.Connections,
				part:GetAttributeChangedSignal("LimbHealth"):Connect(function()
					if not self.IsDestroyed then
						self:_refreshLegInjuryState(nil)
					end
				end)
			)
			table.insert(
				self.Connections,
				part:GetAttributeChangedSignal("LimbSevered"):Connect(function()
					if not self.IsDestroyed then
						self:_refreshLegInjuryState(nil)
					end
				end)
			)
		end
	end
end

function ActiveRagdollController:_refreshLegInjuryState(forceReason: string?)
	local cfg = RagdollConfig.Limp
	if not cfg.Enabled then
		self.HealthLeftInjury = 0.0
		self.HealthRightInjury = 0.0
		self.HealthLeftBroken = false
		self.HealthRightBroken = false
		self.HealthLeftSevered = false
		self.HealthRightSevered = false
		self.EffectiveLeftInjury = 0.0
		self.EffectiveRightInjury = 0.0
		self.LeftLegStrength = 1.0
		self.RightLegStrength = 1.0
		self.EffectiveLimpSide = "None"
		if self.IsLocalOwner and self.Character:GetAttribute("ActiveLimpSide") ~= "None" then
			self.Character:SetAttribute("ActiveLimpSide", "None")
		end
		return
	end

	local prevNeedsCrawl = self:_requiresCrawl()
	local prevLeftSevered = self.HealthLeftSevered
	local prevRightSevered = self.HealthRightSevered
	local leftHealthInj, leftWorstRatio =
		computeLegHealthInjury(self.Character, LimbConfig.LeftLegNames, cfg.HealthThresholdRatio, cfg.MinSeverity)
	local rightHealthInj, rightWorstRatio =
		computeLegHealthInjury(self.Character, LimbConfig.RightLegNames, cfg.HealthThresholdRatio, cfg.MinSeverity)

	self.HealthLeftInjury = leftHealthInj
	self.HealthRightInjury = rightHealthInj
	self.HealthLeftBroken = leftWorstRatio <= 0.0
	self.HealthRightBroken = rightWorstRatio <= 0.0
	self.HealthLeftSevered = hasAnySeveredPart(self.Character, LimbConfig.LeftLegNames)
	self.HealthRightSevered = hasAnySeveredPart(self.Character, LimbConfig.RightLegNames)
	local newlySeveredLeg = (self.HealthLeftSevered and not prevLeftSevered)
		or (self.HealthRightSevered and not prevRightSevered)
	local needsCrawl = self:_requiresCrawl()

	local sim = self.SimulatedLimp
	local simSev = cfg.SimulatedSeverity
	local adrenAttr = self.Character:GetAttribute("SurvivalAdrenalineUntil")
	local adrenActive = (not needsCrawl)
		and typeof(adrenAttr) == "number"
		and Workspace:GetServerTimeNow() < adrenAttr
	local effLeft = if adrenActive
		then 0.0
		elseif sim == "Left" or sim == "Both" then math.max(leftHealthInj, simSev)
		else leftHealthInj
	local effRight = if adrenActive
		then 0.0
		elseif sim == "Right" or sim == "Both" then math.max(rightHealthInj, simSev)
		else rightHealthInj

	local nextSide: LimpSide = "None"
	if effLeft > 0.0 and effRight > 0.0 then
		nextSide = "Both"
	elseif effLeft > 0.0 then
		nextSide = "Left"
	elseif effRight > 0.0 then
		nextSide = "Right"
	end

	local prevSide = self.EffectiveLimpSide
	self.EffectiveLeftInjury = effLeft
	self.EffectiveRightInjury = effRight
	self.LeftLegStrength = math.clamp(1.0 - effLeft, 0.0, 1.0)
	self.RightLegStrength = math.clamp(1.0 - effRight, 0.0, 1.0)
	self.EffectiveLimpSide = nextSide
	if self.IsLocalOwner and self.Character:GetAttribute("ActiveLimpSide") ~= nextSide then
		self.Character:SetAttribute("ActiveLimpSide", nextSide)
	end

	if self.Initialized then
		if self.InternalState == "ActiveWalk" then
			self:_setActiveWalkLimpTuning(nextSide ~= "None")
		elseif self.InternalState == "Stumble" then
			for _, joint in self.Joints do
				if joint.LegSide ~= 0 then
					local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
						self:_resolveJointParams("Stumble", joint)
					self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
				end
			end
		end
	end

	if nextSide ~= prevSide or forceReason ~= nil then
		local callback = self.OnLimpChanged
		if callback then
			local reason = forceReason
			if not reason then
				if nextSide == "None" then
					reason = "Legs healed"
				elseif nextSide == "Both" then
					reason = string.format(
						"Leg health L %.0f%% / R %.0f%%",
						leftWorstRatio * 100.0,
						rightWorstRatio * 100.0
					)
				elseif nextSide == "Left" then
					reason = string.format("Left leg %.0f%% HP", leftWorstRatio * 100.0)
				else
					reason = string.format("Right leg %.0f%% HP", rightWorstRatio * 100.0)
				end
			end
			callback(nextSide, reason)
		end
	end

	-- Losing a leg always drops into FullRagdoll first (with a real buckling tip-over impulse), then recovers into Crawl
	if newlySeveredLeg and self.Initialized then
		if self.IsLocalOwner then
			if self.IsCrawling then
				self:_setCrawlState(false)
			end
			local rootPart = self.RootPart
			local missingSide = if self.HealthLeftSevered and not prevLeftSevered then -1 else 1
			local fallDir = Vector3.zero
			if rootPart and rootPart.Parent then
				local rawFall = rootPart.CFrame.RightVector * (missingSide * 0.85) - rootPart.CFrame.LookVector * 0.52
				if rawFall.Magnitude > 0.05 then
					fallDir = rawFall.Unit
				end
			end
			if self.InternalState ~= "FullRagdoll" then
				self:_triggerBalanceCollapse("Leg severed -> FullRagdoll", fallDir, true)
				self.AutoFallReturnMode = "Stumble"
				if rootPart and rootPart.Parent and fallDir.Magnitude > 0.05 then
					-- Extra buckle drop so the torso immediately collapses sideways off the missing leg instead of balancing upright
					local mass = rootPart.AssemblyMass
					local torqueAxis = Vector3.yAxis:Cross(fallDir)
					rootPart:ApplyAngularImpulse(torqueAxis * (mass * 4.2))
					rootPart:ApplyImpulse((fallDir * 2.4 + Vector3.new(0.0, -5.2, 0.0)) * mass)
				end
			elseif self.HitReaction == nil or self.HitReaction:CanAutoRecover() then
				self.IsAutoFallRagdoll = true
				self.AutoFallElapsed = 0.0
				self.AutoFallReturnMode = "Stumble"
				if rootPart and rootPart.Parent and fallDir.Magnitude > 0.05 then
					local mass = rootPart.AssemblyMass
					local torqueAxis = Vector3.yAxis:Cross(fallDir)
					rootPart:ApplyAngularImpulse(torqueAxis * (mass * 5.2))
					rootPart:ApplyImpulse((fallDir * 2.8 + Vector3.new(0.0, -4.8, 0.0)) * mass)
				end
			end
		elseif self.IsCrawling then
			self:_setCrawlState(false)
		end
	elseif needsCrawl then
		if self.Initialized and not self.IsCrawling then
			if self.InternalState ~= "FullRagdoll" and self.InternalState ~= "Recovering" then
				if self.IsLocalOwner then
					local reason = if self.HealthLeftSevered or self.HealthRightSevered
						then "Leg severed -> FullRagdoll"
						else "Both legs broken -> FullRagdoll"
					self:_triggerBalanceCollapse(reason, Vector3.zero, false)
					self.AutoFallReturnMode = "Stumble"
				else
					self:_setCrawlState(true)
				end
			elseif
				self.InternalState == "FullRagdoll"
				and self.IsLocalOwner
				and not self.IsAutoFallRagdoll
				and (self.HitReaction == nil or self.HitReaction:CanAutoRecover())
			then
				self.IsAutoFallRagdoll = true
				self.AutoFallElapsed = 0.0
				self.AutoFallReturnMode = "Stumble"
			end
		elseif self.IsCrawling then
			self:_setCrawlState(true)
		end
	else
		if self.IsCrawling then
			local canAnimatedStand = self.Initialized
				and (self.InternalState == "ActiveWalk" or self.InternalState == "Stumble")
				and self.Character:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
				and self.Character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) ~= true
				and self.Humanoid ~= nil
				and self.Humanoid.Health > 0
			if canAnimatedStand then
				local targetMode = self.CurrentMode
				self.IsCrawling = false
				if self.IsLocalOwner and self.Character:GetAttribute("ActiveIsCrawling") == true then
					self.Character:SetAttribute("ActiveIsCrawling", false)
				end
				self.IsActiveWalkLimpTuned = false
				self.IsCatchStepping = false
				self.CatchStepHoldTimer = 0.0
				self:_beginFloorRecovery(targetMode, true)
			else
				self:_setCrawlState(false)
				if self.Initialized and (self.InternalState == "ActiveWalk" or self.InternalState == "Stumble") then
					self.PostRecoveryGraceTimer = 1.0
					self:_applyImmediatePreset(self.InternalState)
				end
			end
		end
		if self.IsLocalOwner and prevNeedsCrawl and not needsCrawl and self.IsAutoFallRagdoll then
			self.AutoFallElapsed = math.max(self.AutoFallElapsed, RagdollConfig.OverLean.AutoRecoverDelay - 0.25)
		end
	end

	self:_syncJumpPermission()
	if self.OnStatusChanged then
		self.OnStatusChanged()
	end
end

local function smoothstep01(t: number): number
	local c = math.clamp(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
end

local function evaluateCrawlArm(
	armPhase: number,
	sideSign: number,
	isCrampedSide: boolean
): (number, number, number, number, number, number, number)
	local reachMax = if isCrampedSide then 1.78 else 2.04
	local reachRollAbs = if isCrampedSide then 0.14 else 0.18
	local plantRollAbs = if isCrampedSide then 0.16 else 0.20
	local reachElbow = if isCrampedSide then 0.46 else 0.26
	local plantElbow = if isCrampedSide then 0.54 else 0.36

	if armPhase < 0.36 then
		-- Exhausted forward drag: lift arm clear around ribs, wrist limp until opening to slap floor
		local s = smoothstep01(armPhase / 0.36)
		local wristFlip = smoothstep01((s - 0.55) / 0.45)
		local shoulderPitch = 0.34 + (reachMax - 0.34) * s
		local shoulderRoll = sideSign * (0.48 + (reachRollAbs - 0.48) * s + 0.14 * math.sin(math.pi * s))
		local shoulderYaw = -sideSign * (0.22 * s)
		local elbowPitch = 1.26 + (reachElbow - 1.26) * s + 0.16 * math.sin(math.pi * s)
		local wristPitch = 0.36 + (-0.45 - 0.36) * wristFlip
		return shoulderPitch, shoulderRoll, shoulderYaw, elbowPitch, wristPitch, 0.0, smoothstep01((s - 0.35) / 0.65)
	elseif armPhase < 0.46 then
		-- Claw slap and weight transfer onto planted palm
		local s = smoothstep01((armPhase - 0.36) / 0.10)
		local shoulderPitch = reachMax - 0.06 * s
		local shoulderRoll = sideSign * (reachRollAbs + 0.02 * s)
		local shoulderYaw = -sideSign * (0.22 - 0.04 * s)
		local elbowPitch = reachElbow + (plantElbow - reachElbow) * s
		local wristPitch = -0.45 + (-0.84 - (-0.45)) * s
		return shoulderPitch, shoulderRoll, shoulderYaw, elbowPitch, wristPitch, s * 0.18, 1.0 - 0.25 * s
	elseif armPhase < 0.80 then
		-- Violent heave-yank pulling dead pelvis and torso over planted forearm
		local p = (armPhase - 0.46) / 0.34
		local baseS = smoothstep01(p)
		local s = baseS * (1.0 + 0.22 * (1.0 - baseS))
		local shoulderPitch = (reachMax - 0.06) + (0.28 - (reachMax - 0.06)) * s
		local shoulderRoll = sideSign * (plantRollAbs + (0.40 - plantRollAbs) * s)
		local shoulderYaw = -sideSign * (0.18 * (1.0 - 0.72 * s))
		local elbowPitch = plantElbow + (1.44 - plantElbow) * s
		local wristPitch = -0.84 + (-0.30 - (-0.84)) * s
		local yankBell = math.sin(math.pi * math.clamp(p, 0.0, 1.0))
		local yankWeight = math.clamp(0.18 * (1.0 - s) + yankBell * 0.92, 0.0, 1.0)
		return shoulderPitch, shoulderRoll, shoulderYaw, elbowPitch, wristPitch, yankWeight, 0.75 * (1.0 - s)
	else
		-- Heavy release and collapse back onto floor behind chest
		local s = smoothstep01((armPhase - 0.80) / 0.20)
		local shoulderPitch = 0.28 + (0.34 - 0.28) * s
		local shoulderRoll = sideSign * (0.40 + (0.48 - 0.40) * s)
		local shoulderYaw = -sideSign * (0.05 * (1.0 - s))
		local elbowPitch = 1.44 + (1.26 - 1.44) * s
		local wristPitch = -0.30 + (0.36 - (-0.30)) * s
		return shoulderPitch, shoulderRoll, shoulderYaw, elbowPitch, wristPitch, 0.0, 0.0
	end
end

function ActiveRagdollController:_setCrawlState(active: boolean)
	if self.IsCrawling == active then
		return
	end
	self.IsCrawling = active
	if self.IsLocalOwner and self.Character:GetAttribute("ActiveIsCrawling") ~= active then
		self.Character:SetAttribute("ActiveIsCrawling", active)
	end

	local humanoid = self.Humanoid
	local rootPart = self.RootPart

	if active then
		self.IsActiveWalkLimpTuned = false
		self.IsCatchStepping = false
		self.CatchStepHoldTimer = 0.0
		self.CrawlPhase = 0.0
		self.CrawlClock = 0.0
		self.CrawlMoveBlend = 0.0
		self.CrawlSmoothedSurge = 0.0
		self.CrawlSmoothedArm = 0.0
		self:_ensureRootNoCollision()

		local crawlCfg = RagdollConfig.Crawl
		-- Keep joints kinematic during crawl so arms pull crisply and StepCrawl IK pins broken legs flush to floor
		for _, joint in self.Joints do
			local tuning = if joint.Group == "LowerLimbs"
				then crawlCfg.LowerLimbs
				else self:_getEffectiveTuning("ActiveWalk", joint.Group)
			self:_writeConstraintTuning(
				joint,
				tuning.IsKinematic,
				tuning.MaxTorque,
				tuning.MaxForce,
				tuning.AngularStrength,
				tuning.AngularDamping,
				tuning.LinearStrength,
				tuning.LinearDamping
			)
		end

		if not self.FootIK and rootPart and self.LowerTorso then
			self.FootIK = ProceduralFootIK.new(self.Character, rootPart, self.LowerTorso)
		end

		if self.IsLocalOwner then
			if rootPart and rootPart.Parent then
				rootPart.CanCollide = self.OriginalRootCanCollide
			end

			if humanoid and humanoid.Parent and humanoid.Health > 0 then
				humanoid.AutoRotate = self.OriginalAutoRotate
				humanoid.HipHeight = math.clamp(crawlCfg.HipHeight, 0.25, self.OriginalHipHeight)
				humanoid.WalkSpeed = crawlCfg.BaseWalkSpeed
			end
		end
		self:_syncJumpPermission()
	else
		self:_clearProceduralTransforms()
		if self.FootIK then
			self.FootIK:Reset()
		end
		self.IsCatchStepping = false
		self.CatchStepHoldTimer = 0.0
		if self.IsLocalOwner then
			for _, joint in self.Joints do
				if joint.Group == "LowerLimbs" and joint.Part.Parent then
					joint.Part.CanCollide = if joint.Part:GetAttribute("LimbSevered") == true then false else joint.OriginalCanCollide
				end
			end
			if humanoid and humanoid.Parent and humanoid.Health > 0 then
				humanoid.HipHeight = self.OriginalHipHeight
				humanoid.WalkSpeed = self.OriginalWalkSpeed
				humanoid.AutoRotate = self.OriginalAutoRotate
			end
		end
		self:_syncJumpPermission()
	end
	if self.OnStatusChanged then
		self.OnStatusChanged()
	end
end

function ActiveRagdollController:_stepCrawlMotion(dt: number)
	local cfg = RagdollConfig.Crawl
	local humanoid = self.Humanoid
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local treatedBy = self.Character:GetAttribute(SURVIVAL_ATTR.BeingTreatedBy)
	local isBeingTreated = typeof(treatedBy) == "string" and treatedBy ~= ""

	-- Owner reads MoveDirection intent; Observers derive intent smoothly from replicated Root velocity
	local steerMag = math.clamp(humanoid.MoveDirection.Magnitude, 0.0, 1.0)
	local localForward = -self.SmoothedLocalVel.Z
	local localRight = self.SmoothedLocalVel.X
	local planarSpeed = math.sqrt(localForward * localForward + localRight * localRight)
	local rawMoveIntent = if isBeingTreated
		then 0.0
		elseif self.IsLocalOwner then (if steerMag > 0.08
			then math.max(steerMag, math.clamp((planarSpeed - 0.15) / 1.0, 0.0, 1.0))
			else math.clamp((planarSpeed - 0.35) / 1.5, 0.0, 1.0))
		else math.clamp((planarSpeed - 0.25) / 0.85, 0.0, 1.0)

	local blendRate = if rawMoveIntent > self.CrawlMoveBlend then 8.5 else 4.2
	self.CrawlMoveBlend += (rawMoveIntent - self.CrawlMoveBlend) * (1.0 - math.exp(-blendRate * dt))
	local moveBlend = self.CrawlMoveBlend

	self.CrawlClock += dt
	local clock = self.CrawlClock

	if moveBlend > 0.04 then
		local cycleRate = cfg.CycleRateMin + moveBlend * (cfg.CycleRateMax - cfg.CycleRateMin)
		self.CrawlPhase = (self.CrawlPhase + dt * cycleRate) % (math.pi * 2.0)
	end

	local phase = self.CrawlPhase
	local masterCycle = phase / (math.pi * 2.0)
	-- Asymmetric 0.54 offset creates an agonizing off-beat struggle between right lunge and cramped left drag
	local rightArmPhase = masterCycle
	local leftArmPhase = (masterCycle + 0.54) % 1.0

	local rCrawlPitch, rCrawlRoll, rCrawlYaw, rCrawlElbow, rCrawlWrist, rYank, rReach =
		evaluateCrawlArm(rightArmPhase, 1.0, false)
	local lCrawlPitch, lCrawlRoll, lCrawlYaw, lCrawlElbow, lCrawlWrist, lYank, lReach =
		evaluateCrawlArm(leftArmPhase, -1.0, true)

	local combinedYank = math.clamp(rYank + lYank * 0.85, 0.0, 1.0) * moveBlend
	local surgeRate = if combinedYank > self.CrawlSmoothedSurge then 16.0 else 7.0
	self.CrawlSmoothedSurge += (combinedYank - self.CrawlSmoothedSurge) * (1.0 - math.exp(-surgeRate * dt))
	if self.IsLocalOwner then
		if isBeingTreated then
			humanoid.WalkSpeed = 0.0
		else
			humanoid.WalkSpeed = math.max(1.2, cfg.BaseWalkSpeed + self.CrawlSmoothedSurge * cfg.PullSurgeAmplitude)
		end
	end

	local armAsymRaw = (rYank - lYank * 0.92) * moveBlend
	self.CrawlSmoothedArm += (armAsymRaw - self.CrawlSmoothedArm) * (1.0 - math.exp(-12.0 * dt))
	local armAsym = self.CrawlSmoothedArm
	local reachAsym = (rReach - lReach) * moveBlend

	local breathWave = math.sin(clock * 2.7) * 0.055 + math.sin(clock * 5.4 + 0.6) * 0.025
	local painNoise = sampleOrganicWave(clock, self.NoiseSeed + 21.5, 0.42, 1.05)
	local rawWince = math.clamp((painNoise - 0.22) * 1.8, 0.0, 1.0)
	local shiver = math.sin(clock * 24.0) * 0.024 * math.max(combinedYank, rawWince * 0.85)
	local idleWeight = 1.0 - moveBlend

	-- Sink heavily onto chest between pulls, then heave upward and writhe sharply during each yank
	local pelvisDrop = cfg.PelvisDropStuds + (1.0 - combinedYank) * 0.05 * moveBlend + idleWeight * 0.04
	local hipPitch = -0.36 - (1.0 - combinedYank) * 0.08 * moveBlend - idleWeight * 0.06
	local hipYaw = armAsym * 0.18 - reachAsym * 0.12
	local hipRoll = armAsym * 0.14 + idleWeight * (-0.08 + breathWave * 0.4)
	local hipShiftX = -armAsym * 0.09

	local waistPitch = math.max(
		-0.88,
		-0.76 + (combinedYank * 0.28) - idleWeight * 0.04 + breathWave - rawWince * 0.13 + shiver * 0.4
	)
	local waistYaw = -armAsym * 0.36 + reachAsym * 0.24 - idleWeight * (0.14 + rawWince * 0.12)
	local waistRoll = -armAsym * 0.25 + idleWeight * (-0.16 + rawWince * 0.14) + shiver * 0.6

	local idleNeckPitch = 0.24 + breathWave * 1.5 - rawWince * 0.18
	local idleNeckYaw = math.sin(clock * 1.65) * 0.22 + painNoise * 0.16
	local idleNeckRoll = -0.22 + math.cos(clock * 1.35) * 0.16 + rawWince * 0.18

	local moveNeckPitch = 0.56 - combinedYank * 0.36 - rawWince * 0.14
	local moveNeckYaw = armAsym * 0.30 - reachAsym * 0.18 + painNoise * 0.10
	local moveNeckRoll = armAsym * 0.26 - reachAsym * 0.14 + shiver * 1.4

	local neckPitch = idleNeckPitch + (moveNeckPitch - idleNeckPitch) * moveBlend + shiver * 0.6
	local neckYaw = idleNeckYaw + (moveNeckYaw - idleNeckYaw) * moveBlend
	local neckRoll = idleNeckRoll + (moveNeckRoll - idleNeckRoll) * moveBlend

	-- When stopped, left arm tucks across ribs clutching in pain while right arm weakly props torso
	local idleLeftPitch = 0.64 + rawWince * 0.08 + breathWave * 0.35
	local idleLeftRoll = 0.25 + rawWince * 0.07
	local idleLeftYaw = -0.60
	local idleLeftElbow = 1.46 + rawWince * 0.10
	local idleLeftWrist = 0.24

	local idleRightPitch = 1.36 + breathWave * 0.45
	local idleRightRoll = 0.34
	local idleRightYaw = 0.14
	local idleRightElbow = 0.72 + breathWave * 0.30
	local idleRightWrist = -0.58

	local leftShoulderPitch = idleLeftPitch + (lCrawlPitch - idleLeftPitch) * moveBlend + shiver * 0.8
	local leftShoulderRoll = idleLeftRoll + (lCrawlRoll - idleLeftRoll) * moveBlend
	local leftShoulderYaw = idleLeftYaw + (lCrawlYaw - idleLeftYaw) * moveBlend
	local leftElbowPitch = idleLeftElbow + (lCrawlElbow - idleLeftElbow) * moveBlend
	local leftWristPitch = idleLeftWrist + (lCrawlWrist - idleLeftWrist) * moveBlend

	local rightShoulderPitch = idleRightPitch + (rCrawlPitch - idleRightPitch) * moveBlend + shiver * 0.8
	local rightShoulderRoll = idleRightRoll + (rCrawlRoll - idleRightRoll) * moveBlend
	local rightShoulderYaw = idleRightYaw + (rCrawlYaw - idleRightYaw) * moveBlend
	local rightElbowPitch = idleRightElbow + (rCrawlElbow - idleRightElbow) * moveBlend
	local rightWristPitch = idleRightWrist + (rCrawlWrist - idleRightWrist) * moveBlend

	-- Solve floor-raycast trailing legs from exact Root transform so legs rest flush on top of floor/ramps
	local rootTransform = CFrame.new(hipShiftX, -pelvisDrop, 0.0) * CFrame.Angles(hipPitch, hipYaw, hipRoll)
	local joints = self.JointsByName

	local footIK = self.FootIK
	if footIK then
		local crawlLegs = footIK:StepCrawl(rootTransform, phase, moveBlend, self.SmoothedYawRate)
		self:_setAbsoluteTransform(joints.LeftHip, crawlLegs.LeftHip)
		self:_setAbsoluteTransform(joints.LeftKnee, crawlLegs.LeftKnee)
		self:_setAbsoluteTransform(joints.LeftAnkle, crawlLegs.LeftAnkle)
		self:_setAbsoluteTransform(joints.RightHip, crawlLegs.RightHip)
		self:_setAbsoluteTransform(joints.RightKnee, crawlLegs.RightKnee)
		self:_setAbsoluteTransform(joints.RightAnkle, crawlLegs.RightAnkle)
	else
		self:_setAbsoluteTransform(joints.LeftHip, CFrame.Angles(-1.18, 0.08, -0.22))
		self:_setAbsoluteTransform(joints.RightHip, CFrame.Angles(-1.18, -0.08, 0.22))
		self:_setAbsoluteTransform(joints.LeftKnee, CFrame.Angles(-0.18, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.RightKnee, CFrame.Angles(-0.18, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.LeftAnkle, CFrame.Angles(-0.75, 0.0, 0.14))
		self:_setAbsoluteTransform(joints.RightAnkle, CFrame.Angles(-0.75, 0.0, -0.14))
	end

	self:_setAbsoluteTransform(joints.Root, rootTransform)
	self:_setAbsoluteTransform(joints.Waist, CFrame.Angles(waistPitch, waistYaw, waistRoll))
	self:_setAbsoluteTransform(joints.Neck, CFrame.Angles(neckPitch, neckYaw, neckRoll))
	self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.Angles(leftShoulderPitch, leftShoulderYaw, leftShoulderRoll))
	self:_setAbsoluteTransform(
		joints.RightShoulder,
		CFrame.Angles(rightShoulderPitch, rightShoulderYaw, rightShoulderRoll)
	)
	self:_setAbsoluteTransform(joints.LeftElbow, CFrame.Angles(leftElbowPitch, 0.0, 0.0))
	self:_setAbsoluteTransform(joints.RightElbow, CFrame.Angles(rightElbowPitch, 0.0, 0.0))
	self:_setAbsoluteTransform(joints.LeftWrist, CFrame.Angles(leftWristPitch, 0.0, 0.10 - lYank * 0.08))
	self:_setAbsoluteTransform(joints.RightWrist, CFrame.Angles(rightWristPitch, 0.0, -0.10 + rYank * 0.08))
end

function ActiveRagdollController:_setActiveWalkLimpTuning(active: boolean)
	if self.IsActiveWalkLimpTuned == active then
		return
	end
	self.IsActiveWalkLimpTuned = active

	local humanoid = self.Humanoid
	local rootPart = self.RootPart

	if active then
		self:_ensureRootNoCollision()
		if not self.FootIK and rootPart and self.LowerTorso then
			self.FootIK = ProceduralFootIK.new(self.Character, rootPart, self.LowerTorso)
		end
		if self.FootIK then
			self.FootIK:Reset()
		end
		self.SpringRollPos = 0.0
		self.SpringRollVel = 0.0
		self.SpringPitchPos = 0.0
		self.SpringPitchVel = 0.0
		self.PelvisBouncePos = 0.0
		self.PelvisBounceVel = 0.0
		self.SmoothedHipTwist = 0.0
		self.LimpSmoothedLoad = 0.0
		self.LimpTripTimer = 0.0
		self.LimpTripDir = 1
		self.LimpTripCooldown = 1.4 + math.random() * 1.4
		self.IsCatchStepping = false
		self.CatchStepHoldTimer = 0.0
		self.CatchStepCooldown = 0.20
		self.WasPlayerSteering = false

		local limpCfg = RagdollConfig.Limp
		for _, joint in self.Joints do
			local tuning = if joint.Group == "Root"
				then self:_getEffectiveTuning("ActiveWalk", "Root")
				elseif joint.Group == "Core" then limpCfg.Core
				elseif joint.Group == "UpperLimbs" then limpCfg.UpperLimbs
				else limpCfg.LowerLimbs

			self:_writeConstraintTuning(
				joint,
				tuning.IsKinematic,
				tuning.MaxTorque,
				tuning.MaxForce,
				tuning.AngularStrength,
				tuning.AngularDamping,
				tuning.LinearStrength,
				tuning.LinearDamping
			)
		end
		self:_syncJumpPermission()
	else
		self:_clearProceduralTransforms()
		if self.FootIK then
			self.FootIK:Reset()
		end
		if self.IsLocalOwner and humanoid and humanoid.Health > 0 then
			humanoid.WalkSpeed = self.OriginalWalkSpeed
			humanoid.AutoRotate = self.OriginalAutoRotate
			if self.IsCatchStepping then
				humanoid:Move(Vector3.zero, false)
			end
		end
		self.IsCatchStepping = false
		self.CatchStepHoldTimer = 0.0
		self.LimpTripTimer = 0.0

		if self.InternalState == "ActiveWalk" then
			for _, joint in self.Joints do
				local tuning = self:_getEffectiveTuning("ActiveWalk", joint.Group)
				self:_writeConstraintTuning(
					joint,
					tuning.IsKinematic,
					tuning.MaxTorque,
					tuning.MaxForce,
					tuning.AngularStrength,
					tuning.AngularDamping,
					tuning.LinearStrength,
					tuning.LinearDamping
				)
			end
		end
		self:_syncJumpPermission()
	end
end

local function computeLimpArmPose(
	armSide: number,
	isHurtSide: boolean,
	bothHurt: boolean,
	visSev: number,
	load: number,
	breath: number,
	micro: number,
	stepCounter: number
): (number, number, number, number, number)
	if bothHurt then
		local braceOut = 0.36 + visSev * 0.24 + load * 0.22
		return 0.32 + visSev * 0.24 + (armSide * stepCounter * 1.45) + load * 0.18 + micro,
			armSide * (braceOut + micro),
			-armSide * (0.14 + load * 0.10),
			0.72 + visSev * 0.38 + load * 0.24,
			-0.18 + micro
	elseif isHurtSide then
		-- Injured-side arm guards inward across hip/lower ribs while torso lurches over bad leg
		return 0.44 + visSev * 0.24 + load * 0.22 + breath * 0.4,
			armSide * -(0.06 + visSev * 0.10 + load * 0.08),
			armSide * (0.36 + visSev * 0.18),
			0.88 + visSev * 0.40 + load * 0.22,
			0.16 + micro * 0.5
	else
		-- Healthy-side arm flares high/wide as counterbalance to catch sideways weight drops
		return (-armSide * stepCounter * 1.85) + (load * 0.48 * visSev) + 0.12 + micro,
			armSide * (0.34 + visSev * 0.28 + load * 0.36 + micro),
			-armSide * (0.10 + load * 0.12),
			0.42 + load * 0.34 + visSev * 0.14,
			-0.20 + micro
	end
end

function ActiveRagdollController:_stepLimpMotion(dt: number)
	local cfg = RagdollConfig.Limp
	local bal = RagdollConfig.ActiveBalance
	local slopeCfg = RagdollConfig.SlopePhysics
	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	local leftInj = self.EffectiveLeftInjury
	local rightInj = self.EffectiveRightInjury
	if leftInj <= 0.0 and rightInj <= 0.0 then
		return
	end

	local stepDt = math.min(dt, 0.033)
	self.MotionClock += dt
	local t = self.MotionClock
	local seed = self.NoiseSeed

	local bothInjured = leftInj > 0.0 and rightInj > 0.0
	local injuredSide = if bothInjured then 0 else (if leftInj > rightInj then -1 else 1)
	local sev = math.max(leftInj, rightInj)
	local avgSev = (leftInj + rightInj) * 0.5
	local visSev = math.clamp(0.45 + sev * 0.55, 0.0, 1.0)
	local avgVisSev = math.clamp(0.45 + avgSev * 0.55, 0.0, 1.0)

	local localForward = -self.SmoothedLocalVel.Z
	local localRight = self.SmoothedLocalVel.X
	local planarSpeed = math.sqrt(localForward * localForward + localRight * localRight)
	local moveFactor = math.clamp((planarSpeed - 0.30) / 2.8, 0.0, 1.0)
	local isGrounded = self:_isCharacterGrounded()
	local playerSteering = self:_isIntentionalSteering(planarSpeed)

	local slopeAngleDeg, downhillDir, slopeLeanPitch, slopeLeanRoll =
		self:_applySlopeGravityAndLean(dt, isGrounded, 0.72 * visSev)

	-- Compute Root transform from overdamped antalgic state first so 2-Bone FootIK solves from exact hip sockets
	local idleWeightShiftX = if not bothInjured
		then -injuredSide * cfg.IdleWeightShiftStuds * visSev * (1.0 - moveFactor * 0.45)
		else 0.0
	local pelvisShiftX = math.clamp(idleWeightShiftX + self.SpringRollPos * 0.22, -0.24, 0.24)
	local baseCrouchDip = if bothInjured then (0.11 + avgVisSev * 0.14) else (0.06 + visSev * 0.08)
	local pelvisDip = baseCrouchDip + (self.LimpSmoothedLoad * cfg.DipStuds * visSev) + self.PelvisBouncePos
	local swingHike = if not bothInjured and self.FootIK
		then (if injuredSide == -1 then self.FootIK.LeftLeg.StepProgress else self.FootIK.RightLeg.StepProgress)
		else 0.0
	local hipHikeRoll = if not bothInjured and swingHike > 0.01 and swingHike < 0.99
		then injuredSide * math.sin(swingHike * math.pi) * 0.14 * visSev
		else 0.0
	local pelvisRoll = math.clamp(
		self.SpringRollPos * 0.34 + hipHikeRoll + (if not bothInjured then -injuredSide * 0.05 * visSev else 0.0),
		-0.26,
		0.26
	)
	local hipTwist = self.SmoothedHipTwist

	local limpScale = self:_getAvatarLegScale()
	local standLift = if self.FootIK then self.FootIK:GetStandLift(dt, isGrounded) else 0.0
	local rootTransform = CFrame.new(pelvisShiftX * limpScale, standLift - pelvisDip * limpScale, 0.0)
		* CFrame.Angles(self.SpringPitchPos * 0.22, hipTwist, pelvisRoll)

	local joints = self.JointsByName
	local footIK = self.FootIK
	local leftSwingArc = 0.0
	local rightSwingArc = 0.0
	local justPlantedSide = 0

	if footIK then
		local legIK = footIK:Step(dt, rootTransform, isGrounded, math.max(sev * 0.55, 0.35), downhillDir, slopeAngleDeg, {
			LeftInjury = leftInj,
			RightInjury = rightInj,
			JitterScale = 0.45,
		})
		self:_setAbsoluteTransform(joints.LeftHip, legIK.LeftHip)
		self:_setAbsoluteTransform(joints.LeftKnee, legIK.LeftKnee)
		self:_setAbsoluteTransform(joints.LeftAnkle, legIK.LeftAnkle)
		self:_setAbsoluteTransform(joints.RightHip, legIK.RightHip)
		self:_setAbsoluteTransform(joints.RightKnee, legIK.RightKnee)
		self:_setAbsoluteTransform(joints.RightAnkle, legIK.RightAnkle)

		local twistAlpha = 1.0 - math.exp(-11.0 * dt)
		self.SmoothedHipTwist += (legIK.HipTwistBias - self.SmoothedHipTwist) * twistAlpha
		leftSwingArc = legIK.LeftSwingArc
		rightSwingArc = legIK.RightSwingArc
		justPlantedSide = legIK.JustPlantedSide
	end

	-- Synchronize heavy torso lurch, forward pain hunch, Mode-X miring sway, and speed hitch
	local rawInjuredLoad = 0.0
	local rawTargetRoll = 0.0
	local rawTargetPitch = 0.0
	local walkSpeedHitch = 1.0

	if bothInjured then
		rawInjuredLoad = math.max(rightSwingArc * leftInj, leftSwingArc * rightInj) * moveFactor
		rawTargetRoll = ((rightSwingArc * leftInj) - (leftSwingArc * rightInj)) * cfg.AntalgicLeanRad * 1.45
		rawTargetPitch = -(cfg.ForwardHunchRad * avgVisSev * (0.58 + 0.72 * rawInjuredLoad))

		if justPlantedSide ~= 0 then
			local plantInj = if justPlantedSide == -1 then leftInj else rightInj
			self.PelvisBounceVel += 0.90 + plantInj * 0.85
			self.SpringRollVel += -justPlantedSide * (0.68 + plantInj * 0.64)
			self.SpringPitchVel -= 0.36 + plantInj * 0.30
		end
	else
		local healthySwingArc = if injuredSide == 1 then leftSwingArc else rightSwingArc
		rawInjuredLoad = healthySwingArc * moveFactor

		local idleReliefRoll = injuredSide * 0.09 * visSev * (1.0 - moveFactor)
		local activeAntalgicRoll = -injuredSide * cfg.AntalgicLeanRad * visSev * (0.28 * moveFactor + 0.95 * rawInjuredLoad)
		rawTargetRoll = idleReliefRoll + activeAntalgicRoll
		rawTargetPitch = -(cfg.ForwardHunchRad * visSev * (0.40 + 0.78 * rawInjuredLoad))

		if justPlantedSide == injuredSide then
			self.PelvisBounceVel += 0.95 + visSev * 0.85
			self.SpringRollVel += -injuredSide * (0.75 + visSev * 0.72)
			self.SpringPitchVel -= 0.42 + visSev * 0.36
		end
	end

	-- Blend Mode-X miring-miring organic weave onto antalgic limp lean
	local swayRollWave = sampleOrganicWave(t, seed + 5.2, 0.85, 1.85)
	local swayPitchWave = sampleOrganicWave(t, seed + 17.8, 0.78, 1.65)
	local swayStrength = (0.35 + 0.65 * moveFactor) * visSev
	local turnBank = math.clamp(-self.SmoothedYawRate * 0.12, -0.22, 0.22)
	local breathMicro = math.sin(t * 2.8) * 0.028 * visSev

	rawTargetRoll += turnBank + breathMicro + (swayRollWave * cfg.SwayRollRad * swayStrength) + slopeLeanRoll
	rawTargetPitch += (swayPitchWave * cfg.SwayPitchRad * swayStrength) + slopeLeanPitch

	local loadAlpha = 1.0 - math.exp(-11.0 * dt)
	self.LimpSmoothedLoad += (rawInjuredLoad - self.LimpSmoothedLoad) * loadAlpha
	local load = self.LimpSmoothedLoad

	-- Periodic "kesandung" trip: foot catches or turns destabilize balance into sharp stumble + arm flail
	if self.LimpTripTimer > 0.0 then
		self.LimpTripTimer = math.max(0.0, self.LimpTripTimer - dt)
	elseif isGrounded and moveFactor > 0.32 and self.PostRecoveryGraceTimer <= 0.0 then
		local slopeFactor = if slopeAngleDeg >= slopeCfg.MinSlopeAngleDeg then 0.40 else 0.0
		self.LimpTripCooldown -= dt * (1.0 + sev * 0.45 + math.abs(self.SmoothedYawRate) * 0.45 + slopeFactor)
		local hurtPlanted = (bothInjured and justPlantedSide ~= 0) or (not bothInjured and justPlantedSide == injuredSide)
		local sharpWhip = math.abs(self.SmoothedYawRate) > 1.9
		if self.LimpTripCooldown <= 0.0 and (hurtPlanted or sharpWhip) then
			self.LimpTripTimer = cfg.TripDuration
			self.LimpTripDir = if injuredSide ~= 0
				then injuredSide
				elseif justPlantedSide ~= 0 then justPlantedSide
				elseif math.random() < 0.5 then -1 else 1
			self.LimpTripCooldown = cfg.TripCooldownMin + math.random() * (cfg.TripCooldownMax - cfg.TripCooldownMin)

			self.PelvisBounceVel += 1.35
			self.SpringPitchVel -= 1.95 + sev * 0.55
			self.SpringRollVel += -self.LimpTripDir * (1.45 + sev * 0.45)
			self.CatchStepCooldown = 0.0

			if self.IsLocalOwner then
				local lookFlat = Vector3.new(rootPart.CFrame.LookVector.X, 0.0, rootPart.CFrame.LookVector.Z)
				local rightFlat = Vector3.new(rootPart.CFrame.RightVector.X, 0.0, rootPart.CFrame.RightVector.Z)
				if lookFlat.Magnitude > 0.01 and rightFlat.Magnitude > 0.01 then
					local tripImpulse = (lookFlat.Unit * 2.6 - rightFlat.Unit * (self.LimpTripDir * 1.6)) * rootPart.AssemblyMass
					rootPart:ApplyImpulse(tripImpulse)
				end
			end
		end
	end

	local tripAlpha = if self.LimpTripTimer > 0.0
		then math.sin(math.clamp(self.LimpTripTimer / math.max(cfg.TripDuration, 0.05), 0.0, 1.0) * math.pi)
		else 0.0

	-- Overdamped 2nd-order integrators (zeta ~ 1.12 > 1.0) give heavy weight collapse with zero springy bounce
	local rollAcc = (rawTargetRoll - self.SpringRollPos) * 28.0 - self.SpringRollVel * 11.8
	self.SpringRollVel = math.clamp(self.SpringRollVel + rollAcc * stepDt, -4.6, 4.6)
	self.SpringRollPos = math.clamp(self.SpringRollPos + self.SpringRollVel * stepDt, -0.40, 0.40)

	local pitchAcc = (rawTargetPitch - self.SpringPitchPos) * 28.0 - self.SpringPitchVel * 11.8
	self.SpringPitchVel = math.clamp(self.SpringPitchVel + pitchAcc * stepDt, -4.6, 4.6)
	self.SpringPitchPos = math.clamp(self.SpringPitchPos + self.SpringPitchVel * stepDt, -0.46, 0.20)

	local bounceAcc = (0.0 - self.PelvisBouncePos) * 44.0 - self.PelvisBounceVel * 15.2
	self.PelvisBounceVel = math.clamp(self.PelvisBounceVel + bounceAcc * stepDt, -3.5, 3.5)
	self.PelvisBouncePos = math.clamp(self.PelvisBouncePos + self.PelvisBounceVel * stepDt, 0.0, 0.32)

	local targetTorsoRoll = self.SpringRollPos
	local targetTorsoPitch = self.SpringPitchPos

	local driftRoll = (if not bothInjured then -injuredSide * (0.38 * load + 0.14) else 0.0)
		+ (swayRollWave * 0.65)
	local catchSpeed = self:_stepEuphoriaCatchAndDrift(
		dt,
		isGrounded,
		planarSpeed > 0.8,
		playerSteering,
		slopeAngleDeg,
		downhillDir,
		targetTorsoRoll,
		targetTorsoPitch,
		driftRoll,
		cfg.LateralDriftStrength * visSev,
		3.5,
		false
	)

	if self.IsLocalOwner then
		local autoRotateOwnedExternally = self.IsCatchStepping
			or self.DuelLocked
			or self.Character:GetAttribute(SURVIVAL_ATTR.DuelLockedOn) == true
			or self.WasHoldingFirearm
			or self.WeaponAimPitch ~= nil
			or self.AlsOwnsAutoRotate
		if not autoRotateOwnedExternally and humanoid.AutoRotate ~= self.OriginalAutoRotate then
			humanoid.AutoRotate = self.OriginalAutoRotate
		end
		if catchSpeed then
			humanoid.WalkSpeed = catchSpeed
		else
			if bothInjured then
				walkSpeedHitch = 1.0 - (cfg.StrideHitchRatio * avgVisSev * load * 0.90)
			else
				local injuredSwingArc = if injuredSide == 1 then rightSwingArc else leftSwingArc
				walkSpeedHitch = 1.0 + (injuredSwingArc * moveFactor * visSev * 0.14) - (load * visSev * cfg.StrideHitchRatio)
			end

			local baseLimpSpeed = if bothInjured
				then self.OriginalWalkSpeed * (1.0 - avgSev * cfg.BothLegsSpeedReduction)
				else self.OriginalWalkSpeed * (1.0 - sev * cfg.MaxSpeedReduction)
			local vitalityScale = if self.HitReaction then self.HitReaction:GetLimpSpeedScale() else 1.0
			humanoid.WalkSpeed = math.max(2.2, baseLimpSpeed * walkSpeedHitch * (1.0 - 0.34 * tripAlpha) * vitalityScale)
		end
	end

	local hurtShoulderTwist = if not bothInjured
		then injuredSide * (0.10 + 0.18 * load) * visSev
		else 0.0
	local painShiver = math.sin(t * 21.0) * 0.016 * math.max(load * visSev, tripAlpha)

	-- Head drops heavily in pain grimace on hurt-leg weight spikes and mid-kesandung
	local headLevelPitch = -(targetTorsoPitch + pelvisRoll * 0.08) * 0.52
		- (0.10 + 0.26 * load) * visSev
		- (0.24 * tripAlpha)
		+ breathMicro * 0.8
	local headLevelRoll = -(targetTorsoRoll + pelvisRoll) * (bal.HorizonLevelGain * 0.65)
		+ (if not bothInjured then injuredSide * (0.08 - 0.18 * load) * visSev else 0.0)
		+ painShiver
	local headPainYaw = -targetTorsoRoll * 0.24
		+ (if not bothInjured then -injuredSide * 0.18 * load * visSev else 0.0)

	local leftArmMicro = sampleOrganicWave(t, seed + 47.2, 0.55, 1.2) * 0.06
	local rightArmMicro = sampleOrganicWave(t, seed + 83.6, 0.50, 1.15) * 0.06
	local armStepCounter = self.SmoothedHipTwist * 1.45

	local leftShoulderPitch, leftShoulderRoll, leftShoulderYaw, leftElbowPitch, leftWristPitch =
		computeLimpArmPose(-1, injuredSide == -1, bothInjured, visSev, load, breathMicro, leftArmMicro, armStepCounter)
	local rightShoulderPitch, rightShoulderRoll, rightShoulderYaw, rightElbowPitch, rightWristPitch =
		computeLimpArmPose(1, injuredSide == 1, bothInjured, visSev, load, breathMicro, rightArmMicro, armStepCounter)

	-- Briefly fling arms outward/forward mid-kesandung to catch balance
	if tripAlpha > 0.01 then
		leftShoulderPitch += 0.55 * tripAlpha
		rightShoulderPitch += 0.55 * tripAlpha
		leftShoulderRoll -= 0.42 * tripAlpha
		rightShoulderRoll += 0.42 * tripAlpha
		leftElbowPitch = leftElbowPitch * (1.0 - 0.35 * tripAlpha)
		rightElbowPitch = rightElbowPitch * (1.0 - 0.35 * tripAlpha)
	end

	self:_setAbsoluteTransform(joints.Root, rootTransform)
	self:_setAbsoluteTransform(
		joints.Waist,
		CFrame.Angles(targetTorsoPitch, -self.SmoothedHipTwist * 0.85 + hurtShoulderTwist, targetTorsoRoll)
	)
	self:_setAbsoluteTransform(joints.Neck, CFrame.Angles(headLevelPitch, headPainYaw, headLevelRoll))
	if self.HitReaction and self.HitReaction:IsArmWounded(-1) then
		self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.identity)
		self:_setAbsoluteTransform(joints.LeftElbow, CFrame.identity)
		self:_setAbsoluteTransform(joints.LeftWrist, CFrame.identity)
	else
		self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.Angles(leftShoulderPitch, leftShoulderYaw, leftShoulderRoll))
		self:_setAbsoluteTransform(joints.LeftElbow, CFrame.Angles(math.clamp(leftElbowPitch, 0.14, 1.55), 0.0, 0.0))
		self:_setAbsoluteTransform(joints.LeftWrist, CFrame.Angles(leftWristPitch, 0.0, 0.08))
	end
	if self.HitReaction and self.HitReaction:IsArmWounded(1) then
		self:_setAbsoluteTransform(joints.RightShoulder, CFrame.identity)
		self:_setAbsoluteTransform(joints.RightElbow, CFrame.identity)
		self:_setAbsoluteTransform(joints.RightWrist, CFrame.identity)
	elseif self.Character:FindFirstChildOfClass("Tool") == nil then
		self:_setAbsoluteTransform(joints.RightShoulder, CFrame.Angles(rightShoulderPitch, rightShoulderYaw, rightShoulderRoll))
		self:_setAbsoluteTransform(joints.RightElbow, CFrame.Angles(math.clamp(rightElbowPitch, 0.14, 1.55), 0.0, 0.0))
		self:_setAbsoluteTransform(joints.RightWrist, CFrame.Angles(rightWristPitch, 0.0, -0.08))
	end
end

-- Humanoid's own balancing is too soft for a staggering body and rocks the root by up to 30 degrees.
-- Holding only the up axis leaves yaw free and makes every visible lean come from the balancer.
function ActiveRagdollController:_updateStumbleUpright(active: boolean)
	local align = self.StumbleUprightAlign
	if not active then
		if align then
			align.Enabled = false
		end
		return
	end

	local rootPart = self.RootPart
	if not self.IsLocalOwner or not rootPart or not rootPart.Parent then
		return
	end
	if not align or not align.Parent then
		local attachment = Instance.new("Attachment")
		attachment.Name = "StumbleUprightAttachment"
		attachment.CFrame = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.xAxis, Vector3.zAxis)
		attachment.Parent = rootPart

		local created = Instance.new("AlignOrientation")
		created.Name = "StumbleUprightAlign"
		created.Mode = Enum.OrientationAlignmentMode.OneAttachment
		created.AlignType = Enum.AlignType.PrimaryAxisParallel
		created.Attachment0 = attachment
		created.PrimaryAxis = Vector3.yAxis
		created.MaxTorque = 100000
		created.Responsiveness = 50
		created.Parent = rootPart
		align = created
		self.StumbleUprightAlign = created
	end
	(align :: AlignOrientation).Enabled = true
end

function ActiveRagdollController:_stepDrunkStumbleMotion(dt: number)
	local cfg = RagdollConfig.StumbleMotion
	local bal = RagdollConfig.ActiveBalance
	local slopeCfg = RagdollConfig.SlopePhysics
	local rootPart = self.RootPart
	local humanoid = self.Humanoid
	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	local stepDt = math.min(dt, 0.033)
	self.MotionClock += dt * cfg.SwaySpeedMultiplier
	local t = self.MotionClock
	local seed = self.NoiseSeed

	local lurchWave = sampleOrganicWave(t, seed + 37.4, 0.72, 1.55)

	local localForward = -self.SmoothedLocalVel.Z
	local localRight = self.SmoothedLocalVel.X
	local planarSpeed = math.sqrt(localForward * localForward + localRight * localRight)
	local isMoving = planarSpeed > 1.2
	local isGrounded = self:_isCharacterGrounded()
	local playerSteering = self:_isIntentionalSteering(planarSpeed)
	local standupRamp = if self.PostRecoveryGraceTimer > 0.0
		then math.clamp(1.0 - (self.PostRecoveryGraceTimer / math.max(RagdollConfig.PostRecoveryGraceTime, 0.1)) * 0.80, 0.20, 1.0)
		else 1.0
	local intensity = (if isMoving then 1.0 else cfg.IdleSwayIntensity) * standupRamp

	local slopeAngleDeg, downhillDir, slopeLeanPitch, slopeLeanRoll =
		self:_applySlopeGravityAndLean(dt, isGrounded, 1.0)

	local hasLimp = self.EffectiveLimpSide ~= "None"
	local leftInj = self.EffectiveLeftInjury
	local rightInj = self.EffectiveRightInjury
	local bothInj = leftInj > 0.0 and rightInj > 0.0
	local hurtSide = if not hasLimp or bothInj then 0 else (if leftInj > rightInj then -1 else 1)
	local hurtSev = math.max(leftInj, rightInj)

	-- Inertial pitch/roll lag reacts smoothly to starts, stops, and turns
	local forwardAccel = -self.SmoothedLocalAccel.Z
	local strafeAccel = self.SmoothedLocalAccel.X
	local inertiaPitch = math.clamp(forwardAccel * cfg.InertialLagGain, -0.28, 0.28)
	local inertiaRoll = math.clamp(-strafeAccel * cfg.InertialLagGain - self.SmoothedYawRate * 0.12, -0.30, 0.30)

	-- Pain and fatigue ease in so transitions never snap
	local stumbleMods = if self.HitReaction
		then self.HitReaction:GetStumbleModifiers(hasLimp)
		else { SwayScale = 1.0, DriftScale = 1.0, SpeedScale = 1.0, ExhaustDip = 0.0, AllowIdleStagger = true }
	local nowServer = Workspace:GetServerTimeNow()
	local painUntil = self.Character:GetAttribute(SURVIVAL_ATTR.PainStumbleUntil)
	local tiredUntil = self.Character:GetAttribute(SURVIVAL_ATTR.DuelExhaustUntil)
	local wantPain = if typeof(painUntil) == "number" and painUntil > nowServer then 1.0 else hurtSev
	local vitality = if self.HitReaction then (self.HitReaction:GetVitalityState()) else 1.0
	local wantTired = if typeof(tiredUntil) == "number" and tiredUntil > nowServer
		then 1.0
		else math.clamp((0.35 - vitality) / 0.35, 0.0, 1.0)
	self.PainLevel += (wantPain - self.PainLevel) * (1.0 - math.exp(-6.0 * dt))
	self.FatigueLevel += (wantTired - self.FatigueLevel) * (1.0 - math.exp(-2.5 * dt))
	local profile = StumbleBalance.GetProfile(self.PainLevel, self.FatigueLevel)

	-- Unsteadiness is a weak push on the balancer, so every sway ends in a step that answers it
	local steadyAim = if self.WasHoldingFirearm or self.WeaponAimPitch ~= nil then 0.4 else 1.0
	local swayScale = profile.SwayForce * stumbleMods.SwayScale * standupRamp * steadyAim
	local balanceForce = Vector3.new(
		sampleOrganicWave(t, seed + 3.1, 0.55, 1.30),
		0.0,
		sampleOrganicWave(t, seed + 19.7, 0.50, 1.20)
	) * swayScale
	if slopeCfg.Enabled and slopeAngleDeg >= slopeCfg.SlopeStepThresholdDeg then
		balanceForce += downhillDir * (math.sin(math.rad(slopeAngleDeg)) * 12.0)
	end
	if hurtSide ~= 0 then
		-- Weight falls toward the leg that cannot hold it
		balanceForce += rootPart.CFrame.RightVector * (hurtSide * hurtSev * 0.9)
	end

	-- The balancer thinks in reference-size studs; bodyScale converts to this avatar at the edges
	local bodyScale = self:_getAvatarLegScale()
	local balance = self.Balance
	if self.OwnerMode == "LocalPlayer" then
		if self.WasPlayerSteering and not playerSteering and planarSpeed >= bal.BrakingOvershootMinSpeed then
			StumbleBalance.Push(balance, rootPart.AssemblyLinearVelocity * (0.45 / bodyScale))
		end
		self.WasPlayerSteering = playerSteering
	end
	if isGrounded then
		local wallNormal = Vector3.new(self.WallBraceWorldNormal.X, 0.0, self.WallBraceWorldNormal.Z)
		StumbleBalance.StepBalance(balance, dt, {
			Force = balanceForce,
			LegCapacity = 0.45 + 0.275 * (self.LeftLegStrength + self.RightLegStrength),
			Fatigue = self.FatigueLevel,
			WallNormal = if self.WallBraceActive and self.WallBraceBlend > 0.35 and wallNormal.Magnitude > 0.05
				then wallNormal.Unit
				else nil,
		})
	end
	if balance.IsLost or not isGrounded then
		StumbleBalance.Rescue(balance, dt)
	end

	local leanRoll, leanPitch = StumbleBalance.GetLean(balance, rootPart.CFrame)
	-- The balancer already leans against its own braking, so walking inertia must not count it twice
	local inertiaScale = if balance.IsStepping then 0.15 else 1.0
	local rawTargetRoll = leanRoll * 1.2 + inertiaRoll * inertiaScale + slopeLeanRoll * 0.4
	local rawTargetPitch = leanPitch * 1.2 + inertiaPitch * inertiaScale + slopeLeanPitch * 0.4 - 0.04
	if hurtSide ~= 0 then
		rawTargetRoll += -hurtSide * (0.14 * hurtSev)
	end
	if hasLimp then
		rawTargetPitch -= 0.12 * hurtSev
	end

	self.BreathPhase += dt * profile.BreathHz * math.pi * 2.0
	-- Negative pitch is a forward hunch
	rawTargetPitch += -profile.HunchRad + math.sin(self.BreathPhase) * profile.BreathRad

	self.SpringRollPos, self.SpringRollVel = StumbleBalance.Spring(
		self.SpringRollPos, self.SpringRollVel, rawTargetRoll, profile.Stiffness, profile.RollDamping, dt
	)
	self.SpringPitchPos, self.SpringPitchVel = StumbleBalance.Spring(
		self.SpringPitchPos, self.SpringPitchVel, rawTargetPitch, profile.Stiffness, profile.PitchDamping, dt
	)

	-- Irregular knee give-way sells both injury and exhaustion
	self.BuckleTimer -= dt
	if self.BuckleTimer <= 0.0 then
		self.BuckleTimer = profile.BuckleInterval * (0.6 + math.random() * 0.8)
		if self.PainLevel > 0.2 or self.FatigueLevel > 0.2 then
			self.PelvisBounceVel += profile.BuckleKick
		end
	end

	local bounceAcc = (0.0 - self.PelvisBouncePos) * 52.0 - self.PelvisBounceVel * 16.0
	self.PelvisBounceVel = math.clamp(self.PelvisBounceVel + bounceAcc * stepDt, -3.0, 3.0)
	self.PelvisBouncePos = math.clamp(self.PelvisBouncePos + self.PelvisBounceVel * stepDt, 0.0, 0.24)

	local targetTorsoRoll = self.SpringRollPos
	local targetTorsoPitch = self.SpringPitchPos

	local rawDanger = if bal.Enabled then StumbleBalance.GetDanger(balance) else 0.0
	-- Panic arrives at once and fades slowly
	local dangerRate = if rawDanger > self.SmoothedDanger then 16.0 else 4.0
	self.SmoothedDanger += (rawDanger - self.SmoothedDanger) * (1.0 - math.exp(-dangerRate * dt))
	local danger = self.SmoothedDanger

	local walkScale = math.clamp(self.OriginalWalkSpeed / 16.0, 0.55, 1.0)
	local steerSpeed = math.max(3.5, (cfg.BaseWalkSpeed + lurchWave * cfg.SpeedLurchAmplitude) * walkScale)
	local catchSpeed: number? = nil
	if self.IsLocalOwner then
		-- Player input bends the stagger instead of cancelling it
		local moveVel = balance.StepVelocity * bodyScale + self.StumbleIntent * (steerSpeed * profile.SpeedScale * 0.6)
		if isGrounded and balance.StepVelocity.Magnitude > 0.8 and moveVel.Magnitude > 0.1 then
			self.IsCatchStepping = true
			self.CatchStepDir = moveVel.Unit
			catchSpeed = moveVel.Magnitude
			humanoid.AutoRotate = false
		elseif self.IsCatchStepping then
			self.IsCatchStepping = false
			self.CatchStepHoldTimer = 0.0
			humanoid:Move(self.StumbleIntent, false)
		end
	end
	if self.IsLocalOwner then
		local autoRotateOwnedExternally = self.IsCatchStepping
			or self.DuelLocked
			or self.Character:GetAttribute(SURVIVAL_ATTR.DuelLockedOn) == true
			or self.WasHoldingFirearm
			or self.WeaponAimPitch ~= nil
			or self.AlsOwnsAutoRotate
		if not autoRotateOwnedExternally and humanoid.AutoRotate ~= self.OriginalAutoRotate then
			humanoid.AutoRotate = self.OriginalAutoRotate
		end
		if catchSpeed then
			humanoid.WalkSpeed = catchSpeed
		else
			-- Injured legs compound into a heavy slow stagger in Mode X
			local limpScale = if hasLimp then 1.0 - hurtSev * 0.48 else 1.0
			humanoid.WalkSpeed = math.max(2.0, steerSpeed * limpScale * stumbleMods.SpeedScale * profile.SpeedScale)
		end
	end

	-- Pelvis hinge & balance crouch: compute Root transform first so 2-Bone FootIK solves from exact hip sockets
	-- Hips travel with the fall and carry a third of the lean, so the whole body topples and not just the chest
	local pelvisRoll = math.clamp(targetTorsoRoll * 0.34, -0.22, 0.22)
	local pelvisPitch = math.clamp(targetTorsoPitch * 0.30, -0.22, 0.22)
	local localOffset = rootPart.CFrame:VectorToObjectSpace(balance.Offset)
	local pelvisShiftX = math.clamp(localOffset.X * 0.28, -0.34, 0.34) * bodyScale
	local pelvisShiftZ = math.clamp(localOffset.Z * 0.28, -0.34, 0.34) * bodyScale
	local pelvisDip = ((0.28 + 0.38 * math.abs(targetTorsoRoll)) * cfg.PelvisDipStuds * intensity
		+ (danger * bal.BalanceCrouchDipStuds)
		+ (if hasLimp then 0.06 * hurtSev else 0.0)
		+ stumbleMods.ExhaustDip
		+ self.PelvisBouncePos) * bodyScale
	local hipTwist = self.SmoothedHipTwist

	local standLift = if self.FootIK then self.FootIK:GetStandLift(dt, isGrounded) else 0.0
	local rootTransform = CFrame.new(pelvisShiftX, standLift - pelvisDip, pelvisShiftZ)
		* CFrame.Angles(pelvisPitch, hipTwist + targetTorsoRoll * 0.18, pelvisRoll)

	local joints = self.JointsByName
	local footIK = self.FootIK
	local stepCounterTwist = 0.0

	if footIK then
		local stumbleLimpProfile: ProceduralFootIK.LimpStepProfile? = if hasLimp
			then {
				LeftInjury = leftInj,
				RightInjury = rightInj,
				JitterScale = 1.0,
			}
			else nil
		local legIK = footIK:Step(dt, rootTransform, isGrounded, danger, downhillDir, slopeAngleDeg, stumbleLimpProfile, if balance.IsStepping then balance.Capture * bodyScale else nil)
		self:_setAbsoluteTransform(joints.LeftHip, legIK.LeftHip)
		self:_setAbsoluteTransform(joints.LeftKnee, legIK.LeftKnee)
		self:_setAbsoluteTransform(joints.LeftAnkle, legIK.LeftAnkle)
		self:_setAbsoluteTransform(joints.RightHip, legIK.RightHip)
		self:_setAbsoluteTransform(joints.RightKnee, legIK.RightKnee)
		self:_setAbsoluteTransform(joints.RightAnkle, legIK.RightAnkle)

		local twistAlpha = 1.0 - math.exp(-10.0 * dt)
		self.SmoothedHipTwist += (legIK.HipTwistBias - self.SmoothedHipTwist) * twistAlpha
		stepCounterTwist = self.SmoothedHipTwist

		-- Couple actual foot-plant events back into pelvis knee cushion and hurt-leg impact buckles
		if legIK.JustPlantedSide ~= 0 then
			local speedScale = math.clamp(planarSpeed / 10.0, 0.25, 1.15)
			local hurtPlantHit = hurtSide ~= 0 and legIK.JustPlantedSide == hurtSide
			local extraDip = if hurtPlantHit then 0.55 * hurtSev elseif hasLimp then 0.25 * hurtSev else 0.0
			self.PelvisBounceVel += 0.60 + speedScale * 0.42 + extraDip
			self.SpringRollVel += -legIK.JustPlantedSide * (0.38 + speedScale * 0.30 + extraDip * 0.8)
			self.SpringPitchVel -= math.clamp(localForward * 0.040, -0.28, 0.28) + extraDip * 0.45
		end
	else
		-- Safe fallback crouch stance for custom rigs missing standard R15 leg RigAttachments
		local fallbackKnee = cfg.KneeCrouchRad + (if bal.Enabled then danger * bal.BalanceCrouchKneeRad else 0.0)
		local fallbackHip = fallbackKnee * 0.55
		local fallbackWiden = 0.09 + (if bal.Enabled then danger * bal.StanceWidenRad else 0.0)
		self:_setAbsoluteTransform(joints.LeftHip, CFrame.Angles(fallbackHip, 0.05, -fallbackWiden - pelvisRoll * 0.4))
		self:_setAbsoluteTransform(joints.RightHip, CFrame.Angles(fallbackHip, -0.05, fallbackWiden - pelvisRoll * 0.4))
		self:_setAbsoluteTransform(joints.LeftKnee, CFrame.Angles(-fallbackKnee, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.RightKnee, CFrame.Angles(-fallbackKnee, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.LeftAnkle, CFrame.Angles(-(fallbackHip - fallbackKnee) * 0.72, 0.0, fallbackWiden * 0.58))
		self:_setAbsoluteTransform(joints.RightAnkle, CFrame.Angles(-(fallbackHip - fallbackKnee) * 0.72, 0.0, -fallbackWiden * 0.58))
	end

	-- Vestibular horizon leveling + delayed Perlin drift gives head heavy organic follow-through
	local headLevelPitch = (if bal.Enabled then -(targetTorsoPitch + pelvisRoll * 0.1) * bal.HorizonLevelGain else 0.0)
		- profile.HeadDroopRad
	local headLevelRoll = if bal.Enabled then -(targetTorsoRoll + pelvisRoll) * bal.HorizonLevelGain else 0.0
	local headLagRoll = sampleOrganicWave(t - 0.32, seed + 3.1, 0.55, 1.25) * cfg.HeadLagRollRad * intensity * 0.45
	local headLagPitch = sampleOrganicWave(t - 0.28, seed + 19.7, 0.48, 1.12) * cfg.HeadLagPitchRad * intensity * 0.45

	-- Independent Left & Right Perlin balance arms: asymmetric high counter-reach vs lower protective brace
	local leftLeanUrgency = math.clamp(targetTorsoRoll * 2.35, 0.0, 1.0)
	local rightLeanUrgency = math.clamp(-targetTorsoRoll * 2.35, 0.0, 1.0)
	local fwdDir = if planarSpeed > 0.35 then math.clamp(localForward / planarSpeed, -1.0, 1.0) else 0.0
	local backStepUrgency = math.max(0.0, -fwdDir) * math.clamp(planarSpeed / 6.0, 0.0, 1.0)

	local backTipReach = if bal.Enabled
		then (math.max(0.0, targetTorsoPitch - 0.04) + backStepUrgency * 0.48) * bal.BackwardSlipArmReachRad
		else 0.0
	local fwdTipBrace = if bal.Enabled then math.max(0.0, -targetTorsoPitch - 0.10) * 0.38 else 0.0

	local leftArmNoiseA = sampleOrganicWave(t, seed + 41.2, 0.85, 1.75)
	local leftArmNoiseB = sampleOrganicWave(t, seed + 53.7, 0.68, 1.48)
	local rightArmNoiseA = sampleOrganicWave(t, seed + 79.4, 0.78, 1.62)
	local rightArmNoiseB = sampleOrganicWave(t, seed + 91.8, 0.64, 1.41)

	local yawArmTrail = math.clamp(self.SmoothedYawRate * 0.13, -0.28, 0.28)
	local speedArmScale = 0.55 + 0.45 * math.clamp(planarSpeed / 8.0, 0.0, 1.0)

	-- Opposite arm flares high as counterweight; same-side arm drops lower and braces forward
	local leftShoulderRoll = -math.clamp(
		0.18 + rightLeanUrgency * 0.62 + leftLeanUrgency * 0.14 + danger * 0.22 + leftArmNoiseB * 0.14,
		0.08,
		1.25
	)
	local rightShoulderRoll = math.clamp(
		0.18 + leftLeanUrgency * 0.62 + rightLeanUrgency * 0.14 + danger * 0.22 + rightArmNoiseB * 0.14,
		0.08,
		1.25
	)

	local leftShoulderPitch = math.clamp(
		(leftArmNoiseA * (0.24 + rightLeanUrgency * 0.32) * speedArmScale)
			- (stepCounterTwist * 1.15)
			+ yawArmTrail
			+ backTipReach * (0.92 + leftArmNoiseB * 0.18)
			+ fwdTipBrace * 0.85
			+ leftLeanUrgency * 0.24,
		-0.75,
		1.25
	)
	local rightShoulderPitch = math.clamp(
		(rightArmNoiseA * (0.24 + leftLeanUrgency * 0.32) * speedArmScale)
			+ (stepCounterTwist * 1.15)
			- yawArmTrail
			+ backTipReach * (0.92 + rightArmNoiseB * 0.18)
			+ fwdTipBrace * 0.85
			+ rightLeanUrgency * 0.24,
		-0.75,
		1.25
	)

	local leftShoulderYaw = -0.10 + leftArmNoiseB * 0.14 - yawArmTrail * 0.45
	local rightShoulderYaw = 0.10 + rightArmNoiseB * 0.14 - yawArmTrail * 0.45

	-- High reaching counterweight arm extends slightly straighter; lower bracing arm bends protectively
	local baseElbow = bal.BaseElbowBendRad + (bal.DangerElbowBendRad - bal.BaseElbowBendRad) * danger
	local leftElbowPitch = math.clamp(
		baseElbow + leftLeanUrgency * 0.28 - rightLeanUrgency * 0.12 + backStepUrgency * 0.18 + leftArmNoiseB * 0.16,
		0.14,
		1.55
	)
	local rightElbowPitch = math.clamp(
		baseElbow + rightLeanUrgency * 0.28 - leftLeanUrgency * 0.12 + backStepUrgency * 0.18 + rightArmNoiseB * 0.16,
		0.14,
		1.55
	)

	-- Arms wheel out of phase only once the fall is real; a calm sway keeps them low
	local windmill = math.clamp((danger - 0.22) / 0.45, 0.0, 1.0)
	self.WindmillPhase = (self.WindmillPhase + dt * bal.WindmillSpeed * (0.45 + 0.55 * danger) * math.pi * 2.0) % (math.pi * 2.0)
	if windmill > 0.0 then
		local leftPhase = self.WindmillPhase
		local rightPhase = leftPhase + 2.3
		leftShoulderPitch += (0.30 + math.sin(leftPhase) * bal.WindmillAmplitudeRad) * windmill
		rightShoulderPitch += (0.30 + math.sin(rightPhase) * bal.WindmillAmplitudeRad) * windmill
		leftShoulderRoll -= (0.40 + math.cos(leftPhase) * bal.WindmillAmplitudeRad * 0.6) * windmill
		rightShoulderRoll += (0.40 + math.cos(rightPhase) * bal.WindmillAmplitudeRad * 0.6) * windmill
	end

	-- Softly relaxed moving wrists complement low forearm torque for natural trailing hands
	local leftWristPitch = -0.14 + leftArmNoiseA * 0.16
	local leftWristRoll = 0.08 + leftArmNoiseB * 0.14
	local rightWristPitch = -0.14 + rightArmNoiseA * 0.16
	local rightWristRoll = -0.08 + rightArmNoiseB * 0.14

	-- Tired arms hang, hurt arms react harder
	leftShoulderPitch *= profile.ArmGain
	rightShoulderPitch *= profile.ArmGain
	leftShoulderRoll *= profile.ArmGain
	rightShoulderRoll *= profile.ArmGain

	-- When single-leg hurt inside Mode X, hurt-side arm periodically guards hip/ribs unless flailing in extreme danger
	if hurtSide ~= 0 then
		local guardBlend = math.clamp(hurtSev * 0.72 * (1.0 - danger * 0.65), 0.0, 0.72)
		local gPitch, gRoll, gYaw, gElbow, gWrist =
			computeLimpArmPose(hurtSide, true, false, hurtSev, danger, 0.0, 0.0, stepCounterTwist)
		if hurtSide == -1 then
			leftShoulderPitch += (gPitch - leftShoulderPitch) * guardBlend
			leftShoulderRoll += (gRoll - leftShoulderRoll) * guardBlend
			leftShoulderYaw += (gYaw - leftShoulderYaw) * guardBlend
			leftElbowPitch += (gElbow - leftElbowPitch) * guardBlend
			leftWristPitch += (gWrist - leftWristPitch) * guardBlend
		else
			rightShoulderPitch += (gPitch - rightShoulderPitch) * guardBlend
			rightShoulderRoll += (gRoll - rightShoulderRoll) * guardBlend
			rightShoulderYaw += (gYaw - rightShoulderYaw) * guardBlend
			rightElbowPitch += (gElbow - rightElbowPitch) * guardBlend
			rightWristPitch += (gWrist - rightWristPitch) * guardBlend
		end
	end

	self:_setAbsoluteTransform(joints.Root, rootTransform)
	local shieldBreakPlaying = self:_isBlenderCombatAnimActive("Duel_ShieldBreakStumble")
	if shieldBreakPlaying ~= self.WasShieldBreakUpperTuned then
		self.WasShieldBreakUpperTuned = shieldBreakPlaying
		for _, joint in self.Joints do
			if joint.Group == "Core" or joint.Group == "UpperLimbs" then
				local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
					self:_resolveJointParams(self.CurrentMode, joint)
				self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
			end
		end
	end
	if shieldBreakPlaying then
		if self.HitReaction and self.HitReaction:IsArmWounded(-1) then
			self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.identity)
			self:_setAbsoluteTransform(joints.LeftElbow, CFrame.identity)
			self:_setAbsoluteTransform(joints.LeftWrist, CFrame.identity)
		end
		if self.HitReaction and self.HitReaction:IsArmWounded(1) then
			self:_setAbsoluteTransform(joints.RightShoulder, CFrame.identity)
			self:_setAbsoluteTransform(joints.RightElbow, CFrame.identity)
			self:_setAbsoluteTransform(joints.RightWrist, CFrame.identity)
		end
		return
	end

	self:_setAbsoluteTransform(
		joints.Waist,
		CFrame.Angles(targetTorsoPitch * 0.85, -stepCounterTwist * 0.85 - targetTorsoRoll * 0.22, targetTorsoRoll * 0.85)
	)
	self:_setAbsoluteTransform(
		joints.Neck,
		CFrame.Angles(headLevelPitch + headLagPitch, -targetTorsoRoll * 0.28, headLevelRoll + headLagRoll)
	)
	if self.HitReaction and self.HitReaction:IsArmWounded(-1) then
		self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.identity)
		self:_setAbsoluteTransform(joints.LeftElbow, CFrame.identity)
		self:_setAbsoluteTransform(joints.LeftWrist, CFrame.identity)
	else
		self:_setAbsoluteTransform(joints.LeftShoulder, CFrame.Angles(leftShoulderPitch, leftShoulderYaw, leftShoulderRoll))
		self:_setAbsoluteTransform(joints.LeftElbow, CFrame.Angles(leftElbowPitch, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.LeftWrist, CFrame.Angles(leftWristPitch, 0.0, leftWristRoll))
	end
	if self.HitReaction and self.HitReaction:IsArmWounded(1) then
		self:_setAbsoluteTransform(joints.RightShoulder, CFrame.identity)
		self:_setAbsoluteTransform(joints.RightElbow, CFrame.identity)
		self:_setAbsoluteTransform(joints.RightWrist, CFrame.identity)
	elseif self.Character:FindFirstChildOfClass("Tool") == nil then
		self:_setAbsoluteTransform(joints.RightShoulder, CFrame.Angles(rightShoulderPitch, rightShoulderYaw, rightShoulderRoll))
		self:_setAbsoluteTransform(joints.RightElbow, CFrame.Angles(rightElbowPitch, 0.0, 0.0))
		self:_setAbsoluteTransform(joints.RightWrist, CFrame.Angles(rightWristPitch, 0.0, rightWristRoll))
	end
end

end
