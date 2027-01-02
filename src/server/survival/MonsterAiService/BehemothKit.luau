--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterConfig = require(Shared:WaitForChild("survival"):WaitForChild("MonsterConfig"))

local MonsterComponentService = require(script.Parent.Parent:WaitForChild("MonsterComponentService"))
local KitCommon = require(script.Parent.KitCommon)
local NavWorld = require(script.Parent.NavWorld)
local Types = require(script.Parent.Types)

type LimbName = Types.LimbName
type MonsterSlot = Types.MonsterSlot

type KitState = {
	NextAttackAt: number,
	LungeSpeed: number,
	StompIndex: number,
	ChargeTravelled: number,
}

type Shockwave = {
	Slot: MonsterSlot,
	Origin: Vector3,
	StartAt: number,
	Radius: number,
	Hit: { [Player]: boolean },
}

local KIT = MonsterConfig.BehemothKit
local LEG_LIMBS: { LimbName } = { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }
local HORN_LIMBS: { LimbName } = { "LowerTorso", "UpperTorso", "LeftUpperLeg", "RightUpperLeg" }

return function(wh: any, vfx: any, common: KitCommon.KitCommon, smartNav: any, moveSlotAlong: any, turnToward: any)
	local kitStates: { [MonsterSlot]: KitState } = setmetatable({}, { __mode = "k" }) :: any
	local waves: { Shockwave } = {}

	local function getKitState(slot: MonsterSlot, now: number): KitState
		local existing = kitStates[slot]
		if existing then
			return existing
		end
		local created: KitState = {
			NextAttackAt = now + 0.8,
			LungeSpeed = 0.0,
			StompIndex = 1,
			ChargeTravelled = 0.0,
		}
		kitStates[slot] = created
		return created
	end

	local function flatTo(slot: MonsterSlot, hrp: BasePart): Vector3
		local delta = hrp.Position - slot.Position
		return Vector3.new(delta.X, 0, delta.Z)
	end

	local function targetRoot(slot: MonsterSlot): BasePart?
		local char = if slot.TargetPlayer then slot.TargetPlayer.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		return if hrp and hrp:IsA("BasePart") then hrp else nil
	end

	local function aimAtTarget(slot: MonsterSlot, turnRate: number, dt: number)
		local hrp = targetRoot(slot)
		if hrp then
			slot.Yaw = turnToward(slot.Yaw, flatTo(slot, hrp), turnRate, dt)
			slot.LungeDir = common.forwardOf(slot)
		end
	end

	local function beginRecover(slot: MonsterSlot, duration: number, now: number)
		common.beginPhase(slot, "BehemothRecover", duration, "Recovering", now)
		getKitState(slot, now).NextAttackAt = now + duration + KIT.AttackGapSec
	end

	local function clearsGround(hrp: BasePart, height: number): boolean
		local floorY = wh.sampleGroundY(hrp.Position, hrp.Position.Y - 3.0)
		return hrp.Position.Y - floorY > height
	end

	-- The ring outlives the stomp, so it is stepped apart from the phase of its monster
	local function stepWaves(now: number)
		local stomp = KIT.Stomp
		for index = #waves, 1, -1 do
			local wave = waves[index]
			local radius = (now - wave.StartAt) * stomp.WaveSpeed
			for _, player in Players:GetPlayers() do
				if wave.Hit[player] then
					continue
				end
				local ok, hrp = wh.isValidPlayerTarget(player, common.isDevSlot(wave.Slot))
				local char = player.Character
				if not ok or not hrp or not char then
					continue
				end
				local delta = hrp.Position - wave.Origin
				local dist = Vector3.new(delta.X, 0, delta.Z).Magnitude
				if
					dist <= radius
					and dist > wave.Radius - stomp.WaveThicknessStuds
					and dist <= stomp.WaveRangeStuds
					and math.abs(delta.Y) <= 8.0
					and not clearsGround(hrp, stomp.JumpClearStuds)
				then
					wave.Hit[player] = true
					common.trauma(wave.Slot, char, {
						Limbs = LEG_LIMBS,
						Damage = stomp.WaveDamage,
						Bleed = 0.0,
						Knockback = stomp.WaveKnockback,
						Stumble = true,
						Kind = "Melee",
					})
				end
			end
			wave.Radius = radius
			if radius >= stomp.WaveRangeStuds then
				table.remove(waves, index)
			end
		end
	end

	local function maintain(slot: MonsterSlot, now: number)
		stepWaves(now)
		local rt = slot.Runtime
		if rt and slot.Phase == "BehemothCrash" then
			-- A normal stagger is shorter and would wake it up, so hitting it hard would cost players their opening
			rt.StaggeredUntil = 0.0
		end
	end

	-- Hits with the horns and throws whoever they catch over the back
	local function hornStrike(slot: MonsterSlot, forwardStuds: number, radius: number, damage: number, up: number, out: number, kind: string)
		local horns = slot.Position + common.forwardOf(slot) * forwardStuds
		common.strikePlayers(slot, horns, radius, function(player: Player, char: Model, hrp: BasePart)
			common.trauma(slot, char, {
				Limbs = HORN_LIMBS,
				Damage = damage,
				Bleed = 1.0,
				Knockback = 0.0,
				Stumble = false,
				Kind = kind,
			})
			common.fireEvent(slot, "AttackImpact", hrp.Position, "HornImpact")
			if common.canBeHurt(char) and not slot.EvadedPlayersThisAttack[player] then
				local away = flatTo(slot, hrp)
				local side = if away.Magnitude > 0.1 then away.Unit else common.forwardOf(slot)
				common.tossVictim(char, hrp, side * out + Vector3.new(0, up, 0), KIT.TossDownSec)
			end
		end)
	end

	-- Returns false when the normal chase movement should run instead
	local function chase(slot: MonsterSlot, ctx: KitCommon.ChaseContext): (boolean, number)
		local rt = slot.Runtime
		if not rt then
			return false, 0.0
		end
		local now = ctx.NowClock
		local kit = getKitState(slot, now)
		local targetChar = if slot.TargetPlayer then slot.TargetPlayer.Character else nil
		local facing = common.forwardOf(slot):Dot(ctx.DirXZ)

		if ctx.HasDirectSight and targetChar and now >= kit.NextAttackAt then
			local lying = targetChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
			if ctx.Dist <= KIT.Gore.StartRange and ctx.Dist >= KIT.Gore.MinRange and facing >= KIT.Gore.FacingDot and not lying and now >= slot.NextPounceAt then
				common.beginWindup(slot, "BehemothGore", KIT.Gore.TotalSec, "Gore", common.forwardOf(slot), now)
				slot.NextPounceAt = now + KIT.Gore.CooldownSec
				kit.LungeSpeed = -1.0
				common.warnPlayers(slot, "Melee", KIT.Gore.LeapSec, KIT.Gore.LungeStuds + KIT.Gore.HornForwardStuds + 2.0, 6.0, ctx.NowServer)
				return true, 0.0
			end

			if ctx.Dist <= KIT.Stomp.StartRange and now >= slot.NextMeleeAt then
				common.beginWindup(slot, "BehemothStomp", KIT.Stomp.TotalSec, "Stomp", common.forwardOf(slot), now)
				slot.NextMeleeAt = now + KIT.Stomp.CooldownSec
				kit.StompIndex = 1
				common.warnPlayers(slot, "Stomp", KIT.Stomp.HitAt[1], KIT.Stomp.RadiusStuds, KIT.Stomp.RadiusStuds * 2.0, ctx.NowServer, true)
				return true, 0.0
			end

			if not rt.Crippled and not lying and ctx.Dist >= KIT.Charge.MinRange and ctx.Dist <= KIT.Charge.MaxRange and now >= slot.NextChargeAt then
				common.beginWindup(slot, "BehemothPaw", KIT.Charge.WindupSec, "Charge", common.forwardOf(slot), now)
				slot.NextChargeAt = now + KIT.Charge.CooldownSec
				common.warnPlayers(slot, "Charge", KIT.Charge.WindupSec, ctx.Dist + KIT.Charge.OvershootStuds, KIT.Charge.HornRadiusStuds * 2.0, ctx.NowServer)
				common.fireEvent(slot, "BehemothPaw", slot.Position, slot.Species.Id)
				return true, 0.0
			end
		end

		if not ctx.HasDirectSight or ctx.Dist > KIT.Stand.HoldStuds then
			return false, 0.0
		end
		-- Too heavy to circle: it squares up to the player and waits for the next opening
		slot.Yaw = turnToward(slot.Yaw, ctx.DirXZ, KIT.Stand.TurnRate, ctx.Dt)
		slot.CurrentMoveSpeed = math.max(0.0, slot.CurrentMoveSpeed - KIT.Stand.Decel * ctx.Dt)
		if slot.CurrentMoveSpeed > 0.4 then
			moveSlotAlong(slot, common.forwardOf(slot), slot.CurrentMoveSpeed, ctx.Dt)
		end
		return true, slot.CurrentMoveSpeed / slot.Species.MoveSpeed
	end

	local function stepGore(slot: MonsterSlot, kit: KitState, dt: number, now: number)
		local gore = KIT.Gore
		local elapsed = now - slot.PhaseStartAt
		if elapsed < gore.LeapSec - gore.AimLockSec then
			aimAtTarget(slot, gore.TurnRate, dt)
		elseif elapsed >= gore.LeapSec and elapsed < gore.LeapSec + gore.LungeSec then
			if kit.LungeSpeed < 0.0 then
				local hrp = targetRoot(slot)
				local reach = if hrp then flatTo(slot, hrp).Magnitude - gore.HornForwardStuds + 1.0 else gore.LungeStuds
				kit.LungeSpeed = math.clamp(reach, 0.5, gore.LungeStuds) / gore.LungeSec
			end
			moveSlotAlong(slot, slot.LungeDir, kit.LungeSpeed, dt)
		end
		if elapsed >= gore.HitFromSec and elapsed <= gore.HitToSec then
			hornStrike(slot, gore.HornForwardStuds, gore.HornRadiusStuds, gore.Damage, gore.TossUp, gore.TossOut, "Melee")
		end
		if elapsed >= gore.TotalSec then
			beginRecover(slot, gore.RecoverSec, now)
		end
	end

	local function stepStomp(slot: MonsterSlot, kit: KitState, dt: number, now: number)
		local stomp = KIT.Stomp
		local rig = slot.Rig
		local elapsed = now - slot.PhaseStartAt
		local due = stomp.HitAt[kit.StompIndex]
		if rig and due and elapsed >= due then
			local last = kit.StompIndex == #stomp.HitAt
			kit.StompIndex += 1
			table.clear(slot.HitPlayersThisAttack)
			local hooves = slot.Position + common.forwardOf(slot) * stomp.HoofForwardStuds - Vector3.new(0, rig.HipHeight, 0)
			common.fireEvent(slot, if last then "BehemothWave" else "BehemothStomp", hooves, slot.Species.Id)
			common.fireEvent(slot, "AttackImpact", hooves, "GroundSlam")
			common.strikePlayers(slot, slot.Position + common.forwardOf(slot) * stomp.HoofForwardStuds, stomp.RadiusStuds, function(_player: Player, char: Model, _hrp: BasePart)
				common.trauma(slot, char, {
					Limbs = LEG_LIMBS,
					Damage = stomp.Damage,
					Bleed = 0.0,
					Knockback = stomp.Knockback,
					Stumble = true,
					Kind = "Melee",
				})
			end, function(hrp: BasePart): boolean
				return not clearsGround(hrp, stomp.JumpClearStuds)
			end)
			if last then
				-- The ring must not hit again whoever stood under the hooves
				table.insert(waves, { Slot = slot, Origin = hooves, StartAt = now, Radius = 0.0, Hit = table.clone(slot.HitPlayersThisAttack) })
			end
		elseif kit.StompIndex == 2 and due and elapsed < due - stomp.AimLockSec then
			aimAtTarget(slot, stomp.TurnRate, dt)
		end
		if elapsed >= stomp.TotalSec then
			beginRecover(slot, stomp.RecoverSec, now)
		end
	end

	local function crash(slot: MonsterSlot, wallPoint: Vector3, normal: Vector3, now: number)
		local rig = slot.Rig
		common.beginPhase(slot, "BehemothCrash", KIT.Crash.StunSec, "Stunned", now)
		common.fireEvent(slot, "BehemothCrash", wallPoint, slot.Species.Id)
		local plate = if rig then rig.ComponentParts.HeadPlate else nil
		if rig then
			MonsterComponentService.ApplyHit(nil, rig.Model, plate or rig.LowerTorso, KIT.Crash.SelfDamage, KIT.Crash.PlateDamage, 1.0, 1.0, wallPoint, normal, "WallCrash")
		end
	end

	local function stepCharge(slot: MonsterSlot, kit: KitState, dt: number, now: number)
		local charge = KIT.Charge
		local hrp = targetRoot(slot)
		if hrp and flatTo(slot, hrp):Dot(slot.LungeDir) > charge.SteerMinStuds then
			aimAtTarget(slot, charge.SteerRate, dt)
		end
		local step = charge.Speed * dt
		local wall = NavWorld.Probe(
			smartNav.getAgent(slot),
			smartNav.feetOf(slot),
			slot.LungeDir,
			charge.NoseStuds + step,
			true
		)
		if wall then
			crash(slot, wall.Position, wall.Normal, now)
			return
		end
		local moved = moveSlotAlong(slot, slot.LungeDir, charge.Speed, dt, true)
		kit.ChargeTravelled += step
		hornStrike(slot, charge.HornForwardStuds, charge.HornRadiusStuds, charge.Damage, charge.TossUp, charge.TossOut, "Charge")
		local passed = hrp ~= nil and flatTo(slot, hrp):Dot(slot.LungeDir) < -charge.OvershootStuds
		if slot.Phase == "BehemothCharge" and (not moved or passed or kit.ChargeTravelled >= charge.MaxStuds or now >= slot.PhaseEndAt) then
			common.beginPhase(slot, "BehemothSkid", KIT.Skid.TotalSec, "Skidding", now)
			common.fireEvent(slot, "BehemothSkid", slot.Position, slot.Species.Id)
		end
	end

	-- Returns false when the current phase does not belong to this kit
	local function step(slot: MonsterSlot, dt: number, now: number, _nowServer: number): (boolean, number)
		local rt = slot.Runtime
		if not slot.Rig or not rt then
			return false, 0.0
		end
		local phase = slot.Phase
		local kit = getKitState(slot, now)

		if phase == "BehemothGore" then
			stepGore(slot, kit, dt, now)
			return true, 0.0
		elseif phase == "BehemothStomp" then
			stepStomp(slot, kit, dt, now)
			return true, 0.0
		elseif phase == "BehemothPaw" then
			if slot.PhaseEndAt - now > KIT.Charge.AimLockSec then
				aimAtTarget(slot, KIT.Charge.TurnRate, dt)
			end
			if rt.Crippled then
				vfx.broadcastTelegraphCancel(slot)
				beginRecover(slot, 0.3, now)
			elseif now >= slot.PhaseEndAt then
				kit.ChargeTravelled = 0.0
				common.beginPhase(slot, "BehemothCharge", KIT.Charge.MaxStuds / KIT.Charge.Speed + 0.1, "Charging", now)
				common.fireEvent(slot, "BehemothCharge", slot.Position, slot.Species.Id)
			end
			return true, 0.0
		elseif phase == "BehemothCharge" then
			if rt.Crippled then
				common.beginPhase(slot, "BehemothSkid", KIT.Skid.TotalSec, "Skidding", now)
			else
				stepCharge(slot, kit, dt, now)
			end
			return true, if slot.Phase == "BehemothCharge" then KIT.Charge.Speed / slot.Species.MoveSpeed else 0.0
		elseif phase == "BehemothSkid" then
			local left = 1.0 - (now - slot.PhaseStartAt) / KIT.Skid.SlideSec
			if left > 0.0 then
				moveSlotAlong(slot, slot.LungeDir, KIT.Charge.Speed * 0.9 * left * left, dt)
			end
			if now >= slot.PhaseEndAt then
				beginRecover(slot, KIT.Skid.RecoverSec, now)
			end
			return true, 0.0
		elseif phase == "BehemothCrash" then
			if now >= slot.PhaseEndAt then
				beginRecover(slot, KIT.Crash.RecoverSec, now)
			end
			return true, 0.0
		elseif phase == "BehemothRecover" then
			if now >= slot.PhaseEndAt then
				slot.Phase = "Chase"
				vfx.setTelegraphAttribute(slot, "None")
			end
			return true, 0.0
		end
		return false, 0.0
	end

	return {
		maintain = maintain,
		chase = chase,
		step = step,
	}
end
