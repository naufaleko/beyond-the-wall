--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))

export type CharacterLoopAudioKind = "None" | "Revive" | "CarveMonster" | "Rob" | "Reattach"

local SwordAudioClient = {}

SwordAudioClient.SoundIds = SoundAssets.Ids

local ROLL = SoundAssets.RollOff
local METAL_MATERIALS: { [string]: boolean } = table.freeze({
	Metal = true,
	CorrodedMetal = true,
	DiamondPlate = true,
	Foil = true,
	Neon = true,
})
local WOOD_MATERIALS: { [string]: boolean } = table.freeze({
	Wood = true,
	WoodPlanks = true,
})

local AudioPool = require(script.AudioPool)
local CharacterLoopAudio = require(script.CharacterLoopAudio)

local clashCounter = 0
local fleshCounter = 0
local gunshotCounter = 0
local impactCounter = 0
local torsoHitCounter = 0
local limbHitCounter = 0
local victimHitCounter = 0
local lastVictimHitAt = -10.0
local dropLandCounter = 0

-- HEARTBEAT 03 96BPM runs at exactly 1.60 beats/sec in track TimePosition
local HEARTBEAT_BEATS_PER_SEC = 96.0 / 60.0

local heartbeatSound: Sound? = nil
local heartbeatVolume = 0.0
local heartbeatPlaybackSpeed = 0.96
local fallbackBeatPhase = 0.0
local staminaLowIntensity = 0.0
local staminaExhausted = false
local healthLowIntensity = 0.0
local healthLowIntensitySmoothed = 0.0
local healthCritical = false
local localAlive = true
local localDowned = false
local lastPhysStepAt = 0.0
local nextBreathAt = 0.0
local lastGaspAt = -10.0
local lastPulseBreathAt = -10.0
local lastLowWarnAt = -10.0

local function randRange(minVal: number, maxVal: number): number
	return minVal + math.random() * (maxVal - minVal)
end


SwordAudioClient.GetBus = AudioPool.GetBus
SwordAudioClient.PlaySpatialOnBus = AudioPool.PlaySpatialOnBus
SwordAudioClient.Preload = AudioPool.Preload
SwordAudioClient.PreloadWeaponBank = AudioPool.PreloadWeaponBank
SwordAudioClient.PreloadMonsterBank = AudioPool.PreloadMonsterBank

SwordAudioClient.GetCharacterAnchorPart = CharacterLoopAudio.GetCharacterAnchorPart
SwordAudioClient.GetCharacterAudioPosition = CharacterLoopAudio.GetCharacterAudioPosition
SwordAudioClient.StopCharacterActionAudio = CharacterLoopAudio.StopCharacterActionAudio
SwordAudioClient.PlayMedicalComplete = CharacterLoopAudio.PlayMedicalComplete
SwordAudioClient.StartCharacterMedicalAudio = CharacterLoopAudio.StartCharacterMedicalAudio
SwordAudioClient.SetCharacterLoopAction = CharacterLoopAudio.SetCharacterLoopAction

function SwordAudioClient.PlayEquip(pos: Vector3?)
	AudioPool.playOneShot(SwordAudioClient.SoundIds.SteelDraw, pos, 0.42, randRange(1.02, 1.10), 0.0, 1.8)
end

function SwordAudioClient.PlayGuardSwitch(pos: Vector3?)
	AudioPool.playOneShot(SwordAudioClient.SoundIds.SteelShift, pos, 0.16, randRange(1.36, 1.54), 0.0, 0.9)
end

function SwordAudioClient.PlaySwing(pos: Vector3, isHeavy: boolean, comboStep: number?)
	local step = comboStep or 1
	if isHeavy then
		AudioPool.playOneShot(SwordAudioClient.SoundIds.Swish, pos, 0.50, randRange(0.84, 0.92), 0.0, 1.4)
		AudioPool.playOneShot(SwordAudioClient.SoundIds.HeavyWhoosh, pos, 0.60, randRange(0.84, 0.94), 0.0, 1.4)
	elseif step >= 3 then
		AudioPool.playOneShot(SwordAudioClient.SoundIds.Swish, pos, 0.56, randRange(0.90, 0.98), 0.0, 1.2)
		AudioPool.playOneShot(SwordAudioClient.SoundIds.HeavyWhoosh, pos, 0.24, randRange(1.02, 1.12), 0.0, 1.2)
	else
		AudioPool.playOneShot(SwordAudioClient.SoundIds.Swish, pos, 0.46, randRange(1.04, 1.18), 0.0, 1.1)
		AudioPool.playOneShot(SwordAudioClient.SoundIds.HeavyWhoosh, pos, 0.14, randRange(1.02, 1.12), 0.0, 1.1)
	end
end

-- Metallic blade-on-blade clash on directional Duel Block
function SwordAudioClient.PlayBlockClash(pos: Vector3, isHeavy: boolean)
	clashCounter += 1
	local ids = SwordAudioClient.SoundIds
	local primaryId = if (clashCounter % 3) == 0
		then ids.MetalImpact
		elseif (clashCounter % 2) == 0 then ids.MetalHitA
		else ids.MetalHitB
	if isHeavy then
		AudioPool.playOneShot(primaryId, pos, 0.86, randRange(0.86, 0.96), 0.0, 1.8)
		AudioPool.playOneShot(ids.SteelDraw, pos, 0.38, randRange(1.18, 1.30), 0.04, 1.4)
		AudioPool.playOneShot(ids.ImpactLow, pos, 0.34, randRange(0.92, 1.04), 0.0, 0.45)
	else
		AudioPool.playOneShot(primaryId, pos, 0.72, randRange(0.98, 1.12), 0.0, 1.6)
		AudioPool.playOneShot(ids.SteelShift, pos, 0.26, randRange(1.15, 1.28), 0.0, 1.2)
		AudioPool.playOneShot(ids.ImpactLow, pos, 0.16, randRange(0.92, 1.04), 0.0, 0.45)
	end
end

