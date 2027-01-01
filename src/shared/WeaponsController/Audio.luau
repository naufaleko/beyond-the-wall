--!strict
-- 3D positional weapon SFX powered by Roblox Audio API (AudioPlayer -> Wire -> AudioEmitter).
local Debris = game:GetService('Debris')
local SoundService = game:GetService('SoundService')
local Config = require(script.Parent.Config)

pcall(function()
	SoundService.DefaultListenerLocation = Enum.ListenerLocation.Camera
end)

local Audio = {}
local lastPick = {}

local function pick(list, key)
	if not list or #list == 0 then return nil end
	if #list == 1 then return list[1] end
	local prev = lastPick[key]
	local idx = math.random(1, #list)
	if idx == prev then
		idx = (idx % #list) + 1
	end
	lastPick[key] = idx
	return list[idx]
end

local function spawnOneShot(position, assetId, volume, speed, lifetime)
	if not assetId then return end
	local anchor = Instance.new('Attachment')
	anchor.Name = 'WeaponSFX'
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain

	local emitter = Instance.new('AudioEmitter')
	emitter.Parent = anchor
	pcall(function()
		emitter:SetDistanceAttenuation({ [0] = 1, [32] = 0.65, [95] = 0 })
	end)

	local player = Instance.new('AudioPlayer')
	player.Volume = volume or 0.9
	player.PlaybackSpeed = speed or 1.0
	player.Looping = false
	local okAsset = pcall(function()
		player.Asset = assetId
	end)
	if not okAsset then
		pcall(function()
			player.AssetId = assetId
		end)
	end
	player.Parent = anchor

	local wire = Instance.new('Wire')
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = anchor

	pcall(function()
		player:Play()
	end)
	Debris:AddItem(anchor, lifetime or 2.8)
end

-- Subtle heavy air-shift / heave played as heavy weapons coil into windup.
function Audio.playWindup(position, mass)
	local m = mass or 16
	if m < 14 then return end
	local id = pick(Config.sfx.swing.heavy, 'windup_heavy')
	local pitch = math.clamp(0.76 - (m - 14) * 0.010, 0.54, 0.76) * (0.96 + math.random() * 0.08)
	local vol = math.clamp(0.22 + (m - 14) * 0.006, 0.22, 0.34)
	spawnOneShot(position, id, vol, pitch, 1.8)
end

function Audio.playSwing(position, bank, mass)
	local m = mass or 16
	local list = Config.sfx.swing[bank or 'heavy'] or Config.sfx.swing.heavy
	local id = pick(list, 'swing_' .. (bank or 'heavy'))
	local pitch = math.clamp(1.18 - m * 0.013, 0.68, 1.24) * (0.95 + math.random() * 0.10)
	local vol = if bank == 'energy' then 0.88 else math.clamp(0.90 + (m - 14) * 0.008, 0.88, 1.08)
	spawnOneShot(position, id, vol, pitch, 2.2)

	-- Add low-end air-tear body layer on heavy weapons or energy finishers so weight reads clearly.
	if bank == 'energy' then
		local eId = pick(Config.sfx.swing.heavy, 'swing_layer')
		spawnOneShot(position, eId, 0.56, pitch * 0.86, 2.2)
	elseif m >= 17 then
		local subId = pick(Config.sfx.swing.heavy, 'swing_weight_sub')
		spawnOneShot(position, subId, 0.48, pitch * 0.76, 2.2)
	end
end

function Audio.playHit(position, element, heavy)
	local bank = if element == 'Arc Shock' or element == 'Astral Override' then 'shock'
		elseif heavy then 'heavy' else 'metal'
	local list = Config.sfx.hit[bank] or Config.sfx.hit.metal
	local id = pick(list, 'hit_' .. bank)
	spawnOneShot(position, id, if bank == 'metal' then 1.45 elseif heavy then 1.05 else 1.2, 0.92 + math.random() * 0.18, 2.4)
	-- Low body thud under every hit: the part that makes it feel like it landed.
	spawnOneShot(position, pick(Config.sfx.slam.deep, 'hit_thud'), if heavy then 0.9 else 0.5, if heavy then 1.25 else 1.6, 2.2)
	if heavy then
		local subId = pick(Config.sfx.hit.metal, 'hit_metal_sub')
		spawnOneShot(position, subId, 0.95, 0.78 + math.random() * 0.12, 2.2)
	end
end

-- Rising charge: a low rumble, pulses that speed up and climb in pitch, and a cue at full power.
function Audio.chargeLoop(part)
	local RunService = game:GetService('RunService')
	local bank = Config.sfx.charge
	local level, clock, full, alive = 0, 0, false, true
	local conn
	local function stop()
		if not alive then return end
		alive = false
		conn:Disconnect()
	end
	spawnOneShot(part.Position, pick(bank.rumble, 'charge_rumble'), 0.55, 0.55, 2.0)
	conn = RunService.Heartbeat:Connect(function(dt)
		if not part.Parent then stop() return end
		clock -= dt
		if clock <= 0 then
			clock = 0.3 - 0.18 * level
			spawnOneShot(part.Position, pick(bank.pulse, 'charge_pulse'), 0.15 + 0.23 * level, 0.6 + 0.85 * level, 1.0)
		end
		if level >= 1 and not full then
			full = true
			spawnOneShot(part.Position, pick(bank.full, 'charge_full'), 1.0, 1.7, 1.6)
		end
	end)
	return function(x) level = math.clamp(x, 0, 1) end, stop
end

-- Blade on blade (Duel block): the metal ring without the body thud.
function Audio.playClash(position, heavy)
	local id = pick(Config.sfx.hit.metal, 'clash_metal')
	spawnOneShot(position, id, if heavy then 1.8 else 1.45, if heavy then 0.84 else 1.05, 2.4)
	if heavy then
		spawnOneShot(position, pick(Config.sfx.hit.heavy, 'clash_heavy'), 0.6, 0.9 + math.random() * 0.1, 2.2)
	end
end

-- Duel parry: a high, bright ring that cannot be mistaken for a block.
function Audio.playParry(position)
	spawnOneShot(position, pick(Config.sfx.hit.metal, 'parry_metal'), 1.8, 1.32 + math.random() * 0.08, 2.4)
	spawnOneShot(position, pick(Config.sfx.charge.full, 'parry_ring'), 0.9, 1.7, 1.6)
end

function Audio.playShieldBreak(position)
	Audio.playHit(position, nil, true)
	Audio.playSlam(position, 0.8)
end

function Audio.playSlam(position, scale)
	local s = math.clamp(scale or 1.0, 0.5, 2.2)
	local rockId = pick(Config.sfx.slam.rock, 'slam_rock')
	local deepId = pick(Config.sfx.slam.deep, 'slam_deep')
	spawnOneShot(position, rockId, math.min(2.1, 1.45 * s), math.clamp(1.06 - s * 0.10, 0.72, 1.12), 3.4)
	spawnOneShot(position, deepId, math.min(1.25, 0.80 * s), math.clamp(0.96 - s * 0.08, 0.68, 1.06), 3.4)
end

function Audio.playEquip(position)
	local id = pick(Config.sfx.equip, 'equip')
	spawnOneShot(position, id, 0.65, 0.96 + math.random() * 0.08, 1.8)
end

return Audio

