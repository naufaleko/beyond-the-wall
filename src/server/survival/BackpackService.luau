--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local ServerRoot = script.Parent.Parent
local PistolService = require(ServerRoot:WaitForChild("PistolService"))
local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MeleeService = require(script.Parent:WaitForChild("MeleeService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type ArmorSlotId = SurvivalTypes.ArmorSlotId
type BackpackSnapshot = SurvivalTypes.BackpackSnapshot
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type WeaponModSlot = SurvivalTypes.WeaponModSlot
type WeaponModLoadout = SurvivalTypes.WeaponModLoadout
type WeaponCalibrationId = SurvivalTypes.WeaponCalibrationId

type PlayerBackpackState = {
	HotbarWeapons: { string },
	ReserveWeapons: { string },
	OwnedWeapons: { [string]: boolean },
	AmmoReserve: { [string]: number },
	SavedAmmoByWeapon: { [string]: number },
	MonsterLoot: { [string]: number },
	UnsecuredLoot: { [string]: number },
	EquippedArmor: { [ArmorSlotId]: string },
	OwnedArmor: { [string]: boolean },
	WeaponUpgrades: { [string]: number },
	WeaponCalibrations: { [string]: WeaponCalibrationId },
	OwnedWeaponMods: { [string]: boolean },
	WeaponMods: { [string]: WeaponModLoadout },
}

local BackpackService = {}

local ATTR = SurvivalTypes.Attributes
local SLOT_ATTR = "HotbarSlotIndex"

local profiles: { [Player]: PlayerBackpackState } = {}
local watchedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local remotes: SurvivalRemoteBundle? = nil
local started = false

local function toast(player: Player, category: string, message: string)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local MAX_SAVED_RESERVE_AMMO = 9999

local function createDefaultState(): PlayerBackpackState
	local hotbar: { string } = {}
	local ownedWeapons: { [string]: boolean } = {}
	local savedAmmo: { [string]: number } = {}
	for i, wId in BackpackConfig.DefaultHotbar do
		hotbar[i] = wId
		ownedWeapons[wId] = true
		local cat = BackpackConfig.GetWeaponEntry(wId)
		if cat and not cat.IsMelee then
			local st = WeaponConfig.GetPreset(wId)
			savedAmmo[wId] = st.MagSize
		end
	end
	local reserve: { string } = {}
	for i, wId in BackpackConfig.DefaultReserveWeapons do
		reserve[i] = wId
		ownedWeapons[wId] = true
		local cat = BackpackConfig.GetWeaponEntry(wId)
		if cat and not cat.IsMelee then
			local st = WeaponConfig.GetPreset(wId)
			savedAmmo[wId] = st.MagSize
		end
	end
	for wId, cat in BackpackConfig.Weapons do
		if cat.StarterOwned then
			ownedWeapons[wId] = true
		end
	end
	local ammoReserve: { [string]: number } = {}
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		local starterAmt = (BackpackConfig.StarterAmmoReserve :: { [string]: number })[ammoType] or 0
		ammoReserve[ammoType] = math.clamp(starterAmt, 0, BackpackConfig.GetAmmoCap(ammoType))
	end
	local eqArmor: { [ArmorSlotId]: string } = {
		Head = BackpackConfig.DefaultEquippedArmor.Head,
		Chest = BackpackConfig.DefaultEquippedArmor.Chest,
		Arms = BackpackConfig.DefaultEquippedArmor.Arms,
		Legs = BackpackConfig.DefaultEquippedArmor.Legs,
	}
	local owned: { [string]: boolean } = {}
	for armorId, def in BackpackConfig.ArmorItems do
		if def.StarterOwned then
			owned[armorId] = true
		end
	end
	return {
		HotbarWeapons = hotbar,
		ReserveWeapons = reserve,
		OwnedWeapons = ownedWeapons,
		AmmoReserve = ammoReserve,
		SavedAmmoByWeapon = savedAmmo,
		MonsterLoot = {},
		UnsecuredLoot = {},
		EquippedArmor = eqArmor,
		OwnedArmor = owned,
		WeaponUpgrades = {},
		WeaponCalibrations = {},
		OwnedWeaponMods = {},
		WeaponMods = {},
	}
end

local function countUnsecuredTotal(state: PlayerBackpackState): number
	local total = 0
	for _, qty in state.UnsecuredLoot do
		if qty > 0 then
			total += qty
		end
	end
	return total
end

local function getBagCapacity(player: Player): number
	return BackpackConfig.BagSlots + MasteryService.GetBonuses(player).UnsecuredBagBonus
end

local function countUsedSlots(player: Player, state: PlayerBackpackState): number
	return #BackpackConfig.BuildBagStacks(state.ReserveWeapons, state.UnsecuredLoot, function(attribute: string): number
		local value = player:GetAttribute(attribute)
		return if typeof(value) == "number" then value else 0
	end)
end

-- Room for one material: space left in its last stack, plus every free slot
local function getFieldRoom(player: Player, state: PlayerBackpackState, materialId: string): number
	local stackSize = BackpackConfig.MaterialStackSize
	local freeSlots = math.max(0, getBagCapacity(player) - countUsedSlots(player, state))
	local inLastStack = (state.UnsecuredLoot[materialId] or 0) % stackSize
	return freeSlots * stackSize + (if inLastStack > 0 then stackSize - inLastStack else 0)
end

local function syncUnsecuredAttributes(player: Player, state: PlayerBackpackState)
	if not player.Parent then
		return
	end
	local count = countUnsecuredTotal(state)
	if player:GetAttribute(ATTR.UnsecuredSalvageCount) ~= count then
		player:SetAttribute(ATTR.UnsecuredSalvageCount, count)
	end
	local usedSlots = countUsedSlots(player, state)
	player:SetAttribute(BackpackConfig.BagUsedAttribute, usedSlots)
	player:SetAttribute(BackpackConfig.BagCapacityAttribute, getBagCapacity(player))
	local isLoud = usedSlots >= BackpackConfig.LoudBagSlots
	local char = player.Character
	if char and char.Parent then
		local isSprinting = char:GetAttribute(ATTR.IsSprinting) == true
		local inShelter = ZoneService.IsInSafeShelter(char)
		local clank = (not inShelter) and isSprinting and isLoud
		if char:GetAttribute(ATTR.SprintGearClank) ~= clank then
			char:SetAttribute(ATTR.SprintGearClank, clank)
		end

		local pack = char:FindFirstChild("ShdTacticalBackpackProp")
		if pack and pack:IsA("Model") then
			local satchelBag = pack:FindFirstChild("ExpeditionSatchelBag")
			local satchelTag = pack:FindFirstChild("ExpeditionSatchelBeacon")
			local hasLoot = count > 0
			local heavyLoot = hasLoot and isLoud
			if satchelBag and satchelBag:IsA("BasePart") then
				satchelBag.Transparency = if hasLoot then 0 else 1
				satchelBag.Color = if heavyLoot then Color3.fromRGB(168, 108, 44) else Color3.fromRGB(78, 86, 68)
			end
			if satchelTag and satchelTag:IsA("BasePart") then
				satchelTag.Transparency = if heavyLoot then 0 else (if hasLoot then 0.35 else 1)
				satchelTag.Color = if heavyLoot then Color3.fromRGB(255, 138, 28) else Color3.fromRGB(110, 185, 120)
			end
		end
	end
end

local function syncReserveAmmoAttributes(player: Player, state: PlayerBackpackState)
	if not player.Parent then
		return
	end
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		local attrName = BackpackConfig.GetReserveAttrName(ammoType)
		local val = math.max(0, math.floor(state.AmmoReserve[ammoType] or 0))
		if player:GetAttribute(attrName) ~= val then
			player:SetAttribute(attrName, val)
		end
	end
end

local function getState(player: Player): PlayerBackpackState
	local existing = profiles[player]
	if existing then
		return existing
	end
	local fresh = createDefaultState()
	profiles[player] = fresh
	player:SetAttribute("BackpackManagedLoadout", true)
	syncReserveAmmoAttributes(player, fresh)
	syncUnsecuredAttributes(player, fresh)
	return fresh
end

local function isFiniteNumber(v: unknown): boolean
	return typeof(v) == "number" and v == v and math.abs(v) < math.huge
end

local syncPlayer: (player: Player) -> ()

local function findSpecialToolTemplate(weaponId: string): Tool?
	local starterPack = game:GetService("StarterPack")
	for _, child in starterPack:GetChildren() do
		if child:IsA("Tool") and (child:GetAttribute("WeaponId") == weaponId or child.Name == weaponId) then
			return child
		end
	end
	local templates = ReplicatedStorage:FindFirstChild("WeaponTemplates")
	if templates then
		for _, child in templates:GetChildren() do
			if child:IsA("Tool") and (child:GetAttribute("WeaponId") == weaponId or child.Name == weaponId) then
				return child
			end
		end
	end
	return nil
end

local function buildToolForWeapon(weaponId: string, savedAmmo: number?): Tool
	local specialTemplate = findSpecialToolTemplate(weaponId)
	if specialTemplate then
		return specialTemplate:Clone()
	end
	local entry = BackpackConfig.GetWeaponEntry(weaponId)
	local meleePresets = MeleeConfig.Presets :: { [string]: MeleeConfig.MeleeWeaponStats }
	local tool: Tool
	if (entry and entry.IsMelee) or meleePresets[weaponId] ~= nil then
		tool = MeleeService.BuildMeleeTool(weaponId)
	else
		tool = PistolService.BuildWeaponTool(weaponId)
		if typeof(savedAmmo) == "number" then
			local stats = WeaponConfig.GetPreset(weaponId)
			tool:SetAttribute(ATTR.AmmoInMag, math.clamp(math.floor(savedAmmo), 0, stats.MagSize))
		end
	end
	return tool
end

local function findLiveToolInContainer(container: Instance, weaponId: string): Tool?
	local direct = container:FindFirstChild(weaponId)
	if direct and direct:IsA("Tool") then
		return direct
	end
	for _, child in container:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("WeaponId") == weaponId then
			return child
		end
	end
	return nil
end

local function findLiveTool(player: Player, weaponId: string): Tool?
	local char = player.Character
	if char then
		local inChar = findLiveToolInContainer(char, weaponId)
		if inChar then
			return inChar
		end
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		local inBp = findLiveToolInContainer(bp, weaponId)
		if inBp then
			return inBp
		end
	end
	return nil
end

local function ensureShdBackpackPropOnCharacter(char: Model)
	if char:FindFirstChild("ShdTacticalBackpackProp") then
		return
	end
	local torso = char:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	for _, child in char:GetChildren() do
		if child:IsA("Accessory") and child:FindFirstChild("BodyBackAttachment", true) ~= nil then
			return
		end
	end

	local packModel = Instance.new("Model")
	packModel.Name = "ShdTacticalBackpackProp"

	local function makePackPart(name: string, size: Vector3, color: Color3, mat: Enum.Material, relCF: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = true
		p.Massless = true
		p.RootPriority = -127
		p.CFrame = torso.CFrame * relCF
		p.Parent = packModel
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = p
		w.Parent = p
		return p
	end

	makePackPart("MainPackBody", Vector3.new(1.22, 1.48, 0.52), Color3.fromRGB(28, 32, 38), Enum.Material.Fabric, CFrame.new(0, -0.02, 0.74))
	makePackPart("LowerUtilityPouch", Vector3.new(1.06, 0.56, 0.22), Color3.fromRGB(20, 24, 30), Enum.Material.Fabric, CFrame.new(0, -0.34, 1.06))
	makePackPart("TopHardShell", Vector3.new(1.12, 0.40, 0.46), Color3.fromRGB(42, 48, 56), Enum.Material.Metal, CFrame.new(0, 0.50, 0.76))
	makePackPart("SlingStrap", Vector3.new(0.22, 1.62, 0.10), Color3.fromRGB(24, 27, 32), Enum.Material.Fabric, CFrame.new(0.32, 0.08, 0.48) * CFrame.Angles(0, 0, math.rad(22)))
	makePackPart("ShdPackRing", Vector3.new(0.20, 0.20, 0.05), Color3.fromRGB(255, 112, 12), Enum.Material.Neon, CFrame.new(0.34, 0.44, 1.01))
	local satchel = makePackPart("ExpeditionSatchelBag", Vector3.new(1.18, 0.62, 0.56), Color3.fromRGB(78, 86, 68), Enum.Material.Fabric, CFrame.new(0, -0.78, 0.82))
	satchel.Transparency = 1
	local satchelBeacon = makePackPart("ExpeditionSatchelBeacon", Vector3.new(0.28, 0.14, 0.06), Color3.fromRGB(110, 185, 120), Enum.Material.Neon, CFrame.new(-0.32, -0.78, 1.11))
	satchelBeacon.Transparency = 1

	packModel.Parent = char
end

local function applyArmorAttributesToCharacter(player: Player)
	local char = player.Character
	if not char or not char.Parent then
		return
	end
	ensureShdBackpackPropOnCharacter(char)
	local state = getState(player)
	local armorMult = MasteryService.GetBonuses(player).ArmorEfficiencyMult

	local function resolveMit(slot: ArmorSlotId): number
		local id = state.EquippedArmor[slot]
		local def = if id then BackpackConfig.GetArmorDef(id) else nil
		local raw = if def then def.MitigationPct * armorMult else 0
		return math.clamp(math.floor(raw + 0.5), 0, 60)
	end

	local headPct = resolveMit("Head")
	local chestPct = resolveMit("Chest")
	local armsPct = resolveMit("Arms")
	local legsPct = resolveMit("Legs")
	local totalPct = headPct + chestPct + armsPct + legsPct

	char:SetAttribute(ATTR.ArmorMitigationHead, headPct)
	char:SetAttribute(ATTR.ArmorMitigationChest, chestPct)
	char:SetAttribute(ATTR.ArmorMitigationArms, armsPct)
	char:SetAttribute(ATTR.ArmorMitigationLegs, legsPct)
	char:SetAttribute(ATTR.ArmorTotalPct, totalPct)
end

function BackpackService.RefreshCharacterArmor(player: Player)
	if player.Parent then
		applyArmorAttributesToCharacter(player)
	end
end

local function bindToolAmmoPersistence(state: PlayerBackpackState, tool: Tool)
	if watchedTools[tool] or not WeaponConfig.IsBallisticGun(tool) then
		return
	end
	watchedTools[tool] = true
	local wId = tool.Name
	local cur = tool:GetAttribute(ATTR.AmmoInMag)
	if typeof(cur) == "number" and cur == cur then
		state.SavedAmmoByWeapon[wId] = math.max(0, math.floor(cur))
	end
	tool:GetAttributeChangedSignal(ATTR.AmmoInMag):Connect(function()
		local raw = tool:GetAttribute(ATTR.AmmoInMag)
		if typeof(raw) == "number" and raw == raw then
			state.SavedAmmoByWeapon[wId] = math.max(0, math.floor(raw))
		end
	end)
end

local function ensureHotbarToolsOnPlayer(player: Player)
	if not player.Parent then
		return
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	if not bp or not char then
		return
	end

	local state = getState(player)
	local activeSet: { [string]: number } = {}
	for slotIdx, wId in state.HotbarWeapons do
		activeSet[wId] = slotIdx
	end

	-- Remove any stray weapon tools that belong to Reserve so active Backpack stays strictly <= MaxHotbarSlots (3)
	-- Special melee weapons placed directly in StarterPack remain intact for testing unless explicitly moved.
	local function pruneContainer(container: Instance)
		for _, child in container:GetChildren() do
			if child:IsA("Tool") then
				local rawWId = child:GetAttribute("WeaponId")
				local wKey = if typeof(rawWId) == "string" and rawWId ~= "" then rawWId else child.Name
				if BackpackConfig.GetWeaponEntry(wKey) ~= nil then
					local slotIdx = activeSet[wKey]
					if not slotIdx then
						local ammo = child:GetAttribute(ATTR.AmmoInMag)
						if typeof(ammo) == "number" then
							state.SavedAmmoByWeapon[wKey] = ammo
						end
						child:Destroy()
					else
						child:SetAttribute(SLOT_ATTR, slotIdx)
						bindToolAmmoPersistence(state, child)
					end
				end
			end
		end
	end

	pruneContainer(char)
	pruneContainer(bp)

	for slotIdx, wId in state.HotbarWeapons do
		local tier = math.clamp(math.floor(state.WeaponUpgrades[wId] or 0), 0, WorkbenchConfig.MaxWeaponUpgradeTier)
		local calId = state.WeaponCalibrations[wId] or "Standard"
		local mods = state.WeaponMods[wId]
		local existing = findLiveTool(player, wId)
		if existing then
			existing:SetAttribute(SLOT_ATTR, slotIdx)
			existing:SetAttribute("WeaponUpgradeTier", tier)
			existing:SetAttribute("WeaponCalibration", calId)
			existing:SetAttribute("WeaponMod_Muzzle", if mods and mods.Muzzle then mods.Muzzle else "")
			existing:SetAttribute("WeaponMod_Optic", if mods and mods.Optic then mods.Optic else "")
			existing:SetAttribute("WeaponMod_Core", if mods and mods.Core then mods.Core else "")
			bindToolAmmoPersistence(state, existing)
		else
			local created = buildToolForWeapon(wId, state.SavedAmmoByWeapon[wId])
			created:SetAttribute(SLOT_ATTR, slotIdx)
			created:SetAttribute("WeaponUpgradeTier", tier)
			created:SetAttribute("WeaponCalibration", calId)
			created:SetAttribute("WeaponMod_Muzzle", if mods and mods.Muzzle then mods.Muzzle else "")
			created:SetAttribute("WeaponMod_Optic", if mods and mods.Optic then mods.Optic else "")
			created:SetAttribute("WeaponMod_Core", if mods and mods.Core then mods.Core else "")
			bindToolAmmoPersistence(state, created)
			created.Parent = bp
		end
	end
end

function BackpackService.HasWeaponMod(player: Player, modId: string): boolean
	if not player.Parent or modId == "" then
		return false
	end
	return getState(player).OwnedWeaponMods[modId] == true
end

function BackpackService.UnlockWeaponMod(player: Player, modId: string): boolean
	if not player.Parent or WorkbenchConfig.GetWeaponMod(modId) == nil then
		return false
	end
	local state = getState(player)
	state.OwnedWeaponMods[modId] = true
	syncPlayer(player)
	return true
end

function BackpackService.GetWeaponMods(player: Player, weaponId: string): WeaponModLoadout
	if not player.Parent or weaponId == "" then
		return {}
	end
	local mods = getState(player).WeaponMods[weaponId]
	if not mods then
		return {}
	end
	return {
		Muzzle = mods.Muzzle,
		Optic = mods.Optic,
		Core = mods.Core,
	}
end

function BackpackService.SetWeaponMod(player: Player, weaponId: string, slot: WeaponModSlot, modId: string?): boolean
	if not player.Parent or BackpackConfig.GetWeaponEntry(weaponId) == nil then
		return false
	end
	if slot ~= "Muzzle" and slot ~= "Optic" and slot ~= "Core" then
		return false
	end
	local state = getState(player)
	if modId ~= nil and modId ~= "" then
		local modDef = WorkbenchConfig.GetWeaponMod(modId)
		if not modDef or modDef.Slot ~= slot or not state.OwnedWeaponMods[modId] then
			return false
		end
	end
	local entry = state.WeaponMods[weaponId]
	if not entry then
		entry = {}
		state.WeaponMods[weaponId] = entry
	end
	local cleanId: string? = if modId and modId ~= "" then modId else nil
	if slot == "Muzzle" then
		entry.Muzzle = cleanId
	elseif slot == "Optic" then
		entry.Optic = cleanId
	else
		entry.Core = cleanId
	end
	local live = findLiveTool(player, weaponId)
	if live then
		live:SetAttribute("WeaponMod_" .. slot, cleanId or "")
	end
	syncPlayer(player)
	return true
end

function BackpackService.GetWeaponUpgradeTier(player: Player, weaponId: string): number
	if not player.Parent or weaponId == "" then
		return 0
	end
	local state = getState(player)
	return math.clamp(math.floor(state.WeaponUpgrades[weaponId] or 0), 0, WorkbenchConfig.MaxWeaponUpgradeTier)
end

function BackpackService.SetWeaponUpgradeTier(player: Player, weaponId: string, tier: number): boolean
	if not player.Parent or BackpackConfig.GetWeaponEntry(weaponId) == nil then
		return false
	end
	local state = getState(player)
	local clamped = math.clamp(math.floor(tier), 0, WorkbenchConfig.MaxWeaponUpgradeTier)
	state.WeaponUpgrades[weaponId] = clamped
	local live = findLiveTool(player, weaponId)
	if live then
		live:SetAttribute("WeaponUpgradeTier", clamped)
	end
	syncPlayer(player)
	return true
end

function BackpackService.GetWeaponCalibration(player: Player, weaponId: string): WeaponCalibrationId
	if not player.Parent or weaponId == "" then
		return "Standard"
	end
	local state = getState(player)
	local cal = state.WeaponCalibrations[weaponId]
	if cal and WorkbenchConfig.IsValidCalibration(cal) then
		return cal
	end
	return "Standard"
end

function BackpackService.SetWeaponCalibration(player: Player, weaponId: string, calId: WeaponCalibrationId): boolean
	if not player.Parent or BackpackConfig.GetWeaponEntry(weaponId) == nil then
		return false
	end
	if not WorkbenchConfig.IsValidCalibration(calId) then
		return false
	end
	local state = getState(player)
	if calId == "Standard" then
		state.WeaponCalibrations[weaponId] = nil
	else
		state.WeaponCalibrations[weaponId] = calId
	end
	local live = findLiveTool(player, weaponId)
	if live then
		live:SetAttribute("WeaponCalibration", calId)
	end
	syncPlayer(player)
	return true
end

function BackpackService.GetSnapshot(player: Player): BackpackSnapshot
	local state = getState(player)
	local modsCopy: { [string]: WeaponModLoadout } = {}
	for wId, m in state.WeaponMods do
		modsCopy[wId] = { Muzzle = m.Muzzle, Optic = m.Optic, Core = m.Core }
	end
	return {
		HotbarWeapons = table.clone(state.HotbarWeapons),
		ReserveWeapons = table.clone(state.ReserveWeapons),
		AmmoReserve = table.clone(state.AmmoReserve),
		OwnedWeapons = table.clone(state.OwnedWeapons),
		MonsterLoot = table.clone(state.MonsterLoot),
		UnsecuredLoot = table.clone(state.UnsecuredLoot),
		EquippedArmor = table.clone(state.EquippedArmor),
		OwnedArmor = table.clone(state.OwnedArmor),
		WeaponUpgrades = table.clone(state.WeaponUpgrades),
		WeaponCalibrations = table.clone(state.WeaponCalibrations),
		OwnedWeaponMods = table.clone(state.OwnedWeaponMods),
		WeaponMods = modsCopy,
	}
end

function syncPlayer(player: Player)
	local state = getState(player)
	syncReserveAmmoAttributes(player, state)
	applyArmorAttributesToCharacter(player)
	syncUnsecuredAttributes(player, state)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.BackpackSync:FireClient(player, BackpackService.GetSnapshot(player))
	end
end

function BackpackService.GetReserveAmmo(player: Player, ammoType: string): number
	if not player.Parent or ammoType == "" then
		return 0
	end
	local state = getState(player)
	return math.max(0, math.floor(state.AmmoReserve[ammoType] or 0))
end

function BackpackService.ConsumeReserveAmmo(player: Player, ammoType: string, requested: number): number
	if not player.Parent or ammoType == "" or requested <= 0 then
		return 0
	end
	if player:GetAttribute("DevInfiniteAmmo") == true then
		return math.max(0, math.floor(requested))
	end
	local state = getState(player)
	local cur = math.max(0, math.floor(state.AmmoReserve[ammoType] or 0))
	local take = math.min(cur, math.max(0, math.floor(requested)))
	if take <= 0 then
		return 0
	end
	state.AmmoReserve[ammoType] = cur - take
	syncReserveAmmoAttributes(player, state)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.BackpackSync:FireClient(player, BackpackService.GetSnapshot(player))
	end
	return take
end

function BackpackService.AddReserveAmmo(player: Player, ammoType: string, amount: number, ignoreCap: boolean?): number
	if not player.Parent or ammoType == "" or amount <= 0 then
		return 0
	end
	local cap = BackpackConfig.GetAmmoCap(ammoType)
	local state = getState(player)
	local cur = math.max(0, math.floor(state.AmmoReserve[ammoType] or 0))
	local nextVal = if ignoreCap then (cur + math.floor(amount)) else math.clamp(cur + math.floor(amount), 0, cap)
	local gained = nextVal - cur
	if gained <= 0 then
		return 0
	end
	state.AmmoReserve[ammoType] = nextVal
	syncReserveAmmoAttributes(player, state)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.BackpackSync:FireClient(player, BackpackService.GetSnapshot(player))
	end
	return gained
end

function BackpackService.StealReserveAmmoFraction(robber: Player, victim: Player, fraction: number): (number, string)
	if not robber.Parent or not victim.Parent or robber == victim then
		return 0, ""
	end
	local vState = getState(victim)
	local bestType = ""
	local bestAmt = 0
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		local amt = math.max(0, math.floor(vState.AmmoReserve[ammoType] or 0))
		if amt > bestAmt then
			bestAmt = amt
			bestType = ammoType
		end
	end
	if bestAmt <= 0 or bestType == "" then
		return 0, ""
	end
	local req = math.max(1, math.floor(bestAmt * math.clamp(fraction, 0.1, 1.0) + 0.5))
	local rCap = BackpackConfig.GetAmmoCap(bestType)
	local rHave = BackpackService.GetReserveAmmo(robber, bestType)
	local room = math.max(0, rCap - rHave)
	local transfer = math.min(req, bestAmt, room)
	if transfer <= 0 then
		return 0, ""
	end
	BackpackService.ConsumeReserveAmmo(victim, bestType, transfer)
	BackpackService.AddReserveAmmo(robber, bestType, transfer)
	return transfer, bestType
end

function BackpackService.CountTotalPlayerRounds(player: Player): number
	if not player.Parent then
		return 0
	end
	local state = getState(player)
	local total = 0
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		total += math.max(0, math.floor(state.AmmoReserve[ammoType] or 0))
	end
	local countedWeapons: { [string]: boolean } = {}
	for _, wId in state.HotbarWeapons do
		countedWeapons[wId] = true
		local cat = BackpackConfig.GetWeaponEntry(wId)
		if cat and not cat.IsMelee then
			local live = findLiveTool(player, wId)
			if live then
				local raw = live:GetAttribute(ATTR.AmmoInMag)
				total += if typeof(raw) == "number" and raw == raw then math.max(0, math.floor(raw)) else 0
			else
				total += math.max(0, math.floor(state.SavedAmmoByWeapon[wId] or 0))
			end
		end
	end
	for _, wId in state.ReserveWeapons do
		if not countedWeapons[wId] then
			countedWeapons[wId] = true
			local cat = BackpackConfig.GetWeaponEntry(wId)
			if cat and not cat.IsMelee then
				total += math.max(0, math.floor(state.SavedAmmoByWeapon[wId] or 0))
			end
		end
	end
	return total
end

-- Anti-softlock ration: grants 6 Light rounds inside Safe Shelter strictly when total mag + reserve ammo == 0
function BackpackService.TryShelterEmergencyAmmoTopUp(player: Player): number
	if not player.Parent then
		return 0
	end
	local char = player.Character
	if not char or not ZoneService.IsInSafeShelter(char) then
		return 0
	end
	if BackpackService.CountTotalPlayerRounds(player) > 0 then
		return 0
	end
	local ration = BackpackConfig.ShelterEmergencyLightAmmo
	local gained = BackpackService.AddReserveAmmo(player, "Light", ration)
	if gained > 0 then
		toast(player, "Safe", string.format("Emergency ration: +%d Light rounds issued (0 ammo remaining).", gained))
	end
	return gained
end

function BackpackService.UnlockWeapon(player: Player, weaponId: string): boolean
	if not player.Parent then
		return false
	end
	local cat = BackpackConfig.GetWeaponEntry(weaponId)
	if not cat then
		return false
	end
	local state = getState(player)
	if state.OwnedWeapons[weaponId] then
		return false
	end
	state.OwnedWeapons[weaponId] = true
	if not cat.IsMelee then
		local st = WeaponConfig.GetPreset(weaponId)
		state.SavedAmmoByWeapon[weaponId] = st.MagSize
	end
	if #state.HotbarWeapons < BackpackConfig.MaxHotbarSlots then
		table.insert(state.HotbarWeapons, weaponId)
	elseif not table.find(state.ReserveWeapons, weaponId) then
		table.insert(state.ReserveWeapons, weaponId)
	end
	ensureHotbarToolsOnPlayer(player)
	syncPlayer(player)
	return true
end

function BackpackService.AddSecuredMaterial(player: Player, materialId: string, count: number): number
	if not player.Parent or count <= 0 then
		return 0
	end
	if not BackpackConfig.GetMaterialDef(materialId) then
		return 0
	end
	local state = getState(player)
	local addCount = math.max(1, math.floor(count))
	local cur = state.MonsterLoot[materialId] or 0
	local nextVal = math.clamp(cur + addCount, 0, 999)
	local gained = nextVal - cur
	if gained > 0 then
		state.MonsterLoot[materialId] = nextVal
		syncPlayer(player)
	end
	return gained
end

-- Callers check this before destroying a pickup, so loot is never lost to a full bag
function BackpackService.GetMaterialRoom(player: Player, materialId: string): number
	if not player.Parent or not BackpackConfig.GetMaterialDef(materialId) then
		return 0
	end
	local state = getState(player)
	local char = player.Character
	if char and ZoneService.IsInSafeShelter(char) then
		return math.max(0, 999 - (state.MonsterLoot[materialId] or 0))
	end
	return getFieldRoom(player, state, materialId)
end

function BackpackService.AddUnsecuredMaterial(player: Player, materialId: string, count: number): number
	if not player.Parent or count <= 0 then
		return 0
	end
	local matDef = BackpackConfig.GetMaterialDef(materialId)
	if not matDef then
		return 0
	end
	local state = getState(player)
	local capacity = getBagCapacity(player)
	local usedBefore = countUsedSlots(player, state)
	local room = getFieldRoom(player, state, materialId)
	if room <= 0 then
		toast(player, "Danger", string.format("Bag full (%d/%d slots). Drop an item or return to Safe Shelter.", usedBefore, capacity))
		return 0
	end
	local addCount = math.min(room, math.max(1, math.floor(count)))
	state.UnsecuredLoot[materialId] = (state.UnsecuredLoot[materialId] or 0) + addCount
	local usedAfter = countUsedSlots(player, state)
	if usedAfter >= BackpackConfig.LoudBagSlots and usedBefore < BackpackConfig.LoudBagSlots then
		toast(player, "Danger", string.format("Heavy bag (%d/%d slots). Monsters now hear you sprint.", usedAfter, capacity))
	end
	syncPlayer(player)
	return addCount
end

function BackpackService.AddMaterial(player: Player, materialId: string, count: number)
	if not player.Parent or count <= 0 then
		return
	end
	local char = player.Character
	if char and ZoneService.IsInSafeShelter(char) then
		BackpackService.AddSecuredMaterial(player, materialId, count)
	else
		BackpackService.AddUnsecuredMaterial(player, materialId, count)
	end
end

function BackpackService.GetUnsecuredCount(player: Player): number
	if not player.Parent then
		return 0
	end
	return countUnsecuredTotal(getState(player))
end

function BackpackService.BankUnsecuredSalvage(player: Player, silent: boolean?): number
	if not player.Parent then
		return 0
	end
	local state = getState(player)
	local banked = 0
	for matId, qty in state.UnsecuredLoot do
		if qty > 0 and BackpackConfig.GetMaterialDef(matId) then
			state.MonsterLoot[matId] = math.clamp((state.MonsterLoot[matId] or 0) + qty, 0, 999)
			banked += qty
		end
	end
	if banked <= 0 then
		return 0
	end
	table.clear(state.UnsecuredLoot)
	syncPlayer(player)
	if not silent then
		toast(player, "Safe", string.format("Extracted & banked %d salvage item%s into Safe Shelter Locker.", banked, if banked == 1 then "" else "s"))
	end
	return banked
end

function BackpackService.ExtractAllUnsecuredForDrop(player: Player): ({ [string]: number }, number)
	local state = profiles[player]
	if not state then
		return {}, 0
	end
	local dropped: { [string]: number } = {}
	local total = 0
	for matId, qty in state.UnsecuredLoot do
		if qty > 0 then
			dropped[matId] = qty
			total += qty
		end
	end
	if total > 0 then
		table.clear(state.UnsecuredLoot)
		if player.Parent then
			syncPlayer(player)
		end
	end
	return dropped, total
end

function BackpackService.HasWeaponUnlocked(player: Player, weaponId: string): boolean
	if not player.Parent then
		return false
	end
	return getState(player).OwnedWeapons[weaponId] == true
end

function BackpackService.HasMaterials(player: Player, costs: { [string]: number }): boolean
	if not player.Parent then
		return false
	end
	local state = getState(player)
	for matId, need in costs do
		if need > 0 and (state.MonsterLoot[matId] or 0) < need then
			return false
		end
	end
	return true
end

function BackpackService.ConsumeMaterials(player: Player, costs: { [string]: number }): boolean
	if not BackpackService.HasMaterials(player, costs) then
		return false
	end
	local state = getState(player)
	for matId, need in costs do
		if need > 0 then
			local rem = (state.MonsterLoot[matId] or 0) - need
			state.MonsterLoot[matId] = if rem > 0 then rem else nil
		end
	end
	syncPlayer(player)
	return true
end

function BackpackService.RefreshGearClankState(player: Player)
	if player.Parent then
		syncUnsecuredAttributes(player, getState(player))
	end
end

local lastBackpackSyncReq: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function isCharacterBusyWithCombatAction(char: Model?): boolean
	if not char then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	local downed = char:GetAttribute(ATTR.DownedState)
	if typeof(downed) == "string" and downed ~= "None" then
		return true
	end
	if char:GetAttribute(ATTR.FinisherActive) == true or char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	for _, child in char:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute(ATTR.IsReloading) == true then
			return true
		end
	end
	return false
end

-- Turns a weapon tool into an anchored model lying on the ground under the pickup part
local function buildDroppedVisual(tool: Tool, drop: Part, char: Model)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, drop }
	local hit = workspace:Raycast(drop.Position + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0), params)
	local groundY = if hit then hit.Position.Y else drop.Position.Y - 0.25
	drop.Position = Vector3.new(drop.Position.X, groundY + 0.5, drop.Position.Z)

	local parts: { BasePart } = {}
	local joints: { JointInstance } = {}
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("JointInstance") then
			table.insert(joints, d)
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local handle = tool:FindFirstChild("Handle")
	local base: BasePart? = if handle and handle:IsA("BasePart") then handle else parts[1]
	if not base then
		tool:Destroy()
		return -- keep the plain box
	end

	local placed: { [BasePart]: boolean } = { [base] = true }
	local changed = true
	while changed do
		changed = false
		for _, j in joints do
			local a, b = j.Part0, j.Part1
			if a and b and placed[a] and not placed[b] then
				b.CFrame = a.CFrame * j.C0 * j.C1:Inverse()
				placed[b] = true
				changed = true
			elseif a and b and placed[b] and not placed[a] then
				a.CFrame = b.CFrame * j.C1 * j.C0:Inverse()
				placed[a] = true
				changed = true
			end
		end
	end

	local model = Instance.new("Model")
	model.Name = "Visual"
	for _, p in parts do
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Parent = model
	end
	for _, j in joints do
		j:Destroy()
	end
	tool:Destroy()
	model.PrimaryPart = base
	model:PivotTo(CFrame.new(drop.Position) * CFrame.Angles(0, 0, math.rad(90)))

	local lowest = math.huge
	for _, p in parts do
		local cf, s = p.CFrame, p.Size
		local half = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) * 0.5
		lowest = math.min(lowest, p.Position.Y - half)
	end
	model:PivotTo(model:GetPivot() + Vector3.new(0, groundY + 0.05 - lowest, 0))
	model.Parent = drop
	drop.Transparency = 1
