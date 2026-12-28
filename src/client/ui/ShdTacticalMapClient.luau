--!strict
-- SHD Tactical Minimap HUD (native 4K semi-3D geologic atlas + live XYZ + triangle player) & Big Map ([M]) with Grid & Waypoints.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local ATTR = SurvivalTypes.Attributes

type MapPoiDef = {
	Id: string,
	Name: string,
	ShortCode: string,
	ZoneTag: string,
	Pos: Vector2, -- (X, Z)
	Radius: number,
	Color: Color3,
	DangerHint: string,
	LootHint: string,
}

type WaypointState = {
	Pos: Vector2, -- World (X, Z)
	Label: string,
	Color: Color3,
}

local ShdTacticalMapClient = {}

local started = false
local bigMapOpen = false
local mapZoom = 1.0
local mapPan = Vector2.zero
local selectedPoiId = "SafeShelter"
local activeWaypoint: WaypointState? = nil

local setBigMapOpenFn: ((boolean) -> ())? = nil

-- Native 4096x4096 (4x4 grid of 1024x1024 tiles) semi-3D geologic South Jakarta map Decals
local MAP_DECAL_4K: { [string]: number } = {
	r0c0 = 126466368336640,
	r0c1 = 128633633373167,
	r0c2 = 123746334977884,
	r0c3 = 119015436220079,
	r1c0 = 95298869372839,
	r1c1 = 86419861804396,
	r1c2 = 105347966843015,
	r1c3 = 113023627019539,
	r2c0 = 140263892372831,
	r2c1 = 88495677455448,
	r2c2 = 70747544955846,
	r2c3 = 133656064008089,
	r3c0 = 75734882423312,
	r3c1 = 84828288028457,
	r3c2 = 86957394841247,
	r3c3 = 108116880972692,
}

local HALF_WORLD = JakartaTerrainData.HalfSizeStuds -- 4096.0
local FULL_WORLD = JakartaTerrainData.WorldSizeStuds -- 8192.0
local MAP_CANVAS_SIZE = 760

-- Canonical World POIs derived from JakartaTerrainData.Anchors
local A = JakartaTerrainData.Anchors
local POIS: { MapPoiDef } = {
	{
		Id = "SafeShelter",
		Name = "Safe Shelter (Tanjung Barat)",
		ShortCode = "BASE",
		ZoneTag = "RING 0 // SAFE ZONE",
		Pos = Vector2.new(A.SafeShelter.X, A.SafeShelter.Z),
		Radius = A.SafeShelter.Radius,
		Color = C.SafeEmerald,
		DangerHint = "PvP Disabled. Passive healing, Artisan Workbench, Smelter & Distillery, Molding Press, and Mastery Respec.",
		LootHint = "Safe Stash Banking, Medical Refill, and 3-Stage Weapon Forging.",
	},
	{
		Id = "GatePlaza",
		Name = "North Gate Plaza",
		ShortCode = "GATE",
		ZoneTag = "RING 0 // CHECKPOINT",
		Pos = Vector2.new(A.GatePlaza.X, A.GatePlaza.Z),
		Radius = A.GatePlaza.Radius,
		Color = C.SafeEmerald,
		DangerHint = "Watchtower perimeter exit leading into Ring 1 highway corridor.",
		LootHint = "Convoy Dispatch & quick extraction point.",
	},
	{
		Id = "Ring1Checkpoint",
		Name = "TB Simatupang Checkpoint",
		ShortCode = "R1-CP",
		ZoneTag = "RING 1 // PERIMETER",
		Pos = Vector2.new(A.Ring1Checkpoint.X, A.Ring1Checkpoint.Z),
		Radius = A.Ring1Checkpoint.Radius,
		Color = C.PostureCyan,
		DangerHint = "Stalker Hounds, Nocturnal Alpha Hounds, and Ruko Lurkers. Moderate danger.",
		LootHint = "T1 Salvage (Scrap Receiver, Tempered Spring, Propellant) + Stalker Sinew & Acid Glands.",
	},
	{
		Id = "Ring2KampungWest",
		Name = "Pejaten Abandoned Kampung",
		ShortCode = "R2-W",
		ZoneTag = "RING 2 // LAWLESS",
		Pos = Vector2.new(A.Ring2KampungWest.X, A.Ring2KampungWest.Z),
		Radius = A.Ring2KampungWest.Radius,
		Color = C.SignalOrange,
		DangerHint = "Armored Behemoths & Lawless PvP. Watchtowers offline.",
		LootHint = "T2 Heavy Alloy Barrels, Behemoth Carapace, Horn Plates & Behemoth Core Shards.",
	},
	{
		Id = "Ring2KampungEast",
		Name = "East Kampung & Ciliwung Gorge",
		ShortCode = "R2-E",
		ZoneTag = "RING 2 // LAWLESS",
		Pos = Vector2.new(A.Ring2KampungEast.X, A.Ring2KampungEast.Z),
		Radius = A.Ring2KampungEast.Radius,
		Color = C.SignalOrange,
		DangerHint = "Ciliwung Crawlers, Wendigo Walkers & ambush corridors.",
		LootHint = "Crawler Bile Glands (T2), Behemoth Reactor Cores & High-Risk Salvage Crates.",
	},
	{
		Id = "SmugglerCamp",
		Name = "Condet Smuggler Camp",
		ShortCode = "OUTLAW",
		ZoneTag = "RING 2 // OUTLAW HAVEN",
		Pos = Vector2.new(A.SmugglerCamp.X, A.SmugglerCamp.Z),
		Radius = A.SmugglerCamp.Radius,
		Color = C.AmberWarning,
		DangerHint = "Outlaw Bandits & Rogue Agents. Contains Outlaw Field Forge.",
		LootHint = "Wanted Bounties, Contraband Crates & T2 Salvage.",
	},
	{
		Id = "Ring3CraterRim",
		Name = "Ground Zero Volcano Breach",
		ShortCode = "R3-RIM",
		ZoneTag = "RING 3 // EXTREME",
		Pos = Vector2.new(A.Ring3CraterRim.X, A.Ring3CraterRim.Z),
		Radius = A.Ring3CraterRim.Radius,
		Color = C.CriticalRed,
		DangerHint = "Extreme hazard saddle overlooking Ground Zero Caldera. High-tier monsters.",
		LootHint = "Ring 3 Scorched Salvage Crates & Heavy Alloy Barrels.",
	},
	{
		Id = "Ring3CraterCenter",
		Name = "Ground Zero Apex Crater",
		ShortCode = "APEX",
		ZoneTag = "RING 3 // BOSS ZONE",
		Pos = Vector2.new(A.Ring3CraterCenter.X, A.Ring3CraterCenter.Z),
		Radius = A.Ring3CraterCenter.Radius,
		Color = C.CriticalRed,
		DangerHint = "Cinder Goliath Apex Boss territory. Extreme thermal & armor-tear encounter.",
		LootHint = "Volcanic Slag Barrels (T3) & Apex Furnace Cores (T3) for Solaris Blade & Forgebreaker.",
	},
}

