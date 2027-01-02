--!strict

export type PerformancePresetId = "Lite" | "Balanced" | "High"
export type StageEffectTier = "Minimal" | "Balanced" | "Full"

export type PerformancePresetSpec = {
	Id: PerformancePresetId,
	DisplayName: string,
	ShortTag: string,
	Subtitle: string,
	Summary: string,
	HudModeLabel: string,
	EnableHoloBackPlane: boolean,
	EnableHoloTether: boolean,
	StageEffects: StageEffectTier,
	MonsterFullRateDist: number,
	MonsterSleepDist: number,
	ObserverFootIkMaxDist: number,
	ObserverHalfRateDist: number,
	ObserverSleepDist: number,
	MaxFocusHighlights: number,
	MaxBloodCubes: number,
	HitSparkScale: number,
}

local PRESETS: { [PerformancePresetId]: PerformancePresetSpec } = table.freeze({
	Lite = table.freeze({
		Id = "Lite",
		DisplayName = "LITE",
		ShortTag = "LITE",
		Subtitle = "3-4 GB RAM - 3D Lite",
		Summary = "For phones with 3 or 4 GB of memory. Simple HUD and fewer effects, so the game stays smooth.",
		HudModeLabel = "Simple",
		EnableHoloBackPlane = false,
		EnableHoloTether = false,
		StageEffects = "Minimal",
		MonsterFullRateDist = 55.0,
		MonsterSleepDist = 125.0,
		ObserverFootIkMaxDist = 0.0,
		ObserverHalfRateDist = 40.0,
		ObserverSleepDist = 100.0,
		MaxFocusHighlights = 6,
		MaxBloodCubes = 28,
		HitSparkScale = 0.40,
	}) :: PerformancePresetSpec,
	Balanced = table.freeze({
		Id = "Balanced",
		DisplayName = "BALANCED",
		ShortTag = "BAL",
		Subtitle = "Mobile Default - 1K PBR",
		Summary = "Best for most phones and laptops. Full HUD with a medium amount of effects.",
		HudModeLabel = "Standard",
		EnableHoloBackPlane = false,
		EnableHoloTether = true,
		StageEffects = "Balanced",
		MonsterFullRateDist = 75.0,
		MonsterSleepDist = 155.0,
		ObserverFootIkMaxDist = 0.0,
		ObserverHalfRateDist = 55.0,
		ObserverSleepDist = 125.0,
		MaxFocusHighlights = 14,
		MaxBloodCubes = 48,
		HitSparkScale = 0.75,
	}) :: PerformancePresetSpec,
	High = table.freeze({
		Id = "High",
		DisplayName = "HIGH",
		ShortTag = "HIGH",
		Subtitle = "Full Dual-Holo & Stage FX",
		Summary = "For strong computers. Every effect is on and far players move in full detail.",
		HudModeLabel = "Full",
		EnableHoloBackPlane = true,
		EnableHoloTether = true,
		StageEffects = "Full",
		MonsterFullRateDist = 95.0,
		MonsterSleepDist = 190.0,
		ObserverFootIkMaxDist = 40.0,
		ObserverHalfRateDist = 85.0,
		ObserverSleepDist = 135.0,
		MaxFocusHighlights = 28,
		MaxBloodCubes = 75,
		HitSparkScale = 1.00,
	}) :: PerformancePresetSpec,
})

local ORDER: { PerformancePresetId } = table.freeze({ "Lite", "Balanced", "High" })

local PerformanceConfig = {
	Presets = PRESETS,
	Order = ORDER,
	Attributes = table.freeze({
		PresetId = "ShdPerfPreset",
		LookSensitivityPct = "ShdLookSensPct",
		CombatSfxPct = "ShdCombatSfxPct",
		AmbienceSfxPct = "ShdAmbienceSfxPct",
	}),
	Defaults = table.freeze({
		LookSensitivityPct = 100,
		CombatSfxPct = 100,
		AmbienceSfxPct = 85,
		MinSensitivityPct = 40,
		MaxSensitivityPct = 160,
		MinAudioPct = 0,
		MaxAudioPct = 150,
		StepPct = 10,
	}),
}

function PerformanceConfig.IsValidPreset(raw: unknown): boolean
	return raw == "Lite" or raw == "Balanced" or raw == "High"
end

function PerformanceConfig.GetSpec(presetId: PerformancePresetId): PerformancePresetSpec
	return PRESETS[presetId] or PRESETS.Balanced
end

return table.freeze(PerformanceConfig)
