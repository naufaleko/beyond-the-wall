--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local PartyConfig = require(SurvivalShared:WaitForChild("PartyConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))

type PartyMemberInfo = PartyConfig.PartyMemberInfo
type PartyStateSnapshot = PartyConfig.PartyStateSnapshot
type PartyInvitePayload = PartyConfig.PartyInvitePayload

type PartyRecord = {
	Id: string,
	Leader: Player,
	Members: { Player },
}

type PendingInvite = {
	InviterUserId: number,
	InviterName: string,
	InviterDisplayName: string,
	InviterPartyId: string,
	ExpiresAt: number,
}

local PARTY_ATTR = PartyConfig.PartyIdAttribute
local ROLE_ATTR = PartyConfig.PartyRoleAttribute

local PartyService = {}

local started = false
local nextPartySeq = 0
local partiesById: { [string]: PartyRecord } = {}
local partyIdByPlayer: { [Player]: string } = {}
local invitesByRecipient: { [Player]: { [number]: PendingInvite } } = {}
local lastInviteSentAt: { [Player]: { [number]: number } } = {}
local charConnsByPlayer: { [Player]: RBXScriptConnection } = {}

local partyActionRemote: RemoteEvent? = nil
local partySyncRemote: RemoteEvent? = nil
local toastRemote: RemoteEvent? = nil

local function sendToast(player: Player?, category: string, message: string)
	if player and player.Parent and toastRemote then
		toastRemote:FireClient(player, category, message)
	end
end

local function stampPlayerPartyAttributes(player: Player, partyId: string, role: string)
	if not player.Parent then
		return
	end
	player:SetAttribute(PARTY_ATTR, partyId)
	player:SetAttribute(ROLE_ATTR, role)
	local char = player.Character
	if char then
		char:SetAttribute(PARTY_ATTR, partyId)
		char:SetAttribute(ROLE_ATTR, role)
	end
end

local function buildSnapshotForPlayer(player: Player): PartyStateSnapshot
	local pid = partyIdByPlayer[player]
	local rec = if pid then partiesById[pid] else nil
	if not rec then
		return {
			PartyId = "",
			LeaderUserId = 0,
			Members = {},
		}
	end
	local members: { PartyMemberInfo } = {}
	for _, member in rec.Members do
		if member.Parent then
			table.insert(members, {
				UserId = member.UserId,
				Name = member.Name,
				DisplayName = member.DisplayName,
				IsLeader = (member == rec.Leader),
			})
		end
	end
	return {
		PartyId = rec.Id,
		LeaderUserId = rec.Leader.UserId,
		Members = members,
	}
end

local function syncPlayer(player: Player)
	if partySyncRemote and player.Parent then
		partySyncRemote:FireClient(player, "State", buildSnapshotForPlayer(player))
	end
end

local function syncParty(rec: PartyRecord)
	for _, member in rec.Members do
		local role = if member == rec.Leader then "Leader" else "Member"
		stampPlayerPartyAttributes(member, rec.Id, role)
	end
	for _, member in rec.Members do
		syncPlayer(member)
	end
end

local function removePlayerFromCurrentParty(player: Player, reasonToast: string?)
	local pid = partyIdByPlayer[player]
	if not pid then
		stampPlayerPartyAttributes(player, "", "")
		syncPlayer(player)
		return
	end

	partyIdByPlayer[player] = nil
	stampPlayerPartyAttributes(player, "", "")
	if reasonToast and player.Parent then
		sendToast(player, "Info", reasonToast)
	end
	syncPlayer(player)

	local rec = partiesById[pid]
	if not rec then
		return
	end

	local idx = table.find(rec.Members, player)
	if idx then
		table.remove(rec.Members, idx)
	end

	-- Dissolve automatically when only 1 survivor remains so solo players carry no stale PartyId
	if #rec.Members <= 1 then
		local lone = rec.Members[1]
		partiesById[pid] = nil
		if lone then
			partyIdByPlayer[lone] = nil
			stampPlayerPartyAttributes(lone, "", "")
			syncPlayer(lone)
			sendToast(lone, "Info", "Squad dissolved (no remaining teammates).")
		end
		return
	end

	if rec.Leader == player then
		rec.Leader = rec.Members[1]
		sendToast(rec.Leader, "Info", "You are now Squad Leader.")
	end
	for _, member in rec.Members do
		if member ~= player then
			sendToast(member, "Info", string.format("%s left the squad.", player.DisplayName))
		end
	end
	syncParty(rec)
end

local function findPlayerByUserId(userId: number): Player?
	for _, plr in Players:GetPlayers() do
		if plr.UserId == userId then
			return plr
		end
	end
	return nil
end

local function handleInvite(sender: Player, targetUserId: number)
	local target = findPlayerByUserId(targetUserId)
	if not target or target == sender then
		return
	end

	local senderPid = partyIdByPlayer[sender]
	local senderRec = if senderPid then partiesById[senderPid] else nil
	if senderRec and #senderRec.Members >= PartyConfig.MaxMembers then
		sendToast(sender, "Danger", string.format("Squad is full (%d/%d).", PartyConfig.MaxMembers, PartyConfig.MaxMembers))
		return
	end

	local targetPid = partyIdByPlayer[target]
	if senderPid and targetPid == senderPid then
		sendToast(sender, "Info", string.format("%s is already in your squad.", target.DisplayName))
		return
	end

	local now = os.clock()
	local sentMap = lastInviteSentAt[sender]
	if not sentMap then
		sentMap = {}
		lastInviteSentAt[sender] = sentMap
	end
	local lastSent = sentMap[target.UserId] or -10.0
	if (now - lastSent) < PartyConfig.InviteCooldownSec then
		return
	end
	sentMap[target.UserId] = now

	local recInvites = invitesByRecipient[target]
	if not recInvites then
		recInvites = {}
		invitesByRecipient[target] = recInvites
	end
	recInvites[sender.UserId] = {
		InviterUserId = sender.UserId,
		InviterName = sender.Name,
		InviterDisplayName = sender.DisplayName,
		InviterPartyId = senderPid or "",
		ExpiresAt = now + PartyConfig.InviteExpirySec,
	}

	local payload: PartyInvitePayload = {
		InviterUserId = sender.UserId,
		InviterName = sender.Name,
		InviterDisplayName = sender.DisplayName,
		PartyId = senderPid or "NEW",
		MemberCount = if senderRec then #senderRec.Members else 1,
		ExpiresInSec = PartyConfig.InviteExpirySec,
	}
	if partySyncRemote then
		partySyncRemote:FireClient(target, "Invite", payload)
	end
	sendToast(sender, "Info", string.format("Squad invite sent to %s.", target.DisplayName))
end

local function handleAccept(recipient: Player, inviterUserId: number)
	local recInvites = invitesByRecipient[recipient]
	local inv = if recInvites then recInvites[inviterUserId] else nil
	if not inv then
		sendToast(recipient, "Danger", "Squad invite expired.")
		return
	end
	if recInvites then
		recInvites[inviterUserId] = nil
	end
	if partySyncRemote then
		partySyncRemote:FireClient(recipient, "InviteCleared", inviterUserId)
	end
	if os.clock() > inv.ExpiresAt then
		sendToast(recipient, "Danger", "Squad invite expired.")
		return
	end

	local inviter = findPlayerByUserId(inviterUserId)
	if not inviter or not inviter.Parent then
		sendToast(recipient, "Danger", "Inviter is no longer in the server.")
		return
	end

	local inviterPid = partyIdByPlayer[inviter]
	if (inviterPid or "") ~= inv.InviterPartyId then
		sendToast(recipient, "Danger", "Squad invite is no longer valid.")
		return
	end
	local rec: PartyRecord
	if inviterPid and partiesById[inviterPid] then
		rec = partiesById[inviterPid]
		if #rec.Members >= PartyConfig.MaxMembers then
			sendToast(
				recipient,
				"Danger",
				string.format("That squad is already full (%d/%d).", PartyConfig.MaxMembers, PartyConfig.MaxMembers)
			)
			return
		end
	else
		nextPartySeq += 1
		local newId = "PTY_" .. tostring(nextPartySeq)
		rec = {
			Id = newId,
			Leader = inviter,
			Members = { inviter },
		}
		partiesById[newId] = rec
		partyIdByPlayer[inviter] = newId
	end

	if partyIdByPlayer[recipient] == rec.Id then
		return
	end
	if partyIdByPlayer[recipient] and partyIdByPlayer[recipient] ~= rec.Id then
		removePlayerFromCurrentParty(recipient, nil)
	end
	if not table.find(rec.Members, recipient) then
		table.insert(rec.Members, recipient)
	end
	partyIdByPlayer[recipient] = rec.Id

	syncParty(rec)
	for _, member in rec.Members do
		if member == recipient then
			sendToast(member, "Info", string.format("Joined %s's Squad (Friendly Fire OFF).", rec.Leader.DisplayName))
		else
			sendToast(member, "Info", string.format("%s joined the squad (%d/%d).", recipient.DisplayName, #rec.Members, PartyConfig.MaxMembers))
		end
	end
end

local function handleDecline(recipient: Player, inviterUserId: number)
	local recInvites = invitesByRecipient[recipient]
	if recInvites and recInvites[inviterUserId] then
		recInvites[inviterUserId] = nil
		local inviter = findPlayerByUserId(inviterUserId)
		if inviter then
			sendToast(inviter, "Info", string.format("%s declined your squad invite.", recipient.DisplayName))
		end
	end
	if partySyncRemote then
		partySyncRemote:FireClient(recipient, "InviteCleared", inviterUserId)
	end
end

local function handleKick(leader: Player, targetUserId: number)
	local pid = partyIdByPlayer[leader]
	local rec = if pid then partiesById[pid] else nil
	if not rec or rec.Leader ~= leader or targetUserId == leader.UserId then
		return
	end
	local target = findPlayerByUserId(targetUserId)
	if target and partyIdByPlayer[target] == pid then
		removePlayerFromCurrentParty(target, "You were removed from the squad.")
		sendToast(leader, "Info", string.format("Removed %s from squad.", target.DisplayName))
	end
end

local function bindPlayer(player: Player)
	local curPid = partyIdByPlayer[player] or ""
	local rec = if curPid ~= "" then partiesById[curPid] else nil
	local role = if rec then (if rec.Leader == player then "Leader" else "Member") else ""
	stampPlayerPartyAttributes(player, curPid, role)

	if charConnsByPlayer[player] then
		charConnsByPlayer[player]:Disconnect()
	end
	charConnsByPlayer[player] = player.CharacterAdded:Connect(function(char: Model)
		local activePid = partyIdByPlayer[player] or ""
		local activeRec = if activePid ~= "" then partiesById[activePid] else nil
		local activeRole = if activeRec then (if activeRec.Leader == player then "Leader" else "Member") else ""
		char:SetAttribute(PARTY_ATTR, activePid)
		char:SetAttribute(ROLE_ATTR, activeRole)
	end)
end

function PartyService.ArePlayersInSameParty(playerA: Player?, playerB: Player?): boolean
	if not playerA or not playerB or playerA == playerB then
		return false
	end
	local pidA = partyIdByPlayer[playerA]
	return pidA ~= nil and pidA ~= "" and pidA == partyIdByPlayer[playerB]
end

function PartyService.GetPlayerPartyId(player: Player): string
	return partyIdByPlayer[player] or ""
end

-- Helper for Studio MCP automated tests to link synthetic R15 models into a shared squad
function PartyService.AssignSyntheticPartyToModels(models: { Model }, partyId: string?)
	local pid = partyId or ""
	for _, m in models do
		m:SetAttribute(PARTY_ATTR, pid)
		if pid ~= "" then
			CollectionService:AddTag(m, "ShdSyntheticPartyRig")
		else
			CollectionService:RemoveTag(m, "ShdSyntheticPartyRig")
		end
	end
end

function PartyService.Start()
	if started then
		return
	end
	started = true

	local survRemotes = SurvivalRemotes.EnsureServerRemotes()
	toastRemote = survRemotes.SurvivalToast
	local act, syn = PartyConfig.EnsureRemotes(survRemotes.Folder)
	partyActionRemote = act
	partySyncRemote = syn

	for _, plr in Players:GetPlayers() do
		bindPlayer(plr)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(plr: Player)
		local conn = charConnsByPlayer[plr]
		if conn then
			conn:Disconnect()
			charConnsByPlayer[plr] = nil
		end
		invitesByRecipient[plr] = nil
		lastInviteSentAt[plr] = nil
		for recipient, map in invitesByRecipient do
			if map[plr.UserId] then
				map[plr.UserId] = nil
				if partySyncRemote and recipient.Parent then
					partySyncRemote:FireClient(recipient, "InviteCleared", plr.UserId)
				end
			end
		end
		removePlayerFromCurrentParty(plr, nil)
	end)

	act.OnServerEvent:Connect(function(player: Player, rawCmd: unknown, rawArg: unknown)
		if typeof(rawCmd) ~= "string" then
			return
		end
		if rawCmd == "RequestSync" then
			syncPlayer(player)
		elseif rawCmd == "Invite" and typeof(rawArg) == "number" then
			handleInvite(player, math.floor(rawArg))
		elseif rawCmd == "Accept" and typeof(rawArg) == "number" then
			handleAccept(player, math.floor(rawArg))
		elseif rawCmd == "Decline" and typeof(rawArg) == "number" then
			handleDecline(player, math.floor(rawArg))
		elseif rawCmd == "Leave" then
			removePlayerFromCurrentParty(player, "You left the squad.")
		elseif rawCmd == "Kick" and typeof(rawArg) == "number" then
			handleKick(player, math.floor(rawArg))
		end
	end)
end

return table.freeze(PartyService)
