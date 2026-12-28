--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

-- Strip legacy StarterCharacterScripts.ActiveRagdoll folder if saved in Studio
local starterCharScripts = StarterPlayer:FindFirstChild("StarterCharacterScripts")
if starterCharScripts then
	local legacyRagdoll = starterCharScripts:FindFirstChild("ActiveRagdoll")
	if legacyRagdoll then
		legacyRagdoll:Destroy()
	end
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local LimbHealthService = require(script:WaitForChild("LimbHealthService"))
local NpcWanderService = require(script:WaitForChild("NpcWanderService"))
local PistolService = require(script:WaitForChild("PistolService"))
local RagdollRigSetup = require(script:WaitForChild("RagdollRigSetup"))
local PartyService = require(script:WaitForChild("survival"):WaitForChild("PartyService"))
local SurvivalBootstrap = require(script:WaitForChild("survival"):WaitForChild("SurvivalBootstrap"))

type LimbName = LimbTypes.LimbName
type RagdollMode = RagdollConfig.RagdollMode
type LimpSide = RagdollConfig.LimpSide

local remotes = CharacterRemotes.EnsureServerRemotes()
LimbHealthService.SetSyncEvent(remotes.LimbStateSync)
PistolService.Start(remotes)
SurvivalBootstrap.Start(remotes)
PartyService.Start()

local function initializeCharacter(character: Model, ownerPlayer: Player?)
	local legacyOnChar = character:FindFirstChild("ActiveRagdoll")
	if legacyOnChar then
		legacyOnChar:Destroy()
	end

	if character:GetAttribute(RagdollConfig.SessionAttributeName) ~= nil then
		return
	end

	if not RagdollRigSetup.InitializeCharacter(character) then
		return
	end

	-- Wait briefly for Avatar Joint Upgrade parts so all 15 LimbHealth attributes attach reliably
	character:WaitForChild("UpperTorso", RagdollConfig.SpawnWaitTimeout)
	local state = LimbHealthService.RegisterCharacter(character)
	if ownerPlayer and state then
		remotes.LimbStateSync:FireClient(ownerPlayer, character, state, nil)
	end
end

local function bindPlayer(player: Player)
	if player.Character then
		task.spawn(initializeCharacter, player.Character, player)
	end

	player.CharacterAdded:Connect(function(character: Model)
		task.spawn(initializeCharacter, character, player)
	end)

	LimbHealthService.SyncAllToPlayer(player)
end

local function resolveAuthorizedCharacter(player: Player, clientSessionId: unknown, targetCharacter: unknown): Model?
	if typeof(targetCharacter) == "Instance" and targetCharacter:IsA("Model") then
		-- Allow testing modes cleanly on tracked non-player NPCs while keeping remote player characters protected
		if
			targetCharacter:IsDescendantOf(Workspace)
			and targetCharacter:GetAttribute("LimbHealthTracked") == true
			and Players:GetPlayerFromCharacter(targetCharacter) == nil
		then
			return targetCharacter
		end
		if targetCharacter ~= player.Character then
			return nil
		end
	end

	local character = player.Character
	if not character or not character:IsDescendantOf(Workspace) then
		return nil
	end

	-- Reject stale requests originating from a previous spawn life
	local serverSessionId = character:GetAttribute(RagdollConfig.SessionAttributeName)
	if typeof(serverSessionId) == "number" and clientSessionId ~= serverSessionId then
		return nil
	end
	return character
end

remotes.ModeRequest.OnServerEvent:Connect(
	function(player: Player, requestedMode: unknown, clientSessionId: unknown, targetCharacter: unknown)
		if not RagdollRigSetup.IsValidMode(requestedMode) then
			return
		end

		local character = resolveAuthorizedCharacter(player, clientSessionId, targetCharacter)
		if
			character
			and character:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
			and character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) ~= true
		then
			RagdollRigSetup.SetCharacterMode(character, requestedMode :: RagdollMode)
		end
	end
)

remotes.ResetCharacterRequest.OnServerEvent:Connect(function(player: Player)
	local character = player.Character
	if not character or not character:IsDescendantOf(Workspace) then
		player:LoadCharacter()
		return
	end
	if character:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return
	end
	local killed = LimbHealthService.KillCharacterNaturally(character)
	print(string.format("[DEBUG-RESET][SERVER] ResetCharacterRequest %s | killedNaturally=%s", player.Name, tostring(killed)))
	if not killed then
		player:LoadCharacter()
	end
end)

remotes.LimpSimulateRequest.OnServerEvent:Connect(
	function(player: Player, requestedSide: unknown, clientSessionId: unknown, targetCharacter: unknown)
		if not RagdollRigSetup.IsValidLimpSide(requestedSide) then
			return
		end

		local character = resolveAuthorizedCharacter(player, clientSessionId, targetCharacter)
		if character then
			RagdollRigSetup.SetCharacterSimulatedLimp(character, requestedSide :: LimpSide)
		end
	end
)

