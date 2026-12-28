--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local JakartaCityLayout = require(script.Parent:WaitForChild("JakartaCityLayout"))

local JakartaCityPopulator = {}

-- Skip shadow cascade rendering on low-profile ground clutter to save >45% shadow draw calls on mobile GPUs
local NO_SHADOW_CLUTTER_KEYS: { [string]: boolean } = table.freeze({
	TropicalUnderbrushCluster = true,
	TropicalUnderbrush_V2 = true,
	TropicalUnderbrush_V3 = true,
	TropicalUnderbrush_V4 = true,
	JakartaJerseyBarrier = true,
	ContrabandCrateStack = true,
	BurningOilDrum = true,
	WreckedTacticalPickup = true,
	WreckedJakartaMinibus = true,
	JakartaKampungPortal = true,
})

local CENTER_OFFSETS: { [string]: Vector3 } = table.freeze({
	CiliwungHighwayBridge = Vector3.new(0.0, -36.625, 0.0),
	CondetSuspensionFootbridge = Vector3.new(0.0, -0.032, 0.0),
	SimatupangGlassTower = Vector3.new(0.0, 55.05, 0.0),
	SimatupangMidOffice = Vector3.new(0.0, 25.55, 0.0),
	JakartaHighwaySignGantry = Vector3.new(0.0, 10.41, 0.0),
	WreckedTacticalPickup = Vector3.new(0.0, 3.326, 0.0),
	WreckedJakartaMinibus = Vector3.new(0.0, 3.499, 0.0),
	JakartaJerseyBarrier = Vector3.new(0.0, 1.997, 0.0),
	RukoRollingDoor_Enterable = Vector3.new(0.0, 11.85, 0.0),
	RukoRowBlock_Closed = Vector3.new(0.0, 12.3, 0.0),
	KampungHouse_Breached = Vector3.new(0.0, 9.95, 0.0),
	KampungClusterBlock = Vector3.new(0.0, 7.8, 0.0),
	JakartaKampungPortal = Vector3.new(0.0, 10.4, 0.0),
	SmugglerTarpCanopy = Vector3.new(0.0, 5.835, 0.0),
	ContrabandCrateStack = Vector3.new(0.0, 1.948, 0.0),
	BurningOilDrum = Vector3.new(0.0, 1.921, 0.0),
	OutlawBountyBoard = Vector3.new(0.0, 4.275, 0.0),
	TropicalBanyanTree = Vector3.new(0.0, 13.551, 0.0),
	TropicalBanyanTree_V2 = Vector3.new(0.0, 11.125, -0.15),
	TropicalTrembesi_V3 = Vector3.new(0.0, 14.12, -1.4),
	TropicalKapokPalm_V4 = Vector3.new(0.0, 15.525, 0.0),
	TropicalUnderbrushCluster = Vector3.new(0.0, 1.755, 0.0),
	TropicalUnderbrush_V2 = Vector3.new(0.0, 2.187, 0.0),
	TropicalUnderbrush_V3 = Vector3.new(0.0, 2.82, -0.206),
	TropicalUnderbrush_V4 = Vector3.new(-0.05, 1.087, -0.229),
	KampungHouse_V2 = Vector3.new(0.0, 6.5, -0.25),
	KampungHouse_V3 = Vector3.new(0.0, 11.0, 0.0),
	KampungHouse_V4 = Vector3.new(0.0, 6.05, 0.163),
	Ruko_V2 = Vector3.new(0.0, 11.9, 0.7),
	SimatupangTower_V2 = Vector3.new(0.0, 50.425, 0.0),
	SimatupangTower_V3 = Vector3.new(0.0, 43.625, 0.0),
	SimatupangMidOffice_V2 = Vector3.new(0.0, 23.4, 0.2),
	SimatupangMidOffice_V3 = Vector3.new(0.0, 20.675, 0.0),
	Ring3ScorchedShell = Vector3.new(0.0, 8.957, 0.0),
})

local COL_CONCRETE = Color3.fromRGB(92, 96, 94)
local COL_PLASTER = Color3.fromRGB(148, 144, 130)
local COL_BRICK = Color3.fromRGB(132, 68, 50)
local COL_HAZARD = Color3.fromRGB(186, 144, 38)
local COL_ASPHALT = Color3.fromRGB(54, 57, 61)
local COL_GRANITE = Color3.fromRGB(64, 68, 72)
local COL_GLASS = Color3.fromRGB(36, 58, 64)
local COL_TIMBER = Color3.fromRGB(102, 74, 50)
local COL_STEEL = Color3.fromRGB(78, 64, 56)
local COL_ANGKOT = Color3.fromRGB(54, 114, 152)
local COL_TARP = Color3.fromRGB(72, 86, 66)
local COL_SCORCHED = Color3.fromRGB(38, 34, 33)

-- Replaces Grass paint with Ground strictly inside enterable floor slabs so 3D grass blades vanish without carving Air holes
local function suppressIndoorGrass(groundCF: CFrame, halfInner: number)
	local c = groundCF.Position
	local reg = Region3.new(
		c - Vector3.new(halfInner, 6.0, halfInner),
		c + Vector3.new(halfInner, 4.0, halfInner)
	):ExpandToGrid(4)
	Workspace.Terrain:ReplaceMaterial(reg, 4, Enum.Material.Grass, Enum.Material.Ground)
