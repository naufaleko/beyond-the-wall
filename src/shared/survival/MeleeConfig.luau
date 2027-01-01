--!strict

export type MeleeAttackMode = "Quick" | "HeavySlam" | "HeavyWhirlwind"

export type FreeFlowSettings = {
	DetectionRangeStuds: number,
	InputDotThreshold: number,
	CameraDotThreshold: number,
	QuickStopDistanceStuds: number,
	HeavyStopDistanceStuds: number,
	MinDashTriggerStuds: number,
	DashSpeedStuds: number,
	MinDashTimeSec: number,
	MaxDashTimeSec: number,
	HeavyCooldownMult: number,
	HeavySlamDamageMult: number,
	HeavyWhirlwindDamageMult: number,
	HeavyKnockbackMult: number,
	WhirlwindRangeBonusStuds: number,
	WhirlwindMaxTargets: number,
}

export type MeleeWeaponStats = {
	WeaponId: string,
	DisplayName: string,
	BladeLengthStuds: number,
	LimbDamage: number,
	VitalityDamage: number,
	BleedRate: number,
	RangeStuds: number,
	ConeHalfAngleDeg: number,
	CooldownSec: number,
	ComboWindowSec: number,
	ComboMultipliers: { number },
	TearPower: number,
	WeakpointBonusMult: number,
	KnockbackSpeed: number,
}

local MeleeConfig = {}

MeleeConfig.MeleeTagAttribute = "IsMeleeBlade"
MeleeConfig.DefaultWeaponId = "ScrapCleaverBlade"

-- Free-Flow targeting, gap-closer dash, and Heavy Slam / 360 Whirlwind parameters
MeleeConfig.FreeFlow = table.freeze({
	DetectionRangeStuds = 22.0,
	InputDotThreshold = 0.15,
	CameraDotThreshold = 0.45,
	QuickStopDistanceStuds = 4.2,
	HeavyStopDistanceStuds = 3.8,
	MinDashTriggerStuds = 1.0,
	DashSpeedStuds = 54.0,
	MinDashTimeSec = 0.12,
	MaxDashTimeSec = 0.28,
	HeavyCooldownMult = 1.42,
	HeavySlamDamageMult = 1.45,
	HeavyWhirlwindDamageMult = 1.25,
	HeavyKnockbackMult = 1.75,
	WhirlwindRangeBonusStuds = 1.5,
	WhirlwindMaxTargets = 6,
}) :: FreeFlowSettings

-- Attack speed scales purely from blade length (no physical part mass): shorter blades swing faster, longer blades slower
MeleeConfig.LengthSpeedScaling = table.freeze({
	ReferenceLengthStuds = 3.0,
	DurationSlopePerStud = 0.14,
	MinDurationMult = 0.68,
	MaxDurationMult = 1.55,
})

