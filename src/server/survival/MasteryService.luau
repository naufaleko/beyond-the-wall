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
	UnlockedNodes: { string },
	ActivePerks: { string }, -- Equipped Tier 3 Diamond Keystones (max 2)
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
local goldSpender: ((player: Player, amount: number) -> boolean)? = nil
local xpListener: ((player: Player, track: MasteryTrack, gain: number) -> ())? = nil
-- Mission steps need the real action; XP alone also comes from selling, salvaging and mission rewards
export type PlayerActivity = "Craft" | "PointSpent" | "Harvest"
local activityListener: ((player: Player, activity: PlayerActivity) -> ())? = nil
local started = false

function MasteryService.SetActivityListener(fn: (player: Player, activity: PlayerActivity) -> ())
	activityListener = fn
end

function MasteryService.ReportActivity(player: Player, activity: PlayerActivity)
	if activityListener then
		activityListener(player, activity)
	end
end

function MasteryService.SetGoldSpender(fn: (player: Player, amount: number) -> boolean)
	goldSpender = fn
end

function MasteryService.SetXpListener(fn: (player: Player, track: MasteryTrack, gain: number) -> ())
	xpListener = fn
end

local function computeTotalStatPoints(profile: PlayerMastery): number
	local agentBonus = if profile.AgentLevel >= MasteryConfig.MaxAgentLevel
		then MasteryConfig.AgentMaxLevelBonusStatPoints
		else 0
	local total = MasteryConfig.StarterStatPoints
		+ math.max(0, profile.AgentLevel - 1) * MasteryConfig.StatPointsPerAgentLevel
		+ agentBonus
	local step = math.max(1, MasteryConfig.TrackLevelsPerStatPoint)
	for _, track in MasteryConfig.TrackList do
		local st = profile.Tracks[track]
		if st and st.Level > 1 then
			total += math.floor((st.Level - 1) / step)
		end
	end
	return total
end

local function computeSpentStatPoints(stats: AgentStatAllocation): number
	return (stats.VIT or 0)
		+ (stats.END or 0)
		+ (stats.STR or 0)
		+ (stats.PRC or 0)
		+ (stats.AGI or 0)
		+ (stats.RES or 0)
		+ (stats.COM or 0)
		+ (stats.TAC or 0)
end

local function computeAvailableStatPoints(profile: PlayerMastery): number
	return math.max(0, computeTotalStatPoints(profile) - computeSpentStatPoints(profile.Stats))
end

local function computeTotalMasteryPoints(profile: PlayerMastery): number
	local total = MasteryConfig.StarterMasteryPoints
		+ math.max(0, profile.AgentLevel - 1) * MasteryConfig.MasteryPointsPerAgentLevel
	for _, track in MasteryConfig.TrackList do
		local st = profile.Tracks[track]
		if st and st.Level > 1 then
			total += (st.Level - 1) * MasteryConfig.MasteryPointsPerTrackLevel
		end
	end
	return total
end

local function computeSpentMasteryPoints(profile: PlayerMastery): number
	local spent = 0
	for _, perkId in profile.UnlockedNodes do
		local perk = PERKS[perkId]
		if perk then
			spent += perk.CostMP or 1
		end
	end
	return spent
end

local function computeAvailableMasteryPoints(profile: PlayerMastery): number
	return math.max(0, computeTotalMasteryPoints(profile) - computeSpentMasteryPoints(profile))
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
		UnlockedNodes = {},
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

