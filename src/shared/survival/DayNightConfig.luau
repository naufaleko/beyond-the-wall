--!strict

export type DayPhase = "Day" | "Dusk" | "Night"

export type LightingTarget = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ColorShiftTop: Color3,
	AtmosphereDensity: number,
	AtmosphereColor: Color3,
	AtmosphereDecay: Color3,
	AtmosphereGlare: number,
	AtmosphereHaze: number,
}

export type PhaseKeyframe = {
	Alpha: number,
	Target: LightingTarget,
}

local DayNightConfig = {}

-- 20-minute Dying Light style cycle: 11m Day (660s) -> 2m Dusk Siren (120s) -> 7m Pitch-Dark Night (420s)
DayNightConfig.DayDurationSec = 660.0
DayNightConfig.DuskDurationSec = 120.0
DayNightConfig.NightDurationSec = 420.0
DayNightConfig.CycleTotalSec = DayNightConfig.DayDurationSec + DayNightConfig.DuskDurationSec + DayNightConfig.NightDurationSec

-- Start at comfortable morning daylight (~08:00) so first spawn has clear visibility
DayNightConfig.InitialCycleElapsedSec = 105.0
DayNightConfig.GeographicLatitude = -6.3

-- SHD Shoulder Flashlight [F] & Night Stealth rules
DayNightConfig.FlashlightRangeStuds = 66.0
DayNightConfig.FlashlightAngleDeg = 54.0
DayNightConfig.FlashlightBrightness = 2.65
DayNightConfig.FlashlightColor = Color3.fromRGB(255, 236, 198)
DayNightConfig.FlashlightOffNightStealthMult = 0.42
DayNightConfig.FlashlightOnNightAggroBonus = 1.15
DayNightConfig.FlashlightAimSyncIntervalSec = 0.08
DayNightConfig.FlashlightLerpSpeed = 12.0
DayNightConfig.FlashlightCullDist = 90.0

-- Night High-Risk / High-Reward Drop Bonus
DayNightConfig.NightBonusDropChance = 0.55
DayNightConfig.NightBonusGoldMult = 1.35

-- Dynamic Proximity Encounter Spawner (spaced open-world density across 8,192x8,192 map)
DayNightConfig.SpawnMinDistStuds = 125.0
DayNightConfig.SpawnMaxDistStuds = 320.0
DayNightConfig.MinMonsterSpacingStuds = 95.0
DayNightConfig.DespawnDistStuds = 460.0
DayNightConfig.MaxDynamicLurkers = 5
DayNightConfig.MaxDynamicEncounters = 8
DayNightConfig.MaxDynamicAlphaHounds = 3
DayNightConfig.SpawnerTickSec = 6.5

DayNightConfig.Remotes = table.freeze({
	DayNightAction = "DayNightAction",
	DayNightSync = "DayNightSync",
})

DayNightConfig.Attributes = table.freeze({
	DayPhase = "SurvivalDayPhase",
	CycleProgress = "SurvivalCycleProgress",
	PhaseRemainingSec = "SurvivalPhaseRemainingSec",
	IsNight = "SurvivalIsNight",
	NightDropBonus = "SurvivalNightDropBonus",
	FlashlightOn = "SurvivalFlashlightOn",
	FlashlightDir = "SurvivalFlashlightDir",
})

local kfDawnHorizon = table.freeze({
	ClockTime = 6.25,
	Brightness = 1.65,
	Ambient = Color3.fromRGB(48, 42, 46),
	OutdoorAmbient = Color3.fromRGB(82, 70, 74),
	ColorShiftTop = Color3.fromRGB(255, 206, 168),
	AtmosphereDensity = 0.34,
	AtmosphereColor = Color3.fromRGB(222, 188, 164),
	AtmosphereDecay = Color3.fromRGB(132, 108, 104),
	AtmosphereGlare = 0.28,
	AtmosphereHaze = 1.65,
}) :: LightingTarget

