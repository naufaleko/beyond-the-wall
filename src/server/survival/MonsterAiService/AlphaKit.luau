--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterConfig = require(Shared:WaitForChild("survival"):WaitForChild("MonsterConfig"))

local KitCommon = require(script.Parent.KitCommon)
local Types = require(script.Parent.Types)
local WorldHelpers = require(script.Parent.WorldHelpers)

type LimbName = Types.LimbName
type MonsterSlot = Types.MonsterSlot
type ServiceState = Types.ServiceState

type KitState = {
	CircleSign: number,
	CircleSince: number,
	NextAttackAt: number,
	NextHowlAt: number,
	NextPackCheckAt: number,
	PackSize: number,
	StrikeIndex: number,
	LeapFrom: Vector3,
	LeapTo: Vector3,
	HealthAtHowl: number,
	HasHowled: boolean,
}

local KIT = MonsterConfig.AlphaKit
local CLAW_LIMBS = WorldHelpers.MELEE_HIT_LIMBS
local BACK_LIMBS: { LimbName } = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }

return function(
	state: ServiceState,
	vfx: any,
	common: KitCommon.KitCommon,
	moveSlotAlong: any,
	turnToward: any,
	joinHunt: (MonsterSlot, Player, Vector3, number) -> ()
)
	local kitStates: { [MonsterSlot]: KitState } = setmetatable({}, { __mode = "k" }) :: any

	local function getKitState(slot: MonsterSlot, now: number): KitState
		local existing = kitStates[slot]
		if existing then
			return existing
		end
		local created: KitState = {
			CircleSign = if math.random() < 0.5 then -1 else 1,
			CircleSince = 0.0,
			NextAttackAt = now + 1.0,
			NextHowlAt = now + 2.0,
			NextPackCheckAt = 0.0,
			PackSize = 0,
			StrikeIndex = 1,
			LeapFrom = slot.Position,
			LeapTo = slot.Position,
			HealthAtHowl = 0.0,
			HasHowled = false,
		}
		kitStates[slot] = created
		slot.NextChargeAt = now + 1.5
		-- Sizes the player up before the first claw
		slot.NextMeleeAt = now + 4.0
		return created
	end

	local function forEachPackmate(slot: MonsterSlot, callback: (MonsterSlot) -> ())
		for _, other in state.Slots do
			local rt = other.Runtime
			if
				other.Species.Id == "StalkerHound"
				and other.Rig
				and rt
				and rt.Alive
				and (other.Position - slot.Position).Magnitude <= KIT.Howl.RadiusStuds
			then
				callback(other)
			end
		end
	end

	local function beginRecover(slot: MonsterSlot, duration: number, now: number)
		common.beginPhase(slot, "AlphaRecover", duration, "Recovering", now)
		local kit = getKitState(slot, now)
		kit.CircleSince = 0.0
		kit.NextAttackAt = now + duration + KIT.AttackGapSec * (if common.isFrenzied(slot, now) then 0.5 else 1.0)
	end

	local function maintain(slot: MonsterSlot, now: number)
		common.maintainHold(slot, "AlphaPin", now)
	end

	-- Returns false when the normal chase movement should run instead
	local function chase(slot: MonsterSlot, ctx: KitCommon.ChaseContext): (boolean, number)
		local rt = slot.Runtime
		if not rt then
			return false, 0.0
		end
		local now = ctx.NowClock
		local kit = getKitState(slot, now)
		local target = slot.TargetPlayer
		local targetChar = if target then target.Character else nil

		if now >= kit.NextPackCheckAt then
			kit.NextPackCheckAt = now + 0.5
			kit.PackSize = 0
			forEachPackmate(slot, function()
				kit.PackSize += 1
			end)
		end

		if ctx.HasDirectSight and targetChar and now >= kit.NextAttackAt then
			local wounded = rt.Health <= rt.MaxHealth * KIT.Howl.LoneHealthRatio and not kit.HasHowled
			if now >= kit.NextHowlAt and ctx.Dist >= KIT.Howl.MinRange and (kit.PackSize > 0 or wounded) then
				common.beginWindup(slot, "AlphaHowlWindup", KIT.Howl.WindupSec, "Howl", ctx.DirXZ, now)
				kit.NextHowlAt = now + KIT.Howl.CooldownSec
				kit.HealthAtHowl = rt.Health
				kit.HasHowled = true
				return true, 0.0
			end

			local facing = common.facesMonster(ctx.TargetHrp, ctx.DirXZ)
			if
				not rt.Crippled
				and ctx.Dist >= KIT.Leap.MinRange
				and ctx.Dist <= KIT.Leap.MaxRange
				and now >= slot.NextChargeAt
				and facing < KIT.Leap.StartDot
				and not common.isHeld(targetChar)
				and targetChar:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
			then
				common.beginWindup(slot, "AlphaLeapWindup", KIT.Leap.WindupSec, "Charge", ctx.DirXZ, now)
				slot.NextChargeAt = now + KIT.Leap.CooldownSec
				common.warnPlayers(slot, "Charge", KIT.Leap.WindupSec + KIT.Leap.FlightSec, ctx.Dist, 6.5, ctx.NowServer)
				return true, 0.0
			end

			if ctx.Dist <= KIT.Claws.StartRange and now >= slot.NextMeleeAt then
				common.beginWindup(slot, "AlphaClaws", KIT.Claws.TotalSec, "Melee", ctx.DirXZ, now)
				slot.NextMeleeAt = now + KIT.Claws.TotalSec + KIT.Claws.CooldownSec
				kit.StrikeIndex = 1
				common.warnPlayers(slot, "Melee", KIT.Claws.Strikes[1].At, 8.5, 7.0, ctx.NowServer)
				return true, 0.0
			end
		end

		local hasPack = kit.PackSize > 0
		local patience = if hasPack then KIT.Circle.PackPatienceSec else KIT.Circle.LonePatienceSec
		local waited = kit.CircleSince > 0.0 and now - kit.CircleSince >= patience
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
		local radius = if hasPack then KIT.Circle.PackRadiusStuds else KIT.Circle.LoneRadiusStuds
		local speed = KIT.Circle.Speed * (if rt.Crippled then slot.Species.CrippledSpeedMult else 1.0)
		local ratio = common.circle(slot, ctx, kit.CircleSign, radius, speed)
		if not ratio then
			kit.CircleSign = -kit.CircleSign
		end
		return true, ratio or 0.0
	end

	local function stepClaws(slot: MonsterSlot, kit: KitState, dt: number, now: number, nowServer: number)
		local elapsed = now - slot.PhaseStartAt
		local strike = KIT.Claws.Strikes[kit.StrikeIndex]
		if not strike then
			if elapsed >= KIT.Claws.TotalSec then
				beginRecover(slot, KIT.Claws.RecoverSec, now)
			end
			return
		end
		local untilHit = strike.At - elapsed
		if untilHit > KIT.Claws.AimLockSec then
			local hrp = if slot.TargetPlayer and slot.TargetPlayer.Character
				then slot.TargetPlayer.Character:FindFirstChild("HumanoidRootPart")
				else nil
			if hrp and hrp:IsA("BasePart") then
				local delta = hrp.Position - slot.Position
				slot.Yaw = turnToward(slot.Yaw, Vector3.new(delta.X, 0, delta.Z), KIT.Claws.TurnRate, dt)
			end
			slot.LungeDir = common.forwardOf(slot)
		elseif untilHit > 0.0 then
			moveSlotAlong(slot, slot.LungeDir, strike.StepStuds / KIT.Claws.AimLockSec, dt)
		end
		if untilHit > 0.0 then
			return
		end

		local fwd = common.forwardOf(slot)
		local right = Vector3.new(-fwd.Z, 0, fwd.X)
		local center = slot.Position + fwd * strike.ForwardStuds + right * strike.SideStuds
		common.strikePlayers(slot, center, strike.RadiusStuds, function(_player: Player, char: Model, _hrp: BasePart)
			common.trauma(slot, char, {
				Limbs = CLAW_LIMBS,
				Damage = strike.Damage,
				Bleed = strike.Bleed,
				Knockback = strike.Knockback,
				Stumble = strike.Stumble,
				Kind = "Melee",
			})
		end)
		local rig = slot.Rig
		if rig then
			if strike.Stumble then
				local ground = slot.Position + fwd * strike.ForwardStuds - Vector3.new(0, rig.HipHeight, 0)
				common.fireEvent(slot, "AttackImpact", ground, "GroundSlam")
				vfx.spawnGroundSlamVfx(ground, strike.RadiusStuds * 1.5, Color3.fromRGB(150, 190, 255))
			else
				common.fireEvent(slot, "AttackImpact", rig.HeadPivot.Position, "BiteSnap")
			end
		end
		-- Each paw is its own attack, so standing still means eating all three
		table.clear(slot.HitPlayersThisAttack)
		table.clear(slot.EvadedPlayersThisAttack)
		kit.StrikeIndex += 1
		local following = KIT.Claws.Strikes[kit.StrikeIndex]
		if following and following.Stumble then
			common.warnPlayers(slot, "Melee", following.At - elapsed, 9.5, 6.0, nowServer)
		end
	end

	local function launchLeap(slot: MonsterSlot, kit: KitState, now: number)
		local leap = KIT.Leap
		local hrp = if slot.TargetPlayer and slot.TargetPlayer.Character
			then slot.TargetPlayer.Character:FindFirstChild("HumanoidRootPart")
			else nil
		local dir, reach = slot.LungeDir, leap.MinRange
		if hrp and hrp:IsA("BasePart") then
			local velocity = hrp.AssemblyLinearVelocity
			local aim = hrp.Position + Vector3.new(velocity.X, 0, velocity.Z) * leap.LeadSec - slot.Position
			local flat = Vector3.new(aim.X, 0, aim.Z)
			if flat.Magnitude > 0.5 then
				dir = flat.Unit
				reach = math.clamp(flat.Magnitude - leap.PinForwardStuds, 2.0, leap.MaxRange)
			end
		end
		kit.LeapFrom = slot.Position
		kit.LeapTo = common.planLeap(slot, dir, reach)
		slot.LungeDir = dir
		common.beginPhase(slot, "AlphaLeap", leap.FlightSec, "Charging", now)
	end

	local function land(slot: MonsterSlot, now: number, nowServer: number)
		local leap = KIT.Leap
		vfx.snapSlotToGround(slot)
		local fwd = common.forwardOf(slot)
		common.fireEvent(slot, "AttackImpact", slot.Position + fwd * leap.PinForwardStuds, "BiteSnap")
		common.strikePlayers(slot, slot.Position + fwd * leap.PinForwardStuds, leap.HitRadiusStuds, function(player: Player, char: Model, hrp: BasePart)
			local braced = common.facesMonster(hrp, slot.LungeDir) > leap.BraceDot
			common.trauma(slot, char, {
				Limbs = BACK_LIMBS,
				Damage = if braced then leap.BracedDamage else leap.Damage,
				Bleed = if braced then 0.0 else 1.0,
				Knockback = if braced then 1.2 else 0.0,
				Stumble = braced,
				Kind = "Charge",
			})
			if braced or slot.Phase == "AlphaPin" or not common.canBeHurt(char) or slot.EvadedPlayersThisAttack[player] then
				return
			end
			if
				common.holdVictim(slot, player, char, hrp, {
					ForwardStuds = leap.PinForwardStuds,
					MaxSec = leap.PinSec,
					FirstBiteSec = leap.FirstBiteSec,
					Mode = "FullRagdoll",
					Message = "The Alpha jumped on your back. Face it when it leaps.",
				}, now, nowServer)
			then
				common.beginPhase(slot, "AlphaPin", leap.PinSec, "Pinning", now)
			end
		end)
		if slot.Phase == "AlphaLeap" then
			beginRecover(slot, leap.MissRecoverSec, now)
		end
	end

	local function callPack(slot: MonsterSlot, now: number)
		local target = slot.TargetPlayer
		local hrp = if target and target.Character then target.Character:FindFirstChild("HumanoidRootPart") else nil
		local answered = 0
		forEachPackmate(slot, function(other: MonsterSlot)
			answered += 1
			other.FrenzyUntil = now + KIT.Howl.FrenzySec
			if target and hrp and hrp:IsA("BasePart") then
				joinHunt(other, target, hrp.Position, now)
			end
		end)
		if answered == 0 then
			slot.FrenzyUntil = now + KIT.Howl.FrenzySec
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

		if phase == "AlphaClaws" then
			stepClaws(slot, kit, dt, now, nowServer)
			return true, 0.0
		elseif phase == "AlphaLeapWindup" then
			local hrp = if slot.TargetPlayer and slot.TargetPlayer.Character
				then slot.TargetPlayer.Character:FindFirstChild("HumanoidRootPart")
				else nil
			if hrp and hrp:IsA("BasePart") then
				local delta = hrp.Position - slot.Position
				slot.Yaw = turnToward(slot.Yaw, Vector3.new(delta.X, 0, delta.Z), 3.0, dt)
				slot.LungeDir = common.forwardOf(slot)
			end
			if ended then
				launchLeap(slot, kit, now)
			end
			return true, 0.0
		elseif phase == "AlphaLeap" then
			local frac = math.clamp((now - slot.PhaseStartAt) / KIT.Leap.FlightSec, 0.0, 1.0)
			slot.Position = kit.LeapFrom:Lerp(kit.LeapTo, frac) + Vector3.new(0, math.sin(math.pi * frac) * KIT.Leap.ArcStuds, 0)
			if ended then
				land(slot, now, nowServer)
			end
			return true, 0.0
		elseif phase == "AlphaPin" then
			local hold = common.getHold(slot)
			if not hold or common.holdIsOver(slot, hold, KIT.Leap.PinSec, KIT.Leap.BreakDamage, KIT.Leap.BreakStaggerSec, now, nowServer) then
				common.releaseVictim(slot)
				beginRecover(slot, KIT.Leap.PinRecoverSec, now)
			elseif now >= hold.NextBiteAt then
				hold.NextBiteAt = now + KIT.Leap.BiteEverySec
				common.trauma(slot, hold.Character, {
					Limbs = BACK_LIMBS,
					Damage = KIT.Leap.BiteDamage,
					Bleed = 0.0,
					Knockback = 0.0,
					Stumble = false,
					Kind = "Melee",
				})
				common.fireEvent(slot, "AttackImpact", rig.HeadPivot.Position, "BiteSnap")
			end
			return true, 0.0
		elseif phase == "AlphaHowlWindup" then
			if kit.HealthAtHowl - rt.Health >= KIT.Howl.BreakDamage then
				rt.StaggeredUntil = math.max(rt.StaggeredUntil, nowServer + KIT.Howl.BreakStaggerSec)
				beginRecover(slot, 0.3, now)
			elseif ended then
				-- Keeps the telegraph, so the howl clip plays on
				common.beginPhase(slot, "AlphaHowl", KIT.Howl.VoiceSec, "Howl", now)
				common.fireEvent(slot, "Aggro", rig.HeadPivot.Position, slot.Species.Id)
				callPack(slot, now)
			end
			return true, 0.0
		elseif phase == "AlphaHowl" then
			if ended then
				beginRecover(slot, KIT.Howl.RecoverSec, now)
			end
			return true, 0.0
		elseif phase == "AlphaRecover" then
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
