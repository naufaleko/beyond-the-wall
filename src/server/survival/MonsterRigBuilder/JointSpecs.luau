--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local Types = require(script.Parent.Types)

type MonsterSpeciesDef = MonsterConfig.MonsterSpeciesDef
type SpeciesJointSpec = Types.SpeciesJointSpec

local ATTR = SurvivalTypes.Attributes
local WENDIGO_POSE_ATTR = "WendigoAnimPose"
local WENDIGO_ENRAGE_ATTR = "WendigoEnraged"

local BETA_DAMP_SUPPORT: boolean = (function()
	local ok = pcall(function()
		local probe = Instance.new("AnimationConstraint")
		local _ = (probe :: any).AngularStrength
		probe:Destroy()
	end)
	return ok
end)()

-- Fallback spec if an older horizontal quadruped StalkerHound .glb is still cached
local LEGACY_QUADRUPED_HOUND_SPEC: SpeciesJointSpec = {
	IsBipedal = false,
	HipHeight = 2.60,
	UpperTorsoBlenderCenter = Vector3.new(0.0, 0.3075, 1.06),
	Waist = Vector3.new(0.0, 0.05, 0.25),
	Neck = Vector3.new(0.0, 0.32, -2.28),
	TailJoint = Vector3.new(0.0, 0.08, 2.28),
	FL = {
		Hip = Vector3.new(-1.18, -0.14, -1.48),
		Knee = Vector3.new(-1.22, -1.26, -1.24),
		Ankle = Vector3.new(-1.22, -2.14, -1.56),
	},
	FR = {
		Hip = Vector3.new(1.18, -0.14, -1.48),
		Knee = Vector3.new(1.22, -1.26, -1.24),
		Ankle = Vector3.new(1.22, -2.14, -1.56),
	},
	RL = {
		Hip = Vector3.new(-1.12, -0.12, 1.52),
		Knee = Vector3.new(-1.16, -1.22, 1.08),
		Ankle = Vector3.new(-1.16, -2.08, 1.68),
	},
	RR = {
		Hip = Vector3.new(1.12, -0.12, 1.52),
		Knee = Vector3.new(1.16, -1.22, 1.08),
		Ankle = Vector3.new(1.16, -2.08, 1.68),
	},
}

