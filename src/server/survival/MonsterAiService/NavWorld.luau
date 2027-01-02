--!strict

-- One walk rule for the planner, the route follower and the mover.
-- When they disagree, a monster gets a route its body cannot take and gets stuck on it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))
local ZoneService = require(script.Parent.Parent:WaitForChild("ZoneService"))

export type Agent = {
	Hip: number,
	Radius: number,
	StepUp: number,
	-- Anything lower than this is stepped over, anything from here up to TopY blocks the body
	LowY: number,
	TopY: number,
	AllowShelter: boolean,
	AvoidCrater: boolean,
	AvoidWater: boolean,
}

local NavWorld = {}

local MIN_WALKABLE_NORMAL_Y = math.cos(math.rad(42))
local MAX_DROP_STUDS = 7.5
-- Falls from 16 studs hurt the monster, so a planned leap stays below that
local LEAP_DROP_STUDS = 15.0
local SHELTER_BUFFER_STUDS = 7.5
local PARAMS_TTL_SEC = 0.5
local SHELTER_TTL_SEC = 5.0
local STRIDE_STUDS = 3.0
-- A 42 degree slope loses 2.7 studs in one stride, more than that is an edge
local LEDGE_STUDS = 2.8
NavWorld.LEDGE_STUDS = LEDGE_STUDS

NavWorld.MIN_WALKABLE_NORMAL_Y = MIN_WALKABLE_NORMAL_Y
NavWorld.MAX_DROP_STUDS = MAX_DROP_STUDS
NavWorld.LEAP_DROP_STUDS = LEAP_DROP_STUDS

local CRATER = JakartaTerrainData.Anchors.Ring3CraterCenter
local CRATER_RADIUS = CRATER.Radius + 36.0
NavWorld.CRATER_RADIUS = CRATER_RADIUS

local landParams: RaycastParams? = nil
local waterParams: RaycastParams? = nil
local roomParams: OverlapParams? = nil
local paramsBuiltAt = -1e9

local function refreshParams(): (RaycastParams, RaycastParams)
	local now = os.clock()
	local land, water = landParams, waterParams
	if land and water and (now - paramsBuiltAt) < PARAMS_TTL_SEC then
		return land, water
	end
	paramsBuiltAt = now

	local excludes: { Instance } = {}
	for _, name in { MonsterConfig.FolderName, MonsterConfig.DropFolderName, ZoneConfig.FallbackLayout.FolderName, "SeveredLimbDebris" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(excludes, found)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excludes, player.Character)
		end
	end
	-- People move out of the way, so a bandit or a wounded NPC is never a wall
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(excludes, child)
		end
	end

	local function build(ignoreWater: boolean): RaycastParams
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = excludes
		params.IgnoreWater = ignoreWater
		-- Without this a bush in front of a wall hides the wall from the ray
		params.RespectCanCollide = true
		return params
	end
	local newLand, newWater = build(true), build(false)
	landParams, waterParams = newLand, newWater
	local room = OverlapParams.new()
	room.FilterType = Enum.RaycastFilterType.Exclude
	room.FilterDescendantsInstances = excludes
	room.RespectCanCollide = true
	room.MaxParts = 1
	roomParams = room
	return newLand, newWater
end

function NavWorld.GetParams(): RaycastParams
	local land = refreshParams()
	return land
end

function NavWorld.MakeAgent(speciesId: string, scale: number, dangerRing: number, hip: number, allowShelter: boolean, isCraterSupport: boolean): Agent
	return {
		Hip = hip,
		Radius = math.clamp(scale * 1.3, 1.25, 2.7),
		StepUp = math.max(2.6, hip * 0.72),
		LowY = math.clamp(hip * 0.42, 1.15, 2.2),
		TopY = math.max(3.0, hip * 1.15 + 0.6),
		AllowShelter = allowShelter,
		AvoidCrater = dangerRing >= 3 and speciesId ~= "CinderGoliath" and not isCraterSupport,
		AvoidWater = speciesId ~= "CiliwungCrawler",
	}
end

type ShelterArea = { X: number, Z: number, Reach: number }
local shelterAreas: { ShelterArea } = {}
local sheltersBuiltAt = -1e9

local function refreshShelters()
	local now = os.clock()
	if (now - sheltersBuiltAt) < SHELTER_TTL_SEC then
		return
	end
	sheltersBuiltAt = now
	table.clear(shelterAreas)
	for _, inst in CollectionService:GetTagged(ZoneConfig.ZoneVolumeTag) do
		if inst:IsA("BasePart") and inst:GetAttribute(ZoneConfig.ZoneIdAttribute) == "SafeShelter" then
			local attrSize = inst:GetAttribute(ZoneConfig.ZoneBoundsSizeAttribute)
			local size = if typeof(attrSize) == "Vector3" then attrSize else inst.Size
			table.insert(shelterAreas, {
				X = inst.Position.X,
				Z = inst.Position.Z,
				Reach = size.Magnitude * 0.5 + SHELTER_BUFFER_STUDS + 2.0,
			})
		end
	end
