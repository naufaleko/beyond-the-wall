--!strict

local Shared = script.Parent
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))

type LimbRegion = LimbTypes.LimbRegion

export type WeaponStats = {
	WeaponId: string,
	FireRate: number,
	MaxRange: number,
	IsAutomatic: boolean,
	PelletCount: number,
	SpreadDeg: number,
	HeadshotInstantRagdoll: boolean,

	-- Point-blank dismemberment (detaches Head/Arm/Leg + downstream chain into physical flying debris)
	CanDismember: boolean,
	DismemberRangeStuds: number,
	DismemberRequiresZeroHp: boolean,
	DismemberThrowSpeed: number,

	-- Distance curve: <= CloseRangeStuds uses CloseRangeDamageMult, lerps to 1.0 at OptimalRangeStuds,
	-- then drops smoothly to MinRangeDamageMult at MaxDropoffRangeStuds
	CloseRangeStuds: number,
	CloseRangeDamageMult: number,
	OptimalRangeStuds: number,
	MaxDropoffRangeStuds: number,
	MinRangeDamageMult: number,

	LimbDamageHead: number,
	LimbDamageTorso: number,
	LimbDamageArm: number,
	LimbDamageLeg: number,

	VitalityDamageHead: number,
	VitalityDamageTorso: number,
	VitalityDamageArm: number,
	VitalityDamageLeg: number,

	BleedRateHead: number,
	BleedRateTorso: number,
	BleedRateArm: number,
	BleedRateLeg: number,

	ImpactHead: number,
	ImpactTorso: number,
	ImpactArm: number,
	ImpactLeg: number,
	ImpactRagdoll: number,
	StaggerStepSpeed: number,
	StaggerStepDuration: number,
	HeadshotThrowPower: number,

	RecoilPitchDeg: number,
	RecoilYawDeg: number,
	CameraShake: number,
	FovPunchDeg: number,
	BodyRecoil: number,

	-- Phase 1 magazine/reload & Phase 2 HZD armor-tear attributes (live-editable in Studio Properties)
	TearPower: number,
	ArmorPierce: number,
	WeakpointMult: number,
	MagSize: number,
	ReloadTime: number,
	AmmoType: string,
	DirectScope: boolean,
	ScopeFov: number,
	NoiseRadiusStuds: number,
	MoveSpreadAddDeg: number,
	FocusSettleSec: number,
	HeadshotRagdollMaxStuds: number,
	TwoHandedLongGun: boolean,
}

export type BulletImpactPayload = {
	ImpactScale: number,
	RagdollImpactScale: number,
	StepSpeed: number,
	StepDuration: number,
	HeadshotThrowPower: number,
	HeadshotInstantRagdoll: boolean,
	DistanceMultiplier: number,
	PreserveActiveWalk: boolean?,
}

export type EvaluatedShot = {
	DistanceStuds: number,
	DistanceMultiplier: number,
	LimbDamage: number,
	VitalityDamage: number,
	BleedRate: number,
	Impact: BulletImpactPayload,
}

local WeaponConfig = {}

WeaponConfig.BallisticTagAttribute = "IsBallisticGun"
WeaponConfig.DefaultWeaponId = "BlockPistol"

