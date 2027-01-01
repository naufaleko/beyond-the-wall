--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local Types = require(script.Types)

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))

type CharacterRemoteBundle = Types.CharacterRemoteBundle
type CombatHooks = Types.CombatHooks
type GuardDirection = Types.GuardDirection
type DuelDodgeDir = Types.DuelDodgeDir
type LimbName = Types.LimbName
type SurvivalRemoteBundle = Types.SurvivalRemoteBundle
type BulletImpactPayload = Types.BulletImpactPayload
type ActiveDuelAttack = Types.ActiveDuelAttack
type FighterState = Types.FighterState

local DuelCombatService = {}

local ATTR = SurvivalTypes.Attributes
local OFFHAND_STAMINA_MULT = MedicalConfig.ArmCombat.OffHandStaminaMult

local serviceState: Types.ServiceState = {
	CombatHooks = {},
	Fighters = {},
	SurvivalRemotesRef = nil,
	CharRemotesRef = nil,
	AttackSeq = 0,
}
local started = false
local triggerExhaustStumble: (state: FighterState, awayFromChar: Model?, now: number) -> ()

function DuelCombatService.SetCombatHooks(hooks: CombatHooks)
	serviceState.CombatHooks = hooks
end

local function getNow(): number
	return Workspace:GetServerTimeNow()
end

local function isIncapacitated(char: Model): boolean
	if not char:IsDescendantOf(Workspace) then
		return true
	end
	if char:GetAttribute(ATTR.IsMonster) == true then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return true
	end
	if char:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	if
		char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
	then
		return true
	end
	if char:GetAttribute(ATTR.IsCarrying) == true or char:GetAttribute(ATTR.FinisherActive) == true then
		return true
	end
	if LimbHealthService.IsDowned(char) then
		return true
	end
	return false
end

local function isGuardBroken(char: Model): boolean
	return char:GetAttribute(ATTR.GuardBroken) == true
end

local function getOffHandStaminaScale(char: Model): number
	return if char:GetAttribute(ATTR.MeleeHand) == "Left" then OFFHAND_STAMINA_MULT else 1.0
end

local function findEquippedBlade(char: Model): Tool?
	for _, child in char:GetChildren() do
		if MeleeConfig.IsDuelBlade(child) then
			return child :: Tool
		end
	end
	return nil
end

local function hasEquippedBlade(char: Model): boolean
	return findEquippedBlade(char) ~= nil
end

local function isMedicalActionActive(char: Model, now: number): boolean
	if char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	return typeof(medEndsAt) == "number" and now < medEndsAt
end

local function hasAnyLegInjuryOrLimp(char: Model): boolean
	local adrenUntil = char:GetAttribute(ATTR.AdrenalineSuppressUntil)
	local hasAdrenaline = typeof(adrenUntil) == "number" and getNow() < adrenUntil
	local simLimp = char:GetAttribute("ActiveSimulatedLimp")
	if typeof(simLimp) == "string" and simLimp ~= "None" and not hasAdrenaline then
		return true
	end
	for partName in LimbConfig.LegNameSet do
		local part = char:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			if part:GetAttribute("LimbSevered") == true then
				return true
			end
			local hp = part:GetAttribute("LimbHealth")
			local maxHp = part:GetAttribute("LimbMaxHealth")
			if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0.0 then
				if (hp / maxHp) <= 0.0 and not hasAdrenaline then
					return true
				elseif not hasAdrenaline and (hp / maxHp) <= LimbConfig.InjuredThresholdRatio then
					return true
				end
			end
		end
	end
	return false
end

local function isSprintBlockedByWorldState(char: Model, now: number): boolean
	if isIncapacitated(char) or isMedicalActionActive(char, now) or hasAnyLegInjuryOrLimp(char) then
		return true
	end
	local mode = char:GetAttribute("ActiveRagdollMode")
	if mode ~= nil and mode ~= "ActiveWalk" then
		return true
	end
	local treated = char:GetAttribute(ATTR.BeingTreatedBy)
	if typeof(treated) == "string" and treated ~= "" then
		return true
	end
	local painUntil = char:GetAttribute(ATTR.PainStumbleUntil)
	if typeof(painUntil) == "number" and now < painUntil then
		return true
	end
	local actorAction = char:GetAttribute(ATTR.DownedActorAction)
	if typeof(actorAction) == "string" and actorAction ~= "" then
		return true
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute(ATTR.IsReloading) == true then
		return true
	end
	return false
end

local function cancelServerMedicalActionOnDodge(char: Model)
	if char:GetAttribute(ATTR.CarvingMonster) == true then
		char:SetAttribute(ATTR.CarvingMonster, false)
		char:SetAttribute("SurvivalCarveCancelledAt", getNow())
	end
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and medEndsAt > 0.0 then
		char:SetAttribute(ATTR.MedicalActionItem, "")
		char:SetAttribute(ATTR.MedicalActionEndsAt, 0.0)
	end
	local prop = char:FindFirstChild("ActiveMedicalProp")
	if prop then
		prop:Destroy()
	end
end

