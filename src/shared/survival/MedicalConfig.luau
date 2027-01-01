--!strict

local SurvivalTypes = require(script.Parent:WaitForChild("SurvivalTypes"))

type MedicalItemId = SurvivalTypes.MedicalItemId
type MedicalItemDef = SurvivalTypes.MedicalItemDef

export type FinisherStyle =
	"Blade"
	| "BladeDecap"
	| "BladeImpale"
	| "BladeTripleSlash"
	| "BladeGuillotine"
	| "BladePommelCleave"
	| "GunExec"
	| "Unarmed"
	| "UnarmedDoubleStomp"
	| "UnarmedPuntKick"

export type FinisherHitEffect =
	"FleshLight"
	| "FleshStab"
	| "FleshRip"
	| "SeverArm"
	| "Decap"
	| "BootPullout"
	| "PommelBash"
	| "StompFirst"
	| "StompLethal"
	| "PuntKick"
	| "GunExec"

export type FinisherHitMilestone = {
	DelaySec: number,
	Effect: FinisherHitEffect,
	IsLethal: boolean,
	HitStopSec: number,
	CameraIntensity: number,
	FovPunchDeg: number,
	SwingLeadSec: number?,
}

export type FinisherSpec = {
	Style: FinisherStyle,
	Category: "Blade" | "Unarmed" | "Gun",
	DurationSec: number,
	TargetPartName: string,
	StopDist: number,
	ReverseGripStartSec: number?,
	ReverseGripEndSec: number?,
	Hits: { FinisherHitMilestone },
}

local MedicalConfig = {}

MedicalConfig.Items = table.freeze({
	Bandage = table.freeze({
		Id = "Bandage",
		DisplayName = "Bandage",
		HotkeyLabel = "H",
		StartingCount = 2,
		MaxCount = 10,
		CooldownSec = 2.0,
		AllyRangeStuds = 9.0,
		VitalityRestore = 10.0,
		LimbHealAmount = 8.0,
		StopsBleeding = true,
		HealsBrokenLegs = false,
		MedicXpReward = 18,
	}) :: MedicalItemDef,

	Splint = table.freeze({
		Id = "Splint",
		DisplayName = "Splint",
		HotkeyLabel = "T",
		StartingCount = 1,
		MaxCount = 6,
		CooldownSec = 2.6,
		AllyRangeStuds = 9.0,
		VitalityRestore = 0.0,
		LimbHealAmount = 55.0,
		StopsBleeding = false,
		HealsBrokenLegs = true,
		MedicXpReward = 24,
	}) :: MedicalItemDef,

	FieldMedkit = table.freeze({
		Id = "FieldMedkit",
		DisplayName = "Field Medkit",
		HotkeyLabel = "J",
		StartingCount = 0,
		MaxCount = 4,
		CooldownSec = 4.5,
		AllyRangeStuds = 9.0,
		VitalityRestore = 45.0,
		LimbHealAmount = 35.0,
		StopsBleeding = true,
		HealsBrokenLegs = false,
		MedicXpReward = 32,
	}) :: MedicalItemDef,
})

-- Emergency Safe Shelter free restock ceiling (2 Bandage, 1 Splint, 0 Medkit; higher stock requires scavenging/crafting)
MedicalConfig.ShelterRestockCaps = table.freeze({
	Bandage = 2,
	Splint = 1,
	FieldMedkit = 0,
})

MedicalConfig.ActionAnim = table.freeze({
	Durations = table.freeze({
		Bandage = 1.60,
		Splint = 2.00,
		FieldMedkit = 2.40,
	} :: { [string]: number }),
	WalkSpeedMult = table.freeze({
		Bandage = 0.58,
		Splint = 0.22,
		FieldMedkit = 0.58,
	} :: { [string]: number }),
})

MedicalConfig.DownedActions = table.freeze({
	PromptMaxDistance = 12.0,
	ReviveHoldSec = 2.4,
	ReviveVitalityRatio = 0.42,
	ReviveMedicXp = 45,
	CarryHoldSec = 0.7,
	CarryMaxBreakDist = 18.0,
	CarryWalkSpeed = 7.8,
	CarryGripResponsiveness = 30.0,
	CarryGripEaseRate = 1.8,
	RobHoldSec = 1.8,
	ExecuteHoldSec = 0.9,
	GiveUpHoldSec = 1.2,
	-- Health-ratio gates for radial wheel visibility & server validation
	ExecuteMaxHealthRatio = 0.25,
	RobMaxHealthRatio = 0.25,
	CarryReviveMaxHealthRatio = 0.30,
})