end

type ColliderBox = { Name: string, Centre: Vector3, Size: Vector3 }

-- Box colliders for the Sculta CiliwungHighwayBridge mesh, in the bridge ground frame (deck top at Y = +0.35).
-- Parapets leave the two battle-damaged gaps open to match the mesh; ramps are covered by the approach aprons.
local HIGHWAY_BRIDGE_BOXES: { ColliderBox } = (function()
	local boxes: { ColliderBox } = {
		{ Name = "Deck", Centre = Vector3.new(0, -0.375, 0), Size = Vector3.new(27.6, 1.45, 252.0) },
	}
	for _, seg in { { 95.0, 62.0 }, { 0.0, 116.0 }, { -95.0, 62.0 } } do
		for _, sx in { -14.65, 14.65 } do
			table.insert(boxes, { Name = "Parapet", Centre = Vector3.new(sx, 2.485, seg[1]), Size = Vector3.new(2.7, 4.27, seg[2]) })
		end
	end
	for _, sx in { -8.4, 8.4 } do
		table.insert(boxes, { Name = "Girder", Centre = Vector3.new(sx, -2.8, 0), Size = Vector3.new(5.4, 3.4, 260.0) })
	end
	for _, pz in { -58.0, 58.0 } do
		table.insert(boxes, { Name = "PierCap", Centre = Vector3.new(0, -6.7, pz), Size = Vector3.new(28.4, 4.4, 7.6) })
		for _, sy in { -26.0, -52.0 } do
			table.insert(boxes, { Name = "PierStrut", Centre = Vector3.new(0, sy, pz), Size = Vector3.new(12.6, 3.6, 4.2) })
		end
		for _, px in { -8.8, 8.8 } do
			table.insert(boxes, { Name = "Pier", Centre = Vector3.new(px, -40.45, pz), Size = Vector3.new(5.2, 63.1, 6.4) })
			table.insert(boxes, { Name = "PierFooting", Centre = Vector3.new(px, -75.0, pz), Size = Vector3.new(7.6, 6.0, 9.2) })
		end
	end
	for _, az in { -124.0, 124.0 } do
		table.insert(boxes, { Name = "Abutment", Centre = Vector3.new(0, -12.2, az), Size = Vector3.new(29.2, 22.0, 6.8) })
	end
	return table.freeze(boxes)
end)()

type PendingVisual = {
	Key: string,
	Name: string,
	Parent: Instance,
	GroundCF: CFrame,
	CollidersToHide: { Part },
}

