--!strict
-- Thin bootstrap for the modular server-authoritative weapon combat service.
local ReplicatedStorage = game:GetService('ReplicatedStorage')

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

-- Skip DummyArena.boot() in Test-map city map so test dummies do not clutter the world.
CombatHandlers.bind(hitRemote, slamRemote, vfxBroadcast)
SkillHandlers.bind(skillRemote, vfxBroadcast)

