--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))
local AudioPool = require(script.Parent.AudioPool)

type SoundBusName = SoundAssets.SoundBusName
type RollOffPreset = SoundAssets.RollOffPreset

export type CharacterLoopAudioKind = "None" | "Revive" | "CarveMonster" | "Rob" | "Reattach"

type CharAudioSession = {
	Token: number,
	LoopKey: CharacterLoopAudioKind,
	ActiveInstances: { Instance },
}

local ROLL = SoundAssets.RollOff
local charActionSessions: { [Model]: CharAudioSession } = setmetatable({}, { __mode = "k" }) :: any

local CharacterLoopAudio = {}

local function randRange(minVal: number, maxVal: number): number
	return minVal + math.random() * (maxVal - minVal)
end

local function getOrCreateCharSession(character: Model): CharAudioSession
	local existing = charActionSessions[character]
	if existing then
		return existing
	end
	local fresh: CharAudioSession = {
		Token = 0,
		LoopKey = "None",
		ActiveInstances = {},
	}
	charActionSessions[character] = fresh
	return fresh
end

function CharacterLoopAudio.GetCharacterAnchorPart(character: Model?): BasePart?
	if not character or not character.Parent then
		return nil
	end
	local p = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

function CharacterLoopAudio.GetCharacterAudioPosition(character: Model?): Vector3?
	local anchor = CharacterLoopAudio.GetCharacterAnchorPart(character)
	return if anchor then anchor.Position else nil
end

local resolveCharAnchorPart = CharacterLoopAudio.GetCharacterAnchorPart

local function isCharActionEligible(character: Model): boolean
	if not character.Parent or not character:IsDescendantOf(Workspace) then
		return false
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	return character:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
end

-- Cuts all active & pending multi-beat/looped foley on Frame 0 when Dodge, Ragdoll, or Hold release interrupts an action
function CharacterLoopAudio.StopCharacterActionAudio(character: Model?)
	if not character then
		return
	end
	local session = charActionSessions[character]
	if not session then
		return
	end
	session.Token += 1
	session.LoopKey = "None"
	for _, inst in session.ActiveInstances do
		if inst.Parent then
			if inst:IsA("Sound") then
				inst:Stop()
			else
				for _, ch in inst:GetChildren() do
					if ch:IsA("Sound") then
						ch:Stop()
					end
				end
			end
			inst:Destroy()
		end
	end
	table.clear(session.ActiveInstances)
end

local function playTrackedCharSound(
	character: Model,
	session: CharAudioSession,
	soundId: string,
	busName: SoundBusName,
	volume: number,
	pitch: number,
	timePosition: number,
	maxDurationSec: number,
	rollOff: RollOffPreset
)
	if soundId == "" then
		return
	end
	local anchor = resolveCharAnchorPart(character)
	if not anchor then
		return
	end
	local resolvedId, resolvedVol, resolvedPitch, resolvedSeek =
		AudioPool.resolvePlayback(soundId, volume, pitch, timePosition)
	local myTok = session.Token
	local sound = AudioPool.createOrCloneSound(resolvedId)
	sound.Volume = resolvedVol
	sound.PlaybackSpeed = resolvedPitch
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = rollOff.Min
	sound.RollOffMaxDistance = rollOff.Max
	sound.SoundGroup = AudioPool.GetBus(busName)
	sound.Parent = anchor
	AudioPool.seekAndPlayPooledSound(sound, function()
		return session.Token
	end, myTok, resolvedSeek)
	table.insert(session.ActiveInstances, sound)
	Debris:AddItem(sound, maxDurationSec)
end