local function getRootPart(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function canDamage(attackerChar: Model, victimChar: Model): boolean
	local gate = serviceState.CombatHooks.IsPvpAllowed
	if not gate then
		return true
	end
	local ok, allowed = pcall(gate, attackerChar, victimChar)
	return not ok or allowed == true
end

local function notifyAttackLanded(attacker: Player?, victimChar: Model, damage: number, isLethal: boolean)
	if not attacker then
		return
	end
	local hook = serviceState.CombatHooks.OnAttackLanded
	if not hook then
		return
	end
	pcall(hook, attacker, victimChar, damage, isLethal)
end

local function syncFighterAttributes(state: FighterState, force: boolean?)
	local model = state.Model
	if not model.Parent then
		return
	end
	local rounded = math.floor(state.Stamina + 0.5)
	if force or rounded ~= state.LastReplicatedStamina then
		state.LastReplicatedStamina = rounded
		model:SetAttribute(ATTR.DuelStamina, rounded)
	end
	-- Unarmed / gun-holding targets have no melee blade guard; publish empty guard so HUD never renders fake defense
	local publishedGuard = if hasEquippedBlade(model) then state.Guard else ""
	if force or model:GetAttribute(ATTR.DuelGuard) ~= publishedGuard then
		model:SetAttribute(ATTR.DuelGuard, publishedGuard)
	end
	if force or model:GetAttribute(ATTR.DuelOos) ~= state.IsOos then
		model:SetAttribute(ATTR.DuelOos, state.IsOos)
	end
	local locked = state.LockedTarget ~= nil
	if force or model:GetAttribute(ATTR.DuelLockedOn) ~= locked then
		model:SetAttribute(ATTR.DuelLockedOn, locked)
	end
	local now = getNow()
	local exhaustVal = if state.ExhaustOpen and now < state.ExhaustStumbleUntil then state.ExhaustStumbleUntil else 0.0
	if force or model:GetAttribute(ATTR.DuelExhaustUntil) ~= exhaustVal then
		model:SetAttribute(ATTR.DuelExhaustUntil, exhaustVal)
	end
	if force or model:GetAttribute(ATTR.IsSprinting) ~= state.IsSprinting then
		model:SetAttribute(ATTR.IsSprinting, state.IsSprinting)
	end
	if force or model:GetAttribute(ATTR.IsWalkToggled) ~= state.IsWalkToggled then
		model:SetAttribute(ATTR.IsWalkToggled, state.IsWalkToggled)
	end
end

local function getFighterMaxStamina(state: FighterState): number
	if state.Player and state.Player.Parent then
		return DuelConfig.Stamina.Max + MasteryService.GetBonuses(state.Player).MaxStaminaAdd
	end
	return DuelConfig.Stamina.Max
end

local function syncHealthyPlayerGaitSpeed(state: FighterState, now: number)
	if not state.Player then
		return
	end
	local char = state.Model
	if isSprintBlockedByWorldState(char, now) then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	-- Do not overwrite temporary slow-walk overrides (Carry/Medical/Kneel <= 7.9 stud/s)
	if hum.WalkSpeed < 7.9 then
		return
	end
	local locoCfg = DuelConfig.Locomotion
	local speedMult = MasteryService.GetBonuses(state.Player).MoveSpeedMult
	local desired = (if state.IsSprinting
		then locoCfg.SprintSpeed
		elseif state.IsWalkToggled then locoCfg.WalkSpeed
		else locoCfg.JogSpeed) * speedMult
	if math.abs(hum.WalkSpeed - desired) > 0.15 then
		hum.WalkSpeed = desired
	end
end

local function getOrCreateFighter(char: Model): FighterState
	local existing = serviceState.Fighters[char]
	if existing then
		return existing
	end
	local created: FighterState = {
		Model = char,
		Player = Players:GetPlayerFromCharacter(char),
		Guard = "Top",
		LastGuardSwitchAt = 0.0,
		LockedTarget = nil,
		Stamina = DuelConfig.Stamina.Max,
		LastReplicatedStamina = DuelConfig.Stamina.Max,
		IsOos = false,
		LastStaminaSpendAt = 0.0,
		DodgeIFrameUntil = 0.0,
		LastDodgeAt = 0.0,
		LastDodgeStage = 0,
		LastParryAttemptAt = 0.0,
		ParryInvulnUntil = 0.0,
		BufferedParryDir = nil,
		BufferedParryAttackId = 0,
		BufferedParryUntil = 0.0,
		StaggeredUntil = 0.0,
		GuardLockedUntil = 0.0,
		AttackCooldownUntil = 0.0,
		ExhaustStumbleUntil = 0.0,
		ExhaustBreathPauseUntil = 0.0,
		ExhaustOpen = false,
		ExhaustForcedStumble = false,
		ExhaustStumbleSeq = 0,
		ComboCount = 0,
		LastComboHitAt = 0.0,
		ComboTarget = nil,
		LastAttackDir = nil,
		LastAttackDirAt = 0.0,
		ParryCounterUntil = 0.0,
		ParryCounterTarget = nil,
		ActiveAttack = nil,
		IsSprinting = false,
		IsWalkToggled = false,
		LastSprintDrainAt = 0.0,
	}
	serviceState.Fighters[char] = created
	syncFighterAttributes(created, true)
	return created
end

local function spendStamina(state: FighterState, cost: number, now: number)
	state.Stamina = math.max(0.0, state.Stamina - cost)
	state.LastStaminaSpendAt = now
	if state.Stamina <= 0.0 then
		state.IsOos = true
	end
	syncFighterAttributes(state, false)
end

function DuelCombatService.GetGuard(char: Model): GuardDirection
	local f = serviceState.Fighters[char]
	return if f then f.Guard else "Top"
end

function DuelCombatService.IsStaggered(char: Model): boolean
	local f = serviceState.Fighters[char]
	return f ~= nil and getNow() < f.StaggeredUntil
end

function DuelCombatService.HasActiveAttack(char: Model): boolean
	local f = serviceState.Fighters[char]
	return f ~= nil and f.ActiveAttack ~= nil and not f.ActiveAttack.Resolved
end

function DuelCombatService.HasIncomingAttackAgainst(char: Model): boolean
	for attackerModel, attacker in serviceState.Fighters do
		if attackerModel ~= char and attackerModel:IsDescendantOf(Workspace) then
			local atk = attacker.ActiveAttack
			if atk and not atk.Resolved and atk.Target == char then
				return true
			end
		end
	end
	return false
end

function DuelCombatService.IsGuardLocked(char: Model): boolean
	local f = serviceState.Fighters[char]
	if not f then
		return false
	end
	if f.ActiveAttack and not f.ActiveAttack.Resolved then
		return true
	end
	local now = getNow()
	return f.ExhaustOpen or now < f.GuardLockedUntil or now < f.StaggeredUntil or now < f.ExhaustStumbleUntil
end

function DuelCombatService.SetLockOn(char: Model, target: Model?)
	local state = getOrCreateFighter(char)
	if target and target ~= char and target:IsDescendantOf(Workspace) then
		local myRoot = getRootPart(char)
		local tRoot = getRootPart(target)
		if myRoot and tRoot and (tRoot.Position - myRoot.Position).Magnitude <= DuelConfig.LockOn.MaxMaintainRangeStuds then
			state.LockedTarget = target
			state.IsSprinting = false
			syncFighterAttributes(state, false)
			syncHealthyPlayerGaitSpeed(state, getNow())
			return
		end
	end
	state.LockedTarget = nil
	syncFighterAttributes(state, false)
	syncHealthyPlayerGaitSpeed(state, getNow())
end

local function canFighterSprint(state: FighterState, now: number): boolean
	if state.LockedTarget ~= nil or state.ExhaustOpen or now < state.ExhaustStumbleUntil or now < state.StaggeredUntil then
		return false
	end
	if state.ActiveAttack ~= nil and not state.ActiveAttack.Resolved then
		return false
	end
	return not isSprintBlockedByWorldState(state.Model, now)
end

function DuelCombatService.SetSprintState(char: Model, active: boolean): boolean
	local state = getOrCreateFighter(char)
	local now = getNow()
	if not active then
		if state.IsSprinting then
			state.IsSprinting = false
			syncFighterAttributes(state, false)
			syncHealthyPlayerGaitSpeed(state, now)
		end
		return true
	end
	if not canFighterSprint(state, now) then
		if state.IsSprinting then
			state.IsSprinting = false
			syncFighterAttributes(state, false)
			syncHealthyPlayerGaitSpeed(state, now)
		end
		return false
	end
	local sCfg = DuelConfig.Stamina
	local minRequired = if state.IsSprinting then sCfg.SprintStopFloorStamina else sCfg.SprintMinStartStamina
	if state.Stamina < minRequired then
		return false
	end
	state.IsSprinting = true
	state.IsWalkToggled = false
	syncFighterAttributes(state, false)
	syncHealthyPlayerGaitSpeed(state, now)
	return true
end

function DuelCombatService.SetWalkToggle(char: Model, active: boolean): boolean
	local state = getOrCreateFighter(char)
	local now = getNow()
	state.IsWalkToggled = active
	if active and state.IsSprinting then
		state.IsSprinting = false
	end
	syncFighterAttributes(state, false)
	syncHealthyPlayerGaitSpeed(state, now)
	return true
end

function DuelCombatService.SetGuard(char: Model, dir: GuardDirection): boolean
	if not DuelConfig.IsValidDirection(dir) then
		return false
	end
	local state = getOrCreateFighter(char)
	-- Lock guard direction once a swing commits until impact resolves
	if state.ActiveAttack and not state.ActiveAttack.Resolved then
		return false
	end
	local now = getNow()
	if state.ExhaustOpen or now < state.GuardLockedUntil or now < state.StaggeredUntil or now < state.ExhaustStumbleUntil then
		return false
	end
	if now - state.LastGuardSwitchAt < DuelConfig.Timing.GuardSwitchCooldownSec then
		return false
	end
	if state.Guard ~= dir and state.BufferedParryDir ~= dir then
		state.BufferedParryAttackId = 0
		state.BufferedParryUntil = 0.0
	end
	state.Guard = dir
	state.LastGuardSwitchAt = now
	syncFighterAttributes(state, false)
	return true
end

local function cancelSprintAndSync(state: FighterState, now: number)
	if state.IsSprinting then
		state.IsSprinting = false
		state.Model:SetAttribute(ATTR.IsSprinting, false)
		syncHealthyPlayerGaitSpeed(state, now)
	end
end

function DuelCombatService.StartAttack(char: Model, dir: GuardDirection, isHeavy: boolean, targetOverride: Model?): boolean
	if not DuelConfig.IsValidDirection(dir) then
		return false
	end
	if isIncapacitated(char) or isGuardBroken(char) or not hasEquippedBlade(char) then
		return false
	end
	local state = getOrCreateFighter(char)
	local now = getNow()
	cancelSprintAndSync(state, now)
	if isMedicalActionActive(char, now) then
		return false
	end
	if now < state.StaggeredUntil or now < state.AttackCooldownUntil or state.ExhaustOpen then
		return false
	end
	if state.ActiveAttack and not state.ActiveAttack.Resolved then
		return false
	end

	local tCfg = DuelConfig.Timing
	local sCfg = DuelConfig.Stamina
	local isParryCounter = now <= state.ParryCounterUntil

	local target = targetOverride or state.LockedTarget
	if isParryCounter and state.ParryCounterTarget and state.ParryCounterTarget:IsDescendantOf(Workspace) then
		local rRoot = getRootPart(state.ParryCounterTarget)
		local myRoot = getRootPart(char)
		local rHum = state.ParryCounterTarget:FindFirstChildOfClass("Humanoid")
		if rHum and rHum.Health > 0 and rRoot and myRoot and (rRoot.Position - myRoot.Position).Magnitude <= (DuelConfig.LockOn.EngageReachStuds + 5.0) then
			target = state.ParryCounterTarget
		else
			target = target or state.ParryCounterTarget
		end
	end
	if target and (target == char or not target:IsDescendantOf(Workspace)) then
		target = nil
	end

	local targetExhausted = false
	local targetStumbling = false
	if target then
		local tFighter = serviceState.Fighters[target]
		if tFighter and (tFighter.ExhaustOpen or now < tFighter.ExhaustStumbleUntil) then
			targetExhausted = true
			targetStumbling = true
		elseif target:GetAttribute("ActiveRagdollMode") == "Stumble" then
			targetStumbling = true
		end
	end

	-- Attacks started during Shield Break Stumble or right after a clean Parry bypass opponent block
	local unblockable = (isParryCounter and (state.ParryCounterTarget == nil or target == state.ParryCounterTarget))
		or targetExhausted
		or targetStumbling

	-- Penalize mindless same-direction spam (+35% stamina, -20% damage) so directional mix-ups stay the core meta
	local isSpamDir = not isParryCounter
		and state.LastAttackDir == dir
		and (now - state.LastAttackDirAt) <= tCfg.SameDirSpamWindowSec
	state.LastAttackDir = dir
	state.LastAttackDirAt = now
	state.Guard = dir

	local baseCost = (if isHeavy then sCfg.HeavyCost else sCfg.LightCost) * getOffHandStaminaScale(char)
	if isSpamDir then
		baseCost *= sCfg.SameDirSpamStaminaMult
	end
	local cost = if isParryCounter then baseCost * 0.5 else baseCost
	if cost > 0.0 then
		spendStamina(state, cost, now)
	end

	local continuingCombo = state.ComboCount >= 1
		and state.ComboCount < 3
		and (now - state.LastComboHitAt) <= tCfg.ComboWindowSec
		and (target == nil or state.ComboTarget == nil or state.ComboTarget == target)
	local predictedComboStep = if continuingCombo then state.ComboCount + 1 else 1
	-- Scale base Duel swing speed directly from the equipped blade's length (shorter = faster, longer = slower)
	local bladeLenMult = MeleeConfig.GetToolAttackDurationMult(findEquippedBlade(char))
	local duration = (if isHeavy then tCfg.HeavyDurationSec else tCfg.LightDurationSec) * bladeLenMult
	if isParryCounter then
		duration *= tCfg.ParryCounterSpeedMult
	elseif targetExhausted then
		duration *= 0.86
	elseif continuingCombo then
		duration *= tCfg.ComboChainSpeedMult
	end

	local impactRatio = if isHeavy then tCfg.HeavyImpactRatio else tCfg.LightImpactRatio
	local parryStartRatio = if isHeavy then tCfg.HeavyParryStartRatio else tCfg.LightParryStartRatio
	local parryEndRatio = if isHeavy then tCfg.HeavyParryEndRatio else tCfg.LightParryEndRatio

	serviceState.AttackSeq += 1
	state.ParryCounterUntil = 0.0
	state.ParryCounterTarget = nil

	state.ActiveAttack = {
		Id = serviceState.AttackSeq,
		Target = target,
		Direction = dir,
		IsHeavy = isHeavy,
		StartAt = now,
		Duration = duration,
		ImpactAt = now + duration * impactRatio,
		ParryStartAt = now + duration * parryStartRatio,
		ParryEndAt = now + duration * parryEndRatio,
		Resolved = false,
		ParryCounterBonus = isParryCounter,
		IsSpamDir = isSpamDir,
		Unblockable = unblockable,
	}

	syncFighterAttributes(state, false)
	if serviceState.SurvivalRemotesRef then
		serviceState.SurvivalRemotesRef.DuelEvent:FireAllClients(
			"AttackStart",
			char,
			target,
			dir,
			isHeavy,
			duration,
			serviceState.AttackSeq,
			isParryCounter,
			now,
			predictedComboStep
		)
	end
	return true
end

triggerExhaustStumble = function(state: FighterState, awayFromChar: Model?, now: number)
	local model = state.Model
	if not model:IsDescendantOf(Workspace) or state.ExhaustOpen then
		return
	end
	if state.ActiveAttack then
		state.ActiveAttack.Resolved = true
		state.ActiveAttack = nil
	end
	state.BufferedParryAttackId = 0
	state.BufferedParryUntil = 0.0
	state.BufferedParryDir = nil
	state.ComboCount = 0
	state.ComboTarget = nil
	state.ParryCounterUntil = 0.0
	state.ParryCounterTarget = nil
	state.IsSprinting = false
	state.Stamina = 0.0
	state.IsOos = true
	state.LastStaminaSpendAt = now

	-- Clean 2-state Shield Break: stumble open while stamina refills 0% -> 100% (~2.02s), then immediately restore full combat
	local tCfg = DuelConfig.Timing
	local sCfg = DuelConfig.Stamina
	local maxStam = getFighterMaxStamina(state)
	local openDur = tCfg.ExhaustBreathPauseSec + (maxStam / math.max(sCfg.ExhaustRechargePerSec, 1.0))
	state.ExhaustOpen = true
	state.ExhaustForcedStumble = true
	state.ExhaustBreathPauseUntil = now + tCfg.ExhaustBreathPauseSec
	state.ExhaustStumbleUntil = now + openDur
	state.StaggeredUntil = math.max(state.StaggeredUntil, now + openDur)
	state.ExhaustStumbleSeq += 1

	local exhaustPushDir = Vector3.zero
	local myRoot = getRootPart(model)
	local myTorso = model:FindFirstChild("UpperTorso")
	if myRoot and myTorso and myTorso:IsA("BasePart") then
		local awayVec = -myRoot.CFrame.LookVector
		if awayFromChar then
			local otherRoot = getRootPart(awayFromChar)
			if otherRoot then
				local diff = myRoot.Position - otherRoot.Position
				local flat = Vector3.new(diff.X, 0.0, diff.Z)
				if flat.Magnitude > 1e-3 then
					awayVec = flat.Unit
				end
			end
		end
		local flatAway = Vector3.new(awayVec.X, 0.0, awayVec.Z)
		if flatAway.Magnitude > 1e-3 then
			exhaustPushDir = flatAway.Unit
			local impulseDir = (exhaustPushDir + Vector3.new(0.0, 0.16, 0.0)).Unit
			myTorso:ApplyImpulse(impulseDir * (myTorso.Mass * tCfg.ExhaustKnockbackMassMult))
		end
	end

	if model:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll" and not isIncapacitated(model) then
		RagdollRigSetup.SetCharacterMode(model, "Stumble")
	end
	if exhaustPushDir.Magnitude > 1e-3 then
		HitReactionController.TriggerStumbleImpulse(model, exhaustPushDir, 3.0)
	end
	syncFighterAttributes(state, true)

	if serviceState.SurvivalRemotesRef then
		serviceState.SurvivalRemotesRef.DuelEvent:FireAllClients("ExhaustStumble", model, openDur, awayFromChar)
	end
end

local function executeParrySuccess(
	defender: FighterState,
	char: Model,
	attacker: FighterState,
	attackerModel: Model,
	atk: ActiveDuelAttack,
	incomingForDefender: GuardDirection,
	now: number
)
	defender.LastParryAttemptAt = now
	defender.BufferedParryAttackId = 0
	defender.BufferedParryUntil = 0.0
	defender.BufferedParryDir = nil
	atk.Resolved = true
	attacker.ActiveAttack = nil
	attacker.ComboCount = 0
	attacker.ComboTarget = nil

	spendStamina(attacker, DuelConfig.Stamina.ParriedPenaltyCost, now)

	local attackerBlade = findEquippedBlade(attackerModel)
	local attackerWId = if attackerBlade then attackerBlade:GetAttribute("WeaponId") else nil
	local heavyParryDrain = if attackerWId == "Warhammer"
		then 38.0
		elseif attackerWId == "Greatsword" or attackerWId == "Halberd" then 26.0
		elseif attackerWId == "TwinKatanas" then 14.0
		else 0.0

	if heavyParryDrain > 0.0 then
		-- Parrying a heavy special weapon still opens a counter window, but drains heavy stamina from the defender
		spendStamina(defender, heavyParryDrain, now)
	else
		-- Clean 1-tier Parry reward: +20 Stamina and brief +15% counter window on next Light or Heavy strike
		defender.Stamina = math.min(getFighterMaxStamina(defender), defender.Stamina + DuelConfig.Stamina.ParryRewardStamina)
	end
	local defBonuses = if defender.Player and defender.Player.Parent then MasteryService.GetBonuses(defender.Player) else nil
	if defBonuses and defBonuses.BpComParryRefill then
		defender.Stamina = math.min(getFighterMaxStamina(defender), defender.Stamina + 18.0)
	end
	defender.ParryCounterUntil = now + DuelConfig.Timing.ParryCounterWindowSec
	defender.ParryCounterTarget = attackerModel
	defender.ParryInvulnUntil = now + DuelConfig.Timing.AutoParryGraceSec
	syncFighterAttributes(defender, false)

	local exhaustedNow = attacker.Stamina <= 0.0
	local tCfg = DuelConfig.Timing
	local baseStagger = if exhaustedNow
		then 0.0
		else DuelConfig.ScaleByFatigue(tCfg.ParryStaggerMinSec, tCfg.ParryStaggerMaxSec, attacker.Stamina)
	local parryStagger = if baseStagger > 0.0 and defBonuses and defBonuses.BpComParryRefill
		then baseStagger + 0.25
		else baseStagger

	if serviceState.SurvivalRemotesRef then
		serviceState.SurvivalRemotesRef.DuelEvent:FireAllClients(
			"ParrySuccess",
			char,
			attackerModel,
			incomingForDefender,
			atk.IsHeavy,
			atk.Id,
			parryStagger
		)
	end

	if exhaustedNow then
		triggerExhaustStumble(attacker, char, now)
	else
		attacker.StaggeredUntil = math.max(attacker.StaggeredUntil, now + parryStagger)
		attacker.GuardLockedUntil = math.max(attacker.GuardLockedUntil, now + parryStagger)
		attacker.AttackCooldownUntil = math.max(attacker.AttackCooldownUntil, now + parryStagger)
		local defRoot = getRootPart(char)
		local atkRoot = getRootPart(attackerModel)
		local atkTorso = attackerModel:FindFirstChild("UpperTorso")
		if defRoot and atkRoot and atkTorso and atkTorso:IsA("BasePart") then
			local pushVec = atkRoot.Position - defRoot.Position
			local flatPush = Vector3.new(pushVec.X, 0.0, pushVec.Z)
			if flatPush.Magnitude > 1e-3 then
				atkTorso:ApplyImpulse((flatPush.Unit + Vector3.new(0, 0.12, 0)).Unit * (atkTorso.Mass * 4.2))
			end
		end
	end
end

function DuelCombatService.AttemptParry(char: Model, dir: GuardDirection, clientPressServerTime: number?): (boolean, boolean)
	if not DuelConfig.IsValidDirection(dir) then
		return false, false
	end
	if isIncapacitated(char) or isGuardBroken(char) or not hasEquippedBlade(char) then
		return false, false
	end
	local defender = getOrCreateFighter(char)
	local now = getNow()
	cancelSprintAndSync(defender, now)
	if isMedicalActionActive(char, now) then
		return false, true
	end
	local defPainUntil = char:GetAttribute(ATTR.PainStumbleUntil)
	local defInStumble = char:GetAttribute("ActiveRagdollMode") == "Stumble"
		or defender.ExhaustOpen
		or now < defender.ExhaustStumbleUntil
		or (typeof(defPainUntil) == "number" and now < defPainUntil)
	if defender.ExhaustOpen or now < defender.StaggeredUntil or defInStumble then
		return false, true
	end
	if now - defender.LastParryAttemptAt < DuelConfig.Timing.ParryAttemptCooldownSec then
		return false, false
	end

	local defRoot = getRootPart(char)
	if not defRoot then
		return false, false
	end

	defender.Guard = dir
	syncFighterAttributes(defender, false)

	local evalNow = if typeof(clientPressServerTime) == "number"
		then math.clamp(clientPressServerTime, now - 0.14, now)
		else now
	local lagBuffer = DuelConfig.Timing.ParryLagCompensationSec
	local maxDist = DuelConfig.LockOn.EngageReachStuds + 4.5
	local wrongSideDir: GuardDirection? = nil
	local wrongSideRatio = 0.0
	local bufferedAtk: ActiveDuelAttack? = nil

	for attackerModel, attacker in serviceState.Fighters do
		if attackerModel == char or not attackerModel:IsDescendantOf(Workspace) then
			continue
		end
		local atk = attacker.ActiveAttack
		if not atk or atk.Resolved or atk.Unblockable then
			continue
		end
		if atk.Target ~= nil and atk.Target ~= char then
			continue
		end
		local atkRoot = getRootPart(attackerModel)
		if not atkRoot or (atkRoot.Position - defRoot.Position).Magnitude > maxDist then
			continue
		end

		local incomingForDefender = DuelConfig.MirrorDirection(atk.Direction)
		local progress = (now - atk.StartAt) / math.max(atk.Duration, 0.1)
		if dir ~= incomingForDefender then
			if progress > wrongSideRatio then
				wrongSideRatio = progress
				wrongSideDir = incomingForDefender
			end
			continue
		end

		local inImmediateWindow = (now >= (atk.ParryStartAt - lagBuffer) or evalNow >= (atk.ParryStartAt - 0.04))
			and now <= (atk.ImpactAt + 0.03)
		if inImmediateWindow then
			executeParrySuccess(defender, char, attacker, attackerModel, atk, incomingForDefender, now)
			return true, true
		end

		-- Slightly early click on matching direction: buffer parry cleanly instead of launching an unintended Heavy attack
		if now < (atk.ParryStartAt - lagBuffer) and progress >= 0.06 then
			bufferedAtk = atk
		end
	end

	if bufferedAtk then
		defender.BufferedParryDir = dir
		defender.BufferedParryAttackId = bufferedAtk.Id
		defender.BufferedParryUntil = math.min(
			bufferedAtk.ImpactAt,
			math.max(bufferedAtk.ParryStartAt + 0.16, now + DuelConfig.Timing.ParryBufferLeadSec)
		)
		return false, true
	end

	-- Mid-swing wrong-side click: give crisp feedback & keep guard intact instead of sabotaging into Heavy windup
	if wrongSideDir and wrongSideRatio >= 0.25 then
		defender.LastParryAttemptAt = now - DuelConfig.Timing.ParryAttemptCooldownSec * 0.45
		if serviceState.SurvivalRemotesRef then
			serviceState.SurvivalRemotesRef.DuelEvent:FireAllClients("ParryMiss", char, "WrongSide", wrongSideDir)
		end
		return false, true
	end

	return false, false
end

function DuelCombatService.IsDodgeIFrameActive(char: Model, extraGraceSec: number?): boolean
	local state = serviceState.Fighters[char]
	if not state then
		return false
	end
	local extra = if typeof(extraGraceSec) == "number" and extraGraceSec > 0.0 then extraGraceSec else 0.0
	return getNow() <= (state.DodgeIFrameUntil + extra)
end

function DuelCombatService.AttemptDodge(char: Model, dodgeDir: DuelDodgeDir, allowChainRoll: boolean?): boolean
	if dodgeDir ~= "Left" and dodgeDir ~= "Right" and dodgeDir ~= "Back" and dodgeDir ~= "Forward" then
		return false
	end
	if isIncapacitated(char) then
		return false
	end
	local state = getOrCreateFighter(char)
	local now = getNow()
	if now < state.StaggeredUntil or now < state.AttackCooldownUntil or state.ExhaustOpen then
		return false
	end

	local tCfg = DuelConfig.Timing
	local sCfg = DuelConfig.Stamina
	local sinceLast = now - state.LastDodgeAt
	local isStage2Roll = allowChainRoll == true
		and state.LastDodgeStage == 1
		and sinceLast >= tCfg.DodgeChainMinSec
		and sinceLast <= tCfg.DodgeChainWindowSec

	if not isStage2Roll then
		local requiredCd = if state.LastDodgeStage == 2 then tCfg.RollDodgeCooldownSec else tCfg.DodgeCooldownSec
		if sinceLast < requiredCd then
			return false
		end
	end

	local stage = if isStage2Roll then 2 else 1
	local iFrameDur = if isStage2Roll then tCfg.RollDodgeIFrameSec else tCfg.DodgeIFrameDurationSec
	local dodgeMult = if state.Player and state.Player.Parent then MasteryService.GetBonuses(state.Player).DodgeStaminaMult else 1.0
	local staminaCost = (if isStage2Roll then sCfg.RollDodgeCost else sCfg.DodgeCost) * dodgeMult

	state.LastDodgeAt = now
	state.LastDodgeStage = stage
	state.DodgeIFrameUntil = now + iFrameDur
	state.IsSprinting = false
	cancelServerMedicalActionOnDodge(char)
	spendStamina(state, staminaCost, now)

	if serviceState.SurvivalRemotesRef then
		serviceState.SurvivalRemotesRef.DuelEvent:FireAllClients("DodgeEvade", char, dodgeDir, stage)
	end
	if state.Stamina <= 0.0 then
		triggerExhaustStumble(state, state.LockedTarget, now)
	end
	return true
end


local impactResolver = require(script.ImpactResolver)(serviceState, {
	canDamage = canDamage,
	getRootPart = getRootPart,
	findEquippedBlade = findEquippedBlade,
	hasEquippedBlade = hasEquippedBlade,
	isIncapacitated = isIncapacitated,
	isGuardBroken = isGuardBroken,
	getOffHandStaminaScale = getOffHandStaminaScale,
	getOrCreateFighter = getOrCreateFighter,
	getFighterMaxStamina = getFighterMaxStamina,
	syncFighterAttributes = syncFighterAttributes,
	spendStamina = spendStamina,
	notifyAttackLanded = notifyAttackLanded,
	triggerExhaustStumble = function(st: FighterState, away: Model?, now: number)
		triggerExhaustStumble(st, away, now)
	end,
	isDodgeIFrameActive = function(char: Model, extra: number?): boolean
		return DuelCombatService.IsDodgeIFrameActive(char, extra)
	end,
})
function DuelCombatService.Start(survivalRemotes: SurvivalRemoteBundle, charRemotes: CharacterRemoteBundle)
	if started then
		return
	end
	started = true
	serviceState.SurvivalRemotesRef = survivalRemotes
	serviceState.CharRemotesRef = charRemotes

	survivalRemotes.DuelAction.OnServerEvent:Connect(function(player: Player, rawAction: unknown, arg1: unknown, arg2: unknown, arg3: unknown, arg4: unknown)
		local char = player.Character
		if not char or not char:IsDescendantOf(Workspace) then
			return
		end

		if rawAction == "LockOn" then
			local target = if typeof(arg1) == "Instance" and arg1:IsA("Model") then arg1 :: Model else nil
			DuelCombatService.SetLockOn(char, target)
		elseif rawAction == "Unlock" then
			DuelCombatService.SetLockOn(char, nil)
		elseif rawAction == "Guard" then
			if DuelConfig.IsValidDirection(arg1) then
				DuelCombatService.SetGuard(char, arg1 :: GuardDirection)
			end
		elseif rawAction == "Attack" then
			if DuelConfig.IsValidDirection(arg1) then
				local isHeavy = arg2 == true
				local target = if typeof(arg3) == "Instance" and arg3:IsA("Model") then arg3 :: Model else nil
				DuelCombatService.StartAttack(char, arg1 :: GuardDirection, isHeavy, target)
			end
		elseif rawAction == "Parry" then
			-- Heavy = Parry: try live Parry first; if no incoming strike to parry, launch Heavy Attack cleanly
			if DuelConfig.IsValidDirection(arg1) then
				local dir = arg1 :: GuardDirection
				local allowHeavyFallback = arg2 ~= false
				local target = if typeof(arg3) == "Instance" and arg3:IsA("Model") then arg3 :: Model else nil
				local clientPressTime = if typeof(arg4) == "number" then arg4 else nil
				local parried, suppressHeavy = DuelCombatService.AttemptParry(char, dir, clientPressTime)
				if not parried and not suppressHeavy and allowHeavyFallback then
					DuelCombatService.StartAttack(char, dir, true, target)
				end
			end
		elseif rawAction == "Dodge" or rawAction == "QuickDodge" then
			if arg1 == "Left" or arg1 == "Right" or arg1 == "Back" or arg1 == "Forward" then
				DuelCombatService.AttemptDodge(char, arg1 :: DuelDodgeDir, rawAction == "QuickDodge")
			end
		elseif rawAction == "SprintState" then
			if typeof(arg1) == "boolean" then
				DuelCombatService.SetSprintState(char, arg1)
			end
		elseif rawAction == "WalkToggle" then
			if typeof(arg1) == "boolean" then
				DuelCombatService.SetWalkToggle(char, arg1)
			end
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local now = getNow()
		local sCfg = DuelConfig.Stamina
		local parryMaxDist = DuelConfig.LockOn.EngageReachStuds + 4.5
		for model, state in serviceState.Fighters do
			if not model:IsDescendantOf(Workspace) then
				serviceState.Fighters[model] = nil
				continue
			end

			local atk = state.ActiveAttack
			if atk and not atk.Resolved then
				-- Resolve buffered early Parry right as the attack enters its live Parry window
				if not atk.Unblockable and atk.Target and now >= (atk.ParryStartAt - 0.02) and now <= atk.ImpactAt then
					local def = serviceState.Fighters[atk.Target]
					if
						def
						and def.BufferedParryAttackId == atk.Id
						and now <= def.BufferedParryUntil
						and not def.ExhaustOpen
						and now >= def.StaggeredUntil
						and not isIncapacitated(def.Model)
						and not isGuardBroken(def.Model)
						and hasEquippedBlade(def.Model)
					then
						local incomingDir = DuelConfig.MirrorDirection(atk.Direction)
						local atkRoot = getRootPart(model)
						local defRoot = getRootPart(def.Model)
						if
							def.Guard == incomingDir
							and atkRoot
							and defRoot
							and (atkRoot.Position - defRoot.Position).Magnitude <= parryMaxDist
						then
							executeParrySuccess(def, def.Model, state, model, atk, incomingDir, now)
							atk = nil
						end
					end
				end

				if atk and not atk.Resolved and now >= atk.ImpactAt then
					impactResolver.resolveAttackImpact(state, atk, now)
				end
			end

			if state.IsSprinting then
				if not canFighterSprint(state, now) or state.Stamina <= sCfg.SprintStopFloorStamina then
					state.IsSprinting = false
					syncFighterAttributes(state, false)
					syncHealthyPlayerGaitSpeed(state, now)
				else
					local rootPart = getRootPart(model)
					local hum = model:FindFirstChildOfClass("Humanoid")
					local vel = if rootPart then rootPart.AssemblyLinearVelocity else Vector3.zero
					local planarSpeed = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
					local activelyMoving = planarSpeed > 2.0 or (hum ~= nil and hum.MoveDirection.Magnitude > 0.15 and planarSpeed > 0.6)
					if activelyMoving then
						state.Stamina = math.max(sCfg.SprintStopFloorStamina, state.Stamina - sCfg.SprintDrainPerSec * dt)
						state.LastSprintDrainAt = now
						if state.Stamina <= sCfg.SprintStopFloorStamina + 0.01 then
							state.IsSprinting = false
						end
						syncFighterAttributes(state, false)
					end
					syncHealthyPlayerGaitSpeed(state, now)
				end
			else
				syncHealthyPlayerGaitSpeed(state, now)
			end

			if state.ExhaustOpen then
				local maxStam = getFighterMaxStamina(state)
				if now >= state.ExhaustBreathPauseUntil then
					state.Stamina = math.min(maxStam, state.Stamina + sCfg.ExhaustRechargePerSec * dt)
					if state.Stamina >= maxStam - 0.1 or now >= state.ExhaustStumbleUntil + 0.35 then
						state.Stamina = maxStam
						state.ExhaustOpen = false
						state.IsOos = false
						state.ExhaustStumbleUntil = 0.0
						state.StaggeredUntil = math.min(state.StaggeredUntil, now)
						syncFighterAttributes(state, true)
					else
						syncFighterAttributes(state, false)
					end
				end
			elseif
				not state.IsSprinting
				and state.ActiveAttack == nil
				and now >= state.ExhaustStumbleUntil
				and (now - state.LastStaminaSpendAt) >= sCfg.RegenDelaySec
				and (now - state.LastSprintDrainAt) >= sCfg.SprintRegenDelaySec
			then
				local maxStam = getFighterMaxStamina(state)
				if state.Stamina < maxStam then
					state.Stamina = math.min(maxStam, state.Stamina + sCfg.RegenPerSec * dt)
					if state.IsOos and state.Stamina > 5.0 then
						state.IsOos = false
					end
					syncFighterAttributes(state, false)
				end
			end

			-- Persistently clear exhaust-induced Stumble even if the fighter fell into FullRagdoll and stood back up later
			if state.ExhaustForcedStumble and not state.ExhaustOpen then
				local curMode = model:GetAttribute("ActiveRagdollMode")
				if curMode == "ActiveWalk" then
					state.ExhaustForcedStumble = false
				elseif curMode == "Stumble" then
					local painAttr = model:GetAttribute(ATTR.PainStumbleUntil)
					local inPain = typeof(painAttr) == "number" and now < painAttr
					if
						model:GetAttribute(LimbConfig.IsDeadAttribute) == true
						or model:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
						or LimbHealthService.IsDowned(model)
						or LimbHealthService.GetVitality(model) <= (LimbConfig.MaxVitality * LimbConfig.LowHpStumbleThresholdRatio)
					then
						state.ExhaustForcedStumble = false
					elseif not inPain then
						state.ExhaustForcedStumble = false
						RagdollRigSetup.SetCharacterMode(model, "ActiveWalk")
					end
				end
			end
		end
	end)
end

-- Restores Stamina immediately (used by Finisher Adrenaline Surge)
function DuelCombatService.RestoreStamina(char: Model, amount: number)
	if amount <= 0 or not char:IsDescendantOf(Workspace) then
		return
	end
	local state = getOrCreateFighter(char)
	local maxStam = getFighterMaxStamina(state)
	state.Stamina = math.clamp(state.Stamina + amount, 0.0, maxStam)
	if state.IsOos and state.Stamina > 5.0 then
		state.IsOos = false
	end
	syncFighterAttributes(state, true)
end

-- Alert blade fighter holding active directional DuelGuard grazes incoming Light rounds at Stamina cost
function DuelCombatService.TryGrazeBulletOnGuard(victimChar: Model, shooterPos: Vector3, ammoType: string): (boolean, number)
	local gCfg = DuelConfig.BulletGraze
	if not gCfg.Enabled or ammoType ~= "Light" then
		return false, 1.0
	end
	if not hasEquippedBlade(victimChar) or isIncapacitated(victimChar) or isGuardBroken(victimChar) then
		return false, 1.0
	end
	local now = getNow()
	if isMedicalActionActive(victimChar, now) then
		return false, 1.0
	end
	local defender = getOrCreateFighter(victimChar)
	local defPainUntil = victimChar:GetAttribute(ATTR.PainStumbleUntil)
	local stumbling = victimChar:GetAttribute("ActiveRagdollMode") == "Stumble"
		or defender.ExhaustOpen
		or now < defender.ExhaustStumbleUntil
		or now < defender.StaggeredUntil
		or (typeof(defPainUntil) == "number" and now < defPainUntil)
	if stumbling or (defender.ActiveAttack ~= nil and not defender.ActiveAttack.Resolved) then
		return false, 1.0
	end

	local root = getRootPart(victimChar)
	if not root then
		return false, 1.0
	end
	local toShooter = shooterPos - root.Position
	local flatTo = Vector3.new(toShooter.X, 0.0, toShooter.Z)
	local flatLook = Vector3.new(root.CFrame.LookVector.X, 0.0, root.CFrame.LookVector.Z)
	local flatRight = Vector3.new(root.CFrame.RightVector.X, 0.0, root.CFrame.RightVector.Z)
	if flatTo.Magnitude <= 1e-3 or flatLook.Magnitude <= 1e-3 or flatRight.Magnitude <= 1e-3 then
		return false, 1.0
	end
	local unitTo = flatTo.Unit
	if unitTo:Dot(flatLook.Unit) < gCfg.FacingDotThreshold then
		return false, 1.0
	end

	local rightDot = unitTo:Dot(flatRight.Unit)
	local guardDir = defender.Guard
	local sectorMatch = if guardDir == "Top"
		then math.abs(rightDot) <= 0.62
		elseif guardDir == "Left" then rightDot <= 0.24
		else rightDot >= -0.24
	if not sectorMatch and now > defender.ParryInvulnUntil then
		return false, 1.0
	end

	local cost = gCfg.StaminaCostLight * getOffHandStaminaScale(victimChar)
	spendStamina(defender, cost, now)
	if serviceState.SurvivalRemotesRef then
		serviceState.SurvivalRemotesRef.DuelEvent:FireAllClients("BlockClash", victimChar, nil, guardDir, false, 0, 0.12)
	end
	if defender.Stamina <= 0.0 then
		triggerExhaustStumble(defender, nil, now)
	end
	return true, gCfg.DamageMultiplier
end

return DuelCombatService
