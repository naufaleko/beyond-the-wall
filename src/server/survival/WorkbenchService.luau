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
local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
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

-- Intercepts gunshot noise using either permanent Muzzle Silencer/ApexSuppressor mods or consumable Improvised Suppressor
function WorkbenchService.ResolveGunshotNoise(shooter: Player, baseRadiusStuds: number, weaponId: string): number
	if not shooter.Parent then
		return baseRadiusStuds
	end
	local mods = BackpackService.GetWeaponMods(shooter, weaponId)
	if mods.Muzzle then
		local mDef = WorkbenchConfig.GetWeaponMod(mods.Muzzle)
		if mDef and mDef.NoiseDelta ~= 0 then
			return math.max(18.0, baseRadiusStuds + mDef.NoiseDelta)
		end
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
	gui.StudsOffset = Vector3.new(0, 6.1, 0)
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
	tag.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
	tag.TextScaled = true
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.TextColor3 = shdOrange
	tag.Text = "CRAFTING STATION"
	tag.Parent = card

	local h = Instance.new("TextLabel")
	h.Size = UDim2.fromScale(0.90, 0.34)
	h.Position = UDim2.fromScale(0.06, 0.32)
	h.BackgroundTransparency = 1
	h.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	h.TextScaled = true
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = Color3.fromRGB(242, 245, 248)
	h.Text = string.upper(title)
	h.Parent = card

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(0.90, 0.24)
	sub.Position = UDim2.fromScale(0.06, 0.68)
	sub.BackgroundTransparency = 1
	sub.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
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

local function scaleCosts(baseCosts: { [string]: number }, mult: number, batch: number): { [string]: number }
	local out: { [string]: number } = {}
	for matId, qty in baseCosts do
		out[matId] = math.max(1, math.ceil(qty * mult)) * batch
	end
	return out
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
	local bonuses = MasteryService.GetBonuses(player)
	local scaledCosts = scaleCosts(tierDef.Costs, bonuses.UpgradeCostMult, 1)
	if not BackpackService.ConsumeMaterials(player, scaledCosts) then
		toast(player, "Danger", "Missing monster materials or salvage for " .. tierDef.Title .. ".")
		return false, "MissingMaterials"
	end

	BackpackService.SetWeaponUpgradeTier(player, weaponId, nextTier)
	MasteryService.ReportActivity(player, "Craft")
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

function WorkbenchService.CalibrateWeapon(player: Player, weaponId: string, calibrationId: string): (boolean, string)
	if not player.Parent or weaponId == "" or calibrationId == "" then
		return false, "InvalidArgs"
	end
	if not BackpackService.HasWeaponUnlocked(player, weaponId) then
		toast(player, "Danger", "Craft or unlock this weapon before calibrating it.")
		return false, "WeaponNotOwned"
	end
	if not WorkbenchConfig.IsValidCalibration(calibrationId) then
		return false, "InvalidCalibration"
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
		toast(player, "Danger", "Move closer to an Artisan Workbench to calibrate weapons.")
		return false, "TooFarFromBench"
	end
	if ZoneService.IsInSafeShelter(char) then
		BackpackService.BankUnsecuredSalvage(player, true)
	end

	local curCal = BackpackService.GetWeaponCalibration(player, weaponId)
	if curCal == calibrationId then
		toast(player, "Info", "Weapon is already calibrated to this profile.")
		return false, "AlreadyCalibrated"
	end

	local calDef = WorkbenchConfig.GetWeaponCalibration(calibrationId)
	local bonuses = MasteryService.GetBonuses(player)
	local scaledCosts = scaleCosts(calDef.Costs, bonuses.ForgeCostMult, 1)
	if calDef.GoldCost > 0 and BountyCrimeService.GetGold(player) < calDef.GoldCost then
		toast(player, "Danger", string.format("Need %d Gold to apply %s calibration.", calDef.GoldCost, calDef.DisplayName))
		return false, "InsufficientGold"
	end
	if next(scaledCosts) ~= nil and not BackpackService.ConsumeMaterials(player, scaledCosts) then
		toast(player, "Danger", "Missing salvage materials for " .. calDef.DisplayName .. ".")
		return false, "MissingMaterials"
	end
	if calDef.GoldCost > 0 and not BountyCrimeService.SpendGold(player, calDef.GoldCost) then
		return false, "InsufficientGold"
	end

	BackpackService.SetWeaponCalibration(player, weaponId, calDef.Id)
	MasteryService.ReportActivity(player, "Craft")
	if calDef.ArtisanXp > 0 then
		MasteryService.AddXp(player, "Artisan", calDef.ArtisanXp)
	end
	local cat = BackpackConfig.GetWeaponEntry(weaponId)
	local label = if cat then cat.DisplayName else weaponId
	toast(player, "Mastery", string.format("Calibrated %s -> %s.", label, calDef.DisplayName))
	if syncRemote and player.Parent then
		syncRemote:FireClient(player, "CalibrateSuccess", weaponId, calDef.Id)
	end
	return true, "OK"
