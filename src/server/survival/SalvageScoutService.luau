--!strict

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type SalvageDropEntry = WorkbenchConfig.SalvageDropEntry
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type CacheNode = {
	Id: string,
	Box: Part,
	Visual: Instance?,
	Prompt: ProximityPrompt,
	DangerRing: number,
	DepletedUntil: number,
}

local ATTR = SurvivalTypes.Attributes
local TICK_INTERVAL_SEC = 0.35

local SalvageScoutService = {}

local remotesRef: SurvivalRemoteBundle? = nil
local cacheFolder: Folder? = nil
local satchelFolder: Folder? = nil
local caches: { CacheNode } = {}
local lastClankAtByPlayer: { [Player]: number } = {}
local started = false

local function toast(player: Player, category: string, message: string)
	local bundle = remotesRef
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function ensureFolder(name: string): Folder
	local found = Workspace:FindFirstChild(name)
	if found and found:IsA("Folder") then
		return found
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = Workspace
	return created
end

local function buildGroundRaycastParams(): RaycastParams
	local excludes: { Instance } = {}
	local zf = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zf then
		table.insert(excludes, zf)
	end
	if cacheFolder then
		table.insert(excludes, cacheFolder)
	end
	if satchelFolder then
		table.insert(excludes, satchelFolder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(excludes, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	return params
end

local function sampleGroundY(x: number, z: number, fallbackY: number, preferOutdoorTerrain: boolean?): number
	local params = buildGroundRaycastParams()
	local terrainY = if Workspace.Terrain:CountCells() > 1000 then JakartaTerrainData.SampleHeight(x, z) else fallbackY

	-- For player drops/satchels, cast from just above the drop point first so elevated roads/decks never drop loot through to terrainY.
	if not preferOutdoorTerrain then
		local localHit = Workspace:Raycast(Vector3.new(x, fallbackY + 14.0, z), Vector3.new(0, -48.0, 0), params)
		if localHit and (localHit.Instance == Workspace.Terrain or localHit.Instance.CanCollide) and localHit.Normal.Y >= 0.55 then
			return localHit.Position.Y + 0.02
		end
	end

	local hit = Workspace:Raycast(Vector3.new(x, math.max(fallbackY + 140.0, 380.0), z), Vector3.new(0, -520.0, 0), params)
	if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide) then
		-- Avoid landing on high building roofs when placing outdoor baseline caches
		if hit.Instance ~= Workspace.Terrain and hit.Position.Y > terrainY + 8.0 then
			local lowHit = Workspace:Raycast(Vector3.new(x, terrainY + 6.0, z), Vector3.new(0, -40.0, 0), params)
			if lowHit and (lowHit.Instance == Workspace.Terrain or lowHit.Instance.CanCollide) then
				return lowHit.Position.Y + 0.02
			end
			return terrainY + 0.02
		end
		return hit.Position.Y + 0.02
	end
	return math.max(terrainY, fallbackY) + 0.02
end

-- Cast downward from just above the interior floor plinth so roofs/ceilings above never intercept the ray
local function sampleIndoorFloorY(x: number, z: number, floorSurfaceY: number): number
	local params = buildGroundRaycastParams()
	local hit = Workspace:Raycast(Vector3.new(x, floorSurfaceY + 3.5, z), Vector3.new(0, -14.0, 0), params)
	if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide) then
		return math.max(hit.Position.Y, floorSurfaceY) + 0.02
	end
	return floorSurfaceY + 0.02
end

local function isForbiddenScrapPosition(x: number, z: number, groundY: number, groundMaterial: Enum.Material?): boolean
	-- Rule 1: Never spawn inside Safe Shelter or its immediate perimeter buffer
	if ZoneConfig.IsInsideSafeShelterPolygon(x, z) then
		return true
	end
	local safeAnchor = JakartaTerrainData.Anchors.SafeShelter
	local dxSafe = x - safeAnchor.X
	local dzSafe = z - safeAnchor.Z
	if (dxSafe * dxSafe + dzSafe * dzSafe) <= ((safeAnchor.Radius + 48.0) ^ 2) then
		return true
	end
	local areaTag = ZoneConfig.ResolveAreaFolderForPosition(Vector3.new(x, groundY, z))
	if areaTag == ZoneConfig.AreaFolders.SafeShelter then
		return true
	end

	-- Rule 2: Never spawn in or near Ring 3 Volcanic Ground Zero / crater / lava / basalt
	if areaTag == ZoneConfig.AreaFolders.Ring3GroundZero or z <= -1350.0 then
		return true
	end
	if groundMaterial == Enum.Material.CrackedLava or groundMaterial == Enum.Material.Basalt then
		return true
	end
	local rim = JakartaTerrainData.Anchors.Ring3CraterRim
	local dxRim = x - rim.X
	local dzRim = z - rim.Z
	if (dxRim * dxRim + dzRim * dzRim) <= (520.0 ^ 2) then
		return true
	end
	local crater = JakartaTerrainData.Anchors.Ring3CraterCenter
	local dxCrater = x - crater.X
	local dzCrater = z - crater.Z
	if (dxCrater * dxCrater + dzCrater * dzCrater) <= (860.0 ^ 2) then
		return true
	end

	-- Rule 3: Never spawn underwater, on water, or within 4.5 studs of water level
	if groundMaterial == Enum.Material.Water or groundY <= (JakartaTerrainData.WaterLevelStuds + 4.5) then
		return true
	end
	local waterParams = buildGroundRaycastParams()
	waterParams.IgnoreWater = false
	local waterHit = Workspace:Raycast(Vector3.new(x, math.max(groundY + 40.0, 260.0), z), Vector3.new(0, -340.0, 0), waterParams)
	if waterHit and waterHit.Material == Enum.Material.Water then
		return true
	end

	return false
