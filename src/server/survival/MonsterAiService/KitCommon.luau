--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local MonsterConfig = require(Shared:WaitForChild("survival"):WaitForChild("MonsterConfig"))

local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local ZoneService = require(script.Parent.Parent:WaitForChild("ZoneService"))

local Types = require(script.Parent.Types)
local WorldHelpers = require(script.Parent.WorldHelpers)

type LimbName = Types.LimbName
type MonsterSlot = Types.MonsterSlot
type ServiceState = Types.ServiceState

export type ChaseContext = {
	TargetHrp: BasePart,
	DirXZ: Vector3,
	Dist: number,
	HasDirectSight: boolean,
	Dt: number,
	NowClock: number,
	NowServer: number,
}

export type Hold = {
	Victim: Player,
	Character: Model,
	Attachments: { Attachment },
	Align: AlignPosition,
	Spin: AngularVelocity?,
	Mode: "Stumble" | "FullRagdoll",
	StartedAt: number,
	NextBiteAt: number,
	HealthAtGrab: number,
}

export type HoldOptions = {
	ForwardStuds: number,
	MaxSec: number,
	FirstBiteSec: number,
	Mode: "Stumble" | "FullRagdoll",
	Message: string,
	-- Radians per second the victim is turned around the monster's long axis
	RollSpeed: number?,
}

export type AcidHazard = {
	Position: Vector3,
	ExpiresAt: number,
	NextTickAt: number,
	TickSec: number,
	RadiusStuds: number,
	DamageScale: number,
	Species: Types.MonsterSpeciesDef,
	AllowShelter: boolean,
}

export type TraumaOptions = {
	Limbs: { LimbName },
	Damage: number,
	Bleed: number,
	Knockback: number,
	Stumble: boolean,
	Kind: string,
}

