--!strict

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponAssets = require(Shared:WaitForChild("WeaponAssets"))
local PbrFolder = Shared:FindFirstChild("PbrSurfaceAppearances")

local CloudModelLoader = {}

export type PbrFamilySpec = {
	Family: string,
	DefaultMaterial: Enum.Material,
}

local PBR_SPEC_BY_KEY: { [string]: PbrFamilySpec } = table.freeze({
	ScrapCleaverBlade = { Family = "ScrapCleaverBlade", DefaultMaterial = Enum.Material.Metal },
	TacticalHatchet = { Family = "TacticalHatchet", DefaultMaterial = Enum.Material.Metal },
	TacticalCombatKnife = { Family = "TacticalCombatKnife", DefaultMaterial = Enum.Material.Metal },
	ScrapGreatHammer = { Family = "ScrapGreatHammer", DefaultMaterial = Enum.Material.Metal },
	Firearms = { Family = "Firearms", DefaultMaterial = Enum.Material.Metal },
	Firearms_AlbedoDecal = { Family = "Firearms", DefaultMaterial = Enum.Material.Metal },
	ServicePistol9mm = { Family = "ServicePistol9mm", DefaultMaterial = Enum.Material.Metal },
	BlockPistol = { Family = "ServicePistol9mm", DefaultMaterial = Enum.Material.Metal },
	BlockShotgun = { Family = "Firearms", DefaultMaterial = Enum.Material.Metal },
	BlockSMG = { Family = "Firearms", DefaultMaterial = Enum.Material.Metal },
	FrontierRifle = { Family = "Firearms", DefaultMaterial = Enum.Material.Metal },

	MutantBeast = { Family = "MutantBeast", DefaultMaterial = Enum.Material.Slate },
	Monsters_AlbedoDecal = { Family = "MutantBeast", DefaultMaterial = Enum.Material.Slate },
	StalkerHound = { Family = "StalkerHound", DefaultMaterial = Enum.Material.Slate },
	NocturnalAlphaHound = { Family = "StalkerHound", DefaultMaterial = Enum.Material.Slate },
	RukoLurker = { Family = "RukoLurker", DefaultMaterial = Enum.Material.Slate },
	CiliwungCrawler = { Family = "CiliwungCrawler", DefaultMaterial = Enum.Material.Slate },
	WendigoWalker = { Family = "WendigoWalker", DefaultMaterial = Enum.Material.Slate },
	CinderGoliath = { Family = "CinderGoliath", DefaultMaterial = Enum.Material.Basalt },
	ArmoredBehemoth = { Family = "ArmoredBehemoth", DefaultMaterial = Enum.Material.Slate },

	MonsterCarveDrops = { Family = "MonsterCarveDrops", DefaultMaterial = Enum.Material.Slate },
	StalkerSinew_T1 = { Family = "MonsterCarveDrops", DefaultMaterial = Enum.Material.Slate },
	VocalSac_T1 = { Family = "MonsterCarveDrops", DefaultMaterial = Enum.Material.Slate },
	CrawlerBileGland_T2 = { Family = "MonsterCarveDrops", DefaultMaterial = Enum.Material.Slate },
	BehemothCoreShard_T2 = { Family = "MonsterCarveDrops", DefaultMaterial = Enum.Material.Slate },
	ApexFurnaceCore_T3 = { Family = "MonsterCarveDrops", DefaultMaterial = Enum.Material.Neon },
	VolcanicSlagBarrel_T3 = { Family = "MonsterCarveDrops", DefaultMaterial = Enum.Material.Basalt },

	MedicalGear = { Family = "MedicalGear", DefaultMaterial = Enum.Material.Fabric },
	MedicalGear_AlbedoDecal = { Family = "MedicalGear", DefaultMaterial = Enum.Material.Fabric },
	Bandage = { Family = "MedicalGear", DefaultMaterial = Enum.Material.Fabric },
	Splint = { Family = "MedicalGear", DefaultMaterial = Enum.Material.WoodPlanks },
	FieldMedkit = { Family = "MedicalGear", DefaultMaterial = Enum.Material.Metal },

	FrontierFort = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	FrontierFort_AlbedoDecal = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	IronWallGate = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	WatchtowerPost_Gate = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	IronWall_Segment = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	IronWall_CornerBastion = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Concrete },
	ShelterMedicalStation = { Family = "FrontierFort", DefaultMaterial = Enum.Material.WoodPlanks },
	PerkBench = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	ConvoyDropOffBoard = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	ArtisanWorkbench = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	SalvageCrate = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	BanditHeadMask = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Metal },
	BanditChestRig = { Family = "FrontierFort", DefaultMaterial = Enum.Material.Fabric },

	JakartaRock = { Family = "JakartaRock", DefaultMaterial = Enum.Material.Rock },
	JakartaRock_AlbedoDecal = { Family = "JakartaRock", DefaultMaterial = Enum.Material.Rock },
	CiliwungCliffWall = { Family = "JakartaRock", DefaultMaterial = Enum.Material.Rock },
	TropicalRockOutcrop = { Family = "JakartaRock", DefaultMaterial = Enum.Material.Rock },
	CraterBasaltSpire = { Family = "JakartaRock", DefaultMaterial = Enum.Material.Basalt },
	DummyHeadSack = { Family = "JakartaRock", DefaultMaterial = Enum.Material.Fabric },
	DummyTorsoPad = { Family = "JakartaRock", DefaultMaterial = Enum.Material.Fabric },

	JakartaHighrise = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },
	JakartaHighrise_AlbedoDecal = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },
	SimatupangGlassTower = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },
	SimatupangMidOffice = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },
	SimatupangTower_V2 = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },
	SimatupangTower_V3 = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },
	SimatupangMidOffice_V2 = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },
	SimatupangMidOffice_V3 = { Family = "JakartaHighrise", DefaultMaterial = Enum.Material.Concrete },

	JakartaInfrastructure = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.Concrete },
	Pickup4x4_Hilux = { Family = "Pickup4x4_Hilux", DefaultMaterial = Enum.Material.Metal },
	Pickup4x4_Body = { Family = "Pickup4x4_Hilux", DefaultMaterial = Enum.Material.Metal },
	Pickup4x4_Wheel = { Family = "Pickup4x4_Hilux", DefaultMaterial = Enum.Material.Rubber },
	Pickup4x4_AlbedoDecal = { Family = "Pickup4x4_Hilux", DefaultMaterial = Enum.Material.Metal },
	LootTrailer = { Family = "LootTrailer", DefaultMaterial = Enum.Material.Metal },
	LootTrailer_Body = { Family = "LootTrailer", DefaultMaterial = Enum.Material.Metal },
	LootTrailer_Wheel = { Family = "LootTrailer", DefaultMaterial = Enum.Material.Rubber },
	LootTrailer_AlbedoDecal = { Family = "LootTrailer", DefaultMaterial = Enum.Material.Metal },
	JakartaInfrastructure_AlbedoDecal = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.Concrete },
	CiliwungHighwayBridge = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.Asphalt },
	CondetSuspensionFootbridge = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.WoodPlanks },
	JakartaHighwaySignGantry = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.Metal },
	WreckedTacticalPickup = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.Metal },
	WreckedJakartaMinibus = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.Metal },
	JakartaJerseyBarrier = { Family = "JakartaInfrastructure", DefaultMaterial = Enum.Material.Concrete },
	TollwayDeck_Straight32 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Asphalt },
	TollwayElevated_PierT = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	TollwayRetainingWall_32 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	TollwaySoundBarrier_16 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Metal },
	TollwayTwinLamp_PJU = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Metal },
	TollwayGuardrail_WBeam16 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Metal },
	TollwayTollGate_GTO = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Metal },
	TollwayPedestrianJPO_Bridge = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Metal },
	TollwayVMS_Gantry = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Metal },
	TollwayKM_Post = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	UnderpassPortal_TwinChevron = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	TrenchWall_CurvedPrecast32 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	TunnelBox_Interior32 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	CiliwungBridge_Parapet32 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	Overpass_CrossGirder_TPier = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	TapalKuda_CurvedRamp_Seg = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },
	TollwayMedian_DualJersey32 = { Family = "JakartaTollway", DefaultMaterial = Enum.Material.Concrete },

	JakartaKampungRuko = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Brick },
	RukoRollingDoor_Enterable = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Concrete },
	RukoRowBlock_Closed = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Concrete },
	KampungHouse_Breached = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Brick },
	KampungClusterBlock = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Brick },
	KampungHouse_V2 = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Brick },
	KampungHouse_V3 = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Brick },
	KampungHouse_V4 = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Brick },
	Ruko_V2 = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Concrete },
	JakartaKampungPortal = { Family = "JakartaKampungRuko", DefaultMaterial = Enum.Material.Metal },

	JakartaFoliageAndCamp = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Wood },
	SmugglerTarpCanopy = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Fabric },
	ContrabandCrateStack = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.WoodPlanks },
	BurningOilDrum = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Metal },
	OutlawBountyBoard = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.WoodPlanks },
	TropicalBanyanTree = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Wood },
	TropicalBanyanTree_V2 = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Wood },
	TropicalTrembesi_V3 = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Wood },
	TropicalKapokPalm_V4 = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Wood },
	TropicalUnderbrushCluster = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Grass },
	TropicalUnderbrush_V2 = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Grass },
	TropicalUnderbrush_V3 = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Grass },
	TropicalUnderbrush_V4 = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Grass },
	Ring3ScorchedShell = { Family = "JakartaFoliageAndCamp", DefaultMaterial = Enum.Material.Basalt },
})