end

function WorkbenchService.CraftWeaponMod(player: Player, modId: string, autoInstallWeaponId: string?): (boolean, string)
	if not player.Parent or modId == "" then
		return false, "InvalidPlayer"
	end
	local modDef = WorkbenchConfig.GetWeaponMod(modId)
	if not modDef then
		return false, "UnknownMod"
	end
	if BackpackService.HasWeaponMod(player, modId) then
		toast(player, "Info", modDef.DisplayName .. " is already unlocked.")
		return false, "AlreadyOwned"
	end
	local char = player.Character
	if not char or not char.Parent then
		return false, "NoCharacter"
	end
	if not isNearAnyWorkbench(char) then
		toast(player, "Danger", "Move closer to an Artisan Workbench to craft modules.")
		return false, "TooFarFromBench"
	end
	if ZoneService.IsInSafeShelter(char) then
		BackpackService.BankUnsecuredSalvage(player, true)
	end
	if modDef.RequiredPerkId and not MasteryService.HasPerk(player, modDef.RequiredPerkId) then
		toast(player, "Danger", "Unlock the required Artisan Mastery node first (" .. modDef.RequiredPerkId .. ").")
		return false, "MasteryLocked"
	end
	local bonuses = MasteryService.GetBonuses(player)
	local scaledCosts = scaleCosts(modDef.Costs, bonuses.ForgeCostMult, 1)
	if not BackpackService.ConsumeMaterials(player, scaledCosts) then
		toast(player, "Danger", "Missing processed materials for " .. modDef.DisplayName .. ".")
		return false, "MissingMaterials"
	end
	BackpackService.UnlockWeaponMod(player, modId)
	if autoInstallWeaponId and autoInstallWeaponId ~= "" and BackpackService.HasWeaponUnlocked(player, autoInstallWeaponId) then
		BackpackService.SetWeaponMod(player, autoInstallWeaponId, modDef.Slot, modId)
	end
	MasteryService.ReportActivity(player, "Craft")
	if modDef.ArtisanXp > 0 then
		MasteryService.AddXp(player, "Artisan", modDef.ArtisanXp)
	end
	toast(player, "Mastery", "Crafted module: " .. modDef.DisplayName .. ".")
	if syncRemote and player.Parent then
		syncRemote:FireClient(player, "ModCraftSuccess", modId, autoInstallWeaponId or "")
	end
	return true, "OK"
end

function WorkbenchService.InstallWeaponMod(player: Player, weaponId: string, slot: string, modId: string?): (boolean, string)
	if not player.Parent or weaponId == "" then
		return false, "InvalidPlayer"
	end
	if slot ~= "Muzzle" and slot ~= "Optic" and slot ~= "Core" then
		return false, "InvalidSlot"
	end
	if not BackpackService.HasWeaponUnlocked(player, weaponId) then
		return false, "WeaponNotOwned"
	end
	local char = player.Character
	if not char or not char.Parent or not isNearAnyWorkbench(char) then
		toast(player, "Danger", "Move closer to an Artisan Workbench to swap modules.")
		return false, "TooFarFromBench"
	end
	if modId and modId ~= "" then
		local modDef = WorkbenchConfig.GetWeaponMod(modId)
		local wEntry = BackpackConfig.GetWeaponEntry(weaponId)
		if not modDef or not wEntry or modDef.Slot ~= slot then
			return false, "InvalidMod"
		end
		if modDef.AppliesTo == "Firearm" and wEntry.IsMelee then
			return false, "IncompatibleMod"
		end
		if modDef.AppliesTo == "Melee" and not wEntry.IsMelee then
			return false, "IncompatibleMod"
		end
		if not BackpackService.HasWeaponMod(player, modId) then
			toast(player, "Danger", "Craft " .. modDef.DisplayName .. " before installing it.")
			return false, "ModNotOwned"
		end
	end
	local ok = BackpackService.SetWeaponMod(player, weaponId, slot :: any, modId)
	if ok and syncRemote and player.Parent then
		syncRemote:FireClient(player, "ModInstallSuccess", weaponId, modId or "")
	end
	return ok, if ok then "OK" else "Failed"
end

