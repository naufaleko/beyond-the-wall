--!strict
-- SHD Tactical Minimap HUD (4K geologic atlas + pulsing player sonar) & Option 1 Holographic Mega-Map ([M]).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local SurvivalShared = Shared:WaitForChild("survival")
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MissionConfig = require(SurvivalShared:WaitForChild("MissionConfig"))
local PartyConfig = require(SurvivalShared:WaitForChild("PartyConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local OutlawMarker = require(script.Parent:WaitForChild("OutlawMarker"))
local UiPlatform = require(script.Parent:WaitForChild("UiPlatform"))

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local ATTR = SurvivalTypes.Attributes

type MapFilterCategory = "ALL" | "SHOP" | "SAFE" | "PERIMETER" | "LAWLESS" | "BOSS"

type MapIconKind = "Base" | "Gate" | "Ammo" | "Ordnance" | "Exchange" | "Clinic" | "Forge" | "Armory" | "Warden" | "Perimeter" | "Lawless" | "Boss"

type MapPoiDef = {
	Id: string,
	Name: string,
	ShortCode: string,
	Category: MapFilterCategory,
	IconKind: MapIconKind?,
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

type PulsingPlayerRig = {
	Wave1: Frame,
	Wave1Stroke: UIStroke,
	Wave2: Frame,
	Wave2Stroke: UIStroke,
	FovPivot: Frame,
	Triangle: TextLabel,
	MinPx: number,
	MaxPx: number,
}

type PoiMarkerVisual = {
	Poi: MapPoiDef,
	RingZone: Frame,
	Holder: Frame,
	Beam: Frame,
	Halo: Frame,
	HaloStroke: UIStroke,
	PinRing: Frame,
	PinRingStroke: UIStroke,
	Tag: TextLabel,
	Hovered: boolean,
}

local ShdTacticalMapClient = {}

local started = false
local bigMapOpen = false
local mapZoom = 1.0
local mapPan = Vector2.zero
local selectedPoiId = "SafeShelter"
local activeFilter: MapFilterCategory = "ALL"
local activeWaypoint: WaypointState? = nil

local setBigMapOpenFn: ((boolean) -> ())? = nil

local FILTER_ORDER: { MapFilterCategory } = { "ALL", "SHOP", "SAFE", "PERIMETER", "LAWLESS", "BOSS" }
local FILTER_LABELS: { [MapFilterCategory]: string } = {
	ALL = "ALL",
	SHOP = "SHOPS",
	SAFE = "SAFE ZONES",
	PERIMETER = "PERIMETER",
	LAWLESS = "LAWLESS",
	BOSS = "APEX BOSS",
}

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
local MAP_CANVAS_SIZE = 860

-- Canonical World POIs derived from JakartaTerrainData.Anchors
local A = JakartaTerrainData.Anchors
local POIS: { MapPoiDef } = {
	{
		Id = "SafeShelter",
		Name = "Safe Shelter (Tanjung Barat)",
		ShortCode = "BASE",
		Category = "SAFE",
		IconKind = "Base",
		ZoneTag = "RING 0 - SAFE ZONE",
		Pos = Vector2.new(A.SafeShelter.X, A.SafeShelter.Z),
		Radius = A.SafeShelter.Radius,
		Color = C.SafeEmerald,
		DangerHint = "Only Outlaws can attack or be attacked here. Passive healing, Artisan Workbench, Smelter & Distillery, Molding Press, and Mastery Respec.",
		LootHint = "Safe Stash Banking, Medical Refill, and 3-Stage Weapon Forging.",
	},
	{
		Id = "GatePlaza",
		Name = "North Gate Plaza",
		ShortCode = "GATE",
		Category = "SAFE",
		IconKind = "Gate",
		ZoneTag = "RING 0 - CHECKPOINT",
		Pos = Vector2.new(A.GatePlaza.X, A.GatePlaza.Z),
		Radius = A.GatePlaza.Radius,
		Color = C.SafeEmerald,
		DangerHint = "Watchtower perimeter exit leading into Ring 1 highway corridor.",
		LootHint = "Convoy Dispatch & quick extraction point.",
	},
	-- Safe Shelter Shops & Tactical Stations (9 canonical town shops)
	{
		Id = "Shop_MunitionsQuartermaster",
		Name = "Iron Wall Munitions Shop",
		ShortCode = "AMMO",
		Category = "SHOP",
		IconKind = "Ammo",
		ZoneTag = "SHELTER SHOP - AMMO",
		Pos = Vector2.new(-390.0, 2920.0),
		Radius = 34,
		Color = Color3.fromRGB(238, 162, 48),
		DangerHint = "Ballistic ammo quartermaster inside Safe Shelter.",
		LootHint = "+24 Light (35g) | +10 12ga Shells (45g) | +10 Heavy & +4 .50 BMG (75g).",
	},
	{
		Id = "Shop_TacticalOrdnance",
		Name = "Tactical Ordnance & Grenadier",
		ShortCode = "BOMB",
		Category = "SHOP",
		IconKind = "Ordnance",
		ZoneTag = "SHELTER SHOP - ORDNANCE",
		Pos = Vector2.new(-620.0, 3090.0),
		Radius = 32,
		Color = Color3.fromRGB(255, 118, 46),
		DangerHint = "Tactical throwables & armor-softening acid supplier.",
		LootHint = "+2 Acoustic Decoy Cans (30g) | +1 Volatile Acid Vial (45g).",
	},
	{
		Id = "Shop_SalvageTrophyExchange",
		Name = "Salvage & Trophy Exchange",
		ShortCode = "BANK",
		Category = "SHOP",
		IconKind = "Exchange",
		ZoneTag = "SHELTER SHOP - EXCHANGE",
		Pos = Vector2.new(-970.0, 2970.0),
		Radius = 34,
		Color = Color3.fromRGB(82, 199, 142),
		DangerHint = "Deposit unsecured salvage safely and trade monster parts for Gold.",
		LootHint = "Deposit Unsecured Loot (Free) | Sell Monster Trophies (+45..175g).",
	},
	{
		Id = "Shop_WestTriageClinic",
		Name = "West Avenue Triage Clinic",
		ShortCode = "MED-W",
		Category = "SHOP",
		IconKind = "Clinic",
		ZoneTag = "SHELTER CLINIC - MEDICAL",
		Pos = Vector2.new(-1280.0, 2910.0),
		Radius = 32,
		Color = Color3.fromRGB(67, 176, 122),
		DangerHint = "Field medical station for trauma recovery and limb repair.",
		LootHint = "Restock Medical Rations (Free) | Full Limb & Bleed Surgery (50g).",
	},
	{
		Id = "Shop_SouthApothecary",
		Name = "South Bazaar Apothecary",
		ShortCode = "MED-S",
		Category = "SHOP",
		IconKind = "Clinic",
		ZoneTag = "SHELTER CLINIC - MEDICAL",
		Pos = Vector2.new(-600.0, 3710.0),
		Radius = 32,
		Color = Color3.fromRGB(67, 176, 122),
		DangerHint = "Southern Safe Shelter triage desk and surgeon cot.",
		LootHint = "Restock Medical Rations (Free) | Full Limb & Bleed Surgery (50g).",
	},
	{
		Id = "Shop_WestWeaponsmith",
		Name = "West District Weaponsmith",
		ShortCode = "FORGE-W",
		Category = "SHOP",
		IconKind = "Forge",
		ZoneTag = "SHELTER FORGE - CRAFTING",
		Pos = Vector2.new(-1410.0, 3180.0),
		Radius = 34,
		Color = C.SignalOrange,
		DangerHint = "Artisan Forge inside West District for forging and calibration.",
		LootHint = "Craft & Upgrade Weapons [E] | Weapon Calibration (60g).",
	},
	{
		Id = "Shop_CentralMarketForge",
		Name = "Central Market Forge",
		ShortCode = "FORGE",
		Category = "SHOP",
		IconKind = "Forge",
		ZoneTag = "SHELTER FORGE - CRAFTING",
		Pos = Vector2.new(-840.0, 3380.0),
		Radius = 36,
		Color = C.SignalOrange,
		DangerHint = "Central Artisan Workbench for 3-stage forging, smelting, and molding.",
		LootHint = "Craft Weapons, Tools & Ammo [E] | Weapon Calibration (60g).",
	},
	{
		Id = "Shop_ShdTacticalArmory",
		Name = "Tactical Armory",
		ShortCode = "ARMORY",
		Category = "SHOP",
		IconKind = "Armory",
		ZoneTag = "SHELTER STATION - PERKS",
		Pos = Vector2.new(-310.0, 3440.0),
		Radius = 34,
		Color = C.PostureCyan,
		DangerHint = "Loadout terminal for Mastery Perks and emergency starter rations.",
		LootHint = "Configure Mastery Perks [E] | Emergency Ammo Ration (Free).",
	},
	{
		Id = "Shop_WallWardenHQ",
		Name = "Wall Warden Garrison HQ",
		ShortCode = "WARDEN",
		Category = "SHOP",
		IconKind = "Warden",
		ZoneTag = "SHELTER HQ - LEDGER",
		Pos = Vector2.new(-190.0, 3100.0),
		Radius = 34,
		Color = C.PostureCyan,
		DangerHint = "Garrison paymaster desk and Frontier bounty ledger.",
		LootHint = "Inspect Ledger [E] | Claim Patrol Stipend (+60g when below 30g).",
	},
	{
		Id = "Ring1Checkpoint",
		Name = "TB Simatupang Checkpoint",
		ShortCode = "R1-CP",
		Category = "PERIMETER",
		ZoneTag = "RING 1 - PERIMETER",
		Pos = Vector2.new(A.Ring1Checkpoint.X, A.Ring1Checkpoint.Z),
		Radius = A.Ring1Checkpoint.Radius,
		Color = C.PostureCyan,
		DangerHint = "Stalker Hounds, Nocturnal Alpha Hounds, and Ruko Lurkers. Moderate danger.",
		LootHint = "T1 Salvage (Scrap Receiver, Tempered Spring, Propellant) + Stalker Sinew & Acid Glands.",
	},
	{
		Id = "Ring1WestToll",
		Name = "Cilandak Toll Interchange",
		ShortCode = "R1-SW",
		Category = "PERIMETER",
		ZoneTag = "RING 1 - WEST TOLL",
		Pos = Vector2.new(-3520, 2240),
		Radius = 110,
		Color = C.PostureCyan,
		DangerHint = "Collapsed highway cloverleaf patrolled by Ruko Lurkers & Stalker packs.",
		LootHint = "Abandoned convoy trunks, Scrap Receivers, and T1 Propellant cans.",
	},
	{
		Id = "Ring1WestOutskirts",
		Name = "Ragunan West Outskirts",
		ShortCode = "R1-W",
		Category = "PERIMETER",
		ZoneTag = "RING 1 - PERIMETER",
		Pos = Vector2.new(-1980, 1420),
		Radius = 96,
		Color = C.PostureCyan,
		DangerHint = "Overgrown suburban alleys with flanking Stalker Hounds.",
		LootHint = "Civilian medkits, Tempered Springs, and early salvage caches.",
	},
	{
		Id = "Ring1EastViaduct",
		Name = "Ciliwung East Viaduct",
		ShortCode = "R1-SE",
		Category = "PERIMETER",
		ZoneTag = "RING 1 - EAST TOLL",
		Pos = Vector2.new(2740, 1920),
		Radius = 105,
		Color = C.PostureCyan,
		DangerHint = "River crossing highway bridge with Ciliwung Crawlers below the pillars.",
		LootHint = "Bridge supply crates, Acid Glands, and T1 Salvage.",
	},
	{
		Id = "Ring2WestTollway",
		Name = "Antasari Toll Overpass",
		ShortCode = "R2-TOLL",
		Category = "LAWLESS",
		ZoneTag = "RING 2 - WEST CORRIDOR",
		Pos = Vector2.new(-3080, -180),
		Radius = 118,
		Color = C.SignalOrange,
		DangerHint = "Elevated lawless highway corridor with Wendigo Walkers & sniper sightlines.",
		LootHint = "Military convoy wreckage, T2 Heavy Alloy Barrels & high-grade ammo.",
	},
	{
		Id = "Ring2KampungWest",
		Name = "Pejaten Abandoned Kampung",
		ShortCode = "R2-W",
		Category = "LAWLESS",
		ZoneTag = "RING 2 - LAWLESS",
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
		Category = "LAWLESS",
		ZoneTag = "RING 2 - LAWLESS",
		Pos = Vector2.new(A.Ring2KampungEast.X, A.Ring2KampungEast.Z),
		Radius = A.Ring2KampungEast.Radius,
		Color = C.SignalOrange,
		DangerHint = "Ciliwung Crawlers, Wendigo Walkers & ambush corridors.",
		LootHint = "Crawler Bile Glands (T2), Behemoth Reactor Cores & High-Risk Salvage Crates.",
	},
	{
		Id = "Ring2EastRiverbend",
		Name = "Ciliwung East Riverbend",
		ShortCode = "R2-RIV",
		Category = "LAWLESS",
		ZoneTag = "RING 2 - FLOODPLAIN",
		Pos = Vector2.new(2520, -760),
		Radius = 110,
		Color = C.SignalOrange,
		DangerHint = "Flooded riverbank ruins swarming with Ciliwung Crawlers & Behemoths.",
		LootHint = "Crawler Bile Glands, Stabilized Reactor parts & hidden river caches.",
	},
	{
		Id = "SmugglerCamp",
		Name = "Condet Smuggler Camp",
		ShortCode = "OUTLAW",
		Category = "LAWLESS",
		ZoneTag = "RING 2 - OUTLAW HAVEN",
		Pos = Vector2.new(A.SmugglerCamp.X, A.SmugglerCamp.Z),
		Radius = A.SmugglerCamp.Radius,
		Color = C.AmberWarning,
		DangerHint = "Outlaw Bandits & Rogue Agents. Contains Outlaw Field Forge.",
		LootHint = "Wanted Bounties, Contraband Crates & T2 Salvage.",
	},
	{
		Id = "Ring3NorthwestRuins",
		Name = "Kemang Ash District",
		ShortCode = "R3-NW",
		Category = "BOSS",
		ZoneTag = "RING 3 - EXTREME WEST",
		Pos = Vector2.new(-2680, -2520),
		Radius = 120,
		Color = C.CriticalRed,
		DangerHint = "Ash-buried urban blocks patrolled by Armored Behemoths & Wendigo packs.",
		LootHint = "T3 Scorched Salvage, Heavy Alloy Barrels & rare weapon core parts.",
	},
	{
		Id = "Ring3EastRidge",
		Name = "East Caldera Ridge",
		ShortCode = "R3-NE",
		Category = "BOSS",
		ZoneTag = "RING 3 - EXTREME EAST",
		Pos = Vector2.new(2560, -2340),
		Radius = 115,
		Color = C.CriticalRed,
		DangerHint = "High-elevation eastern ridge overlooking Ciliwung gorge and Ground Zero.",
		LootHint = "T3 Volcanic Slag caches, Armored Behemoth horns & tactical optics.",
	},
	{
		Id = "Ring3CraterRim",
		Name = "Ground Zero Volcano Breach",
		ShortCode = "R3-RIM",
		Category = "BOSS",
		ZoneTag = "RING 3 - EXTREME",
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
		Category = "BOSS",
		ZoneTag = "RING 3 - BOSS ZONE",
		Pos = Vector2.new(A.Ring3CraterCenter.X, A.Ring3CraterCenter.Z),
		Radius = A.Ring3CraterCenter.Radius,
		Color = C.CriticalRed,
		DangerHint = "Cinder Goliath Apex Boss territory. Extreme thermal & armor-tear encounter.",
		LootHint = "Volcanic Slag Barrels (T3) & Apex Furnace Cores (T3) for Solaris Blade & Forgebreaker.",
	},
}

local function resolvePoiIconKind(poi: MapPoiDef): MapIconKind
	if poi.IconKind then
		return poi.IconKind
	end
	if poi.Category == "SAFE" then
		return "Base"
	elseif poi.Category == "PERIMETER" then
		return "Perimeter"
	elseif poi.Category == "LAWLESS" then
		return "Lawless"
	elseif poi.Category == "BOSS" then
		return "Boss"
	end
	return "Armory"
end

local function getMiniGlyphText(kind: MapIconKind): string
	if kind == "Clinic" then
		return "+"
	elseif kind == "Ammo" then
		return "A"
	elseif kind == "Ordnance" then
		return "B"
	elseif kind == "Exchange" then
		return "$"
	elseif kind == "Forge" then
		return "F"
	elseif kind == "Armory" then
		return "P"
	elseif kind == "Warden" then
		return "W"
	elseif kind == "Boss" then
		return "!"
	elseif kind == "Gate" then
		return "G"
	end
	return ""
end

-- Renders crisp geometric SHD tactical icon glyphs inside a 28x28 rounded badge (no external asset dependency)
local function buildShdTacticalGlyph(parent: Frame, kind: MapIconKind, col: Color3, zBase: number)
	local function bar(x: number, y: number, w: number, h: number, rot: number?, corner: number?)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.new(0.5, x, 0.5, y)
		f.Size = UDim2.fromOffset(w, h)
		f.Rotation = rot or 0
		f.BackgroundColor3 = col
		f.BorderSizePixel = 0
		f.ZIndex = zBase
		f.Parent = parent
		if corner and corner > 0 then
			ShdUiTheme.AddCorner(f, corner)
		end
		return f
	end

	if kind == "Clinic" then
		bar(0, 0, 14, 4, 0, 1)
		bar(0, 0, 4, 14, 0, 1)
	elseif kind == "Ammo" then
		-- Twin ballistic cartridges
		bar(-3, 2, 4, 9, 0, 1)
		bar(-3, -4, 3, 4, 45, 0)
		bar(3, 2, 4, 9, 0, 1)
		bar(3, -4, 3, 4, 45, 0)
	elseif kind == "Ordnance" then
		-- Grenade body + angled fuse pin
		bar(-1, 2, 10, 10, 0, 5)
		bar(3, -4, 5, 2, -40, 1)
		bar(5, -6, 3, 3, 0, 2)
	elseif kind == "Exchange" then
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = F.Heavy
		lbl.TextSize = 15
		lbl.TextColor3 = col
		lbl.Text = "$"
		lbl.ZIndex = zBase
		lbl.Parent = parent
	elseif kind == "Forge" then
		-- Anvil base + hammer silhouette
		bar(0, 4, 14, 4, 0, 1)
		bar(0, 1, 8, 4, 0, 1)
		bar(0, -4, 12, 3, 0, 1)
	elseif kind == "Armory" or kind == "Warden" or kind == "Base" then
		-- Tactical shield / bastion chevron
		local shield = Instance.new("Frame")
		shield.AnchorPoint = Vector2.new(0.5, 0.5)
		shield.Position = UDim2.fromScale(0.5, 0.5)
		shield.Size = UDim2.fromOffset(13, 14)
		shield.BackgroundTransparency = 1
		shield.ZIndex = zBase
		shield.Parent = parent
		ShdUiTheme.AddCorner(shield, 3)
		ShdUiTheme.AddStroke(shield, col, 1.8, 0)
		bar(0, 0, 5, 5, 45, 1)
	elseif kind == "Gate" then
		bar(-4, 0, 3, 12, 0, 1)
		bar(4, 0, 3, 12, 0, 1)
		bar(0, -4, 10, 3, 0, 1)
	elseif kind == "Boss" then
		-- Apex hazard skull / bio-warning diamond
		bar(0, 0, 12, 12, 45, 2)
		local core = bar(0, 0, 6, 6, 45, 1)
		core.BackgroundColor3 = Color3.fromRGB(10, 14, 20)
		core.ZIndex = zBase + 1
		local dot = bar(0, 0, 3, 3, 0, 2)
		dot.ZIndex = zBase + 2
	elseif kind == "Lawless" then
		-- Crossed hazard diamond
		bar(0, 0, 12, 3, 45, 1)
		bar(0, 0, 12, 3, -45, 1)
	else
		-- Perimeter radar diamond
		local dia = Instance.new("Frame")
		dia.AnchorPoint = Vector2.new(0.5, 0.5)
		dia.Position = UDim2.fromScale(0.5, 0.5)
		dia.Size = UDim2.fromOffset(11, 11)
		dia.Rotation = 45
		dia.BackgroundTransparency = 1
		dia.ZIndex = zBase
		dia.Parent = parent
		ShdUiTheme.AddStroke(dia, col, 1.8, 0)
		bar(0, 0, 4, 4, 0, 2)
	end
end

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

-- Draws a crisp rotated segment between two canvas-pixel points
local function drawCanvasSegment(
	parent: GuiObject,
	x1: number,
	y1: number,
	x2: number,
	y2: number,
	color: Color3,
	thickness: number,
	transparency: number,
	zIndex: number
)
	local dx = x2 - x1
	local dy = y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 0.5 then
		return
	end
	make("Frame", parent, {
		Name = "ZonePolySeg",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5),
		Size = UDim2.fromOffset(len + thickness * 0.45, thickness),
		Rotation = math.deg(math.atan2(dy, dx)),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		ZIndex = zIndex,
	})
end

-- Draws an organic municipal/city-district border polyline with soft halo + cartographic dash-dot segments + bend nodes
local function drawCityBorderPolyline(
	parent: GuiObject,
	points: { Vector2 },
	closed: boolean,
	color: Color3,
	thickness: number,
	zIndex: number,
	dashPx: number,
	gapPx: number
)
	local count = #points
	local segCount = if closed then count else (count - 1)
	local haloThick = thickness * 2.8
	local dotLen = math.max(2.5, thickness * 1.4)

	for i = 1, segCount do
		local a = points[i]
		local b = points[(i % count) + 1]
		local dx = b.X - a.X
		local dy = b.Y - a.Y
		local segLen = math.sqrt(dx * dx + dy * dy)
		if segLen >= 1.0 then
			-- Soft administrative halo under-stroke
			drawCanvasSegment(parent, a.X, a.Y, b.X, b.Y, color, haloThick, 0.78, zIndex)

			-- Dash-dot-dash municipal border styling along the organic contour
			local ux, uy = dx / segLen, dy / segLen
			local cursor = 0.0
			local stepIdx = 0
			while cursor < segLen do
				local runLen = if (stepIdx % 2) == 0 then dashPx else dotLen
				local endC = math.min(segLen, cursor + runLen)
				drawCanvasSegment(
					parent,
					a.X + ux * cursor,
					a.Y + uy * cursor,
					a.X + ux * endC,
					a.Y + uy * endC,
					color,
					thickness,
					0.14,
					zIndex + 1
				)
				cursor = endC + gapPx
				stepIdx += 1
			end
		end

		-- Subtle district vertex node at major bends
		if i > 1 and i < count then
			local node: Frame = make("Frame", parent, {
				Name = "CityBorderNode",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(a.X, a.Y),
				Size = UDim2.fromOffset(thickness * 2.2, thickness * 2.2),
				BackgroundColor3 = color,
				BackgroundTransparency = 0.25,
				ZIndex = zIndex + 2,
			})
			local nc = Instance.new("UICorner")
			nc.CornerRadius = UDim.new(0.5, 0)
			nc.Parent = node
		end
	end
end

-- Generates deterministic organic city-district contour points weaving naturally around a canonical Z border
local function buildOrganicBorderPoints(canvasPx: number, baseZ: number, seedOffset: number, ampStuds: number): { Vector2 }
	local pts: { Vector2 } = {}
	local steps = 22
	for i = 0, steps do
		local t = i / steps
		local wx = -4096.0 + t * FULL_WORLD
		-- Multi-harmonic jitter creates realistic municipal boundary bends (like real Jakarta city borders)
		local bend = math.sin(t * 17.3 + seedOffset) * ampStuds * 0.55
			+ math.cos(t * 31.7 + seedOffset * 1.9) * ampStuds * 0.30
			+ math.sin(t * 53.1 + seedOffset * 0.7) * ampStuds * 0.15
		local wz = baseZ + bend
		local u, v = worldToUV(wx, wz)
		table.insert(pts, Vector2.new(u * canvasPx, v * canvasPx))
	end
	return pts
end

type RingFogOverlay = {
	Ring: number,
	Frame: Frame,
	Badge: Frame?,
}

-- Builds frosted dark tactical lock/blur overlays for Ring 1, Ring 2, and Ring 3 (Safe Shelter stays clear above Ring 1)
local function buildRingFogOverlays(parent: GuiObject, canvasPx: number, baseZ: number, showLabels: boolean): { RingFogOverlay }
	local _, vRing3End = worldToUV(0, -1400.0)
	local _, vRing2End = worldToUV(0, 750.0)
	local yR3 = vRing3End * canvasPx
	local yR2 = vRing2End * canvasPx

	local defs = {
		{
			Ring = 3,
			Y = 0,
			H = yR3,
			Color = C.CriticalRed,
			Title = "RING 3 - GROUND ZERO",
			Sub = "FINISH THE RING 3 MISSION TO REVEAL",
		},
		{
			Ring = 2,
			Y = yR3,
			H = yR2 - yR3,
			Color = C.SignalOrange,
			Title = "RING 2 - LAWLESS DISTRICT",
			Sub = "FINISH THE RING 2 MISSION TO REVEAL",
		},
		{
			Ring = 1,
			Y = yR2,
			H = canvasPx - yR2,
			Color = C.PostureCyan,
			Title = "RING 1 - PERIMETER",
			Sub = "FINISH THE RING 1 MISSION TO REVEAL",
		},
	}

	local overlays: { RingFogOverlay } = {}
	for _, d in defs do
		local fog: Frame = make("Frame", parent, {
			Name = "RingFogLock_" .. tostring(d.Ring),
			Position = UDim2.fromOffset(0, d.Y),
			Size = UDim2.fromOffset(canvasPx, d.H),
			BackgroundColor3 = Color3.fromRGB(7, 11, 18),
			BackgroundTransparency = 0.12,
			ClipsDescendants = true,
			ZIndex = baseZ,
		})

		-- Layered frosted blur sheen + tactical scanlines
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 15, 24)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(16, 22, 32)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 12, 19)),
		})
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(0.5, 0.14),
			NumberSequenceKeypoint.new(1, 0.08),
		})
		grad.Parent = fog

		local stripeCount = if showLabels then 10 else 6
		for s = 1, stripeCount do
			make("Frame", fog, {
				Position = UDim2.fromScale(0, (s - 0.5) / stripeCount),
				Size = UDim2.new(1, 0, 0, if showLabels then 2 else 3),
				BackgroundColor3 = d.Color,
				BackgroundTransparency = 0.88,
				ZIndex = baseZ + 1,
			})
		end

		local badge: Frame? = nil
		if showLabels then
			local bFrame: Frame = make("Frame", fog, {
				Name = "LockedSectorBadge",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(if d.Ring == 1 then 0.68 else 0.5, 0.5),
				Size = UDim2.fromOffset(292, 54),
				BackgroundColor3 = Color3.fromRGB(8, 13, 21),
				BackgroundTransparency = 0.08,
				ZIndex = baseZ + 2,
			})
			ShdUiTheme.AddCorner(bFrame, 3)
			ShdUiTheme.AddStroke(bFrame, d.Color, 1.3, 0.25)
			ShdUiTheme.AddLeftAccent(bFrame, d.Color, 3)

			make("TextLabel", bFrame, {
				Position = UDim2.fromOffset(12, 7),
				Size = UDim2.new(1, -20, 0, 18),
				BackgroundTransparency = 1,
				Font = F.Heavy,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = d.Color,
				Text = "[NOT ON MAP]  " .. d.Title,
				ZIndex = baseZ + 3,
			})
			make("TextLabel", bFrame, {
				Position = UDim2.fromOffset(12, 28),
				Size = UDim2.new(1, -20, 0, 16),
				BackgroundTransparency = 1,
				Font = F.Mono,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.TextSecondary,
				Text = d.Sub,
				ZIndex = baseZ + 3,
			})
			badge = bFrame
		end

		table.insert(overlays, {
			Ring = d.Ring,
			Frame = fog,
			Badge = badge,
		})
	end
	return overlays
