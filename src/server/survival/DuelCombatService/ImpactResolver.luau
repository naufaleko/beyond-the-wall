--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local MasteryService = require(script.Parent.Parent:WaitForChild("MasteryService"))
local Types = require(script.Parent.Types)

type FighterState = Types.FighterState
type ActiveDuelAttack = Types.ActiveDuelAttack
type LimbName = Types.LimbName
type BulletImpactPayload = Types.BulletImpactPayload
type ServiceState = Types.ServiceState

local ATTR = SurvivalTypes.Attributes

return function(state: ServiceState, helpers: any)
local function isBlockedByWall(attackerChar: Model, targetChar: Model, fromPos: Vector3, toPos: Vector3): boolean
	local excludes: { Instance } = { attackerChar }
	local debris = Workspace:FindFirstChild("SeveredLimbDebris")
	if debris then
		table.insert(excludes, debris)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	local res = Workspace:Raycast(fromPos, toPos - fromPos, params)
	if not res then
		return false
	end
	if res.Instance:IsDescendantOf(targetChar) then
		return false
	end
	-- Nearby NPCs/players standing between duelists are not solid walls
	local hitModel = res.Instance:FindFirstAncestorOfClass("Model")
	if hitModel and hitModel:FindFirstChildOfClass("Humanoid") then
		return false
	end
	return res.Instance.CanCollide
end