function WorkbenchService.CraftRecipe(player: Player, recipeId: string, rawBatchQty: number?): (boolean, string)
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

	-- Enforce Artisan Mastery gating on Special Weapons & advanced Refining
	if recipe.RequiredPerkId and not MasteryService.HasPerk(player, recipe.RequiredPerkId) then
		toast(player, "Danger", "Requires Artisan Mastery node: " .. recipe.RequiredPerkId .. ".")
		return false, "MasteryLocked"
	end

	local batch = 1
	if (recipe.SupportsBatch or recipe.OutputKind == "GrantAmmo" or recipe.OutputKind == "GrantMaterial")
		and typeof(rawBatchQty) == "number" and rawBatchQty == rawBatchQty
	then
		batch = math.clamp(math.floor(rawBatchQty), 1, 5)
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
		local cap = (WorkbenchConfig.ThrowableCaps :: { [string]: number })[tKind]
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

	local bonuses = MasteryService.GetBonuses(player)
	local costMult = if recipe.Category == "special" or recipe.Category == "weapons" then bonuses.ForgeCostMult else 1.0
	local scaledCosts = scaleCosts(recipe.Costs, costMult, batch)

	-- Master Armorsmith Keystone: 25% free craft refund chance
	local freeRefund = bonuses.FreeCraftRefundChance > 0 and math.random() < bonuses.FreeCraftRefundChance
	if not freeRefund then
		if not BackpackService.ConsumeMaterials(player, scaledCosts) then
			toast(player, "Danger", "Missing required salvage or monster materials for " .. recipe.DisplayName .. ".")
			return false, "MissingMaterials"
		end
	end

	-- Deliver crafted output
	if recipe.OutputKind == "UnlockWeapon" and recipe.TargetWeaponId then
		BackpackService.UnlockWeapon(player, recipe.TargetWeaponId)
		toast(player, "Mastery", string.format("Forged %s! Permanently unlocked in your Arsenal.", recipe.DisplayName))
	elseif recipe.OutputKind == "GrantMaterial" and recipe.OutputMaterialId then
		local baseOut = (recipe.GrantCount or 1) * batch
		local doubled = bonuses.RefineDoubleChance > 0 and math.random() < bonuses.RefineDoubleChance
		local finalQty = if doubled then baseOut * 2 else baseOut
		BackpackService.AddMaterial(player, recipe.OutputMaterialId, finalQty)
		toast(
			player,
			"Safe",
			string.format("Processed +%d %s%s.", finalQty, recipe.DisplayName, if doubled then " (Catalyst Double!)" else "")
		)
	elseif recipe.OutputKind == "GrantAmmo" and recipe.AmmoType then
		local baseRounds = (recipe.AmmoAmount or 6) * batch
		local bonusRounds = math.floor(baseRounds * bonuses.AmmoYieldMult + 0.5)
		local gained = BackpackService.AddReserveAmmo(player, recipe.AmmoType, bonusRounds)
		toast(player, "Safe", string.format("Crafted +%d %s rounds into reserve pouch.", gained, recipe.AmmoType))
	elseif recipe.OutputKind == "GrantSuppressor" then
		suppressorShotsByPlayer[player] = WorkbenchConfig.SuppressorMaxShots
		syncSuppressorAttr(player)
		toast(player, "Safe", "Mounted Improvised Suppressor (12/12 quiet Pistol/SMG shots).")
	elseif recipe.OutputKind == "GrantThrowable" and recipe.ThrowableKind then
		local gained = ThrowableService.AddThrowable(player, recipe.ThrowableKind, (recipe.GrantCount or 1) * batch)
		toast(player, "Safe", string.format("Crafted +%d %s (Press [4] to throw).", gained, recipe.DisplayName))
	elseif recipe.OutputKind == "GrantMedkit" then
		MedicalService.AddItem(player, "FieldMedkit", (recipe.GrantCount or 1) * batch)
		toast(player, "Safe", string.format("Crafted +%d Field Medkit.", (recipe.GrantCount or 1) * batch))
	end

	if freeRefund then
		toast(player, "Mastery", "Master Armorsmith triggered: 100% material refund!")
	end
	MasteryService.ReportActivity(player, "Craft")
	if recipe.ArtisanXp > 0 then
		MasteryService.AddXp(player, "Artisan", recipe.ArtisanXp * batch)
	end
	if syncRemote and player.Parent then
		syncRemote:FireClient(player, "CraftSuccess", recipe.Id, recipe.DisplayName)
	end
	return true, "OK"
end