end

local SHELTER_OFFSETS: { Vector3 } = table.freeze({
	Vector3.new(SHELTER_BUFFER_STUDS, 0, 0),
	Vector3.new(-SHELTER_BUFFER_STUDS, 0, 0),
	Vector3.new(0, 0, SHELTER_BUFFER_STUDS),
	Vector3.new(0, 0, -SHELTER_BUFFER_STUDS),
})

function NavWorld.IsInShelter(pos: Vector3): boolean
	return ZoneService.GetZoneAt(pos).Id == "SafeShelter"
end

function NavWorld.IsNearShelter(pos: Vector3): boolean
	-- The zone lookup walks every volume, and most of the map is nowhere near a shelter
	refreshShelters()
	local close = false
	for _, area in shelterAreas do
		local dx, dz = pos.X - area.X, pos.Z - area.Z
		if dx * dx + dz * dz <= area.Reach * area.Reach then
			close = true
			break
		end
	end
	if not close then
		return false
	end
	if NavWorld.IsInShelter(pos) then
		return true
	end
	for _, off in SHELTER_OFFSETS do
		if NavWorld.IsInShelter(pos + off) then
			return true
		end
	end
	return false
end

function NavWorld.IsInCrater(x: number, z: number): boolean
	local dx, dz = x - CRATER.X, z - CRATER.Z
	return dx * dx + dz * dz < CRATER_RADIUS * CRATER_RADIUS
end

-- True when the rules for this agent forbid the spot, no matter how open it looks
function NavWorld.IsForbidden(agent: Agent, pos: Vector3): boolean
	if agent.AvoidCrater and NavWorld.IsInCrater(pos.X, pos.Z) then
		return true
	end
	return not agent.AllowShelter and NavWorld.IsNearShelter(pos)
end

-- Nil means there is no floor in reach. Guessing a height here sends monsters over holes.
function NavWorld.GroundAt(x: number, z: number, fromY: number, up: number, down: number): (number?, Vector3)
	local land = refreshParams()
	local hit = Workspace:Raycast(Vector3.new(x, fromY + up, z), Vector3.new(0, -(up + down), 0), land)
	if hit then
		return hit.Position.Y, hit.Normal
	end
	return nil, Vector3.yAxis
end

function NavWorld.WaterDepth(x: number, groundY: number, z: number): number
	local _, water = refreshParams()
	local hit = Workspace:Raycast(Vector3.new(x, groundY + 14.0, z), Vector3.new(0, -13.9, 0), water)
	if hit and hit.Material == Enum.Material.Water then
		return hit.Position.Y - groundY
	end
	return 0.0
end

local function isBlocking(hit: RaycastResult?): boolean
	return hit ~= nil and hit.Normal.Y < MIN_WALKABLE_NORMAL_Y
end

-- Moves the body box along the ground line from a to b. Both are feet positions.
local function bodyFits(agent: Agent, a: Vector3, b: Vector3, radius: number, overshoot: number, lift: number): boolean
	local delta = b - a
	local flatDist = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
	if flatDist < 0.05 then
		return true
	end
	local land = refreshParams()
	local travel = delta * ((flatDist + overshoot) / flatDist)
	local dir = Vector3.new(delta.X / flatDist, 0, delta.Z / flatDist)

	-- A shape cast skips whatever it starts inside, so a thin ray guards the middle of the body
	local low = a + Vector3.new(0, agent.LowY + lift, 0)
	if isBlocking(Workspace:Raycast(low, travel, land)) then
		return false
	end

	local height = agent.TopY - agent.LowY
	local center = a + Vector3.new(0, agent.LowY + lift + height * 0.5, 0)
	local hit = Workspace:Blockcast(CFrame.lookAlong(center, dir), Vector3.new(radius * 2.0, height, 0.4), travel, land)
	if not hit then
		return true
	end
	if hit.Normal.Y < MIN_WALKABLE_NORMAL_Y then
		return false
	end
	-- The box touched a bump it can walk over. Look again above the bump for what is behind it.
	local raisedLow = agent.StepUp + 0.4
	local raisedHeight = math.max(0.8, agent.TopY - raisedLow)
	local raisedCenter = a + Vector3.new(0, raisedLow + lift + raisedHeight * 0.5, 0)
	return Workspace:Blockcast(
		CFrame.lookAlong(raisedCenter, dir),
		Vector3.new(radius * 2.0, raisedHeight, 0.4),
		travel,
		land
	) == nil
end