local function resolveAttackImpact(attacker: FighterState, atk: ActiveDuelAttack, now: number)
	atk.Resolved = true
	attacker.ActiveAttack = nil
	local tCfg = DuelConfig.Timing
	local chainDelay = if atk.Unblockable then tCfg.StumbleComboChainDelaySec else tCfg.PostAttackChainDelaySec
	attacker.GuardLockedUntil = math.max(attacker.GuardLockedUntil, now + tCfg.PostAttackGuardLockSec)
	attacker.AttackCooldownUntil = math.max(attacker.AttackCooldownUntil, now + chainDelay)

	local function resetAttackerCombo(checkExhaust: boolean?)
		attacker.ComboCount = 0
		attacker.ComboTarget = nil
		if checkExhaust and attacker.Stamina <= 0.0 and not attacker.ExhaustOpen then
			helpers.triggerExhaustStumble(attacker, atk.Target, now)
		end
	end

	local attackerChar = attacker.Model
	if helpers.isIncapacitated(attackerChar) or not helpers.hasEquippedBlade(attackerChar) then
		resetAttackerCombo(false)
		return
	end
	local atkRoot = helpers.getRootPart(attackerChar)
	if not atkRoot then
		resetAttackerCombo(false)
		return
	end

	local targetChar = atk.Target
	if not targetChar or not targetChar:IsDescendantOf(Workspace) then
		resetAttackerCombo(true)
		return
	end
	local targetHum = targetChar:FindFirstChildOfClass("Humanoid")
	local targetRoot = helpers.getRootPart(targetChar)
	if not targetHum or targetHum.Health <= 0 or not targetRoot then
		resetAttackerCombo(true)
		return
	end

	-- Measure to the closer of UpperTorso or RootPart so stumbling/ragdoll foes stay reliably in reach
	local targetAnchorPos = targetRoot.Position
	local targetTorsoInst = targetChar:FindFirstChild("UpperTorso")
	if targetTorsoInst and targetTorsoInst:IsA("BasePart") then
		if (targetTorsoInst.Position - atkRoot.Position).Magnitude < (targetAnchorPos - atkRoot.Position).Magnitude then
			targetAnchorPos = targetTorsoInst.Position
		end
	end
	local delta = targetAnchorPos - atkRoot.Position
	local dist = delta.Magnitude
	local counterReachBonus = if atk.ParryCounterBonus then 2.2 else 0.0
	local maxReach = DuelConfig.LockOn.EngageReachStuds + (if atk.IsHeavy then 1.8 else 1.2) + counterReachBonus
	if dist > maxReach then
		resetAttackerCombo(true)
		return
	end
	if isBlockedByWall(attackerChar, targetChar, atkRoot.Position + Vector3.new(0, 1.0, 0), targetAnchorPos + Vector3.new(0, 0.7, 0)) then
		resetAttackerCombo(true)
		return
	end
	if not helpers.canDamage(attackerChar, targetChar) then
		resetAttackerCombo(true)
		return
	end

	local defender = helpers.getOrCreateFighter(targetChar)
	local incomingDir = DuelConfig.MirrorDirection(atk.Direction)
	if attacker.Player then
		LimbHealthService.MarkPlayerCombatTagged(attacker.Player)
	end
	if defender.Player then
		LimbHealthService.MarkPlayerCombatTagged(defender.Player)
	end

	-- 0. External Auto-Parry Deflect (0.38s grace right after landing a Parry so 1v2 simultaneous strikes deal 0 damage)
	if not atk.Unblockable and now <= defender.ParryInvulnUntil then
		resetAttackerCombo(true)
		attacker.StaggeredUntil = math.max(attacker.StaggeredUntil, now + 0.65)
		if state.SurvivalRemotesRef then
			state.SurvivalRemotesRef.DuelEvent:FireAllClients("BlockClash", targetChar, attackerChar, incomingDir, atk.IsHeavy, atk.Id)
		end
		return
	end

	-- 1. Sidestep Dodge I-Frame Check
	if now <= defender.DodgeIFrameUntil then
		resetAttackerCombo(true)
		if state.SurvivalRemotesRef then
			state.SurvivalRemotesRef.DuelEvent:FireAllClients("DodgeEvade", targetChar, "Evaded", attackerChar)
		end
		return
	end

	-- 2. Directional Block Check (Stumbling, Shield Broken, Guard Broken, or attacking defenders cannot block)
	local defPainUntil = targetChar:GetAttribute(ATTR.PainStumbleUntil)
	local defenderStumbling = targetChar:GetAttribute("ActiveRagdollMode") == "Stumble"
		or defender.ExhaustOpen
		or now < defender.ExhaustStumbleUntil
		or (typeof(defPainUntil) == "number" and now < defPainUntil)
	local defenderCanBlock = helpers.hasEquippedBlade(targetChar)
		and not helpers.isIncapacitated(targetChar)
		and not helpers.isGuardBroken(targetChar)
		and not defenderStumbling
		and now >= defender.StaggeredUntil
		and (defender.ActiveAttack == nil or defender.ActiveAttack.Resolved)
	if not atk.Unblockable and defenderCanBlock and defender.Guard == incomingDir then
		attacker.ComboCount = 0
		attacker.ComboTarget = nil
		local chipCost = (if atk.IsHeavy then DuelConfig.Stamina.BlockHeavyChipCost else DuelConfig.Stamina.BlockLightChipCost)
			* helpers.getOffHandStaminaScale(targetChar)
		helpers.spendStamina(defender, chipCost, now)
		local attackerRecoilDrain = if atk.IsHeavy
			then DuelConfig.Stamina.AttackerBlockedHeavyDrain
			else DuelConfig.Stamina.AttackerBlockedLightDrain
		helpers.spendStamina(attacker, attackerRecoilDrain, now)
		local recoilSec = if atk.IsHeavy then tCfg.BlockedHeavyRecoverySec else tCfg.BlockedLightRecoverySec
		attacker.GuardLockedUntil = math.max(attacker.GuardLockedUntil, now + recoilSec)
		attacker.AttackCooldownUntil = math.max(attacker.AttackCooldownUntil, now + recoilSec)
		if atk.IsHeavy then
			local torso = targetChar:FindFirstChild("UpperTorso")
			if torso and torso:IsA("BasePart") then
				local flatDir = Vector3.new(delta.X, 0.0, delta.Z)
				if flatDir.Magnitude > 1e-3 then
					torso:ApplyImpulse(flatDir.Unit * (torso.Mass * 7.5))
				end
			end
		end
		if state.SurvivalRemotesRef then
			state.SurvivalRemotesRef.DuelEvent:FireAllClients("BlockClash", targetChar, attackerChar, incomingDir, atk.IsHeavy, atk.Id, recoilSec)
		end
		if defender.Stamina <= 0.0 then
			helpers.triggerExhaustStumble(defender, attackerChar, now)
		end
		if attacker.Stamina <= 0.0 then
			helpers.triggerExhaustStumble(attacker, targetChar, now)
		end
		return
	end

	-- 3. Clean Hit mapped directly to 15-Limb anatomy (3-hit combo cap with pushback reset to neutral)
	local targetLimbName = DuelConfig.PickTargetLimb(incomingDir, atk.IsHeavy) :: LimbName
	local limbInst = targetChar:FindFirstChild(targetLimbName)
	if not limbInst or not limbInst:IsA("BasePart") or limbInst:GetAttribute("LimbSevered") == true then
		limbInst = targetChar:FindFirstChild("UpperTorso")
		targetLimbName = "UpperTorso"
	end
	if not limbInst or not limbInst:IsA("BasePart") then
		resetAttackerCombo(true)
		return
	end

	if attacker.ComboTarget == targetChar and (now - attacker.LastComboHitAt) <= tCfg.ComboWindowSec then
		attacker.ComboCount = math.min(attacker.ComboCount + 1, 3)
	else
		attacker.ComboCount = 1
		attacker.ComboTarget = targetChar
	end
	attacker.LastComboHitAt = now
	local comboCount = attacker.ComboCount
	defender.ComboCount = 0
	defender.ComboTarget = nil

	local hitDir = if delta.Magnitude > 1e-3 then delta.Unit else atkRoot.CFrame.LookVector
	local dmgCfg = DuelConfig.Damage
	local counterMult = if atk.ParryCounterBonus then dmgCfg.ParryCounterBonusMult else 1.0
	local comboMult = if comboCount >= 3
		then dmgCfg.Combo3PlusBonusMult
		elseif comboCount == 2 then dmgCfg.Combo2BonusMult
		else 1.0
	local spamMult = if atk.IsSpamDir then dmgCfg.SameDirSpamDamageMult else 1.0
	local weakMult = if targetLimbName == "Head" then dmgCfg.TopHeadWeakpointMult else 1.0
	local isArmLimb = targetLimbName == "LeftUpperArm"
		or targetLimbName == "LeftLowerArm"
		or targetLimbName == "RightUpperArm"
		or targetLimbName == "RightLowerArm"
	local armTraumaMult = if isArmLimb then dmgCfg.DuelArmTraumaMult else 1.0
	local atkBonuses = if attacker.Player and attacker.Player.Parent then MasteryService.GetBonuses(attacker.Player) else nil
	local strMult = if atkBonuses then atkBonuses.MeleeDamageMult else 1.0
	local heavyMult = if atk.IsHeavy and atkBonuses then atkBonuses.HeavyAttackDamageMult else 1.0
	local limbDamage = (if atk.IsHeavy then dmgCfg.HeavyLimbDamage else dmgCfg.LightLimbDamage)
		* counterMult
		* comboMult
		* spamMult
		* weakMult
		* armTraumaMult
		* strMult
		* heavyMult
	local vitDamage = (if atk.IsHeavy then dmgCfg.HeavyVitalityDamage else dmgCfg.LightVitalityDamage)
		* counterMult
		* comboMult
		* spamMult
		* weakMult
		* strMult
		* heavyMult
	local bleedRate = (if atk.IsHeavy then dmgCfg.HeavyBleedRate else dmgCfg.LightBleedRate) * comboMult * spamMult

	local wasDying = targetChar:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
	if attacker.Player then
		LimbHealthService.RecordAttacker(targetChar, attacker.Player)
	end
	LimbHealthService.ApplyLimbDamage(targetChar, targetLimbName, limbDamage)

	local hitPoint = limbInst.Position
	local localOffset = limbInst.CFrame:PointToObjectSpace(hitPoint)
	local localNormal = limbInst.CFrame:VectorToObjectSpace(-hitDir)
	-- Bypass bullet arm/leg HP floor so Left/Right Duel strikes always deal full Vitality damage below 65 HP
	LimbHealthService.ApplyBulletWound(targetChar, targetLimbName, localOffset, localNormal, vitDamage, bleedRate, true)

	if targetChar:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		RagdollRigSetup.SetCharacterMode(targetChar, "FullRagdoll")
	end

	-- Hit 3 Finisher pushes opponent cleanly back to neutral and resets combo chain so fights stay interactive
	if atk.IsHeavy or comboCount >= 3 then
		local shoveDir = (Vector3.new(hitDir.X, 0.0, hitDir.Z) + Vector3.new(0, 0.22, 0)).Unit
		local pushPart = if comboCount >= 3 and targetTorsoInst and targetTorsoInst:IsA("BasePart")
			then targetTorsoInst
			else limbInst
		local massScale = if comboCount >= 3 then 16.0 elseif atk.IsHeavy then (if atkBonuses and atkBonuses.BpStrMicroStumble then 24.0 else 18.0) else 12.0
		pushPart:ApplyImpulse(shoveDir * (pushPart.Mass * massScale))
	end
	if comboCount >= 3 then
		attacker.ComboCount = 0
		attacker.ComboTarget = nil
		attacker.AttackCooldownUntil = math.max(attacker.AttackCooldownUntil, now + tCfg.ComboFinisherResetDelaySec)
	end

	local impact: BulletImpactPayload = {
		ImpactScale = (if atk.IsHeavy then 6.5 else 4.0) * comboMult,
		RagdollImpactScale = (if atk.IsHeavy then 13.0 else 8.5) * comboMult,
		StepSpeed = if atk.IsHeavy then 5.5 else 3.6,
		StepDuration = if atk.IsHeavy then 0.16 else 0.11,
		HeadshotThrowPower = 0.0,
		HeadshotInstantRagdoll = false,
		DistanceMultiplier = 1.0,
		PreserveActiveWalk = true,
	}
	local origin = atkRoot.Position + Vector3.new(0, 0.8, 0)
	HitReactionController.TriggerForCharacter(targetChar, targetLimbName, hitDir, hitPoint, origin, impact)
	if state.CharRemotesRef then
		state.CharRemotesRef.BulletHit:FireAllClients(targetChar, targetLimbName, hitDir, hitPoint, origin, impact, "MeleeBlade", 1)
	end

	local nowDying = targetChar:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true or targetHum.Health <= 0
	if dist <= DuelConfig.BulletGraze.CqbStuffRangeStuds and state.CombatHooks.OnCloseMeleeHitShooter then
		pcall(state.CombatHooks.OnCloseMeleeHitShooter, targetChar, atkRoot.Position)
	end
	helpers.notifyAttackLanded(attacker.Player, targetChar, limbDamage, not wasDying and nowDying)

	if state.SurvivalRemotesRef then
		state.SurvivalRemotesRef.DuelEvent:FireAllClients(
			"AttackHit",
			attackerChar,
			targetChar,
			incomingDir,
			atk.IsHeavy,
			hitPoint,
			targetLimbName,
			atk.ParryCounterBonus,
			comboCount,
			atk.IsSpamDir
		)
	end

	if attacker.Stamina <= 0.0 then
		helpers.triggerExhaustStumble(attacker, targetChar, now)
	end
end


	return {
		resolveAttackImpact = resolveAttackImpact,
	}
end
