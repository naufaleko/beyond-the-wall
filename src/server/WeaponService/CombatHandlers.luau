--!strict
-- Authoritative WeaponHit and WeaponSlam remote handlers wired into Test-map MonsterComponentService & LimbHealthService.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

local WeaponsConfig = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController'):WaitForChild('Config'))
local ServerRoot = ServerScriptService:WaitForChild('Server')
local RagdollRigSetup = require(ServerRoot:WaitForChild('RagdollRigSetup'))
local MonsterComponentService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MonsterComponentService'))

local SkillHandlers = require(script.Parent:WaitForChild('SkillHandlers'))
local Wounds = require(script.Parent:WaitForChild('Wounds'))
local GroundFractureService = require(script.Parent:WaitForChild('GroundFractureService'))
local MeleeService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MeleeService'))
local MasteryService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MasteryService'))
local DuelConfig = require(ReplicatedStorage.Shared:WaitForChild('survival'):WaitForChild('DuelConfig'))
local WorkbenchConfig = require(ReplicatedStorage.Shared:WaitForChild('survival'):WaitForChild('WorkbenchConfig'))

-- TODO: samain angka fallback ini sama balance lo, atau isi hitDamage/finisherDamage di Config
local LIGHT_DAMAGE, HEAVY_DAMAGE, FINISHER_MULT = 24, 34, 1.5
local HIT_INTERVAL = 0.22 -- jeda minimum per target
local MAX_TARGETS = 4 -- per HIT_INTERVAL
local FINISHER_GAP = 1.2
local SLAM_MAX_SCALE = 1.25
local SPECIAL_DEFLECTABLE = true -- false = special weapon tembus tangkisan

local CombatHandlers = {}

local function serverDamage(wCfg, finisher)
	local base = wCfg.hitDamage or (if wCfg.mass >= 22 then HEAVY_DAMAGE else LIGHT_DAMAGE)
	if finisher then
		return wCfg.finisherDamage or base * FINISHER_MULT
	end
	return base
end

local function resolveTargetModel(part, selfChar)
	local cur = part
	while cur and cur ~= workspace do
		if cur:IsA('Model') and cur ~= selfChar then
			if cur:FindFirstChildOfClass('Humanoid') ~= nil
				or cur:GetAttribute('IsMonster') == true
				or cur:GetAttribute('LimbHealthTracked') == true
			then
				return cur
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function findBestMonsterHitPart(monsterModel, hitPos)
	local bestPart = nil
	local bestDist = 8.5
	for _, desc in monsterModel:GetDescendants() do
		if desc:IsA('BasePart') then
			local compId = desc:GetAttribute('MonsterComponentId')
			local compHp = desc:GetAttribute('MonsterComponentHp')
			if typeof(compId) == 'string' and compId ~= '' and (typeof(compHp) ~= 'number' or compHp > 0) then
				local d = (desc.Position - hitPos).Magnitude
				if d < bestDist then
					bestDist = d
					bestPart = desc
				end
			end
		end
	end
	if bestPart then
		return bestPart
	end
	return monsterModel:FindFirstChild('UpperTorso') or monsterModel:FindFirstChild('BodyCore') or monsterModel.PrimaryPart
end

local function applyMonsterImpact(targetModel, tHrp, impulse, staggerSec)
	local now = workspace:GetServerTimeNow()
	if staggerSec > 0 then
		local curStag = targetModel:GetAttribute('MonsterStaggeredUntil')
		local baseStag = if typeof(curStag) == 'number' then curStag else 0
		targetModel:SetAttribute('MonsterStaggeredUntil', math.max(baseStag, now + staggerSec))
	end
	if not tHrp.Anchored then
		local torso = targetModel:FindFirstChild('UpperTorso') or tHrp
		if torso:IsA('BasePart') then
			torso:ApplyImpulse(impulse * torso.Mass * 0.42)
		end
		tHrp.AssemblyLinearVelocity += impulse * 0.55
	end
end