-- Floor rule for one short step. Returns the new floor height, or nil when the step is not possible.
local function stepFloor(agent: Agent, fromY: number, x: number, z: number, maxDrop: number): number?
	local y, normal = NavWorld.GroundAt(x, z, fromY, agent.StepUp + 1.2, maxDrop + 0.5)
	if not y then
		return nil
	end
	local rise = y - fromY
	if rise > agent.StepUp or -rise > maxDrop then
		return nil
	end
	if rise > 0.3 and normal.Y < MIN_WALKABLE_NORMAL_Y then
		return nil
	end
	return y
end

-- No part at all around this cell, so its edges only need the floor rule.
-- Most of a search runs over open ground, and there this saves nine out of ten casts.
function NavWorld.IsRoomy(agent: Agent, feet: Vector3, reach: number): boolean
	refreshParams()
	local height = agent.TopY - agent.LowY + 1.2
	local center = feet + Vector3.new(0, agent.LowY - 0.6 + height * 0.5, 0)
	return #Workspace:GetPartBoundsInBox(CFrame.new(center), Vector3.new(reach * 2.0, height, reach * 2.0), roomParams) == 0
end

local RING: { Vector3 } = (function()
	local out: { Vector3 } = {}
	for i = 0, 7 do
		local angle = i / 8 * math.pi * 2.0
		table.insert(out, Vector3.new(math.cos(angle), 0, math.sin(angle)))
	end
	return table.freeze(out)
end)()

-- Rays do not see a part they start in, so the overlap test comes first
function NavWorld.HasRoom(agent: Agent, feet: Vector3, reach: number): boolean
	local land = refreshParams()
	local middle = feet + Vector3.new(0, (agent.LowY + agent.TopY) * 0.5 + 0.4, 0)
	local size = Vector3.new(0.8, agent.TopY - agent.LowY, 0.8)
	if #Workspace:GetPartBoundsInBox(CFrame.new(middle), size, roomParams) > 0 then
		return false
	end
	local origin = feet + Vector3.new(0, agent.LowY + 0.3, 0)
	for _, dir in RING do
		if isBlocking(Workspace:Raycast(origin, dir * reach, land)) then
			return false
		end
	end
	return true
end

-- One edge between two grid cells. knownY skips the floor ray when the cell was already measured.
function NavWorld.EdgeFloor(
	agent: Agent,
	from: Vector3,
	x: number,
	z: number,
	radius: number,
	maxDrop: number,
	knownY: number?,
	roomy: boolean?
): number?
	if roomy then
		local flatY = knownY or stepFloor(agent, from.Y, x, z, maxDrop)
		if flatY and math.abs(flatY - from.Y) <= 0.6 then
			return flatY
		end
	end
	local midX, midZ = (from.X + x) * 0.5, (from.Z + z) * 0.5
	local midY = stepFloor(agent, from.Y, midX, midZ, maxDrop)
	if not midY then
		return nil
	end
	local endY: number? = nil
	if knownY and (knownY - midY) <= agent.StepUp and (midY - knownY) <= 2.0 then
		endY = knownY
	else
		endY = stepFloor(agent, midY, x, z, maxDrop)
	end
	if not endY then
		return nil
	end
	if from.Y - endY > LEDGE_STUDS then
		-- Off a ledge the body goes out first and then down, a straight line would cut through the ledge
		local landing = Vector3.new(x, endY, z)
		return if bodyFits(agent, from, Vector3.new(x, from.Y, z), radius, 0.0, 0.0)
				and NavWorld.HasRoom(agent, landing, agent.Radius)
			then endY
			else nil
	end
	-- A hump between the two ends would catch the box on a slope that is fine to walk
	local hump = math.max(0.0, midY - (from.Y + endY) * 0.5)
	return if bodyFits(agent, from, Vector3.new(x, endY, z), radius, radius * 0.5, hump) then endY else nil
end

-- Walks the line in short strides. Returns whether all of it is open, where the walk ended, and how far it got.
function NavWorld.SegmentWalkable(
	agent: Agent,
	from: Vector3,
	to: Vector3,
	radius: number,
	maxDrop: number?
): (boolean, Vector3, number)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dist = flat.Magnitude
	if dist < 0.1 then
		return true, from, 0.0
	end
	local drop = maxDrop or MAX_DROP_STUDS
	local steps = math.max(1, math.ceil(dist / STRIDE_STUDS))
	local strideVec = flat / steps
	local wetLimit = agent.Hip * 0.45
	local careWater = agent.AvoidWater and NavWorld.WaterDepth(from.X, from.Y, from.Z) <= wetLimit
	local current = from
	for i = 1, steps do
		local x, z = from.X + strideVec.X * i, from.Z + strideVec.Z * i
		local y = stepFloor(agent, current.Y, x, z, drop)
		if not y then
			return false, current, dist * (i - 1) / steps
		end
		local nextPos = Vector3.new(x, y, z)
		if NavWorld.IsForbidden(agent, nextPos) then
			return false, current, dist * (i - 1) / steps
		end
		if careWater and NavWorld.WaterDepth(x, y, z) > wetLimit then
			return false, current, dist * (i - 1) / steps
		end
		local castEnd = if current.Y - y > LEDGE_STUDS then Vector3.new(x, current.Y, z) else nextPos
		if not bodyFits(agent, current, castEnd, radius, if i == steps then radius * 0.35 else 0.0, 0.0) then
			return false, current, dist * (i - 1) / steps
		end
		current = nextPos
	end
	return true, current, dist
