--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local ProceduralMonsterAnim = require(SurvivalShared:WaitForChild("ProceduralMonsterAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))

type MonsterSpeciesDef = MonsterConfig.MonsterSpeciesDef
type MonsterComponentDef = MonsterConfig.MonsterComponentDef
type QuadrupedAnimRig = ProceduralMonsterAnim.QuadrupedAnimRig


local Types = require(script.Types)
local JointSpecs = require(script.JointSpecs)

export type MonsterPhysicsMode = Types.MonsterPhysicsMode
export type MonsterLegChain = Types.MonsterLegChain
export type BuiltMonsterRig = Types.BuiltMonsterRig

local MonsterRigBuilder = {}
local ATTR = JointSpecs.ATTR
local WENDIGO_POSE_ATTR = JointSpecs.WENDIGO_POSE_ATTR
local WENDIGO_ENRAGE_ATTR = JointSpecs.WENDIGO_ENRAGE_ATTR
local BETA_DAMP_SUPPORT = JointSpecs.BETA_DAMP_SUPPORT

local activeRigs: { [BuiltMonsterRig]: boolean } = {}
local bipedAnim = require(script.BipedAnimLoop)(activeRigs)

type SoftLimitJoint = {
	Constraint: AnimationConstraint,
	Socket: BallSocketConstraint,
	BaseTorque: number,
	BaseStrength: number,
	BaseDamping: number,
	BaseFrictionTorque: number,
	Ramp: number,
}

local softLimitJoints: { [BuiltMonsterRig]: { SoftLimitJoint } } = {}
local softLimitLoopStarted = false

local function readAngularBase(ac: AnimationConstraint): (number, number)
	if BETA_DAMP_SUPPORT then
		local dynamic = ac :: any
		return tonumber(dynamic.AngularStrength) or 0.95, tonumber(dynamic.AngularDamping) or 0.95
	end
	return 0.95, 0.95
end

local function trackSoftLimitJoint(
	joints: { SoftLimitJoint },
	ac: AnimationConstraint?,
	socket: BallSocketConstraint?
)
	if not ac or not socket then
		return
	end
	local strength, damping = readAngularBase(ac)
	table.insert(joints, {
		Constraint = ac,
		Socket = socket,
		BaseTorque = ac.MaxTorque,
		BaseStrength = strength,
		BaseDamping = damping,
		BaseFrictionTorque = socket.MaxFrictionTorque,
		Ramp = 0.0,
	})
end

local function registerSoftLimitRig(rig: BuiltMonsterRig)
	local joints: { SoftLimitJoint } = {}
	trackSoftLimitJoint(joints, rig.RootAnim, rig.RootSocket)
	trackSoftLimitJoint(joints, rig.WaistAnim, rig.WaistSocket)
	trackSoftLimitJoint(joints, rig.NeckAnim, rig.NeckSocket)
	trackSoftLimitJoint(joints, rig.TailAnim, rig.TailSocket)
	for _, chain in { rig.Legs.FL, rig.Legs.FR, rig.Legs.RL, rig.Legs.RR } do
		if chain then
			trackSoftLimitJoint(joints, chain.HipAnim, chain.HipSocket)
			trackSoftLimitJoint(joints, chain.KneeAnim, chain.KneeSocket)
			trackSoftLimitJoint(joints, chain.AnkleAnim, chain.AnkleSocket)
		end
	end
	softLimitJoints[rig] = joints
end

local function refreshSoftLimitBases(rig: BuiltMonsterRig)
	local joints = softLimitJoints[rig]
	if not joints then
		return
	end
	for _, joint in joints do
		if joint.Constraint.Parent and joint.Socket.Parent then
			joint.BaseTorque = joint.Constraint.MaxTorque
			joint.BaseFrictionTorque = joint.Socket.MaxFrictionTorque
			joint.BaseStrength, joint.BaseDamping = readAngularBase(joint.Constraint)
		end
	end
end

local function resetSoftLimitRamp(rig: BuiltMonsterRig)
	local joints = softLimitJoints[rig]
	if not joints then
		return
	end
	for _, joint in joints do
		joint.Ramp = 0.0
		joint.Socket.MaxFrictionTorque = joint.BaseFrictionTorque
		if joint.Constraint.Parent then
			joint.Constraint.MaxTorque = joint.BaseTorque
			if BETA_DAMP_SUPPORT then
				local dynamic = joint.Constraint :: any
				dynamic.AngularStrength = joint.BaseStrength
				dynamic.AngularDamping = joint.BaseDamping
			end
		end
	end
end

local function computeLimitRamp(currentDeg: number, limitDeg: number, startZoneFraction: number): number
	if limitDeg <= 0.0 or startZoneFraction <= 0.0 then
		return 0.0
	end
	local startDeg = limitDeg * (1.0 - math.clamp(startZoneFraction, 0.01, 0.95))
	local rampRange = math.max(limitDeg - startDeg, 0.001)
	return math.clamp((currentDeg - startDeg) / rampRange, 0.0, 1.0)
end

local function resolveSoftLimitRamp(joint: SoftLimitJoint): number
	local socket = joint.Socket
	local attachment0 = joint.Constraint.Attachment0
	local attachment1 = joint.Constraint.Attachment1
	if not socket or not socket.LimitsEnabled or not attachment0 or not attachment1 then
		return 0.0
	end

	local relative = attachment0.WorldCFrame:ToObjectSpace(attachment1.WorldCFrame)
	local _, totalAngle = relative:ToAxisAngle()
	local coneRamp = computeLimitRamp(
		math.deg(totalAngle),
		socket.UpperAngle,
		RagdollConfig.SoftLimit.StartZoneFraction
	)

	if not socket.TwistLimitsEnabled then
		return coneRamp
	end
	local _, _, twistAngle = relative:ToEulerAnglesYXZ()
	local twistDeg = math.deg(math.abs(twistAngle))
	local twistLimit = math.max(socket.TwistUpperAngle, -socket.TwistLowerAngle)
	local twistRamp = computeLimitRamp(
		twistDeg,
		twistLimit,
		RagdollConfig.SoftLimit.StartZoneFraction
	)
	return math.max(coneRamp, twistRamp)
end

local function ensureSoftLimitLoop()
	if softLimitLoopStarted then
		return
	end
	softLimitLoopStarted = true
	RunService.PreSimulation:Connect(function(dt: number)
		if not RagdollConfig.SoftLimit.Enabled then
			return
		end
		local alpha = 1.0
			- math.exp(-RagdollConfig.SoftLimit.SmoothingRate * math.max(dt, 0.0))
		for rig, joints in softLimitJoints do
			if rig.Model.Parent and rig.Root.Parent then
				for _, joint in joints do
					local targetRamp = if rig.PhysicsMode == "ActiveWalk"
						then 0.0
						else resolveSoftLimitRamp(joint)
					joint.Ramp += (targetRamp - joint.Ramp) * alpha
					if math.abs(targetRamp - joint.Ramp) < 0.001 then
						joint.Ramp = targetRamp
					end

					local cfg = RagdollConfig.SoftLimit
					joint.Socket.MaxFrictionTorque = joint.BaseFrictionTorque
						* (1.0 + joint.Ramp * (cfg.TorqueMultiplier - 1.0))

					local ac = joint.Constraint
					if rig.PhysicsMode ~= "ActiveWalk"
						and ac.Parent
						and ac.Enabled
						and not ac.IsKinematic
					then
						ac.MaxTorque = joint.BaseTorque
							* (1.0 + joint.Ramp * (cfg.TorqueMultiplier - 1.0))
						ac.MaxForce = math.max(200.0, ac.MaxForce)
						if BETA_DAMP_SUPPORT then
							local dynamic = ac :: any
							dynamic.AngularStrength = math.clamp(
								joint.BaseStrength
									* (1.0 + joint.Ramp * (cfg.StrengthMultiplier - 1.0)),
								0.06,
								1.5
							)
							dynamic.AngularDamping = math.clamp(
								joint.BaseDamping
									* (1.0 + joint.Ramp * (cfg.DampingMultiplier - 1.0)),
								0.35,
								1.25
							)
						end
					end
				end
			end
		end
	end)
end

function MonsterRigBuilder.GetHipHeight(species: MonsterSpeciesDef): number
	local tpl = CloudModelLoader.FindTemplate(species.Id, MonsterConfig.TemplateFolderName)
	return JointSpecs.resolveEffectiveSpec(species, tpl).HipHeight
end


local function addNoCollide(parent: Instance, partA: BasePart?, partB: BasePart?)
	if not partA or not partB or partA == partB then
		return
	end
	local nc = Instance.new("NoCollisionConstraint")
	nc.Name = "NoCol_" .. partA.Name .. "_" .. partB.Name
	nc.Part0 = partA
	nc.Part1 = partB
	nc.Parent = parent
end

local function weldParts(parentPart: BasePart, childPart: BasePart): WeldConstraint
	local weld = Instance.new("WeldConstraint")
	weld.Name = "Weld_" .. childPart.Name
	weld.Part0 = parentPart
	weld.Part1 = childPart
	weld.Parent = childPart
	return weld
end

local function createAjuJoint(
	jointName: string,
	part0: BasePart,
	part1: BasePart,
	jointWorldCF: CFrame,
	coneDeg: number,
	pitchDeg: number,
	maxTorque: number,
	maxForce: number
): (AnimationConstraint, BallSocketConstraint)
	local att0 = Instance.new("Attachment")
	att0.Name = jointName .. "RigAttachment"
	att0.CFrame = part0.CFrame:ToObjectSpace(jointWorldCF)
	att0.Parent = part0

	local att1 = Instance.new("Attachment")
	att1.Name = jointName .. "RigAttachment"
	att1.CFrame = part1.CFrame:ToObjectSpace(jointWorldCF)
	att1.Parent = part1

	local sock = Instance.new("BallSocketConstraint")
	sock.Name = jointName .. "_Socket"
	sock.Attachment0 = att0
	sock.Attachment1 = att1
	sock.LimitsEnabled = true
	sock.UpperAngle = coneDeg
	sock.TwistLimitsEnabled = true
	sock.TwistLowerAngle = -pitchDeg
	sock.TwistUpperAngle = pitchDeg
	sock.Restitution = 0.0
	sock.MaxFrictionTorque = 28.0 * math.max(1.0, maxTorque / 26000)
	sock.Enabled = true
	sock.Parent = part1

	local ac = Instance.new("AnimationConstraint")
	ac.Name = jointName
	ac.Attachment0 = att0
	ac.Attachment1 = att1
	ac.Transform = CFrame.identity
	JointSpecs.tuneAnimConstraint(ac, true, true, maxTorque, maxForce, 1.0, 0.95)
	ac.Parent = part1

	addNoCollide(part1, part0, part1)
	return ac, sock
end

local function stampComponentAttributes(part: BasePart, compDef: MonsterComponentDef)
	part:SetAttribute(ATTR.MonsterComponentId, compDef.Id)
	part:SetAttribute(ATTR.MonsterComponentKind, compDef.Kind)
	part:SetAttribute(ATTR.MonsterComponentHp, compDef.MaxHp)
	part:SetAttribute(ATTR.MonsterComponentMaxHp, compDef.MaxHp)
	part:SetAttribute(ATTR.MonsterComponentBroken, false)
	part:SetAttribute(ATTR.MonsterDropMaterialId, compDef.DropMaterialId)
	part:SetAttribute(ATTR.MonsterDropTier, compDef.DropTier)
end

local function registerComponent(
	rigParts: { [string]: BasePart },
	rigWelds: { [string]: WeldConstraint },
	species: MonsterSpeciesDef,
	compId: string,
	part: BasePart,
	weld: WeldConstraint
)
	local compDef = species.Components[compId]
	if not compDef then
		return
	end
	stampComponentAttributes(part, compDef)
	rigParts[compId] = part
	rigWelds[compId] = weld
end

local function createMonsterHumanoidAndRoot(
	model: Model,
	species: MonsterSpeciesDef,
	spawnCF: CFrame
): (Humanoid, BasePart, Attachment, AlignPosition, AlignOrientation)
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(1.6 * species.Scale, 1.4 * species.Scale, 2.2 * species.Scale)
	hrp.CFrame = spawnCF
	hrp.Transparency = 1.0
	hrp.Anchored = false
	hrp.CanCollide = false
	hrp.CanQuery = false
	hrp.CanTouch = false
	hrp.CastShadow = false
	hrp.Massless = false
	hrp.CustomPhysicalProperties = PhysicalProperties.new(0.05, 0.3, 0.0, 1.0, 1.0)
	hrp.RootPriority = 127
	hrp.Parent = model
	model.PrimaryPart = hrp

	local hum = Instance.new("Humanoid")
	hum.Name = "Humanoid"
	hum.RigType = Enum.HumanoidRigType.R15
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum.AutoRotate = false
	hum.EvaluateStateMachine = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.MaxHealth = species.MaxHealth
	hum.Health = species.MaxHealth
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	hum.PlatformStand = true
	hum.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = hum

	local rootMoveAtt = Instance.new("Attachment")
	rootMoveAtt.Name = "MonsterRootAttachment"
	rootMoveAtt.Parent = hrp

	local goalAtt = Instance.new("Attachment")
	goalAtt.Name = "MonsterGoal_" .. model.Name
	goalAtt.CFrame = Workspace.Terrain.CFrame:ToObjectSpace(spawnCF)
	goalAtt.Parent = Workspace.Terrain

	local alignPos = Instance.new("AlignPosition")
	alignPos.Name = "MonsterDrivePosition"
	alignPos.Attachment0 = rootMoveAtt
	alignPos.Attachment1 = goalAtt
	alignPos.ApplyAtCenterOfMass = false
	alignPos.MaxForce = 680000 * species.Scale * species.Scale
	alignPos.MaxVelocity = 65.0
	alignPos.Responsiveness = 40.0
	alignPos.RigidityEnabled = true
	alignPos.Enabled = true
	alignPos.Parent = hrp

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "MonsterDriveOrientation"
	alignOri.Attachment0 = rootMoveAtt
	alignOri.Attachment1 = goalAtt
	alignOri.MaxTorque = 950000 * species.Scale * species.Scale
	alignOri.MaxAngularVelocity = 24.0
	alignOri.Responsiveness = 44.0
	alignOri.RigidityEnabled = true
	alignOri.Enabled = true
	alignOri.Parent = hrp

	return hum, hrp, goalAtt, alignPos, alignOri
end

local function makeFallbackPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = true
	p.CanTouch = false
	p.Massless = false
	p.Parent = parent
	return p
end

-- Species that share a mesh and texture set are told apart by multiplying the texture color
local function applySpeciesTint(part: BasePart, partName: string, species: MonsterSpeciesDef)
	local isArmor = string.find(partName, "Plate") ~= nil
		or string.find(partName, "Foot") ~= nil
		or string.find(partName, "LowerLeg") ~= nil
		or partName == "Head"
	local tint = if partName == "Head" and species.HeadTint then species.HeadTint elseif isArmor then species.ArmorTint else species.BodyTint
	if not tint or partName == "OpticVisor" or partName == "Comp_AcidSac" or string.find(partName, "Tendon") or (partName == "Comp_ReactorCore" and species.Id == "ArmoredBehemoth") then
		return
	end
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if surface then
		surface.Color = tint
	else
		part.Color = tint
	end
end

function MonsterRigBuilder.Build(species: MonsterSpeciesDef, spawnId: string, spawnCF: CFrame): BuiltMonsterRig
	bipedAnim.ensurePreSimulationLoop()
	ensureSoftLimitLoop()

	local template = CloudModelLoader.FindTemplate(species.Id, MonsterConfig.TemplateFolderName)
	local spec = JointSpecs.resolveEffectiveSpec(species, template)
	local s = species.Scale
	local model = Instance.new("Model")
	model.Name = species.DisplayName .. "_" .. spawnId

	local humanoid, hrp, goalAtt, alignPos, alignOri = createMonsterHumanoidAndRoot(model, species, spawnCF)

	local byName: { [string]: BasePart } = {}

	if template then
		local cloned = template:Clone()
		local rawList: { BasePart } = {}
		if cloned:IsA("BasePart") then
			table.insert(rawList, cloned)
		else
			for _, desc in cloned:GetDescendants() do
				if desc:IsA("BasePart") then
					table.insert(rawList, desc)
				elseif desc:IsA("JointInstance") or desc:IsA("WeldConstraint") or desc:IsA("BaseScript") then
					desc:Destroy()
				end
			end
		end

		local tempMap: { [string]: BasePart } = {}
		for _, p in rawList do
			local cname = string.gsub(p.Name, "%.%d+$", "")
			tempMap[cname] = p
		end

		local rawUT = tempMap["UpperTorso"]
		local rawLT = tempMap["LowerTorso"]
		if rawUT and rawLT and tempMap["Head"] then
			local rawDelta = rawUT.Position - rawLT.Position
			local rawForward = if rawDelta.Magnitude > 0.05
				then rawUT.CFrame:VectorToObjectSpace(rawDelta)
				else Vector3.new(0, 0, -1)
			local isFlippedZ = rawForward.Z > 0.0
			local rotFix = if isFlippedZ then CFrame.Angles(0, math.pi, 0) else CFrame.identity
			local utLocal = Vector3.new(
				0.0,
				spec.UpperTorsoBlenderCenter.Y,
				if isFlippedZ then spec.UpperTorsoBlenderCenter.Z else -spec.UpperTorsoBlenderCenter.Z
			)
			local rawOriginCF = if rawDelta.Magnitude > 0.05 then (rawUT.CFrame * CFrame.new(-utLocal)) else rawUT.CFrame

			for cname, part in tempMap do
				part.Name = cname
				part.CFrame = spawnCF * rotFix * rawOriginCF:ToObjectSpace(part.CFrame)
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
				part.Anchored = false
				part.CanTouch = false
				part.CanQuery = true
				part.CanCollide = (cname == "UpperTorso" or cname == "LowerTorso")
				part.Massless = false
				part.RootPriority = -10
				if part:IsA("MeshPart") then
					part.DoubleSided = true
				end

				local partPhysMat = if string.find(cname, "Plate") ~= nil
					then Enum.Material.CorrodedMetal
					else Enum.Material.Slate
				part.Material = partPhysMat
				part.Reflectance = 0
				applySpeciesTint(part, cname, species)

				part.Parent = model
				byName[cname] = part
			end

			local checkFL = byName["FL_UpperLeg"]
			local checkFR = byName["FR_UpperLeg"]
			if checkFL and checkFR then
				local flLocalX = spawnCF:PointToObjectSpace(checkFL.Position).X
				local frLocalX = spawnCF:PointToObjectSpace(checkFR.Position).X
				if flLocalX > 0.05 and frLocalX < -0.05 then
					local swapPairs = {
						{ "FL_UpperLeg", "FR_UpperLeg" },
						{ "FL_LowerLeg", "FR_LowerLeg" },
						{ "FL_Foot", "FR_Foot" },
						{ "RL_UpperLeg", "RR_UpperLeg" },
						{ "RL_LowerLeg", "RR_LowerLeg" },
						{ "RL_Foot", "RR_Foot" },
						{ "Comp_LeftArmorPlate", "Comp_RightArmorPlate" },
						{ "Comp_FrontLeftPlate", "Comp_FrontRightPlate" },
						{ "Comp_LeftLegTendon", "Comp_RightLegTendon" },
					}
					for _, pair in swapPairs do
						local a = byName[pair[1]]
						local b = byName[pair[2]]
						if a and b then
							a.Name = pair[2]
							b.Name = pair[1]
							byName[pair[1]] = b
							byName[pair[2]] = a
						end
					end
				end
			end
		end
		cloned:Destroy()
	end

	-- Offline procedural fallback parts matching Bipedal Wendigo or Quadruped Behemoth
	if not byName["UpperTorso"] or not byName["LowerTorso"] or not byName["Head"] then
		if spec.IsBipedal then
			byName["UpperTorso"] = makeFallbackPart(model, "UpperTorso", Vector3.new(2.2, 2.4, 1.6), spawnCF * CFrame.new(0, 2.50, -0.50), species.BodyColor, Enum.Material.Slate)
			byName["LowerTorso"] = makeFallbackPart(model, "LowerTorso", Vector3.new(1.5, 1.8, 1.2), spawnCF * CFrame.new(0, 0.48, 0.10), species.BodyColor, Enum.Material.Slate)
			byName["Head"] = makeFallbackPart(model, "Head", Vector3.new(1.5, 1.4, 2.1), spawnCF * CFrame.new(0, 3.50, -2.20), species.BodyColor, Enum.Material.Slate)
			byName["OpticVisor"] = makeFallbackPart(model, "OpticVisor", Vector3.new(1.0, 0.22, 0.30), spawnCF * CFrame.new(0, 3.52, -2.35), Color3.fromRGB(235, 38, 32), Enum.Material.Neon)
			byName["Tail"] = makeFallbackPart(model, "Tail", Vector3.new(0.45, 0.45, 2.4), spawnCF * CFrame.new(0, -1.35, 1.70), species.AccentColor, Enum.Material.Slate)
		else
			byName["UpperTorso"] = makeFallbackPart(model, "UpperTorso", Vector3.new(2.1 * s, 1.55 * s, 2.5 * s), spawnCF * CFrame.new(0, 0.18 * s, -1.05 * s), species.BodyColor, Enum.Material.Slate)
			byName["LowerTorso"] = makeFallbackPart(model, "LowerTorso", Vector3.new(1.75 * s, 1.35 * s, 2.2 * s), spawnCF * CFrame.new(0, 0.05 * s, 1.25 * s), species.BodyColor, Enum.Material.Slate)
			byName["Head"] = makeFallbackPart(model, "Head", Vector3.new(1.45 * s, 1.15 * s, 1.95 * s), spawnCF * CFrame.new(0, 0.34 * s, -3.25 * s), species.BodyColor, Enum.Material.Slate)
			byName["OpticVisor"] = makeFallbackPart(model, "OpticVisor", Vector3.new(1.25 * s, 0.25 * s, 0.35 * s), spawnCF * CFrame.new(0, 0.55 * s, -3.85 * s), Color3.fromRGB(255, 168, 54), Enum.Material.Neon)
			byName["Tail"] = makeFallbackPart(model, "Tail", Vector3.new(0.42 * s, 0.42 * s, 2.45 * s), spawnCF * CFrame.new(0, 0.22 * s, 3.55 * s), species.AccentColor, Enum.Material.Slate)
		end
		byName["UpperTorso"].CanCollide = true
		byName["LowerTorso"].CanCollide = true

		local legDefs = {
			{ Tag = "FL", J = spec.FL, IsArm = spec.IsBipedal },
			{ Tag = "FR", J = spec.FR, IsArm = spec.IsBipedal },
			{ Tag = "RL", J = spec.RL, IsArm = false },
			{ Tag = "RR", J = spec.RR, IsArm = false },
		}
		for _, ld in legDefs do
			local uLen = (ld.J.Hip - ld.J.Knee).Magnitude
			local lLen = (ld.J.Knee - ld.J.Ankle).Magnitude
			byName[ld.Tag .. "_UpperLeg"] = makeFallbackPart(model, ld.Tag .. "_UpperLeg", Vector3.new(0.55 * s, math.max(1.0, uLen), 0.62 * s), spawnCF * CFrame.new((ld.J.Hip + ld.J.Knee) * 0.5), species.BodyColor, Enum.Material.Slate)
			byName[ld.Tag .. "_LowerLeg"] = makeFallbackPart(model, ld.Tag .. "_LowerLeg", Vector3.new(0.46 * s, math.max(1.0, lLen), 0.50 * s), spawnCF * CFrame.new((ld.J.Knee + ld.J.Ankle) * 0.5), species.AccentColor, Enum.Material.CorrodedMetal)
			local footOff = if ld.IsArm then Vector3.new(0, -0.75, -0.18) else Vector3.new(0, -0.28 * s, -0.28 * s)
			local footSz = if ld.IsArm then Vector3.new(0.55, 1.45, 0.65) else Vector3.new(0.68 * s, 0.38 * s, 0.95 * s)
			byName[ld.Tag .. "_Foot"] = makeFallbackPart(model, ld.Tag .. "_Foot", footSz, spawnCF * CFrame.new(ld.J.Ankle + footOff), species.BodyColor, Enum.Material.Slate)
		end

		if species.Id == "StalkerHound" then
			local utPos = if spec.IsBipedal then Vector3.new(0, 2.60, -0.10) else Vector3.new(0, 0.78 * s, -0.95 * s)
			local shY = if spec.IsBipedal then 3.05 else 0.34 * s
			local shX = if spec.IsBipedal then 1.65 else 1.12 * s
			local sacPos = if spec.IsBipedal then Vector3.new(0, 0.64, 0.45) else Vector3.new(0, 0.68 * s, 1.35 * s)
			byName["Comp_SpineCore"] = makeFallbackPart(model, "Comp_SpineCore", Vector3.new(0.95 * s, 1.25 * s, 0.95 * s), spawnCF * CFrame.new(utPos), species.CoreColor, Enum.Material.Neon)
			byName["Comp_LeftArmorPlate"] = makeFallbackPart(model, "Comp_LeftArmorPlate", Vector3.new(0.45 * s, 1.15 * s, 1.35 * s), spawnCF * CFrame.new(-shX, shY, -0.65), species.ArmorColor, Enum.Material.CorrodedMetal)
			byName["Comp_RightArmorPlate"] = makeFallbackPart(model, "Comp_RightArmorPlate", Vector3.new(0.45 * s, 1.15 * s, 1.35 * s), spawnCF * CFrame.new(shX, shY, -0.65), species.ArmorColor, Enum.Material.CorrodedMetal)
			byName["Comp_AcidSac"] = makeFallbackPart(model, "Comp_AcidSac", Vector3.new(1.25 * s, 0.95 * s, 1.15 * s), spawnCF * CFrame.new(sacPos), species.AcidColor, Enum.Material.Neon)
		else
			byName["Comp_ReactorCore"] = makeFallbackPart(model, "Comp_ReactorCore", Vector3.new(1.55 * s, 1.15 * s, 1.95 * s), spawnCF * CFrame.new(0, 0.85 * s, -1.15 * s), species.CoreColor, Enum.Material.Neon)
			byName["Comp_FrontLeftPlate"] = makeFallbackPart(model, "Comp_FrontLeftPlate", Vector3.new(0.55 * s, 2.05 * s, 2.35 * s), spawnCF * CFrame.new(-1.92 * s, 0.42 * s, -1.25 * s), species.ArmorColor, Enum.Material.CorrodedMetal)
			byName["Comp_FrontRightPlate"] = makeFallbackPart(model, "Comp_FrontRightPlate", Vector3.new(0.55 * s, 2.05 * s, 2.35 * s), spawnCF * CFrame.new(1.92 * s, 0.42 * s, -1.25 * s), species.ArmorColor, Enum.Material.CorrodedMetal)
			byName["Comp_BackPlate"] = makeFallbackPart(model, "Comp_BackPlate", Vector3.new(2.85 * s, 0.52 * s, 2.65 * s), spawnCF * CFrame.new(0, 1.62 * s, -0.95 * s), species.ArmorColor, Enum.Material.CorrodedMetal)
			byName["Comp_HeadPlate"] = makeFallbackPart(model, "Comp_HeadPlate", Vector3.new(2.35 * s, 0.72 * s, 2.25 * s), spawnCF * CFrame.new(0, 0.96 * s, -3.85 * s), species.ArmorColor, Enum.Material.CorrodedMetal)
			byName["Comp_AcidSac"] = makeFallbackPart(model, "Comp_AcidSac", Vector3.new(1.85 * s, 1.35 * s, 1.85 * s), spawnCF * CFrame.new(0, 1.24 * s, 1.55 * s), species.AcidColor, Enum.Material.Neon)
		end
		byName["Comp_LeftLegTendon"] = makeFallbackPart(model, "Comp_LeftLegTendon", Vector3.new(0.36 * s, 0.92 * s, 0.42 * s), spawnCF * CFrame.new(spec.RL.Knee.X, (spec.RL.Knee.Y + spec.RL.Ankle.Y) * 0.5, spec.RL.Ankle.Z + 0.32 * s), species.TendonColor, Enum.Material.Neon)
		byName["Comp_RightLegTendon"] = makeFallbackPart(model, "Comp_RightLegTendon", Vector3.new(0.36 * s, 0.92 * s, 0.42 * s), spawnCF * CFrame.new(spec.RR.Knee.X, (spec.RR.Knee.Y + spec.RR.Ankle.Y) * 0.5, spec.RR.Ankle.Z + 0.32 * s), species.TendonColor, Enum.Material.Neon)
	end

	local upperTorso = byName["UpperTorso"]
	local lowerTorso = byName["LowerTorso"]
	local headPart = byName["Head"]
	local tailPart = byName["Tail"]
	local visorPart = byName["OpticVisor"]

	local torqueScale = math.max(1.0, spec.HipHeight / 2.55) ^ 2
	local waistCone = if spec.IsBipedal then 42 else 22
	local waistPitchLim = if spec.IsBipedal then 48 else 28
	local neckCone = if spec.IsBipedal then 46 else 36
	local neckPitchLim = if spec.IsBipedal then 54 else 42
	local tailCone = if spec.IsBipedal then 68 else 42

	local rootAnim, rootSocket = createAjuJoint("Root", hrp, lowerTorso, spawnCF, 24, 30, 100000 * torqueScale, 120000 * torqueScale)
	local waistAnim, waistSocket = createAjuJoint("Waist", lowerTorso, upperTorso, spawnCF * CFrame.new(spec.Waist), waistCone, waistPitchLim, 42000 * torqueScale, 88000 * torqueScale)
	local neckAnim, neckSocket = createAjuJoint("Neck", upperTorso, headPart, spawnCF * CFrame.new(spec.Neck), neckCone, neckPitchLim, 28000 * torqueScale, 68000 * torqueScale)
	local tailAnim: AnimationConstraint? = nil
	local tailSocket: BallSocketConstraint? = nil
	if tailPart then
		local ta, ts = createAjuJoint("TailJoint", lowerTorso, tailPart, spawnCF * CFrame.new(spec.TailJoint), tailCone, 45, 14000 * torqueScale, 40000 * torqueScale)
		tailAnim = ta
		tailSocket = ts
	end

	if visorPart then
		weldParts(headPart, visorPart)
		addNoCollide(visorPart, headPart, visorPart)
	end

	local bodyParts: { BasePart } = { upperTorso, lowerTorso, headPart }
	if tailPart then
		table.insert(bodyParts, tailPart)
	end

	local function buildLegChain(
		tag: string,
		parentTorso: BasePart,
		jSpec: { Hip: Vector3, Knee: Vector3, Ankle: Vector3 },
		isBipedalArm: boolean
	): MonsterLegChain?
		local uPart = byName[tag .. "_UpperLeg"]
		local lPart = byName[tag .. "_LowerLeg"]
		local fPart = byName[tag .. "_Foot"]
		if not uPart or not lPart or not fPart then
			return nil
		end
		table.insert(bodyParts, uPart)
		table.insert(bodyParts, lPart)
		table.insert(bodyParts, fPart)

		local isGoliathArm = (species.Id == "CinderGoliath") and (tag == "FL" or tag == "FR")
		local wideArm = isBipedalArm or isGoliathArm
		local hipCone = if wideArm then 65 else 24
		local hipPitch = if wideArm then 115 else 68
		local kneeCone = if wideArm then 28 else 14
		local kneePitch = if wideArm then 90 else 78
		local ankleCone = if wideArm then 35 else 18

		local hipA, hipS = createAjuJoint(tag .. "_Hip", parentTorso, uPart, spawnCF * CFrame.new(jSpec.Hip), hipCone, hipPitch, 26000 * torqueScale, 64000 * torqueScale)
		local kneeA, kneeS = createAjuJoint(tag .. "_Knee", uPart, lPart, spawnCF * CFrame.new(jSpec.Knee), kneeCone, kneePitch, 22000 * torqueScale, 54000 * torqueScale)
		local ankleA, ankleS = createAjuJoint(tag .. "_Ankle", lPart, fPart, spawnCF * CFrame.new(jSpec.Ankle), ankleCone, 60, 16000 * torqueScale, 44000 * torqueScale)

		return {
			UpperLeg = uPart,
			LowerLeg = lPart,
			Foot = fPart,
			HipAnim = hipA,
			KneeAnim = kneeA,
			AnkleAnim = ankleA,
			HipSocket = hipS,
			KneeSocket = kneeS,
			AnkleSocket = ankleS,
		}
	end

	local legFL = buildLegChain("FL", upperTorso, spec.FL, spec.IsBipedal)
	local legFR = buildLegChain("FR", upperTorso, spec.FR, spec.IsBipedal)
	local legRL = buildLegChain("RL", lowerTorso, spec.RL, false)
	local legRR = buildLegChain("RR", lowerTorso, spec.RR, false)

	local noCollideFolder = Instance.new("Folder")
	noCollideFolder.Name = "NoCollisionConstraints"
	noCollideFolder.Parent = model
	for i = 1, #bodyParts do
		addNoCollide(noCollideFolder, hrp, bodyParts[i])
		if visorPart then
			addNoCollide(noCollideFolder, visorPart, bodyParts[i])
		end
		for j = i + 1, #bodyParts do
			addNoCollide(noCollideFolder, bodyParts[i], bodyParts[j])
		end
	end

	local componentParts: { [string]: BasePart } = {}
	local componentWelds: { [string]: WeldConstraint } = {}
	local corePart: BasePart? = nil
	local coreLight: PointLight? = nil

	for cname, part in byName do
		addNoCollide(part, hrp, part)
		local compId = string.match(cname, "^Comp_(.+)$")
		if compId and species.Components[compId] then
			local hostLimb: BasePart = upperTorso
			if compId == "HeadPlate" or compId == "AcousticCrest" or compId == "VocalSac" then
				hostLimb = headPart
			elseif compId == "AcidSac" and species.Id ~= "CinderGoliath" then
				hostLimb = lowerTorso
			elseif (compId == "LeftLegTendon" or compId == "LeftWebbedTendon") and legRL then
				hostLimb = legRL.LowerLeg
			elseif (compId == "RightLegTendon" or compId == "RightWebbedTendon") and legRR then
				hostLimb = legRR.LowerLeg
			end

			part.CanCollide = false
			local w = weldParts(hostLimb, part)
			for _, bp in bodyParts do
				addNoCollide(part, bp, part)
			end
			registerComponent(componentParts, componentWelds, species, compId, part, w)

			local compDef = species.Components[compId]
			local lightRange = if species.Id == "CinderGoliath"
				then 14.5
				elseif species.Id == "ArmoredBehemoth"
				then 11.0
				else 9.0
			if compDef.Kind == "WeakpointCore" then
				local light = Instance.new("PointLight")
				light.Color = species.CoreColor
				light.Brightness = 0.85
				light.Range = lightRange
				light.Parent = part
				corePart = part
				coreLight = light
			elseif compDef.Kind == "ElementalSac" then
				local sacLight = Instance.new("PointLight")
				sacLight.Color = species.AcidColor
				sacLight.Brightness = 1.05
				sacLight.Range = lightRange
				sacLight.Parent = part
			end
		end
	end

	local function extractLegJoints(chain: MonsterLegChain?): ProceduralMonsterAnim.LegAnimJoints
		if not chain then
			return { Hip = nil, Knee = nil, Ankle = nil }
		end
		return {
			Hip = chain.HipAnim,
			Knee = chain.KneeAnim,
			Ankle = chain.AnkleAnim,
		}
	end

	model:SetAttribute("MonsterIsBipedal", spec.IsBipedal)
	model:SetAttribute(WENDIGO_POSE_ATTR, "None")
	model:SetAttribute(WENDIGO_ENRAGE_ATTR, false)

	local built: BuiltMonsterRig = {
		Model = model,
		Humanoid = humanoid,
		Root = hrp,
		UpperTorso = upperTorso,
		LowerTorso = lowerTorso,
		HeadPivot = headPart,
		TailPivot = tailPart or lowerTorso,
		GoalAttachment = goalAtt,
		AlignPos = alignPos,
		AlignOri = alignOri,
		RootAnim = rootAnim,
		RootSocket = rootSocket,
		WaistAnim = waistAnim,
		WaistSocket = waistSocket,
		NeckAnim = neckAnim,
		NeckSocket = neckSocket,
		TailAnim = tailAnim,
		TailSocket = tailSocket,
		Legs = {
			FL = legFL,
			FR = legFR,
			RL = legRL,
			RR = legRR,
		},
		AnimJoints = {
			Root = rootAnim,
			Waist = waistAnim,
			Neck = neckAnim,
			Tail = tailAnim,
			FL = extractLegJoints(legFL),
			FR = extractLegJoints(legFR),
			RL = extractLegJoints(legRL),
			RR = extractLegJoints(legRR),
		},
		SpeciesId = species.Id,
		IsBipedal = spec.IsBipedal,
		WalkSpeedRef = species.PatrolSpeed,
		RunSpeedRef = species.MoveSpeed,
		MoveSpeedStuds = 0.0,
		IdleClock = math.random() * 10.0,
		LastTelegraph = "None",
		TelegraphStartClock = os.clock(),
		LastWendigoPose = "None",
		WendigoPoseStartClock = os.clock(),
		BodyParts = bodyParts,
		VisorPart = visorPart,
		CorePart = corePart,
		CoreLight = coreLight,
		ComponentParts = componentParts,
		ComponentWelds = componentWelds,
		HipHeight = spec.HipHeight,
		IsCustomTemplate = false,
		PhysicsMode = "ActiveWalk",
		StridePhase = 0.0,
		SpeedRatio = 0.0,
		BodyPitchRad = 0.0,
		BodyRollRad = 0.0,
		CrippledLeft = false,
		CrippledRight = false,
	}

	registerSoftLimitRig(built)
	activeRigs[built] = true
	return built
end

function MonsterRigBuilder.SetPhysicsMode(
	rig: BuiltMonsterRig,
	mode: MonsterPhysicsMode,
	crippledLeft: boolean?,
	crippledRight: boolean?
)
	local cLeft = crippledLeft == true
	local cRight = crippledRight == true
	if rig.PhysicsMode == mode and rig.CrippledLeft == cLeft and rig.CrippledRight == cRight then
		return
	end

	rig.PhysicsMode = mode
	rig.CrippledLeft = cLeft
	rig.CrippledRight = cRight
	resetSoftLimitRamp(rig)

	local s = math.max(1.0, rig.HipHeight / 2.55)
	local tScale = s * s

	if mode == "FullRagdoll" then
		rig.AlignPos.Enabled = false
		rig.AlignOri.Enabled = false
		rig.Root.CanCollide = false
		rig.Humanoid.PlatformStand = true
		rig.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
		rig.Humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)

		rig.RootAnim.IsKinematic = false
		rig.RootAnim.Enabled = false
		if rig.WaistAnim then
			rig.WaistAnim.IsKinematic = false
			rig.WaistAnim.Enabled = false
		end
		if rig.NeckAnim then
			rig.NeckAnim.IsKinematic = false
			rig.NeckAnim.Enabled = false
		end
		if rig.TailAnim then
			rig.TailAnim.IsKinematic = false
			rig.TailAnim.Enabled = false
		end
		for _, chain in { rig.Legs.FL, rig.Legs.FR, rig.Legs.RL, rig.Legs.RR } do
			if chain then
				chain.HipAnim.IsKinematic = false
				chain.HipAnim.Enabled = false
				chain.KneeAnim.IsKinematic = false
				chain.KneeAnim.Enabled = false
				chain.AnkleAnim.IsKinematic = false
				chain.AnkleAnim.Enabled = false
			end
		end
		for _, bp in rig.BodyParts do
			if bp.Parent then
				bp.CanCollide = true
				bp.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.85, 0.0, 1.0, 1.0)
			end
		end
		for _, cp in rig.ComponentParts do
			if cp.Parent and cp:IsDescendantOf(rig.Model) then
				cp.CanCollide = false
			end
		end
	elseif mode == "Stumble" then
		rig.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		rig.Root.CanCollide = true
		rig.AlignPos.Enabled = true
		rig.AlignPos.RigidityEnabled = false
		rig.AlignPos.Responsiveness = 16.0
		rig.AlignOri.Enabled = true
		rig.AlignOri.RigidityEnabled = false
		rig.AlignOri.Responsiveness = 11.0
		rig.Humanoid.PlatformStand = true

		JointSpecs.tuneAnimConstraint(rig.RootAnim, true, true, 100000 * tScale, 120000 * tScale, 1.0, 1.0)
		if rig.WaistAnim then
			JointSpecs.tuneAnimConstraint(rig.WaistAnim, true, false, 6500 * tScale, 60000 * tScale, 0.32, 0.84)
		end
		if rig.NeckAnim then
			JointSpecs.tuneAnimConstraint(rig.NeckAnim, true, false, 4500 * tScale, 45000 * tScale, 0.28, 0.80)
		end
		if rig.TailAnim then
			JointSpecs.tuneAnimConstraint(rig.TailAnim, true, false, 3000 * tScale, 30000 * tScale, 0.26, 0.80)
		end

		local function tuneStumbleLeg(chain: MonsterLegChain?, isCrippled: boolean)
			if not chain then
				return
			end
			local str = if isCrippled then 0.12 else 0.42
			local trq = (if isCrippled then 800 else 6500) * tScale
			JointSpecs.tuneAnimConstraint(chain.HipAnim, true, false, trq, 50000 * tScale, str, 0.85)
			JointSpecs.tuneAnimConstraint(chain.KneeAnim, true, false, trq * 0.85, 45000 * tScale, str, 0.85)
			JointSpecs.tuneAnimConstraint(chain.AnkleAnim, true, false, trq * 0.70, 38000 * tScale, str, 0.85)
		end
		tuneStumbleLeg(rig.Legs.FL, false)
		tuneStumbleLeg(rig.Legs.FR, false)
		tuneStumbleLeg(rig.Legs.RL, cLeft)
		tuneStumbleLeg(rig.Legs.RR, cRight)

		for _, bp in rig.BodyParts do
			if bp.Parent then
				bp.CanCollide = (bp == rig.UpperTorso or bp == rig.LowerTorso or bp == rig.HeadPivot)
			end
		end
	else
		rig.AlignPos.Enabled = true
		rig.AlignPos.RigidityEnabled = true
		rig.AlignPos.Responsiveness = 40.0
		rig.AlignOri.Enabled = true
		rig.AlignOri.RigidityEnabled = true
		rig.AlignOri.Responsiveness = 44.0
		rig.Humanoid.PlatformStand = true

		JointSpecs.tuneAnimConstraint(rig.RootAnim, true, true, 100000 * tScale, 120000 * tScale, 1.0, 1.0)
		if rig.WaistAnim then
			JointSpecs.tuneAnimConstraint(rig.WaistAnim, true, true, 38000 * tScale, 85000 * tScale, 0.95, 0.95)
		end
		if rig.NeckAnim then
			JointSpecs.tuneAnimConstraint(rig.NeckAnim, true, true, 26000 * tScale, 65000 * tScale, 0.95, 0.95)
		end
		if rig.TailAnim then
			JointSpecs.tuneAnimConstraint(rig.TailAnim, true, true, 12000 * tScale, 38000 * tScale, 0.90, 0.95)
		end

		local function tuneWalkLeg(chain: MonsterLegChain?, isCrippled: boolean)
			if not chain then
				return
			end
			local kin = not isCrippled
			local str = if isCrippled then 0.14 else 0.95
			local trq = (if isCrippled then 900 else 24000) * tScale
			JointSpecs.tuneAnimConstraint(chain.HipAnim, true, kin, trq, 60000 * tScale, str, 0.90)
			JointSpecs.tuneAnimConstraint(chain.KneeAnim, true, kin, trq * 0.85, 52000 * tScale, str, 0.90)
			JointSpecs.tuneAnimConstraint(chain.AnkleAnim, true, kin, trq * 0.70, 42000 * tScale, str, 0.90)
			chain.Foot.CanCollide = isCrippled
		end
		tuneWalkLeg(rig.Legs.FL, false)
		tuneWalkLeg(rig.Legs.FR, false)
		tuneWalkLeg(rig.Legs.RL, cLeft)
		tuneWalkLeg(rig.Legs.RR, cRight)

		for _, bp in rig.BodyParts do
			if bp.Parent and bp.Name ~= "RL_Foot" and bp.Name ~= "RR_Foot" then
				bp.CanCollide = (bp == rig.UpperTorso or bp == rig.LowerTorso)
			end
		end
	end
	refreshSoftLimitBases(rig)
