--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MasteryConfig = require(SurvivalShared:WaitForChild("MasteryConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type MasteryTrack = SurvivalTypes.MasteryTrack
type MasteryTrackProgress = SurvivalTypes.MasteryTrackProgress
type MasterySnapshot = SurvivalTypes.MasterySnapshot
type MasteryBonuses = SurvivalTypes.MasteryBonuses
type AgentStatId = SurvivalTypes.AgentStatId
type AgentStatAllocation = SurvivalTypes.AgentStatAllocation
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type PerkDefinition = MasteryConfig.PerkDefinition

type TrackState = {
	Level: number,
	Xp: number,
}

type PlayerMastery = {
	Tracks: { [string]: TrackState },
	ActivePerks: { string },
	AgentLevel: number,
	AgentXp: number,
	Stats: AgentStatAllocation,
}

local MasteryService = {}

local ATTR = SurvivalTypes.Attributes
local PERKS: { [string]: PerkDefinition } = MasteryConfig.Perks :: any

local profiles: { [Player]: PlayerMastery } = {}
local remotes: SurvivalRemoteBundle? = nil
local onProfileChangedCallbacks: { (player: Player) -> () } = {}
local started = false

local function computeTotalStatPoints(profile: PlayerMastery): number
	local total = MasteryConfig.StarterStatPoints
		+ math.max(0, profile.AgentLevel - 1) * MasteryConfig.StatPointsPerAgentLevel
	for _, track in MasteryConfig.TrackList do
		local st = profile.Tracks[track]
		if st and st.Level > 1 then
			total += (st.Level - 1) * MasteryConfig.StatPointsPerMasteryLevel
		end
	end
	return total
end

local function computeSpentStatPoints(stats: AgentStatAllocation): number
	return (stats.VIT or 0) + (stats.END or 0) + (stats.STR or 0) + (stats.PRC or 0) + (stats.AGI or 0)
end

local function computeAvailableStatPoints(profile: PlayerMastery): number
	return math.max(0, computeTotalStatPoints(profile) - computeSpentStatPoints(profile.Stats))
end

local function getProfile(player: Player): PlayerMastery
	local existing = profiles[player]
	if existing then
		return existing
	end
	local tracks: { [string]: TrackState } = {}
	for _, track in MasteryConfig.TrackList do
		tracks[track] = { Level = 1, Xp = 0 }
	end
	local profile: PlayerMastery = {
		Tracks = tracks,
		ActivePerks = {},
		AgentLevel = 1,
		AgentXp = 0,
		Stats = MasteryConfig.CreateDefaultStats(),
	}
	profiles[player] = profile
	return profile
end

local function toast(player: Player, category: string, message: string)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

function MasteryService.RegisterProfileChangedCallback(cb: (player: Player) -> ())
	table.insert(onProfileChangedCallbacks, cb)
end

function MasteryService.GetBonuses(player: Player): MasteryBonuses
	local bonuses = MasteryConfig.CreateDefaultBonuses()
	local profile = getProfile(player)
	for _, perkId in profile.ActivePerks do
		local perk = PERKS[perkId]
		if perk then
			bonuses.TearPowerMult += perk.TearPowerAdd or 0
			bonuses.ReviveSpeedMult += perk.ReviveSpeedAdd or 0
			bonuses.SplintHealBonus += perk.SplintHealAdd or 0
			bonuses.FocusRangeMult += perk.FocusRangeAdd or 0
			bonuses.BountyGoldMult += perk.BountyGoldAdd or 0
			bonuses.CarveBonusChance += perk.CarveBonusAdd or 0
			bonuses.ReloadSpeedMult += perk.ReloadSpeedAdd or 0
			bonuses.CoreStaggerMult += perk.CoreStaggerAdd or 0
			if perk.MedkitHealsBrokenLegs then
				bonuses.MedkitHealsBrokenLegs = true
			end
			if perk.TrackScanner then
				bonuses.TrackScanner = true
			end
			if perk.ShockwaveSmash then
				bonuses.ShockwaveSmash = true
			end
			if perk.AdrenalineTriage then
				bonuses.AdrenalineTriage = true
			end
			if perk.WardenMomentum then
				bonuses.WardenMomentum = true
			end
			if perk.SalvageRecycler then
				bonuses.SalvageRecycler = true
			end
			bonuses.GunRecoilMult = math.clamp(bonuses.GunRecoilMult + (perk.GunRecoilMultDelta or 0), 0.45, 1.5)
			bonuses.CoreCritBonusMult += perk.CoreCritBonusAdd or 0
			bonuses.BanditDamageReduction = math.clamp(
				bonuses.BanditDamageReduction + (perk.BanditDamageReductionAdd or 0),
				0.0,
				0.55
			)
			bonuses.MedCapacityBonus += perk.MedCapacityBonusAdd or 0
			bonuses.ArmorEfficiencyMult += perk.ArmorEfficiencyAdd or 0
		end
	end
	MasteryConfig.ApplyStatsToBonuses(bonuses, profile.Stats)
	return bonuses
end

local function applyCharacterStatAttributes(player: Player)
	local profile = getProfile(player)
	local bonuses = MasteryService.GetBonuses(player)
	player:SetAttribute(ATTR.AgentLevel, profile.AgentLevel)
	player:SetAttribute("SurvivalFocusRangeMult", bonuses.FocusRangeMult)
	player:SetAttribute("SurvivalTrackScanner", bonuses.TrackScanner)

	local char = player.Character
	if char and char.Parent then
		char:SetAttribute(ATTR.AgentLevel, profile.AgentLevel)
		char:SetAttribute(ATTR.MaxVitality, math.floor(100 + bonuses.MaxVitalityAdd + 0.5))
		char:SetAttribute(ATTR.MaxStamina, math.floor(100 + bonuses.MaxStaminaAdd + 0.5))
		char:SetAttribute("SurvivalBleedResistMult", bonuses.BleedResistMult)
		char:SetAttribute("SurvivalFractureResistMult", bonuses.FractureResistMult)
		char:SetAttribute("SurvivalBanditDamageReduction", bonuses.BanditDamageReduction)
		char:SetAttribute(ATTR.GunRecoilMult, bonuses.GunRecoilMult)
	end

	for _, cb in onProfileChangedCallbacks do
		task.spawn(cb, player)
	end
end

function MasteryService.GetSnapshot(player: Player): MasterySnapshot
	local profile = getProfile(player)
	local tracks: { [MasteryTrack]: MasteryTrackProgress } = {}
	for _, track in MasteryConfig.TrackList do
		local state = profile.Tracks[track]
		local level = if state then state.Level else 1
		tracks[track] = {
			Level = level,
			Xp = if state then state.Xp else 0,
			NextLevelXp = if level >= MasteryConfig.MaxLevel then 0 else MasteryConfig.GetXpForNextLevel(level),
		}
	end
	local agentLv = profile.AgentLevel
	return {
		Tracks = tracks,
		ActivePerks = table.clone(profile.ActivePerks),
		AgentLevel = agentLv,
		AgentXp = profile.AgentXp,
		AgentNextXp = if agentLv >= MasteryConfig.MaxAgentLevel
			then 0
			else MasteryConfig.GetAgentXpForNextLevel(agentLv),
		StatPointsAvailable = computeAvailableStatPoints(profile),
		StatPointsTotal = computeTotalStatPoints(profile),
		Stats = {
			VIT = profile.Stats.VIT,
			END = profile.Stats.END,
			STR = profile.Stats.STR,
			PRC = profile.Stats.PRC,
			AGI = profile.Stats.AGI,
		},
	}
end

local function syncPlayer(player: Player)
	applyCharacterStatAttributes(player)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.MasterySync:FireClient(player, MasteryService.GetSnapshot(player))
	end
end

function MasteryService.GetLevel(player: Player, track: MasteryTrack): number
	local state = getProfile(player).Tracks[track]
	return if state then state.Level else 1
end

function MasteryService.AddXp(player: Player, track: MasteryTrack, amount: number)
	if not player.Parent or not MasteryConfig.IsValidTrack(track) then
		return
	end
	if typeof(amount) ~= "number" or amount ~= amount or math.abs(amount) >= math.huge then
		return
	end
	local gain = math.floor(amount)
	if gain <= 0 then
		return
	end
	local profile = getProfile(player)
	local state = profile.Tracks[track]
	local trackLeveledTo: number? = nil

	if state and state.Level < MasteryConfig.MaxLevel then
		state.Xp += gain
		while state.Level < MasteryConfig.MaxLevel do
			local need = MasteryConfig.GetXpForNextLevel(state.Level)
			if state.Xp < need then
				break
			end
			state.Xp -= need
			state.Level += 1
			trackLeveledTo = state.Level
		end
		if state.Level >= MasteryConfig.MaxLevel then
			state.Xp = 0
		end
	end

	-- Every Mastery XP gain also feeds global Agent Level progression (+2 SP per Agent Level)
	local agentLeveledTo: number? = nil
	if profile.AgentLevel < MasteryConfig.MaxAgentLevel then
		profile.AgentXp += gain
		while profile.AgentLevel < MasteryConfig.MaxAgentLevel do
			local agentNeed = MasteryConfig.GetAgentXpForNextLevel(profile.AgentLevel)
			if profile.AgentXp < agentNeed then
				break
			end
			profile.AgentXp -= agentNeed
			profile.AgentLevel += 1
			agentLeveledTo = profile.AgentLevel
		end
		if profile.AgentLevel >= MasteryConfig.MaxAgentLevel then
			profile.AgentXp = 0
		end
	end

	if trackLeveledTo then
		toast(
			player,
			"Mastery",
			string.format("%s Mastery Lv %d (+%d Stat Point!).", track, trackLeveledTo, MasteryConfig.StatPointsPerMasteryLevel)
		)
	end
	if agentLeveledTo then
		toast(
			player,
			"Mastery",
			string.format(
				"AGENT LEVEL %d (+%d Stat Points! Open [M] -> Stats).",
				agentLeveledTo,
				MasteryConfig.StatPointsPerAgentLevel
			)
		)
	end
	syncPlayer(player)
end

function MasteryService.HasPerk(player: Player, perkId: string): boolean
	return table.find(getProfile(player).ActivePerks, perkId) ~= nil
end

function MasteryService.GetReloadSpeedMult(player: Player): number
	return MasteryService.GetBonuses(player).ReloadSpeedMult
end

local function handleEquipRequest(player: Player, rawPerkIds: unknown)
	if typeof(rawPerkIds) ~= "table" then
		return
	end
	local char = player.Character
	if not char or not ZoneService.GetCharacterZone(char).AllowsPerkSwap then
		toast(player, "Info", "Mastery Tree perks can only be changed inside Safe Shelter.")
		return
	end

	local profile = getProfile(player)
	local chosen: { string } = {}
	local names: { string } = {}
	for idx = 1, MasteryConfig.MaxActivePerks + 1 do
		local rawId = (rawPerkIds :: { any })[idx]
		if rawId == nil then
			break
		end
		if idx > MasteryConfig.MaxActivePerks then
			toast(player, "Info", string.format("You can equip up to %d Mastery nodes.", MasteryConfig.MaxActivePerks))
			return
		end
		if typeof(rawId) ~= "string" or table.find(chosen, rawId) then
			return
		end
		local perk = PERKS[rawId]
		if not perk then
			return
		end
		local state = profile.Tracks[perk.Track]
		local level = if state then state.Level else 1
		if level < perk.UnlockLevel then
			toast(
				player,
				"Info",
				string.format("%s unlocks at %s Lv %d.", perk.DisplayName, perk.Track, perk.UnlockLevel)
			)
			return
		end
		if perk.PrerequisitePerkId then
			local prePerk = PERKS[perk.PrerequisitePerkId]
			if prePerk and level < prePerk.UnlockLevel then
				return
			end
		end
		table.insert(chosen, rawId)
		table.insert(names, perk.DisplayName)
	end

	profile.ActivePerks = chosen
	if #names == 0 then
		toast(player, "Mastery", "All Mastery Tree perks unequipped.")
	else
		toast(player, "Mastery", "Active Mastery perks: " .. table.concat(names, ", ") .. ".")
	end
	syncPlayer(player)
end

local lastSyncReqByPlayer: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Unspent SP can be added anywhere (even mid-expedition after leveling up); refunding/resetting requires Safe Shelter
local function handleStatAdjustRequest(player: Player, rawAction: unknown, rawStatId: unknown)
	if typeof(rawAction) ~= "string" then
		return
	end
	local profile = getProfile(player)
	local char = player.Character
	local inShelter = char ~= nil and ZoneService.GetCharacterZone(char).AllowsPerkSwap

	if rawAction == "RequestSync" then
		local now = os.clock()
		if (now - (lastSyncReqByPlayer[player] or 0.0)) < 0.35 then
			return
		end
		lastSyncReqByPlayer[player] = now
		syncPlayer(player)
		return
	end

	if rawAction == "Reset" then
		if not inShelter then
			toast(player, "Info", "Return to Safe Shelter to reset invested Stat Points.")
			return
		end
		if computeSpentStatPoints(profile.Stats) <= 0 then
			return
		end
		profile.Stats = MasteryConfig.CreateDefaultStats()
		toast(player, "Mastery", "Agent Stats reset. All Stat Points refunded.")
		syncPlayer(player)
		return
	end

	if not MasteryConfig.IsValidStat(rawStatId) then
		return
	end
	local statKey = rawStatId :: AgentStatId
	local curVal = (profile.Stats :: any)[statKey] :: number

	if rawAction == "Add" then
		if computeAvailableStatPoints(profile) <= 0 then
			toast(player, "Info", "No Stat Points available. Level up Agent or Mastery tracks to earn SP.")
			return
		end
		if curVal >= MasteryConfig.MaxPointsPerStat then
			toast(player, "Info", string.format("%s is already at max (%d).", statKey, MasteryConfig.MaxPointsPerStat))
			return
		end
		(profile.Stats :: any)[statKey] = curVal + 1
		syncPlayer(player)
	elseif rawAction == "Sub" then
		if not inShelter then
			toast(player, "Info", "Return to Safe Shelter to refund invested Stat Points.")
			return
		end
		if curVal <= 0 then
			return
		end
		(profile.Stats :: any)[statKey] = curVal - 1
		syncPlayer(player)
	end
end

function MasteryService.ExportProfileData(player: Player): { [string]: any }
	local profile = getProfile(player)
	local tracksOut: { [string]: { Level: number, Xp: number } } = {}
	for _, track in MasteryConfig.TrackList do
		local st = profile.Tracks[track]
		tracksOut[track] = {
			Level = if st then st.Level else 1,
			Xp = if st then st.Xp else 0,
		}
	end
	return {
		AgentLevel = profile.AgentLevel,
		AgentXp = profile.AgentXp,
		Tracks = tracksOut,
		ActivePerks = table.clone(profile.ActivePerks),
		Stats = {
			VIT = profile.Stats.VIT,
			END = profile.Stats.END,
			STR = profile.Stats.STR,
			PRC = profile.Stats.PRC,
			AGI = profile.Stats.AGI,
		},
	}
end

function MasteryService.ApplyProfileData(player: Player, rawData: unknown)
	local tracks: { [string]: TrackState } = {}
	for _, track in MasteryConfig.TrackList do
		tracks[track] = { Level = 1, Xp = 0 }
	end
	local profile: PlayerMastery = {
		Tracks = tracks,
		ActivePerks = {},
		AgentLevel = 1,
		AgentXp = 0,
		Stats = MasteryConfig.CreateDefaultStats(),
	}

	if type(rawData) == "table" then
		local data = rawData :: { [string]: any }
		if type(data.AgentLevel) == "number" and data.AgentLevel == data.AgentLevel then
			profile.AgentLevel = math.clamp(math.floor(data.AgentLevel), 1, MasteryConfig.MaxAgentLevel)
		end
		if type(data.AgentXp) == "number" and data.AgentXp == data.AgentXp then
			local maxXp = if profile.AgentLevel >= MasteryConfig.MaxAgentLevel
				then 0
				else math.max(0, MasteryConfig.GetAgentXpForNextLevel(profile.AgentLevel) - 1)
			profile.AgentXp = math.clamp(math.floor(data.AgentXp), 0, maxXp)
		end
		if type(data.Tracks) == "table" then
			local rawTracks = data.Tracks :: { [string]: any }
			for _, track in MasteryConfig.TrackList do
				local entry = rawTracks[track]
				if type(entry) == "table" then
					local lv = if type(entry.Level) == "number" and entry.Level == entry.Level
						then math.clamp(math.floor(entry.Level), 1, MasteryConfig.MaxLevel)
						else 1
					local maxTrackXp = if lv >= MasteryConfig.MaxLevel
						then 0
						else math.max(0, MasteryConfig.GetXpForNextLevel(lv) - 1)
					local xp = if type(entry.Xp) == "number" and entry.Xp == entry.Xp
						then math.clamp(math.floor(entry.Xp), 0, maxTrackXp)
						else 0
					tracks[track] = { Level = lv, Xp = xp }
				end
			end
		end
		-- Validate active perks against unlocked track levels and prerequisites
		if type(data.ActivePerks) == "table" then
			local seen: { [string]: boolean } = {}
			for _, rawPerkId in data.ActivePerks :: { any } do
				if #profile.ActivePerks >= MasteryConfig.MaxActivePerks then
					break
				end
				if type(rawPerkId) == "string" and not seen[rawPerkId] then
					local perk = PERKS[rawPerkId]
					local trState = if perk then tracks[perk.Track] else nil
					if perk and trState and trState.Level >= perk.UnlockLevel then
						seen[rawPerkId] = true
						table.insert(profile.ActivePerks, rawPerkId)
					end
				end
			end
		end
		-- Clamp stats to both per-stat cap and total earned stat points
		if type(data.Stats) == "table" then
			local rawStats = data.Stats :: { [string]: any }
			local budget = computeTotalStatPoints(profile)
			local spent = 0
			for _, statKey in MasteryConfig.StatOrder do
				local rawVal = rawStats[statKey]
				if type(rawVal) == "number" and rawVal == rawVal then
					local want = math.clamp(math.floor(rawVal), 0, MasteryConfig.MaxPointsPerStat)
					local grant = math.min(want, math.max(0, budget - spent))
					;(profile.Stats :: any)[statKey] = grant
					spent += grant
				end
			end
		end
	end

	profiles[player] = profile
	syncPlayer(player)
end

function MasteryService.CleanupPlayer(player: Player)
	profiles[player] = nil
end

function MasteryService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotes = survivalRemotes

	survivalRemotes.EquipPerksRequest.OnServerEvent:Connect(handleEquipRequest)
	survivalRemotes.StatAdjustRequest.OnServerEvent:Connect(handleStatAdjustRequest)

	local function bindPlayer(player: Player)
		getProfile(player)
		player.CharacterAdded:Connect(function()
			task.delay(0.6, syncPlayer, player)
		end)
		task.delay(0.6, syncPlayer, player)
	end

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		-- Defer cleanup so PlayerProfileService can snapshot on disconnect before memory is freed
		task.delay(20.0, function()
			if not player.Parent then
				profiles[player] = nil
			end
		end)
	end)
end

return MasteryService
