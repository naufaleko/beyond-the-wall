--!strict

local CollectionService = game:GetService("CollectionService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local PartyConfig = require(SurvivalShared:WaitForChild("PartyConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))

type PartyMemberInfo = PartyConfig.PartyMemberInfo
type PartyStateSnapshot = PartyConfig.PartyStateSnapshot
type PartyInvitePayload = PartyConfig.PartyInvitePayload
type PartyRejoinOfferPayload = PartyConfig.PartyRejoinOfferPayload

type MemberEntry = {
	UserId: number,
	Name: string,
	DisplayName: string,
	Player: Player?,
	IsOnline: boolean,
	DisconnectedAt: number?,
}

type PartyRecord = {
	Id: string,
	LeaderUserId: number,
	Members: { MemberEntry },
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
local REJOIN_STORE_NAME = "BeyondTheWall_ActiveSquadRejoin_v1"

local PartyService = {}

local started = false
local nextPartySeq = 0
local partiesById: { [string]: PartyRecord } = {}
local partyIdByPlayer: { [Player]: string } = {}
local partyIdByUserId: { [number]: string } = {}
local invitesByRecipient: { [Player]: { [number]: PendingInvite } } = {}
local lastInviteSentAt: { [Player]: { [number]: number } } = {}
local charConnsByPlayer: { [Player]: RBXScriptConnection } = {}
local pendingRejoinByPlayer: { [Player]: PartyRejoinOfferPayload } = {}

local partyActionRemote: RemoteEvent? = nil
local partySyncRemote: RemoteEvent? = nil
local toastRemote: RemoteEvent? = nil
local rejoinHashMap: MemoryStoreHashMap? = nil

local function getRejoinHashMap(): MemoryStoreHashMap?
	if rejoinHashMap then
		return rejoinHashMap
	end
	if RunService:IsStudio() and game.JobId == "" then
		return nil
	end
	local ok, map = pcall(function()
		return MemoryStoreService:GetHashMap(REJOIN_STORE_NAME)
	end)
	if ok and map then
		rejoinHashMap = map
		return map
	end
	return nil
end

local function writeRejoinSession(userId: number, payload: PartyRejoinOfferPayload)
	local map = getRejoinHashMap()
	if not map then
		return
	end
	task.spawn(function()
		pcall(function()
			map:SetAsync(tostring(userId), payload, PartyConfig.OfflineRejoinTtlSec)
		end)
	end)
end

local function clearRejoinSession(userId: number)
	local map = getRejoinHashMap()
	if not map then
		return
	end
	task.spawn(function()
		pcall(function()
			map:RemoveAsync(tostring(userId))
		end)
	end)
end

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

local function findEntryIndex(rec: PartyRecord, userId: number): number?
	for i, entry in rec.Members do
		if entry.UserId == userId then
			return i
		end
	end
	return nil
end

local function countOnlineMembers(rec: PartyRecord): number
	local count = 0
	for _, entry in rec.Members do
		if entry.IsOnline and entry.Player and entry.Player.Parent then
			count += 1
		end
	end
	return count
end

local function findLeaderDisplayName(rec: PartyRecord): string
	for _, entry in rec.Members do
		if entry.UserId == rec.LeaderUserId then
			return entry.DisplayName
		end
	end
	return if rec.Members[1] then rec.Members[1].DisplayName else "Squad"
end

local function buildSnapshotForRecord(rec: PartyRecord?): PartyStateSnapshot
	if not rec then
		return {
			PartyId = "",
			LeaderUserId = 0,
			Members = {},
		}
	end
	local members: { PartyMemberInfo } = {}
	for _, entry in rec.Members do
		local isOnline = entry.IsOnline and entry.Player ~= nil and entry.Player.Parent ~= nil
		table.insert(members, {
			UserId = entry.UserId,
			Name = entry.Name,
			DisplayName = entry.DisplayName,
			IsLeader = (entry.UserId == rec.LeaderUserId),
			IsOnline = isOnline,
		})
	end
	return {
		PartyId = rec.Id,
		LeaderUserId = rec.LeaderUserId,
		Members = members,
	}
end

local function syncPlayer(player: Player)
	if partySyncRemote and player.Parent then
		local pid = partyIdByPlayer[player]
		local rec = if pid then partiesById[pid] else nil
		partySyncRemote:FireClient(player, "State", buildSnapshotForRecord(rec))
	end
end

local function syncParty(rec: PartyRecord)
	local snapshot = buildSnapshotForRecord(rec)
	for _, entry in rec.Members do
		local plr = entry.Player
		if entry.IsOnline and plr and plr.Parent then
			local role = if entry.UserId == rec.LeaderUserId then "Leader" else "Member"
			stampPlayerPartyAttributes(plr, rec.Id, role)
		end
	end
	for _, entry in rec.Members do
		local plr = entry.Player
		if entry.IsOnline and plr and plr.Parent and partySyncRemote then
			partySyncRemote:FireClient(plr, "State", snapshot)
		end
	end
end

local function dissolveParty(rec: PartyRecord, reasonToast: string?)
	partiesById[rec.Id] = nil
	for _, entry in rec.Members do
		partyIdByUserId[entry.UserId] = nil
		clearRejoinSession(entry.UserId)
		local plr = entry.Player
		if plr then
			partyIdByPlayer[plr] = nil
			if plr.Parent then
				stampPlayerPartyAttributes(plr, "", "")
				syncPlayer(plr)
				if reasonToast then
					sendToast(plr, "Info", reasonToast)
				end
			end
		end
	end
end

-- Permanently remove a member (Leave or Kick); works for both online and offline members.
local function removeMemberFromParty(pid: string, targetUserId: number, reasonToast: string?, notifyRemainingMsg: string?)
	local rec = partiesById[pid]
	if not rec then
		return
	end
	local idx = findEntryIndex(rec, targetUserId)
	if not idx then
		return
	end
	local removed = table.remove(rec.Members, idx)
	partyIdByUserId[targetUserId] = nil
	clearRejoinSession(targetUserId)

	if removed and removed.Player then
		local plr = removed.Player
		partyIdByPlayer[plr] = nil
		if plr.Parent then
			stampPlayerPartyAttributes(plr, "", "")
			if reasonToast then
				sendToast(plr, "Info", reasonToast)
			end
			syncPlayer(plr)
		end
	end

	-- Dissolve only if 1 or fewer total members remain, OR if zero members are currently online.
	if #rec.Members <= 1 or countOnlineMembers(rec) == 0 then
		dissolveParty(rec, "Squad dissolved (no remaining teammates).")
		return
	end

	if rec.LeaderUserId == targetUserId then
		local promoted: MemberEntry? = nil
		for _, entry in rec.Members do
			if entry.IsOnline and entry.Player and entry.Player.Parent then
				promoted = entry
				break
			end
		end
		if not promoted then
			promoted = rec.Members[1]
		end
		if promoted then
			rec.LeaderUserId = promoted.UserId
			if promoted.Player and promoted.Player.Parent then
				sendToast(promoted.Player, "Info", "You are now Squad Leader.")
			end
		end
	end

	if notifyRemainingMsg then
		for _, entry in rec.Members do
			if entry.IsOnline and entry.Player and entry.Player.Parent then
				sendToast(entry.Player, "Info", notifyRemainingMsg)
			end
		end
	end
	syncParty(rec)
end

-- Persistent disconnect: keep member in squad roster marked OFFLINE while teammates stay online.
local function markMemberOfflineOnDisconnect(player: Player)
	local pid = partyIdByPlayer[player]
	partyIdByPlayer[player] = nil
	if not pid then
		return
	end
	local rec = partiesById[pid]
	if not rec then
		return
	end

	local idx = findEntryIndex(rec, player.UserId)
	if not idx then
		return
	end

	local entry = rec.Members[idx]
	entry.Player = nil
	entry.IsOnline = false
	entry.DisconnectedAt = os.clock()

	local onlineCount = countOnlineMembers(rec)
	if onlineCount == 0 then
		dissolveParty(rec, nil)
		return
	end

	-- Promote an online teammate so the active squad can still manage invites/kicks.
	if rec.LeaderUserId == player.UserId then
		for _, other in rec.Members do
			if other.IsOnline and other.Player and other.Player.Parent then
				rec.LeaderUserId = other.UserId
				sendToast(other.Player, "Info", "You are now Squad Leader.")
				break
			end
		end
	end

	if game.JobId ~= "" then
		writeRejoinSession(player.UserId, {
			PartyId = rec.Id,
			LeaderDisplayName = findLeaderDisplayName(rec),
			PlaceId = game.PlaceId,
			JobId = game.JobId,
			OnlineCount = onlineCount,
			TotalCount = #rec.Members,
		})
	end

	for _, other in rec.Members do
		if other.IsOnline and other.Player and other.Player.Parent then
			sendToast(other.Player, "Info", string.format("%s disconnected (OFFLINE in squad).", player.DisplayName))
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
			LeaderUserId = inviter.UserId,
			Members = {
				{
					UserId = inviter.UserId,
					Name = inviter.Name,
					DisplayName = inviter.DisplayName,
					Player = inviter,
					IsOnline = true,
					DisconnectedAt = nil,
				},
			},
		}
		partiesById[newId] = rec
		partyIdByPlayer[inviter] = newId
		partyIdByUserId[inviter.UserId] = newId
	end

	if partyIdByPlayer[recipient] == rec.Id then
		return
	end
	local oldPid = partyIdByPlayer[recipient] or partyIdByUserId[recipient.UserId]
	if oldPid and oldPid ~= rec.Id then
		removeMemberFromParty(oldPid, recipient.UserId, nil, string.format("%s left the squad.", recipient.DisplayName))
	end
	local existingIdx = findEntryIndex(rec, recipient.UserId)
	if existingIdx then
		local entry = rec.Members[existingIdx]
		entry.Player = recipient
		entry.Name = recipient.Name
		entry.DisplayName = recipient.DisplayName
		entry.IsOnline = true
		entry.DisconnectedAt = nil
	else
		table.insert(rec.Members, {
			UserId = recipient.UserId,
			Name = recipient.Name,
			DisplayName = recipient.DisplayName,
			Player = recipient,
			IsOnline = true,
			DisconnectedAt = nil,
		})
	end
	partyIdByPlayer[recipient] = rec.Id
	partyIdByUserId[recipient.UserId] = rec.Id
	pendingRejoinByPlayer[recipient] = nil
	clearRejoinSession(recipient.UserId)

	syncParty(rec)
	local leaderName = findLeaderDisplayName(rec)
	for _, entry in rec.Members do
		local plr = entry.Player
		if entry.IsOnline and plr and plr.Parent then
			if plr == recipient then
				sendToast(plr, "Info", string.format("Joined %s's Squad (Friendly Fire OFF).", leaderName))
			else
				sendToast(plr, "Info", string.format("%s joined the squad (%d/%d).", recipient.DisplayName, #rec.Members, PartyConfig.MaxMembers))
			end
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
	if not rec or rec.LeaderUserId ~= leader.UserId or targetUserId == leader.UserId then
		return
	end
	local idx = findEntryIndex(rec, targetUserId)
	if not idx then
		return
	end
	local targetName = rec.Members[idx].DisplayName
	removeMemberFromParty(pid, targetUserId, "You were removed from the squad.", string.format("%s was removed from the squad.", targetName))
	sendToast(leader, "Info", string.format("Removed %s from squad.", targetName))
end

local function checkCrossServerRejoin(player: Player)
	local map = getRejoinHashMap()
	if not map then
		return
	end
	task.spawn(function()
		local ok, raw = pcall(function()
			return map:GetAsync(tostring(player.UserId))
		end)
		if not ok or typeof(raw) ~= "table" or not player.Parent then
			return
		end
		-- Already rejoined locally while async fetch was in flight.
		if partyIdByPlayer[player] then
			return
		end
		local offer = raw :: PartyRejoinOfferPayload
		if typeof(offer.JobId) ~= "string" or offer.JobId == "" or offer.JobId == game.JobId then
			return
		end
		if typeof(offer.PlaceId) ~= "number" or offer.PlaceId ~= game.PlaceId then
			return
		end
		pendingRejoinByPlayer[player] = offer
		if partySyncRemote and player.Parent then
			partySyncRemote:FireClient(player, "RejoinOffer", offer)
		end
	end)
end

local function bindPlayer(player: Player)
	local restoredPid = partyIdByUserId[player.UserId]
	local restoredRec = if restoredPid then partiesById[restoredPid] else nil
	if restoredPid and restoredRec then
		local idx = findEntryIndex(restoredRec, player.UserId)
		if idx then
			local entry = restoredRec.Members[idx]
			entry.Player = player
			entry.Name = player.Name
			entry.DisplayName = player.DisplayName
			entry.IsOnline = true
			entry.DisconnectedAt = nil
			partyIdByPlayer[player] = restoredPid
			clearRejoinSession(player.UserId)
			syncParty(restoredRec)
			sendToast(player, "Info", "Reconnected to your active squad.")
			for _, other in restoredRec.Members do
				if other.IsOnline and other.Player and other.Player ~= player and other.Player.Parent then
					sendToast(other.Player, "Info", string.format("%s reconnected (ONLINE).", player.DisplayName))
				end
			end
		else
			partyIdByUserId[player.UserId] = nil
		end
	end

	local curPid = partyIdByPlayer[player] or ""
	local rec = if curPid ~= "" then partiesById[curPid] else nil
	local role = if rec then (if rec.LeaderUserId == player.UserId then "Leader" else "Member") else ""
	stampPlayerPartyAttributes(player, curPid, role)

	if charConnsByPlayer[player] then
		charConnsByPlayer[player]:Disconnect()
	end
	charConnsByPlayer[player] = player.CharacterAdded:Connect(function(char: Model)
		local activePid = partyIdByPlayer[player] or ""
		local activeRec = if activePid ~= "" then partiesById[activePid] else nil
		local activeRole = if activeRec then (if activeRec.LeaderUserId == player.UserId then "Leader" else "Member") else ""
		char:SetAttribute(PARTY_ATTR, activePid)
		char:SetAttribute(ROLE_ATTR, activeRole)
	end)

	if curPid == "" then
		checkCrossServerRejoin(player)
	end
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
		pendingRejoinByPlayer[plr] = nil
		for recipient, map in invitesByRecipient do
			if map[plr.UserId] then
				map[plr.UserId] = nil
				if partySyncRemote and recipient.Parent then
					partySyncRemote:FireClient(recipient, "InviteCleared", plr.UserId)
				end
			end
		end
		markMemberOfflineOnDisconnect(plr)
	end)

	act.OnServerEvent:Connect(function(player: Player, rawCmd: unknown, rawArg: unknown)
		if typeof(rawCmd) ~= "string" then
			return
		end
		if rawCmd == "RequestSync" then
			syncPlayer(player)
			local offer = pendingRejoinByPlayer[player]
			if offer and partySyncRemote then
				partySyncRemote:FireClient(player, "RejoinOffer", offer)
			end
		elseif rawCmd == "Invite" and typeof(rawArg) == "number" then
			handleInvite(player, math.floor(rawArg))
		elseif rawCmd == "Accept" and typeof(rawArg) == "number" then
			handleAccept(player, math.floor(rawArg))
		elseif rawCmd == "Decline" and typeof(rawArg) == "number" then
			handleDecline(player, math.floor(rawArg))
		elseif rawCmd == "Leave" then
			local pid = partyIdByPlayer[player] or partyIdByUserId[player.UserId]
			if pid then
				removeMemberFromParty(pid, player.UserId, "You left the squad.", string.format("%s left the squad.", player.DisplayName))
			else
				stampPlayerPartyAttributes(player, "", "")
				syncPlayer(player)
			end
		elseif rawCmd == "Kick" and typeof(rawArg) == "number" then
			handleKick(player, math.floor(rawArg))
		elseif rawCmd == "RejoinSquad" then
			local offer = pendingRejoinByPlayer[player]
			if not offer then
				sendToast(player, "Danger", "Active squad session is no longer available.")
				return
			end
			pendingRejoinByPlayer[player] = nil
			if partySyncRemote then
				partySyncRemote:FireClient(player, "RejoinCleared")
			end
			sendToast(player, "Info", "Reconnecting to your squad server...")
			local ok = pcall(function()
				TeleportService:TeleportToPlaceInstance(offer.PlaceId, offer.JobId, player)
			end)
			if not ok then
				clearRejoinSession(player.UserId)
				sendToast(player, "Danger", "Could not rejoin squad server (session may have ended).")
			end
		elseif rawCmd == "DismissRejoin" then
			pendingRejoinByPlayer[player] = nil
			clearRejoinSession(player.UserId)
			if partySyncRemote then
				partySyncRemote:FireClient(player, "RejoinCleared")
			end
		end
	end)
end

return table.freeze(PartyService)