local KNOWN_PBR_FAMILIES: { [string]: boolean } = (function()
	local fams: { [string]: boolean } = {}
	for _, spec in PBR_SPEC_BY_KEY do
		fams[spec.Family] = true
	end
	return table.freeze(fams)
end)()

export type PartPbrSpec = {
	AlbedoImageKey: string,
	Template: string?,
	Material: Enum.Material,
}

-- Multi-part assets get one map set per MeshPart, matched by the "_<Suffix>" at the end of the part name.
-- Template = nil keeps a part on TextureID only, used while its Image maps still 502 on the texture CDN.
local PART_PBR_BY_KEY: { [string]: { [string]: PartPbrSpec } } = table.freeze({
	JakartaRoadSurfaceKit_ScultaTest = table.freeze({
		Asphalt = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Asphalt_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Asphalt",
			Material = Enum.Material.Asphalt,
		},
		Paint = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Paint_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Paint",
			Material = Enum.Material.Asphalt,
		},
	}),
	JakartaRoadSurfaceKit_ScultaV2 = table.freeze({
		Asphalt = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Asphalt_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Asphalt",
			Material = Enum.Material.Asphalt,
		},
		Paint = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Paint_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Paint",
			Material = Enum.Material.Asphalt,
		},
	}),
	JakartaRoadSurfaceKit_ScultaV3 = table.freeze({
		Asphalt = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Asphalt_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Asphalt",
			Material = Enum.Material.Asphalt,
		},
		Paint = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Paint_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Paint",
			Material = Enum.Material.Asphalt,
		},
	}),
	JakartaRoadSurfaceKit_ScultaV4 = table.freeze({
		Asphalt = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Asphalt_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Asphalt",
			Material = Enum.Material.Asphalt,
		},
		Paint = {
			AlbedoImageKey = "JakartaRoadSurfaceKit_Paint_AlbedoImage",
			Template = "JakartaRoadSurfaceKit_Paint",
			Material = Enum.Material.Asphalt,
		},
	}),
	CiliwungHighwayBridge = table.freeze({
		Asphalt = { AlbedoImageKey = "CiliwungHighwayBridge_Asphalt_AlbedoImage", Template = nil, Material = Enum.Material.Asphalt },
		Concrete = { AlbedoImageKey = "CiliwungHighwayBridge_Concrete_AlbedoImage", Template = nil, Material = Enum.Material.Concrete },
		Steel = {
			AlbedoImageKey = "CiliwungHighwayBridge_Steel_AlbedoImage",
			Template = "CiliwungHighwayBridge_Steel",
			Material = Enum.Material.CorrodedMetal,
		},
	}),
})

