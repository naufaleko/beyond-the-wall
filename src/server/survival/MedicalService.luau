--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local TutorialConfig = require(SurvivalShared:WaitForChild("TutorialConfig"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type LimbRegion = LimbTypes.LimbRegion
type MedicalItemId = SurvivalTypes.MedicalItemId
type MedicalItemDef = SurvivalTypes.MedicalItemDef
type MedicalCounts = SurvivalTypes.MedicalCounts
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

local ATTR = SurvivalTypes.Attributes
local REFILL_TICK_SEC = 1.0

local MedicalService = {}

local counts: { [Player]: MedicalCounts } = {}
local lastUseAt: { [Player]: { [string]: number } } = {}
local actionSeqByPlayer: { [Player]: number } = {}
local shelterRationCallback: ((player: Player) -> number)? = nil
local remotes: SurvivalRemoteBundle? = nil
local started = false

function MedicalService.SetShelterRationCallback(cb: (player: Player) -> number)
	shelterRationCallback = cb
end

local function clearMedicalAction(userChar: Model)
	if not userChar.Parent then
		return
	end
	userChar:SetAttribute(ATTR.MedicalActionItem, "")
	userChar:SetAttribute(ATTR.MedicalActionEndsAt, 0.0)
	local existingProp = userChar:FindFirstChild("ActiveMedicalProp")
	if existingProp then
		existingProp:Destroy()
	end
end

local function createStartingCounts(): MedicalCounts
	return {
		Bandage = MedicalConfig.Items.Bandage.StartingCount,
		Splint = MedicalConfig.Items.Splint.StartingCount,
		FieldMedkit = MedicalConfig.Items.FieldMedkit.StartingCount,
	}
end

local function getCounts(player: Player): MedicalCounts
	local existing = counts[player]
	if existing then
		return existing
	end
	local fresh = createStartingCounts()
	counts[player] = fresh
	return fresh
end

local function readCount(c: MedicalCounts, itemId: MedicalItemId): number
	if itemId == "Bandage" then
		return c.Bandage
	elseif itemId == "Splint" then
		return c.Splint
	end
	return c.FieldMedkit
end

local function writeCount(c: MedicalCounts, itemId: MedicalItemId, value: number)
	if itemId == "Bandage" then
		c.Bandage = value
	elseif itemId == "Splint" then
		c.Splint = value
	else
		c.FieldMedkit = value
	end
end

local function toast(player: Player, category: string, message: string)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

-- Counts live on the Player (not the character) so they survive respawn; HUD reads both the attributes and the remote
local function syncCounts(player: Player)
	local c = getCounts(player)
	player:SetAttribute(ATTR.MedicalBandageCount, c.Bandage)
	player:SetAttribute(ATTR.MedicalSplintCount, c.Splint)
	player:SetAttribute(ATTR.MedicalMedkitCount, c.FieldMedkit)
	local bundle = remotes
	if bundle and player.Parent then
		bundle.MedicalUse:FireClient(player, {
			Bandage = c.Bandage,
			Splint = c.Splint,
			FieldMedkit = c.FieldMedkit,
		})
	end
end

function MedicalService.GetCounts(player: Player): MedicalCounts
	local c = getCounts(player)
	return {
		Bandage = c.Bandage,
		Splint = c.Splint,
		FieldMedkit = c.FieldMedkit,
	}
end

local function getEffectiveMaxCount(player: Player, def: MedicalItemDef): number
	if def.Id == "Bandage" or def.Id == "Splint" then
		return def.MaxCount + MasteryService.GetBonuses(player).MedCapacityBonus
	end
	return def.MaxCount
end

-- Checks free bag slots via player attributes to avoid circular require with BackpackService.
function MedicalService.HasBagRoomFor(player: Player, itemIds: { MedicalItemId }): boolean
	local c = getCounts(player)
	local counted: { [string]: boolean } = {}
	local neededSlots = 0
	for _, itemId in itemIds do
		if not counted[itemId] and MedicalConfig.GetItem(itemId) ~= nil then
			counted[itemId] = true
			if readCount(c, itemId) <= 0 then
				neededSlots += 1
			end
		end
	end
	if neededSlots <= 0 then
		return true
	end
	local used = player:GetAttribute(BackpackConfig.BagUsedAttribute)
	local cap = player:GetAttribute(BackpackConfig.BagCapacityAttribute)
	if typeof(used) ~= "number" or typeof(cap) ~= "number" or cap <= 0 then
		return true
	end
	return (cap - used) >= neededSlots
end

function MedicalService.AddItem(player: Player, itemId: MedicalItemId, amount: number)
	local def = MedicalConfig.GetItem(itemId)
	if not def or amount == 0 then
		return
	end
	local c = getCounts(player)
	writeCount(c, itemId, math.clamp(readCount(c, itemId) + math.floor(amount), 0, getEffectiveMaxCount(player, def)))
	syncCounts(player)
end

function MedicalService.TryConsumeItem(player: Player, itemId: MedicalItemId, amount: number): boolean
	local qty = math.floor(amount)
	if qty <= 0 then
		return false
	end
	local c = getCounts(player)
	local current = readCount(c, itemId)
	if current < qty then
		return false
	end
	writeCount(c, itemId, current - qty)
	syncCounts(player)
	return true
end

local function isAlive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function getRootPosition(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("UpperTorso")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

-- Optional ally target from the client; falls back to self when missing, invalid, or out of reach
local function resolveTarget(userChar: Model, rawTarget: unknown, def: MedicalItemDef): Model
	if typeof(rawTarget) ~= "Instance" or not rawTarget:IsA("Model") or rawTarget == userChar then
		return userChar
	end
	local target = rawTarget :: Model
	if not target:IsDescendantOf(Workspace) or not LimbHealthService.IsTracked(target) or not isAlive(target) then
		return userChar
	end
	local userPos = getRootPosition(userChar)
	local targetPos = getRootPosition(target)
	if not userPos or not targetPos or (userPos - targetPos).Magnitude > def.AllyRangeStuds then
		return userChar
	end
	return target
end

local function getWoundRegion(target: Model): LimbRegion?
	local rawLimb = target:GetAttribute(LimbConfig.WoundLimbAttribute)
	if typeof(rawLimb) ~= "string" or rawLimb == "" then
		return nil
	end
	local def = LimbConfig.GetDefinition(rawLimb)
	return if def then def.Region else nil
end

local function applyItem(user: Player, itemId: MedicalItemId, def: MedicalItemDef, target: Model): boolean
	local applied = false

	if def.StopsBleeding and LimbHealthService.StopBleeding(target) then
		applied = true
	end

	local bonuses = MasteryService.GetBonuses(user)
	if def.HealsBrokenLegs or (itemId == "FieldMedkit" and bonuses.MedkitHealsBrokenLegs) then
		local amount = def.LimbHealAmount + bonuses.SplintHealBonus
		local healedLeft = LimbHealthService.HealLimbRegion(target, "LeftLeg", amount)
		local healedRight = LimbHealthService.HealLimbRegion(target, "RightLeg", amount)
		applied = applied or healedLeft or healedRight
		if itemId == "FieldMedkit" then
			applied = LimbHealthService.HealLimbRegion(target, nil, def.LimbHealAmount) or applied
		end
	elseif def.LimbHealAmount > 0 then
		-- Bandage dresses the active wound's region; the Field Medkit treats every intact limb
		local region: LimbRegion? = if itemId == "Bandage" then getWoundRegion(target) else nil
		if LimbHealthService.HealLimbRegion(target, region, def.LimbHealAmount) then
			applied = true
		end
	end

	if def.VitalityRestore > 0 and LimbHealthService.HealVitality(target, def.VitalityRestore * bonuses.MedHealMult, true) then
		applied = true
	end

	return applied
end

function MedicalService.UseItem(user: Player, itemId: MedicalItemId, rawTarget: unknown)
	local userChar = user.Character
	if not userChar or not isAlive(userChar) then
		return
	end
	local def = MedicalConfig.GetItem(itemId)
	if not def then
		return
	end

	if
		userChar:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or userChar:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
	then
		toast(user, "Danger", "You are too badly hurt to treat anyone. Wait for an ally to revive you.")
		return
	end
	if userChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		toast(user, "Info", "Get your balance back before using medical items.")
		return
	end
	if userChar:GetAttribute(ATTR.CarvingMonster) == true then
		return
	end
	local activeMedEnds = userChar:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(activeMedEnds) == "number" and Workspace:GetServerTimeNow() < activeMedEnds then
		return
	end

	local c = getCounts(user)
	if readCount(c, itemId) <= 0 then
		toast(user, "Info", string.format("No %s left. Restock inside the Safe Shelter.", def.DisplayName))
		return
	end

	-- Silent cooldown reject: the HUD key is easy to mash and a toast per press would flood the stack
	local now = os.clock()
	local perItem = lastUseAt[user]
	if not perItem then
		perItem = {}
		lastUseAt[user] = perItem
	end
	if now - (perItem[itemId] or -math.huge) < def.CooldownSec then
		return
	end

	local target = resolveTarget(userChar, rawTarget, def)
	local treated = applyItem(user, itemId, def, target)
	-- If a tutorial practice wound disappeared for any reason, restore it so the step stays completable.
	if
		not treated
		and target == userChar
		and user:GetAttribute(TutorialConfig.PauseShelterHealAttribute) == true
		and (itemId == "Bandage" or itemId == "Splint")
	then
		LimbHealthService.StopBleeding(userChar)
		if itemId == "Bandage" then
			LimbHealthService.ApplyLimbDamage(userChar, "LeftLowerArm", 30)
			userChar:SetAttribute(LimbConfig.WoundLimbAttribute, "LeftLowerArm")
		else
			LimbHealthService.ApplyLimbDamage(userChar, "LeftLowerLeg", 220)
		end
		LimbHealthService.ClearPlayerCombatTag(user)
		treated = applyItem(user, itemId, def, target)
	end
	if not treated then
		if def.HealsBrokenLegs and LimbHealthService.HasSeveredLimb(target, nil) then
			toast(user, "Info", "A Splint cannot fix a severed limb.")
		else
			toast(user, "Info", string.format("Nothing to treat with a %s right now.", def.DisplayName))
		end
		return
	end

	perItem[itemId] = now
	writeCount(c, itemId, readCount(c, itemId) - 1)
	syncCounts(user)
	MasteryService.AddXp(user, "Medic", def.MedicXpReward)

	-- Holster any held weapon (including special weapons) before playing medical animation & prop weld.
	local userHum = userChar:FindFirstChildOfClass("Humanoid")
	if userHum then
		userHum:UnequipTools()
	end

	local animDur = (MedicalConfig.ActionAnim.Durations :: { [string]: number })[itemId] or 1.60
	local nextSeq = (actionSeqByPlayer[user] or 0) + 1
	actionSeqByPlayer[user] = nextSeq
	userChar:SetAttribute(ATTR.MedicalActionItem, itemId)
	userChar:SetAttribute(ATTR.MedicalActionEndsAt, Workspace:GetServerTimeNow() + animDur)
	userChar:SetAttribute(ATTR.MedicalActionSeq, nextSeq)

	-- Attach the 3D medical item prop to the exact animated hand with a WeldConstraint.
	task.spawn(function()
		if not userChar.Parent or userChar:GetAttribute(ATTR.MedicalActionSeq) ~= nextSeq then
			return
		end
		local rightHand = userChar:FindFirstChild("RightHand")
		local leftHand = userChar:FindFirstChild("LeftHand")
		local rightOk = rightHand ~= nil and rightHand:IsA("BasePart") and rightHand:GetAttribute("LimbSevered") ~= true
		local leftOk = leftHand ~= nil and leftHand:IsA("BasePart") and leftHand:GetAttribute("LimbSevered") ~= true
		local handPart: BasePart? = nil
		if itemId == "FieldMedkit" then
			if leftOk then
				handPart = leftHand :: BasePart
			elseif rightOk then
				handPart = rightHand :: BasePart
			end
		else
			if rightOk then
				handPart = rightHand :: BasePart
			elseif leftOk then
				handPart = leftHand :: BasePart
			end
		end
		if not handPart then
			return
		end

		local existingProp = userChar:FindFirstChild("ActiveMedicalProp")
		if existingProp then
			existingProp:Destroy()
		end

		local template = CloudModelLoader.FindTemplate(itemId)
		if not template then
			return
		end
		local cloned = template:Clone()
		local meshPart: BasePart? = if cloned:IsA("BasePart")
			then cloned
			else cloned:FindFirstChildWhichIsA("BasePart", true)
		if not meshPart or not handPart.Parent or userChar:GetAttribute(ATTR.MedicalActionSeq) ~= nextSeq then
			cloned:Destroy()
			return
		end

		CloudModelLoader.ApplyPbrToPart(meshPart, itemId)

		local scale = if itemId == "Bandage" then 0.65 elseif itemId == "Splint" then 0.72 else 0.68
		meshPart.Name = "ActiveMedicalProp"
		meshPart.Size = meshPart.Size * scale
		meshPart.CanCollide = false
		meshPart.CanQuery = false
		meshPart.CanTouch = false
		meshPart.Massless = true
		meshPart.Anchored = false
		meshPart.CFrame = if itemId == "FieldMedkit" and handPart == leftHand
			then handPart.CFrame * CFrame.new(0.14, -0.20, -0.14) * CFrame.Angles(0, math.pi * 0.5, 0)
			else handPart.CFrame * CFrame.new(0, -0.22, -0.22) * CFrame.Angles(0, math.pi, 0)
		meshPart.Parent = userChar
		if cloned ~= meshPart then
			cloned:Destroy()
		end

		local w = Instance.new("WeldConstraint")
		w.Part0 = handPart
		w.Part1 = meshPart
		w.Parent = meshPart

		local ragConn: RBXScriptConnection? = nil
		ragConn = userChar:GetAttributeChangedSignal("ActiveRagdollMode"):Connect(function()
			if userChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
				if ragConn then
					ragConn:Disconnect()
					ragConn = nil
				end
				if userChar:GetAttribute(ATTR.MedicalActionSeq) == nextSeq then
					clearMedicalAction(userChar)
				end
			end
		end)

		task.delay(animDur, function()
			if ragConn then
				ragConn:Disconnect()
				ragConn = nil
			end
			if userChar.Parent and userChar:GetAttribute(ATTR.MedicalActionSeq) == nextSeq then
				clearMedicalAction(userChar)
			elseif meshPart.Parent then
				meshPart:Destroy()
			end
		end)
	end)

	if target == userChar then
		toast(user, "Medical", string.format("%s used. %d left.", def.DisplayName, readCount(c, itemId)))
	else
		local targetPlayer = Players:GetPlayerFromCharacter(target)
		local targetName = if targetPlayer then targetPlayer.DisplayName else target.Name
		toast(user, "Medical", string.format("You treated %s with a %s.", targetName, def.DisplayName))
		if targetPlayer then
			toast(targetPlayer, "Medical", string.format("%s treated you with a %s.", user.DisplayName, def.DisplayName))
		end
	end
end

local function refillCountsToStarting(player: Player, c: MedicalCounts): boolean
	local caps = MedicalConfig.ShelterRestockCaps
	local bTarget = caps.Bandage
	local sTarget = caps.Splint
	local mTarget = caps.FieldMedkit
	local changed = false
	if c.Bandage < bTarget then
		c.Bandage = bTarget
		changed = true
	end
	if c.Splint < sTarget then
		c.Splint = sTarget
		changed = true
	end
	if c.FieldMedkit < mTarget then
		c.FieldMedkit = mTarget
		changed = true
	end
	return changed
end

local function refillInShelter()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if not char or not ZoneService.GetCharacterZone(char).RefillsMedical then
			continue
		end
		if refillCountsToStarting(player, getCounts(player)) then
			syncCounts(player)
			toast(player, "Safe", "Emergency medical ration restocked (max 2 Bandage, 1 Splint).")
		end
		if shelterRationCallback then
			pcall(shelterRationCallback, player)
		end
	end
end

function MedicalService.RestockAtStation(player: Player): boolean
	if not player.Parent then
		return false
	end
	local char = player.Character
	if not char or not ZoneService.GetCharacterZone(char).RefillsMedical then
		toast(player, "Danger", "Medical restock requires Safe Shelter.")
		return false
	end
	local changed = refillCountsToStarting(player, getCounts(player))
	local ammoGranted = if shelterRationCallback then shelterRationCallback(player) else 0
	if changed then
		syncCounts(player)
		toast(player, "Safe", "Emergency medical ration restocked (2 Bandage, 1 Splint).")
	elseif ammoGranted <= 0 then
		if player:GetAttribute(TutorialConfig.RestockStepAttribute) == true then
			toast(player, "Info", "You are already stocked.")
		else
			toast(player, "Info", "Shelter emergency ration limit reached (scavenge beyond wall for more).")
		end
	end
	return changed or ammoGranted > 0
end

function MedicalService.ExportProfileData(player: Player): { [string]: number }
	local c = getCounts(player)
	return {
		Bandage = c.Bandage,
		Splint = c.Splint,
		FieldMedkit = c.FieldMedkit,
	}
end

function MedicalService.ApplyProfileData(player: Player, rawData: unknown)
	local fresh = createStartingCounts()
	if type(rawData) == "table" then
		local data = rawData :: { [string]: any }
		for _, itemId: MedicalItemId in { "Bandage", "Splint", "FieldMedkit" } do
			local def = MedicalConfig.GetItem(itemId)
			local rawVal = data[itemId]
			if def and type(rawVal) == "number" and rawVal == rawVal then
				local clamped = math.clamp(math.floor(rawVal), 0, getEffectiveMaxCount(player, def))
				writeCount(fresh, itemId, clamped)
			end
		end
	end
	counts[player] = fresh
	syncCounts(player)
end

function MedicalService.CleanupPlayer(player: Player)
	counts[player] = nil
	lastUseAt[player] = nil
	actionSeqByPlayer[player] = nil
end

function MedicalService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotes = survivalRemotes
	CloudModelLoader.PreloadKeys({ "Bandage", "Splint", "FieldMedkit" })

	survivalRemotes.MedicalUse.OnServerEvent:Connect(function(player: Player, rawItemId: unknown, rawTarget: unknown)
		if rawItemId == "Cancel" then
			if player.Character then
				clearMedicalAction(player.Character)
			end
			return
		end
		if not MedicalConfig.IsValidItemId(rawItemId) then
			return
		end
		MedicalService.UseItem(player, rawItemId :: MedicalItemId, rawTarget)
	end)

	local function bindPlayer(player: Player)
		getCounts(player)
		syncCounts(player)
		player.CharacterAdded:Connect(function()
			task.delay(1.0, syncCounts, player)
		end)
	end
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		task.delay(20.0, function()
			if not player.Parent then
				MedicalService.CleanupPlayer(player)
			end
		end)
	end)

	local accum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < REFILL_TICK_SEC then
			return
		end
		accum = 0.0
		refillInShelter()
	end)
end

return MedicalService
