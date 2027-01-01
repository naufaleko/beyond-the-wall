--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(script.Parent.Parent:WaitForChild("RagdollRigSetup"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))

type LimbName = LimbTypes.LimbName
type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
type BulletImpactPayload = WeaponConfig.BulletImpactPayload
type CombatHooks = SurvivalTypes.CombatHooks
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type MeleeAttackMode = MeleeConfig.MeleeAttackMode
type MeleeWeaponStats = MeleeConfig.MeleeWeaponStats

type MeleeHit = {
	Model: Model,
	Part: BasePart,
	Limb: LimbName?,
	IsMonster: boolean,
	HitPoint: Vector3,
	Score: number,
}

type ComboState = {
	Index: number,
	At: number,
}

local ATTR = SurvivalTypes.Attributes
local MAX_TARGETS_PER_SWING = 3
local SWING_ORIGIN_UP = 0.8
-- Server cooldown is looser than client so normal latency jitter or gap-closer dashes never drop a legit swing
local COOLDOWN_TOLERANCE = 0.72
local CUSTOM_GRIP_LEFT = "SurvivalLeftBladeGrip"
local CUSTOM_GRIP_RIGHT = "SurvivalRightBladeGrip"

local MeleeService = {}

local combatHooks: CombatHooks = {}
local nextSwingAllowedAt: { [Player]: number } = {}
local comboByPlayer: { [Player]: ComboState } = {}
local boundGripChars: { [Model]: boolean } = {}
local started = false
local activeCharRemotes: CharacterRemoteBundle? = nil
local activeSurvivalRemotes: SurvivalRemoteBundle? = nil

function MeleeService.SetCombatHooks(hooks: CombatHooks)
	combatHooks = hooks
end


local WeaponBuilder = require(script.WeaponBuilder)

function MeleeService.BuildCleaverTool(): Tool
	return WeaponBuilder.buildCleaverTool()
end

function MeleeService.BuildMeleeTool(weaponId: string): Tool
	return WeaponBuilder.buildMeleeTool(weaponId)
end

function MeleeService.GiveToPlayer(player: Player)
	WeaponBuilder.giveToPlayer(player)
end

local function findEquippedBlade(char: Model): Tool?
	for _, child in char:GetChildren() do
		if MeleeConfig.IsMeleeBlade(child) then
			return child :: Tool
		end
	end
	return nil
end

local function isAttackerIncapacitated(char: Model): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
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
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		return true
	end
	if char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	local downed = LimbHealthService.IsDowned(char)
	if downed then
		return true
	end
	-- Allow fighting left-handed if right arm is broken/severed; only block when both arms are broken/severed
	if char:GetAttribute(ATTR.GuardBroken) == true then
		return true
	end
	return false
end

local function clearCustomBladeGrips(char: Model)
	for _, handName in { "LeftHand", "RightHand" } do
		local hand = char:FindFirstChild(handName)
		if hand then
			local leftW = hand:FindFirstChild(CUSTOM_GRIP_LEFT)
			if leftW then
				leftW:Destroy()
			end
			local rightW = hand:FindFirstChild(CUSTOM_GRIP_RIGHT)
			if rightW then
				rightW:Destroy()
			end
		end
	end
end

-- Rebind ScrapCleaverBlade Handle cleanly to LeftHand or RightHand via WeldConstraint
local function syncBladeHandGrip(char: Model)
	if not char.Parent then
		return
	end
	local blade = findEquippedBlade(char)
	if not blade then
		clearCustomBladeGrips(char)
		return
	end
	local handle = blade:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	local wantLeft = char:GetAttribute(ATTR.MeleeHand) == "Left"
	local rightHand = char:FindFirstChild("RightHand")
	local leftHand = char:FindFirstChild("LeftHand")

	if wantLeft then
		if not leftHand or not leftHand:IsA("BasePart") then
			return
		end
		if rightHand then
			local defaultGrip = rightHand:FindFirstChild("RightGrip")
			if defaultGrip then
				defaultGrip:Destroy()
			end
			local customRight = rightHand:FindFirstChild(CUSTOM_GRIP_RIGHT)
			if customRight then
				customRight:Destroy()
			end
		end
		if leftHand:FindFirstChild(CUSTOM_GRIP_LEFT) then
			return
		end

		local leftAtt = leftHand:FindFirstChild("LeftGripAttachment")
		local gripWorldCF = if leftAtt and leftAtt:IsA("Attachment")
			then leftAtt.WorldCFrame
			else (leftHand.CFrame * CFrame.new(0, -leftHand.Size.Y * 0.45, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0))
		handle.CFrame = gripWorldCF * blade.Grip:Inverse()

		local w = Instance.new("WeldConstraint")
		w.Name = CUSTOM_GRIP_LEFT
		w.Part0 = leftHand
		w.Part1 = handle
		w.Parent = leftHand
	else
		local hadLeft = leftHand ~= nil and leftHand:FindFirstChild(CUSTOM_GRIP_LEFT) ~= nil
		if leftHand then
			local customLeft = leftHand:FindFirstChild(CUSTOM_GRIP_LEFT)
			if customLeft then
				customLeft:Destroy()
			end
		end
		if not rightHand or not rightHand:IsA("BasePart") then
			return
		end
		if not hadLeft and (rightHand:FindFirstChild("RightGrip") or rightHand:FindFirstChild(CUSTOM_GRIP_RIGHT)) then
			return
		end
		local rightAtt = rightHand:FindFirstChild("RightGripAttachment")
		local gripWorldCF = if rightAtt and rightAtt:IsA("Attachment")
			then rightAtt.WorldCFrame
			else (rightHand.CFrame * CFrame.new(0, -rightHand.Size.Y * 0.45, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0))
		handle.CFrame = gripWorldCF * blade.Grip:Inverse()

		local w = Instance.new("WeldConstraint")
		w.Name = CUSTOM_GRIP_RIGHT
		w.Part0 = rightHand
		w.Part1 = handle
		w.Parent = rightHand
	end