function CharacterLoopAudio.PlayMedicalComplete(pos: Vector3?, isLocalActor: boolean?)
	local ids = SoundAssets.Ids
	if isLocalActor then
		AudioPool.playOneShotOnBus(ids.MedAirBurstShort, "SG_Vitals", nil, 0.48, randRange(0.90, 0.98), 0.04, 0.52, nil)
		AudioPool.playOneShotOnBus(ids.BreathExhale, "SG_Vitals", nil, 0.34, randRange(0.96, 1.04), 0.20, 0.90, nil)
		AudioPool.playOneShotOnBus(ids.GunLatchClick, "SG_UI", nil, 0.20, randRange(1.30, 1.40), 0.0, 0.30, nil)
	elseif pos then
		AudioPool.playOneShotOnBus(ids.MedAirBurstShort, "SG_Vitals", pos, 0.54, randRange(0.90, 0.98), 0.04, 0.55, ROLL.TacticalFoley)
		AudioPool.playOneShotOnBus(ids.BreathExhale, "SG_Vitals", pos, 0.36, randRange(0.96, 1.04), 0.20, 0.90, ROLL.TacticalFoley)
	end
end

function CharacterLoopAudio.StartCharacterMedicalAudio(
	character: Model,
	itemId: string,
	durationSec: number?,
	isLocalActor: boolean?
)
	CharacterLoopAudio.StopCharacterActionAudio(character)
	if itemId == "" or not isCharActionEligible(character) then
		return
	end
	local session = getOrCreateCharSession(character)
	local myTok = session.Token
	local ids = SoundAssets.Ids

	local function scheduleBeat(delaySec: number, fn: () -> ())
		if delaySec <= 0.0 then
			if session.Token == myTok and isCharActionEligible(character) then
				fn()
			end
			return
		end
		task.delay(delaySec, function()
			if session.Token ~= myTok or not isCharActionEligible(character) then
				return
			end
			fn()
		end)
	end

	local function computeScaleAndScheduleComplete(canonicalSec: number, completeAtSec: number): number
		local dur = if durationSec and durationSec > 0.3 then durationSec else canonicalSec
		local scale = dur / canonicalSec
		scheduleBeat(completeAtSec * scale, function()
			CharacterLoopAudio.PlayMedicalComplete(CharacterLoopAudio.GetCharacterAudioPosition(character), isLocalActor)
		end)
		return scale
	end

	if itemId == "Bandage" then
		local scale = computeScaleAndScheduleComplete(1.60, 1.54)
		scheduleBeat(0.16 * scale, function()
			playTrackedCharSound(character, session, ids.MedGauzeTearA, "SG_Vitals", 0.46, randRange(1.06, 1.16), 0.04, 0.42, ROLL.TacticalFoley)
		end)
		scheduleBeat(0.48 * scale, function()
			playTrackedCharSound(character, session, ids.MedGauzeTearB, "SG_Vitals", 0.64, randRange(0.96, 1.06), 0.04, 0.48, ROLL.TacticalFoley)
		end)
		scheduleBeat(1.02 * scale, function()
			playTrackedCharSound(character, session, ids.MedGauzeTearA, "SG_Vitals", 0.60, randRange(0.92, 1.02), 0.04, 0.46, ROLL.TacticalFoley)
		end)
		scheduleBeat(1.32 * scale, function()
			playTrackedCharSound(character, session, ids.MedClothCinch, "SG_Vitals", 0.68, randRange(1.00, 1.10), 0.04, 0.40, ROLL.TacticalFoley)
			playTrackedCharSound(character, session, ids.MedVelcroStrapA, "SG_Vitals", 0.50, randRange(1.08, 1.18), 0.03, 0.30, ROLL.TacticalFoley)
		end)
	elseif itemId == "Splint" then
		local scale = computeScaleAndScheduleComplete(2.00, 1.92)
		scheduleBeat(0.26 * scale, function()
			playTrackedCharSound(character, session, ids.FoleySatchelRummageA, "SG_Vitals", 0.42, randRange(1.04, 1.14), 0.28, 0.45, ROLL.TacticalFoley)
		end)
		scheduleBeat(0.58 * scale, function()
			playTrackedCharSound(character, session, ids.MedSplintWood, "SG_Vitals", 0.70, randRange(0.96, 1.06), 0.12, 0.55, ROLL.TacticalFoley)
			playTrackedCharSound(character, session, ids.BulletHitWood, "SG_Vitals", 0.26, randRange(1.18, 1.28), 0.0, 0.35, ROLL.TacticalFoley)
		end)
		scheduleBeat(1.02 * scale, function()
			playTrackedCharSound(character, session, ids.MedVelcroStrapA, "SG_Vitals", 0.66, randRange(0.98, 1.08), 0.03, 0.32, ROLL.TacticalFoley)
			playTrackedCharSound(character, session, ids.GunLatchClick, "SG_Vitals", 0.36, randRange(1.14, 1.24), 0.0, 0.32, ROLL.TacticalFoley)
		end)
		scheduleBeat(1.48 * scale, function()
			playTrackedCharSound(character, session, ids.MedVelcroStrapB, "SG_Vitals", 0.68, randRange(0.94, 1.04), 0.03, 0.32, ROLL.TacticalFoley)
			playTrackedCharSound(character, session, ids.MedCaseLatch, "SG_Vitals", 0.52, randRange(1.04, 1.14), 0.03, 0.32, ROLL.TacticalFoley)
		end)
	elseif itemId == "FieldMedkit" then
		local scale = computeScaleAndScheduleComplete(2.40, 2.32)
		scheduleBeat(0.34 * scale, function()
			playTrackedCharSound(character, session, ids.MedCaseLatch, "SG_Vitals", 0.64, randRange(1.02, 1.12), 0.03, 0.35, ROLL.TacticalFoley)
			playTrackedCharSound(character, session, ids.MedZipperFast, "SG_Vitals", 0.46, randRange(1.08, 1.18), 0.20, 0.52, ROLL.TacticalFoley)
		end)
		scheduleBeat(0.82 * scale, function()
			playTrackedCharSound(character, session, ids.FoleyGearBuckles, "SG_Vitals", 0.56, randRange(1.06, 1.16), 0.12, 0.48, ROLL.TacticalFoley)
			playTrackedCharSound(character, session, ids.GunLatchClick, "SG_Vitals", 0.34, randRange(1.24, 1.34), 0.0, 0.30, ROLL.TacticalFoley)
		end)
		scheduleBeat(1.28 * scale, function()
			playTrackedCharSound(character, session, ids.MedAutoinjectStim, "SG_Vitals", 0.76, randRange(0.98, 1.06), 0.04, 0.85, ROLL.TacticalFoley)
			playTrackedCharSound(character, session, ids.MedPneumaticSnap, "SG_Vitals", 0.42, randRange(1.16, 1.26), 0.04, 0.42, ROLL.TacticalFoley)
		end)
		scheduleBeat(2.04 * scale, function()
			playTrackedCharSound(character, session, ids.MedCaseLatch, "SG_Vitals", 0.60, randRange(0.90, 0.98), 0.03, 0.35, ROLL.TacticalFoley)
		end)
	end