local function worldToUV(wx: number, wz: number): (number, number)
	return (wx + HALF_WORLD) / FULL_WORLD, (wz + HALF_WORLD) / FULL_WORLD
end

local function uvToWorld(u: number, v: number): (number, number)
	return u * FULL_WORLD - HALF_WORLD, v * FULL_WORLD - HALF_WORLD
end

local function getGridCode(wx: number, wz: number): string
	local colLetters = { "A", "B", "C", "D", "E", "F", "G", "H" }
	local u, v = worldToUV(wx, wz)
	local gx = math.clamp(math.floor(u * 8) + 1, 1, 8)
	local gz = math.clamp(math.floor(v * 8) + 1, 1, 8)
	return (colLetters[gx] or "A") .. tostring(gz)
end

local function make(className: string, parent: Instance, props: { [string]: any }): any
	local inst = Instance.new(className) :: any
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function getTileTexture4K(tileKey: string): string
	local resolved = ReplicatedStorage:GetAttribute("JakselMap4K_" .. tileKey)
	if typeof(resolved) == "string" and resolved ~= "" then
		return resolved
	end
	local decalId = MAP_DECAL_4K[tileKey] or 0
	return string.format("rbxthumb://type=Asset&id=%d&w=420&h=420", decalId)
end

-- Mounts the 4x4 seamless 1024x1024 tile atlas (= native 4096x4096 HD resolution)
local function buildGeologicAtlas4K(parent: GuiObject, zIndex: number): { [string]: ImageLabel }
	local imgs: { [string]: ImageLabel } = {}
	for r = 0, 3 do
		for c = 0, 3 do
			local key = string.format("r%dc%d", r, c)
			local img: ImageLabel = make("ImageLabel", parent, {
				Name = "GeoTile_" .. key,
				Position = UDim2.fromScale(c * 0.25, r * 0.25),
				Size = UDim2.fromScale(0.25, 0.25),
				BackgroundTransparency = 1,
				Image = getTileTexture4K(key),
				ScaleType = Enum.ScaleType.Stretch,
				ResampleMode = Enum.ResamplerMode.Default,
				ZIndex = zIndex,
			})
			imgs[key] = img
		end
	end
	return imgs
end

-- Crisp vector triangle player indicator (rotates cleanly with look direction)
local function createPlayerTriangle(parent: GuiObject, sizePx: number, zIndex: number): TextLabel
	local tri: TextLabel = make("TextLabel", parent, {
		Name = "PlayerTriangle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(sizePx + 4, sizePx + 4),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = sizePx,
		TextColor3 = C.SignalOrange,
		Text = "▲",
		TextStrokeColor3 = C.Obsidian,
		TextStrokeTransparency = 0.04,
		ZIndex = zIndex,
	})
	return tri
end

function ShdTacticalMapClient.OpenBigMap()
	if setBigMapOpenFn then
		setBigMapOpenFn(true)
	end
end

function ShdTacticalMapClient.CloseBigMap()
	if setBigMapOpenFn then
		setBigMapOpenFn(false)
	end
end

function ShdTacticalMapClient.ToggleBigMap()
	if setBigMapOpenFn then
		setBigMapOpenFn(not bigMapOpen)
	end
end

function ShdTacticalMapClient.IsBigMapOpen(): boolean
	return bigMapOpen
end

