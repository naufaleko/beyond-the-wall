--!strict

export type DevAccessConfig = {
	-- Player attribute. Only the server sets it
	CreativeModeAttribute: string,
	UserIds: { number },
	IsAuthorizedUserId: (userId: number) -> boolean,
	IsPermanentUserId: (userId: number) -> boolean,
	GrantRuntimeAdmin: (userId: number) -> (),
	RevokeRuntimeAdmin: (userId: number) -> boolean,
}

local userIds: { number } = {
	114232135,
	10334568000,
	8745978272,
	7658558358,
	172361566,
}

local runtimeAdmins: { [number]: boolean } = {}

local function isPermanentUserId(userId: number): boolean
	for _, allowedUserId in userIds do
		if userId == allowedUserId then
			return true
		end
	end
	return false
end

local function isAuthorizedUserId(userId: number): boolean
	return isPermanentUserId(userId) or runtimeAdmins[userId] == true
end

local function grantRuntimeAdmin(userId: number)
	runtimeAdmins[userId] = true
end

local function revokeRuntimeAdmin(userId: number): boolean
	if isPermanentUserId(userId) then
		return false
	end
	runtimeAdmins[userId] = nil
	return true
end

local config: DevAccessConfig = {
	CreativeModeAttribute = "DevCreativeMode",
	UserIds = userIds,
	IsAuthorizedUserId = isAuthorizedUserId,
	IsPermanentUserId = isPermanentUserId,
	GrantRuntimeAdmin = grantRuntimeAdmin,
	RevokeRuntimeAdmin = revokeRuntimeAdmin,
}

return config
