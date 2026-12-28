--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local AStarPathfinder = require(script.Parent.AStarPathfinder)
local Types = require(script.Parent.Types)

type MonsterSlot = Types.MonsterSlot
type ServiceState = Types.ServiceState

local MIN_WALKABLE_NORMAL_Y = math.cos(math.rad(42))
local MAX_DROP_OFF_STUDS = 7.5
local MAX_CONCURRENT_PATH_COMPUTES = 4
local STEER_PROBE_INTERVAL_SEC = 0.12
local STUCK_CHECK_INTERVAL_SEC = 1.10
local STUCK_MIN_DISP_STUDS = 1.0

-- Relative steering angles ordered from straight ahead outward (never spin 180 unless boxed in)
local DETOUR_ANGLES: { number } = table.freeze({
	math.rad(28),
	math.rad(56),
	math.rad(85),
	math.rad(115),
})

local FALLBACK_GOAL_OFFSETS: { Vector3 } = table.freeze({
	Vector3.new(7.5, 0, 0),
	Vector3.new(-7.5, 0, 0),
	Vector3.new(0, 0, 7.5),
	Vector3.new(0, 0, -7.5),
})

type NavMemory = {
	PathComputing: boolean,
	SmoothedDir: Vector3,
	CachedSteerDir: Vector3,
	NextSteerProbeAt: number,
	DetourBias: number,
	ProgressPos: Vector3,
	NextStuckCheckAt: number,
	StuckCount: number,
	AvoidPoint: Vector3?,
	AvoidUntil: number,
	FlankSlotIdx: number,
}

