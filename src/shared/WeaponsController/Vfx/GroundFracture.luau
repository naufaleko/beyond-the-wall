--!strict
-- Breaks the floor into plates of its own material: Voronoi cells that close up to a shallow bowl, thin dark gaps, cracks, debris.
local MaterialService = game:GetService('MaterialService')
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')

local Primitives = require(script.Parent:WaitForChild('Primitives'))

local GroundFracture = {}

-- u, v: where the piece starts in the picture, nil picks a random start
type Picture = { image: string, tint: Color3, tileU: number, tileV: number, alpha: number, u: number?, v: number? }

export type Style = {
	mat: Enum.Material,
	col: Color3,
	bodyMat: Enum.Material,
	bodyCol: Color3,
	sideCol: Color3, -- sides of the plates, so dark that the gaps read as cracks
	variant: string,
	reflectance: number,
	pictures: { Picture },
}

export type Options = {
	hot: Color3,
	core: Color3,
	glowSec: number, -- how long the pit and the cracks keep the element color
	hold: number, -- how long the plates stay up
	debris: number,
	low: boolean,
	shadows: boolean,
	group: any?, -- breaks with the same group leave each other alone
}

type Plate = {
	parts: { BasePart },
	offsets: { CFrame },
	textures: { Texture },
	slot: CFrame,
	lift: number,
	tilt: number,
	roll: number,
	startAt: number,
	sinkAt: number,
	settled: boolean,
	done: boolean,
}

type Node = { pos: Vector3, d: number, w: number }

type Strip = { beam: Beam, a: Node, b: Node, at: number }

-- out: direction in which the bowl rises, reach: distance from its middle, span: distance from the middle to the rim
type Cell = { corners: { Vector2 }, mid: Vector2, size: number, drop: number, normal: Vector3, style: Style, out: Vector2, reach: number, span: number, delay: number }

-- Painted line on the floor, seen from above in the frame of the break
type Stroke = { mid: Vector2, along: Vector2, long: number, wide: number, style: Style }

-- Flat field of a shared picture, as column and row out of four
type Field = { number }

-- Lines: middle and size as shares of the mesh
type FloorLine = { x: number, z: number, wide: number, long: number, field: Field, col: Color3 }

type FloorMesh = { field: Field, col: Color3, mat: Enum.Material, lines: { FloorLine } }

type Pit = { part: BasePart, at: number, size: number? }

type Chunk = {
	part: BasePart,
	pos: Vector3,
	vel: Vector3,
	ang: Vector3,
	rot: Vector3,
	rest: number,
	at: number,
	life: number,
	done: boolean,
}

type Crater = {
	model: Model,
	base: CFrame,
	tail: Vector3?, -- far end of a trail, a crater has none
	radius: number, -- half the width for a trail
	sc: number,
	ridge: number,
	rough: number, -- how far plates leave the shape of the bowl, 1 on flat ground
	crackSpeed: number,
	runSec: number, -- time the break needs to cover its whole area
	opts: Options,
	bornAt: number,
	endAt: number,
	style: Style,
	styles: { [any]: Style }, -- one per floor part or Terrain material below the break
	strokes: { Stroke },
	params: RaycastParams,
	waiting: { Cell }, -- plates that still have to be built, inner ones first
	plates: { Plate },
	strips: { Strip },
	chunks: { Chunk },
	pits: { Pit },
	crackState: string,
}

local rng = Random.new()

local MAX_ACTIVE = 6
local MAX_ACTIVE_LOW = 3
local SPREAD_SEC = 0.11 -- time the break needs to run from the middle to the rim
local RISE_SEC = 0.15
local SINK_SEC = 0.9
local CRACK_RUN_SEC = 0.24
local GRAVITY = 46
-- A whole crater at once costs a frame, the break runs outward anyway
local BUILD_BUDGET_SEC = 0.003
local PIT_COLOR = Color3.fromRGB(9, 8, 8)
local SOIL = Color3.fromRGB(84, 66, 50)
-- The color of a textured mesh says nothing about its picture, worn road grey fits most of them
local TEXTURED_MESH_COLOR = Color3.fromRGB(92, 91, 90)
-- A Part shows a built-in material darker than Terrain does. Measured in Studio, per channel.
-- A custom MaterialVariant looks the same on both and needs none of this.
local TERRAIN_GAIN = {
	[Enum.Material.Asphalt] = Vector3.new(1.51, 1.54, 1.44),
	[Enum.Material.Concrete] = Vector3.new(1.14, 1.35, 1.79),
	[Enum.Material.Grass] = Vector3.new(1.23, 1.15, 1.14),
	[Enum.Material.LeafyGrass] = Vector3.new(1.31, 1.26, 1.02),
	[Enum.Material.Ground] = Vector3.new(1.37, 1.34, 1.18),
	[Enum.Material.Mud] = Vector3.new(1.82, 1.83, 1.66),
	[Enum.Material.Sand] = Vector3.new(1.14, 1.15, 1.09),
	[Enum.Material.Slate] = Vector3.new(1.59, 1.02, 1.1),
	[Enum.Material.Sandstone] = Vector3.new(1.23, 1.17, 1.07),
	[Enum.Material.WoodPlanks] = Vector3.new(1.14, 1.18, 1.08),
	[Enum.Material.Snow] = Vector3.new(1.1, 1.12, 1.15),
	[Enum.Material.Salt] = Vector3.new(1.13, 1.19, 1.23),
}
local EARTH = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Mud] = true,
}
-- The tollway meshes share one picture with a flat field per material. Spread this wide its grain is as coarse as on the road.
local FIELD_TILE = 520
local WHITE_FIELD, YELLOW_FIELD = { 1, 3 }, { 2, 3 }
local WHITE_PAINT, YELLOW_PAINT = Color3.fromRGB(221, 220, 212), Color3.fromRGB(236, 176, 20)

local function tollwayLines(): { FloorLine }
	local lines: { FloorLine } = {}
	for _, sgn in { -1, 1 } do
		table.insert(lines, { x = sgn * 0.4216, z = 0, wide = 0.0125, long = 1, field = YELLOW_FIELD, col = YELLOW_PAINT })
		for _, z in { -0.375, -0.125, 0.125, 0.375 } do
			table.insert(lines, { x = sgn * 0.1429, z = z, wide = 0.0107, long = 0.1313, field = WHITE_FIELD, col = WHITE_PAINT })
		end
	end
	return lines
end