end

-- Renders organic municipal city-district Ring 1/2/3 borders, Smuggler district contour, and 21-vertex Safe Shelter polygon
local function buildZoneBoundaries(parent: GuiObject, canvasPx: number, baseZ: number, showLabels: boolean)
	local _, vRing3End = worldToUV(0, -1400.0)
	local _, vRing2End = worldToUV(0, 750.0)
	local yR3 = vRing3End * canvasPx
	local yR2 = vRing2End * canvasPx

	-- Subtle zone tint bands (Ring 3 Crimson, Ring 2 Orange, Ring 1 Cyan)
	make("Frame", parent, {
		Name = "Ring3Tint",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(canvasPx, yR3),
		BackgroundColor3 = C.CriticalRed,
		BackgroundTransparency = 0.93,
		ZIndex = baseZ,
	})
	make("Frame", parent, {
		Name = "Ring2Tint",
		Position = UDim2.fromOffset(0, yR3),
		Size = UDim2.fromOffset(canvasPx, yR2 - yR3),
		BackgroundColor3 = C.SignalOrange,
		BackgroundTransparency = 0.95,
		ZIndex = baseZ,
	})
	make("Frame", parent, {
		Name = "Ring1Tint",
		Position = UDim2.fromOffset(0, yR2),
		Size = UDim2.fromOffset(canvasPx, canvasPx - yR2),
		BackgroundColor3 = C.PostureCyan,
		BackgroundTransparency = 0.96,
		ZIndex = baseZ,
	})

	-- Organic municipal city-district border polylines (replaces plain straight lines)
	local borderThick = if showLabels then 2.2 else 3.0
	local dashPx = if showLabels then 14 else 18
	local gapPx = if showLabels then 6 else 8
	local ring3Pts = buildOrganicBorderPoints(canvasPx, -1400.0, 1.4, 155.0)
	local ring2Pts = buildOrganicBorderPoints(canvasPx, 750.0, 4.1, 145.0)
	drawCityBorderPolyline(parent, ring3Pts, false, C.CriticalRed, borderThick, baseZ + 1, dashPx, gapPx)
	drawCityBorderPolyline(parent, ring2Pts, false, C.SignalOrange, borderThick, baseZ + 1, dashPx, gapPx)

	-- Organic polygonal Smuggler Camp district border (replaces plain rectangle)
	local layout = ZoneConfig.FallbackLayout
	local smCx, smCz = layout.SmugglerCenter.X, layout.SmugglerCenter.Z
	local smRx, smRz = layout.SmugglerSize.X * 0.5, layout.SmugglerSize.Z * 0.5
	local smWorldPts = {
		Vector2.new(smCx - smRx * 0.92, smCz - smRz * 0.72),
		Vector2.new(smCx - smRx * 0.25, smCz - smRz * 1.04),
		Vector2.new(smCx + smRx * 0.78, smCz - smRz * 0.88),
		Vector2.new(smCx + smRx * 1.05, smCz - smRz * 0.15),
		Vector2.new(smCx + smRx * 0.85, smCz + smRz * 0.82),
		Vector2.new(smCx + smRx * 0.10, smCz + smRz * 1.02),
		Vector2.new(smCx - smRx * 0.88, smCz + smRz * 0.78),
		Vector2.new(smCx - smRx * 1.02, smCz + smRz * 0.05),
	}
	local smCanvasPts: { Vector2 } = {}
	for _, wp in smWorldPts do
		local su, sv = worldToUV(wp.X, wp.Y)
		table.insert(smCanvasPts, Vector2.new(su * canvasPx, sv * canvasPx))
	end
	drawCityBorderPolyline(parent, smCanvasPts, true, C.AmberWarning, if showLabels then 1.8 else 2.4, baseZ + 1, 10, 5)

	-- 21-vertex canonical Safe Shelter outer-shoulder polygon (Ring 0 Safe Area, rendered ABOVE Ring 1 fog)
	local poly = ZoneConfig.SafeShelterPolygon
	local n = #poly
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	local safeCanvasPts: { Vector2 } = {}
	for i = 1, n do
		local p = poly[i]
		local u1, v1 = worldToUV(p.X, p.Y)
		local x1, y1 = u1 * canvasPx, v1 * canvasPx
		minX = math.min(minX, x1)
		maxX = math.max(maxX, x1)
		minY = math.min(minY, y1)
		maxY = math.max(maxY, y1)
		table.insert(safeCanvasPts, Vector2.new(x1, y1))
	end
	local polyThick = if showLabels then 2.4 else 3.2
	drawCityBorderPolyline(parent, safeCanvasPts, true, C.SafeEmerald, polyThick, baseZ + 5, 16, 5)

	-- Soft inner Safe Area highlight bounding region (stays clear above Ring 1 fog)
	if minX < maxX and minY < maxY then
		local safeTint: Frame = make("Frame", parent, {
			Name = "SafeShelterTint",
			Position = UDim2.fromOffset(minX, minY),
			Size = UDim2.fromOffset(maxX - minX, maxY - minY),
			BackgroundColor3 = C.SafeEmerald,
			BackgroundTransparency = 0.88,
			ZIndex = baseZ + 4,
		})
		ShdUiTheme.AddCorner(safeTint, 12)
	end

	if showLabels then
		local function addBorderTag(text: string, xPos: number, yPos: number, color: Color3, alignRight: boolean?)
			local lbl: TextLabel = make("TextLabel", parent, {
				AnchorPoint = Vector2.new(if alignRight then 1 else 0, 0.5),
				Position = UDim2.fromOffset(xPos, yPos),
				Size = UDim2.fromOffset(186, 15),
				BackgroundColor3 = Color3.fromRGB(7, 10, 15),
				BackgroundTransparency = 0.30,
				Font = F.Mono,
				TextSize = 11,
				TextColor3 = color,
				Text = " " .. text .. " ",
				ZIndex = baseZ + 6,
			})
			ShdUiTheme.AddCorner(lbl, 2)
		end

		addBorderTag("RING 3 - GROUND ZERO", canvasPx - 14, yR3 - 14, C.CriticalRed, true)
		addBorderTag("RING 2 - LAWLESS", canvasPx - 14, yR3 + 14, C.SignalOrange, true)
		addBorderTag("RING 2 - LAWLESS BORDER", canvasPx - 14, yR2 - 14, C.SignalOrange, true)
		addBorderTag("RING 1 - PERIMETER", canvasPx - 14, yR2 + 14, C.PostureCyan, true)
		addBorderTag("RING 0 - SAFE AREA", (minX + maxX) * 0.5 - 52, minY - 12, C.SafeEmerald, false)
	end