local cachedTemplates: { [string]: Instance } = {}
local templateState: { [string]: "Pending" | "Done" } = {}
local cachedAlbedoUrls: { [string]: string } = {}
local albedoState: { [string]: "Pending" | "Done" } = {}
local warnedMissingFamily: { [string]: boolean } = {}

-- Templates live only on the server, so clients learn the mesh ids from this folder and can preload them before a spawn
local meshCatalog = Instance.new("Folder")
meshCatalog.Name = "PreloadMeshCatalog"
meshCatalog.Parent = ReplicatedStorage

local pendingModels = 0
local catalogedMeshes: { [string]: boolean } = {}

local function changePendingModels(delta: number)
	pendingModels += delta
	meshCatalog:SetAttribute("PendingModels", pendingModels)
end

local function publishMesh(inst: Instance)
	if not inst:IsA("MeshPart") or inst.MeshId == "" then
		return
	end
	local key = inst.MeshId .. " " .. inst.TextureID
	if catalogedMeshes[key] then
		return
	end
	catalogedMeshes[key] = true
	local entry = Instance.new("SpecialMesh")
	entry.Name = inst.Name
	entry.MeshType = Enum.MeshType.FileMesh
	entry.MeshId = inst.MeshId
	entry.TextureId = inst.TextureID
	entry.Parent = meshCatalog
