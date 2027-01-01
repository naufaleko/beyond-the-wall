--!strict
-- Server authority for the Greatsword, Halberd and Twin Katana E skills.
-- The client only says where it aims; targets, damage and cooldown are decided here.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local ServerScriptService = game:GetService('ServerScriptService')

local WeaponsFolder = ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController')
local WeaponsConfig = require(WeaponsFolder:WaitForChild('Config'))
local SkillMath = require(WeaponsFolder:WaitForChild('SkillMath'))
local ServerRoot = ServerScriptService:WaitForChild('Server')
local RagdollRigSetup = require(ServerRoot:WaitForChild('RagdollRigSetup'))
local MonsterComponentService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MonsterComponentService'))

local Wounds = require(script.Parent:WaitForChild('Wounds'))
local MeleeService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MeleeService'))
local MasteryService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MasteryService'))
local WorkbenchConfig = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('survival'):WaitForChild('WorkbenchConfig'))

local SkillHandlers = {}

local readyAt, chargeStart, waveHitAt = {}, {}, {}

local function isRagdollBlocked(ch)
	local activeMode = ch:GetAttribute('ActiveRagdollMode')
	if activeMode ~= nil and activeMode ~= 'ActiveWalk' then
		return true
	end
	local ragState = ch:GetAttribute('RagdollState')
	if ragState ~= nil and ragState ~= 'ActiveWalk' then
		return true
	end
	local downed = ch:GetAttribute('SurvivalDownedState')
	if type(downed) == 'string' and downed ~= '' and downed ~= 'None' then
		return true
	end
	return false
end

-- Used by the Greatsword passive.
function SkillHandlers.landedWaveRecently(player)
	return waveHitAt[player] ~= nil and os.clock() - waveHitAt[player] <= 4
end

local function finite(n)
	return type(n) == 'number' and n == n and math.abs(n) < 1e6
end

local function finiteVector(v)
	return typeof(v) == 'Vector3' and finite(v.X) and finite(v.Y) and finite(v.Z)
end

SkillHandlers.finite = finite
SkillHandlers.finiteVector = finiteVector

-- Karakter yang hidup, bisa nyerang, dan beneran megang weaponId.
function SkillHandlers.getWielder(player, weaponId)
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
	local tool = ch and ch:FindFirstChildOfClass('Tool')
	if not ch or not hrp or not tool or tool:GetAttribute('WeaponId') ~= weaponId then return nil end
	if isRagdollBlocked(ch) or MeleeService.IsAttackerIncapacitated(ch) then return nil end
	return ch, hrp, tool
end

-- Every living character inside the box that runs from a to b.
local function resolveTargetModel(part, caster)
	local cur = part
	while cur and cur ~= workspace do
		if cur:IsA('Model') and cur ~= caster then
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

local function targetsAlong(caster, a, b, width, seen)
	local found = {}
	local delta = b - a
	local mid = (a + b) / 2
	local cf = if delta.Magnitude > 0.05 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { caster }
	for _, part in workspace:GetPartBoundsInBox(cf, Vector3.new(width, 9, delta.Magnitude + 3), params) do
		local model = resolveTargetModel(part, caster)
		if model and not seen[model] then
			local hum = model:FindFirstChildOfClass('Humanoid')
			local root = model:FindFirstChild('HumanoidRootPart') or model.PrimaryPart
			local isAlive = (hum ~= nil and hum.Health > 0) or (model:GetAttribute('IsMonster') == true and model:GetAttribute('MonsterAlive') ~= false)
			if root and isAlive then
				seen[model] = true
				table.insert(found, { model = model, hum = hum, root = root })
			end
		end
	end
	return found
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