end

-- Dual-wave concentric sonar pulse + heading cone + circular cyan core + rotating orange triangle
local function createPulsingPlayerMarker(
	parent: GuiObject,
	coreSizePx: number,
	minPulsePx: number,
	maxPulsePx: number,
	baseZ: number
): PulsingPlayerRig
	local wave1: Frame = make("Frame", parent, {
		Name = "PlayerPulseWave1",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(minPulsePx, minPulsePx),
		BackgroundColor3 = C.PostureCyan,
		BackgroundTransparency = 0.84,
		ZIndex = baseZ,
	})
	local w1c = Instance.new("UICorner")
	w1c.CornerRadius = UDim.new(0.5, 0)
	w1c.Parent = wave1
	local wave1Stroke = ShdUiTheme.AddStroke(wave1, C.PostureCyan, 1.8, 0.15)

	local wave2: Frame = make("Frame", parent, {
		Name = "PlayerPulseWave2",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(minPulsePx, minPulsePx),
		BackgroundColor3 = C.SafeEmerald,
		BackgroundTransparency = 0.88,
		ZIndex = baseZ,
	})
	local w2c = Instance.new("UICorner")
	w2c.CornerRadius = UDim.new(0.5, 0)
	w2c.Parent = wave2
	local wave2Stroke = ShdUiTheme.AddStroke(wave2, C.SafeEmerald, 1.5, 0.25)

	-- Directional heading cone that rotates with camera yaw
	local fovPivot: Frame = make("Frame", parent, {
		Name = "PlayerFovPivot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(coreSizePx, coreSizePx),
		BackgroundTransparency = 1,
		ZIndex = baseZ + 1,
	})
	local coneH = math.floor(coreSizePx * 1.9)
	local coneW = math.floor(coreSizePx * 1.35)
	local coneBeam: Frame = make("Frame", fovPivot, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(coneW, coneH),
		BackgroundColor3 = C.PostureCyan,
		BackgroundTransparency = 0.35,
		ZIndex = baseZ + 1,
	})
	local coneCorner = Instance.new("UICorner")
	coneCorner.CornerRadius = UDim.new(0.45, 0)
	coneCorner.Parent = coneBeam
	local coneGrad = Instance.new("UIGradient")
	coneGrad.Rotation = -90
	coneGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.55, 0.82),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	coneGrad.Parent = coneBeam

	local coreRing: Frame = make("Frame", parent, {
		Name = "PlayerCoreRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(coreSizePx, coreSizePx),
		BackgroundColor3 = Color3.fromRGB(7, 10, 15),
		BackgroundTransparency = 0.08,
		ZIndex = baseZ + 2,
	})
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = coreRing
	ShdUiTheme.AddStroke(coreRing, C.PostureCyan, 2.0, 0.05)

	local triSize = math.max(9, math.floor(coreSizePx * 0.66))
	local tri: TextLabel = make("TextLabel", parent, {
		Name = "PlayerTriangle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(triSize + 4, triSize + 4),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = triSize,
		TextColor3 = C.SignalOrange,
		Text = "\u{25B2}",
		TextStrokeColor3 = C.Obsidian,
		TextStrokeTransparency = 0.08,
		ZIndex = baseZ + 3,
	})

	return {
		Wave1 = wave1,
		Wave1Stroke = wave1Stroke,
		Wave2 = wave2,
		Wave2Stroke = wave2Stroke,
		FovPivot = fovPivot,
		Triangle = tri,
		MinPx = minPulsePx,
		MaxPx = maxPulsePx,
	}
end