-- Crisp glancing steel clang when an alert blade user auto-deflects Free-Flow slashes
function SwordAudioClient.PlayFreeFlowDeflect(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShot(ids.MetalHitA, pos, 0.74, randRange(1.14, 1.28), 0.0, 1.5)
	AudioPool.playOneShot(ids.SteelShift, pos, 0.32, randRange(1.22, 1.36), 0.0, 1.2)
end

-- High ringing steel-on-steel Parry clang
function SwordAudioClient.PlayParryClang(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShot(ids.MetalImpact, pos, 0.92, randRange(1.14, 1.24), 0.0, 2.0)
	AudioPool.playOneShot(ids.SteelDraw, pos, 0.56, randRange(1.26, 1.38), 0.02, 1.8)
	AudioPool.playOneShot(ids.MetalDuel, pos, 0.42, randRange(1.04, 1.14), 0.0, 1.8)
	AudioPool.playOneShot(ids.ImpactLow, pos, 0.30, randRange(0.92, 1.04), 0.0, 0.5)
end

local function resolveBodyHitZone(limbName: string?, isHeadshot: boolean?): "Head" | "Torso" | "Limb"
	if isHeadshot == true or limbName == "Head" then
		return "Head"
	end
	if
		limbName == nil
		or limbName == ""
		or limbName == "UpperTorso"
		or limbName == "LowerTorso"
		or limbName == "Torso"
		or limbName == "HumanoidRootPart"
	then
		return "Torso"
	end
	return "Limb"
end

-- Layer zone-specific skull, ribcage, or limb resonance over slash transient so melee hits telegraph body zone without HUD
function SwordAudioClient.PlayFleshHit(pos: Vector3, isHeavy: boolean, isCounterOrFinisher: boolean, limbName: string?)
	fleshCounter += 1
	local ids = SwordAudioClient.SoundIds
	local mod = fleshCounter % 4
	local slashId = if mod == 0
		then ids.FleshSlashA
		elseif mod == 1 then ids.FleshSlashB
		elseif mod == 2 then ids.FleshSlashC
		else ids.FleshSlashD
	local stabId = if (fleshCounter % 2) == 0 then ids.FleshStabA else ids.FleshStabB
	local boneId = if (fleshCounter % 2) == 0 then ids.SquishyBoneA else ids.SquishyBoneB
	local zone = resolveBodyHitZone(limbName, false)

	if isCounterOrFinisher then
		AudioPool.playOneShot(slashId, pos, 0.94, randRange(0.84, 0.94), 0.0, 1.5)
		AudioPool.playOneShot(stabId, pos, 0.64, randRange(0.86, 0.96), 0.0, 1.4)
		AudioPool.playOneShot(boneId, pos, 0.56, randRange(0.88, 1.00), 0.0, 1.4)
		AudioPool.playOneShot(ids.ImpactLow, pos, 0.44, randRange(0.88, 0.98), 0.0, 0.5)
	elseif isHeavy then
		AudioPool.playOneShot(slashId, pos, 0.88, randRange(0.86, 0.96), 0.0, 1.4)
		AudioPool.playOneShot(stabId, pos, 0.48, randRange(0.90, 1.02), 0.0, 1.3)
		AudioPool.playOneShot(ids.ImpactLow, pos, 0.30, randRange(0.90, 1.00), 0.0, 0.5)
	else
		AudioPool.playOneShot(slashId, pos, 0.82, randRange(0.96, 1.10), 0.0, 1.2)
	end

	if zone == "Head" then
		AudioPool.playOneShot(ids.BoneCrack, pos, if isHeavy then 0.58 else 0.44, randRange(0.92, 1.06), 0.0, 0.95)
		AudioPool.playOneShot(ids.SquishyBoneA, pos, 0.50, randRange(0.94, 1.06), 0.0, 1.0)
	elseif zone == "Limb" then
		local limbLayer = if (fleshCounter % 2) == 0 then ids.HitLimbMetalFlesh else ids.HitLimbNarrowA
		AudioPool.playOneShot(limbLayer, pos, if isHeavy then 0.54 else 0.42, randRange(1.02, 1.14), 0.03, 0.70)
		if isHeavy then
			AudioPool.playOneShot(ids.SquishyBoneB, pos, 0.42, randRange(1.04, 1.16), 0.0, 0.85)
		end
	else
		local torsoMod = fleshCounter % 3
		local torsoLayer = if torsoMod == 0
			then ids.HitTorsoRibcage
			elseif torsoMod == 1 then ids.HitTorsoGutA
			else ids.HitTorsoForceful
		AudioPool.playOneShot(torsoLayer, pos, if isHeavy then 0.58 else 0.44, randRange(0.90, 1.02), 0.03, 0.68)
	end
end

-- Deep plunging blade stab through torso (BladeImpale Hit 1)
function SwordAudioClient.PlayFleshStab(pos: Vector3, isHeavy: boolean?)
	fleshCounter += 1
	local ids = SwordAudioClient.SoundIds
	local stabId = if (fleshCounter % 2) == 0 then ids.FleshStabA else ids.FleshStabB
	local heavy = isHeavy ~= false
	AudioPool.playOneShot(stabId, pos, if heavy then 0.96 else 0.78, randRange(0.82, 0.94), 0.0, 1.5)
	AudioPool.playOneShot(ids.BodyImpact, pos, if heavy then 0.68 else 0.48, randRange(0.82, 0.94), 0.0, 1.3)
	if heavy then
		AudioPool.playOneShot(ids.SquishyBoneA, pos, 0.54, randRange(0.86, 0.98), 0.0, 1.3)
		AudioPool.playOneShot(ids.ImpactLow, pos, 0.36, randRange(0.88, 0.98), 0.0, 0.6)
	end
end

-- Boot plant kick + wet blade rip-out (BladeImpale Hit 2)
function SwordAudioClient.PlayBootPullout(pos: Vector3)
	fleshCounter += 1
	local ids = SwordAudioClient.SoundIds
	local bootId = if (fleshCounter % 2) == 0 then ids.BootKickA else ids.BootKickB
	AudioPool.playOneShot(bootId, pos, 0.92, randRange(0.86, 0.96), 0.0, 1.5)
	AudioPool.playOneShot(ids.FleshStabB, pos, 0.72, randRange(1.06, 1.18), 0.0, 1.3)
	AudioPool.playOneShot(ids.SteelDraw, pos, 0.46, randRange(1.16, 1.28), 0.02, 1.4)
end

-- Heavy neck decapitation / guillotine sever
function SwordAudioClient.PlayDecapSever(pos: Vector3)
	fleshCounter += 1
	local ids = SwordAudioClient.SoundIds
	local slashId = if (fleshCounter % 2) == 0 then ids.FleshSlashA else ids.FleshSlashD
	local boneId = if (fleshCounter % 2) == 0 then ids.SquishyBoneA else ids.SquishyBoneB
	AudioPool.playOneShot(slashId, pos, 0.98, randRange(0.76, 0.86), 0.0, 1.6)
	AudioPool.playOneShot(boneId, pos, 0.86, randRange(0.80, 0.92), 0.0, 1.6)
	AudioPool.playOneShot(ids.BoneCrack, pos, 0.62, randRange(0.82, 0.94), 0.0, 1.4)
	AudioPool.playOneShot(ids.BodyThudCrack, pos, 0.54, randRange(0.78, 0.88), 0.0, 1.3)
	AudioPool.playOneShot(ids.ImpactLow, pos, 0.36, randRange(0.86, 0.96), 0.0, 0.6)
end

-- Crisp limb sever (Triple Slash Hit 2 arm dismemberment)
function SwordAudioClient.PlayArmSever(pos: Vector3)
	fleshCounter += 1
	local ids = SwordAudioClient.SoundIds
	local slashId = if (fleshCounter % 2) == 0 then ids.FleshSlashB else ids.FleshSlashC
	AudioPool.playOneShot(slashId, pos, 0.90, randRange(0.92, 1.02), 0.0, 1.4)
	AudioPool.playOneShot(ids.SquishyBoneB, pos, 0.72, randRange(0.98, 1.10), 0.0, 1.4)
	AudioPool.playOneShot(ids.BodyImpact, pos, 0.48, randRange(0.94, 1.04), 0.0, 1.2)
end

-- Steel pommel smash to face/head (BladePommelCleave Hit 1)
function SwordAudioClient.PlayPommelBash(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShot(ids.BodyImpact, pos, 0.88, randRange(0.84, 0.96), 0.0, 1.3)
	AudioPool.playOneShot(ids.MetalHitA, pos, 0.44, randRange(0.68, 0.78), 0.0, 1.2)
	AudioPool.playOneShot(ids.BoneCrack, pos, 0.66, randRange(0.92, 1.04), 0.0, 1.3)
end

-- Leather boot head stomp (UnarmedDoubleStomp Hit 1 & Lethal Hit 2)
function SwordAudioClient.PlayStompImpact(pos: Vector3, isLethal: boolean)
	fleshCounter += 1
	local ids = SwordAudioClient.SoundIds
	local bootId = if (fleshCounter % 2) == 0 then ids.BootKickA else ids.BootKickB
	if isLethal then
		AudioPool.playOneShot(bootId, pos, 0.96, randRange(0.78, 0.88), 0.0, 1.5)
		AudioPool.playOneShot(ids.SquishyBoneA, pos, 0.84, randRange(0.82, 0.94), 0.0, 1.5)
		AudioPool.playOneShot(ids.BodyThudCrack, pos, 0.72, randRange(0.76, 0.86), 0.0, 1.4)
		AudioPool.playOneShot(ids.ImpactLow, pos, 0.36, randRange(0.86, 0.96), 0.0, 0.6)
	else
		AudioPool.playOneShot(bootId, pos, 0.84, randRange(0.90, 1.02), 0.0, 1.4)
		AudioPool.playOneShot(ids.BodyImpact, pos, 0.68, randRange(0.86, 0.96), 0.0, 1.3)
		AudioPool.playOneShot(ids.BoneCrack, pos, 0.48, randRange(0.96, 1.08), 0.0, 1.2)
	end
end

-- Explosive full-swing soccer punt kick launching ragdoll (UnarmedPuntKick)
function SwordAudioClient.PlayPuntKick(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShot(ids.BootKickA, pos, 0.98, randRange(0.76, 0.86), 0.0, 1.6)
	AudioPool.playOneShot(ids.BodyThudCrack, pos, 0.86, randRange(0.74, 0.84), 0.0, 1.5)
	AudioPool.playOneShot(ids.BodyImpact, pos, 0.74, randRange(0.78, 0.88), 0.0, 1.4)
	AudioPool.playOneShot(ids.BoneCrack, pos, 0.52, randRange(0.84, 0.94), 0.0, 1.3)
	AudioPool.playOneShot(ids.ImpactLow, pos, 0.36, randRange(0.86, 0.96), 0.0, 0.6)
end

-- Blunt heavy body impact without metallic or blade slice
function SwordAudioClient.PlayBodyImpact(pos: Vector3, isHeavy: boolean?)
	local ids = SwordAudioClient.SoundIds
	if isHeavy == false then
		AudioPool.playOneShot(ids.BodyImpact, pos, 0.64, randRange(0.92, 1.04), 0.0, 1.2)
	else
		AudioPool.playOneShot(ids.BodyThudCrack, pos, 0.84, randRange(0.80, 0.90), 0.0, 1.4)
		AudioPool.playOneShot(ids.BodyImpact, pos, 0.72, randRange(0.76, 0.86), 0.0, 1.3)
		AudioPool.playOneShot(ids.ImpactLow, pos, 0.36, randRange(0.86, 0.96), 0.0, 0.6)
	end
end

-- Heavy resonant metallic shatter on 0% Stamina Shield Break
function SwordAudioClient.PlayShieldBreak(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShot(ids.ShieldBreakMetal, pos, 0.88, randRange(0.66, 0.74), 0.0, 2.2)
	AudioPool.playOneShot(ids.MetalImpact, pos, 0.78, randRange(0.58, 0.66), 0.0, 2.2)
	AudioPool.playOneShot(ids.ImpactLow, pos, 0.60, randRange(0.86, 0.96), 0.0, 0.9)
end

function SwordAudioClient.PlayDodgeWhoosh(pos: Vector3, stage: number?)
	if stage == 2 then
		AudioPool.playOneShot(SwordAudioClient.SoundIds.HeavyWhoosh, pos, 0.56, randRange(0.92, 1.04), 0.0, 1.2)
		AudioPool.playOneShot(SwordAudioClient.SoundIds.Swish, pos, 0.38, randRange(1.18, 1.32), 0.0, 1.0)
	else
		AudioPool.playOneShot(SwordAudioClient.SoundIds.HeavyWhoosh, pos, 0.28, randRange(1.24, 1.38), 0.0, 1.0)
	end
end

function SwordAudioClient.PlayLowStaminaWarning()
	if localDowned or not localAlive then
		return
	end
	local now = os.clock()
	if (now - lastLowWarnAt) < 3.5 then
		return
	end
	lastLowWarnAt = now
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.BreathExhale, "SG_Vitals", nil, 0.28, randRange(0.96, 1.06), 0.0, 1.4, nil)
end

function SwordAudioClient.PlayExhaustGasp()
	if localDowned or not localAlive then
		return
	end
	local now = os.clock()
	if (now - lastGaspAt) < 1.0 then
		return
	end
	lastGaspAt = now
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.BreathGasp, "SG_Vitals", nil, 0.62, randRange(0.92, 1.02), 0.0, 2.0, nil)
end

function SwordAudioClient.PlayTiredBreathPulse()
	if localDowned or not localAlive then
		return
	end
	local now = os.clock()
	if (now - lastPulseBreathAt) < 0.48 then
		return
	end
	lastPulseBreathAt = now
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.BreathExhale, "SG_Vitals", nil, 0.44, randRange(1.04, 1.16), 0.0, 1.4, nil)
end

local function stepPhysiologicalAudio(dt: number)
	local safeDt = math.min(math.max(dt, 0.0), 0.1)
	local activeVitalAudio = localAlive and not localDowned
	local healthRate = if healthLowIntensity > healthLowIntensitySmoothed then 5.5 else 3.2
	healthLowIntensitySmoothed += (healthLowIntensity - healthLowIntensitySmoothed)
		* (1.0 - math.exp(-healthRate * safeDt))
	local combinedIntensity = if activeVitalAudio
		then math.max(staminaLowIntensity, healthLowIntensitySmoothed)
		else 0.0
	local combinedCritical = activeVitalAudio and (staminaExhausted or healthCritical)
	local activeIntensity = if combinedCritical then 1.0 else math.clamp(combinedIntensity, 0.0, 1.0)

	local targetVol = if not activeVitalAudio
		then 0.0
		elseif combinedCritical then 0.74
		elseif activeIntensity > 0.02 then (0.14 + 0.44 * activeIntensity)
		else 0.0
	local rate = if targetVol > heartbeatVolume then 6.0 elseif not activeVitalAudio then 14.0 else 4.2
	heartbeatVolume += (targetVol - heartbeatVolume) * (1.0 - math.exp(-rate * safeDt))
	local healthPlaybackSpeed = 0.94 + 0.78 * healthLowIntensitySmoothed
	heartbeatPlaybackSpeed = if healthCritical
		then healthPlaybackSpeed
		elseif staminaExhausted then 1.24
		elseif healthLowIntensitySmoothed > 0.02 then healthPlaybackSpeed
		else (0.94 + 0.22 * activeIntensity)
	fallbackBeatPhase = (fallbackBeatPhase + safeDt * HEARTBEAT_BEATS_PER_SEC * heartbeatPlaybackSpeed) % 1.0

	local now = os.clock()
	if heartbeatVolume > 0.008 then
		local s = AudioPool.ensureHeartbeatSound()
		heartbeatSound = s
		s.Volume = heartbeatVolume
		s.PlaybackSpeed = heartbeatPlaybackSpeed
		if not s.IsPlaying then
			s:Play()
		end
	elseif heartbeatSound then
		heartbeatVolume = 0.0
		heartbeatSound.Volume = 0.0
		if heartbeatSound.IsPlaying then
			heartbeatSound:Stop()
		end
	end

	-- Downed state silences breathing and heartbeat loops
	if activeVitalAudio and not staminaExhausted and (staminaLowIntensity >= 0.25 or healthCritical) and now >= nextBreathAt then
		nextBreathAt = now + randRange(1.8, 2.5)
		local breathIntensity = math.max(staminaLowIntensity, if healthCritical then 0.65 else 0.0)
		AudioPool.playOneShotOnBus(
			SwordAudioClient.SoundIds.BreathExhale,
			"SG_Vitals",
			nil,
			0.18 + 0.18 * breathIntensity,
			randRange(0.92, 1.02),
			0.0,
			1.5,
			nil
		)
	end
end

local function stepIfDue(dt: number, forceImmediate: boolean)
	local now = os.clock()
	if not forceImmediate and (now - lastPhysStepAt) < 0.004 then
		return
	end
	lastPhysStepAt = now
	stepPhysiologicalAudio(dt)
end

-- Audio-locked lub-dub throb (0..1) derived directly from HeartbeatLoop.TimePosition so screen pulses never drift
function SwordAudioClient.GetHeartbeatThrob(): number
	local phase = fallbackBeatPhase
	local s = heartbeatSound
	if s and s.IsPlaying and s.TimeLength > 0.1 then
		phase = (s.TimePosition * HEARTBEAT_BEATS_PER_SEC) % 1.0
	end
	local lub = math.exp(-((phase - 0.08) / 0.065) ^ 2)
	local dub = 0.65 * math.exp(-((phase - 0.28) / 0.075) ^ 2)
	return math.clamp(lub + dub, 0.0, 1.0)
end

function SwordAudioClient.SetLowStaminaState(dt: number, lowIntensity: number, isExhausted: boolean, isAlive: boolean)
	localAlive = isAlive
	if not isAlive then
		staminaLowIntensity = 0.0
		staminaExhausted = false
		healthLowIntensity = 0.0
		healthCritical = false
		stepIfDue(dt, true)
		return
	end
	staminaLowIntensity = math.clamp(lowIntensity, 0.0, 1.0)
	staminaExhausted = isExhausted
	stepIfDue(dt, false)
end

function SwordAudioClient.SetLowHealthState(
	dt: number,
	lowIntensity: number,
	isCritical: boolean,
	isAlive: boolean,
	isDowned: boolean?
)
	local wasDowned = localDowned
	localAlive = isAlive
	localDowned = isDowned == true
	if not isAlive then
		staminaLowIntensity = 0.0
		staminaExhausted = false
		healthLowIntensity = 0.0
		healthLowIntensitySmoothed = 0.0
		healthCritical = false
		stepIfDue(dt, true)
		return
	end
	healthLowIntensity = math.clamp(lowIntensity, 0.0, 1.0)
	healthCritical = isCritical
	stepIfDue(dt, wasDowned ~= localDowned)
end

function SwordAudioClient.UpdateLowEnergyAudio(dt: number, lowIntensity: number, isExhausted: boolean)
	SwordAudioClient.SetLowStaminaState(dt, lowIntensity, isExhausted, true)
end

function SwordAudioClient.StopLowEnergyAudio()
	staminaLowIntensity = 0.0
	staminaExhausted = false
	healthLowIntensity = 0.0
	healthLowIntensitySmoothed = 0.0
	healthCritical = false
	heartbeatVolume = 0.0
	if heartbeatSound then
		heartbeatSound:Stop()
		heartbeatSound:Destroy()
		heartbeatSound = nil
	end
end

-- Fixed pitches keep scan, threat ping, and loot ping in tune with each other
function SwordAudioClient.PlayMonsterFocusScan()
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.FocusPing, "SG_UI", nil, 0.50, 0.84, 0.0, 1.5, nil)
	AudioPool.playOneShotOnBus(ids.FocusScanSwell, "SG_UI", nil, 0.35, 1.0, 0.0, 1.3, nil)
	AudioPool.playOneShotOnBus(ids.MonsterFocusWhoosh, "SG_UI", nil, 0.16, randRange(1.06, 1.14), 0.0, 0.75, nil)
end

function SwordAudioClient.PlayFocusDetectPing(isThreat: boolean)
	local ids = SwordAudioClient.SoundIds
	if isThreat then
		AudioPool.playOneShotOnBus(ids.FocusPing, "SG_UI", nil, 0.36, 1.0, 0.0, 0.55, nil)
	else
		AudioPool.playOneShotOnBus(ids.FocusPing, "SG_UI", nil, 0.24, 1.18, 0.0, 0.40, nil)
	end
end

function SwordAudioClient.PlayMonsterDodgeFlash(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	-- Seek directly to 0.96s sonar burst peak so the 0.25s dodge window gets an instant warning ping
	AudioPool.playOneShotOnBus(ids.MonsterDodgeFlash, "SG_Monsters", pos, 0.52, randRange(1.22, 1.32), 0.96, 0.55, ROLL.MonsterMedium)
	AudioPool.playOneShotOnBus(ids.SteelShift, "SG_Monsters", pos, 0.22, randRange(1.48, 1.60), 0.0, 0.45, ROLL.MonsterMedium)
end

function SwordAudioClient.PlayPerfectDodge()
	local ids = SwordAudioClient.SoundIds
	-- Seek WeaponArmClunk directly to its 2.16s lock transient so Perfect Dodge fires with zero dead air
	AudioPool.playOneShotOnBus(ids.MonsterPerfectDodge, "SG_UI", nil, 0.46, randRange(1.24, 1.36), 0.0, 0.65, nil)
	AudioPool.playOneShotOnBus(ids.MonsterWeaponArmClunk, "SG_UI", nil, 0.76, randRange(1.18, 1.28), 2.16, 0.55, nil)
	AudioPool.playOneShotOnBus(ids.MonsterFocusScan, "SG_UI", nil, 0.32, randRange(1.34, 1.44), 0.06, 0.50, nil)
end

function SwordAudioClient.PlayMonsterDeflect(pos: Vector3, weaponId: string?)
	local ids = SwordAudioClient.SoundIds
	if weaponId == "BlockSMG" or weaponId == "BlockPistol" then
		local pingId = if (impactCounter % 2) == 0 then ids.BulletMetalPingA else ids.BulletMetalPingB
		local vol = if weaponId == "BlockSMG" then 0.22 else 0.28
		AudioPool.playOneShotOnBus(pingId, "SG_Monsters", pos, vol, randRange(1.12, 1.26), 0.0, 0.30, ROLL.MonsterMedium)
		return
	end
	AudioPool.playOneShotOnBus(ids.MonsterDeflect, "SG_Monsters", pos, 0.54, randRange(0.92, 1.04), 0.0, 1.35, ROLL.MonsterMedium)
	AudioPool.playOneShotOnBus(ids.MetalHitB, "SG_Monsters", pos, 0.28, randRange(0.76, 0.88), 0.0, 1.1, ROLL.MonsterMedium)
end

-- Each species has its own recordings, so the clip sets the character and pitch moves only slightly
local MONSTER_VOICE: { [string]: { Volume: number, Roll: SoundAssets.RollOffPreset } } = table.freeze({
	StalkerHound = { Volume = 0.72, Roll = ROLL.MonsterMedium },
	NocturnalAlphaHound = { Volume = 0.82, Roll = ROLL.MonsterMedium },
	RukoLurker = { Volume = 0.70, Roll = ROLL.MonsterMedium },
	ArmoredBehemoth = { Volume = 0.95, Roll = ROLL.MonsterHeavy },
	CiliwungCrawler = { Volume = 0.80, Roll = ROLL.MonsterMedium },
	WendigoWalker = { Volume = 0.85, Roll = ROLL.MonsterHeavy },
	CinderGoliath = { Volume = 1.10, Roll = ROLL.MonsterHeavy },
})
local HURT_GAP_SEC = 0.9
local lastHurtAt: { [string]: number } = {}

-- event: Roar, Attack, Charge, Spit, Strike, Hurt, Death, Idle or Step
function SwordAudioClient.GetMonsterSound(speciesId: string?, event: string): (string, string)
	local species = if speciesId and MONSTER_VOICE[speciesId] then speciesId else "StalkerHound"
	return (SoundAssets.Ids :: any)[species .. event], species
end

local function playMonsterVoice(
	pos: Vector3,
	speciesId: string?,
	event: string,
	scale: number,
	lifetime: number,
	follow: BasePart?
)
	local soundId, species = SwordAudioClient.GetMonsterSound(speciesId, event)
	if not soundId then
		return
	end
	local voice = MONSTER_VOICE[species]
	AudioPool.playOneShotOnBus(soundId, "SG_Monsters", pos, voice.Volume * scale, randRange(0.95, 1.05), 0.0, lifetime, voice.Roll, follow)
end

-- Fast weapons land many hits a second; a cry on each one would stack into noise
local function playMonsterHurt(pos: Vector3, speciesId: string?)
	local key = speciesId or ""
	local now = os.clock()
	if now - (lastHurtAt[key] or -10.0) < HURT_GAP_SEC then
		return
	end
	lastHurtAt[key] = now
	playMonsterVoice(pos, speciesId, "Hurt", 0.85, 1.1)
end

function SwordAudioClient.PlayMonsterIdle(pos: Vector3, speciesId: string?)
	playMonsterVoice(pos, speciesId, "Idle", 0.75, 2.8)
end

function SwordAudioClient.PlayMonsterBodyHit(pos: Vector3, weaponId: string?, speciesId: string?)
	local ids = SwordAudioClient.SoundIds
	playMonsterHurt(pos, speciesId)
	if weaponId == "BlockSMG" then
		local tapId = if (impactCounter % 2) == 0 then ids.BulletClothTapB else ids.BulletClothTapC
		AudioPool.playOneShotOnBus(tapId, "SG_Monsters", pos, 0.24, randRange(1.04, 1.16), 0.0, 0.16, ROLL.CombatClose)
		return
	elseif weaponId == "BlockPistol" then
		AudioPool.playOneShotOnBus(ids.BulletClothTapA, "SG_Monsters", pos, 0.26, randRange(0.98, 1.08), 0.0, 0.16, ROLL.CombatClose)
		AudioPool.playOneShotOnBus(ids.BulletVestCoat, "SG_Monsters", pos, 0.24, randRange(1.18, 1.28), 0.0, 0.22, ROLL.CombatClose)
		return
	end
	AudioPool.playOneShotOnBus(ids.MonsterBodyHit, "SG_Monsters", pos, 0.48, randRange(0.84, 0.96), 0.0, 1.0, ROLL.CombatClose)
	AudioPool.playOneShotOnBus(ids.BulletHitDirtStoneA, "SG_Monsters", pos, 0.30, randRange(0.88, 1.00), 0.0, 0.6, ROLL.CombatClose)
end

function SwordAudioClient.PlayMonsterPartTear(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MonsterPartTear, "SG_Monsters", pos, 0.56, randRange(0.92, 1.02), 0.0, 1.9, ROLL.MonsterHeavy)
	AudioPool.playOneShotOnBus(ids.MonsterPartTearHeavy, "SG_Monsters", pos, 0.38, randRange(0.86, 0.96), 0.0, 1.6, ROLL.MonsterHeavy)
	AudioPool.playOneShotOnBus(ids.BoneCrack, "SG_Monsters", pos, 0.32, randRange(0.82, 0.92), 0.0, 1.2, ROLL.MonsterMedium)
end

function SwordAudioClient.PlayMonsterWeakpointCrit(pos: Vector3, speciesId: string?)
	local ids = SwordAudioClient.SoundIds
	playMonsterHurt(pos, speciesId)
	AudioPool.playOneShotOnBus(ids.MonsterWeakpointCrit, "SG_Monsters", pos, 0.54, randRange(0.88, 0.98), 0.28, 1.25, ROLL.MonsterMedium)
	AudioPool.playOneShotOnBus(ids.MonsterDeflect, "SG_Monsters", pos, 0.32, randRange(1.24, 1.38), 0.0, 1.1, ROLL.MonsterMedium)
end

function SwordAudioClient.PlayMonsterAcidDetonate(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MonsterAcidDetonate, "SG_Monsters", pos, 0.56, randRange(0.84, 0.94), 0.11, 1.75, ROLL.MonsterHeavy)
	AudioPool.playOneShotOnBus(ids.SquishyBoneA, "SG_Monsters", pos, 0.42, randRange(0.78, 0.88), 0.0, 1.35, ROLL.MonsterHeavy)
	AudioPool.playOneShotOnBus(ids.BehemothGroundSlam, "SG_Monsters", pos, 0.38, randRange(0.86, 0.96), 0.06, 1.55, ROLL.MonsterHeavy)
end

function SwordAudioClient.PlayMonsterAcidSpit(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MonsterAcidSpit, "SG_Monsters", pos, 0.56, randRange(0.98, 1.10), 0.28, 1.05, ROLL.MonsterMedium)
end

function SwordAudioClient.PlayMonsterAcidSplash(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MonsterAcidSplash, "SG_Monsters", pos, 0.54, randRange(0.90, 1.02), 0.11, 1.30, ROLL.MonsterMedium)
	AudioPool.playOneShotOnBus(ids.SquishyBoneB, "SG_Monsters", pos, 0.30, randRange(1.08, 1.20), 0.0, 0.95, ROLL.MonsterMedium)
end

function SwordAudioClient.PlayMonsterLegCripple(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MonsterLegCripple, "SG_Monsters", pos, 0.56, randRange(0.70, 0.80), 0.0, 1.4, ROLL.MonsterMedium)
	AudioPool.playOneShotOnBus(ids.SquishyBoneB, "SG_Monsters", pos, 0.42, randRange(0.76, 0.86), 0.0, 1.4, ROLL.MonsterMedium)
	AudioPool.playOneShotOnBus(ids.BehemothGroundSlam, "SG_Monsters", pos, 0.36, randRange(0.84, 0.94), 0.06, 1.6, ROLL.MonsterMedium)
end

-- The voice follows the head, because monsters start running while they still roar
function SwordAudioClient.PlayMonsterAggro(pos: Vector3, speciesId: string?, model: Model?)
	local head = if model then model:FindFirstChild("HeadPivot") or model:FindFirstChild("Head") else nil
	-- Long enough for the 3.2 s Alpha howl at its lowest pitch
	playMonsterVoice(pos, speciesId, "Roar", 1.0, 3.7, if head and head:IsA("BasePart") then head else nil)
end

function SwordAudioClient.PlayMonsterSonar(pos: Vector3, speciesId: string?, follow: BasePart?)
	playMonsterVoice(pos, speciesId, "Sonar", 1.0, 2.2, follow)
end

function SwordAudioClient.PlayMonsterRoll(pos: Vector3, speciesId: string?, follow: BasePart?)
	playMonsterVoice(pos, speciesId, "Roll", 1.0, 2.6, follow)
end

function SwordAudioClient.PlayMonsterCrash(pos: Vector3, speciesId: string?, follow: BasePart?)
	playMonsterVoice(pos, speciesId, "Crash", 1.15, 2.9, follow)
end

function SwordAudioClient.PlayMonsterTelegraph(pos: Vector3, attackKind: string?, speciesId: string?)
	if attackKind == "Spit" then
		playMonsterVoice(pos, speciesId, "Spit", 0.95, 1.7)
	elseif attackKind == "Stomp" then
		-- Both hoof hits are in the clip
		playMonsterVoice(pos, speciesId, "Spit", 1.1, 2.7)
	elseif attackKind == "Scream" then
		-- The clip breathes in for the whole wind-up, then screams
		playMonsterVoice(pos, speciesId, "Spit", 1.15, 2.4)
	elseif attackKind == "Charge" then
		playMonsterVoice(pos, speciesId, "Charge", 1.0, 2.1)
	else
		playMonsterVoice(pos, speciesId, "Attack", 1.0, 1.6)
	end
end

function SwordAudioClient.PlayMonsterAttackImpact(pos: Vector3, impactKind: string, speciesId: string?)
	local ids = SwordAudioClient.SoundIds
	playMonsterVoice(pos, speciesId, "Strike", 1.0, 1.4)
	if impactKind == "GroundSlam" then
		AudioPool.playOneShotOnBus(ids.BehemothGroundSlam, "SG_Monsters", pos, 0.62, randRange(0.84, 0.94), 0.0, 2.15, ROLL.MonsterHeavy)
	elseif impactKind == "HornImpact" then
		AudioPool.playOneShotOnBus(ids.BodyThudHeavy, "SG_Monsters", pos, 0.40, randRange(0.82, 0.90), 0.0, 1.2, ROLL.MonsterMedium)
	end
end

function SwordAudioClient.PlayMonsterDeath(pos: Vector3, speciesId: string?)
	playMonsterVoice(pos, speciesId, "Death", 1.0, 3.1)
end

function SwordAudioClient.PlayMonsterCarve(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MonsterCarve, "SG_Monsters", pos, 0.52, randRange(0.90, 1.02), 0.0, 1.4, ROLL.FoleyClose)
	AudioPool.playDelayedOnBus(0.06, ids.HoundBiteSnap, "SG_Monsters", pos, 0.34, randRange(0.82, 0.94), 0.8, ROLL.FoleyClose, 0.0)
end

-- Gain-match alternating A/B variants and layer 240-stud outdoor tail across all 5 firearms
function SwordAudioClient.PlayGunFire(weaponId: string, pos: Vector3?)
	gunshotCounter += 1
	local ids = SwordAudioClient.SoundIds
	local even = (gunshotCounter % 2) == 0
	if weaponId == "HeavySniper" then
		local concussId = if even then ids.ShotgunConcussSubA else ids.ShotgunConcussSubB
		AudioPool.playOneShotOnBus(ids.SniperFire, "SG_Weapons", pos, 1.0, randRange(0.90, 0.96), 0.0, 2.6, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.RifleCrack, "SG_Weapons", pos, 0.44, randRange(0.86, 0.94), 0.0, 1.0, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(concussId, "SG_Weapons", pos, 0.60, randRange(0.72, 0.78), 0.03, 0.75, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.ImpactLow, "SG_Weapons", pos, 0.52, randRange(0.86, 0.94), 0.0, 0.8, ROLL.Gunfire)
		AudioPool.playDelayedOnBus(0.04, ids.GunOutdoorTail, "SG_Weapons", pos, 0.44, randRange(0.76, 0.84), 2.2, ROLL.Gunfire, 0.0)
	elseif weaponId == "FrontierRifle" then
		AudioPool.playOneShotOnBus(ids.RifleFire, "SG_Weapons", pos, 0.94, randRange(0.96, 1.04), 0.0, 2.0, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.RifleCrack, "SG_Weapons", pos, 0.34, randRange(0.96, 1.04), 0.0, 0.9, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.ImpactLow, "SG_Weapons", pos, 0.26, randRange(0.92, 1.02), 0.0, 0.5, ROLL.Gunfire)
		AudioPool.playDelayedOnBus(0.04, ids.GunOutdoorTail, "SG_Weapons", pos, 0.28, randRange(0.88, 0.96), 1.6, ROLL.Gunfire, 0.0)
	elseif weaponId == "BlockShotgun" then
		local heavyId = if even then ids.ShotgunFireHeavyA else ids.ShotgunFireHeavyB
		local heavyVol = if even then 0.84 else 0.96
		AudioPool.playOneShotOnBus(ids.ShotgunFireCore, "SG_Weapons", pos, 0.92, randRange(0.96, 1.04), 0.0, 0.45, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(heavyId, "SG_Weapons", pos, heavyVol, randRange(0.86, 0.94), 0.0, 2.2, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.ImpactLow, "SG_Weapons", pos, 0.42, randRange(0.88, 0.96), 0.0, 0.7, ROLL.Gunfire)
		AudioPool.playDelayedOnBus(0.05, ids.GunOutdoorTail, "SG_Weapons", pos, 0.26, randRange(0.90, 0.98), 1.5, ROLL.Gunfire, 0.0)
	elseif weaponId == "BlockSMG" then
		local smgId = if even then ids.SMGFireA else ids.SMGFireB
		local smgVol = if even then 0.58 else 0.86
		AudioPool.playOneShotOnBus(smgId, "SG_Weapons", pos, smgVol, randRange(1.00, 1.08), 0.0, 0.90, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.GunOutdoorTail, "SG_Weapons", pos, 0.14, randRange(1.08, 1.18), 0.0, 0.85, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.GunMechSnap, "SG_Weapons", pos, 0.30, randRange(1.14, 1.26), 0.0, 0.42, ROLL.FoleyClose)
	else
		local pistolId = if even then ids.PistolFireA else ids.PistolFireB
		local pistolVol = if even then 0.82 else 0.94
		AudioPool.playOneShotOnBus(pistolId, "SG_Weapons", pos, pistolVol, randRange(0.96, 1.04), 0.0, 1.85, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.ImpactLow, "SG_Weapons", pos, 0.16, randRange(0.96, 1.06), 0.0, 0.35, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.GunOutdoorTail, "SG_Weapons", pos, 0.16, randRange(0.98, 1.08), 0.0, 1.15, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.GunMechSnap, "SG_Weapons", pos, 0.32, randRange(1.02, 1.12), 0.0, 0.50, ROLL.FoleyClose)
	end
end

function SwordAudioClient.PlayGunExecFinisher(pos: Vector3?, weaponId: string?)
	local ids = SwordAudioClient.SoundIds
	if weaponId == "BlockShotgun" then
		AudioPool.playOneShotOnBus(ids.ShotgunFireCore, "SG_Weapons", pos, 1.0, randRange(0.92, 0.98), 0.0, 0.5, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.FinisherGunExec, "SG_Weapons", pos, 0.96, randRange(0.82, 0.90), 0.0, 2.4, ROLL.Gunfire)
	elseif weaponId == "BlockSMG" then
		AudioPool.playOneShotOnBus(ids.SMGFireA, "SG_Weapons", pos, 0.78, randRange(0.92, 0.98), 0.0, 1.4, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.FinisherGunExec, "SG_Weapons", pos, 0.68, randRange(0.94, 1.02), 0.0, 2.0, ROLL.Gunfire)
	elseif weaponId == "HeavySniper" then
		AudioPool.playOneShotOnBus(ids.SniperFire, "SG_Weapons", pos, 0.96, randRange(0.90, 0.96), 0.0, 2.4, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.FinisherGunExec, "SG_Weapons", pos, 0.80, randRange(0.86, 0.94), 0.0, 2.2, ROLL.Gunfire)
	elseif weaponId == "FrontierRifle" then
		AudioPool.playOneShotOnBus(ids.RifleFire, "SG_Weapons", pos, 0.94, randRange(0.92, 0.98), 0.0, 2.0, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.FinisherGunExec, "SG_Weapons", pos, 0.76, randRange(0.88, 0.96), 0.0, 2.2, ROLL.Gunfire)
	else
		AudioPool.playOneShotOnBus(ids.PistolFireA, "SG_Weapons", pos, 0.92, randRange(0.90, 0.96), 0.0, 2.0, ROLL.Gunfire)
		AudioPool.playOneShotOnBus(ids.FinisherGunExec, "SG_Weapons", pos, 0.74, randRange(0.90, 0.98), 0.0, 2.2, ROLL.Gunfire)
	end
	AudioPool.playOneShotOnBus(ids.ImpactLow, "SG_Weapons", pos, 0.40, randRange(0.88, 0.96), 0.0, 0.6, ROLL.Gunfire)
	AudioPool.playDelayedOnBus(0.04, ids.GunOutdoorTail, "SG_Weapons", pos, 0.30, randRange(0.86, 0.94), 1.8, ROLL.Gunfire, 0.0)
	AudioPool.playDelayedOnBus(0.02, ids.SquishyBoneA, "SG_Weapons", pos, 0.68, randRange(0.86, 0.96), 1.2, ROLL.CombatClose, 0.0)
end

function SwordAudioClient.PlayGunDryFire(pos: Vector3?)
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.GunDryFire, "SG_Weapons", pos, 0.62, randRange(0.98, 1.06), 0.0, 0.5, ROLL.FoleyClose)
end

function SwordAudioClient.PlayGunEquip(pos: Vector3?)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.GunEquip, "SG_Weapons", pos, 0.40, randRange(1.06, 1.16), 0.0, 0.55, ROLL.FoleyClose)
	AudioPool.playDelayedOnBus(0.08, ids.GunLatchClick, "SG_Weapons", pos, 0.28, randRange(1.18, 1.28), 0.45, ROLL.FoleyClose, 0.0)
end

function SwordAudioClient.PlayGunMagOut(pos: Vector3?)
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.GunMagOut, "SG_Weapons", pos, 0.62, randRange(0.98, 1.06), 0.12, 0.55, ROLL.FoleyClose)
end

function SwordAudioClient.PlayGunMagIn(pos: Vector3?, weaponId: string?)
	local ids = SwordAudioClient.SoundIds
	if weaponId == "BlockSMG" then
		AudioPool.playOneShotOnBus(ids.GunMagSlap, "SG_Weapons", pos, 0.62, randRange(0.96, 1.04), 0.0, 0.45, ROLL.FoleyClose)
		AudioPool.playDelayedOnBus(0.02, ids.GunMagIn, "SG_Weapons", pos, 0.44, randRange(0.92, 1.00), 0.45, ROLL.FoleyClose, 0.0)
	else
		AudioPool.playOneShotOnBus(ids.GunMagIn, "SG_Weapons", pos, 0.60, randRange(0.98, 1.06), 0.0, 0.48, ROLL.FoleyClose)
	end
end

function SwordAudioClient.PlayGunShellInsert(pos: Vector3?)
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.GunShellInsert, "SG_Weapons", pos, 0.56, randRange(0.96, 1.06), 0.0, 0.65, ROLL.FoleyClose)
end