end

-- Rotate ScrapCleaverBlade 180 deg point-downward (reverse icepick grip) for BladeImpale finisher using pure WeldConstraint
function MeleeService.SetBladeReverseGrip(char: Model, reversed: boolean)
	if not char.Parent then
		return
	end
	local blade = findEquippedBlade(char)
	if not blade then
		return
	end
	local handle = blade:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	local wantLeft = char:GetAttribute(ATTR.MeleeHand) == "Left"
	local rightHand = char:FindFirstChild("RightHand")
	local leftHand = char:FindFirstChild("LeftHand")
	local targetHandInst = if wantLeft then leftHand else rightHand
	if not targetHandInst or not targetHandInst:IsA("BasePart") then
		return
	end
	local targetHand = targetHandInst :: BasePart

	clearCustomBladeGrips(char)
	if rightHand then
		local defaultGrip = rightHand:FindFirstChild("RightGrip")
		if defaultGrip then
			defaultGrip:Destroy()
		end
	end

	local attName = if wantLeft then "LeftGripAttachment" else "RightGripAttachment"
	local att = targetHand:FindFirstChild(attName)
	local gripWorldCF = if att and att:IsA("Attachment")
		then att.WorldCFrame
		else (targetHand.CFrame * CFrame.new(0, -targetHand.Size.Y * 0.45, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0))
	local flipCF = if reversed then CFrame.Angles(math.pi, 0, 0) else CFrame.identity
	handle.CFrame = gripWorldCF * flipCF * blade.Grip:Inverse()

	local w = Instance.new("WeldConstraint")
	w.Name = if wantLeft then CUSTOM_GRIP_LEFT else CUSTOM_GRIP_RIGHT
	w.Part0 = targetHand
	w.Part1 = handle
	w.Parent = targetHand
end

local function bindCharacterBladeGrip(char: Model)
	if boundGripChars[char] then
		return
	end
	boundGripChars[char] = true

	char:GetAttributeChangedSignal(ATTR.MeleeHand):Connect(function()
		-- Mid-swap delay aligns physical grip handoff with the cross-chest swap animation midpoint
		task.delay(0.18, syncBladeHandGrip, char)
	end)
	char.ChildAdded:Connect(function(child: Instance)
		if MeleeConfig.IsMeleeBlade(child) then
			task.defer(syncBladeHandGrip, char)
		end
	end)
	char.ChildRemoved:Connect(function(child: Instance)
		if MeleeConfig.IsMeleeBlade(child) then
			clearCustomBladeGrips(char)
		end
	end)
	char.AncestryChanged:Connect(function(_, newParent: Instance?)
		if newParent == nil then
			boundGripChars[char] = nil
		end
	end)
	task.defer(syncBladeHandGrip, char)
end

local function isCharacterDying(char: Model): boolean
	if char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return true
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.Health <= 0
end

local function canDamage(attackerChar: Model, victimChar: Model): boolean
	local gate = combatHooks.IsPvpAllowed
	if not gate then
		return true
	end
	local ok, allowed = pcall(gate, attackerChar, victimChar)
	return not ok or allowed == true
end

