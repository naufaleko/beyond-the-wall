--!strict
-- Thin bootstrap for the modular server-authoritative weapon combat service.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local WeaponsConfig = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController'):WaitForChild('Config'))
local CombatHandlers = require(script:WaitForChild('CombatHandlers'))
local SkillHandlers = require(script:WaitForChild('SkillHandlers'))

local remotes = ReplicatedStorage:FindFirstChild('WeaponRemotes')
if not remotes then
	remotes = Instance.new('Folder')
	remotes.Name = 'WeaponRemotes'
	remotes.Parent = ReplicatedStorage
end

local function ensureRemote(name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new('RemoteEvent')
		r.Name = name
		r.Parent = remotes
	end
	return r
end

local hitRemote = ensureRemote('WeaponHit')
local slamRemote = ensureRemote('WeaponSlam')
local vfxBroadcast = ensureRemote('WeaponVFXBroadcast')
local skillRemote = ensureRemote('WeaponSkill')
local actionRemote = ensureRemote('WeaponAction')

local ALLOWED_ACTIONS: { [string]: boolean } = {
	combo = true,
	slamStart = true,
	diveStart = true,
	diveLand = true,
	skillStart = true,
	skillCast = true,
	cancel = true,
}

local actionRateWindow: { [Player]: { start: number, count: number } } = {}

actionRemote.OnServerEvent:Connect(function(player, action, weaponId, arg)
	if type(action) ~= 'string' or not ALLOWED_ACTIONS[action] then
		return
	end
	if type(weaponId) ~= 'string' or not WeaponsConfig.weapons[weaponId] then
		return
	end
	local ch = player.Character
	if not ch or not ch.Parent then
		return
	end
	local now = os.clock()
	local bucket = actionRateWindow[player]
	if not bucket or now - bucket.start >= 1.0 then
		bucket = { start = now, count = 0 }
		actionRateWindow[player] = bucket
	end
	bucket.count += 1
	if bucket.count > 16 then
		return
	end
	local safeArg = if type(arg) == 'number' and arg == arg then math.clamp(arg, 0, 10) else 0
	actionRemote:FireAllClients(player, action, weaponId, safeArg)
end)

Players.PlayerRemoving:Connect(function(player)
	actionRateWindow[player] = nil
end)

-- Skip DummyArena.boot() in Test-map city map so test dummies do not clutter the world.
CombatHandlers.bind(hitRemote, slamRemote, vfxBroadcast)
SkillHandlers.bind(skillRemote, vfxBroadcast)