MeleeConfig.Presets = table.freeze({
	ScrapCleaverBlade = table.freeze({
		WeaponId = "ScrapCleaverBlade",
		DisplayName = "Scrap Cleaver Blade",
		BladeLengthStuds = 3.0,
		LimbDamage = 15,
		VitalityDamage = 7,
		BleedRate = 0.5,
		RangeStuds = 7.5,
		ConeHalfAngleDeg = 48,
		CooldownSec = 0.56,
		ComboWindowSec = 1.4,
		ComboMultipliers = table.freeze({ 1.0, 1.0, 1.10 }),
		TearPower = 20,
		WeakpointBonusMult = 1.15,
		KnockbackSpeed = 6.5,
	}) :: MeleeWeaponStats,

	TacticalHatchet = table.freeze({
		WeaponId = "TacticalHatchet",
		DisplayName = "Tactical Hatchet",
		BladeLengthStuds = 2.15,
		LimbDamage = 14,
		VitalityDamage = 7,
		BleedRate = 0.75,
		RangeStuds = 6.6,
		ConeHalfAngleDeg = 44,
		CooldownSec = 0.44,
		ComboWindowSec = 1.35,
		ComboMultipliers = table.freeze({ 1.0, 1.05, 1.18 }),
		TearPower = 24,
		WeakpointBonusMult = 1.25,
		KnockbackSpeed = 5.8,
	}) :: MeleeWeaponStats,

	TacticalCombatKnife = table.freeze({
		WeaponId = "TacticalCombatKnife",
		DisplayName = "Tactical Combat Knife",
		BladeLengthStuds = 1.385,
		LimbDamage = 11,
		VitalityDamage = 6,
		BleedRate = 1.15,
		RangeStuds = 5.6,
		ConeHalfAngleDeg = 42,
		CooldownSec = 0.34,
		ComboWindowSec = 1.25,
		ComboMultipliers = table.freeze({ 1.0, 1.08, 1.25 }),
		TearPower = 16,
		WeakpointBonusMult = 1.40,
		KnockbackSpeed = 4.2,
	}) :: MeleeWeaponStats,

	ScrapGreatHammer = table.freeze({
		WeaponId = "ScrapGreatHammer",
		DisplayName = "Scrap Great Hammer",
		BladeLengthStuds = 4.6,
		LimbDamage = 24,
		VitalityDamage = 12,
		BleedRate = 0.25,
		RangeStuds = 8.4,
		ConeHalfAngleDeg = 54,
		CooldownSec = 0.72,
		ComboWindowSec = 1.65,
		ComboMultipliers = table.freeze({ 1.0, 1.08, 1.25 }),
		TearPower = 38,
		WeakpointBonusMult = 1.20,
		KnockbackSpeed = 10.5,
	}) :: MeleeWeaponStats,
})

local function readNumberAttr(tool: Tool, attrName: string, fallback: number, minVal: number?): number
	local raw = tool:GetAttribute(attrName)
	local val = if typeof(raw) == "number" and raw == raw and math.abs(raw) < math.huge then raw else fallback
	if minVal ~= nil then
		return math.max(minVal, val)
	end
	return val
end

local function readStringAttr(tool: Tool, attrName: string, fallback: string): string
	local raw = tool:GetAttribute(attrName)
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	return fallback
end

local SPECIAL_MELEE_IDS: { [string]: boolean } = table.freeze({
	Greatsword = true,
	Warhammer = true,
	Halberd = true,
	TwinKatanas = true,
})

function MeleeConfig.IsMeleeBlade(instance: Instance?): boolean
	if not instance or not instance:IsA("Tool") then
		return false
	end
	return instance:GetAttribute(MeleeConfig.MeleeTagAttribute) == true
		or instance.Name == MeleeConfig.DefaultWeaponId
end

function MeleeConfig.IsSpecialMeleeBlade(instance: Instance?): boolean
	if not instance or not instance:IsA("Tool") then
		return false
	end
	if instance:GetAttribute("IsBallisticGun") == true then
		return false
	end
	local wId = instance:GetAttribute("WeaponId")
	return typeof(wId) == "string" and SPECIAL_MELEE_IDS[wId] == true
end

-- True for both standard melee blades and the 4 special melee weapons (used by Duel lock-on & mobile clusters).
function MeleeConfig.IsDuelBlade(instance: Instance?): boolean
	return MeleeConfig.IsMeleeBlade(instance) or MeleeConfig.IsSpecialMeleeBlade(instance)
end

function MeleeConfig.GetPreset(presetId: string?): MeleeWeaponStats
	if presetId then
		local found = (MeleeConfig.Presets :: { [string]: MeleeWeaponStats })[presetId]
		if found then
			return found
		end
	end
	return MeleeConfig.Presets.ScrapCleaverBlade
end

function MeleeConfig.MeasureToolBladeLength(tool: Tool): number?
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return nil
	end
	local handlePos = handle.Position
	local maxReach = 0.0
	for _, desc in tool:GetDescendants() do
		if desc:IsA("BasePart") and desc ~= handle then
			local halfSpan = 0.5 * math.max(desc.Size.X, desc.Size.Y, desc.Size.Z)
			local reach = (desc.Position - handlePos).Magnitude + halfSpan
			if reach > maxReach then
				maxReach = reach
			end
		end
	end
	if maxReach <= 0.6 then
		return nil
	end
	return math.clamp(maxReach - 0.50, 0.8, 10.0)
end