-- Exact joint pivots converted from Blender (bx, by, bz):
--   UpperTorsoBlenderCenter = (bx, bz, +by) [self-calibrated by rotFix]
--   Joint offsets           = (bx, bz, -by)
local JOINT_SPECS: { [string]: SpeciesJointSpec } = {
	StalkerHound = LEGACY_QUADRUPED_HOUND_SPEC,
	-- RukoLurker V5.0 Blind Acoustic Abomination (HipHeight = 2.60, GroundZ = -2.55)
	RukoLurker = {
		IsBipedal = false,
		HipHeight = 2.60,
		UpperTorsoBlenderCenter = Vector3.new(0.0000, 0.2301, 0.9475),
		Waist = Vector3.new(0.0000, 0.0400, 0.2600),
		Neck = Vector3.new(0.0000, 0.1400, -2.1400),
		TailJoint = Vector3.new(0.0000, 0.0600, 2.3000),
		FL = {
			Hip = Vector3.new(-1.2600, 0.0200, -1.4400),
			Knee = Vector3.new(-1.3800, -1.2400, -1.0800),
			Ankle = Vector3.new(-1.3000, -2.2200, -1.4800),
		},
		FR = {
			Hip = Vector3.new(1.2600, 0.0200, -1.4400),
			Knee = Vector3.new(1.3800, -1.2400, -1.0800),
			Ankle = Vector3.new(1.3000, -2.2200, -1.4800),
		},
		RL = {
			Hip = Vector3.new(-1.0200, -0.1000, 1.5600),
			Knee = Vector3.new(-1.1200, -1.1800, 0.9600),
			Ankle = Vector3.new(-1.1200, -2.0600, 1.7600),
		},
		RR = {
			Hip = Vector3.new(1.0200, -0.1000, 1.5600),
			Knee = Vector3.new(1.1200, -1.1800, 0.9600),
			Ankle = Vector3.new(1.1200, -2.0600, 1.7600),
		},
	},
	-- CiliwungCrawler V8.0 (Sprawled Amphibious Bio-Horror, HipHeight = 1.90, GroundZ = -1.88)
	CiliwungCrawler = {
		IsBipedal = false,
		HipHeight = 1.90,
		UpperTorsoBlenderCenter = Vector3.new(0.0000, 0.0400, 0.9400),
		Waist = Vector3.new(0.0000, -0.0200, 0.2400),
		Neck = Vector3.new(0.0000, 0.0400, -2.1000),
		TailJoint = Vector3.new(0.0000, -0.0400, 2.6000),
		FL = {
			Hip = Vector3.new(-1.2400, -0.1400, -1.3400),
			Knee = Vector3.new(-1.9000, -0.8600, -1.1000),
			Ankle = Vector3.new(-1.7600, -1.5800, -1.3800),
		},
		FR = {
			Hip = Vector3.new(1.2400, -0.1400, -1.3400),
			Knee = Vector3.new(1.9000, -0.8600, -1.1000),
			Ankle = Vector3.new(1.7600, -1.5800, -1.3800),
		},
		RL = {
			Hip = Vector3.new(-1.1400, -0.1600, 1.6800),
			Knee = Vector3.new(-1.8200, -0.8600, 1.3200),
			Ankle = Vector3.new(-1.7000, -1.5800, 1.8400),
		},
		RR = {
			Hip = Vector3.new(1.1400, -0.1600, 1.6800),
			Knee = Vector3.new(1.8200, -0.8600, 1.3200),
			Ankle = Vector3.new(1.7000, -1.5800, 1.8400),
		},
	},
	-- Wendigo Walker Abomination V6.0 (Bipedal 2-Leg Digitigrade + Extra-Long 7-Stud Claw Arms)
	WendigoWalker = {
		IsBipedal = true,
		HipHeight = 4.62,
		UpperTorsoBlenderCenter = Vector3.new(0.0, 2.5000, 0.5000),
		Waist = Vector3.new(0.0, 1.3500, -0.1800),
		Neck = Vector3.new(0.0, 3.3200, -1.1200),
		TailJoint = Vector3.new(0.0, -0.1800, 0.5200),
		-- FL & FR = Extra-Long Hanging Wendigo Claw Arms (Shoulder -> Elbow -> Wrist)
		FL = {
			Hip = Vector3.new(-1.4200, 2.8800, -0.6800),
			Knee = Vector3.new(-1.7800, 0.3600, -0.2800),
			Ankle = Vector3.new(-1.6600, -2.3200, -1.2200),
		},
		FR = {
			Hip = Vector3.new(1.4200, 2.8800, -0.6800),
			Knee = Vector3.new(1.7800, 0.3600, -0.2800),
			Ankle = Vector3.new(1.6600, -2.3200, -1.2200),
		},
		-- RL & RR = Long Digitigrade Bipedal Walking Legs (Hip -> Knee -> Hock/Ankle)
		RL = {
			Hip = Vector3.new(-0.8600, -0.0500, 0.1000),
			Knee = Vector3.new(-0.9600, -2.1800, -0.9200),
			Ankle = Vector3.new(-0.9800, -3.9200, 0.3800),
		},
		RR = {
			Hip = Vector3.new(0.8600, -0.0500, 0.1000),
			Knee = Vector3.new(0.9600, -2.1800, -0.9200),
			Ankle = Vector3.new(0.9800, -3.9200, 0.3800),
		},
	},
	-- Mech Taurus Abomination V5.0 (4-Legged Siege Bull Juggernaut)
	ArmoredBehemoth = {
		IsBipedal = false,
		HipHeight = 4.30,
		UpperTorsoBlenderCenter = Vector3.new(0.0, 0.5445, 1.9305),
		Waist = Vector3.new(0.0, 0.099, 0.528),
		Neck = Vector3.new(0.0, 0.462, -4.2075),
		TailJoint = Vector3.new(0.0, 0.132, 4.257),
		FL = {
			Hip = Vector3.new(-2.838, -0.264, -2.772),
			Knee = Vector3.new(-2.937, -2.112, -2.343),
			Ankle = Vector3.new(-2.937, -3.498, -2.739),
		},
		FR = {
			Hip = Vector3.new(2.838, -0.264, -2.772),
			Knee = Vector3.new(2.937, -2.112, -2.343),
			Ankle = Vector3.new(2.937, -3.498, -2.739),
		},
		RL = {
			Hip = Vector3.new(-2.673, -0.231, 2.772),
			Knee = Vector3.new(-2.772, -2.046, 2.046),
			Ankle = Vector3.new(-2.772, -3.399, 2.871),
		},
		RR = {
			Hip = Vector3.new(2.673, -0.231, 2.772),
			Knee = Vector3.new(2.772, -2.046, 2.046),
			Ankle = Vector3.new(2.772, -3.399, 2.871),
		},
	},
	-- CinderGoliath V1.0 (Ring 3 Volcanic Silverback Gorilla Apex Boss, 23 MeshParts, HipHeight = 5.70)
	CinderGoliath = {
		IsBipedal = false,
		HipHeight = 5.70,
		UpperTorsoBlenderCenter = Vector3.new(0.0000, 2.4500, 1.3800),
		Waist = Vector3.new(0.0000, 0.4500, 0.4500),
		Neck = Vector3.new(0.0000, 3.2500, -2.9500),
		TailJoint = Vector3.new(0.0000, -0.3500, 3.1000),
		FL = {
			Hip = Vector3.new(-2.6200, 2.7500, -2.1500),
			Knee = Vector3.new(-3.0600, -0.9500, -1.8500),
			Ankle = Vector3.new(-2.8800, -4.5500, -2.5500),
		},
		FR = {
			Hip = Vector3.new(2.6200, 2.7500, -2.1500),
			Knee = Vector3.new(3.0600, -0.9500, -1.8500),
			Ankle = Vector3.new(2.8800, -4.5500, -2.5500),
		},
		RL = {
			Hip = Vector3.new(-1.9200, -0.6500, 2.1500),
			Knee = Vector3.new(-2.1200, -2.9500, 1.6500),
			Ankle = Vector3.new(-2.0800, -4.8500, 2.4500),
		},
		RR = {
			Hip = Vector3.new(1.9200, -0.6500, 2.1500),
			Knee = Vector3.new(2.1200, -2.9500, 1.6500),
			Ankle = Vector3.new(2.0800, -4.8500, 2.4500),
		},
	},
}