remotes.LimbHit.OnServerEvent:Connect(function(sender: Player, targetCharacter: unknown, limbName: unknown)
	if typeof(targetCharacter) ~= "Instance" or not targetCharacter:IsA("Model") then
		return
	end
	if not targetCharacter:IsDescendantOf(Workspace) then
		return
	end
	if typeof(limbName) ~= "string" or not LimbConfig.IsValidLimbName(limbName) then
		return
	end

	local limbPart = targetCharacter:FindFirstChild(limbName)
	if not limbPart or not limbPart:IsA("BasePart") then
		return
	end

	local typedLimb = limbName :: LimbName
	local limbDef = LimbConfig.GetDefinition(typedLimb)
	local region = if limbDef then limbDef.Region else "Torso"

	-- Simulate a real close-range ballistic gunshot from in front of the target (uses equipped gun stats if holding one, else BlockSMG)
	local senderChar = sender.Character
	local equippedTool = if senderChar then senderChar:FindFirstChildOfClass("Tool") else nil
	local weaponStats = if equippedTool and WeaponConfig.IsBallisticGun(equippedTool)
		then WeaponConfig.ReadFromTool(equippedTool)
		else WeaponConfig.GetPreset("BlockSMG")
	local evaluated = WeaponConfig.EvaluateShot(weaponStats, region, 10.0)
	local limbDamage = math.max(evaluated.LimbDamage, LimbConfig.DamagePerClick)

	local rootInst = targetCharacter:FindFirstChild("HumanoidRootPart")
	local refPart: BasePart = if rootInst and rootInst:IsA("BasePart") then rootInst else limbPart
	local frontDir = refPart.CFrame.LookVector
	local bulletDir = -frontDir
	local localNormal = limbPart.CFrame:VectorToObjectSpace(frontDir)
	if localNormal.Magnitude > 1e-3 then
		localNormal = localNormal.Unit
	else
		localNormal = Vector3.new(0, 0, -1)
	end
	local localOffset = localNormal * (math.min(limbPart.Size.X, limbPart.Size.Z) * 0.45)
	local hitPoint = limbPart.CFrame:PointToWorldSpace(localOffset)
	local shooterPos = hitPoint + frontDir * 10.0

	LimbHealthService.ApplyLimbDamage(targetCharacter, typedLimb, limbDamage)
	LimbHealthService.ApplyBulletWound(
		targetCharacter,
		typedLimb,
		localOffset,
		localNormal,
		evaluated.VitalityDamage,
		evaluated.BleedRate
	)

	-- Allow HUD clicks to also test dismemberment (instant on Shotgun, or once limb hits 0 HP on other weapons/bare hands)
	local severedNow = false
	if typedLimb ~= "UpperTorso" and typedLimb ~= "LowerTorso" then
		local remainingHp = LimbHealthService.GetLimbHealth(targetCharacter, typedLimb)
		local instantSever = weaponStats.CanDismember and not weaponStats.DismemberRequiresZeroHp
		if instantSever or remainingHp <= 0 then
			severedNow = LimbHealthService.SeverLimb(targetCharacter, typedLimb, bulletDir, weaponStats.DismemberThrowSpeed)
		end
	end

	local isHead = typedLimb == "Head"
	if targetCharacter:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		RagdollRigSetup.SetCharacterMode(targetCharacter, "FullRagdoll")
	elseif isHead and evaluated.Impact.HeadshotInstantRagdoll then
		RagdollRigSetup.SetCharacterMode(targetCharacter, "FullRagdoll")
	elseif severedNow and LimbConfig.LegNameSet[typedLimb] then
		-- Leg severing already switches to Physics FullRagdoll -> Prepare-to-Crawl
	end

	HitReactionController.TriggerForCharacter(targetCharacter, typedLimb, bulletDir, hitPoint, shooterPos, evaluated.Impact)
	remotes.BulletHit:FireAllClients(
		targetCharacter,
		typedLimb,
		bulletDir,
		hitPoint,
		shooterPos,
		evaluated.Impact,
		weaponStats.WeaponId,
		weaponStats.PelletCount
	)
	remotes.PistolVisual:FireAllClients(
		shooterPos,
		hitPoint,
		frontDir,
		targetCharacter,
		weaponStats.WeaponId,
		"Plastic",
		isHead,
		nil,
		true,
		typedLimb,
		weaponStats.PelletCount,
		10.0,
		true
	)
end)

remotes.LimbReset.OnServerEvent:Connect(function(_sender: Player, targetCharacter: unknown)
	if typeof(targetCharacter) ~= "Instance" or not targetCharacter:IsA("Model") then
		return
	end
	if not targetCharacter:IsDescendantOf(Workspace) then
		return
	end

	LimbHealthService.ResetCharacterHealth(targetCharacter)
	RagdollRigSetup.SetCharacterSimulatedLimp(targetCharacter, "None")
	RagdollRigSetup.SetCharacterMode(targetCharacter, "ActiveWalk")
end)

for _, player in Players:GetPlayers() do
	task.spawn(bindPlayer, player)
end
Players.PlayerAdded:Connect(bindPlayer)

-- Auto-register existing non-player R15 rigs or dummies placed in Workspace
for _, child in Workspace:GetChildren() do
	if child:IsA("Model") and not Players:GetPlayerFromCharacter(child) then
		task.spawn(initializeCharacter, child, nil)
	end
end

-- Spawn one wandering R15 NPC using the first playing user's character appearance at 100% HP
NpcWanderService.BindFirstPlayer(function(npcModel: Model)
	initializeCharacter(npcModel, nil)
end)

-- Spawn 2 active Bandit Duelist sparring NPCs outside the Iron Wall Gate for solo For Honor Duel testing
SurvivalBootstrap.BindDuelistNpcs(function(npcModel: Model)
	initializeCharacter(npcModel, nil)
end)
