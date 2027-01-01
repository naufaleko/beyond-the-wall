--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type CrimeKind = SurvivalTypes.CrimeKind
type CrimeState = SurvivalTypes.CrimeState
type WitnessAlertPayload = SurvivalTypes.WitnessAlertPayload
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type Penalty = {
	WantedDelta: number,
	BountyAdd: number,
	Label: string,
}

type CrimeRecord = {
	WantedLevel: number,
	BountyGold: number,
	GoldBalance: number,
	DecayElapsed: number,
}

-- One crime can be seen by many witnesses; the event makes sure only the first report or guard sighting punishes
type CrimeEvent = {
	SuspectUserId: number,
	Kind: CrimeKind,
	Resolved: boolean,
}

type WitnessAlert = {
	WitnessUserId: number,
	SuspectUserId: number,
	Kind: CrimeKind,
	ExpiresAt: number,
	EventId: number,
}

local ATTR = SurvivalTypes.Attributes
local PENALTIES: { [string]: Penalty } = CrimeConfig.Penalties :: any
-- Outlaw havens: no guards and nobody reports crimes here
local LAWLESS_ZONES: { [string]: boolean } = table.freeze({
	SmugglerCamp = true,
	Ring3GroundZero = true,
})
local DECAY_TICK_SEC = 1.0

local BountyCrimeService = {}

local records: { [Player]: CrimeRecord } = {}
-- selfDefenseRights[defender][aggressor] = expiresAt: defender may hit aggressor back without committing a crime
local selfDefenseRights: { [Player]: { [Player]: number } } = {}
-- Assault is logged once per attacker/victim pair per window so an SMG burst is not 20 crimes
local assaultCooldown: { [Player]: { [Player]: number } } = {}
local lastGunshotAtByPlayer: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local murderCredited: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local crimeEvents: { [number]: CrimeEvent } = {}
local alerts: { [string]: WitnessAlert } = {}
local eventSeq = 0
local alertSeq = 0
local remotes: SurvivalRemoteBundle? = nil
local started = false

local function getRecord(player: Player): CrimeRecord
	local existing = records[player]
	if existing then
		return existing
	end
	local fresh: CrimeRecord = {
		WantedLevel = 0,
		BountyGold = 0,
		GoldBalance = CrimeConfig.StartingGold,
		DecayElapsed = 0.0,
	}
	records[player] = fresh
	return fresh
end

local function toast(player: Player, category: string, message: string)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

-- HUD reads Player attributes; the character copy lets other clients show Wanted markers on the body later
local function syncPlayer(player: Player)
	local rec = getRecord(player)
	player:SetAttribute(ATTR.WantedLevel, rec.WantedLevel)
	player:SetAttribute(ATTR.BountyGold, rec.BountyGold)
	player:SetAttribute(ATTR.GoldBalance, rec.GoldBalance)
	local char = player.Character
	if char then
		char:SetAttribute(ATTR.WantedLevel, rec.WantedLevel)
		char:SetAttribute(ATTR.BountyGold, rec.BountyGold)
	end
	local bundle = remotes
	if bundle and player.Parent then
		bundle.BountySync:FireClient(player, rec.WantedLevel, rec.BountyGold, rec.GoldBalance)
	end
end

function BountyCrimeService.GetCrimeState(player: Player): CrimeState
	local rec = getRecord(player)
	return {
		WantedLevel = rec.WantedLevel,
		BountyGold = rec.BountyGold,
		GoldBalance = rec.GoldBalance,
		IsOutlaw = rec.WantedLevel > 0,
	}
end

function BountyCrimeService.IsWanted(player: Player): boolean
	return getRecord(player).WantedLevel > 0
end

function BountyCrimeService.ClearWantedBounty(player: Player): boolean
	local rec = getRecord(player)
	if rec.WantedLevel <= 0 and rec.BountyGold <= 0 then
		return false
	end
	rec.WantedLevel = 0
	rec.BountyGold = 0
	syncPlayer(player)
	return true
end

function BountyCrimeService.GetGold(player: Player): number
	return getRecord(player).GoldBalance
end