-- Return true kalau ditangkis.
local function applyDamageToTarget(player, tool, targetModel, dir, damage, weaponId, info)
	local damageMult, tearMult, pierce = MeleeService.GetDamageBonuses(player, tool)
	local modBon = WorkbenchConfig.EvaluateToolModBonuses(tool)
	local calDef = WorkbenchConfig.EvaluateToolCalibration(tool)
	local mBon = MasteryService.GetBonuses(player)
	local coreScale = if modBon.CoreElementTag then mBon.SkillCorePotencyMult * calDef.SkillPotencyMult else 1.0
	local dealt = (damage + modBon.DamageAdd * coreScale) * damageMult
	targetModel:SetAttribute('LastServerDmg', dealt)
	targetModel:SetAttribute('LastServerDmgWeapon', weaponId)
	if modBon.StaminaRefundOnHit > 0 and player.Character then
		local curStam = player.Character:GetAttribute('SurvivalStamina')
		local maxStam = player.Character:GetAttribute('SurvivalMaxStamina')
		if typeof(curStam) == 'number' and typeof(maxStam) == 'number' then
			player.Character:SetAttribute('SurvivalStamina', math.min(maxStam, curStam + modBon.StaminaRefundOnHit * 0.35))
		end
	end
	if targetModel:GetAttribute('InvulnerableNpc') == true or targetModel:GetAttribute('ShelterNpcShopId') ~= nil then
		return false
	end
	if targetModel:GetAttribute('IsMonster') == true then
		local hitPos = info.HitPos or targetModel:GetPivot().Position
		local hitPart = findBestMonsterHitPart(targetModel, hitPos)
		local tearPower = math.floor((damage * 1.35 + modBon.TearAdd * coreScale) * tearMult)
		MonsterComponentService.ApplyHit(player, targetModel, hitPart, dealt, tearPower, 0.35 + pierce, 1.0, hitPos, -dir, weaponId)
	elseif targetModel:GetAttribute('LimbHealthTracked') == true then
		return Wounds.apply(player, targetModel, dir, dealt, info)
	else
		local tHum = targetModel:FindFirstChildOfClass('Humanoid')
		if tHum and tHum.Health > 0 then
			tHum:TakeDamage(dealt)
		end
	end
	return false
end