function SwordAudioClient.PlayGunSlideRack(pos: Vector3?, isBoltSlap: boolean?)
	local ids = SwordAudioClient.SoundIds
	if isBoltSlap then
		AudioPool.playOneShotOnBus(ids.GunBoltSlap, "SG_Weapons", pos, 0.62, randRange(0.96, 1.04), 0.0, 0.6, ROLL.FoleyClose)
		AudioPool.playDelayedOnBus(0.02, ids.GunLatchClick, "SG_Weapons", pos, 0.36, randRange(1.10, 1.20), 0.45, ROLL.FoleyClose, 0.0)
	else
		AudioPool.playOneShotOnBus(ids.GunSlideRack, "SG_Weapons", pos, 0.56, randRange(0.98, 1.06), 0.0, 0.35, ROLL.FoleyClose)
		AudioPool.playDelayedOnBus(0.10, ids.GunBoltSlap, "SG_Weapons", pos, 0.46, randRange(1.06, 1.14), 0.55, ROLL.FoleyClose, 0.0)
	end
end

function SwordAudioClient.PlayShotgunPumpBack(pos: Vector3?)
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.ShotgunPumpBack, "SG_Weapons", pos, 0.64, randRange(0.96, 1.04), 0.0, 0.4, ROLL.FoleyClose)
end