function BountyCrimeService.AddGold(player: Player, amount: number)
	local rec = getRecord(player)
	rec.GoldBalance = math.max(0, rec.GoldBalance + math.floor(amount))
	syncPlayer(player)
end

function BountyCrimeService.SpendGold(player: Player, amount: number): boolean
	local cost = math.floor(amount)
	if cost <= 0 then
		return true
	end
	local rec = getRecord(player)
	if rec.GoldBalance < cost then
		return false
	end
	rec.GoldBalance -= cost
	syncPlayer(player)
	return true
end

-- Moves gold from a downed player to the robber; returns how much changed hands
function BountyCrimeService.StealGold(robber: Player, victim: Player): number
	local victimRec = getRecord(victim)
	local amount = math.min(
		victimRec.GoldBalance,
		math.max(CrimeConfig.RobberyMinGold, math.floor(victimRec.GoldBalance * CrimeConfig.RobberyStealFraction))
	)
	if amount <= 0 then
		return 0
	end
	local robberRec = getRecord(robber)
	victimRec.GoldBalance -= amount
	robberRec.GoldBalance += amount
	syncPlayer(victim)
	syncPlayer(robber)
	return amount
end

local function isAlive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function getHeadPosition(character: Model): Vector3?
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") and head:GetAttribute("LimbSevered") ~= true then
		return head.Position
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if torso and torso:IsA("BasePart") then
		return torso.Position + Vector3.new(0, 1.2, 0)
	end
	return nil
end

