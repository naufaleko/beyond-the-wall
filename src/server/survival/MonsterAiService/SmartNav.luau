--!strict

-- Keeps one route per monster: picks the goal, plans around obstacles in the background,
-- follows the corners and notices when the way closed.

local Players = game:GetService("Players")

local AStarPathfinder = require(script.Parent.AStarPathfinder)
local NavWorld = require(script.Parent.NavWorld)
local Types = require(script.Parent.Types)

type MonsterSlot = Types.MonsterSlot
type ServiceState = Types.ServiceState
type Agent = NavWorld.Agent

export type RouteKind = "None" | "Direct" | AStarPathfinder.PathStatus
export type LegState = "Idle" | "Planning" | "Ready" | "Bad"

local MAX_CONCURRENT_PLANS = 4
local CHASE_MAX_NODES = 3200
-- Second try after the normal budget ran out, enough for a way around of several hundred studs
local DEEP_MAX_NODES = 9000
local PATROL_MAX_NODES = 1400
local TAIL_MAX_NODES = 260
local TAIL_MAX_STUDS = 36.0
-- Tails only add length, so a fresh look at the whole way is due now and then
local FULL_PLAN_EVERY_SEC = 0.9
-- Going the other way around has to save this much, or a monster turns back and forth forever
local SWITCH_RATIO = 0.85
local DIRECT_MAX_STUDS = 84.0
local REACH_STUDS = 1.25
local CORNER_CUT_STUDS = 2.0
local STUCK_CHECK_SEC = 0.9
local STUCK_MIN_STUDS = 1.0
local BLOCKED_SPOT_SEC = 8.0
local PACK_ROUTE_COST = 3.0
local BODY_COST = 9.0
local BLOCKED_COST = 34.0

-- Turn offsets tried when the way ahead is shut, nearest to straight ahead first
local DETOUR_ANGLES: { number } = table.freeze({ math.rad(26), math.rad(52), math.rad(80), math.rad(110) })

type BlockedSpot = { Pos: Vector3, Until: number }

type Nav = {
	Agent: Agent,
	AgentHip: number,
	Kind: RouteKind,
	RouteGoal: Vector3?,
	DropLimit: number,
	LegFrom: Vector3,
	Version: number,
	-- Skipped corners and a finished route. Separate from Version, which would throw away a tail plan.
	Progress: number,
	Planning: boolean,
	PlanToken: number,
	ForcePlan: boolean,
	NextPlanAt: number,
	LastFullPlanAt: number,
	-- The end of the route was moved since the last full plan, so another way may be shorter by now
	Stretched: boolean,
	NextDirectAt: number,
	NextVerifyAt: number,
	NextSkipAt: number,
	FailCount: number,
	PartialCount: number,
	-- The last way took a deep search, so a short one would only point in the wrong direction again
	NeedsDeep: boolean,
	BlockedSpots: { BlockedSpot },
	RawGoal: Vector3?,
	SnappedGoal: Vector3?,
	NextGoalAt: number,
	LegDist: number,
	CornerDist: number,
	CornerTurn: number,
	SmoothedDir: Vector3,
	SteerDir: Vector3,
	NextSteerAt: number,
	DetourSide: number,
	BlockedSince: number?,
	ProgressPos: Vector3,
	NextStuckAt: number,
	StuckCount: number,
	LodAt: number,
	Lod: number,
	PrepFrom: Vector3?,
	PrepGoal: Vector3?,
	PrepPoints: { Vector3 },
	PrepKind: RouteKind,
	PrepLeap: boolean,
	PrepState: LegState,
}

local function flatTo(from: Vector3, to: Vector3): Vector3
	return Vector3.new(to.X - from.X, 0, to.Z - from.Z)
end

