--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterConfig = require(Shared:WaitForChild("survival"):WaitForChild("MonsterConfig"))

local KitCommon = require(script.Parent.KitCommon)
local Types = require(script.Parent.Types)
local WorldHelpers = require(script.Parent.WorldHelpers)

type LimbName = Types.LimbName
type MonsterSlot = Types.MonsterSlot

type KitState = {
	CircleSign: number,
	CircleSince: number,
	NextAttackAt: number,
	DistanceSincePool: number,
	LungeSpeed: number,
}

local ATTR = WorldHelpers.ATTR
local KIT = MonsterConfig.HoundKit
local LEG_LIMBS: { LimbName } = { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }

return function(wh: any, vfx: any, common: KitCommon.KitCommon, moveSlotAlong: any)
	local kitStates: { [MonsterSlot]: KitState } = setmetatable({}, { __mode = "k" }) :: any

	local function getKitState(slot: MonsterSlot, now: number): KitState
		local existing = kitStates[slot]
		if existing then
			return existing
		end
		local created: KitState = {
			CircleSign = if math.random() < 0.5 then -1 else 1,
			CircleSince = 0.0,
			NextAttackAt = now + 0.6,
			DistanceSincePool = 0.0,
			LungeSpeed = 0.0,
		}
		kitStates[slot] = created
		-- The bite teaches the circling pattern before the two heavier moves join in
		slot.NextChargeAt = now + 4.0
		slot.NextSpitAt = now + 7.0
		return created
	end

	local forwardOf = common.forwardOf
	local beginPhase = common.beginPhase
	local beginWindup = common.beginWindup
	local warnPlayers = common.warnPlayers
	local canBeHurt = common.canBeHurt

	-- A howling Alpha halves the pauses between attacks
	local function tempo(slot: MonsterSlot, now: number): number
		return if common.isFrenzied(slot, now) then KIT.FrenzyGapMult else 1.0
	end

	local function snapJaws(slot: MonsterSlot, onHit: (Player, Model, BasePart) -> ())
		common.strikePlayers(slot, slot.Position + forwardOf(slot) * KIT.MuzzleForwardStuds, KIT.JawReachStuds, onHit)
	end

	local function biteTrauma(slot: MonsterSlot, char: Model, damageScale: number, bleedScale: number, knockback: number, kind: string)
		common.trauma(slot, char, {
			Limbs = LEG_LIMBS,
			Damage = damageScale,
			Bleed = bleedScale,
			Knockback = knockback,
			Stumble = false,
			Kind = kind,
		})
	end

	local function dropAcid(slot: MonsterSlot, now: number)
		local rig = slot.Rig
		if not rig then
			return
		end
		local acid = KIT.AcidRun
		local behind = slot.Position - forwardOf(slot) * 2.4
		local groundY = wh.sampleGroundY(behind, slot.Position.Y - rig.HipHeight)
		local position = Vector3.new(behind.X, groundY + 0.05, behind.Z)
		vfx.spawnAcidSplashPool(
			position,
			Vector3.yAxis,
			forwardOf(slot) * acid.Speed,
			acid.PoolRadiusStuds,
			slot.Species.AcidColor,
			acid.PoolSec
		)
		common.addHazard({
			Position = position,
			ExpiresAt = now + acid.PoolSec,
			NextTickAt = now + 0.25,
			TickSec = acid.PoolTickSec,
			RadiusStuds = acid.PoolRadiusStuds,
			DamageScale = acid.PoolDamageScale,
			Species = slot.Species,
			AllowShelter = common.isDevSlot(slot),
		})
	end

	local function maintain(slot: MonsterSlot, now: number)
		common.stepHazards(now)
		common.maintainHold(slot, "HoundDrag", now)
	end

	local function beginRecover(slot: MonsterSlot, duration: number, now: number)
		beginPhase(slot, "HoundRecover", duration, "Recovering", now)
		getKitState(slot, now).NextAttackAt = now + duration + KIT.AttackGapSec * tempo(slot, now)
	end

	-- Returns false when the normal chase movement should run instead
	local function chase(slot: MonsterSlot, ctx: KitCommon.ChaseContext): (boolean, number)
		local rt = slot.Runtime
		if not rt then
			return false, 0.0
		end
		local now = ctx.NowClock
		local kit = getKitState(slot, now)
		local species = slot.Species
		local crippled = rt.Crippled
		local target = slot.TargetPlayer
		local targetChar = if target then target.Character else nil

		if ctx.HasDirectSight and now >= kit.NextAttackAt then
			if
				targetChar
				and not crippled
				and ctx.Dist >= KIT.Drag.MinRange
				and ctx.Dist <= KIT.Drag.MaxRange
				and now >= slot.NextChargeAt
				and not common.isHeld(targetChar)
			then
				beginWindup(slot, "HoundGrabWindup", KIT.Drag.WindupSec, "Charge", ctx.DirXZ, now)
				slot.NextChargeAt = now + KIT.Drag.CooldownSec
				kit.LungeSpeed = math.clamp(ctx.Dist - KIT.MuzzleForwardStuds + 1.0, 3.0, KIT.Drag.LeapStuds) / KIT.Drag.LeapSec
				warnPlayers(slot, "Charge", KIT.Drag.WindupSec, KIT.Drag.LeapStuds + KIT.MuzzleForwardStuds, 6.0, ctx.NowServer)
				return true, 0.0
			end

			if
				targetChar
				and not crippled
				and not rt.SacDestroyed
				and ctx.Dist >= KIT.AcidRun.MinRange
				and ctx.Dist <= KIT.AcidRun.MaxRange
				and now >= slot.NextSpitAt
			then
				-- Aims beside the player so the trail cuts off one escape side
				local side = Vector3.new(-ctx.DirXZ.Z, 0, ctx.DirXZ.X) * (KIT.AcidRun.PassStuds * kit.CircleSign)
				local dir = (ctx.DirXZ * ctx.Dist + side).Unit
				beginWindup(slot, "HoundAcidWindup", KIT.AcidRun.WindupSec, "Spit", dir, now)
				slot.NextSpitAt = now + KIT.AcidRun.CooldownSec
				kit.DistanceSincePool = KIT.AcidRun.PoolSpacingStuds
				warnPlayers(slot, "Charge", KIT.AcidRun.WindupSec, KIT.AcidRun.Speed * KIT.AcidRun.RunSec, 6.0, ctx.NowServer)
				return true, 0.0
			end

			if ctx.Dist <= species.AttackRange and now >= slot.NextMeleeAt then
				local facesHound = common.facesMonster(ctx.TargetHrp, ctx.DirXZ) > KIT.Bite.FrontDot
				local waited = kit.CircleSince > 0.0 and now - kit.CircleSince >= KIT.Bite.MaxCircleSec * tempo(slot, now)
				if not facesHound or waited then
					beginWindup(slot, "HoundBiteWindup", species.MeleeWindupSec, "Melee", ctx.DirXZ, now)
					slot.NextMeleeAt = now + species.MeleeCooldownSec
					kit.CircleSince = 0.0
					kit.LungeSpeed = math.clamp(ctx.Dist - KIT.MuzzleForwardStuds + 0.6, 0.5, KIT.Bite.LungeStuds) / KIT.Bite.LungeSec
					warnPlayers(slot, "Melee", species.MeleeWindupSec, KIT.Bite.LungeStuds + KIT.MuzzleForwardStuds, 5.4, ctx.NowServer)
					return true, 0.0
				end
			end
		end

		if not ctx.HasDirectSight or ctx.Dist > KIT.Circle.EnterStuds then
			kit.CircleSince = 0.0
			vfx.setActionPose(slot, "None")
			return false, 0.0
		end

		if kit.CircleSince <= 0.0 then
			kit.CircleSince = now
		end
		local speed = KIT.Circle.Speed * (if crippled then species.CrippledSpeedMult else 1.0)
		local ratio = common.circle(slot, ctx, kit.CircleSign, KIT.Circle.RadiusStuds, speed)
		if not ratio then
			kit.CircleSign = -kit.CircleSign
		end
		return true, ratio or 0.0
	end

	local function stepDrag(slot: MonsterSlot, hold: KitCommon.Hold, dt: number, now: number, nowServer: number)
		if common.holdIsOver(slot, hold, KIT.Drag.MaxSec, KIT.Drag.BreakDamage, KIT.Drag.BreakStaggerSec, now, nowServer) then
			common.releaseVictim(slot)
			beginRecover(slot, 0.45, now)
			return
		end
		moveSlotAlong(slot, -forwardOf(slot), KIT.Drag.Speed, dt)
		if now >= hold.NextBiteAt then
			hold.NextBiteAt = now + KIT.Drag.BiteEverySec
			-- Bleeding stacks per hit, so only the first grab opens a wound
			biteTrauma(slot, hold.Character, KIT.Drag.BiteDamageScale, 0.0, 0.0, "Melee")
		end
	end

	-- Returns false when the current phase does not belong to this kit
	local function step(slot: MonsterSlot, dt: number, now: number, nowServer: number): (boolean, number)
		local rig = slot.Rig
		local rt = slot.Runtime
		if not rig or not rt then
			return false, 0.0
		end
		local phase = slot.Phase
		local ended = now >= slot.PhaseEndAt
		local kit = getKitState(slot, now)

		if phase == "HoundBiteWindup" then
			if ended then
				beginPhase(slot, "HoundBite", KIT.Bite.LungeSec, "Lunging", now)
				common.fireEvent(slot, "AttackImpact", rig.HeadPivot.Position, "BiteSnap")
			end
			return true, 0.0
		elseif phase == "HoundBite" then
			moveSlotAlong(slot, slot.LungeDir, kit.LungeSpeed, dt)
			snapJaws(slot, function(player: Player, char: Model, _hrp: BasePart)
				biteTrauma(slot, char, 1.0, 1.0, 0.5, "Melee")
				if canBeHurt(char) and not slot.EvadedPlayersThisAttack[player] then
					char:SetAttribute(ATTR.MonsterSlowUntil, nowServer + KIT.Bite.SlowSec)
				end
			end)
			if ended then
				beginRecover(slot, KIT.Bite.RecoverSec, now)
			end
			return true, 0.0
		elseif phase == "HoundGrabWindup" then
			if ended then
				beginPhase(slot, "HoundGrab", KIT.Drag.LeapSec, "Charging", now)
			end
			return true, 0.0
		elseif phase == "HoundGrab" then
			moveSlotAlong(slot, slot.LungeDir, kit.LungeSpeed, dt)
			if now - slot.PhaseStartAt >= KIT.Drag.LeapSec * 0.6 then
				snapJaws(slot, function(player: Player, char: Model, hrp: BasePart)
					if common.getHold(slot) or common.isHeld(char) then
						return
					end
					biteTrauma(slot, char, KIT.Drag.BiteDamageScale, 1.0, 0.0, "Charge")
					if not canBeHurt(char) or slot.EvadedPlayersThisAttack[player] then
						return
					end
					if
						common.holdVictim(slot, player, char, hrp, {
							ForwardStuds = KIT.MuzzleForwardStuds,
							MaxSec = KIT.Drag.MaxSec,
							FirstBiteSec = KIT.Drag.BiteEverySec,
							Mode = "Stumble",
							Message = "The hound is dragging you. Shoot it to break free.",
						}, now, nowServer)
					then
						beginPhase(slot, "HoundDrag", KIT.Drag.MaxSec, "Dragging", now)
						common.fireEvent(slot, "AttackImpact", rig.HeadPivot.Position, "BiteSnap")
					end
				end)
			end
			if slot.Phase == "HoundGrab" and ended then
				beginRecover(slot, KIT.Drag.MissRecoverSec, now)
			end
			return true, 0.0
		elseif phase == "HoundDrag" then
			local hold = common.getHold(slot)
			if hold then
				stepDrag(slot, hold, dt, now, nowServer)
			else
				beginRecover(slot, 0.3, now)
			end
			return true, 0.0
		elseif phase == "HoundAcidWindup" then
			if ended then
				beginPhase(slot, "HoundAcidRun", KIT.AcidRun.RunSec, "Charging", now)
			end
			return true, 0.0
		elseif phase == "HoundAcidRun" then
			local speed = KIT.AcidRun.Speed
			local moved = moveSlotAlong(slot, slot.LungeDir, speed, dt)
			kit.DistanceSincePool += speed * dt
			if moved and kit.DistanceSincePool >= KIT.AcidRun.PoolSpacingStuds and not rt.SacDestroyed then
				kit.DistanceSincePool = 0.0
				dropAcid(slot, now)
			end
			snapJaws(slot, function(_player: Player, char: Model, _hrp: BasePart)
				biteTrauma(slot, char, KIT.AcidRun.RamDamageScale, 0.0, 1.0, "Charge")
			end)
			if ended or not moved then
				slot.Phase = "Chase"
				slot.CurrentMoveSpeed = speed * 0.7
				vfx.setTelegraphAttribute(slot, "None")
				kit.NextAttackAt = now + KIT.AttackGapSec
				kit.CircleSign = -kit.CircleSign
			end
			return true, speed / slot.Species.MoveSpeed
		elseif phase == "HoundRecover" then
			if ended then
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
