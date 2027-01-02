--!strict

-- Client-side 60-240Hz quadruped locomotion driver with World-Space Foot Pinning,
-- 2-bone analytical leg IK, dynamic YawRate turn spine-bending, pooled species footfall FX,
-- and Bipedal ALS vertical ground-conform Foot IK (zero quadruped stride conflict).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local ProceduralMonsterAnim = require(SurvivalShared:WaitForChild("ProceduralMonsterAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local PawPlanter = require(script.Parent:WaitForChild("PawPlanter"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local PerformanceTierClient = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("PerformanceTierClient"))

type QuadrupedAnimRig = ProceduralMonsterAnim.QuadrupedAnimRig
type LegAnimJoints = ProceduralMonsterAnim.LegAnimJoints
type LegJointOffsets = ProceduralMonsterAnim.LegJointOffsets
type SpeciesAnatomy = ProceduralMonsterAnim.SpeciesAnatomy
type WorldFootPin = ProceduralMonsterAnim.WorldFootPin

export type MonsterAnimClientOptions = {
	OnCameraTremor: ((dirWorld: Vector3, intensity: number) -> ())?,
}

export type MonsterAnimClient = {
	Destroy: (self: MonsterAnimClient) -> (),
}

type LegPinTracker = {
	Tag: string,
	IsRear: boolean,
	FootPart: BasePart?,
	SoleHeight: number,
	InStance: boolean,
	Initialized: boolean,
	PlantedXZ: Vector3,
	CurrentXZ: Vector3,
	LiftoffXZ: Vector3,
	LandingGoalXZ: Vector3,
	GroundY: number,
	LiftoffGroundY: number,
	TargetGroundY: number,
	GroundSlopeRad: number,
	LandingSampled: boolean,
	SettleElapsed: number,
	SettleDuration: number,
	LastStepSfxAt: number,
	IkControl: IKControl?,
	IkTarget: Attachment?,
	IkInitAttempted: boolean,
	OnGround: boolean,
	-- Foot part rotation under a level body, because imported meshes can face backwards
	FootRest: CFrame,
}

type TrackedMonster = {
	Model: Model,
	RootPart: BasePart,
	Joints: QuadrupedAnimRig,
	Anatomy: SpeciesAnatomy,
	LeftTendonPart: BasePart?,
	RightTendonPart: BasePart?,
	SpeciesId: string,
	PlantedClips: boolean,
	TurnRadius: number,
	PawRests: { Vector3 },
	StepLock: boolean,
	StepLockUntil: number,
	Paws: { PawPlanter.Paw },
	LockPos: Vector3,
	LockYaw: number,
	LockVelocity: Vector3,
	LockYawRate: number,
	LockSampledAt: number,
	LockShownRoot: CFrame,
	Scale: number,
	WalkSpeedRef: number,
	RunSpeedRef: number,
	LastSamplePos: Vector3,
	LastFramePos: Vector3,
	SmoothVelDirXZ: Vector3,
	PosWindowElapsed: number,
	WindowSpeed: number,
	SmoothedSpeed: number,
	LastYaw: number,
	SmoothedYawRate: number,
	StridePhase: number,
	IdleClock: number,
	LastTelegraph: string,
	TelegraphStartClock: number,
	LodBucket: number,
	Legs: {
		FL: LegPinTracker,
		FR: LegPinTracker,
		RL: LegPinTracker,
		RR: LegPinTracker,
	},
}

type DustRingSlot = {
	Part: Part,
	Active: boolean,
	Elapsed: number,
	Duration: number,
	StartRadius: number,
	EndRadius: number,
	Origin: Vector3,
}

local ATTR = SurvivalTypes.Attributes
local TAU = math.pi * 2.0
local DUST_POOL_SIZE = 14
local BEHEMOTH_TREMOR_RADIUS = 28.0
local FOOTSTEP_AUDIO_MAX_DIST = 74.0
local IDLE_VOICE_MAX_DIST = 65.0
-- A pack must not growl in chorus
local IDLE_VOICE_SHARED_GAP_SEC = 1.6
local DUST_MAX_DIST = 82.0
-- Radians per stud of lift, about 20 degrees at the top of a step
local SWING_TOE_DROP = 1.0

local MonsterAnimClient = {}
MonsterAnimClient.__index = MonsterAnimClient
local nextMonsterLodBucket = 0

local function findAnimConstraint(model: Model, jointName: string): AnimationConstraint?
	for _, desc in model:GetDescendants() do
		if desc:IsA("AnimationConstraint") and desc.Name == jointName then
			return desc
		end
	end
	return nil
end

local function collectLegJoints(model: Model, tag: string): LegAnimJoints
	return {
		Hip = findAnimConstraint(model, tag .. "_Hip"),
		Knee = findAnimConstraint(model, tag .. "_Knee"),
		Ankle = findAnimConstraint(model, tag .. "_Ankle"),
	}
end

local function measureSoleHeight(_footPart: BasePart?, _ankleConstraint: AnimationConstraint?, fallbackSole: number): number
	-- Use exact Z-up Blender sole clearance directly because glTF MeshPart local axes carry import rotation
	return fallbackSole + 0.02
end

local function extractYawFromLook(lookVec: Vector3): number
	return math.atan2(-lookVec.X, -lookVec.Z)
end

local function angleDiffRad(cur: number, prev: number): number
	return ((cur - prev + math.pi) % TAU) - math.pi
end

local function makeLegTracker(
	model: Model,
	tag: string,
	isRear: boolean,
	legJoints: LegAnimJoints,
	jOff: LegJointOffsets,
	initPos: Vector3,
	initGroundY: number
): LegPinTracker
	local rawFoot = model:FindFirstChild(tag .. "_Foot")
	local footPart: BasePart? = if rawFoot and rawFoot:IsA("BasePart") then rawFoot else nil
	local soleH = measureSoleHeight(footPart, legJoints.Ankle, jOff.SoleHeight)
	local xz = Vector3.new(initPos.X, 0.0, initPos.Z)
	return {
		Tag = tag,
		IsRear = isRear,
		FootPart = footPart,
		SoleHeight = soleH,
		InStance = true,
		Initialized = false,
		PlantedXZ = xz,
		CurrentXZ = xz,
		LiftoffXZ = xz,
		LandingGoalXZ = xz,
		GroundY = initGroundY,
		LiftoffGroundY = initGroundY,
		TargetGroundY = initGroundY,
		GroundSlopeRad = 0.0,
		LandingSampled = false,
		SettleElapsed = 0.0,
		SettleDuration = 0.0,
		LastStepSfxAt = -10.0,
		IkControl = nil,
		IkTarget = nil,
		IkInitAttempted = false,
		OnGround = true,
		FootRest = CFrame.identity,
	}
end

-- X and Z from the root, Y is the paw centre over the ground. Order FL FR RL RR
-- Measured on the built Hound rig, which the Alpha shares
local HOUND_PAW_RESTS = {
	Vector3.new(-1.22, 0.307, -1.83),
	Vector3.new(1.22, 0.307, -1.83),
	Vector3.new(-1.16, 0.337, 1.34),
	Vector3.new(1.16, 0.337, 1.34),
}
local PAW_RESTS: { [string]: { Vector3 } } = {
	StalkerHound = HOUND_PAW_RESTS,
	NocturnalAlphaHound = HOUND_PAW_RESTS,
	RukoLurker = {
		Vector3.new(-1.30, 0.285, -1.88),
		Vector3.new(1.30, 0.285, -1.88),
		Vector3.new(-1.12, 0.342, 1.30),
		Vector3.new(1.12, 0.342, 1.30),
	},
	CiliwungCrawler = {
		Vector3.new(-1.825, 0.224, -1.655),
		Vector3.new(1.825, 0.224, -1.655),
		Vector3.new(-1.763, 0.229, 1.528),
		Vector3.new(1.763, 0.229, 1.528),
	},
	ArmoredBehemoth = {
		Vector3.new(-1.78, 0.36, -1.87),
		Vector3.new(1.78, 0.36, -1.87),
		Vector3.new(-1.68, 0.39, 1.56),
		Vector3.new(1.68, 0.39, 1.56),
	},
}
local RIG_ROOT_HEIGHTS: { [string]: number } = { CiliwungCrawler = 1.9, ArmoredBehemoth = 4.3 }
local RIG_ROOT_HEIGHT = 2.6
-- An enabled IKControl still bends the leg at weight 0, so it is switched off below this
local IK_OFF_WEIGHT = 0.05
local ROUGH_GROUND_STUDS = 0.2

local function ensureLegIkControl(rec: TrackedMonster, leg: LegPinTracker)
	if leg.IkInitAttempted then
		return
	end
	leg.IkInitAttempted = true
	local hum = rec.Model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local chainRoot = rec.Model:FindFirstChild(leg.Tag .. "_UpperLeg")
	local endEffector = rec.Model:FindFirstChild(leg.Tag .. "_Foot")
	if not chainRoot or not endEffector or not chainRoot:IsA("BasePart") or not endEffector:IsA("BasePart") then
		return
	end

	local attName = "MonsterIK_" .. leg.Tag
	local existingAtt = rec.RootPart:FindFirstChild(attName)
	local targetAtt: Attachment
	if existingAtt and existingAtt:IsA("Attachment") then
		targetAtt = existingAtt
	else
		local att = Instance.new("Attachment")
		att.Name = attName
		att.Parent = rec.RootPart
		targetAtt = att
	end

	local ikName = "MonsterFootIK_" .. leg.Tag
	local existingIk = hum:FindFirstChild(ikName)
	local ik: IKControl
	if existingIk and existingIk:IsA("IKControl") then
		ik = existingIk
	else
		local ctrl = Instance.new("IKControl")
		ctrl.Name = ikName
		ctrl.Type = Enum.IKControlType.Position
		ctrl.ChainRoot = chainRoot
		ctrl.EndEffector = endEffector
		ctrl.Target = targetAtt
		ctrl.SmoothTime = 0.075
		ctrl.Weight = 0.0
		ctrl.Enabled = true
		ctrl.Parent = hum
		ik = ctrl
	end

	local footLook = rec.RootPart.CFrame:VectorToObjectSpace(endEffector.CFrame.LookVector)
	leg.FootRest = if footLook.Z > 0.0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
	leg.IkTarget = targetAtt
	leg.IkControl = ik
end

local function stepBipedFootPin(
	leg: LegPinTracker,
	scale: number,
	effectiveStepSpeed: number,
	sampleGroundFn: (xz: Vector3, refGroundY: number, forwardXZ: Vector3, skipSlope: boolean?) -> (number, number),
	refGroundY: number,
	fwdXZ: Vector3,
	useHalfRate: boolean
): WorldFootPin?
	local footPart = leg.FootPart
	if not footPart or not footPart.Parent then
		return nil
	end

	local footPos = footPart.Position
	local footXZ = Vector3.new(footPos.X, 0.0, footPos.Z)
	if not leg.Initialized then
		local gy = sampleGroundFn(footXZ, refGroundY, fwdXZ, useHalfRate)
		leg.PlantedXZ = footXZ
		leg.CurrentXZ = footXZ
		leg.GroundY = gy
		leg.Initialized = true
	end
	leg.CurrentXZ = footXZ

	local groundY, slopeRad = sampleGroundFn(footXZ, refGroundY, fwdXZ, useHalfRate)
	local targetY = groundY + leg.SoleHeight
	local groundClearance = footPos.Y - targetY

	if effectiveStepSpeed <= 0.25 then
		local maxIdleDrift = 0.85 * math.max(0.5, scale)
		local drifted = (footXZ - leg.PlantedXZ).Magnitude > maxIdleDrift
		if not leg.InStance or drifted then
			leg.InStance = true
			leg.PlantedXZ = footXZ
			leg.GroundY = groundY
		end
		return {
			AnkleWorldPos = Vector3.new(leg.PlantedXZ.X, leg.GroundY + leg.SoleHeight, leg.PlantedXZ.Z),
			SwingAlpha = 0.0,
			GroundSlopePitchRad = slopeRad,
			PinWeight = 0.72,
		}
	end

	-- Keep animated XZ during walk/run so IK never anchors feet behind the moving torso.
	leg.InStance = false
	leg.PlantedXZ = footXZ
	leg.GroundY = groundY
	if groundClearance <= 0.14 then
		local contactAlpha = math.clamp(1.0 - (math.max(0.0, groundClearance) / 0.14), 0.0, 1.0)
		return {
			AnkleWorldPos = Vector3.new(footPos.X, targetY, footPos.Z),
			SwingAlpha = 0.0,
			GroundSlopePitchRad = slopeRad,
			PinWeight = 0.52 * contactAlpha,
		}
	end

	return {
		AnkleWorldPos = footPos,
		SwingAlpha = 0.50,
		GroundSlopePitchRad = slopeRad,
		PinWeight = 0.0,
	}
end

local function stepNativeFootIKBlending(
	rec: TrackedMonster,
	dt: number,
	teleState: string,
	legCollapsed: boolean,
	pinFL: WorldFootPin?,
	pinFR: WorldFootPin?,
	pinRL: WorldFootPin?,
	pinRR: WorldFootPin?
)
	local isBipedal = rec.Model:GetAttribute("MonsterIsBipedal") == true
	local rawWendigoPose = rec.Model:GetAttribute("WendigoAnimPose")
	local hasWendigoPose = typeof(rawWendigoPose) == "string" and rawWendigoPose ~= "None" and rawWendigoPose ~= ""
	local suppressIk = (teleState ~= "None") or legCollapsed or (isBipedal and hasWendigoPose)
	local blendAlpha = math.clamp(dt * 14.0, 0.0, 1.0)
	-- The Wendigo stands on its toes, every other species puts the whole sole down
	local levelSole = rec.SpeciesId ~= "WendigoWalker"

	-- A half released pin drags the paw, so planted clips get their legs back quickly
	local releaseAlpha = if rec.PlantedClips then math.min(1.0, dt * 30.0) else blendAlpha

	local function updateBipedLeg(leg: LegPinTracker, pin: WorldFootPin?)
		ensureLegIkControl(rec, leg)
		local ik = leg.IkControl
		local att = leg.IkTarget
		if not ik or not att then
			return
		end
		if suppressIk or not pin then
			ik.Weight = ik.Weight + (0.0 - ik.Weight) * releaseAlpha
			ik.Enabled = ik.Weight > IK_OFF_WEIGHT
			return
		end
		-- A position goal alone lets the leg swing the sole up, so the foot would land on its heel
		local shownRoot = if rec.StepLock then rec.LockShownRoot else rec.RootPart.CFrame
		local goal = CFrame.new(pin.AnkleWorldPos)
		if levelSole then
			goal *= CFrame.Angles(0, extractYawFromLook(shownRoot.LookVector), 0)
				* CFrame.Angles(pin.GroundSlopePitchRad, 0, 0)
				* leg.FootRest
			if ik.Type ~= Enum.IKControlType.Transform then
				ik.Type = Enum.IKControlType.Transform
			end
		end
		-- Track XZ without lerping behind the Blender ALS stride; honor pin weight directly.
		att.CFrame = shownRoot:ToObjectSpace(goal)
		ik.SmoothTime = if rec.StepLock then 0.0 else 0.03
		local targetWeight = math.clamp(pin.PinWeight, 0.0, if rec.StepLock then 1.0 else 0.72)
		local alpha = if rec.StepLock or targetWeight < ik.Weight then releaseAlpha else blendAlpha
		ik.Weight = ik.Weight + (targetWeight - ik.Weight) * alpha
		ik.Enabled = ik.Weight > IK_OFF_WEIGHT
	end

	local function updateQuadLeg(leg: LegPinTracker, pin: WorldFootPin?, allowed: boolean)
		ensureLegIkControl(rec, leg)
		local ik = leg.IkControl
		local att = leg.IkTarget
		if not ik or not att then
			return
		end
		if not allowed or suppressIk or not pin then
			ik.Weight = ik.Weight + (0.0 - ik.Weight) * blendAlpha
			return
		end
		att.WorldPosition = att.WorldPosition:Lerp(pin.AnkleWorldPos, blendAlpha)
		ik.SmoothTime = 0.045
		local isSwinging = pin.SwingAlpha > 0.05 and pin.SwingAlpha < 0.95
		local targetWeight = if isSwinging then 0.14 else 0.78
		ik.Weight = ik.Weight + (targetWeight - ik.Weight) * blendAlpha
	end

	if isBipedal then
		updateQuadLeg(rec.Legs.FL, pinFL, false)
		updateQuadLeg(rec.Legs.FR, pinFR, false)
		updateBipedLeg(rec.Legs.RL, pinRL)
		updateBipedLeg(rec.Legs.RR, pinRR)
	elseif rec.PlantedClips and rec.Model:GetAttribute("MonsterAlsActive") == true then
		updateBipedLeg(rec.Legs.FL, pinFL)
		updateBipedLeg(rec.Legs.FR, pinFR)
		updateBipedLeg(rec.Legs.RL, pinRL)
		updateBipedLeg(rec.Legs.RR, pinRR)
	else
		updateQuadLeg(rec.Legs.FL, pinFL, true)
		updateQuadLeg(rec.Legs.FR, pinFR, true)
		updateQuadLeg(rec.Legs.RL, pinRL, true)
		updateQuadLeg(rec.Legs.RR, pinRR, true)
	end
end

local function tryBuildTrackedMonster(model: Model): TrackedMonster?
	local rootPart = (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or model:FindFirstChild("LowerTorso")) :: BasePart?
	if not rootPart or not rootPart:IsA("BasePart") then
		return nil
	end

	local waist = findAnimConstraint(model, "Waist")
	local neck = findAnimConstraint(model, "Neck")
	if not waist and not neck then
		return nil
	end

	local speciesAttr = model:GetAttribute(ATTR.MonsterSpecies)
	local speciesId = if typeof(speciesAttr) == "string" then speciesAttr else "StalkerHound"
	local speciesDef = MonsterConfig.Species[speciesId]
	local walkRef = if speciesDef then speciesDef.PatrolSpeed else 8.5
	local runRef = if speciesDef then speciesDef.MoveSpeed else 17.5
	local scale = if speciesDef then speciesDef.Scale else 1.0
	local anatomy = ProceduralMonsterAnim.GetAnatomySpec(speciesId)

	local leftTendon = model:FindFirstChild("Comp_LeftLegTendon")
	local rightTendon = model:FindFirstChild("Comp_RightLegTendon")

	local flJoints = collectLegJoints(model, "FL")
	local frJoints = collectLegJoints(model, "FR")
	local rlJoints = collectLegJoints(model, "RL")
	local rrJoints = collectLegJoints(model, "RR")

	local initGroundY = rootPart.Position.Y - anatomy.HipHeight
	local initYaw = extractYawFromLook(rootPart.CFrame.LookVector)
	local levelCF = CFrame.new(rootPart.Position) * CFrame.Angles(0, initYaw, 0)

	local flInit = levelCF:PointToWorldSpace(Vector3.new(anatomy.FL.Ankle.X, -anatomy.HipHeight, anatomy.FL.Ankle.Z))
	local frInit = levelCF:PointToWorldSpace(Vector3.new(anatomy.FR.Ankle.X, -anatomy.HipHeight, anatomy.FR.Ankle.Z))
	local rlInit = levelCF:PointToWorldSpace(Vector3.new(anatomy.RL.Ankle.X, -anatomy.HipHeight, anatomy.RL.Ankle.Z))
	local rrInit = levelCF:PointToWorldSpace(Vector3.new(anatomy.RR.Ankle.X, -anatomy.HipHeight, anatomy.RR.Ankle.Z))

	SwordAudioClient.PreloadMonsterBank(speciesId)

	return {
		Model = model,
		RootPart = rootPart,
		Joints = {
			Root = findAnimConstraint(model, "Root"),
			Waist = waist,
			Neck = neck,
			Tail = findAnimConstraint(model, "TailJoint"),
			FL = flJoints,
			FR = frJoints,
			RL = rlJoints,
			RR = rrJoints,
		},
		Anatomy = anatomy,
		LeftTendonPart = if leftTendon and leftTendon:IsA("BasePart") then leftTendon else nil,
		RightTendonPart = if rightTendon and rightTendon:IsA("BasePart") then rightTendon else nil,
		SpeciesId = speciesId,
		PlantedClips = speciesDef ~= nil and speciesDef.PlantedClips == true,
		TurnRadius = if speciesDef and speciesDef.TurnRadiusStuds then speciesDef.TurnRadiusStuds else 2.0,
		PawRests = PAW_RESTS[speciesId] or HOUND_PAW_RESTS,
		StepLock = false,
		StepLockUntil = 0.0,
		Paws = {},
		LockPos = rootPart.Position,
		LockYaw = extractYawFromLook(rootPart.CFrame.LookVector),
		LockVelocity = Vector3.zero,
		LockYawRate = 0.0,
		LockSampledAt = os.clock(),
		LockShownRoot = rootPart.CFrame,
		Scale = scale,
		WalkSpeedRef = math.max(4.0, walkRef),
		RunSpeedRef = math.max(8.0, runRef),
		LastSamplePos = rootPart.Position,
		LastFramePos = rootPart.Position,
		SmoothVelDirXZ = rootPart.CFrame.LookVector,
		PosWindowElapsed = 0.0,
		WindowSpeed = 0.0,
		SmoothedSpeed = 0.0,
		LastYaw = initYaw,
		SmoothedYawRate = 0.0,
		StridePhase = math.random() * TAU,
		IdleClock = math.random() * 10.0,
		LastTelegraph = "None",
		TelegraphStartClock = os.clock(),
		LodBucket = (function(): number
			nextMonsterLodBucket = (nextMonsterLodBucket + 1) % 2
			return nextMonsterLodBucket
		end)(),
		Legs = {
			FL = makeLegTracker(model, "FL", false, flJoints, anatomy.FL, flInit, initGroundY),
			FR = makeLegTracker(model, "FR", false, frJoints, anatomy.FR, frInit, initGroundY),
			RL = makeLegTracker(model, "RL", true, rlJoints, anatomy.RL, rlInit, initGroundY),
			RR = makeLegTracker(model, "RR", true, rrJoints, anatomy.RR, rrInit, initGroundY),
		},
	}
end

local function playSpatialStepSound(
	soundId: string,
	worldPos: Vector3,
	volume: number,
	pitch: number,
	maxDist: number,
	maxDurationSec: number?
)
	SwordAudioClient.PlaySpatialOnBus(soundId, "SG_Monsters", worldPos, volume, pitch, 10, maxDist, maxDurationSec or 1.1)
end

function MonsterAnimClient.new(options: MonsterAnimClientOptions?): MonsterAnimClient
	local opts: MonsterAnimClientOptions = options or {}
	local tracked: { [Model]: TrackedMonster } = {}
	local conns: { RBXScriptConnection } = {}
	local scanAccum = 0.0
	local rayExcludes: { Instance } = {}
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true

	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "MonsterFootfallDustPool"
	fxFolder.Parent = Workspace

	local dustPool: { DustRingSlot } = {}
	local dustCursor = 1
	for i = 1, DUST_POOL_SIZE do
		local p = Instance.new("Part")
		p.Name = "FootDust_" .. tostring(i)
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.12, 0.5, 0.5)
		p.Color = Color3.fromRGB(148, 136, 118)
		p.Material = Enum.Material.SmoothPlastic
		p.Transparency = 1.0
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = CFrame.new(0, -500, 0)
		p.Parent = fxFolder
		table.insert(dustPool, {
			Part = p,
			Active = false,
			Elapsed = 0.0,
			Duration = 0.35,
			StartRadius = 0.5,
			EndRadius = 1.8,
			Origin = Vector3.new(0, -500, 0),
		})
	end

	local function spawnDustPuff(worldPos: Vector3, startRad: number, endRad: number, duration: number)
		local slot = dustPool[dustCursor]
		dustCursor = (dustCursor % DUST_POOL_SIZE) + 1
		slot.Active = true
		slot.Elapsed = 0.0
		slot.Duration = duration
		slot.StartRadius = startRad
		slot.EndRadius = endRad
		slot.Origin = worldPos + Vector3.new(0, 0.06, 0)
		slot.Part.Size = Vector3.new(0.10, startRad * 2.0, startRad * 2.0)
		slot.Part.CFrame = CFrame.new(slot.Origin) * CFrame.Angles(0, 0, math.pi * 0.5)
		slot.Part.Transparency = 0.48
	end

	local function stepDustPool(dt: number)
		for _, slot in dustPool do
			if slot.Active then
				slot.Elapsed += dt
				local a = slot.Elapsed / math.max(0.05, slot.Duration)
				if a >= 1.0 then
					slot.Active = false
					slot.Part.Transparency = 1.0
					slot.Part.CFrame = CFrame.new(0, -500, 0)
				else
					local ease = 1.0 - (1.0 - a) * (1.0 - a)
					local rad = slot.StartRadius + (slot.EndRadius - slot.StartRadius) * ease
					slot.Part.Size = Vector3.new(0.10 + ease * 0.14, rad * 2.0, rad * 2.0)
					slot.Part.CFrame = CFrame.new(slot.Origin + Vector3.new(0, ease * 0.16, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
					slot.Part.Transparency = 0.48 + 0.52 * a
				end
			end
		end
	end

	local function rebuildRayExcludes()
		table.clear(rayExcludes)
		table.insert(rayExcludes, fxFolder)
		local mFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
		if mFolder then
			table.insert(rayExcludes, mFolder)
		end
		local dFolder = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
		if dFolder then
			table.insert(rayExcludes, dFolder)
		end
		local zFolder = Workspace:FindFirstChild("SurvivalSandboxZones")
		if zFolder then
			table.insert(rayExcludes, zFolder)
		end
		local debrisFolder = Workspace:FindFirstChild("SeveredLimbDebris")
		if debrisFolder then
			table.insert(rayExcludes, debrisFolder)
		end
		for _, plr in Players:GetPlayers() do
			if plr.Character then
				table.insert(rayExcludes, plr.Character)
			end
		end
		rayParams.FilterDescendantsInstances = rayExcludes
	end

	local function sampleGround(xz: Vector3, refGroundY: number, forwardXZ: Vector3, skipSlope: boolean?): (number, number)
		local origin = Vector3.new(xz.X, refGroundY + 7.5, xz.Z)
		local hit = Workspace:Raycast(origin, Vector3.new(0, -18.0, 0), rayParams)
		if hit and hit.Instance.CanCollide then
			local clampedY = math.clamp(hit.Position.Y, refGroundY - 2.2, refGroundY + 2.2)
			if skipSlope then
				return clampedY, 0.0
			end
			local n = hit.Normal
			local slopeRad = 0.0
			if n.Y > 0.35 and forwardXZ.Magnitude > 0.05 then
				local fwdUnit = forwardXZ.Unit
				local horizDot = n.X * fwdUnit.X + n.Z * fwdUnit.Z
				slopeRad = math.clamp(math.atan2(-horizDot, n.Y), math.rad(-26.0), math.rad(26.0))
			end
			return clampedY, slopeRad
		end
		return refGroundY, 0.0
	end

	local function emitFootfallFx(
		rec: TrackedMonster,
		leg: LegPinTracker,
		worldPos: Vector3,
		gaitTier: "Idle" | "Walk" | "Trot" | "Gallop",
		now: number
	)
		if now - leg.LastStepSfxAt < 0.14 or gaitTier == "Idle" then
			return
		end
		leg.LastStepSfxAt = now

		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local dist = (cam.CFrame.Position - worldPos).Magnitude
		local isBehemoth = rec.SpeciesId == "ArmoredBehemoth" or rec.SpeciesId == "CinderGoliath"
		local isFront = not leg.IsRear

		if dist <= DUST_MAX_DIST then
			if isBehemoth then
				local startR = if gaitTier == "Gallop" then 0.75 else 0.48
				local endR = if gaitTier == "Gallop" then 2.85 elseif gaitTier == "Trot" then 2.05 else 1.55
				spawnDustPuff(worldPos, startR, endR * (if isFront then 1.0 else 0.82), 0.38)
			elseif gaitTier ~= "Walk" then
				spawnDustPuff(worldPos, 0.28, if gaitTier == "Gallop" then 1.35 else 0.95, 0.26)
			end
		end

		if dist <= FOOTSTEP_AUDIO_MAX_DIST then
			local jitter = (math.random() - 0.5) * 0.10
			local stepId = SwordAudioClient.GetMonsterSound(rec.SpeciesId, "Step")
			if isBehemoth then
				local vol = if gaitTier == "Gallop" then 0.62 elseif gaitTier == "Trot" then 0.46 else 0.34
				playSpatialStepSound(stepId, worldPos, if isFront then vol else vol * 0.80, 0.96 + jitter, 72.0, 0.85)
			else
				local vol = if gaitTier == "Gallop" then 0.34 elseif gaitTier == "Trot" then 0.25 else 0.17
				playSpatialStepSound(stepId, worldPos, vol, (if isFront then 1.02 else 0.94) + jitter, 46.0, 0.6)
			end
		end

		if isBehemoth and dist < BEHEMOTH_TREMOR_RADIUS and opts.OnCameraTremor then
			local atten = 1.0 - (dist / BEHEMOTH_TREMOR_RADIUS)
			atten = atten * atten
			local baseKick = if gaitTier == "Gallop" then 0.18 elseif gaitTier == "Trot" then 0.10 else 0.065
			local kick = baseKick * (if isFront then 1.0 else 0.70) * atten
			if kick > 0.008 then
				opts.OnCameraTremor(Vector3.new(0, -1, 0), kick)
			end
		end
	end

	local nextIdleVoiceAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	local idleVoiceFreeAt = 0.0

	local function stepIdleVoice(rec: TrackedMonster, pos: Vector3, teleState: string, now: number)
		local due = nextIdleVoiceAt[rec.Model]
		if not due then
			nextIdleVoiceAt[rec.Model] = now + 1.0 + math.random() * 6.0
			return
		end
		local cam = Workspace.CurrentCamera
		if now < due or now < idleVoiceFreeAt or teleState ~= "None" or not cam then
			return
		end
		if (cam.CFrame.Position - pos).Magnitude > IDLE_VOICE_MAX_DIST then
			return
		end
		nextIdleVoiceAt[rec.Model] = now + 6.0 + math.random() * 7.0
		idleVoiceFreeAt = now + IDLE_VOICE_SHARED_GAP_SEC
		SwordAudioClient.PlayMonsterIdle(pos, rec.SpeciesId)
	end

	local function refreshFolderMonsters()
		local folder = Workspace:FindFirstChild(MonsterConfig.FolderName)
		if not folder then
			return
		end
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and not tracked[child] then
				local rec = tryBuildTrackedMonster(child)
				if rec then
					tracked[child] = rec
				end
			end
		end
		rebuildRayExcludes()
	end

	refreshFolderMonsters()

	local lodFrameCounter = 0
	table.insert(
		conns,
		RunService.PreSimulation:Connect(function(dt: number)
			local safeDt = math.clamp(dt, 1 / 240, 0.1)
			lodFrameCounter = (lodFrameCounter + 1) % 100000
			scanAccum += safeDt
			if scanAccum >= 0.35 then
				scanAccum = 0.0
				refreshFolderMonsters()
			end

			stepDustPool(safeDt)

			local perfSpec = PerformanceTierClient.GetSpec()
			local cam = Workspace.CurrentCamera
			local camPos = if cam then cam.CFrame.Position else Vector3.zero
			local camLook = if cam then cam.CFrame.LookVector else -Vector3.zAxis
			local hasCam = cam ~= nil

			local now = os.clock()
			for model, rec in tracked do
				if not model.Parent or not rec.RootPart.Parent then
					tracked[model] = nil
					continue
				end

				if model:GetAttribute(ATTR.MonsterAlive) == false then
					for _, leg in { rec.Legs.FL, rec.Legs.FR, rec.Legs.RL, rec.Legs.RR } do
						if leg.IkControl then
							leg.IkControl.Weight = 0.0
							leg.IkControl.Enabled = false
						end
					end
					continue
				end
				if rec.Joints.Waist and not rec.Joints.Waist.Enabled then
					rec.LastSamplePos = rec.RootPart.Position
					rec.LastFramePos = rec.RootPart.Position
					rec.PosWindowElapsed = 0.0
					continue
				end

				local curPos = rec.RootPart.Position
				local stepDt = safeDt
				local useHalfRate = false
				if hasCam then
					local toMonster = curPos - camPos
					local dist = toMonster.Magnitude
					if dist > perfSpec.MonsterSleepDist then
						rec.LastSamplePos = curPos
						rec.LastFramePos = curPos
						rec.PosWindowElapsed = 0.0
						continue
					end
					local inFront = dist < 24.0 or (toMonster / math.max(0.01, dist)):Dot(camLook) >= -0.25
					useHalfRate = (not inFront) or (dist > perfSpec.MonsterFullRateDist)
					if useHalfRate then
						if (lodFrameCounter + rec.LodBucket) % 2 ~= 0 then
							continue
						end
						stepDt = math.clamp(safeDt * 2.0, 1 / 120, 0.12)
					end
				end

				local frameDeltaXZ = Vector3.new(curPos.X - rec.LastFramePos.X, 0.0, curPos.Z - rec.LastFramePos.Z)
				rec.LastFramePos = curPos
				if frameDeltaXZ.Magnitude > 0.004 then
					local dirAlpha = math.clamp(stepDt * 14.0, 0.0, 1.0)
					local blendedDir = rec.SmoothVelDirXZ:Lerp(frameDeltaXZ.Unit, dirAlpha)
					if blendedDir.Magnitude > 0.01 then
						rec.SmoothVelDirXZ = blendedDir.Unit
					end
				else
					local lookXZ = Vector3.new(rec.RootPart.CFrame.LookVector.X, 0.0, rec.RootPart.CFrame.LookVector.Z)
					if lookXZ.Magnitude > 0.01 then
						rec.SmoothVelDirXZ = lookXZ.Unit
					end
				end

				rec.PosWindowElapsed += stepDt
				if rec.PosWindowElapsed >= 0.10 then
					local dxz = Vector3.new(curPos.X - rec.LastSamplePos.X, 0, curPos.Z - rec.LastSamplePos.Z).Magnitude
					local wspd = dxz / rec.PosWindowElapsed
					rec.WindowSpeed = if wspd < 65.0 then wspd else 0.0
					rec.LastSamplePos = curPos
					rec.PosWindowElapsed = 0.0
				end

				local attrSpeed = model:GetAttribute(ATTR.MonsterMoveSpeed)
				local targetSpeed = if typeof(attrSpeed) == "number" then attrSpeed else rec.WindowSpeed
				local velAlpha = math.clamp(stepDt * 14.0, 0.0, 1.0)
				rec.SmoothedSpeed += (targetSpeed - rec.SmoothedSpeed) * velAlpha
				rec.IdleClock += stepDt

				local lookVec = rec.RootPart.CFrame.LookVector
				local rightVec = rec.RootPart.CFrame.RightVector
				local upVec = rec.RootPart.CFrame.UpVector
				local curYaw = extractYawFromLook(lookVec)
				local rawYawRate = math.clamp(angleDiffRad(curYaw, rec.LastYaw) / stepDt, -5.0, 5.0)
				rec.LastYaw = curYaw
				rec.SmoothedYawRate += (rawYawRate - rec.SmoothedYawRate) * math.clamp(stepDt * 12.0, 0.0, 1.0)

				local cLeft = rec.LeftTendonPart ~= nil
					and (not rec.LeftTendonPart.Parent or rec.LeftTendonPart:GetAttribute(ATTR.MonsterComponentBroken) == true)
				local cRight = rec.RightTendonPart ~= nil
					and (not rec.RightTendonPart.Parent or rec.RightTendonPart:GetAttribute(ATTR.MonsterComponentBroken) == true)
				local anyCrippled = cLeft or cRight

				local teleAttr = model:GetAttribute(ATTR.MonsterTelegraphState)
				local teleState = if typeof(teleAttr) == "string" then teleAttr else "None"
				if teleState ~= rec.LastTelegraph then
					rec.LastTelegraph = teleState
					rec.TelegraphStartClock = now
				end

				stepIdleVoice(rec, curPos, teleState, now)

				local habitAttr = model:GetAttribute(ATTR.MonsterPatrolHabit)
				local idleHabit = if typeof(habitAttr) == "string" then habitAttr else "None"

				local turnStepSpeed = if math.abs(rec.SmoothedYawRate) > 0.24 then math.abs(rec.SmoothedYawRate) * 2.1 * rec.Scale else 0.0
				local effectiveStepSpeed = math.max(rec.SmoothedSpeed, turnStepSpeed)

				local gait = ProceduralMonsterAnim.GetGaitTiming(
					rec.SpeciesId,
					effectiveStepSpeed,
					rec.WalkSpeedRef,
					rec.RunSpeedRef,
					teleState,
					anyCrippled
				)
				if effectiveStepSpeed > 0.25 then
					rec.StridePhase = (rec.StridePhase + (effectiveStepSpeed / gait.StrideLength) * TAU * stepDt) % TAU
				end

				local uCycle = (rec.StridePhase / TAU) % 1.0
				local rawActionPose = model:GetAttribute("ActionPose")
				local actionPose = if typeof(rawActionPose) == "string" then rawActionPose else "None"
				local legCollapsed = model:GetAttribute("LegCollapsed") == true
				local goliathPoseHold = rec.SpeciesId == "CinderGoliath"
					and (
						legCollapsed
						or actionPose == "KneelCollapse"
						or actionPose == "WindupVolcanicSlam"
						or actionPose == "VolcanicGroundSlam"
						or actionPose == "FurnaceVentEruption"
						or actionPose == "TailWhip"
					)
				local isStationaryTele = teleState == "Melee" or teleState == "Charge" or teleState == "Spit" or teleState == "Howl" or teleState == "Sonar" or teleState == "Scream" or teleState == "Sweep" or teleState == "Gore" or teleState == "Stomp" or teleState == "Skidding" or teleState == "Stunned" or goliathPoseHold
				local isBehemoth = rec.SpeciesId == "ArmoredBehemoth" or rec.SpeciesId == "CinderGoliath"
				local refGroundY = curPos.Y - rec.Anatomy.HipHeight
				local levelRootCF = CFrame.new(curPos) * CFrame.Angles(0, curYaw, 0)
				local fwdXZ = Vector3.new(lookVec.X, 0.0, lookVec.Z)
				if fwdXZ.Magnitude > 0.01 then
					fwdXZ = fwdXZ.Unit
				else
					fwdXZ = Vector3.new(0, 0, -1)
				end

				local isBipedalModel = model:GetAttribute("MonsterIsBipedal") == true
				local isAlsActive = model:GetAttribute("MonsterAlsActive") == true
				local plantedClips = isAlsActive and rec.PlantedClips

				local function stepLegPin(
					leg: LegPinTracker,
					jOff: LegJointOffsets,
					phaseOff: number,
					isCrippledLeg: boolean
				): WorldFootPin?
					if isCrippledLeg or isStationaryTele then
						leg.Initialized = false
						return nil
					end

					local neutralWorld = levelRootCF:PointToWorldSpace(Vector3.new(jOff.Ankle.X, -rec.Anatomy.HipHeight, jOff.Ankle.Z))
					local neutralXZ = Vector3.new(neutralWorld.X, 0.0, neutralWorld.Z)

					if not leg.Initialized then
						local gy, slope = sampleGround(neutralXZ, refGroundY, fwdXZ, useHalfRate)
						leg.PlantedXZ = neutralXZ
						leg.CurrentXZ = neutralXZ
						leg.LiftoffXZ = neutralXZ
						leg.LandingGoalXZ = neutralXZ
						leg.GroundY = gy
						leg.LiftoffGroundY = gy
						leg.TargetGroundY = gy
						leg.GroundSlopeRad = slope
						leg.InStance = true
						leg.SettleDuration = 0.0
						leg.Initialized = true
					end

					local maxHorizSpan = (if isBehemoth then 1.48 else 0.90)
						+ (if isBehemoth then 0.45 else 0.34) * gait.GallopAlpha
					local uLeg = (uCycle + phaseOff) % 1.0

					if effectiveStepSpeed <= 0.25 then
						if not leg.InStance then
							leg.InStance = true
							leg.PlantedXZ = leg.CurrentXZ
							leg.GroundY = leg.TargetGroundY
						end
						local drift = (leg.PlantedXZ - neutralXZ).Magnitude
						if leg.SettleDuration <= 0.0 and drift > (0.48 * rec.Scale) then
							leg.LiftoffXZ = leg.PlantedXZ
							leg.LiftoffGroundY = leg.GroundY
							leg.LandingGoalXZ = neutralXZ
							local gy, slope = sampleGround(neutralXZ, refGroundY, fwdXZ, useHalfRate)
							leg.TargetGroundY = gy
							leg.GroundSlopeRad = slope
							leg.SettleElapsed = 0.0
							leg.SettleDuration = if isBehemoth then 0.26 else 0.19
						end

						if leg.SettleDuration > 0.0 then
							leg.SettleElapsed += stepDt
							local s = math.clamp(leg.SettleElapsed / leg.SettleDuration, 0.0, 1.0)
							local hEase = s * s * (3.0 - 2.0 * s)
							leg.CurrentXZ = leg.LiftoffXZ:Lerp(leg.LandingGoalXZ, hEase)
							local gy = leg.LiftoffGroundY + (leg.TargetGroundY - leg.LiftoffGroundY) * hEase
							local lift = math.sin(s * math.pi) * (if isBehemoth then 0.24 else 0.20)
							if s >= 1.0 then
								leg.PlantedXZ = leg.LandingGoalXZ
								leg.GroundY = leg.TargetGroundY
								leg.SettleDuration = 0.0
								if not useHalfRate then
									emitFootfallFx(rec, leg, Vector3.new(leg.PlantedXZ.X, leg.GroundY, leg.PlantedXZ.Z), "Walk", now)
								end
							end
							return {
								AnkleWorldPos = Vector3.new(leg.CurrentXZ.X, gy + leg.SoleHeight + lift, leg.CurrentXZ.Z),
								SwingAlpha = if s < 1.0 then s else 0.0,
								GroundSlopePitchRad = leg.GroundSlopeRad,
								PinWeight = 1.0,
							}
						end

						return {
							AnkleWorldPos = Vector3.new(leg.PlantedXZ.X, leg.GroundY + leg.SoleHeight, leg.PlantedXZ.Z),
							SwingAlpha = 0.0,
							GroundSlopePitchRad = leg.GroundSlopeRad,
							PinWeight = 1.0,
						}
					end

					leg.SettleDuration = 0.0
					local wantStance = uLeg < gait.StanceDuty

					if wantStance then
						if not leg.InStance then
							leg.InStance = true
							leg.PlantedXZ = leg.CurrentXZ
							local gy, slope = sampleGround(leg.PlantedXZ, refGroundY, fwdXZ, useHalfRate)
							leg.GroundY = gy
							leg.GroundSlopeRad = slope
							if not useHalfRate then
								emitFootfallFx(rec, leg, Vector3.new(leg.PlantedXZ.X, gy, leg.PlantedXZ.Z), gait.GaitTier, now)
							end
						end

						local stretchVec = leg.PlantedXZ - neutralXZ
						if stretchVec.Magnitude > maxHorizSpan * 1.18 then
							leg.PlantedXZ = neutralXZ + stretchVec.Unit * maxHorizSpan
						end
						leg.CurrentXZ = leg.PlantedXZ

						local stanceProg = math.clamp(uLeg / math.max(0.15, gait.StanceDuty), 0.0, 1.0)
						local heelPushLift = if stanceProg > 0.78
							then ((stanceProg - 0.78) / 0.22) * (0.055 * rec.Scale)
							else 0.0

						return {
							AnkleWorldPos = Vector3.new(leg.PlantedXZ.X, leg.GroundY + leg.SoleHeight + heelPushLift, leg.PlantedXZ.Z),
							SwingAlpha = 0.0,
							GroundSlopePitchRad = leg.GroundSlopeRad,
							PinWeight = 1.0,
						}
					else
						local swingS = math.clamp((uLeg - gait.StanceDuty) / math.max(0.08, 1.0 - gait.StanceDuty), 0.0, 1.0)
						if leg.InStance then
							leg.InStance = false
							leg.LiftoffXZ = leg.CurrentXZ
							leg.LiftoffGroundY = leg.GroundY
							leg.LandingSampled = false
						end

						local cycleSec = gait.StrideLength / math.max(2.0, effectiveStepSpeed)
						local remSwingSec = (1.0 - swingS) * (1.0 - gait.StanceDuty) * cycleSec
						local halfStanceDist = math.clamp(0.50 * gait.StanceDuty * gait.StrideLength, 0.0, maxHorizSpan)
						local neutralAtTouchdown = neutralXZ + rec.SmoothVelDirXZ * (rec.SmoothedSpeed * remSwingSec)

						local relFromRoot = neutralXZ - Vector3.new(curPos.X, 0.0, curPos.Z)
						local yawTangent = Vector3.new(-relFromRoot.Z, 0.0, relFromRoot.X) * (rec.SmoothedYawRate * (remSwingSec + 0.35 * cycleSec))
						if yawTangent.Magnitude > maxHorizSpan * 0.55 then
							yawTangent = yawTangent.Unit * (maxHorizSpan * 0.55)
						end

						leg.LandingGoalXZ = neutralAtTouchdown + rec.SmoothVelDirXZ * halfStanceDist + yawTangent

						if not leg.LandingSampled and swingS >= 0.35 then
							leg.LandingSampled = true
							local gy, slope = sampleGround(leg.LandingGoalXZ, refGroundY, fwdXZ, useHalfRate)
							leg.TargetGroundY = gy
							leg.GroundSlopeRad = slope
						elseif not leg.LandingSampled then
							leg.TargetGroundY = refGroundY
						end

						local hEase = swingS * swingS * (3.0 - 2.0 * swingS)
						leg.CurrentXZ = leg.LiftoffXZ:Lerp(leg.LandingGoalXZ, hEase)
						local interpGroundY = leg.LiftoffGroundY + (leg.TargetGroundY - leg.LiftoffGroundY) * hEase

						local walkLift = if isBehemoth then 0.42 else 0.36
						local galLift = if isBehemoth then 0.78 else 0.66
						local peakLift = walkLift + (galLift - walkLift) * math.max(gait.TrotAlpha * 0.55, gait.GallopAlpha)
						local archShape = if isBehemoth
							then math.pow(math.sin(swingS * math.pi), 0.82)
							else math.sin(swingS * math.pi)
						local liftY = archShape * peakLift

						return {
							AnkleWorldPos = Vector3.new(leg.CurrentXZ.X, interpGroundY + leg.SoleHeight + liftY, leg.CurrentXZ.Z),
							SwingAlpha = swingS,
							GroundSlopePitchRad = leg.GroundSlopeRad,
							PinWeight = 1.0,
						}
					end
				end

				local levelGroundY = curPos.Y - (RIG_ROOT_HEIGHTS[rec.SpeciesId] or RIG_ROOT_HEIGHT)
				local function stepPlantedClipPin(leg: LegPinTracker): WorldFootPin?
					local pin = stepBipedFootPin(leg, rec.Scale, effectiveStepSpeed, sampleGround, refGroundY, fwdXZ, useHalfRate)
					local onGround = pin ~= nil and pin.PinWeight > 0.05
					if onGround and not leg.OnGround and pin and effectiveStepSpeed > 0.25 then
						emitFootfallFx(rec, leg, pin.AnkleWorldPos - Vector3.new(0, leg.SoleHeight, 0), gait.GaitTier, now)
					end
					leg.OnGround = onGround
					if pin and effectiveStepSpeed > 0.25 then
						-- The clip already plants the paw on level ground, and a pin one frame late would drag it along
						local unevenness = math.abs(leg.GroundY - levelGroundY)
						pin.PinWeight *= math.clamp((unevenness - 0.08) / 0.20, 0.0, 1.0)
					end
					return pin
				end

				local lockLegs = { rec.Legs.FL, rec.Legs.FR, rec.Legs.RL, rec.Legs.RR }
				-- Real time, because the physics step is shorter than the frame when the game runs slowly
				local realDt = math.clamp(now - rec.LockSampledAt, 1 / 240, 0.25)
				if plantedClips and not isBipedalModel then
					local moved = curPos - rec.LockPos
					local follow = math.min(1.0, realDt * 25.0)
					if moved.Magnitude < 8.0 then
						rec.LockVelocity = rec.LockVelocity:Lerp(moved / realDt, follow)
						rec.LockYawRate += (angleDiffRad(curYaw, rec.LockYaw) / realDt - rec.LockYawRate) * follow
					else
						rec.LockVelocity, rec.LockYawRate = Vector3.zero, 0.0
						rec.StepLock = false
					end
					rec.LockPos, rec.LockYaw, rec.LockSampledAt = curPos, curYaw, now
					-- Running and turning at once mixes clips that step in a different order, and their average slides
					local turnTravel = math.abs(rec.LockYawRate) * rec.TurnRadius
					local free = teleState == "None" and not legCollapsed and not anyCrippled and actionPose == "None"
					-- The clips are made for level ground, so on a slope every paw is placed on its own spot
					local onRough = false
					for _, leg in lockLegs do
						onRough = onRough or (leg.Initialized and math.abs(leg.GroundY - levelGroundY) > ROUGH_GROUND_STUDS)
					end
					if not free then
						rec.StepLock = false
					elseif rec.SmoothedSpeed > 1.2 and (onRough or (turnTravel > 1.4 and turnTravel > rec.SmoothedSpeed * 0.15)) then
						if not rec.StepLock then
							rec.StepLock = true
							rec.Paws = {}
							for index, leg in lockLegs do
								-- Takes over from wherever the clip left the paw, so nothing snaps
								local foot = leg.FootPart
								local at = if foot then foot.Position else curPos
								local low = at.Y - (if leg.Initialized then leg.GroundY else levelGroundY) - rec.PawRests[index].Y < 0.2
								rec.Paws[index] = PawPlanter.newPaw(rec.PawRests[index], if index == 1 or index == 4 then 1 else 2, at, low)
								leg.OnGround = low
							end
						end
						rec.StepLockUntil = now + 0.15
					elseif rec.StepLock and now > rec.StepLockUntil and turnTravel < 1.0 then
						rec.StepLock = false
					end
				end

				local pinFL: WorldFootPin? = nil
				local pinFR: WorldFootPin? = nil
				local pinRL: WorldFootPin?
				local pinRR: WorldFootPin?
				if isBipedalModel then
					pinRL = stepBipedFootPin(
						rec.Legs.RL,
						rec.Scale,
						effectiveStepSpeed,
						sampleGround,
						refGroundY,
						fwdXZ,
						useHalfRate
					)
					pinRR = stepBipedFootPin(
						rec.Legs.RR,
						rec.Scale,
						effectiveStepSpeed,
						sampleGround,
						refGroundY,
						fwdXZ,
						useHalfRate
					)
				elseif plantedClips and rec.StepLock then
					-- The IK solves one frame from now and the body then moves once more before anything is drawn
					local ahead = if useHalfRate then realDt else realDt * 2.0
					local turnAhead = rec.LockYawRate * ahead
					rec.LockShownRoot = CFrame.new(rec.LockVelocity * ahead)
						* CFrame.new(curPos)
						* CFrame.Angles(0, turnAhead, 0)
						* rec.RootPart.CFrame.Rotation
					local motion = {
						Root = rec.LockShownRoot.Position,
						Yaw = curYaw + turnAhead,
						Velocity = rec.LockVelocity,
						YawRate = rec.LockYawRate,
						Scale = 1.0,
					}
					PawPlanter.step(rec.Paws, motion, realDt)
					local pins: { WorldFootPin } = {}
					for index, leg in lockLegs do
						local paw = rec.Paws[index]
						local gy, slopeRad = sampleGround(paw.Pos, refGroundY, fwdXZ, useHalfRate)
						leg.GroundY = gy
						if paw.Planted and not leg.OnGround then
							emitFootfallFx(rec, leg, Vector3.new(paw.Pos.X, gy, paw.Pos.Z), gait.GaitTier, now)
						end
						leg.OnGround = paw.Planted
						pins[index] = {
							AnkleWorldPos = Vector3.new(paw.Pos.X, gy + rec.PawRests[index].Y + paw.Lift, paw.Pos.Z),
							SwingAlpha = 0.0,
							-- Toes hang while the paw is in the air
							GroundSlopePitchRad = slopeRad - paw.Lift * SWING_TOE_DROP,
							PinWeight = 1.0,
						}
					end
					pinFL, pinFR, pinRL, pinRR = pins[1], pins[2], pins[3], pins[4]
				elseif plantedClips then
					pinFL = stepPlantedClipPin(rec.Legs.FL)
					pinFR = stepPlantedClipPin(rec.Legs.FR)
					pinRL = stepPlantedClipPin(rec.Legs.RL)
					pinRR = stepPlantedClipPin(rec.Legs.RR)
				else
					pinFL = stepLegPin(rec.Legs.FL, rec.Anatomy.FL, gait.LegOffsets.FL, false)
					pinFR = stepLegPin(rec.Legs.FR, rec.Anatomy.FR, gait.LegOffsets.FR, false)
					pinRL = stepLegPin(rec.Legs.RL, rec.Anatomy.RL, gait.LegOffsets.RL, cLeft)
					pinRR = stepLegPin(rec.Legs.RR, rec.Anatomy.RR, gait.LegOffsets.RR, cRight)
				end

				if isAlsActive then
					stepNativeFootIKBlending(
						rec,
						stepDt,
						teleState,
						legCollapsed,
						pinFL,
						pinFR,
						pinRL,
						pinRR
					)
					continue
				end

				local bodyPitch = if upVec.Y > 0.2 then math.asin(math.clamp(lookVec.Y, -0.85, 0.85)) else 0.0
				local bodyRoll = if upVec.Y > 0.2 then math.asin(math.clamp(-rightVec.Y, -0.85, 0.85)) else 0.0

				ProceduralMonsterAnim.StepQuadrupedTransforms(rec.Joints, {
					SpeciesId = rec.SpeciesId,
					Dt = stepDt,
					IdleClock = rec.IdleClock,
					StridePhase = rec.StridePhase,
					MoveSpeedStuds = effectiveStepSpeed,
					WalkSpeedRef = rec.WalkSpeedRef,
					RunSpeedRef = rec.RunSpeedRef,
					TelegraphState = teleState,
					TelegraphElapsed = math.max(0.0, now - rec.TelegraphStartClock),
					BodyPitchRad = bodyPitch,
					BodyRollRad = bodyRoll,
					CrippledLeft = cLeft,
					CrippledRight = cRight,
					YawRateRad = rec.SmoothedYawRate,
					IdleHabit = idleHabit,
					Deafened = rec.Model:GetAttribute("Deafened") == true,
					ActionPose = actionPose,
					LegCollapsed = legCollapsed,
					RootWorldCF = rec.RootPart.CFrame,
					WorldFootPins = {
						FL = pinFL,
						FR = pinFR,
						RL = pinRL,
						RR = pinRR,
					},
				})
			end
		end)
	)

	local destroyed = false
	local fxRef: Folder? = fxFolder
	local handle: MonsterAnimClient = {
		Destroy = function(_self: MonsterAnimClient)
			if destroyed then
				return
			end
			destroyed = true
			for _, c in conns do
				c:Disconnect()
			end
			table.clear(conns)
			table.clear(tracked)
			if fxRef and fxRef.Parent then
				fxRef:Destroy()
				fxRef = nil
			end
		end,
	}

	return handle
end

return MonsterAnimClient
