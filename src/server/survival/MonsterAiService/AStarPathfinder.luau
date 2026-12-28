--!strict

local AStarPathfinder = {}

export type FindPathOptions = {
	StartPos: Vector3,
	GoalPos: Vector3,
	HipHeight: number,
	AgentRadius: number,
	MaxStepUp: number,
	MaxDropOff: number,
	MinWalkableNormalY: number,
	AllowShelter: boolean,
	CellSize: number?,
	MaxExpansions: number?,
	YieldEvery: number?,
	SampleGroundHit: (worldXZ: Vector3, fallbackY: number, maxStartOffset: number?) -> (number, Vector3),
	IsInsideOrNearShelter: (pos: Vector3) -> boolean,
	IsBlockedHorizontal: (fromPos: Vector3, dirXZ: Vector3, dist: number, groundY: number) -> boolean,
}

export type FindPathResult = {
	Waypoints: { Vector3 },
	ReachedGoal: boolean,
	IsPartial: boolean,
	ExpandedNodes: number,
}

local SQRT2 = math.sqrt(2)
local CELL_PACK_OFFSET = 32768
local CELL_PACK_STRIDE = 65536
local DEFAULT_CELL_SIZE = 5.0
local LARGE_DIST_CELL_SIZE = 7.0
local LARGE_DIST_THRESHOLD = 110.0
local DEFAULT_MAX_EXPANSIONS = 220
local DEFAULT_YIELD_EVERY = 48

-- 8 directions: 4 cardinal first, then 4 diagonal (diagonal skips if adjacent cardinals are blocked)
local NEIGHBOR_DX: { number } = table.freeze({ 1, -1, 0, 0, 1, 1, -1, -1 })
local NEIGHBOR_DZ: { number } = table.freeze({ 0, 0, 1, -1, 1, -1, 1, -1 })
local NEIGHBOR_COST: { number } = table.freeze({ 1.0, 1.0, 1.0, 1.0, SQRT2, SQRT2, SQRT2, SQRT2 })

local function packCell(gx: number, gz: number): number
	return (gx + CELL_PACK_OFFSET) * CELL_PACK_STRIDE + (gz + CELL_PACK_OFFSET)
end

local function worldToCell(x: number, z: number, cellSize: number): (number, number)
	return math.floor(x / cellSize + 0.5), math.floor(z / cellSize + 0.5)
end

local function cellToWorldXZ(gx: number, gz: number, cellSize: number): (number, number)
	return gx * cellSize, gz * cellSize
end

local function octileHeuristic(gx: number, gz: number, goalX: number, goalZ: number): number
	local dx = math.abs(gx - goalX)
	local dz = math.abs(gz - goalZ)
	if dx > dz then
		return dx + (SQRT2 - 1.0) * dz
	end
	return dz + (SQRT2 - 1.0) * dx
end

local function heapPush(keys: { number }, fs: { number }, key: number, fVal: number)
	local idx = #keys + 1
	keys[idx] = key
	fs[idx] = fVal
	while idx > 1 do
		local parent = idx // 2
		if fs[idx] < fs[parent] then
			keys[idx], keys[parent] = keys[parent], keys[idx]
			fs[idx], fs[parent] = fs[parent], fs[idx]
			idx = parent
		else
			break
		end
	end
end

local function heapPop(keys: { number }, fs: { number }): (number, number)
	local topKey = keys[1]
	local topF = fs[1]
	local last = #keys
	if last <= 1 then
		keys[1] = nil
		fs[1] = nil
		return topKey, topF
	end
	keys[1] = keys[last]
	fs[1] = fs[last]
	keys[last] = nil
	fs[last] = nil

	local size = last - 1
	local idx = 1
	while true do
		local left = idx * 2
		if left > size then
			break
		end
		local right = left + 1
		local smallest = left
		if right <= size and fs[right] < fs[left] then
			smallest = right
		end
		if fs[smallest] < fs[idx] then
			keys[idx], keys[smallest] = keys[smallest], keys[idx]
			fs[idx], fs[smallest] = fs[smallest], fs[idx]
			idx = smallest
		else
			break
		end
	end
	return topKey, topF
end

