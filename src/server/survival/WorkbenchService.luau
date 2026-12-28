--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MedicalService = require(script.Parent:WaitForChild("MedicalService"))
local ThrowableService = require(script.Parent:WaitForChild("ThrowableService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type WorkbenchRecipeDef = WorkbenchConfig.WorkbenchRecipeDef

local ATTR = SurvivalTypes.Attributes

local WorkbenchService = {}

local suppressorShotsByPlayer: { [Player]: number } = {}
local benchParts: { BasePart } = {}
local lastCraftAt: { [Player]: number } = {}
local remotesRef: SurvivalRemoteBundle? = nil
local actionRemote: RemoteEvent? = nil
local syncRemote: RemoteEvent? = nil
local started = false

local function ensureRemote(folder: Folder, name: string): RemoteEvent
	local found = folder:FindFirstChild(name)
	if found and found:IsA("RemoteEvent") then
		return found
	end
	local created = Instance.new("RemoteEvent")
	created.Name = name
	created.Parent = folder
	return created
end

local function toast(player: Player, category: string, message: string)
	local bundle = remotesRef
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function syncSuppressorAttr(player: Player)
	if player.Parent then
		player:SetAttribute(ATTR.SuppressorShots, suppressorShotsByPlayer[player] or 0)
	end
end

function WorkbenchService.GetSuppressorShots(player: Player): number
	return suppressorShotsByPlayer[player] or 0
end

function WorkbenchService.SetSuppressorShots(player: Player, rawShots: unknown)
	local val = 0
	if type(rawShots) == "number" and rawShots == rawShots then
		val = math.clamp(math.floor(rawShots), 0, WorkbenchConfig.SuppressorMaxShots or 12)
	end
	suppressorShotsByPlayer[player] = val
	syncSuppressorAttr(player)
end

function WorkbenchService.CleanupPlayer(player: Player)
	suppressorShotsByPlayer[player] = nil
	lastCraftAt[player] = nil
end

-- Intercepts compatible Pistol/SMG shots when an Improvised Suppressor is mounted, dampening noise to 28 studs for 12 rounds
function WorkbenchService.ResolveGunshotNoise(shooter: Player, baseRadiusStuds: number, weaponId: string): number
	if not shooter.Parent then
		return baseRadiusStuds
	end
	local shots = suppressorShotsByPlayer[shooter] or 0
	local compatible = (WorkbenchConfig.SuppressorCompatibleWeapons :: { [string]: boolean })[weaponId] == true
	if shots <= 0 or not compatible then
		return baseRadiusStuds
	end
	local remaining = math.max(0, shots - 1)
	suppressorShotsByPlayer[shooter] = remaining
	syncSuppressorAttr(shooter)
	if remaining == 0 then
		toast(shooter, "Danger", "Improvised Suppressor burned out (0/12)! Next gunshots will be loud.")
	end
	return math.min(baseRadiusStuds, WorkbenchConfig.SuppressorQuietRadiusStuds)
end

local function sampleGroundY(x: number, z: number, fallbackY: number): number
	local excludes: { Instance } = {}
	local zf = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zf then
		table.insert(excludes, zf)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	local hit = Workspace:Raycast(Vector3.new(x, math.max(fallbackY + 120.0, 360.0), z), Vector3.new(0, -480.0, 0), params)
	if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide) then
		return hit.Position.Y
	end
	if Workspace.Terrain:CountCells() > 1000 then
		return JakartaTerrainData.SampleHeight(x, z)
	end
	return fallbackY
end

local function createBenchSign(parent: BasePart, title: string, subtitle: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "WorkbenchWorldSign"
	-- Use stud-based Scale with tactical SHD sharp geometry
	gui.Size = UDim2.fromScale(5.8, 1.55)
	gui.StudsOffset = Vector3.new(0, 5.2, 0)
	gui.MaxDistance = 42
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.Parent = parent
	CollectionService:AddTag(gui, "ShdWorldBillboard")

	local shdOrange = Color3.fromRGB(255, 134, 28)

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	card.BackgroundTransparency = 0.22
	card.BorderSizePixel = 0
	card.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(72, 80, 92)
	stroke.Thickness = 1
	stroke.Transparency = 0.35
	stroke.Parent = card

	local leftBar = Instance.new("Frame")
	leftBar.Size = UDim2.fromScale(0.028, 1)
	leftBar.Position = UDim2.fromScale(0, 0)
	leftBar.BackgroundColor3 = shdOrange
	leftBar.BorderSizePixel = 0
	leftBar.Parent = card

	local topLine = Instance.new("Frame")
	topLine.Size = UDim2.fromScale(0.972, 0.04)
	topLine.Position = UDim2.fromScale(0.028, 0)
	topLine.BackgroundColor3 = shdOrange
	topLine.BackgroundTransparency = 0.35
	topLine.BorderSizePixel = 0
	topLine.Parent = card

	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromScale(0.90, 0.20)
	tag.Position = UDim2.fromScale(0.06, 0.10)
	tag.BackgroundTransparency = 1
	tag.Font = Enum.Font.RobotoMono
	tag.TextScaled = true
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.TextColor3 = shdOrange
	tag.Text = "// SHD FABRICATION STATION"
	tag.Parent = card

	local h = Instance.new("TextLabel")
	h.Size = UDim2.fromScale(0.90, 0.34)
	h.Position = UDim2.fromScale(0.06, 0.32)
	h.BackgroundTransparency = 1
	h.Font = Enum.Font.BuilderSansBold
	h.TextScaled = true
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = Color3.fromRGB(242, 245, 248)
	h.Text = string.upper(title)
	h.Parent = card

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(0.90, 0.24)
	sub.Position = UDim2.fromScale(0.06, 0.68)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.BuilderSansMedium
	sub.TextScaled = true
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = Color3.fromRGB(178, 188, 200)
	sub.Text = subtitle
	sub.Parent = card
end

local function wireWorkbenchPrompt(box: BasePart, prompt: ProximityPrompt)
	prompt.Triggered:Connect(function(player: Player)
		if not player.Parent then
			return
		end
		if player.Character and ZoneService.IsInSafeShelter(player.Character) then
			BackpackService.BankUnsecuredSalvage(player, false)
		end
		if syncRemote then
			syncRemote:FireClient(player, "OpenWorkbench", box)
		end
	end)
end

local function spawnWorkbenchStation(areaFolder: Folder, stationId: string, groundCF: CFrame, title: string, connectRuntime: boolean)
	local modelName = "Station_ArtisanWorkbench_" .. stationId
	local partName = "ArtisanWorkbench_" .. stationId
	local existingModel = areaFolder:FindFirstChild(modelName)
	if existingModel then
		local existingBox = existingModel:FindFirstChild(partName)
		if existingBox and existingBox:IsA("BasePart") then
			CollectionService:AddTag(existingBox, WorkbenchConfig.WorkbenchTag)
			local existingPrompt = existingBox:FindFirstChild("ArtisanWorkbenchPrompt")
			if connectRuntime and existingPrompt and existingPrompt:IsA("ProximityPrompt") then
				wireWorkbenchPrompt(existingBox, existingPrompt)
			end
			table.insert(benchParts, existingBox)
			return
		end
	end

	local stationModel = Instance.new("Model")
	stationModel.Name = modelName
	stationModel.Parent = areaFolder

	local size = WorkbenchConfig.BenchColliderSize
	local box = Instance.new("Part")
	box.Name = partName
	box.Size = size
	box.CFrame = groundCF * CFrame.new(0, size.Y * 0.5, 0)
	box.Color = Color3.fromRGB(78, 56, 38)
	box.Material = Enum.Material.WoodPlanks
	box.Anchored = true
	box.CanCollide = true
	box.CanQuery = true
	box.CanTouch = false
	box:SetAttribute(ATTR.IsArtisanWorkbench, true)
	box:SetAttribute("WorkbenchStationId", stationId)
	box.Parent = stationModel
	CollectionService:AddTag(box, WorkbenchConfig.WorkbenchTag)

	local tpl = CloudModelLoader.FindTemplate("ArtisanWorkbench")
	if tpl then
		local cloned = tpl:Clone()
		local meshPart: BasePart? = if cloned:IsA("BasePart") then cloned else cloned:FindFirstChildWhichIsA("BasePart", true)
		if meshPart then
			CloudModelLoader.ApplyPbrToPart(meshPart, "ArtisanWorkbench", Enum.Material.Metal)
			meshPart.Name = box.Name .. "_Visual3D"
			meshPart.Anchored = true
			meshPart.CanCollide = false
			meshPart.CanQuery = true
			meshPart.CanTouch = false
			meshPart.CastShadow = true
			meshPart.CFrame = groundCF * CFrame.new(WorkbenchConfig.BenchVisualOffset) * CFrame.Angles(0, math.pi, 0)
			meshPart.Parent = stationModel
			box.Transparency = 1.0
		end
		if cloned ~= meshPart then
			cloned:Destroy()
		end
	end

	local workLamp = Instance.new("PointLight")
	workLamp.Color = Color3.fromRGB(255, 198, 132)
	workLamp.Brightness = 1.9
	workLamp.Range = 22.0
	workLamp.Parent = box

	createBenchSign(box, title, "Press [E] to Forge Weapons, Ammo & Tools")

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ArtisanWorkbenchPrompt"
	prompt.ObjectText = "Artisan Field Forge"
	prompt.ActionText = "Forge Weapons & Supplies"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.0
	prompt.MaxActivationDistance = 11.5
	prompt.RequiresLineOfSight = false
	prompt.Parent = box

	if connectRuntime then
		wireWorkbenchPrompt(box, prompt)
	end

	table.insert(benchParts, box)
end

local function isNearAnyWorkbench(char: Model): boolean
	local hrp = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso")
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	for _, bench in benchParts do
		if bench.Parent and (bench.Position - hrp.Position).Magnitude <= WorkbenchConfig.WorkbenchInteractRangeStuds then
			return true
		end
	end
	return ZoneService.IsInSafeShelter(char)
end

function WorkbenchService.UpgradeWeapon(player: Player, weaponId: string): (boolean, string)
	if not player.Parent or weaponId == "" then
		return false, "InvalidPlayer"
	end
	if not BackpackService.HasWeaponUnlocked(player, weaponId) then
		toast(player, "Danger", "Unlock this weapon before upgrading it.")
		return false, "NotUnlocked"
	end
	local char = player.Character
	if not char or not char.Parent then
		return false, "NoCharacter"
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or char:GetAttribute(LimbConfig.IsDeadAttribute) == true or LimbHealthService.IsDowned(char) then
		return false, "Incapacitated"
	end
	if not isNearAnyWorkbench(char) then
		toast(player, "Danger", "Move closer to an Artisan Workbench to upgrade.")
		return false, "TooFarFromBench"
	end
	if ZoneService.IsInSafeShelter(char) then
		BackpackService.BankUnsecuredSalvage(player, true)
	end

	local curTier = BackpackService.GetWeaponUpgradeTier(player, weaponId)
	local nextTier = curTier + 1
	if nextTier > WorkbenchConfig.MaxWeaponUpgradeTier then
		toast(player, "Info", "Weapon is already at maximum Tier III.")
		return false, "MaxTier"
	end
	local tierDef = WorkbenchConfig.GetWeaponUpgradeTier(nextTier)
	if not tierDef then
		return false, "InvalidTier"
	end
	if not BackpackService.ConsumeMaterials(player, tierDef.Costs) then
		toast(player, "Danger", "Missing monster materials or salvage for " .. tierDef.Title .. ".")
		return false, "MissingMaterials"
	end

	BackpackService.SetWeaponUpgradeTier(player, weaponId, nextTier)
	if tierDef.ArtisanXp > 0 then
		MasteryService.AddXp(player, "Artisan", tierDef.ArtisanXp)
	end
	local cat = BackpackConfig.GetWeaponEntry(weaponId)
	local label = if cat then cat.DisplayName else weaponId
	toast(player, "Mastery", string.format("Upgraded %s to %s!", label, tierDef.Title))
	if syncRemote and player.Parent then
		syncRemote:FireClient(player, "UpgradeSuccess", weaponId, tostring(nextTier))
	end
	return true, "OK"
end

function WorkbenchService.CraftRecipe(player: Player, recipeId: string): (boolean, string)
	if not player.Parent then
		return false, "InvalidPlayer"
	end
	local recipe: WorkbenchRecipeDef? = WorkbenchConfig.GetRecipe(recipeId)
	if not recipe then
		return false, "UnknownRecipe"
	end
	local char = player.Character
	if not char or not char.Parent then
		return false, "NoCharacter"
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or char:GetAttribute(LimbConfig.IsDeadAttribute) == true or LimbHealthService.IsDowned(char) then
		return false, "Incapacitated"
	end
	if not isNearAnyWorkbench(char) then
		toast(player, "Danger", "Move closer to an Artisan Workbench to craft.")
		return false, "TooFarFromBench"
	end

	-- Bank any carried Unsecured Salvage automatically when forging inside Safe Shelter
	if ZoneService.IsInSafeShelter(char) then
		BackpackService.BankUnsecuredSalvage(player, true)
	end

	-- Pre-check output caps BEFORE consuming materials so scarce organs are never wasted
	if recipe.OutputKind == "UnlockWeapon" then
		local wId = recipe.TargetWeaponId or ""
		if wId == "" or BackpackService.HasWeaponUnlocked(player, wId) then
			toast(player, "Info", recipe.DisplayName .. " is already unlocked in your permanent locker.")
			return false, "AlreadyUnlocked"
		end
	elseif recipe.OutputKind == "GrantAmmo" then
		local ammoType = recipe.AmmoType or "Light"
		local cap = BackpackConfig.GetAmmoCap(ammoType)
		if BackpackService.GetReserveAmmo(player, ammoType) >= cap then
			toast(player, "Info", string.format("%s reserve pouch is already full (%d/%d).", ammoType, cap, cap))
			return false, "AmmoFull"
		end
	elseif recipe.OutputKind == "GrantSuppressor" then
		if (suppressorShotsByPlayer[player] or 0) >= WorkbenchConfig.SuppressorMaxShots then
			toast(player, "Info", "Improvised Suppressor is already at full durability (12/12).")
			return false, "SuppressorFull"
		end
	elseif recipe.OutputKind == "GrantThrowable" then
		local tKind = recipe.ThrowableKind or "DecoyCan"
		local cap = if tKind == "AcidVial" then WorkbenchConfig.ThrowableCaps.AcidVial else WorkbenchConfig.ThrowableCaps.DecoyCan
		if ThrowableService.GetCount(player, tKind) >= cap then
			toast(player, "Info", recipe.DisplayName .. " pouch is already full.")
			return false, "ThrowableFull"
		end
	elseif recipe.OutputKind == "GrantMedkit" then
		local maxMed = MedicalConfig.Items.FieldMedkit.MaxCount
		if MedicalService.GetCounts(player).FieldMedkit >= maxMed then
			toast(player, "Info", string.format("Field Medkit pouch is already full (%d/%d).", maxMed, maxMed))
			return false, "MedkitFull"
		end
	end

	if not BackpackService.ConsumeMaterials(player, recipe.Costs) then
		toast(player, "Danger", "Missing required salvage or Clean-Tear organs for " .. recipe.DisplayName .. ".")
		return false, "MissingMaterials"
	end

	-- Deliver crafted output
	if recipe.OutputKind == "UnlockWeapon" and recipe.TargetWeaponId then
		BackpackService.UnlockWeapon(player, recipe.TargetWeaponId)
		toast(player, "Mastery", string.format("Forged %s! Permanently unlocked in your 3-Slot Loadout.", recipe.DisplayName))
	elseif recipe.OutputKind == "GrantAmmo" and recipe.AmmoType then
		local gained = BackpackService.AddReserveAmmo(player, recipe.AmmoType, recipe.AmmoAmount or 6)
		toast(player, "Safe", string.format("Crafted +%d %s rounds into reserve pouch.", gained, recipe.AmmoType))
	elseif recipe.OutputKind == "GrantSuppressor" then
		suppressorShotsByPlayer[player] = WorkbenchConfig.SuppressorMaxShots
		syncSuppressorAttr(player)
		toast(player, "Safe", "Mounted Improvised Suppressor (12/12 quiet Pistol/SMG shots).")
	elseif recipe.OutputKind == "GrantThrowable" and recipe.ThrowableKind then
		local gained = ThrowableService.AddThrowable(player, recipe.ThrowableKind, recipe.GrantCount or 1)
		toast(player, "Safe", string.format("Crafted +%d %s (Press [4] to throw).", gained, recipe.DisplayName))
	elseif recipe.OutputKind == "GrantMedkit" then
		MedicalService.AddItem(player, "FieldMedkit", recipe.GrantCount or 1)
		toast(player, "Safe", "Crafted +1 Field Medkit.")
	end

	if recipe.ArtisanXp > 0 then
		MasteryService.AddXp(player, "Artisan", recipe.ArtisanXp)
	end
	if syncRemote and player.Parent then
		syncRemote:FireClient(player, "CraftSuccess", recipe.Id, recipe.DisplayName)
	end
	return true, "OK"
end

local function spawnAllWorkbenches(connectRuntime: boolean)
	table.clear(benchParts)
	local legacyFolder = Workspace:FindFirstChild(WorkbenchConfig.WorldFolderName)
	if legacyFolder then
		legacyFolder:Destroy()
	end

	local shelterFolder = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SafeShelter)
	local smugglerFolder = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SmugglerCamp)

	local anchors = JakartaTerrainData.Anchors
	local hasJakarta = Workspace.Terrain:CountCells() > 1000
	local ssAnchor = anchors.SafeShelter
	local ssX = if hasJakarta then 22.0 else 16.0
	local ssZ = if hasJakarta then (ssAnchor.Z + 26.0) else 18.0
	local ssY = sampleGroundY(ssX, ssZ, if hasJakarta then ssAnchor.Y else 0.0)
	spawnWorkbenchStation(
		shelterFolder,
		"SafeShelter",
		CFrame.new(ssX, ssY, ssZ) * CFrame.Angles(0, math.rad(90), 0),
		"ARTISAN WORKBENCH",
		connectRuntime
	)

	if hasJakarta then
		for _, townBench in {
			{ Id = "WestWeaponsmith", X = -1410.0, Z = 3180.0, Yaw = 180.0, Title = "WEST DISTRICT WEAPONSMITH" },
			{ Id = "CentralForge", X = -840.0, Z = 3380.0, Yaw = 0.0, Title = "CENTRAL MARKET FORGE" },
		} do
			local tbY = sampleGroundY(townBench.X, townBench.Z, ssAnchor.Y)
			spawnWorkbenchStation(
				shelterFolder,
				townBench.Id,
				CFrame.new(townBench.X, tbY, townBench.Z) * CFrame.Angles(0, math.rad(townBench.Yaw), 0),
				townBench.Title,
				connectRuntime
			)
		end

		local scAnchor = anchors.SmugglerCamp
		local scX = scAnchor.X - 11.0
		local scZ = scAnchor.Z + 8.0
		local scY = sampleGroundY(scX, scZ, scAnchor.Y)
		spawnWorkbenchStation(
			smugglerFolder,
			"SmugglerCamp",
			CFrame.new(scX, scY, scZ) * CFrame.Angles(0, math.rad(-90), 0),
			"OUTLAW FIELD FORGE",
			connectRuntime
		)
	end