local function applyPerkToBonuses(bonuses: MasteryBonuses, perk: PerkDefinition)
	bonuses.TearPowerMult += perk.TearPowerAdd or 0
	bonuses.ReviveSpeedMult += perk.ReviveSpeedAdd or 0
	bonuses.SplintHealBonus += perk.SplintHealAdd or 0
	bonuses.FocusRangeMult += perk.FocusRangeAdd or 0
	bonuses.BountyGoldMult += perk.BountyGoldAdd or 0
	bonuses.CarveBonusChance += perk.CarveBonusAdd or 0
	bonuses.ReloadSpeedMult += perk.ReloadSpeedAdd or 0
	bonuses.CoreStaggerMult += perk.CoreStaggerAdd or 0
	bonuses.MeleeDamageMult += perk.MeleeDamageAdd or 0
	bonuses.WeakpointDamageMult += perk.WeakpointDamageAdd or 0
	bonuses.MoveSpeedMult += perk.MoveSpeedAdd or 0
	if perk.DodgeStaminaDelta then
		bonuses.DodgeStaminaMult = math.clamp(bonuses.DodgeStaminaMult + perk.DodgeStaminaDelta, 0.45, 1.2)
	end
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
	bonuses.GunRecoilMult = math.clamp(bonuses.GunRecoilMult + (perk.GunRecoilMultDelta or 0), 0.40, 1.5)
	bonuses.CoreCritBonusMult += perk.CoreCritBonusAdd or 0
	bonuses.BanditDamageReduction = math.clamp(
		bonuses.BanditDamageReduction + (perk.BanditDamageReductionAdd or 0),
		0.0,
		0.60
	)
	bonuses.MedCapacityBonus += perk.MedCapacityBonusAdd or 0
	bonuses.ArmorEfficiencyMult += perk.ArmorEfficiencyAdd or 0

	-- Crafting, Modular & Special Skill modifiers
	if perk.ForgeCostMultDelta then
		bonuses.ForgeCostMult = math.clamp(bonuses.ForgeCostMult + perk.ForgeCostMultDelta, 0.55, 1.0)
	end
	if perk.UpgradeCostMultDelta then
		bonuses.UpgradeCostMult = math.clamp(bonuses.UpgradeCostMult + perk.UpgradeCostMultDelta, 0.50, 1.0)
	end
	bonuses.AmmoYieldMult += perk.AmmoYieldAdd or 0
	bonuses.RefineDoubleChance = math.clamp(bonuses.RefineDoubleChance + (perk.RefineDoubleChanceAdd or 0), 0, 0.75)
	bonuses.FreeCraftRefundChance = math.clamp(bonuses.FreeCraftRefundChance + (perk.FreeCraftRefundAdd or 0), 0, 0.50)
	bonuses.SkillCorePotencyMult += perk.SkillCorePotencyAdd or 0
	if perk.SkillCooldownMultDelta then
		bonuses.SkillCooldownMult = math.clamp(bonuses.SkillCooldownMult + perk.SkillCooldownMultDelta, 0.50, 1.0)
	end
	bonuses.SkillBlastRadiusMult += perk.SkillBlastRadiusAdd or 0
	bonuses.PostureBreakMult += perk.PostureBreakAdd or 0
	if perk.CanCraftRing2Special then
		bonuses.CanCraftRing2Special = true
	end
	if perk.CanCraftRing3Special then
		bonuses.CanCraftRing3Special = true
	end
	if perk.CanCraftWeaponMods then
		bonuses.CanCraftWeaponMods = true
	end
	if perk.CanCraftSkillCores then
		bonuses.CanCraftSkillCores = true
	end
	if perk.CanProcessRaw then
		bonuses.CanProcessRaw = true
	end
end

function MasteryService.RegisterProfileChangedCallback(cb: (player: Player) -> ())
	table.insert(onProfileChangedCallbacks, cb)
end

-- Hybrid evaluation: all unlocked Tier 1-2 nodes apply permanently, plus equipped Tier 3 Keystones in ActivePerks
function MasteryService.GetBonuses(player: Player): MasteryBonuses
	local bonuses = MasteryConfig.CreateDefaultBonuses()
	local profile = getProfile(player)
	local applied: { [string]: boolean } = {}

	for _, perkId in profile.UnlockedNodes do
		local perk = PERKS[perkId]
		if perk and not perk.IsKeystone and not applied[perkId] then
			applied[perkId] = true
			applyPerkToBonuses(bonuses, perk)
		end
	end
	for _, perkId in profile.ActivePerks do
		local perk = PERKS[perkId]
		if perk and not applied[perkId] then
			applied[perkId] = true
			applyPerkToBonuses(bonuses, perk)
		end
	end

	MasteryConfig.ApplyStatsToBonuses(bonuses, profile.Stats)
	return bonuses
end

