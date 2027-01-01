--!strict

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActiveRagdollController = require(Shared:WaitForChild("ActiveRagdollController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))

local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local DuelCombatService = require(script.Parent:WaitForChild("DuelCombatService"))
local MeleeService = require(script.Parent:WaitForChild("MeleeService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

export type InitializeDuelistCallback = (npcModel: Model) -> ()

type GuardDirection = DuelConfig.GuardDirection
type WanderPhase = "IdlePause" | "ComputingPath" | "Walking"

type DuelistSlot = {
	SlotName: string,
	HomeOffset: Vector3,
	RandomSpawnRadius: number,
	IsDummy: boolean,
	Model: Model?,
	Controller: ActiveRagdollController.ActiveRagdollController?,
	SlotConnections: { RBXScriptConnection },
	NextGuardAt: number,
	NextAttackAt: number,
	StrafeSign: number,
	NextStrafeFlipAt: number,
	RespawnQueued: boolean,
	WanderAnchor: Vector3,
	WanderPhase: WanderPhase,
	NextDecisionAt: number,
	Waypoints: { Vector3 },
	WaypointIndex: number,
	PathGen: number,
	GoalDeadline: number,
	LastMoveToRefreshAt: number,
	LastProgressCheckAt: number,
	LastProgressPos: Vector3,
	WasInCombat: boolean,
}

local NpcDuelistService = {}

local ATTR = SurvivalTypes.Attributes
local DUELIST_SPECS = table.freeze({
	-- Front-gate bandits removed; bandits now scatter randomly in Ring 1 / Ring 2 outside SafeShelter
	{ SlotName = "Bandit Scavenger A", HomeOffset = Vector3.new(-165, 0, -180), RandomSpawnRadius = 95.0, IsDummy = false },
	{ SlotName = "Bandit Scavenger B", HomeOffset = Vector3.new(175, 0, -195), RandomSpawnRadius = 95.0, IsDummy = false },
	{ SlotName = "Bandit Scavenger C", HomeOffset = Vector3.new(-280, 0, -680), RandomSpawnRadius = 120.0, IsDummy = false },
	{ SlotName = "Bandit Scavenger D", HomeOffset = Vector3.new(420, 0, -1250), RandomSpawnRadius = 135.0, IsDummy = false },
	-- Stationary unarmed training dummy outside the North Gate
	{ SlotName = "Duel Test Dummy", HomeOffset = Vector3.new(-30, 0, -24), RandomSpawnRadius = 0.0, IsDummy = true },
})

local ENGAGE_RADIUS = 26.0
local IDEAL_DUEL_DIST = 5.8
local DUELIST_WANDER_SPEED = 8.5
local DUELIST_WALK_SPEED = 11.0
local WANDER_MIN_RADIUS = 12.0
local WANDER_MAX_RADIUS = 40.0
local IDLE_PAUSE_MIN = 1.4
local IDLE_PAUSE_MAX = 3.2
local WAYPOINT_REACH_DIST = 3.2
local RESPAWN_DELAY_SEC = 6.0
local DUMMY_RESPAWN_DELAY_SEC = 3.5

local banditRng = Random.new()

local BANDIT_AREA_OFFSETS: { Vector3 } = table.freeze({
	Vector3.new(-165, 0, -180), -- Ring 1 West Perimeter
	Vector3.new(175, 0, -195), -- Ring 1 East Perimeter
	Vector3.new(-280, 0, -680), -- Ring 1 Tollway South-West
	Vector3.new(310, 0, -760), -- Ring 1 / Condet Edge
	Vector3.new(-340, 0, -1240), -- Ring 2 Pejaten
	Vector3.new(420, 0, -1250), -- Ring 2 Balekambang
})

local started = false
local templateSourcePlayer: Player? = nil
local initCallback: InitializeDuelistCallback? = nil
local slots: { DuelistSlot } = {}

local function hasAnimationConstraintRig(model: Model): boolean
	local lower = model:FindFirstChild("LowerTorso")
	if not lower then
		return false
	end
	local root = lower:FindFirstChild("Root")
	return root ~= nil and root:IsA("AnimationConstraint")
end

local function stripRuntimeArtifacts(model: Model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("NoCollisionConstraint") or desc:IsA("Tool") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc:SetAttribute("LimbHealth", nil)
			desc:SetAttribute("LimbMaxHealth", nil)
			desc:SetAttribute("LimbStatus", nil)
			desc:SetAttribute("LimbJointName", nil)
			desc.Anchored = false
		elseif desc:IsA("AnimationConstraint") then
			desc.IsKinematic = true
			desc.Transform = CFrame.identity
			desc.Enabled = true
		end
	end
	model:SetAttribute("LimbHealthTracked", nil)
	model:SetAttribute(RagdollConfig.SessionAttributeName, nil)
	model:SetAttribute(RagdollConfig.ModeAttributeName, nil)
	model:SetAttribute(RagdollConfig.SimulatedLimpAttributeName, nil)
	model:SetAttribute(RagdollConfig.PhysicalWeightsAttributeName, nil)
	-- Clear cloned player Shared.AlsController attributes so ActiveRagdollController ALS & Terrain Foot IK activate on Bandits
	model:SetAttribute("ALSStance", nil)
	model:SetAttribute("ALSSprinting", nil)
	model:SetAttribute("ALSTurning", nil)
	model:SetAttribute("ALSTurnCount", nil)
	model:SetAttribute("ALSStepMat", nil)
	model:SetAttribute("ALSStepCount", nil)
	model:SetAttribute("ALSSlopeGrade", nil)
	model:SetAttribute("MMClip", nil)
	model:SetAttribute("MMPhase", nil)
	model:SetAttribute("MMCost", nil)
	model:SetAttribute("MMMeasured", nil)
	model:SetAttribute("SurvivalIsWalkToggled", nil)
	model:SetAttribute("SurvivalProneToggled", nil)
end

local function findGateAnchor(): Vector3
	if Workspace.Terrain:CountCells() > 1000 then
		return ZoneConfig.FallbackLayout.GateWorldPos
	end
	local origin = Vector3.new(0, 1, 0)
	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		origin = spawnLoc.Position
	else
		for _, desc in Workspace:GetDescendants() do
			if desc:IsA("SpawnLocation") then
				origin = desc.Position
				break
			end
		end
	end
	return origin + ZoneConfig.FallbackLayout.GateOffset
end

local function computeGroundedCFrame(worldXZ: Vector3, npcModel: Model): CFrame
	local hum = npcModel:FindFirstChildOfClass("Humanoid")
	local root = npcModel:FindFirstChild("HumanoidRootPart")
	local hipHeight = if hum then math.max(hum.HipHeight, 1.5) else 2.0
	local rootHalfY = if root and root:IsA("BasePart") then root.Size.Y * 0.5 else 1.0
	local offsetY = hipHeight + rootHalfY + 0.15

	local excludes: { Instance } = { npcModel }
	local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zFolder then
		table.insert(excludes, zFolder)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	local castStartY = math.max(worldXZ.Y + 180.0, 420.0)
	local hit = Workspace:Raycast(Vector3.new(worldXZ.X, castStartY, worldXZ.Z), Vector3.new(0, -560, 0), params)
	local groundY = if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide)
		then hit.Position.Y
		elseif Workspace.Terrain:CountCells() > 1000 then JakartaTerrainData.SampleHeight(worldXZ.X, worldXZ.Z)
		else worldXZ.Y
	return CFrame.new(Vector3.new(worldXZ.X, groundY + offsetY, worldXZ.Z))
end

local function buildEnvironmentFilter(npcModel: Model): { Instance }
	local exclude: { Instance } = { npcModel }
	local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zFolder then
		table.insert(exclude, zFolder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	return exclude
end

local function pickRandomBanditSpawnXZ(anchorWorld: Vector3, maxScatterRadius: number, gatePos: Vector3): Vector3
	if maxScatterRadius <= 1.0 then
		return anchorWorld
	end

	local hasJakartaTerrain = Workspace.Terrain:CountCells() > 1000
	local excludes: { Instance } = {}
	local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zFolder then
		table.insert(excludes, zFolder)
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

	local minR = math.min(24.0, maxScatterRadius * 0.25)
	for _ = 1, 16 do
		local angle = banditRng:NextNumber(0.0, math.pi * 2.0)
		local dist = banditRng:NextNumber(minR, maxScatterRadius)
		local candX = anchorWorld.X + math.cos(angle) * dist
		local candZ = anchorWorld.Z + math.sin(angle) * dist
		local probe = Vector3.new(candX, anchorWorld.Y, candZ)

		local zone = ZoneService.GetZoneAt(probe)
		if zone.Id == "SafeShelter" or zone.WatchtowerProtected then
			continue
		end
		if (Vector3.new(candX - gatePos.X, 0, candZ - gatePos.Z)).Magnitude < 85.0 then
			continue
		end

		local terrainY = if hasJakartaTerrain then JakartaTerrainData.SampleHeight(candX, candZ) else anchorWorld.Y
		local castStartY = math.max(terrainY + 180.0, 420.0)
		local hit = Workspace:Raycast(Vector3.new(candX, castStartY, candZ), Vector3.new(0, -560, 0), params)
		if not hit or hit.Normal.Y < 0.72 then
			continue
		end
		if hit.Instance ~= Workspace.Terrain and hasJakartaTerrain and math.abs(hit.Position.Y - terrainY) > 14.0 then
			continue
		end

		local candPos = Vector3.new(candX, hit.Position.Y, candZ)
		local tooClose = false
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") and (hrp.Position - candPos).Magnitude < 28.0 then
				tooClose = true
				break
			end
		end
		if not tooClose then
			return candPos
		end
	end

	return anchorWorld
end

local function bindChildVisibilityToLimbSever(limb: BasePart, childPart: BasePart)
	local function sync()
		if childPart.Parent == limb then
			childPart.Transparency = if limb:GetAttribute("LimbSevered") == true then 1.0 else 0.0
		end
	end
	sync()
	limb:GetAttributeChangedSignal("LimbSevered"):Connect(sync)
end

local function attachDummyArmorPiece(npcModel: Model, limbName: string, assetKey: string, localOffset: CFrame)
	local limb = npcModel:FindFirstChild(limbName)
	if not limb or not limb:IsA("BasePart") then
		return
	end
	local tpl = CloudModelLoader.FindTemplate(assetKey)
	if not tpl or not npcModel.Parent or not limb.Parent then
		return
	end
	local cloned = tpl:Clone()
	local part: BasePart? = if cloned:IsA("BasePart") then cloned else cloned:FindFirstChildWhichIsA("BasePart", true)
	if part then
		CloudModelLoader.ApplyPbrToPart(part, assetKey, Enum.Material.Fabric)
		part.Name = assetKey .. "_Armor"
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CFrame = limb.CFrame * localOffset
		part.Parent = limb

		local weld = Instance.new("WeldConstraint")
		weld.Name = assetKey .. "_Weld"
		weld.Part0 = limb
		weld.Part1 = part
		weld.Parent = part
		bindChildVisibilityToLimbSever(limb, part)
	end
	if cloned ~= part then
		cloned:Destroy()
	end
end

local DUMMY_LIMB_CUFF_PARTS = table.freeze({
	"LowerTorso",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
})

local function attachDummyPracticeKit(npcModel: Model)
	-- Weld per-limb iron/timber reinforcement cuffs across all 13 limbs so severed parts carry dummy hardware
	for _, limbName in DUMMY_LIMB_CUFF_PARTS do
		local limb = npcModel:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			local band = Instance.new("Part")
			band.Name = limbName .. "_DummyBand"
			band.Anchored = false
			band.CanCollide = false
			band.CanQuery = false
			band.CanTouch = false
			band.Massless = true
			band.Material = if limbName == "LowerTorso" then Enum.Material.CorrodedMetal else Enum.Material.Metal
			band.Color = Color3.fromRGB(62, 58, 56)
			band.Size = Vector3.new(limb.Size.X + 0.08, math.min(0.24, limb.Size.Y * 0.36), limb.Size.Z + 0.08)
			band.CFrame = limb.CFrame
			band.Parent = limb

			local wc = Instance.new("WeldConstraint")
			wc.Name = limbName .. "_BandWeld"
			wc.Part0 = limb
			wc.Part1 = band
			wc.Parent = band
			bindChildVisibilityToLimbSever(limb, band)
		end
	end

	task.spawn(function()
		attachDummyArmorPiece(npcModel, "Head", "DummyHeadSack", CFrame.new(0, 0.14, 0) * CFrame.Angles(0, math.pi, 0))
		attachDummyArmorPiece(npcModel, "UpperTorso", "DummyTorsoPad", CFrame.Angles(0, math.pi, 0))
	end)
end

local function buildDuelistModel(sourcePlayer: Player, slotName: string, isDummy: boolean): Model?
	local sourceChar = sourcePlayer.Character
	if not sourceChar or not sourceChar:IsDescendantOf(Workspace) then
		return nil
	end
	local sourceHum = sourceChar:FindFirstChildOfClass("Humanoid")
	if not sourceHum then
		return nil
	end

	local desc: HumanoidDescription? = nil
	local okDesc, resDesc = pcall(function()
		return sourceHum:GetAppliedDescription()
	end)
	if okDesc and resDesc then
		desc = resDesc
	end

	local model: Model? = nil
	local okBuild, built = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(desc or Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if okBuild and built and hasAnimationConstraintRig(built) then
		model = built
	else
		if built then
			built:Destroy()
		end
		if hasAnimationConstraintRig(sourceChar) then
			local prevArch = sourceChar.Archivable
			sourceChar.Archivable = true
			local cloned = sourceChar:Clone()
			sourceChar.Archivable = prevArch
			if cloned then
				stripRuntimeArtifacts(cloned)
				model = cloned
			end
		end
	end

	if not model then
		return nil
	end

	stripRuntimeArtifacts(model)
	model.Name = slotName
	model:SetAttribute("IsInjuryNPC", true)
	model:SetAttribute(ATTR.IsDuelistNpc, true)

	-- Strip cloned player cosmetics on Duel Test Dummy and dress it as a timber-and-burlap training target
	if isDummy then
		for _, child in model:GetChildren() do
			if child:IsA("Accessory") or child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") or child:IsA("BodyColors") then
				child:Destroy()
			elseif child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
				local isJointEnd = string.find(child.Name, "Hand") ~= nil or string.find(child.Name, "Foot") ~= nil or child.Name == "LowerTorso"
				child.Color = if isJointEnd then Color3.fromRGB(102, 74, 48) else Color3.fromRGB(146, 114, 76)
				child.Material = if isJointEnd then Enum.Material.Wood else Enum.Material.Fabric
				child.Reflectance = 0
				local sa = child:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					sa:Destroy()
				end
				if child:IsA("MeshPart") then
					child.TextureID = ""
				end
			end
		end
	else
		model:SetAttribute("BanditScavenger", true)
		local upperTorso = model:FindFirstChild("UpperTorso")
		if upperTorso and upperTorso:IsA("BasePart") then
			upperTorso.Color = Color3.fromRGB(72, 42, 38)
		end
		task.spawn(function()
			attachDummyArmorPiece(model, "Head", "BanditHeadMask", CFrame.new(0, 0.04, 0) * CFrame.Angles(0, math.pi, 0))
			attachDummyArmorPiece(model, "UpperTorso", "BanditChestRig", CFrame.Angles(0, math.pi, 0))
		end)
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.MaxHealth = 100
		hum.Health = 100
		hum.WalkSpeed = if isDummy then 0.0 else DUELIST_WANDER_SPEED
		hum.AutoRotate = not isDummy
		hum.BreakJointsOnDeath = false
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	end
	if not isDummy then
		model:SetAttribute(ATTR.IsWalkToggled, true)
	end

	return model
end

local function pickRandomGuard(exclude: GuardDirection?): GuardDirection
	local dirs = DuelConfig.Directions
	local chosen = dirs[math.random(1, #dirs)]
	if exclude and chosen == exclude then
		chosen = dirs[(math.random(1, #dirs - 1) % #dirs) + 1]
		if chosen == exclude then
			chosen = if exclude == "Top" then "Left" else "Top"
		end
	end
	return chosen
end

local function cleanupSlotRuntime(slot: DuelistSlot)
	for _, conn in slot.SlotConnections do
		conn:Disconnect()
	end
	table.clear(slot.SlotConnections)
	if slot.Controller then
		slot.Controller:Destroy()
		slot.Controller = nil
	end
end

local function spawnSlot(slot: DuelistSlot)
	cleanupSlotRuntime(slot)
	if slot.Model and slot.Model.Parent then
		slot.Model:Destroy()
		slot.Model = nil
	end
	local srcPlayer = templateSourcePlayer
	if not srcPlayer or not srcPlayer.Parent then
		for _, p in Players:GetPlayers() do
			if p.Character and p.Character:IsDescendantOf(Workspace) then
				templateSourcePlayer = p
				srcPlayer = p
				break
			end
		end
	end

	local npcModel = if srcPlayer then buildDuelistModel(srcPlayer, slot.SlotName, slot.IsDummy) else nil
	if not npcModel then
		slot.RespawnQueued = false
		task.delay(2.0, function()
			if not slot.Model and not slot.RespawnQueued then
				spawnSlot(slot)
			end
		end)
		return
	end

	local gateAnchor = findGateAnchor()
	local chosenOffset = if not slot.IsDummy and #BANDIT_AREA_OFFSETS > 0
		then BANDIT_AREA_OFFSETS[banditRng:NextInteger(1, #BANDIT_AREA_OFFSETS)]
		else slot.HomeOffset
	local baseWorld = gateAnchor + chosenOffset
	local homeWorld = if not slot.IsDummy and slot.RandomSpawnRadius > 1.0
		then pickRandomBanditSpawnXZ(baseWorld, slot.RandomSpawnRadius, gateAnchor)
		else baseWorld
	local spawnCF = computeGroundedCFrame(homeWorld, npcModel)
	if not slot.IsDummy then
		spawnCF = spawnCF * CFrame.Angles(0, banditRng:NextNumber(0.0, math.pi * 2.0), 0)
	end
	npcModel:PivotTo(spawnCF)
	npcModel.Parent = Workspace
	slot.Model = npcModel
	slot.RespawnQueued = false
	slot.WanderAnchor = spawnCF.Position
	slot.WanderPhase = "IdlePause"
	slot.NextDecisionAt = os.clock() + banditRng:NextNumber(0.6, 1.8)
	table.clear(slot.Waypoints)
	slot.WaypointIndex = 1
	slot.PathGen += 1
	slot.WasInCombat = false

	if initCallback then
		initCallback(npcModel)
	end
	if slot.IsDummy then
		attachDummyPracticeKit(npcModel)
	end

	-- Keep authoritative Active Ragdoll physics on server so combat Stumble, FullRagdoll & limp death corpses never stiffen
	local npcRoot = npcModel:FindFirstChild("HumanoidRootPart")
	if npcRoot and npcRoot:IsA("BasePart") then
		pcall(function()
			npcRoot:SetNetworkOwner(nil)
		end)
	end

	local controller = ActiveRagdollController.new(npcModel, "ServerNPC")
	if controller:Initialize() then
		slot.Controller = controller
		controller:SetAutoModeCallback(function(mode: RagdollConfig.RagdollMode)
			if slot.Model == npcModel and npcModel.Parent then
				RagdollRigSetup.SetCharacterMode(npcModel, mode)
			end
		end)
		table.insert(
			slot.SlotConnections,
			npcModel:GetAttributeChangedSignal(RagdollConfig.ModeAttributeName):Connect(function()
				if slot.Model ~= npcModel or slot.Controller ~= controller then
					return
				end
				local modeAttr = npcModel:GetAttribute(RagdollConfig.ModeAttributeName)
				if RagdollRigSetup.IsValidMode(modeAttr) then
					local typedMode = modeAttr :: RagdollConfig.RagdollMode
					if controller:GetMode() ~= typedMode then
						controller:SetMode(typedMode)
					end
				end
			end)
		)
	else
		controller:Destroy()
	end

	-- Equip ScrapCleaverBlade on Bandit Duelists only; keep Duel Test Dummy unarmed & stationary for combo testing
	local hum = npcModel:FindFirstChildOfClass("Humanoid")
	if not slot.IsDummy then
		local cleaver = MeleeService.BuildCleaverTool()
		cleaver.Parent = npcModel
		if hum then
			pcall(function()
				hum:EquipTool(cleaver)
			end)
		end
		local now = os.clock()
		DuelCombatService.SetGuard(npcModel, pickRandomGuard(nil))
		slot.NextGuardAt = now + 1.0
		slot.NextAttackAt = now + 2.0
		slot.NextStrafeFlipAt = now + 2.4
	end

	local function queueRespawn()
		if slot.RespawnQueued then
			return
		end
		slot.RespawnQueued = true
		local delaySec = if slot.IsDummy then DUMMY_RESPAWN_DELAY_SEC else RESPAWN_DELAY_SEC
		task.delay(delaySec, function()
			if slot.Model == npcModel then
				spawnSlot(slot)
			end
		end)
	end

	-- Keep Physics FullRagdoll controller alive while the dead NPC lies naturally on the ground until respawn
	table.insert(
		slot.SlotConnections,
		npcModel:GetAttributeChangedSignal(LimbConfig.IsDeadAttribute):Connect(function()
			if npcModel:GetAttribute(LimbConfig.IsDeadAttribute) == true then
				queueRespawn()
			end
		end)
	)

	if hum then
		table.insert(
			slot.SlotConnections,
			hum.Died:Connect(function()
				cleanupSlotRuntime(slot)
				queueRespawn()
			end)
		)
	end
end

local function isNpcAbleToDuel(model: Model, slot: DuelistSlot): boolean
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	if slot.Controller then
		local st = slot.Controller:GetInternalState()
		if st == "FullRagdoll" or st == "Recovering" or slot.Controller:GetIsCrawling() then
			return false
		end
	end
	if model:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return false
	end
	if
		model:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or model:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
	then
		return false
	end
	if LimbHealthService.IsDowned(model) or DuelCombatService.IsStaggered(model) then
		return false
	end
	return true
end

local function findNearestTargetPlayer(npcRoot: BasePart): (Model?, BasePart?, number)
	local bestChar: Model? = nil
	local bestRoot: BasePart? = nil
	local bestDist = ENGAGE_RADIUS

	for _, player in Players:GetPlayers() do
		local char = player.Character
		if not char or not char:IsDescendantOf(Workspace) then
			continue
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local pRoot = char:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not pRoot or not pRoot:IsA("BasePart") then
			continue
		end
		if
			LimbHealthService.IsDowned(char)
			or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
			or char:GetAttribute(LimbConfig.IsDeadAttribute) == true
		then
			continue
		end
		if ZoneService.IsInSafeShelter(char) then
			continue
		end
		local d = (pRoot.Position - npcRoot.Position).Magnitude
		if d < bestDist then
			bestDist = d
			bestChar = char
			bestRoot = pRoot
		end
	end
	return bestChar, bestRoot, bestDist
end

local function enterIdlePause(slot: DuelistSlot, hum: Humanoid, minWait: number?, maxWait: number?)
	slot.WanderPhase = "IdlePause"
	table.clear(slot.Waypoints)
	slot.WaypointIndex = 1
	local lo = minWait or IDLE_PAUSE_MIN
	local hi = maxWait or IDLE_PAUSE_MAX
	slot.NextDecisionAt = os.clock() + lo + math.random() * math.max(0.1, hi - lo)
	if hum.Health > 0 and not (slot.Controller and slot.Controller:GetIsCatchStepping()) then
		hum:Move(Vector3.zero, false)
	end
end

local function beginWalkingWaypoints(slot: DuelistSlot, root: BasePart, hum: Humanoid, points: { Vector3 })
	slot.Waypoints = points
	slot.WaypointIndex = 1
	slot.WanderPhase = "Walking"
	local now = os.clock()
	slot.LastProgressCheckAt = now
	slot.LastProgressPos = root.Position
	slot.LastMoveToRefreshAt = now
	slot.GoalDeadline = now + 22.0
	if hum.Health > 0 then
		hum:MoveTo(slot.Waypoints[1])
	end
end

local function tryPickWanderDestination(slot: DuelistSlot, model: Model, root: BasePart, hum: Humanoid)
	local currentPos = root.Position
	if (currentPos - slot.WanderAnchor).Magnitude > WANDER_MAX_RADIUS * 1.45 then
		slot.WanderAnchor = currentPos
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true
	rayParams.FilterDescendantsInstances = buildEnvironmentFilter(model)

	for _ = 1, 6 do
		local angle = math.random() * math.pi * 2.0
		local dist = WANDER_MIN_RADIUS + math.random() * (WANDER_MAX_RADIUS - WANDER_MIN_RADIUS)
		local probeXZ = Vector3.new(
			slot.WanderAnchor.X + math.cos(angle) * dist,
			currentPos.Y + 14.0,
			slot.WanderAnchor.Z + math.sin(angle) * dist
		)

		local groundHit = Workspace:Raycast(probeXZ, Vector3.new(0, -40.0, 0), rayParams)
		if groundHit and math.abs(groundHit.Position.Y - currentPos.Y) <= 10.0 and groundHit.Normal.Y >= 0.72 then
			local targetPos = groundHit.Position
			if ZoneService.GetZoneAt(targetPos).Id == "SafeShelter" then
				continue
			end
			local waistOrigin = currentPos + Vector3.new(0, 0.5, 0)
			local toTarget = Vector3.new(targetPos.X - currentPos.X, 0, targetPos.Z - currentPos.Z)
			local targetDist = toTarget.Magnitude

			if targetDist >= 6.0 then
				local clearHit = Workspace:Raycast(waistOrigin, toTarget.Unit * math.max(targetDist - 1.5, 1.0), rayParams)
				if not clearHit then
					beginWalkingWaypoints(slot, root, hum, { targetPos })
					return
				end

				slot.WanderPhase = "ComputingPath"
				slot.PathGen += 1
				local myGen = slot.PathGen
				local canJump = not (slot.Controller and (slot.Controller:GetIsCrawling() or select(1, slot.Controller:GetLimpState()) ~= "None"))
				task.spawn(function()
					local path = PathfindingService:CreatePath({
						AgentRadius = 2.2,
						AgentHeight = 5.5,
						AgentCanJump = canJump,
					})
					local okCompute = pcall(function()
						path:ComputeAsync(currentPos, targetPos)
					end)
					if slot.Model ~= model or not model.Parent or myGen ~= slot.PathGen or slot.WanderPhase ~= "ComputingPath" then
						return
					end

					if okCompute and path.Status == Enum.PathStatus.Success then
						local rawWaypoints = path:GetWaypoints()
						local filtered: { Vector3 } = {}
						for i = 2, #rawWaypoints do
							table.insert(filtered, rawWaypoints[i].Position)
						end
						if #filtered > 0 then
							beginWalkingWaypoints(slot, root, hum, filtered)
							return
						end
					end

					enterIdlePause(slot, hum, 0.4, 0.9)
				end)
				return
			end
		end
	end

	enterIdlePause(slot, hum, 0.7, 1.4)
end

local function stepBanditWander(slot: DuelistSlot, model: Model, root: BasePart, hum: Humanoid, now: number)
	if slot.WasInCombat then
		slot.WasInCombat = false
		if ZoneService.GetZoneAt(root.Position).Id ~= "SafeShelter" then
			slot.WanderAnchor = root.Position
		end
		enterIdlePause(slot, hum, 1.0, 2.0)
	end

	-- Match player walk gait & ALS locomotion when patrolling out of combat
	if model:GetAttribute(ATTR.IsWalkToggled) ~= true then
		model:SetAttribute(ATTR.IsWalkToggled, true)
	end
	if math.abs(hum.WalkSpeed - DUELIST_WANDER_SPEED) > 0.1 then
		hum.WalkSpeed = DUELIST_WANDER_SPEED
	end
	if not (slot.Controller and slot.Controller:IsAlsControllingRootYaw()) then
		hum.AutoRotate = true
	end

	if slot.Controller and slot.Controller:GetIsCatchStepping() then
		return
	end

	if slot.WanderPhase == "IdlePause" then
		if now >= slot.NextDecisionAt then
			tryPickWanderDestination(slot, model, root, hum)
		end
	elseif slot.WanderPhase == "Walking" then
		local wp = slot.Waypoints[slot.WaypointIndex]
		if not wp then
			enterIdlePause(slot, hum)
			return
		end

		local flatDist = Vector3.new(wp.X - root.Position.X, 0, wp.Z - root.Position.Z).Magnitude
		if flatDist <= WAYPOINT_REACH_DIST then
			if slot.WaypointIndex < #slot.Waypoints then
				slot.WaypointIndex += 1
				slot.LastMoveToRefreshAt = now
				hum:MoveTo(slot.Waypoints[slot.WaypointIndex])
			else
				enterIdlePause(slot, hum)
			end
			return
		end

		if now >= slot.GoalDeadline then
			enterIdlePause(slot, hum, 0.6, 1.2)
			return
		end

		if (now - slot.LastProgressCheckAt) >= 2.2 then
			local moved = (root.Position - slot.LastProgressPos).Magnitude
			slot.LastProgressCheckAt = now
			slot.LastProgressPos = root.Position
			if moved < 0.65 then
				enterIdlePause(slot, hum, 0.5, 1.1)
				return
			end
		end

		if (now - slot.LastMoveToRefreshAt) >= 0.45 then
			slot.LastMoveToRefreshAt = now
			hum:MoveTo(wp)
		end
	end
end

local function stepDuelistSlot(slot: DuelistSlot, now: number)
	if slot.IsDummy then
		return
	end
	local model = slot.Model
	if not model or not model:IsDescendantOf(Workspace) then
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") then
		return
	end
	local treatedAttr = model:GetAttribute(ATTR.BeingTreatedBy)
	local beingTreated = typeof(treatedAttr) == "string" and treatedAttr ~= ""
	local painAttr = model:GetAttribute(ATTR.PainStumbleUntil)
	local inPainStumble = typeof(painAttr) == "number" and Workspace:GetServerTimeNow() < painAttr
	if beingTreated or inPainStumble then
		hum:MoveTo(root.Position)
		hum.WalkSpeed = 0.0
		return
	end
	if not isNpcAbleToDuel(model, slot) then
		return
	end

local function findNearestTarget(npcRoot: BasePart): (Model?, BasePart?, number, boolean)
	local bestChar, bestRoot, bestDist = findNearestTargetPlayer(npcRoot)
	if bestChar and bestRoot and bestDist <= 22.0 then
		return bestChar, bestRoot, bestDist, false
	end

	local mFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if mFolder then
		local bestMonster: Model? = nil
		local bestMRoot: BasePart? = nil
		local bestMDist = 32.0
		for _, m in mFolder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute(SurvivalTypes.Attributes.MonsterAlive) == true then
				local mRoot = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("LowerTorso")
				if mRoot and mRoot:IsA("BasePart") then
					local d = (mRoot.Position - npcRoot.Position).Magnitude
					if d < bestMDist then
						bestMDist = d
						bestMonster = m
						bestMRoot = mRoot
					end
				end
			end
		end
		if bestMonster and bestMRoot then
			return bestMonster, bestMRoot, bestMDist, true
		end
	end

	return bestChar, bestRoot, bestDist, false
end

	local targetChar, targetRoot, dist, targetIsMonster = findNearestTarget(root)
	if not targetChar or not targetRoot then
		DuelCombatService.SetLockOn(model, nil)
		stepBanditWander(slot, model, root, hum, now)
		return
	end

	if not slot.WasInCombat then
		slot.WasInCombat = true
		slot.WanderPhase = "IdlePause"
		table.clear(slot.Waypoints)
		slot.WaypointIndex = 1
		slot.PathGen += 1
	end
	if model:GetAttribute(ATTR.IsWalkToggled) == true then
		model:SetAttribute(ATTR.IsWalkToggled, false)
	end
	if hum.WalkSpeed < DUELIST_WALK_SPEED - 0.5 then
		hum.WalkSpeed = DUELIST_WALK_SPEED
	end

	DuelCombatService.SetLockOn(model, targetChar)

	-- Face target smoothly & orbit-strafe around ideal duel spacing
	local toPlayer = targetRoot.Position - root.Position
	local flatToPlayer = Vector3.new(toPlayer.X, 0.0, toPlayer.Z)
	if flatToPlayer.Magnitude > 0.25 then
		local dir = flatToPlayer.Unit
		local right = Vector3.new(-dir.Z, 0.0, dir.X)
		if now >= slot.NextStrafeFlipAt then
			slot.NextStrafeFlipAt = now + 1.8 + math.random() * 1.6
			slot.StrafeSign = -slot.StrafeSign
		end

		if dist > IDEAL_DUEL_DIST + 1.4 then
			hum:MoveTo(targetRoot.Position - dir * IDEAL_DUEL_DIST)
		elseif dist < IDEAL_DUEL_DIST - 1.5 then
			hum:MoveTo(root.Position - dir * 2.4 + right * (slot.StrafeSign * 2.0))
		else
			hum:MoveTo(root.Position + right * (slot.StrafeSign * 3.0))
		end

		-- Let ActiveRagdollController drive ALS LookingDirection yaw when active; fallback smoothly otherwise
		if not (slot.Controller and slot.Controller:IsAlsControllingRootYaw()) and root.CFrame.UpVector:Dot(Vector3.yAxis) > 0.85 then
			local targetRot = CFrame.lookAt(Vector3.zero, dir, Vector3.yAxis)
			root.CFrame = CFrame.new(root.Position) * root.CFrame.Rotation:Lerp(targetRot, 0.22)
		end
	end

	-- Switch guard direction cleanly between exchanges (never mid-swing or during Shield Break Stumble)
	local isStumblingNow = model:GetAttribute("ActiveRagdollMode") == "Stumble"
	local exhAttr = model:GetAttribute(ATTR.DuelExhaustUntil)
	local isShieldBrokenNow = isStumblingNow or (typeof(exhAttr) == "number" and Workspace:GetServerTimeNow() < exhAttr)
	if
		now >= slot.NextGuardAt
		and not isShieldBrokenNow
		and not DuelCombatService.IsGuardLocked(model)
		and not DuelCombatService.HasActiveAttack(model)
		and not DuelCombatService.HasIncomingAttackAgainst(model)
	then
		slot.NextGuardAt = now + 1.25 + math.random() * 0.75
		DuelCombatService.SetGuard(model, pickRandomGuard(DuelCombatService.GetGuard(model)))
		-- Always hold the newly switched stance visibly for >= 0.45s so players can read direction before an attack begins
		slot.NextAttackAt = math.max(slot.NextAttackAt, now + 0.45)
	end

	-- Do not attack during 0%->100% Shield Break Stumble
	if isShieldBrokenNow then
		return
	end

	-- Throw clean readable Light/Heavy mix-ups so players can practice blocking, parrying, and directional counters
	local engageReach = DuelConfig.LockOn.EngageReachStuds + (if targetIsMonster then 1.8 else 0.0)
	if dist <= engageReach and now >= slot.NextAttackAt and not DuelCombatService.HasActiveAttack(model) then
		local roll = math.random()
		local isHeavy = roll >= 0.52
		local attackDir = DuelCombatService.GetGuard(model)
		local startedAtk = DuelCombatService.StartAttack(model, attackDir, isHeavy, targetChar)
		if startedAtk then
			if targetIsMonster then
				local hitDmg = if isHeavy then 22.0 else 14.0
				task.delay(0.24, function()
					if model.Parent and targetChar.Parent and targetRoot.Parent and targetChar:GetAttribute(SurvivalTypes.Attributes.MonsterAlive) == true then
						if (targetRoot.Position - root.Position).Magnitude <= (engageReach + 3.0) then
							MonsterComponentService.ApplyHit(
								nil,
								targetChar,
								targetRoot,
								hitDmg,
								6.0,
								0.25,
								1.0,
								targetRoot.Position,
								Vector3.yAxis,
								"BanditBlade"
							)
						end
					end
				end)
			end
			local npcBlade: Tool? = nil
			for _, child in model:GetChildren() do
				if MeleeConfig.IsMeleeBlade(child) then
					npcBlade = child :: Tool
					break
				end
			end
			local bladeLenMult = MeleeConfig.GetToolAttackDurationMult(npcBlade)
			local atkDur = (if isHeavy then DuelConfig.Timing.HeavyDurationSec else DuelConfig.Timing.LightDurationSec) * bladeLenMult
			-- Hold guard direction steady briefly after swinging so players can cleanly punish open sides
			slot.NextGuardAt = math.max(slot.NextGuardAt, now + atkDur + 0.65)
			local stamAttr = model:GetAttribute(ATTR.DuelStamina)
			local curStam = if typeof(stamAttr) == "number" then stamAttr else DuelConfig.Stamina.Max
			local minGap = DuelConfig.ScaleByFatigue(0.85, 1.30, curStam)
			local maxGap = DuelConfig.ScaleByFatigue(1.20, 1.70, curStam)
			slot.NextAttackAt = now + minGap + math.random() * (maxGap - minGap)
		else
			slot.NextAttackAt = now + 0.55
		end
	end
end

function NpcDuelistService.BindFirstPlayer(onInit: InitializeDuelistCallback)
	if started then
		return
	end
	started = true
	initCallback = onInit

	for _, spec in DUELIST_SPECS do
		table.insert(slots, {
			SlotName = spec.SlotName,
			HomeOffset = spec.HomeOffset,
			RandomSpawnRadius = spec.RandomSpawnRadius,
			IsDummy = spec.IsDummy,
			Model = nil,
			Controller = nil,
			SlotConnections = {},
			NextGuardAt = 0.0,
			NextAttackAt = 0.0,
			StrafeSign = if math.random() < 0.5 then -1 else 1,
			NextStrafeFlipAt = 0.0,
			RespawnQueued = false,
			WanderAnchor = Vector3.zero,
			WanderPhase = "IdlePause",
			NextDecisionAt = 0.0,
			Waypoints = {},
			WaypointIndex = 1,
			PathGen = 0,
			GoalDeadline = 0.0,
			LastMoveToRefreshAt = 0.0,
			LastProgressCheckAt = 0.0,
			LastProgressPos = Vector3.zero,
			WasInCombat = false,
		})
	end

	local spawnedOnce = false
	local function trySpawnFromPlayer(player: Player)
		if spawnedOnce then
			return
		end
		local char = player.Character
		if not char then
			return
		end
		spawnedOnce = true
		templateSourcePlayer = player
		task.delay(1.8, function()
			local banditSlots: { DuelistSlot } = {}
			for _, slot in slots do
				if slot.IsDummy then
					spawnSlot(slot)
				else
					table.insert(banditSlots, slot)
				end
			end
			if #banditSlots > 0 then
				local targetBandits = banditRng:NextInteger(math.min(2, #banditSlots), #banditSlots)
				for i = #banditSlots, 2, -1 do
					local j = banditRng:NextInteger(1, i)
					banditSlots[i], banditSlots[j] = banditSlots[j], banditSlots[i]
				end
				for i = 1, targetBandits do
					spawnSlot(banditSlots[i])
				end
			end
		end)
	end

	for _, p in Players:GetPlayers() do
		if p.Character then
			trySpawnFromPlayer(p)
		end
		p.CharacterAdded:Connect(function()
			trySpawnFromPlayer(p)
		end)
	end
	Players.PlayerAdded:Connect(function(p: Player)
		p.CharacterAdded:Connect(function()
			trySpawnFromPlayer(p)
		end)
	end)

	local aiAccum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		aiAccum += dt
		if aiAccum < 0.12 then
			return
		end
		aiAccum = 0.0
		local now = os.clock()
		for _, slot in slots do
			stepDuelistSlot(slot, now)
		end
	end)
end

return NpcDuelistService