function SwordAudioClient.PlayShotgunPumpForward(pos: Vector3?)
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.ShotgunPumpForward, "SG_Weapons", pos, 0.66, randRange(0.96, 1.04), 0.0, 0.4, ROLL.FoleyClose)
end

function SwordAudioClient.PlaySniperBoltOpen(pos: Vector3?)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.GunLatchClick, "SG_Weapons", pos, 0.44, randRange(0.92, 1.00), 0.0, 0.35, ROLL.FoleyClose)
	AudioPool.playDelayedOnBus(0.05, ids.GunSlideRack, "SG_Weapons", pos, 0.64, randRange(0.80, 0.88), 0.42, ROLL.FoleyClose, 0.0)
end

function SwordAudioClient.PlaySniperBoltClose(pos: Vector3?)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.ShotgunPumpForward, "SG_Weapons", pos, 0.62, randRange(1.04, 1.12), 0.0, 0.38, ROLL.FoleyClose)
	AudioPool.playDelayedOnBus(0.06, ids.GunBoltSlap, "SG_Weapons", pos, 0.56, randRange(0.84, 0.92), 0.48, ROLL.FoleyClose, 0.0)
end

function SwordAudioClient.PlayScopeZoom(entering: boolean)
	local ids = SwordAudioClient.SoundIds
	local pitch = if entering then randRange(1.26, 1.34) else randRange(1.04, 1.12)
	AudioPool.playOneShotOnBus(ids.GunLatchClick, "SG_UI", nil, 0.22, pitch, 0.0, 0.25, nil)