local kfMorning = table.freeze({
	ClockTime = 9.0,
	Brightness = 2.65,
	Ambient = Color3.fromRGB(42, 46, 54),
	OutdoorAmbient = Color3.fromRGB(66, 74, 86),
	ColorShiftTop = Color3.fromRGB(255, 248, 238),
	AtmosphereDensity = 0.29,
	AtmosphereColor = Color3.fromRGB(204, 212, 224),
	AtmosphereDecay = Color3.fromRGB(118, 126, 138),
	AtmosphereGlare = 0.16,
	AtmosphereHaze = 1.25,
}) :: LightingTarget

local kfMidday = table.freeze({
	ClockTime = 12.6,
	Brightness = 3.05,
	Ambient = Color3.fromRGB(40, 44, 52),
	OutdoorAmbient = Color3.fromRGB(60, 66, 76),
	ColorShiftTop = Color3.fromRGB(255, 255, 250),
	AtmosphereDensity = 0.27,
	AtmosphereColor = Color3.fromRGB(196, 204, 214),
	AtmosphereDecay = Color3.fromRGB(112, 120, 132),
	AtmosphereGlare = 0.14,
	AtmosphereHaze = 1.15,
}) :: LightingTarget

local kfAfternoonSore = table.freeze({
	ClockTime = 15.85,
	Brightness = 2.65,
	Ambient = Color3.fromRGB(48, 44, 46),
	OutdoorAmbient = Color3.fromRGB(78, 70, 66),
	ColorShiftTop = Color3.fromRGB(255, 226, 186),
	AtmosphereDensity = 0.32,
	AtmosphereColor = Color3.fromRGB(224, 198, 166),
	AtmosphereDecay = Color3.fromRGB(136, 114, 96),
	AtmosphereGlare = 0.26,
	AtmosphereHaze = 1.55,
}) :: LightingTarget

local kfGoldenHour = table.freeze({
	ClockTime = 17.5,
	Brightness = 1.95,
	Ambient = Color3.fromRGB(58, 42, 38),
	OutdoorAmbient = Color3.fromRGB(94, 64, 52),
	ColorShiftTop = Color3.fromRGB(255, 178, 118),
	AtmosphereDensity = 0.38,
	AtmosphereColor = Color3.fromRGB(232, 152, 98),
	AtmosphereDecay = Color3.fromRGB(142, 86, 62),
	AtmosphereGlare = 0.42,
	AtmosphereHaze = 2.15,
}) :: LightingTarget

local kfSunsetPeak = table.freeze({
	ClockTime = 18.25,
	Brightness = 1.25,
	Ambient = Color3.fromRGB(48, 34, 42),
	OutdoorAmbient = Color3.fromRGB(74, 48, 56),
	ColorShiftTop = Color3.fromRGB(238, 126, 86),
	AtmosphereDensity = 0.44,
	AtmosphereColor = Color3.fromRGB(204, 112, 84),
	AtmosphereDecay = Color3.fromRGB(108, 60, 62),
	AtmosphereGlare = 0.36,
	AtmosphereHaze = 2.75,
}) :: LightingTarget

local kfTwilightEnd = table.freeze({
	ClockTime = 19.33,
	Brightness = 0.56,
	Ambient = Color3.fromRGB(18, 22, 34),
	OutdoorAmbient = Color3.fromRGB(28, 34, 52),
	ColorShiftTop = Color3.fromRGB(82, 92, 132),
	AtmosphereDensity = 0.52,
	AtmosphereColor = Color3.fromRGB(52, 62, 92),
	AtmosphereDecay = Color3.fromRGB(24, 30, 48),
	AtmosphereGlare = 0.04,
	AtmosphereHaze = 3.65,
}) :: LightingTarget

local kfMidnight = table.freeze({
	ClockTime = 24.4,
	Brightness = 0.40,
	Ambient = Color3.fromRGB(10, 13, 20),
	OutdoorAmbient = Color3.fromRGB(16, 21, 30),
	ColorShiftTop = Color3.fromRGB(24, 30, 48),
	AtmosphereDensity = 0.56,
	AtmosphereColor = Color3.fromRGB(28, 36, 54),
	AtmosphereDecay = Color3.fromRGB(14, 18, 28),
	AtmosphereGlare = 0.0,
	AtmosphereHaze = 4.2,
}) :: LightingTarget

