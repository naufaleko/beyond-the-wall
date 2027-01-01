--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))
local SoundVariants = require(Shared:WaitForChild("SoundVariants"))

type SoundBusName = SoundAssets.SoundBusName
type RollOffPreset = SoundAssets.RollOffPreset
local ROLL = SoundAssets.RollOff

local AudioPool = {}

local preloaded = false
local busCache: { [SoundBusName]: SoundGroup } = {}
local preloadBankFolder: Folder? = nil
local templateBank: { [string]: Sound } = {}
local preloadedIds: { [string]: boolean } = {}
local preloadedVariantGroups: { [string]: boolean } = {}
local pendingLazyBatch: { Instance } = {}
local lazyPreloadScheduled = false

type SpatialPoolChannel = {
	Attachment: Attachment,
	Sound: Sound,
	Token: number,
	FadeTween: Tween?,
}

type UiPoolChannel = {
	Sound: Sound,
	Token: number,
	FadeTween: Tween?,
}

local SPATIAL_POOL_SIZE = 32
local UI_POOL_SIZE = 8
local FADE_OUT_SEC = 0.07
local spatialPool: { SpatialPoolChannel } = {}
local spatialCursor = 1
local uiPool: { UiPoolChannel } = {}
local uiCursor = 1

-- Boot-critical subset keeps join RAM spikes low on 3-4 GB mobile devices; all other banks lazy-preload on first use
local BOOT_PRELOAD_KEYS: { string } = table.freeze({
	"Swish",
	"HeavyWhoosh",
	"MetalHitA",
	"MetalImpact",
	"SteelDraw",
	"FleshSlashA",
	"BodyImpact",
	"ImpactLow",
	"HeartbeatLoop",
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

local function ensureBusEffects(busName: SoundBusName, group: SoundGroup)
	if busName == "SG_Monsters" then
		if not group:FindFirstChild("MonsterSafetyLimiter") then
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
	elseif busName == "SG_Weapons" or busName == "SG_MeleeDuel" then
		if not group:FindFirstChild("CombatWeightEq") then
			local eq = Instance.new("EqualizerSoundEffect")
			eq.Name = "CombatWeightEq"
			eq.LowGain = 2
			eq.MidGain = -1.5
			eq.HighGain = 0
			eq.Parent = group
		end
		if not group:FindFirstChild("CombatGlue") then
			local comp = Instance.new("CompressorSoundEffect")
			comp.Name = "CombatGlue"
			comp.Threshold = -14
			comp.Ratio = 4
			comp.Attack = 0.004
			comp.Release = 0.12
			comp.GainMakeup = 0
			comp.Parent = group
		end
	end
end

function AudioPool.GetBus(busName: SoundBusName): SoundGroup
	local cached = busCache[busName]
	if cached and cached.Parent == SoundService then
		return cached
	end
	local existing = SoundService:FindFirstChild(busName)
	if existing and existing:IsA("SoundGroup") then
		ensureBusEffects(busName, existing)
		busCache[busName] = existing
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = busName
	group.Volume = (SoundAssets.BusDefaultVolumes :: { [string]: number })[busName] or 1.0
	ensureBusEffects(busName, group)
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
			FadeTween = nil,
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
			FadeTween = nil,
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

local function isVariantReady(id: string): boolean
	local tpl = templateBank[id]
	return tpl ~= nil and tpl.IsLoaded
end

local function preloadVariantsForPrimary(primaryId: string)
	if preloadedVariantGroups[primaryId] then
		return
	end
	preloadedVariantGroups[primaryId] = true
	local list = SoundVariants.ForPrimary(primaryId)
	if list then
		for _, variant in list do
			queueLazyPreload(variant.Id)
		end
	end
end

local function resolvePlayback(
	soundId: string,
	volume: number,
	pitch: number,
	timePosition: number?
): (string, number, number, number)
	local variant = SoundVariants.Pick(soundId, isVariantReady)
	if variant then
		preloadVariantsForPrimary(soundId)
		return variant.Id,
			volume * variant.Gain,
			math.clamp(pitch, SoundVariants.PITCH_MIN, SoundVariants.PITCH_MAX),
			variant.Seek
	end
	queueLazyPreload(soundId)
	return soundId, volume, math.clamp(pitch, 0.4, 2.2), timePosition or 0.0
end

local function scheduleChannelFade(
	sound: Sound,
	getCurrentToken: () -> number,
	myToken: number,
	setFadeTween: (Tween?) -> (),
	getFadeTween: () -> Tween?,
	lifetime: number
)
	local fadeStart = math.max(0.0, lifetime - FADE_OUT_SEC)
	local fadeDur = math.min(FADE_OUT_SEC, math.max(0.01, lifetime))
	local function beginFade()
		if getCurrentToken() ~= myToken or not sound.IsPlaying then
			return
		end
		local tw = TweenService:Create(
			sound,
			TweenInfo.new(fadeDur, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
			{ Volume = 0.0 }
		)
		setFadeTween(tw)
		tw.Completed:Connect(function(state: Enum.PlaybackState)
			if getFadeTween() == tw then
				setFadeTween(nil)
			end
			if state == Enum.PlaybackState.Completed and getCurrentToken() == myToken and sound.IsPlaying then
				sound:Stop()
			end
		end)
		tw:Play()
	end
	if fadeStart > 0.0 then
		task.delay(fadeStart, beginFade)
	else
		beginFade()
	end
end

-- Moves the pooled attachment instead of parenting it to the part: a despawned monster would destroy the channel
local function followPart(ch: SpatialPoolChannel, myToken: number, part: BasePart)
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function()
		if ch.Token ~= myToken or not ch.Sound.Playing or not part:IsDescendantOf(Workspace) then
			if connection then
				connection:Disconnect()
				connection = nil
			end
			return
		end
		ch.Attachment.WorldPosition = part.Position
	end)
end

local function playOneShotOnBus(
	soundId: string,
	busName: SoundBusName,
	pos: Vector3?,
	volume: number,
	pitch: number,
	timePosition: number?,
	maxDurationSec: number?,
	rollOff: RollOffPreset?,
	follow: BasePart?
)
	if soundId == "" then
		return
	end
	local resolvedId, resolvedVol, resolvedPitch, resolvedSeek = resolvePlayback(soundId, volume, pitch, timePosition)
	local lifetime = maxDurationSec or 2.2
	local preset = rollOff or ROLL.CombatClose
	local busGroup = AudioPool.GetBus(busName)

	local terrain = Workspace.Terrain
	if pos and terrain then
		local ch = acquireSpatialChannel(terrain)
		ch.Token += 1
		local myToken = ch.Token
		if ch.FadeTween then
			ch.FadeTween:Cancel()
			ch.FadeTween = nil
		end
		local sound = ch.Sound
		if sound.IsPlaying then
			sound:Stop()
		end
		ch.Attachment.WorldPosition = pos
		sound.SoundId = resolvedId
		sound.Volume = resolvedVol
		sound.PlaybackSpeed = resolvedPitch
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = preset.Min
		sound.RollOffMaxDistance = preset.Max
		sound.SoundGroup = busGroup
		seekAndPlayPooledSound(sound, function()
			return ch.Token
		end, myToken, resolvedSeek)
		if follow then
			followPart(ch, myToken, follow)
		end
		if maxDurationSec ~= nil then
			scheduleChannelFade(sound, function()
				return ch.Token
			end, myToken, function(tw: Tween?)
				ch.FadeTween = tw
			end, function()
				return ch.FadeTween
			end, lifetime)
		end
	else
		local ch = acquireUiChannel()
		ch.Token += 1
		local myToken = ch.Token
		if ch.FadeTween then
			ch.FadeTween:Cancel()
			ch.FadeTween = nil
		end
		local sound = ch.Sound
		if sound.IsPlaying then
			sound:Stop()
		end
		sound.SoundId = resolvedId
		sound.Volume = resolvedVol
		sound.PlaybackSpeed = resolvedPitch
		sound.SoundGroup = busGroup
		seekAndPlayPooledSound(sound, function()
			return ch.Token
		end, myToken, resolvedSeek)
		if maxDurationSec ~= nil then
			scheduleChannelFade(sound, function()
				return ch.Token
			end, myToken, function(tw: Tween?)
				ch.FadeTween = tw
			end, function()
				return ch.FadeTween
			end, lifetime)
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
	elseif weaponId == "HeavySniper" then
		queueLazyPreload(ids.SniperFire)
		queueLazyPreload(ids.RifleCrack)
		queueLazyPreload(ids.GunBoltSlap)
		queueLazyPreload(ids.GunLatchClick)
	elseif weaponId == "FrontierRifle" then
		queueLazyPreload(ids.RifleFire)
		queueLazyPreload(ids.RifleCrack)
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
	local species = if speciesId and (ids :: any)[speciesId .. "Roar"] then speciesId else "StalkerHound"
	for _, event in { "Roar", "Attack", "Strike", "Hurt", "Step", "Charge", "Spit", "Idle", "Death", "Sonar", "Roll", "Crash" } do
		local soundId = (ids :: any)[species .. event]
		-- Sonar, Roll and Crash belong to one species each
		if soundId then
			queueLazyPreload(soundId)
		end
	end
end


AudioPool.createOrCloneSound = createOrCloneSound
AudioPool.resolvePlayback = resolvePlayback
AudioPool.seekAndPlayPooledSound = seekAndPlayPooledSound
AudioPool.playOneShotOnBus = playOneShotOnBus
AudioPool.playDelayedOnBus = playDelayedOnBus
AudioPool.playOneShot = playOneShot
AudioPool.ensureHeartbeatSound = ensureHeartbeatSound

return AudioPool