function ShdTacticalMapClient.Start()
	if started then
		return
	end
	started = true

	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local allAtlasSets: { { [string]: ImageLabel } } = {}
	local function bindTileUpdates(atlas: { [string]: ImageLabel })
		table.insert(allAtlasSets, atlas)
	end
	for tileKey in MAP_DECAL_4K do
		ReplicatedStorage:GetAttributeChangedSignal("JakselMap4K_" .. tileKey):Connect(function()
			local tex = getTileTexture4K(tileKey)
			for _, atlas in allAtlasSets do
				local img = atlas[tileKey]
				if img and img.Parent then
					img.Image = tex
				end
			end
		end)
	end

	-- =========================================================================
	-- 0. 3D WORLD WAYPOINT BEACON (LOCAL CLIENT ONLY)
	-- =========================================================================
	local beaconPart: Part? = nil
	local beaconBeam: Part? = nil
	local beaconDistLbl: TextLabel? = nil

	local function destroyWorldBeacon()
		if beaconPart then
			beaconPart:Destroy()
			beaconPart = nil
		end
		if beaconBeam then
			beaconBeam:Destroy()
			beaconBeam = nil
		end
		beaconDistLbl = nil
	end

	local function sampleGroundY(wx: number, wz: number): number
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Workspace.Terrain }
		local hit = Workspace:Raycast(Vector3.new(wx, 600, wz), Vector3.new(0, -1000, 0), params)
		if hit then
			return hit.Position.Y + 4.5
		end
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position.Y + 4.0
		end
		return 60.0
	end

	local function spawnWorldBeacon(wp: WaypointState)
		destroyWorldBeacon()
		local gy = sampleGroundY(wp.Pos.X, wp.Pos.Y)
		local p = Instance.new("Part")
		p.Name = "ShdClientWaypointBeacon"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(1, 1, 1)
		p.Position = Vector3.new(wp.Pos.X, gy, wp.Pos.Y)
		p.Parent = Workspace

		local beam = Instance.new("Part")
		beam.Name = "ShdClientWaypointPillar"
		beam.Shape = Enum.PartType.Cylinder
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.CastShadow = false
		beam.Material = Enum.Material.Neon
		beam.Color = wp.Color
		beam.Transparency = 0.76
		beam.Size = Vector3.new(180, 1.1, 1.1)
		beam.CFrame = CFrame.new(wp.Pos.X, gy + 86, wp.Pos.Y) * CFrame.Angles(0, 0, math.rad(90))
		beam.Parent = Workspace

		local bb = Instance.new("BillboardGui")
		bb.Name = "WaypointBillboard"
		bb.Size = UDim2.fromOffset(150, 50)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.MaxDistance = 9000
		bb.Parent = p

		local dia: Frame = make("Frame", bb, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 2),
			Size = UDim2.fromOffset(10, 10),
			Rotation = 45,
			BackgroundColor3 = wp.Color,
		})
		ShdUiTheme.AddStroke(dia, C.TextPrimary, 1.4, 0)

		local nameLbl: TextLabel = make("TextLabel", bb, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 16),
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1,
			Font = F.Bold,
			TextSize = 11,
			TextColor3 = wp.Color,
			Text = wp.Label,
		})
		ShdUiTheme.StyleWorldText(nameLbl, 0.15)

		beaconDistLbl = make("TextLabel", bb, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 30),
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 11,
			TextColor3 = C.TextPrimary,
			Text = "0m",
		})
		ShdUiTheme.StyleWorldText(beaconDistLbl :: TextLabel, 0.15)

		beaconPart = p
		beaconBeam = beam
	end

	-- =========================================================================
	-- 1. SLEEK SHD MINIMAP HUD (TOP-RIGHT, 4K GEOLOGIC + TRIANGLE PLAYER)
	-- =========================================================================
	local miniGui = Instance.new("ScreenGui")
	miniGui.Name = "ShdTacticalMinimapHUD"
	miniGui.IgnoreGuiInset = true
	miniGui.ResetOnSpawn = false
	miniGui.DisplayOrder = 12
	miniGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	miniGui.Parent = playerGui

	local topInsetY = ShdUiTheme.GetSafeTopInsetY()
	local HDR_H = 22
	local RADAR_PX = 224
	local FOOTER_H = 44
	-- 1600 studs across 224px radar gives crisp neighborhood situational awareness on 4K atlas
	local RADAR_SPAN_STUDS = 1600.0
	local MINI_ATLAS_PX = (FULL_WORLD / RADAR_SPAN_STUDS) * RADAR_PX

	local miniWrap: Frame = make("Frame", miniGui, {
		Name = "MinimapContainer",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, topInsetY),
		Size = UDim2.fromOffset(RADAR_PX, HDR_H + RADAR_PX + FOOTER_H),
		BackgroundColor3 = Color3.fromRGB(7, 10, 15),
		BackgroundTransparency = 0.06,
	})
	ShdUiTheme.AddCorner(miniWrap, 4)
	ShdUiTheme.AddStroke(miniWrap, C.Hairline, 1, 0.36)
	ShdUiTheme.AddCornerBrackets(miniWrap, C.SignalOrange, 8)

	-- Tactical Top Header Strip (Heading + Radar Title)
	local miniHdr: Frame = make("Frame", miniWrap, {
		Size = UDim2.new(1, 0, 0, HDR_H),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0.12,
		ZIndex = 6,
	})
	make("Frame", miniHdr, {
		Size = UDim2.fromOffset(3, HDR_H),
		BackgroundColor3 = C.SignalOrange,
		ZIndex = 7,
	})
	make("TextLabel", miniHdr, {
		Position = UDim2.fromOffset(9, 0),
		Size = UDim2.new(1, -76, 1, 0),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextSecondary,
		Text = "SHD RADAR // JAKSEL",
		ZIndex = 7,
	})
	local headingLbl: TextLabel = make("TextLabel", miniHdr, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.fromOffset(62, HDR_H),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.SignalOrange,
		Text = "000° N",
		ZIndex = 7,
	})
	make("Frame", miniWrap, {
		Position = UDim2.fromOffset(0, HDR_H),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = C.Hairline,
		BackgroundTransparency = 0.55,
		ZIndex = 7,
	})

	local radarBox: TextButton = make("TextButton", miniWrap, {
		Name = "RadarViewport",
		Position = UDim2.fromOffset(0, HDR_H + 1),
		Size = UDim2.fromOffset(RADAR_PX, RADAR_PX - 1),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		Text = "",
		AutoButtonColor = false,
	})

	-- Scrolling native 4K semi-3D geologic atlas inside Minimap
	local miniAtlasFrame: Frame = make("Frame", radarBox, {
		Name = "MiniGeoAtlas",
		Size = UDim2.fromOffset(MINI_ATLAS_PX, MINI_ATLAS_PX),
		BackgroundTransparency = 1,
		ZIndex = 1,
	})
	bindTileUpdates(buildGeologicAtlas4K(miniAtlasFrame, 1))

	-- Tactical concentric range ring & subtle cardinal ticks inside radar
	local rangeRing: Frame = make("Frame", radarBox, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(math.floor(RADAR_PX * 0.58), math.floor(RADAR_PX * 0.58)),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	local rrCorner = Instance.new("UICorner")
	rrCorner.CornerRadius = UDim.new(0.5, 0)
	rrCorner.Parent = rangeRing
	ShdUiTheme.AddStroke(rangeRing, C.HairlineBright, 1, 0.80)

	local outerRing: Frame = make("Frame", radarBox, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(math.floor(RADAR_PX * 0.90), math.floor(RADAR_PX * 0.90)),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	local orCorner = Instance.new("UICorner")
	orCorner.CornerRadius = UDim.new(0.5, 0)
	orCorner.Parent = outerRing
	ShdUiTheme.AddStroke(outerRing, C.Hairline, 1, 0.86)

	-- Subtle top & bottom dark gradient scrims inside radar for crisp readability
	local topScrim: Frame = make("Frame", radarBox, {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0,
		ZIndex = 3,
	})
	local topGrad = Instance.new("UIGradient")
	topGrad.Rotation = 90
	topGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.30),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	topGrad.Parent = topScrim

	make("TextLabel", radarBox, {
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = 9,
		TextColor3 = C.TextMuted,
		Text = "W      ·      N      ·      E",
		ZIndex = 4,
	})
	make("Frame", radarBox, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(10, 2),
		BackgroundColor3 = C.SignalOrange,
		ZIndex = 5,
	})

	-- Bottom separator line between radar and telemetry strip
	local footerTopY = HDR_H + RADAR_PX
	make("Frame", miniWrap, {
		Position = UDim2.fromOffset(0, footerTopY),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = C.Hairline,
		BackgroundTransparency = 0.5,
		ZIndex = 6,
	})

	-- Petite POI micro-beacons on Minimap (5px dots; labels only shown when inside radar range)
	local miniBlips: { { Poi: MapPoiDef, Dot: Frame, Lbl: TextLabel } } = {}
	for _, poi in POIS do
		local dot: Frame = make("Frame", radarBox, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(5, 5),
			BackgroundColor3 = poi.Color,
			ZIndex = 4,
		})
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = dot
		ShdUiTheme.AddStroke(dot, C.Obsidian, 1, 0.1)

		local lbl: TextLabel = make("TextLabel", radarBox, {
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(44, 10),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 8,
			TextColor3 = poi.Color,
			Text = poi.ShortCode,
			ZIndex = 4,
		})
		ShdUiTheme.StyleWorldText(lbl, 0.12)
		table.insert(miniBlips, { Poi = poi, Dot = dot, Lbl = lbl })
	end

	-- Petite Active Waypoint pin on Minimap
	local miniWpPin: Frame = make("Frame", radarBox, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(7, 7),
		Rotation = 45,
		BackgroundColor3 = C.AmberWarning,
		Visible = false,
		ZIndex = 6,
	})
	ShdUiTheme.AddStroke(miniWpPin, C.TextPrimary, 1.2, 0)

	-- Crisp Triangle Player Marker dead-center in Minimap
	local playerTriMini = createPlayerTriangle(radarBox, 13, 8)

	-- Integrated Sleek Telemetry Footer (44px)
	local zoneDot: Frame = make("Frame", miniWrap, {
		Position = UDim2.fromOffset(9, footerTopY + 9),
		Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = C.SafeEmerald,
		ZIndex = 6,
	})
	local zdCorner = Instance.new("UICorner")
	zdCorner.CornerRadius = UDim.new(0.5, 0)
	zdCorner.Parent = zoneDot

	local zoneLbl: TextLabel = make("TextLabel", miniWrap, {
		Position = UDim2.fromOffset(20, footerTopY + 5),
		Size = UDim2.new(1, -76, 0, 15),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextPrimary,
		Text = "SAFE SHELTER  [D6]",
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	})

	local mapKeyBadge: TextButton = make("TextButton", miniWrap, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -7, 0, footerTopY + 5),
		Size = UDim2.fromOffset(48, 16),
		BackgroundColor3 = C.SurfaceAlt,
		TextColor3 = C.SignalOrange,
		Font = F.Mono,
		TextSize = 9,
		Text = "[M] MAP",
		AutoButtonColor = false,
		ZIndex = 7,
	})
	ShdUiTheme.AddCorner(mapKeyBadge, 3)
	ShdUiTheme.AddStroke(mapKeyBadge, C.SignalOrange, 1, 0.45)

	local xyzLbl: TextLabel = make("TextLabel", miniWrap, {
		Position = UDim2.fromOffset(9, footerTopY + 23),
		Size = UDim2.new(1, -72, 0, 15),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextMuted,
		Text = "X 0   Y 0   Z 0",
		ZIndex = 6,
	})

	local wpMiniLbl: TextLabel = make("TextLabel", miniWrap, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -7, 0, footerTopY + 23),
		Size = UDim2.fromOffset(62, 15),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.AmberWarning,
		Text = "",
		Visible = false,
		ZIndex = 6,
	})

	radarBox.Activated:Connect(function()
		ShdTacticalMapClient.ToggleBigMap()
	end)
	mapKeyBadge.Activated:Connect(function()
		ShdTacticalMapClient.ToggleBigMap()
	end)

	-- =========================================================================
	-- 2. FULL-SCREEN BIG MAP ([M]) WITH 4K GEOLOGIC ATLAS, GRID & WAYPOINTS
	-- =========================================================================
	local bigGui = Instance.new("ScreenGui")
	bigGui.Name = "ShdTacticalBigMapHUD"
	bigGui.IgnoreGuiInset = true
	bigGui.ResetOnSpawn = false
	bigGui.DisplayOrder = 28
	bigGui.Enabled = false
	bigGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bigGui.Parent = playerGui

	make("TextButton", bigGui, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0.14,
		Text = "",
		AutoButtonColor = false,
		Modal = true,
	})

	local shell: Frame = make("Frame", bigGui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -36, 1, -48),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.04,
	})
	ShdUiTheme.AddCorner(shell, 6)
	ShdUiTheme.AddStroke(shell, C.Hairline, 1.2, 0.25)

	local hdr: Frame = make("Frame", shell, {
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0.1,
	})
	ShdUiTheme.AddStroke(hdr, C.Hairline, 1, 0.4)

	make("TextLabel", hdr, {
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.fromOffset(380, 20),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextPrimary,
		Text = "SOUTH JAKARTA // GEOLOGIC TACTICAL MAP",
	})
	local bigXyzLbl: TextLabel = make("TextLabel", hdr, {
		Position = UDim2.fromOffset(16, 27),
		Size = UDim2.fromOffset(540, 16),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SignalOrange,
		Text = "POS X: 0  Y: 0  Z: 0  |  L-CLICK: SET WAYPOINT  |  R-CLICK: CLEAR",
	})

	local clearWpHdrBtn: TextButton = make("TextButton", hdr, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -130, 0.5, 0),
		Size = UDim2.fromOffset(132, 34),
		BackgroundColor3 = C.Surface,
		TextColor3 = C.AmberWarning,
		Font = F.Bold,
		TextSize = 12,
		Text = "CLEAR WAYPOINT",
		AutoButtonColor = false,
		Visible = false,
	})
	ShdUiTheme.AddCorner(clearWpHdrBtn, 4)
	ShdUiTheme.AddStroke(clearWpHdrBtn, C.AmberWarning, 1, 0.35)

	local closeBtn: TextButton = make("TextButton", hdr, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(108, 34),
		BackgroundColor3 = C.SurfaceAlt,
		TextColor3 = C.TextPrimary,
		Font = F.Bold,
		TextSize = 13,
		Text = "CLOSE [M]",
		AutoButtonColor = false,
	})
	ShdUiTheme.AddCorner(closeBtn, 4)
	ShdUiTheme.AddStroke(closeBtn, C.Hairline, 1, 0.3)

	local intelW = 312
	local mapViewport: Frame = make("Frame", shell, {
		Position = UDim2.fromOffset(12, 62),
		Size = UDim2.new(1, -(intelW + 34), 1, -74),
		BackgroundColor3 = Color3.fromRGB(6, 10, 15),
		ClipsDescendants = true,
	})
	ShdUiTheme.AddCorner(mapViewport, 5)
	ShdUiTheme.AddStroke(mapViewport, C.Hairline, 1, 0.35)

	local mapCanvas: Frame = make("Frame", mapViewport, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(MAP_CANVAS_SIZE, MAP_CANVAS_SIZE),
		BackgroundColor3 = Color3.fromRGB(9, 13, 20),
	})
	local mapScale = Instance.new("UIScale")
	mapScale.Scale = 1.0
	mapScale.Parent = mapCanvas

	-- Native 4K (4x4 1024px) semi-3D geologic terrain tile atlas
	bindTileUpdates(buildGeologicAtlas4K(mapCanvas, 1))

	-- Tactical Grid (A-H, 1-8)
	local colLetters = { "A", "B", "C", "D", "E", "F", "G", "H" }
	for i = 0, 8 do
		local x = (i / 8) * MAP_CANVAS_SIZE
		make("Frame", mapCanvas, {
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(1, MAP_CANVAS_SIZE),
			BackgroundColor3 = C.TextPrimary,
			BackgroundTransparency = 0.89,
			ZIndex = 2,
		})
		if i < 8 then
			local cl: TextLabel = make("TextLabel", mapCanvas, {
				Position = UDim2.fromOffset(x + 5, 3),
				Size = UDim2.fromOffset(18, 14),
				BackgroundTransparency = 1,
				Font = F.Mono,
				TextSize = 10,
				TextColor3 = C.TextSecondary,
				Text = colLetters[i + 1],
				ZIndex = 3,
			})
			ShdUiTheme.StyleWorldText(cl, 0.2)
		end
	end
	for j = 0, 8 do
		local y = (j / 8) * MAP_CANVAS_SIZE
		make("Frame", mapCanvas, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.fromOffset(MAP_CANVAS_SIZE, 1),
			BackgroundColor3 = C.TextPrimary,
			BackgroundTransparency = 0.89,
			ZIndex = 2,
		})
		if j < 8 then
			local rl: TextLabel = make("TextLabel", mapCanvas, {
				Position = UDim2.fromOffset(3, y + 5),
				Size = UDim2.fromOffset(18, 14),
				BackgroundTransparency = 1,
				Font = F.Mono,
				TextSize = 10,
				TextColor3 = C.TextSecondary,
				Text = tostring(j + 1),
				ZIndex = 3,
			})
			ShdUiTheme.StyleWorldText(rl, 0.2)
		end
	end

	-- Counter-scaled marker holders so pins stay crisp & petite at every zoom level
	local counterScaledMarkers: { UIScale } = {}
	local function addCounterScale(gui: GuiObject): UIScale
		local sc = Instance.new("UIScale")
		sc.Scale = 1.0
		sc.Parent = gui
		table.insert(counterScaledMarkers, sc)
		return sc
	end

	-- Waypoint Marker on Big Map (petite diamond + clean tag)
	local bigWpHolder: Frame = make("Frame", mapCanvas, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 8,
	})
	addCounterScale(bigWpHolder)

	local bigWpRing: Frame = make("Frame", bigWpHolder, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = C.AmberWarning,
		BackgroundTransparency = 0.86,
		ZIndex = 8,
	})
	local wpRC = Instance.new("UICorner")
	wpRC.CornerRadius = UDim.new(0.5, 0)
	wpRC.Parent = bigWpRing
	ShdUiTheme.AddStroke(bigWpRing, C.AmberWarning, 1.2, 0.2)

	local bigWpPin: Frame = make("Frame", bigWpHolder, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(8, 8),
		Rotation = 45,
		BackgroundColor3 = C.AmberWarning,
		ZIndex = 9,
	})
	ShdUiTheme.AddStroke(bigWpPin, C.TextPrimary, 1.2, 0)

	local bigWpTag: TextLabel = make("TextLabel", bigWpHolder, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.fromOffset(132, 15),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0.2,
		Font = F.Mono,
		TextSize = 9,
		TextColor3 = C.AmberWarning,
		Text = "WAYPOINT",
		ZIndex = 9,
	})
	ShdUiTheme.AddCorner(bigWpTag, 3)

	-- Right Intel & Zone Hints Panel
	local intelPanel: ScrollingFrame = make("ScrollingFrame", shell, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 62),
		Size = UDim2.new(0, intelW, 1, -74),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0.08,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
	})
	ShdUiTheme.AddCorner(intelPanel, 5)
	ShdUiTheme.AddStroke(intelPanel, C.Hairline, 1, 0.35)
	local iPad = Instance.new("UIPadding")
	iPad.PaddingTop = UDim.new(0, 12)
	iPad.PaddingBottom = UDim.new(0, 12)
	iPad.PaddingLeft = UDim.new(0, 12)
	iPad.PaddingRight = UDim.new(0, 12)
	iPad.Parent = intelPanel
	local iLayout = Instance.new("UIListLayout")
	iLayout.Padding = UDim.new(0, 8)
	iLayout.SortOrder = Enum.SortOrder.LayoutOrder
	iLayout.Parent = intelPanel

	local renderIntelPanel: () -> ()

	local function setWaypoint(wx: number, wz: number, label: string?, color: Color3?)
		local grid = getGridCode(wx, wz)
		local wp: WaypointState = {
			Pos = Vector2.new(wx, wz),
			Label = label or string.format("WP [%s]", grid),
			Color = color or C.AmberWarning,
		}
		activeWaypoint = wp
		spawnWorldBeacon(wp)

		local u, v = worldToUV(wx, wz)
		bigWpHolder.Position = UDim2.fromOffset(u * MAP_CANVAS_SIZE, v * MAP_CANVAS_SIZE)
		bigWpTag.Text = string.format("%s (%d, %d)", wp.Label, math.floor(wx), math.floor(wz))
		bigWpPin.BackgroundColor3 = wp.Color
		bigWpHolder.Visible = true
		clearWpHdrBtn.Visible = true
		if renderIntelPanel then
			renderIntelPanel()
		end
	end

	local function clearWaypoint()
		activeWaypoint = nil
		destroyWorldBeacon()
		bigWpHolder.Visible = false
		miniWpPin.Visible = false
		wpMiniLbl.Visible = false
		clearWpHdrBtn.Visible = false
		if renderIntelPanel then
			renderIntelPanel()
		end
	end

	clearWpHdrBtn.Activated:Connect(clearWaypoint)

	renderIntelPanel = function()
		for _, ch in intelPanel:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local selPoi: MapPoiDef = POIS[1]
		for _, p in POIS do
			if p.Id == selectedPoiId then
				selPoi = p
				break
			end
		end

		make("TextLabel", intelPanel, {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 18),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = selPoi.Color,
			Text = selPoi.ZoneTag,
		})
		make("TextLabel", intelPanel, {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			Font = F.Bold,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextPrimary,
			Text = selPoi.Name,
		})
		make("TextLabel", intelPanel, {
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, 18),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextMuted,
			Text = string.format("COORDS  X: %d  Z: %d  [%s]", math.floor(selPoi.Pos.X), math.floor(selPoi.Pos.Y), getGridCode(selPoi.Pos.X, selPoi.Pos.Y)),
		})

		local hintCard: Frame = make("Frame", intelPanel, {
			LayoutOrder = 4,
			Size = UDim2.new(1, 0, 0, 118),
			BackgroundColor3 = C.Surface,
		})
		ShdUiTheme.AddCorner(hintCard, 4)
		ShdUiTheme.AddStroke(hintCard, selPoi.Color, 1.2, 0.25)
		make("TextLabel", hintCard, {
			Position = UDim2.fromOffset(10, 8),
			Size = UDim2.new(1, -20, 0, 48),
			BackgroundTransparency = 1,
			Font = F.Body,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = C.TextPrimary,
			Text = "THREAT: " .. selPoi.DangerHint,
		})
		make("TextLabel", hintCard, {
			Position = UDim2.fromOffset(10, 62),
			Size = UDim2.new(1, -20, 0, 48),
			BackgroundTransparency = 1,
			Font = F.Body,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = C.SafeEmerald,
			Text = "LOOT: " .. selPoi.LootHint,
		})

		local wpBtn: TextButton = make("TextButton", intelPanel, {
			LayoutOrder = 5,
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundColor3 = C.SignalOrange,
			TextColor3 = C.OrangeInk,
			Font = F.Bold,
			TextSize = 13,
			Text = "MARK WAYPOINT: " .. string.upper(selPoi.ShortCode),
			AutoButtonColor = false,
		})
		ShdUiTheme.AddCorner(wpBtn, 4)
		wpBtn.Activated:Connect(function()
			setWaypoint(selPoi.Pos.X, selPoi.Pos.Y, selPoi.ShortCode, selPoi.Color)
		end)

		make("TextLabel", intelPanel, {
			LayoutOrder = 6,
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextMuted,
			Text = "L-CLICK MAP TO MARK  |  R-CLICK TO CLEAR",
		})

		make("TextLabel", intelPanel, {
			LayoutOrder = 7,
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextMuted,
			Text = "FRONTIER ZONES & LANDMARKS",
		})

		for idx, p in POIS do
			local isSel = p.Id == selectedPoiId
			local b: TextButton = make("TextButton", intelPanel, {
				LayoutOrder = 10 + idx,
				Size = UDim2.new(1, 0, 0, 38),
				BackgroundColor3 = if isSel then C.SurfaceAlt else C.Surface,
				Text = "",
				AutoButtonColor = false,
			})
			ShdUiTheme.AddCorner(b, 4)
			ShdUiTheme.AddStroke(b, if isSel then p.Color else C.Hairline, if isSel then 1.4 else 1, 0.3)
			local dot: Frame = make("Frame", b, {
				Position = UDim2.fromOffset(10, 15),
				Size = UDim2.fromOffset(7, 7),
				BackgroundColor3 = p.Color,
			})
			local dc = Instance.new("UICorner")
			dc.CornerRadius = UDim.new(0.5, 0)
			dc.Parent = dot
			make("TextLabel", b, {
				Position = UDim2.fromOffset(24, 4),
				Size = UDim2.new(1, -30, 0, 15),
				BackgroundTransparency = 1,
				Font = F.Bold,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.TextPrimary,
				Text = p.Name,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			make("TextLabel", b, {
				Position = UDim2.fromOffset(24, 19),
				Size = UDim2.new(1, -30, 0, 13),
				BackgroundTransparency = 1,
				Font = F.Mono,
				TextSize = 9,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = p.Color,
				Text = p.ZoneTag,
			})
			b.Activated:Connect(function()
				selectedPoiId = p.Id
				renderIntelPanel()
			end)
		end
	end

	-- Place Subtle Zone Rings & Petite Counter-Scaled POI Markers on Big Map
	for _, poi in POIS do
		local u, v = worldToUV(poi.Pos.X, poi.Pos.Y)
		local px, py = u * MAP_CANVAS_SIZE, v * MAP_CANVAS_SIZE
		local ringDiam = math.clamp((poi.Radius / FULL_WORLD) * MAP_CANVAS_SIZE * 2.2, 20, 74)
		local ringFrame: Frame = make("Frame", mapCanvas, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(px, py),
			Size = UDim2.fromOffset(ringDiam, ringDiam),
			BackgroundColor3 = poi.Color,
			BackgroundTransparency = 0.93,
			ZIndex = 3,
		})
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.5, 0)
		rc.Parent = ringFrame
		ShdUiTheme.AddStroke(ringFrame, poi.Color, 1, 0.52)

		local markerWrap: Frame = make("Frame", mapCanvas, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(px, py),
			Size = UDim2.fromOffset(18, 18),
			BackgroundTransparency = 1,
			ZIndex = 5,
		})
		addCounterScale(markerWrap)

		local pinBtn: TextButton = make("TextButton", markerWrap, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = poi.Color,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 6,
		})
		local pc = Instance.new("UICorner")
		pc.CornerRadius = UDim.new(0.5, 0)
		pc.Parent = pinBtn
		ShdUiTheme.AddStroke(pinBtn, C.Obsidian, 1.4, 0)
		pinBtn.Activated:Connect(function()
			selectedPoiId = poi.Id
			renderIntelPanel()
		end)

		local tag: TextLabel = make("TextLabel", markerWrap, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.fromOffset(72, 13),
			BackgroundColor3 = C.Obsidian,
			BackgroundTransparency = 0.28,
			Font = F.Mono,
			TextSize = 9,
			TextColor3 = C.TextPrimary,
			Text = poi.ShortCode,
			ZIndex = 6,
		})
		ShdUiTheme.AddCorner(tag, 2)
	end

	-- Live Player Triangle Marker on Big Map (counter-scaled so it stays crisp at any zoom)
	local bigPlayerHolder: Frame = make("Frame", mapCanvas, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,
		ZIndex = 10,
	})
	addCounterScale(bigPlayerHolder)
	local bigPlayerTri = createPlayerTriangle(bigPlayerHolder, 15, 11)

	local function getBigMapFitScale(): number
		local vp = mapViewport.AbsoluteSize
		if vp.X < 60 or vp.Y < 60 then
			return 1.0
		end
		return math.clamp(math.min(vp.X, vp.Y) * 0.96 / MAP_CANVAS_SIZE, 0.65, 1.45)
	end

	local zoomLblBig: TextLabel
	local function applyBigMapTransform()
		mapZoom = math.clamp(mapZoom, 1.0, 3.6)
		local actualScale = getBigMapFitScale() * mapZoom
		mapScale.Scale = actualScale

		-- Counter-scale markers so pins & player triangle never bloat when zooming in
		local markerInv = 1.0 / math.pow(mapZoom, 0.68)
		for _, sc in counterScaledMarkers do
			sc.Scale = markerInv
		end

		local vp = mapViewport.AbsoluteSize
		local scaled = MAP_CANVAS_SIZE * actualScale
		local maxX = math.max(0, (scaled - vp.X) * 0.5 + 24)
		local maxY = math.max(0, (scaled - vp.Y) * 0.5 + 24)
		if mapZoom <= 1.01 then
			mapPan = Vector2.zero
		else
			mapPan = Vector2.new(math.clamp(mapPan.X, -maxX, maxX), math.clamp(mapPan.Y, -maxY, maxY))
		end
		mapCanvas.Position = UDim2.new(0.5, mapPan.X, 0.5, mapPan.Y)
		if zoomLblBig then
			zoomLblBig.Text = string.format("%d%%", math.floor(mapZoom * 100 + 0.5))
		end
	end

	mapViewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyBigMapTransform)

	local zoomRow: Frame = make("Frame", mapViewport, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(244, 34),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.08,
		ZIndex = 12,
	})
	ShdUiTheme.AddCorner(zoomRow, 4)
	ShdUiTheme.AddStroke(zoomRow, C.Hairline, 1, 0.3)
	local zl = Instance.new("UIListLayout")
	zl.FillDirection = Enum.FillDirection.Horizontal
	zl.Padding = UDim.new(0, 4)
	zl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	zl.VerticalAlignment = Enum.VerticalAlignment.Center
	zl.Parent = zoomRow

	local zOutB: TextButton = make("TextButton", zoomRow, { Size = UDim2.fromOffset(30, 26), BackgroundColor3 = C.SurfaceAlt, TextColor3 = C.TextPrimary, Font = F.Bold, TextSize = 15, Text = "-", AutoButtonColor = false, ZIndex = 13 })
	zoomLblBig = make("TextLabel", zoomRow, { Size = UDim2.fromOffset(44, 26), BackgroundTransparency = 1, TextColor3 = C.SignalOrange, Font = F.Mono, TextSize = 11, Text = "100%", ZIndex = 13 })
	local zInB: TextButton = make("TextButton", zoomRow, { Size = UDim2.fromOffset(30, 26), BackgroundColor3 = C.SurfaceAlt, TextColor3 = C.TextPrimary, Font = F.Bold, TextSize = 15, Text = "+", AutoButtonColor = false, ZIndex = 13 })
	local zFitB: TextButton = make("TextButton", zoomRow, { Size = UDim2.fromOffset(42, 26), BackgroundColor3 = C.Surface, TextColor3 = C.TextSecondary, Font = F.Mono, TextSize = 10, Text = "FIT", AutoButtonColor = false, ZIndex = 13 })
	local zMeB: TextButton = make("TextButton", zoomRow, { Size = UDim2.fromOffset(72, 26), BackgroundColor3 = C.Surface, TextColor3 = C.SignalOrange, Font = F.Mono, TextSize = 10, Text = "CENTER", AutoButtonColor = false, ZIndex = 13 })
	zOutB.Activated:Connect(function() mapZoom -= 0.25; applyBigMapTransform() end)
	zInB.Activated:Connect(function() mapZoom += 0.25; applyBigMapTransform() end)
	zFitB.Activated:Connect(function() mapZoom = 1.0; mapPan = Vector2.zero; applyBigMapTransform() end)
	zMeB.Activated:Connect(function()
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			mapZoom = math.max(mapZoom, 2.2)
			local u, v = worldToUV(hrp.Position.X, hrp.Position.Z)
			local actualScale = getBigMapFitScale() * mapZoom
			mapPan = Vector2.new((0.5 - u) * MAP_CANVAS_SIZE * actualScale, (0.5 - v) * MAP_CANVAS_SIZE * actualScale)
			applyBigMapTransform()
		end
	end)

	local draggingMap = false
	local lastMapPos = Vector2.zero
	local dragMovedPx = 0

	mapViewport.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingMap = true
			dragMovedPx = 0
			lastMapPos = Vector2.new(input.Position.X, input.Position.Y)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			clearWaypoint()
		end
	end)
	mapViewport.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			mapZoom += input.Position.Z * 0.24
			applyBigMapTransform()
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if draggingMap and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local cur = Vector2.new(input.Position.X, input.Position.Y)
			local delta = cur - lastMapPos
			dragMovedPx += delta.Magnitude
			mapPan += delta
			lastMapPos = cur
			applyBigMapTransform()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if draggingMap and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			draggingMap = false
			if dragMovedPx < 6 and bigMapOpen then
				local absPos = mapCanvas.AbsolutePosition
				local absSize = mapCanvas.AbsoluteSize
				if absSize.X > 10 and absSize.Y > 10 then
					local u = (input.Position.X - absPos.X) / absSize.X
					local v = (input.Position.Y - absPos.Y) / absSize.Y
					if u >= 0 and u <= 1 and v >= 0 and v <= 1 then
						local wx, wz = uvToWorld(u, v)
						setWaypoint(wx, wz, nil, C.AmberWarning)
					end
				end
			end
		end
	end)

	local MAP_SINK_ACTION = "ShdBigMapSinkInput"
	setBigMapOpenFn = function(open: boolean)
		bigMapOpen = open
		bigGui.Enabled = open
		localPlayer:SetAttribute("ShdMapOpen", open)
		if open then
			renderIntelPanel()
			applyBigMapTransform()
			ContextActionService:BindActionAtPriority(
				MAP_SINK_ACTION,
				function()
					return Enum.ContextActionResult.Sink
				end,
				false,
				Enum.ContextActionPriority.High.Value + 450,
				Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space
			)
		else
			ContextActionService:UnbindAction(MAP_SINK_ACTION)
		end
	end

	closeBtn.Activated:Connect(function()
		ShdTacticalMapClient.CloseBigMap()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			if bigMapOpen then
				ShdTacticalMapClient.CloseBigMap()
			elseif not gameProcessed and localPlayer:GetAttribute("ShdTerminalOpen") ~= true then
				ShdTacticalMapClient.OpenBigMap()
			end
		elseif bigMapOpen and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace) then
			ShdTacticalMapClient.CloseBigMap()
		end
	end)

	-- Real-time Minimap 4K Scroll, Triangle Heading, XYZ & Big Map Loop
	RunService.RenderStepped:Connect(function()
		local hideMini = bigMapOpen or localPlayer:GetAttribute("ShdTerminalOpen") == true
		miniGui.Enabled = not hideMini

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return
		end
		local pos = hrp.Position
		local ix, iy, iz = math.floor(pos.X + 0.5), math.floor(pos.Y + 0.5), math.floor(pos.Z + 0.5)

		local zoneIdRaw = localPlayer:GetAttribute(ATTR.CurrentZone)
		local zDef = if typeof(zoneIdRaw) == "string" then (ZoneConfig.Zones :: any)[zoneIdRaw] else nil
		local zName = if zDef then zDef.ShortLabel else "FRONTIER"
		local zCol = if zDef then zDef.BadgeColor else C.PostureCyan
		local gridCode = getGridCode(pos.X, pos.Z)
		local u, v = worldToUV(pos.X, pos.Z)

		local cam = Workspace.CurrentCamera
		local look = if cam then cam.CFrame.LookVector else hrp.CFrame.LookVector
		local yawDeg = math.deg(math.atan2(look.X, -look.Z))

		local wp = activeWaypoint
		if wp then
			local distStuds = (Vector2.new(pos.X, pos.Z) - wp.Pos).Magnitude
			local distM = math.floor(distStuds * 0.28 + 0.5)
			if beaconDistLbl and beaconDistLbl.Parent then
				beaconDistLbl.Text = string.format("%dm", distM)
			end
			if distStuds < 24 then
				clearWaypoint()
				wp = nil
			end
		end

		if not hideMini then
			zoneDot.BackgroundColor3 = zCol
			zoneLbl.Text = string.format("%s  [%s]", zName, gridCode)
			xyzLbl.Text = string.format("X %d  Y %d  Z %d", ix, iy, iz)

			local deg360 = math.floor((yawDeg % 360) + 0.5) % 360
			local card = if deg360 >= 338 or deg360 < 23
				then "N"
				elseif deg360 < 68 then "NE"
				elseif deg360 < 113 then "E"
				elseif deg360 < 158 then "SE"
				elseif deg360 < 203 then "S"
				elseif deg360 < 248 then "SW"
				elseif deg360 < 293 then "W"
				else "NW"
			headingLbl.Text = string.format("%03d° %s", deg360, card)

			local halfRadar = RADAR_PX * 0.5
			miniAtlasFrame.Position = UDim2.fromOffset(halfRadar - u * MINI_ATLAS_PX, halfRadar - v * MINI_ATLAS_PX)
			playerTriMini.Rotation = yawDeg

			local halfSpan = RADAR_SPAN_STUDS * 0.5
			for _, item in miniBlips do
				local dx = item.Poi.Pos.X - pos.X
				local dz = item.Poi.Pos.Y - pos.Z
				local inBounds = math.abs(dx) <= halfSpan * 0.92 and math.abs(dz) <= halfSpan * 0.92
				local rx = math.clamp(dx / halfSpan, -0.92, 0.92)
				local rz = math.clamp(dz / halfSpan, -0.92, 0.92)
				local sx = halfRadar + rx * halfRadar
				local sy = halfRadar + rz * halfRadar
				item.Dot.Position = UDim2.fromOffset(sx, sy)
				item.Dot.BackgroundTransparency = if inBounds then 0 else 0.45
				-- Only show tiny ShortCode label when POI is actually inside the minimap view
				item.Lbl.Visible = inBounds
				if inBounds then
					item.Lbl.Position = UDim2.fromOffset(sx, sy + 4)
				end
			end

			if wp then
				local dx = wp.Pos.X - pos.X
				local dz = wp.Pos.Y - pos.Z
				local distM = math.floor(math.sqrt(dx * dx + dz * dz) * 0.28 + 0.5)
				wpMiniLbl.Text = string.format("◆ %dm", distM)
				wpMiniLbl.Visible = true
				local rx = math.clamp(dx / halfSpan, -0.90, 0.90)
				local rz = math.clamp(dz / halfSpan, -0.90, 0.90)
				miniWpPin.Position = UDim2.fromOffset(halfRadar + rx * halfRadar, halfRadar + rz * halfRadar)
				miniWpPin.BackgroundColor3 = wp.Color
				miniWpPin.Visible = true
			else
				miniWpPin.Visible = false
				wpMiniLbl.Visible = false
			end
		end

		if bigMapOpen then
			bigXyzLbl.Text = string.format("POS X:%d  Y:%d  Z:%d  |  %s [%s]  |  L-CLICK: MARK  R-CLICK: CLEAR", ix, iy, iz, zName, gridCode)
			bigPlayerHolder.Position = UDim2.fromOffset(u * MAP_CANVAS_SIZE, v * MAP_CANVAS_SIZE)
			bigPlayerTri.Rotation = yawDeg
		end
	end)
end

return ShdTacticalMapClient