end

local DROPPED_MATERIAL_LIFETIME_SEC = 180

local function dropMaterial(player: Player, state: PlayerBackpackState, char: Model, materialId: string, requested: number)
	local def = BackpackConfig.GetMaterialDef(materialId)
	local have = state.UnsecuredLoot[materialId] or 0
	local root = char:FindFirstChild("HumanoidRootPart")
	if not def or have <= 0 or requested < 1 or not root or not root:IsA("BasePart") then
		return
	end
	local count = math.min(requested, have, BackpackConfig.MaterialStackSize)
	state.UnsecuredLoot[materialId] = if have > count then have - count else nil
	syncPlayer(player)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local aim = root.Position + root.CFrame.LookVector * 3
	local hit = workspace:Raycast(aim + Vector3.new(0, 3, 0), Vector3.new(0, -20, 0), params)
	local pouch = Instance.new("Part")
	pouch.Name = "DroppedMaterial_" .. materialId
	pouch.Size = Vector3.new(1.1, 0.8, 0.9)
	pouch.Color = Color3.fromRGB(116, 92, 58)
	pouch.Material = Enum.Material.Fabric
	pouch.Anchored = true
	pouch.CanCollide = false
	pouch.Position = (if hit then hit.Position else aim - Vector3.new(0, 2.8, 0)) + Vector3.new(0, 0.4, 0)
	pouch.Parent = workspace

	local left = count
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DroppedMaterialPickup"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = string.format("%s x%d", def.DisplayName, left)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = pouch
	prompt.Triggered:Connect(function(who: Player)
		local whoChar = who.Character
		if left <= 0 or not whoChar or isCharacterBusyWithCombatAction(whoChar) then
			return
		end
		local added = BackpackService.AddUnsecuredMaterial(who, materialId, left)
		left -= added
		if added > 0 then
			toast(who, "Loot", string.format("Picked up %dx %s.", added, def.DisplayName))
		end
		if left <= 0 then
			pouch:Destroy()
		else
			prompt.ObjectText = string.format("%s x%d", def.DisplayName, left)
		end
	end)
	task.delay(DROPPED_MATERIAL_LIFETIME_SEC, function()
		pouch:Destroy()
	end)