local function notifyAttackLanded(attacker: Player, victimChar: Model, damage: number, isLethal: boolean)
	local hook = combatHooks.OnAttackLanded
	if not hook then
		return
	end
	local ok, err = pcall(hook, attacker, victimChar, damage, isLethal)
	if not ok then
		warn("[MeleeService] OnAttackLanded hook failed: " .. tostring(err))
	end
end

-- Dipakai juga sama WeaponService (special weapons) biar aturannya konsisten.
MeleeService.CanDamage = canDamage
MeleeService.NotifyAttackLanded = notifyAttackLanded

local function buildExcludeList(attackerChar: Model): { Instance }
	local list: { Instance } = { attackerChar }
	RigUtils.AppendPartyCharactersToIgnore(attackerChar, list)
	local debris = Workspace:FindFirstChild("SeveredLimbDebris")
	if debris then
		table.insert(list, debris)
	end
	return list
end

-- Darah, flinch, dan camera punch. Dipakai melee biasa dan special weapons.
local function playHitReaction(
	model: Model,
	limb: LimbName,
	hitDir: Vector3,
	hitPoint: Vector3,
	origin: Vector3,
	power: number,
	stepSpeed: number,
	isHeavy: boolean
)
	local impact: BulletImpactPayload = {
		ImpactScale = 5.0 * power,
		RagdollImpactScale = 12.0 * power,
		StepSpeed = stepSpeed,
		StepDuration = if isHeavy then 0.20 else 0.12,
		HeadshotThrowPower = 0.0,
		HeadshotInstantRagdoll = false,
		DistanceMultiplier = 1.0,
		PreserveActiveWalk = true,
	}
	HitReactionController.TriggerForCharacter(model, limb, hitDir, hitPoint, origin, impact)
	if activeCharRemotes then
		activeCharRemotes.BulletHit:FireAllClients(model, limb, hitDir, hitPoint, origin, impact, "MeleeBlade", 1)
	end
end
MeleeService.PlayHitReaction = playHitReaction

-- Bonus mastery + upgrade workbench + calibration untuk tool yang dipakai.
function MeleeService.GetDamageBonuses(player: Player, tool: Instance?): (number, number, number)
	local raw = if tool then tool:GetAttribute("WeaponUpgradeTier") else nil
	local tier = if typeof(raw) == "number" then math.floor(raw) else 0
	local def = if tier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(tier) else nil
	local cal = WorkbenchConfig.EvaluateToolCalibration(tool)
	local bonuses = MasteryService.GetBonuses(player)
	local damageMult = bonuses.MeleeDamageMult * (if def then def.DamageMult else 1.0) * cal.DamageMult
	local tearMult = bonuses.TearPowerMult * (if def then def.TearMult else 1.0) * cal.TearMult
	local pierceBonus = (if def then def.ArmorPierceBonus else 0) + cal.ArmorPierceBonus + bonuses.ArmorPierceBonus
	return damageMult, tearMult, pierceBonus
end

MeleeService.IsAttackerIncapacitated = isAttackerIncapacitated

