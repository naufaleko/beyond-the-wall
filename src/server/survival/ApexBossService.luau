--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local ApexBossConfig = require(SurvivalShared:WaitForChild("ApexBossConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local MissionService = require(script.Parent:WaitForChild("MissionService"))
local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))

type ApexBossPhase = ApexBossConfig.ApexBossPhase
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

local ATTR = SurvivalTypes.Attributes
local BEACON_IDLE_COLOR = Color3.fromRGB(235, 118, 36)
local BEACON_FIGHT_COLOR = Color3.fromRGB(226, 62, 62)
local BEACON_WON_COLOR = Color3.fromRGB(67, 176, 122)

local ApexBossService = {}

local started = false
local phase: ApexBossPhase = "Idle"
local beaconPos = Vector3.new(ApexBossConfig.BeaconXZ.X, 40.0, ApexBossConfig.BeaconXZ.Y)
local beaconPrompt: ProximityPrompt? = nil
local beaconBeam: BasePart? = nil
local remotesRef: SurvivalRemoteBundle? = nil
local rewardXp: ((player: Player, breakerXp: number, scoutXp: number) -> ())? = nil

local activeBoss: Model? = nil
local activeSlotId: string? = nil
local contributors: { [Player]: boolean } = {}

local function toast(player: Player, category: string, message: string)
	if remotesRef and player.Parent then
		remotesRef.SurvivalToast:FireClient(player, category, message)
	end
end

local function isInArena(player: Player): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return hrp ~= nil
		and hrp:IsA("BasePart")
		and (hrp.Position - ApexBossConfig.ArenaCenter).Magnitude <= ApexBossConfig.ArenaRadiusStuds
end

local function toastArena(category: string, message: string)
	for _, player in Players:GetPlayers() do
		if isInArena(player) then
			toast(player, category, message)
		end
	end
end

local function isStanding(player: Player): boolean
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum or hum.Health <= 0 or char:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return false
	end
	local downed = LimbHealthService.IsDowned(char)
	return not downed
end

local function setPhase(nextPhase: ApexBossPhase, endsAt: number?)
	phase = nextPhase
	Workspace:SetAttribute(ApexBossConfig.EndsAtAttribute, endsAt)
	Workspace:SetAttribute(ApexBossConfig.PhaseAttribute, nextPhase)
	if beaconPrompt then
		beaconPrompt.Enabled = nextPhase == "Idle"
	end
	if beaconBeam then
		beaconBeam.Color = if nextPhase == "Fight"
			then BEACON_FIGHT_COLOR
			elseif nextPhase == "Won" then BEACON_WON_COLOR
			else BEACON_IDLE_COLOR
	end
end

local function despawnBoss()
	local slotId = activeSlotId
	activeSlotId = nil
	activeBoss = nil
	if slotId then
		MonsterAiService.DespawnEncounterMonster(slotId)
	end
end

local function grantRewards()
	for player in contributors do
		if player.Parent then
			if rewardXp then
				rewardXp(player, ApexBossConfig.RewardBreakerXp, ApexBossConfig.RewardScoutXp)
			end
			toast(
				player,
				"Mastery",
				string.format(
					"%s defeated: +%d Breaker XP, +%d Scout XP.",
					ApexBossConfig.DisplayName,
					ApexBossConfig.RewardBreakerXp,
					ApexBossConfig.RewardScoutXp
				)
			)
		end
	end
end

local function finishFight(result: ApexBossPhase)
	if result == "Won" then
		grantRewards()
	else
		despawnBoss()
		toastArena(
			"Danger",
			if result == "TimedOut"
				then "Time ran out and the boss left. Use the beacon to try again."
				elseif result == "Wiped" then "Everyone went down and the boss left. Use the beacon to try again."
				else "The boss fight was cancelled. Use the beacon to try again."
		)
	end
	table.clear(contributors)
	activeBoss = nil
	setPhase(result, nil)
	task.delay(ApexBossConfig.CooldownSec, function()
		setPhase("Idle", nil)
	end)
end

