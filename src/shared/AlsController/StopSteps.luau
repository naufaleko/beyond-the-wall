--!strict
-- Braking footsteps: a grounded foot stays where it is, and each foot takes one step to the predicted stop point.
local GaitMath = require(script.Parent:WaitForChild('GaitMath'))
local lerp = GaitMath.lerp
local smoothstep = GaitMath.smoothstep

local StopSteps = {}

-- Low, because one slow frame of braking already removes most of a walk
local MIN_SPEED = 1.0
-- LocomotionStep ends the brake at this speed
local BRAKE_END_SPEED = 0.7
local GROUNDED_LIFT = 0.13
local REACH_AHEAD = 0.95
local REACH_BEHIND = 0.95
-- The idle pose holds the pelvis this far in front of the root
local PELVIS_AHEAD = 0.11
-- Final stance along the travel direction, relative to the pelvis at rest
local BRACE_END = -0.12
local CLOSE_END = 0.12
-- Feet resting further off than this make both legs slant the same way, so they take another step
local SETTLE_DIST = 0.25
local SETTLE_REMAINING = 0.45

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- LocomotionStep lowers the speed once per frame, so at low frame rates the body stops well short of the smooth curve
local function coastDistance(speed, decel, t, dt)
	local keep = math.exp(-decel * dt)
	local frames = math.floor(t / dt + 0.5)
	if speed * keep > BRAKE_END_SPEED then
		frames = math.min(frames, math.floor(math.log(speed / BRAKE_END_SPEED) / (decel * dt)))
	else
		frames = 0
	end
	return speed * dt * keep * (1 - keep ^ frames) / (1 - keep)
end

local function startSwing(foot, duration, goalAlong, height)
	foot.swinging = true
	foot.t = 0
	foot.duration = duration
	foot.goalAlong = goalAlong
	foot.height = height
	foot.startPos = foot.pos
	foot.startLift = foot.lift
	foot.stepped = true
end

local function begin(self, state, rootCF, ltAnimCF, fkByLeg)
	local scale = self.bodyScale
	local dir = flat(state.flatVel).Unit
	local look = flat(rootCF.LookVector)
	look = if look.Magnitude > 1e-3 then look.Unit else dir
	-- Side steps cannot reach as far as forward ones without crossing the legs
	local reachScale = lerp(0.5, 1, math.abs(look:Dot(dir)))
	local plan = { dir = dir, reachScale = reachScale, feet = {}, time = 0 }

	local lead, leadScore = nil, -math.huge
	for _, leg in { self.legs.Left, self.legs.Right } do
		local fk = fkByLeg[leg]
		if not fk then
			return nil
		end
		local drawn = if leg.drawnFootLocal then rootCF * leg.drawnFootLocal else fk.animFootCF
		local foot = {
			pos = flat(drawn.Position),
			lift = fk.animLift,
			swinging = false,
			stepped = false,
			rot = drawn.Rotation,
			startRot = drawn.Rotation,
			yawFwd = look,
			blend = 0,
		}
		plan.feet[leg] = foot
		local along = (foot.pos - flat(ltAnimCF.Position)):Dot(dir)
		-- The foot already in the air lands first; in mid flight it is the one further ahead
		local score = along + (if fk.animLift > GROUNDED_LIFT * scale then 10 else 0)
		if score > leadScore then
			lead, leadScore = leg, score
		end
	end
	plan.lead = lead
	return plan
end

function StopSteps.cancel(self)
	local plan = self.stopPlan
	if not plan then
		return
	end
	self.stopPlan = nil
	for leg, foot in plan.feet do
		-- RetargetSolver fades this out so the foot glides back into the next clip
		leg.stopRelease = { pos = foot.pos, lift = foot.lift }
	end
end