return function(state: ServiceState, _wh: any)
	local activePlans = 0
	local navBySlot: { [MonsterSlot]: Nav } = setmetatable({}, { __mode = "k" }) :: any
	local slotCounter = 0

	local function isDevSlot(slot: MonsterSlot): boolean
		return string.sub(slot.SlotId, 1, 4) == "Dev_"
	end

	local function makeAgent(slot: MonsterSlot): Agent
		local rig = slot.Rig
		local support = rig ~= nil and rig.Model:GetAttribute("CinderGoliathSupport") == true
		return NavWorld.MakeAgent(
			slot.Species.Id,
			slot.Species.Scale,
			slot.Species.DangerRing,
			if rig then rig.HipHeight else 2.6,
			isDevSlot(slot),
			support
		)
	end

	local function getNav(slot: MonsterSlot): Nav
		local found = navBySlot[slot]
		if found then
			return found
		end
		slotCounter += 1
		local now = os.clock()
		local forward = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
		local created: Nav = {
			Agent = makeAgent(slot),
			AgentHip = if slot.Rig then slot.Rig.HipHeight else 0.0,
			Kind = "None",
			RouteGoal = nil,
			DropLimit = NavWorld.MAX_DROP_STUDS,
			LegFrom = slot.Position,
			Version = 0,
			Progress = 0,
			Planning = false,
			PlanToken = 0,
			ForcePlan = false,
			NextPlanAt = 0.0,
			LastFullPlanAt = 0.0,
			Stretched = false,
			NextDirectAt = 0.0,
			NextVerifyAt = now + (slotCounter % 7) * 0.05,
			NextSkipAt = 0.0,
			FailCount = 0,
			PartialCount = 0,
			NeedsDeep = false,
			BlockedSpots = {},
			RawGoal = nil,
			SnappedGoal = nil,
			NextGoalAt = 0.0,
			LegDist = math.huge,
			CornerDist = math.huge,
			CornerTurn = 0.0,
			SmoothedDir = forward,
			SteerDir = forward,
			NextSteerAt = now + (slotCounter % 6) * 0.016,
			DetourSide = if slotCounter % 2 == 0 then 1 else -1,
			BlockedSince = nil,
			ProgressPos = slot.Position,
			NextStuckAt = now + STUCK_CHECK_SEC,
			StuckCount = 0,
			LodAt = 0.0,
			Lod = 1.0,
			PrepFrom = nil,
			PrepGoal = nil,
			PrepPoints = {},
			PrepKind = "None",
			PrepLeap = false,
			PrepState = "Idle",
		}
		navBySlot[slot] = created
		return created
	end

	-- The crater-support flag is set after the spawn, so the agent is rebuilt now and then
	local function refreshAgent(slot: MonsterSlot, nav: Nav, now: number)
		if now < nav.LodAt then
			return
		end
		nav.LodAt = now + 1.0
		nav.Agent = makeAgent(slot)
		local nearest = math.huge
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				nearest = math.min(nearest, (root.Position - slot.Position).Magnitude)
			end
		end
		nav.Lod = if slot.Phase == "Chase" or nearest < 200.0 then 1.0 elseif nearest < 420.0 then 2.0 else 4.0
	end

	local function feetOf(slot: MonsterSlot): Vector3
		local rig = slot.Rig
		return slot.Position - Vector3.new(0, if rig then rig.HipHeight else 2.6, 0)
	end

	local function getAgent(slot: MonsterSlot): Agent
		local nav = getNav(slot)
		local rig = slot.Rig
		if rig and nav.AgentHip ~= rig.HipHeight then
			nav.AgentHip = rig.HipHeight
			nav.Agent = makeAgent(slot)
		end
		-- A body pushed into the shelter buffer or the crater still has to be able to walk out
		local agent = nav.Agent
		local feet = feetOf(slot)
		if NavWorld.IsForbidden(agent, feet) then
			local free = table.clone(agent)
			free.AllowShelter = true
			free.AvoidCrater = false
			return free
		end
		return agent
	end

	local function setRoute(slot: MonsterSlot, nav: Nav, points: { Vector3 }, kind: RouteKind, goal: Vector3, hasLeap: boolean)
		table.clear(slot.PathWaypoints)
		for _, point in points do
			table.insert(slot.PathWaypoints, point)
		end
		slot.PathIndex = 1
		slot.LastPathGoal = goal
		nav.Kind = kind
		nav.RouteGoal = goal
		nav.DropLimit = if hasLeap then NavWorld.LEAP_DROP_STUDS else NavWorld.MAX_DROP_STUDS
		nav.LegFrom = feetOf(slot)
		nav.ForcePlan = false
		nav.Stretched = false
		nav.NextSkipAt = 0.0
		nav.Version += 1
	end

	local function addCost(costs: { [number]: number }, center: Vector3, reach: number, amount: number)
		local size = AStarPathfinder.CELL_SIZE
		local cells = math.ceil(reach / size)
		for dx = -cells, cells do
			for dz = -cells, cells do
				if dx * dx + dz * dz <= (cells + 0.3) * (cells + 0.3) then
					local key = AStarPathfinder.CellKey(center.X + dx * size, center.Z + dz * size)
					costs[key] = math.max(costs[key] or 0.0, amount)
				end
			end
		end
	end

	-- Packmates on the same prey take the other way around a building when it costs about the same
	local function buildCellCosts(slot: MonsterSlot, nav: Nav, goal: Vector3, now: number, isDeep: boolean): { [number]: number }?
		local costs: { [number]: number } = {}
		local feet = feetOf(slot)
		-- On a very long way there is rarely a second one, and the extra cost would use up the search
		local hunting = slot.Phase == "Chase" and slot.TargetPlayer ~= nil and not isDeep
		local isAhead = true
		for _, other in state.Slots do
			if other == slot then
				isAhead = false
				continue
			end
			local otherRt = other.Runtime
			if not other.Rig or not otherRt or not otherRt.Alive then
				continue
			end
			if (other.Position - slot.Position).Magnitude > 160.0 then
				continue
			end
			if other.CurrentMoveSpeed < 1.0 and flatTo(other.Position, goal).Magnitude > 9.0 then
				addCost(costs, other.Position, 2.2 * other.Species.Scale, BODY_COST)
			end
			if hunting and isAhead and other.Phase == "Chase" and other.TargetPlayer == slot.TargetPlayer then
				local from = other.Position
				for i = other.PathIndex, #other.PathWaypoints do
					local to = other.PathWaypoints[i]
					local leg = flatTo(from, to)
					for s = 1, math.ceil(leg.Magnitude / 5.0) do
						local point = from + leg * math.min(1.0, s * 5.0 / math.max(leg.Magnitude, 0.1))
						if flatTo(point, goal).Magnitude > 16.0 and flatTo(point, feet).Magnitude > 10.0 then
							addCost(costs, point, 4.0, PACK_ROUTE_COST)
						end
					end
					from = to
				end
			end
		end
		for i = #nav.BlockedSpots, 1, -1 do
			local spot = nav.BlockedSpots[i]
			if now >= spot.Until then
				table.remove(nav.BlockedSpots, i)
			else
				addCost(costs, spot.Pos, 3.5, BLOCKED_COST)
			end
		end
		return if next(costs) then costs else nil
	end

	local function remainingLength(from: Vector3, points: { Vector3 }, first: number): number
		local total = 0.0
		local prev = from
		for i = first, #points do
			total += flatTo(prev, points[i]).Magnitude
			prev = points[i]
		end
		return total
	end

	local function startPlan(slot: MonsterSlot, nav: Nav, goal: Vector3, now: number)
		local rig = slot.Rig
		-- Only a route that still works may win over the new one
		local comparing = nav.Stretched and not nav.ForcePlan and slot.PathIndex <= #slot.PathWaypoints
		local chase = slot.Phase == "Chase"
		local agent = getAgent(slot)
		local from = feetOf(slot)
		local isDeep = slot.Phase ~= "Patrol" and (nav.PartialCount >= 1 or nav.NeedsDeep)
		local costs = buildCellCosts(slot, nav, goal, now, isDeep)
		nav.Planning = true
		nav.PlanToken += 1
		nav.ForcePlan = false
		nav.NextPlanAt = now + (if chase then 0.35 else 0.9)
		nav.LastFullPlanAt = now
		local token = nav.PlanToken
		activePlans += 1
		local maxNodes = if isDeep
			then DEEP_MAX_NODES
			elseif chase then CHASE_MAX_NODES
			else PATROL_MAX_NODES

		task.spawn(function()
			local ok, result = pcall(AStarPathfinder.FindPath, {
				Agent = agent,
				From = from,
				To = goal,
				MaxNodes = maxNodes,
				CellCosts = costs,
				-- A target far above is on a roof, and no detour on the ground gets closer to it
				StayClose = nav.PartialCount >= 1 or math.abs(goal.Y - from.Y) > 14.0,
			})
			activePlans = math.max(0, activePlans - 1)
			nav.Planning = false
			if not ok then
				warn("[SmartNav] plan failed: " .. tostring(result))
				nav.NextPlanAt = os.clock() + 2.0
				return
			end
			-- A kill, a respawn or a reset during the search makes this answer worthless
			if nav.PlanToken ~= token or slot.Rig ~= rig or not slot.Runtime or not slot.Runtime.Alive then
				return
			end
			if comparing and not nav.ForcePlan and result.Status == "Reached" and slot.PathIndex <= #slot.PathWaypoints then
				local feet = feetOf(slot)
				local kept = remainingLength(feet, slot.PathWaypoints, slot.PathIndex)
				if remainingLength(feet, result.Points, 1) > kept * SWITCH_RATIO then
					nav.Stretched = false
					return
				end
			end
			setRoute(slot, nav, result.Points, result.Status, goal, result.HasLeap)
			local ranOut = result.Status == "Partial" or (result.Status == "Closed" and result.Nodes >= maxNodes)
			nav.PartialCount = if ranOut then nav.PartialCount + 1 else 0
			nav.NeedsDeep = result.Status == "Reached" and result.Nodes > CHASE_MAX_NODES
			-- The open end of a short search can be the wrong way, so the deep one starts while the monster walks
			if nav.PartialCount == 1 and slot.Phase ~= "Patrol" then
				nav.ForcePlan = true
			end
			if result.Status == "Reached" or (result.Status == "Partial" and #result.Points > 0) then
				nav.FailCount = 0
			else
				nav.FailCount += 1
				nav.NextPlanAt = os.clock() + math.min(1.5 + nav.FailCount * 0.5, 4.0)
			end
		end)
	end

	-- The prey turned a corner: search on from the end of the route instead of from the monster again
	local function startTailPlan(slot: MonsterSlot, nav: Nav, goal: Vector3, now: number)
		local agent = getAgent(slot)
		local wps = slot.PathWaypoints
		local version = nav.Version
		nav.Planning = true
		nav.PlanToken += 1
		nav.NextPlanAt = now + 0.2
		local token = nav.PlanToken
		activePlans += 1
		task.spawn(function()
			local ok, result = pcall(AStarPathfinder.FindPath, {
				Agent = agent,
				From = wps[#wps],
				To = goal,
				MaxNodes = TAIL_MAX_NODES,
				StayClose = true,
			})
			activePlans = math.max(0, activePlans - 1)
			nav.Planning = false
			if nav.PlanToken ~= token or nav.Version ~= version then
				return
			end
			if ok and result.Status == "Reached" then
				for _, point in result.Points do
					table.insert(wps, point)
				end
				nav.RouteGoal, slot.LastPathGoal = goal, goal
				nav.Version += 1
				nav.Stretched = true
			else
				nav.ForcePlan = true
			end
		end)
	end

	-- Where to run so the monster meets a moving target, and packmates arrive from the sides
	local function huntGoal(slot: MonsterSlot, agent: Agent, rawGoal: Vector3, target: Vector3): Vector3
		local player = slot.TargetPlayer
		if not player then
			return target
		end
		local feet = feetOf(slot)
		local toTarget = flatTo(feet, target)
		local dist = toTarget.Magnitude
		if dist <= 11.5 then
			return target
		end
		local goal = target
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		-- Only a target seen right now can be led. The last known position does not run.
		if root and root:IsA("BasePart") and flatTo(root.Position, rawGoal).Magnitude < 1.5 then
			local velocity = root.AssemblyLinearVelocity
			local flatVel = Vector3.new(velocity.X, 0, velocity.Z)
			if flatVel.Magnitude > 4.0 then
				local lead = flatVel * math.clamp(dist / math.max(slot.Species.MoveSpeed, 1.0) * 0.55, 0.0, 0.8)
				if lead.Magnitude > 10.0 then
					lead = lead.Unit * 10.0
				end
				local ahead, last = NavWorld.SegmentWalkable(agent, target, target + lead, agent.Radius)
				if ahead then
					goal = last
				end
			end
		end

		local rank = 0
		for _, other in state.Slots do
			if other == slot then
				break
			end
			if other.TargetPlayer == player and other.Phase == "Chase" and other.Runtime and other.Runtime.Alive then
				rank += 1
			end
		end
		if rank == 0 then
			return goal
		end
		local dir = toTarget.Unit
		local side = Vector3.new(-dir.Z, 0, dir.X) * (if rank % 2 == 1 then 1 else -1)
		local spread = math.clamp(5.5 + math.floor((rank - 1) / 2) * 3.5, 5.5, 11.0)
		for _, scale in { 1.0, 0.55 } do
			local open, last = NavWorld.SegmentWalkable(agent, goal, goal + side * (spread * scale), agent.Radius)
			if open then
				return last
			end
		end
		return goal
	end

	local function chooseGoal(slot: MonsterSlot, nav: Nav, agent: Agent, rawGoal: Vector3, now: number): Vector3
		local snapped = nav.SnappedGoal
		local same = nav.RawGoal ~= nil and (rawGoal - nav.RawGoal).Magnitude < 0.05
		if snapped and (same or (slot.Phase == "Chase" and now < nav.NextGoalAt)) then
			if slot.Phase ~= "Chase" or now < nav.NextGoalAt then
				return snapped
			end
		end
		nav.RawGoal = rawGoal
		nav.NextGoalAt = now + 0.12
		local feet = NavWorld.PushFromWalls(agent, NavWorld.FeetOf(rawGoal), agent.Radius + 0.9)
		if slot.Phase == "Chase" then
			feet = huntGoal(slot, agent, rawGoal, feet)
		end
		nav.SnappedGoal = feet
		return feet
	end

	local function requestPlan(slot: MonsterSlot, nav: Nav, goal: Vector3, now: number)
		if nav.Planning or now < nav.NextPlanAt or activePlans >= MAX_CONCURRENT_PLANS then
			return
		end
		local wps = slot.PathWaypoints
		local last = wps[#wps]
		if
			slot.Phase == "Chase"
			and not nav.ForcePlan
			and last
			and slot.PathIndex <= #wps
			and (nav.Kind == "Reached" or nav.Kind == "Direct")
			and now - nav.LastFullPlanAt < FULL_PLAN_EVERY_SEC
			and flatTo(last, goal).Magnitude <= TAIL_MAX_STUDS
		then
			startTailPlan(slot, nav, goal, now)
		else
			startPlan(slot, nav, goal, now)
		end
	end

	-- The next patrol leg was planned while this one was walked, so the monster never waits at a corner
	local function adoptPreparedLeg(slot: MonsterSlot, nav: Nav, rawGoal: Vector3, feet: Vector3): boolean
		local prepGoal, prepFrom = nav.PrepGoal, nav.PrepFrom
		if nav.PrepState ~= "Ready" or not prepGoal or not prepFrom then
			return false
		end
		if (prepGoal - rawGoal).Magnitude > 0.05 or flatTo(feet, prepFrom).Magnitude > 6.0 then
			return false
		end
		setRoute(slot, nav, nav.PrepPoints, nav.PrepKind, NavWorld.FeetOf(rawGoal), nav.PrepLeap)
		nav.FailCount = 0
		nav.PrepState = "Idle"
		nav.PrepGoal = nil
		return true
	end

	local function updateRoute(slot: MonsterSlot, nav: Nav, agent: Agent, feet: Vector3, rawGoal: Vector3, now: number): Vector3
		local chase = slot.Phase == "Chase"
		local goal = chooseGoal(slot, nav, agent, rawGoal, now)
		local dist = flatTo(feet, goal).Magnitude
		local routeGoal = nav.RouteGoal
		local moved = if routeGoal then (goal - routeGoal).Magnitude else math.huge
		if moved > 0.75 and not chase and adoptPreparedLeg(slot, nav, rawGoal, feet) then
			return goal
		end
		local hasRoute = slot.PathIndex <= #slot.PathWaypoints
		local radius = agent.Radius + AStarPathfinder.PLAN_MARGIN

		if now >= nav.NextDirectAt and (moved > 0.75 or not hasRoute or nav.Kind ~= "Direct") then
			nav.NextDirectAt = now + (if chase then 0.2 else 0.6) * nav.Lod
			local wps = slot.PathWaypoints
			local last = #wps
			if dist <= DIRECT_MAX_STUDS and NavWorld.LineReaches(agent, feet, goal, radius) then
				setRoute(slot, nav, { goal }, "Direct", goal, false)
				nav.FailCount = 0
				nav.LastFullPlanAt = now
				return goal
			elseif hasRoute and moved > 0.75 and nav.Kind ~= "Closed" and nav.Kind ~= "Partial" then
				-- The target moved a little: bend the end of the route instead of planning it all again
				local before = if last > slot.PathIndex then wps[last - 1] else feet
				if flatTo(before, goal).Magnitude <= 44.0 and NavWorld.LineReaches(agent, before, goal, radius) then
					wps[last] = goal
					nav.RouteGoal, slot.LastPathGoal = goal, goal
					nav.Version += 1
					nav.Stretched = true
					moved = 0.0
				elseif
					flatTo(wps[last], goal).Magnitude <= 26.0
					and NavWorld.LineReaches(agent, wps[last], goal, radius)
				then
					table.insert(wps, goal)
					nav.RouteGoal, slot.LastPathGoal = goal, goal
					nav.Version += 1
					nav.Stretched = true
					moved = 0.0
				end
			end
		end

		local finishedShort = not hasRoute and moved <= 3.0 and (nav.Kind == "Near" or nav.Kind == "Closed")
		if nav.ForcePlan or moved > math.max(4.0, dist * 0.15) then
			if finishedShort == false and moved > 3.0 then
				nav.NextPlanAt = math.min(nav.NextPlanAt, now + 0.35)
			end
			requestPlan(slot, nav, goal, now)
		elseif not hasRoute and dist > 1.0 then
			requestPlan(slot, nav, goal, now)
		elseif
			chase
			and nav.Stretched
			and nav.Kind ~= "Direct"
			and now - nav.LastFullPlanAt >= FULL_PLAN_EVERY_SEC
		then
			requestPlan(slot, nav, goal, now)
		end
		return goal
	end

	-- Direction along the route, or nil when there is nothing left to follow
	local function followRoute(slot: MonsterSlot, nav: Nav, agent: Agent, feet: Vector3, now: number): Vector3?
		local wps = slot.PathWaypoints
		nav.CornerDist, nav.CornerTurn = math.huge, 0.0
		while slot.PathIndex <= #wps do
			local index = slot.PathIndex
			local wp = wps[index]
			local toWp = flatTo(feet, wp)
			local d = toWp.Magnitude
			local isLast = index == #wps
			local leg = flatTo(nav.LegFrom, wp)
			local passed = not isLast and d < 3.5 and leg.Magnitude > 0.5 and toWp:Dot(leg) < 0.0
			if d <= (if isLast then 0.5 else REACH_STUDS) or passed then
				nav.LegFrom = wp
				slot.PathIndex = index + 1
				if isLast then
					nav.Progress += 1
				end
				continue
			end
			if not isLast then
				local nextWp = wps[index + 1]
				if d < 15.0 and now >= nav.NextSkipAt and flatTo(feet, nextWp).Magnitude <= 48.0 then
					nav.NextSkipAt = now + 0.1 * nav.Lod
					-- Cut the corner as soon as the next leg is open from here
					if NavWorld.LineReaches(agent, feet, nextWp, agent.Radius + 0.25, NavWorld.MAX_DROP_STUDS) then
						nav.LegFrom = feet
						slot.PathIndex = index + 1
						nav.Progress += 1
						continue
					end
				end
				local nextLeg = flatTo(wp, nextWp)
				if nextLeg.Magnitude > 0.1 then
					nav.CornerDist = d
					nav.CornerTurn = math.acos(math.clamp(toWp.Unit:Dot(nextLeg.Unit), -1.0, 1.0))
				end
			end
			if now >= nav.NextVerifyAt then
				nav.NextVerifyAt = now + (if slot.Phase == "Chase" then 0.3 else 0.7) * nav.Lod
				local look = math.min(d, 20.0)
				local open = NavWorld.SegmentWalkable(agent, feet, feet + toWp.Unit * look, agent.Radius, nav.DropLimit)
				if not open then
					-- Pushed off the line, or a door closed since the plan was made
					nav.ForcePlan = true
					nav.NextPlanAt = math.min(nav.NextPlanAt, now)
				end
			end
			nav.LegDist = d
			return toWp.Unit
		end
		return nil
	end

	local function resolvePathDir(slot: MonsterSlot, goalPos: Vector3, now: number): Vector3
		local nav = getNav(slot)
		if not slot.Rig then
			return Vector3.zero
		end
		refreshAgent(slot, nav, now)
		local agent = getAgent(slot)
		local feet = feetOf(slot)
		local goal = updateRoute(slot, nav, agent, feet, goalPos, now)
		local dir = followRoute(slot, nav, agent, feet, now)
		if dir then
			return dir
		end
		nav.LegDist = math.huge
		local toGoal = flatTo(feet, goal)
		if toGoal.Magnitude < 0.6 then
			return Vector3.zero
		end
		-- No way in: stop here and let the caller face the target instead of pushing against the wall
		if nav.Kind == "Near" or nav.Kind == "Closed" then
			return Vector3.zero
		end
		-- The first plan takes a few frames. A hunter already runs, a patrol can wait for it.
		if slot.Phase == "Chase" or toGoal.Magnitude < 4.0 then
			nav.LegDist = toGoal.Magnitude
			return toGoal.Unit
		end
		return Vector3.zero
	end

	-- True once a plan proved that the goal has no way in and the monster already stands at the closest spot
	local function isUnreachable(slot: MonsterSlot): boolean
		local nav = navBySlot[slot]
		return nav ~= nil
			and not nav.Planning
			and nav.FailCount > 0
			and (nav.Kind == "Closed" or nav.Kind == "Near")
			and slot.PathIndex > #slot.PathWaypoints
	end

	local function isGoalRejected(slot: MonsterSlot): boolean
		local nav = navBySlot[slot]
		return nav ~= nil and not nav.Planning and nav.FailCount > 0 and nav.Kind == "Closed"
	end

	local function steerOpenness(agent: Agent, feet: Vector3, dir: Vector3, look: number, drop: number): number
		local open, _, reached = NavWorld.SegmentWalkable(agent, feet, feet + dir * look, agent.Radius, drop)
		return if open then 1.0 else reached / look
	end

	-- Small corrections around things the plan did not know about, like a parked car or a packmate
	local function computeContextSteerDir(slot: MonsterSlot, desiredDir: Vector3, dt: number, now: number): Vector3
		local nav = getNav(slot)
		if not slot.Rig or desiredDir.Magnitude < 1e-4 then
			return nav.SmoothedDir
		end
		local goalDir = desiredDir.Unit
		if now >= nav.NextSteerAt then
			nav.NextSteerAt = now + 0.1 * nav.Lod
			local agent = getAgent(slot)
			local feet = feetOf(slot)
			-- Past the next corner the route turns away, so a wall behind it does not matter
			local look = math.clamp(math.min(3.6 + slot.Species.Scale + slot.CurrentMoveSpeed * 0.12, nav.LegDist), 1.2, 7.5)
			if steerOpenness(agent, feet, goalDir, look, nav.DropLimit) >= 0.999 then
				nav.SteerDir = goalDir
				nav.BlockedSince = nil
			else
				local bestDir, bestScore = goalDir, -math.huge
				for _, angle in DETOUR_ANGLES do
					for _, side in { nav.DetourSide, -nav.DetourSide } do
						local a = angle * side
						local ca, sa = math.cos(a), math.sin(a)
						local dir = Vector3.new(goalDir.X * ca - goalDir.Z * sa, 0, goalDir.X * sa + goalDir.Z * ca)
						local open = steerOpenness(agent, feet, dir, look, NavWorld.MAX_DROP_STUDS)
						local score = open * 1.6 - angle * 0.45 - (if side == nav.DetourSide then 0.0 else 0.12)
						if score > bestScore then
							bestScore, bestDir = score, dir
						end
					end
				end
				nav.SteerDir = bestDir
				local since = nav.BlockedSince or now
				nav.BlockedSince = since
				if now - since > 0.25 then
					nav.ForcePlan = true
				end
			end
		end

		local mixed = nav.SmoothedDir:Lerp(nav.SteerDir, math.clamp(dt * 12.0, 0.0, 1.0))
		nav.SmoothedDir = if mixed.Magnitude > 0.05 then mixed.Unit else nav.SteerDir
		return nav.SmoothedDir
	end

	-- Highest speed that still lets this body make the next corner
	local function cornerSpeed(slot: MonsterSlot, turnRate: number, decel: number): number
		local nav = navBySlot[slot]
		if not nav or nav.CornerDist == math.huge or nav.CornerTurn < 0.45 then
			return math.huge
		end
		local atCorner = math.max(3.0, turnRate * CORNER_CUT_STUDS / math.tan(nav.CornerTurn * 0.5))
		return math.sqrt(atCorner * atCorner + 1.8 * decel * math.max(0.0, nav.CornerDist - 1.0))
	end

	local function getDropLimit(slot: MonsterSlot): number
		local nav = navBySlot[slot]
		return if nav then nav.DropLimit else NavWorld.MAX_DROP_STUDS
	end

	-- A throw or a pin can leave the body inside a prop. Shift it to the nearest open spot.
	local function freeBody(slot: MonsterSlot): boolean
		local rig = slot.Rig
		if not rig then
			return false
		end
		local agent = getAgent(slot)
		local feet = feetOf(slot)
		for _, reach in { 3.0, 5.5, 8.5 } do
			for i = 0, 7 do
				local angle = i / 8 * math.pi * 2.0
				local stand = NavWorld.StandAt(
					agent,
					feet.X + math.cos(angle) * reach,
					feet.Z + math.sin(angle) * reach,
					feet.Y,
					agent.StepUp + 1.0,
					NavWorld.MAX_DROP_STUDS
				)
				if stand then
					slot.Position = stand + Vector3.new(0, rig.HipHeight, 0)
					return true
				end
			end
		end
		return false
	end

	-- Never fires while the monster turns in place
	local function updateStuckMonitor(slot: MonsterSlot, wantsToMove: boolean, now: number)
		local nav = getNav(slot)
		if not wantsToMove then
			nav.ProgressPos = slot.Position
			nav.NextStuckAt = now + STUCK_CHECK_SEC
			return
		end
		if now < nav.NextStuckAt then
			return
		end
		nav.NextStuckAt = now + STUCK_CHECK_SEC
		local progress = flatTo(nav.ProgressPos, slot.Position).Magnitude
		nav.ProgressPos = slot.Position
		if progress >= STUCK_MIN_STUDS then
			nav.StuckCount = 0
			return
		end
		nav.StuckCount += 1
		if nav.StuckCount >= 3 and freeBody(slot) then
			nav.StuckCount = 0
			nav.NextPlanAt = now
			nav.ForcePlan = true
			return
		end
		nav.DetourSide = -nav.DetourSide
		nav.NextSteerAt = 0.0
		nav.ForcePlan = true
		nav.NextPlanAt = math.min(nav.NextPlanAt, now)
		table.insert(nav.BlockedSpots, {
			Pos = feetOf(slot) + nav.SteerDir * (getAgent(slot).Radius + 2.0),
			Until = now + BLOCKED_SPOT_SEC,
		})
		if nav.StuckCount >= 2 and slot.Phase ~= "Chase" then
			table.clear(slot.PathWaypoints)
			slot.PathIndex = 1
			nav.Kind = "None"
		end
	end

	local function resetSlotNav(slot: MonsterSlot)
		local nav = navBySlot[slot]
		if nav then
			-- Counting up drops a search that is still running for the old life
			nav.PlanToken += 1
			navBySlot[slot] = nil
		end
		table.clear(slot.PathWaypoints)
		slot.PathIndex = 1
		slot.LastPathGoal = nil
	end

	-- Plans the leg after this one. Ready legs start without a pause, Bad ones need another goal.
	local function prepareLeg(slot: MonsterSlot, from: Vector3, goal: Vector3): LegState
		local nav = getNav(slot)
		local prepGoal, prepFrom = nav.PrepGoal, nav.PrepFrom
		if prepGoal and prepFrom and (prepGoal - goal).Magnitude < 0.05 and (prepFrom - from).Magnitude < 0.05 then
			return nav.PrepState
		end
		if not slot.Rig or activePlans >= MAX_CONCURRENT_PLANS - 1 then
			return "Planning"
		end
		nav.PrepFrom, nav.PrepGoal = from, goal
		nav.PrepState = "Planning"
		local agent = nav.Agent
		local startFeet, goalFeet = NavWorld.FeetOf(from), NavWorld.FeetOf(goal)
		if
			flatTo(startFeet, goalFeet).Magnitude <= DIRECT_MAX_STUDS
			and NavWorld.LineReaches(agent, startFeet, goalFeet, agent.Radius + AStarPathfinder.PLAN_MARGIN)
		then
			nav.PrepPoints, nav.PrepKind, nav.PrepLeap, nav.PrepState = { goalFeet }, "Direct", false, "Ready"
			return "Ready"
		end
		activePlans += 1
		task.spawn(function()
			local ok, result = pcall(AStarPathfinder.FindPath, {
				Agent = agent,
				From = startFeet,
				To = goalFeet,
				MaxNodes = PATROL_MAX_NODES,
			})
			activePlans = math.max(0, activePlans - 1)
			if nav.PrepGoal ~= goal or nav.PrepFrom ~= from then
				return
			end
			if ok and result.Status == "Reached" then
				nav.PrepPoints, nav.PrepKind, nav.PrepLeap = result.Points, result.Status, result.HasLeap
				nav.PrepState = "Ready"
			else
				nav.PrepPoints = {}
				nav.PrepState = "Bad"
			end
		end)
		return nav.PrepState
	end

	local function getPreparedLeg(slot: MonsterSlot): { Vector3 }?
		local nav = navBySlot[slot]
		return if nav and nav.PrepState == "Ready" then nav.PrepPoints else nil
	end

	local function getRouteVersion(slot: MonsterSlot): number
		local nav = navBySlot[slot]
		return if nav then nav.Version + nav.Progress else 0
	end

	-- Open floor for a patrol stop, with a second look from higher up for spots on a hill
	local function findStand(slot: MonsterSlot, x: number, z: number, refY: number): Vector3?
		local agent = getNav(slot).Agent
		return NavWorld.StandAt(agent, x, z, refY, 7.0, 30.0) or NavWorld.StandAt(agent, x, z, refY, 60.0, 90.0, true)
	end

	return {
		MIN_WALKABLE_NORMAL_Y = NavWorld.MIN_WALKABLE_NORMAL_Y,
		getAgent = getAgent,
		feetOf = feetOf,
		resolvePathDir = resolvePathDir,
		isUnreachable = isUnreachable,
		isGoalRejected = isGoalRejected,
		computeContextSteerDir = computeContextSteerDir,
		cornerSpeed = cornerSpeed,
		getDropLimit = getDropLimit,
		updateStuckMonitor = updateStuckMonitor,
		resetSlotNav = resetSlotNav,
		prepareLeg = prepareLeg,
		getPreparedLeg = getPreparedLeg,
		getRouteVersion = getRouteVersion,
		findStand = findStand,
	}
end
