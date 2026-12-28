--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))

type SoundBusName = SoundAssets.SoundBusName
type RollOffPreset = SoundAssets.RollOffPreset
local ROLL = SoundAssets.RollOff

local AudioPool = {}

local preloaded = false
local busCache: { [SoundBusName]: SoundGroup } = {}
local preloadBankFolder: Folder? = nil
local templateBank: { [string]: Sound } = {}
local preloadedIds: { [string]: boolean } = {}
local pendingLazyBatch: { Instance } = {}
local lazyPreloadScheduled = false

type SpatialPoolChannel = {
	Attachment: Attachment,
	Sound: Sound,
	Token: number,
}

type UiPoolChannel = {
	Sound: Sound,
	Token: number,
}

local SPATIAL_POOL_SIZE = 20
local UI_POOL_SIZE = 8
local spatialPool: { SpatialPoolChannel } = {}
local spatialCursor = 1
local uiPool: { UiPoolChannel } = {}
local uiCursor = 1

-- Boot-critical subset (~22 assets) keeps join RAM spikes low on 3-4 GB mobile devices; all other banks lazy-preload on first use
local BOOT_PRELOAD_KEYS: { string } = table.freeze({
	"Swish",
	"HeavyWhoosh",
	"MetalHitA",
	"MetalImpact",
	"SteelDraw",
	"FleshSlashA",
	"BodyImpact",
	"HeartbeatLoop",
	"EkgBeep",
	"BreathExhale",
	"PistolFireA",
	"PistolFireB",
	"GunMechSnap",
	"GunDryFire",
	"GunEquip",
	"BulletHitFleshA",
	"BulletClothTapA",
	"BulletHitMetal",
	"BulletDirtCrispA",
	"MonsterFocusScan",
	"MonsterDodgeFlash",
	"MonsterPerfectDodge",
	"LootScrapGrab",
})
local heartbeatSound: Sound? = nil

local function randRange(minVal: number, maxVal: number): number
	return minVal + math.random() * (maxVal - minVal)
end

function AudioPool.GetBus(busName: SoundBusName): SoundGroup
	local cached = busCache[busName]
	if cached and cached.Parent == SoundService then
		return cached
	end
	local existing = SoundService:FindFirstChild(busName)
	if existing and existing:IsA("SoundGroup") then
		if busName == "SG_Monsters" and not existing:FindFirstChild("MonsterSafetyLimiter") then
			local limiter = Instance.new("CompressorSoundEffect")
			limiter.Name = "MonsterSafetyLimiter"
			limiter.Threshold = -10
			limiter.Ratio = 12
			limiter.Attack = 0.005
			limiter.Release = 0.12
			limiter.GainMakeup = 0
			limiter.Parent = existing
		end
		busCache[busName] = existing
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = busName
	group.Volume = (SoundAssets.BusDefaultVolumes :: { [string]: number })[busName] or 1.0
	if busName == "SG_Monsters" then
		-- Prevent multi-monster stacked roars/impacts from spiking past safe listening levels
		local limiter = Instance.new("CompressorSoundEffect")
		limiter.Name = "MonsterSafetyLimiter"
		limiter.Threshold = -10
		limiter.Ratio = 12
		limiter.Attack = 0.005
		limiter.Release = 0.12
		limiter.GainMakeup = 0
		limiter.Parent = group
	end
	group.Parent = SoundService
	busCache[busName] = group
	return group
end

local function ensureAllBuses()
	for _, busName in SoundAssets.BusList do
		AudioPool.GetBus(busName)
	end
end

local function ensurePreloadBank(): Folder
	local existing = preloadBankFolder
	if existing and existing.Parent == SoundService then
		return existing
	end
	local found = SoundService:FindFirstChild("CombatAudioPreloadBank")
	if found and found:IsA("Folder") then
		preloadBankFolder = found
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = "CombatAudioPreloadBank"
	folder.Parent = SoundService
	preloadBankFolder = folder
	return folder