MedicalConfig.Finisher = table.freeze({
	DurationSec = 1.20,
	ImpactDelaySec = 0.64,
	DecapDurationSec = 1.24,
	DecapImpactDelaySec = 0.64,
	ImpaleDurationSec = 1.78,
	ImpaleImpactDelaySec = 1.34,
	GunDurationSec = 1.10,
	GunImpactDelaySec = 0.56,
	UnarmedDurationSec = 1.74,
	UnarmedImpactDelaySec = 1.22,
	ApproachSpeed = 16.5,
	MaxApproachSec = 1.45,
	MeleeStopDist = 1.05,
	DecapStopDist = 1.05,
	ImpaleStopDist = 1.02,
	UnarmedStopDist = 0.92,
	GunStopDist = 2.35,
	DamageReductionMult = 0.50,
	HealVitality = 8.0,
	HealWorstLimbHp = 0.0,
	AdrenalineStaminaRestore = 45.0,
	AdrenalineSuppressSec = 10.0,
	GunExecRequiresAmmo = true,
	HitStopSec = 0.12,
	CollapseSec = 0.75,
})

local function freezeHit(hit: FinisherHitMilestone): FinisherHitMilestone
	return table.freeze(hit)
end

-- Single source of truth for For Honor-inspired multi-hit finisher timing, VFX/SFX milestones, and gore effects
MedicalConfig.FinisherSpecs = table.freeze({
	BladeDecap = table.freeze({
		Style = "BladeDecap" :: FinisherStyle,
		Category = "Blade" :: "Blade",
		DurationSec = 1.24,
		TargetPartName = "Head",
		StopDist = 1.05,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 0.64,
				Effect = "Decap",
				IsLethal = true,
				HitStopSec = 0.12,
				CameraIntensity = 0.82,
				FovPunchDeg = 3.2,
				SwingLeadSec = 0.14,
			}),
		}),
	}),
	BladeImpale = table.freeze({
		Style = "BladeImpale" :: FinisherStyle,
		Category = "Blade" :: "Blade",
		DurationSec = 1.78,
		TargetPartName = "UpperTorso",
		StopDist = 1.02,
		ReverseGripStartSec = 0.22,
		ReverseGripEndSec = 1.48,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 0.70,
				Effect = "FleshStab",
				IsLethal = false,
				HitStopSec = 0.09,
				CameraIntensity = 0.58,
				FovPunchDeg = 2.2,
				SwingLeadSec = 0.12,
			}),
			freezeHit({
				DelaySec = 1.34,
				Effect = "BootPullout",
				IsLethal = true,
				HitStopSec = 0.12,
				CameraIntensity = 0.84,
				FovPunchDeg = 3.2,
			}),
		}),
	}),
	BladeTripleSlash = table.freeze({
		Style = "BladeTripleSlash" :: FinisherStyle,
		Category = "Blade" :: "Blade",
		DurationSec = 2.05,
		TargetPartName = "Head",
		StopDist = 1.08,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 0.48,
				Effect = "FleshLight",
				IsLethal = false,
				HitStopSec = 0.055,
				CameraIntensity = 0.42,
				FovPunchDeg = 1.4,
				SwingLeadSec = 0.11,
			}),
			freezeHit({
				DelaySec = 0.96,
				Effect = "SeverArm",
				IsLethal = false,
				HitStopSec = 0.075,
				CameraIntensity = 0.62,
				FovPunchDeg = 2.2,
				SwingLeadSec = 0.12,
			}),
			freezeHit({
				DelaySec = 1.54,
				Effect = "Decap",
				IsLethal = true,
				HitStopSec = 0.13,
				CameraIntensity = 0.88,
				FovPunchDeg = 3.6,
				SwingLeadSec = 0.14,
			}),
		}),
	}),
	BladeGuillotine = table.freeze({
		Style = "BladeGuillotine" :: FinisherStyle,
		Category = "Blade" :: "Blade",
		DurationSec = 1.92,
		TargetPartName = "Head",
		StopDist = 1.05,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 1.04,
				Effect = "Decap",
				IsLethal = true,
				HitStopSec = 0.15,
				CameraIntensity = 0.96,
				FovPunchDeg = 4.0,
				SwingLeadSec = 0.15,
			}),
			freezeHit({
				DelaySec = 1.52,
				Effect = "FleshRip",
				IsLethal = false,
				HitStopSec = 0.06,
				CameraIntensity = 0.48,
				FovPunchDeg = 1.6,
				SwingLeadSec = 0.10,
			}),
		}),
	}),
	BladePommelCleave = table.freeze({
		Style = "BladePommelCleave" :: FinisherStyle,
		Category = "Blade" :: "Blade",
		DurationSec = 1.68,
		TargetPartName = "Head",
		StopDist = 1.02,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 0.54,
				Effect = "PommelBash",
				IsLethal = false,
				HitStopSec = 0.07,
				CameraIntensity = 0.54,
				FovPunchDeg = 2.0,
			}),
			freezeHit({
				DelaySec = 1.16,
				Effect = "Decap",
				IsLethal = true,
				HitStopSec = 0.13,
				CameraIntensity = 0.86,
				FovPunchDeg = 3.4,
				SwingLeadSec = 0.13,
			}),
		}),
	}),
	UnarmedDoubleStomp = table.freeze({
		Style = "UnarmedDoubleStomp" :: FinisherStyle,
		Category = "Unarmed" :: "Unarmed",
		DurationSec = 1.74,
		TargetPartName = "Head",
		StopDist = 0.95,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 0.56,
				Effect = "StompFirst",
				IsLethal = false,
				HitStopSec = 0.07,
				CameraIntensity = 0.56,
				FovPunchDeg = 2.0,
			}),
			freezeHit({
				DelaySec = 1.22,
				Effect = "StompLethal",
				IsLethal = true,
				HitStopSec = 0.14,
				CameraIntensity = 0.90,
				FovPunchDeg = 3.6,
			}),
		}),
	}),
	UnarmedPuntKick = table.freeze({
		Style = "UnarmedPuntKick" :: FinisherStyle,
		Category = "Unarmed" :: "Unarmed",
		DurationSec = 1.52,
		TargetPartName = "UpperTorso",
		StopDist = 1.05,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 0.78,
				Effect = "PuntKick",
				IsLethal = true,
				HitStopSec = 0.14,
				CameraIntensity = 0.94,
				FovPunchDeg = 4.2,
				SwingLeadSec = 0.12,
			}),
		}),
	}),
	GunExec = table.freeze({
		Style = "GunExec" :: FinisherStyle,
		Category = "Gun" :: "Gun",
		DurationSec = 1.10,
		TargetPartName = "Head",
		StopDist = 2.35,
		Hits = table.freeze({
			freezeHit({
				DelaySec = 0.56,
				Effect = "GunExec",
				IsLethal = true,
				HitStopSec = 0.12,
				CameraIntensity = 0.85,
				FovPunchDeg = 3.0,
			}),
		}),
	}),
}) :: { [string]: FinisherSpec }

