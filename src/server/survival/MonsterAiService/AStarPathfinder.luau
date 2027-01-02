--!strict

local RunService = game:GetService("RunService")

local NavWorld = require(script.Parent.NavWorld)

type Agent = NavWorld.Agent

local AStarPathfinder = {}

-- Reached: ends on the goal. Near: the goal itself has no way in, this ends beside it.
-- Partial: ran out of budget on the way there. Closed: no way exists, this is the closest spot.
export type PathStatus = "Reached" | "Near" | "Partial" | "Closed"

export type PathRequest = {
	Agent: Agent,
	From: Vector3,
	To: Vector3,
	MaxNodes: number,
	-- Extra studs per cell, keyed by CellKey. Keeps packs apart and avoids spots that failed before.
	CellCosts: { [number]: number }?,
	-- Set after a search already ran out of budget once, so the monster waits instead of wandering off
	StayClose: boolean?,
}

export type PathResult = {
	Points: { Vector3 },
	Status: PathStatus,
	HasLeap: boolean,
	Nodes: number,
}

local SQRT2 = math.sqrt(2)
local CELL = 4.0
local PACK_OFFSET = 32768
local PACK_STRIDE = 65536
-- Floors closer together than this count as one, so a bridge and the road below stay separate cells
local LEVEL_STUDS = 9.0
local LEVEL_COUNT = 256
local HEURISTIC_WEIGHT = 1.2
local PLAN_MARGIN = 0.35
-- Server time all running searches may use together in one frame
local FRAME_BUDGET_SEC = 0.002
-- A slow server has fewer frames, so each one gives more. Otherwise a hunter waits many seconds for its route.
local FRAME_SHARE = 0.12
local FRAME_BUDGET_MAX_SEC = 0.01
local POCKET_NODES = 36
local NEAR_NODES = 45
local PULL_MAX_STUDS = 64.0

local DX: { number } = table.freeze({ 1, -1, 0, 0, 1, 1, -1, -1 })
local DZ: { number } = table.freeze({ 0, 0, 1, -1, 1, -1, 1, -1 })

AStarPathfinder.CELL_SIZE = CELL
AStarPathfinder.PLAN_MARGIN = PLAN_MARGIN

local function packCell(gx: number, gz: number): number
	return (gx + PACK_OFFSET) * PACK_STRIDE + (gz + PACK_OFFSET)
end

local function packNode(cellKey: number, y: number): number
	local level = math.clamp(math.floor(y / LEVEL_STUDS) + LEVEL_COUNT / 2, 0, LEVEL_COUNT - 1)
	return cellKey * LEVEL_COUNT + level
end

function AStarPathfinder.CellKey(x: number, z: number): number
	return packCell(math.floor(x / CELL + 0.5), math.floor(z / CELL + 0.5))
end

local function octile(x1: number, z1: number, x2: number, z2: number): number
	local dx, dz = math.abs(x1 - x2), math.abs(z1 - z2)
	return if dx > dz then dx + (SQRT2 - 1.0) * dz else dz + (SQRT2 - 1.0) * dx
end

local function heapPush(ids: { number }, fs: { number }, id: number, f: number)
	local i = #ids + 1
	while i > 1 do
		local parent = i // 2
		if fs[parent] <= f then
			break
		end
		ids[i], fs[i] = ids[parent], fs[parent]
		i = parent
	end
	ids[i], fs[i] = id, f
end

local function heapPop(ids: { number }, fs: { number }): number
	local top = ids[1]
	local size = #ids
	local id, f = ids[size], fs[size]
	ids[size], fs[size] = nil, nil
	size -= 1
	if size == 0 then
		return top
	end
	local i = 1
	while true do
		local child = i * 2
		if child > size then
			break
		end
		if child < size and fs[child + 1] < fs[child] then
			child += 1
		end
		if fs[child] >= f then
			break
		end
		ids[i], fs[i] = ids[child], fs[child]
		i = child
	end
	ids[i], fs[i] = id, f
	return top
end