end

local function waitForPending(stateMap: { [string]: "Pending" | "Done" }, key: string)
	local waitStart = os.clock()
	while stateMap[key] == "Pending" and (os.clock() - waitStart) < 4.5 do
		task.wait(0.05)
	end
end

local function loadAssetById(assetId: number): (Instance?, string?)
	local okInsert, insertRes = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if okInsert and insertRes then
		return insertRes, nil
	end

	local okAsset, assetRes = pcall(function()
		return (AssetService :: any):LoadAssetAsync(assetId)
	end)
	if okAsset and assetRes then
		return assetRes, nil
	end
	return nil, tostring(insertRes)
end

function CloudModelLoader.GetPbrTemplate(assetOrFamilyKey: string): SurfaceAppearance?
	local spec = PBR_SPEC_BY_KEY[assetOrFamilyKey]
	local family = if spec then spec.Family else assetOrFamilyKey
	local folder = if PbrFolder and PbrFolder.Parent == Shared then PbrFolder else Shared:FindFirstChild("PbrSurfaceAppearances")
	if not folder then
		return nil
	end
	PbrFolder = folder
	local found = folder:FindFirstChild(family)
	if found and found:IsA("SurfaceAppearance") then
		return found
	end
	return nil
end

function CloudModelLoader.ResolveAlbedoTexture(assetKey: string, fallbackDecalKey: string?): string?
	local spec = PBR_SPEC_BY_KEY[assetKey] or (if fallbackDecalKey then PBR_SPEC_BY_KEY[fallbackDecalKey] else nil)
	if spec then
		local directImgId = WeaponAssets[spec.Family .. "_AlbedoImage"]
		if typeof(directImgId) == "number" and directImgId > 0 then
			return "rbxassetid://" .. tostring(directImgId)
		end
	end

	local lookupKey = assetKey .. "_AlbedoDecal"
	local decalAssetId = WeaponAssets[lookupKey]
	if (typeof(decalAssetId) ~= "number" or decalAssetId <= 0) and fallbackDecalKey then
		lookupKey = fallbackDecalKey
		decalAssetId = WeaponAssets[lookupKey]
	end

	if cachedAlbedoUrls[lookupKey] then
		return cachedAlbedoUrls[lookupKey]
	end
	if albedoState[lookupKey] == "Done" then
		return nil
	end
	if albedoState[lookupKey] == "Pending" then
		waitForPending(albedoState, lookupKey)
		return cachedAlbedoUrls[lookupKey]
	end

	if typeof(decalAssetId) ~= "number" or decalAssetId <= 0 then
		albedoState[lookupKey] = "Done"
		return nil
	end

	albedoState[lookupKey] = "Pending"
	local loaded, errMsg = loadAssetById(decalAssetId)
	local resolvedUrl: string? = nil
	if loaded then
		local decal = if loaded:IsA("Decal") then loaded else loaded:FindFirstChildWhichIsA("Decal", true)
		if decal then
			local rawTex = decal.Texture
			if typeof(rawTex) == "string" and rawTex ~= "" then
				local digits = string.match(rawTex, "(%d+)$")
				resolvedUrl = if digits then ("rbxassetid://" .. digits) else rawTex
			end
		end
		loaded:Destroy()
	else
		warn(string.format("[CloudModelLoader] Albedo decal load failed for %s (%d): %s", lookupKey, decalAssetId, tostring(errMsg)))
	end

	if resolvedUrl then
		cachedAlbedoUrls[lookupKey] = resolvedUrl
	end
	albedoState[lookupKey] = "Done"
	return resolvedUrl