-- Nothing at runtime can read a mesh texture, so floor meshes are listed here with what is painted on them.
local CONCRETE_MESH: FloorMesh = { field = { 3, 3 }, col = Color3.fromRGB(122, 122, 118), mat = Enum.Material.Concrete, lines = {} }
local FLOOR_MESHES: { [string]: FloorMesh } = {
	TollwayDeck_Straight32 = { field = { 0, 3 }, col = Color3.fromRGB(70, 70, 72), mat = Enum.Material.Asphalt, lines = tollwayLines() },
	TollwayTollGate_GTO = CONCRETE_MESH,
	TollwayPedestrianJPO_Bridge = CONCRETE_MESH,
}
local IGNORED_FOLDERS = { 'WeaponVFX', 'CombatTestArena', 'SurvivalMonsters', 'MonsterComponentDrops', 'MonsterTelegraphFx', 'BehemothFx' }

-- { plates in the ring, ring radius as a share of the crater }
local RINGS = { { 6, 0.16 }, { 10, 0.44 }, { 13, 0.8 } }
local RINGS_LOW = { { 5, 0.3 }, { 10, 0.78 } }
local RIDGE_AT = 0.64 -- where the bowl is highest, as a share of the radius

local craters: { Crater } = {}
local stepConn: RBXScriptConnection? = nil

local function rand(a: number, b: number): number
	return rng:NextNumber(a, b)
end

-- ===== Ground =====

function GroundFracture.rayParams(): RaycastParams
	local excludes: { Instance } = {}
	for _, name in IGNORED_FOLDERS do
		local found = workspace:FindFirstChild(name)
		if found then table.insert(excludes, found) end
	end
	for _, plr in Players:GetPlayers() do
		if plr.Character then table.insert(excludes, plr.Character) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	return params
end

-- The collider of a large mesh is cut into pieces. At a seam a ray slips through or catches a side wall,
-- a small step aside finds the floor again.
local SEAM_STEPS = { Vector3.zero, Vector3.new(0.45, 0, 0.2), Vector3.new(-0.25, 0, 0.45), Vector3.new(-0.3, 0, -0.4) }

function GroundFracture.castFloor(at: Vector3, up: Vector3, above: number, below: number, params: RaycastParams): RaycastResult?
	local first: RaycastResult? = nil
	for _, aside in SEAM_STEPS do
		local hit = workspace:Raycast(at + aside + up * above, -up * (above + below), params)
		if hit and hit.Normal:Dot(up) > 0.5 then return hit end
		first = first or hit
	end
	return first
end

local function floorMeshOf(inst: Instance?): FloorMesh?
	if not inst or not inst:IsA('MeshPart') or inst.TextureID == '' then return nil end
	return FLOOR_MESHES[inst.Name] or (inst.Parent and FLOOR_MESHES[inst.Parent.Name])
end

local function fieldPicture(image: string, f: Field): Picture
	local cell = FIELD_TILE / 4
	return { image = image, tint = Color3.new(1, 1, 1), tileU = FIELD_TILE, tileV = FIELD_TILE, alpha = 0, u = (f[1] + 0.4) * cell, v = (f[2] + 0.4) * cell }
end

-- Terrain is a BasePart too, but its Material and Color say nothing about the voxel that was hit.
function GroundFracture.styleOf(inst: Instance?, mat: Enum.Material?, col: Color3?): Style
	local style: Style = {
		mat = mat or Enum.Material.Slate,
		col = col or Color3.fromRGB(110, 110, 114),
		bodyMat = Enum.Material.Slate,
		bodyCol = SOIL,
		sideCol = PIT_COLOR,
		variant = '',
		reflectance = 0,
		pictures = {},
	}
	local mesh = floorMeshOf(inst)
	if mesh then
		style.mat, style.col = mesh.mat, mesh.col
		table.insert(style.pictures, fieldPicture((inst :: MeshPart).TextureID, mesh.field))
	elseif inst and inst:IsA('Terrain') then
		local ok, terrainColor = pcall(function(): Color3
			return inst:GetMaterialColor(style.mat)
		end)
		if ok then
			local overrideOk, override = pcall(function(): string
				return MaterialService:GetBaseMaterialOverride(style.mat)
			end)
			-- Without an override Roblox answers with the name of the material itself
			local custom = overrideOk and override ~= '' and override ~= style.mat.Name
			local gain = if custom then Vector3.one else TERRAIN_GAIN[style.mat] or Vector3.one
			style.col = Color3.new(math.min(1, terrainColor.R * gain.X), math.min(1, terrainColor.G * gain.Y), math.min(1, terrainColor.B * gain.Z))
		end
	elseif inst and inst:IsA('BasePart') then
		style.mat = inst.Material
		style.variant = inst.MaterialVariant
		style.reflectance = inst.Reflectance
		local textured = inst:IsA('MeshPart') and (inst.TextureID ~= '' or inst:FindFirstChildOfClass('SurfaceAppearance') ~= nil)
		style.col = if textured then TEXTURED_MESH_COLOR else inst.Color
		for _, t in Primitives.gatherGroundTextures(inst) :: { Texture } do
			table.insert(style.pictures, { image = t.Texture, tint = t.Color3, tileU = t.StudsPerTileU, tileV = t.StudsPerTileV, alpha = t.Transparency })
		end
	end
	if style.mat == Enum.Material.Neon or style.mat == Enum.Material.ForceField or style.mat == Enum.Material.Glass then
		style.mat = Enum.Material.Slate
	end
	if EARTH[style.mat] then
		style.bodyMat = Enum.Material.Ground
	else
		style.bodyCol = style.col
	end
	style.bodyCol = style.bodyCol:Lerp(Color3.new(0, 0, 0), 0.62)
	style.sideCol = style.bodyCol:Lerp(PIT_COLOR, 0.8)
	return style
end

local function newPicture(pic: Picture, face: Enum.NormalId): Texture
	local t = Instance.new('Texture')
	t.Texture = pic.image
	t.Color3 = pic.tint
	t.StudsPerTileU, t.StudsPerTileV = pic.tileU, pic.tileV
	t.Transparency = pic.alpha
	t.OffsetStudsU, t.OffsetStudsV = pic.u or rand(0, pic.tileU), pic.v or rand(0, pic.tileV)
	t.Face = face
	return t
end

-- Gives the top of a box the look of the floor, for effects that lift pieces of it.
function GroundFracture.dressTop(part: BasePart, style: Style)
	part.Material = style.mat
	part.Color = style.col
	part.MaterialVariant = style.variant
	part.Reflectance = style.reflectance
	for _, child in part:GetChildren() do
		if child:IsA('Texture') then child:Destroy() end
	end
	for _, pic in style.pictures do
		newPicture(pic, Enum.NormalId.Top).Parent = part
	end