local function applyCharacterStatAttributes(player: Player)
	local profile = getProfile(player)
	local bonuses = MasteryService.GetBonuses(player)
	local agentNextXp = if profile.AgentLevel >= MasteryConfig.MaxAgentLevel
		then 0
		else MasteryConfig.GetAgentXpForNextLevel(profile.AgentLevel)
	player:SetAttribute(ATTR.AgentLevel, profile.AgentLevel)
	player:SetAttribute(ATTR.AgentXp, profile.AgentXp)
	player:SetAttribute(ATTR.AgentNextXp, agentNextXp)
	player:SetAttribute("SurvivalFocusRangeMult", bonuses.FocusRangeMult)
	player:SetAttribute("SurvivalTrackScanner", bonuses.TrackScanner)
	player:SetAttribute("MasteryPointsAvailable", computeAvailableMasteryPoints(profile))

	local char = player.Character
	if char and char.Parent then
		char:SetAttribute(ATTR.AgentLevel, profile.AgentLevel)
		char:SetAttribute(ATTR.AgentXp, profile.AgentXp)
		char:SetAttribute(ATTR.AgentNextXp, agentNextXp)
		char:SetAttribute(ATTR.MaxVitality, math.floor(100 + bonuses.MaxVitalityAdd + 0.5))
		char:SetAttribute(ATTR.MaxStamina, math.floor(100 + bonuses.MaxStaminaAdd + 0.5))
		char:SetAttribute("SurvivalBleedResistMult", bonuses.BleedResistMult)
		char:SetAttribute("SurvivalFractureResistMult", bonuses.FractureResistMult)
		char:SetAttribute("SurvivalBanditDamageReduction", bonuses.BanditDamageReduction)
		char:SetAttribute(ATTR.GunRecoilMult, bonuses.GunRecoilMult)
		char:SetAttribute("SurvivalStaminaRegenMult", bonuses.StaminaRegenMult)
		char:SetAttribute("SurvivalSprintStaminaMult", bonuses.SprintStaminaMult)
		char:SetAttribute("SurvivalStumbleResistMult", bonuses.StumbleResistMult)
		char:SetAttribute("SurvivalRagdollRecoveryMult", bonuses.RagdollRecoverySpeedMult)
		char:SetAttribute("SurvivalNoiseRadiusMult", bonuses.NoiseRadiusMult)
		char:SetAttribute("SurvivalFieldActionSpeedMult", bonuses.FieldActionSpeedMult)
		char:SetAttribute("SurvivalLimbHealthMult", bonuses.LimbHealthMult)
		char:SetAttribute("SurvivalDodgeIFrameAdd", bonuses.DodgeRollIFrameAdd)
		char:SetAttribute("BpVitLastStand", bonuses.BpVitLastStand)
		char:SetAttribute("BpVitUndying", bonuses.BpVitUndying)
		char:SetAttribute("BpComUnshakeable", bonuses.BpComUnshakeable)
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
		UnlockedNodes = table.clone(profile.UnlockedNodes),
		MasteryPointsAvailable = computeAvailableMasteryPoints(profile),
		MasteryPointsTotal = computeTotalMasteryPoints(profile),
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
			RES = profile.Stats.RES,
			COM = profile.Stats.COM,
			TAC = profile.Stats.TAC,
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
	if xpListener then
		xpListener(player, track, gain)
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
		local step = math.max(1, MasteryConfig.TrackLevelsPerStatPoint)
		local earnedSp = ((trackLeveledTo - 1) % step) == 0
		local spText = if earnedSp then ", +1 SP" else ""
		toast(
			player,
			"Mastery",
			string.format(
				"%s Mastery Lv %d (+%d MP%s).",
				track,
				trackLeveledTo,
				MasteryConfig.MasteryPointsPerTrackLevel,
				spText
			)
		)
	end
	if agentLeveledTo then
		toast(
			player,
			"Mastery",
			string.format(
				"AGENT LEVEL %d (+%d MP, +%d SP! Spend them in Menu > Mastery).",
				agentLeveledTo,
				MasteryConfig.MasteryPointsPerAgentLevel,
				MasteryConfig.StatPointsPerAgentLevel
			)
		)
	end
	syncPlayer(player)
end

function MasteryService.HasNodeUnlocked(player: Player, perkId: string): boolean
	return table.find(getProfile(player).UnlockedNodes, perkId) ~= nil
end