end

function CloudModelLoader.FindTemplate(assetKey: string, folderName: string?): Instance?
	for _, root in { Shared, ReplicatedStorage, ServerStorage } do
		if folderName and folderName ~= "" then
			local folder = root:FindFirstChild(folderName)
			if folder then
				local inFolder = folder:FindFirstChild(assetKey)
				if inFolder then
					return inFolder
				end
			end
		end
		local weaponFolder = root:FindFirstChild("WeaponModels")
		if weaponFolder then
			local inWep = weaponFolder:FindFirstChild(assetKey)
			if inWep then
				return inWep
			end
		end
		local direct = root:FindFirstChild(assetKey)
		if direct and (direct:IsA("BasePart") or direct:IsA("Model") or direct:IsA("Tool")) then
			return direct
		end
	end

	if cachedTemplates[assetKey] then
		return cachedTemplates[assetKey]
	end
	if templateState[assetKey] == "Done" then
		return nil
	end
	if templateState[assetKey] == "Pending" then
		waitForPending(templateState, assetKey)
		return cachedTemplates[assetKey]
	end

	local assetId = WeaponAssets[assetKey]
	if typeof(assetId) ~= "number" or assetId <= 0 then
		templateState[assetKey] = "Done"
		return nil
	end

	templateState[assetKey] = "Pending"
	local loaded, errMsg = loadAssetById(assetId)
	if loaded then
		loaded.Name = assetKey
		-- Open Cloud models insert as packages; clones placed in the world must not carry the link.
		for _, desc in loaded:GetDescendants() do
			if desc:IsA("PackageLink") then
				desc:Destroy()
			end
		end
		-- Strip transient Open Cloud glTF SurfaceAppearances (prevents broken EmissiveMap 'rbxassetid://6')
		if PART_PBR_BY_KEY[assetKey] or PBR_SPEC_BY_KEY[assetKey] then
			if loaded:IsA("BasePart") then
				CloudModelLoader.ApplyPbrToPart(loaded, assetKey)
			end
			for _, desc in loaded:GetDescendants() do
				if desc:IsA("BasePart") then
					CloudModelLoader.ApplyPbrToPart(desc, assetKey)
				end
			end
		end
		publishMesh(loaded)
		for _, desc in loaded:GetDescendants() do
			publishMesh(desc)
		end
		cachedTemplates[assetKey] = loaded
	else
		warn(string.format("[CloudModelLoader] Cloud model load failed for %s (%d): %s", assetKey, assetId, tostring(errMsg)))
	end
	templateState[assetKey] = "Done"
	return loaded
end

function CloudModelLoader.IsMultiPart(assetKey: string): boolean
	return PART_PBR_BY_KEY[assetKey] ~= nil
end