end

local function createOrCloneSound(soundId: string): Sound
	local tpl = templateBank[soundId]
	if tpl and tpl.Parent then
		return tpl:Clone()
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	return s
end

local function queueLazyPreload(soundId: string)
	if soundId == "" or preloadedIds[soundId] then
		return
	end
	preloadedIds[soundId] = true
	local bank = ensurePreloadBank()
	local tpl = templateBank[soundId]
	if not tpl or not tpl.Parent then
		local s = Instance.new("Sound")
		s.Name = "Tpl_Lazy_" .. tostring(#pendingLazyBatch + 1)
		s.SoundId = soundId
		s.Volume = 0.0
		s.Looped = false
		s.Parent = bank
		templateBank[soundId] = s
		tpl = s
	end
	table.insert(pendingLazyBatch, tpl)
	if not lazyPreloadScheduled then
		lazyPreloadScheduled = true
		task.delay(0.12, function()
			lazyPreloadScheduled = false
			if #pendingLazyBatch == 0 then
				return
			end
			local batch = table.clone(pendingLazyBatch)
			table.clear(pendingLazyBatch)
			pcall(function()
				ContentProvider:PreloadAsync(batch)
			end)
		end)
	end
end

local function acquireSpatialChannel(terrain: Terrain): SpatialPoolChannel
	for _, existing in spatialPool do
		if not existing.Sound.IsPlaying then
			if existing.Attachment.Parent ~= terrain then
				existing.Attachment.Parent = terrain
			end
			return existing
		end
	end
	if #spatialPool < SPATIAL_POOL_SIZE then
		local idx = #spatialPool + 1
		local att = Instance.new("Attachment")
		att.Name = "CombatSfxPool_" .. tostring(idx)
		att.Parent = terrain
		local snd = Instance.new("Sound")
		snd.Name = "PooledSpatialSfx"
		snd.Looped = false
		snd.Parent = att
		local ch: SpatialPoolChannel = {
			Attachment = att,
			Sound = snd,
			Token = 0,
		}
		table.insert(spatialPool, ch)
		return ch
	end
	local ch = spatialPool[spatialCursor]
	spatialCursor = (spatialCursor % SPATIAL_POOL_SIZE) + 1
	if ch.Attachment.Parent ~= terrain then
		ch.Attachment.Parent = terrain
	end
	return ch
end

local function acquireUiChannel(): UiPoolChannel
	for _, existing in uiPool do
		if not existing.Sound.IsPlaying then
			if existing.Sound.Parent ~= SoundService then
				existing.Sound.Parent = SoundService
			end
			return existing
		end
	end
	if #uiPool < UI_POOL_SIZE then
		local idx = #uiPool + 1
		local snd = Instance.new("Sound")
		snd.Name = "CombatUiSfxPool_" .. tostring(idx)
		snd.Looped = false
		snd.Parent = SoundService
		local ch: UiPoolChannel = {
			Sound = snd,
			Token = 0,
		}
		table.insert(uiPool, ch)
		return ch
	end
	local ch = uiPool[uiCursor]
	uiCursor = (uiCursor % UI_POOL_SIZE) + 1
	if ch.Sound.Parent ~= SoundService then
		ch.Sound.Parent = SoundService
	end
	return ch
end

local function seekAndPlayPooledSound(sound: Sound, getCurrentToken: () -> number, myToken: number, timePosition: number?)
	local seekSec = if timePosition and timePosition > 0.0 then timePosition else 0.0
	if seekSec > 0.0 and not sound.IsLoaded then
		sound.TimePosition = 0.0
		sound.Loaded:Once(function()
			if getCurrentToken() == myToken and sound.Parent then
				sound.TimePosition = seekSec
			end
		end)
	else
		sound.TimePosition = seekSec
	end
	sound:Play()
end

local function playOneShotOnBus(
	soundId: string,
	busName: SoundBusName,
	pos: Vector3?,
	volume: number,
	pitch: number,
	timePosition: number?,
	maxDurationSec: number?,
	rollOff: RollOffPreset?
)
	if soundId == "" then
		return
	end
	queueLazyPreload(soundId)
	local lifetime = maxDurationSec or 2.2
	local preset = rollOff or ROLL.CombatClose
	local clampedPitch = math.clamp(pitch, 0.4, 2.2)
	local busGroup = AudioPool.GetBus(busName)

	local terrain = Workspace.Terrain
	if pos and terrain then
		local ch = acquireSpatialChannel(terrain)
		ch.Token += 1
		local myToken = ch.Token
		local sound = ch.Sound
		if sound.IsPlaying then
			sound:Stop()
		end
		ch.Attachment.WorldPosition = pos
		sound.SoundId = soundId
		sound.Volume = volume
		sound.PlaybackSpeed = clampedPitch
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = preset.Min
		sound.RollOffMaxDistance = preset.Max
		sound.SoundGroup = busGroup
		seekAndPlayPooledSound(sound, function()
			return ch.Token
		end, myToken, timePosition)
		if maxDurationSec ~= nil then
			task.delay(lifetime, function()
				if ch.Token == myToken and sound.IsPlaying then
					sound:Stop()
				end
			end)
		end
	else
		local ch = acquireUiChannel()
		ch.Token += 1
		local myToken = ch.Token
		local sound = ch.Sound
		if sound.IsPlaying then
			sound:Stop()
		end
		sound.SoundId = soundId
		sound.Volume = volume
		sound.PlaybackSpeed = clampedPitch
		sound.SoundGroup = busGroup
		seekAndPlayPooledSound(sound, function()
			return ch.Token
		end, myToken, timePosition)
		if maxDurationSec ~= nil then
			task.delay(lifetime, function()
				if ch.Token == myToken and sound.IsPlaying then
					sound:Stop()
				end
			end)
		end
	end
end

local function playDelayedOnBus(
	delaySec: number,
	soundId: string,
	busName: SoundBusName,
	pos: Vector3?,
	volume: number,
	pitch: number,
	maxDurationSec: number?,
	rollOff: RollOffPreset?,
	timePosition: number?
)
	local startPos = timePosition or 0.0
	if delaySec <= 0.0 then
		playOneShotOnBus(soundId, busName, pos, volume, pitch, startPos, maxDurationSec, rollOff)
		return
	end
	task.delay(delaySec, function()
		playOneShotOnBus(soundId, busName, pos, volume, pitch, startPos, maxDurationSec, rollOff)
	end)
end

function AudioPool.PlaySpatialOnBus(
	soundId: string,
	busName: SoundBusName,
	pos: Vector3,
	volume: number,
	pitch: number,
	minDist: number,
	maxDist: number,
	maxDurationSec: number?
)
	playOneShotOnBus(soundId, busName, pos, volume, pitch, 0.0, maxDurationSec, { Min = minDist, Max = maxDist })
end

local function playOneShot(
	soundId: string,
	pos: Vector3?,
	volume: number,
	pitch: number,
	timePosition: number?,
	maxDurationSec: number?
)
	playOneShotOnBus(soundId, "SG_MeleeDuel", pos, volume, pitch, timePosition, maxDurationSec, ROLL.CombatClose)
end

local function ensureHeartbeatSound(): Sound
	local existing = heartbeatSound
	if existing and existing.Parent then
		return existing
	end
	local s = Instance.new("Sound")
	s.Name = "DuelLowEnergyHeartbeat"
	s.SoundId = SoundAssets.Ids.HeartbeatLoop
	s.Looped = true
	s.Volume = 0.0
	s.PlaybackSpeed = 0.96
	s.SoundGroup = AudioPool.GetBus("SG_Vitals")
	s.Parent = SoundService
	heartbeatSound = s
	return s
end

-- Preload only the 22 boot-critical combat/UI sounds at join; remaining weapon/monster banks stream on first use
function AudioPool.Preload()
	ensureAllBuses()
	if preloaded then
		return
	end
	preloaded = true
	local bank = ensurePreloadBank()
	for _, ch in bank:GetChildren() do
		if ch:IsA("Sound") and ch.SoundId ~= "" then
			templateBank[ch.SoundId] = ch
			preloadedIds[ch.SoundId] = true
		end
	end
	local bootAssets: { Instance } = {}
	local ids = SoundAssets.Ids :: { [string]: string }
	for _, key in BOOT_PRELOAD_KEYS do
		local id = ids[key]
		if typeof(id) == "string" and id ~= "" and not templateBank[id] then
			local s = Instance.new("Sound")
			s.Name = "Tpl_" .. key
			s.SoundId = id
			s.Volume = 0.0
			s.Looped = false
			s.Parent = bank
			templateBank[id] = s
			preloadedIds[id] = true
			table.insert(bootAssets, s)
		end
	end
	task.spawn(function()
		if #bootAssets > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(bootAssets)
			end)
		end
	end)