function MasteryService.HasPerk(player: Player, perkId: string): boolean
	local perk = PERKS[perkId]
	if not perk then
		return false
	end
	local profile = getProfile(player)
	if perk.IsKeystone then
		return table.find(profile.ActivePerks, perkId) ~= nil
	end
	return table.find(profile.UnlockedNodes, perkId) ~= nil or table.find(profile.ActivePerks, perkId) ~= nil
end

function MasteryService.GetReloadSpeedMult(player: Player): number
	return MasteryService.GetBonuses(player).ReloadSpeedMult
end

local function hasParentSatisfied(profile: PlayerMastery, perk: PerkDefinition): boolean
	local parents = perk.Parents
	if not parents or #parents == 0 then
		return true
	end
	for _, parentId in parents do
		if table.find(profile.UnlockedNodes, parentId) ~= nil then
			return true
		end
	end
	return false
end

function MasteryService.UnlockNode(player: Player, perkId: string): boolean
	local perk = PERKS[perkId]
	if not perk then
		return false
	end
	local profile = getProfile(player)
	if table.find(profile.UnlockedNodes, perkId) ~= nil then
		toast(player, "Info", perk.DisplayName .. " is already unlocked.")
		return false
	end
	local st = profile.Tracks[perk.Track]
	local trackLv = if st then st.Level else 1
	if trackLv < perk.UnlockLevel then
		toast(player, "Info", string.format("%s requires %s Lv %d.", perk.DisplayName, perk.Track, perk.UnlockLevel))
		return false
	end
	if not hasParentSatisfied(profile, perk) then
		toast(player, "Info", "Unlock a connected parent node first.")
		return false
	end
	local cost = perk.CostMP or 1
	if computeAvailableMasteryPoints(profile) < cost then
		toast(player, "Info", string.format("Requires %d Global MP. Level up tracks or Agent Level.", cost))
		return false
	end

	table.insert(profile.UnlockedNodes, perkId)
	-- Auto-equip unlocked Keystone if a slot is free
	if perk.IsKeystone and #profile.ActivePerks < MasteryConfig.MaxActivePerks then
		table.insert(profile.ActivePerks, perkId)
		toast(player, "Mastery", string.format("Unlocked & equipped Keystone: %s.", perk.DisplayName))
	else
		toast(player, "Mastery", string.format("Unlocked Mastery node: %s.", perk.DisplayName))
	end
	syncPlayer(player)
	MasteryService.ReportActivity(player, "PointSpent")
	return true
end

function MasteryService.RespecNodes(player: Player): boolean
	local char = player.Character
	if not char or not ZoneService.GetCharacterZone(char).AllowsPerkSwap then
		toast(player, "Info", "Return to Safe Shelter to respec Mastery Tree nodes.")
		return false
	end
	local profile = getProfile(player)
	if #profile.UnlockedNodes == 0 and #profile.ActivePerks == 0 then
		return false
	end
	local refunded = computeSpentMasteryPoints(profile)
	profile.UnlockedNodes = {}
	profile.ActivePerks = {}
	toast(player, "Mastery", string.format("Mastery Tree reset. Refunded %d Global MP.", refunded))
	syncPlayer(player)
	return true
end

local function handleEquipRequest(player: Player, rawPerkIds: unknown)
	if typeof(rawPerkIds) ~= "table" then
		return
	end
	local char = player.Character
	if not char or not ZoneService.GetCharacterZone(char).AllowsPerkSwap then
		toast(player, "Info", "Keystones can only be swapped inside Safe Shelter.")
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
			toast(player, "Info", string.format("You can equip up to %d Keystones.", MasteryConfig.MaxActivePerks))
			return
		end
		if typeof(rawId) ~= "string" or table.find(chosen, rawId) then
			return
		end
		local perk = PERKS[rawId]
		if not perk or not perk.IsKeystone then
			toast(player, "Info", "Only Tier 3 Diamond Keystones need to be equipped; Tier 1-2 nodes are permanent.")
			return
		end
		if table.find(profile.UnlockedNodes, rawId) == nil then
			toast(player, "Info", string.format("Unlock %s with Global MP before equipping it.", perk.DisplayName))
			return
		end
		table.insert(chosen, rawId)
		table.insert(names, perk.DisplayName)
	end

	profile.ActivePerks = chosen
	if #names == 0 then
		toast(player, "Mastery", "All Keystones unequipped.")
	else
		toast(player, "Mastery", "Active Keystones: " .. table.concat(names, ", ") .. ".")
	end
	syncPlayer(player)