local kfPreDawn = table.freeze({
	ClockTime = 28.85,
	Brightness = 0.72,
	Ambient = Color3.fromRGB(24, 26, 38),
	OutdoorAmbient = Color3.fromRGB(38, 42, 60),
	ColorShiftTop = Color3.fromRGB(122, 128, 164),
	AtmosphereDensity = 0.46,
	AtmosphereColor = Color3.fromRGB(96, 102, 134),
	AtmosphereDecay = Color3.fromRGB(54, 56, 78),
	AtmosphereGlare = 0.08,
	AtmosphereHaze = 2.8,
}) :: LightingTarget

local kfDawnCycleWrap = table.freeze({
	ClockTime = 30.25, -- 6.25 mod 24, seamless wrap back to kfDawnHorizon
	Brightness = kfDawnHorizon.Brightness,
	Ambient = kfDawnHorizon.Ambient,
	OutdoorAmbient = kfDawnHorizon.OutdoorAmbient,
	ColorShiftTop = kfDawnHorizon.ColorShiftTop,
	AtmosphereDensity = kfDawnHorizon.AtmosphereDensity,
	AtmosphereColor = kfDawnHorizon.AtmosphereColor,
	AtmosphereDecay = kfDawnHorizon.AtmosphereDecay,
	AtmosphereGlare = kfDawnHorizon.AtmosphereGlare,
	AtmosphereHaze = kfDawnHorizon.AtmosphereHaze,
}) :: LightingTarget

DayNightConfig.LightingPresets = table.freeze({
	Day = kfMidday,
	Dusk = kfGoldenHour,
	Night = kfMidnight,
})

DayNightConfig.PhaseKeyframes = table.freeze({
	Day = table.freeze({
		table.freeze({ Alpha = 0.00, Target = kfDawnHorizon }) :: PhaseKeyframe,
		table.freeze({ Alpha = 0.16, Target = kfMorning }) :: PhaseKeyframe,
		table.freeze({ Alpha = 0.56, Target = kfMidday }) :: PhaseKeyframe,
		table.freeze({ Alpha = 0.82, Target = kfAfternoonSore }) :: PhaseKeyframe,
		table.freeze({ Alpha = 1.00, Target = kfGoldenHour }) :: PhaseKeyframe,
	}),
	Dusk = table.freeze({
		table.freeze({ Alpha = 0.00, Target = kfGoldenHour }) :: PhaseKeyframe,
		table.freeze({ Alpha = 0.52, Target = kfSunsetPeak }) :: PhaseKeyframe,
		table.freeze({ Alpha = 1.00, Target = kfTwilightEnd }) :: PhaseKeyframe,
	}),
	Night = table.freeze({
		table.freeze({ Alpha = 0.00, Target = kfTwilightEnd }) :: PhaseKeyframe,
		table.freeze({ Alpha = 0.46, Target = kfMidnight }) :: PhaseKeyframe,
		table.freeze({ Alpha = 0.84, Target = kfPreDawn }) :: PhaseKeyframe,
		table.freeze({ Alpha = 1.00, Target = kfDawnCycleWrap }) :: PhaseKeyframe,
	}),
})

function DayNightConfig.ResolvePhase(cycleElapsedSec: number): (DayPhase, number, number)
	local t = cycleElapsedSec % DayNightConfig.CycleTotalSec
	if t < DayNightConfig.DayDurationSec then
		return "Day", t / DayNightConfig.DayDurationSec, DayNightConfig.DayDurationSec - t
	end
	local duskT = t - DayNightConfig.DayDurationSec
	if duskT < DayNightConfig.DuskDurationSec then
		return "Dusk", duskT / DayNightConfig.DuskDurationSec, DayNightConfig.DuskDurationSec - duskT
	end
	local nightT = duskT - DayNightConfig.DuskDurationSec
	return "Night", nightT / DayNightConfig.NightDurationSec, DayNightConfig.NightDurationSec - nightT
end

return table.freeze(DayNightConfig)
