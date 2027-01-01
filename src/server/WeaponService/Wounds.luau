--!strict
-- Damage special weapons ke karakter LimbHealthTracked (NPC & player).
-- Alurnya disamain dengan MeleeService: limb damage + vitality wound.
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local ServerScriptService = game:GetService('ServerScriptService')

local Shared = ReplicatedStorage:WaitForChild('Shared')
local LimbConfig = require(Shared:WaitForChild('LimbConfig'))
local RigUtils = require(Shared:WaitForChild('RigUtils'))
local ServerRoot = ServerScriptService:WaitForChild('Server')
local LimbHealthService = require(ServerRoot:WaitForChild('LimbHealthService'))
local RagdollRigSetup = require(ServerRoot:WaitForChild('RagdollRigSetup'))
local MeleeService = require(ServerRoot:WaitForChild('survival'):WaitForChild('MeleeService'))

local VITALITY_RATIO = 0.47 -- sama kayak rasio blade biasa (7 / 15)
local BLEED_RATE = 0.6
local HEADSHOT_MULT = 1.35
local SEVER_LIMB_MULT = 3 -- finisher berat ke tangan/kaki, cuma damage limb

export type HitInfo = {
	Origin: Vector3,
	HitPos: Vector3?, -- nil = AoE, masuk UpperTorso
	Heavy: boolean,
	Finisher: boolean,
	Deflectable: boolean,
}

-- Limb utuh yang paling dekat sama titik kena.
local function pickLimb(model: Model, hitPos: Vector3): (string?, BasePart?, Vector3?)
	local bestName: string?, bestPart: BasePart?, bestPoint: Vector3? = nil, nil, nil
	local bestScore = math.huge
	for _, def in LimbConfig.LimbList do
		local part = model:FindFirstChild(def.Name)
		if part and part:IsA('BasePart') and part:GetAttribute('LimbSevered') ~= true then
			local offset = part.CFrame:PointToObjectSpace(hitPos)
			local half = part.Size * 0.5
			local onBox = Vector3.new(
				math.clamp(offset.X, -half.X, half.X),
				math.clamp(offset.Y, -half.Y, half.Y),
				math.clamp(offset.Z, -half.Z, half.Z)
			)
			local score = (offset - onBox).Magnitude + offset.Magnitude * 0.01
			if score < bestScore then
				bestScore = score
				bestName, bestPart, bestPoint = def.Name, part, part.CFrame:PointToWorldSpace(onBox)
			end
		end
	end
	return bestName, bestPart, bestPoint
end

local Wounds = {}

local function isDying(model: Model): boolean
	if model:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return true
	end
	local hum = model:FindFirstChildOfClass('Humanoid')
	return hum == nil or hum.Health <= 0
end

-- Aturan safe zone / party yang sama dengan melee biasa.
function Wounds.canDamage(player: Player, model: Model): boolean
	local ch = player.Character
	if not ch then
		return false
	end
	if RigUtils.AreInSameDuelRing(ch, model) then
		return MeleeService.CanDamage(ch, model)
	end
	local party: { Instance } = {}
	RigUtils.AppendPartyCharactersToIgnore(ch, party)
	return table.find(party, model) == nil and MeleeService.CanDamage(ch, model)
end

-- Jangan sampai Stumble -> ActiveWalk bikin target yang mati/downed berdiri lagi.
function Wounds.canChangeRagdoll(model: Model): boolean
	return not isDying(model)
		and model:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
		and model:GetAttribute(LimbConfig.IsAgonyCurlAttribute) ~= true
		and not LimbHealthService.IsDowned(model)
end

-- Return true kalau ditangkis: caller jangan kasih knockback/ragdoll.
function Wounds.apply(player: Player, model: Model, dir: Vector3, damage: number, info: HitInfo): boolean
	local limb: string?, part: BasePart?, point: Vector3? = nil, nil, nil
	if info.HitPos then
		limb, part, point = pickLimb(model, info.HitPos)
	end
	if not limb then
		local torso = model:FindFirstChild('UpperTorso') or model.PrimaryPart
		if not torso or not torso:IsA('BasePart') then
			return false
		end
		limb, part, point = 'UpperTorso', torso, torso.Position - dir * (torso.Size.Z * 0.5)
	end
	local hitLimb, hitPart, hitPoint = limb :: any, part :: BasePart, point :: Vector3

	local dealt = if hitLimb == 'Head' then damage * HEADSHOT_MULT else damage
	local limbDamage = dealt
	if info.Heavy and info.Finisher and hitLimb ~= 'Head' and not string.find(hitLimb, 'Torso') then
		limbDamage *= SEVER_LIMB_MULT
	end

	LimbHealthService.MarkPlayerCombatTagged(player)
	local ch = player.Character
	if info.Deflectable and ch and MeleeService.TryDeflect(player, ch, model, hitPart, hitLimb, hitPoint, dir, dealt, dealt * VITALITY_RATIO) then
		return true
	end

	local wasDying = isDying(model)
	LimbHealthService.RecordAttacker(model, player)
	LimbHealthService.ApplyLimbDamage(model, hitLimb, limbDamage)
	LimbHealthService.ApplyBulletWound(
		model,
		hitLimb,
		hitPart.CFrame:PointToObjectSpace(hitPoint),
		hitPart.CFrame:VectorToObjectSpace(-dir),
		dealt * VITALITY_RATIO,
		BLEED_RATE,
		true
	)

	if model:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		RagdollRigSetup.SetCharacterMode(model, 'FullRagdoll')
	end
	local power = if info.Finisher then 1.6 elseif info.Heavy then 1.3 else 1.0
	-- StepSpeed kecil: knockback utama udah diurus handler special weapon
	MeleeService.PlayHitReaction(model, hitLimb, dir, hitPoint, info.Origin, power, 4 * power, info.Heavy)
	MeleeService.NotifyAttackLanded(player, model, dealt, not wasDying and isDying(model))
	return false
end

return Wounds