function CombatHandlers.bind(hitRemote, slamRemote, vfxBroadcast)
	local lastSlam, recentHits, finisherAt, blockedUntil = {}, {}, {}, {}
	local finite, finiteVector = SkillHandlers.finite, SkillHandlers.finiteVector

	hitRemote.OnServerEvent:Connect(function(player, weaponId, targetModel, hitPos, flatDir, damage, knockback, upLift, kind)
		if type(weaponId) ~= 'string' or not WeaponsConfig.weapons[weaponId] then return end
		if typeof(targetModel) ~= 'Instance' or not targetModel:IsA('Model') then return end
		local ch, hrp, tool = SkillHandlers.getWielder(player, weaponId)
		if not ch then return end
		if targetModel == ch then return end
		local tHrp = targetModel:FindFirstChild('HumanoidRootPart') or targetModel.PrimaryPart
		local tHum = targetModel:FindFirstChildOfClass('Humanoid')
		local isMonster = targetModel:GetAttribute('IsMonster') == true
		local isAlive = (tHum ~= nil and tHum.Health > 0) or (isMonster and targetModel:GetAttribute('MonsterAlive') ~= false)
		if not tHrp or not isAlive then return end
		if not isMonster and not Wounds.canDamage(player, targetModel) then return end
		local wCfg = WeaponsConfig.weapons[weaponId]
		local maxReach = math.min(WeaponsConfig.maxHitDistance, (wCfg.reach or 7.0) + 9.0)
		if (tHrp.Position - hrp.Position).Magnitude > maxReach then return end

		local now = os.clock()
		if now < (blockedUntil[player] or 0) then return end
		local hits = recentHits[player] or {}
		recentHits[player] = hits
		local count = 0
		for model, at in hits do
			if now - at >= HIT_INTERVAL then hits[model] = nil else count += 1 end
		end
		if hits[targetModel] or count >= MAX_TARGETS then return end
		hits[targetModel] = now

		-- Klaim finisher dari client dibatasi; satu ayunan boleh kena beberapa target
		local finisher = kind == 'ragdoll'
		if finisher then
			local since = now - (finisherAt[player] or -math.huge)
			if since > FINISHER_GAP then
				finisherAt[player] = now
			elseif since > 0.15 then
				finisher = false
			end
		end

		local safeHitPos = if finiteVector(hitPos) and (hitPos - tHrp.Position).Magnitude <= 8.5 then hitPos else tHrp.Position
		local dir = if finiteVector(flatDir) and flatDir.Magnitude > 0.01 then flatDir.Unit else hrp.CFrame.LookVector
		-- Argumen damage dari client sengaja diabaikan
		local hitDamage = serverDamage(wCfg, finisher)
		local clampedKb = math.clamp(if finite(knockback) then knockback else 28, 0, 85)
		local clampedUp = math.clamp(if finite(upLift) then upLift else 8, 0, 38)
		local massScale = math.clamp(wCfg.mass / 18.0, 0.75, 1.45)

		-- Passives: Greatsword finisher after a landed wave; Halberd rewards tip-range hits.
		if weaponId == 'Greatsword' and finisher and SkillHandlers.landedWaveRecently(player) then
			hitDamage *= 1.25
		elseif weaponId == 'Halberd' and (tHrp.Position - hrp.Position).Magnitude >= wCfg.reach * 0.65 then
			hitDamage *= 1.2
		end

		local deflected = applyDamageToTarget(player, tool, targetModel, dir, hitDamage, weaponId, {
			Origin = hrp.Position,
			HitPos = safeHitPos,
			Heavy = wCfg.mass >= 22,
			Finisher = finisher,
			Deflectable = SPECIAL_DEFLECTABLE,
		})
		if deflected then
			blockedUntil[player] = now + DuelConfig.Timing.FreeFlowDeflectRecoilCooldownSec
			local torso = ch:FindFirstChild('UpperTorso')
			local away = (hrp.Position - tHrp.Position) * Vector3.new(1, 0, 1)
			if torso and torso:IsA('BasePart') and away.Magnitude > 1e-3 then
				torso:ApplyImpulse(away.Unit * (torso.Mass * DuelConfig.Damage.FreeFlowDeflectRecoilMassMult))
			end
			return
		end
		local impulse = dir * (clampedKb * massScale) + Vector3.new(0, clampedUp * massScale, 0)
		local heavyHit = finisher or wCfg.mass >= 22
		local staggerSec = if finisher and wCfg.mass >= 22
			then 1.35
			elseif wCfg.mass >= 22 then 0.85
			elseif finisher then 0.75
			else 0.0
		task.delay(if heavyHit then 0.11 else 0.06, function()
			if not targetModel.Parent or not tHrp.Parent then return end
			if targetModel:GetAttribute('InvulnerableNpc') == true or targetModel:GetAttribute('ShelterNpcShopId') ~= nil then
				return
			end
			if targetModel:GetAttribute('IsMonster') == true then
				applyMonsterImpact(targetModel, tHrp, impulse, staggerSec)
			elseif not tHrp.Anchored then
				if heavyHit and targetModel:GetAttribute('LimbHealthTracked') == true and Wounds.canChangeRagdoll(targetModel) then
					local targetMode = if finisher and wCfg.mass >= 25 then 'FullRagdoll' else 'Stumble'
					RagdollRigSetup.SetCharacterMode(targetModel, targetMode)
					if targetMode == 'Stumble' then
						local recoverSec = if wCfg.mass >= 22 then 0.70 else 0.50
						task.delay(recoverSec, function()
							if targetModel.Parent and targetModel:GetAttribute('ActiveRagdollMode') == 'Stumble' and Wounds.canChangeRagdoll(targetModel) then
								RagdollRigSetup.SetCharacterMode(targetModel, 'ActiveWalk')
							end
						end)
					end
				end
				local torso = targetModel:FindFirstChild('UpperTorso') or tHrp
				if torso:IsA('BasePart') then
					torso:ApplyImpulse(impulse * torso.Mass * 0.42)
				end
				tHrp.AssemblyLinearVelocity = Vector3.new(impulse.X * 0.75, math.max(tHrp.AssemblyLinearVelocity.Y, impulse.Y * 0.55), impulse.Z * 0.75)
			end
		end)
		vfxBroadcast:FireAllClients(player, 'hit', weaponId, safeHitPos, dir, finisher)
	end)

	slamRemote.OnServerEvent:Connect(function(player, weaponId, hitPos, groundNormal, matName, scale)
		if type(weaponId) ~= 'string' or not WeaponsConfig.weapons[weaponId] then return end
		local ch, hrp, tool = SkillHandlers.getWielder(player, weaponId)
		if not ch or not finiteVector(hitPos) then return end
		if (hitPos - hrp.Position).Magnitude > 28 then return end

		local wCfg = WeaponsConfig.weapons[weaponId]
		local sc = math.clamp(if finite(scale) then scale else 1.0, 0.5, wCfg.slamMaxScale or SLAM_MAX_SCALE)
		local radius = (wCfg.slamRadius or 14) * sc
		local baseImpulse = (wCfg.slamImpulse or 46) * sc
		local baseDmg = (wCfg.slamDamage or 32) * sc

		-- Cooldown dicatat setelah validasi, per senjata
		local now = os.clock()
		local key = tostring(player.UserId) .. weaponId
		if lastSlam[key] and now - lastSlam[key] < (wCfg.slamCooldown or 4) * 0.85 then return end
		lastSlam[key] = now

		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { ch }
		local seen = {}
		for _, part in workspace:GetPartBoundsInRadius(hitPos, radius, params) do
			local model = resolveTargetModel(part, ch)
			if model and not seen[model] then
				local tHrp = model:FindFirstChild('HumanoidRootPart') or model.PrimaryPart
				local tHum = model:FindFirstChildOfClass('Humanoid')
				local isAlive = (tHum ~= nil and tHum.Health > 0) or (model:GetAttribute('IsMonster') == true and model:GetAttribute('MonsterAlive') ~= false)
				if tHrp and isAlive and (model:GetAttribute('IsMonster') == true or Wounds.canDamage(player, model)) then
					seen[model] = true
					local delta = tHrp.Position - hitPos
					local dist = delta.Magnitude
					local falloff = math.clamp(1 - dist / (radius * 1.15), 0.3, 1.0)
					local flat = Vector3.new(delta.X, 0, delta.Z)
					local outDir = if flat.Magnitude > 0.1 then flat.Unit else hrp.CFrame.LookVector
					applyDamageToTarget(player, tool, model, outDir, baseDmg * falloff, weaponId, {
						Origin = hitPos,
						Heavy = wCfg.mass >= 22,
						Finisher = false,
						Deflectable = false,
					})
					local slamImpulse = outDir * (baseImpulse * falloff * 0.55) + Vector3.new(0, (16 + 10 * sc) * falloff, 0)
					if model:GetAttribute('IsMonster') == true then
						applyMonsterImpact(model, tHrp, slamImpulse, if wCfg.mass >= 22 then 1.45 else 1.0)
					elseif not tHrp.Anchored then
						if model:GetAttribute('LimbHealthTracked') == true and Wounds.canChangeRagdoll(model) then
							RagdollRigSetup.SetCharacterMode(model, if wCfg.mass >= 22 then 'FullRagdoll' else 'Stumble')
						end
						tHrp.AssemblyLinearVelocity += slamImpulse
					end
				end
			end
		end

		-- Only carve real Asphalt/Concrete Terrain; mesh roads, interiors and props stay untouched.
		-- The service snapshots the voxel region and restores it after a short destruction window.
		GroundFractureService.Apply(hitPos, if finiteVector(groundNormal) then groundNormal else Vector3.yAxis, wCfg, sc, ch)

		vfxBroadcast:FireAllClients(player, 'slam', weaponId, hitPos, if finiteVector(groundNormal) then groundNormal else Vector3.yAxis, matName, sc)
	end)

	Players.PlayerRemoving:Connect(function(p)
		recentHits[p] = nil
		finisherAt[p] = nil
		blockedUntil[p] = nil
		for weaponId in WeaponsConfig.weapons do
			lastSlam[tostring(p.UserId) .. weaponId] = nil
		end
	end)
end

return CombatHandlers