local ATTR = WorldHelpers.ATTR
local HELD_ATTR = "MonsterHeld"
local STAND_UP_SEC = 0.35
local TOSS_PUSH_SEC = 0.16
local TOSS_FORCE_PER_MASS = 1600.0
local HAZARD_STEP_SEC = 0.1
local LEG_LIMBS: { LimbName } = { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg" }

local function create(state: ServiceState, wh: any, vfx: any, moveSlotAlong: any, turnToward: any)
	local holds: { [MonsterSlot]: Hold } = {}
	local hazards: { AcidHazard } = {}
	local hazardClock = 0.0

	local function forwardOf(slot: MonsterSlot): Vector3
		return Vector3.new(-math.sin(slot.Yaw), 0, -math.cos(slot.Yaw))
	end

	local function isDevSlot(slot: MonsterSlot): boolean
		return string.sub(slot.SlotId, 1, 4) == "Dev_"
	end

	local function isFrenzied(slot: MonsterSlot, now: number): boolean
		return now < (slot.FrenzyUntil or 0.0)
	end

	local function beginPhase(slot: MonsterSlot, phase: Types.AiPhase, duration: number, telegraph: string, now: number)
		slot.Phase = phase
		slot.PhaseStartAt = now
		slot.PhaseDuration = duration
		slot.PhaseEndAt = now + duration
		slot.CurrentMoveSpeed = 0.0
		vfx.setActionPose(slot, "None")
		vfx.setTelegraphAttribute(slot, telegraph)
	end

	local function beginWindup(slot: MonsterSlot, phase: Types.AiPhase, windup: number, telegraph: string, dir: Vector3, now: number)
		beginPhase(slot, phase, windup, telegraph, now)
		slot.AimLocked = true
		slot.LungeDir = dir
		slot.Yaw = math.atan2(-dir.X, -dir.Z)
		table.clear(slot.HitPlayersThisAttack)
		table.clear(slot.EvadedPlayersThisAttack)
	end

	local function warnPlayers(slot: MonsterSlot, kind: string, windup: number, range: number, width: number, nowServer: number, ring: boolean?)
		local bundle = state.RemotesRef
		local rig = slot.Rig
		if not bundle or not rig then
			return
		end
		bundle.MonsterEvent:FireAllClients("Telegraph", rig.Model, slot.Position, kind, windup, {
			TargetUserId = if slot.TargetPlayer then slot.TargetPlayer.UserId else 0,
			Direction = slot.LungeDir,
			TargetPos = slot.Position + slot.LungeDir * range,
			Duration = windup,
			DodgeFlashSec = MonsterConfig.DodgeFlashWindowSec,
			Range = range,
			Width = width,
			IsGroundSlam = ring == true,
			ServerStartAt = nowServer,
			Locked = true,
		})
	end

	local function fireEvent(slot: MonsterSlot, kind: string, position: Vector3, detail: string)
		local bundle = state.RemotesRef
		local rig = slot.Rig
		if bundle and rig then
			bundle.MonsterEvent:FireAllClients(kind, rig.Model, position, detail)
		end
	end

	local function canBeHurt(char: Model): boolean
		return not ZoneService.IsInSafeShelter(char) and not LimbHealthService.IsCreative(char)
	end

	-- Calls onHit once per attack for each player inside the circle. A player that accept turns down can still be hit later
	local function strikePlayers(
		slot: MonsterSlot,
		center: Vector3,
		radius: number,
		onHit: (Player, Model, BasePart) -> (),
		accept: ((BasePart) -> boolean)?
	)
		for _, player in Players:GetPlayers() do
			if slot.HitPlayersThisAttack[player] then
				continue
			end
			local ok, hrp = wh.isValidPlayerTarget(player, isDevSlot(slot))
			local char = player.Character
			if not ok or not hrp or not char then
				continue
			end
			local delta = hrp.Position - center
			if Vector3.new(delta.X, 0, delta.Z).Magnitude <= radius and math.abs(delta.Y) <= 6.0 and (not accept or accept(hrp)) then
				slot.HitPlayersThisAttack[player] = true
				onHit(player, char, hrp)
			end
		end
	end

	-- Damage scales the species melee numbers, Bleed is 0 for follow-up hits because wounds stack
	local function trauma(slot: MonsterSlot, char: Model, options: TraumaOptions)
		local species = slot.Species
		vfx.applyPlayerTrauma(
			char,
			slot.Position,
			options.Limbs,
			species.MeleeDamage * options.Damage,
			species.MeleeLimbDamage * options.Damage,
			species.MeleeBleedRate * options.Bleed,
			species.MeleeKnockbackMassMult * options.Knockback,
			options.Stumble,
			options.Kind,
			slot.EvadedPlayersThisAttack
		)
	end

	local function isHeld(char: Model): boolean
		return char:GetAttribute(HELD_ATTR) == true
	end

	local function getHold(slot: MonsterSlot): Hold?
		return holds[slot]
	end

	local function standUpLater(char: Model, mode: string, delaySec: number)
		task.delay(delaySec, function()
			if not char:IsDescendantOf(Workspace) or char:GetAttribute("ActiveRagdollMode") ~= mode then
				return
			end
			if
				char:GetAttribute(LimbConfig.IsDeadAttribute) == true
				or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
				or LimbHealthService.IsDowned(char)
			then
				return
			end
			RagdollRigSetup.SetCharacterMode(char, "ActiveWalk")
		end)
	end

	-- Throws a player through the air. The constraint works on the owner's client, an impulse from here would not
	local function tossVictim(char: Model, hrp: BasePart, velocity: Vector3, downSec: number)
		if isHeld(char) or LimbHealthService.IsDowned(char) then
			return
		end
		RagdollRigSetup.SetCharacterMode(char, "FullRagdoll")
		local grip = Instance.new("Attachment")
		grip.Name = "MonsterTossGrip"
		grip.Parent = hrp
		local push = Instance.new("LinearVelocity")
		push.Name = "MonsterTossPush"
		push.Attachment0 = grip
		push.RelativeTo = Enum.ActuatorRelativeTo.World
		push.VectorVelocity = velocity
		push.ForceLimitsEnabled = true
		push.MaxForce = hrp.AssemblyMass * TOSS_FORCE_PER_MASS
		push.Parent = hrp
		Debris:AddItem(push, TOSS_PUSH_SEC)
		Debris:AddItem(grip, TOSS_PUSH_SEC)
		standUpLater(char, "FullRagdoll", downSec)
	end

	local function releaseVictim(slot: MonsterSlot)
		local hold = holds[slot]
		if not hold then
			return
		end
		holds[slot] = nil
		hold.Align:Destroy()
		if hold.Spin then
			hold.Spin:Destroy()
		end
		for _, attachment in hold.Attachments do
			attachment:Destroy()
		end
		local char = hold.Character
		char:SetAttribute(HELD_ATTR, nil)
		standUpLater(char, hold.Mode, STAND_UP_SEC)
	end

	local function holdVictim(
		slot: MonsterSlot,
		victim: Player,
		char: Model,
		hrp: BasePart,
		options: HoldOptions,
		now: number,
		nowServer: number
	): boolean
		local rig = slot.Rig
		local rt = slot.Runtime
		if not rig or not rt or holds[slot] or isHeld(char) or LimbHealthService.IsDowned(char) then
			return false
		end
		local mouth = Instance.new("Attachment")
		mouth.Name = "MonsterHoldPoint"
		mouth.Position = Vector3.new(0, 0, -options.ForwardStuds)
		mouth.Parent = rig.Root
		local collar = Instance.new("Attachment")
		collar.Name = "MonsterHoldGrip"
		collar.Parent = hrp

		local align = Instance.new("AlignPosition")
		align.Name = "MonsterHoldPull"
		align.Attachment0 = collar
		align.Attachment1 = mouth
		align.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		align.ForceRelativeTo = Enum.ActuatorRelativeTo.World
		-- No vertical pull, gravity keeps the victim on the ground
		local pull = hrp.AssemblyMass * 320.0
		align.MaxAxesForce = Vector3.new(pull, 0.0, pull)
		align.MaxVelocity = 16.0
		align.Responsiveness = 22.0
		align.ReactionForceEnabled = false
		align.Parent = hrp

		local spin: AngularVelocity? = nil
		if options.RollSpeed then
			local created = Instance.new("AngularVelocity")
			created.Name = "MonsterHoldSpin"
			created.Attachment0 = collar
			created.RelativeTo = Enum.ActuatorRelativeTo.World
			created.AngularVelocity = -forwardOf(slot) * options.RollSpeed
			created.MaxTorque = hrp.AssemblyMass * 700.0
			created.Parent = hrp
			spin = created
		end

		char:SetAttribute(HELD_ATTR, true)
		if options.Mode == "Stumble" then
			char:SetAttribute(ATTR.PainStumbleUntil, nowServer + options.MaxSec)
		end
		RagdollRigSetup.SetCharacterMode(char, options.Mode)
		local hold: Hold = {
			Victim = victim,
			Character = char,
			Attachments = { mouth, collar },
			Align = align,
			Spin = spin,
			Mode = options.Mode,
			StartedAt = now,
			NextBiteAt = now + options.FirstBiteSec,
			HealthAtGrab = rt.Health,
		}
		holds[slot] = hold
		-- Covers a slot that is removed mid hold and never stepped again
		task.delay(options.MaxSec + 1.0, function()
			if holds[slot] == hold then
				releaseVictim(slot)
			end
		end)
		local bundle = state.RemotesRef
		if bundle then
			bundle.SurvivalToast:FireClient(victim, "Combat", options.Message)
		end
		return true
	end

	-- Runs before every early return in stepSlot, so no interruption can leave a player attached
	local function maintainHold(slot: MonsterSlot, holdPhase: Types.AiPhase, now: number)
		if not holds[slot] then
			return
		end
		local rt = slot.Runtime
		if slot.Phase ~= holdPhase or not slot.Rig or not rt or not rt.Alive or now < slot.FallRagdollUntil then
			releaseVictim(slot)
		end
	end

	-- Returns true when the hold has to end: time is up, the victim is gone or enough damage was dealt
	local function holdIsOver(slot: MonsterSlot, hold: Hold, maxSec: number, breakDamage: number, breakStaggerSec: number, now: number, nowServer: number): boolean
		local rt = slot.Runtime
		if not rt then
			return true
		end
		if hold.HealthAtGrab - rt.Health >= breakDamage then
			rt.StaggeredUntil = math.max(rt.StaggeredUntil, nowServer + breakStaggerSec)
			return true
		end
		return not wh.isValidPlayerTarget(hold.Victim, isDevSlot(slot))
			or hold.Victim.Character ~= hold.Character
			or not canBeHurt(hold.Character)
			or now - hold.StartedAt >= maxSec
	end

	local function addHazard(hazard: AcidHazard)
		table.insert(hazards, hazard)
	end

	-- Every kit that leaves pools calls this, the clock keeps it at one pass per step
	local function stepHazards(now: number)
		if now - hazardClock < HAZARD_STEP_SEC then
			return
		end
		hazardClock = now
		for index = #hazards, 1, -1 do
			local hazard = hazards[index]
			if now >= hazard.ExpiresAt then
				table.remove(hazards, index)
				continue
			end
			if now < hazard.NextTickAt then
				continue
			end
			for _, player in Players:GetPlayers() do
				local ok, hrp = wh.isValidPlayerTarget(player, hazard.AllowShelter)
				local char = player.Character
				if not ok or not hrp or not char then
					continue
				end
				local delta = hrp.Position - hazard.Position
				if Vector3.new(delta.X, 0, delta.Z).Magnitude <= hazard.RadiusStuds and math.abs(delta.Y) <= 5.0 then
					hazard.NextTickAt = now + hazard.TickSec
					vfx.applyPlayerTrauma(
						char,
						hazard.Position,
						LEG_LIMBS,
						hazard.Species.SpitDamage * hazard.DamageScale,
						hazard.Species.SpitLimbDamage * hazard.DamageScale,
						hazard.Species.SpitBleedRate * hazard.DamageScale,
						0.0,
						false,
						"Spit",
						nil
					)
				end
			end
		end
	end

	-- Sideways walk around the prey. Returns the speed ratio, or nil when something is in the way
	local function circle(slot: MonsterSlot, ctx: ChaseContext, sign: number, radius: number, speed: number): number?
		local tangent = Vector3.new(-ctx.DirXZ.Z, 0, ctx.DirXZ.X) * sign
		-- Leans outward harder than inward, otherwise it stays glued to the player after a bite
		local inward = math.clamp((ctx.Dist - radius) * 0.35, -2.2, 0.9)
		local travel = (tangent + ctx.DirXZ * inward).Unit
		slot.Yaw = turnToward(slot.Yaw, travel, 6.5, ctx.Dt)
		slot.CurrentMoveSpeed += math.clamp(speed - slot.CurrentMoveSpeed, -24.0 * ctx.Dt, 24.0 * ctx.Dt)
		local aligned = math.max(0.0, forwardOf(slot):Dot(travel))
		if aligned < 0.4 then
			vfx.setActionPose(slot, "None")
			return 0.0
		end
		if not moveSlotAlong(slot, forwardOf(slot), slot.CurrentMoveSpeed * aligned, ctx.Dt) then
			slot.CurrentMoveSpeed = 0.0
			return nil
		end
		vfx.setActionPose(slot, if sign > 0 then "ProwlL" else "ProwlR")
		return slot.CurrentMoveSpeed * aligned / slot.Species.MoveSpeed
	end

	-- Turns to dir and walks the path first, so an arc never ends behind a wall. It passes
	-- other monsters, or one standing at the player would push the landing aside.
	local function planLeap(slot: MonsterSlot, dir: Vector3, reach: number): Vector3
		local start, yaw = slot.Position, slot.Yaw
		slot.Yaw = math.atan2(-dir.X, -dir.Z)
		local steps = math.ceil(reach / 1.5)
		for _ = 1, steps do
			if not moveSlotAlong(slot, dir, reach / steps, 1.0, true) then
				break
			end
		end
		local goal = slot.Position
		slot.Position = start
		if (goal - start).Magnitude < 1.0 then
			slot.Yaw = yaw
		end
		return goal
	end

	-- How squarely the player looks at the monster, 1 is straight at it
	local function facesMonster(hrp: BasePart, dirToPlayer: Vector3): number
		local look = hrp.CFrame.LookVector
		return Vector3.new(look.X, 0, look.Z):Dot(-dirToPlayer)
	end

	return {
		forwardOf = forwardOf,
		isDevSlot = isDevSlot,
		isFrenzied = isFrenzied,
		beginPhase = beginPhase,
		beginWindup = beginWindup,
		warnPlayers = warnPlayers,
		fireEvent = fireEvent,
		canBeHurt = canBeHurt,
		strikePlayers = strikePlayers,
		trauma = trauma,
		isHeld = isHeld,
		getHold = getHold,
		holdVictim = holdVictim,
		tossVictim = tossVictim,
		releaseVictim = releaseVictim,
		maintainHold = maintainHold,
		holdIsOver = holdIsOver,
		addHazard = addHazard,
		stepHazards = stepHazards,
		circle = circle,
		planLeap = planLeap,
		facesMonster = facesMonster,
	}
end

export type KitCommon = typeof(create({} :: any, nil :: any, nil :: any, nil :: any, nil :: any))

return create