end

function SwordAudioClient.PlayTacticalTopUp(pos: Vector3?)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.GunTacticalTopUp, "SG_UI", nil, 0.68, randRange(1.10, 1.18), 0.52, 0.45, nil)
	AudioPool.playOneShotOnBus(ids.GunMagSlap, "SG_UI", nil, 0.44, randRange(1.12, 1.22), 0.0, 0.35, nil)
	if pos then
		AudioPool.playDelayedOnBus(0.04, ids.GunLatchClick, "SG_Weapons", pos, 0.34, randRange(1.24, 1.34), 0.45, ROLL.FoleyClose, 0.0)
	end
end

function SwordAudioClient.PlayShellCasingDrop(pos: Vector3?, isShotgunHull: boolean?)
	if isShotgunHull then
		AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.GunShellInsert, "SG_Weapons", pos, 0.22, randRange(1.24, 1.36), 0.0, 0.45, ROLL.FoleyClose)
	else
		AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.ShellCasingDrop, "SG_Weapons", pos, 0.26, randRange(0.98, 1.12), 0.0, 0.9, ROLL.FoleyClose)
	end
end

type ImpactClipSpec = {
	Id: string,
	Seek: number,
	Dur: number,
}

local SHOTGUN_TORSO_CLIPS: { ImpactClipSpec } = table.freeze({
	table.freeze({ Id = SoundAssets.Ids.HitTorsoRibcage, Seek = 0.03, Dur = 0.48 }),
	table.freeze({ Id = SoundAssets.Ids.HitTorsoGutA, Seek = 0.03, Dur = 0.64 }),
	table.freeze({ Id = SoundAssets.Ids.HitTorsoGutB, Seek = 0.11, Dur = 0.68 }),
	table.freeze({ Id = SoundAssets.Ids.HitTorsoForceful, Seek = 0.03, Dur = 0.50 }),
})