local function runFight(boss: Model, startedAt: number, endsAt: number)
	local lastStandingAt = os.clock()
	while true do
		task.wait(0.5)
		if boss:GetAttribute(ATTR.MonsterAlive) == false then
			finishFight("Won")
			return
		end
		if not boss.Parent then
			finishFight("Cancelled")
			return
		end
		if Workspace:GetServerTimeNow() >= endsAt then
			finishFight("TimedOut")
			return
		end

		for _, player in Players:GetPlayers() do
			if isInArena(player) then
				if isStanding(player) then
					lastStandingAt = os.clock()
				end
				local revivedAt = player:GetAttribute(ATTR.LastReviveGivenAt)
				if typeof(revivedAt) == "number" and revivedAt >= startedAt then
					contributors[player] = true
				end
			end
		end
		if os.clock() - lastStandingAt > ApexBossConfig.WipeGraceSec then
			finishFight("Wiped")
			return
		end
	end
end

local function sampleGroundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 600.0, z), Vector3.new(0, -1200.0, 0), params)
	return if hit then hit.Position.Y else 24.0
end

local function startFight(initiator: Player)
	if phase ~= "Idle" then
		return
	end
	if MissionService.GetUnlockedRings(initiator) < ApexBossConfig.RequiredUnlockedRings then
		toast(initiator, "Danger", "Finish the Ring 1, Ring 2, and Ring 3 missions before you summon this boss.")
		return
	end

	-- Clears a leftover corpse from the previous win
	despawnBoss()
	table.clear(contributors)

	local spawnXZ = ApexBossConfig.BossSpawnXZ
	local ok, slotId, boss = pcall(
		MonsterAiService.SpawnEncounterMonster,
		ApexBossConfig.SpeciesId,
		Vector3.new(spawnXZ.X, sampleGroundY(spawnXZ.X, spawnXZ.Y) + 4.0, spawnXZ.Y),
		0
	)
	if not ok or not slotId or not boss then
		if ok and slotId then
			MonsterAiService.DespawnEncounterMonster(slotId)
		end
		warn("[ApexBossService] Boss failed to spawn: " .. tostring(slotId))
		toast(initiator, "Danger", "The boss could not be summoned. Try the beacon again.")
		return
	end

	activeSlotId = slotId
	activeBoss = boss
	local startedAt = Workspace:GetServerTimeNow()
	local endsAt = startedAt + ApexBossConfig.TimeLimitSec
	setPhase("Fight", endsAt)
	task.spawn(runFight, boss, startedAt, endsAt)
end

local function makeBeaconPart(model: Model, name: string, size: Vector3, offsetY: number, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CFrame = CFrame.new(beaconPos + Vector3.new(0, offsetY, 0))
	part.Parent = model
	return part
end

local function buildBeacon()
	beaconPos = Vector3.new(
		ApexBossConfig.BeaconXZ.X,
		sampleGroundY(ApexBossConfig.BeaconXZ.X, ApexBossConfig.BeaconXZ.Y),
		ApexBossConfig.BeaconXZ.Y
	)

	local model = Instance.new("Model")
	model.Name = "ApexBossBeacon"
	model.PrimaryPart =
		makeBeaconPart(model, "BeaconPad", Vector3.new(10.0, 1.2, 10.0), 0.6, Color3.fromRGB(30, 36, 44), Enum.Material.Metal)
	local core = makeBeaconPart(model, "BeaconCore", Vector3.new(2.2, 7.5, 2.2), 4.8, BEACON_IDLE_COLOR, Enum.Material.Neon)
	local beam = makeBeaconPart(model, "BeaconSkyBeam", Vector3.new(1.2, 240.0, 1.2), 124.0, BEACON_IDLE_COLOR, Enum.Material.Neon)
	beam.Transparency = 0.58
	beam.CanCollide = false
	beam.CanQuery = false
	beaconBeam = beam

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ApexBossPrompt"
	prompt.ActionText = "Summon boss"
	prompt.ObjectText = ApexBossConfig.DisplayName
	prompt.HoldDuration = 1.2
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = core
	prompt.Triggered:Connect(startFight)
	beaconPrompt = prompt

	model.Parent = Workspace
end

function ApexBossService.SetRewardXpCallback(fn: (player: Player, breakerXp: number, scoutXp: number) -> ())
	rewardXp = fn
end

function ApexBossService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes
	setPhase("Idle", nil)

	MonsterComponentService.AddDamageListener(function(model: Model, attacker: Player?)
		if attacker and model == activeBoss then
			contributors[attacker] = true
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		contributors[player] = nil
	end)

	buildBeacon()
end

return ApexBossService