local function hasLineOfSight(fromPos: Vector3, toPos: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludes = table.clone(ignore)
	local debris = Workspace:FindFirstChild("SeveredLimbDebris")
	if debris then
		table.insert(excludes, debris)
	end
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	local hit = Workspace:Raycast(fromPos, toPos - fromPos, params)
	-- Non-colliding props (glass panes, foliage, trigger volumes) do not block a witness
	return hit == nil or not hit.Instance.CanCollide
end

local function hasSelfDefenseRight(defender: Player, aggressor: Player): boolean
	local rights = selfDefenseRights[defender]
	local expiresAt = if rights then rights[aggressor] else nil
	return expiresAt ~= nil and expiresAt > os.clock()
end

-- Unlawful = not hunting an Outlaw and not answering an attack within the self-defense window
local function isUnlawful(attacker: Player, victim: Player): boolean
	if attacker == victim then
		return false
	end
	if getRecord(victim).WantedLevel > 0 then
		return false
	end
	return not hasSelfDefenseRight(attacker, victim)
end

-- Only the first victim of a fight earns the right, so an aggressor cannot kill lawfully after being hit back
local function grantSelfDefense(defender: Player, aggressor: Player)
	if hasSelfDefenseRight(aggressor, defender) then
		return
	end
	local rights = selfDefenseRights[defender]
	if not rights then
		rights = {}
		selfDefenseRights[defender] = rights
	end
	rights[aggressor] = os.clock() + CrimeConfig.SelfDefenseWindowSec
end

local function applyPenalty(suspect: Player, kind: CrimeKind, reason: string)
	local penalty = PENALTIES[kind]
	if not penalty or not suspect.Parent then
		return
	end
	local rec = getRecord(suspect)
	rec.WantedLevel = math.min(CrimeConfig.MaxWantedLevel, rec.WantedLevel + penalty.WantedDelta)
	rec.BountyGold += penalty.BountyAdd
	rec.DecayElapsed = 0.0
	syncPlayer(suspect)

	toast(
		suspect,
		"Crime",
		string.format("%s: %s. Wanted level %d, bounty %d Gold.", reason, penalty.Label, rec.WantedLevel, rec.BountyGold)
	)
	for _, other in Players:GetPlayers() do
		if other ~= suspect then
			toast(
				other,
				"Crime",
				string.format("%s is an Outlaw (Wanted level %d). Bounty: %d Gold.", suspect.DisplayName, rec.WantedLevel, rec.BountyGold)
			)
		end
	end
end

local function getWatchtowerEye(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position + Vector3.new(0, inst.Size.Y * 0.5 + 1.0, 0)
	elseif inst:IsA("Model") then
		local cf, size = inst:GetBoundingBox()
		return cf.Position + Vector3.new(0, size.Y * 0.5 + 1.0, 0)
	end
	return nil
end

local function isSeenOrHeardByWatchtower(attackerChar: Model, victimChar: Model, attackerPos: Vector3, isGunfire: boolean): (boolean, boolean)
	local acousticRadius = CrimeConfig.WatchtowerWitnessRadius * CrimeConfig.GunshotWatchtowerWitnessMult
	for _, tower in CollectionService:GetTagged(ZoneConfig.WatchtowerTag) do
		if not tower:IsDescendantOf(Workspace) then
			continue
		end
		local eye = getWatchtowerEye(tower)
		if eye then
			local dist = (eye - attackerPos).Magnitude
			if dist <= CrimeConfig.WatchtowerWitnessRadius and hasLineOfSight(eye, attackerPos, { tower, attackerChar, victimChar }) then
				return true, false
			elseif isGunfire and dist <= acousticRadius then
				return true, true
			end
		end
	end
	return false, false
end

local function isWitnessCapable(character: Model): boolean
	if not isAlive(character) then
		return false
	end
	if character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return false
	end
	local downed = LimbHealthService.IsDowned(character)
	return not downed
end

local function createWitnessAlert(witness: Player, suspect: Player, kind: CrimeKind, eventId: number)
	local bundle = remotes
	if not bundle then
		return
	end
	alertSeq += 1
	local alertId = string.format("W%d_%d", eventId, alertSeq)
	alerts[alertId] = {
		WitnessUserId = witness.UserId,
		SuspectUserId = suspect.UserId,
		Kind = kind,
		ExpiresAt = os.clock() + CrimeConfig.ReportPromptWindowSec,
		EventId = eventId,
	}
	local payload: WitnessAlertPayload = {
		AlertId = alertId,
		SuspectName = suspect.DisplayName,
		SuspectUserId = suspect.UserId,
		CrimeKind = kind,
		DurationSec = CrimeConfig.ReportPromptWindowSec,
	}
	bundle.WitnessAlert:FireClient(witness, payload)
	task.delay(CrimeConfig.ReportPromptWindowSec + 1.0, function()
		alerts[alertId] = nil
	end)
end

local function startNpcReportCountdown(npc: Model, eventId: number)
	task.delay(CrimeConfig.NpcFleeReportSec, function()
		local event = crimeEvents[eventId]
		if not event or event.Resolved then
			return
		end
		-- Silencing the witness (downing or killing it) before the countdown ends stops the report
		if not npc:IsDescendantOf(Workspace) or not isWitnessCapable(npc) then
			return
		end
		event.Resolved = true
		local suspect = Players:GetPlayerByUserId(event.SuspectUserId)
		if suspect then
			applyPenalty(suspect, event.Kind, "A villager reported you")
		end
	end)
end

local function processCrime(attacker: Player, victimChar: Model, kind: CrimeKind)
	local attackerChar = attacker.Character
	if not attackerChar then
		return
	end
	local zone = ZoneService.GetCharacterZone(attackerChar)
	if LAWLESS_ZONES[zone.Id] then
		return
	end
	local attackerPos = getHeadPosition(attackerChar)
	if not attackerPos then
		return
	end

	eventSeq += 1
	local eventId = eventSeq
	local event: CrimeEvent = {
		SuspectUserId = attacker.UserId,
		Kind = kind,
		Resolved = false,
	}
	crimeEvents[eventId] = event
	task.delay(CrimeConfig.ReportPromptWindowSec + CrimeConfig.NpcFleeReportSec + 2.0, function()
		crimeEvents[eventId] = nil
	end)

	local isGunfire = (os.clock() - (lastGunshotAtByPlayer[attacker] or -10.0)) <= 0.65
	if zone.WatchtowerProtected then
		local detected, bySoundOnly = isSeenOrHeardByWatchtower(attackerChar, victimChar, attackerPos, isGunfire)
		if detected then
			event.Resolved = true
			applyPenalty(
				attacker,
				kind,
				if bySoundOnly then "Watchtower guards heard your gunfire" else "A Watchtower guard saw you"
			)
			return
		end
	end

	for _, witness in Players:GetPlayers() do
		local witnessChar = witness.Character
		if witness == attacker or not witnessChar or witnessChar == victimChar then
			continue
		end
		if not isWitnessCapable(witnessChar) then
			continue
		end
		local eye = getHeadPosition(witnessChar)
		if
			eye
			and (eye - attackerPos).Magnitude <= CrimeConfig.PlayerWitnessRadius
			and hasLineOfSight(eye, attackerPos, { witnessChar, attackerChar, victimChar })
		then
			createWitnessAlert(witness, attacker, kind, eventId)
		end
	end

	local npcWatching = false
	for _, npc in ZoneService.GetTrackedNpcs() do
		if npc == victimChar or not isWitnessCapable(npc) then
			continue
		end
		local eye = getHeadPosition(npc)
		if
			eye
			and (eye - attackerPos).Magnitude <= CrimeConfig.NpcWitnessRadius
			and hasLineOfSight(eye, attackerPos, { npc, attackerChar, victimChar })
		then
			npcWatching = true
			startNpcReportCountdown(npc, eventId)
		end
	end
	if npcWatching then
		toast(
			attacker,
			"Danger",
			string.format(
				"A villager saw you. Stop them within %d seconds or they report you.",
				math.floor(CrimeConfig.NpcFleeReportSec)
			)
		)
	end
end

function BountyCrimeService.NotifyGunshotFired(shooter: Player, _origin: Vector3, _weaponId: string, effectiveRadiusStuds: number?)
	if shooter.Parent then
		if typeof(effectiveRadiusStuds) == "number" and effectiveRadiusStuds <= 35.0 then
			return
		end
		lastGunshotAtByPlayer[shooter] = os.clock()
	end
end

-- Matches SurvivalTypes.CombatHooks.OnAttackLanded
function BountyCrimeService.OnAttackLanded(attacker: Player, victimChar: Model, _damage: number, isLethal: boolean)
	local victim = Players:GetPlayerFromCharacter(victimChar)
	if not victim or victim == attacker then
		return
	end
	if attacker.Character and ZoneService.AreInSameDuelRing(attacker.Character, victimChar) then
		return
	end
	local unlawful = isUnlawful(attacker, victim)
	grantSelfDefense(victim, attacker)
	if not unlawful then
		return
	end

	if isLethal then
		murderCredited[victimChar] = true
		processCrime(attacker, victimChar, "Murder")
		return
	end

	local now = os.clock()
	local perVictim = assaultCooldown[attacker]
	if not perVictim then
		perVictim = {}
		assaultCooldown[attacker] = perVictim
	end
	if (perVictim[victim] or 0) > now then
		return
	end
	perVictim[victim] = now + CrimeConfig.SelfDefenseWindowSec
	processCrime(attacker, victimChar, "Assault")
end

-- Robbery and Execute from DownedInteractionService; NPC victims are not crimes in Phase 1 (sandbox dummies)
function BountyCrimeService.RecordCrimeAction(attacker: Player, victimChar: Model, kind: CrimeKind)
	local victim = Players:GetPlayerFromCharacter(victimChar)
	if not victim or not isUnlawful(attacker, victim) then
		return
	end
	if kind == "Murder" then
		murderCredited[victimChar] = true
	end
	grantSelfDefense(victim, attacker)
	processCrime(attacker, victimChar, kind)
end

-- Registered with LimbHealthService.RegisterDeathObserver
function BountyCrimeService.HandleCharacterDeath(victimChar: Model, lastAttacker: Player?, lastAttackAt: number)
	local victim = Players:GetPlayerFromCharacter(victimChar)
	local alreadyCredited = murderCredited[victimChar] == true
	murderCredited[victimChar] = nil
	if not victim then
		return
	end

	local killer: Player? = nil
	if
		lastAttacker
		and lastAttacker ~= victim
		and lastAttacker.Parent ~= nil
		and (os.clock() - lastAttackAt) <= CrimeConfig.AttackerAttributionTimeoutSec
	then
		killer = lastAttacker
	end

	local victimRec = getRecord(victim)
	if victimRec.WantedLevel > 0 then
		local killerRec = if killer then getRecord(killer) else nil
		if killer and killerRec and killerRec.WantedLevel == 0 then
			local mult = MasteryService.GetBonuses(killer).BountyGoldMult
			local payout = math.floor(victimRec.BountyGold * mult + 0.5)
			killerRec.GoldBalance += payout
			syncPlayer(killer)
			MasteryService.AddXp(killer, "Warden", CrimeConfig.BountyKillWardenXp)
			toast(killer, "Mastery", string.format("Bounty claimed on %s: +%d Gold.", victim.DisplayName, payout))
			victimRec.WantedLevel = 0
			victimRec.BountyGold = 0
			victimRec.DecayElapsed = 0.0
			syncPlayer(victim)
			toast(victim, "Info", string.format("%s claimed your bounty. You are no longer an Outlaw.", killer.DisplayName))
		else
			toast(
				victim,
				"Crime",
				string.format("You are still an Outlaw (Wanted level %d, bounty %d Gold). You respawn at Smuggler Camp.", victimRec.WantedLevel, victimRec.BountyGold)
			)
		end
		return
	end

	-- A bleed-out after an unlawful shot still counts as murder even though no single hit was lethal
	if killer and not alreadyCredited and isUnlawful(killer, victim) then
		processCrime(killer, victimChar, "Murder")
	end
end

local function handleReport(witness: Player, rawAlertId: unknown)
	if typeof(rawAlertId) ~= "string" then
		return
	end
	local alert = alerts[rawAlertId]
	if not alert or alert.WitnessUserId ~= witness.UserId then
		return
	end
	alerts[rawAlertId] = nil
	if os.clock() > alert.ExpiresAt then
		toast(witness, "Info", "That report window has closed.")
		return
	end

	local event = crimeEvents[alert.EventId]
	if not event or event.Resolved then
		toast(witness, "Info", "Someone already reported that crime.")
		return
	end
	event.Resolved = true

	local suspect = Players:GetPlayerByUserId(alert.SuspectUserId)
	if suspect then
		applyPenalty(suspect, alert.Kind, string.format("%s reported you", witness.DisplayName))
	end

	local witnessRec = getRecord(witness)
	witnessRec.GoldBalance += CrimeConfig.TipsterGoldReward
	syncPlayer(witness)
	MasteryService.AddXp(witness, "Warden", CrimeConfig.TipsterWardenXp)
	toast(witness, "Mastery", string.format("Report filed. +%d Gold.", CrimeConfig.TipsterGoldReward))
end

-- Wanted level drops one step per interval spent outside the Shelter, so hiding at spawn never clears it
local function stepWantedDecay(elapsed: number)
	for player, rec in records do
		if rec.WantedLevel <= 0 then
			continue
		end
		local char = player.Character
		if char and ZoneService.IsInSafeShelter(char) then
			continue
		end
		rec.DecayElapsed += elapsed
		if rec.DecayElapsed < CrimeConfig.WantedDecayIntervalSec then
			continue
		end
		rec.DecayElapsed = 0.0
		rec.WantedLevel -= 1
		if rec.WantedLevel <= 0 then
			rec.WantedLevel = 0
			rec.BountyGold = 0
			toast(player, "Safe", "The law lost your trail. You are no longer an Outlaw.")
		else
			toast(player, "Info", string.format("Wanted level dropped to %d.", rec.WantedLevel))
		end
		syncPlayer(player)
	end
end

function BountyCrimeService.ExportProfileData(player: Player): { [string]: number }
	local rec = getRecord(player)
	return {
		WantedLevel = rec.WantedLevel,
		BountyGold = rec.BountyGold,
		GoldBalance = rec.GoldBalance,
		DecayElapsed = rec.DecayElapsed,
	}
end

function BountyCrimeService.ApplyProfileData(player: Player, rawData: unknown)
	local fresh: CrimeRecord = {
		WantedLevel = 0,
		BountyGold = 0,
		GoldBalance = CrimeConfig.StartingGold,
		DecayElapsed = 0.0,
	}
	if type(rawData) == "table" then
		local data = rawData :: { [string]: any }
		if type(data.GoldBalance) == "number" and data.GoldBalance == data.GoldBalance then
			fresh.GoldBalance = math.clamp(math.floor(data.GoldBalance), 0, 100000000)
		end
		if type(data.WantedLevel) == "number" and data.WantedLevel == data.WantedLevel then
			fresh.WantedLevel = math.clamp(math.floor(data.WantedLevel), 0, CrimeConfig.MaxWantedLevel or 3)
		end
		if fresh.WantedLevel > 0 and type(data.BountyGold) == "number" and data.BountyGold == data.BountyGold then
			fresh.BountyGold = math.clamp(math.floor(data.BountyGold), 0, 1000000)
		end
		if fresh.WantedLevel > 0 and type(data.DecayElapsed) == "number" and data.DecayElapsed == data.DecayElapsed then
			fresh.DecayElapsed = math.clamp(data.DecayElapsed, 0.0, CrimeConfig.WantedDecayIntervalSec)
		end
	end
	records[player] = fresh
	syncPlayer(player)
end

-- Settles active bounty payout to a lawful Warden attacker if a Wanted player disconnects during Combat-Tag
function BountyCrimeService.ResolveCombatLogBounty(victim: Player, lastAttacker: Player?, lastAttackAt: number)
	local victimRec = records[victim]
	if not victimRec or victimRec.WantedLevel <= 0 then
		return
	end
	local killer: Player? = nil
	if
		lastAttacker
		and lastAttacker ~= victim
		and lastAttacker.Parent ~= nil
		and (os.clock() - lastAttackAt) <= CrimeConfig.AttackerAttributionTimeoutSec
	then
		killer = lastAttacker
	end
	if killer then
		local killerRec = getRecord(killer)
		if killerRec.WantedLevel == 0 then
			local mult = MasteryService.GetBonuses(killer).BountyGoldMult
			local payout = math.floor(victimRec.BountyGold * mult + 0.5)
			killerRec.GoldBalance += payout
			syncPlayer(killer)
			MasteryService.AddXp(killer, "Warden", CrimeConfig.BountyKillWardenXp)
			toast(
				killer,
				"Mastery",
				string.format("Combat-log bounty claimed on %s: +%d Gold.", victim.DisplayName, payout)
			)
			victimRec.WantedLevel = 0
			victimRec.BountyGold = 0
			victimRec.DecayElapsed = 0.0
		end
	end
end

export type ActiveBountyEntry = {
	UserId: number,
	PlayerName: string,
	WantedLevel: number,
	BountyGold: number,
}

function BountyCrimeService.GetActiveBounties(): { ActiveBountyEntry }
	local list: { ActiveBountyEntry } = {}
	for player, rec in records do
		if player.Parent and (rec.WantedLevel > 0 or rec.BountyGold > 0) then
			table.insert(list, {
				UserId = player.UserId,
				PlayerName = player.DisplayName ~= "" and player.DisplayName or player.Name,
				WantedLevel = rec.WantedLevel,
				BountyGold = math.floor(rec.BountyGold),
			})
		end
	end
	table.sort(list, function(a, b)
		if a.BountyGold ~= b.BountyGold then
			return a.BountyGold > b.BountyGold
		end
		return a.WantedLevel > b.WantedLevel
	end)
	return list
end

function BountyCrimeService.CleanupPlayer(player: Player)
	records[player] = nil
	selfDefenseRights[player] = nil
	assaultCooldown[player] = nil
	for _, rights in selfDefenseRights do
		rights[player] = nil
	end
	for _, perVictim in assaultCooldown do
		perVictim[player] = nil
	end
end

function BountyCrimeService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotes = survivalRemotes

	survivalRemotes.ReportBandit.OnServerEvent:Connect(handleReport)
	LimbHealthService.RegisterDeathObserver(BountyCrimeService.HandleCharacterDeath)
	MasteryService.SetGoldSpender(BountyCrimeService.SpendGold)

	local function bindPlayer(player: Player)
		getRecord(player)
		syncPlayer(player)
		player.CharacterAdded:Connect(function()
			task.delay(1.0, syncPlayer, player)
		end)
	end
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		task.delay(20.0, function()
			if not player.Parent then
				BountyCrimeService.CleanupPlayer(player)
			end
		end)
	end)

	local accum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < DECAY_TICK_SEC then
			return
		end
		local elapsed = accum
		accum = 0.0
		stepWantedDecay(elapsed)
	end)
end

return BountyCrimeService