local function makeBox(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material
	p.Color = color
	p.Reflectance = 0
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function makeBankApproachRamp(
	parent: Instance,
	name: string,
	groundCF: CFrame,
	widthX: number,
	thick: number,
	zInnerAbs: number,
	zOuterAbs: number,
	yTopInner: number,
	yTopOuter: number,
	isPosZ: boolean,
	material: Enum.Material,
	color: Color3
): Part
	local dz = zOuterAbs - zInnerAbs
	local drop = yTopInner - yTopOuter
	local pitch = math.atan2(drop, dz)
	local rampLen = math.sqrt(dz * dz + drop * drop)
	local zMidAbs = 0.5 * (zInnerAbs + zOuterAbs)
	local yTopMid = 0.5 * (yTopInner + yTopOuter)
	local halfT = 0.5 * thick
	local cy = yTopMid - halfT * math.cos(pitch)
	local cz = if isPosZ then (zMidAbs - halfT * math.sin(pitch)) else (-zMidAbs + halfT * math.sin(pitch))
	local rotX = if isPosZ then pitch else -pitch
	return makeBox(parent, name, Vector3.new(widthX, thick, rampLen), groundCF * CFrame.new(0, cy, cz) * CFrame.Angles(rotX, 0, 0), material, color)
end

local function buildBridgeColliders(
	parent: Instance,
	b: JakartaCityLayout.CityBridgeEntry,
	groundCF: CFrame
): { Part }
	local hideOnMount: { Part } = {}
	if b.Key == "CiliwungHighwayBridge" then
		-- Shave any protruding 3D Terrain Decoration grass blades from the carriageway air volume above the deck
		Workspace.Terrain:FillBlock(groundCF * CFrame.new(0, 2.8, 0), Vector3.new(33.0, 5.6, 268.0), Enum.Material.Air)
		for _, box in HIGHWAY_BRIDGE_BOXES do
			local isDeck = box.Name == "Deck"
			table.insert(hideOnMount, makeBox(
				parent,
				b.Id .. "_" .. box.Name,
				box.Size,
				groundCF * CFrame.new(box.Centre),
				if isDeck then Enum.Material.Asphalt else Enum.Material.Concrete,
				if isDeck then COL_ASPHALT else COL_CONCRETE
			))
		end
		-- Keep graded earthwork approach aprons visible so raised gorge decks meet sloped bank asphalt with zero gap
		local yOutPos = (b.BankPosY - 1.2) - b.Pos.Y
		local yOutNeg = (b.BankNegY - 1.2) - b.Pos.Y
		makeBankApproachRamp(parent, b.Id .. "_ApproachPos", groundCF, 28.4, 2.8, 126.0, 182.0, 0.35, yOutPos, true, Enum.Material.Asphalt, COL_ASPHALT)
		makeBankApproachRamp(parent, b.Id .. "_ApproachNeg", groundCF, 28.4, 2.8, 126.0, 182.0, 0.35, yOutNeg, false, Enum.Material.Asphalt, COL_ASPHALT)
	else
		table.insert(hideOnMount, makeBox(parent, b.Id .. "_Walkway", Vector3.new(8.8, 0.8, 92.0), groundCF * CFrame.new(0, -0.10, 0), Enum.Material.WoodPlanks, COL_TIMBER))
		for _, sx in { -4.55, 4.55 } do
			table.insert(hideOnMount, makeBox(parent, b.Id .. "_Rail", Vector3.new(0.4, 3.5, 92.0), groundCF * CFrame.new(sx, 1.95, 0), Enum.Material.Metal, COL_STEEL))
		end
		for _, pz in { -42.0, 42.0 } do
			table.insert(hideOnMount, makeBox(parent, b.Id .. "_PylonBase", Vector3.new(11.0, 16.0, 5.0), groundCF * CFrame.new(0, -8.5, pz), Enum.Material.Concrete, COL_CONCRETE))
		end
		local yOutPos = (b.BankPosY - 0.9) - b.Pos.Y
		local yOutNeg = (b.BankNegY - 0.9) - b.Pos.Y
		makeBankApproachRamp(parent, b.Id .. "_ApproachPos", groundCF, 8.8, 1.2, 46.0, 62.0, 0.30, yOutPos, true, Enum.Material.WoodPlanks, COL_TIMBER)
		makeBankApproachRamp(parent, b.Id .. "_ApproachNeg", groundCF, 8.8, 1.2, 46.0, 62.0, 0.30, yOutNeg, false, Enum.Material.WoodPlanks, COL_TIMBER)
	end
	return hideOnMount
end

local function buildStructureColliders(
	parent: Instance,
	prefix: string,
	key: JakartaCityLayout.CityStructureKey,
	groundCF: CFrame
): { Part }
	local parts: { Part } = {}
	if key == "SimatupangGlassTower" then
		-- Separate core and perimeter columns preserve 16-stud 360-deg walk-under combat headroom
		table.insert(parts, makeBox(parent, prefix .. "_Plinth", Vector3.new(52.4, 8.5, 40.4), groundCF * CFrame.new(0, -3.95, 0), Enum.Material.Concrete, COL_CONCRETE))
		table.insert(parts, makeBox(parent, prefix .. "_LobbyCore", Vector3.new(18.0, 16.4, 12.0), groundCF * CFrame.new(0, 8.5, 0), Enum.Material.Granite, COL_GRANITE))
		for _, cx in { -22.5, -8.5, 8.5, 22.5 } do
			for _, cz in { -16.5, 16.5 } do
				table.insert(parts, makeBox(parent, prefix .. "_Pillar", Vector3.new(3.8, 16.4, 3.8), groundCF * CFrame.new(cx, 8.5, cz), Enum.Material.Granite, COL_GRANITE))
			end
		end
		table.insert(parts, makeBox(parent, prefix .. "_UpperShaft", Vector3.new(51.2, 92.0, 39.2), groundCF * CFrame.new(0, 62.7, 0), Enum.Material.Concrete, COL_GLASS))
	elseif key == "SimatupangMidOffice" then
		-- Recessed ground core preserves 13.4-stud covered street arcades on both frontages
		table.insert(parts, makeBox(parent, prefix .. "_Plinth", Vector3.new(38.4, 7.2, 28.4), groundCF * CFrame.new(0, -3.35, 0), Enum.Material.Concrete, COL_CONCRETE))
		table.insert(parts, makeBox(parent, prefix .. "_ArcadeCore", Vector3.new(28.0, 13.4, 14.0), groundCF * CFrame.new(0, 6.95, 0), Enum.Material.Granite, COL_GRANITE))
		for _, cx in { -17.2, -6.0, 6.0, 17.2 } do
			for _, cz in { -12.2, 12.2 } do
				table.insert(parts, makeBox(parent, prefix .. "_Column", Vector3.new(2.6, 13.4, 2.6), groundCF * CFrame.new(cx, 6.95, cz), Enum.Material.Concrete, COL_CONCRETE))
			end
		end
		table.insert(parts, makeBox(parent, prefix .. "_UpperBlock", Vector3.new(38.4, 43.0, 28.4), groundCF * CFrame.new(0, 35.15, 0), Enum.Material.Concrete, COL_CONCRETE))
	elseif key == "JakartaHighwaySignGantry" then
		-- Outer leg and overhead truss boxes keep the 37.2w x 17.8h highway lane clear
		for _, sx in { -20.2, 20.2 } do
			table.insert(parts, makeBox(parent, prefix .. "_Post", Vector3.new(3.0, 27.2, 4.0), groundCF * CFrame.new(sx, 10.1, 0), Enum.Material.Metal, COL_STEEL))
		end
		table.insert(parts, makeBox(parent, prefix .. "_Span", Vector3.new(42.8, 5.8, 3.2), groundCF * CFrame.new(0, 20.8, 0), Enum.Material.Metal, COL_STEEL))
	elseif key == "WreckedTacticalPickup" then
		table.insert(parts, makeBox(parent, prefix .. "_Chassis", Vector3.new(8.3, 3.8, 18.8), groundCF * CFrame.new(0, 2.30, 0), Enum.Material.Metal, COL_ANGKOT))
		table.insert(parts, makeBox(parent, prefix .. "_Cab", Vector3.new(7.4, 2.4, 5.6), groundCF * CFrame.new(0, 5.40, 0), Enum.Material.Metal, COL_ANGKOT))
	elseif key == "WreckedJakartaMinibus" then
		table.insert(parts, makeBox(parent, prefix .. "_Body", Vector3.new(7.6, 6.5, 15.8), groundCF * CFrame.new(0, 3.60, 0), Enum.Material.Metal, COL_ANGKOT))
	elseif key == "RukoRollingDoor_Enterable" then
		-- Frame street-facing -Z front rolling door (11.6w) and +Z rear escape door (8.8w) with 13.9-stud ceiling headroom
		suppressIndoorGrass(groundCF, 6.8)
		table.insert(parts, makeBox(parent, prefix .. "_FloorPlinth", Vector3.new(20.0, 6.85, 22.0), groundCF * CFrame.new(0, -3.075, 0), Enum.Material.Concrete, COL_PLASTER))
		for _, sx in { -9.2, 9.2 } do
			table.insert(parts, makeBox(parent, prefix .. "_SideWall", Vector3.new(1.6, 13.9, 22.0), groundCF * CFrame.new(sx, 7.30, 0), Enum.Material.Concrete, COL_PLASTER))
		end
		for _, sx in { -7.1, 7.1 } do
			table.insert(parts, makeBox(parent, prefix .. "_FrontJamb", Vector3.new(2.6, 13.9, 1.6), groundCF * CFrame.new(sx, 7.30, -10.2), Enum.Material.Concrete, COL_PLASTER))
		end
		table.insert(parts, makeBox(parent, prefix .. "_FrontHeader", Vector3.new(11.8, 2.1, 1.6), groundCF * CFrame.new(0, 13.20, -10.2), Enum.Material.Metal, COL_STEEL))
		for _, sx in { -6.4, 6.4 } do
			table.insert(parts, makeBox(parent, prefix .. "_RearJamb", Vector3.new(4.0, 13.9, 1.6), groundCF * CFrame.new(sx, 7.30, 10.2), Enum.Material.Brick, COL_BRICK))
		end
		table.insert(parts, makeBox(parent, prefix .. "_RearLintel", Vector3.new(9.0, 2.7, 1.6), groundCF * CFrame.new(0, 12.90, 10.2), Enum.Material.Concrete, COL_PLASTER))
		table.insert(parts, makeBox(parent, prefix .. "_UpperStory", Vector3.new(20.2, 15.5, 22.0), groundCF * CFrame.new(0, 22.0, 0), Enum.Material.Concrete, COL_PLASTER))
	elseif key == "RukoRowBlock_Closed" then
		table.insert(parts, makeBox(parent, prefix .. "_RowMass", Vector3.new(46.0, 38.4, 22.2), groundCF * CFrame.new(0, 12.2, 0), Enum.Material.Concrete, COL_PLASTER))
	elseif key == "KampungHouse_Breached" then
		-- Keep front/rear doors (8.8w) and side blast breaches (8.4w) open for 4-way Quick Dodge CQB beneath the 2-story loft
		suppressIndoorGrass(groundCF, 6.8)
		table.insert(parts, makeBox(parent, prefix .. "_FloorPlinth", Vector3.new(22.0, 6.85, 20.0), groundCF * CFrame.new(0, -3.075, 0), Enum.Material.Brick, COL_BRICK))
		for _, sx in { -1.0, 1.0 } do
			for _, sz in { -1.0, 1.0 } do
				table.insert(parts, makeBox(parent, prefix .. "_FrontRearPier", Vector3.new(6.6, 13.3, 1.5), groundCF * CFrame.new(sx * 7.7, 7.0, sz * 9.25), Enum.Material.Brick, COL_BRICK))
				table.insert(parts, makeBox(parent, prefix .. "_SidePier", Vector3.new(1.5, 13.3, 4.4), groundCF * CFrame.new(sx * 10.25, 7.0, sz * 6.4), Enum.Material.Concrete, COL_PLASTER))
			end
		end
		for _, sz in { -9.25, 9.25 } do
			table.insert(parts, makeBox(parent, prefix .. "_DoorLintel", Vector3.new(9.0, 2.3, 1.5), groundCF * CFrame.new(0, 12.5, sz), Enum.Material.Concrete, COL_PLASTER))
		end
		for _, sx in { -10.25, 10.25 } do
			table.insert(parts, makeBox(parent, prefix .. "_BreachLintel", Vector3.new(1.5, 2.5, 8.6), groundCF * CFrame.new(sx, 12.4, 0), Enum.Material.Brick, COL_BRICK))
		end
		table.insert(parts, makeBox(parent, prefix .. "_CeilingMass", Vector3.new(22.4, 4.8, 20.4), groundCF * CFrame.new(0, 16.05, 0), Enum.Material.Brick, COL_BRICK))
		table.insert(parts, makeBox(parent, prefix .. "_LoftMass", Vector3.new(15.2, 7.8, 16.0), groundCF * CFrame.new(0, 22.35, 0), Enum.Material.Concrete, COL_PLASTER))
	elseif key == "KampungClusterBlock" then
		table.insert(parts, makeBox(parent, prefix .. "_ClusterMass", Vector3.new(38.0, 28.6, 26.0), groundCF * CFrame.new(0, 7.3, 0), Enum.Material.Brick, COL_BRICK))
	elseif key == "JakartaKampungPortal" then
		-- Outer portal posts keep the 21.2w x 15.3h neighborhood gang street unobstructed
		for _, sx in { -11.8, 11.8 } do
			table.insert(parts, makeBox(parent, prefix .. "_PortalPost", Vector3.new(2.4, 27.6, 2.8), groundCF * CFrame.new(sx, 10.3, 0), Enum.Material.Metal, COL_HAZARD))
		end
		table.insert(parts, makeBox(parent, prefix .. "_PortalHeader", Vector3.new(23.6, 2.8, 1.2), groundCF * CFrame.new(0, 16.7, 0), Enum.Material.Metal, COL_HAZARD))
	elseif key == "JakartaJerseyBarrier" then
		table.insert(parts, makeBox(parent, prefix .. "_Barrier", Vector3.new(2.5, 3.9, 11.5), groundCF * CFrame.new(0, 1.95, 0), Enum.Material.Concrete, COL_CONCRETE))
	elseif key == "SmugglerTarpCanopy" then
		-- Corner poles and overhead pitched tarp keep all 4 sides open with 11.6-stud walk-under clearance
		for _, sx in { -8.2, 8.2 } do
			for _, sz in { -6.6, 6.6 } do
				table.insert(parts, makeBox(parent, prefix .. "_TarpPole", Vector3.new(1.0, 13.8, 1.0), groundCF * CFrame.new(sx, 5.2, sz), Enum.Material.WoodPlanks, COL_TIMBER))
			end
		end
		table.insert(parts, makeBox(parent, prefix .. "_TarpRoof", Vector3.new(19.2, 2.0, 15.8), groundCF * CFrame.new(0, 12.6, 0), Enum.Material.Fabric, COL_TARP))
	elseif key == "ContrabandCrateStack" then
		table.insert(parts, makeBox(parent, prefix .. "_Crates", Vector3.new(8.4, 4.7, 5.2), groundCF * CFrame.new(0, 2.15, 0), Enum.Material.WoodPlanks, COL_TIMBER))
	elseif key == "BurningOilDrum" then
		table.insert(parts, makeBox(parent, prefix .. "_FireDrum", Vector3.new(3.1, 4.3, 3.1), groundCF * CFrame.new(0, 1.95, 0), Enum.Material.Metal, COL_STEEL))
	elseif key == "OutlawBountyBoard" then
		table.insert(parts, makeBox(parent, prefix .. "_BountyBoard", Vector3.new(10.6, 10.6, 1.8), groundCF * CFrame.new(0, 5.1, 0), Enum.Material.WoodPlanks, COL_TIMBER))
	elseif key == "TropicalBanyanTree" or key == "TropicalBanyanTree_V2" or key == "TropicalTrembesi_V3" or key == "TropicalKapokPalm_V4" then
		-- Collide strictly on the lower trunk cylinder footprint so R15 cameras and monsters never snag on upper boughs
		table.insert(parts, makeBox(parent, prefix .. "_BanyanTrunk", Vector3.new(3.8, 12.8, 3.8), groundCF * CFrame.new(0, 5.4, 0), Enum.Material.Wood, COL_TIMBER))
	elseif key == "KampungHouse_V2" then
		table.insert(parts, makeBox(parent, prefix .. "_HouseMass", Vector3.new(22.0, 17.0, 20.0), groundCF * CFrame.new(0, 6.5, 0), Enum.Material.Brick, COL_BRICK))
	elseif key == "KampungHouse_V3" then
		table.insert(parts, makeBox(parent, prefix .. "_HouseMass", Vector3.new(18.0, 24.0, 22.0), groundCF * CFrame.new(0, 10.0, 0), Enum.Material.Brick, COL_BRICK))
	elseif key == "KampungHouse_V4" then
		table.insert(parts, makeBox(parent, prefix .. "_HouseMass", Vector3.new(18.0, 15.0, 16.0), groundCF * CFrame.new(0, 5.5, 0), Enum.Material.Brick, COL_BRICK))
	elseif key == "Ruko_V2" then
		table.insert(parts, makeBox(parent, prefix .. "_RukoMass", Vector3.new(20.0, 28.0, 24.0), groundCF * CFrame.new(0, 12.0, 0), Enum.Material.Concrete, COL_PLASTER))
	elseif key == "SimatupangTower_V2" then
		table.insert(parts, makeBox(parent, prefix .. "_Plinth", Vector3.new(48.0, 8.5, 38.0), groundCF * CFrame.new(0, -3.75, 0), Enum.Material.Concrete, COL_CONCRETE))
		table.insert(parts, makeBox(parent, prefix .. "_LobbyCore", Vector3.new(18.0, 15.0, 12.0), groundCF * CFrame.new(0, 8.0, 0), Enum.Material.Granite, COL_GRANITE))
		table.insert(parts, makeBox(parent, prefix .. "_UpperShaft", Vector3.new(46.0, 90.0, 36.0), groundCF * CFrame.new(0, 60.0, 0), Enum.Material.Concrete, COL_GLASS))
	elseif key == "SimatupangTower_V3" then
		table.insert(parts, makeBox(parent, prefix .. "_Plinth", Vector3.new(54.0, 8.5, 36.0), groundCF * CFrame.new(0, -3.75, 0), Enum.Material.Concrete, COL_CONCRETE))
		table.insert(parts, makeBox(parent, prefix .. "_LobbyCore", Vector3.new(22.0, 15.0, 14.0), groundCF * CFrame.new(0, 8.0, 0), Enum.Material.Granite, COL_GRANITE))
		table.insert(parts, makeBox(parent, prefix .. "_WingL", Vector3.new(19.0, 76.0, 32.0), groundCF * CFrame.new(-16.0, 54.0, 0), Enum.Material.Concrete, COL_GLASS))
		table.insert(parts, makeBox(parent, prefix .. "_WingR", Vector3.new(19.0, 76.0, 32.0), groundCF * CFrame.new(16.0, 54.0, 0), Enum.Material.Concrete, COL_GLASS))
	elseif key == "SimatupangMidOffice_V2" then
		table.insert(parts, makeBox(parent, prefix .. "_Plinth", Vector3.new(36.0, 7.0, 28.0), groundCF * CFrame.new(0, -3.0, 0), Enum.Material.Concrete, COL_CONCRETE))
		table.insert(parts, makeBox(parent, prefix .. "_ArcadeCore", Vector3.new(24.0, 12.5, 14.0), groundCF * CFrame.new(0, 6.75, 0), Enum.Material.Granite, COL_GRANITE))
		table.insert(parts, makeBox(parent, prefix .. "_UpperBlock", Vector3.new(35.6, 36.0, 27.6), groundCF * CFrame.new(0, 31.0, 0), Enum.Material.Concrete, COL_CONCRETE))
	elseif key == "SimatupangMidOffice_V3" then
		table.insert(parts, makeBox(parent, prefix .. "_PlinthA", Vector3.new(40.0, 7.0, 20.0), groundCF * CFrame.new(0, -3.0, 8.0), Enum.Material.Concrete, COL_CONCRETE))
		table.insert(parts, makeBox(parent, prefix .. "_PlinthB", Vector3.new(20.0, 7.0, 16.0), groundCF * CFrame.new(-10.0, -3.0, -10.0), Enum.Material.Concrete, COL_CONCRETE))
		table.insert(parts, makeBox(parent, prefix .. "_UpperA", Vector3.new(39.6, 30.0, 19.6), groundCF * CFrame.new(0, 28.0, 8.0), Enum.Material.Concrete, COL_GLASS))
		table.insert(parts, makeBox(parent, prefix .. "_UpperB", Vector3.new(19.6, 30.0, 15.6), groundCF * CFrame.new(-10.0, 28.0, -10.0), Enum.Material.Concrete, COL_GLASS))
	elseif key == "Ring3ScorchedShell" then
		-- Frame 4-way breached volcanic concrete pillars and waist-high cover walls with 13.35-stud interior headroom
		table.insert(parts, makeBox(parent, prefix .. "_ScorchedPlinth", Vector3.new(24.0, 7.85, 20.0), groundCF * CFrame.new(0, -3.575, 0), Enum.Material.Basalt, COL_SCORCHED))
		for _, sx in { -1.0, 1.0 } do
			for _, sz in { -1.0, 1.0 } do
				table.insert(parts, makeBox(parent, prefix .. "_CharredPillar", Vector3.new(2.6, 20.8, 2.6), groundCF * CFrame.new(sx * 10.6, 10.75, sz * 8.6), Enum.Material.Basalt, COL_SCORCHED))
				table.insert(parts, makeBox(parent, prefix .. "_FrontSpandrel", Vector3.new(4.8, 4.4, 1.6), groundCF * CFrame.new(sx * 7.1, 2.55, sz * 8.6), Enum.Material.Basalt, COL_SCORCHED))
				table.insert(parts, makeBox(parent, prefix .. "_SideSpandrel", Vector3.new(1.6, 4.2, 3.6), groundCF * CFrame.new(sx * 10.6, 2.45, sz * 5.6), Enum.Material.Basalt, COL_SCORCHED))
			end
		end
		table.insert(parts, makeBox(parent, prefix .. "_UpperRemnant", Vector3.new(23.8, 1.6, 19.8), groundCF * CFrame.new(0, 14.5, 0), Enum.Material.Basalt, COL_SCORCHED))
	end
	return parts
end

local function hideColliders(cols: { Part })
	for _, col in cols do
		col.Transparency = 1.0
		col.CastShadow = false
	end
end

-- Multi-part assets mount as one Model so every material part keeps its relative placement.
local function mountMultiPartVisual(item: PendingVisual, cloned: Model): Model
	local offset = CENTER_OFFSETS[item.Key] or Vector3.zero
	local bboxCF = cloned:GetBoundingBox()
	local target = item.GroundCF * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0)
	cloned:PivotTo(target * bboxCF:Inverse() * cloned:GetPivot())
	cloned.Name = item.Name
	for _, d in cloned:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			-- A whole-bridge mesh hull bulges over the carriageway, so box colliders own both collision and raycasts.
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = not NO_SHADOW_CLUTTER_KEYS[item.Key]
		end
	end
	cloned.Parent = item.Parent
	hideColliders(item.CollidersToHide)
	return cloned