end

-- Same as SegmentWalkable, but the line also has to end on the floor the goal stands on
function NavWorld.LineReaches(agent: Agent, from: Vector3, to: Vector3, radius: number, maxDrop: number?): boolean
	local ok, last = NavWorld.SegmentWalkable(agent, from, to, radius, maxDrop)
	return ok and math.abs(last.Y - to.Y) <= 4.5
end

-- Nearest hit in front of the body, for the mover and for charges that want the wall they ran into
function NavWorld.Probe(agent: Agent, feet: Vector3, dir: Vector3, dist: number, wide: boolean): RaycastResult?
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 1e-4 or dist <= 0.05 then
		return nil
	end
	local unit = flat.Unit
	local land = refreshParams()
	local right = Vector3.new(-unit.Z, 0, unit.X) * agent.Radius
	local chestY = math.max(agent.LowY + 0.6, agent.Hip * 0.8)
	local nearest: RaycastResult? = nil
	local nearestDist = math.huge

	local function cast(offset: Vector3)
		local hit = Workspace:Raycast(feet + offset, unit * dist, land)
		if
			hit
			and hit.Normal.Y < MIN_WALKABLE_NORMAL_Y
			and hit.Normal:Dot(unit) < -0.12
			and hit.Distance < nearestDist
		then
			nearest = hit
			nearestDist = hit.Distance
		end
	end

	cast(Vector3.new(0, agent.LowY, 0))
	cast(Vector3.new(0, chestY, 0))
	if wide then
		cast(Vector3.new(0, agent.LowY, 0) + right)
		cast(Vector3.new(0, agent.LowY, 0) - right)
	end
	return nearest
end

-- Feet position when the body has room here, otherwise nil
function NavWorld.StandAt(agent: Agent, x: number, z: number, fromY: number, up: number, down: number, terrainOnly: boolean?): Vector3?
	local land = refreshParams()
	local hit = Workspace:Raycast(Vector3.new(x, fromY + up, z), Vector3.new(0, -(up + down), 0), land)
	if not hit or hit.Normal.Y < 0.80 then
		return nil
	end
	if terrainOnly and hit.Instance ~= Workspace.Terrain then
		return nil
	end
	local feet = hit.Position
	if NavWorld.IsForbidden(agent, feet) then
		return nil
	end
	if agent.AvoidWater and NavWorld.WaterDepth(x, feet.Y, z) > agent.Hip * 0.45 then
		return nil
	end
	return if NavWorld.HasRoom(agent, feet, agent.Radius + 0.7) then feet else nil
end

-- A player leaning on a wall stands where a wide body does not fit. This is the nearest spot where it does.
function NavWorld.PushFromWalls(agent: Agent, feet: Vector3, reach: number): Vector3
	local land = refreshParams()
	local pos = feet
	for _ = 1, 2 do
		local origin = pos + Vector3.new(0, agent.LowY + 0.3, 0)
		local push = Vector3.zero
		for _, dir in RING do
			local hit = Workspace:Raycast(origin, dir * reach, land)
			if hit and isBlocking(hit) then
				push -= dir * (reach - hit.Distance)
			end
		end
		if push.Magnitude < 0.05 then
			break
		end
		if push.Magnitude > reach then
			push = push.Unit * reach
		end
		local y = NavWorld.GroundAt(pos.X + push.X, pos.Z + push.Z, pos.Y, agent.StepUp, NavWorld.MAX_DROP_STUDS)
		if not y then
			break
		end
		pos = Vector3.new(pos.X + push.X, y, pos.Z + push.Z)
	end
	return pos
end

-- Floor under a target. A jumping player still has one, a player on a roof keeps the roof.
function NavWorld.FeetOf(pos: Vector3): Vector3
	local y = NavWorld.GroundAt(pos.X, pos.Z, pos.Y, 1.0, 18.0)
	if not y then
		y = NavWorld.GroundAt(pos.X, pos.Z, pos.Y, 40.0, 320.0)
	end
	return Vector3.new(pos.X, y or pos.Y, pos.Z)
end

return NavWorld