local function tuneAnimConstraint(
	ac: AnimationConstraint,
	enabled: boolean,
	isKinematic: boolean,
	maxTorque: number,
	maxForce: number,
	angStrength: number,
	angDamping: number
)
	ac.Enabled = enabled
	ac.IsKinematic = isKinematic
	ac.MaxTorque = math.max(50.0, maxTorque)
	ac.MaxForce = math.max(200.0, maxForce)
	if BETA_DAMP_SUPPORT then
		local dyn = ac :: any
		dyn.AngularStrength = math.clamp(angStrength, 0.06, 1.5)
		dyn.AngularDamping = math.clamp(angDamping, 0.35, 1.25)
		dyn.LinearStrength = 1.0
		dyn.LinearDamping = 1.0
	end
end

local function resolveEffectiveSpec(species: MonsterSpeciesDef, template: Instance?): SpeciesJointSpec
	local baseSpec = JOINT_SPECS[species.Id] or JOINT_SPECS.StalkerHound
	if species.Id == "StalkerHound" and template then
		local ut = template:FindFirstChild("UpperTorso", true)
		local lt = template:FindFirstChild("LowerTorso", true)
		if ut and lt and ut:IsA("BasePart") and lt:IsA("BasePart") then
			-- Auto-detect horizontal quadruped mesh vs upright bipedal Wendigo V6 mesh
			if math.abs(ut.Position.Y - lt.Position.Y) < 1.0 then
				return LEGACY_QUADRUPED_HOUND_SPEC
			end
		end
	end
	return baseSpec
end


return {
	ATTR = ATTR,
	WENDIGO_POSE_ATTR = WENDIGO_POSE_ATTR,
	WENDIGO_ENRAGE_ATTR = WENDIGO_ENRAGE_ATTR,
	BETA_DAMP_SUPPORT = BETA_DAMP_SUPPORT,
	JOINT_SPECS = JOINT_SPECS,
	tuneAnimConstraint = tuneAnimConstraint,
	resolveEffectiveSpec = resolveEffectiveSpec,
}