end

local function mountCloudVisual(item: PendingVisual): Instance?
	local tpl = CloudModelLoader.FindTemplate(item.Key)
	if not tpl or not item.Parent.Parent then
		return nil
	end
	if tpl:IsA("Model") then
		return mountMultiPartVisual(item, tpl:Clone())
	end
	local offset = CENTER_OFFSETS[item.Key] or Vector3.zero
	local cloned = tpl:Clone()
	local meshPart: BasePart? = if cloned:IsA("BasePart") then cloned else cloned:FindFirstChildWhichIsA("BasePart", true)
	if meshPart then
		if not meshPart:FindFirstChildOfClass("SurfaceAppearance") then
			CloudModelLoader.ApplyPbrToPart(meshPart, item.Key)
		end
		meshPart.Name = item.Name
		meshPart.Anchored = true
		-- Analytical box colliders handle R15 Active Ragdoll physics cleanly without convex-hull snags
		meshPart.CanCollide = false
		meshPart.CanQuery = true
		meshPart.CanTouch = false
		meshPart.CastShadow = not NO_SHADOW_CLUTTER_KEYS[item.Key]
		meshPart.CFrame = item.GroundCF * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0)
		if item.Key == "TropicalUnderbrushCluster" then
			meshPart.CanQuery = false
		elseif item.Key == "BurningOilDrum" then
			-- Warm firelight without heavy ParticleEmitters keeps RAM and GPU draw cost tiny
			local fireLight = Instance.new("PointLight")
			fireLight.Name = "EmberFireLight"
			fireLight.Color = Color3.fromRGB(255, 134, 42)
			fireLight.Brightness = 2.4
			fireLight.Range = 26.0
			fireLight.Shadows = false
			fireLight.Parent = meshPart
		end
		meshPart.Parent = item.Parent
		hideColliders(item.CollidersToHide)
	end
	if cloned ~= meshPart then
		cloned:Destroy()
	end
	return meshPart