-- Cone or 360-degree sweep: gather nearby humanoid models, pick each one's closest limb, then confirm no wall blocks it
local function collectHits(
	attackerChar: Model,
	origin: Vector3,
	dir: Vector3,
	stats: MeleeWeaponStats,
	rangeBonus: number,
	isFull360: boolean,
	maxTargets: number
): { MeleeHit }
	local excludes = buildExcludeList(attackerChar)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = excludes

	local effectiveRange = stats.RangeStuds + rangeBonus
	local candidates: { [Model]: boolean } = {}
	local monsterCandidates: { [Model]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInRadius(origin, effectiveRange + 3.0, overlap) do
		local ancestorModel = part:FindFirstAncestorOfClass("Model")
		if ancestorModel and ancestorModel ~= attackerChar and ancestorModel:GetAttribute(ATTR.IsMonster) == true then
			if ancestorModel:GetAttribute(ATTR.MonsterAlive) == true then
				monsterCandidates[ancestorModel] = true
			end
			continue
		end
		if not LimbConfig.IsValidLimbName(part.Name) then
			continue
		end
		local model = part.Parent
		if
			model
			and model:IsA("Model")
			and model ~= attackerChar
			and model:GetAttribute(ATTR.IsMonster) ~= true
			and model:FindFirstChildOfClass("Humanoid")
			and canDamage(attackerChar, model)
		then
			candidates[model] = true
		end
	end

	-- Use horizontal XZ cone + close-quarters point-blank sweep so sloped, stumbling, and downed foes never whiff
	local flatDirVec = Vector3.new(dir.X, 0.0, dir.Z)
	local flatDir = if flatDirVec.Magnitude > 1e-3 then flatDirVec.Unit else dir
	local cosHalf = if isFull360 then -1.1 else math.cos(math.rad(math.max(stats.ConeHalfAngleDeg, 58)))
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excludes
	rayParams.IgnoreWater = true

	local hits: { MeleeHit } = {}
	for model in candidates do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end

		local bestPart: BasePart? = nil
		local bestScore = -math.huge
		for _, def in LimbConfig.LimbList do
			local inst = model:FindFirstChild(def.Name)
			if not inst or not inst:IsA("BasePart") or inst:GetAttribute("LimbSevered") == true then
				continue
			end
			local toPart = inst.Position - origin
			local dist = toPart.Magnitude
			local reach = effectiveRange + math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) * 0.5
			if dist < 1e-3 or dist > reach or math.abs(toPart.Y) > 5.5 then
				continue
			end
			local flatTo = Vector3.new(toPart.X, 0.0, toPart.Z)
			local flatDist = flatTo.Magnitude
			local cosAngle = if flatDist > 1e-3 then (flatTo / flatDist):Dot(flatDir) else 1.0
			local inPointBlank = flatDist <= 3.4 and cosAngle >= -0.15
			if not inPointBlank and cosAngle < cosHalf then
				continue
			end
			local score = (if isFull360 then -dist else (cosAngle - dist * 0.02))
			if score > bestScore then
				bestScore = score
				bestPart = inst
			end
		end

		local part = bestPart
		if not part then
			continue
		end
		local toPart = part.Position - origin
		local result = Workspace:Raycast(origin, toPart, rayParams)
		local hitPoint = part.Position
		if result then
			if result.Instance:IsDescendantOf(model) then
				hitPoint = result.Position
			elseif result.Instance.CanCollide and result.Distance < (toPart.Magnitude - 0.35) then
				local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
				local isOtherCharacter = hitModel ~= nil and hitModel:FindFirstChildOfClass("Humanoid") ~= nil
				if not isOtherCharacter then
					continue
				end
			end
		end
		table.insert(hits, {
			Model = model,
			Part = part,
			Limb = part.Name :: LimbName,
			IsMonster = false,
			HitPoint = hitPoint,
			Score = bestScore,
		})
	end

	-- Also collect monster component/body parts within the melee sweep (preferring aimed & exposed destructible parts)
	for monsterModel in monsterCandidates do
		local coreExposed = monsterModel:GetAttribute(ATTR.MonsterCoreExposed) == true
		local directHitPart: BasePart? = nil
		if not isFull360 then
			local monsterRayParams = RaycastParams.new()
			monsterRayParams.FilterType = Enum.RaycastFilterType.Include
			monsterRayParams.FilterDescendantsInstances = { monsterModel }
			monsterRayParams.IgnoreWater = true
			local directRes = Workspace:Raycast(origin, dir * (effectiveRange + 1.6), monsterRayParams)
			if directRes and directRes.Instance:IsA("BasePart") and directRes.Instance:GetAttribute(ATTR.MonsterComponentBroken) ~= true then
				directHitPart = directRes.Instance
			end
		end

		local bestPart: BasePart? = nil
		local bestScore = -math.huge
		for _, desc in monsterModel:GetDescendants() do
			if not desc:IsA("BasePart") or not desc.CanQuery or desc.Transparency >= 0.95 then
				continue
			end
			if desc:GetAttribute(ATTR.MonsterComponentBroken) == true then
				continue
			end
			local toPart = desc.Position - origin
			local dist = toPart.Magnitude
			local reach = effectiveRange + 1.2 + math.max(desc.Size.X, desc.Size.Y, desc.Size.Z) * 0.5
			if dist < 1e-3 or dist > reach or math.abs(toPart.Y) > 6.5 then
				continue
			end
			local flatTo = Vector3.new(toPart.X, 0.0, toPart.Z)
			local flatDist = flatTo.Magnitude
			local cosAngle = if flatDist > 1e-3 then (flatTo / flatDist):Dot(flatDir) else 1.0
			local inPointBlank = flatDist <= 4.2 and cosAngle >= -0.15
			if not inPointBlank and cosAngle < cosHalf then
				continue
			end
			local compId = desc:GetAttribute(ATTR.MonsterComponentId)
			local compKind = desc:GetAttribute(ATTR.MonsterComponentKind)
			local isGuardedCore = (compKind == "WeakpointCore" or compId == "SpineCore" or compId == "BellyCore") and not coreExposed
			local compBonus = if compId ~= nil and not isGuardedCore then 0.30 else 0.0
			local directBonus = if desc == directHitPart and not isGuardedCore then 0.45 else 0.0
			local aim3d = (toPart / dist):Dot(dir)
			local score = (if isFull360 then -dist else (cosAngle * 0.45 + aim3d * 0.55 - dist * 0.08)) + compBonus + directBonus
			if score > bestScore then
				bestScore = score
				bestPart = desc
			end
		end

		if bestPart then
			table.insert(hits, {
				Model = monsterModel,
				Part = bestPart,
				Limb = nil,
				IsMonster = true,
				HitPoint = bestPart.Position,
				Score = bestScore,
			})
		end
	end

	table.sort(hits, function(a: MeleeHit, b: MeleeHit): boolean
		return a.Score > b.Score
	end)
	while #hits > maxTargets do
		table.remove(hits)
	end
	return hits
