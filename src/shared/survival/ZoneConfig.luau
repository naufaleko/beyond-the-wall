--!strict

local SurvivalTypes = require(script.Parent:WaitForChild("SurvivalTypes"))

type ZoneId = SurvivalTypes.ZoneId
type ZoneDefinition = SurvivalTypes.ZoneDefinition

local ZoneConfig = {}

-- Studio Map Builders tag BaseParts with ZoneVolumeTag and set ZoneIdAttribute to override fallback zones
ZoneConfig.ZoneVolumeTag = "ZoneVolume"
ZoneConfig.WatchtowerTag = "WatchtowerPost"
ZoneConfig.ConvoyBoardTag = "ConvoyDropOffBoard"
ZoneConfig.ConvoyDeployRemoteName = "ConvoyDeployRequest"
ZoneConfig.ZoneIdAttribute = "ZoneId"
ZoneConfig.ZoneBoundsSizeAttribute = "ZoneBoundsSize"
ZoneConfig.WorldFolderName = "WorldAreas"
ZoneConfig.WorldAreasFolderName = "WorldAreas"
ZoneConfig.DefaultZoneId = "Ring1Perimeter" :: ZoneId
ZoneConfig.UpdateIntervalSec = 0.25

ZoneConfig.AreaFolders = table.freeze({
	SafeShelter = "Area_SafeShelter",
	JakartaTollway = "Area_JakartaTollway",
	Ring1Perimeter = "Area_Ring1_Perimeter",
	Ring2Villages = "Area_Ring2_Villages",
	SmugglerCamp = "Area_SmugglerCamp",
	Ring3GroundZero = "Area_Ring3_GroundZero",
})

ZoneConfig.AreaFolderOrder = table.freeze({
	"Area_SafeShelter",
	"Area_JakartaTollway",
	"Area_Ring1_Perimeter",
	"Area_Ring2_Villages",
	"Area_SmugglerCamp",
	"Area_Ring3_GroundZero",
})

ZoneConfig.Zones = table.freeze({
	SafeShelter = table.freeze({
		Id = "SafeShelter",
		DisplayName = "Safe Shelter (Inside Wall)",
		ShortLabel = "SAFE SHELTER",
		DangerRing = 0,
		Priority = 100,
		PvpEnabled = false,
		WatchtowerProtected = true,
		PassiveHealRate = 8.0,
		RefillsMedical = true,
		AllowsPerkSwap = true,
		BadgeColor = Color3.fromRGB(67, 176, 122),
	}) :: ZoneDefinition,

	SmugglerCamp = table.freeze({
		Id = "SmugglerCamp",
		DisplayName = "Outlaw Smuggler Camp",
		ShortLabel = "SMUGGLER CAMP",
		DangerRing = 2,
		Priority = 90,
		PvpEnabled = true,
		WatchtowerProtected = false,
		PassiveHealRate = 0.0,
		RefillsMedical = false,
		AllowsPerkSwap = false,
		BadgeColor = Color3.fromRGB(230, 155, 46),
	}) :: ZoneDefinition,

	Ring1Perimeter = table.freeze({
		Id = "Ring1Perimeter",
		DisplayName = "Ring 1: Wall Perimeter",
		ShortLabel = "RING 1: PERIMETER",
		DangerRing = 1,
		Priority = 50,
		PvpEnabled = true,
		WatchtowerProtected = true,
		PassiveHealRate = 0.0,
		RefillsMedical = false,
		AllowsPerkSwap = false,
		BadgeColor = Color3.fromRGB(90, 165, 219),
	}) :: ZoneDefinition,

	Ring2Villages = table.freeze({
		Id = "Ring2Villages",
		DisplayName = "Ring 2: Outer Villages (Lawless)",
		ShortLabel = "RING 2: LAWLESS",
		DangerRing = 2,
		Priority = 30,
		PvpEnabled = true,
		WatchtowerProtected = false,
		PassiveHealRate = 0.0,
		RefillsMedical = false,
		AllowsPerkSwap = false,
		BadgeColor = Color3.fromRGB(230, 155, 46),
	}) :: ZoneDefinition,

	Ring3GroundZero = table.freeze({
		Id = "Ring3GroundZero",
		DisplayName = "Ring 3: Ground Zero (Apex Lawless)",
		ShortLabel = "RING 3: GROUND ZERO",
		DangerRing = 3,
		Priority = 10,
		PvpEnabled = true,
		WatchtowerProtected = false,
		PassiveHealRate = 0.0,
		RefillsMedical = false,
		AllowsPerkSwap = false,
		BadgeColor = Color3.fromRGB(226, 85, 85),
	}) :: ZoneDefinition,
})

-- 21-vertex outer-shoulder contour hugging the brown-road neighborhood + Citadel plateau (X: -2005..+168, Z: 2650..4072)
ZoneConfig.SafeShelterPolygon = table.freeze({
	Vector2.new(130.0, 2650.0),
	Vector2.new(-130.0, 2650.0),
	Vector2.new(-130.0, 2838.0),
	Vector2.new(-760.0, 2802.0),
	Vector2.new(-1235.0, 2758.0),
	Vector2.new(-1310.0, 2758.0),
	Vector2.new(-1655.0, 2746.0),
	Vector2.new(-2005.0, 3122.0),
	Vector2.new(-1748.0, 3532.0),
	Vector2.new(-1156.0, 3874.0),
	Vector2.new(-1124.0, 3906.0),
	Vector2.new(-1120.0, 3948.0),
	Vector2.new(-1140.0, 4008.0),
	Vector2.new(-1168.0, 4072.0),
	Vector2.new(-225.0, 4062.0),
	Vector2.new(-15.0, 4020.0),
	Vector2.new(52.0, 3695.0),
	Vector2.new(168.0, 3490.0),
	Vector2.new(52.0, 3345.0),
	Vector2.new(104.0, 2910.0),
	Vector2.new(130.0, 2910.0),
})