end

local function bridgeAreaName(b: JakartaCityLayout.CityBridgeEntry): string
	return if b.Key == "CiliwungHighwayBridge"
		then ZoneConfig.AreaFolders.JakartaTollway
		else ZoneConfig.AreaFolders.SmugglerCamp
end

local function buildBridge(b: JakartaCityLayout.CityBridgeEntry, areaFolder: Instance): PendingVisual
	local bridgeModel = Instance.new("Model")
	bridgeModel.Name = b.Id
	bridgeModel.Parent = areaFolder

	local groundCF = CFrame.new(b.Pos) * CFrame.Angles(0, math.rad(b.YawDeg), 0)
	local cols = buildBridgeColliders(bridgeModel, b, groundCF)
	return {
		Key = b.Key,
		Name = b.Id .. "_Visual3D",
		Parent = bridgeModel,
		GroundCF = groundCF,
		CollidersToHide = cols,
	}
end

-- Places saved with a prebuilt Workspace.WorldAreas skip Populate at runtime, so a bridge asset swap
-- has to be rebuilt in Edit mode. Returns how many bridges got a cloud visual.
function JakartaCityPopulator.RebuildBridgesInEditor(bridgeKey: string?): number
	local mounted = 0
	for _, b in JakartaCityLayout.Bridges do
		if bridgeKey == nil or b.Key == bridgeKey then
			local areaFolder = ZoneConfig.EnsureAreaFolder(Workspace, bridgeAreaName(b))
			local old = areaFolder:FindFirstChild(b.Id)
			if old then
				old:Destroy()
			end
			if mountCloudVisual(buildBridge(b, areaFolder)) then
				mounted += 1
			end
		end
	end
	return mounted