local function reconstructWaypoints(
	endKey: number,
	startKey: number,
	parentKey: { [number]: number },
	nodePos: { [number]: Vector3 },
	goalPos: Vector3,
	reachedGoal: boolean
): { Vector3 }
	local reversed: { Vector3 } = {}
	local cur: number? = endKey
	local guard = 0
	while cur and guard < 1024 do
		guard += 1
		if cur == startKey then
			break
		end
		local pos = nodePos[cur]
		if pos then
			table.insert(reversed, pos)
		end
		cur = parentKey[cur]
	end

	local out: { Vector3 } = {}
	for i = #reversed, 1, -1 do
		table.insert(out, reversed[i])
	end
	if reachedGoal then
		if #out == 0 then
			table.insert(out, goalPos)
		else
			out[#out] = Vector3.new(goalPos.X, out[#out].Y, goalPos.Z)
		end
	end
	return out
end

function AStarPathfinder.FindPath(opts: FindPathOptions): FindPathResult
	local startPos = opts.StartPos
	local goalPos = opts.GoalPos
	local flatDelta = Vector3.new(goalPos.X - startPos.X, 0, goalPos.Z - startPos.Z)
	local flatDist = flatDelta.Magnitude

	local cellSize = opts.CellSize or (if flatDist > LARGE_DIST_THRESHOLD then LARGE_DIST_CELL_SIZE else DEFAULT_CELL_SIZE)
	local maxExpansions = opts.MaxExpansions or DEFAULT_MAX_EXPANSIONS
	local yieldEvery = opts.YieldEvery or DEFAULT_YIELD_EVERY

	local startGX, startGZ = worldToCell(startPos.X, startPos.Z, cellSize)
	local goalGX, goalGZ = worldToCell(goalPos.X, goalPos.Z, cellSize)
	local startKey = packCell(startGX, startGZ)
	local goalKey = packCell(goalGX, goalGZ)
	local startGroundY = startPos.Y - opts.HipHeight

	if startKey == goalKey or flatDist < cellSize * 0.65 then
		return {
			Waypoints = { Vector3.new(goalPos.X, startGroundY, goalPos.Z) },
			ReachedGoal = true,
			IsPartial = false,
			ExpandedNodes = 0,
		}
	end

	-- Fast direct raycast check avoids expanding any A* nodes when the line is unobstructed.
	if flatDist <= 28.0 then
		local dirUnit = flatDelta.Unit
		if not opts.IsBlockedHorizontal(startPos, dirUnit, flatDist, startGroundY) then
			local midPos = startPos + flatDelta * 0.5
			if opts.AllowShelter or not opts.IsInsideOrNearShelter(midPos) then
				local midY, midNorm = opts.SampleGroundHit(midPos, startGroundY, opts.MaxStepUp + 2.5)
				if
					(midY - startGroundY) <= opts.MaxStepUp
					and (startGroundY - midY) <= opts.MaxDropOff
					and (midY <= startGroundY + 0.30 or midNorm.Y >= opts.MinWalkableNormalY)
				then
					local goalY = opts.SampleGroundHit(goalPos, midY, opts.MaxStepUp + 2.5)
					return {
						Waypoints = { Vector3.new(goalPos.X, goalY, goalPos.Z) },
						ReachedGoal = true,
						IsPartial = false,
						ExpandedNodes = 0,
					}
				end
			end
		end
	end

	local gScore: { [number]: number } = { [startKey] = 0.0 }
	local fScore: { [number]: number } = {}
	local parentKey: { [number]: number } = {}
	local closed: { [number]: boolean } = {}
	local nodePos: { [number]: Vector3 } = { [startKey] = Vector3.new(startPos.X, startGroundY, startPos.Z) }
	local nodeGX: { [number]: number } = { [startKey] = startGX }
	local nodeGZ: { [number]: number } = { [startKey] = startGZ }
	local groundCache: { [number]: number? } = { [startKey] = startGroundY }
	local shelterBlockedCache: { [number]: boolean } = {}

	local heapKeys: { number } = {}
	local heapFs: { number } = {}

	local startH = octileHeuristic(startGX, startGZ, goalGX, goalGZ)
	fScore[startKey] = startH
	heapPush(heapKeys, heapFs, startKey, startH)

	local bestKey = startKey
	local bestH = startH
	local expanded = 0

	local function isEdgeStepWalkable(
		fromGX: number,
		fromGZ: number,
		fromGroundY: number,
		fromPos: Vector3,
		toGX: number,
		toGZ: number,
		toKey: number,
		dx: number,
		dz: number
	): (boolean, number, Vector3)
		local wx, wz = cellToWorldXZ(toGX, toGZ, cellSize)
		local candXZ = Vector3.new(wx, fromGroundY, wz)

		local blockedShelter = shelterBlockedCache[toKey]
		if blockedShelter == nil then
			blockedShelter = (not opts.AllowShelter) and opts.IsInsideOrNearShelter(candXZ)
			shelterBlockedCache[toKey] = blockedShelter
		end
		if blockedShelter then
			return false, fromGroundY, candXZ
		end

		local segVec = Vector3.new(wx - fromPos.X, 0, wz - fromPos.Z)
		local segDist = segVec.Magnitude
		if segDist > 0.05 then
			local segDir = segVec / segDist
			local probeDist = segDist + math.min(opts.AgentRadius * 0.35, 1.2)
			if opts.IsBlockedHorizontal(fromPos, segDir, probeDist, fromGroundY) then
				return false, fromGroundY, candXZ
			end
		end

		local cachedY = groundCache[toKey]
		if cachedY == nil then
			local gy, gNorm = opts.SampleGroundHit(candXZ, fromGroundY, opts.MaxStepUp + 2.5)
			if (gy - fromGroundY) > opts.MaxStepUp then
				return false, gy, candXZ
			end
			if (fromGroundY - gy) > opts.MaxDropOff then
				return false, gy, candXZ
			end
			if gy > (fromGroundY + 0.30) and gNorm.Y < opts.MinWalkableNormalY then
				return false, gy, candXZ
			end
			groundCache[toKey] = gy
			cachedY = gy
		else
			if (cachedY - fromGroundY) > opts.MaxStepUp or (fromGroundY - cachedY) > opts.MaxDropOff then
				return false, cachedY, candXZ
			end
		end

		local nextY = cachedY :: number
		return true, nextY, Vector3.new(wx, nextY, wz)
	end

	while #heapKeys > 0 and expanded < maxExpansions do
		local curKey, poppedF = heapPop(heapKeys, heapFs)
		local knownF = fScore[curKey]
		if closed[curKey] or (knownF ~= nil and poppedF > knownF + 1e-4) then
			continue
		end

		if curKey == goalKey then
			local waypoints = reconstructWaypoints(goalKey, startKey, parentKey, nodePos, goalPos, true)
			return {
				Waypoints = waypoints,
				ReachedGoal = true,
				IsPartial = false,
				ExpandedNodes = expanded,
			}
		end

		closed[curKey] = true
		expanded += 1

		-- Yield periodically so large A* searches stay smooth on server Heartbeat.
		if yieldEvery > 0 and (expanded % yieldEvery) == 0 then
			task.wait()
		end

		local curGX = nodeGX[curKey]
		local curGZ = nodeGZ[curKey]
		local curGroundY = groundCache[curKey] or startGroundY
		local curPos = Vector3.new(nodePos[curKey].X, curGroundY + opts.HipHeight, nodePos[curKey].Z)
		local curG = gScore[curKey]

		local curH = octileHeuristic(curGX, curGZ, goalGX, goalGZ)
		if curH < bestH then
			bestH = curH
			bestKey = curKey
		end

		local cardinalOpen = { false, false, false, false }
		for dirIdx = 1, 8 do
			local dx = NEIGHBOR_DX[dirIdx]
			local dz = NEIGHBOR_DZ[dirIdx]
			local nGX = curGX + dx
			local nGZ = curGZ + dz
			local nKey = packCell(nGX, nGZ)
			if closed[nKey] then
				if dirIdx <= 4 then
					cardinalOpen[dirIdx] = true
				end
				continue
			end

			-- Prevent cutting corners diagonally through solid props or walls.
			if dirIdx > 4 then
				local xIdx = if dx > 0 then 1 else 2
				local zIdx = if dz > 0 then 3 else 4
				if not (cardinalOpen[xIdx] and cardinalOpen[zIdx]) then
					continue
				end
			end

			local walkable, nextY, nextWorldPos = isEdgeStepWalkable(curGX, curGZ, curGroundY, curPos, nGX, nGZ, nKey, dx, dz)
			if not walkable then
				continue
			end
			if dirIdx <= 4 then
				cardinalOpen[dirIdx] = true
			end

			local slopePenalty = math.abs(nextY - curGroundY) * 0.12
			local tentativeG = curG + NEIGHBOR_COST[dirIdx] + slopePenalty
			local prevG = gScore[nKey]
			if prevG == nil or tentativeG < prevG then
				gScore[nKey] = tentativeG
				parentKey[nKey] = curKey
				nodePos[nKey] = nextWorldPos
				nodeGX[nKey] = nGX
				nodeGZ[nKey] = nGZ
				local hVal = octileHeuristic(nGX, nGZ, goalGX, goalGZ)
				local newF = tentativeG + hVal
				fScore[nKey] = newF
				heapPush(heapKeys, heapFs, nKey, newF)
			end
		end
	end

	if bestKey ~= startKey then
		local waypoints = reconstructWaypoints(bestKey, startKey, parentKey, nodePos, goalPos, false)
		return {
			Waypoints = waypoints,
			ReachedGoal = false,
			IsPartial = #waypoints > 0,
			ExpandedNodes = expanded,
		}
	end

	return {
		Waypoints = {},
		ReachedGoal = false,
		IsPartial = false,
		ExpandedNodes = expanded,
	}
end

return AStarPathfinder