function ZoneConfig.IsInsideSafeShelterPolygon(x: number, z: number): boolean
	if x < -2010.0 or x > 175.0 or z < 2645.0 or z > 4078.0 then
		return false
	end
	local poly = ZoneConfig.SafeShelterPolygon
	local n = #poly
	local inside = false
	local j = n
	for i = 1, n do
		local pi = poly[i]
		local pj = poly[j]
		if ((pi.Y > z) ~= (pj.Y > z)) and (x < (pj.X - pi.X) * (z - pi.Y) / (pj.Y - pi.Y) + pi.X) then
			inside = not inside
		end
		j = i
	end
	return inside
end

-- 1:1 South Jakarta & Ciliwung Valley (8,192 x 8,192 studs / 2.3 km x 2.3 km) world layout covering Z = -4096..+4096 seamlessly
ZoneConfig.FallbackLayout = table.freeze({
	FolderName = "SurvivalSandboxZones",
	WorldOrigin = Vector3.new(0.0, 92.0, 2780.0),
	ShelterCenter = Vector3.new(0.0, 92.0, 2780.0),
	ShelterSize = Vector3.new(260, 160, 260),
	ShelterVolumeCenter = Vector3.new(-918.0, 110.0, 3361.0),
	ShelterVolumeSize = Vector3.new(2210, 420, 1460),
	ShelterOffset = Vector3.new(0, 0, 0),
	GateWorldPos = Vector3.new(0.0, 78.2, 2650.0),
	GateOffset = Vector3.new(0, 0, -130),
	WatchtowerWorldPos = Vector3.new(28.0, 78.2, 2608.0),
	WatchtowerOffset = Vector3.new(28, 0, -172),
	Ring1Center = Vector3.new(0.0, 60.0, 2423.0),
	Ring1Size = Vector3.new(8192, 560, 3346),
	Ring2Center = Vector3.new(0.0, 36.0, -325.0),
	Ring2Size = Vector3.new(8192, 560, 2150),
	SmugglerCenter = Vector3.new(2192.0, -12.0, 576.0),
	SmugglerSize = Vector3.new(340, 200, 340),
	Ring3Center = Vector3.new(0.0, 140.0, -2748.0),
	Ring3Size = Vector3.new(8192, 680, 2696),
})

function ZoneConfig.ResolveAreaFolderForPosition(pos: Vector3): string
	if ZoneConfig.IsInsideSafeShelterPolygon(pos.X, pos.Z) then
		return ZoneConfig.AreaFolders.SafeShelter
	end
	local layout = ZoneConfig.FallbackLayout
	local halfSm = layout.SmugglerSize * 0.5
	if math.abs(pos.X - layout.SmugglerCenter.X) <= halfSm.X and math.abs(pos.Z - layout.SmugglerCenter.Z) <= halfSm.Z then
		return ZoneConfig.AreaFolders.SmugglerCamp
	end
	if pos.Z >= 750.0 then
		return ZoneConfig.AreaFolders.Ring1Perimeter
	elseif pos.Z >= -1400.0 then
		return ZoneConfig.AreaFolders.Ring2Villages
	end
	return ZoneConfig.AreaFolders.Ring3GroundZero
end

function ZoneConfig.EnsureWorldAreasRoot(parentContainer: Instance): Folder
	local root = parentContainer:FindFirstChild(ZoneConfig.WorldAreasFolderName)
	if not root or not root:IsA("Folder") then
		local created = Instance.new("Folder")
		created.Name = ZoneConfig.WorldAreasFolderName
		created.Parent = parentContainer
		root = created
	end
	local rootFolder = root :: Folder
	for _, areaName in ZoneConfig.AreaFolderOrder do
		local sub = rootFolder:FindFirstChild(areaName)
		if not sub or not sub:IsA("Folder") then
			local createdSub = Instance.new("Folder")
			createdSub.Name = areaName
			createdSub.Parent = rootFolder
		end
	end
	return rootFolder
end

function ZoneConfig.EnsureAreaFolder(parentContainer: Instance, areaName: string): Folder
	local root = ZoneConfig.EnsureWorldAreasRoot(parentContainer)
	local sub = root:FindFirstChild(areaName)
	if sub and sub:IsA("Folder") then
		return sub
	end
	local created = Instance.new("Folder")
	created.Name = areaName
	created.Parent = root
	return created
end

function ZoneConfig.IsValidZoneId(value: unknown): boolean
	return typeof(value) == "string" and (ZoneConfig.Zones :: { [string]: ZoneDefinition })[value] ~= nil
end

function ZoneConfig.GetZone(zoneId: string?): ZoneDefinition
	if zoneId then
		local found = (ZoneConfig.Zones :: { [string]: ZoneDefinition })[zoneId]
		if found then
			return found
		end
	end
	return ZoneConfig.Zones.Ring1Perimeter
end

return table.freeze(ZoneConfig)