end

-- ===== Shapes =====

-- Cuts the polygon and keeps the side where p dot n is at most d.
local function clip(poly: { Vector2 }, n: Vector2, d: number): { Vector2 }
	local out: { Vector2 } = {}
	local count = #poly
	for i = 1, count do
		local a, b = poly[i], poly[i % count + 1]
		local da, db = a:Dot(n) - d, b:Dot(n) - d
		if da <= 0 then table.insert(out, a) end
		if (da < 0 and db > 0) or (da > 0 and db < 0) then
			table.insert(out, a:Lerp(b, da / (da - db)))
		end
	end
	return out
end

-- Voronoi cell of each of the first `real` sites, box is half the size of the sheet they are cut from.
local function cellsOf(sites: { Vector2 }, real: number, box: number, minEdge: number): { { Vector2 } }
	local cells = {}
	for s = 1, real do
		local site = sites[s]
		local poly = { Vector2.new(-box, -box), Vector2.new(box, -box), Vector2.new(box, box), Vector2.new(-box, box) }
		for o, other in sites do
			if o == s then continue end
			local n = (other - site).Unit
			poly = clip(poly, n, ((other + site) / 2):Dot(n))
			if #poly < 3 then break end
		end
		local clean: { Vector2 } = {}
		for i, p in poly do
			if (p - poly[i % #poly + 1]).Magnitude > minEdge then table.insert(clean, p) end
		end
		if #clean >= 3 then table.insert(cells, clean) end
	end
	return cells
end

local function buildCells(radius: number, sc: number, low: boolean): { { Vector2 } }
	local sites: { Vector2 } = {}
	local function isFree(p: Vector2): boolean
		for _, other in sites do
			if (other - p).Magnitude < radius * 0.15 then return false end
		end
		return true
	end
	for _, ring in if low then RINGS_LOW else RINGS do
		local count, frac = ring[1], ring[2]
		local phase = rand(0, math.pi * 2)
		for i = 1, count do
			local a = phase + (i + rand(-0.46, 0.46)) / count * math.pi * 2
			local site = Vector2.new(math.cos(a), math.sin(a)) * radius * (frac + rand(-0.12, 0.12))
			-- A site less makes its neighbors larger, equal plates look like a honeycomb
			if isFree(site) then table.insert(sites, site) end
		end
	end
	local real = #sites
	-- Sites outside the crater only shape the rim, they get no plate
	local ghosts = if low then 10 else 14
	for i = 1, ghosts do
		local a = (i + rand(-0.3, 0.3)) / ghosts * math.pi * 2
		table.insert(sites, Vector2.new(math.cos(a), math.sin(a)) * radius * rand(1.1, 1.36))
	end

	return cellsOf(sites, real, radius * 2, 0.28 * sc)
end

local function newPart(class: string, size: Vector3, col: Color3, mat: Enum.Material): BasePart
	local part = Instance.new(class :: any) :: BasePart
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = col
	part.Material = mat
	return part
end

-- Flat triangle with thickness, made of two wedges whose X axis points up or down.
-- depth: how far its top lies below the plate
local function addTriangle(plate: Plate, style: Style, a: Vector3, b: Vector3, c: Vector3, depth: number, thick: number, isTop: boolean, shade: number, shadows: boolean)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-3 then return end

	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local sink = Vector3.new(0, -(depth + thick * 0.5), 0)
	local col = (if isTop then style.col else style.sideCol):Lerp(Color3.new(0, 0, 0), shade)
	local mat = if isTop then style.mat else style.bodyMat

	local function half(length: number, mid: Vector3, r: Vector3, bk: Vector3)
		if length < 0.02 then return end
		local part = newPart('WedgePart', Vector3.new(thick, height, length), col, mat)
		local cf = CFrame.fromMatrix(mid + sink, r, up, bk)
		if isTop then
			part.CastShadow = shadows
			part.Reflectance = style.reflectance
			if style.variant ~= '' then part.MaterialVariant = style.variant end
			for _, pic in style.pictures do
				local t = newPicture(pic, if r.Y > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
				t.Color3 = pic.tint:Lerp(Color3.new(0, 0, 0), shade)
				t.Parent = part
				table.insert(plate.textures, t)
			end
		end
		table.insert(plate.parts, part)
		table.insert(plate.offsets, cf)
	end
	half(math.abs(ab:Dot(back)), (a + b) / 2, right, back)
	half(math.abs(ac:Dot(back)), (a + c) / 2, -right, -back)
end

local function addSheet(plate: Plate, style: Style, corners: { Vector3 }, depth: number, thick: number, isTop: boolean, shade: number, shadows: boolean)
	for i = 2, #corners - 1 do
		addTriangle(plate, style, corners[1], corners[i], corners[i + 1], depth, thick, isTop, shade, shadows)
	end
end

local function pose(plate: Plate, y: number, tilt: number, roll: number)
	local cf = plate.slot * CFrame.new(0, y, 0) * CFrame.Angles(-tilt, 0, roll)
	local cfs = table.create(#plate.parts) :: { CFrame }
	for i, offset in plate.offsets do
		cfs[i] = cf * offset
	end
	workspace:BulkMoveTo(plate.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function fade(plate: Plate, alpha: number)
	for _, part in plate.parts do
		part.Transparency = alpha
	end
	for _, t in plate.textures do
		t.Transparency = math.max(t.Transparency, alpha)
	end
end

-- Height of the broken floor. The floor itself cannot sink, so a low ridge around the middle makes the bowl
-- and its outer side runs back into the floor without a step.
local function bowlHeight(ridge: number, span: number, r: number): number
	local middle = ridge * 0.16 + 0.12 -- stays above the glowing floor below
	local x = math.abs(r) / span
	if x < RIDGE_AT then
		local u = math.clamp((x - 0.06) / (RIDGE_AT - 0.06), 0, 1)
		return middle + (ridge - middle) * u * u * (3 - 2 * u)
	end
	local u = math.clamp((x - RIDGE_AT) / (1.02 - RIDGE_AT), 0, 1)
	return ridge * (1 - u) + 0.07 * u
end

-- Height of the ground over the base plane. limit: how far it may be away, hills need more than streets.
-- Props count only when they are nearly level with the floor, so no plate lands on a car.
local function dropAt(base: CFrame, x: number, z: number, limit: number, params: RaycastParams): (number?, Vector3, RaycastResult?)
	local up = base.UpVector
	local flat = base * Vector3.new(x, 0, z)
	local hit = GroundFracture.castFloor(flat, up, limit + 0.5, limit + 0.5, params)
	if not hit then return nil, up end
	local drop = (hit.Position - flat):Dot(up)
	if math.abs(drop) > limit or (math.abs(drop) > 1.3 and not hit.Instance:IsA('Terrain')) then return nil, up end
	return drop, hit.Normal, hit
end

local function addStrokes(crater: Crater, floor: BasePart, mesh: FloorMesh)
	local toBase = crater.base:ToObjectSpace(floor.CFrame)
	local along, across = toBase.ZVector, toBase.XVector
	local flatAlong, flatAcross = Vector2.new(along.X, along.Z), Vector2.new(across.X, across.Z)
	if flatAlong.Magnitude < 0.5 or flatAcross.Magnitude < 0.5 then return end
	local image = (floor :: MeshPart).TextureID
	for _, line in mesh.lines do
		local mid = toBase * Vector3.new(line.x * floor.Size.X, 0, line.z * floor.Size.Z)
		local paint = table.clone(crater.style)
		paint.mat, paint.col, paint.variant, paint.reflectance = mesh.mat, line.col, '', 0
		paint.pictures = { fieldPicture(image, line.field) }
		table.insert(crater.strokes, {
			mid = Vector2.new(mid.X, mid.Z),
			along = flatAlong.Unit,
			long = line.long * floor.Size.Z * 0.5,
			wide = line.wide * floor.Size.X * 0.5,
			style = paint,
		})
	end
end

-- A break can cross a road, a kerb and grass, each plate takes the look of what lies below it.
local function styleBelow(crater: Crater, hit: RaycastResult): Style
	local key: any = if hit.Instance:IsA('Terrain') then hit.Material else hit.Instance
	local known = crater.styles[key]
	if known then return known end
	local style = GroundFracture.styleOf(hit.Instance, hit.Material, nil)
	crater.styles[key] = style
	local mesh = floorMeshOf(hit.Instance)
	if mesh then addStrokes(crater, hit.Instance :: BasePart, mesh) end
	return style
end

-- Each plate lies on the ground below it, so its height and slope come from five points.
local function groundCell(crater: Crater, corners: { Vector2 }, limit: number): (Vector2, number?, Vector3, number, Style)
	local base, params = crater.base, crater.params
	local mid, size = Vector2.zero, 0
	for _, p in corners do
		mid += p / #corners
	end
	for _, p in corners do
		size += (p - mid).Magnitude / #corners
	end
	local center, normal, below = dropAt(base, mid.X, mid.Y, limit, params)
	if not center or not below then return mid, nil, normal, size, crater.style end
	local style = styleBelow(crater, below)
	local r = size * 0.7
	-- The lines of every floor part below the plate count, not only of the one in its middle
	local function sample(x: number, z: number): number?
		local drop, _, hit = dropAt(base, x, z, limit, params)
		if hit then styleBelow(crater, hit) end
		return drop
	end
	local east, west = sample(mid.X + r, mid.Y), sample(mid.X - r, mid.Y)
	local south, north = sample(mid.X, mid.Y + r), sample(mid.X, mid.Y - r)
	if east and west and south and north then
		normal = base:VectorToWorldSpace(Vector3.new((west - east) / (2 * r), 1, (north - south) / (2 * r)).Unit)
		center = math.max(center, (east + west + south + north) / 4)
	end
	return mid, if normal:Dot(base.UpVector) < 0.55 then nil else center, normal, size, style
end

-- The base frame turned the short way until it stands on the normal.
local function turnTo(base: CFrame, normal: Vector3): CFrame
	local axis = base.UpVector:Cross(normal)
	if axis.Magnitude < 1e-3 then return base.Rotation end
	return CFrame.fromAxisAngle(axis.Unit, math.asin(math.min(1, axis.Magnitude))) * base.Rotation
end

-- Average slope around a point. One bump under the impact must not tip the whole crater.
function GroundFracture.slopeAt(pos: Vector3, normal: Vector3, radius: number, params: RaycastParams): Vector3
	local points: { Vector3 } = {}
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local at = pos + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 0.6
		local hit = workspace:Raycast(at + Vector3.new(0, radius * 0.5, 0), Vector3.new(0, -radius, 0), params)
		if hit and hit.Instance:IsA('Terrain') then table.insert(points, hit.Position) end
	end
	if #points < 8 then return normal end
	local sum = Vector3.zero
	for i, p in points do
		sum += (points[i % 8 + 1] - pos):Cross(p - pos)
	end
	return if sum.Magnitude > 0.01 and sum.Y > 0 then sum.Unit else normal
end

-- Pulls the edges in. Some open to one side like a wedge, equal gaps would look like tiles.
local function openGaps(corners: { Vector2 }, mid: Vector2, thin: number, wide: number, chance: number): { Vector2 }
	local cut = corners
	local count = #corners
	for i = 1, count do
		local a, b = corners[i], corners[i % count + 1]
		local along = (b - a).Unit
		local outward = Vector2.new(along.Y, -along.X)
		if outward:Dot(mid - a) > 0 then outward = -outward end
		local atA, atB = thin, thin
		if rng:NextNumber() < chance then
			local open = wide * rand(0.35, 1)
			if rng:NextNumber() < 0.5 then
				atA = open
			else
				atB = open
			end
		end
		local p, q = a - outward * atA, b - outward * atB
		local edge = (q - p).Unit
		local n = Vector2.new(edge.Y, -edge.X)
		if n:Dot(outward) < 0 then n = -n end
		local smaller = clip(cut, n, p:Dot(n))
		if #smaller < 3 then return cut end
		cut = smaller
	end
	return cut
end

-- Part of a painted line that lies on this plate.
local function strokeOn(corners: { Vector2 }, mid: Vector2, size: number, s: Stroke): { Vector2 }
	local across = Vector2.new(-s.along.Y, s.along.X)
	local rel = mid - s.mid
	if math.abs(rel:Dot(across)) > size * 2 + s.wide or math.abs(rel:Dot(s.along)) > size * 2 + s.long then return {} end
	local x, z = s.mid:Dot(across), s.mid:Dot(s.along)
	local poly = clip(clip(corners, across, x + s.wide), -across, s.wide - x)
	return clip(clip(poly, s.along, z + s.long), -s.along, s.long - z)
end

local function buildPlate(crater: Crater, cell: Cell)
	local base, radius, sc, opts, style = crater.base, crater.radius, crater.sc, crater.opts, cell.style
	local mid, drop, out, reach, span = cell.mid, cell.drop, cell.out, cell.reach, cell.span

	local share = math.clamp(reach / span, 0, 1)

	-- Corners in the frame of the plate: Z points away from the middle of the crater
	local side = Vector2.new(out.Y, -out.X)
	local rough = crater.rough
	local chance = if crater.tail or share > 0.8 then 0.2 else 0.42
	local cut = openGaps(cell.corners, mid, radius * 0.005, math.min(radius * (if crater.tail then 0.05 else 0.075), cell.size * 0.3), chance)
	local function onPlate(flat: { Vector2 }): { Vector3 }
		local placed: { Vector3 } = {}
		for i, p in flat do
			placed[i] = Vector3.new((p - mid):Dot(side), 0, (p - mid):Dot(out))
		end
		return placed
	end
	local corners = onPlate(cut)
	local inner, outer = 0.01, 0.01
	for _, p in corners do
		inner, outer = math.max(inner, -p.Z), math.max(outer, p.Z)
	end

	-- Follows the bowl, then a small error per plate opens the dark steps between neighbors
	local ridge = crater.ridge * math.min(1, span / radius)
	local hIn, hOut = bowlHeight(ridge, span, reach - inner), bowlHeight(ridge, span, reach + outer)
	-- A few plates of the rim stand up and show their dark outer side
	if share > 0.6 and rng:NextNumber() < 0.24 * rough then hOut += radius * rand(0.03, 0.06) end
	local tilt = math.atan2(hOut - hIn, inner + outer) + math.rad(rand(-2, 3)) * rough
	local roll = math.rad(rand(-2.2, 2.2)) * rough
	if rng:NextNumber() < 0.34 * rough then
		tilt += math.rad(rand(3, 7)) * (if rng:NextNumber() < 0.7 then 1 else -1)
		roll += math.rad(rand(-5, 5))
	end
	local lift = (hIn * outer + hOut * inner) / (inner + outer) + rand(-0.014, 0.018) * radius * rough
	-- No corner may dip into the floor: the glow below and the painted lines would flicker through the plate
	local lowest = math.huge
	for _, p in corners do
		lowest = math.min(lowest, p.X * math.sin(roll) * math.cos(tilt) + p.Z * math.sin(tilt))
	end
	lift = math.max(lift, 0.1 - lowest)
	local yaw = math.rad(rand(-2, 2))
	local plate: Plate = {
		parts = {},
		offsets = {},
		textures = {},
		slot = CFrame.new(base * Vector3.new(mid.X, drop, mid.Y)) * turnTo(base, cell.normal) * CFrame.Angles(0, math.atan2(out.X, out.Y) + yaw, 0),
		lift = lift,
		tilt = tilt,
		roll = roll,
		startAt = crater.bornAt + 0.03 + cell.delay + rand(0, 0.025),
		sinkAt = crater.bornAt + opts.hold + cell.delay + (1 - share) * 0.35 + rand(0, 0.2),
		settled = false,
		done = false,
	}

	local shade = rand(0, 0.07)
	local crust = 0.07 * sc
	-- Deep enough to reach the floor below the highest corner
	local body = lift + (math.abs(math.sin(tilt)) + math.abs(math.sin(roll))) * math.max(inner, outer) + 0.25 * sc
	addSheet(plate, style, corners, 0, crust, true, shade, opts.shadows)
	addSheet(plate, style, corners, crust, body, false, 0, false)
	for _, stroke in crater.strokes do
		local painted = strokeOn(cut, mid, cell.size, stroke)
		if #painted >= 3 then addSheet(plate, stroke.style, onPlate(painted), -0.03, 0.05, true, shade, false) end
	end
	pose(plate, -0.45 * sc, 0, 0)
	for _, part in plate.parts do
		part.Parent = crater.model
	end
	table.insert(crater.plates, plate)
end

-- Returns the function that lays one zigzag crack on the floor: start, distance from the impact, heading, length, width, steps.
local function crackLayer(crater: Crater)
	local params = crater.params
	local base = crater.base
	local up = base.UpVector
	local holder = newPart('Part', Vector3.one * 0.05, Color3.new(), Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.CFrame = base
	holder.Parent = crater.model

	-- height: ground level at the node before, so a crack can climb a hill step by step
	local function node(x: number, z: number, height: number, d: number, w: number): Node?
		local flat = base * Vector3.new(x, 0, z)
		local hit = GroundFracture.castFloor(flat + up * height, up, 2.5, 2.5, params)
		if not hit then return nil end
		return { pos = Vector3.new(x, (hit.Position - flat):Dot(up) + 0.08, z), d = d, w = w }
	end

	local function startHeight(x: number, z: number): number
		return dropAt(base, x, z, math.max(2.2, crater.radius * 0.45), params) or 0
	end

	local function lay(nodes: { Node }, at: number)
		local atts: { Attachment } = {}
		for i, n in nodes do
			local prev, nxt = nodes[i - 1] or n, nodes[i + 1] or n
			local along = nxt.pos - prev.pos
			if along.Magnitude < 0.01 then return end
			local tangent = along.Unit
			local att = Instance.new('Attachment')
			att.CFrame = CFrame.fromMatrix(n.pos, tangent, Vector3.yAxis:Cross(tangent).Unit)
			att.Parent = holder
			atts[i] = att
		end
		for i = 1, #nodes - 1 do
			local beam = Instance.new('Beam')
			beam.Attachment0, beam.Attachment1 = atts[i], atts[i + 1]
			beam.FaceCamera = false
			beam.Segments = 1
			beam.Width0, beam.Width1 = 0, 0
			beam.Transparency = NumberSequence.new(0)
			beam.Parent = holder
			table.insert(crater.strips, { beam = beam, a = nodes[i], b = nodes[i + 1], at = at })
		end
	end

	return function(x: number, z: number, d: number, heading: number, length: number, width: number, steps: number, at: number): { Node }
		-- Short pieces bend with the ground
		steps = math.max(steps, math.ceil(length / 2.4))
		local nodes: { Node } = {}
		local first = node(x, z, startHeight(x, z), d, width)
		if not first then return nodes end
		nodes[1] = first
		local flip = if rng:NextNumber() < 0.5 then 1 else -1
		for k = 1, steps do
			local len = length / steps * rand(0.65, 1.35)
			flip = -flip
			local h = heading + flip * rand(0.12, 0.62)
			x += math.cos(h) * len
			z += math.sin(h) * len
			d += len
			local n = node(x, z, nodes[k].pos.Y, d, width * (1 - k / steps) ^ 0.8)
			if not n then break end
			nodes[k + 1] = n
		end
		lay(nodes, at)
		return nodes
	end
end

-- Zigzag cracks that leave the crater and run out over the floor.
local function buildCracks(crater: Crater)
	local radius, sc, low = crater.radius, crater.sc, crater.opts.low
	local run = crackLayer(crater)
	local count = if low then 6 else 11
	for i = 1, count do
		local a = (i + rand(-0.3, 0.3)) / count * math.pi * 2
		local r = radius * rand(0.82, 0.94)
		local width = rand(0.24, 0.52) * sc
		local nodes = run(math.cos(a) * r, math.sin(a) * r, 0, a, radius * rand(0.5, 1.25), width, 5, 0)
		if low then continue end
		local turn = if rng:NextNumber() < 0.5 then 1 else -1
		for _, k in { 2, 3, 5 } do
			local from = nodes[k]
			if from and rng:NextNumber() < 0.7 then
				-- Wide turns reach for the next crack, so the floor around the crater looks like broken plates too
				turn = -turn
				run(from.pos.X, from.pos.Z, from.d, a + turn * rand(0.8, 1.5), radius * rand(0.22, 0.55), from.w * 0.75, 3, 0)
			end
		end
	end
end

local function addChunk(crater: Crater, i: number, pos: Vector3, vel: Vector3, rise: number, at: number)
	local sc, style, base = crater.sc, crater.style, crater.base
	-- Lands on the ground where it comes down, not on the plane of the crater
	local land = base:PointToObjectSpace(pos + vel * (2 * rise / GRAVITY))
	local ground = dropAt(base, land.X, land.Z, math.max(2.2, crater.radius * 0.45), crater.params) or 0
	local s = (if i % 4 == 1 then rand(0.9, 1.6) else rand(0.28, 0.7)) * math.clamp(sc, 0.6, 1.5)
	local isTop = rng:NextNumber() < 0.45
	local part = newPart(
		if i % 5 == 0 then 'WedgePart' else 'Part',
		Vector3.new(s, s * rand(0.55, 1), s * rand(0.7, 1.25)),
		(if isTop then style.col else style.bodyCol):Lerp(Color3.new(0, 0, 0), rand(0.05, 0.35)),
		if isTop then style.mat else style.bodyMat
	)
	part.CFrame = CFrame.new(pos)
	if at <= 0 then part.Parent = crater.model end
	table.insert(crater.chunks, {
		part = part,
		pos = pos,
		vel = vel + base.UpVector * rise,
		ang = Vector3.new(rand(0, 6), rand(0, 6), rand(0, 6)),
		rot = Vector3.new(rand(-5, 5), rand(-5, 5), rand(-5, 5)),
		rest = ground + s * 0.3,
		at = at,
		life = 2 * rise / GRAVITY + rand(0.5, 1.1),
		done = false,
	})
end

local function buildDebris(crater: Crater)
	local base, radius = crater.base, crater.radius
	local force = math.clamp(math.sqrt(crater.sc), 0.75, 1.35)
	for i = 1, crater.opts.debris do
		local a = rand(0, math.pi * 2)
		local radial = base:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)))
		local rise = (if i % 4 == 1 then rand(24, 40) else rand(26, 52)) * force
		local pos = base.Position + radial * radius * rand(0.05, 0.6) + base.UpVector * 0.4
		addChunk(crater, i, pos, radial * rand(3, 15) * force, rise, 0)
	end
end

-- ===== Motion =====

local function stepPlates(crater: Crater, now: number)
	for _, p in crater.plates do
		if p.done or now < p.startAt then continue end
		local t = now - p.startAt
		if now >= p.sinkAt then
			local u = math.min(1, (now - p.sinkAt) / SINK_SEC)
			local e = u * u * (3 - 2 * u)
			pose(p, p.lift - (p.lift + 0.9 * crater.sc) * e, p.tilt * (1 - 0.8 * e), p.roll * (1 - e))
			if u > 0.5 then fade(p, (u - 0.5) * 2) end
			p.done = u >= 1
		elseif t < RISE_SEC then
			-- Overshoots a little, like a slab that is kicked up and drops back
			local u = t / RISE_SEC - 1
			local e = 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2
			local low = -0.45 * crater.sc
			pose(p, low + (p.lift - low) * e, p.tilt * e, p.roll * e)
		elseif not p.settled then
			local after = t - RISE_SEC
			p.settled = after > 0.45
			local wobble = if p.settled then 0 else math.sin(after * 36) * math.exp(-after * 10) * 0.05
			pose(p, p.lift, p.tilt + wobble, p.roll)
		end
	end
end

local function stepCracks(crater: Crater, t: number)
	if crater.crackState == 'gone' or crater.crackState == 'none' then return end
	local opts = crater.opts
	local fadeAt = opts.hold + 0.3
	if crater.crackState == 'run' then
		local coolest = 1
		for _, s in crater.strips do
			local front = crater.crackSpeed * math.max(0, t - 0.05 - s.at)
			local cool = math.clamp((t - 0.1 - s.at) / opts.glowSec, 0, 1)
			local color = ColorSequence.new(opts.core:Lerp(opts.hot, math.min(1, cool * 2)):Lerp(PIT_COLOR, cool))
			coolest = math.min(coolest, cool)
			s.beam.Width0 = s.a.w * math.clamp((front - s.a.d) / 2, 0, 1)
			s.beam.Width1 = s.b.w * math.clamp((front - s.b.d) / 2, 0, 1)
			s.beam.Color = color
			-- Black only shows without light emission
			s.beam.LightEmission = 1 - cool
			s.beam.LightInfluence = cool
			s.beam.Brightness = 1 + 4 * (1 - cool)
		end
		if t > 0.05 + crater.runSec + CRACK_RUN_SEC and coolest >= 1 then crater.crackState = 'still' end
	elseif t > fadeAt then
		local u = math.min(1, (t - fadeAt) / SINK_SEC)
		local alpha = NumberSequence.new(u)
		for _, s in crater.strips do
			s.beam.Transparency = alpha
		end
		if u >= 1 then crater.crackState = 'gone' end
	end
end

local function stepPit(crater: Crater, t: number)
	local opts = crater.opts
	local gone = (t - opts.hold - 0.2) / SINK_SEC
	for _, pit in crater.pits do
		local since = t - 0.06 - pit.at
		if since < 0 then continue end
		if not pit.part.Parent then pit.part.Parent = crater.model end
		-- Stays behind the front of the plates, so it only shows through the gaps
		if pit.size and pit.part.Size.Y < pit.size then
			local size = pit.size * math.clamp(since / (SPREAD_SEC + 0.05), 0.02, 1)
			pit.part.Size = Vector3.new(0.08, size, size)
		end
		if since < opts.glowSec + 0.2 then
			pit.part.Color = opts.hot:Lerp(PIT_COLOR, math.clamp(since / opts.glowSec, 0, 1) ^ 0.8)
		end
		if gone > 0 then pit.part.Transparency = math.min(1, gone) end
	end
end

local function stepChunks(crater: Crater, t: number, dt: number)
	local up = crater.base.UpVector
	for _, ch in crater.chunks do
		if ch.done or t < ch.at then continue end
		if not ch.part.Parent then ch.part.Parent = crater.model end
		if t - ch.at >= ch.life then
			ch.done = true
			ch.part:Destroy()
			continue
		end
		ch.vel -= Vector3.new(0, GRAVITY * dt, 0)
		ch.pos += ch.vel * dt
		local height = (ch.pos - crater.base.Position):Dot(up)
		local into = ch.vel:Dot(up)
		if height < ch.rest and into < 0 then
			ch.pos += up * (ch.rest - height)
			ch.vel = (ch.vel - up * into) * 0.5 - up * into * 0.28
			ch.rot *= 0.55
		end
		ch.ang += ch.rot * dt
		ch.part.CFrame = CFrame.new(ch.pos) * CFrame.Angles(ch.ang.X, ch.ang.Y, ch.ang.Z)
		local left = ch.life - (t - ch.at)
		if left < 0.4 then ch.part.Transparency = 1 - left / 0.4 end
	end
end

local function buildWaiting(crater: Crater)
	local began = os.clock()
	local ahead = began - crater.bornAt + 0.12
	while #crater.waiting > 0 and crater.waiting[1].delay < ahead and os.clock() - began < BUILD_BUDGET_SEC do
		buildPlate(crater, table.remove(crater.waiting, 1) :: Cell)
	end
end

local function step(dt: number)
	local now = os.clock()
	for i = #craters, 1, -1 do
		local crater = craters[i]
		if now >= crater.endAt or not crater.model.Parent then
			crater.model:Destroy()
			table.remove(craters, i)
			continue
		end
		local t = now - crater.bornAt
		if #crater.waiting > 0 then
			buildWaiting(crater)
		elseif crater.crackState == 'none' then
			buildCracks(crater)
			crater.crackState = 'run'
		end
		stepPlates(crater, now)
		stepCracks(crater, t)
		stepPit(crater, t)
		stepChunks(crater, t, dt)
	end
	if #craters == 0 and stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
end

-- Shortest way from a point to the middle line of a break.
local function gapTo(crater: Crater, point: Vector3): number
	local from = crater.base.Position
	if not crater.tail then return (point - from).Magnitude end
	local along = crater.tail - from
	local u = math.clamp((point - from):Dot(along) / along:Dot(along), 0, 1)
	return (point - (from + along * u)).Magnitude
end

local function newCrater(base: CFrame, tail: Vector3?, radius: number, sc: number, ridge: number, runSec: number, style: Style, params: RaycastParams, opts: Options): Crater
	local now = os.clock()
	-- A second slam on the same spot breaks the old plates, two layers of them would pile up
	for _, other in craters do
		if opts.group ~= nil and other.opts.group == opts.group then continue end
		local between = gapTo(other, base.Position)
		if tail then
			between = math.min(between, gapTo(other, tail), gapTo(other, base.Position:Lerp(tail, 0.5)))
		end
		if between < (other.radius + radius) * 0.8 then
			other.endAt = math.min(other.endAt, now + 0.07)
		end
	end
	local limit = if opts.low then MAX_ACTIVE_LOW else MAX_ACTIVE
	while #craters >= limit do
		craters[1].model:Destroy()
		table.remove(craters, 1)
	end

	local model = Instance.new('Model')
	model.Name = 'GroundSlamCrater'
	model.Parent = Primitives.vfxFolder
	local crater: Crater = {
		model = model,
		base = base,
		tail = tail,
		radius = radius,
		sc = sc,
		ridge = ridge,
		rough = 1,
		crackSpeed = radius * 1.6 / CRACK_RUN_SEC,
		runSec = runSec,
		opts = opts,
		style = style,
		styles = {},
		strokes = {},
		params = params,
		waiting = {},
		bornAt = now,
		endAt = now + runSec + opts.hold + 0.6 + SINK_SEC,
		plates = {},
		strips = {},
		chunks = {},
		pits = {},
		crackState = 'none',
	}
	table.insert(craters, crater)
	if not stepConn then
		stepConn = RunService.Heartbeat:Connect(step)
	end
	return crater
end

-- base: frame on the floor, its Y axis is the ground normal.
function GroundFracture.spawn(base: CFrame, radius: number, sc: number, style: Style, params: RaycastParams, opts: Options)
	local crater = newCrater(base, nil, radius, sc, math.clamp(radius * 0.072, 0.45, 1.5), 0, style, params, opts)
	local shapes = buildCells(radius, sc, opts.low)
	local lowest, highest = math.huge, -math.huge
	local hillPits: { Pit } = {}
	for _, corners in shapes do
		local mid, drop, normal, size, look = groundCell(crater, corners, math.max(2.2, radius * 0.45))
		if not drop then continue end
		local reach = mid.Magnitude
		if reach < radius * 0.72 then
			local pit = newPart('Part', Vector3.new(size * 1.7, 0.06, size * 1.7), opts.hot, Enum.Material.Neon)
			pit.CFrame = CFrame.new(base * Vector3.new(mid.X, drop + 0.02, mid.Y)) * turnTo(base, normal)
			table.insert(hillPits, { part = pit, at = math.min(1, reach / radius) * SPREAD_SEC + 0.03 })
		end
		table.insert(crater.waiting, {
			corners = corners,
			mid = mid,
			size = size,
			drop = drop,
			normal = normal,
			style = look,
			out = if reach > 0.05 then mid.Unit else Vector2.xAxis,
			reach = reach,
			span = radius,
			delay = math.min(1, reach / radius) * SPREAD_SEC,
		})
		lowest, highest = math.min(lowest, drop), math.max(highest, drop)
	end
	-- One disc fits flat ground, a hill needs a piece below each plate
	if highest - lowest < 0.5 and #crater.waiting > #shapes * 0.8 then
		local pit = newPart('Part', Vector3.new(0.08, 0.1, 0.1), opts.hot, Enum.Material.Neon)
		;(pit :: Part).Shape = Enum.PartType.Cylinder
		pit.CFrame = base * CFrame.new(0, (lowest + highest) / 2 + 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2)
		table.insert(crater.pits, { part = pit, at = 0, size = radius * 1.8 })
	else
		crater.pits = hillPits
		-- Flat plates already stick out of curved ground, more height would pile them up
		crater.rough = 0.3
		crater.ridge *= 0.45
	end

	-- Plates and debris follow in the next frames, the flash covers that
	task.delay(0.02, function()
		if crater.model.Parent then buildDebris(crater) end
	end)
end

-- Splits the floor along a line that widens to a V, in step with something that travels from -> to in runSec.
function GroundFracture.trail(from: Vector3, to: Vector3, width: number, runSec: number, style: Style, params: RaycastParams, opts: Options)
	local delta = to - from
	local length = delta.Magnitude
	if length < 3 then return end
	local dir = delta.Unit
	local side = dir:Cross(Vector3.yAxis).Unit
	local base = CFrame.fromMatrix(from, side, side:Cross(dir).Unit, -dir)
	local half = width * 0.5
	local sc = math.clamp(width / 13, 0.5, 1.4)
	local crater = newCrater(base, to, half, sc, math.clamp(half * 0.11, 0.3, 0.9), runSec, style, params, opts)
	crater.crackSpeed = 46

	-- The frame looks back along the line, so a point at distance d has Z = -d
	local function halfAt(d: number): number
		return half * (0.26 + 0.86 * math.clamp(d / length, 0, 1) ^ 0.85)
	end
	local row = half * (if opts.low then 1.1 else 0.8)
	local rows = math.max(2, math.ceil(length / row))
	local cols = if opts.low then { 0.45 } else { 0.27, 0.78 }
	local sites: { Vector2 } = {}
	for r = 1, rows do
		local d = (r - 0.5) * length / rows
		-- The first column is a pair across the split, same distance on both sides keeps the split in the middle.
		-- One site ahead of the other turns the edge between them, from row to row the other way: a zigzag.
		local shift, zig = rand(-0.14, 0.14) * row, rand(-0.08, 0.08)
		local skew = (if r % 2 == 0 then 1 else -1) * rand(0.1, 0.22) * row
		for i, c in cols do
			for _, sgn in { -1, 1 } do
				local along = if i == 1 then shift + sgn * skew else rand(-0.28, 0.28) * row
				table.insert(sites, Vector2.new((sgn * (c + (if i == 1 then 0 else rand(-0.06, 0.06))) + zig) * halfAt(d), -(d + along)))
			end
		end
	end
	local real = #sites
	-- Sites around the line only shape the edges, they get no plate
	for r = 0, rows + 1 do
		local d = (r - 0.5) * length / rows
		for _, sgn in { -1, 1 } do
			if r == 0 or r > rows then
				table.insert(sites, Vector2.new(sgn * halfAt(d) * 0.4, -d))
			end
			table.insert(sites, Vector2.new(sgn * halfAt(d) * rand(1.15, 1.45), -(d + rand(-0.2, 0.2) * row)))
		end
	end

	for _, corners in cellsOf(sites, real, length + width, 0.22 * sc) do
		local mid, drop, normal, size, look = groundCell(crater, corners, math.max(3, length * 0.18))
		if not drop then continue end
		local d = math.clamp(-mid.Y, 0, length)
		local sgn = if mid.X < 0 then -1 else 1
		-- Both halves move apart, the molten split between them gets wider along the way
		local open = Vector2.new(sgn * (0.05 + 0.2 * d / length) * halfAt(d), 0)
		for i, p in corners do
			corners[i] = p + open
		end
		mid += open
		table.insert(crater.waiting, {
			corners = corners,
			mid = mid,
			size = size,
			drop = drop,
			normal = normal,
			style = look,
			out = Vector2.new(sgn, 0),
			reach = math.abs(mid.X),
			span = halfAt(d),
			delay = d / length * runSec,
		})
	end
	table.sort(crater.waiting, function(a, b)
		return a.delay < b.delay
	end)

	-- Molten floor below the plates, in pieces that follow the ground
	local up = base.UpVector
	local prev: Vector3? = nil
	for i = 0, rows do
		local d = math.max(0.25, i) * length / rows
		local drop, normal = dropAt(base, 0, -d, math.max(3, length * 0.18), params)
		local point = if drop then from + dir * d + up * (drop + 0.02) else nil
		if point and prev and (point - prev).Magnitude > 0.05 then
			local wide, long = halfAt(d) * (0.6 + 0.4 * d / length), (point - prev).Magnitude + 0.05
			local frame = CFrame.lookAt((point + prev) / 2, point, normal)
			if i == 1 then
				-- The split starts as a point: two flat wedges that meet on the middle line
				for _, sgn in { -1, 1 } do
					local part = newPart('WedgePart', Vector3.new(0.06, wide / 2, long), opts.hot, Enum.Material.Neon)
					part.CFrame = frame * CFrame.fromMatrix(Vector3.new(sgn * wide / 4, 0, 0), Vector3.new(0, sgn, 0), Vector3.new(sgn, 0, 0))
					table.insert(crater.pits, { part = part, at = d / length * runSec })
				end
			else
				local part = newPart('Part', Vector3.new(wide, 0.06, long), opts.hot, Enum.Material.Neon)
				part.CFrame = frame
				table.insert(crater.pits, { part = part, at = d / length * runSec })
			end
		end
		prev = point
	end

	-- Side cracks lean forward, away from where the wave came from
	local run = crackLayer(crater)
	for i = 1, rows do
		if opts.low and i % 2 == 0 then continue end
		local d = (i - rand(0.2, 0.8)) * length / rows
		for _, sgn in { -1, 1 } do
			if rng:NextNumber() < 0.3 then continue end
			local heading = if sgn > 0 then -rand(0.5, 1.05) else math.pi + rand(0.5, 1.05)
			run(sgn * halfAt(d) * 0.9, -d, 0, heading, half * rand(0.5, 1.15), rand(0.2, 0.42) * sc, 4, d / length * runSec)
		end
	end

	crater.crackState = 'run'

	for i = 1, opts.debris do
		local d = rand(0.05, 1) * length
		local sgn = if i % 2 == 0 then 1 else -1
		local pos = from + dir * d + side * sgn * halfAt(d) * rand(0, 0.5) + up * 0.4
		addChunk(crater, i, pos, side * sgn * rand(4, 13) + dir * rand(2, 12), rand(16, 34), d / length * runSec)
	end
end

return GroundFracture
