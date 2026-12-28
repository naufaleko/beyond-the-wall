--!strict

export type DevAccessConfig = {
	UserIds: { number },
	IsAuthorizedUserId: (userId: number) -> boolean,
}

local userIds: { number } = {
	114232135,
	10334568000,
	8745978272,
	7658558358,

}

local function isAuthorizedUserId(userId: number): boolean
	for _, allowedUserId in userIds do
		if userId == allowedUserId then
			return true
		end
	end
	return false
end

local config: DevAccessConfig = {
	UserIds = userIds,
	IsAuthorizedUserId = isAuthorizedUserId,
}

return config