end

local function applyHit(
	attacker: Player,
	attackerChar: Model,
	charRemotes: CharacterRemoteBundle,
	hit: MeleeHit,
	origin: Vector3,
	dir: Vector3,
	stats: MeleeWeaponStats,
	comboMult: number,
	knockbackMult: number,
	isHeavy: boolean,
	isWhirlwind: boolean
)
	local model = hit.Model
	local limb = hit.Limb
	if not limb then
		return
	end
	local wasDying = isCharacterDying(model)
	LimbHealthService.RecordAttacker(model, attacker)

	local hitDir = dir
	if isWhirlwind then
		local radial = hit.HitPoint - origin
		local flatRadial = Vector3.new(radial.X, 0.0, radial.Z)
		if flatRadial.Magnitude > 1e-3 then
			hitDir = flatRadial.Unit
		end
	end

	local meleeTool = attackerChar:FindFirstChildOfClass("Tool")
	local upgRaw = if meleeTool then meleeTool:GetAttribute("WeaponUpgradeTier") else nil
	local upgTier = if typeof(upgRaw) == "number" then math.floor(upgRaw) else 0
	local upgDef = if upgTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTier) else nil
	local calDef = WorkbenchConfig.EvaluateToolCalibration(meleeTool)
	local atkBonuses = MasteryService.GetBonuses(attacker)
	local heavyBonus = if isHeavy then atkBonuses.HeavyAttackDamageMult else 1.0
	local upgDmgMult = (if upgDef then upgDef.DamageMult else 1.0) * calDef.DamageMult * atkBonuses.MeleeDamageMult * heavyBonus

	local weakpointMult = if limb == "Head" then stats.WeakpointBonusMult * calDef.WeakpointMult else 1.0
	local limbDamage = stats.LimbDamage * comboMult * weakpointMult * upgDmgMult
	local vitalityDamage = stats.VitalityDamage * comboMult * weakpointMult * upgDmgMult
	LimbHealthService.ApplyLimbDamage(model, limb, limbDamage)

	local localOffset = hit.Part.CFrame:PointToObjectSpace(hit.HitPoint)
	local localNormal = hit.Part.CFrame:VectorToObjectSpace(-hitDir)
	LimbHealthService.ApplyBulletWound(model, limb, localOffset, localNormal, vitalityDamage, stats.BleedRate * comboMult, true)

	if model:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		RagdollRigSetup.SetCharacterMode(model, "FullRagdoll")
	end

	-- Heavy slams and 360 whirlwinds add a crisp hitPart.Mass shove (amplified by STR 10 Bone Rattler)
	if isHeavy and hit.Part.Parent then
		local shoveDir = (Vector3.new(hitDir.X, 0.0, hitDir.Z) + Vector3.new(0.0, 0.28, 0.0)).Unit
		local shoveImpulse = if atkBonuses.BpStrMicroStumble then 34.0 else 26.0
		hit.Part:ApplyImpulse(shoveDir * (hit.Part.Mass * shoveImpulse))
	end

	playHitReaction(model, limb, hitDir, hit.HitPoint, origin, comboMult * knockbackMult, stats.KnockbackSpeed * knockbackMult, isHeavy)

	if (hit.HitPoint - origin).Magnitude <= DuelConfig.BulletGraze.CqbStuffRangeStuds and combatHooks.OnCloseMeleeHitShooter then
		pcall(combatHooks.OnCloseMeleeHitShooter, model, origin)
	end
	notifyAttackLanded(attacker, model, limbDamage, not wasDying and isCharacterDying(model))
end