-- Returns the plan while it owns the feet, nil otherwise.
function StopSteps.update(self, dt, state, rootCF, ltAnimCF, fkByLeg)
	local speed = flat(state.flatVel).Magnitude
	local blocked = state.airborne or state.crouching or state.prone or state.turning or state.combatStance
		or state.moveDir.Magnitude > 0.1 or (state.weaponOverride or 0) >= 0.08

	if blocked then
		StopSteps.cancel(self)
		return nil
	end
	if not self.stopPlan then
		-- Only the first braking frame may start a plan, or a cancelled stop would restart halfway
		if state.braking and not self.stopWasBraking and speed >= MIN_SPEED then
			self.stopPlan = begin(self, state, rootCF, ltAnimCF, fkByLeg)
		end
	end
	self.stopWasBraking = state.braking
	local plan = self.stopPlan
	if not plan then
		return nil
	end

	local scale = self.bodyScale
	local decel = math.max(state.brakeDecel or 8, 1)
	local coast = if state.braking then speed else 0
	local remaining = coastDistance(coast, decel, 10, dt)
	local dir = plan.dir
	local right = flat(rootCF.RightVector).Unit
	local hips = flat(rootCF.Position) + flat(rootCF.LookVector).Unit * (PELVIS_AHEAD * scale)
	plan.time += dt
	-- The pose is solved before physics moves the body this frame, so a grounded foot must be aimed back by that travel
	local actual = self.hrp.AssemblyLinearVelocity:Dot(dir)
	plan.frameShift = dir * (-math.clamp(actual, 0, math.max(speed, 0)) * dt)

	local lead = plan.lead
	local leadFoot = plan.feet[lead]
	local anySwing = false
	for _, foot in plan.feet do
		anySwing = anySwing or foot.swinging
	end

	local function restOf(leg)
		return hips + right * (leg.sign * math.abs(leg.hipAtt.Position.X) * 1.2)
	end
	local function finalError(leg, foot)
		return (foot.pos - restOf(leg) - dir * remaining).Magnitude
	end
	-- One foot at a time, the worse one first
	local settleLeg, settleError = nil, SETTLE_DIST * scale
	if not anySwing and remaining < SETTLE_REMAINING * scale then
		for leg, foot in plan.feet do
			local err = finalError(leg, foot)
			if err > settleError then
				settleLeg, settleError = leg, err
			end
		end
	end

	for leg, foot in plan.feet do
		local rest = restOf(leg)
		local along = (foot.pos - rest):Dot(dir)
		if not foot.swinging then
			local grounded = foot.lift <= GROUNDED_LIFT * scale
			if leg == settleLeg then
				startSwing(foot, 0.26, 0, 0.2)
			elseif not foot.stepped then
				local behind = along < -REACH_BEHIND * scale * plan.reachScale
				if leg == lead then
					-- A grounded lead foot keeps carrying the body until it would trail too far
					if not grounded or along < 0.15 * scale then
						local quick = math.clamp((coast - 8) / 12, 0, 1)
						local late = math.clamp(-along / scale, 0, 1)
						startSwing(foot, lerp(0.24, 0.15, quick) + 0.04 * late, BRACE_END, 0.16)
					end
				elseif not grounded or behind or (leadFoot.stepped and not leadFoot.swinging and finalError(leg, foot) > SETTLE_DIST * scale) then
					startSwing(foot, 0.25, CLOSE_END, 0.24)
				end
			end
		end

		if foot.swinging then
			foot.t = math.min(1, foot.t + dt / foot.duration)
			local timeLeft = foot.duration * (1 - foot.t)
			-- Aim for the final stance, but never further ahead than the leg reaches at touchdown
			local goal = math.min(
				remaining + foot.goalAlong * scale * plan.reachScale,
				coastDistance(coast, decel, timeLeft, dt) + REACH_AHEAD * scale * plan.reachScale
			)
			local target = rest + dir * goal
			local h = smoothstep(foot.t)
			foot.pos = foot.startPos:Lerp(target, h)
			foot.lift = foot.startLift * (1 - h) + foot.height * scale * math.sin(math.pi * foot.t)
			foot.yawFwd = flat(rootCF.LookVector).Unit
			foot.blend = h
			if foot.t >= 1 then
				foot.swinging = false
				foot.lift = 0
				foot.landed = true
			end
		else
			foot.lift *= math.exp(-20 * dt)
			foot.blend = lerp(foot.blend, 1, 1 - math.exp(-14 * dt))
		end
	end

	-- Hand over once the body is still and no foot has a step left to take
	if state.idle and not state.braking then
		local done = true
		for leg, foot in plan.feet do
			if foot.swinging or foot.blend < 0.98 or finalError(leg, foot) > SETTLE_DIST * scale then
				done = false
			end
		end
		if done or plan.time > 2 then
			self.stopPlan = nil
			for leg, foot in plan.feet do
				leg.idleLocked = true
				leg.idleLockXZ = foot.pos
				leg.idleLockYaw = math.atan2(-rootCF.LookVector.X, -rootCF.LookVector.Z)
				leg.idleFootFwd = foot.yawFwd
				leg.idlePlantAlpha = 1
			end
			return nil
		end
	end
	return plan
end

return StopSteps