end

function WorkbenchService.BuildInEditor()
	CloudModelLoader.PreloadKeys({ "ArtisanWorkbench" }, "FrontierFort_AlbedoDecal")
	for _, folderName in { ZoneConfig.AreaFolders.SafeShelter, ZoneConfig.AreaFolders.SmugglerCamp } do
		local f = ZoneConfig.EnsureAreaFolder(Workspace, folderName)
		for _, child in f:GetChildren() do
			if string.find(child.Name, "Station_ArtisanWorkbench_", 1, true) == 1 then
				child:Destroy()
			end
		end
	end
	spawnAllWorkbenches(false)
end

function WorkbenchService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes
	CloudModelLoader.PreloadKeys({ "ArtisanWorkbench" }, "FrontierFort_AlbedoDecal")

	local actRem = ensureRemote(survivalRemotes.Folder, WorkbenchConfig.Remotes.WorkbenchAction)
	local synRem = ensureRemote(survivalRemotes.Folder, WorkbenchConfig.Remotes.WorkbenchSync)
	actionRemote = actRem
	syncRemote = synRem

	actRem.OnServerEvent:Connect(function(player: Player, rawAction: unknown, rawRecipeId: unknown)
		if rawAction == "Craft" and typeof(rawRecipeId) == "string" then
			local now = os.clock()
			if (now - (lastCraftAt[player] or 0.0)) < 0.20 then
				return
			end
			lastCraftAt[player] = now
			WorkbenchService.CraftRecipe(player, rawRecipeId)
		elseif rawAction == "UpgradeWeapon" then
			if typeof(arg1) ~= "string" then
				return
			end
			local now = os.clock()
			if (now - (lastCraftAt[player] or 0.0)) < 0.20 then
				return
			end
			lastCraftAt[player] = now
			WorkbenchService.UpgradeWeapon(player, arg1)
		elseif rawAction == "BankSalvage" then
			if player.Character and ZoneService.IsInSafeShelter(player.Character) then
				BackpackService.BankUnsecuredSalvage(player, false)
			end
		end
	end)

	for _, p in Players:GetPlayers() do
		if suppressorShotsByPlayer[p] == nil then
			suppressorShotsByPlayer[p] = 0
		end
		syncSuppressorAttr(p)
	end
	Players.PlayerAdded:Connect(function(p: Player)
		if suppressorShotsByPlayer[p] == nil then
			suppressorShotsByPlayer[p] = 0
		end
		syncSuppressorAttr(p)
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		task.delay(20.0, function()
			if not p.Parent then
				WorkbenchService.CleanupPlayer(p)
			end
		end)
	end)

	task.defer(function()
		spawnAllWorkbenches(true)
	end)
end

return WorkbenchService
