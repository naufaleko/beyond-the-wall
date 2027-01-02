--!strict
-- Spawns stationary Safe Shelter Shopkeeper NPCs and handles authoritative multi-item store transactions.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local ShelterStoreConfig = require(SurvivalShared:WaitForChild("ShelterStoreConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local MedicalService = require(script.Parent:WaitForChild("MedicalService"))
local ThrowableService = require(script.Parent:WaitForChild("ThrowableService"))
local WorkbenchService = require(script.Parent:WaitForChild("WorkbenchService"))

type ShelterNpcDef = ShelterStoreConfig.ShelterNpcDef
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

local ShelterStoreService = {}

local started = false
local remotesRef: SurvivalRemoteBundle? = nil
local actionRemote: RemoteEvent? = nil
local syncRemote: RemoteEvent? = nil
local npcPositionByShopId: { [string]: Vector3 } = {}
local lastActionClock: { [Player]: number } = {}

local function toast(player: Player, category: string, message: string)
	if remotesRef and player.Parent then
		remotesRef.SurvivalToast:FireClient(player, category, message)
	end
end

local function sampleNpcGroundY(x: number, z: number): number
	local excludes: { Instance } = {}
	local zf = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zf then
		table.insert(excludes, zf)
	end
	local npcFolder = Workspace:FindFirstChild(ShelterStoreConfig.NpcFolderName)
	if npcFolder then
		table.insert(excludes, npcFolder)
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

	local terrainY = if Workspace.Terrain:CountCells() > 1000 then JakartaTerrainData.SampleHeight(x, z) else 0.0
	local lowHit = Workspace:Raycast(Vector3.new(x, terrainY + 12.0, z), Vector3.new(0, -32.0, 0), params)
	if lowHit and (lowHit.Instance == Workspace.Terrain or lowHit.Instance.CanCollide) then
		return lowHit.Position.Y
	end
	local highHit = Workspace:Raycast(Vector3.new(x, math.max(terrainY + 80.0, 260.0), z), Vector3.new(0, -380.0, 0), params)
	if highHit and (highHit.Instance == Workspace.Terrain or highHit.Instance.CanCollide) then
		return highHit.Position.Y
	end
	return terrainY
end

local function addRoleOutfitAccent(model: Model, upperTorso: BasePart, def: ShelterNpcDef)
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

	local kind = def.OutfitKind
	if kind == "Medic" then
		-- Red-cross medical patch on chest so players spot clinics instantly
		weldProp("MedicBadgeBack", Vector3.new(0.46, 0.46, 0.08), CFrame.new(0.48, 0.34, -0.54), Color3.fromRGB(245, 248, 250), Enum.Material.SmoothPlastic)
		weldProp("MedicCrossH", Vector3.new(0.32, 0.10, 0.09), CFrame.new(0.48, 0.34, -0.56), Color3.fromRGB(220, 48, 48), Enum.Material.SmoothPlastic)
		weldProp("MedicCrossV", Vector3.new(0.10, 0.32, 0.09), CFrame.new(0.48, 0.34, -0.56), Color3.fromRGB(220, 48, 48), Enum.Material.SmoothPlastic)
	elseif kind == "Smith" then
		-- Heavy dark leather blacksmith apron
		weldProp("SmithApron", Vector3.new(1.52, 1.55, 0.12), CFrame.new(0, -0.18, -0.54), Color3.fromRGB(42, 30, 22), Enum.Material.Fabric)
		weldProp("SmithPatch", Vector3.new(0.38, 0.14, 0.08), CFrame.new(0.46, 0.32, -0.60), def.AccentColor, Enum.Material.Neon)
	elseif kind == "Ordnance" then
		-- Charcoal blast vest + orange stripes
		weldProp("BlastVest", Vector3.new(2.08, 1.24, 1.18), CFrame.new(0, 0.06, 0), Color3.fromRGB(36, 40, 46), Enum.Material.Fabric)
		weldProp("BlastPatch", Vector3.new(0.42, 0.18, 0.08), CFrame.new(0.50, 0.32, -0.61), def.AccentColor, Enum.Material.Neon)
	elseif kind == "Quartermaster" or kind == "Armory" or kind == "Warden" then
		-- Tactical chest rig + faction accent bar
		weldProp("TacRig", Vector3.new(2.06, 1.18, 1.16), CFrame.new(0, 0.04, 0), Color3.fromRGB(28, 34, 42), Enum.Material.Fabric)
		weldProp("TacPatch", Vector3.new(0.42, 0.16, 0.08), CFrame.new(0.50, 0.34, -0.60), def.AccentColor, Enum.Material.Neon)
	else
		-- Broker satchel strap + emerald tag
		weldProp("BrokerBelt", Vector3.new(2.02, 0.24, 1.12), CFrame.new(0, -0.44, 0), Color3.fromRGB(54, 40, 28), Enum.Material.Fabric)
		weldProp("BrokerTag", Vector3.new(0.38, 0.16, 0.08), CFrame.new(0.50, 0.32, -0.56), def.AccentColor, Enum.Material.Neon)
	end
end

local function createR15ShopkeeperModel(def: ShelterNpcDef): Model?
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = def.SkinTone
	desc.LeftArmColor = def.SkinTone
	desc.RightArmColor = def.SkinTone
	desc.TorsoColor = def.ShirtColor
	desc.LeftLegColor = def.PantsColor
	desc.RightLegColor = def.PantsColor
	desc.Face = def.FaceId
	desc.HairAccessory = tostring(def.HairId)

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

-- Builds a stationary standard R15 shopkeeper NPC with fixed appearance, role outfit, and looping idle animation
local function spawnShopkeeperNpc(folder: Folder, def: ShelterNpcDef, orderIdx: number): Model
	local gy = sampleNpcGroundY(def.X, def.Z)
	local rootCF = CFrame.new(def.X, gy + 3.0, def.Z) * CFrame.Angles(0, math.rad(def.YawDeg), 0)

	local model = createR15ShopkeeperModel(def)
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
		fallbackTorso.Color = def.ShirtColor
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

	model.Name = "ShopNpc_" .. def.ShopId
	model:SetAttribute("ShelterNpcShopId", def.ShopId)
	model:SetAttribute("ShelterNpcName", def.NpcName)
	model:SetAttribute("InvulnerableNpc", true)

	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = (model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or hrp) :: BasePart?
	local head = (model:FindFirstChild("Head") or torso or hrp) :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hrp or not torso or not head or not hum then
		model:Destroy()
		error("ShelterStoreService: failed to initialize R15 NPC parts for " .. def.ShopId)
	end

	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			-- Keep CanQuery false so bullets, melee raycasts, and Focus Scan pass straight through shopkeepers
			desc.CanQuery = false
			if desc ~= hrp then
				desc.Massless = true
			end
		end
	end

	model:PivotTo(rootCF)
	addRoleOutfitAccent(model, torso, def)

	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.MaxHealth = math.huge
	hum.Health = math.huge
	hum.BreakJointsOnDeath = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.AutoRotate = false

	-- Keep vendor rock-steady at their post using constraint alignment instead of anchoring HRP
	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "StationPinAtt"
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

	-- Compact overhead NPC nameplate
	local bb = Instance.new("BillboardGui")
	bb.Name = "NpcNameplate"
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
	stroke.Color = def.AccentColor
	stroke.Thickness = 1.3
	stroke.Transparency = 0.2
	stroke.Parent = bg

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.fromOffset(6, 3)
	nameLbl.Size = UDim2.new(1, -12, 0, 17)
	nameLbl.BackgroundTransparency = 1
	nameLbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	nameLbl.TextSize = 14
	nameLbl.TextColor3 = Color3.fromRGB(243, 247, 252)
	nameLbl.Text = def.NpcName
	nameLbl.Parent = bg

	local roleLbl = Instance.new("TextLabel")
	roleLbl.Position = UDim2.fromOffset(6, 20)
	roleLbl.Size = UDim2.new(1, -12, 0, 14)
	roleLbl.BackgroundTransparency = 1
	roleLbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
	roleLbl.TextSize = 12
	roleLbl.TextColor3 = def.AccentColor
	roleLbl.Text = string.upper(def.Role)
	roleLbl.Parent = bg

	-- Interactive [E] Talk / Open Store prompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShelterNpcTalkPrompt"
	prompt.ObjectText = def.NpcName .. " - " .. def.Role
	prompt.ActionText = "Talk / Open Store"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.0
	prompt.MaxActivationDistance = 12.0
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso

	prompt.Triggered:Connect(function(player: Player)
		if not player.Parent or not syncRemote then
			return
		end
		syncRemote:FireClient(player, "OpenDialogue", {
			ShopId = def.ShopId,
			Gold = BountyCrimeService.GetGold(player),
			WantedLevel = BountyCrimeService.GetCrimeState(player).WantedLevel,
			UnsecuredCount = BackpackService.GetUnsecuredCount(player),
			OwnedWeapons = BackpackService.GetSnapshot(player).OwnedWeapons,
		})
	end)

	model.PrimaryPart = hrp
	model.Parent = folder
	npcPositionByShopId[def.ShopId] = rootCF.Position

	-- Play looping R15 idle animation after parenting into Workspace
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
			track.TimePosition = (orderIdx * 0.27) % 1.6
		end
	end)

	return model
end

local function handlePurchase(player: Player, itemId: string, rawQty: number, shopId: string)
	local itemDef = ShelterStoreConfig.ItemsById[itemId]
	if not itemDef then
		return
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		return
	end

	local npcDef = ShelterStoreConfig.NpcsByShopId[shopId]
	if npcDef then
		local stocked = false
		for _, sid in npcDef.StockIds do
			if sid == itemId then
				stocked = true
				break
			end
		end
		if not stocked then
			return
		end
	end

	local npcPos = npcPositionByShopId[shopId]
	if npcPos and (hrp.Position - npcPos).Magnitude > 26.0 then
		toast(player, "Info", "Move closer to the shopkeeper to complete this purchase.")
		return
	end

	local qty = if itemDef.SupportsQty then math.clamp(math.floor(rawQty), 1, itemDef.MaxQty) else 1
	local totalCost = itemDef.PriceGold * qty

	local function failReply(msg: string)
		toast(player, "Danger", msg)
		if syncRemote and player.Parent then
			syncRemote:FireClient(player, "PurchaseResult", {
				Ok = false,
				Gold = BountyCrimeService.GetGold(player),
				Quote = msg,
				OwnedWeapons = BackpackService.GetSnapshot(player).OwnedWeapons,
			})
		end
	end

	local function okReply(toastMsg: string, quoteText: string?)
		toast(player, "Loot", toastMsg)
		if syncRemote and player.Parent then
			syncRemote:FireClient(player, "PurchaseResult", {
				Ok = true,
				Gold = BountyCrimeService.GetGold(player),
				Quote = quoteText or itemDef.PurchaseQuote,
				OwnedWeapons = BackpackService.GetSnapshot(player).OwnedWeapons,
			})
		end
	end

	local function chargeGold(): boolean
		if totalCost <= 0 then
			return true
		end
		if not BountyCrimeService.SpendGold(player, totalCost) then
			failReply(string.format("Need %d Gold (you have %d Gold).", totalCost, BountyCrimeService.GetGold(player)))
			return false
		end
		return true
	end

	local function sellBankedFromWhitelist(whitelist: { [string]: boolean }, emptyMsg: string, label: string)
		BackpackService.BankUnsecuredSalvage(player, true)
		local soldCount = 0
		local earnedGold = 0
		for _ = 1, qty do
			local snap = BackpackService.GetSnapshot(player)
			local chosenMat: string? = nil
			local chosenGold = 0
			for _, matId in BackpackConfig.MaterialsOrder do
				if whitelist[matId] then
					local count = snap.MonsterLoot[matId] or 0
					local def = BackpackConfig.GetMaterialDef(matId)
					if count > 0 and def then
						chosenMat = matId
						chosenGold = def.SellGold
						break
					end
				end
			end
			if not chosenMat then
				break
			end
			if BackpackService.ConsumeMaterials(player, { [chosenMat] = 1 }) then
				BountyCrimeService.AddGold(player, chosenGold)
				soldCount += 1
				earnedGold += chosenGold
			end
		end
		if soldCount <= 0 then
			failReply(emptyMsg)
			return
		end
		okReply(string.format("Sold %dx %s for +%d Gold.", soldCount, label, earnedGold))
	end

	if itemDef.WeaponId then
		local weaponId = itemDef.WeaponId
		if BackpackService.GetSnapshot(player).OwnedWeapons[weaponId] then
			failReply("You already own " .. itemDef.DisplayName .. ".")
			return
		end
		if not chargeGold() then
			return
		end
		BackpackService.UnlockWeapon(player, weaponId)
		okReply(string.format("Purchased %s (-%d Gold). Check your Inventory [Tab].", itemDef.DisplayName, totalCost))
	elseif itemId == "BuyLightAmmo" then
		local cap = BackpackConfig.GetAmmoCap("Light")
		if BackpackService.GetReserveAmmo(player, "Light") >= cap then
			failReply(string.format("Light ammo pouch is already full (%d/%d).", cap, cap))
			return
		end
		if not chargeGold() then
			return
		end
		local added = BackpackService.AddReserveAmmo(player, "Light", 24 * qty)
		okReply(string.format("Purchased +%d Light Rounds (-%d Gold).", added, totalCost))
	elseif itemId == "BuyShellAmmo" then
		local cap = BackpackConfig.GetAmmoCap("Shell")
		if BackpackService.GetReserveAmmo(player, "Shell") >= cap then
			failReply(string.format("12ga Shell pouch is already full (%d/%d).", cap, cap))
			return
		end
		if not chargeGold() then
			return
		end
		local added = BackpackService.AddReserveAmmo(player, "Shell", 10 * qty)
		okReply(string.format("Purchased +%d 12ga Buckshot Shells (-%d Gold).", added, totalCost))
	elseif itemId == "BuyHeavyAmmo" then
		local capH = BackpackConfig.GetAmmoCap("Heavy")
		local capA = BackpackConfig.GetAmmoCap("AntiMateriel")
		if BackpackService.GetReserveAmmo(player, "Heavy") >= capH and BackpackService.GetReserveAmmo(player, "AntiMateriel") >= capA then
			failReply("Heavy .308 and .50 BMG pouches are already full.")
			return
		end
		if not chargeGold() then
			return
		end
		local addH = BackpackService.AddReserveAmmo(player, "Heavy", 10 * qty)
		local addA = BackpackService.AddReserveAmmo(player, "AntiMateriel", 4 * qty)
		okReply(string.format("Purchased +%d Heavy .308 & +%d .50 BMG (-%d Gold).", addH, addA, totalCost))
	elseif itemId == "BuySuppressor" then
		if WorkbenchService.GetSuppressorShots(player) >= WorkbenchConfig.SuppressorMaxShots then
			failReply("Your Improvised Suppressor is already at full durability (12/12 shots).")
			return
		end
		if not chargeGold() then
			return
		end
		WorkbenchService.SetSuppressorShots(player, WorkbenchConfig.SuppressorMaxShots)
		okReply(string.format("Refilled Improvised Suppressor to %d quiet shots (-%d Gold).", WorkbenchConfig.SuppressorMaxShots, totalCost))
	elseif itemId == "BuyDecoyPack" then
		if not ThrowableService.HasBagRoomFor(player, { "DecoyCan" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		local added = ThrowableService.AddThrowable(player, "DecoyCan", 2 * qty)
		okReply(string.format("Purchased +%d Acoustic Decoy Cans (-%d Gold).", added, totalCost))
	elseif itemId == "BuyAcidVial" then
		if not ThrowableService.HasBagRoomFor(player, { "AcidVial" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		local added = ThrowableService.AddThrowable(player, "AcidVial", 1 * qty)
		okReply(string.format("Purchased +%d Volatile Acid Vial%s (-%d Gold).", added, if added == 1 then "" else "s", totalCost))
	elseif itemId == "BuyShockBomb" then
		if not ThrowableService.HasBagRoomFor(player, { "ShockBomb" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		local added = ThrowableService.AddThrowable(player, "ShockBomb", 1 * qty)
		okReply(string.format("Purchased +%d Stormburst EMP Bomb%s (-%d Gold).", added, if added == 1 then "" else "s", totalCost))
	elseif itemId == "MedRestock" then
		MedicalService.RestockAtStation(player)
		okReply("Restocked Medical Rations (Free).")
	elseif itemId == "TraumaSurgery" then
		if not chargeGold() then
			return
		end
		LimbHealthService.StopBleeding(char)
		LimbHealthService.HealLimbRegion(char, nil, 999.0)
		LimbHealthService.HealVitality(char, 999.0, true)
		hum.Health = hum.MaxHealth
		okReply(string.format("Field Surgeon restored all limbs & vitality (-%d Gold).", totalCost))
	elseif itemId == "BuyEmergencyScrap" then
		if not chargeGold() then
			return
		end
		BackpackService.AddSecuredMaterial(player, "ScrapReceiver_T1", 2 * qty)
		BackpackService.AddSecuredMaterial(player, "TemperedSpring_T1", 1 * qty)
		okReply(string.format("Bought +%d Scrap Receiver & +%d Tempered Spring (-%d Gold).", 2 * qty, qty, totalCost))
	elseif itemId == "BuyAlloyPack" then
		if not chargeGold() then
			return
		end
		BackpackService.AddSecuredMaterial(player, "SalvagedPowder_T1", 2 * qty)
		BackpackService.AddSecuredMaterial(player, "HeavyAlloyBarrel_T2", 1 * qty)
		okReply(string.format("Bought +%d Salvaged Propellant & +%d Heavy .50 Barrel (-%d Gold).", 2 * qty, qty, totalCost))
	elseif itemId == "BuySniperAmmoBox" then
		local cap = BackpackConfig.GetAmmoCap("AntiMateriel")
		if BackpackService.GetReserveAmmo(player, "AntiMateriel") >= cap then
			failReply(string.format(".50 BMG pouch is already full (%d/%d).", cap, cap))
			return
		end
		if not chargeGold() then
			return
		end
		local added = BackpackService.AddReserveAmmo(player, "AntiMateriel", 8 * qty)
		okReply(string.format("Purchased +%d .50 BMG Rounds (-%d Gold).", added, totalCost))
	elseif itemId == "BuyBulkAmmoCrate" then
		local capL = BackpackConfig.GetAmmoCap("Light")
		local capS = BackpackConfig.GetAmmoCap("Shell")
		local capH = BackpackConfig.GetAmmoCap("Heavy")
		if
			BackpackService.GetReserveAmmo(player, "Light") >= capL
			and BackpackService.GetReserveAmmo(player, "Shell") >= capS
			and BackpackService.GetReserveAmmo(player, "Heavy") >= capH
		then
			failReply("All primary ammo pouches are already full.")
			return
		end
		if not chargeGold() then
			return
		end
		local addL = BackpackService.AddReserveAmmo(player, "Light", 36)
		local addS = BackpackService.AddReserveAmmo(player, "Shell", 14)
		local addH = BackpackService.AddReserveAmmo(player, "Heavy", 12)
		okReply(string.format("Bulk crate: +%d Light, +%d Shell, +%d Heavy (-%d Gold).", addL, addS, addH, totalCost))
	elseif itemId == "BuyTrophyTonicKit" then
		if not ThrowableService.HasBagRoomFor(player, { "AcidVial", "DecoyCan" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		local addA = ThrowableService.AddThrowable(player, "AcidVial", 2 * qty)
		local addD = ThrowableService.AddThrowable(player, "DecoyCan", 1 * qty)
		okReply(string.format("Purchased +%d Acid Vials & +%d Decoy (-%d Gold).", addA, addD, totalCost))
	elseif itemId == "BuyBreacherKit" then
		if not ThrowableService.HasBagRoomFor(player, { "DecoyCan", "AcidVial", "ShockBomb" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		ThrowableService.AddThrowable(player, "DecoyCan", 2)
		ThrowableService.AddThrowable(player, "AcidVial", 1)
		ThrowableService.AddThrowable(player, "ShockBomb", 1)
		okReply(string.format("Purchased Breacher Kit: +2 Decoy, +1 Acid, +1 EMP (-%d Gold).", totalCost))
	elseif itemId == "BuyBandagePack" then
		if not MedicalService.HasBagRoomFor(player, { "Bandage" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		MedicalService.AddItem(player, "Bandage", 3 * qty)
		okReply(string.format("Purchased +%d Bandages (-%d Gold).", 3 * qty, totalCost))
	elseif itemId == "BuySplintPack" then
		if not MedicalService.HasBagRoomFor(player, { "Splint" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		MedicalService.AddItem(player, "Splint", 2 * qty)
		okReply(string.format("Purchased +%d Splints (-%d Gold).", 2 * qty, totalCost))
	elseif itemId == "BuyMedkitPack" then
		if not MedicalService.HasBagRoomFor(player, { "FieldMedkit" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		MedicalService.AddItem(player, "FieldMedkit", 1 * qty)
		okReply(string.format("Purchased +%d Field Medkit%s (-%d Gold).", qty, if qty == 1 then "" else "s", totalCost))
	elseif itemId == "BuyCombatTraumaPack" then
		if not MedicalService.HasBagRoomFor(player, { "Bandage", "Splint", "FieldMedkit" }) then
			failReply("Your bag is full. Drop something or store materials in the shelter.")
			return
		end
		if not chargeGold() then
			return
		end
		MedicalService.AddItem(player, "Bandage", 3)
		MedicalService.AddItem(player, "Splint", 2)
		MedicalService.AddItem(player, "FieldMedkit", 1)
		okReply(string.format("Combat Trauma Pack: +3 Bandage, +2 Splint, +1 Medkit (-%d Gold).", totalCost))
	elseif itemId == "BuyPowderCrate" then
		if not chargeGold() then
			return
		end
		BackpackService.AddSecuredMaterial(player, "SalvagedPowder_T1", 3 * qty)
		okReply(string.format("Bought +%d Salvaged Powder (-%d Gold).", 3 * qty, totalCost))
	elseif itemId == "BuyRefinedResinPack" then
		if not chargeGold() then
			return
		end
		BackpackService.AddSecuredMaterial(player, "DistilledBioResin_R1", 2 * qty)
		okReply(string.format("Bought +%d Distilled Bio-Resin (-%d Gold).", 2 * qty, totalCost))
	elseif itemId == "BuyMoltenAlloyPack" then
		if not chargeGold() then
			return
		end
		BackpackService.AddSecuredMaterial(player, "MoltenScrapAlloy_R2", 2 * qty)
		okReply(string.format("Bought +%d Molten Scrap Alloy (-%d Gold).", 2 * qty, totalCost))
	elseif itemId == "BuyWeaponBlankPack" then
		if not chargeGold() then
			return
		end
		BackpackService.AddSecuredMaterial(player, "MoldedWeaponBlank_R2", 1 * qty)
		BackpackService.AddSecuredMaterial(player, "RefinedBioPolymer_R2", 1 * qty)
		okReply(string.format("Bought +%d Weapon Blank & +%d Bio-Polymer (-%d Gold).", qty, qty, totalCost))
	elseif itemId == "SellBandages" then
		local sold = 0
		for _ = 1, qty do
			if MedicalService.TryConsumeItem(player, "Bandage", 3) then
				BountyCrimeService.AddGold(player, 20)
				sold += 1
			else
				break
			end
		end
		if sold <= 0 then
			failReply("Need at least 3 Bandages to sell.")
			return
		end
		okReply(string.format("Sold %dx Bandages for +%d Gold.", sold * 3, sold * 20))
	elseif itemId == "SellSplints" then
		local sold = 0
		for _ = 1, qty do
			if MedicalService.TryConsumeItem(player, "Splint", 2) then
				BountyCrimeService.AddGold(player, 25)
				sold += 1
			else
				break
			end
		end
		if sold <= 0 then
			failReply("Need at least 2 Splints to sell.")
			return
		end
		okReply(string.format("Sold %dx Splints for +%d Gold.", sold * 2, sold * 25))
	elseif itemId == "SellMedkit" then
		local sold = 0
		for _ = 1, qty do
			if MedicalService.TryConsumeItem(player, "FieldMedkit", 1) then
				BountyCrimeService.AddGold(player, 45)
				sold += 1
			else
				break
			end
		end
		if sold <= 0 then
			failReply("Need at least 1 Field Medkit to sell.")
			return
		end
		okReply(string.format("Sold %dx Field Medkit%s for +%d Gold.", sold, if sold == 1 then "" else "s", sold * 45))
	elseif itemId == "SellBioMedMaterial" then
		sellBankedFromWhitelist({
			AcidGland_T1 = true,
			AcidGland_T2 = true,
			StalkerSinew_T1 = true,
			StalkerTendon_T1 = true,
			CrawlerBileGland_T2 = true,
			DistilledBioResin_R1 = true,
		}, "No bio-med materials in your stash to sell.", "Bio-Med Material")
	elseif itemId == "SellAmmoScrap" then
		sellBankedFromWhitelist({
			SalvagedPowder_T1 = true,
			TemperedSpring_T1 = true,
			ScrapReceiver_T1 = true,
			HeavyAlloyBarrel_T2 = true,
		}, "No ammo scrap materials in your stash to sell.", "Ammo Scrap")
	elseif itemId == "SellOrdnanceParts" then
		sellBankedFromWhitelist({
			AcidGland_T1 = true,
			AcidGland_T2 = true,
			CrawlerBileGland_T2 = true,
			VocalSac_T1 = true,
			BehemothReactor_T2 = true,
			ApexFurnaceCore_T3 = true,
		}, "No acid or EMP bio parts in your stash to sell.", "Ordnance Part")
	elseif itemId == "SellWeaponScrap" then
		sellBankedFromWhitelist({
			ScrapReceiver_T1 = true,
			TemperedSpring_T1 = true,
			HeavyAlloyBarrel_T2 = true,
			MoltenScrapAlloy_R2 = true,
			MoldedWeaponBlank_R2 = true,
			VolcanicSlagBarrel_T3 = true,
		}, "No weapon metal scrap in your stash to sell.", "Weapon Metal")
	elseif itemId == "SellArmoryTechParts" then
		sellBankedFromWhitelist({
			HeavyAlloyBarrel_T2 = true,
			BehemothReactor_T2 = true,
			BehemothCoreShard_T2 = true,
			StalkerCore_T1 = true,
			StabilizedReactorCell_R2 = true,
			ApexFurnaceCore_T3 = true,
		}, "No armory tech or core parts in your stash to sell.", "Armory Tech Part")
	elseif itemId == "SellRefinedParts" then
		sellBankedFromWhitelist({
			DistilledBioResin_R1 = true,
			MoltenScrapAlloy_R2 = true,
			RefinedBioPolymer_R2 = true,
			MoldedWeaponBlank_R2 = true,
			StabilizedReactorCell_R2 = true,
			VolcanicAlloyIngot_R3 = true,
		}, "No refined components in your stash to sell.", "Refined Component")
	elseif itemId == "SellCityScrap" then
		BackpackService.BankUnsecuredSalvage(player, true)
		local soldCount = 0
		local earnedGold = 0
		for _ = 1, qty do
			local snap = BackpackService.GetSnapshot(player)
			local chosenMat: string? = nil
			local chosenGold = 0
			for _, matId in BackpackConfig.MaterialsOrder do
				local count = snap.MonsterLoot[matId] or 0
				local def = BackpackConfig.GetMaterialDef(matId)
				if count > 0 and def and def.OriginKind == "City" then
					chosenMat = matId
					chosenGold = def.SellGold
					break
				end
			end
			if not chosenMat then
				break
			end
			if BackpackService.ConsumeMaterials(player, { [chosenMat] = 1 }) then
				BountyCrimeService.AddGold(player, chosenGold)
				soldCount += 1
				earnedGold += chosenGold
			end
		end
		if soldCount <= 0 then
			failReply("No city scrap in your stash to sell.")
			return
		end
		okReply(string.format("Sold %dx City Scrap for +%d Gold.", soldCount, earnedGold))
	elseif itemId == "ClearWantedAmnesty" then
		if not BountyCrimeService.IsWanted(player) then
			failReply("You have no active Wanted bounty to clear.")
			return
		end
		if not chargeGold() then
			return
		end
		BountyCrimeService.ClearWantedBounty(player)
		okReply(string.format("Warden Amnesty paid: Wanted status & bounty cleared (-%d Gold).", totalCost))
	elseif itemId == "SellMonsterTrophy" then
		BackpackService.BankUnsecuredSalvage(player, true)
		local soldCount = 0
		local earnedGold = 0
		for _ = 1, qty do
			local snap = BackpackService.GetSnapshot(player)
			local chosenMat: string? = nil
			local chosenGold = 0
			for _, matId in BackpackConfig.MaterialsOrder do
				local count = snap.MonsterLoot[matId] or 0
				local def = BackpackConfig.GetMaterialDef(matId)
				if count > 0 and def and def.OriginKind == "Bio" then
					chosenMat = matId
					chosenGold = def.SellGold
					break
				end
			end
			if not chosenMat then
				break
			end
			if BackpackService.ConsumeMaterials(player, { [chosenMat] = 1 }) then
				BountyCrimeService.AddGold(player, chosenGold)
				soldCount += 1
				earnedGold += chosenGold
			end
		end
		if soldCount <= 0 then
			failReply("No monster bio parts in your stash to sell.")
			return
		end
		okReply(string.format("Sold %dx Monster Part%s for +%d Gold.", soldCount, if soldCount == 1 then "" else "s", earnedGold))
	end
end

function ShelterStoreService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes

	local act, syn = ShelterStoreConfig.EnsureRemotes(survivalRemotes.Folder)
	actionRemote = act
	syncRemote = syn

	task.defer(function()
		local existing = Workspace:FindFirstChild(ShelterStoreConfig.NpcFolderName)
		if existing then
			existing:Destroy()
		end
		local npcFolder = Instance.new("Folder")
		npcFolder.Name = ShelterStoreConfig.NpcFolderName
		npcFolder.Parent = Workspace

		for idx, def in ShelterStoreConfig.Npcs do
			spawnShopkeeperNpc(npcFolder, def, idx)
		end
	end)

	act.OnServerEvent:Connect(function(player: Player, cmd: unknown, arg1: unknown, arg2: unknown, arg3: unknown)
		if not player.Parent or typeof(cmd) ~= "string" then
			return
		end
		local now = os.clock()
		if lastActionClock[player] and (now - lastActionClock[player]) < 0.18 then
			return
		end
		lastActionClock[player] = now

		if cmd == "Purchase" and typeof(arg1) == "string" then
			local qty = if typeof(arg2) == "number" then arg2 else 1
			local shopId = if typeof(arg3) == "string" then arg3 else ""
			handlePurchase(player, arg1, qty, shopId)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastActionClock[player] = nil
	end)
end

return ShelterStoreService