end

local SCRAP_METAL_COLORS: { Color3 } = table.freeze({
	Color3.fromRGB(68, 72, 78),
	Color3.fromRGB(92, 68, 52),
	Color3.fromRGB(112, 74, 48),
	Color3.fromRGB(54, 58, 64),
	Color3.fromRGB(84, 88, 94),
	Color3.fromRGB(122, 82, 54),
})

local SCRAP_METAL_MATERIALS: { Enum.Material } = table.freeze({
	Enum.Material.CorrodedMetal,
	Enum.Material.Metal,
	Enum.Material.DiamondPlate,
})

-- Builds a messy, scattered pile of rusted beams, pipes, bent sheets, and metal debris (no boxy crate shape)
local function buildMessyScrapPileVisual(box: Part, groundCF: CFrame, seed: number): Model
	local rng = Random.new(seed)
	local pile = Instance.new("Model")
	pile.Name = box.Name .. "_Visual3D"

	local function addPiece(shape: Enum.PartType, size: Vector3, offset: Vector3, rotDeg: Vector3, mat: Enum.Material, col: Color3)
		local p = Instance.new("Part")
		p.Name = "ScrapPiece"
		p.Shape = shape
		p.Size = size
		p.Color = col
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = groundCF
			* CFrame.new(offset)
			* CFrame.Angles(math.rad(rotDeg.X), math.rad(rotDeg.Y), math.rad(rotDeg.Z))
		p.Parent = pile
	end

	-- 2-3 bent rusted sheet-metal plates resting unevenly on the ground
	local sheetCount = rng:NextInteger(2, 3)
	for _ = 1, sheetCount do
		local w = rng:NextNumber(1.3, 2.5)
		local l = rng:NextNumber(1.1, 2.2)
		local ox = rng:NextNumber(-1.35, 1.35)
		local oz = rng:NextNumber(-1.35, 1.35)
		local oy = rng:NextNumber(0.08, 0.36)
		addPiece(
			Enum.PartType.Block,
			Vector3.new(w, rng:NextNumber(0.09, 0.16), l),
			Vector3.new(ox, oy, oz),
			Vector3.new(rng:NextNumber(-18, 18), rng:NextNumber(0, 360), rng:NextNumber(-18, 18)),
			SCRAP_METAL_MATERIALS[rng:NextInteger(1, #SCRAP_METAL_MATERIALS)],
			SCRAP_METAL_COLORS[rng:NextInteger(1, #SCRAP_METAL_COLORS)]
		)
	end

	-- 2-3 broken steel girders / rebar beams jutting at messy angles
	local beamCount = rng:NextInteger(2, 3)
	for _ = 1, beamCount do
		local len = rng:NextNumber(2.2, 3.8)
		local thick = rng:NextNumber(0.22, 0.38)
		addPiece(
			Enum.PartType.Block,
			Vector3.new(len, thick, thick),
			Vector3.new(rng:NextNumber(-1.2, 1.2), rng:NextNumber(0.18, 0.52), rng:NextNumber(-1.2, 1.2)),
			Vector3.new(rng:NextNumber(-24, 24), rng:NextNumber(0, 360), rng:NextNumber(-26, 26)),
			Enum.Material.CorrodedMetal,
			SCRAP_METAL_COLORS[rng:NextInteger(1, #SCRAP_METAL_COLORS)]
		)
	end

	-- 2-3 scattered rusted pipes / cylinders
	local pipeCount = rng:NextInteger(2, 3)
	for _ = 1, pipeCount do
		local len = rng:NextNumber(1.6, 3.1)
		local diam = rng:NextNumber(0.22, 0.44)
		addPiece(
			Enum.PartType.Cylinder,
			Vector3.new(len, diam, diam),
			Vector3.new(rng:NextNumber(-1.45, 1.45), rng:NextNumber(0.16, 0.44), rng:NextNumber(-1.45, 1.45)),
			Vector3.new(rng:NextNumber(-16, 16), rng:NextNumber(0, 360), rng:NextNumber(-22, 22)),
			Enum.Material.Metal,
			SCRAP_METAL_COLORS[rng:NextInteger(1, #SCRAP_METAL_COLORS)]
		)
	end

	-- 2-3 smaller hardware scraps (gears, hubs, broken brackets)
	local bitCount = rng:NextInteger(2, 3)
	for _ = 1, bitCount do
		local isCyl = rng:NextNumber() < 0.5
		local sz = if isCyl
			then Vector3.new(rng:NextNumber(0.24, 0.52), rng:NextNumber(0.5, 0.85), rng:NextNumber(0.5, 0.85))
			else Vector3.new(rng:NextNumber(0.45, 0.9), rng:NextNumber(0.28, 0.55), rng:NextNumber(0.4, 0.8))
		addPiece(
			if isCyl then Enum.PartType.Cylinder else Enum.PartType.Block,
			sz,
			Vector3.new(rng:NextNumber(-1.6, 1.6), rng:NextNumber(0.14, 0.48), rng:NextNumber(-1.6, 1.6)),
			Vector3.new(rng:NextNumber(-35, 35), rng:NextNumber(0, 360), rng:NextNumber(-35, 35)),
			SCRAP_METAL_MATERIALS[rng:NextInteger(1, #SCRAP_METAL_MATERIALS)],
			SCRAP_METAL_COLORS[rng:NextInteger(1, #SCRAP_METAL_COLORS)]
		)
	end

	pile.Parent = box.Parent
	box.Transparency = 1.0
	box.CanCollide = false
	return pile
end

local function attachCrateVisual(box: Part, groundCF: CFrame, scale: number): BasePart?
	local tpl = CloudModelLoader.FindTemplate("SalvageCrate")
	if not tpl or not box.Parent then
		return nil
	end
	local cloned = tpl:Clone()
	local meshPart: BasePart? = if cloned:IsA("BasePart") then cloned else cloned:FindFirstChildWhichIsA("BasePart", true)
	if meshPart then
		CloudModelLoader.ApplyPbrToPart(meshPart, "SalvageCrate", Enum.Material.Metal)
		meshPart.Name = box.Name .. "_Visual3D"
		meshPart.Size = meshPart.Size * scale
		meshPart.Anchored = true
		meshPart.CanCollide = false
		meshPart.CanQuery = false
		meshPart.CanTouch = false
		meshPart.CastShadow = false
		meshPart.CFrame = groundCF * CFrame.new(
			WorkbenchConfig.CrateVisualOffset.X * scale,
			math.max(WorkbenchConfig.CrateVisualOffset.Y * scale, meshPart.Size.Y * 0.5),
			WorkbenchConfig.CrateVisualOffset.Z * scale
		) * CFrame.Angles(0, math.pi, 0)
		meshPart.Parent = box.Parent
		box.Transparency = 1.0
	end
	if cloned ~= meshPart then
		cloned:Destroy()
	end
	return meshPart
end

local function rollSalvageDrop(dangerRing: number): (string, number)
	local ringKey = math.clamp(math.floor(dangerRing), 1, 3)
	local pool = WorkbenchConfig.DropTablesByRing[ringKey] or WorkbenchConfig.DropTablesByRing[1]
	local totalWeight = 0
	for _, entry in pool do
		totalWeight += entry.Weight
	end
	local pick = math.random() * math.max(1, totalWeight)
	local acc = 0.0
	local chosen: SalvageDropEntry = pool[1]
	for _, entry in pool do
		acc += entry.Weight
		if pick <= acc then
			chosen = entry
			break
		end
	end
	local qty = if chosen.MaxQty > chosen.MinQty then math.random(chosen.MinQty, chosen.MaxQty) else chosen.MinQty
	return chosen.MaterialId, qty
end

local function setCacheDepleted(node: CacheNode, depleted: boolean, untilServerTime: number)
	node.DepletedUntil = if depleted then untilServerTime else 0.0
	if node.Box.Parent then
		node.Box:SetAttribute(ATTR.SalvageCacheDepletedUntil, node.DepletedUntil)
	end
	if node.Prompt.Parent then
		node.Prompt.Enabled = not depleted
	end
	if node.Visual and node.Visual.Parent then
		local targetAlpha = if depleted then 0.72 else 0.0
		if node.Visual:IsA("BasePart") then
			node.Visual.Transparency = targetAlpha
		else
			for _, desc in node.Visual:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.Transparency = targetAlpha
				end
			end
		end
	elseif node.Box.Parent then
		node.Box.Transparency = if depleted then 0.75 else 1.0
	end
end

local function isPlayerCapableOfPrying(player: Player): (boolean, Model?)
	local char = player.Character
	if not char or not char.Parent then
		return false, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false, nil
	end
	if char:GetAttribute(LimbConfig.IsDeadAttribute) == true or LimbHealthService.IsDowned(char) then
		return false, nil
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return false, nil
	end
	return true, char
end

local function rollRandomizedScrapBundle(dangerRing: number): { { MaterialId: string, Qty: number } }
	local ring = math.clamp(math.floor(dangerRing), 1, 2)
	local pool: { { MaterialId: string, Weight: number, MinQty: number, MaxQty: number } } = if ring >= 2
		then {
			{ MaterialId = "ScrapReceiver_T1", Weight = 32, MinQty = 1, MaxQty = 3 },
			{ MaterialId = "TemperedSpring_T1", Weight = 28, MinQty = 1, MaxQty = 3 },
			{ MaterialId = "SalvagedPowder_T1", Weight = 26, MinQty = 1, MaxQty = 3 },
			{ MaterialId = "HeavyAlloyBarrel_T2", Weight = 20, MinQty = 1, MaxQty = 2 },
			{ MaterialId = "VocalSac_T1", Weight = 8, MinQty = 1, MaxQty = 1 },
			{ MaterialId = "StalkerSinew_T1", Weight = 8, MinQty = 1, MaxQty = 2 },
		}
		else {
			{ MaterialId = "ScrapReceiver_T1", Weight = 38, MinQty = 1, MaxQty = 2 },
			{ MaterialId = "TemperedSpring_T1", Weight = 30, MinQty = 1, MaxQty = 2 },
			{ MaterialId = "SalvagedPowder_T1", Weight = 28, MinQty = 1, MaxQty = 2 },
			{ MaterialId = "HeavyAlloyBarrel_T2", Weight = 7, MinQty = 1, MaxQty = 1 },
			{ MaterialId = "StalkerSinew_T1", Weight = 8, MinQty = 1, MaxQty = 1 },
		}

	local totalWeight = 0
	for _, entry in pool do
		totalWeight += entry.Weight
	end

	local function pickOne(): { MaterialId: string, Qty: number }
		local r = math.random() * math.max(1, totalWeight)
		local acc = 0.0
		local chosen = pool[1]
		for _, entry in pool do
			acc += entry.Weight
			if r <= acc then
				chosen = entry
				break
			end
		end
		local qty = if chosen.MaxQty > chosen.MinQty then math.random(chosen.MinQty, chosen.MaxQty) else chosen.MinQty
		return { MaterialId = chosen.MaterialId, Qty = qty }
	end

	local rollCount = 1
	local extraRoll = math.random()
	if ring >= 2 then
		rollCount = if extraRoll < 0.35 then 3 elseif extraRoll < 0.80 then 2 else 1
	else
		rollCount = if extraRoll < 0.18 then 3 elseif extraRoll < 0.65 then 2 else 1
	end

	local out: { { MaterialId: string, Qty: number } } = {}
	for _ = 1, rollCount do
		table.insert(out, pickOne())
	end
	return out
end

local function wireSalvageCacheNode(box: Part, visual: Instance?, prompt: ProximityPrompt, cacheId: string, dangerRing: number, connectRuntime: boolean): CacheNode
	local node: CacheNode = {
		Id = cacheId,
		Box = box,
		Visual = visual,
		Prompt = prompt,
		DangerRing = math.clamp(dangerRing, 1, 3),
		DepletedUntil = 0.0,
	}

	if connectRuntime then
		prompt.PromptButtonHoldBegan:Connect(function(player: Player)
			local ok, char = isPlayerCapableOfPrying(player)
			if not ok or not char then
				return
			end
			char:SetAttribute(ATTR.PryingSalvageEndsAt, Workspace:GetServerTimeNow() + WorkbenchConfig.CratePryHoldSec)
			-- Faint metallic pry scraping alerts nearby indoor/street monsters within 24 studs
			MonsterAiService.NotifyGunshotNoise(player, box.Position, WorkbenchConfig.CratePryNoiseRadiusStuds, "SalvagePry")
		end)

		prompt.PromptButtonHoldEnded:Connect(function(player: Player)
			local char = player.Character
			if char and char.Parent then
				char:SetAttribute(ATTR.PryingSalvageEndsAt, 0.0)
			end
		end)

		prompt.Triggered:Connect(function(player: Player)
			local nowServer = Workspace:GetServerTimeNow()
			if nowServer < node.DepletedUntil then
				return
			end
			local ok, char = isPlayerCapableOfPrying(player)
			if not ok or not char then
				return
			end
			char:SetAttribute(ATTR.PryingSalvageEndsAt, 0.0)
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if not hrp or not hrp:IsA("BasePart") or (hrp.Position - box.Position).Magnitude > 13.0 then
				return
			end

			local bundle = rollRandomizedScrapBundle(node.DangerRing)
			local summaryParts: { string } = {}
			local totalAdded = 0
			for _, drop in bundle do
				local added = BackpackService.AddUnsecuredMaterial(player, drop.MaterialId, drop.Qty)
				if added > 0 then
					totalAdded += added
					local def = BackpackConfig.GetMaterialDef(drop.MaterialId)
					table.insert(summaryParts, string.format("+%dx %s", added, if def then def.DisplayName else drop.MaterialId))
				end
			end
			if totalAdded <= 0 then
				return
			end

			local bonuses = MasteryService.GetBonuses(player)
			if bonuses.SalvageRecycler and math.random() < 0.30 then
				local mat3, qty3 = rollSalvageDrop(node.DangerRing)
				local added3 = BackpackService.AddUnsecuredMaterial(player, mat3, math.min(1, qty3))
				if added3 > 0 then
					local def3 = BackpackConfig.GetMaterialDef(mat3)
					table.insert(summaryParts, string.format("+%dx %s (Recycler)", added3, if def3 then def3.DisplayName else mat3))
				end
				MasteryService.AddXp(player, "Artisan", 12)
			end

			MasteryService.AddXp(player, "Scout", 22)
			MonsterAiService.NotifyGunshotNoise(player, box.Position, WorkbenchConfig.CratePryNoiseRadiusStuds, "SalvagePry")
			toast(
				player,
				"Loot",
				string.format(
					"Salvaged %s. Bag %d/%d slots. Return to Safe Shelter to store it.",
					table.concat(summaryParts, ", "),
					player:GetAttribute(BackpackConfig.BagUsedAttribute) or 0,
					player:GetAttribute(BackpackConfig.BagCapacityAttribute) or BackpackConfig.BagSlots
				)
			)

			local respawnAt = nowServer + WorkbenchConfig.CrateRespawnSec
			setCacheDepleted(node, true, respawnAt)
			task.delay(WorkbenchConfig.CrateRespawnSec, function()
				if node.Box.Parent and Workspace:GetServerTimeNow() >= node.DepletedUntil - 0.2 then
					setCacheDepleted(node, false, 0.0)
				end
			end)
		end)
	end

	table.insert(caches, node)
	return node
end

local function spawnSalvageCache(cacheId: string, groundCF: CFrame, dangerRing: number, connectRuntime: boolean?): CacheNode
	local areaName = ZoneConfig.ResolveAreaFolderForPosition(groundCF.Position)
	local areaFolder = ZoneConfig.EnsureAreaFolder(Workspace, areaName)

	local crateModel = Instance.new("Model")
	crateModel.Name = "SalvageCrate_" .. cacheId
	crateModel.Parent = areaFolder

	local size = Vector3.new(3.8, 1.3, 3.8)
	local box = Instance.new("Part")
	box.Name = "SalvageCache_" .. cacheId
	box.Size = size
	box.CFrame = groundCF * CFrame.new(0, size.Y * 0.5, 0)
	box.Color = Color3.fromRGB(78, 72, 66)
	box.Material = Enum.Material.CorrodedMetal
	box.Transparency = 1.0
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = true
	box.CanTouch = false
	box:SetAttribute(ATTR.IsSalvageCache, true)
	box:SetAttribute(ATTR.SalvageCacheId, cacheId)
	box:SetAttribute(ATTR.DangerRing, math.clamp(dangerRing, 1, 2))
	box:SetAttribute(ATTR.SalvageCacheDepletedUntil, 0.0)
	box.Parent = crateModel
	CollectionService:AddTag(box, WorkbenchConfig.SalvageCacheTag)

	local seed = math.floor(math.abs(groundCF.Position.X * 13 + groundCF.Position.Z * 31)) + #caches * 97 + 17
	local visual: Instance = buildMessyScrapPileVisual(box, groundCF, seed)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SalvageCachePryPrompt"
	prompt.ObjectText = string.format("Scrap Metal Pile (Ring %d)", math.clamp(dangerRing, 1, 2))
	prompt.ActionText = "Search Scrap Pile"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = WorkbenchConfig.CratePryHoldSec
	prompt.MaxActivationDistance = 9.5
	prompt.RequiresLineOfSight = false
	prompt.Parent = box

	return wireSalvageCacheNode(box, visual, prompt, cacheId, math.clamp(dangerRing, 1, 2), connectRuntime ~= false)
end

-- Drops a physical lootable satchel when a survivor carrying Unsecured Salvage falls Downed or Dies outside Shelter
local function spawnDroppedSalvageSatchel(dropPos: Vector3, ownerName: string, lootMap: { [string]: number }, totalItems: number)
	if totalItems <= 0 then
		return
	end
	local folder = satchelFolder or ensureFolder(WorkbenchConfig.DroppedSatchelFolderName)
	satchelFolder = folder

	local gy = sampleGroundY(dropPos.X, dropPos.Z, dropPos.Y - 2.6)
	local groundCF = CFrame.new(dropPos.X, gy, dropPos.Z) * CFrame.Angles(0, math.random() * math.pi * 2.0, 0)
	local scale = 0.76
	local size = WorkbenchConfig.CrateColliderSize * scale

	local box = Instance.new("Part")
	box.Name = "DroppedSalvage_" .. ownerName
	box.Size = size
	box.CFrame = groundCF * CFrame.new(0, size.Y * 0.5, 0)
	box.Color = Color3.fromRGB(214, 124, 28)
	box.Material = Enum.Material.Metal
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = true
	box.CanTouch = false
	box:SetAttribute(ATTR.IsSalvageCache, true)
	box:SetAttribute("IsDroppedSatchel", true)
	box:SetAttribute("DroppedItemCount", totalItems)
	box.Parent = folder
	CollectionService:AddTag(box, WorkbenchConfig.SalvageCacheTag)

	local visual = attachCrateVisual(box, groundCF, scale)

	local beacon = Instance.new("PointLight")
	beacon.Color = Color3.fromRGB(255, 146, 36)
	beacon.Brightness = 1.8
	beacon.Range = 14.0
	beacon.Parent = box

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DroppedSalvagePrompt"
	prompt.ObjectText = string.format("%s's Dropped Salvage (%d items)", ownerName, totalItems)
	prompt.ActionText = "Recover / Loot Salvage"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.55
	prompt.MaxActivationDistance = 10.0
	prompt.RequiresLineOfSight = false
	prompt.Parent = box

	local claimed = false
	local function cleanupSatchel()
		if visual and visual.Parent then
			visual:Destroy()
		end
		if box.Parent then
			box:Destroy()
		end
	end

	prompt.Triggered:Connect(function(looter: Player)
		if claimed then
			return
		end
		local ok, char = isPlayerCapableOfPrying(looter)
		if not ok or not char then
			return
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not hrp or not hrp:IsA("BasePart") or (hrp.Position - box.Position).Magnitude > 13.0 then
			return
		end

		local takenTotal = 0
		for matId, qty in lootMap do
			if qty > 0 then
				local added = BackpackService.AddUnsecuredMaterial(looter, matId, qty)
				if added > 0 then
					lootMap[matId] = qty - added
					takenTotal += added
				end
			end
		end
		if takenTotal <= 0 then
			return
		end

		local remaining = 0
		for _, qty in lootMap do
			if qty > 0 then
				remaining += qty
			end
		end
		toast(looter, "Loot", string.format("Recovered %d dropped salvage item%s!", takenTotal, if takenTotal == 1 then "" else "s"))
		if remaining <= 0 then
			claimed = true
			cleanupSatchel()
		else
			box:SetAttribute("DroppedItemCount", remaining)
			prompt.ObjectText = string.format("%s's Dropped Salvage (%d items)", ownerName, remaining)
		end
	end)

	Debris:AddItem(box, WorkbenchConfig.DroppedSatchelLifetimeSec)
	if visual then
		Debris:AddItem(visual, WorkbenchConfig.DroppedSatchelLifetimeSec)
	end
end

local function tryDropUnsecuredOnIncapacitated(player: Player, char: Model)
	if not player.Parent or not char.Parent then
		return
	end
	if ZoneService.IsInSafeShelter(char) then
		BackpackService.BankUnsecuredSalvage(player, true)
		return
	end
	if BackpackService.GetUnsecuredCount(player) <= 0 then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso")
	local dropPos = if hrp and hrp:IsA("BasePart") then hrp.Position + Vector3.new(1.8, 0.5, 1.4) else Vector3.new(0, 5, 0)
	local droppedMap, total = BackpackService.ExtractAllUnsecuredForDrop(player)
	if total > 0 then
		spawnDroppedSalvageSatchel(dropPos, player.DisplayName, droppedMap, total)
		toast(player, "Danger", string.format("Dropped %d unsecured salvage item%s! Recover your satchel after revive.", total, if total == 1 then "" else "s"))
	end
end

local function bindCharacterDropWatchers(player: Player, char: Model)
	local function checkDownedOrDead()
		if
			char:GetAttribute(LimbConfig.IsDeadAttribute) == true
			or char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
			or LimbHealthService.IsDowned(char)
		then
			tryDropUnsecuredOnIncapacitated(player, char)
		end
	end
	char:GetAttributeChangedSignal(LimbConfig.IsDeadAttribute):Connect(checkDownedOrDead)
	char:GetAttributeChangedSignal(LimbConfig.IsAgonyCurlAttribute):Connect(checkDownedOrDead)
	char:GetAttributeChangedSignal(ATTR.DownedState):Connect(checkDownedOrDead)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			tryDropUnsecuredOnIncapacitated(player, char)
		end)
	end
end

local function bindPrebuiltEditorCaches(): number
	local worldAreas = Workspace:FindFirstChild(ZoneConfig.WorldAreasFolderName)
	if not worldAreas then
		return 0
	end
	local bound = 0
	for _, inst in CollectionService:GetTagged(WorkbenchConfig.SalvageCacheTag) do
		if inst:IsA("Part") and inst:IsDescendantOf(worldAreas) and inst:GetAttribute("IsDroppedSatchel") ~= true then
			local pos = inst.Position
			local groundY = pos.Y - inst.Size.Y * 0.5
			-- Remove legacy prebuilt crates inside Safe Shelter, underwater, or Volcanic Ring 3
			if isForbiddenScrapPosition(pos.X, pos.Z, groundY, nil) then
				if inst.Parent and inst.Parent:IsA("Model") and string.find(inst.Parent.Name, "SalvageCrate_", 1, true) == 1 then
					inst.Parent:Destroy()
				else
					inst:Destroy()
				end
				continue
			end

			local prompt = inst:FindFirstChild("SalvageCachePryPrompt")
			if prompt and prompt:IsA("ProximityPrompt") then
				-- Replace legacy box crate visual with messy scattered scrap metal pile
				local oldVis = if inst.Parent then inst.Parent:FindFirstChild(inst.Name .. "_Visual3D") else nil
				if oldVis then
					oldVis:Destroy()
				end
				local rawId = inst:GetAttribute(ATTR.SalvageCacheId)
				local cid = if typeof(rawId) == "string" then rawId else inst.Name
				local rawRing = inst:GetAttribute(ATTR.DangerRing)
				local ring = math.clamp(if typeof(rawRing) == "number" then rawRing else 1, 1, 2)
				local groundCF = CFrame.new(pos.X, groundY, pos.Z) * CFrame.Angles(0, math.random() * math.pi * 2.0, 0)
				local seed = math.floor(math.abs(pos.X * 13 + pos.Z * 31)) + bound * 53 + 11
				local newVis = buildMessyScrapPileVisual(inst, groundCF, seed)
				prompt.ObjectText = string.format("Scrap Metal Pile (Ring %d)", ring)
				prompt.ActionText = "Search Scrap Pile"
				wireSalvageCacheNode(inst, newVis, prompt, cid, ring, true)
				bound += 1
			end
		end
	end
	return bound
end

local function populateUrbanStructureCaches(worldAreas: Folder, connectRuntime: boolean)
	local targetPrefixes: { { Pattern: string, Suffix: string, Offset: Vector3, MaxCount: number } } = {
		{ Pattern = "RukoRollingDoor_Enterable_", Suffix = "_FloorPlinth", Offset = Vector3.new(2.2, 0.0, 3.4), MaxCount = 16 },
		{ Pattern = "KampungHouse_Breached_", Suffix = "_FloorPlinth", Offset = Vector3.new(-1.8, 0.0, 2.0), MaxCount = 16 },
		{ Pattern = "WreckedTacticalPickup_", Suffix = "_Chassis", Offset = Vector3.new(0.0, 0.0, 4.4), MaxCount = 10 },
		{ Pattern = "WreckedJakartaMinibus_", Suffix = "_Body", Offset = Vector3.new(2.6, 0.0, 0.0), MaxCount = 6 },
		{ Pattern = "Ring3ScorchedShell_", Suffix = "_ScorchedPlinth", Offset = Vector3.new(1.5, 0.0, -2.2), MaxCount = 10 },
	}
	local countsByPattern: { [string]: number } = {}
	local inspected = 0
	local spawnedExtra = 0

	for _, areaFolder in worldAreas:GetChildren() do
		if not areaFolder:IsA("Folder") then
			continue
		end
		for _, structModel in areaFolder:GetChildren() do
			if not structModel:IsA("Model") then
				continue
			end
			for _, inst in structModel:GetChildren() do
				inspected += 1
				if inspected % 300 == 0 then
					task.wait()
				end
				if not inst:IsA("BasePart") then
					continue
				end
				for _, rule in targetPrefixes do
					local curCount = countsByPattern[rule.Pattern] or 0
					if
						curCount < rule.MaxCount
						and string.find(inst.Name, rule.Pattern, 1, true) ~= nil
						and string.find(inst.Name, rule.Suffix, 1, true) ~= nil
					then
						local candidateWorld = (inst.CFrame * CFrame.new(rule.Offset)).Position
						local tooClose = false
						for _, existing in caches do
							if existing.Box.Parent and (existing.Box.Position - candidateWorld).Magnitude < 52.0 then
								tooClose = true
								break
							end
						end
						local areaTag = ZoneConfig.ResolveAreaFolderForPosition(candidateWorld)
						local floorTopY = inst.Position.Y + inst.Size.Y * 0.5
						local gy = sampleIndoorFloorY(candidateWorld.X, candidateWorld.Z, floorTopY)
						if not tooClose and not isForbiddenScrapPosition(candidateWorld.X, candidateWorld.Z, gy, nil) then
							local ring = if areaTag == ZoneConfig.AreaFolders.Ring1Perimeter then 1 else 2
							local yaw = math.atan2(-inst.CFrame.LookVector.X, -inst.CFrame.LookVector.Z)
							countsByPattern[rule.Pattern] = curCount + 1
							spawnedExtra += 1
							spawnSalvageCache(
								string.format("Urban_%d", spawnedExtra),
								CFrame.new(candidateWorld.X, gy, candidateWorld.Z) * CFrame.Angles(0, yaw, 0),
								ring,
								connectRuntime
							)
						end
						break
					end
				end
			end
		end
	end
end

local function populateDynamicScatteredCaches(connectRuntime: boolean)
	local rng = Random.new()
	local params = buildGroundRaycastParams()
	local scatteredTarget = 36
	local spawned = 0
	for _ = 1, 320 do
		if spawned >= scatteredTarget then
			break
		end
		-- Randomize across Ring 1 & Ring 2 dry zones (Z = -1320..+3250, X = -2600..+2600)
		local x = rng:NextNumber(-2400.0, 2400.0)
		local z = rng:NextNumber(-1320.0, 3150.0)
		local roughY = if Workspace.Terrain:CountCells() > 1000 then JakartaTerrainData.SampleHeight(x, z) else 0.0
		if isForbiddenScrapPosition(x, z, roughY, nil) then
			continue
		end

		local downHit = Workspace:Raycast(Vector3.new(x, math.max(roughY + 140.0, 360.0), z), Vector3.new(0, -480.0, 0), params)
		if not downHit then
			continue
		end
		if downHit.Normal.Y < 0.65 then
			continue
		end
		-- Skip elevated rooftops
		if downHit.Instance ~= Workspace.Terrain and downHit.Position.Y > roughY + 8.0 then
			continue
		end
		local gy = downHit.Position.Y + 0.02
		if isForbiddenScrapPosition(x, z, gy, downHit.Material) then
			continue
		end

		local hitCheck = Workspace:Raycast(Vector3.new(x, gy + 1.5, z), Vector3.new(0, 18.0, 0), params)
		if hitCheck and hitCheck.Instance.CanCollide and hitCheck.Distance < 12.0 then
			continue
		end
		local worldPos = Vector3.new(x, gy, z)
		local tooClose = false
		for _, existing in caches do
			if existing.Box.Parent and (existing.Box.Position - worldPos).Magnitude < 82.0 then
				tooClose = true
				break
			end
		end
		if tooClose then
			continue
		end
		local areaTag = ZoneConfig.ResolveAreaFolderForPosition(worldPos)
		local ring = if areaTag == ZoneConfig.AreaFolders.Ring1Perimeter then 1 else 2
		spawned += 1
		spawnSalvageCache(
			string.format("Dyn_%d", spawned),
			CFrame.new(x, gy, z) * CFrame.Angles(0, rng:NextNumber(0.0, math.pi * 2.0), 0),
			ring,
			connectRuntime
		)
	end
end

local function populateBaselineAndDistrictCaches(connectRuntime: boolean?, syncBlocking: boolean?)
	table.clear(caches)
	local legacyCacheFolder = Workspace:FindFirstChild(WorkbenchConfig.SalvageCacheFolderName)
	if legacyCacheFolder then
		legacyCacheFolder:Destroy()
	end

	local isRuntime = connectRuntime ~= false
	if isRuntime then
		local boundExisting = bindPrebuiltEditorCaches()
		if boundExisting > 0 then
			task.delay(2.5, function()
				populateDynamicScatteredCaches(true)
			end)
			return
		end
	end

	local anchors = JakartaTerrainData.Anchors
	local baselineSpecs: { { Id: string, Pos: Vector3, YawDeg: number, Ring: number } } = {
		{ Id = "Ring1GateEast", Pos = Vector3.new(34.0, 88.0, 2608.0), YawDeg = -35, Ring = 1 },
		{ Id = "Ring1GateWest", Pos = Vector3.new(-38.0, 88.0, 2574.0), YawDeg = 28, Ring = 1 },
		{ Id = "Ring1SimatupangTruck", Pos = Vector3.new(anchors.Ring1Checkpoint.X - 22.0, 44.0, anchors.Ring1Checkpoint.Z + 18.0), YawDeg = 112, Ring = 1 },
		{ Id = "Ring1OverpassCache", Pos = Vector3.new(-84.0, 62.0, 2180.0), YawDeg = 16, Ring = 1 },
		{ Id = "Ring2KampungAttic", Pos = Vector3.new(anchors.Ring2KampungWest.X - 18.0, 72.0, anchors.Ring2KampungWest.Z - 14.0), YawDeg = -70, Ring = 2 },
		{ Id = "Ring2Bridgehead", Pos = Vector3.new(1640.0, 22.0, 610.0), YawDeg = 44, Ring = 2 },
		{ Id = "Ring3BreachNorth", Pos = Vector3.new(anchors.Ring3CraterRim.X - 20.0, 154.0, anchors.Ring3CraterRim.Z + 24.0), YawDeg = 140, Ring = 3 },
		{ Id = "Ring3ScorchedCache", Pos = Vector3.new(-140.0, 96.0, -1420.0), YawDeg = -18, Ring = 3 },
	}

	for _, spec in baselineSpecs do
		local gy = sampleGroundY(spec.Pos.X, spec.Pos.Z, spec.Pos.Y, true)
		local cf = CFrame.new(spec.Pos.X, gy, spec.Pos.Z) * CFrame.Angles(0, math.rad(spec.YawDeg), 0)
		if not isForbiddenScrapPosition(spec.Pos.X, spec.Pos.Z, gy, nil) then
			spawnSalvageCache(spec.Id, cf, math.clamp(spec.Ring, 1, 2), isRuntime)
		end
	end

	local worldAreas = ZoneConfig.EnsureWorldAreasRoot(Workspace)
	if syncBlocking then
		populateUrbanStructureCaches(worldAreas, isRuntime)
		populateDynamicScatteredCaches(isRuntime)
	else
		task.delay(3.2, function()
			if worldAreas.Parent then
				populateUrbanStructureCaches(worldAreas, isRuntime)
				populateDynamicScatteredCaches(isRuntime)
			end
		end)
	end
end

function SalvageScoutService.BuildInEditor()
	CloudModelLoader.PreloadKeys({ "SalvageCrate" }, "FrontierFort_AlbedoDecal")
	local worldAreas = ZoneConfig.EnsureWorldAreasRoot(Workspace)
	for _, areaFolder in worldAreas:GetChildren() do
		for _, child in areaFolder:GetChildren() do
			if string.find(child.Name, "SalvageCrate_", 1, true) == 1 then
				child:Destroy()
			end
		end
	end
	populateBaselineAndDistrictCaches(false, true)
end

function SalvageScoutService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes
	CloudModelLoader.PreloadKeys({ "SalvageCrate" }, "FrontierFort_AlbedoDecal")

	ensureFolder(WorkbenchConfig.DroppedSatchelFolderName)
	task.defer(function()
		populateBaselineAndDistrictCaches(true, false)
	end)

	local function bindPlayer(player: Player)
		player.CharacterAdded:Connect(function(char: Model)
			bindCharacterDropWatchers(player, char)
		end)
		if player.Character then
			bindCharacterDropWatchers(player, player.Character)
		end
	end
	for _, p in Players:GetPlayers() do
		bindPlayer(p)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastClankAtByPlayer[player] = nil
	end)

	local accum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < TICK_INTERVAL_SEC then
			return
		end
		accum = 0.0
		local nowClock = os.clock()
		for _, player in Players:GetPlayers() do
			local char = player.Character
			if not char or not char.Parent then
				continue
			end
			BackpackService.RefreshGearClankState(player)
			if ZoneService.IsInSafeShelter(char) then
				if BackpackService.GetUnsecuredCount(player) > 0 then
					BackpackService.BankUnsecuredSalvage(player, false)
				end
			elseif char:GetAttribute(ATTR.SprintGearClank) == true then
				local lastClank = lastClankAtByPlayer[player] or -10.0
				if (nowClock - lastClank) >= WorkbenchConfig.GearClankIntervalSec then
					local hrp = char:FindFirstChild("HumanoidRootPart")
					if hrp and hrp:IsA("BasePart") then
						lastClankAtByPlayer[player] = nowClock
						local noiseMult = MasteryService.GetBonuses(player).NoiseRadiusMult
						MonsterAiService.NotifyGunshotNoise(
							player,
							hrp.Position,
							WorkbenchConfig.GearClankNoiseRadiusStuds * noiseMult,
							"GearClank"
						)
					end
				end
			end
		end
	end)
end

return SalvageScoutService
