--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local ShelterStoreConfig = require(SurvivalShared:WaitForChild("ShelterStoreConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))

local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local OutlawService = require(script.Parent:WaitForChild("OutlawService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type DuelRingRuntime = {
	Id: string,
	Title: string,
	CFrame: CFrame,
	HalfSize: Vector3,
	ExitCFrame: CFrame,
	AccentColor: Color3,
	IsUnderground: boolean,
	RefereeGuardId: string,
}

type GuardSpec = {
	Id: string,
	Name: string,
	Role: string,
	Hub: "SafeShelter" | "SmugglerCamp",
	PosXZ: Vector2,
	YawDeg: number,
	AccentColor: Color3,
	UniformColor: Color3,
	ArmorColor: Color3,
	SkinTone: Color3,
	HairId: number,
	FaceId: number,
	Quotes: { string },
}

local HubPopulatorService = {}

local CAMPFIRE_TAG = "HubCampfire"
local NIGHT_LANTERN_TAG = "HubNightLantern"
local BOUNTY_PROMPT_TAG = "HubBountyBoardPrompt"
local DUEL_RING_PROMPT_TAG = "HubDuelRingPrompt"
local HUB_FOLDER_SAFE = "HubLivingProps_SafeShelter"
local HUB_FOLDER_SMUGGLER = "HubLivingProps_SmugglerCamp"
local HUB_LAYOUT_VERSION = 2

local started = false
local remotesRef: SurvivalRemoteBundle? = nil
local bountyTextLabels: { TextLabel } = {}
local campfireCenters: { Vector3 } = {}
local boundPrompts: { [ProximityPrompt]: boolean } = {}
local guardQuoteCursor: { [string]: number } = {}
local guardModelsById: { [string]: Model } = {}
local duelRingsById: { [string]: DuelRingRuntime } = {}
local duelRingScores: { [string]: { [string]: { [number]: number } } } = {}
local duelMatchCooldownUntil: { [Player]: number } = {}
local refereeBubbleSeqById: { [string]: number } = {}

local GUARD_SPECS: { GuardSpec } = {
	{
		Id = "Guard_NorthGateWest",
		Name = "Sgt. Bima",
		Role = "North Gate Sentinel",
		Hub = "SafeShelter",
		PosXZ = Vector2.new(-14.0, 2672.0),
		YawDeg = 180,
		AccentColor = Color3.fromRGB(67, 176, 122),
		UniformColor = Color3.fromRGB(48, 62, 54),
		ArmorColor = Color3.fromRGB(36, 42, 48),
		SkinTone = Color3.fromRGB(192, 148, 114),
		HairId = 62234425,
		FaceId = 86487700,
		Quotes = {
			"Keep your weapon ready past the iron gate. Ring 1 monsters react fast to loud shots.",
			"Press [C] for Focus Scan outside the wall to spot glowing monster weakpoints.",
			"If your arm or leg fractures out there, hit [T] for a Splint before running back.",
		},
	},
	{
		Id = "Guard_NorthGateEast",
		Name = "Cpl. Raka",
		Role = "Perimeter Watch",
		Hub = "SafeShelter",
		PosXZ = Vector2.new(14.0, 2672.0),
		YawDeg = 180,
		AccentColor = Color3.fromRGB(67, 176, 122),
		UniformColor = Color3.fromRGB(48, 62, 54),
		ArmorColor = Color3.fromRGB(36, 42, 48),
		SkinTone = Color3.fromRGB(214, 174, 140),
		HairId = 63690008,
		FaceId = 7074764,
		Quotes = {
			"Nightfall brings blind acoustic hunters into the perimeter. Move quiet or stay near watchtowers.",
			"Watchtowers cover Ring 1. Past the villages in Ring 2, you are on your own.",
		},
	},
	{
		Id = "Guard_MarketWest",
		Name = "Warden Dita",
		Role = "Market Patrol",
		Hub = "SafeShelter",
		PosXZ = Vector2.new(-34.0, 2778.0),
		YawDeg = -85,
		AccentColor = Color3.fromRGB(90, 165, 219),
		UniformColor = Color3.fromRGB(46, 56, 68),
		ArmorColor = Color3.fromRGB(34, 40, 48),
		SkinTone = Color3.fromRGB(224, 186, 154),
		HairId = 62724852,
		FaceId = 86487766,
		Quotes = {
			"Restock Bandages [H] and Splints [T] at the medical desk before heading out.",
			"Warm up by the courtyard campfire to recover stamina faster between runs.",
		},
	},
	{
		Id = "Guard_MarketEast",
		Name = "Warden Ilham",
		Role = "Courtyard Watch",
		Hub = "SafeShelter",
		PosXZ = Vector2.new(26.0, 2810.0),
		YawDeg = 110,
		AccentColor = Color3.fromRGB(90, 165, 219),
		UniformColor = Color3.fromRGB(46, 56, 68),
		ArmorColor = Color3.fromRGB(34, 40, 48),
		SkinTone = Color3.fromRGB(192, 148, 114),
		HairId = 451221329,
		FaceId = 7074786,
		Quotes = {
			"Check the Courtyard Bounty Board if you are hunting high-value outlaws.",
			"No lethal fighting inside the wall. Take your grudges to the Sparring Pit or Ring 2.",
		},
	},
	{
		Id = "Guard_SparringMaster",
		Name = "Instructor Hadi",
		Role = "Sparring Pit Master",
		Hub = "SafeShelter",
		PosXZ = Vector2.new(32.5, 2772.5),
		YawDeg = -115,
		AccentColor = Color3.fromRGB(238, 164, 58),
		UniformColor = Color3.fromRGB(66, 54, 44),
		ArmorColor = Color3.fromRGB(48, 42, 38),
		SkinTone = Color3.fromRGB(168, 124, 92),
		HairId = 62234425,
		FaceId = 86487700,
		Quotes = {
			"Step into the Sparring Pit to sharpen your directional guard and parry timing.",
			"Touch the Sparring Pit post [E] to top off your stamina before drills.",
		},
	},
	{
		Id = "Guard_WestGate",
		Name = "Pvt. Fajar",
		Role = "West Gate Guard",
		Hub = "SafeShelter",
		PosXZ = Vector2.new(-1240.0, 2796.0),
		YawDeg = 180,
		AccentColor = Color3.fromRGB(67, 176, 122),
		UniformColor = Color3.fromRGB(48, 62, 54),
		ArmorColor = Color3.fromRGB(36, 42, 48),
		SkinTone = Color3.fromRGB(214, 174, 140),
		HairId = 376524487,
		FaceId = 144075659,
		Quotes = {
			"West corridor leads straight into the valley. Watch your footing on the slope.",
			"Bring grenades [G] and decoys if you plan to push deep into Ring 2.",
		},
	},
	{
		Id = "Outlaw_BridgeGuard",
		Name = "Vex",
		Role = "Bridge Enforcer",
		Hub = "SmugglerCamp",
		PosXZ = Vector2.new(2166.0, 582.0),
		YawDeg = 90,
		AccentColor = Color3.fromRGB(230, 130, 48),
		UniformColor = Color3.fromRGB(58, 36, 32),
		ArmorColor = Color3.fromRGB(38, 34, 34),
		SkinTone = Color3.fromRGB(234, 198, 168),
		HairId = 451221329,
		FaceId = 7074786,
		Quotes = {
			"No Wall Wardens past the suspension bridge. Keep your hands visible.",
			"Everything stolen from the tollway ends up on our crates eventually.",
		},
	},
	{
		Id = "Outlaw_FightPitBoss",
		Name = "Gora",
		Role = "Fight Pit Promoter",
		Hub = "SmugglerCamp",
		PosXZ = Vector2.new(2182.0, 524.0),
		YawDeg = -90,
		AccentColor = Color3.fromRGB(226, 85, 85),
		UniformColor = Color3.fromRGB(64, 32, 32),
		ArmorColor = Color3.fromRGB(34, 30, 32),
		SkinTone = Color3.fromRGB(168, 124, 92),
		HairId = 62234425,
		FaceId = 86487700,
		Quotes = {
			"Underground Fight Pit rules: no wardens, no mercy, winner walks out.",
			"If you want real combat outside the wall, settle your score in the dirt ring.",
		},
	},
	{
		Id = "Outlaw_MarketBroker",
		Name = "Sari",
		Role = "Black Market Broker",
		Hub = "SmugglerCamp",
		PosXZ = Vector2.new(2210.0, 574.0),
		YawDeg = 95,
		AccentColor = Color3.fromRGB(230, 155, 46),
		UniformColor = Color3.fromRGB(52, 46, 38),
		ArmorColor = Color3.fromRGB(40, 38, 34),
		SkinTone = Color3.fromRGB(224, 186, 154),
		HairId = 62724852,
		FaceId = 86487766,
		Quotes = {
			"Monster cores from Ring 3 fetch the highest price down here.",
			"Check the Outlaw Bounty Board. Sometimes the biggest payoff is another hunter.",
		},
	},
	{
		Id = "Outlaw_SouthLookout",
		Name = "Kael",
		Role = "Ciliwung Lookout",
		Hub = "SmugglerCamp",
		PosXZ = Vector2.new(2204.0, 622.0),
		YawDeg = 180,
		AccentColor = Color3.fromRGB(230, 130, 48),
		UniformColor = Color3.fromRGB(50, 40, 36),
		ArmorColor = Color3.fromRGB(36, 34, 34),
		SkinTone = Color3.fromRGB(192, 148, 114),
		HairId = 376524487,
		FaceId = 7074764,
		Quotes = {
			"Keep an eye on the riverbed at night. Things crawl up from Ground Zero.",
			"Burn barrels stay lit all night so we can see anything crossing the bridge.",
		},
	},
}

local function sendToast(player: Player, category: string, message: string)
	if remotesRef and player.Parent then
		remotesRef.SurvivalToast:FireClient(player, category, message)
	end
end

local function groundAt(x: number, z: number, fallbackY: number, ignoreFolder: Instance?): number
	-- Prefer direct Terrain raycast so hub structures and NPCs never perch on top of tent canopies or crates.
	if Workspace.Terrain:CountCells() > 1000 then
		local terrainParams = RaycastParams.new()
		terrainParams.FilterType = Enum.RaycastFilterType.Include
		terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
		local tHit = Workspace:Raycast(Vector3.new(x, fallbackY + 140.0, z), Vector3.new(0, -320.0, 0), terrainParams)
		if tHit then
			return tHit.Position.Y
		end
	end

	local rcParams = RaycastParams.new()
	rcParams.FilterType = Enum.RaycastFilterType.Exclude
	local excludes: { Instance } = {}
	if ignoreFolder then
		table.insert(excludes, ignoreFolder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(excludes, p.Character)
		end
	end
	rcParams.FilterDescendantsInstances = excludes

	local res = Workspace:Raycast(Vector3.new(x, fallbackY + 90.0, z), Vector3.new(0, -240.0, 0), rcParams)
	if res then
		return res.Position.Y
	end
	return fallbackY
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3,
	canCollide: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = canCollide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Material = material
	p.Color = color
	p.Parent = parent
	return p
end

local function buildMarketStall(
	parent: Instance,
	name: string,
	pos: Vector3,
	yawDeg: number,
	canopyColor: Color3,
	lanternColor: Color3,
	isOutlaw: boolean
): Model
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local woodCol = if isOutlaw then Color3.fromRGB(78, 56, 42) else Color3.fromRGB(118, 86, 58)
	local crateCol = if isOutlaw then Color3.fromRGB(68, 58, 46) else Color3.fromRGB(132, 102, 68)
	local metalCol = Color3.fromRGB(64, 70, 78)

	-- Four corner timber posts
	for _, ox in { -5.4, 5.4 } do
		for _, oz in { -2.8, 2.8 } do
			local h = if oz < 0 then 8.4 else 7.2
			makePart(m, "Post", Vector3.new(0.45, h, 0.45), cf * CFrame.new(ox, h * 0.5, oz), Enum.Material.Wood, woodCol, true)
		end
	end

	-- Sloped tarp canopy roof
	makePart(
		m,
		"Canopy",
		Vector3.new(12.2, 0.25, 7.2),
		cf * CFrame.new(0, 7.9, 0) * CFrame.Angles(math.rad(-10), 0, 0),
		Enum.Material.Fabric,
		canopyColor,
		true
	)
	-- Front valance trim
	makePart(m, "Valance", Vector3.new(12.2, 0.9, 0.18), cf * CFrame.new(0, 7.9, -3.4), Enum.Material.Fabric, canopyColor, false)

	-- Sales counter + supply crates
	makePart(m, "CounterTop", Vector3.new(9.6, 0.4, 2.4), cf * CFrame.new(0, 3.1, -1.6), Enum.Material.WoodPlanks, woodCol, true)
	makePart(m, "CounterBase", Vector3.new(9.2, 2.9, 2.0), cf * CFrame.new(0, 1.45, -1.6), Enum.Material.Wood, Color3.fromRGB(92, 68, 48), true)
	makePart(m, "CrateA", Vector3.new(2.2, 2.0, 2.2), cf * CFrame.new(-3.2, 1.0, 1.2) * CFrame.Angles(0, math.rad(14), 0), Enum.Material.WoodPlanks, crateCol, true)
	makePart(m, "CrateB", Vector3.new(1.8, 1.6, 1.8), cf * CFrame.new(3.1, 0.8, 1.1) * CFrame.Angles(0, math.rad(-22), 0), Enum.Material.WoodPlanks, crateCol, true)
	makePart(m, "CrateTop", Vector3.new(1.5, 1.2, 1.5), cf * CFrame.new(-3.0, 2.6, 1.1) * CFrame.Angles(0, math.rad(-8), 0), Enum.Material.Metal, metalCol, true)
	makePart(m, "SupplyPack", Vector3.new(2.4, 0.9, 1.4), cf * CFrame.new(1.4, 3.75, -1.6) * CFrame.Angles(0, math.rad(8), 0), Enum.Material.Fabric, Color3.fromRGB(88, 96, 72), false)

	-- Hanging lantern controlled by DayNight state
	makePart(m, "LanternCord", Vector3.new(0.1, 1.1, 0.1), cf * CFrame.new(0, 7.2, -2.5), Enum.Material.Metal, metalCol, false)
	local bulb = makePart(m, "LanternBulb", Vector3.new(0.65, 0.85, 0.65), cf * CFrame.new(0, 6.45, -2.5), Enum.Material.Neon, lanternColor, false)
	local light = Instance.new("PointLight")
	light.Name = "HubNightLight"
	light.Color = lanternColor
	light.Brightness = 1.45
	light.Range = 24
	light.Shadows = false
	light.Enabled = false
	light.Parent = bulb
	CollectionService:AddTag(bulb, NIGHT_LANTERN_TAG)

	m.Parent = parent
	return m
end

local function buildCampfire(parent: Instance, name: string, pos: Vector3, isBurnBarrel: boolean): Model
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos)

	local fireOrigin: Part
	if isBurnBarrel then
		local drum = makePart(m, "BurnBarrel", Vector3.new(2.6, 3.4, 2.6), cf * CFrame.new(0, 1.7, 0), Enum.Material.CorrodedMetal, Color3.fromRGB(72, 54, 46), true)
		drum.Shape = Enum.PartType.Cylinder
		drum.CFrame = cf * CFrame.new(0, 1.7, 0) * CFrame.Angles(0, 0, math.rad(90))
		fireOrigin = makePart(m, "EmberCore", Vector3.new(1.8, 0.5, 1.8), cf * CFrame.new(0, 3.25, 0), Enum.Material.Neon, Color3.fromRGB(255, 128, 36), false)
	else
		-- Stone ring + crossed firewood logs
		for i = 0, 9 do
			local ang = (i / 10) * math.pi * 2
			local sx = math.cos(ang) * 2.5
			local sz = math.sin(ang) * 2.5
			makePart(m, "RingStone", Vector3.new(1.25, 0.9, 1.1), cf * CFrame.new(sx, 0.45, sz) * CFrame.Angles(0, -ang, 0), Enum.Material.Slate, Color3.fromRGB(102, 106, 110), true)
		end
		for i = 0, 3 do
			local ang = math.rad(i * 45 + 15)
			makePart(m, "FireLog", Vector3.new(3.4, 0.55, 0.55), cf * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, ang, math.rad(16)), Enum.Material.Wood, Color3.fromRGB(76, 52, 36), false)
		end
		fireOrigin = makePart(m, "EmberCore", Vector3.new(1.9, 0.4, 1.9), cf * CFrame.new(0, 0.45, 0), Enum.Material.Neon, Color3.fromRGB(255, 122, 32), false)
	end

	local fire = Instance.new("Fire")
	fire.Heat = 6
	fire.Size = 4.2
	fire.Color = Color3.fromRGB(255, 148, 42)
	fire.SecondaryColor = Color3.fromRGB(255, 76, 22)
	fire.Parent = fireOrigin

	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(130, 126, 122)
	smoke.Opacity = 0.22
	smoke.RiseVelocity = 4.5
	smoke.Size = 2.6
	smoke.Parent = fireOrigin

	local light = Instance.new("PointLight")
	light.Name = "CampfireLight"
	light.Color = Color3.fromRGB(255, 168, 86)
	light.Brightness = 2.2
	light.Range = 34
	light.Shadows = false
	light.Parent = fireOrigin

	-- Log benches around the fire
	for _, bAngDeg in { 20, 140, 260 } do
		local rad = math.rad(bAngDeg)
		local bPos = Vector3.new(math.cos(rad) * 6.4, 0.9, math.sin(rad) * 6.4)
		makePart(m, "BenchLog", Vector3.new(5.2, 1.2, 1.4), cf * CFrame.new(bPos) * CFrame.Angles(0, -rad + math.pi * 0.5, 0), Enum.Material.Wood, Color3.fromRGB(98, 72, 50), true)
	end

	CollectionService:AddTag(fireOrigin, CAMPFIRE_TAG)
	m.Parent = parent
	return m
end

local function buildBountyBoard(parent: Instance, name: string, pos: Vector3, yawDeg: number, title: string, accentColor: Color3): Model
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local postCol = Color3.fromRGB(78, 56, 40)
	local boardCol = Color3.fromRGB(48, 38, 32)
	makePart(m, "PostL", Vector3.new(0.65, 9.2, 0.65), cf * CFrame.new(-4.8, 4.6, 0), Enum.Material.Wood, postCol, true)
	makePart(m, "PostR", Vector3.new(0.65, 9.2, 0.65), cf * CFrame.new(4.8, 4.6, 0), Enum.Material.Wood, postCol, true)
	makePart(m, "Roof", Vector3.new(11.4, 0.4, 3.2), cf * CFrame.new(0, 9.3, 0) * CFrame.Angles(math.rad(-10), 0, 0), Enum.Material.CorrodedMetal, Color3.fromRGB(68, 74, 82), true)

	local board = makePart(m, "BoardFace", Vector3.new(9.2, 5.4, 0.45), cf * CFrame.new(0, 5.8, 0), Enum.Material.WoodPlanks, boardCol, true)

	local sg = Instance.new("SurfaceGui")
	sg.Name = "BountyBoardGui"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.Parent = board

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 18, 26)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(10, 6)
	header.Size = UDim2.new(1, -20, 0, 34)
	header.BackgroundTransparency = 1
	header.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	header.TextSize = 24
	header.TextColor3 = accentColor
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Text = title
	header.Parent = bg

	local body = Instance.new("TextLabel")
	body.Name = "BountyListBody"
	body.Position = UDim2.fromOffset(10, 44)
	body.Size = UDim2.new(1, -20, 1, -54)
	body.BackgroundTransparency = 1
	body.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
	body.TextSize = 16
	body.TextColor3 = Color3.fromRGB(228, 234, 242)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextWrapped = true
	body.Text = "No Outlaws right now."
	body.Parent = bg

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HubBountyPrompt"
	prompt.ObjectText = title
	prompt.ActionText = "Track an Outlaw"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.0
	prompt.MaxActivationDistance = 12.0
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	CollectionService:AddTag(prompt, BOUNTY_PROMPT_TAG)

	m.Parent = parent
	return m
end

local function buildDuelRing(
	parent: Instance,
	name: string,
	pos: Vector3,
	yawDeg: number,
	ringSize: number,
	title: string,
	accentColor: Color3,
	isUnderground: boolean
): Model
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local half = ringSize * 0.5

	-- Packed dirt / timber ring floor
	local floorCol = if isUnderground then Color3.fromRGB(78, 62, 50) else Color3.fromRGB(112, 98, 78)
	makePart(m, "RingFloor", Vector3.new(ringSize, 0.45, ringSize), cf * CFrame.new(0, 0.22, 0), Enum.Material.Sand, floorCol, true)

	-- Sandbag perimeter walls with open front entrance
	local wallCol = if isUnderground then Color3.fromRGB(88, 74, 62) else Color3.fromRGB(136, 122, 96)
	makePart(m, "WallBack", Vector3.new(ringSize, 2.2, 1.4), cf * CFrame.new(0, 1.1, half), Enum.Material.Fabric, wallCol, true)
	makePart(m, "WallLeft", Vector3.new(1.4, 2.2, ringSize), cf * CFrame.new(-half, 1.1, 0), Enum.Material.Fabric, wallCol, true)
	makePart(m, "WallRight", Vector3.new(1.4, 2.2, ringSize), cf * CFrame.new(half, 1.1, 0), Enum.Material.Fabric, wallCol, true)
	local sideSeg = (ringSize - 7.0) * 0.5
	makePart(m, "WallFrontL", Vector3.new(sideSeg, 2.2, 1.4), cf * CFrame.new(-(half - sideSeg * 0.5), 1.1, -half), Enum.Material.Fabric, wallCol, true)
	makePart(m, "WallFrontR", Vector3.new(sideSeg, 2.2, 1.4), cf * CFrame.new(half - sideSeg * 0.5, 1.1, -half), Enum.Material.Fabric, wallCol, true)

	-- Corner floodlight / torch posts
	local lampCol = if isUnderground then Color3.fromRGB(255, 108, 48) else Color3.fromRGB(255, 228, 174)
	for _, cx in { -half, half } do
		for _, cz in { -half, half } do
			makePart(m, "CornerPost", Vector3.new(0.55, 10.5, 0.55), cf * CFrame.new(cx, 5.25, cz), Enum.Material.Metal, Color3.fromRGB(60, 66, 74), true)
			local head = makePart(m, "RingLamp", Vector3.new(0.9, 0.6, 0.9), cf * CFrame.new(cx, 10.4, cz), Enum.Material.Neon, lampCol, false)
			local pt = Instance.new("PointLight")
			pt.Name = "HubNightLight"
			pt.Color = lampCol
			pt.Brightness = 1.6
			pt.Range = 28
			pt.Shadows = false
			pt.Enabled = false
			pt.Parent = head
			CollectionService:AddTag(head, NIGHT_LANTERN_TAG)
		end
	end

	-- Entrance overhead sign + interactive sparring/duel post
	makePart(m, "GatePostL", Vector3.new(0.6, 9.5, 0.6), cf * CFrame.new(-3.8, 4.75, -half), Enum.Material.Metal, Color3.fromRGB(64, 70, 78), true)
	makePart(m, "GatePostR", Vector3.new(0.6, 9.5, 0.6), cf * CFrame.new(3.8, 4.75, -half), Enum.Material.Metal, Color3.fromRGB(64, 70, 78), true)
	local signBoard = makePart(m, "RingSign", Vector3.new(9.0, 2.0, 0.35), cf * CFrame.new(0, 8.8, -half), Enum.Material.Metal, Color3.fromRGB(20, 24, 32), false)
	for _, faceId in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 32
		sg.Parent = signBoard
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
		lbl.BorderSizePixel = 0
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		lbl.TextScaled = true
		lbl.TextColor3 = accentColor
		lbl.Text = title
		lbl.Parent = sg
	end

	local bellPost = makePart(m, "DuelBellPost", Vector3.new(1.2, 4.0, 1.2), cf * CFrame.new(4.8, 2.0, -half - 1.2), Enum.Material.Wood, Color3.fromRGB(92, 68, 48), true)
	bellPost:SetAttribute("IsUndergroundRing", isUnderground)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HubDuelRingPrompt"
	prompt.ObjectText = title
	prompt.ActionText = if isUnderground then "Ring Fight Bell (Lawless Duel)" else "Prepare for Sparring (Refill Stamina)"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.0
	prompt.MaxActivationDistance = 12.0
	prompt.RequiresLineOfSight = false
	prompt.Parent = bellPost
	CollectionService:AddTag(prompt, DUEL_RING_PROMPT_TAG)

	m.Parent = parent
	return m
end

local function createR15GuardModel(spec: GuardSpec): Model?
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = spec.SkinTone
	desc.LeftArmColor = spec.SkinTone
	desc.RightArmColor = spec.SkinTone
	desc.TorsoColor = spec.UniformColor
	desc.LeftLegColor = Color3.fromRGB(36, 40, 46)
	desc.RightLegColor = Color3.fromRGB(36, 40, 46)
	desc.Face = spec.FaceId
	desc.HairAccessory = tostring(spec.HairId)

	local ok, created = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not created then
		ok, created = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
	end
	if ok and created and created:IsA("Model") then
		return created
	end
	return nil
end

local function addGuardOutfitAccent(model: Model, upperTorso: BasePart, spec: GuardSpec)
	local function weldProp(name: string, size: Vector3, offset: CFrame, col: Color3, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = col
		p.Material = mat
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = upperTorso.CFrame * offset
		p.Parent = model
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = upperTorso
		wc.Part1 = p
		wc.Parent = p
	end

	-- Match ShelterStoreService tactical chest rig + role-colored insignia
	weldProp("TacVest", Vector3.new(2.08, 1.22, 1.18), CFrame.new(0, 0.05, 0), spec.ArmorColor, Enum.Material.Fabric)
	weldProp("DutyBelt", Vector3.new(2.02, 0.22, 1.12), CFrame.new(0, -0.46, 0), Color3.fromRGB(30, 32, 36), Enum.Material.Fabric)
	weldProp("RolePatch", Vector3.new(0.42, 0.16, 0.08), CFrame.new(0.50, 0.34, -0.61), spec.AccentColor, Enum.Material.Neon)
	if spec.Id == "Guard_SparringMaster" or spec.Id == "Outlaw_FightPitBoss" then
		-- Duel referee shoulder bars so fighters spot the ring announcer immediately
		weldProp("RefStripeL", Vector3.new(0.18, 0.52, 0.10), CFrame.new(-0.82, 0.52, -0.58), spec.AccentColor, Enum.Material.Neon)
		weldProp("RefStripeR", Vector3.new(0.18, 0.52, 0.10), CFrame.new(0.82, 0.52, -0.58), spec.AccentColor, Enum.Material.Neon)
	end
end

local function spawnGuardNpc(spec: GuardSpec, parentFolder: Instance, ignoreFolder: Instance?, orderIdx: number): Model
	local baseY = if spec.Hub == "SafeShelter" then 92.0 else -9.7
	local gy = groundAt(spec.PosXZ.X, spec.PosXZ.Y, baseY, ignoreFolder)
	local rootCF = CFrame.new(spec.PosXZ.X, gy + 3.0, spec.PosXZ.Y) * CFrame.Angles(0, math.rad(spec.YawDeg), 0)

	local model = createR15GuardModel(spec)
	if not model then
		-- Minimal offline fallback if Roblox catalog/description creation fails
		model = Instance.new("Model")
		local fallbackHrp = Instance.new("Part")
		fallbackHrp.Name = "HumanoidRootPart"
		fallbackHrp.Size = Vector3.new(2, 2, 1)
		fallbackHrp.Transparency = 1
		fallbackHrp.Parent = model
		local fallbackTorso = Instance.new("Part")
		fallbackTorso.Name = "UpperTorso"
		fallbackTorso.Size = Vector3.new(2, 1.8, 1)
		fallbackTorso.Color = spec.UniformColor
		fallbackTorso.Parent = model
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = fallbackHrp
		wc.Part1 = fallbackTorso
		wc.Parent = fallbackTorso
		local fallbackHead = Instance.new("Part")
		fallbackHead.Name = "Head"
		fallbackHead.Size = Vector3.new(1.2, 1.2, 1.2)
		fallbackHead.CFrame = CFrame.new(0, 1.5, 0)
		fallbackHead.Parent = model
		local hwc = Instance.new("WeldConstraint")
		hwc.Part0 = fallbackTorso
		hwc.Part1 = fallbackHead
		hwc.Parent = fallbackHead
		local fHum = Instance.new("Humanoid")
		fHum.Parent = model
		model.PrimaryPart = fallbackHrp
	end

	model.Name = "HubGuard_" .. spec.Id
	model:SetAttribute("InvulnerableNpc", true)
	model:SetAttribute("HubGuardId", spec.Id)

	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = (model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or hrp) :: BasePart?
	local head = (model:FindFirstChild("Head") or torso or hrp) :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hrp or not torso or not head or not hum then
		model:Destroy()
		error("HubPopulatorService: failed to initialize R15 NPC parts for " .. spec.Id)
	end

	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			-- Keep CanQuery false so bullets, melee raycasts, and Focus Scan pass straight through guards
			desc.CanQuery = false
			if desc ~= hrp then
				desc.Massless = true
			end
		end
	end

	model:PivotTo(rootCF)
	addGuardOutfitAccent(model, torso, spec)

	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.MaxHealth = math.huge
	hum.Health = math.huge
	hum.BreakJointsOnDeath = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.AutoRotate = false

	-- Pin guard cleanly at their post via AlignPosition/AlignOrientation (never anchor HRP)
	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "GuardPinAtt"
	rootAtt.Parent = hrp

	local alignPos = Instance.new("AlignPosition")
	alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
	alignPos.Attachment0 = rootAtt
	alignPos.Position = rootCF.Position
	alignPos.MaxForce = 1e6
	alignPos.Responsiveness = 120
	alignPos.RigidityEnabled = true
	alignPos.Parent = hrp

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.CFrame = rootCF
	alignOri.MaxTorque = 1e6
	alignOri.Responsiveness = 120
	alignOri.RigidityEnabled = true
	alignOri.Parent = hrp

	local bb = Instance.new("BillboardGui")
	bb.Name = "GuardNameplate"
	bb.Size = UDim2.fromOffset(170, 38)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.MaxDistance = 28
	bb.AlwaysOnTop = false
	bb.Adornee = head
	bb.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(12, 13, 15)
	bg.BackgroundTransparency = 0.14
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local stroke = Instance.new("UIStroke")
	stroke.Color = spec.AccentColor
	stroke.Thickness = 1.3
	stroke.Transparency = 0.2
	stroke.Parent = bg

	local nLbl = Instance.new("TextLabel")
	nLbl.Position = UDim2.fromOffset(6, 3)
	nLbl.Size = UDim2.new(1, -12, 0, 17)
	nLbl.BackgroundTransparency = 1
	nLbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	nLbl.TextSize = 14
	nLbl.TextColor3 = Color3.fromRGB(243, 247, 252)
	nLbl.Text = spec.Name
	nLbl.Parent = bg

	local rLbl = Instance.new("TextLabel")
	rLbl.Position = UDim2.fromOffset(6, 20)
	rLbl.Size = UDim2.new(1, -12, 0, 14)
	rLbl.BackgroundTransparency = 1
	rLbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
	rLbl.TextSize = 12
	rLbl.TextColor3 = spec.AccentColor
	rLbl.Text = string.upper(spec.Role)
	rLbl.Parent = bg

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HubGuardTalkPrompt"
	prompt.ObjectText = spec.Name .. " (" .. spec.Role .. ")"
	prompt.ActionText = "Talk"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.0
	prompt.MaxActivationDistance = 12.0
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso

	prompt.Triggered:Connect(function(player: Player)
		local idx = (guardQuoteCursor[spec.Id] or 0) % #spec.Quotes + 1
		guardQuoteCursor[spec.Id] = idx
		sendToast(player, "Info", spec.Name .. ": " .. spec.Quotes[idx])
	end)

	model.PrimaryPart = hrp
	model.Parent = parentFolder
	guardModelsById[spec.Id] = model

	task.defer(function()
		if not model.Parent or not hum.Parent then
			return
		end
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = hum
		local idleAnim = Instance.new("Animation")
		idleAnim.AnimationId = ShelterStoreConfig.NpcIdleAnimationId
		local okTrack, track = pcall(function()
			return animator:LoadAnimation(idleAnim)
		end)
		if okTrack and track then
			track.Priority = Enum.AnimationPriority.Idle
			track.Looped = true
			track:Play(0.25)
			track.TimePosition = (orderIdx * 0.29) % 1.6
		end
	end)

	return model
end

local function showRefereeAnnouncement(guardId: string, text: string, accentColor: Color3)
	local model = guardModelsById[guardId]
	if not model or not model.Parent then
		return
	end
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end

	local old = head:FindFirstChild("RefereeAnnouncementGui")
	if old then
		old:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "RefereeAnnouncementGui"
	bb.Size = UDim2.fromOffset(360, 56)
	bb.StudsOffset = Vector3.new(0, 4.1, 0)
	bb.MaxDistance = 75
	bb.AlwaysOnTop = true
	bb.Adornee = head
	bb.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(12, 13, 15)
	bg.BackgroundTransparency = 0.08
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 1.6
	stroke.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(10, 6)
	lbl.Size = UDim2.new(1, -20, 1, -12)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	lbl.TextSize = 14
	lbl.TextWrapped = true
	lbl.TextColor3 = Color3.fromRGB(245, 248, 252)
	lbl.Text = text
	lbl.Parent = bg

	refereeBubbleSeqById[guardId] = (refereeBubbleSeqById[guardId] or 0) + 1
	local mySeq = refereeBubbleSeqById[guardId]
	task.delay(6.5, function()
		if refereeBubbleSeqById[guardId] == mySeq and bb.Parent then
			bb:Destroy()
		end
	end)
end

local function restoreDuelFighter(char: Model)
	char:SetAttribute(SurvivalTypes.Attributes.BeingCarriedBy, nil)
	char:SetAttribute(SurvivalTypes.Attributes.BeingTreatedBy, nil)
	char:SetAttribute(SurvivalTypes.Attributes.DuelStamina, 100)
	RagdollRigSetup.SetCharacterMode(char, "ActiveWalk")
	LimbHealthService.ResetCharacterHealth(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum.Health = hum.MaxHealth
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function teleportOutOfRing(char: Model, player: Player, exitCF: CFrame)
	for _, pName in { "HumanoidRootPart", "UpperTorso", "LowerTorso" } do
		local part = char:FindFirstChild(pName)
		if part and part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	char:PivotTo(exitCF)
	char:SetAttribute("InDuelRingId", "")
	player:SetAttribute("InDuelRingId", "")
end

local function registerHubDuelRings(areaSafe: Folder, areaSmuggler: Folder)
	table.clear(duelRingsById)

	local function registerFromModel(
		folder: Instance?,
		ringId: string,
		title: string,
		accentColor: Color3,
		isUnderground: boolean,
		refereeGuardId: string,
		fallbackPos: Vector3,
		fallbackYawDeg: number,
		fallbackSize: number
	)
		local floor = if folder then folder:FindFirstChild("RingFloor", true) else nil
		local model = if folder then folder:FindFirstChild(ringId) else nil
		local ringFloor = if model then model:FindFirstChild("RingFloor") else floor
		local baseCF: CFrame
		local ringSize: number
		if ringFloor and ringFloor:IsA("BasePart") then
			baseCF = ringFloor.CFrame * CFrame.new(0, 4.5, 0)
			ringSize = math.max(ringFloor.Size.X, ringFloor.Size.Z)
		else
			baseCF = CFrame.new(fallbackPos + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, math.rad(fallbackYawDeg), 0)
			ringSize = fallbackSize
		end

		local half = ringSize * 0.5
		local exitWorldRaw = (baseCF * CFrame.new(0, -4.5, -half - 4.8)).Position
		local exitY = groundAt(exitWorldRaw.X, exitWorldRaw.Z, exitWorldRaw.Y, folder)
		local lookTarget = Vector3.new(baseCF.Position.X, exitY + 3.0, baseCF.Position.Z)
		local exitCF = CFrame.lookAt(Vector3.new(exitWorldRaw.X, exitY + 3.0, exitWorldRaw.Z), lookTarget)

		local def: DuelRingRuntime = {
			Id = ringId,
			Title = title,
			CFrame = baseCF,
			HalfSize = Vector3.new(half - 0.1, 10.0, half - 0.1),
			ExitCFrame = exitCF,
			AccentColor = accentColor,
			IsUnderground = isUnderground,
			RefereeGuardId = refereeGuardId,
		}
		duelRingsById[ringId] = def
		ZoneService.RegisterDuelRing({
			Id = def.Id,
			CFrame = def.CFrame,
			HalfSize = def.HalfSize,
		})
	end

	local safeFolder = areaSafe:FindFirstChild(HUB_FOLDER_SAFE)
	local smugglerFolder = areaSmuggler:FindFirstChild(HUB_FOLDER_SMUGGLER)
	local safeY = groundAt(48, 2766, 92.0, safeFolder)
	local smugglerY = groundAt(2196, 518, -9.7, smugglerFolder)

	registerFromModel(
		safeFolder,
		"SafeShelterSparringPit",
		"Safe Shelter Sparring Pit",
		Color3.fromRGB(238, 164, 58),
		false,
		"Guard_SparringMaster",
		Vector3.new(48, safeY, 2766),
		90,
		22
	)
	registerFromModel(
		smugglerFolder,
		"SmugglerFightPit",
		"Underground Fight Pit",
		Color3.fromRGB(226, 85, 85),
		true,
		"Outlaw_FightPitBoss",
		Vector3.new(2196, smugglerY, 518),
		180,
		20
	)
end

local function isCharacterDefeatedInDuel(char: Model, hum: Humanoid): boolean
	if hum.Health <= 15 then
		return true
	end
	if char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
	then
		return true
	end
	local isDowned = LimbHealthService.IsDowned(char)
	if isDowned then
		return true
	end
	if LimbHealthService.IsTracked(char) and LimbHealthService.GetVitality(char) <= 12 then
		return true
	end
	return false
end

local function stepDuelRings()
	local now = os.clock()
	local ringOccupants: { [string]: { { Player: Player, Char: Model, Hum: Humanoid } } } = {}

	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not char or not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
			if char then
				char:SetAttribute("InDuelRingId", "")
			end
			player:SetAttribute("InDuelRingId", "")
			continue
		end

		local ringId = ZoneService.GetDuelRingAt(hrp.Position) or ""
		if char:GetAttribute("InDuelRingId") ~= ringId then
			char:SetAttribute("InDuelRingId", ringId)
		end
		if player:GetAttribute("InDuelRingId") ~= ringId then
			player:SetAttribute("InDuelRingId", ringId)
		end

		if ringId ~= "" then
			local list = ringOccupants[ringId]
			if not list then
				list = {}
				ringOccupants[ringId] = list
			end
			table.insert(list, { Player = player, Char = char, Hum = hum })
		end
	end

	for ringId, list in ringOccupants do
		local ring = duelRingsById[ringId]
		if not ring then
			continue
		end
		for _, fighter in list do
			local loser = fighter.Player
			if now < (duelMatchCooldownUntil[loser] or 0) then
				continue
			end
			if not isCharacterDefeatedInDuel(fighter.Char, fighter.Hum) then
				continue
			end

			-- Resolve opponent: prefer last attacker, fallback to another living fighter in the same ring
			local winner: Player? = nil
			local lastAttacker = LimbHealthService.GetLastAttacker(fighter.Char)
			if lastAttacker and lastAttacker ~= loser and lastAttacker.Parent and lastAttacker.Character then
				local lastRing = ZoneService.GetCharacterDuelRingId(lastAttacker.Character)
				if lastRing == ringId then
					winner = lastAttacker
				end
			end
			if not winner then
				for _, other in list do
					if other.Player ~= loser and other.Hum.Health > 0 then
						winner = other.Player
						break
					end
				end
			end

			duelMatchCooldownUntil[loser] = now + 1.5
			restoreDuelFighter(fighter.Char)
			teleportOutOfRing(fighter.Char, loser, ring.ExitCFrame)

			if winner and winner.Character then
				duelMatchCooldownUntil[winner] = now + 1.5
				restoreDuelFighter(winner.Character)

				local loId = math.min(winner.UserId, loser.UserId)
				local hiId = math.max(winner.UserId, loser.UserId)
				local pairKey = tostring(loId) .. ":" .. tostring(hiId)
				local byPair = duelRingScores[ringId]
				if not byPair then
					byPair = {}
					duelRingScores[ringId] = byPair
				end
				local tally = byPair[pairKey]
				if not tally then
					tally = {}
					byPair[pairKey] = tally
				end
				tally[winner.UserId] = (tally[winner.UserId] or 0) + 1
				local winScore = tally[winner.UserId] or 1
				local loseScore = tally[loser.UserId] or 0

				local announcement = string.format(
					"Pemenangnya adalah @%s dengan skor %d - %d!",
					winner.Name,
					winScore,
					loseScore
				)
				showRefereeAnnouncement(ring.RefereeGuardId, announcement, ring.AccentColor)

				if remotesRef then
					remotesRef.DuelEvent:FireClient(winner, "DuelRingResult", "Win", "@" .. loser.Name, winScore, loseScore, ring.Title)
					remotesRef.DuelEvent:FireClient(loser, "DuelRingResult", "Lose", "@" .. winner.Name, loseScore, winScore, ring.Title)
				end

				-- Notify both fighters and nearby hub spectators
				for _, p in Players:GetPlayers() do
					local pc = p.Character
					local pHrp = if pc then pc:FindFirstChild("HumanoidRootPart") else nil
					if p == winner or p == loser or (pHrp and pHrp:IsA("BasePart") and (pHrp.Position - ring.CFrame.Position).Magnitude <= 90.0) then
						local cat = if p == loser then "Danger" else "Safe"
						sendToast(p, cat, announcement)
					end
				end
			end
			break
		end
	end
end

local function buildStaticHubProps()
	local areaSafe = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SafeShelter)
	local areaSmuggler = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SmugglerCamp)

	local oldSafe = areaSafe:FindFirstChild(HUB_FOLDER_SAFE)
	if oldSafe then
		oldSafe:Destroy()
	end
	local safeFolder = Instance.new("Folder")
	safeFolder.Name = HUB_FOLDER_SAFE
	safeFolder:SetAttribute("HubLayoutVersion", HUB_LAYOUT_VERSION)
	safeFolder.Parent = areaSafe

	local safeStalls = {
		{ Name = "SafeMarket_West1", X = -48, Z = 2766, Yaw = -90, Color = Color3.fromRGB(78, 114, 86) },
		{ Name = "SafeMarket_West2", X = -48, Z = 2825, Yaw = -90, Color = Color3.fromRGB(168, 108, 56) },
		{ Name = "SafeMarket_West3", X = -64, Z = 2825, Yaw = 0, Color = Color3.fromRGB(64, 96, 128) },
		{ Name = "SafeMarket_East1", X = 42, Z = 2825, Yaw = 90, Color = Color3.fromRGB(152, 126, 78) },
		{ Name = "SafeMarket_East2", X = 60, Z = 2825, Yaw = 0, Color = Color3.fromRGB(78, 114, 86) },
		{ Name = "SafeMarket_East3", X = 98, Z = 2766, Yaw = 90, Color = Color3.fromRGB(168, 108, 56) },
	}
	for _, s in safeStalls do
		local y = groundAt(s.X, s.Z, 92.0, safeFolder)
		buildMarketStall(safeFolder, s.Name, Vector3.new(s.X, y, s.Z), s.Yaw, s.Color, Color3.fromRGB(255, 214, 148), false)
	end

	-- Courtyard & North Gate campfires (placed clear of PerkBench & Artisan Workbench)
	local cf1Y = groundAt(-16, 2808, 92.0, safeFolder)
	buildCampfire(safeFolder, "Campfire_SafeCourtyard", Vector3.new(-16, cf1Y, 2808), false)
	local cf2Y = groundAt(-24, 2722, 90.0, safeFolder)
	buildCampfire(safeFolder, "Campfire_NorthGate", Vector3.new(-24, cf2Y, 2722), false)

	-- Safe Shelter Courtyard Bounty Board & Legal Sparring Pit (clear of EastMunitionsTent at 48, 2736)
	local bbY = groundAt(18, 2742, 92.0, safeFolder)
	buildBountyBoard(safeFolder, "SafeShelterBountyBoard", Vector3.new(18, bbY, 2742), 180, "WALL WARDEN BOUNTY BOARD", Color3.fromRGB(238, 164, 58))
	local ringY = groundAt(48, 2766, 92.0, safeFolder)
	buildDuelRing(safeFolder, "SafeShelterSparringPit", Vector3.new(48, ringY, 2766), 90, 22, "SAFE SHELTER SPARRING PIT", Color3.fromRGB(90, 165, 219), false)

	-- Smuggler Camp living props
	local oldSmuggler = areaSmuggler:FindFirstChild(HUB_FOLDER_SMUGGLER)
	if oldSmuggler then
		oldSmuggler:Destroy()
	end
	local smugglerFolder = Instance.new("Folder")
	smugglerFolder.Name = HUB_FOLDER_SMUGGLER
	smugglerFolder:SetAttribute("HubLayoutVersion", HUB_LAYOUT_VERSION)
	smugglerFolder.Parent = areaSmuggler

	local smugglerStalls = {
		{ Name = "SmugglerStall_North", X = 2164, Z = 540, Yaw = -65, Color = Color3.fromRGB(78, 66, 56) },
		{ Name = "SmugglerStall_East1", X = 2224, Z = 536, Yaw = 120, Color = Color3.fromRGB(104, 52, 46) },
		{ Name = "SmugglerStall_East2", X = 2238, Z = 572, Yaw = 90, Color = Color3.fromRGB(62, 68, 56) },
		{ Name = "SmugglerStall_South", X = 2228, Z = 638, Yaw = 145, Color = Color3.fromRGB(94, 62, 44) },
	}
	for _, s in smugglerStalls do
		local y = groundAt(s.X, s.Z, -9.7, smugglerFolder)
		buildMarketStall(smugglerFolder, s.Name, Vector3.new(s.X, y, s.Z), s.Yaw, s.Color, Color3.fromRGB(255, 132, 62), true)
	end

	local scf1Y = groundAt(2194, 578, -9.7, smugglerFolder)
	buildCampfire(smugglerFolder, "Campfire_SmugglerCenter", Vector3.new(2194, scf1Y, 578), true)
	local scf2Y = groundAt(2172, 518, -9.7, smugglerFolder)
	buildCampfire(smugglerFolder, "Campfire_SmugglerSouth", Vector3.new(2172, scf2Y, 518), false)

	local sbbY = groundAt(2166, 566, -9.7, smugglerFolder)
	buildBountyBoard(smugglerFolder, "SmugglerBountyBoard", Vector3.new(2166, sbbY, 566), -45, "OUTLAW BOUNTY LEDGER", Color3.fromRGB(226, 85, 85))
	local sringY = groundAt(2196, 518, -9.7, smugglerFolder)
	buildDuelRing(smugglerFolder, "SmugglerFightPit", Vector3.new(2196, sringY, 518), 180, 20, "UNDERGROUND FIGHT PIT", Color3.fromRGB(226, 85, 85), true)
end

local function syncNightLanterns()
	local isNight = Lighting:GetAttribute(DayNightConfig.Attributes.IsNight) == true
		or Lighting:GetAttribute(DayNightConfig.Attributes.DayPhase) == "Night"
	for _, inst in CollectionService:GetTagged(NIGHT_LANTERN_TAG) do
		local light = inst:FindFirstChild("HubNightLight")
		if light and light:IsA("PointLight") then
			light.Enabled = isNight
		end
	end
end

local function refreshBountyBoards()
	local bounties = BountyCrimeService.GetActiveBounties()
	local text: string
	if #bounties == 0 then
		text = "No Outlaws right now."
	else
		local lines = { "OUTLAWS:" }
		for i = 1, math.min(5, #bounties) do
			local b = bounties[i]
			table.insert(lines, string.format("%d. %s  |  WANTED Lv.%d  |  %d GOLD", i, b.PlayerName, b.WantedLevel, b.BountyGold))
		end
		text = table.concat(lines, "\n")
	end
	for _, lbl in bountyTextLabels do
		if lbl.Parent then
			lbl.Text = text
		end
	end
end

local function bindInteractiveHubElements()
	table.clear(bountyTextLabels)
	table.clear(campfireCenters)

	for _, firePart in CollectionService:GetTagged(CAMPFIRE_TAG) do
		if firePart:IsA("BasePart") then
			table.insert(campfireCenters, firePart.Position)
		end
	end

	for _, prompt in CollectionService:GetTagged(BOUNTY_PROMPT_TAG) do
		if prompt:IsA("ProximityPrompt") and not boundPrompts[prompt] then
			boundPrompts[prompt] = true
			prompt.ActionText = "Track an Outlaw"
			local board = prompt.Parent
			if board then
				local body = board:FindFirstChild("BountyListBody", true)
				if body and body:IsA("TextLabel") then
					table.insert(bountyTextLabels, body)
				end
			end
			prompt.Triggered:Connect(function(player: Player)
				if board and board:IsA("BasePart") then
					OutlawService.OpenBoard(player, board.Position)
				end
			end)
		end
	end

	for _, prompt in CollectionService:GetTagged(DUEL_RING_PROMPT_TAG) do
		if prompt:IsA("ProximityPrompt") and not boundPrompts[prompt] then
			boundPrompts[prompt] = true
			prompt.Triggered:Connect(function(player: Player)
				local char = player.Character
				if char then
					char:SetAttribute(SurvivalTypes.Attributes.DuelStamina, 100)
				end
				local isUnderground = prompt.Parent ~= nil and prompt.Parent:GetAttribute("IsUndergroundRing") == true
				if isUnderground then
					sendToast(player, "Danger", "Underground Fight Pit bell rung! Lawless PvP active. Stamina topped off.")
				else
					sendToast(player, "Safe", "Sparring Pit ready: Stamina restored to 100%. Practice guard & parry safely inside the wall.")
				end
			end)
		end
	end
end

function HubPopulatorService.BuildInEditor()
	buildStaticHubProps()
	syncNightLanterns()
end

function HubPopulatorService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes

	task.spawn(function()
		local areaSafe = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SafeShelter)
		local areaSmuggler = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SmugglerCamp)

		local existingSafe = areaSafe:FindFirstChild(HUB_FOLDER_SAFE)
		local existingSmuggler = areaSmuggler:FindFirstChild(HUB_FOLDER_SMUGGLER)
		local needsRebuild = not existingSafe
			or existingSafe:GetAttribute("HubLayoutVersion") ~= HUB_LAYOUT_VERSION
			or not existingSmuggler
			or existingSmuggler:GetAttribute("HubLayoutVersion") ~= HUB_LAYOUT_VERSION
		if needsRebuild then
			buildStaticHubProps()
		end

		bindInteractiveHubElements()
		syncNightLanterns()
		refreshBountyBoards()
		registerHubDuelRings(areaSafe, areaSmuggler)

		Lighting:GetAttributeChangedSignal(DayNightConfig.Attributes.IsNight):Connect(syncNightLanterns)
		Lighting:GetAttributeChangedSignal(DayNightConfig.Attributes.DayPhase):Connect(syncNightLanterns)

		-- Spawn live Guard & Referee NPCs (runtime only so AlignPosition/Humanoid stays active)
		table.clear(guardModelsById)
		local guardFolder = Workspace:FindFirstChild("HubGuardNpcs")
		if guardFolder then
			guardFolder:Destroy()
		end
		guardFolder = Instance.new("Folder")
		guardFolder.Name = "HubGuardNpcs"
		guardFolder.Parent = Workspace

		for idx, spec in GUARD_SPECS do
			local hubFolder = if spec.Hub == "SafeShelter"
				then areaSafe:FindFirstChild(HUB_FOLDER_SAFE)
				else areaSmuggler:FindFirstChild(HUB_FOLDER_SMUGGLER)
			spawnGuardNpc(spec, guardFolder :: Instance, hubFolder, idx)
		end

		Players.PlayerRemoving:Connect(function(player: Player)
			duelMatchCooldownUntil[player] = nil
		end)

		-- Periodic bounty board refresh, duel ring match enforcement, + passive campfire warmth stamina recovery
		local bountyAccum = 0.0
		local warmthAccum = 0.0
		RunService.Heartbeat:Connect(function(dt: number)
			stepDuelRings()

			bountyAccum += dt
			if bountyAccum >= 4.0 then
				bountyAccum = 0.0
				refreshBountyBoards()
			end

			warmthAccum += dt
			if warmthAccum >= 1.0 then
				warmthAccum = 0.0
				for _, player in Players:GetPlayers() do
					local char = player.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
					if char and hrp and hrp:IsA("BasePart") then
						local nearFire = false
						for _, firePos in campfireCenters do
							if (hrp.Position - firePos).Magnitude <= 14.0 then
								nearFire = true
								break
							end
						end
						if char:GetAttribute("NearHubCampfire") ~= nearFire then
							char:SetAttribute("NearHubCampfire", nearFire)
						end
						if nearFire then
							local curStam = char:GetAttribute(SurvivalTypes.Attributes.DuelStamina)
							if typeof(curStam) == "number" and curStam < 100 then
								char:SetAttribute(SurvivalTypes.Attributes.DuelStamina, math.min(100, curStam + 8))
							end
						end
					end
				end
			end
		end)
	end)
end

return HubPopulatorService