end

function JakartaCityPopulator.Populate(worldAreasRoot: Folder, syncBlocking: boolean?): Folder
	if worldAreasRoot:GetAttribute("CityPopulated") == true then
		return worldAreasRoot
	end

	local areaFolders: { [string]: Folder } = {}
	for _, areaName in ZoneConfig.AreaFolderOrder do
		areaFolders[areaName] = ZoneConfig.EnsureAreaFolder(Workspace, areaName)
	end

	local pendingVisuals: { PendingVisual } = {}

	-- River crossings need immediate collision at server frame 0 before async Open Cloud visuals stream in
	for _, b in JakartaCityLayout.Bridges do
		local areaFolder = areaFolders[bridgeAreaName(b)] or worldAreasRoot
		table.insert(pendingVisuals, buildBridge(b, areaFolder))
	end

	local function isNearShelterWallOrShop(pos: Vector3): boolean
		local poly = ZoneConfig.SafeShelterPolygon
		if poly and pos.X >= -2060.0 and pos.X <= 220.0 and pos.Z >= 2600.0 and pos.Z <= 4096.0 then
			local n = #poly
			for i = 1, n do
				local a = poly[i]
				local b = poly[(i % n) + 1]
				local dx, dz = b.X - a.X, b.Y - a.Y
				local lsq = dx * dx + dz * dz
				local t = if lsq < 1e-6 then 0.0 else math.clamp(((pos.X - a.X) * dx + (pos.Z - a.Y) * dz) / lsq, 0.0, 1.0)
				local rx, rz = pos.X - (a.X + t * dx), pos.Z - (a.Y + t * dz)
				if (rx * rx + rz * rz) < (18.5 * 18.5) then
					return true
				end
			end
			for _, shopPos in {
				Vector2.new(-390.0, 2920.0),
				Vector2.new(-620.0, 3090.0),
				Vector2.new(-970.0, 2970.0),
				Vector2.new(-1280.0, 2910.0),
				Vector2.new(-600.0, 3710.0),
				Vector2.new(-1410.0, 3180.0),
				Vector2.new(-840.0, 3380.0),
				Vector2.new(-310.0, 3440.0),
				Vector2.new(-190.0, 3100.0),
				Vector2.new(-1272.5, 2758.0),
				Vector2.new(-1252.0, 2796.0),
				Vector2.new(78.0, 3128.0),
				Vector2.new(-1748.0, 3532.0),
			} do
				local rx, rz = pos.X - shopPos.X, pos.Z - shopPos.Y
				if (rx * rx + rz * rz) < (26.0 * 26.0) then
					return true
				end
			end
		end
		return false
	end

	local function runPopulateBody()
		if not worldAreasRoot.Parent then
			return
		end

		for idx, s in JakartaCityLayout.Structures do
			if not worldAreasRoot.Parent then
				return
			end
			if isNearShelterWallOrShop(s.Pos) then
				continue
			end
			local areaName = ZoneConfig.ResolveAreaFolderForPosition(s.Pos)
			local areaFolder = areaFolders[areaName] or worldAreasRoot
			local structName = string.format("%s_%03d", s.Key, idx)
			local structModel = Instance.new("Model")
			structModel.Name = structName
			structModel.Parent = areaFolder

			local groundCF = CFrame.new(s.Pos) * CFrame.Angles(0, math.rad(s.YawDeg), 0)
			local cols = buildStructureColliders(structModel, structName, s.Key, groundCF)
			table.insert(pendingVisuals, {
				Key = s.Key,
				Name = structName .. "_Visual3D",
				Parent = structModel,
				GroundCF = groundCF,
				CollidersToHide = cols,
			})

			-- Deterministic Village Yard & Street Props around Kampung & Ruko blocks
			local isVillageHome = (s.Key == "KampungHouse_Breached" or s.Key == "KampungHouse_V2" or s.Key == "KampungHouse_V3" or s.Key == "KampungHouse_V4" or s.Key == "KampungClusterBlock" or s.Key == "RukoRollingDoor_Enterable" or s.Key == "Ruko_V2")
			if isVillageHome and (idx % 2 == 0) then
				local propSlot = idx % 6
				local propKey = if propSlot == 0
					then "BurningOilDrum"
					elseif propSlot == 2 then "ContrabandCrateStack"
					else "JakartaJerseyBarrier"
				local sideSign = if (idx % 4 == 0) then 1.0 else -1.0
				local localOff = if propKey == "JakartaJerseyBarrier"
					then Vector3.new(sideSign * 14.5, 0, -13.0)
					else Vector3.new(sideSign * 13.5, 0, -9.5)
				local propWorld = (groundCF * CFrame.new(localOff)).Position
				if not isNearShelterWallOrShop(propWorld) then
					local rayParams = RaycastParams.new()
					rayParams.FilterType = Enum.RaycastFilterType.Include
					rayParams.FilterDescendantsInstances = { Workspace.Terrain }
					local hit = Workspace:Raycast(Vector3.new(propWorld.X, s.Pos.Y + 24.0, propWorld.Z), Vector3.new(0, -64.0, 0), rayParams)
					if hit and math.abs(hit.Position.Y - s.Pos.Y) <= 4.5 then
						local propYaw = s.YawDeg + (if propKey == "JakartaJerseyBarrier" then 0.0 else (idx * 37) % 180)
						local propCF = CFrame.new(propWorld.X, hit.Position.Y - 0.15, propWorld.Z) * CFrame.Angles(0, math.rad(propYaw), 0)
						local propName = string.format("VillageProp_%s_%03d", propKey, idx)
						local propCols = buildStructureColliders(structModel, propName, propKey :: any, propCF)
						table.insert(pendingVisuals, {
							Key = propKey,
							Name = propName .. "_Visual3D",
							Parent = structModel,
							GroundCF = propCF,
							CollidersToHide = propCols,
						})
					end
				end
			end

			if idx % 48 == 0 then
				task.wait()
			end
		end

		for k in CENTER_OFFSETS do
			CloudModelLoader.FindTemplate(k)
		end

		local mounted = 0
		for i, item in pendingVisuals do
			if not worldAreasRoot.Parent then
				break
			end
			if mountCloudVisual(item) then
				mounted += 1
			end
			if i % 48 == 0 then
				task.wait()
			end
		end

		worldAreasRoot:SetAttribute("CityPopulated", true)
		print(string.format("[Survival] Mounted %d/%d South Jakarta 1K PBR city structures across 6 area folders.", mounted, #pendingVisuals))
	end

	if syncBlocking then
		runPopulateBody()
	else
		task.spawn(runPopulateBody)
	end

	return worldAreasRoot
end

return table.freeze(JakartaCityPopulator)