-- Zero-allocation smooth cubic ease-out radar sonar pulse update
local function stepPulsingPlayerRig(rig: PulsingPlayerRig, clockSec: number, yawDeg: number)
	local period = 2.1
	local t1 = (clockSec % period) / period
	local t2 = ((clockSec + period * 0.5) % period) / period
	local e1 = 1 - (1 - t1) ^ 3
	local e2 = 1 - (1 - t2) ^ 3

	local d1 = rig.MinPx + (rig.MaxPx - rig.MinPx) * e1
	rig.Wave1.Size = UDim2.fromOffset(d1, d1)
	rig.Wave1Stroke.Transparency = 0.12 + e1 * 0.88
	rig.Wave1.BackgroundTransparency = 0.78 + e1 * 0.22

	local d2 = rig.MinPx + (rig.MaxPx - rig.MinPx) * e2
	rig.Wave2.Size = UDim2.fromOffset(d2, d2)
	rig.Wave2Stroke.Transparency = 0.20 + e2 * 0.80
	rig.Wave2.BackgroundTransparency = 0.84 + e2 * 0.16

	rig.FovPivot.Rotation = yawDeg
	rig.Triangle.Rotation = yawDeg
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
			TextSize = 13,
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
			TextSize = 12,
			TextColor3 = C.TextPrimary,
			Text = "0m",
		})
		ShdUiTheme.StyleWorldText(beaconDistLbl :: TextLabel, 0.15)

		beaconPart = p
		beaconBeam = beam
	end

	-- =========================================================================
	-- 1. SHD MINIMAP HUD (4K GEOLOGIC + PULSING PLAYER SONAR + HEADING)
	-- =========================================================================
	local miniGui = Instance.new("ScreenGui")
	miniGui.Name = "ShdTacticalMinimapHUD"
	miniGui.IgnoreGuiInset = true
	miniGui.ResetOnSpawn = false
	miniGui.DisplayOrder = 12
	miniGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	miniGui.Parent = playerGui

	local isMobile = UiPlatform.IsTouch()
	local topInsetY = ShdUiTheme.GetSafeTopInsetY()
	local HDR_H = if isMobile then 16 else 22
	local RADAR_PX = if isMobile then 104 else 224
	local FOOTER_H = if isMobile then 18 else 44
	local RADAR_SPAN_STUDS = 1600.0
	local MINI_ATLAS_PX = (FULL_WORLD / RADAR_SPAN_STUDS) * RADAR_PX

	-- On mobile, place compact radar at top-left (clear of top-right telemetry/utility and right thumb buttons)
	local miniWrap: Frame = make("Frame", miniGui, {
		Name = "MinimapContainer",
		AnchorPoint = if isMobile then Vector2.new(0, 0) else Vector2.new(1, 0),
		Position = if isMobile then UDim2.new(0, 12, 0, topInsetY) else UDim2.new(1, -14, 0, topInsetY),
		Size = UDim2.fromOffset(RADAR_PX, HDR_H + RADAR_PX + FOOTER_H),
		BackgroundColor3 = Color3.fromRGB(7, 10, 15),
		BackgroundTransparency = 0.06,
	})
	ShdUiTheme.AddCorner(miniWrap, 4)
	ShdUiTheme.AddStroke(miniWrap, C.Hairline, 1, 0.36)
	ShdUiTheme.AddCornerBrackets(miniWrap, C.SignalOrange, if isMobile then 5 else 8)

	if isMobile then
		local miniScale = Instance.new("UIScale")
		miniScale.Parent = miniWrap
		local function syncMiniScale()
			local cam = Workspace.CurrentCamera
			local vpY = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize.Y else 402.0
			miniScale.Scale = math.clamp(vpY / 402.0, 0.78, 1.0)
		end
		syncMiniScale()
		local curCam = Workspace.CurrentCamera
		if curCam then
			curCam:GetPropertyChangedSignal("ViewportSize"):Connect(syncMiniScale)
		end
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			syncMiniScale()
			local nextCam = Workspace.CurrentCamera
			if nextCam then
				nextCam:GetPropertyChangedSignal("ViewportSize"):Connect(syncMiniScale)
			end
		end)
	end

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
		Position = UDim2.fromOffset(if isMobile then 6 else 9, 0),
		Size = UDim2.new(1, if isMobile then -50 else -76, 1, 0),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 8 else 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextSecondary,
		Text = if isMobile then "MAP" else "MINIMAP",
		ZIndex = 7,
	})
	local headingLbl: TextLabel = make("TextLabel", miniHdr, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, if isMobile then -5 else -8, 0, 0),
		Size = UDim2.fromOffset(if isMobile then 46 else 62, HDR_H),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 8 else 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.SignalOrange,
		Text = "000\u{00B0} N",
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

	local miniAtlasFrame: Frame = make("Frame", radarBox, {
		Name = "MiniGeoAtlas",
		Size = UDim2.fromOffset(MINI_ATLAS_PX, MINI_ATLAS_PX),
		BackgroundTransparency = 1,
		ZIndex = 1,
	})
	bindTileUpdates(buildGeologicAtlas4K(miniAtlasFrame, 1))
	buildZoneBoundaries(miniAtlasFrame, MINI_ATLAS_PX, 2, false)
	local miniFogOverlays = buildRingFogOverlays(miniAtlasFrame, MINI_ATLAS_PX, 4, false)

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
	ShdUiTheme.AddStroke(rangeRing, C.HairlineBright, 1, 0.78)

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
	ShdUiTheme.AddStroke(outerRing, C.Hairline, 1, 0.85)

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
		Size = UDim2.new(1, 0, 0, if isMobile then 10 else 12),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 7 else 9,
		TextColor3 = C.TextMuted,
		Text = if isMobile then "W \u{00B7} N \u{00B7} E" else "W      \u{00B7}      N      \u{00B7}      E",
		ZIndex = 4,
	})
	make("Frame", radarBox, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(10, 2),
		BackgroundColor3 = C.SignalOrange,
		ZIndex = 5,
	})

	local footerTopY = HDR_H + RADAR_PX
	make("Frame", miniWrap, {
		Position = UDim2.fromOffset(0, footerTopY),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = C.Hairline,
		BackgroundTransparency = 0.5,
		ZIndex = 6,
	})

	local miniBlips: { { Poi: MapPoiDef, Dot: Frame, Lbl: TextLabel } } = {}
	for _, poi in POIS do
		local isShop = poi.Category == "SHOP"
		local glyph = getMiniGlyphText(resolvePoiIconKind(poi))
		local dotSz = if isShop then 12 else 7
		local dot: Frame = make("Frame", radarBox, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(dotSz, dotSz),
			BackgroundColor3 = if isShop then Color3.fromRGB(9, 14, 22) else poi.Color,
			ZIndex = if isShop then 5 else 4,
		})
		ShdUiTheme.AddCorner(dot, if isShop then 3 else 4)
		ShdUiTheme.AddStroke(dot, if isShop then poi.Color else C.Obsidian, if isShop then 1.3 else 1.0, 0.08)

		if isShop and glyph ~= "" then
			make("TextLabel", dot, {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = F.Heavy,
				TextSize = 10,
				TextColor3 = poi.Color,
				Text = glyph,
				ZIndex = 6,
			})
		end

		local lbl: TextLabel = make("TextLabel", radarBox, {
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(48, 10),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 10,
			TextColor3 = poi.Color,
			Text = poi.ShortCode,
			ZIndex = 4,
		})
		ShdUiTheme.StyleWorldText(lbl, 0.12)
		table.insert(miniBlips, { Poi = poi, Dot = dot, Lbl = lbl })
	end

	local miniWpPin: Frame = make("Frame", radarBox, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(7, 7),
		Rotation = 45,
		BackgroundColor3 = C.AmberWarning,
		Visible = false,
		ZIndex = 6,
	})
	ShdUiTheme.AddStroke(miniWpPin, C.TextPrimary, 1.2, 0)

	-- Pulsing Player Marker dead-center in Minimap
	local miniPlayerHolder: Frame = make("Frame", radarBox, {
		Name = "MiniPlayerHolder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(if isMobile then 40 else 64, if isMobile then 40 else 64),
		BackgroundTransparency = 1,
		ZIndex = 7,
	})
	local miniPlayerRig = createPulsingPlayerMarker(
		miniPlayerHolder,
		if isMobile then 12 else 17,
		if isMobile then 12 else 16,
		if isMobile then 42 else 68,
		7
	)

	local zoneDot: Frame = make("Frame", miniWrap, {
		Position = UDim2.fromOffset(if isMobile then 6 else 9, footerTopY + (if isMobile then 6 else 9)),
		Size = UDim2.fromOffset(if isMobile then 5 else 6, if isMobile then 5 else 6),
		BackgroundColor3 = C.SafeEmerald,
		ZIndex = 6,
	})
	local zdCorner = Instance.new("UICorner")
	zdCorner.CornerRadius = UDim.new(0.5, 0)
	zdCorner.Parent = zoneDot

	local zoneLbl: TextLabel = make("TextLabel", miniWrap, {
		Position = UDim2.fromOffset(if isMobile then 15 else 20, footerTopY + (if isMobile then 2 else 5)),
		Size = UDim2.new(1, if isMobile then -18 else -76, 0, if isMobile then 14 else 15),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = if isMobile then 9 else 11,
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
		TextSize = 11,
		Text = "[M] MAP",
		AutoButtonColor = false,
		Visible = not isMobile,
		ZIndex = 7,
	})
	ShdUiTheme.AddCorner(mapKeyBadge, 3)
	ShdUiTheme.AddStroke(mapKeyBadge, C.SignalOrange, 1, 0.45)

	local xyzLbl: TextLabel = make("TextLabel", miniWrap, {
		Position = UDim2.fromOffset(9, footerTopY + 23),
		Size = UDim2.new(1, -72, 0, 15),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextMuted,
		Text = "X 0   Y 0   Z 0",
		Visible = not isMobile,
		ZIndex = 6,
	})

	local wpMiniLbl: TextLabel = make("TextLabel", miniWrap, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, if isMobile then -4 else -7, 0, footerTopY + (if isMobile then 2 else 23)),
		Size = UDim2.fromOffset(if isMobile then 46 else 62, if isMobile then 14 else 15),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 8 else 10,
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
	-- 2. OPTION 1: SHD HOLOGRAPHIC MEGA-MAP (THE DIVISION STYLE, FULL-BLEED)
	-- =========================================================================
	local bigGui = Instance.new("ScreenGui")
	bigGui.Name = "ShdTacticalBigMapHUD"
	bigGui.IgnoreGuiInset = true
	bigGui.ResetOnSpawn = false
	bigGui.DisplayOrder = 28
	bigGui.Enabled = false
	bigGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bigGui.Parent = playerGui

	-- Modal input catcher + full-bleed dark holographic map viewport
	local mapViewport: Frame = make("Frame", bigGui, {
		Name = "MegaMapViewport",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(5, 7, 11),
		BackgroundTransparency = 0.04,
		ClipsDescendants = true,
		Active = true,
	})

	local modalSink: TextButton = make("TextButton", mapViewport, {
		Name = "MapDragCatcher",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Modal = true,
		Active = true,
		Selectable = false,
		ZIndex = 0,
	})

	local mapCanvas: Frame = make("Frame", mapViewport, {
		Name = "MegaMapCanvas",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(MAP_CANVAS_SIZE, MAP_CANVAS_SIZE),
		BackgroundColor3 = Color3.fromRGB(8, 12, 18),
		ZIndex = 1,
	})
	ShdUiTheme.AddStroke(mapCanvas, C.Hairline, 1, 0.68)

	local mapScale = Instance.new("UIScale")
	mapScale.Scale = 1.0
	mapScale.Parent = mapCanvas

	-- Native 4K (4x4 1024px) semi-3D geologic terrain tile atlas
	bindTileUpdates(buildGeologicAtlas4K(mapCanvas, 1))

	-- Light holographic tint so 4K South Jakarta terrain stays crisp & readable
	make("Frame", mapCanvas, {
		Name = "HoloTintOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(6, 10, 16),
		BackgroundTransparency = 0.86,
		ZIndex = 2,
	})

	-- Canonical Ring 1/2/3 organic city borders, Smuggler district contour, and 21-vertex Safe Shelter polygon
	buildZoneBoundaries(mapCanvas, MAP_CANVAS_SIZE, 2, true)
	local bigFogOverlays = buildRingFogOverlays(mapCanvas, MAP_CANVAS_SIZE, 4, true)

	-- Tactical Grid (A-H, 1-8)
	local colLetters = { "A", "B", "C", "D", "E", "F", "G", "H" }
	for i = 0, 8 do
		local x = (i / 8) * MAP_CANVAS_SIZE
		make("Frame", mapCanvas, {
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(1, MAP_CANVAS_SIZE),
			BackgroundColor3 = C.TextPrimary,
			BackgroundTransparency = 0.91,
			ZIndex = 2,
		})
		if i < 8 then
			local cl: TextLabel = make("TextLabel", mapCanvas, {
				Position = UDim2.fromOffset(x + 6, 4),
				Size = UDim2.fromOffset(18, 14),
				BackgroundTransparency = 1,
				Font = F.Mono,
				TextSize = 12,
				TextColor3 = C.TextMuted,
				Text = colLetters[i + 1],
				ZIndex = 3,
			})
			ShdUiTheme.StyleWorldText(cl, 0.25)
		end
	end
	for j = 0, 8 do
		local y = (j / 8) * MAP_CANVAS_SIZE
		make("Frame", mapCanvas, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.fromOffset(MAP_CANVAS_SIZE, 1),
			BackgroundColor3 = C.TextPrimary,
			BackgroundTransparency = 0.91,
			ZIndex = 2,
		})
		if j < 8 then
			local rl: TextLabel = make("TextLabel", mapCanvas, {
				Position = UDim2.fromOffset(4, y + 6),
				Size = UDim2.fromOffset(18, 14),
				BackgroundTransparency = 1,
				Font = F.Mono,
				TextSize = 12,
				TextColor3 = C.TextMuted,
				Text = tostring(j + 1),
				ZIndex = 3,
			})
			ShdUiTheme.StyleWorldText(rl, 0.25)
		end
	end

	-- Outer Division-Style Holographic Compass Ring (N / NE / E / SE / S / SW / W / NW)
	local compassDiam = math.floor(MAP_CANVAS_SIZE * 0.86)
	local compassRing: Frame = make("Frame", mapCanvas, {
		Name = "DivisionCompassRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(compassDiam, compassDiam),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	local crCorner = Instance.new("UICorner")
	crCorner.CornerRadius = UDim.new(0.5, 0)
	crCorner.Parent = compassRing
	ShdUiTheme.AddStroke(compassRing, C.TextPrimary, 1.2, 0.82)

	local innerCompass: Frame = make("Frame", compassRing, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -54, 1, -54),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	local icCorner = Instance.new("UICorner")
	icCorner.CornerRadius = UDim.new(0.5, 0)
	icCorner.Parent = innerCompass
	ShdUiTheme.AddStroke(innerCompass, C.SignalOrange, 1, 0.78)

	local cardinals = {
		{ Text = "N", Deg = 0, Col = C.SignalOrange },
		{ Text = "NE", Deg = 45, Col = C.TextSecondary },
		{ Text = "E", Deg = 90, Col = C.TextSecondary },
		{ Text = "SE", Deg = 135, Col = C.TextSecondary },
		{ Text = "S", Deg = 180, Col = C.TextSecondary },
		{ Text = "SW", Deg = 225, Col = C.TextSecondary },
		{ Text = "W", Deg = 270, Col = C.TextSecondary },
		{ Text = "NW", Deg = 315, Col = C.TextSecondary },
	}
	local cardRadius = compassDiam * 0.5 + 14
	for _, cd in cardinals do
		local rad = math.rad(cd.Deg)
		local cx = MAP_CANVAS_SIZE * 0.5 + math.sin(rad) * cardRadius
		local cy = MAP_CANVAS_SIZE * 0.5 - math.cos(rad) * cardRadius
		local cl: TextLabel = make("TextLabel", mapCanvas, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx, cy),
			Size = UDim2.fromOffset(30, 18),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = if cd.Text == "N" then 13 else 11,
			TextColor3 = cd.Col,
			Text = cd.Text,
			ZIndex = 4,
		})
		ShdUiTheme.StyleWorldText(cl, 0.15)
	end

	-- Counter-scaled marker holders so pins & player sonar stay crisp at every zoom level
	local counterScaledMarkers: { UIScale } = {}
	local function addCounterScale(gui: GuiObject): UIScale
		local sc = Instance.new("UIScale")
		sc.Scale = 1.0
		sc.Parent = gui
		table.insert(counterScaledMarkers, sc)
		return sc
	end

	-- Custom Waypoint Marker on Big Map
	local bigWpHolder: Frame = make("Frame", mapCanvas, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 9,
	})
	addCounterScale(bigWpHolder)

	local bigWpBeam: Frame = make("Frame", bigWpHolder, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(5, 88),
		BackgroundColor3 = C.AmberWarning,
		BackgroundTransparency = 0.2,
		ZIndex = 8,
	})
	local wpBeamGrad = Instance.new("UIGradient")
	wpBeamGrad.Rotation = -90
	wpBeamGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	wpBeamGrad.Parent = bigWpBeam

	local bigWpPin: Frame = make("Frame", bigWpHolder, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		Rotation = 45,
		BackgroundColor3 = C.AmberWarning,
		ZIndex = 10,
	})
	ShdUiTheme.AddStroke(bigWpPin, C.TextPrimary, 1.5, 0)

	local bigWpTag: TextLabel = make("TextLabel", bigWpHolder, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 2),
		Size = UDim2.fromOffset(140, 16),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0.16,
		Font = F.Mono,
		TextSize = 12,
		TextColor3 = C.AmberWarning,
		Text = "WAYPOINT",
		ZIndex = 10,
	})
	ShdUiTheme.AddCorner(bigWpTag, 2)

	-- =========================================================================
	-- 2A. COMPACT TOP FILTER RIBBON (THE DIVISION 2 STYLE, SLIM & UNOBTRUSIVE)
	-- =========================================================================
	local topBarY = if isMobile then math.max(6, topInsetY - 6) else math.max(10, topInsetY - 4)
	local filterRibbon: Frame = make("Frame", mapViewport, {
		Name = "TopFilterRibbon",
		Position = UDim2.fromOffset(if isMobile then 10 else 16, topBarY),
		Size = UDim2.fromOffset(if isMobile then 360 else 486, 30),
		BackgroundTransparency = 1,
		ZIndex = 24,
	})
	local fLayout = Instance.new("UIListLayout")
	fLayout.FillDirection = Enum.FillDirection.Horizontal
	fLayout.Padding = UDim.new(0, 4)
	fLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	fLayout.Parent = filterRibbon

	if not isMobile then
		make("TextLabel", filterRibbon, {
			Size = UDim2.fromOffset(20, 26),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 12,
			TextColor3 = C.SignalOrange,
			Text = "Q",
			ZIndex = 25,
		})
	end

	local filterButtons: { [MapFilterCategory]: { Btn: TextButton, Stroke: UIStroke } } = {}
	local applyFilterVisuals: () -> ()
	for _, cat in FILTER_ORDER do
		local label = if cat == "SAFE" then "SAFE" elseif cat == "BOSS" then "APEX" else FILTER_LABELS[cat]
		local btnW = if isMobile then 60 else (if cat == "ALL" then 48 else 82)
		local btn: TextButton = make("TextButton", filterRibbon, {
			Size = UDim2.fromOffset(btnW, if isMobile then 26 else 28),
			BackgroundColor3 = Color3.fromRGB(10, 14, 21),
			BackgroundTransparency = 0.28,
			TextColor3 = C.TextSecondary,
			Font = F.Bold,
			TextSize = if isMobile then 10 else 11,
			Text = label,
			AutoButtonColor = false,
			Active = true,
			ZIndex = 25,
		})
		ShdUiTheme.AddCorner(btn, 2)
		local st = ShdUiTheme.AddStroke(btn, C.Hairline, 1, 0.58)
		filterButtons[cat] = { Btn = btn, Stroke = st }
		btn.Activated:Connect(function()
			activeFilter = cat
			if applyFilterVisuals then
				applyFilterVisuals()
			end
		end)
	end

	if not isMobile then
		make("TextLabel", filterRibbon, {
			Size = UDim2.fromOffset(20, 26),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 12,
			TextColor3 = C.SignalOrange,
			Text = "E",
			ZIndex = 25,
		})
	end

	-- =========================================================================
	-- 2B. POLISHED SHD FLOATING LEFT INSPECTOR (Aligned with Inventory & ShdUiTheme)
	-- =========================================================================
	local leftW = if isMobile then 224 else 304
	local leftH = if isMobile then 212 else 258
	local leftIntel: Frame = make("Frame", mapViewport, {
		Name = "FloatingLeftInspector",
		Position = UDim2.fromOffset(if isMobile then 10 else 16, topBarY + 38),
		Size = UDim2.fromOffset(leftW, leftH),
		BackgroundColor3 = Color3.fromRGB(10, 16, 25),
		BackgroundTransparency = 0.06,
		Active = true,
		ZIndex = 24,
	})
	ShdUiTheme.AddCorner(leftIntel, 6)
	ShdUiTheme.AddStroke(leftIntel, C.HairlineBright, 1.2, 0.25)

	local leftAccentBar: Frame = make("Frame", leftIntel, {
		Size = UDim2.new(0, 4, 1, 0),
		BackgroundColor3 = C.SafeEmerald,
		ZIndex = 26,
	})
	ShdUiTheme.AddCorner(leftAccentBar, 2)

	local intelSubLbl: TextLabel = make("TextLabel", leftIntel, {
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -24, 0, 16),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 10 else 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SafeEmerald,
		Text = "RING 0 - SAFE ZONE  42m",
		ZIndex = 26,
	})

	local intelNameLbl: TextLabel = make("TextLabel", leftIntel, {
		Position = UDim2.fromOffset(14, 27),
		Size = UDim2.new(1, -24, 0, if isMobile then 20 else 24),
		BackgroundTransparency = 1,
		Font = F.Heavy,
		TextSize = if isMobile then 15 else 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.TextPrimary,
		Text = "Safe Shelter",
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 26,
	})

	local intelCoordsPill: TextLabel = make("TextLabel", leftIntel, {
		Position = UDim2.fromOffset(14, if isMobile then 50 else 56),
		Size = UDim2.new(1, -26, 0, 22),
		BackgroundColor3 = Color3.fromRGB(20, 30, 44),
		BackgroundTransparency = 0.08,
		Font = F.Mono,
		TextSize = if isMobile then 10 else 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 214, 178),
		Text = "  GRID D6  |  X:0 Z:0",
		ZIndex = 26,
	})
	ShdUiTheme.AddCorner(intelCoordsPill, 4)
	make("Frame", intelCoordsPill, {
		Size = UDim2.new(0, 3, 1, 0),
		BackgroundColor3 = C.SignalOrange,
		ZIndex = 27,
	})

	local intelThreatLbl: TextLabel = make("TextLabel", leftIntel, {
		Position = UDim2.fromOffset(14, if isMobile then 78 else 86),
		Size = UDim2.new(1, -26, 0, if isMobile then 36 else 44),
		BackgroundTransparency = 1,
		Font = F.Body,
		TextSize = if isMobile then 12 else 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.TextSecondary,
		Text = "",
		ZIndex = 26,
	})

	local lootCard: Frame = make("Frame", leftIntel, {
		Position = UDim2.fromOffset(14, if isMobile then 116 else 134),
		Size = UDim2.new(1, -26, 0, if isMobile then 40 else 56),
		BackgroundColor3 = Color3.fromRGB(16, 25, 37),
		BackgroundTransparency = 0.1,
		ZIndex = 25,
	})
	ShdUiTheme.AddCorner(lootCard, 5)
	ShdUiTheme.AddStroke(lootCard, C.Hairline, 1, 0.35)

	local intelLootLbl: TextLabel = make("TextLabel", lootCard, {
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 1, -12),
		BackgroundTransparency = 1,
		Font = F.Body,
		TextSize = if isMobile then 11 else 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.SafeEmerald,
		Text = "",
		ZIndex = 26,
	})

	local actionRowY = leftH - 54
	local markWpBtn: TextButton = make("TextButton", leftIntel, {
		Name = "TacticalMapWaypointBtn",
		Position = UDim2.fromOffset(14, actionRowY),
		Size = UDim2.fromOffset(if isMobile then 126 else 184, 44),
		BackgroundColor3 = C.SignalOrange,
		TextColor3 = C.OrangeInk,
		Font = F.Heavy,
		TextSize = if isMobile then 12 else 13,
		Text = if isMobile then "WAYPOINT" else "SET WAYPOINT [F]",
		AutoButtonColor = true,
		Active = true,
		ZIndex = 26,
	})
	ShdUiTheme.AddCorner(markWpBtn, 5)

	local clearWpBtn: TextButton = make("TextButton", leftIntel, {
		Position = UDim2.fromOffset(if isMobile then 146 else 206, actionRowY),
		Size = UDim2.fromOffset(if isMobile then 66 else 84, 44),
		BackgroundColor3 = C.SurfaceAlt,
		TextColor3 = C.AmberWarning,
		Font = F.Heavy,
		TextSize = if isMobile then 12 else 13,
		Text = "CLEAR",
		AutoButtonColor = true,
		Active = true,
		Visible = false,
		ZIndex = 26,
	})
	ShdUiTheme.AddCorner(clearWpBtn, 5)
	ShdUiTheme.AddStroke(clearWpBtn, C.AmberWarning, 1.2, 0.3)

	local quickJumpScroll: ScrollingFrame? = nil

	-- =========================================================================
	-- 2C. COMPACT FLOATING RIGHT SECTOR STATUS
	-- =========================================================================
	local rightW = if isMobile then 148 else 206
	local rightSector: Frame = make("Frame", mapViewport, {
		Name = "FloatingRightSector",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, if isMobile then -10 else -16, 0, topBarY),
		Size = UDim2.fromOffset(rightW, if isMobile then 90 else 114),
		BackgroundColor3 = Color3.fromRGB(7, 10, 15),
		BackgroundTransparency = 0.24,
		Active = true,
		ZIndex = 24,
	})
	local rightGrad = Instance.new("UIGradient")
	rightGrad.Rotation = 180
	rightGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(0.78, 0.38),
		NumberSequenceKeypoint.new(1, 0.94),
	})
	rightGrad.Parent = rightSector

	local rightAccentBar: Frame = make("Frame", rightSector, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = C.HairlineBright,
		BackgroundTransparency = 0.35,
		ZIndex = 26,
	})

	local sectorTitleLbl: TextLabel = make("TextLabel", rightSector, {
		Position = UDim2.fromOffset(8, 5),
		Size = UDim2.new(1, -18, 0, if isMobile then 17 else 20),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = if isMobile then 12 else 16,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.TextPrimary,
		Text = "SAFE SHELTER",
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 26,
	})

	local sectorThreatLbl: TextLabel = make("TextLabel", rightSector, {
		Position = UDim2.fromOffset(8, if isMobile then 22 else 26),
		Size = UDim2.new(1, -18, 0, 13),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 9 else 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.SafeEmerald,
		Text = "RING 0 SAFE",
		ZIndex = 26,
	})

	local sectorPvpLbl: TextLabel = make("TextLabel", rightSector, {
		Position = UDim2.fromOffset(8, if isMobile then 35 else 40),
		Size = UDim2.new(1, -18, 0, 13),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 9 else 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.TextSecondary,
		Text = "PVP: DISABLED",
		ZIndex = 26,
	})

	local sectorCoordsLbl: TextLabel = make("TextLabel", rightSector, {
		Position = UDim2.fromOffset(8, if isMobile then 48 else 54),
		Size = UDim2.new(1, -18, 0, 13),
		BackgroundTransparency = 1,
		Font = F.Mono,
		TextSize = if isMobile then 8 else 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.TextMuted,
		Text = "X 0 Y 0 Z 0 [D6]",
		ZIndex = 26,
	})

	local closeBtn: TextButton = make("TextButton", rightSector, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -7),
		Size = UDim2.fromOffset(if isMobile then 76 else 96, if isMobile then 26 else 30),
		BackgroundColor3 = C.SurfaceAlt,
		TextColor3 = C.TextPrimary,
		Font = F.Bold,
		TextSize = if isMobile then 10 else 11,
		Text = if isMobile then "CLOSE" else "CLOSE [M]",
		AutoButtonColor = false,
		Active = true,
		ZIndex = 26,
	})
	ShdUiTheme.AddCorner(closeBtn, 2)
	ShdUiTheme.AddStroke(closeBtn, C.HairlineBright, 1, 0.35)

	-- =========================================================================
	-- 2D. COMPACT BOTTOM KEYBIND & ZOOM BAR
	-- =========================================================================
	local bottomBar: Frame = make("Frame", mapViewport, {
		Name = "BottomTacticalBar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundTransparency = 1,
		ZIndex = 24,
	})

	if not isMobile then
		make("TextLabel", bottomBar, {
			Position = UDim2.fromOffset(16, 0),
			-- Leave room on the right for both Guide and the zoom controls.
			Size = UDim2.new(1, -348, 1, 0),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextMuted,
			Text = "[F] MARK WP   [L-CLICK] CUSTOM WP   [R-CLICK] CLEAR   [Q/E] FILTER   [C] CENTER   [M/ESC] CLOSE",
			ZIndex = 25,
		})
	end

	local zoomRow: Frame = make("Frame", bottomBar, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, if isMobile then -10 else -16, 0.5, 0),
		Size = UDim2.fromOffset(if isMobile then 212 else 224, 32),
		BackgroundColor3 = Color3.fromRGB(10, 14, 21),
		BackgroundTransparency = 0.18,
		Active = true,
		ZIndex = 25,
	})
	ShdUiTheme.AddCorner(zoomRow, 3)
	ShdUiTheme.AddStroke(zoomRow, C.Hairline, 1, 0.42)
	local zl = Instance.new("UIListLayout")
	zl.FillDirection = Enum.FillDirection.Horizontal
	zl.Padding = UDim.new(0, 3)
	zl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	zl.VerticalAlignment = Enum.VerticalAlignment.Center
	zl.Parent = zoomRow

	local zOutB: TextButton = make("TextButton", zoomRow, {
		Size = UDim2.fromOffset(28, 26), BackgroundColor3 = C.SurfaceAlt, TextColor3 = C.TextPrimary,
		Font = F.Bold, TextSize = 14, Text = "-", AutoButtonColor = false, Active = true, ZIndex = 26,
	})
	ShdUiTheme.AddCorner(zOutB, 2)
	local zoomLblBig: TextLabel = make("TextLabel", zoomRow, {
		Size = UDim2.fromOffset(42, 26), BackgroundTransparency = 1, TextColor3 = C.SignalOrange,
		Font = F.Mono, TextSize = 12, Text = "100%", ZIndex = 26,
	})
	local zInB: TextButton = make("TextButton", zoomRow, {
		Size = UDim2.fromOffset(28, 26), BackgroundColor3 = C.SurfaceAlt, TextColor3 = C.TextPrimary,
		Font = F.Bold, TextSize = 14, Text = "+", AutoButtonColor = false, Active = true, ZIndex = 26,
	})
	ShdUiTheme.AddCorner(zInB, 2)
	local zFitB: TextButton = make("TextButton", zoomRow, {
		Size = UDim2.fromOffset(38, 26), BackgroundColor3 = C.Surface, TextColor3 = C.TextSecondary,
		Font = F.Mono, TextSize = 12, Text = "FIT", AutoButtonColor = false, Active = true, ZIndex = 26,
	})
	ShdUiTheme.AddCorner(zFitB, 2)
	local zMeB: TextButton = make("TextButton", zoomRow, {
		Size = UDim2.fromOffset(if isMobile then 56 else 64, 26), BackgroundColor3 = C.Surface, TextColor3 = C.SignalOrange,
		Font = F.Mono, TextSize = 12, Text = "CENTER", AutoButtonColor = false, Active = true, ZIndex = 26,
	})
	ShdUiTheme.AddCorner(zMeB, 2)

	-- =========================================================================
	-- 2F. POI MARKERS (WITH VERTICAL BEACON BEAM) & PULSING PLAYER ON BIG MAP
	-- =========================================================================
	local poiVisuals: { PoiMarkerVisual } = {}
	local refreshSelectedInspector: () -> ()

	local function getSelectedPoi(): MapPoiDef
		for _, p in POIS do
			if p.Id == selectedPoiId then
				return p
			end
		end
		return POIS[1]
	end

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
		bigWpBeam.BackgroundColor3 = wp.Color
		bigWpHolder.Visible = true
		clearWpBtn.Visible = true
	end

	local function clearWaypoint()
		activeWaypoint = nil
		destroyWorldBeacon()
		bigWpHolder.Visible = false
		miniWpPin.Visible = false
		wpMiniLbl.Visible = false
		clearWpBtn.Visible = false
	end

	markWpBtn.Activated:Connect(function()
		local p = getSelectedPoi()
		setWaypoint(p.Pos.X, p.Pos.Y, p.ShortCode, p.Color)
	end)
	clearWpBtn.Activated:Connect(clearWaypoint)

	for _, poi in POIS do
		local u, v = worldToUV(poi.Pos.X, poi.Pos.Y)
		local px, py = u * MAP_CANVAS_SIZE, v * MAP_CANVAS_SIZE
		local ringDiam = math.clamp((poi.Radius / FULL_WORLD) * MAP_CANVAS_SIZE * 2.2, 26, 86)

		local ringFrame: Frame = make("Frame", mapCanvas, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(px, py),
			Size = UDim2.fromOffset(ringDiam, ringDiam),
			BackgroundColor3 = poi.Color,
			BackgroundTransparency = 0.91,
			ZIndex = 4,
		})
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.5, 0)
		rc.Parent = ringFrame
		ShdUiTheme.AddStroke(ringFrame, poi.Color, 1.2, 0.45)

		local markerWrap: Frame = make("Frame", mapCanvas, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(px, py),
			Size = UDim2.fromOffset(34, 34),
			BackgroundTransparency = 1,
			ZIndex = if poi.Category == "SHOP" then 7 else 6,
		})
		addCounterScale(markerWrap)

		-- Slim vertical Division-style holographic beacon beam (shown when selected)
		local beam: Frame = make("Frame", markerWrap, {
			Name = "SelectedBeaconBeam",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(4, 72),
			BackgroundColor3 = C.SignalOrange,
			BackgroundTransparency = 0.18,
			Visible = false,
			ZIndex = 5,
		})
		local bGrad = Instance.new("UIGradient")
		bGrad.Rotation = -90
		bGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.55, 0.58),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		bGrad.Parent = beam

		local halo: Frame = make("Frame", markerWrap, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(38, 38),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 6,
		})
		ShdUiTheme.AddCorner(halo, 10)
		local haloStroke = ShdUiTheme.AddStroke(halo, C.SignalOrange, 2.0, 0.2)

		-- Option 1: SHD Tactical Rounded Badge with unique geometric glyph
		local pinRing: Frame = make("Frame", markerWrap, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = Color3.fromRGB(10, 16, 25),
			BackgroundTransparency = 0.05,
			ZIndex = 7,
		})
		ShdUiTheme.AddCorner(pinRing, 7)
		local pinRingStroke = ShdUiTheme.AddStroke(pinRing, poi.Color, 1.8, 0.06)
		buildShdTacticalGlyph(pinRing, resolvePoiIconKind(poi), poi.Color, 8)

		local tag: TextLabel = make("TextLabel", markerWrap, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, -2),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(48, 15),
			BackgroundColor3 = Color3.fromRGB(9, 14, 22),
			BackgroundTransparency = 0.12,
			Font = F.Mono,
			TextSize = 11,
			TextColor3 = C.TextPrimary,
			Text = "  " .. poi.ShortCode .. "  ",
			ZIndex = 8,
		})
		ShdUiTheme.AddCorner(tag, 3)
		ShdUiTheme.AddStroke(tag, C.Hairline, 1, 0.35)
		make("Frame", tag, {
			Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = poi.Color,
			ZIndex = 9,
		})

		local visEntry: PoiMarkerVisual = {
			Poi = poi,
			RingZone = ringFrame,
			Holder = markerWrap,
			Beam = beam,
			Halo = halo,
			HaloStroke = haloStroke,
			PinRing = pinRing,
			PinRingStroke = pinRingStroke,
			Tag = tag,
			Hovered = false,
		}

		local hitBtn: TextButton = make("TextButton", markerWrap, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(44, 44),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			ZIndex = 9,
		})
		hitBtn.MouseEnter:Connect(function()
			visEntry.Hovered = true
			refreshSelectedInspector()
		end)
		hitBtn.MouseLeave:Connect(function()
			visEntry.Hovered = false
			refreshSelectedInspector()
		end)
		hitBtn.Activated:Connect(function()
			selectedPoiId = poi.Id
			refreshSelectedInspector()
		end)

		table.insert(poiVisuals, visEntry)
	end

	-- Live Pulsing Player Marker on Big Map (counter-scaled so sonar stays crisp at any zoom)
	local bigPlayerHolder: Frame = make("Frame", mapCanvas, {
		Name = "BigMapPulsingPlayer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(80, 80),
		BackgroundTransparency = 1,
		ZIndex = 12,
	})
	addCounterScale(bigPlayerHolder)
	local bigPlayerRig = createPulsingPlayerMarker(bigPlayerHolder, 20, 20, 82, 12)

	-- Inspector & Filter Refresh Functions
	refreshSelectedInspector = function()
		local sel = getSelectedPoi()
		leftAccentBar.BackgroundColor3 = sel.Color
		intelNameLbl.Text = sel.Name
		intelSubLbl.TextColor3 = sel.Color
		intelCoordsPill.Text = string.format(
			"  GRID %s  |  X: %d  Z: %d",
			getGridCode(sel.Pos.X, sel.Pos.Y),
			math.floor(sel.Pos.X),
			math.floor(sel.Pos.Y)
		)
		intelThreatLbl.Text = if sel.Category == "SHOP" then sel.DangerHint else ("THREAT: " .. sel.DangerHint)
		intelLootLbl.Text = if sel.Category == "SHOP" then ("SERVICES: " .. sel.LootHint) else ("LOOT: " .. sel.LootHint)

		local distText = ""
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local dM = math.floor((Vector2.new(hrp.Position.X, hrp.Position.Z) - sel.Pos).Magnitude * 0.28 + 0.5)
			distText = string.format("   %dm", dM)
		end
		intelSubLbl.Text = sel.ZoneTag .. distText

		local function getUnlockedRings(): number
			local raw = localPlayer:GetAttribute(MissionConfig.UnlockedRingsAttribute)
			return if typeof(raw) == "number" then math.clamp(math.floor(raw), 0, 3) else 0
		end

		local function getPoiRequiredRing(cat: MapFilterCategory): number
			if cat == "SAFE" then
				return 0
			elseif cat == "PERIMETER" then
				return 1
			elseif cat == "LAWLESS" then
				return 2
			elseif cat == "BOSS" then
				return 3
			end
			return 0
		end

		local unlockedRingsNow = getUnlockedRings()
		for _, vis in poiVisuals do
			local isSel = vis.Poi.Id == sel.Id
			local isHighlighted = isSel or vis.Hovered
			local isUnlocked = unlockedRingsNow >= getPoiRequiredRing(vis.Poi.Category)
			local matchesFilter = isUnlocked and (activeFilter == "ALL" or vis.Poi.Category == activeFilter)
			vis.Holder.Visible = matchesFilter
			vis.RingZone.Visible = matchesFilter and vis.Poi.Category ~= "SHOP"
			vis.Beam.Visible = isSel and matchesFilter
			vis.Beam.BackgroundColor3 = if isSel then C.SignalOrange else vis.Poi.Color
			vis.Halo.Visible = isHighlighted and matchesFilter
			vis.HaloStroke.Color = if isSel then C.SignalOrange else vis.Poi.Color
			vis.PinRing.Size = if isHighlighted then UDim2.fromOffset(32, 32) else UDim2.fromOffset(26, 26)
			vis.PinRingStroke.Color = if isSel then C.SignalOrange else vis.Poi.Color
			vis.PinRingStroke.Thickness = if isHighlighted then 2.4 else 1.8
			-- Prevent label overlap among the 9 Safe Shelter shops when zoomed far out
			if vis.Poi.Category == "SHOP" then
				vis.Tag.Visible = isHighlighted or activeFilter == "SHOP" or mapZoom >= 1.45
			else
				vis.Tag.Visible = true
			end
		end

		if quickJumpScroll then
			for _, ch in quickJumpScroll:GetChildren() do
				if ch:IsA("GuiObject") then
					ch:Destroy()
				end
			end
			for idx, p in POIS do
				if activeFilter ~= "ALL" and p.Category ~= activeFilter then
					continue
				end
				local isSel = p.Id == sel.Id
				local row: TextButton = make("TextButton", quickJumpScroll, {
					LayoutOrder = idx,
					Size = UDim2.new(1, -6, 0, 34),
					BackgroundColor3 = if isSel then Color3.fromRGB(26, 19, 14) else Color3.fromRGB(10, 14, 21),
					BackgroundTransparency = if isSel then 0.14 else 0.32,
					Text = "",
					AutoButtonColor = false,
					Active = true,
					ZIndex = 25,
				})
				make("Frame", row, {
					Size = UDim2.new(0, 3, 1, 0),
					BackgroundColor3 = if isSel then C.SignalOrange else p.Color,
					ZIndex = 26,
				})
				make("TextLabel", row, {
					Position = UDim2.fromOffset(10, 0),
					Size = UDim2.new(1, -68, 1, 0),
					BackgroundTransparency = 1,
					Font = F.Bold,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = if isSel then C.TextPrimary else C.TextSecondary,
					Text = p.Name,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 26,
				})
				make("TextLabel", row, {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -8, 0, 0),
					Size = UDim2.fromOffset(52, 34),
					BackgroundTransparency = 1,
					Font = F.Mono,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextColor3 = p.Color,
					Text = p.ShortCode,
					ZIndex = 26,
				})
				row.Activated:Connect(function()
					selectedPoiId = p.Id
					refreshSelectedInspector()
				end)
			end
		end
	end

	applyFilterVisuals = function()
		for _, cat in FILTER_ORDER do
			local entry = filterButtons[cat]
			if entry then
				local isAct = cat == activeFilter
				entry.Btn.BackgroundColor3 = if isAct then C.SignalOrange else Color3.fromRGB(10, 14, 21)
				entry.Btn.BackgroundTransparency = if isAct then 0 else 0.26
				entry.Btn.TextColor3 = if isAct then C.OrangeInk else C.TextSecondary
				entry.Stroke.Color = if isAct then C.SignalOrange else C.Hairline
				entry.Stroke.Transparency = if isAct then 0 else 0.55
			end
		end
		refreshSelectedInspector()
	end

	-- =========================================================================
	-- 2G. ZOOM, PAN, PINCH-TO-ZOOM & KEYBOARD SHORTCUTS
	-- =========================================================================
	local function getBigMapFitScale(): number
		local vp = mapViewport.AbsoluteSize
		if vp.X < 60 or vp.Y < 60 then
			return 1.0
		end
		return math.clamp(math.min(vp.X, vp.Y) * 0.90 / MAP_CANVAS_SIZE, 0.58, 1.45)
	end

	local function applyBigMapTransform()
		mapZoom = math.clamp(mapZoom, 0.85, 3.6)
		local actualScale = getBigMapFitScale() * mapZoom
		mapScale.Scale = actualScale

		local markerInv = 1.0 / math.pow(math.max(mapZoom, 0.85), 0.68)
		for _, sc in counterScaledMarkers do
			sc.Scale = markerInv
		end

		local vp = mapViewport.AbsoluteSize
		local scaled = MAP_CANVAS_SIZE * actualScale
		local maxX = math.max(120, (scaled - vp.X) * 0.5 + 140)
		local maxY = math.max(100, (scaled - vp.Y) * 0.5 + 120)
		mapPan = Vector2.new(math.clamp(mapPan.X, -maxX, maxX), math.clamp(mapPan.Y, -maxY, maxY))
		mapCanvas.Position = UDim2.new(0.5, mapPan.X, 0.5, mapPan.Y)
		zoomLblBig.Text = string.format("%d%%", math.floor(mapZoom * 100 + 0.5))
		for _, vis in poiVisuals do
			if vis.Poi.Category == "SHOP" then
				vis.Tag.Visible = (vis.Poi.Id == selectedPoiId) or vis.Hovered or activeFilter == "SHOP" or mapZoom >= 1.45
			end
		end
	end

	local function centerOnPlayer()
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			mapZoom = math.max(mapZoom, 1.9)
			local u, v = worldToUV(hrp.Position.X, hrp.Position.Z)
			local actualScale = getBigMapFitScale() * mapZoom
			mapPan = Vector2.new((0.5 - u) * MAP_CANVAS_SIZE * actualScale, (0.5 - v) * MAP_CANVAS_SIZE * actualScale)
			applyBigMapTransform()
		end
	end

	mapViewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyBigMapTransform)
	zOutB.Activated:Connect(function()
		mapZoom -= 0.25
		applyBigMapTransform()
	end)
	zInB.Activated:Connect(function()
		mapZoom += 0.25
		applyBigMapTransform()
	end)
	zFitB.Activated:Connect(function()
		mapZoom = 1.0
		mapPan = Vector2.zero
		applyBigMapTransform()
	end)
	zMeB.Activated:Connect(centerOnPlayer)

	local draggingMap = false
	local dragIsTouch = false
	local lastMapPos = Vector2.zero
	local dragMovedPx = 0
	local activeMapTouches: { [InputObject]: Vector2 } = {}
	local lastMapPinchDist: number? = nil

	local function onMapPointerDown(input: InputObject)
		if not bigMapOpen then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingMap = true
			dragIsTouch = false
			dragMovedPx = 0
			lastMapPos = UserInputService:GetMouseLocation()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local pt = Vector2.new(input.Position.X, input.Position.Y)
			activeMapTouches[input] = pt
			local pts: { Vector2 } = {}
			for _, v in activeMapTouches do
				table.insert(pts, v)
			end
			if #pts >= 2 then
				lastMapPinchDist = (pts[1] - pts[2]).Magnitude
				draggingMap = false
			else
				lastMapPinchDist = nil
				draggingMap = true
				dragIsTouch = true
				dragMovedPx = 0
				lastMapPos = pt
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			clearWaypoint()
		end
	end

	modalSink.InputBegan:Connect(onMapPointerDown)
	mapViewport.InputBegan:Connect(onMapPointerDown)
	mapViewport.InputChanged:Connect(function(input: InputObject)
		if bigMapOpen and input.UserInputType == Enum.UserInputType.MouseWheel then
			mapZoom += input.Position.Z * 0.22
			applyBigMapTransform()
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not bigMapOpen then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch and activeMapTouches[input] then
			local pt = Vector2.new(input.Position.X, input.Position.Y)
			activeMapTouches[input] = pt
			local pts: { Vector2 } = {}
			for _, v in activeMapTouches do
				table.insert(pts, v)
			end
			if #pts >= 2 then
				local dist = (pts[1] - pts[2]).Magnitude
				if lastMapPinchDist and lastMapPinchDist > 12 then
					mapZoom *= math.clamp(dist / lastMapPinchDist, 0.85, 1.15)
					applyBigMapTransform()
				end
				lastMapPinchDist = dist
				return
			elseif draggingMap and dragIsTouch then
				local delta = pt - lastMapPos
				dragMovedPx += delta.Magnitude
				mapPan += delta
				lastMapPos = pt
				applyBigMapTransform()
			end
		elseif draggingMap and not dragIsTouch and input.UserInputType == Enum.UserInputType.MouseMovement then
			local cur = UserInputService:GetMouseLocation()
			local delta = cur - lastMapPos
			dragMovedPx += delta.Magnitude
			mapPan += delta
			lastMapPos = cur
			applyBigMapTransform()
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			activeMapTouches[input] = nil
			lastMapPinchDist = nil
			if draggingMap and dragIsTouch then
				draggingMap = false
				if dragMovedPx < 7 and bigMapOpen then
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
		elseif draggingMap and not dragIsTouch and input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingMap = false
			if dragMovedPx < 7 and bigMapOpen then
				local mouseLoc = UserInputService:GetMouseLocation()
				local absPos = mapCanvas.AbsolutePosition
				local absSize = mapCanvas.AbsoluteSize
				if absSize.X > 10 and absSize.Y > 10 then
					local u = (mouseLoc.X - absPos.X) / absSize.X
					local v = (mouseLoc.Y - absPos.Y) / absSize.Y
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
			applyFilterVisuals()
			applyBigMapTransform()
			ContextActionService:BindActionAtPriority(
				MAP_SINK_ACTION,
				function(_name: string, _state: Enum.UserInputState, inp: InputObject)
					if inp.UserInputType == Enum.UserInputType.MouseWheel and inp.Position.Z ~= 0 then
						mapZoom += inp.Position.Z * 0.22
						applyBigMapTransform()
					end
					return Enum.ContextActionResult.Sink
				end,
				false,
				Enum.ContextActionPriority.High.Value + 450,
				Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space,
				Enum.UserInputType.MouseWheel
			)
		else
			ContextActionService:UnbindAction(MAP_SINK_ACTION)
			draggingMap = false
			table.clear(activeMapTouches)
		end
	end

	closeBtn.Activated:Connect(function()
		ShdTacticalMapClient.CloseBigMap()
	end)

	local function cycleFilter(dir: number)
		local idx = table.find(FILTER_ORDER, activeFilter) or 1
		local nextIdx = ((idx - 1 + dir) % #FILTER_ORDER) + 1
		activeFilter = FILTER_ORDER[nextIdx]
		applyFilterVisuals()
	end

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
		elseif bigMapOpen then
			if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
				ShdTacticalMapClient.CloseBigMap()
			elseif input.KeyCode == Enum.KeyCode.Q then
				cycleFilter(-1)
			elseif input.KeyCode == Enum.KeyCode.E then
				cycleFilter(1)
			elseif input.KeyCode == Enum.KeyCode.F then
				local p = getSelectedPoi()
				setWaypoint(p.Pos.X, p.Pos.Y, p.ShortCode, p.Color)
			elseif input.KeyCode == Enum.KeyCode.C then
				centerOnPlayer()
			end
		end
	end)

	-- =========================================================================
	-- 2E. SQUAD (CYAN) & OTHER-SQUAD (UNIFORM RED CIRCLE) MAP BLIP POOLS
	-- =========================================================================
	local SQUAD_CYAN = Color3.fromRGB(56, 189, 248)
	type MapPlayerBlip = {
		MiniDot: Frame,
		MiniCorner: UICorner,
		BigDot: Frame,
		BigCorner: UICorner,
		BigLbl: TextLabel,
		MiniOutlaw: Frame,
		BigOutlaw: Frame,
	}
	local playerBlips: { [Player]: MapPlayerBlip } = {}

	local function getOrCreatePlayerBlip(plr: Player): MapPlayerBlip
		local existing = playerBlips[plr]
		if existing then
			return existing
		end

		local miniDot: Frame = make("Frame", radarBox, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = C.CriticalRed,
			Visible = false,
			ZIndex = 6,
		})
		local miniCorner = Instance.new("UICorner")
		miniCorner.CornerRadius = UDim.new(0.5, 0)
		miniCorner.Parent = miniDot
		ShdUiTheme.AddStroke(miniDot, C.Obsidian, 1.1, 0.08)

		local bigDot: Frame = make("Frame", mapCanvas, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(11, 11),
			BackgroundColor3 = C.CriticalRed,
			Visible = false,
			ZIndex = 12,
		})
		local bigCorner = Instance.new("UICorner")
		bigCorner.CornerRadius = UDim.new(0.5, 0)
		bigCorner.Parent = bigDot
		ShdUiTheme.AddStroke(bigDot, C.Obsidian, 1.3, 0.05)

		local bigLbl: TextLabel = make("TextLabel", mapCanvas, {
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(90, 13),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 12,
			TextColor3 = SQUAD_CYAN,
			Text = plr.DisplayName,
			Visible = false,
			ZIndex = 12,
		})
		ShdUiTheme.StyleWorldText(bigLbl, 0.1)

		local rec: MapPlayerBlip = {
			MiniDot = miniDot,
			MiniCorner = miniCorner,
			BigDot = bigDot,
			BigCorner = bigCorner,
			BigLbl = bigLbl,
			MiniOutlaw = OutlawMarker.CreateIcon(radarBox, 18, 7),
			BigOutlaw = OutlawMarker.CreateIcon(mapCanvas, 26, 13),
		}
		rec.MiniOutlaw.Visible = false
		rec.BigOutlaw.Visible = false
		playerBlips[plr] = rec
		return rec
	end

	-- Approximate area of the bounty this player tracks from a bounty board
	local trackMini = OutlawMarker.CreateIcon(radarBox, 18, 7)
	trackMini.Visible = false
	local trackArea: Frame = make("Frame", mapCanvas, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.CriticalRed,
		BackgroundTransparency = 0.72,
		Visible = false,
		ZIndex = 11,
	})
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0.5, 0)
	trackCorner.Parent = trackArea
	ShdUiTheme.AddStroke(trackArea, C.CriticalRed, 1.6, 0.1)
	OutlawMarker.CreateIcon(trackArea, 20, 12)
	local trackLbl: TextLabel = make("TextLabel", mapCanvas, {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(180, 18),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = 14,
		TextColor3 = C.TextPrimary,
		Visible = false,
		ZIndex = 13,
	})
	ShdUiTheme.StyleWorldText(trackLbl, 0.1)

	Players.PlayerRemoving:Connect(function(plr: Player)
		local rec = playerBlips[plr]
		if rec then
			rec.MiniDot:Destroy()
			rec.BigDot:Destroy()
			rec.BigLbl:Destroy()
			rec.MiniOutlaw:Destroy()
			rec.BigOutlaw:Destroy()
			playerBlips[plr] = nil
		end
	end)

	-- =========================================================================
	-- 2F. RING LOCK / FOG-OF-WAR SYNC (SAFE SHELTER OPEN; RING 1 -> 2 -> 3)
	-- =========================================================================
	local function getRequiredRingForCategory(cat: MapFilterCategory): number
		if cat == "SAFE" then
			return 0
		elseif cat == "PERIMETER" then
			return 1
		elseif cat == "LAWLESS" then
			return 2
		elseif cat == "BOSS" then
			return 3
		end
		return 0
	end

	local function refreshRingFogState(animate: boolean)
		local raw = localPlayer:GetAttribute(MissionConfig.UnlockedRingsAttribute)
		local unlocked = if typeof(raw) == "number" then math.clamp(math.floor(raw), 0, 3) else 0
		for _, list in { miniFogOverlays, bigFogOverlays } do
			for _, ov in list do
				local locked = unlocked < ov.Ring
				if locked then
					ov.Frame.Visible = true
					ov.Frame.BackgroundTransparency = 0.12
					if ov.Badge then
						ov.Badge.Visible = true
					end
				elseif animate and ov.Frame.Visible then
					if ov.Badge then
						ov.Badge.Visible = false
					end
					local tw = TweenService:Create(ov.Frame, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						BackgroundTransparency = 1,
					})
					tw.Completed:Connect(function()
						ov.Frame.Visible = false
					end)
					tw:Play()
				else
					ov.Frame.Visible = false
					if ov.Badge then
						ov.Badge.Visible = false
					end
				end
			end
		end
		if refreshSelectedInspector then
			refreshSelectedInspector()
		end
	end

	refreshRingFogState(false)
	localPlayer:GetAttributeChangedSignal(MissionConfig.UnlockedRingsAttribute):Connect(function()
		refreshRingFogState(true)
	end)

	-- =========================================================================
	-- 3. REAL-TIME RENDER LOOP (PULSING PLAYER SONAR + MINIMAP + MEGA-MAP)
	-- =========================================================================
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
		local zoneIdStr = if typeof(zoneIdRaw) == "string" then zoneIdRaw else "SafeShelter"
		local zDef = (ZoneConfig.Zones :: any)[zoneIdStr]
		local zName = if zDef then zDef.ShortLabel else "FRONTIER"
		local zCol = if zDef then zDef.BadgeColor else C.PostureCyan
		local gridCode = getGridCode(pos.X, pos.Z)
		local u, v = worldToUV(pos.X, pos.Z)

		local cam = Workspace.CurrentCamera
		local look = if cam then cam.CFrame.LookVector else hrp.CFrame.LookVector
		local yawDeg = math.deg(math.atan2(look.X, -look.Z))
		local now = os.clock()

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

		if not hideMini then
			zoneDot.BackgroundColor3 = zCol
			zoneLbl.Text = string.format("%s  [%s]", zName, gridCode)
			xyzLbl.Text = string.format("X %d  Y %d  Z %d", ix, iy, iz)
			headingLbl.Text = string.format("%03d\u{00B0} %s", deg360, card)

			local halfRadar = RADAR_PX * 0.5
			miniAtlasFrame.Position = UDim2.fromOffset(halfRadar - u * MINI_ATLAS_PX, halfRadar - v * MINI_ATLAS_PX)
			stepPulsingPlayerRig(miniPlayerRig, now, yawDeg)

			local halfSpan = RADAR_SPAN_STUDS * 0.5
			local unlockedNowRaw = localPlayer:GetAttribute(MissionConfig.UnlockedRingsAttribute)
			local unlockedNow = if typeof(unlockedNowRaw) == "number" then math.clamp(math.floor(unlockedNowRaw), 0, 3) else 0
			for _, item in miniBlips do
				local poiUnlocked = unlockedNow >= getRequiredRingForCategory(item.Poi.Category)
				if not poiUnlocked then
					item.Dot.Visible = false
					item.Lbl.Visible = false
				else
					local dx = item.Poi.Pos.X - pos.X
					local dz = item.Poi.Pos.Y - pos.Z
					local inBounds = math.abs(dx) <= halfSpan * 0.92 and math.abs(dz) <= halfSpan * 0.92
					local rx = math.clamp(dx / halfSpan, -0.92, 0.92)
					local rz = math.clamp(dz / halfSpan, -0.92, 0.92)
					local sx = halfRadar + rx * halfRadar
					local sy = halfRadar + rz * halfRadar
					item.Dot.Visible = true
					item.Dot.Position = UDim2.fromOffset(sx, sy)
					item.Dot.BackgroundTransparency = if inBounds then 0 else 0.45
					item.Lbl.Visible = inBounds
					if inBounds then
						item.Lbl.Position = UDim2.fromOffset(sx, sy + 4)
					end
				end
			end

			if wp then
				local dx = wp.Pos.X - pos.X
				local dz = wp.Pos.Y - pos.Z
				local distM = math.floor(math.sqrt(dx * dx + dz * dz) * 0.28 + 0.5)
				wpMiniLbl.Text = string.format("\u{25C6} %dm", distM)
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
			bigPlayerHolder.Position = UDim2.fromOffset(u * MAP_CANVAS_SIZE, v * MAP_CANVAS_SIZE)
			stepPulsingPlayerRig(bigPlayerRig, now, yawDeg)

			-- Subtle pulsing halo on the currently selected POI marker
			local haloPhase = 0.5 + 0.5 * math.sin(now * 4.2)
			for _, vis in poiVisuals do
				if vis.Halo.Visible then
					local hSz = 22 + haloPhase * 10
					vis.Halo.Size = UDim2.fromOffset(hSz, hSz)
					vis.HaloStroke.Transparency = 0.22 + haloPhase * 0.55
				end
			end

			-- Live Right Sector Status telemetry
			sectorTitleLbl.Text = zName
			sectorThreatLbl.TextColor3 = zCol
			local isSafe = zoneIdStr == "SafeShelter" or zoneIdStr == "GatePlaza"
			sectorThreatLbl.Text = if isSafe then "THREAT: RING 0 SAFE" else ("THREAT: " .. zName)
			sectorPvpLbl.Text = if isSafe then "PVP: OUTLAWS ONLY" else "PVP: ACTIVE FRONTIER"
			sectorCoordsLbl.Text = string.format("X %d  Y %d  Z %d  [%s]  %03d\u{00B0} %s", ix, iy, iz, gridCode, deg360, card)
			rightAccentBar.BackgroundColor3 = zCol

			-- Update live distance on Left Inspector
			local sel = getSelectedPoi()
			local selDistM = math.floor((Vector2.new(pos.X, pos.Z) - sel.Pos).Magnitude * 0.28 + 0.5)
			intelSubLbl.Text = string.format("%s   %dm", sel.ZoneTag, selDistM)
		end

		-- Sync Squadmates (Cyan Diamond) & Other Players (Uniform Red Circle) on Minimap + Big Map
		local myParty = RigUtils.GetCharacterPartyId(char)
		local halfRadar = RADAR_PX * 0.5
		local halfSpan = RADAR_SPAN_STUDS * 0.5
		local tracked = OutlawMarker.GetTrackedArea()
		local trackedIsVisible = false
		for _, otherPlr in Players:GetPlayers() do
			if otherPlr ~= localPlayer then
				local blip = getOrCreatePlayerBlip(otherPlr)
				local otherChar = otherPlr.Character
				local otherRoot = if otherChar then otherChar:FindFirstChild("HumanoidRootPart") else nil
				local otherHum = if otherChar then otherChar:FindFirstChildOfClass("Humanoid") else nil
				if otherChar and otherRoot and otherRoot:IsA("BasePart") and (not otherHum or otherHum.Health > 0) then
					local otherPos = otherRoot.Position
					local isAlly = myParty ~= nil and myParty ~= "" and RigUtils.GetCharacterPartyId(otherChar) == myParty
					local dist = (Vector2.new(otherPos.X, otherPos.Z) - Vector2.new(pos.X, pos.Z)).Magnitude

					local bounty = if isAlly then nil else OutlawMarker.GetBounty(otherPlr)

					if isAlly then
						-- Cyan diamond marker for squadmates
						blip.MiniDot.BackgroundColor3 = SQUAD_CYAN
						blip.MiniDot.Rotation = 45
						blip.MiniCorner.CornerRadius = UDim.new(0, 1)
						blip.BigDot.BackgroundColor3 = SQUAD_CYAN
						blip.BigDot.Rotation = 45
						blip.BigCorner.CornerRadius = UDim.new(0, 1)
					else
						-- Uniform red circle marker for all non-squad / other-squad players
						blip.MiniDot.BackgroundColor3 = C.CriticalRed
						blip.MiniDot.Rotation = 0
						blip.MiniCorner.CornerRadius = UDim.new(0.5, 0)
						blip.BigDot.BackgroundColor3 = C.CriticalRed
						blip.BigDot.Rotation = 0
						blip.BigCorner.CornerRadius = UDim.new(0.5, 0)
					end

					if not hideMini then
						local dx = otherPos.X - pos.X
						local dz = otherPos.Z - pos.Z
						local inBounds = math.abs(dx) <= halfSpan * 0.92 and math.abs(dz) <= halfSpan * 0.92
						if isAlly or inBounds then
							local rx = math.clamp(dx / halfSpan, -0.92, 0.92)
							local rz = math.clamp(dz / halfSpan, -0.92, 0.92)
							blip.MiniDot.Position = UDim2.fromOffset(halfRadar + rx * halfRadar, halfRadar + rz * halfRadar)
							blip.MiniDot.BackgroundTransparency = if inBounds then 0 else 0.35
							blip.MiniDot.Visible = true
						else
							blip.MiniDot.Visible = false
						end
					else
						blip.MiniDot.Visible = false
					end
					blip.MiniOutlaw.Visible = bounty ~= nil and blip.MiniDot.Visible
					if bounty then
						blip.MiniOutlaw.Position = blip.MiniDot.Position
						blip.MiniDot.Visible = false
						if tracked and tracked.UserId == otherPlr.UserId and dist <= PartyConfig.EnemyMapMarkerMaxDist then
							trackedIsVisible = true
						end
					end

					if bigMapOpen and (isAlly or dist <= PartyConfig.EnemyMapMarkerMaxDist) then
						local ou, ov = worldToUV(otherPos.X, otherPos.Z)
						local bx = ou * MAP_CANVAS_SIZE
						local by = ov * MAP_CANVAS_SIZE
						blip.BigDot.Position = UDim2.fromOffset(bx, by)
						blip.BigDot.Visible = true
						blip.BigLbl.Visible = isAlly
						if isAlly then
							blip.BigLbl.Position = UDim2.fromOffset(bx, by + 8)
						end
					else
						blip.BigDot.Visible = false
						blip.BigLbl.Visible = false
					end
					blip.BigOutlaw.Visible = bounty ~= nil and blip.BigDot.Visible
					if bounty then
						blip.BigOutlaw.Position = blip.BigDot.Position
						blip.BigDot.Visible = false
					end
				else
					blip.MiniOutlaw.Visible = false
					blip.BigOutlaw.Visible = false
					blip.MiniDot.Visible = false
					blip.BigDot.Visible = false
					blip.BigLbl.Visible = false
				end
			end
		end

		-- The exact icon replaces the area once the target is close
		local shownArea = if trackedIsVisible then nil else tracked
		trackMini.Visible = shownArea ~= nil and not hideMini
		trackArea.Visible = shownArea ~= nil and bigMapOpen
		trackLbl.Visible = trackArea.Visible
		if shownArea then
			local rx = math.clamp((shownArea.X - pos.X) / halfSpan, -0.88, 0.88)
			local rz = math.clamp((shownArea.Z - pos.Z) / halfSpan, -0.88, 0.88)
			trackMini.Position = UDim2.fromOffset(halfRadar + rx * halfRadar, halfRadar + rz * halfRadar)
			local au, av = worldToUV(shownArea.X, shownArea.Z)
			local radiusPx = shownArea.Radius / FULL_WORLD * MAP_CANVAS_SIZE
			trackArea.Position = UDim2.fromOffset(au * MAP_CANVAS_SIZE, av * MAP_CANVAS_SIZE)
			trackArea.Size = UDim2.fromOffset(radiusPx * 2, radiusPx * 2)
			trackLbl.Position = UDim2.fromOffset(au * MAP_CANVAS_SIZE, av * MAP_CANVAS_SIZE + radiusPx + 3)
			trackLbl.Text = "Outlaw: " .. shownArea.PlayerName
		end
	end)
end

return ShdTacticalMapClient
