--!strict
--!native

local SoftLimitConfig = require(script.Parent.SoftLimitConfig)
local SoftLimit = require(script.Parent.SoftLimit)
local Muscle = require(script.Parent.Muscle)

export type MuscleMode = SoftLimitConfig.MuscleMode

export type BetaSupportFlags = {
	AngularStrength: boolean,
	AngularDamping: boolean,
	LinearStrength: boolean,
	LinearDamping: boolean,
}

export type SoftLimitJoint = {
	name: string,
	baseName: string,
	ac: AnimationConstraint,
	bs: BallSocketConstraint,
	att0: Attachment,
	att1: Attachment,
	part: BasePart?,
	limits: SoftLimitConfig.SoftLimitLimits,
	nbp: CFrame,
	scale: number,
	smoothTorque: number,
	x: number,
	maxX: number,
}

type SavedConstraintState = {
	kind: "AnimationConstraint",
	isKinematic: boolean,
	maxForce: number,
	maxTorque: number,
	angStrength: number?,
	angDamping: number?,
	linStrength: number?,
	linDamping: number?,
}

type SavedBallSocketState = {
	kind: "BallSocketConstraint",
	limitsEnabled: boolean,
	maxFrictionTorque: number,
}

type SavedPartState = {
	kind: "BasePart",
	collide: boolean?,
	phys: PhysicalProperties | false | nil,
}

export type SavedRigState = { [Instance]: SavedConstraintState | SavedBallSocketState | SavedPartState }

export type SoftLimitState = {
	character: Model,
	joints: { SoftLimitJoint },
	rootAc: AnimationConstraint?,
	saved: SavedRigState,
	mode: MuscleMode,
	enterTime: number,
	muscle: number,
	deathMuscleFrom: number?,
	betaSupport: BetaSupportFlags?,
}

local SoftLimitRig = {}

local function findMatchingBallSocket(ac: AnimationConstraint): BallSocketConstraint?
	local parent = ac.Parent
	if not parent then
		return nil
	end
	local byName = parent:FindFirstChild(ac.Name .. "BallSocket")
	if byName and byName:IsA("BallSocketConstraint") then
		return byName
	end
	local att0 = ac.Attachment0
	local att1 = ac.Attachment1
	if not att0 or not att1 then
		return nil
	end
	for _, child in parent:GetChildren() do
		if child:IsA("BallSocketConstraint") and child.Attachment0 == att0 and child.Attachment1 == att1 then
			return child
		end
	end
	return nil
end

function SoftLimitRig.collect(character: Model): ({ SoftLimitJoint }, AnimationConstraint?)
	local joints: { SoftLimitJoint } = {}
	local root: AnimationConstraint? = nil
	local pad = math.rad(2)
	local minSoftSwing = math.rad(SoftLimitConfig.curve.minSoftSwingDeg)

	for _, d in character:GetDescendants() do
		if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			-- Restrict SoftLimit collection to direct R15 limb children so cosmetic attachments (e.g. shoulder lamp) stay untouched.
			if not d.Parent or not d.Parent:IsA("BasePart") or d.Parent.Parent ~= character then
				continue
			end
			local bs = findMatchingBallSocket(d)
			if bs then
				local base = SoftLimitConfig.baseName(d.Name)
				local twistDeg = SoftLimitConfig.nbpTwistDeg[base] or 0
				local twistRad = math.rad(twistDeg)
				local tMin = math.rad(bs.TwistLowerAngle)
				local tMax = math.rad(bs.TwistUpperAngle)
				if tMin + pad <= tMax - pad then
					twistRad = math.clamp(twistRad, tMin + pad, tMax - pad)
				else
					twistRad = (tMin + tMax) * 0.5
				end

				local part: BasePart? = if d.Parent and d.Parent:IsA("BasePart") then d.Parent else nil
				table.insert(joints, {
					name = d.Name,
					baseName = base,
					ac = d,
					bs = bs,
					att0 = d.Attachment0,
					att1 = d.Attachment1,
					part = part,
					limits = {
						swing = math.rad(bs.UpperAngle),
						twistMin = tMin,
						twistMax = tMax,
						nbpTwist = twistRad,
						softMargin = SoftLimitConfig.curve.softMargin,
						minSoftSwing = minSoftSwing,
					},
					nbp = CFrame.Angles(twistRad, 0, 0),
					scale = SoftLimitConfig.jointScale[base] or 1,
					smoothTorque = SoftLimitConfig.curve.minTorque,
					x = 0,
					maxX = 0,
				})
			elseif d.Name == "Root" then
				root = d
			end
		end
	end

	return joints, root