end

function CharacterLoopAudio.SetCharacterLoopAction(character: Model, loopKind: CharacterLoopAudioKind | string)
	local normalized: CharacterLoopAudioKind = if loopKind == "Revive"
			or loopKind == "CarveMonster"
			or loopKind == "Rob"
			or loopKind == "Reattach"
		then loopKind
		else "None"
	local existing = charActionSessions[character]
	if existing and existing.LoopKey == normalized then
		return
	end
	CharacterLoopAudio.StopCharacterActionAudio(character)
	if normalized == "None" or not isCharActionEligible(character) then
		return
	end

	local session = getOrCreateCharSession(character)
	session.LoopKey = normalized
	local myTok = session.Token
	local ids = SoundAssets.Ids

	local function isStillLooping(): boolean
		return session.Token == myTok and session.LoopKey == normalized and isCharActionEligible(character)
	end

	local function scheduleLoopBeat(delaySec: number, fn: () -> ())
		task.delay(delaySec, function()
			if isStillLooping() then
				fn()
			end
		end)
	end

	task.spawn(function()
		local cycleIdx = 0
		while isStillLooping() do
			cycleIdx += 1
			if normalized == "Revive" then
				scheduleLoopBeat(0.06, function()
					playTrackedCharSound(character, session, ids.FoleySatchelRummageA, "SG_Vitals", 0.36, randRange(1.02, 1.12), 0.28, 0.40, ROLL.TacticalFoley)
				end)
				scheduleLoopBeat(0.45, function()
					playTrackedCharSound(character, session, ids.MedSurgicalStapler, "SG_Vitals", 0.62, randRange(0.98, 1.08), 0.12, 0.42, ROLL.TacticalFoley)
					playTrackedCharSound(character, session, ids.MedClothCinch, "SG_Vitals", 0.46, randRange(1.04, 1.14), 0.04, 0.34, ROLL.TacticalFoley)
				end)
				scheduleLoopBeat(0.90, function()
					playTrackedCharSound(character, session, ids.BodyImpact, "SG_Vitals", 0.38, randRange(0.86, 0.94), 0.0, 0.40, ROLL.TacticalFoley)
					playTrackedCharSound(character, session, ids.FoleyGearBuckles, "SG_Vitals", 0.40, randRange(0.96, 1.06), 0.12, 0.42, ROLL.TacticalFoley)
				end)
				scheduleLoopBeat(1.35, function()
					playTrackedCharSound(character, session, ids.MedSurgicalStapler, "SG_Vitals", 0.56, randRange(1.06, 1.16), 0.12, 0.38, ROLL.TacticalFoley)
				end)
				task.wait(1.80)
			elseif normalized == "CarveMonster" then
				scheduleLoopBeat(0.38, function()
					playTrackedCharSound(character, session, ids.FleshSlashB, "SG_Monsters", 0.48, randRange(0.88, 0.98), 0.0, 0.65, ROLL.FoleyClose)
					playTrackedCharSound(character, session, ids.TraumaCartilageRip, "SG_Monsters", 0.36, randRange(0.96, 1.08), 3.04, 0.65, ROLL.FoleyClose)
				end)
				scheduleLoopBeat(1.18, function()
					playTrackedCharSound(character, session, ids.FleshSlashD, "SG_Monsters", 0.50, randRange(0.82, 0.92), 0.0, 0.70, ROLL.FoleyClose)
					playTrackedCharSound(character, session, ids.HoundBiteSnap, "SG_Monsters", 0.32, randRange(0.84, 0.94), 0.0, 0.55, ROLL.FoleyClose)
				end)
				task.wait(1.80)
			elseif normalized == "Rob" then
				if (cycleIdx % 2) == 1 then
					playTrackedCharSound(character, session, ids.MedZipperFast, "SG_Vitals", 0.56, randRange(1.02, 1.12), 0.20, 0.50, ROLL.TacticalFoley)
					playTrackedCharSound(character, session, ids.FoleySatchelRummageA, "SG_Vitals", 0.60, randRange(0.96, 1.06), 0.28, 0.55, ROLL.TacticalFoley)
				else
					playTrackedCharSound(character, session, ids.FoleySatchelRummageB, "SG_Vitals", 0.58, randRange(0.98, 1.08), 0.34, 0.55, ROLL.TacticalFoley)
					playTrackedCharSound(character, session, ids.FoleyGearBuckles, "SG_Vitals", 0.44, randRange(1.04, 1.14), 0.12, 0.45, ROLL.TacticalFoley)
				end
				task.wait(0.90)
			elseif normalized == "Reattach" then
				playTrackedCharSound(character, session, ids.MedSurgicalStapler, "SG_Vitals", 0.64, randRange(0.98, 1.08), 0.12, 0.40, ROLL.TacticalFoley)
				playTrackedCharSound(character, session, ids.MedVelcroStrapA, "SG_Vitals", 0.46, randRange(1.02, 1.12), 0.03, 0.30, ROLL.TacticalFoley)
				scheduleLoopBeat(0.36, function()
					playTrackedCharSound(character, session, ids.MedSurgicalStapler, "SG_Vitals", 0.58, randRange(1.08, 1.18), 0.12, 0.38, ROLL.TacticalFoley)
				end)
				task.wait(0.72)
			else
				break
			end
		end
	end)
end


return CharacterLoopAudio
