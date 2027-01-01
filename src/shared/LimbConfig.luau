--!strict

local LimbTypes = require(script.Parent.LimbTypes)

type LimbName = LimbTypes.LimbName
type LimbDefinition = LimbTypes.LimbDefinition
type LimbStatus = LimbTypes.LimbStatus

local LimbConfig = {}

LimbConfig.DamagePerClick = 20
LimbConfig.PistolDamagePerShot = 25
LimbConfig.InjuredThresholdRatio = 0.60
LimbConfig.CriticalThresholdRatio = 0.25

-- Realistic trauma & bleeding configuration (10% Low-HP Stumble -> 5% AgonyCurl -> 0% Death)
LimbConfig.MaxVitality = 100
LimbConfig.LowHpStumbleThresholdRatio = 0.10
LimbConfig.CriticalCurlThresholdRatio = 0.05
LimbConfig.MortalCollapseDuration = 2.6
LimbConfig.MaxBleedRate = 24.0
LimbConfig.VitalityRatioAttribute = "ActiveVitalityRatio"
LimbConfig.IsBleedingAttribute = "ActiveIsBleeding"
LimbConfig.IsAgonyCurlAttribute = "ActiveIsAgonyCurl"
LimbConfig.IsMortallyDyingAttribute = "ActiveIsMortallyDying"
LimbConfig.IsDeadAttribute = "ActiveIsDead"
LimbConfig.WoundLimbAttribute = "ActiveWoundLimb"
LimbConfig.WoundOffsetAttribute = "ActiveWoundOffset"
LimbConfig.WoundNormalAttribute = "ActiveWoundNormal"

LimbConfig.BulletVitalityDamageByRegion = table.freeze({
	Head = 42,
	Torso = 11,
	LeftArm = 7,
	RightArm = 7,
	LeftLeg = 10,
	RightLeg = 10,
})

LimbConfig.BulletBleedRateByRegion = table.freeze({
	Head = 10.0,
	Torso = 1.4,
	LeftArm = 0.9,
	RightArm = 0.9,
	LeftLeg = 1.6,
	RightLeg = 1.6,
})

-- Non-fatal bullet shots to intact arms/legs cap HP loss and clot automatically; Head & Torso always bleed fatally (0%)
LimbConfig.VitalityFloorByRegion = table.freeze({
	Head = 0,
	Torso = 0,
	LeftArm = 75,
	RightArm = 75,
	LeftLeg = 45,
	RightLeg = 45,
})

-- Severing a limb opens major arteries; arms stop at 65% while head, torso, and legs remain fatal at 0%
LimbConfig.SeveredVitalityFloorByRegion = table.freeze({
	Head = 0,
	Torso = 0,
	LeftArm = 65,
	RightArm = 65,
	LeftLeg = 0,
	RightLeg = 0,
})

LimbConfig.SeveredVitalityLossByRegion = table.freeze({
	Head = 100,
	Torso = 40,
	LeftArm = 12,
	RightArm = 12,
	LeftLeg = 16,
	RightLeg = 16,
})

LimbConfig.SeveredBleedRateByRegion = table.freeze({
	Head = 16.0,
	Torso = 4.0,
	LeftArm = 1.6,
	RightArm = 1.6,
	LeftLeg = 1.8,
	RightLeg = 1.8,
})

LimbConfig.LeftLegNames = table.freeze({ "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" })
LimbConfig.RightLegNames = table.freeze({ "RightUpperLeg", "RightLowerLeg", "RightFoot" })
LimbConfig.LegNameSet = table.freeze({
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
})
LimbConfig.LeftArmNames = table.freeze({ "LeftUpperArm", "LeftLowerArm", "LeftHand" })
LimbConfig.RightArmNames = table.freeze({ "RightUpperArm", "RightLowerArm", "RightHand" })
LimbConfig.ArmNameSet = table.freeze({
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
})