end

local function saveConstraint(ac: AnimationConstraint, beta: BetaSupportFlags?): SavedConstraintState
	local dyn = ac :: any
	return {
		kind = "AnimationConstraint",
		isKinematic = ac.IsKinematic,
		maxForce = ac.MaxForce,
		maxTorque = ac.MaxTorque,
		angStrength = if beta and beta.AngularStrength then dyn.AngularStrength else nil,
		angDamping = if beta and beta.AngularDamping then dyn.AngularDamping else nil,
		linStrength = if beta and beta.LinearStrength then dyn.LinearStrength else nil,
		linDamping = if beta and beta.LinearDamping then dyn.LinearDamping else nil,
	}
end

local function resetBetaDefaults(ac: AnimationConstraint, beta: BetaSupportFlags?)
	if not beta then
		return
	end
	local dyn = ac :: any
	-- Keep normalized Beta soft-constraint gains at critical 1.0 so MaxTorque curve drives the joint cleanly.
	if beta.AngularStrength then
		dyn.AngularStrength = 1.0
	end
	if beta.AngularDamping then
		dyn.AngularDamping = 1.0
	end
	if beta.LinearStrength then
		dyn.LinearStrength = 1.0
	end
	if beta.LinearDamping then
		dyn.LinearDamping = 1.0
	end
end

function SoftLimitRig.enter(
	character: Model,
	joints: { SoftLimitJoint },
	rootAc: AnimationConstraint?,
	initialMuscle: number,
	betaSupport: BetaSupportFlags?
): SavedRigState
	local saved: SavedRigState = {}
	local minTorque = SoftLimitConfig.curve.minTorque

	for _, j in joints do
		if not j.ac.Parent or not j.bs.Parent then
			continue
		end
		saved[j.ac] = saveConstraint(j.ac, betaSupport)
		j.ac.IsKinematic = false
		j.ac.MaxForce = 0
		j.ac.MaxTorque = minTorque
		resetBetaDefaults(j.ac, betaSupport)
		j.smoothTorque = minTorque + Muscle.torque(j.baseName, initialMuscle)
		j.x = 0
		j.maxX = 0

		saved[j.bs] = {
			kind = "BallSocketConstraint",
			limitsEnabled = j.bs.LimitsEnabled,
			maxFrictionTorque = j.bs.MaxFrictionTorque,
		}
		j.bs.LimitsEnabled = true
		j.bs.MaxFrictionTorque = j.bs.MaxFrictionTorque * SoftLimitConfig.frictionMultiplier
	end

	if rootAc and rootAc.Parent then
		saved[rootAc] = saveConstraint(rootAc, betaSupport)
		rootAc.IsKinematic = false
		rootAc.MaxForce = SoftLimitConfig.root.maxForce
		-- Critically damped Root tracking keeps invisible non-colliding HRP aligned with LowerTorso without phantom HRP spin.
		rootAc.MaxTorque = 600
		resetBetaDefaults(rootAc, betaSupport)
		if betaSupport and betaSupport.AngularStrength then
			(rootAc :: any).AngularStrength = 0.9
		end
	end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		-- Keep Massless untouched; a massless root on a non-kinematic constraint freezes the assembly.
		saved[hrp] = {
			kind = "BasePart",
			collide = hrp.CanCollide,
		}
		hrp.CanCollide = false
	end

	local rollProps = PhysicalProperties.new(0.7, 0.78, 0.14, 5, 2)
	for _, p in character:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			local rec: SavedPartState = {
				kind = "BasePart",
				phys = p.CustomPhysicalProperties or false,
			}
			p.CustomPhysicalProperties = rollProps
			if p.Name == "Head" and p:GetAttribute("LimbSevered") ~= true then
				rec.collide = p.CanCollide
				p.CanCollide = true
			end
			saved[p] = rec
		end
	end

	return saved