end

-- Warm weapon-specific fire, reload, and shell transients ahead of the first trigger pull upon equipping
function AudioPool.PreloadWeaponBank(weaponId: string)
	local ids = SoundAssets.Ids
	queueLazyPreload(ids.GunOutdoorTail)
	queueLazyPreload(ids.ShellCasingDrop)
	queueLazyPreload(ids.GunMagOut)
	queueLazyPreload(ids.GunMagIn)
	queueLazyPreload(ids.GunSlideRack)
	if weaponId == "BlockShotgun" then
		queueLazyPreload(ids.ShotgunFireCore)
		queueLazyPreload(ids.ShotgunFireHeavyA)
		queueLazyPreload(ids.ShotgunFireHeavyB)
		queueLazyPreload(ids.ShotgunPumpBack)
		queueLazyPreload(ids.ShotgunPumpForward)
		queueLazyPreload(ids.GunShellInsert)
	elseif weaponId == "BlockSMG" then
		queueLazyPreload(ids.SMGFireA)
		queueLazyPreload(ids.SMGFireB)
		queueLazyPreload(ids.GunBoltSlap)
	elseif weaponId == "HeavySniper" or weaponId == "FrontierRifle" then
		queueLazyPreload(ids.ShotgunFireHeavyA)
		queueLazyPreload(ids.GunBoltSlap)
		queueLazyPreload(ids.GunLatchClick)
	end