-- Alert blade-armed humans (both PvP Players and PvE Bandit Duelists) deflect unlocked Free-Flow strikes from the front/sides
local function isAlertBladeDefender(targetModel: Model, attackerRoot: BasePart): boolean
	if not findEquippedBlade(targetModel) then
		return false
	end
	local hum = targetModel:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	if targetModel:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return false
	end
	local ragMode = targetModel:GetAttribute("ActiveRagdollMode")
	if ragMode == "FullRagdoll" or ragMode == "Stumble" then
		return false
	end
	if
		targetModel:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or targetModel:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or LimbHealthService.IsDowned(targetModel)
	then
		return false
	end
	if
		targetModel:GetAttribute(ATTR.GuardBroken) == true
		or targetModel:GetAttribute(ATTR.IsCarrying) == true
		or targetModel:GetAttribute(ATTR.FinisherActive) == true
		or targetModel:GetAttribute(ATTR.BeingCarriedBy) ~= nil
		or targetModel:GetAttribute(ATTR.BeingTreatedBy) ~= nil
	then
		return false
	end
	local nowServer = Workspace:GetServerTimeNow()
	local exhUntil = targetModel:GetAttribute(ATTR.DuelExhaustUntil)
	if typeof(exhUntil) == "number" and exhUntil > nowServer then
		return false
	end
	local painUntil = targetModel:GetAttribute(ATTR.PainStumbleUntil)
	if typeof(painUntil) == "number" and painUntil > nowServer then
		return false
	end

	local targetRoot = targetModel:FindFirstChild("HumanoidRootPart")
	if not targetRoot or not targetRoot:IsA("BasePart") then
		return false
	end
	local toAttacker = attackerRoot.Position - targetRoot.Position
	local flatToAttacker = Vector3.new(toAttacker.X, 0.0, toAttacker.Z)
	local targetLook = targetRoot.CFrame.LookVector
	local flatTargetLook = Vector3.new(targetLook.X, 0.0, targetLook.Z)
	if flatToAttacker.Magnitude <= 1e-3 or flatTargetLook.Magnitude <= 1e-3 then
		return true
	end
	-- Attacks from behind or deep rear flank (<= FreeFlowDeflectFacingDot) count as clean Backstabs and bypass deflect
	return flatToAttacker.Unit:Dot(flatTargetLook.Unit) > DuelConfig.Damage.FreeFlowDeflectFacingDot
end

local function applyDeflectedHit(
	attacker: Player,
	attackerChar: Model,
	survivalRemotes: SurvivalRemoteBundle,
	hit: MeleeHit,
	dir: Vector3,
	stats: MeleeWeaponStats,
	comboMult: number
)
	local model = hit.Model
	local limb = hit.Limb
	if not limb then
		return
	end
	local wasDying = isCharacterDying(model)
	LimbHealthService.RecordAttacker(model, attacker)

	local deflectMult = DuelConfig.Damage.FreeFlowDeflectDamageMult
	local limbDamage = stats.LimbDamage * comboMult * deflectMult
	local vitalityDamage = stats.VitalityDamage * comboMult * deflectMult
	LimbHealthService.ApplyLimbDamage(model, limb, limbDamage)

	local localOffset = hit.Part.CFrame:PointToObjectSpace(hit.HitPoint)
	local localNormal = hit.Part.CFrame:VectorToObjectSpace(-dir)
	-- Zero bleed and zero heavy shove on deflected glancing hits (still bypasses bullet arm/leg floor)
	LimbHealthService.ApplyBulletWound(model, limb, localOffset, localNormal, vitalityDamage, 0.0, true)

	notifyAttackLanded(attacker, model, limbDamage, not wasDying and isCharacterDying(model))
	survivalRemotes.DuelEvent:FireAllClients("FreeFlowDeflect", model, attackerChar, hit.HitPoint)
end

-- Buat special weapons: true kalau pukulannya ditangkis (damage tangkisan udah diterapin).
function MeleeService.TryDeflect(
	attacker: Player,
	attackerChar: Model,
	model: Model,
	part: BasePart,
	limb: LimbName,
	hitPoint: Vector3,
	dir: Vector3,
	limbDamage: number,
	vitalityDamage: number
): boolean
	local root = attackerChar:FindFirstChild("HumanoidRootPart")
	local remotes = activeSurvivalRemotes
	if not remotes or not root or not root:IsA("BasePart") or not isAlertBladeDefender(model, root) then
		return false
	end
	local wasDying = isCharacterDying(model)
	LimbHealthService.RecordAttacker(model, attacker)
	local mult = DuelConfig.Damage.FreeFlowDeflectDamageMult
	LimbHealthService.ApplyLimbDamage(model, limb, limbDamage * mult)
	LimbHealthService.ApplyBulletWound(
		model,
		limb,
		part.CFrame:PointToObjectSpace(hitPoint),
		part.CFrame:VectorToObjectSpace(-dir),
		vitalityDamage * mult,
		0.0,
		true
	)
	notifyAttackLanded(attacker, model, limbDamage * mult, not wasDying and isCharacterDying(model))
	remotes.DuelEvent:FireAllClients("FreeFlowDeflect", model, attackerChar, hitPoint)
	return true