function MedicalConfig.NormalizeFinisherStyle(raw: unknown): FinisherStyle
	if typeof(raw) == "string" then
		if raw == "Blade" then
			return "BladeImpale"
		elseif raw == "Unarmed" then
			return "UnarmedDoubleStomp"
		elseif MedicalConfig.FinisherSpecs[raw] ~= nil then
			return raw :: FinisherStyle
		end
	end
	return "BladeImpale"
end

function MedicalConfig.GetFinisherSpec(raw: unknown): FinisherSpec
	local normalized = MedicalConfig.NormalizeFinisherStyle(raw)
	return MedicalConfig.FinisherSpecs[normalized] or MedicalConfig.FinisherSpecs.BladeImpale
end

function MedicalConfig.GetFinisherLethalDelay(spec: FinisherSpec): number
	for _, hit in spec.Hits do
		if hit.IsLethal then
			return hit.DelaySec
		end
	end
	local lastHit = spec.Hits[#spec.Hits]
	return if lastHit then lastHit.DelaySec else MedicalConfig.Finisher.ImpactDelaySec
end

-- Shared server+client geometry: compute exact world stand position beside victim's Neck or Chest + exact anatomy look point
function MedicalConfig.ComputeFinisherStandGoal(
	actorPos: Vector3,
	victim: Model,
	targetPartName: string,
	stopDist: number,
	isGun: boolean?
): (Vector3?, Vector3?)
	local headInst = victim:FindFirstChild("Head")
	local torsoInst = victim:FindFirstChild("UpperTorso") or victim:FindFirstChild("HumanoidRootPart")
	local headPart = if headInst and headInst:IsA("BasePart") and headInst:GetAttribute("LimbSevered") ~= true
		then headInst
		else nil
	local torsoPart = if torsoInst and torsoInst:IsA("BasePart") then torsoInst else nil
	if not headPart and not torsoPart then
		return nil, nil
	end

	local lookPoint: Vector3
	if targetPartName == "Head" and headPart then
		-- Target the anatomical Neck junction (between Head & UpperTorso) for crisp decapitations and head stomps
		lookPoint = if torsoPart then headPart.Position:Lerp(torsoPart.Position, 0.30) else headPart.Position
	elseif torsoPart then
		lookPoint = torsoPart.Position
	else
		lookPoint = (headPart :: BasePart).Position
	end

	-- Firearms stand cleanly along the direct approach line at GunStopDist facing the victim's head
	if isGun == true then
		local fromTarget = Vector3.new(actorPos.X - lookPoint.X, 0.0, actorPos.Z - lookPoint.Z)
		local radial = if fromTarget.Magnitude > 0.1 then fromTarget.Unit else Vector3.new(0, 0, 1)
		return Vector3.new(lookPoint.X + radial.X * stopDist, actorPos.Y, lookPoint.Z + radial.Z * stopDist), lookPoint
	end

	-- Melee & unarmed finishers walk all the way beside the victim's neck/chest perpendicular to the lying spine axis
	local sideDir: Vector3? = nil
	if headPart and torsoPart then
		local spineFlat = Vector3.new(headPart.Position.X - torsoPart.Position.X, 0.0, headPart.Position.Z - torsoPart.Position.Z)
		if spineFlat.Magnitude > 0.25 then
			local spineUnit = spineFlat.Unit
			local sideA = Vector3.new(-spineUnit.Z, 0.0, spineUnit.X)
			local sideB = -sideA
			local toActor = Vector3.new(actorPos.X - lookPoint.X, 0.0, actorPos.Z - lookPoint.Z)
			if toActor.Magnitude > 0.05 then
				sideDir = if toActor:Dot(sideA) >= toActor:Dot(sideB) then sideA else sideB
			else
				sideDir = sideA
			end
		end
	end

	if not sideDir then
		local fromTarget = Vector3.new(actorPos.X - lookPoint.X, 0.0, actorPos.Z - lookPoint.Z)
		sideDir = if fromTarget.Magnitude > 0.1 then fromTarget.Unit else Vector3.new(1, 0, 0)
	end

	local dir = sideDir :: Vector3
	local standPos = Vector3.new(lookPoint.X + dir.X * stopDist, actorPos.Y, lookPoint.Z + dir.Z * stopDist)
	return standPos, lookPoint
end

MedicalConfig.LimbReattach = table.freeze({
	DebrisLifetimeSec = 55.0,
	AutoStitchRadiusStuds = 8.0,
	PickupRangeStuds = 9.0,
	BeaconMaxRangeStuds = 36.0,
	AttachRangeStuds = 9.0,
	AttachHoldSec = 1.35,
	SelfAttachHoldSec = 1.65,
	MobileHoldSec = 0.40,
	ReattachHealthRatio = 0.35,
	ReattachMedicXp = 35,
})

MedicalConfig.ArmCombat = table.freeze({
	SwapThresholdRatio = 0.15,
	RestoreThresholdRatio = 0.25,
	OffHandStaminaMult = 1.12,
	HandSwapDurationSec = 0.42,
})

function MedicalConfig.IsValidItemId(value: unknown): boolean
	return typeof(value) == "string" and (MedicalConfig.Items :: { [string]: MedicalItemDef })[value] ~= nil
end

function MedicalConfig.GetItem(itemId: string): MedicalItemDef?
	return (MedicalConfig.Items :: { [string]: MedicalItemDef })[itemId]
end

return table.freeze(MedicalConfig)
