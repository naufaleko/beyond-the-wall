--!strict

-- Moves the body. Every step passes the same walk rule the planner used.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local ProceduralMonsterAnim = require(SurvivalShared:WaitForChild("ProceduralMonsterAnim"))
local MonsterRigBuilder = require(script.Parent.Parent:WaitForChild("MonsterRigBuilder"))
local NavWorld = require(script.Parent.NavWorld)
local Types = require(script.Parent.Types)

type MonsterSlot = Types.MonsterSlot
type ServiceState = Types.ServiceState

local FALL_DAMAGE_STUDS = 16.0

return function(state: ServiceState, smartNav: any)
	local function turnToward(currentYaw: number, deltaXZ: Vector3, turnRateRad: number, dt: number): number
		if deltaXZ.Magnitude < 0.05 then
			return currentYaw
		end
		local desired = math.atan2(-deltaXZ.X, -deltaXZ.Z)
		local diff = ((desired - currentYaw + math.pi) % (math.pi * 2)) - math.pi
		local maxStep = turnRateRad * dt
		return currentYaw + math.clamp(diff, -maxStep, maxStep)
	end

	local function separation(slot: MonsterSlot): Vector3
		local push = Vector3.zero
		for _, other in state.Slots do
			if other ~= slot and other.Rig and other.Runtime and other.Runtime.Alive then
				local diff = Vector3.new(slot.Position.X - other.Position.X, 0, slot.Position.Z - other.Position.Z)
				local minSep = 3.2 * (slot.Species.Scale + other.Species.Scale)
				local d = diff.Magnitude
				if d < minSep then
					local pushDir = if d > 0.05 then diff / d else Vector3.new(1, 0, 0)
					push += pushDir * ((minSep - d) / minSep) * 0.85
				end
			end
		end
		return push
	end

	local function findLanding(agent: NavWorld.Agent, feet: Vector3, dir: Vector3, dist: number, floorY: number): Vector3?
		for _, clear in { agent.Radius + 0.5, agent.Radius * 1.6 + 1.0 } do
			local x, z = feet.X + dir.X * (dist + clear), feet.Z + dir.Z * (dist + clear)
			local y = NavWorld.GroundAt(x, z, feet.Y, 0.5, 24.0)
			if y and math.abs(y - floorY) < 1.5 then
				local pos = Vector3.new(x, y, z)
				if NavWorld.HasRoom(agent, pos, agent.Radius * 0.8) then
					return pos
				end
			end
		end
		return nil
	end

	-- maxDrop keeps a walking monster off ledges. Charges and lunges leave it out and may fall.
	local function moveSlotAlong(
		slot: MonsterSlot,
		dirXZ: Vector3,
		speed: number,
		dt: number,
		ignoreOthers: boolean?,
		maxDrop: number?
	): boolean
		local rig = slot.Rig
		if not rig or dirXZ.Magnitude < 1e-4 then
			return false
		end
		local moveDir = dirXZ.Unit
		if not ignoreOthers then
			local mixed = moveDir + separation(slot)
			if mixed.Magnitude > 1e-4 then
				moveDir = mixed.Unit
			end
		end

		local agent: NavWorld.Agent = smartNav.getAgent(slot)
		local feet: Vector3 = smartNav.feetOf(slot)
		local stepDist = speed * dt
		local stepUp = math.max(agent.StepUp, 3.0)
		local insideShelter = agent.AllowShelter or NavWorld.IsInShelter(feet)

		local function tryStep(dir: Vector3, dist: number): (Vector3?, RaycastResult?)
			local wall = NavWorld.Probe(agent, feet, dir, dist + agent.Radius, false)
			if wall then
				return nil, wall
			end
			local x, z = feet.X + dir.X * dist, feet.Z + dir.Z * dist
			local groundY, normal = NavWorld.GroundAt(x, z, feet.Y, stepUp + 1.5, 24.0)
			if not groundY then
				-- Over a cliff edge the floor is further down than a normal step looks
				groundY, normal = NavWorld.GroundAt(x, z, feet.Y, 0.0, 560.0)
			end
			if not groundY then
				return nil, nil
			end
			local rise = groundY - feet.Y
			if rise > stepUp or (rise > 0.35 and normal.Y < NavWorld.MIN_WALKABLE_NORMAL_Y) then
				return nil, nil
			end
			if maxDrop and -rise > maxDrop then
				return nil, nil
			end
			local pos = Vector3.new(x, groundY, z)
			-- Right under a ledge the body would land inside its wall, so it jumps clear of it
			if -rise > 1.5 and not NavWorld.HasRoom(agent, pos, agent.Radius * 0.8) then
				local landing = findLanding(agent, feet, dir, dist, groundY)
				if not landing then
					return nil, nil
				end
				pos = landing
			end
			if NavWorld.IsForbidden(agent, pos) then
				return nil, nil
			end
			-- Walking out of the buffer is fine, walking on into the shelter is not
			if not insideShelter and NavWorld.IsInShelter(pos) then
				return nil, nil
			end
			return pos, nil
		end

		local chosen, wall = tryStep(moveDir, stepDist)
		if not chosen and wall then
			-- Slide along the surface that stopped the body, not along a map axis
			local normal = Vector3.new(wall.Normal.X, 0, wall.Normal.Z)
			if normal.Magnitude > 1e-3 then
				local n = normal.Unit
				local slide = moveDir - n * moveDir:Dot(n)
				if slide.Magnitude > 0.12 then
					chosen = tryStep((slide + n * 0.05).Unit, stepDist * math.max(0.35, slide.Magnitude))
				end
			end
		end
		if not chosen then
			for _, angle in { 0.6, -0.6 } do
				local ca, sa = math.cos(angle), math.sin(angle)
				local dir = Vector3.new(moveDir.X * ca - moveDir.Z * sa, 0, moveDir.X * sa + moveDir.Z * ca)
				chosen = tryStep(dir, stepDist * 0.7)
				if chosen then
					break
				end
			end
		end
		if not chosen then
			return false
		end

		local fallDrop = feet.Y - chosen.Y
		if fallDrop >= FALL_DAMAGE_STUDS and slot.PendingFallDamage <= 0.0 then
			slot.PendingFallDamage = math.min(slot.Species.MaxHealth * 0.25, (fallDrop - 12.0) * 2.5)
			slot.FallRagdollUntil = os.clock() + 1.0
			slot.Position = Vector3.new(chosen.X, slot.Position.Y, chosen.Z)
			MonsterRigBuilder.SetPhysicsMode(rig, "FullRagdoll", rig.CrippledLeft, rig.CrippledRight)
			rig.Model:PivotTo(CFrame.new(slot.Position) * CFrame.Angles(0.0, slot.Yaw, 0.0))
			slot.CurrentMoveSpeed = 0.0
			return true
		end
		slot.Position = chosen + Vector3.new(0, rig.HipHeight, 0)
		local strideLen = if rig.IsBipedal
			then math.clamp(7.8 + speed * 0.24, 8.2, 13.5)
			else ProceduralMonsterAnim.GetStrideLengthStuds(slot.Species.Id, speed)
		slot.StridePhase = (slot.StridePhase + (speed / strideLen) * math.pi * 2.0 * dt) % (math.pi * 2.0)
		return true
	end

	-- Head first: pivots in place on sharp turns, brakes before corners, and only moves where it looks
	local function steerAndMoveHeadFirst(
		slot: MonsterSlot,
		navDir: Vector3,
		desiredSpeed: number,
		turnRate: number,
		accel: number,
		decel: number,
		dt: number,
		nowClock: number
	): (boolean, number)
		if navDir.Magnitude < 1e-4 then
			slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - decel * dt)
			smartNav.updateStuckMonitor(slot, false, nowClock)
			return true, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
		end
		local dropLimit: number = smartNav.getDropLimit(slot)
		local targetDir: Vector3 = smartNav.computeContextSteerDir(slot, navDir, dt, nowClock)
		local before = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
		local effTurnRate = if before:Dot(targetDir) < 0.50 then turnRate * 1.35 else turnRate
		slot.Yaw = turnToward(slot.Yaw, targetDir, effTurnRate, dt)
		local forward = Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
		local align = forward:Dot(targetDir)

		if align < 0.50 then
			smartNav.updateStuckMonitor(slot, false, nowClock)
			slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - decel * 1.35 * dt)
			if slot.CurrentMoveSpeed > 0.35 then
				moveSlotAlong(slot, forward, slot.CurrentMoveSpeed, dt, false, dropLimit)
			end
			return true, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
		end

		smartNav.updateStuckMonitor(slot, desiredSpeed > 1.0, nowClock)
		local curveScale = math.clamp((align - 0.35) / 0.55, 0.28, 1.0)
		local cornerCap: number = smartNav.cornerSpeed(slot, turnRate, decel)
		local targetSpeed = math.min(desiredSpeed * curveScale, cornerCap)
		-- Braking for a corner may be harder than easing off, or a heavy body slides past it
		local rate = if targetSpeed >= slot.CurrentMoveSpeed then accel else decel * 1.5
		slot.CurrentMoveSpeed += math.clamp(targetSpeed - slot.CurrentMoveSpeed, -rate * dt, rate * dt)
		local moved = moveSlotAlong(slot, forward, math.max(0.5, slot.CurrentMoveSpeed), dt, false, dropLimit)
		if not moved and align < 0.985 then
			-- The nose points at a wall while it still turns. Waiting a frame is not being stuck.
			slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - decel * dt)
			return true, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
		end
		return moved, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
	end

	return {
		turnToward = turnToward,
		moveSlotAlong = moveSlotAlong,
		steerAndMoveHeadFirst = steerAndMoveHeadFirst,
	}
end