end

local function parseAttackMode(rawMode: unknown): MeleeAttackMode
	if rawMode == "HeavySlam" or rawMode == "HeavyWhirlwind" then
		return rawMode :: MeleeAttackMode
	end
	return "Quick"
end

local function handleSwing(
	player: Player,
	charRemotes: CharacterRemoteBundle,
	survivalRemotes: SurvivalRemoteBundle,
	rawDir: unknown,
	rawAttackMode: unknown
)
	local char = player.Character
	if not char then
		return
	end
	local blade = findEquippedBlade(char)
	if not blade or isAttackerIncapacitated(char) then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local stats = MeleeConfig.ReadFromTool(blade)
	local ffCfg = MeleeConfig.FreeFlow
	local attackMode = parseAttackMode(rawAttackMode)
	local isHeavy = attackMode ~= "Quick"
	local isWhirlwind = attackMode == "HeavyWhirlwind"

	local now = os.clock()
	if now < (nextSwingAllowedAt[player] or 0.0) then
		return
	end
	local baseCooldown = MeleeConfig.GetEffectiveCooldown(stats)
	local cooldown = if isHeavy then baseCooldown * ffCfg.HeavyCooldownMult else baseCooldown
	-- Perfect Dodge counter-window grants 25% faster melee follow-up cadence
	local pdAttr = char:GetAttribute(ATTR.PerfectDodgeUntil)
	if typeof(pdAttr) == "number" and Workspace:GetServerTimeNow() < pdAttr then
		cooldown *= 0.75
	end
	nextSwingAllowedAt[player] = now + cooldown * COOLDOWN_TOLERANCE

	local comboIndex: number
	local comboMult: number
	if attackMode == "HeavyWhirlwind" then
		comboIndex = 7
		comboMult = ffCfg.HeavyWhirlwindDamageMult
		comboByPlayer[player] = nil
	elseif attackMode == "HeavySlam" then
		comboIndex = 6
		comboMult = ffCfg.HeavySlamDamageMult
		comboByPlayer[player] = nil
	else
		local combo = comboByPlayer[player]
		comboIndex = if combo and (now - combo.At) <= stats.ComboWindowSec then (combo.Index % 3) + 1 else 1
		comboByPlayer[player] = { Index = comboIndex, At = now }
		comboMult = stats.ComboMultipliers[comboIndex] or 1.0
	end
	comboMult *= MasteryService.GetBonuses(player).MeleeDamageMult

	local knockbackMult = if isHeavy then ffCfg.HeavyKnockbackMult else 1.0
	local rangeBonus = if isWhirlwind
		then ffCfg.WhirlwindRangeBonusStuds
		elseif attackMode == "HeavySlam" then 0.8
		else 0.0
	local maxTargets = if isWhirlwind then ffCfg.WhirlwindMaxTargets else MAX_TARGETS_PER_SWING

	-- Origin is always server-side; only the swing direction comes from the client
	local origin = root.Position + Vector3.new(0, SWING_ORIGIN_UP, 0)
	local dir = root.CFrame.LookVector
	if typeof(rawDir) == "Vector3" then
		local v = rawDir :: Vector3
		if v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude > 1e-3 and v.Magnitude < 1e3 then
			dir = v.Unit
		end
	end

	local firstHumanPos: Vector3? = nil
	local firstHumanLimb: LimbName? = nil
	local firstMonsterPos: Vector3? = nil
	local deflectedTargetPos: Vector3? = nil
	for _, hit in collectHits(char, origin, dir, stats, rangeBonus, isWhirlwind, maxTargets) do
		if hit.IsMonster then
			LimbHealthService.MarkPlayerCombatTagged(player)
			local meleeTool = char:FindFirstChildOfClass("Tool")
			local upgRawM = if meleeTool then meleeTool:GetAttribute("WeaponUpgradeTier") else nil
			local upgTierM = if typeof(upgRawM) == "number" then math.floor(upgRawM) else 0
			local upgDefM = if upgTierM > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTierM) else nil
			local dmgMultM = if upgDefM then upgDefM.DamageMult else 1.0
			local tearMultM = if upgDefM then upgDefM.TearMult else 1.0
			local pierceBonusM = if upgDefM then upgDefM.ArmorPierceBonus else 0
			local monsterDamage = stats.LimbDamage * comboMult * dmgMultM
			local monsterTear = stats.TearPower * (if isHeavy then 1.4 else 1.0) * tearMultM
			MonsterComponentService.ApplyHit(
				player,
				hit.Model,
				hit.Part,
				monsterDamage,
				monsterTear,
				MonsterConfig.MeleeDefaultArmorPierce + pierceBonusM,
				stats.WeakpointBonusMult,
				hit.HitPoint,
				-dir,
				stats.WeaponId
			)
			if not firstMonsterPos then
				firstMonsterPos = hit.HitPoint
			end
			continue
		end
		if not canDamage(char, hit.Model) then
			continue
		end
		if isAlertBladeDefender(hit.Model, root) then
			applyDeflectedHit(player, char, survivalRemotes, hit, dir, stats, comboMult)
			if not deflectedTargetPos then
				deflectedTargetPos = hit.HitPoint
			end
		else
			applyHit(player, char, charRemotes, hit, origin, dir, stats, comboMult, knockbackMult, isHeavy, isWhirlwind)
			if not firstHumanPos then
				firstHumanPos = hit.HitPoint
				firstHumanLimb = hit.Limb
			end
		end
	end

	-- Apply attacker recoil once per deflected swing (breaks Free-Flow spam without stacking across Whirlwind multi-hits)
	if deflectedTargetPos then
		nextSwingAllowedAt[player] = math.max(
			nextSwingAllowedAt[player] or 0.0,
			now + cooldown + DuelConfig.Timing.FreeFlowDeflectRecoilCooldownSec
		)
		comboByPlayer[player] = nil
		local torso = char:FindFirstChild("UpperTorso")
		if torso and torso:IsA("BasePart") then
			local away = root.Position - deflectedTargetPos
			local flatAway = Vector3.new(away.X, 0.0, away.Z)
			if flatAway.Magnitude > 1e-3 then
				torso:ApplyImpulse(flatAway.Unit * (torso.Mass * DuelConfig.Damage.FreeFlowDeflectRecoilMassMult))
			end
		end
	end

	local visualHitPos = firstHumanPos or firstMonsterPos
	local visualHitLimb: string? = if firstHumanPos
		then firstHumanLimb
		elseif firstMonsterPos then "Monster"
		else nil
	survivalRemotes.MeleeVisual:FireAllClients(char, origin, dir, comboIndex, visualHitPos, attackMode, visualHitLimb)
