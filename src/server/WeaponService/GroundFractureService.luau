--!strict
-- Temporary, server-authoritative damage to Asphalt Terrain for weapon impacts.
-- Terrain is restored from a voxel snapshot after RESTORE_AFTER seconds.
local Workspace = game:GetService('Workspace')

local Terrain = Workspace.Terrain
local GroundFractureService = {}

local RESTORE_AFTER = 5.5
local MIN_RADIUS = 5.5
local MAX_RADIUS = 9.0
local MAX_DEPTH = 5.5
local EDGE_NOTCHES = 7
local active: { { center: Vector3, radius: number, region: Region3int16, snapshot: TerrainRegion, corner: Vector3int16 } } = {}

local function overlaps(center: Vector3, radius: number): boolean
	for _, item in active do
		local flat = Vector3.new(center.X - item.center.X, 0, center.Z - item.center.Z)
		if flat.Magnitude < radius + item.radius + 1.5 then
			return true
		end
	end
	return false
end

local function makeRegion(center: Vector3, radius: number): (Region3int16, Vector3int16)
	local margin = radius + 3
	local minWorld = center - Vector3.new(margin, MAX_DEPTH + 3, margin)
	local maxWorld = center + Vector3.new(margin, 3, margin)
	local minCell = Terrain:WorldToCell(minWorld)
	local maxCell = Terrain:WorldToCell(maxWorld) + Vector3int16.new(1, 1, 1)
	return Region3int16.new(minCell, maxCell), minCell
end

local function isRoadAsphalt(hitPos: Vector3, normal: Vector3, character: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local up = if normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	local result = Workspace:Raycast(hitPos + up * 2.5, -up * 7, params)
	return result ~= nil
		and result.Instance == Terrain
		and (result.Material == Enum.Material.Asphalt or result.Material == Enum.Material.Concrete)
end

local function carve(center: Vector3, normal: Vector3, radius: number)
	local up = if normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	-- Main cavity: remove the road deck and expose the material below it.
	Terrain:FillBall(center - up * 1.65, radius * 0.72, Enum.Material.Air)
	Terrain:FillBall(center - up * 3.35, radius * 0.43, Enum.Material.Air)

	-- Uneven bites around the rim prevent a perfectly circular, manufactured hole.
	for i = 1, EDGE_NOTCHES do
		local angle = (i / EDGE_NOTCHES) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local distance = radius * (0.58 + math.random() * 0.16)
		local offset = Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		local notchRadius = radius * (0.16 + math.random() * 0.08)
		Terrain:FillBall(center + offset - up * (1.4 + math.random() * 0.8), notchRadius, Enum.Material.Air)
	end
end

function GroundFractureService.Apply(hitPos: Vector3, groundNormal: Vector3, weaponConfig, scale: number, character: Model): boolean
	if not isRoadAsphalt(hitPos, groundNormal, character) then
		return false
	end

	local radius = math.clamp((weaponConfig.slamRadius or 14) * 0.42 * scale, MIN_RADIUS, MAX_RADIUS)
	if overlaps(hitPos, radius) then
		return false
	end

	local region, corner = makeRegion(hitPos, radius)
	local ok, snapshot = pcall(function()
		return Terrain:CopyRegion(region)
	end)
	if not ok or not snapshot then
		warn('[GroundFractureService] Could not snapshot Terrain before carving.')
		return false
	end

	local record = {
		center = hitPos,
		radius = radius,
		region = region,
		snapshot = snapshot,
		corner = corner,
	}
	table.insert(active, record)

	local carved, err = pcall(carve, hitPos, groundNormal, radius)
	if not carved then
		warn('[GroundFractureService] Terrain carve failed: ' .. tostring(err))
		pcall(function()
			Terrain:PasteRegion(snapshot, corner, true)
		end)
		table.remove(active, table.find(active, record) or #active)
		return false
	end

	task.delay(RESTORE_AFTER, function()
		local restored, restoreErr = pcall(function()
			Terrain:PasteRegion(snapshot, corner, true)
		end)
		if not restored then
			warn('[GroundFractureService] Terrain restore failed: ' .. tostring(restoreErr))
		end
		local index = table.find(active, record)
		if index then
			table.remove(active, index)
		end
	end)
	return true
end

return table.freeze(GroundFractureService)