end

function SoftLimitRig.exit(saved: SavedRigState?)
	if not saved then
		return
	end
	for inst, v in saved do
		if not inst.Parent then
			continue
		end
		if v.kind == "AnimationConstraint" and inst:IsA("AnimationConstraint") then
			inst.IsKinematic = v.isKinematic
			inst.MaxForce = v.maxForce
			inst.MaxTorque = v.maxTorque
			local dyn = inst :: any
			if v.angStrength ~= nil then
				dyn.AngularStrength = v.angStrength
			end
			if v.angDamping ~= nil then
				dyn.AngularDamping = v.angDamping
			end
			if v.linStrength ~= nil then
				dyn.LinearStrength = v.linStrength
			end
			if v.linDamping ~= nil then
				dyn.LinearDamping = v.linDamping
			end
			inst.Transform = CFrame.identity
		elseif v.kind == "BallSocketConstraint" and inst:IsA("BallSocketConstraint") then
			inst.LimitsEnabled = v.limitsEnabled
			inst.MaxFrictionTorque = v.maxFrictionTorque
		elseif v.kind == "BasePart" and inst:IsA("BasePart") then
			if v.collide ~= nil and inst:GetAttribute("LimbSevered") ~= true then
				inst.CanCollide = v.collide
			end
			if v.phys ~= nil then
				inst.CustomPhysicalProperties = if v.phys == false then nil else v.phys
			end
		end
	end
end

function SoftLimitRig.step(state: SoftLimitState, dt: number, poseOverrideJoints: { [string]: boolean }?)
	local c = SoftLimitConfig.curve
	local stepDt = math.min(dt, 0.05)
	local elapsed = os.clock() - state.enterTime
	local muscleLevel = Muscle.strength(state.mode, elapsed)
	if state.mode == "Dead" and state.deathMuscleFrom ~= nil then
		local t = math.clamp(elapsed / SoftLimitConfig.deathDecaySec, 0, 1)
		muscleLevel = state.deathMuscleFrom * (1 - t * t * (3 - 2 * t))
		if t >= 1 then
			state.deathMuscleFrom = nil
		end
	end
	state.muscle = muscleLevel

	for _, j in state.joints do
		if not j.ac.Parent or not j.ac.Enabled or not j.att0.Parent or not j.att1.Parent then
			continue
		end
		if j.part and j.part:GetAttribute("LimbSevered") == true then
			continue
		end

		local hasPoseOverride = poseOverrideJoints ~= nil and poseOverrideJoints[j.name] == true
		if not hasPoseOverride then
			j.ac.Transform = j.nbp
		end

		local rel = j.att0.WorldCFrame:ToObjectSpace(j.att1.WorldCFrame)
		local swing, twist = SoftLimit.decompose(rel)
		local x = SoftLimit.deviation(swing, twist, j.limits)
		j.x = x
		if x > j.maxX then
			j.maxX = x
		end

		local effMuscle = if hasPoseOverride and state.mode ~= "Dead" then math.max(muscleLevel, 0.75) else muscleLevel
		local muscleTorque = Muscle.torque(j.baseName, effMuscle)
		local softTorque = SoftLimit.torque(x, c.k * j.scale, c.tauMax * j.scale, c.maxX)
		local target = c.minTorque + muscleTorque + softTorque
		local cur = j.smoothTorque
		local rate = if target > cur then c.attackRate else c.releaseRate
		local alpha = 1 - math.exp(-rate * stepDt)
		cur = cur + (target - cur) * alpha
		j.smoothTorque = cur
		j.ac.MaxTorque = cur
	end
end

return SoftLimitRig