WeaponConfig.Presets = table.freeze({
	BlockPistol = table.freeze({
		WeaponId = "BlockPistol",
		FireRate = 0.22,
		MaxRange = 500,
		IsAutomatic = false,
		PelletCount = 1,
		SpreadDeg = 0.25,
		HeadshotInstantRagdoll = true,

		CanDismember = false,
		DismemberRangeStuds = 0,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 20,

		CloseRangeStuds = 12,
		CloseRangeDamageMult = 1.35,
		OptimalRangeStuds = 45,
		MaxDropoffRangeStuds = 180,
		MinRangeDamageMult = 0.35,

		LimbDamageHead = 30,
		LimbDamageTorso = 25,
		LimbDamageArm = 22,
		LimbDamageLeg = 25,

		VitalityDamageHead = 42,
		VitalityDamageTorso = 11,
		VitalityDamageArm = 7,
		VitalityDamageLeg = 10,

		BleedRateHead = 10.0,
		BleedRateTorso = 1.4,
		BleedRateArm = 0.9,
		BleedRateLeg = 1.6,

		ImpactHead = 12.0,
		ImpactTorso = 4.5,
		ImpactArm = 9.0,
		ImpactLeg = 6.5,
		ImpactRagdoll = 17.0,
		StaggerStepSpeed = 5.2,
		StaggerStepDuration = 0.22,
		HeadshotThrowPower = 4.4,

		RecoilPitchDeg = 1.45,
		RecoilYawDeg = 0.45,
		CameraShake = 0.28,
		FovPunchDeg = 1.4,
		BodyRecoil = 0.75,

		TearPower = 12,
		ArmorPierce = 10,
		WeakpointMult = 2.2,
		MagSize = 12,
		ReloadTime = 1.55,
		AmmoType = "Light",
		DirectScope = false,
		ScopeFov = 54.0,
		NoiseRadiusStuds = 90.0,
		MoveSpreadAddDeg = 2.4,
		FocusSettleSec = 0.34,
		HeadshotRagdollMaxStuds = 12.0,
		TwoHandedLongGun = false,
	}) :: WeaponStats,

	BlockShotgun = table.freeze({
		WeaponId = "BlockShotgun",
		FireRate = 0.85,
		MaxRange = 260,
		IsAutomatic = false,
		PelletCount = 6,
		SpreadDeg = 4.2,
		HeadshotInstantRagdoll = true,

		-- Point-blank shotgun blast (< 10.5 studs) severs outright; out to 22 studs requires 0 limb HP
		CanDismember = true,
		DismemberRangeStuds = 22,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 34,

		CloseRangeStuds = 14,
		CloseRangeDamageMult = 1.65,
		OptimalRangeStuds = 32,
		MaxDropoffRangeStuds = 110,
		MinRangeDamageMult = 0.22,

		-- Per-pellet damage (6 pellets total)
		LimbDamageHead = 14,
		LimbDamageTorso = 11,
		LimbDamageArm = 11,
		LimbDamageLeg = 12,

		VitalityDamageHead = 16,
		VitalityDamageTorso = 4.5,
		VitalityDamageArm = 3.0,
		VitalityDamageLeg = 4.0,

		BleedRateHead = 3.5,
		BleedRateTorso = 0.65,
		BleedRateArm = 0.45,
		BleedRateLeg = 0.70,

		ImpactHead = 18.0,
		ImpactTorso = 7.2,
		ImpactArm = 13.0,
		ImpactLeg = 9.5,
		ImpactRagdoll = 24.0,
		StaggerStepSpeed = 6.4,
		StaggerStepDuration = 0.28,
		HeadshotThrowPower = 6.2,

		RecoilPitchDeg = 3.40,
		RecoilYawDeg = 1.10,
		CameraShake = 0.85,
		FovPunchDeg = 3.8,
		BodyRecoil = 1.45,

		TearPower = 35,
		ArmorPierce = 15,
		WeakpointMult = 2.0,
		MagSize = 6,
		ReloadTime = 2.40,
		AmmoType = "Shell",
		DirectScope = false,
		ScopeFov = 54.0,
		NoiseRadiusStuds = 210.0,
		MoveSpreadAddDeg = 1.8,
		FocusSettleSec = 0.30,
		HeadshotRagdollMaxStuds = 22.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,

	BlockSMG = table.freeze({
		WeaponId = "BlockSMG",
		FireRate = 0.085,
		MaxRange = 360,
		IsAutomatic = true,
		PelletCount = 1,
		SpreadDeg = 1.5,
		HeadshotInstantRagdoll = true,

		-- High fire-rate point-blank spray shreds off Head/Arm/Leg once limb HP hits 0 within 18 studs
		CanDismember = true,
		DismemberRangeStuds = 18,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 24,

		CloseRangeStuds = 12,
		CloseRangeDamageMult = 1.40,
		OptimalRangeStuds = 38,
		MaxDropoffRangeStuds = 140,
		MinRangeDamageMult = 0.30,

		LimbDamageHead = 20,
		LimbDamageTorso = 15,
		LimbDamageArm = 16,
		LimbDamageLeg = 16,

		VitalityDamageHead = 26,
		VitalityDamageTorso = 6.5,
		VitalityDamageArm = 4.0,
		VitalityDamageLeg = 5.5,

		BleedRateHead = 6.5,
		BleedRateTorso = 0.9,
		BleedRateArm = 0.6,
		BleedRateLeg = 1.0,

		ImpactHead = 10.5,
		ImpactTorso = 3.8,
		ImpactArm = 7.5,
		ImpactLeg = 5.5,
		ImpactRagdoll = 14.0,
		StaggerStepSpeed = 4.6,
		StaggerStepDuration = 0.18,
		HeadshotThrowPower = 3.8,

		RecoilPitchDeg = 0.95,
		RecoilYawDeg = 0.55,
		CameraShake = 0.18,
		FovPunchDeg = 0.85,
		BodyRecoil = 0.48,

		TearPower = 8,
		ArmorPierce = 8,
		WeakpointMult = 1.8,
		MagSize = 28,
		ReloadTime = 1.95,
		AmmoType = "Light",
		DirectScope = false,
		ScopeFov = 54.0,
		NoiseRadiusStuds = 135.0,
		MoveSpreadAddDeg = 3.1,
		FocusSettleSec = 0.35,
		HeadshotRagdollMaxStuds = 12.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,

	FrontierRifle = table.freeze({
		WeaponId = "FrontierRifle",
		FireRate = 0.52,
		MaxRange = 640,
		IsAutomatic = false,
		PelletCount = 1,
		SpreadDeg = 0.12,
		HeadshotInstantRagdoll = true,

		CanDismember = true,
		DismemberRangeStuds = 36,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 28,

		CloseRangeStuds = 18,
		CloseRangeDamageMult = 1.15,
		OptimalRangeStuds = 95,
		MaxDropoffRangeStuds = 280,
		MinRangeDamageMult = 0.55,

		LimbDamageHead = 54,
		LimbDamageTorso = 36,
		LimbDamageArm = 32,
		LimbDamageLeg = 34,

		VitalityDamageHead = 62,
		VitalityDamageTorso = 24,
		VitalityDamageArm = 14,
		VitalityDamageLeg = 18,

		BleedRateHead = 14.0,
		BleedRateTorso = 2.6,
		BleedRateArm = 1.8,
		BleedRateLeg = 2.4,

		ImpactHead = 16.5,
		ImpactTorso = 6.8,
		ImpactArm = 11.5,
		ImpactLeg = 8.8,
		ImpactRagdoll = 22.0,
		StaggerStepSpeed = 6.0,
		StaggerStepDuration = 0.26,
		HeadshotThrowPower = 5.8,

		RecoilPitchDeg = 2.35,
		RecoilYawDeg = 0.65,
		CameraShake = 0.55,
		FovPunchDeg = 2.4,
		BodyRecoil = 1.10,

		TearPower = 28,
		ArmorPierce = 34,
		WeakpointMult = 2.6,
		MagSize = 8,
		ReloadTime = 2.15,
		AmmoType = "Heavy",
		DirectScope = false,
		ScopeFov = 46.0,
		NoiseRadiusStuds = 215.0,
		MoveSpreadAddDeg = 3.8,
		FocusSettleSec = 0.42,
		HeadshotRagdollMaxStuds = 95.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,

	HeavySniper = table.freeze({
		WeaponId = "HeavySniper",
		FireRate = 1.25,
		MaxRange = 760,
		IsAutomatic = false,
		PelletCount = 1,
		SpreadDeg = 0.0,
		HeadshotInstantRagdoll = true,

		-- High-caliber .50 BMG anti-materiel round severs any non-torso limb once its HP reaches 0 across full range
		CanDismember = true,
		DismemberRangeStuds = 760,
		DismemberRequiresZeroHp = true,
		DismemberThrowSpeed = 38,

		CloseRangeStuds = 24,
		CloseRangeDamageMult = 1.05,
		OptimalRangeStuds = 220,
		MaxDropoffRangeStuds = 620,
		MinRangeDamageMult = 0.78,

		LimbDamageHead = 110,
		LimbDamageTorso = 78,
		LimbDamageArm = 72,
		LimbDamageLeg = 76,

		VitalityDamageHead = 125,
		VitalityDamageTorso = 64,
		VitalityDamageArm = 34,
		VitalityDamageLeg = 42,

		BleedRateHead = 20.0,
		BleedRateTorso = 5.5,
		BleedRateArm = 4.0,
		BleedRateLeg = 4.8,

		ImpactHead = 26.0,
		ImpactTorso = 12.5,
		ImpactArm = 18.0,
		ImpactLeg = 15.0,
		ImpactRagdoll = 32.0,
		StaggerStepSpeed = 7.4,
		StaggerStepDuration = 0.34,
		HeadshotThrowPower = 8.5,

		RecoilPitchDeg = 4.20,
		RecoilYawDeg = 0.85,
		CameraShake = 0.95,
		FovPunchDeg = 2.8,
		BodyRecoil = 1.65,

		TearPower = 98,
		ArmorPierce = 72,
		WeakpointMult = 2.8,
		MagSize = 5,
		ReloadTime = 2.65,
		AmmoType = "AntiMateriel",
		DirectScope = true,
		ScopeFov = 16.0,
		NoiseRadiusStuds = 240.0,
		MoveSpreadAddDeg = 5.0,
		FocusSettleSec = 0.48,
		HeadshotRagdollMaxStuds = 760.0,
		TwoHandedLongGun = true,
	}) :: WeaponStats,
})

local function readNumberAttr(tool: Tool, attrName: string, fallback: number, minVal: number?): number
	local raw = tool:GetAttribute(attrName)
	local val = if typeof(raw) == "number" and raw == raw and math.abs(raw) < math.huge then raw else fallback
	if minVal ~= nil then
		return math.max(minVal, val)
	end
	return val
end

local function readBoolAttr(tool: Tool, attrName: string, fallback: boolean): boolean
	local raw = tool:GetAttribute(attrName)
	if typeof(raw) == "boolean" then
		return raw
	end
	return fallback
end

local function readStringAttr(tool: Tool, attrName: string, fallback: string): string
	local raw = tool:GetAttribute(attrName)
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	return fallback
end

function WeaponConfig.IsBallisticGun(instance: Instance?): boolean
	if not instance or not instance:IsA("Tool") then
		return false
	end
	return instance:GetAttribute(WeaponConfig.BallisticTagAttribute) == true
		or instance.Name == WeaponConfig.DefaultWeaponId
end

function WeaponConfig.GetPreset(presetName: string?): WeaponStats
	if presetName then
		local found = (WeaponConfig.Presets :: { [string]: WeaponStats })[presetName]
		if found then
			return found
		end
	end
	return WeaponConfig.Presets.BlockPistol
end

-- Stamp all tunable weapon stats directly onto a Tool so they can be inspected or edited live in Studio Properties
function WeaponConfig.ApplyAttributesToTool(tool: Tool, presetName: string?)
	local stats = WeaponConfig.GetPreset(presetName or tool.Name)
	tool:SetAttribute(WeaponConfig.BallisticTagAttribute, true)
	tool:SetAttribute("WeaponId", stats.WeaponId)
	tool:SetAttribute("FireRate", stats.FireRate)
	tool:SetAttribute("MaxRange", stats.MaxRange)
	tool:SetAttribute("IsAutomatic", stats.IsAutomatic)
	tool:SetAttribute("PelletCount", stats.PelletCount)
	tool:SetAttribute("SpreadDeg", stats.SpreadDeg)
	tool:SetAttribute("HeadshotInstantRagdoll", stats.HeadshotInstantRagdoll)

	tool:SetAttribute("CanDismember", stats.CanDismember)
	tool:SetAttribute("DismemberRangeStuds", stats.DismemberRangeStuds)
	tool:SetAttribute("DismemberRequiresZeroHp", stats.DismemberRequiresZeroHp)
	tool:SetAttribute("DismemberThrowSpeed", stats.DismemberThrowSpeed)

	tool:SetAttribute("CloseRangeStuds", stats.CloseRangeStuds)
	tool:SetAttribute("CloseRangeDamageMult", stats.CloseRangeDamageMult)
	tool:SetAttribute("OptimalRangeStuds", stats.OptimalRangeStuds)
	tool:SetAttribute("MaxDropoffRangeStuds", stats.MaxDropoffRangeStuds)
	tool:SetAttribute("MinRangeDamageMult", stats.MinRangeDamageMult)

	tool:SetAttribute("LimbDamageHead", stats.LimbDamageHead)
	tool:SetAttribute("LimbDamageTorso", stats.LimbDamageTorso)
	tool:SetAttribute("LimbDamageArm", stats.LimbDamageArm)
	tool:SetAttribute("LimbDamageLeg", stats.LimbDamageLeg)

	tool:SetAttribute("VitalityDamageHead", stats.VitalityDamageHead)
	tool:SetAttribute("VitalityDamageTorso", stats.VitalityDamageTorso)
	tool:SetAttribute("VitalityDamageArm", stats.VitalityDamageArm)
	tool:SetAttribute("VitalityDamageLeg", stats.VitalityDamageLeg)

	tool:SetAttribute("BleedRateHead", stats.BleedRateHead)
	tool:SetAttribute("BleedRateTorso", stats.BleedRateTorso)
	tool:SetAttribute("BleedRateArm", stats.BleedRateArm)
	tool:SetAttribute("BleedRateLeg", stats.BleedRateLeg)

	tool:SetAttribute("ImpactHead", stats.ImpactHead)
	tool:SetAttribute("ImpactTorso", stats.ImpactTorso)
	tool:SetAttribute("ImpactArm", stats.ImpactArm)
	tool:SetAttribute("ImpactLeg", stats.ImpactLeg)
	tool:SetAttribute("ImpactRagdoll", stats.ImpactRagdoll)
	tool:SetAttribute("StaggerStepSpeed", stats.StaggerStepSpeed)
	tool:SetAttribute("StaggerStepDuration", stats.StaggerStepDuration)
	tool:SetAttribute("HeadshotThrowPower", stats.HeadshotThrowPower)

	tool:SetAttribute("RecoilPitchDeg", stats.RecoilPitchDeg)
	tool:SetAttribute("RecoilYawDeg", stats.RecoilYawDeg)
	tool:SetAttribute("CameraShake", stats.CameraShake)
	tool:SetAttribute("FovPunchDeg", stats.FovPunchDeg)
	tool:SetAttribute("BodyRecoil", stats.BodyRecoil)

	tool:SetAttribute("TearPower", stats.TearPower)
	tool:SetAttribute("ArmorPierce", stats.ArmorPierce)
	tool:SetAttribute("WeakpointMult", stats.WeakpointMult)
	tool:SetAttribute("MagSize", stats.MagSize)
	tool:SetAttribute("ReloadTime", stats.ReloadTime)
	tool:SetAttribute("AmmoType", stats.AmmoType)
	tool:SetAttribute("DirectScope", stats.DirectScope)
	tool:SetAttribute("ScopeFov", stats.ScopeFov)
	tool:SetAttribute("NoiseRadiusStuds", stats.NoiseRadiusStuds)
	tool:SetAttribute("MoveSpreadAddDeg", stats.MoveSpreadAddDeg)
	tool:SetAttribute("FocusSettleSec", stats.FocusSettleSec)
	tool:SetAttribute("HeadshotRagdollMaxStuds", stats.HeadshotRagdollMaxStuds)
	tool:SetAttribute("TwoHandedLongGun", stats.TwoHandedLongGun)
	tool:SetAttribute("AmmoInMag", stats.MagSize)
	tool:SetAttribute("IsReloading", false)
end

-- Read live stats from Tool attributes (falls back to matching preset or BlockPistol for any unset attribute)
function WeaponConfig.ReadFromTool(tool: Tool): WeaponStats
	local idAttr = tool:GetAttribute("WeaponId")
	local base = WeaponConfig.GetPreset(if typeof(idAttr) == "string" then idAttr else tool.Name)

	return {
		WeaponId = readStringAttr(tool, "WeaponId", base.WeaponId),
		FireRate = readNumberAttr(tool, "FireRate", base.FireRate, 0.04),
		MaxRange = readNumberAttr(tool, "MaxRange", base.MaxRange, 10),
		IsAutomatic = readBoolAttr(tool, "IsAutomatic", base.IsAutomatic),
		PelletCount = math.clamp(math.floor(readNumberAttr(tool, "PelletCount", base.PelletCount, 1) + 0.5), 1, 16),
		SpreadDeg = readNumberAttr(tool, "SpreadDeg", base.SpreadDeg, 0),
		HeadshotInstantRagdoll = readBoolAttr(tool, "HeadshotInstantRagdoll", base.HeadshotInstantRagdoll),

		CanDismember = readBoolAttr(tool, "CanDismember", base.CanDismember),
		DismemberRangeStuds = readNumberAttr(tool, "DismemberRangeStuds", base.DismemberRangeStuds, 0),
		DismemberRequiresZeroHp = readBoolAttr(tool, "DismemberRequiresZeroHp", base.DismemberRequiresZeroHp),
		DismemberThrowSpeed = readNumberAttr(tool, "DismemberThrowSpeed", base.DismemberThrowSpeed, 4),

		CloseRangeStuds = readNumberAttr(tool, "CloseRangeStuds", base.CloseRangeStuds, 0),
		CloseRangeDamageMult = readNumberAttr(tool, "CloseRangeDamageMult", base.CloseRangeDamageMult, 0.1),
		OptimalRangeStuds = readNumberAttr(tool, "OptimalRangeStuds", base.OptimalRangeStuds, 1),
		MaxDropoffRangeStuds = readNumberAttr(tool, "MaxDropoffRangeStuds", base.MaxDropoffRangeStuds, 2),
		MinRangeDamageMult = readNumberAttr(tool, "MinRangeDamageMult", base.MinRangeDamageMult, 0.05),

		LimbDamageHead = readNumberAttr(tool, "LimbDamageHead", base.LimbDamageHead, 0),
		LimbDamageTorso = readNumberAttr(tool, "LimbDamageTorso", base.LimbDamageTorso, 0),
		LimbDamageArm = readNumberAttr(tool, "LimbDamageArm", base.LimbDamageArm, 0),
		LimbDamageLeg = readNumberAttr(tool, "LimbDamageLeg", base.LimbDamageLeg, 0),

		VitalityDamageHead = readNumberAttr(tool, "VitalityDamageHead", base.VitalityDamageHead, 0),
		VitalityDamageTorso = readNumberAttr(tool, "VitalityDamageTorso", base.VitalityDamageTorso, 0),
		VitalityDamageArm = readNumberAttr(tool, "VitalityDamageArm", base.VitalityDamageArm, 0),
		VitalityDamageLeg = readNumberAttr(tool, "VitalityDamageLeg", base.VitalityDamageLeg, 0),

		BleedRateHead = readNumberAttr(tool, "BleedRateHead", base.BleedRateHead, 0),
		BleedRateTorso = readNumberAttr(tool, "BleedRateTorso", base.BleedRateTorso, 0),
		BleedRateArm = readNumberAttr(tool, "BleedRateArm", base.BleedRateArm, 0),
		BleedRateLeg = readNumberAttr(tool, "BleedRateLeg", base.BleedRateLeg, 0),

		ImpactHead = readNumberAttr(tool, "ImpactHead", base.ImpactHead, 0),
		ImpactTorso = readNumberAttr(tool, "ImpactTorso", base.ImpactTorso, 0),
		ImpactArm = readNumberAttr(tool, "ImpactArm", base.ImpactArm, 0),
		ImpactLeg = readNumberAttr(tool, "ImpactLeg", base.ImpactLeg, 0),
		ImpactRagdoll = readNumberAttr(tool, "ImpactRagdoll", base.ImpactRagdoll, 0),
		StaggerStepSpeed = readNumberAttr(tool, "StaggerStepSpeed", base.StaggerStepSpeed, 0),
		StaggerStepDuration = readNumberAttr(tool, "StaggerStepDuration", base.StaggerStepDuration, 0),
		HeadshotThrowPower = readNumberAttr(tool, "HeadshotThrowPower", base.HeadshotThrowPower, 0),

		RecoilPitchDeg = readNumberAttr(tool, "RecoilPitchDeg", base.RecoilPitchDeg, 0),
		RecoilYawDeg = readNumberAttr(tool, "RecoilYawDeg", base.RecoilYawDeg, 0),
		CameraShake = readNumberAttr(tool, "CameraShake", base.CameraShake, 0),
		FovPunchDeg = readNumberAttr(tool, "FovPunchDeg", base.FovPunchDeg, 0),
		BodyRecoil = readNumberAttr(tool, "BodyRecoil", base.BodyRecoil, 0),

		TearPower = readNumberAttr(tool, "TearPower", base.TearPower, 0),
		ArmorPierce = math.clamp(readNumberAttr(tool, "ArmorPierce", base.ArmorPierce, 0), 0, 95),
		WeakpointMult = readNumberAttr(tool, "WeakpointMult", base.WeakpointMult, 1.0),
		MagSize = math.max(1, math.floor(readNumberAttr(tool, "MagSize", base.MagSize, 1) + 0.5)),
		ReloadTime = readNumberAttr(tool, "ReloadTime", base.ReloadTime, 0.25),
		AmmoType = readStringAttr(tool, "AmmoType", base.AmmoType),
		DirectScope = readBoolAttr(tool, "DirectScope", base.DirectScope),
		ScopeFov = math.clamp(readNumberAttr(tool, "ScopeFov", base.ScopeFov, 10.0), 10.0, 68.0),
		NoiseRadiusStuds = readNumberAttr(tool, "NoiseRadiusStuds", base.NoiseRadiusStuds, 10.0),
		MoveSpreadAddDeg = readNumberAttr(tool, "MoveSpreadAddDeg", base.MoveSpreadAddDeg, 0.0),
		FocusSettleSec = readNumberAttr(tool, "FocusSettleSec", base.FocusSettleSec, 0.05),
		HeadshotRagdollMaxStuds = readNumberAttr(tool, "HeadshotRagdollMaxStuds", base.HeadshotRagdollMaxStuds, 0.0),
		TwoHandedLongGun = readBoolAttr(tool, "TwoHandedLongGun", base.TwoHandedLongGun),
	}
end

function WeaponConfig.ComputeDistanceMultiplier(stats: WeaponStats, distanceStuds: number): number
	local dist = math.max(0.0, distanceStuds)
	local closeDist = math.max(0.0, stats.CloseRangeStuds)
	local optimalDist = math.max(closeDist + 0.01, stats.OptimalRangeStuds)
	local maxDropDist = math.max(optimalDist + 0.01, stats.MaxDropoffRangeStuds)

	if dist <= closeDist then
		return stats.CloseRangeDamageMult
	elseif dist <= optimalDist then
		local t = (dist - closeDist) / (optimalDist - closeDist)
		return stats.CloseRangeDamageMult + (1.0 - stats.CloseRangeDamageMult) * t
	elseif dist <= maxDropDist then
		local t = (dist - optimalDist) / (maxDropDist - optimalDist)
		return 1.0 + (stats.MinRangeDamageMult - 1.0) * t
	else
		return stats.MinRangeDamageMult
	end
end

function WeaponConfig.EvaluateShot(stats: WeaponStats, region: LimbRegion, distanceStuds: number): EvaluatedShot
	local distMult = WeaponConfig.ComputeDistanceMultiplier(stats, distanceStuds)
	-- Keep a mild floor on physical impact scaling so long-range hits still produce a visible flinch
	local impactMult = math.clamp(distMult, 0.45, 1.55)

	local baseLimbDmg: number
	local baseVitDmg: number
	local baseBleed: number
	local baseImpact: number

	if region == "Head" then
		baseLimbDmg = stats.LimbDamageHead
		baseVitDmg = stats.VitalityDamageHead
		baseBleed = stats.BleedRateHead
		baseImpact = stats.ImpactHead
	elseif region == "Torso" then
		baseLimbDmg = stats.LimbDamageTorso
		baseVitDmg = stats.VitalityDamageTorso
		baseBleed = stats.BleedRateTorso
		baseImpact = stats.ImpactTorso
	elseif region == "LeftArm" or region == "RightArm" then
		baseLimbDmg = stats.LimbDamageArm
		baseVitDmg = stats.VitalityDamageArm
		baseBleed = stats.BleedRateArm
		baseImpact = stats.ImpactArm
	else
		baseLimbDmg = stats.LimbDamageLeg
		baseVitDmg = stats.VitalityDamageLeg
		baseBleed = stats.BleedRateLeg
		baseImpact = stats.ImpactLeg
	end

	return {
		DistanceStuds = distanceStuds,
		DistanceMultiplier = distMult,
		LimbDamage = baseLimbDmg * distMult,
		VitalityDamage = baseVitDmg * distMult,
		BleedRate = baseBleed * distMult,
		Impact = {
			ImpactScale = baseImpact * impactMult,
			RagdollImpactScale = stats.ImpactRagdoll * impactMult,
			StepSpeed = stats.StaggerStepSpeed * math.clamp(0.75 + 0.25 * distMult, 0.70, 1.35),
			StepDuration = stats.StaggerStepDuration,
			HeadshotThrowPower = stats.HeadshotThrowPower * impactMult,
			HeadshotInstantRagdoll = stats.HeadshotInstantRagdoll,
			DistanceMultiplier = distMult,
		},
	}
end

return WeaponConfig