local function spawnRefineryStation(
	areaFolder: Folder,
	stationId: string,
	groundCF: CFrame,
	title: string,
	subtitle: string,
	targetTab: string,
	accentColor: Color3,
	connectRuntime: boolean
)
	local modelName = "Station_Refinery_" .. stationId
	local partName = "RefineryCore_" .. stationId
	local existingModel = areaFolder:FindFirstChild(modelName)
	if existingModel then
		local existingBox = existingModel:FindFirstChild(partName)
		if existingBox and existingBox:IsA("BasePart") then
			CollectionService:AddTag(existingBox, WorkbenchConfig.WorkbenchTag)
			local existingPrompt = existingBox:FindFirstChild("RefineryPrompt")
			if connectRuntime and existingPrompt and existingPrompt:IsA("ProximityPrompt") then
				existingPrompt.Triggered:Connect(function(player: Player)
					if not player.Parent then
						return
					end
					if player.Character and ZoneService.IsInSafeShelter(player.Character) then
						BackpackService.BankUnsecuredSalvage(player, false)
					end
					if syncRemote then
						syncRemote:FireClient(player, "OpenWorkbench", existingBox, targetTab)
					end
				end)
			end
			table.insert(benchParts, existingBox)
			return
		end
	end

	local stationModel = Instance.new("Model")
	stationModel.Name = modelName
	stationModel.Parent = areaFolder

	-- Multi-part industrial blocking silhouette (Furnace/Distillery vs Hydraulic Molding Press)
	local cubeSize = Vector3.new(4.6, 4.2, 3.8)
	local box = Instance.new("Part")
	box.Name = partName
	box.Size = cubeSize
	box.CFrame = groundCF * CFrame.new(0, cubeSize.Y * 0.5, 0)
	box.Color = Color3.fromRGB(30, 36, 44)
	box.Material = Enum.Material.Metal
	box.Transparency = if targetTab == "mold" then 0.92 else 0
	box.Anchored = true
	box.CanCollide = true
	box.CanQuery = true
	box.CanTouch = false
	box:SetAttribute(ATTR.IsArtisanWorkbench, true)
	box:SetAttribute("RefineryStationId", stationId)
	box.Parent = stationModel
	CollectionService:AddTag(box, WorkbenchConfig.WorkbenchTag)

	local function addBlockPart(name: string, sz: Vector3, relCF: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?, trans: number?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = sz
		p.CFrame = groundCF * relCF
		p.Color = col
		p.Material = mat
		if shape then
			p.Shape = shape
		end
		if trans then
			p.Transparency = trans
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Parent = stationModel
		return p
	end

	local steelCol = Color3.fromRGB(58, 66, 78)
	local darkCol = Color3.fromRGB(26, 30, 38)
	if targetTab == "mold" then
		-- Hydraulic Molding Press blocking: base bed, twin vertical pillars, top press head, piston, glowing mold die
		addBlockPart("PressBase", Vector3.new(4.6, 1.3, 3.6), CFrame.new(0, 0.65, 0), darkCol, Enum.Material.Metal)
		addBlockPart("PillarL", Vector3.new(0.55, 4.4, 0.55), CFrame.new(-1.8, 2.8, 0), steelCol, Enum.Material.Metal)
		addBlockPart("PillarR", Vector3.new(0.55, 4.4, 0.55), CFrame.new(1.8, 2.8, 0), steelCol, Enum.Material.Metal)
		addBlockPart("PressCrown", Vector3.new(4.8, 0.9, 2.4), CFrame.new(0, 5.1, 0), darkCol, Enum.Material.Metal)
		addBlockPart("HydraulicRam", Vector3.new(1.4, 0.85, 0.85), CFrame.new(0, 4.0, 0) * CFrame.Angles(0, 0, math.rad(90)), steelCol, Enum.Material.Metal, Enum.PartType.Cylinder)
		addBlockPart("UpperDiePlate", Vector3.new(2.4, 0.45, 2.0), CFrame.new(0, 3.15, 0), steelCol, Enum.Material.Metal)
		addBlockPart("GlowingMoldSlot", Vector3.new(2.1, 0.28, 1.7), CFrame.new(0, 1.44, 0), accentColor, Enum.Material.Neon)
	else
		-- Smelter & Distillery blocking: furnace hearth window, chimney stack, side glass distiller tank
		addBlockPart("FurnaceHearth", Vector3.new(2.4, 1.4, 0.25), CFrame.new(0, 1.8, -1.92), accentColor, Enum.Material.Neon)
		addBlockPart("ChimneyStack", Vector3.new(3.0, 1.15, 1.15), CFrame.new(-1.1, 5.4, 0.4) * CFrame.Angles(0, 0, math.rad(90)), steelCol, Enum.Material.Metal, Enum.PartType.Cylinder)
		addBlockPart("DistillerTank", Vector3.new(2.6, 1.25, 1.25), CFrame.new(2.9, 2.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(160, 230, 240), Enum.Material.Glass, Enum.PartType.Cylinder, 0.45)
		addBlockPart("DistillerLiquid", Vector3.new(1.7, 1.0, 1.0), CFrame.new(2.9, 1.65, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(172, 238, 62), Enum.Material.Neon, Enum.PartType.Cylinder, 0.15)
		addBlockPart("DistillerPipe", Vector3.new(1.2, 0.24, 0.24), CFrame.new(2.2, 3.2, 0), steelCol, Enum.Material.Metal, Enum.PartType.Cylinder)
	end

	local lamp = Instance.new("PointLight")
	lamp.Color = accentColor
	lamp.Brightness = 1.9
	lamp.Range = 20.0
	lamp.Parent = box

	createBenchSign(box, title, subtitle)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RefineryPrompt"
	prompt.ObjectText = title
	prompt.ActionText = subtitle
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.0
	prompt.MaxActivationDistance = 11.5
	prompt.RequiresLineOfSight = false
	prompt.Parent = box

	if connectRuntime then
		prompt.Triggered:Connect(function(player: Player)
			if not player.Parent then
				return
			end
			if player.Character and ZoneService.IsInSafeShelter(player.Character) then
				BackpackService.BankUnsecuredSalvage(player, false)
			end
			if syncRemote then
				syncRemote:FireClient(player, "OpenWorkbench", box, targetTab)
			end
		end)
	end

	table.insert(benchParts, box)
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
	local refZ = ssZ + 9.0
	local refY = sampleGroundY(ssX, refZ, if hasJakarta then ssAnchor.Y else 0.0)
	spawnRefineryStation(
		shelterFolder,
		"SmelterSafeShelter",
		CFrame.new(ssX, refY, refZ) * CFrame.Angles(0, math.rad(90), 0),
		"SMELTER & DISTILLERY",
		"Stage 1: Smelt & Distill Raw Drops",
		"smelt",
		Color3.fromRGB(246, 116, 32),
		connectRuntime
	)
	local moldZ = ssZ + 16.5
	local moldY = sampleGroundY(ssX, moldZ, if hasJakarta then ssAnchor.Y else 0.0)
	spawnRefineryStation(
		shelterFolder,
		"MoldingSafeShelter",
		CFrame.new(ssX, moldY, moldZ) * CFrame.Angles(0, math.rad(90), 0),
		"MOLDING PRESS",
		"Stage 2: Cast Weapon & Core Molds",
		"mold",
		Color3.fromRGB(86, 212, 255),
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

	actRem.OnServerEvent:Connect(function(player: Player, rawAction: unknown, arg1: unknown, arg2: unknown, arg3: unknown)
		local now = os.clock()
		if rawAction == "Craft" and typeof(arg1) == "string" then
			if (now - (lastCraftAt[player] or 0.0)) < 0.20 then
				return
			end
			lastCraftAt[player] = now
			WorkbenchService.CraftRecipe(player, arg1, if typeof(arg2) == "number" then arg2 else 1)
		elseif rawAction == "UpgradeWeapon" and typeof(arg1) == "string" then
			if (now - (lastCraftAt[player] or 0.0)) < 0.20 then
				return
			end
			lastCraftAt[player] = now
			WorkbenchService.UpgradeWeapon(player, arg1)
		elseif rawAction == "CalibrateWeapon" and typeof(arg1) == "string" and typeof(arg2) == "string" then
			if (now - (lastCraftAt[player] or 0.0)) < 0.20 then
				return
			end
			lastCraftAt[player] = now
			WorkbenchService.CalibrateWeapon(player, arg1, arg2)
		elseif rawAction == "CraftWeaponMod" and typeof(arg1) == "string" then
			if (now - (lastCraftAt[player] or 0.0)) < 0.20 then
				return
			end
			lastCraftAt[player] = now
			WorkbenchService.CraftWeaponMod(player, arg1, if typeof(arg2) == "string" then arg2 else nil)
		elseif rawAction == "InstallWeaponMod" and typeof(arg1) == "string" and typeof(arg2) == "string" then
			if (now - (lastCraftAt[player] or 0.0)) < 0.12 then
				return
			end
			lastCraftAt[player] = now
			WorkbenchService.InstallWeaponMod(player, arg1, arg2, if typeof(arg3) == "string" then arg3 else nil)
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