end

function MeleeService.Start(survivalRemotes: SurvivalRemoteBundle, charRemotes: CharacterRemoteBundle)
	if started then
		return
	end
	started = true
	activeCharRemotes = charRemotes
	activeSurvivalRemotes = survivalRemotes

	-- Warm up Open Cloud weapon mesh cache so first grants attach custom 1K PBR blades immediately
	CloudModelLoader.PreloadKeys({ MeleeConfig.DefaultWeaponId, "TacticalHatchet", "TacticalCombatKnife", "ScrapGreatHammer" })
	task.spawn(function()
		WeaponBuilder.publishPreviewTemplate(MeleeConfig.DefaultWeaponId)
		WeaponBuilder.publishPreviewTemplate("TacticalHatchet")
		WeaponBuilder.publishPreviewTemplate("TacticalCombatKnife")
		WeaponBuilder.publishPreviewTemplate("ScrapGreatHammer")
	end)

	survivalRemotes.MeleeSwing.OnServerEvent:Connect(
		function(player: Player, _rawOrigin: unknown, rawDir: unknown, _rawCombo: unknown, rawAttackMode: unknown)
			handleSwing(player, charRemotes, survivalRemotes, rawDir, rawAttackMode)
		end
	)

	local function bindPlayer(player: Player)
		-- Slightly after PistolService's 0.4s grant so the blade lands in hotbar slot 4 after the three guns
		player.CharacterAdded:Connect(function(char: Model)
			bindCharacterBladeGrip(char)
			task.delay(0.5, MeleeService.GiveToPlayer, player)
		end)
		if player.Character then
			bindCharacterBladeGrip(player.Character)
			task.delay(0.5, MeleeService.GiveToPlayer, player)
		end
	end
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	-- Also watch tracked NPC duelists so Bandit Duelists swap blade to LeftHand too when their right arm breaks
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:GetAttribute(ATTR.IsDuelistNpc) == true then
			bindCharacterBladeGrip(child)
		end
	end
	Workspace.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Model") then
			task.defer(function()
				if child.Parent and child:GetAttribute(ATTR.IsDuelistNpc) == true then
					bindCharacterBladeGrip(child)
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		nextSwingAllowedAt[player] = nil
		comboByPlayer[player] = nil
	end)
end

return MeleeService