function MeleeConfig.GetLengthDurationMult(bladeLengthStuds: number): number
	local cfg = MeleeConfig.LengthSpeedScaling
	local raw = 1.0 + (bladeLengthStuds - cfg.ReferenceLengthStuds) * cfg.DurationSlopePerStud
	return math.clamp(raw, cfg.MinDurationMult, cfg.MaxDurationMult)
end

function MeleeConfig.GetEffectiveCooldown(stats: MeleeWeaponStats): number
	return stats.CooldownSec * MeleeConfig.GetLengthDurationMult(stats.BladeLengthStuds)
end

function MeleeConfig.ApplyAttributesToTool(tool: Tool, presetId: string?)
	local stats = MeleeConfig.GetPreset(presetId or tool.Name)
	tool:SetAttribute(MeleeConfig.MeleeTagAttribute, true)
	tool:SetAttribute("WeaponId", stats.WeaponId)
	tool:SetAttribute("BladeLengthStuds", stats.BladeLengthStuds)
	tool:SetAttribute("LimbDamage", stats.LimbDamage)
	tool:SetAttribute("VitalityDamage", stats.VitalityDamage)
	tool:SetAttribute("BleedRate", stats.BleedRate)
	tool:SetAttribute("RangeStuds", stats.RangeStuds)
	tool:SetAttribute("ConeHalfAngleDeg", stats.ConeHalfAngleDeg)
	tool:SetAttribute("CooldownSec", stats.CooldownSec)
	tool:SetAttribute("ComboWindowSec", stats.ComboWindowSec)
	tool:SetAttribute("TearPower", stats.TearPower)
	tool:SetAttribute("WeakpointBonusMult", stats.WeakpointBonusMult)
	tool:SetAttribute("KnockbackSpeed", stats.KnockbackSpeed)
end

function MeleeConfig.ReadFromTool(tool: Tool): MeleeWeaponStats
	local idAttr = tool:GetAttribute("WeaponId")
	local base = MeleeConfig.GetPreset(if typeof(idAttr) == "string" then idAttr else tool.Name)
	local rawLenAttr = tool:GetAttribute("BladeLengthStuds")
	local bladeLen = if typeof(rawLenAttr) == "number" and rawLenAttr == rawLenAttr and rawLenAttr > 0
		then math.clamp(rawLenAttr, 0.8, 10.0)
		else (MeleeConfig.MeasureToolBladeLength(tool) or base.BladeLengthStuds)
	return {
		WeaponId = readStringAttr(tool, "WeaponId", base.WeaponId),
		DisplayName = base.DisplayName,
		BladeLengthStuds = bladeLen,
		LimbDamage = readNumberAttr(tool, "LimbDamage", base.LimbDamage, 0),
		VitalityDamage = readNumberAttr(tool, "VitalityDamage", base.VitalityDamage, 0),
		BleedRate = readNumberAttr(tool, "BleedRate", base.BleedRate, 0),
		RangeStuds = readNumberAttr(tool, "RangeStuds", base.RangeStuds, 2.0),
		ConeHalfAngleDeg = readNumberAttr(tool, "ConeHalfAngleDeg", base.ConeHalfAngleDeg, 10.0),
		CooldownSec = readNumberAttr(tool, "CooldownSec", base.CooldownSec, 0.2),
		ComboWindowSec = readNumberAttr(tool, "ComboWindowSec", base.ComboWindowSec, 0.5),
		ComboMultipliers = base.ComboMultipliers,
		TearPower = readNumberAttr(tool, "TearPower", base.TearPower, 0),
		WeakpointBonusMult = readNumberAttr(tool, "WeakpointBonusMult", base.WeakpointBonusMult, 1.0),
		KnockbackSpeed = readNumberAttr(tool, "KnockbackSpeed", base.KnockbackSpeed, 0),
	}
end

function MeleeConfig.GetToolAttackDurationMult(tool: Tool?): number
	if not tool then
		return 1.0
	end
	local stats = MeleeConfig.ReadFromTool(tool)
	return MeleeConfig.GetLengthDurationMult(stats.BladeLengthStuds)
end

return table.freeze(MeleeConfig)