end

function MonsterRigBuilder.ApplyImpactImpulse(
	rig: BuiltMonsterRig,
	hitPart: BasePart?,
	pushDir: Vector3,
	massVelScale: number
)
	local target: BasePart = rig.UpperTorso
	if hitPart and hitPart:IsDescendantOf(rig.Model) and hitPart ~= rig.Root and not hitPart.Massless then
		target = hitPart
	end
	if not target.Parent then
		return
	end
	local safeDir = if pushDir.Magnitude > 1e-3 then pushDir.Unit else Vector3.new(0, 0.35, 1).Unit
	local m = math.max(target.Mass, 0.5)
	target:ApplyImpulse(safeDir * (m * massVelScale))
end

function MonsterRigBuilder.Destroy(rig: BuiltMonsterRig)
	activeRigs[rig] = nil
	softLimitJoints[rig] = nil
	if rig.GoalAttachment.Parent then
		rig.GoalAttachment:Destroy()
	end
	if rig.Model.Parent then
		rig.Model:Destroy()
	end
end

function MonsterRigBuilder.ApplyPose(
	rig: BuiltMonsterRig,
	rootCF: CFrame,
	stridePhase: number,
	speedRatio: number,
	bodyPitchRad: number,
	bodyRollRad: number,
	collapseRatio: number,
	crippled: boolean,
	desiredMode: MonsterPhysicsMode?,
	crippledLeft: boolean?,
	crippledRight: boolean?
)
	if not rig.Root.Parent then
		return
	end

	local cLeft = if crippledLeft ~= nil then crippledLeft else crippled
	local cRight = if crippledRight ~= nil then crippledRight else false
	local mode: MonsterPhysicsMode = desiredMode
		or (if collapseRatio >= 0.75 then "FullRagdoll" elseif collapseRatio > 0.15 then "Stumble" else "ActiveWalk")

	MonsterRigBuilder.SetPhysicsMode(rig, mode, cLeft, cRight)

	rig.StridePhase = stridePhase
	rig.SpeedRatio = speedRatio
	rig.MoveSpeedStuds = speedRatio * rig.RunSpeedRef
	rig.BodyPitchRad = bodyPitchRad
	rig.BodyRollRad = bodyRollRad

	if mode ~= "FullRagdoll" then
		local strideAmp = math.clamp(speedRatio, 0.0, 1.2) * (if crippled then 0.62 else 1.0)
		local limpRoll = if crippled then math.sin(stridePhase) * math.rad(8.5) * strideAmp else 0.0
		local sinkY = if crippled then (if rig.IsBipedal then -0.34 else -0.18) else 0.0
		rig.GoalAttachment.WorldCFrame = rootCF
			* CFrame.new(0, sinkY, 0)
			* CFrame.Angles(0, 0, bodyRollRad + limpRoll)
	end
end

return table.freeze(MonsterRigBuilder)