return function(state: ServiceState, wh: any)
	local activePathComputes = 0
	local memBySlot: { [MonsterSlot]: NavMemory } = {}
	local slotCounter = 0

	local function isDevSlot(slot: MonsterSlot): boolean
		return string.sub(slot.SlotId, 1, 4) == "Dev_"
	end

	local function getMem(slot: MonsterSlot): NavMemory
		local m = memBySlot[slot]
		if m then
			return m
		end
		slotCounter += 1
		local initFwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
		local created: NavMemory = {
			PathComputing = false,
			SmoothedDir = initFwd,
			CachedSteerDir = initFwd,
			NextSteerProbeAt = os.clock() + (slotCounter % 6) * 0.016,
			DetourBias = if (slotCounter % 2) == 0 then 1 else -1,
			ProgressPos = slot.Position,
			NextStuckCheckAt = os.clock() + STUCK_CHECK_INTERVAL_SEC,
			StuckCount = 0,
			AvoidPoint = nil,
			AvoidUntil = 0.0,
			FlankSlotIdx = slotCounter,
		}
		memBySlot[slot] = created
		return created
	end

	local function buildObstacleRaycastParams(): RaycastParams
		local excludes: { Instance } = {}
		local mFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
		if mFolder then
			table.insert(excludes, mFolder)
		end
		local dFolder = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
		if dFolder then
			table.insert(excludes, dFolder)
		end
		local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
		if zFolder then
			table.insert(excludes, zFolder)
		end
		local debris = Workspace:FindFirstChild("SeveredLimbDebris")
		if debris then
			table.insert(excludes, debris)
		end
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(excludes, p.Character)
			end
		end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = excludes
		params.IgnoreWater = true
		return params
	end

	local function isAnyPlayerNear(pos: Vector3, maxDist: number): boolean
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				if (hrp.Position - pos).Magnitude <= maxDist then
					return true
				end
			end
		end
		return false
	end

	local function probeHorizontalObstacle(
		slot: MonsterSlot,
		fromPos: Vector3,
		dirXZ: Vector3,
		dist: number,
		params: RaycastParams,
		checkSides: boolean
	): RaycastResult?
		local rig = slot.Rig
		if not rig or dist <= 0.05 then
			return nil
		end
		local dir = if dirXZ.Magnitude > 1e-4 then dirXZ.Unit else Vector3.new(0, 0, -1)
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local groundY = fromPos.Y - rig.HipHeight
		-- Check knee/bench height (1.35) and torso height so tall rigs see waist-high props.
		local lowY = groundY + 1.35
		local chestY = groundY + math.max(2.2, rig.HipHeight * 0.72)
		local lateral = if checkSides then math.clamp(slot.Species.Scale * 1.15, 0.9, 2.2) else 0.0

		local closestHit: RaycastResult? = nil
		local closestDist = dist + 0.01

		local function cast(origin: Vector3)
			local hit = Workspace:Raycast(origin, dir * dist, params)
			if
				hit
				and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide)
				and hit.Normal.Y < MIN_WALKABLE_NORMAL_Y
				and hit.Normal:Dot(dir) < -0.15
				and hit.Distance < closestDist
			then
				closestDist = hit.Distance
				closestHit = hit
			end
		end

		cast(Vector3.new(fromPos.X, lowY, fromPos.Z))
		cast(Vector3.new(fromPos.X, chestY, fromPos.Z))
		if checkSides and lateral > 0.05 then
			local lOff = right * lateral
			cast(Vector3.new(fromPos.X + lOff.X, lowY, fromPos.Z + lOff.Z))
			cast(Vector3.new(fromPos.X - lOff.X, lowY, fromPos.Z - lOff.Z))
		end

		return closestHit
	end

	local function isSegmentWalkable(slot: MonsterSlot, fromPos: Vector3, toPos: Vector3, params: RaycastParams): boolean
		local rig = slot.Rig
		if not rig then
			return false
		end
		local flat = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
		local dist = flat.Magnitude
		if dist < 1.0 then
			return true
		end
		if dist > 26.0 then
			return false
		end

		-- Dual-height horizontal obstacle check (ignore walkable slopes and props being exited)
		if probeHorizontalObstacle(slot, fromPos, flat, dist, params, true) then
			return false
		end

		-- Midpoint slope & drop-off check
		local midXZ = fromPos + flat * 0.5
		if not isDevSlot(slot) and wh.isInsideOrNearShelter(midXZ) then
			return false
		end
		local curY = fromPos.Y - rig.HipHeight
		local maxStep = math.max(2.6, rig.HipHeight * 0.72)
		local midY, midNorm = wh.sampleGroundHit(midXZ, curY, maxStep + 2.5)
		if (midY - curY) > maxStep or (curY - midY) > MAX_DROP_OFF_STUDS then
			return false
		end
		if midY > (curY + 0.30) and midNorm.Y < MIN_WALKABLE_NORMAL_Y then
			return false
		end
		return true
	end

	-- String-pull raw navmesh waypoints to remove jagged zig-zags
	local function simplifyWaypoints(slot: MonsterSlot, rawPoints: { Vector3 }): { Vector3 }
		if #rawPoints <= 2 then
			return rawPoints
		end
		local params = buildObstacleRaycastParams()
		local out: { Vector3 } = {}
		local anchorPos = slot.Position
		local idx = 1
		while idx <= #rawPoints do
			local bestNext = idx
			local maxJump = math.min(#rawPoints, idx + 3)
			for probe = maxJump, idx + 1, -1 do
				if isSegmentWalkable(slot, anchorPos, rawPoints[probe], params) then
					bestNext = probe
					break
				end
			end
			table.insert(out, rawPoints[bestNext])
			anchorPos = rawPoints[bestNext] + Vector3.new(0, if slot.Rig then slot.Rig.HipHeight else 2.5, 0)
			idx = bestNext + 1
		end
		return out
	end

	-- Spread packmates chasing the same player onto left/right flank angles until close range
	local function computePackFlankGoal(slot: MonsterSlot, targetPos: Vector3): Vector3
		local targetPlayer = slot.TargetPlayer
		if not targetPlayer then
			return targetPos
		end
		local distXZ = Vector3.new(targetPos.X - slot.Position.X, 0, targetPos.Z - slot.Position.Z).Magnitude
		if distXZ <= 11.5 then
			return targetPos
		end

		local rank = 0
		for _, other in state.Slots do
			if other == slot then
				break
			end
			if other.TargetPlayer == targetPlayer and other.Phase == "Chase" and other.Runtime and other.Runtime.Alive then
				rank += 1
			end
		end
		if rank == 0 then
			return targetPos
		end

		local toTarget = Vector3.new(targetPos.X - slot.Position.X, 0, targetPos.Z - slot.Position.Z)
		local dir = if toTarget.Magnitude > 0.1 then toTarget.Unit else Vector3.new(0, 0, -1)
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local sideSign = if (rank % 2) == 1 then 1 else -1
		local flankSpread = math.clamp(5.5 + math.floor((rank - 1) / 2) * 3.5, 5.5, 11.0)
		local flankPos = targetPos + right * (sideSign * flankSpread)
		if not isDevSlot(slot) and wh.isInsideOrNearShelter(flankPos) then
			return targetPos
		end
		return flankPos
	end

	local function resolvePathDir(slot: MonsterSlot, goalPos: Vector3, nowClock: number): Vector3
		local mem = getMem(slot)
		local effectiveGoal = if slot.Phase == "Chase" then computePackFlankGoal(slot, goalPos) else goalPos
		local toGoalXZ = Vector3.new(effectiveGoal.X - slot.Position.X, 0, effectiveGoal.Z - slot.Position.Z)
		local distXZ = toGoalXZ.Magnitude
		if distXZ < 0.05 then
			return Vector3.new(0, 0, -1)
		end

		-- Fast direct shortcut only when very close AND line of walkability is actually clear
		local rig = slot.Rig
		if distXZ < 9.5 then
			local shortcutClear = rig ~= nil
				and isSegmentWalkable(slot, slot.Position, effectiveGoal, buildObstacleRaycastParams())
			if shortcutClear then
				table.clear(slot.PathWaypoints)
				slot.PathIndex = 1
				return toGoalXZ.Unit
			end
		end
		local goalShifted = slot.LastPathGoal == nil or (effectiveGoal - slot.LastPathGoal).Magnitude >= 7.0
		local hasWaypoints = #slot.PathWaypoints > 0 and slot.PathIndex <= #slot.PathWaypoints
		local cooldownReady = nowClock >= slot.NextPathComputeAt
		local needsRecompute = cooldownReady and (goalShifted or not hasWaypoints or slot.Phase == "Chase")

		if
			needsRecompute
			and rig
			and not mem.PathComputing
			and activePathComputes < MAX_CONCURRENT_PATH_COMPUTES
			and (slot.Phase == "Chase" or isAnyPlayerNear(slot.Position, 220.0))
		then
			mem.PathComputing = true
			activePathComputes += 1
			slot.NextPathComputeAt = nowClock + (if slot.Phase == "Chase" then 0.55 else 1.35) + math.random() * 0.30
			slot.LastPathGoal = effectiveGoal

			local agentRadius = math.clamp(slot.Species.Scale * 2.0, 1.8, 5.0)
			local curGroundY = slot.Position.Y - rig.HipHeight
			local startPos = Vector3.new(slot.Position.X, curGroundY + rig.HipHeight, slot.Position.Z)
			if mem.StuckCount >= 1 then
				-- Nudge start slightly backward onto open grid when recovering from a corner wedge
				local backDir = Vector3.new(math.sin(slot.Yaw), 0, math.cos(slot.Yaw))
				startPos += backDir * 2.2
			end
			local targetGoal = effectiveGoal
			local expectedRig = rig

			task.spawn(function()
				local maxStepUp = math.max(2.6, expectedRig.HipHeight * 0.72)
				local allowShelter = isDevSlot(slot)
				local params = buildObstacleRaycastParams()

				local function isBlockedHorizontal(fromPos: Vector3, dirXZ: Vector3, dist: number, _groundY: number): boolean
					return probeHorizontalObstacle(slot, fromPos, dirXZ, dist, params, true) ~= nil
				end

				local result = AStarPathfinder.FindPath({
					StartPos = startPos,
					GoalPos = targetGoal,
					HipHeight = expectedRig.HipHeight,
					AgentRadius = agentRadius,
					MaxStepUp = maxStepUp,
					MaxDropOff = MAX_DROP_OFF_STUDS,
					MinWalkableNormalY = MIN_WALKABLE_NORMAL_Y,
					AllowShelter = allowShelter,
					SampleGroundHit = wh.sampleGroundHit,
					IsInsideOrNearShelter = wh.isInsideOrNearShelter,
					IsBlockedHorizontal = isBlockedHorizontal,
				})

				-- Fallback: if player is perched on a roof/cliff/car off-grid, route to nearest walkable ground around target.
				if not result.ReachedGoal and slot.Rig == expectedRig then
					local bestResult = result
					for _, off in FALLBACK_GOAL_OFFSETS do
						local altXZ = targetGoal + off
						local altY = wh.sampleGroundY(altXZ, curGroundY)
						local altGoal = Vector3.new(altXZ.X, altY + 0.5, altXZ.Z)
						local altResult = AStarPathfinder.FindPath({
							StartPos = startPos,
							GoalPos = altGoal,
							HipHeight = expectedRig.HipHeight,
							AgentRadius = agentRadius,
							MaxStepUp = maxStepUp,
							MaxDropOff = MAX_DROP_OFF_STUDS,
							MinWalkableNormalY = MIN_WALKABLE_NORMAL_Y,
							AllowShelter = allowShelter,
							SampleGroundHit = wh.sampleGroundHit,
							IsInsideOrNearShelter = wh.isInsideOrNearShelter,
							IsBlockedHorizontal = isBlockedHorizontal,
						})
						if altResult.ReachedGoal then
							bestResult = altResult
							break
						elseif not bestResult.IsPartial and altResult.IsPartial then
							bestResult = altResult
						end
					end
					result = bestResult
				end

				activePathComputes = math.max(0, activePathComputes - 1)
				mem.PathComputing = false

				if slot.Rig ~= expectedRig or not slot.Runtime or not slot.Runtime.Alive then
					return
				end

				table.clear(slot.PathWaypoints)
				slot.PathIndex = 1
				if #result.Waypoints > 0 then
					local rawWps: { Vector3 } = {}
					for i, wpPos in result.Waypoints do
						if i == 1 and Vector3.new(wpPos.X - slot.Position.X, 0, wpPos.Z - slot.Position.Z).Magnitude < 3.5 then
							continue
						end
						table.insert(rawWps, wpPos)
					end
					local smoothWps = simplifyWaypoints(slot, rawWps)
					for _, pt in smoothWps do
						table.insert(slot.PathWaypoints, pt)
					end
				end
				if not result.ReachedGoal then
					slot.NextPathComputeAt = os.clock() + (if result.IsPartial then 0.95 else 2.0) + math.random() * 0.45
				end
			end)
		end

		-- Advance & string-pull lookahead along active waypoints
		while slot.PathIndex <= #slot.PathWaypoints do
			local wp = slot.PathWaypoints[slot.PathIndex]
			local toWp = Vector3.new(wp.X - slot.Position.X, 0, wp.Z - slot.Position.Z)
			if toWp.Magnitude < 5.0 then
				slot.PathIndex += 1
			else
				local nxt = slot.PathWaypoints[slot.PathIndex + 1]
				if nxt and toWp.Magnitude < 11.0 then
					local toNext = Vector3.new(nxt.X - slot.Position.X, 0, nxt.Z - slot.Position.Z)
					if toNext.Magnitude > 0.5 then
						local blend = math.clamp(1.0 - (toWp.Magnitude - 5.0) / 6.0, 0.0, 0.55)
						local mixed = toWp.Unit:Lerp(toNext.Unit, blend)
						if mixed.Magnitude > 0.05 then
							return mixed.Unit
						end
					end
				end
				return toWp.Unit
			end
		end

		return toGoalXZ.Unit
	end

	local function evaluateDirDanger(
		slot: MonsterSlot,
		dir: Vector3,
		currentGroundY: number,
		probeDist: number,
		maxStepUp: number,
		allowShelter: boolean,
		params: RaycastParams
	): number
		local danger = 0.0
		-- 1. Dual-height + side-shoulder obstacle feeler (strictly ignore walkable slopes!)
		local hit = probeHorizontalObstacle(slot, slot.Position, dir, probeDist, params, true)
		if hit then
			local closeness = 1.0 - (hit.Distance / probeDist)
			danger += 1.5 + closeness * 1.6
		end

		-- 2. Ground slope, cliff drop-off, and SafeShelter boundary check
		local candPos = slot.Position + dir * (probeDist * 0.85)
		if not allowShelter and wh.isInsideOrNearShelter(candPos) then
			danger += 3.0
		else
			local gy, hitNormal = wh.sampleGroundHit(candPos, currentGroundY, maxStepUp + 2.5)
			local rise = gy - currentGroundY
			local drop = currentGroundY - gy
			if rise > maxStepUp then
				danger += 2.5
			elseif rise > 0.35 and hitNormal.Y < MIN_WALKABLE_NORMAL_Y then
				danger += 2.0
			elseif drop > MAX_DROP_OFF_STUDS then
				danger += 2.2
			end
		end
		return danger
	end

	-- Clear-path fastpath + committed forward-hemisphere detour when blocked (zero spinning!)
	local function computeContextSteerDir(slot: MonsterSlot, desiredDir: Vector3, dt: number, nowClock: number): Vector3
		local mem = getMem(slot)
		local rig = slot.Rig
		if not rig or desiredDir.Magnitude < 1e-4 then
			return Vector3.new(0, 0, -1)
		end

		local goalDir = desiredDir.Unit
		local shouldProbe = (slot.Phase == "Chase") or isAnyPlayerNear(slot.Position, 220.0)
		if shouldProbe and nowClock >= mem.NextSteerProbeAt then
			mem.NextSteerProbeAt = nowClock + STEER_PROBE_INTERVAL_SEC
			local params = buildObstacleRaycastParams()
			local currentGroundY = slot.Position.Y - rig.HipHeight
			local probeDist = math.clamp(3.8 + slot.Species.Scale * 1.1, 3.8, 6.0)
			local maxStepUp = math.max(2.6, rig.HipHeight * 0.72)
			local allowShelter = isDevSlot(slot)

			local directDanger = evaluateDirDanger(slot, goalDir, currentGroundY, probeDist, maxStepUp, allowShelter, params)
			if directDanger < 0.35 then
				-- Straight ahead is completely clear: follow path cleanly with zero detour!
				mem.CachedSteerDir = goalDir
			else
				local chosen: Vector3? = nil
				local bestDanger = directDanger
				local bestDir = goalDir
				local bias = mem.DetourBias

				for _, baseAng in DETOUR_ANGLES do
					for _, side in { bias, -bias } do
						local ang = baseAng * side
						local ca, sa = math.cos(ang), math.sin(ang)
						local cand = Vector3.new(goalDir.X * ca - goalDir.Z * sa, 0, goalDir.X * sa + goalDir.Z * ca).Unit
						local d = evaluateDirDanger(slot, cand, currentGroundY, probeDist, maxStepUp, allowShelter, params)
						if d < 0.35 then
							chosen = cand
							break
						elseif d < bestDanger then
							bestDanger = d
							bestDir = cand
						end
					end
					if chosen then
						break
					end
				end

				mem.CachedSteerDir = chosen or bestDir
			end
		elseif not shouldProbe then
			mem.CachedSteerDir = goalDir
		end

		local alpha = math.clamp(dt * 9.0, 0.0, 1.0)
		local mixed = mem.SmoothedDir:Lerp(mem.CachedSteerDir, alpha)
		if mixed.Magnitude > 0.05 then
			mem.SmoothedDir = mixed.Unit
		else
			mem.SmoothedDir = mem.CachedSteerDir
		end
		return mem.SmoothedDir
	end

	-- Detect when a forward-moving monster is truly wedged (never fires while pivoting in place)
	local function updateStuckMonitor(slot: MonsterSlot, wantsToMove: boolean, nowClock: number)
		local mem = getMem(slot)
		if not wantsToMove then
			mem.ProgressPos = slot.Position
			mem.NextStuckCheckAt = nowClock + STUCK_CHECK_INTERVAL_SEC
			mem.StuckCount = 0
			return
		end
		if nowClock < mem.NextStuckCheckAt then
			return
		end
		mem.NextStuckCheckAt = nowClock + STUCK_CHECK_INTERVAL_SEC
		local disp = Vector3.new(slot.Position.X - mem.ProgressPos.X, 0, slot.Position.Z - mem.ProgressPos.Z).Magnitude
		mem.ProgressPos = slot.Position

		if disp < STUCK_MIN_DISP_STUDS then
			mem.StuckCount += 1
			if nowClock >= mem.AvoidUntil then
				mem.DetourBias = -mem.DetourBias
				mem.AvoidUntil = nowClock + 2.5
			end
			mem.NextSteerProbeAt = 0.0
			slot.NextPathComputeAt = 0.0
			if slot.Phase == "Patrol" and mem.StuckCount >= 2 then
				table.clear(slot.PathWaypoints)
				slot.PathIndex = 1
			end
		else
			mem.StuckCount = 0
		end
	end

	local function resetSlotNav(slot: MonsterSlot)
		local mem = memBySlot[slot]
		if mem then
			mem.StuckCount = 0
			mem.AvoidPoint = nil
			mem.AvoidUntil = 0.0
			mem.ProgressPos = slot.Position
			local fwd = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
			mem.SmoothedDir = fwd
			mem.CachedSteerDir = fwd
		end
	end

	return {
		MIN_WALKABLE_NORMAL_Y = MIN_WALKABLE_NORMAL_Y,
		buildObstacleRaycastParams = buildObstacleRaycastParams,
		probeHorizontalObstacle = probeHorizontalObstacle,
		resolvePathDir = resolvePathDir,
		computeContextSteerDir = computeContextSteerDir,
		updateStuckMonitor = updateStuckMonitor,
		resetSlotNav = resetSlotNav,
	}
end