local runningSearches = 0
local frameBudget = FRAME_BUDGET_SEC

RunService.Heartbeat:Connect(function(dt: number)
	frameBudget = math.clamp(dt * FRAME_SHARE, FRAME_BUDGET_SEC, FRAME_BUDGET_MAX_SEC)
end)

-- Each search gives the frame back after its share of the budget
local function makeBreather(): () -> ()
	local sliceStart = os.clock()
	return function()
		if os.clock() - sliceStart >= frameBudget / math.max(1, runningSearches) then
			task.wait()
			sliceStart = os.clock()
		end
	end
end

-- Walks backward from the goal. A goal nothing can walk into (car roof, closed room) runs out
-- of cells at once, and then there is no point in searching the whole city for a way in.
local function goalPocketRadius(agent: Agent, goal: Vector3, start: Vector3, radius: number, breathe: () -> ()): number?
	local startKey = AStarPathfinder.CellKey(start.X, start.Z)
	local queue: { Vector3 } = { goal }
	local seen: { [number]: boolean } = { [AStarPathfinder.CellKey(goal.X, goal.Z)] = true }
	local head = 1
	local reach = 0.0
	while head <= #queue do
		if head > POCKET_NODES then
			return nil
		end
		breathe()
		local cur = queue[head]
		head += 1
		local gx, gz = math.floor(cur.X / CELL + 0.5), math.floor(cur.Z / CELL + 0.5)
		for i = 1, 4 do
			local nx, nz = gx + DX[i], gz + DZ[i]
			local key = packCell(nx, nz)
			if seen[key] then
				continue
			end
			local wx, wz = nx * CELL, nz * CELL
			local ny = NavWorld.GroundAt(wx, wz, cur.Y, agent.StepUp + 1.2, NavWorld.MAX_DROP_STUDS)
			if not ny then
				continue
			end
			local pos = Vector3.new(wx, ny, wz)
			if NavWorld.IsForbidden(agent, pos) then
				continue
			end
			if NavWorld.EdgeFloor(agent, pos, cur.X, cur.Z, radius, NavWorld.LEAP_DROP_STUDS, cur.Y) then
				if key == startKey then
					return nil
				end
				seen[key] = true
				table.insert(queue, pos)
				reach = math.max(reach, Vector3.new(wx - goal.X, 0, wz - goal.Z).Magnitude)
			end
		end
	end
	return reach
end

-- Keeps only the corners. Raw cells zigzag, and every extra point makes a heavy monster brake.
local function pullTight(agent: Agent, start: Vector3, raw: { Vector3 }, leaps: { [number]: boolean }, radius: number, breathe: () -> ()): { Vector3 }
	local out: { Vector3 } = {}
	local anchor = start
	local i = 1
	while i <= #raw do
		if leaps[i] then
			table.insert(out, raw[i])
			anchor = raw[i]
			i += 1
			continue
		end
		local best = i
		local jump = 1
		while jump >= 1 do
			breathe()
			local probe = best + jump
			local open = probe <= #raw
			if open then
				for k = best + 1, probe do
					if leaps[k] then
						open = false
						break
					end
				end
			end
			if open then
				local flat = Vector3.new(raw[probe].X - anchor.X, 0, raw[probe].Z - anchor.Z)
				open = flat.Magnitude <= PULL_MAX_STUDS
					and NavWorld.LineReaches(agent, anchor, raw[probe], radius + 0.25)
			end
			if open then
				best = probe
				jump *= 2
			else
				jump = jump // 2
			end
		end
		table.insert(out, raw[best])
		anchor = raw[best]
		i = best + 1
	end
	return out
end

