--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterConfig = require(Shared:WaitForChild("survival"):WaitForChild("MonsterConfig"))

local KitCommon = require(script.Parent.KitCommon)
local Types = require(script.Parent.Types)

type LimbName = Types.LimbName
type MonsterSlot = Types.MonsterSlot

type KitState = {
	CircleSign: number,
	CircleSince: number,
	NextAttackAt: number,
	LungeSpeed: number,
	GlobIndex: number,
	GlobTargets: { Vector3 },
}

local KIT = MonsterConfig.CrawlerKit
local LEG_LIMBS: { LimbName } = { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }
local ROLL_LIMBS: { LimbName } = { "LeftUpperLeg", "RightUpperLeg", "LowerTorso", "LeftUpperArm", "RightUpperArm" }

return function(wh: any, vfx: any, common: KitCommon.KitCommon, moveSlotAlong: any, turnToward: any)
	local kitStates: { [MonsterSlot]: KitState } = setmetatable({}, { __mode = "k" }) :: any

	local function getKitState(slot: MonsterSlot, now: number): KitState
		local existing = kitStates[slot]
		if existing then
			return existing
		end
		local created: KitState = {
			CircleSign = if math.random() < 0.5 then -1 else 1,
			CircleSince = 0.0,
			NextAttackAt = now + 0.8,
			LungeSpeed = 0.0,
			GlobIndex = 1,
			GlobTargets = {},
		}
		kitStates[slot] = created
		slot.NextSpitAt = now + 3.0
		return created
	end

	local function targetRoot(slot: MonsterSlot): BasePart?
		local char = if slot.TargetPlayer then slot.TargetPlayer.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		return if hrp and hrp:IsA("BasePart") then hrp else nil
	end

	local function beginRecover(slot: MonsterSlot, duration: number, now: number)
		common.beginPhase(slot, "CrawlerRecover", duration, "Recovering", now)
		local kit = getKitState(slot, now)
		kit.CircleSince = 0.0
		kit.NextAttackAt = now + duration + KIT.AttackGapSec
	end

	local function maintain(slot: MonsterSlot, now: number)
		common.stepHazards(now)
		common.maintainHold(slot, "CrawlerRoll", now)
	end

	-- Three landing spots: both ways around the player, and where the player is heading
	local function aimBile(slot: MonsterSlot, kit: KitState, hrp: BasePart)
		local bile = KIT.Bile
		local velocity = hrp.AssemblyLinearVelocity
		local lead = hrp.Position + Vector3.new(velocity.X, 0, velocity.Z) * bile.LeadSec
		local delta = lead - slot.Position
		local flat = Vector3.new(delta.X, 0, delta.Z)
		table.clear(kit.GlobTargets)
		for index, turn in bile.FanDeg do
			local spot = slot.Position + CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(flat)
			local groundY = wh.sampleGroundY(Vector3.new(spot.X, hrp.Position.Y, spot.Z), hrp.Position.Y - 2.5)
			kit.GlobTargets[index] = Vector3.new(spot.X, groundY + 0.1, spot.Z)
		end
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

		if ctx.HasDirectSight and targetChar and now >= kit.NextAttackAt then
			local beside = common.forwardOf(slot):Dot(ctx.DirXZ) < KIT.Sweep.FlankDot
			if ctx.Dist <= KIT.Sweep.StartRange and now >= slot.NextMeleeAt and (beside or ctx.Dist <= KIT.Sweep.CloseRange) then
				-- Keeps its heading: the tail reaches everybody around it anyway
				common.beginWindup(slot, "CrawlerSweep", KIT.Sweep.TotalSec, "Sweep", common.forwardOf(slot), now)
				slot.NextMeleeAt = now + KIT.Sweep.CooldownSec
				common.warnPlayers(slot, "Melee", KIT.Sweep.FromSec, KIT.Sweep.RadiusStuds, KIT.Sweep.RadiusStuds * 2.0, ctx.NowServer, true)
				common.fireEvent(slot, "CrawlerSweep", slot.Position, slot.Species.Id)
				return true, 0.0
			end

			if
				not rt.Crippled
				and ctx.Dist >= KIT.Snap.MinRange
				and ctx.Dist <= KIT.Snap.MaxRange
				and now >= slot.NextChargeAt
				and not common.isHeld(targetChar)
				and targetChar:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
			then
				common.beginWindup(slot, "CrawlerCoil", KIT.Snap.WindupSec, "Charge", ctx.DirXZ, now)
				slot.NextChargeAt = now + KIT.Snap.CooldownSec
				common.warnPlayers(
					slot,
					"Charge",
					KIT.Snap.WindupSec + KIT.Snap.LungeSec * 0.5,
					KIT.Snap.LungeStuds + KIT.Snap.JawForwardStuds,
					5.0,
					ctx.NowServer
				)
				return true, 0.0
			end

			if not rt.SacDestroyed and ctx.Dist >= KIT.Bile.MinRange and ctx.Dist <= KIT.Bile.MaxRange and now >= slot.NextSpitAt then
				common.beginWindup(slot, "CrawlerBile", KIT.Bile.TotalSec, "Spit", ctx.DirXZ, now)
				slot.NextSpitAt = now + KIT.Bile.CooldownSec
				kit.GlobIndex = 1
				aimBile(slot, kit, ctx.TargetHrp)
				vfx.startSpitChargeVfx(slot, KIT.Bile.GlobAt[1])
				common.warnPlayers(slot, "Spit", KIT.Bile.GlobAt[1], ctx.Dist, KIT.Bile.PoolRadiusStuds * 2.0, ctx.NowServer)
				return true, 0.0
			end
		end

		local waited = kit.CircleSince > 0.0 and now - kit.CircleSince >= KIT.Circle.PatienceSec
		if not ctx.HasDirectSight or ctx.Dist > KIT.Circle.EnterStuds or waited then
			if not waited then
				kit.CircleSince = 0.0
			end
			vfx.setActionPose(slot, "None")
			return false, 0.0
		end
		if kit.CircleSince <= 0.0 then
			kit.CircleSince = now
		end
		local speed = KIT.Circle.Speed * (if rt.Crippled then slot.Species.CrippledSpeedMult else 1.0)
		local ratio = common.circle(slot, ctx, kit.CircleSign, KIT.Circle.RadiusStuds, speed)
		if not ratio then
			kit.CircleSign = -kit.CircleSign
		end
		return true, ratio or 0.0
	end

	local function stepSweep(slot: MonsterSlot, now: number)
		local sweep = KIT.Sweep
		local elapsed = now - slot.PhaseStartAt
		if elapsed >= sweep.FromSec and elapsed <= sweep.ToSec + 0.05 then
			-- The tail starts behind the body and turns to the left with it, so it reaches players one after the other
			local swept = math.pi * 2.0 * math.clamp((elapsed - sweep.FromSec) / (sweep.ToSec - sweep.FromSec), 0.0, 1.0)
			common.strikePlayers(slot, slot.Position, sweep.RadiusStuds, function(_player: Player, char: Model, _hrp: BasePart)
				common.trauma(slot, char, {
					Limbs = LEG_LIMBS,
					Damage = sweep.Damage,
					Bleed = 0.0,
					Knockback = sweep.Knockback,
					Stumble = true,
					Kind = "Melee",
				})
				common.fireEvent(slot, "AttackImpact", char:GetPivot().Position, "TailSweep")
			end, function(hrp: BasePart): boolean
				local floorY = wh.sampleGroundY(hrp.Position, hrp.Position.Y - 3.0)
				if hrp.Position.Y - floorY > sweep.JumpClearStuds then
					return false
				end
				local delta = hrp.Position - slot.Position
				local angle = math.atan2(delta.X, delta.Z) - slot.Yaw
				return angle % (math.pi * 2.0) <= swept
			end)
		end
		if elapsed >= sweep.TotalSec then
			beginRecover(slot, sweep.RecoverSec, now)
		end
	end

	local function launchSnap(slot: MonsterSlot, kit: KitState, now: number)
		local snap = KIT.Snap
		local hrp = targetRoot(slot)
		local reach = snap.LungeStuds
		if hrp then
			local delta = hrp.Position - slot.Position
			reach = math.clamp(Vector3.new(delta.X, 0, delta.Z).Magnitude - snap.JawForwardStuds + 0.4, 0.5, snap.LungeStuds)
		end
		kit.LungeSpeed = reach / snap.LungeSec
		common.beginPhase(slot, "CrawlerSnap", snap.LungeSec, "Charging", now)
	end

	local function stepSnap(slot: MonsterSlot, kit: KitState, dt: number, now: number, nowServer: number)
		local snap = KIT.Snap
		moveSlotAlong(slot, slot.LungeDir, kit.LungeSpeed, dt)
		if now - slot.PhaseStartAt >= snap.LungeSec * 0.5 then
			local jaws = slot.Position + common.forwardOf(slot) * snap.JawForwardStuds
			common.strikePlayers(slot, jaws, snap.JawRadiusStuds, function(player: Player, char: Model, hrp: BasePart)
				if common.getHold(slot) then
					return
				end
				common.trauma(slot, char, {
					Limbs = ROLL_LIMBS,
					Damage = snap.Damage,
					Bleed = 1.0,
					Knockback = 0.0,
					Stumble = false,
					Kind = "Charge",
				})
				if not common.canBeHurt(char) or slot.EvadedPlayersThisAttack[player] then
					return
				end
				if
					common.holdVictim(slot, player, char, hrp, {
						ForwardStuds = KIT.Roll.HoldForwardStuds,
						MaxSec = KIT.Roll.MaxSec,
						FirstBiteSec = KIT.Roll.TurnSec * 0.5,
						Mode = "FullRagdoll",
						Message = "Death roll! Your team has to shoot the Crawler to free you.",
						RollSpeed = math.pi * 2.0 / KIT.Roll.TurnSec,
					}, now, nowServer)
				then
					common.beginPhase(slot, "CrawlerRoll", KIT.Roll.MaxSec, "Pinning", now)
					common.fireEvent(slot, "CrawlerRoll", jaws, slot.Species.Id)
				end
			end)
		end
		if slot.Phase == "CrawlerSnap" and now >= slot.PhaseEndAt then
			common.fireEvent(slot, "AttackImpact", slot.Position + common.forwardOf(slot) * snap.JawForwardStuds, "BiteSnap")
			beginRecover(slot, snap.MissRecoverSec, now)
		end
	end

	local function stepRoll(slot: MonsterSlot, now: number, nowServer: number)
		local roll = KIT.Roll
		local hold = common.getHold(slot)
		if not hold or common.holdIsOver(slot, hold, roll.MaxSec, roll.BreakDamage, roll.BreakStaggerSec, now, nowServer) then
			common.releaseVictim(slot)
			beginRecover(slot, roll.RecoverSec, now)
			return
		end
		if now >= hold.NextBiteAt then
			hold.NextBiteAt = now + roll.TurnSec
			common.trauma(slot, hold.Character, {
				Limbs = ROLL_LIMBS,
				Damage = roll.TurnDamage,
				Bleed = 0.0,
				Knockback = 0.0,
				Stumble = false,
				Kind = "Melee",
			})
			common.fireEvent(slot, "AttackImpact", hold.Character:GetPivot().Position, "BiteSnap")
		end
	end

	local function stepBile(slot: MonsterSlot, kit: KitState, now: number)
		local bile = KIT.Bile
		local rt = slot.Runtime
		local elapsed = now - slot.PhaseStartAt
		if rt and rt.SacDestroyed then
			vfx.clearSpitChargeVfx(slot)
			vfx.broadcastTelegraphCancel(slot)
			beginRecover(slot, 0.3, now)
			return
		end
		local due = bile.GlobAt[kit.GlobIndex]
		local spot = kit.GlobTargets[kit.GlobIndex]
		if due and spot and elapsed >= due then
			kit.GlobIndex += 1
			local species = slot.Species
			local sheltered = common.isDevSlot(slot)
			vfx.spawnAcidGlob(slot, spot, bile.SplashDamage, {
				Speed = bile.GlobSpeed,
				SplashRadius = bile.PoolRadiusStuds,
				PoolSec = bile.PoolSec,
				OnLanded = function(position: Vector3)
					common.addHazard({
						Position = position,
						ExpiresAt = os.clock() + bile.PoolSec,
						NextTickAt = os.clock() + bile.PoolTickSec,
						TickSec = bile.PoolTickSec,
						RadiusStuds = bile.PoolRadiusStuds,
						DamageScale = bile.PoolDamageScale,
						Species = species,
						AllowShelter = sheltered,
					})
				end,
			})
		end
		if elapsed >= bile.TotalSec then
			beginRecover(slot, bile.RecoverSec, now)
		end
	end

	-- Returns false when the current phase does not belong to this kit
	local function step(slot: MonsterSlot, dt: number, now: number, nowServer: number): (boolean, number)
		local rt = slot.Runtime
		if not slot.Rig or not rt then
			return false, 0.0
		end
		local phase = slot.Phase
		local kit = getKitState(slot, now)

		if phase == "CrawlerSweep" then
			stepSweep(slot, now)
			return true, 0.0
		elseif phase == "CrawlerCoil" then
			local hrp = targetRoot(slot)
			if hrp and slot.PhaseEndAt - now > KIT.Snap.AimLockSec then
				local delta = hrp.Position - slot.Position
				slot.Yaw = turnToward(slot.Yaw, Vector3.new(delta.X, 0, delta.Z), KIT.Snap.TurnRate, dt)
				slot.LungeDir = common.forwardOf(slot)
			end
			if rt.Crippled then
				vfx.broadcastTelegraphCancel(slot)
				beginRecover(slot, 0.3, now)
			elseif now >= slot.PhaseEndAt then
				launchSnap(slot, kit, now)
			end
			return true, 0.0
		elseif phase == "CrawlerSnap" then
			stepSnap(slot, kit, dt, now, nowServer)
			return true, 0.0
		elseif phase == "CrawlerRoll" then
			stepRoll(slot, now, nowServer)
			return true, 0.0
		elseif phase == "CrawlerBile" then
			stepBile(slot, kit, now)
			return true, 0.0
		elseif phase == "CrawlerRecover" then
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
