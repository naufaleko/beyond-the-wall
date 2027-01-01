--!strict

-- World-space steps for a four-legged monster that runs and turns at once.
-- A planted paw never moves, it can only be lifted and put down again.

export type Paw = {
	Rest: Vector3,
	Pair: number,
	Planted: boolean,
	Pos: Vector3,
	From: Vector3,
	Elapsed: number,
	Duration: number,
	Lift: number,
}

export type Motion = {
	Root: Vector3,
	Yaw: number,
	Velocity: Vector3,
	YawRate: number,
	Scale: number,
}

local PawPlanter = {}

local SPAN_STUDS = 1.0
local LIFT_STUDS = 0.34
local SWING_MIN_SEC, SWING_MAX_SEC = 0.09, 0.16
local SETTLE_SEC = 0.16

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function PawPlanter.newPaw(rest: Vector3, pair: number, worldPos: Vector3, onGround: boolean): Paw
	local pos = flat(worldPos)
	return {
		Rest = rest,
		Pair = pair,
		Planted = onGround,
		Pos = pos,
		From = pos,
		Elapsed = 0,
		Duration = SWING_MIN_SEC,
		Lift = 0,
	}
end

-- Where the paw belongs under the body, and how fast that spot moves over the ground
local function underBody(paw: Paw, motion: Motion): (Vector3, Vector3)
	local arm = CFrame.Angles(0, motion.Yaw, 0):VectorToWorldSpace(flat(paw.Rest))
	local spin = Vector3.new(arm.Z, 0, -arm.X) * motion.YawRate
	return flat(motion.Root) + arm, flat(motion.Velocity) + spin
end

local function landingSpot(paw: Paw, motion: Motion, remaining: number): Vector3
	local yaw = motion.Yaw + motion.YawRate * remaining
	local arm = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(flat(paw.Rest))
	local spin = Vector3.new(arm.Z, 0, -arm.X) * motion.YawRate
	local travel = flat(motion.Velocity) + spin
	local lead = Vector3.zero
	if travel.Magnitude > 0.1 then
		lead = travel.Unit * math.min(SPAN_STUDS * motion.Scale * 0.8, travel.Magnitude * 0.07)
	end
	return flat(motion.Root) + flat(motion.Velocity) * remaining + arm + lead
end

function PawPlanter.step(paws: { Paw }, motion: Motion, dt: number)
	local span = SPAN_STUDS * motion.Scale
	local swinging = { 0, 0 }
	for _, paw in paws do
		if not paw.Planted then
			swinging[paw.Pair] += 1
		end
	end

	for _, paw in paws do
		if not paw.Planted then
			continue
		end
		local home, travel = underBody(paw, motion)
		local offset = paw.Pos - home
		local speed = travel.Magnitude
		local behind = if speed > 0.5 then -offset:Dot(travel.Unit) else 0
		-- One frame ahead, so the leg is never longer than it can be
		local forced = (offset - travel * dt).Magnitude > span
		local otherPairDown = swinging[3 - paw.Pair] == 0
		local due = behind > span * 0.45 or offset.Magnitude > span * 0.7
		local joins = swinging[paw.Pair] > 0 and behind > span * 0.1
		if forced or (otherPairDown and (due or joins)) then
			paw.Planted = false
			paw.From = paw.Pos
			paw.Elapsed = 0
			paw.Duration = if speed > 1 then math.clamp(span * 1.3 / speed, SWING_MIN_SEC, SWING_MAX_SEC) else SETTLE_SEC
			swinging[paw.Pair] += 1
		end
	end

	for _, paw in paws do
		if paw.Planted then
			paw.Lift = 0
			continue
		end
		paw.Elapsed += dt
		local u = math.clamp(paw.Elapsed / paw.Duration, 0, 1)
		local eased = u * u * (3 - 2 * u)
		paw.Pos = paw.From:Lerp(landingSpot(paw, motion, math.max(0, paw.Duration - paw.Elapsed)), eased)
		paw.Lift = math.sin(u * math.pi) * LIFT_STUDS * motion.Scale
		if u >= 1 then
			paw.Planted = true
			paw.Lift = 0
		end
	end
end

return PawPlanter
