--!strict

export type PartyMemberInfo = {
	UserId: number,
	Name: string,
	DisplayName: string,
	IsLeader: boolean,
	IsOnline: boolean,
}

export type PartyStateSnapshot = {
	PartyId: string,
	LeaderUserId: number,
	Members: { PartyMemberInfo },
}

export type PartyInvitePayload = {
	InviterUserId: number,
	InviterName: string,
	InviterDisplayName: string,
	PartyId: string,
	MemberCount: number,
	ExpiresInSec: number,
}

export type PartyRejoinOfferPayload = {
	PartyId: string,
	LeaderDisplayName: string,
	PlaceId: number,
	JobId: string,
	OnlineCount: number,
	TotalCount: number,
}

local PartyConfig = {
	MaxMembers = 4,
	InviteExpirySec = 30.0,
	InviteCooldownSec = 1.2,
	OfflineRejoinTtlSec = 600,
	EnemyWorldMarkerMaxDist = 135,
	EnemyMapMarkerMaxDist = 360,
	PartyIdAttribute = "PartyId",
	PartyRoleAttribute = "PartyRole",
	PartyActionRemoteName = "PartyAction",
	PartySyncRemoteName = "PartySync",
}

function PartyConfig.EnsureRemotes(folder: Folder): (RemoteEvent, RemoteEvent)
	local act = folder:FindFirstChild(PartyConfig.PartyActionRemoteName)
	local partyAction: RemoteEvent
	if act and act:IsA("RemoteEvent") then
		partyAction = act
	else
		partyAction = Instance.new("RemoteEvent")
		partyAction.Name = PartyConfig.PartyActionRemoteName
		partyAction.Parent = folder
	end

	local syn = folder:FindFirstChild(PartyConfig.PartySyncRemoteName)
	local partySync: RemoteEvent
	if syn and syn:IsA("RemoteEvent") then
		partySync = syn
	else
		partySync = Instance.new("RemoteEvent")
		partySync.Name = PartyConfig.PartySyncRemoteName
		partySync.Parent = folder
	end

	return partyAction, partySync
end

function PartyConfig.WaitForRemotes(folder: Instance, timeoutSec: number?): (RemoteEvent?, RemoteEvent?)
	local t = timeoutSec or 10.0
	local act = folder:WaitForChild(PartyConfig.PartyActionRemoteName, t)
	local syn = folder:WaitForChild(PartyConfig.PartySyncRemoteName, t)
	if act and act:IsA("RemoteEvent") and syn and syn:IsA("RemoteEvent") then
		return act, syn
	end
	return nil, nil
end

return table.freeze(PartyConfig)