local function search(request: PathRequest): PathResult
	local agent = request.Agent
	local start, goal = request.From, request.To
	local costs = request.CellCosts
	local radius = agent.Radius + PLAN_MARGIN
	local breathe = makeBreather()

	local pocket = goalPocketRadius(agent, goal, start, radius, breathe)
	-- Standing beside an unreachable target is as good as it gets
	local acceptRadius = if pocket then pocket + agent.Radius + 6.0 else 0.0

	local px: { number }, py: { number }, pz: { number } = {}, {}, {}
	local cellX: { number }, cellZ: { number } = {}, {}
	local g: { number }, parent: { number } = {}, {}
	local leap: { boolean }, closed: { boolean } = {}, {}
	local idByKey: { [number]: number } = {}
	local floorByCell: { [number]: number } = {}
	local wetByCell: { [number]: number } = {}
	local heapIds: { number }, heapFs: { number } = {}, {}

	local startGX, startGZ = math.floor(start.X / CELL + 0.5), math.floor(start.Z / CELL + 0.5)
	px[1], py[1], pz[1] = start.X, start.Y, start.Z
	cellX[1], cellZ[1] = startGX, startGZ
	g[1], parent[1], leap[1], closed[1] = 0.0, 0, false, false
	idByKey[packNode(packCell(startGX, startGZ), start.Y)] = 1
	local count = 1

	local bestId, bestH = 1, octile(start.X, start.Z, goal.X, goal.Z)
	heapPush(heapIds, heapFs, 1, bestH)
	local expanded = 0
	local goalId: number? = nil
	local status: PathStatus = "Closed"
	local endsOnGoal = false
	local nearDist, nearDeadline = math.huge, math.huge

	local dryLimit, swimLimit = agent.Hip * 0.45, agent.Hip * 1.4
	local cardinalOpen = { false, false, false, false }

	while #heapIds > 0 do
		local id = heapPop(heapIds, heapFs)
		if closed[id] then
			continue
		end
		if expanded >= request.MaxNodes and not goalId then
			-- Head for the open end of the search. The spot closest to the goal is often a dead end.
			if not request.StayClose then
				goalId, status = id, "Partial"
			end
			break
		end
		closed[id] = true
		expanded += 1
		breathe()

		local cur = Vector3.new(px[id], py[id], pz[id])
		local toGoal = Vector3.new(goal.X - cur.X, 0, goal.Z - cur.Z).Magnitude
		if pocket then
			if toGoal <= acceptRadius then
				-- In reach already, look around a little longer for the spot right beside the target
				if nearDist == math.huge then
					nearDeadline = expanded + NEAR_NODES
				end
				if toGoal < nearDist then
					nearDist, goalId, status = toGoal, id, "Near"
				end
			end
			if expanded >= nearDeadline then
				break
			end
		elseif toGoal <= CELL * 2.2 and math.abs(cur.Y - goal.Y) <= 5.0 then
			if NavWorld.LineReaches(agent, cur, goal, radius) then
				goalId, status, endsOnGoal = id, "Reached", true
				break
			elseif toGoal <= CELL * 0.75 then
				goalId, status = id, "Near"
				break
			end
		end

		local h = octile(cur.X, cur.Z, goal.X, goal.Z) + math.abs(cur.Y - goal.Y) * 0.5
		if h < bestH then
			bestH, bestId = h, id
		end

		local gx, gz = cellX[id], cellZ[id]
		local walls = 0
		local roomy = NavWorld.IsRoomy(agent, cur, CELL + radius * 1.5)
		local pending: { { Gx: number, Gz: number, Y: number, Dist: number } } = {}
		for i = 1, 8 do
			local nGX, nGZ = gx + DX[i], gz + DZ[i]
			if i > 4 then
				-- No squeezing between two blocked sides
				if not (cardinalOpen[if DX[i] > 0 then 1 else 2] and cardinalOpen[if DZ[i] > 0 then 3 else 4]) then
					continue
				end
			else
				cardinalOpen[i] = false
			end
			local cellKey = packCell(nGX, nGZ)
			local known = floorByCell[cellKey]
			if known and math.abs(known - cur.Y) <= LEVEL_STUDS * 0.5 then
				local knownId = idByKey[packNode(cellKey, known)]
				if knownId and closed[knownId] then
					if i <= 4 then
						cardinalOpen[i] = true
					end
					continue
				end
			end

			local wx, wz = nGX * CELL, nGZ * CELL
			local floorY = NavWorld.EdgeFloor(agent, cur, wx, wz, radius, NavWorld.MAX_DROP_STUDS, known, roomy)
			if not floorY and i <= 4 then
				-- A ledge too high for a normal step can still be jumped down from
				floorY = NavWorld.EdgeFloor(agent, cur, wx, wz, radius, NavWorld.LEAP_DROP_STUDS, nil)
				if floorY and cur.Y - floorY <= NavWorld.MAX_DROP_STUDS then
					floorY = nil
				end
			end
			if not floorY then
				if i <= 4 then
					walls += 1
				end
				continue
			end
			local pos = Vector3.new(wx, floorY, wz)
			if NavWorld.IsForbidden(agent, pos) then
				continue
			end
			if agent.AvoidWater then
				local depth = wetByCell[cellKey]
				if not depth then
					depth = NavWorld.WaterDepth(wx, floorY, wz)
					wetByCell[cellKey] = depth
				end
				if depth > swimLimit then
					continue
				end
			end
			if i <= 4 then
				cardinalOpen[i] = cur.Y - floorY <= NavWorld.MAX_DROP_STUDS
			end
			floorByCell[cellKey] = floorY
			table.insert(pending, { Gx = nGX, Gz = nGZ, Y = floorY, Dist = Vector3.new(wx - cur.X, 0, wz - cur.Z).Magnitude })
		end

		for _, edge in pending do
			local cellKey = packCell(edge.Gx, edge.Gz)
			local nodeKey = packNode(cellKey, edge.Y)
			local drop = cur.Y - edge.Y
			local isLeap = drop > NavWorld.MAX_DROP_STUDS
			local cost = edge.Dist + math.abs(drop) * 0.35 + walls * 0.7
			if isLeap then
				cost += 10.0 + drop
			end
			local depth = wetByCell[cellKey]
			if depth and depth > dryLimit then
				cost += 8.0
			end
			if costs then
				cost += costs[cellKey] or 0.0
			end

			local newG = g[id] + cost
			local nodeId = idByKey[nodeKey]
			if nodeId then
				if closed[nodeId] or newG >= g[nodeId] then
					continue
				end
			else
				count += 1
				nodeId = count
				idByKey[nodeKey] = nodeId
				closed[nodeId] = false
				cellX[nodeId], cellZ[nodeId] = edge.Gx, edge.Gz
			end
			px[nodeId], py[nodeId], pz[nodeId] = edge.Gx * CELL, edge.Y, edge.Gz * CELL
			g[nodeId], parent[nodeId], leap[nodeId] = newG, id, isLeap
			heapPush(heapIds, heapFs, nodeId, newG + octile(px[nodeId], pz[nodeId], goal.X, goal.Z) * HEURISTIC_WEIGHT)
		end
	end

	local endId = goalId or bestId
	local raw: { Vector3 } = {}
	local rawLeaps: { [number]: boolean } = {}
	local chain: { number } = {}
	local cursor = endId
	while cursor > 1 do
		table.insert(chain, cursor)
		cursor = parent[cursor]
	end
	local hasLeap = false
	for i = #chain, 1, -1 do
		local id = chain[i]
		table.insert(raw, Vector3.new(px[id], py[id], pz[id]))
		if leap[id] then
			hasLeap = true
			-- Both the ledge and the landing have to stay in the route
			rawLeaps[#raw] = true
		end
	end
	if endsOnGoal then
		table.insert(raw, goal)
	end

	return {
		Points = pullTight(agent, start, raw, rawLeaps, radius, breathe),
		Status = status,
		HasLeap = hasLeap,
		Nodes = expanded,
	}
end

function AStarPathfinder.FindPath(request: PathRequest): PathResult
	runningSearches += 1
	local ok, result = pcall(search, request)
	runningSearches -= 1
	if not ok then
		error(result, 0)
	end
	return result
end

return AStarPathfinder