end

-- Warm species audio bank as soon as a monster streams into MonsterAnimClient range
function AudioPool.PreloadMonsterBank(speciesId: string?)
	local ids = SoundAssets.Ids
	queueLazyPreload(ids.MonsterDeflect)
	queueLazyPreload(ids.MonsterBodyHit)
	queueLazyPreload(ids.MonsterPartTear)
	queueLazyPreload(ids.MonsterWeakpointCrit)
	if speciesId == "ArmoredBehemoth" then
		queueLazyPreload(ids.BehemothAggro)
		queueLazyPreload(ids.BehemothFootstepHeavy)
		queueLazyPreload(ids.BehemothArmorClank)
		queueLazyPreload(ids.BehemothTelegraphMelee)
		queueLazyPreload(ids.BehemothTelegraphCharge)
		queueLazyPreload(ids.BehemothGroundSlam)
	else
		queueLazyPreload(ids.HoundAggro)
		queueLazyPreload(ids.HoundFootstepFront)
		queueLazyPreload(ids.HoundFootstepRear)
		queueLazyPreload(ids.HoundTelegraphMelee)
		queueLazyPreload(ids.HoundBiteSnap)
	end
end


AudioPool.createOrCloneSound = createOrCloneSound
AudioPool.playOneShotOnBus = playOneShotOnBus
AudioPool.playDelayedOnBus = playDelayedOnBus
AudioPool.playOneShot = playOneShot
AudioPool.ensureHeartbeatSound = ensureHeartbeatSound

return AudioPool