end

local function handleBackpackAction(player: Player, rawAction: unknown, arg1: unknown, arg2: unknown)
	if typeof(rawAction) ~= "string" then
		return
	end
	local state = getState(player)
	local char = player.Character

	if rawAction == "RequestSync" then
		local now = os.clock()
		if (now - (lastBackpackSyncReq[player] or 0.0)) < 0.35 then
			return
		end
		lastBackpackSyncReq[player] = now
		-- Recover any weapon orphaned by the earlier MaxHotbarWeapons nil bug without forcing a rejoin
		local recoveredAny = false
		for wId, isOwned in state.OwnedWeapons do
			if isOwned == true and BackpackConfig.GetWeaponEntry(wId) ~= nil then
				if table.find(state.HotbarWeapons, wId) == nil and table.find(state.ReserveWeapons, wId) == nil then
					if #state.HotbarWeapons < BackpackConfig.MaxHotbarSlots then
						table.insert(state.HotbarWeapons, wId)
					else
						table.insert(state.ReserveWeapons, wId)
					end
					recoveredAny = true
				end
			end
		end
		if recoveredAny then
			ensureHotbarToolsOnPlayer(player)
		end
		syncPlayer(player)
		return
	elseif rawAction == "MoveHotbarSlot" then
		if not isFiniteNumber(arg1) or not isFiniteNumber(arg2) or isCharacterBusyWithCombatAction(char) then
			return
		end
		local slotIdx = math.floor(arg1 :: number)
		local delta = if (arg2 :: number) > 0 then 1 else -1
		local targetIdx = slotIdx + delta
		if slotIdx < 1 or slotIdx > #state.HotbarWeapons or targetIdx < 1 or targetIdx > #state.HotbarWeapons then
			return
		end
		local tmp = state.HotbarWeapons[slotIdx]
		state.HotbarWeapons[slotIdx] = state.HotbarWeapons[targetIdx]
		state.HotbarWeapons[targetIdx] = tmp
		ensureHotbarToolsOnPlayer(player)
		syncPlayer(player)
	elseif rawAction == "SwapReserveToSlot" then
		if typeof(arg1) ~= "string" or not isFiniteNumber(arg2) then
			return
		end
		if isCharacterBusyWithCombatAction(char) then
			return
		end
		local reserveId = arg1
		local slotIdx = math.floor(arg2 :: number)
		if slotIdx < 1 or slotIdx > BackpackConfig.MaxHotbarSlots then
			return
		end
		local resPos = table.find(state.ReserveWeapons, reserveId)
		if not resPos then
			return
		end
		local oldHotbarId = state.HotbarWeapons[slotIdx]
		if oldHotbarId == reserveId then
			return
		end

		if not oldHotbarId then
			-- Fill open hotbar slot directly (e.g. Slot 3 when only 2 weapons are currently slotted)
			local appendIdx = math.min(slotIdx, #state.HotbarWeapons + 1)
			table.remove(state.ReserveWeapons, resPos)
			table.insert(state.HotbarWeapons, appendIdx, reserveId)
			ensureHotbarToolsOnPlayer(player)
			local entry = BackpackConfig.GetWeaponEntry(reserveId)
			if entry then
				toast(player, "Info", string.format("Equipped %s to Slot [%d].", entry.DisplayName, appendIdx))
			end
			syncPlayer(player)
			return
		end

		local oldTool = findLiveTool(player, oldHotbarId)
		local wasEquipped = char ~= nil and oldTool ~= nil and oldTool.Parent == char
		if oldTool then
			local ammo = oldTool:GetAttribute(ATTR.AmmoInMag)
			if typeof(ammo) == "number" then
				state.SavedAmmoByWeapon[oldHotbarId] = ammo
			end
			if wasEquipped and char then
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum then
					hum:UnequipTools()
				end
			end
			oldTool:Destroy()
		end

		state.HotbarWeapons[slotIdx] = reserveId
		state.ReserveWeapons[resPos] = oldHotbarId
		ensureHotbarToolsOnPlayer(player)

		if wasEquipped and char then
			local newTool = findLiveTool(player, reserveId)
			local hum = char:FindFirstChildOfClass("Humanoid")
			if newTool and hum and hum.Health > 0 then
				hum:EquipTool(newTool)
			end
		end

		local entry = BackpackConfig.GetWeaponEntry(reserveId)
		if entry then
			toast(player, "Info", string.format("Equipped %s to Slot [%d].", entry.DisplayName, slotIdx))
		end
		syncPlayer(player)
	elseif rawAction == "SwapHotbarSlots" then
		if not isFiniteNumber(arg1) or not isFiniteNumber(arg2) or isCharacterBusyWithCombatAction(char) then
			return
		end
		local a, b = math.floor(arg1 :: number), math.floor(arg2 :: number)
		local first, second = state.HotbarWeapons[a], state.HotbarWeapons[b]
		if not first or not second or a == b then
			return
		end
		state.HotbarWeapons[a], state.HotbarWeapons[b] = second, first
		ensureHotbarToolsOnPlayer(player)
		syncPlayer(player)
	elseif rawAction == "StowWeapon" then
		if typeof(arg1) ~= "string" or isCharacterBusyWithCombatAction(char) then
			return
		end
		local pos = table.find(state.HotbarWeapons, arg1)
		if not pos then
			return
		end
		if countUsedSlots(player, state) >= getBagCapacity(player) then
			toast(player, "Info", "Bag full. Drop an item before you stow this weapon.")
			return
		end
		table.remove(state.HotbarWeapons, pos)
		table.insert(state.ReserveWeapons, arg1)
		ensureHotbarToolsOnPlayer(player)
		syncPlayer(player)
	elseif rawAction == "DropWeapon" then
		if typeof(arg1) ~= "string" or not char or isCharacterBusyWithCombatAction(char) then
			return
		end
		local wid = arg1
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local hot = table.find(state.HotbarWeapons, wid)
		local res = table.find(state.ReserveWeapons, wid)
		if hot then
			table.remove(state.HotbarWeapons, hot)
		elseif res then
			table.remove(state.ReserveWeapons, res)
		else
			return
		end
		-- Dropped weapons are lost unless picked up again (starter weapons come back on rejoin)
		state.OwnedWeapons[wid] = nil
		local droppedMods = if state.WeaponMods and state.WeaponMods[wid] then table.clone(state.WeaponMods[wid]) else nil
		local droppedCal = if state.WeaponCalibrations then state.WeaponCalibrations[wid] else nil
		local droppedUpgrade = if state.WeaponUpgrades then state.WeaponUpgrades[wid] else nil
		local live = findLiveTool(player, wid)
		local droppedMag: number? = state.SavedAmmoByWeapon[wid]
		if live and WeaponConfig.IsBallisticGun(live) then
			local rawMag = live:GetAttribute(ATTR.AmmoInMag)
			if typeof(rawMag) == "number" and rawMag == rawMag then
				droppedMag = math.max(0, math.floor(rawMag))
			end
		end
		local visual = if live then live:Clone() else buildToolForWeapon(wid, droppedMag)
		ensureHotbarToolsOnPlayer(player)
		syncPlayer(player)

		local entry = BackpackConfig.GetWeaponEntry(wid)
		local displayName = if entry then entry.DisplayName else wid
		local drop = Instance.new("Part")
		drop.Name = "DroppedWeapon_" .. wid
		drop.Size = Vector3.new(2.4, 0.5, 0.8)
		drop.Color = Color3.fromRGB(246, 116, 32)
		drop.Material = Enum.Material.Metal
		drop.Anchored = true
		drop.CanCollide = false
		drop.Position = root.Position + root.CFrame.LookVector * 4 - Vector3.new(0, 2, 0)
		drop.Parent = workspace
		pcall(buildDroppedVisual, visual, drop, char)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DroppedWeaponPickup"
		prompt.ActionText = "Pick up"
		prompt.ObjectText = displayName
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0.0
		prompt.MaxActivationDistance = 10.0
		prompt.RequiresLineOfSight = false
		prompt.Parent = drop
		local pickedUp = false
		prompt.Triggered:Connect(function(who: Player)
			if pickedUp or not drop.Parent then
				return
			end
			local whoChar = who.Character
			local whoHum = if whoChar then whoChar:FindFirstChildOfClass("Humanoid") else nil
			if not whoHum or whoHum.Health <= 0 then
				return
			end
			local pickerState = getState(who)
			local alreadyHas = pickerState.OwnedWeapons[wid] == true
				or table.find(pickerState.HotbarWeapons, wid) ~= nil
				or table.find(pickerState.ReserveWeapons, wid) ~= nil
			if alreadyHas then
				toast(who, "Info", string.format("You already own %s.", displayName))
				return
			end
			if #pickerState.HotbarWeapons >= BackpackConfig.MaxHotbarSlots and countUsedSlots(who, pickerState) >= getBagCapacity(who) then
				toast(who, "Info", string.format("Bag full. Drop an item to pick up %s.", displayName))
				return
			end
			pickerState.OwnedWeapons[wid] = true
			if droppedMag ~= nil then
				pickerState.SavedAmmoByWeapon[wid] = droppedMag
			end
			if droppedUpgrade and droppedUpgrade > 0 and pickerState.WeaponUpgrades and (pickerState.WeaponUpgrades[wid] or 0) < droppedUpgrade then
				pickerState.WeaponUpgrades[wid] = droppedUpgrade
			end
			if droppedMods and pickerState.WeaponMods and not pickerState.WeaponMods[wid] then
				pickerState.WeaponMods[wid] = droppedMods
			end
			if droppedCal and pickerState.WeaponCalibrations and not pickerState.WeaponCalibrations[wid] then
				pickerState.WeaponCalibrations[wid] = droppedCal
			end
			if #pickerState.HotbarWeapons < BackpackConfig.MaxHotbarSlots then
				table.insert(pickerState.HotbarWeapons, wid)
				ensureHotbarToolsOnPlayer(who)
			else
				table.insert(pickerState.ReserveWeapons, wid)
			end
			pickedUp = true
			drop:Destroy()
			syncPlayer(who)
			toast(who, "Loot", string.format("Picked up %s.", displayName))
		end)
		-- Keep dropped weapon in world for 3 minutes even if the dropper leaves.
		task.delay(180, function()
			if drop.Parent then
				drop:Destroy()
			end
		end)
	elseif rawAction == "DropMaterial" then
		if typeof(arg1) ~= "string" or not isFiniteNumber(arg2) or not char or isCharacterBusyWithCombatAction(char) then
			return
		end
		dropMaterial(player, state, char, arg1, math.floor(arg2 :: number))
	elseif rawAction == "SellLoot" then
		if typeof(arg1) ~= "string" then
			return
		end
		if not char or not ZoneService.IsInSafeShelter(char) then
			toast(player, "Info", "Monster materials can only be sold inside Safe Shelter.")
			return
		end
		local matId = arg1
		local matDef = BackpackConfig.GetMaterialDef(matId)
		local have = state.MonsterLoot[matId] or 0
		if not matDef or have <= 0 then
			return
		end
		local reqAmount = if isFiniteNumber(arg2) then math.clamp(math.floor(arg2 :: number), 1, have) else 1
		state.MonsterLoot[matId] = have - reqAmount
		if state.MonsterLoot[matId] <= 0 then
			state.MonsterLoot[matId] = nil
		end
		local goldMult = MasteryService.GetBonuses(player).BountyGoldMult
		local unitPayout = math.max(1, math.floor(matDef.SellGold * goldMult + 0.5))
		local totalPayout = unitPayout * reqAmount
		BountyCrimeService.AddGold(player, totalPayout)
		MasteryService.AddXp(player, "Artisan", 10 * reqAmount)
		toast(player, "Loot", string.format("Sold %dx %s (+%d Gold, +%d Artisan XP).", reqAmount, matDef.DisplayName, totalPayout, 10 * reqAmount))
		syncPlayer(player)
	elseif rawAction == "EquipArmor" then
		if typeof(arg1) ~= "string" or isCharacterBusyWithCombatAction(char) then
			return
		end
		local armorDef = BackpackConfig.GetArmorDef(arg1)
		if not armorDef or not state.OwnedArmor[armorDef.Id] then
			return
		end
		state.EquippedArmor[armorDef.Slot] = armorDef.Id
		toast(player, "Info", string.format("Equipped %s (%s).", armorDef.DisplayName, BackpackConfig.ArmorSlotLabels[armorDef.Slot]))
		syncPlayer(player)
	elseif rawAction == "CraftArmor" then
		if typeof(arg1) ~= "string" or isCharacterBusyWithCombatAction(char) then
			return
		end
		local armorDef = BackpackConfig.GetArmorDef(arg1)
		if not armorDef or state.OwnedArmor[armorDef.Id] then
			return
		end
		local reqMatId = armorDef.CraftMaterialId
		local reqCount = armorDef.CraftMaterialCount or 0
		if not reqMatId or reqCount <= 0 then
			return
		end
		local have = state.MonsterLoot[reqMatId] or 0
		if have < reqCount then
			local matDef = BackpackConfig.GetMaterialDef(reqMatId)
			local matName = if matDef then matDef.DisplayName else reqMatId
			toast(player, "Info", string.format("Need %dx %s to craft %s.", reqCount, matName, armorDef.DisplayName))
			return
		end
		state.MonsterLoot[reqMatId] = have - reqCount
		if state.MonsterLoot[reqMatId] <= 0 then
			state.MonsterLoot[reqMatId] = nil
		end
		state.OwnedArmor[armorDef.Id] = true
		state.EquippedArmor[armorDef.Slot] = armorDef.Id
		MasteryService.AddXp(player, "Artisan", 45)
		MasteryService.ReportActivity(player, "Craft")
		toast(player, "Mastery", string.format("Crafted & Equipped %s (+45 Artisan XP)!", armorDef.DisplayName))
		syncPlayer(player)
	end
end

function BackpackService.ExportProfileData(player: Player): { [string]: any }
	local state = getState(player)
	for wId in state.OwnedWeapons do
		local live = findLiveTool(player, wId)
		if live and WeaponConfig.IsBallisticGun(live) then
			local raw = live:GetAttribute(ATTR.AmmoInMag)
			if typeof(raw) == "number" and raw == raw then
				local st = WeaponConfig.GetPreset(wId)
				state.SavedAmmoByWeapon[wId] = math.clamp(math.floor(raw), 0, st.MagSize)
			end
		end
	end
	local modsExport: { [string]: WeaponModLoadout } = {}
	for wId, m in state.WeaponMods do
		modsExport[wId] = { Muzzle = m.Muzzle, Optic = m.Optic, Core = m.Core }
	end
	return {
		HotbarWeapons = table.clone(state.HotbarWeapons),
		ReserveWeapons = table.clone(state.ReserveWeapons),
		OwnedWeapons = table.clone(state.OwnedWeapons),
		AmmoReserve = table.clone(state.AmmoReserve),
		SavedAmmoByWeapon = table.clone(state.SavedAmmoByWeapon),
		MonsterLoot = table.clone(state.MonsterLoot),
		UnsecuredLoot = table.clone(state.UnsecuredLoot),
		EquippedArmor = table.clone(state.EquippedArmor),
		OwnedArmor = table.clone(state.OwnedArmor),
		WeaponUpgrades = table.clone(state.WeaponUpgrades),
		WeaponCalibrations = table.clone(state.WeaponCalibrations),
		OwnedWeaponMods = table.clone(state.OwnedWeaponMods),
		WeaponMods = modsExport,
	}
end

function BackpackService.ApplyProfileData(player: Player, rawData: unknown)
	local state = createDefaultState()
	if type(rawData) == "table" then
		local data = rawData :: { [string]: any }

		-- Merge owned weapons (starter weapons always stay unlocked)
		if type(data.OwnedWeapons) == "table" then
			for wId, flag in data.OwnedWeapons :: { [string]: any } do
				if flag == true and BackpackConfig.GetWeaponEntry(wId) ~= nil then
					state.OwnedWeapons[wId] = true
				end
			end
		end

		-- Rebuild hotbar (max slots, unique, owned) + reserve (remaining owned weapons)
		if type(data.HotbarWeapons) == "table" then
			local nextHotbar: { string } = {}
			local inHotbar: { [string]: boolean } = {}
			for _, rawWId in data.HotbarWeapons :: { any } do
				if #nextHotbar >= BackpackConfig.MaxHotbarSlots then
					break
				end
				if type(rawWId) == "string" and state.OwnedWeapons[rawWId] and not inHotbar[rawWId] then
					inHotbar[rawWId] = true
					table.insert(nextHotbar, rawWId)
				end
			end
			if #nextHotbar > 0 then
				state.HotbarWeapons = nextHotbar
			else
				for _, wId in state.HotbarWeapons do
					inHotbar[wId] = true
				end
			end

			local nextReserve: { string } = {}
			local inReserve: { [string]: boolean } = {}
			if type(data.ReserveWeapons) == "table" then
				for _, rawWId in data.ReserveWeapons :: { any } do
					if
						type(rawWId) == "string"
						and state.OwnedWeapons[rawWId]
						and not inHotbar[rawWId]
						and not inReserve[rawWId]
					then
						inReserve[rawWId] = true
						table.insert(nextReserve, rawWId)
					end
				end
			end
			for wId in state.OwnedWeapons do
				if not inHotbar[wId] and not inReserve[wId] then
					inReserve[wId] = true
					table.insert(nextReserve, wId)
				end
			end
			state.ReserveWeapons = nextReserve
		end

		if type(data.AmmoReserve) == "table" then
			local rawAmmo = data.AmmoReserve :: { [string]: any }
			for _, ammoType in BackpackConfig.AmmoTypesOrder do
				local val = rawAmmo[ammoType]
				if type(val) == "number" and val == val then
					-- No pouch cap here: dev console grants above the cap must survive a rejoin
					state.AmmoReserve[ammoType] = math.clamp(math.floor(val), 0, MAX_SAVED_RESERVE_AMMO)
				end
			end
		end

		if type(data.SavedAmmoByWeapon) == "table" then
			for wId, rawMag in data.SavedAmmoByWeapon :: { [string]: any } do
				local cat = BackpackConfig.GetWeaponEntry(wId)
				if cat and not cat.IsMelee and type(rawMag) == "number" and rawMag == rawMag then
					local st = WeaponConfig.GetPreset(wId)
					state.SavedAmmoByWeapon[wId] = math.clamp(math.floor(rawMag), 0, st.MagSize)
				end
			end
		end

		if type(data.MonsterLoot) == "table" then
			table.clear(state.MonsterLoot)
			for matId, rawQty in data.MonsterLoot :: { [string]: any } do
				if BackpackConfig.GetMaterialDef(matId) and type(rawQty) == "number" and rawQty == rawQty then
					local qty = math.clamp(math.floor(rawQty), 0, 999)
					if qty > 0 then
						state.MonsterLoot[matId] = qty
					end
				end
			end
		end

		if type(data.UnsecuredLoot) == "table" then
			table.clear(state.UnsecuredLoot)
			-- Medical and throwable counts load after this, so only the material stacks are limited here
			local maxCap = getBagCapacity(player) * BackpackConfig.MaterialStackSize
			local running = 0
			for matId, rawQty in data.UnsecuredLoot :: { [string]: any } do
				local room = maxCap - running
				if room <= 0 then
					break
				end
				if BackpackConfig.GetMaterialDef(matId) and type(rawQty) == "number" and rawQty == rawQty then
					local qty = math.clamp(math.floor(rawQty), 0, room)
					if qty > 0 then
						state.UnsecuredLoot[matId] = qty
						running += qty
					end
				end
			end
		end

		if type(data.OwnedArmor) == "table" then
			for armorId, flag in data.OwnedArmor :: { [string]: any } do
				if flag == true and BackpackConfig.GetArmorDef(armorId) ~= nil then
					state.OwnedArmor[armorId] = true
				end
			end
		end

		if type(data.EquippedArmor) == "table" then
			local rawEq = data.EquippedArmor :: { [string]: any }
			for _, slot: ArmorSlotId in { "Head", "Chest", "Arms", "Legs" } do
				local armorId = rawEq[slot]
				if type(armorId) == "string" and state.OwnedArmor[armorId] then
					local def = BackpackConfig.GetArmorDef(armorId)
					if def and def.Slot == slot then
						state.EquippedArmor[slot] = armorId
					end
				end
			end
		end

		if type(data.WeaponUpgrades) == "table" then
			for wId, rawTier in data.WeaponUpgrades :: { [string]: any } do
				if BackpackConfig.GetWeaponEntry(wId) ~= nil and type(rawTier) == "number" and rawTier == rawTier then
					local clamped = math.clamp(math.floor(rawTier), 0, WorkbenchConfig.MaxWeaponUpgradeTier)
					if clamped > 0 then
						state.WeaponUpgrades[wId] = clamped
					end
				end
			end
		end

		if type(data.WeaponCalibrations) == "table" then
			for wId, rawCal in data.WeaponCalibrations :: { [string]: any } do
				if BackpackConfig.GetWeaponEntry(wId) ~= nil and WorkbenchConfig.IsValidCalibration(rawCal) and rawCal ~= "Standard" then
					state.WeaponCalibrations[wId] = rawCal :: WeaponCalibrationId
				end
			end
		end

		if type(data.OwnedWeaponMods) == "table" then
			for modId, flag in data.OwnedWeaponMods :: { [string]: any } do
				if flag == true and WorkbenchConfig.GetWeaponMod(modId) ~= nil then
					state.OwnedWeaponMods[modId] = true
				end
			end
		end

		if type(data.WeaponMods) == "table" then
			for wId, rawEntry in data.WeaponMods :: { [string]: any } do
				if BackpackConfig.GetWeaponEntry(wId) ~= nil and type(rawEntry) == "table" then
					local clean: WeaponModLoadout = {}
					for _, slotKey: WeaponModSlot in { "Muzzle", "Optic", "Core" } do
						local mId = (rawEntry :: any)[slotKey]
						if type(mId) == "string" and state.OwnedWeaponMods[mId] then
							local mDef = WorkbenchConfig.GetWeaponMod(mId)
							if mDef and mDef.Slot == slotKey then
								if slotKey == "Muzzle" then
									clean.Muzzle = mId
								elseif slotKey == "Optic" then
									clean.Optic = mId
								else
									clean.Core = mId
								end
							end
						end
					end
					if clean.Muzzle or clean.Optic or clean.Core then
						state.WeaponMods[wId] = clean
					end
				end
			end
		end
	end

	profiles[player] = state
	player:SetAttribute("BackpackManagedLoadout", true)
	for wId, savedMag in state.SavedAmmoByWeapon do
		local live = findLiveTool(player, wId)
		if live and WeaponConfig.IsBallisticGun(live) then
			live:SetAttribute(ATTR.AmmoInMag, savedMag)
		end
	end
	ensureHotbarToolsOnPlayer(player)
	syncPlayer(player)
end

function BackpackService.CleanupPlayer(player: Player)
	profiles[player] = nil
end

function BackpackService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotes = survivalRemotes

	MasteryService.RegisterProfileChangedCallback(BackpackService.RefreshCharacterArmor)
	survivalRemotes.BackpackAction.OnServerEvent:Connect(handleBackpackAction)

	local function bindPlayer(player: Player)
		getState(player)
		for _, item in BackpackConfig.BagConsumables do
			player:GetAttributeChangedSignal(item.Attribute):Connect(function()
				BackpackService.RefreshGearClankState(player)
			end)
		end
		local function onSpawn()
			task.delay(0.45, function()
				if player.Parent then
					ensureHotbarToolsOnPlayer(player)
					BackpackService.TryShelterEmergencyAmmoTopUp(player)
					syncPlayer(player)
				end
			end)
		end
		player.CharacterAdded:Connect(onSpawn)
		if player.Character then
			onSpawn()
		end
	end

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		task.delay(20.0, function()
			if not player.Parent then
				BackpackService.CleanupPlayer(player)
			end
		end)
	end)
end

return BackpackService
