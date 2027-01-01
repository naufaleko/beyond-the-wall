--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local PistolService = require(script.Parent.Parent:WaitForChild("PistolService"))
local RagdollRigSetup = require(script.Parent.Parent:WaitForChild("RagdollRigSetup"))
local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local DuelCombatService = require(script.Parent:WaitForChild("DuelCombatService"))
local LimbReattachService = require(script.Parent:WaitForChild("LimbReattachService"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MeleeService = require(script.Parent:WaitForChild("MeleeService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
type DownedAction = SurvivalTypes.DownedAction
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type DownedSession = {
	Character: Model,
	Anchor: BasePart,
	Robbed: boolean,
}

type ActiveHold = {
	Action: DownedAction,
	Victim: Model,
	StartedAt: number,
}

type CarrySession = {
	Rescuer: Player,
	RescuerChar: Model,
	Victim: Model,
	Instances: { Instance },
	SavedGroups: { [BasePart]: string },
	SavedPhysProps: { [BasePart]: PhysicalProperties? },
	PrevWalkSpeed: number,
	AppliedWalkSpeed: number,
}

type FinisherSession = {
	Actor: Player,
	ActorChar: Model,
	Victim: Model,
	PrevWalkSpeed: number,
	AppliedWalkSpeed: number,
	NoCollides: { NoCollisionConstraint },
	EndsAt: number,
}

local ATTR = SurvivalTypes.Attributes
local DOWNED = MedicalConfig.DownedActions
local FINISHER = MedicalConfig.Finisher
local TICK_SEC = 0.25
local CARRIER_GROUP = "SurvivalCarrier"
local CARRIED_GROUP = "SurvivalCarried"
-- Normal human R15 body density (0.70) + grounded floor friction (0.55) so dragged bodies feel genuinely heavy
local DRAG_VICTIM_PHYS = PhysicalProperties.new(0.70, 0.55, 0.0, 1.0, 1.0)
local REVIVE_LEG_BRACE_MIN_RATIO = LimbConfig.InjuredThresholdRatio + 0.05
local ACTION_REACH_SLACK = 3.5

local HOLD_SEC_BY_ACTION: { [string]: number } = table.freeze({
	Revive = DOWNED.ReviveHoldSec,
	Carry = DOWNED.CarryHoldSec,
	Rob = DOWNED.RobHoldSec,
	Execute = DOWNED.ExecuteHoldSec,
})

local DownedInteractionService = {}

local Types = require(script.Types)
local serviceState: Types.ServiceState = {
	Sessions = {},
	ActiveHolds = {},
	CarriesByRescuer = {},
	CarriedVictims = {},
	FinishersByActor = {},
	FinisherVictims = {},
	LastFinisherStyleByActor = {},
	Remotes = nil,
	CharRemotesRef = nil,
}
local started = false

local function toast(player: Player?, category: string, message: string)
	local bundle = serviceState.Remotes
	if bundle and player and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function displayName(character: Model): string
	local player = Players:GetPlayerFromCharacter(character)
	return if player then player.DisplayName else character.Name
end

local function isAlive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and character:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
end

local function getTorso(character: Model): BasePart?
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if torso and torso:IsA("BasePart") then
		return torso
	end
	return nil
end

local function getRootPart(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getEquippedBallisticGun(character: Model): Tool?
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and WeaponConfig.IsBallisticGun(child) then
			return child
		end
	end
	return nil
end

local function isHoldingBlade(character: Model): boolean
	for _, child in character:GetChildren() do
		if MeleeConfig.IsMeleeBlade(child) then
			return true
		end
	end
	return false
end

local function horizontalDistance(a: Vector3, b: Vector3): (number, number)
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz), math.abs(a.Y - b.Y)
end

local function getVictimHealthRatio(character: Model): number
	if LimbConfig.MaxVitality > 0 then
		return math.clamp(LimbHealthService.GetVitality(character) / LimbConfig.MaxVitality, 0.0, 1.0)
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum and hum.MaxHealth > 0 then
		return math.clamp(hum.Health / hum.MaxHealth, 0.0, 1.0)
	end
	return 1.0
end

local function isActionHealthEligible(action: DownedAction, character: Model): boolean
	local ratio = getVictimHealthRatio(character)
	if action == "Execute" or action == "Rob" then
		-- A plain ragdoll knockdown at low HP is not a Downed state
		local downed = LimbHealthService.IsDowned(character)
		local maxRatio = if action == "Execute" then DOWNED.ExecuteMaxHealthRatio else DOWNED.RobMaxHealthRatio
		return downed and ratio < maxRatio
	end
	return ratio < DOWNED.CarryReviveMaxHealthRatio
end

local function isVictimEligible(character: Model): boolean
	if not character:IsDescendantOf(Workspace) or not isAlive(character) then
		return false
	end
	if character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return false
	end
	if serviceState.FinisherVictims[character] ~= nil then
		return false
	end
	if getVictimHealthRatio(character) >= DOWNED.CarryReviveMaxHealthRatio then
		return false
	end
	local downed = LimbHealthService.IsDowned(character)
	local isRagdolled = character:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
	return downed or isRagdolled
end

local function isActorIncapacitated(character: Model): boolean
	if not isAlive(character) then
		return true
	end
	if character:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	if
		character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or character:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
	then
		return true
	end
	local downed = LimbHealthService.IsDowned(character)
	return downed
end


local removeSessionFn: (character: Model) -> () = function(_c: Model) end
-- Shelter still blocks Rob and Execute on NPCs and between lawful players, including inside its sparring ring
local function isShelterProtected(actor: Player, actorChar: Model, victim: Model): boolean
	if not ZoneService.IsInSafeShelter(actorChar) and not ZoneService.IsInSafeShelter(victim) then
		return false
	end
	local victimPlayer = Players:GetPlayerFromCharacter(victim)
	return victimPlayer == nil or not (ZoneService.IsOutlaw(actor) or ZoneService.IsOutlaw(victimPlayer))
end

local helpers = {
	isShelterProtected = isShelterProtected,
	toast = toast,
	displayName = displayName,
	isAlive = isAlive,
	getTorso = getTorso,
	getRootPart = getRootPart,
	getEquippedBallisticGun = getEquippedBallisticGun,
	isHoldingBlade = isHoldingBlade,
	horizontalDistance = horizontalDistance,
	getVictimHealthRatio = getVictimHealthRatio,
	isActionHealthEligible = isActionHealthEligible,
	isVictimEligible = isVictimEligible,
	isActorIncapacitated = isActorIncapacitated,
	removeSession = function(character: Model)
		removeSessionFn(character)
	end,
}
local carryTriage = require(script.CarryAndTriage)(serviceState, helpers)
local finisherExec = require(script.FinisherExecutor)(serviceState, helpers, carryTriage)
local function requiredHoldSec(actor: Player, action: string): number
	local base = HOLD_SEC_BY_ACTION[action] or 0.8
	if action == "Revive" then
		local mult = MasteryService.GetBonuses(actor).ReviveSpeedMult
		if mult > 1.0 then
			return base / mult
		end
	end
	return base
end

removeSessionFn = function(character: Model)
	local session = serviceState.Sessions[character]
	if not session then
		return
	end
	serviceState.Sessions[character] = nil
	if character.Parent then
		character:SetAttribute(ATTR.DownedRobbed, false)
	end
end

local function createSession(character: Model): DownedSession?
	local anchor = getTorso(character)
	if not anchor then
		return nil
	end
	character:SetAttribute(ATTR.DownedRobbed, false)
	local session: DownedSession = {
		Character = character,
		Anchor = anchor,
		Robbed = false,
	}
	serviceState.Sessions[character] = session
	return session
end

local function validateActionTarget(actor: Player, rawTarget: unknown): (Model?, Model?, DownedSession?)
	if typeof(rawTarget) ~= "Instance" or not rawTarget:IsA("Model") then
		return nil, nil, nil
	end
	local victim = rawTarget :: Model
	local actorChar = actor.Character
	if not actorChar or actorChar == victim or not actorChar:IsDescendantOf(Workspace) then
		return nil, nil, nil
	end
	if isActorIncapacitated(actorChar) then
		toast(actor, "Info", "You are too hurt to act right now.")
		return nil, nil, nil
	end
	if serviceState.CarriesByRescuer[actor] then
		toast(actor, "Info", "Drop the person you are dragging first (B).")
		return nil, nil, nil
	end
	if serviceState.FinishersByActor[actor] then
		return nil, nil, nil
	end
	if not isVictimEligible(victim) or serviceState.CarriedVictims[victim] or serviceState.FinisherVictims[victim] then
		return nil, nil, nil
	end
	local session = serviceState.Sessions[victim] or createSession(victim)
	if not session then
		return nil, nil, nil
	end
	local actorTorso = getTorso(actorChar)
	local victimTorso = getTorso(victim)
	if not actorTorso or not victimTorso then
		return nil, nil, nil
	end
	local horizDist, vertDist = horizontalDistance(actorTorso.Position, victimTorso.Position)
	if horizDist > DOWNED.PromptMaxDistance + ACTION_REACH_SLACK or vertDist > 8.5 then
		return nil, nil, nil
	end
	return actorChar, victim, session
end

local function stepCarries()
	for _, session in serviceState.CarriesByRescuer do
		local rescuer = session.Rescuer
		local rescuerChar = session.RescuerChar
		local victim = session.Victim
		if not rescuer.Parent or rescuer.Character ~= rescuerChar or not rescuerChar:IsDescendantOf(Workspace) then
			carryTriage.endCarry(session, nil)
		elseif isActorIncapacitated(rescuerChar) then
			carryTriage.endCarry(session, "You dropped them.")
		elseif not victim:IsDescendantOf(Workspace) or not isAlive(victim) then
			carryTriage.endCarry(session, "They are gone.")
		elseif victim:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
			carryTriage.endCarry(session, "They did not make it.")
		elseif not isVictimEligible(victim) then
			carryTriage.endCarry(session, string.format("%s is back on their feet.", displayName(victim)))
		else
			local a = getTorso(rescuerChar)
			local b = getTorso(victim)
			if not a or not b or (a.Position - b.Position).Magnitude > DOWNED.CarryMaxBreakDist then
				carryTriage.endCarry(session, "You lost your grip.")
			end
		end
	end
end

local function stepFinishers()
	local now = os.clock()
	for _, session in serviceState.FinishersByActor do
		if
			not session.Actor.Parent
			or not session.ActorChar.Parent
			or not isAlive(session.ActorChar)
			or session.ActorChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
			or now >= session.EndsAt + 0.5
		then
			finisherExec.finishExecutionSession(session)
		end
	end
end

local function stepSessions()
	local seen: { [Model]: boolean } = {}
	for _, character in ZoneService.GetTrackedCharacters() do
		seen[character] = true
		if isVictimEligible(character) then
			if not serviceState.Sessions[character] then
				createSession(character)
			end
		elseif serviceState.Sessions[character] then
			removeSessionFn(character)
		end
	end
	for character in serviceState.Sessions do
		if not seen[character] then
			removeSessionFn(character)
		end
	end
end

function DownedInteractionService.DropCarry(rescuer: Player): boolean
	local session = serviceState.CarriesByRescuer[rescuer]
	if not session then
		return false
	end
	carryTriage.endCarry(session, string.format("You set %s down.", displayName(session.Victim)))
	return true
end

function DownedInteractionService.IsCarrying(player: Player): boolean
	return serviceState.CarriesByRescuer[player] ~= nil
end

function DownedInteractionService.Start(survivalRemotes: SurvivalRemoteBundle, charRemotes: CharacterRemoteBundle?)
	if started then
		return
	end
	started = true
	serviceState.Remotes = survivalRemotes
	serviceState.CharRemotesRef = charRemotes
	carryTriage.ensureCollisionGroups()

	-- Custom Opsi B Hybrid Radial Wheel protocol: Drop, HoldStart, HoldCancel, and Confirm
	survivalRemotes.DownedInteract.OnServerEvent:Connect(
		function(player: Player, rawCommand: unknown, rawAction: unknown, rawTarget: unknown)
			if rawCommand == "Drop" then
				DownedInteractionService.DropCarry(player)
				return
			end
			if rawCommand == "GiveUp" then
				local char = player.Character
				if char and char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true and not serviceState.FinisherVictims[char] then
					LimbHealthService.KillCharacterNaturally(char)
				end
				return
			end
			if rawCommand == "HoldCancel" then
				carryTriage.clearActorHold(player)
				return
			end
			if rawCommand ~= "HoldStart" and rawCommand ~= "Confirm" then
				return
			end
			if rawAction ~= "Revive" and rawAction ~= "Carry" and rawAction ~= "Rob" and rawAction ~= "Execute" then
				return
			end

			local typedAction = rawAction :: DownedAction

			if rawCommand == "HoldStart" then
				local actorChar, victim = validateActionTarget(player, rawTarget)
				if not actorChar or not victim or not isActionHealthEligible(typedAction, victim) then
					return
				end
				if (typedAction == "Rob" or typedAction == "Execute") and not ZoneService.IsPvpAllowed(actorChar, victim) then
					return
				end
				local prevHold = serviceState.ActiveHolds[player]
				if
					prevHold
					and (prevHold.Victim ~= victim or typedAction ~= "Revive")
					and prevHold.Victim.Parent
					and prevHold.Victim:GetAttribute(ATTR.BeingTreatedBy) == tostring(player.UserId)
				then
					prevHold.Victim:SetAttribute(ATTR.BeingTreatedBy, "")
				end
				serviceState.ActiveHolds[player] = {
					Action = typedAction,
					Victim = victim,
					StartedAt = os.clock(),
				}
				-- Set target ref before action attribute so clients and observers resolve the stand goal immediately
				if typedAction == "Revive" or typedAction == "Rob" then
					carryTriage.setDownedActionTarget(actorChar, victim)
					actorChar:SetAttribute(ATTR.DownedActorAction, typedAction)
				else
					carryTriage.setDownedActionTarget(actorChar, nil)
					local cur = actorChar:GetAttribute(ATTR.DownedActorAction)
					if cur == "Revive" or cur == "Rob" then
						actorChar:SetAttribute(ATTR.DownedActorAction, "")
					end
				end
				if typedAction == "Revive" then
					victim:SetAttribute(ATTR.BeingTreatedBy, tostring(player.UserId))
				end
				return
			end

			-- Confirm command
			local hold = serviceState.ActiveHolds[player]
			carryTriage.clearActorHold(player)

			local actorChar, victim, session = validateActionTarget(player, rawTarget)
			if not actorChar or not victim or not session or not isActionHealthEligible(typedAction, victim) then
				return
			end
			if (typedAction == "Rob" or typedAction == "Execute") and not ZoneService.IsPvpAllowed(actorChar, victim) then
				return
			end

			local reqSec = requiredHoldSec(player, typedAction)
			if not hold or hold.Action ~= typedAction or hold.Victim ~= victim then
				return
			end
			-- Small slack absorbs network jitter between HoldStart and Confirm
			if os.clock() - hold.StartedAt < reqSec * 0.85 then
				return
			end

			if typedAction == "Revive" then
				carryTriage.doRevive(player, victim)
			elseif typedAction == "Carry" then
				carryTriage.startCarry(player, actorChar, victim)
			elseif typedAction == "Rob" then
				carryTriage.doRob(player, actorChar, victim, session)
			elseif typedAction == "Execute" then
				finisherExec.startFinisher(player, actorChar, victim)
			end
		end
	)

	Players.PlayerRemoving:Connect(function(player: Player)
		carryTriage.clearActorHold(player)
		serviceState.LastFinisherStyleByActor[player] = nil
		local fin = serviceState.FinishersByActor[player]
		if fin then
			finisherExec.finishExecutionSession(fin)
		end
		local session = serviceState.CarriesByRescuer[player]
		if session then
			carryTriage.endCarry(session, nil)
		end
		local char = player.Character
		local carried = if char then serviceState.CarriedVictims[char] else nil
		if carried then
			carryTriage.endCarry(carried, "They left.")
		end
	end)

	local accum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < TICK_SEC then
			return
		end
		accum = 0.0
		stepCarries()
		stepFinishers()
		stepSessions()
	end)
end

return DownedInteractionService