end

local lastSyncReqByPlayer: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function handleStatAdjustRequest(player: Player, rawAction: unknown, rawArg: unknown)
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

	if rawAction == "UnlockNode" and typeof(rawArg) == "string" then
		MasteryService.UnlockNode(player, rawArg)
		return
	end

	if rawAction == "RespecNodes" then
		MasteryService.RespecNodes(player)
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
		local respecCost = MasteryConfig.RespecGoldCost
		if respecCost > 0 and goldSpender then
			if not goldSpender(player, respecCost) then
				toast(player, "Danger", string.format("Need %d Gold to reset Agent Stats.", respecCost))
				return
			end
		end
		profile.Stats = MasteryConfig.CreateDefaultStats()
		toast(player, "Mastery", string.format("Agent Stats reset (-%d Gold). All Stat Points refunded.", respecCost))
		syncPlayer(player)
		return
	end

	if not MasteryConfig.IsValidStat(rawArg) then
		return
	end
	local statKey = rawArg :: AgentStatId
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
		local statsMap: { [string]: number } = profile.Stats :: any
		statsMap[statKey] = curVal + 1
		syncPlayer(player)
		MasteryService.ReportActivity(player, "PointSpent")
	elseif rawAction == "Sub" then
		toast(
			player,
			"Info",
			string.format("Use Reset All (%d Gold) inside Safe Shelter to respec Agent Stats.", MasteryConfig.RespecGoldCost)
		)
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
		UnlockedNodes = table.clone(profile.UnlockedNodes),
		ActivePerks = table.clone(profile.ActivePerks),
		Stats = {
			VIT = profile.Stats.VIT,
			END = profile.Stats.END,
			STR = profile.Stats.STR,
			PRC = profile.Stats.PRC,
			AGI = profile.Stats.AGI,
			RES = profile.Stats.RES,
			COM = profile.Stats.COM,
			TAC = profile.Stats.TAC,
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
		UnlockedNodes = {},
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

		-- Restore unlocked nodes within MP budget & track level requirements
		local mpBudget = computeTotalMasteryPoints(profile)
		local mpSpent = 0
		local seenUnlocked: { [string]: boolean } = {}
		if type(data.UnlockedNodes) == "table" then
			for _, rawId in data.UnlockedNodes :: { any } do
				if type(rawId) == "string" and not seenUnlocked[rawId] then
					local perk = PERKS[rawId]
					local trState = if perk then tracks[perk.Track] else nil
					local cost = if perk then (perk.CostMP or 1) else 1
					if perk and trState and trState.Level >= perk.UnlockLevel and (mpSpent + cost) <= mpBudget then
						seenUnlocked[rawId] = true
						mpSpent += cost
						table.insert(profile.UnlockedNodes, rawId)
					end
				end
			end
		end

		-- Restore equipped Keystones (only unlocked Tier 3 Keystones)
		if type(data.ActivePerks) == "table" then
			local seenKs: { [string]: boolean } = {}
			for _, rawPerkId in data.ActivePerks :: { any } do
				if #profile.ActivePerks >= MasteryConfig.MaxActivePerks then
					break
				end
				if type(rawPerkId) == "string" and not seenKs[rawPerkId] then
					local perk = PERKS[rawPerkId]
					if perk and perk.IsKeystone and seenUnlocked[rawPerkId] then
						seenKs[rawPerkId] = true
						table.insert(profile.ActivePerks, rawPerkId)
					end
				end
			end
		end

		if type(data.Stats) == "table" then
			local rawStats = data.Stats :: { [string]: any }
			local budget = computeTotalStatPoints(profile)
			local spent = 0
			for _, statKey in MasteryConfig.StatOrder do
				local rawVal = rawStats[statKey]
				if type(rawVal) == "number" and rawVal == rawVal then
					local want = math.clamp(math.floor(rawVal), 0, MasteryConfig.MaxPointsPerStat)
					local grant = math.min(want, math.max(0, budget - spent))
					local statsMap: { [string]: number } = profile.Stats :: any
					statsMap[statKey] = grant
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
		task.delay(20.0, function()
			if not player.Parent then
				profiles[player] = nil
			end
		end)
	end)
end

return MasteryService