-- Returns false when the asset has no per-part spec or the part name matches none of its suffixes.
function CloudModelLoader.ApplyPartPbr(part: BasePart, assetKey: string): boolean
	local partSpecs = PART_PBR_BY_KEY[assetKey]
	if not partSpecs then
		return false
	end
	local suffix = string.match(part.Name, "_(%a+)$")
	local spec = if suffix then partSpecs[suffix] else nil
	if not spec then
		return false
	end

	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
	part.Color = Color3.fromRGB(255, 255, 255)
	part.Material = spec.Material
	part.Reflectance = 0

	if part:IsA("MeshPart") then
		local imageId = WeaponAssets[spec.AlbedoImageKey]
		if typeof(imageId) == "number" and imageId > 0 then
			part.TextureID = "rbxassetid://" .. tostring(imageId)
		end
		local template = if spec.Template then CloudModelLoader.GetPbrTemplate(spec.Template) else nil
		if template then
			local clonedSa = template:Clone()
			clonedSa.Name = "SurfaceAppearance"
			clonedSa.Parent = part
		elseif spec.Template and not warnedMissingFamily[spec.Template] then
			warnedMissingFamily[spec.Template] = true
			warn(string.format("[CloudModelLoader] SurfaceAppearance '%s' is missing in ReplicatedStorage.Shared.PbrSurfaceAppearances!", spec.Template))
		end
	end
	return true
end

function CloudModelLoader.ApplyPbrToPart(
	part: BasePart,
	assetOrFamilyKey: string,
	physicalMaterial: Enum.Material?,
	fallbackAlbedoUrl: string?
)
	if CloudModelLoader.ApplyPartPbr(part, assetOrFamilyKey) then
		return
	end
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end

	local spec = PBR_SPEC_BY_KEY[assetOrFamilyKey]
	local targetMaterial = physicalMaterial or (if spec then spec.DefaultMaterial else Enum.Material.Metal)
	if targetMaterial == Enum.Material.SmoothPlastic or targetMaterial == Enum.Material.Plastic then
		targetMaterial = Enum.Material.Metal
	end

	part.Color = Color3.fromRGB(255, 255, 255)
	part.Material = targetMaterial
	part.Reflectance = 0

	local pbrTemplate = CloudModelLoader.GetPbrTemplate(assetOrFamilyKey)
	if spec and not pbrTemplate and not warnedMissingFamily[spec.Family] then
		warnedMissingFamily[spec.Family] = true
		warn(
			string.format(
				"[CloudModelLoader] SurfaceAppearance '%s' is missing in ReplicatedStorage.Shared.PbrSurfaceAppearances!",
				spec.Family
			)
		)
	end

	if part:IsA("MeshPart") then
		local colorUrl = fallbackAlbedoUrl or CloudModelLoader.ResolveAlbedoTexture(assetOrFamilyKey)
		if colorUrl and colorUrl ~= "" then
			part.TextureID = colorUrl
		end
		-- Use reliable Decal->TextureID alone for JakartaTollway to avoid HTTP 502 on new NormalMap Image assets
		if pbrTemplate and (not spec or spec.Family ~= "JakartaTollway") then
			local clonedSa = pbrTemplate:Clone()
			clonedSa.Name = "SurfaceAppearance"
			clonedSa.Parent = part
		end
	end
end

function CloudModelLoader.ApplyAlbedoToPart(part: BasePart, albedoUrl: string?, _reflectance: number?)
	if albedoUrl and albedoUrl ~= "" then
		for famName, _ in KNOWN_PBR_FAMILIES do
			local imgId = WeaponAssets[famName .. "_AlbedoImage"]
			if typeof(imgId) == "number" and string.find(albedoUrl, tostring(imgId), 1, true) then
				CloudModelLoader.ApplyPbrToPart(part, famName, nil, albedoUrl)
				return
			end
		end
	end
	CloudModelLoader.ApplyPbrToPart(part, "", Enum.Material.Metal, albedoUrl)
end

function CloudModelLoader.PreloadKeys(assetKeys: { string }, _sharedDecalKey: string?)
	changePendingModels(#assetKeys)
	task.spawn(function()
		for _, key in assetKeys do
			-- One broken model must not leave the pending count above zero, loading screens wait on it
			local ok, err = pcall(CloudModelLoader.FindTemplate, key)
			if not ok then
				warn(string.format("[CloudModelLoader] Preload failed for %s: %s", key, tostring(err)))
			end
			changePendingModels(-1)
		end
	end)
end

return table.freeze(CloudModelLoader)