function SkillHandlers.bind(skillRemote, vfxBroadcast)
	local function damage(player, weaponId, target, amount, impulse, ragdoll, bonus)
		if not target.model.Parent then return end
		local isMonster = target.model:GetAttribute('IsMonster') == true
		local isAlive = (target.hum ~= nil and target.hum.Health > 0) or (isMonster and target.model:GetAttribute('MonsterAlive') ~= false)
		if not isAlive then return end
		if target.model:GetAttribute('InvulnerableNpc') == true or target.model:GetAttribute('ShelterNpcShopId') ~= nil then
			return
		end
		if not isMonster and not Wounds.canDamage(player, target.model) then return end
		local dir = if impulse.Magnitude > 0.01 then impulse.Unit else Vector3.new(0, 0, -1)
		if target.model:GetAttribute('IsMonster') == true then
			local hitPart = findBestMonsterHitPart(target.model, target.root.Position)
			MonsterComponentService.ApplyHit(player, target.model, hitPart, amount * bonus.damage, math.floor(amount * 1.4 * bonus.tear), 0.35 + bonus.pierce, 1.0, target.root.Position, -dir, weaponId)
			local wCfg = WeaponsConfig.weapons[weaponId]
			local staggerSec = if ragdoll then 1.15 elseif wCfg and wCfg.mass >= 22 then 0.95 else 0.55
			local curStag = target.model:GetAttribute('MonsterStaggeredUntil')
			local baseStag = if typeof(curStag) == 'number' then curStag else 0
			target.model:SetAttribute('MonsterStaggeredUntil', math.max(baseStag, workspace:GetServerTimeNow() + staggerSec))
			if not target.root.Anchored then
				local torso = target.model:FindFirstChild('UpperTorso') or target.root
				if torso:IsA('BasePart') then
					torso:ApplyImpulse(impulse * torso.Mass * 0.35)
				end
			end
		elseif target.model:GetAttribute('LimbHealthTracked') == true then
			local wCfg = WeaponsConfig.weapons[weaponId]
			local ch = player.Character
			local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
			Wounds.apply(player, target.model, dir, amount * bonus.damage, {
				Origin = if hrp then hrp.Position else target.root.Position - dir * 4,
				Heavy = wCfg.mass >= 22,
				Finisher = false,
				Deflectable = false,
			})
			local targetMode = if ragdoll then 'FullRagdoll' else 'Stumble'
			if Wounds.canChangeRagdoll(target.model) then
				RagdollRigSetup.SetCharacterMode(target.model, targetMode)
			end
			if targetMode == 'Stumble' then
				task.delay(0.55, function()
					if target.model.Parent and target.model:GetAttribute('ActiveRagdollMode') == 'Stumble' and Wounds.canChangeRagdoll(target.model) then
						RagdollRigSetup.SetCharacterMode(target.model, 'ActiveWalk')
					end
				end)
			end
		else
			target.hum:TakeDamage(amount * bonus.damage)
		end
		target.model:SetAttribute('LastServerDmg', amount * bonus.damage)
		target.model:SetAttribute('LastServerDmgWeapon', weaponId)
		if not target.root.Anchored then
			target.root.AssemblyLinearVelocity += impulse * 0.6
		end
		vfxBroadcast:FireAllClients(player, 'skillhit', weaponId, target.root.Position, impulse, ragdoll, target.model)
	end

	-- Moving hit front: calls onHit once per target as it sweeps from origin.
	local function sweep(caster, origin, dir, distance, duration, width, onHit)
		local seen, travelled, previous = {}, 0, origin
		local conn
		conn = RunService.Heartbeat:Connect(function(dt)
			travelled = math.min(distance, travelled + distance / math.max(0.05, duration) * dt)
			local front = origin + dir * travelled
			for _, target in targetsAlong(caster, previous, front, width, seen) do
				onHit(target)
			end
			previous = front
			if travelled >= distance or not caster.Parent then conn:Disconnect() end
		end)
	end

	skillRemote.OnServerEvent:Connect(function(player, action, weaponId, origin, dir, amount)
		if type(action) ~= 'string' or type(weaponId) ~= 'string' then return end
		local wCfg = WeaponsConfig.weapons[weaponId]
		local sk = wCfg and wCfg.skill
		if not sk or sk.kind == 'groundSlam' then return end

		local ch = player.Character
		local hrp = ch and ch:FindFirstChild('HumanoidRootPart')
		local hum = ch and ch:FindFirstChildOfClass('Humanoid')
		local tool = ch and ch:FindFirstChildOfClass('Tool')
		if not hrp or not hum or hum.Health <= 0 then return end
		if not tool or tool:GetAttribute('WeaponId') ~= weaponId then return end
		if isRagdollBlocked(ch) then return end
		if not finiteVector(origin) or not finiteVector(dir) or not finite(amount) then return end
		if (origin - hrp.Position).Magnitude > 10 then return end
		local flat = Vector3.new(dir.X, 0, dir.Z)
		if flat.Magnitude < 0.1 then return end
		dir = flat.Unit

		local now = os.clock()
		if action == 'begin' then
			if sk.kind ~= 'solarWave' or (chargeStart[player] and now - chargeStart[player] < 1) then return end
			chargeStart[player] = now
			vfxBroadcast:FireAllClients(player, 'charge', weaponId, origin, dir) -- others see and hear it too
			return
		end
		if action ~= 'cast' then return end
		if MeleeService.IsAttackerIncapacitated(ch) then return end
		local key = tostring(player.UserId) .. weaponId
		if readyAt[key] and now < readyAt[key] then return end
		local modBon = WorkbenchConfig.EvaluateToolModBonuses(tool)
		local calDef = WorkbenchConfig.EvaluateToolCalibration(tool)
		local mBon = MasteryService.GetBonuses(player)
		local cdMult = math.clamp(mBon.SkillCooldownMult + modBon.CooldownMultDelta + calDef.SkillCooldownMultDelta, 0.40, 1.0)
		readyAt[key] = now + wCfg.slamCooldown * 0.85 * cdMult -- small allowance for network jitter

		-- Dikunci pas cast, biar damage yang telat nggak berubah kalau tool diganti
		local damageMult, tearMult, pierce = MeleeService.GetDamageBonuses(player, tool)
		local corePotency = mBon.SkillCorePotencyMult * calDef.SkillPotencyMult
		local bonus = {
			damage = damageMult * corePotency * (1 + (modBon.DamageAdd * corePotency) / 40),
			tear = tearMult * (1 + (modBon.TearAdd * corePotency) / 40),
			pierce = pierce,
		}
		if modBon.StaminaRefundOnHit > 0 and ch then
			local curStam = ch:GetAttribute('SurvivalStamina')
			local maxStam = ch:GetAttribute('SurvivalMaxStamina')
			if typeof(curStam) == 'number' and typeof(maxStam) == 'number' then
				ch:SetAttribute('SurvivalStamina', math.min(maxStam, curStam + modBon.StaminaRefundOnHit))
			end
		end

		if sk.kind == 'solarWave' then
			local held = if chargeStart[player] then (now - chargeStart[player]) / sk.chargeTime + 0.15 else 0
			chargeStart[player] = nil
			local charge = math.clamp(math.min(amount, held), 0, 1)
			local w = SkillMath.solarWave(sk, charge)
			local range = SkillMath.clearRange(origin, dir, w.range)
			vfxBroadcast:FireAllClients(player, 'skill', weaponId, origin, dir, range, charge)
			task.delay(0.18, sweep, ch, origin, dir, range, range / sk.speed, w.width, function(target)
				waveHitAt[player] = os.clock()
				damage(player, weaponId, target, w.damage, dir * w.knockback + Vector3.new(0, 14, 0), charge >= 0.6, bonus)
			end)
		elseif sk.kind == 'stormCharge' then
			local distance = math.min(math.clamp(amount, 0, sk.range), SkillMath.clearRange(origin, dir, sk.range))
			vfxBroadcast:FireAllClients(player, 'skill', weaponId, origin, dir, distance, 0)
			local struck = {}
			sweep(ch, origin, dir, distance, sk.dashTime, sk.width, function(target)
				table.insert(struck, target)
				damage(player, weaponId, target, sk.damage, dir * 55 + Vector3.new(0, 10, 0), false, bonus)
			end)
			task.delay(sk.dashTime + 0.25, function()
				for _, target in struck do
					damage(player, weaponId, target, sk.shockDamage, Vector3.new(0, 16, 0), false, bonus)
				end
			end)
		elseif sk.kind == 'phaseStep' then
			local distance = math.min(math.clamp(amount, 0, sk.range), SkillMath.clearRange(origin, dir, sk.range))
			vfxBroadcast:FireAllClients(player, 'skill', weaponId, origin, dir, distance, 0)
			-- Targets are picked at the moment of the step, damage lands when the cuts shatter.
			local marked = targetsAlong(ch, origin, origin + dir * distance, sk.width, {})
			task.delay(sk.dashTime + sk.detonate, function()
				for _, target in marked do
					damage(player, weaponId, target, sk.damage, dir * 24 + Vector3.new(0, 26, 0), true, bonus)
				end
			end)
		end
	end)

	Players.PlayerRemoving:Connect(function(p)
		chargeStart[p] = nil
		waveHitAt[p] = nil
		for weaponId in WeaponsConfig.weapons do
			readyAt[tostring(p.UserId) .. weaponId] = nil
		end
	end)
end

return SkillHandlers