-- Canonical R15 Avatar Joint Upgrade limbs with anatomical paper-doll coordinates (0..1)
local LIMB_LIST: { LimbDefinition } = {
	{
		Name = "Head",
		DisplayName = "Head",
		ShortLabel = "Head",
		JointName = "Neck",
		Region = "Head",
		MaxHealth = 50,
		Layout = { X = 0.35, Y = 0.01, W = 0.30, H = 0.13 },
	},
	{
		Name = "UpperTorso",
		DisplayName = "Upper Torso",
		ShortLabel = "Chest",
		JointName = "Waist",
		Region = "Torso",
		MaxHealth = 120,
		Layout = { X = 0.28, Y = 0.16, W = 0.44, H = 0.19 },
	},
	{
		Name = "LowerTorso",
		DisplayName = "Lower Torso",
		ShortLabel = "Pelvis",
		JointName = "Root",
		Region = "Torso",
		MaxHealth = 100,
		Layout = { X = 0.28, Y = 0.37, W = 0.44, H = 0.13 },
	},
	{
		Name = "LeftUpperArm",
		DisplayName = "Left Upper Arm",
		ShortLabel = "L. Arm",
		JointName = "LeftShoulder",
		Region = "LeftArm",
		MaxHealth = 70,
		Layout = { X = 0.01, Y = 0.16, W = 0.24, H = 0.14 },
	},
	{
		Name = "LeftLowerArm",
		DisplayName = "Left Lower Arm",
		ShortLabel = "L. Fore",
		JointName = "LeftElbow",
		Region = "LeftArm",
		MaxHealth = 60,
		Layout = { X = 0.01, Y = 0.32, W = 0.24, H = 0.14 },
	},
	{
		Name = "LeftHand",
		DisplayName = "Left Hand",
		ShortLabel = "L. Hand",
		JointName = "LeftWrist",
		Region = "LeftArm",
		MaxHealth = 40,
		Layout = { X = 0.01, Y = 0.48, W = 0.24, H = 0.115 },
	},
	{
		Name = "RightUpperArm",
		DisplayName = "Right Upper Arm",
		ShortLabel = "R. Arm",
		JointName = "RightShoulder",
		Region = "RightArm",
		MaxHealth = 70,
		Layout = { X = 0.75, Y = 0.16, W = 0.24, H = 0.14 },
	},
	{
		Name = "RightLowerArm",
		DisplayName = "Right Lower Arm",
		ShortLabel = "R. Fore",
		JointName = "RightElbow",
		Region = "RightArm",
		MaxHealth = 60,
		Layout = { X = 0.75, Y = 0.32, W = 0.24, H = 0.14 },
	},
	{
		Name = "RightHand",
		DisplayName = "Right Hand",
		ShortLabel = "R. Hand",
		JointName = "RightWrist",
		Region = "RightArm",
		MaxHealth = 40,
		Layout = { X = 0.75, Y = 0.48, W = 0.24, H = 0.115 },
	},
	{
		Name = "LeftUpperLeg",
		DisplayName = "Left Upper Leg",
		ShortLabel = "L. Thigh",
		JointName = "LeftHip",
		Region = "LeftLeg",
		MaxHealth = 80,
		Layout = { X = 0.27, Y = 0.52, W = 0.22, H = 0.16 },
	},
	{
		Name = "LeftLowerLeg",
		DisplayName = "Left Lower Leg",
		ShortLabel = "L. Shin",
		JointName = "LeftKnee",
		Region = "LeftLeg",
		MaxHealth = 70,
		Layout = { X = 0.27, Y = 0.70, W = 0.22, H = 0.15 },
	},
	{
		Name = "LeftFoot",
		DisplayName = "Left Foot",
		ShortLabel = "L. Foot",
		JointName = "LeftAnkle",
		Region = "LeftLeg",
		MaxHealth = 45,
		Layout = { X = 0.27, Y = 0.87, W = 0.22, H = 0.12 },
	},
	{
		Name = "RightUpperLeg",
		DisplayName = "Right Upper Leg",
		ShortLabel = "R. Thigh",
		JointName = "RightHip",
		Region = "RightLeg",
		MaxHealth = 80,
		Layout = { X = 0.51, Y = 0.52, W = 0.22, H = 0.16 },
	},
	{
		Name = "RightLowerLeg",
		DisplayName = "Right Lower Leg",
		ShortLabel = "R. Shin",
		JointName = "RightKnee",
		Region = "RightLeg",
		MaxHealth = 70,
		Layout = { X = 0.51, Y = 0.70, W = 0.22, H = 0.15 },
	},
	{
		Name = "RightFoot",
		DisplayName = "Right Foot",
		ShortLabel = "R. Foot",
		JointName = "RightAnkle",
		Region = "RightLeg",
		MaxHealth = 45,
		Layout = { X = 0.51, Y = 0.87, W = 0.22, H = 0.12 },
	},
}

local LIMB_BY_NAME: { [string]: LimbDefinition } = {}
for _, def in LIMB_LIST do
	table.freeze(def.Layout)
	table.freeze(def)
	LIMB_BY_NAME[def.Name] = def
end

LimbConfig.LimbList = table.freeze(LIMB_LIST)
LimbConfig.LimbByName = table.freeze(LIMB_BY_NAME)

function LimbConfig.IsValidLimbName(name: string): boolean
	return LIMB_BY_NAME[name] ~= nil
end

function LimbConfig.GetDefinition(name: string): LimbDefinition?
	return LIMB_BY_NAME[name]
end

function LimbConfig.ComputeStatus(health: number, maxHealth: number): LimbStatus
	if health <= 0 then
		return "Broken"
	end

	local ratio = if maxHealth > 0 then health / maxHealth else 0
	if ratio <= LimbConfig.CriticalThresholdRatio then
		return "Critical"
	elseif ratio <= LimbConfig.InjuredThresholdRatio then
		return "Injured"
	end

	return "Healthy"
end

return table.freeze(LimbConfig)
