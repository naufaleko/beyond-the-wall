--!strict
-- Deterministic execution bridge so weapon animations & ready stances always apply cleanly
-- right after ALS + ProceduralGait on the exact same PreSimulation frame (zero race, zero fighting).
local AnimBridge = {}

local handlers = setmetatable({}, { __mode = 'k' })
local duelHandlers = setmetatable({}, { __mode = 'k' })

function AnimBridge.register(character, fn)
	handlers[character] = fn
end

function AnimBridge.unregister(character, fn)
	if not fn or handlers[character] == fn then
		handlers[character] = nil
	end
end

function AnimBridge.registerDuel(character, fn)
	duelHandlers[character] = fn
end

function AnimBridge.unregisterDuel(character, fn)
	if not fn or duelHandlers[character] == fn then
		duelHandlers[character] = nil
	end
end

function AnimBridge.getOverrideWeight(character)
	return math.clamp(character:GetAttribute('WeaponOverrideWeight') or 0, 0, 1)
end

function AnimBridge.applyAfterALS(character, dt)
	local dfn = duelHandlers[character]
	if dfn and (character:GetAttribute('DuelLockedOn') == true or character:GetAttribute('SurvivalDuelLockedOn') == true) then
		dfn(dt)
		return
	end
	local fn = handlers[character]
	if fn then
		fn(dt)
	end
end

return AnimBridge
