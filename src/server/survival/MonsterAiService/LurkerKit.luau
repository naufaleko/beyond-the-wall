--!strict

local Players = game:GetService("Players")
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
	NextSonarAt: number,
	NextLostSonarAt: number,
	NextScreamAt: number,
	MarkedUntil: number,
	StrikeIndex: number,
	LeapFrom: Vector3,
	LeapTo: Vector3,
	HealthAtScream: number,
	PingedPlayers: { [Player]: boolean },
	FoundAny: boolean,
}

local KIT = MonsterConfig.LurkerKit
local ATTR = WorldHelpers.ATTR
local CLAW_LIMBS = WorldHelpers.MELEE_HIT_LIMBS
local GRAB_LIMBS: { LimbName } = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }

return function(
	state: ServiceState,
	wh: any,
	vfx: any,
	common: KitCommon.KitCommon,
	moveSlotAlong: any,
	turnToward: any,
	hasLineOfSight: (MonsterSlot, BasePart) -> boolean,
	rememberTargetPos: (MonsterSlot, Vector3, number) -> ()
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
			NextAttackAt = now + 0.8,
			NextSonarAt = now + 1.5,
			NextLostSonarAt = 0.0,
			NextScreamAt = now + 5.0,
			MarkedUntil = 0.0,
			StrikeIndex = 1,
			LeapFrom = slot.Position,
			LeapTo = slot.Position,
			HealthAtScream = 0.0,
			PingedPlayers = {},
			FoundAny = false,
		}
		kitStates[slot] = created
		return created
	end

	local function isDeaf(slot: MonsterSlot): boolean
		return slot.Rig ~= nil and slot.Rig.Model:GetAttribute("Deafened") == true
	end

	local function targetRoot(slot: MonsterSlot): BasePart?
		local char = if slot.TargetPlayer then slot.TargetPlayer.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		return if hrp and hrp:IsA("BasePart") then hrp else nil
	end

	local function beginRecover(slot: MonsterSlot, duration: number, now: number)
		common.beginPhase(slot, "LurkerRecover", duration, "Recovering", now)
		local kit = getKitState(slot, now)
		kit.CircleSince = 0.0
		kit.NextAttackAt = now + duration + KIT.AttackGapSec
	end

	local function beginSonar(slot: MonsterSlot, kit: KitState, dir: Vector3, now: number)
		common.beginWindup(slot, "LurkerSonarWindup", KIT.Sonar.WindupSec, "Sonar", dir, now)
		kit.NextSonarAt = now + KIT.Sonar.CooldownSec
		local rig = slot.Rig
		if rig then
			common.fireEvent(slot, "LurkerSonarWindup", rig.HeadPivot.Position, slot.Species.Id)
		end
	end

	local function maintain(slot: MonsterSlot, now: number)
		common.maintainHold(slot, "LurkerHold", now)
	end

	-- The trail of noise ended. One sonar pulse decides between another hunt and going home
	local function lost(slot: MonsterSlot, now: number): boolean
		local kit = getKitState(slot, now)
		if isDeaf(slot) or now < kit.NextLostSonarAt then
			return false
		end
		kit.NextLostSonarAt = now + KIT.Sonar.LostCooldownSec
		beginSonar(slot, kit, common.forwardOf(slot), now)
		return true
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
		local marked = now < kit.MarkedUntil

		if ctx.HasDirectSight and targetChar and now >= kit.NextAttackAt then
			if ctx.Dist <= KIT.Claws.StartRange and now >= slot.NextMeleeAt then
				common.beginWindup(slot, "LurkerClaws", KIT.Claws.TotalSec, "Melee", ctx.DirXZ, now)
				slot.NextMeleeAt = now + KIT.Claws.TotalSec + KIT.Claws.CooldownSec
				kit.StrikeIndex = 1
				common.warnPlayers(slot, "Melee", KIT.Claws.Strikes[1].At, 8.0, 7.5, ctx.NowServer)
				return true, 0.0
			end

			if
				marked
				and not rt.Crippled
				and ctx.Dist >= KIT.Grab.MinRange
				and ctx.Dist <= KIT.Grab.MaxRange
				and now >= slot.NextChargeAt
				and not common.isHeld(targetChar)
				and targetChar:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
			then
				common.beginWindup(slot, "LurkerGrabWindup", KIT.Grab.WindupSec, "Charge", ctx.DirXZ, now)
				slot.NextChargeAt = now + KIT.Grab.CooldownSec
				kit.MarkedUntil = 0.0
				common.warnPlayers(slot, "Charge", KIT.Grab.WindupSec + KIT.Grab.FlightSec, ctx.Dist, 6.0, ctx.NowServer)
				return true, 0.0
			end

			if not rt.SacDestroyed and ctx.Dist <= KIT.Scream.StartRange and now >= kit.NextScreamAt then
				common.beginWindup(slot, "LurkerScreamWindup", KIT.Scream.WindupSec, "Scream", ctx.DirXZ, now)
				kit.NextScreamAt = now + KIT.Scream.CooldownSec
				kit.HealthAtScream = rt.Health
				common.warnPlayers(slot, "Scream", KIT.Scream.WindupSec, KIT.Scream.RangeStuds, 11.0, ctx.NowServer)
				return true, 0.0
			end

			if not marked and not isDeaf(slot) and ctx.Dist >= KIT.Sonar.MinRange and now >= kit.NextSonarAt then
				beginSonar(slot, kit, ctx.DirXZ, now)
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

	local function stepClaws(slot: MonsterSlot, kit: KitState, dt: number, now: number)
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
			local hrp = targetRoot(slot)
			if hrp then
				local delta = hrp.Position - slot.Position
				slot.Yaw = turnToward(slot.Yaw, Vector3.new(delta.X, 0, delta.Z), KIT.Claws.TurnRate, dt)
			end
			slot.LungeDir = common.forwardOf(slot)
		elseif untilHit > 0.0 then
			local hrp = targetRoot(slot)
			local gap = if hrp then hrp.Position - slot.Position else nil
			if not gap or Vector3.new(gap.X, 0, gap.Z).Magnitude > KIT.Claws.KeepStuds then
				moveSlotAlong(slot, slot.LungeDir, strike.StepStuds / KIT.Claws.AimLockSec, dt)
			end
		end
		if untilHit > 0.0 then
			return
		end
		local center = slot.Position + common.forwardOf(slot) * strike.ForwardStuds
		common.strikePlayers(slot, center, strike.RadiusStuds, function(_player: Player, char: Model, _hrp: BasePart)
			common.trauma(slot, char, {
				Limbs = CLAW_LIMBS,
				Damage = strike.Damage,
				Bleed = strike.Bleed,
				Knockback = strike.Knockback,
				Stumble = false,
				Kind = "Melee",
			})
		end)
		common.fireEvent(slot, "AttackImpact", center, "BiteSnap")
		table.clear(slot.HitPlayersThisAttack)
		table.clear(slot.EvadedPlayersThisAttack)
		kit.StrikeIndex += 1
	end

	local function releasePulse(slot: MonsterSlot, kit: KitState, now: number)
		-- Keeps the telegraph, so the sonar clip plays on
		common.beginPhase(slot, "LurkerSonar", KIT.Sonar.RangeStuds / KIT.Sonar.WaveSpeed + KIT.Sonar.ListenSec, "Sonar", now)
		table.clear(kit.PingedPlayers)
		kit.FoundAny = false
		local rig = slot.Rig
		if rig then
			common.fireEvent(slot, "LurkerSonarPulse", slot.Position - Vector3.new(0, rig.HipHeight, 0), slot.Species.Id)
		end
	end

	-- Each player is judged at the moment the wave reaches them, so freezing in time works
	local function stepPulse(slot: MonsterSlot, kit: KitState, now: number)
		local reach = math.min(KIT.Sonar.RangeStuds, (now - slot.PhaseStartAt) * KIT.Sonar.WaveSpeed)
		local bestDist = math.huge
		for _, player in Players:GetPlayers() do
			if kit.PingedPlayers[player] then
				continue
			end
			local ok, hrp = wh.isValidPlayerTarget(player, common.isDevSlot(slot))
			if not ok or not hrp then
				continue
			end
			local dist = (hrp.Position - slot.Position).Magnitude
			if dist > reach then
				continue
			end
			kit.PingedPlayers[player] = true
			if hrp.AssemblyLinearVelocity.Magnitude < KIT.Sonar.StillSpeed or not hasLineOfSight(slot, hrp) then
				continue
			end
			kit.FoundAny = true
			if dist < bestDist then
				bestDist = dist
				slot.TargetPlayer = player
				slot.TargetNpc = nil
				rememberTargetPos(slot, hrp.Position, now)
			end
			local bundle = state.RemotesRef
			if bundle then
				bundle.SurvivalToast:FireClient(player, "Combat", "The Lurker's sonar found you. Stand still when the wave comes.")
			end
		end
	end

	local function finishPulse(slot: MonsterSlot, kit: KitState, now: number)
		if kit.FoundAny then
			kit.MarkedUntil = now + KIT.Sonar.MarkSec
			slot.HeardUntil = kit.MarkedUntil
			slot.NextChargeAt = math.min(slot.NextChargeAt, now)
			beginRecover(slot, KIT.Sonar.RecoverSec, now)
			-- A found player gets grabbed right away
			kit.NextAttackAt = now + KIT.Sonar.RecoverSec
		else
			kit.MarkedUntil = 0.0
			slot.HeardUntil = 0.0
			beginRecover(slot, KIT.Sonar.RecoverSec, now)
		end
	end

	local function stepScream(slot: MonsterSlot, nowServer: number)
		local scream = KIT.Scream
		local fwd = common.forwardOf(slot)
		common.strikePlayers(slot, slot.Position, scream.RangeStuds, function(_player: Player, char: Model, hrp: BasePart)
			local close = (hrp.Position - slot.Position).Magnitude <= scream.StumbleStuds
			common.trauma(slot, char, {
				Limbs = { "Head" } :: { LimbName },
				Damage = if close then scream.Damage else scream.FarDamage,
				Bleed = 0.0,
				Knockback = if close then 1.0 else 0.3,
				Stumble = close,
				Kind = "Scream",
			})
			if common.canBeHurt(char) then
				char:SetAttribute(ATTR.MonsterSlowUntil, nowServer + scream.SlowSec)
			end
		end, function(hrp: BasePart): boolean
			local delta = hrp.Position - slot.Position
			local flat = Vector3.new(delta.X, 0, delta.Z)
			return (flat.Magnitude < 1.5 or flat.Unit:Dot(fwd) >= scream.ConeDot) and hasLineOfSight(slot, hrp)
		end)
	end

	local function launchGrab(slot: MonsterSlot, kit: KitState, now: number)
		local grab = KIT.Grab
		local hrp = targetRoot(slot)
		local dir, reach = slot.LungeDir, grab.MinRange
		if hrp then
			local delta = hrp.Position - slot.Position
			reach = math.clamp(Vector3.new(delta.X, 0, delta.Z).Magnitude - grab.HoldForwardStuds, 2.0, grab.MaxRange)
		end
		kit.LeapFrom = slot.Position
		kit.LeapTo = common.planLeap(slot, dir, reach)
		common.beginPhase(slot, "LurkerGrab", grab.FlightSec, "Charging", now)
	end

	local function land(slot: MonsterSlot, now: number, nowServer: number)
		local grab = KIT.Grab
		vfx.snapSlotToGround(slot)
		local center = slot.Position + common.forwardOf(slot) * grab.HoldForwardStuds
		common.fireEvent(slot, "AttackImpact", center, "BiteSnap")
		common.strikePlayers(slot, center, grab.HitRadiusStuds, function(player: Player, char: Model, hrp: BasePart)
			common.trauma(slot, char, {
				Limbs = GRAB_LIMBS,
				Damage = grab.Damage,
				Bleed = 1.0,
				Knockback = 0.0,
				Stumble = false,
				Kind = "Charge",
			})
			if slot.Phase == "LurkerHold" or not common.canBeHurt(char) or slot.EvadedPlayersThisAttack[player] then
				return
			end
			if
				common.holdVictim(slot, player, char, hrp, {
					ForwardStuds = grab.HoldForwardStuds,
					MaxSec = grab.HoldSec,
					FirstBiteSec = grab.FirstBiteSec,
					Mode = "Stumble",
					Message = "The Lurker has you. Shoot it to break free.",
				}, now, nowServer)
			then
				common.beginPhase(slot, "LurkerHold", grab.HoldSec, "Pinning", now)
			end
		end)
		if slot.Phase == "LurkerGrab" then
			beginRecover(slot, grab.MissRecoverSec, now)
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

		if phase == "LurkerClaws" then
			stepClaws(slot, kit, dt, now)
			return true, 0.0
		elseif phase == "LurkerSonarWindup" then
			if isDeaf(slot) then
				vfx.broadcastTelegraphCancel(slot)
				beginRecover(slot, KIT.Sonar.RecoverSec, now)
			elseif ended then
				releasePulse(slot, kit, now)
			end
			return true, 0.0
		elseif phase == "LurkerSonar" then
			stepPulse(slot, kit, now)
			if ended then
				finishPulse(slot, kit, now)
			end
			return true, 0.0
		elseif phase == "LurkerScreamWindup" then
			local hrp = targetRoot(slot)
			if hrp and slot.PhaseEndAt - now > KIT.Scream.AimLockSec then
				local delta = hrp.Position - slot.Position
				slot.Yaw = turnToward(slot.Yaw, Vector3.new(delta.X, 0, delta.Z), KIT.Scream.TurnRate, dt)
				slot.LungeDir = common.forwardOf(slot)
			end
			if rt.SacDestroyed or kit.HealthAtScream - rt.Health >= KIT.Scream.BreakDamage then
				vfx.broadcastTelegraphCancel(slot)
				rt.StaggeredUntil = math.max(rt.StaggeredUntil, nowServer + KIT.Scream.BreakStaggerSec)
				beginRecover(slot, 0.3, now)
			elseif ended then
				common.beginPhase(slot, "LurkerScream", KIT.Scream.VoiceSec, "Scream", now)
				common.fireEvent(slot, "LurkerScream", slot.Position, slot.Species.Id)
			end
			return true, 0.0
		elseif phase == "LurkerScream" then
			stepScream(slot, nowServer)
			if ended or rt.SacDestroyed then
				beginRecover(slot, KIT.Scream.RecoverSec, now)
			end
			return true, 0.0
		elseif phase == "LurkerGrabWindup" then
			local hrp = targetRoot(slot)
			if hrp and slot.PhaseEndAt - now > KIT.Grab.AimLockSec then
				local delta = hrp.Position - slot.Position
				slot.Yaw = turnToward(slot.Yaw, Vector3.new(delta.X, 0, delta.Z), KIT.Grab.TurnRate, dt)
				slot.LungeDir = common.forwardOf(slot)
			end
			if rt.Crippled then
				vfx.broadcastTelegraphCancel(slot)
				beginRecover(slot, 0.3, now)
			elseif ended then
				launchGrab(slot, kit, now)
			end
			return true, 0.0
		elseif phase == "LurkerGrab" then
			local frac = math.clamp((now - slot.PhaseStartAt) / KIT.Grab.FlightSec, 0.0, 1.0)
			slot.Position = kit.LeapFrom:Lerp(kit.LeapTo, frac) + Vector3.new(0, math.sin(math.pi * frac) * KIT.Grab.ArcStuds, 0)
			if ended then
				land(slot, now, nowServer)
			end
			return true, 0.0
		elseif phase == "LurkerHold" then
			local grab = KIT.Grab
			local hold = common.getHold(slot)
			if not hold or common.holdIsOver(slot, hold, grab.HoldSec, grab.BreakDamage, grab.BreakStaggerSec, now, nowServer) then
				common.releaseVictim(slot)
				beginRecover(slot, grab.HoldRecoverSec, now)
			elseif now >= hold.NextBiteAt then
				hold.NextBiteAt = now + grab.BiteEverySec
				common.trauma(slot, hold.Character, {
					Limbs = GRAB_LIMBS,
					Damage = grab.BiteDamage,
					Bleed = 0.0,
					Knockback = 0.0,
					Stumble = false,
					Kind = "Melee",
				})
				common.fireEvent(slot, "AttackImpact", rig.HeadPivot.Position, "BiteSnap")
			end
			return true, 0.0
		elseif phase == "LurkerRecover" then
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
		lost = lost,
		chase = chase,
		step = step,
	}
end