local SHOTGUN_LIMB_CLIPS: { ImpactClipSpec } = table.freeze({
	table.freeze({ Id = SoundAssets.Ids.HitLimbNarrowA, Seek = 0.03, Dur = 0.50 }),
	table.freeze({ Id = SoundAssets.Ids.HitLimbNarrowB, Seek = 0.03, Dur = 0.64 }),
	table.freeze({ Id = SoundAssets.Ids.HitLimbMetalFlesh, Seek = 0.03, Dur = 0.64 }),
})

local function computeShotgunPower(pelletHitCount: number?, shotDistance: number?): (number, number)
	local pellets = math.clamp(pelletHitCount or 4, 1, 6)
	local dist = shotDistance or 14.0
	local closeFactor = math.clamp(1.0 - (dist - 8.0) / 30.0, 0.25, 1.0)
	local pelletFactor = math.clamp(pellets / 5.0, 0.35, 1.15)
	return math.clamp(0.45 + 0.58 * closeFactor * pelletFactor, 0.45, 1.10), pellets
end

function SwordAudioClient.PlayBulletImpact(
	pos: Vector3,
	isCharacterHit: boolean,
	isHeadshot: boolean,
	materialName: string?,
	weaponId: string?,
	limbName: string?,
	pelletHitCount: number?,
	shotDistance: number?
)
	impactCounter += 1
	local ids = SwordAudioClient.SoundIds
	local even = (impactCounter % 2) == 0
	local isHeavyImpactGun = weaponId == "BlockShotgun" or weaponId == "HeavySniper"
	local isSmg = weaponId == "BlockSMG"
	local sgPower = 1.0
	local sgPellets = 1
	if weaponId == "BlockShotgun" then
		sgPower, sgPellets = computeShotgunPower(pelletHitCount, shotDistance)
	elseif weaponId == "HeavySniper" then
		sgPower, sgPellets = 1.05, 1
	end

	if isCharacterHit then
		local zone = resolveBodyHitZone(limbName, isHeadshot)
		local fleshId = if even then ids.BulletHitFleshA else ids.BulletHitFleshB
		local concussId = if even then ids.ShotgunConcussSubA else ids.ShotgunConcussSubB

		if zone == "Head" then
			-- Preserve iconic SquishyBoneA + BulletHitHeadshotLatch core without heavy flesh slam on light firearms
			if isHeavyImpactGun then
				AudioPool.playOneShotOnBus(fleshId, "SG_Weapons", pos, math.clamp(0.84 * sgPower, 0.48, 0.88), randRange(0.88, 0.98), 0.0, 0.65, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.SquishyBoneA, "SG_Weapons", pos, math.clamp(0.90 * sgPower, 0.54, 0.92), randRange(0.86, 0.96), 0.0, 0.95, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.BulletHitHeadshotLatch, "SG_Weapons", pos, 0.52, randRange(1.22, 1.34), 0.0, 0.65, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(concussId, "SG_Weapons", pos, math.clamp(0.78 * sgPower, 0.38, 0.86), randRange(0.88, 0.98), 0.03, 0.62, ROLL.MonsterMedium)
				AudioPool.playOneShotOnBus(ids.ShotgunGoreBurst, "SG_Weapons", pos, math.clamp(0.76 * sgPower, 0.40, 0.82), randRange(0.92, 1.04), 0.11, 0.68, ROLL.CombatClose)
				if sgPellets >= 2 then
					AudioPool.playDelayedOnBus(0.018, ids.HitLimbMetalFlesh, "SG_Weapons", pos, math.clamp(0.58 * sgPower, 0.32, 0.64), randRange(1.00, 1.12), 0.55, ROLL.CombatClose, 0.03)
				end
			elseif isSmg then
				AudioPool.playOneShotOnBus(ids.BulletClothTapB, "SG_Weapons", pos, 0.32, randRange(1.14, 1.24), 0.0, 0.16, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.SquishyBoneA, "SG_Weapons", pos, 0.58, randRange(1.04, 1.14), 0.0, 0.55, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.BulletHitHeadshotLatch, "SG_Weapons", pos, 0.20, randRange(1.42, 1.52), 0.0, 0.24, ROLL.CombatClose)
			else
				AudioPool.playOneShotOnBus(ids.BulletClothTapC, "SG_Weapons", pos, 0.38, randRange(1.04, 1.14), 0.0, 0.18, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.SquishyBoneA, "SG_Weapons", pos, 0.66, randRange(0.98, 1.08), 0.0, 0.65, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.BulletHitHeadshotLatch, "SG_Weapons", pos, 0.24, randRange(1.36, 1.46), 0.0, 0.30, ROLL.CombatClose)
			end
		elseif zone == "Torso" then
			torsoHitCounter += 1
			if isHeavyImpactGun then
				local torsoSpec = SHOTGUN_TORSO_CLIPS[(torsoHitCounter % #SHOTGUN_TORSO_CLIPS) + 1]
				AudioPool.playOneShotOnBus(concussId, "SG_Weapons", pos, math.clamp(0.82 * sgPower, 0.38, 0.94), randRange(0.86, 0.96), 0.03, 0.64, ROLL.MonsterMedium)
				AudioPool.playOneShotOnBus(torsoSpec.Id, "SG_Weapons", pos, math.clamp(0.82 * sgPower, 0.46, 0.88), randRange(0.84, 0.94), torsoSpec.Seek, torsoSpec.Dur, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.ShotgunGoreBurst, "SG_Weapons", pos, math.clamp(0.78 * sgPower, 0.42, 0.84), randRange(0.92, 1.04), 0.11, 0.68, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(fleshId, "SG_Weapons", pos, math.clamp(0.72 * sgPower, 0.40, 0.78), randRange(0.86, 0.96), 0.0, 0.58, ROLL.CombatClose)
				if sgPellets >= 2 then
					AudioPool.playDelayedOnBus(0.018, ids.HitLimbMetalFlesh, "SG_Weapons", pos, math.clamp(0.62 * sgPower, 0.34, 0.68), randRange(0.96, 1.08), 0.54, ROLL.CombatClose, 0.03)
				end
				if sgPellets >= 4 then
					AudioPool.playDelayedOnBus(0.036, ids.BulletHitFleshC, "SG_Weapons", pos, math.clamp(0.56 * sgPower, 0.34, 0.62), randRange(0.96, 1.08), 0.26, ROLL.CombatClose, 0.0)
				end
			elseif isSmg then
				-- Single 25-50ms dry cloth/kevlar transient without meat-slam or boxing low-end
				local smgMod = torsoHitCounter % 4
				if smgMod == 0 then
					AudioPool.playOneShotOnBus(ids.BulletClothTapA, "SG_Weapons", pos, 0.44, randRange(1.08, 1.18), 0.0, 0.14, ROLL.CombatClose)
				elseif smgMod == 1 then
					AudioPool.playOneShotOnBus(ids.BulletClothTapB, "SG_Weapons", pos, 0.30, randRange(1.06, 1.16), 0.0, 0.14, ROLL.CombatClose)
				elseif smgMod == 2 then
					AudioPool.playOneShotOnBus(ids.BulletClothTapC, "SG_Weapons", pos, 0.36, randRange(1.08, 1.18), 0.0, 0.15, ROLL.CombatClose)
				else
					AudioPool.playOneShotOnBus(ids.MedClothCinch, "SG_Weapons", pos, 0.44, randRange(1.10, 1.20), 0.03, 0.13, ROLL.CombatClose)
				end
			else
				local pistMod = torsoHitCounter % 3
				if pistMod == 0 then
					AudioPool.playOneShotOnBus(ids.BulletClothTapA, "SG_Weapons", pos, 0.38, randRange(0.98, 1.08), 0.0, 0.16, ROLL.CombatClose)
					AudioPool.playOneShotOnBus(ids.BulletVestCoat, "SG_Weapons", pos, 0.34, randRange(1.18, 1.28), 0.0, 0.22, ROLL.CombatClose)
				elseif pistMod == 1 then
					AudioPool.playOneShotOnBus(ids.BulletClothTapC, "SG_Weapons", pos, 0.42, randRange(0.98, 1.06), 0.0, 0.18, ROLL.CombatClose)
					AudioPool.playOneShotOnBus(ids.MedClothCinch, "SG_Weapons", pos, 0.22, randRange(1.04, 1.12), 0.03, 0.14, ROLL.CombatClose)
				else
					AudioPool.playOneShotOnBus(ids.BulletClothTapB, "SG_Weapons", pos, 0.34, randRange(0.98, 1.06), 0.0, 0.17, ROLL.CombatClose)
					AudioPool.playOneShotOnBus(ids.BulletVestCoat, "SG_Weapons", pos, 0.24, randRange(1.18, 1.28), 0.0, 0.22, ROLL.CombatClose)
				end
			end
		else
			limbHitCounter += 1
			if isHeavyImpactGun then
				local limbSpec = SHOTGUN_LIMB_CLIPS[(limbHitCounter % #SHOTGUN_LIMB_CLIPS) + 1]
				AudioPool.playOneShotOnBus(concussId, "SG_Weapons", pos, math.clamp(0.68 * sgPower, 0.34, 0.76), randRange(0.94, 1.06), 0.03, 0.56, ROLL.MonsterMedium)
				AudioPool.playOneShotOnBus(ids.ShotgunGoreBurst, "SG_Weapons", pos, math.clamp(0.78 * sgPower, 0.42, 0.84), randRange(0.96, 1.08), 0.11, 0.66, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.TraumaCartilageRip, "SG_Weapons", pos, math.clamp(0.56 * sgPower, 0.30, 0.64), randRange(0.96, 1.08), 3.04, 0.58, ROLL.CombatClose)
				if sgPellets >= 2 then
					AudioPool.playDelayedOnBus(0.020, limbSpec.Id, "SG_Weapons", pos, math.clamp(0.66 * sgPower, 0.34, 0.72), randRange(1.00, 1.12), limbSpec.Dur, ROLL.CombatClose, limbSpec.Seek)
				end
			elseif isSmg then
				local limbMod = limbHitCounter % 3
				if limbMod == 0 then
					AudioPool.playOneShotOnBus(ids.BulletClothTapA, "SG_Weapons", pos, 0.38, randRange(1.18, 1.28), 0.0, 0.12, ROLL.CombatClose)
				elseif limbMod == 1 then
					AudioPool.playOneShotOnBus(ids.MedClothCinch, "SG_Weapons", pos, 0.40, randRange(1.16, 1.26), 0.04, 0.13, ROLL.CombatClose)
				else
					AudioPool.playOneShotOnBus(ids.BulletClothTapC, "SG_Weapons", pos, 0.30, randRange(1.18, 1.28), 0.0, 0.13, ROLL.CombatClose)
				end
			else
				local dryLimb = if even then ids.BulletClothTapB else ids.BulletClothTapC
				local limbVol = if even then 0.32 else 0.38
				AudioPool.playOneShotOnBus(dryLimb, "SG_Weapons", pos, limbVol, randRange(1.08, 1.18), 0.0, 0.16, ROLL.CombatClose)
				AudioPool.playOneShotOnBus(ids.MedClothCinch, "SG_Weapons", pos, 0.20, randRange(1.12, 1.22), 0.04, 0.13, ROLL.CombatClose)
			end
		end
	elseif materialName and METAL_MATERIALS[materialName] then
		if isHeavyImpactGun then
			AudioPool.playOneShotOnBus(ids.BulletHitMetal, "SG_Weapons", pos, math.clamp(0.80 * sgPower, 0.48, 0.86), randRange(0.94, 1.06), 0.12, 0.95, ROLL.CombatClose)
			AudioPool.playOneShotOnBus(ids.ShotgunConcussSubA, "SG_Weapons", pos, math.clamp(0.44 * sgPower, 0.24, 0.50), randRange(0.98, 1.08), 0.03, 0.48, ROLL.CombatClose)
			if sgPellets >= 2 then
				AudioPool.playDelayedOnBus(0.022, ids.BulletHitMetalScatter, "SG_Weapons", pos, math.clamp(0.68 * sgPower, 0.36, 0.74), randRange(0.96, 1.08), 0.85, ROLL.CombatClose, 0.20)
			end
		else
			local pingId = if even then ids.BulletMetalPingA else ids.BulletMetalPingB
			local vol = if isSmg then 0.26 else 0.32
			AudioPool.playOneShotOnBus(pingId, "SG_Weapons", pos, vol, randRange(1.02, 1.16), 0.0, 0.30, ROLL.CombatClose)
		end
	elseif materialName and WOOD_MATERIALS[materialName] then
		if isHeavyImpactGun then
			AudioPool.playOneShotOnBus(ids.BulletHitWood, "SG_Weapons", pos, math.clamp(0.78 * sgPower, 0.46, 0.84), randRange(0.96, 1.06), 0.0, 0.75, ROLL.CombatClose)
			AudioPool.playOneShotOnBus(ids.ShotgunDebrisBlast, "SG_Weapons", pos, math.clamp(0.48 * sgPower, 0.26, 0.54), randRange(0.98, 1.10), 0.03, 0.68, ROLL.CombatClose)
			if sgPellets >= 2 then
				AudioPool.playDelayedOnBus(0.022, ids.BulletWoodSnap, "SG_Weapons", pos, math.clamp(0.58 * sgPower, 0.32, 0.64), randRange(1.04, 1.16), 0.34, ROLL.CombatClose, 0.0)
			end
		else
			local vol = if isSmg then 0.42 else 0.50
			AudioPool.playOneShotOnBus(ids.BulletWoodSnap, "SG_Weapons", pos, vol, randRange(1.00, 1.14), 0.0, 0.28, ROLL.CombatClose)
		end
	else
		if isHeavyImpactGun then
			local sgSurf = if even then ids.BulletHitDirtStoneA else ids.BulletHitDirtStoneB
			AudioPool.playOneShotOnBus(sgSurf, "SG_Weapons", pos, math.clamp(0.76 * sgPower, 0.44, 0.82), randRange(0.94, 1.06), 0.0, 0.42, ROLL.CombatClose)
			AudioPool.playOneShotOnBus(ids.ShotgunDebrisBlast, "SG_Weapons", pos, math.clamp(0.58 * sgPower, 0.30, 0.64), randRange(0.92, 1.04), 0.03, 0.76, ROLL.CombatClose)
			AudioPool.playOneShotOnBus(ids.ShotgunConcussSubB, "SG_Weapons", pos, math.clamp(0.40 * sgPower, 0.22, 0.46), randRange(0.96, 1.06), 0.03, 0.50, ROLL.CombatClose)
			if sgPellets >= 2 then
				AudioPool.playDelayedOnBus(0.024, ids.BulletDirtCrispB, "SG_Weapons", pos, math.clamp(0.56 * sgPower, 0.32, 0.62), randRange(1.04, 1.16), 0.34, ROLL.CombatClose, 0.0)
			end
		else
			local surfMod = impactCounter % 3
			if surfMod == 0 then
				AudioPool.playOneShotOnBus(ids.BulletDirtCrispA, "SG_Weapons", pos, if isSmg then 0.48 else 0.56, randRange(1.00, 1.14), 0.0, 0.28, ROLL.CombatClose)
			elseif surfMod == 1 then
				AudioPool.playOneShotOnBus(ids.BulletDirtCrispB, "SG_Weapons", pos, if isSmg then 0.44 else 0.52, randRange(1.00, 1.14), 0.0, 0.28, ROLL.CombatClose)
			else
				AudioPool.playOneShotOnBus(ids.BulletHitPlaster, "SG_Weapons", pos, if isSmg then 0.18 else 0.24, randRange(1.06, 1.18), 0.03, 0.22, ROLL.CombatClose)
			end
		end
	end
end

-- Debounce 2D SG_Vitals hit shock by 55ms so multi-pellet buckshot or SMG bursts never clip local speakers
function SwordAudioClient.PlayLocalVictimHit(weaponId: string?, limbName: string?, _pelletCount: number?)
	local now = os.clock()
	if (now - lastVictimHitAt) < 0.055 then
		return
	end
	lastVictimHitAt = now
	victimHitCounter += 1

	local ids = SwordAudioClient.SoundIds
	local even = (victimHitCounter % 2) == 0
	local zone = resolveBodyHitZone(limbName, limbName == "Head")

	if weaponId == "MeleeBlade" then
		local meleeBody = if zone == "Limb" then ids.HitLimbNarrowA else ids.HitTorsoRibcage
		AudioPool.playOneShotOnBus(meleeBody, "SG_Vitals", nil, 0.34, randRange(0.92, 1.00), 0.03, 0.28, nil)
		return
	end

	if weaponId == "BlockShotgun" or weaponId == "HeavySniper" then
		local concussId = if even then ids.ShotgunConcussSubA else ids.ShotgunConcussSubB
		AudioPool.playOneShotOnBus(concussId, "SG_Vitals", nil, 0.56, randRange(0.86, 0.96), 0.03, 0.54, nil)
		AudioPool.playOneShotOnBus(ids.HitTorsoGutB, "SG_Vitals", nil, 0.42, randRange(0.88, 0.96), 0.11, 0.45, nil)
	elseif weaponId == "BlockSMG" then
		local smgTap = if even then ids.BulletClothTapA else ids.BulletClothTapC
		AudioPool.playOneShotOnBus(smgTap, "SG_Vitals", nil, 0.22, randRange(1.06, 1.16), 0.0, 0.13, nil)
	else
		if zone == "Limb" then
			AudioPool.playOneShotOnBus(ids.BulletClothTapC, "SG_Vitals", nil, 0.24, randRange(1.08, 1.16), 0.0, 0.15, nil)
		else
			local vestTap = if even then ids.BulletClothTapB else ids.BulletClothTapC
			AudioPool.playOneShotOnBus(vestTap, "SG_Vitals", nil, 0.26, randRange(1.00, 1.10), 0.0, 0.16, nil)
		end
	end
end

-- Isolate per-character cancellation tokens so concurrent player and NPC actions never clobber one another

function SwordAudioClient.PlayFinisherHealBurst(pos: Vector3?, isLocalActor: boolean?)
	local ids = SwordAudioClient.SoundIds
	if isLocalActor then
		AudioPool.playOneShotOnBus(ids.BreathGasp, "SG_Vitals", nil, 0.48, randRange(1.06, 1.14), 0.06, 0.85, nil)
		AudioPool.playOneShotOnBus(ids.MedAirBurstShort, "SG_Vitals", nil, 0.52, randRange(0.84, 0.92), 0.04, 0.55, nil)
	elseif pos then
		AudioPool.playOneShotOnBus(ids.BreathGasp, "SG_Vitals", pos, 0.44, randRange(1.06, 1.14), 0.06, 0.85, ROLL.TacticalFoley)
		AudioPool.playOneShotOnBus(ids.MedAirBurstShort, "SG_Vitals", pos, 0.46, randRange(0.84, 0.92), 0.04, 0.55, ROLL.TacticalFoley)
	end
end

function SwordAudioClient.PlayLimbFracture(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.TraumaBoneFracture, "SG_Vitals", pos, 0.94, randRange(0.96, 1.08), 0.04, 0.95, ROLL.CombatClose)
	AudioPool.playOneShotOnBus(ids.BoneCrack, "SG_Vitals", pos, 0.66, randRange(1.04, 1.16), 0.0, 0.75, ROLL.CombatClose)
end

function SwordAudioClient.PlayLiveDismemberRip(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.TraumaCartilageRip, "SG_Vitals", pos, 0.62, randRange(0.88, 0.98), 3.04, 0.75, ROLL.CombatClose)
	AudioPool.playOneShotOnBus(ids.TraumaBoneFracture, "SG_Vitals", pos, 0.50, randRange(0.92, 1.04), 0.04, 0.85, ROLL.CombatClose)
	AudioPool.playOneShotOnBus(ids.SquishyBoneA, "SG_Vitals", pos, 0.56, randRange(0.86, 0.96), 0.0, 1.10, ROLL.CombatClose)
	AudioPool.playOneShotOnBus(ids.FleshSlashA, "SG_Vitals", pos, 0.48, randRange(0.84, 0.94), 0.0, 0.95, ROLL.CombatClose)
end

-- Kept under PlayDeathFlatline for caller compatibility; plays a low collapse thud instead of a tone
function SwordAudioClient.PlayDeathFlatline(pos: Vector3, isLocalVictim: boolean?)
	local ids = SwordAudioClient.SoundIds
	local targetPos = if isLocalVictim then nil else pos
	local rollOff = if isLocalVictim then nil else ROLL.TacticalFoley
	AudioPool.playOneShotOnBus(ids.BodyThudHeavy, "SG_Vitals", targetPos, 0.50, randRange(0.86, 0.94), 0.0, 1.2, rollOff)
	AudioPool.playOneShotOnBus(ids.ImpactLow, "SG_Vitals", targetPos, 0.44, randRange(0.84, 0.94), 0.0, 0.7, rollOff)
end

function SwordAudioClient.PlayShockBlast(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.ShockBurst, "SG_Weapons", pos, 0.9, randRange(0.94, 1.06), 0.0, 1.4, ROLL.MonsterHeavy)
	AudioPool.playOneShotOnBus(ids.ImpactLow, "SG_Weapons", pos, 0.6, randRange(0.86, 0.96), 0.0, 0.8, ROLL.MonsterHeavy)
	AudioPool.playOneShotOnBus(ids.BlastBody, "SG_Weapons", pos, 0.35, randRange(0.90, 1.00), 0.0, 1.4, ROLL.MonsterHeavy)
	AudioPool.playDelayedOnBus(0.12, ids.ShockTail, "SG_Weapons", pos, 0.45, randRange(0.94, 1.06), 1.6, ROLL.MonsterHeavy, 0.0)
end

function SwordAudioClient.PlayAcidShatter(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.GlassShatter, "SG_Weapons", pos, 0.8, randRange(0.94, 1.06), 0.0, 1.2, ROLL.MonsterMedium)
	AudioPool.playOneShotOnBus(ids.MonsterAcidSplash, "SG_Weapons", pos, 0.6, randRange(0.92, 1.04), 0.0, 1.3, ROLL.MonsterMedium)
end

function SwordAudioClient.PlayDecoyPing(pos: Vector3, isHigh: boolean)
	local pitch = if isHigh then 1.12 else 0.92
	AudioPool.playOneShotOnBus(SwordAudioClient.SoundIds.ThrowableBeacon, "SG_Weapons", pos, 0.6, pitch, 0.0, 0.4, ROLL.MonsterMedium)
end

function SwordAudioClient.PlayUiClick(volume: number?, pitch: number?)
	AudioPool.playOneShotOnBus(
		SwordAudioClient.SoundIds.UiClick,
		"SG_UI",
		nil,
		volume or 0.30,
		pitch or 1.0,
		0.0,
		0.5,
		nil
	)
end

function SwordAudioClient.PlayReviveSuccessGasp(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MedAirBurstShort, "SG_Vitals", pos, 0.42, randRange(0.96, 1.04), 0.04, 0.50, ROLL.TacticalFoley)
	AudioPool.playOneShotOnBus(ids.FoleySatchelRummageA, "SG_Vitals", pos, 0.46, randRange(1.02, 1.12), 0.28, 0.55, ROLL.TacticalFoley)
end

function SwordAudioClient.PlayRobCompleteSnatch(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.FoleyCoinsPouch, "SG_Vitals", pos, 0.88, randRange(0.98, 1.08), 1.14, 0.50, ROLL.TacticalFoley)
	AudioPool.playOneShotOnBus(ids.FoleyChainRattle, "SG_Vitals", pos, 0.68, randRange(1.18, 1.30), 0.03, 0.48, ROLL.TacticalFoley)
	AudioPool.playOneShotOnBus(ids.MedClothCinch, "SG_Vitals", pos, 0.48, randRange(1.06, 1.16), 0.04, 0.36, ROLL.TacticalFoley)
end

function SwordAudioClient.PlaySeveredLimbPickup(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.FoleyGearBuckles, "SG_Vitals", pos, 0.66, randRange(1.04, 1.14), 0.12, 0.50, ROLL.TacticalFoley)
	AudioPool.playOneShotOnBus(ids.MedClothCinch, "SG_Vitals", pos, 0.48, randRange(1.02, 1.12), 0.04, 0.38, ROLL.TacticalFoley)
	AudioPool.playOneShotOnBus(ids.SquishyBoneB, "SG_Vitals", pos, 0.46, randRange(1.12, 1.22), 0.0, 0.45, ROLL.TacticalFoley)
end

function SwordAudioClient.PlayLimbReattachSnap(pos: Vector3)
	local ids = SwordAudioClient.SoundIds
	AudioPool.playOneShotOnBus(ids.MedPneumaticSnap, "SG_Vitals", pos, 0.82, randRange(0.96, 1.06), 0.04, 0.65, ROLL.CombatClose)
	AudioPool.playOneShotOnBus(ids.MedSurgicalStapler, "SG_Vitals", pos, 0.74, randRange(1.02, 1.12), 0.12, 0.55, ROLL.CombatClose)
	AudioPool.playOneShotOnBus(ids.TraumaBoneFracture, "SG_Vitals", pos, 0.54, randRange(1.24, 1.36), 0.04, 0.45, ROLL.CombatClose)
end

function SwordAudioClient.PlayMonsterDropPickUp(pos: Vector3, delaySec: number?)
	local ids = SwordAudioClient.SoundIds
	local lead = delaySec or 0.0
	AudioPool.playDelayedOnBus(lead, ids.LootScrapGrab, "SG_Monsters", pos, 0.48, randRange(1.04, 1.16), 0.55, ROLL.TacticalFoley, 0.12)
	AudioPool.playDelayedOnBus(lead + 0.03, ids.FoleySatchelRummageA, "SG_Monsters", pos, 0.36, randRange(1.08, 1.18), 0.48, ROLL.TacticalFoley, 0.28)
end

function SwordAudioClient.PlayMonsterArmorDropLand(pos: Vector3)
	dropLandCounter += 1
	local ids = SwordAudioClient.SoundIds
	if (dropLandCounter % 2) == 0 then
		AudioPool.playOneShotOnBus(ids.LootScrapDropA, "SG_Monsters", pos, 0.46, randRange(0.94, 1.10), 0.04, 0.95, ROLL.LootDrop)
	else
		AudioPool.playOneShotOnBus(ids.LootScrapDropB, "SG_Monsters", pos, 0.46, randRange(0.94, 1.10), 0.12, 0.95, ROLL.LootDrop)
	end
end

return table.freeze(SwordAudioClient)
