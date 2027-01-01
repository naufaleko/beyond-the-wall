--!strict
-- Cause-driven stumble tuning: pain and fatigue shape the reaction instead of random sway

export type Profile = {
	Stiffness: number,
	RollDamping: number,
	PitchDamping: number,
	SwayForce: number,
	ArmGain: number,
	HunchRad: number,
	HeadDroopRad: number,
	BreathRad: number,
	BreathHz: number,
	BuckleInterval: number,
	BuckleKick: number,
	SpeedScale: number,
}

-- World-space XZ state of a body falling over its own feet (linear inverted pendulum)
export type BalanceState = {
	Offset: Vector3,
	Velocity: Vector3,
	StepVelocity: Vector3,
	Capture: Vector3,
	IsStepping: boolean,
	ReactElapsed: number,
	StepElapsed: number,
	LostElapsed: number,
	IsLost: boolean,
}

export type BalanceInput = {
	Force: Vector3,
	LegCapacity: number,
	Fatigue: number,
	WallNormal: Vector3?,
}

local StumbleBalance = {}

local SUBSTEP = 1.0 / 60.0
-- Clamping harder than this would slow the fall down on low frame rates
local MAX_FRAME_DT = 0.15
-- sqrt(gravity / centre-of-mass height): how fast a standing body topples
local TOPPLE_RATE = 3.2
local COM_HEIGHT_STUDS = 2.9
local ANKLE_RADIUS = 0.40
local ANKLE_GAIN = 1.6
local STEP_TRIGGER = 0.50
local STEP_SETTLE = 0.18
local STEP_SETTLE_SPEED = 0.9
local STEP_MIN_TIME = 0.30
local REACTION_TIME = 0.07
local STEP_GAIN = 5.6
local STEP_RESPONSE = 14.0
local MAX_STEP_SPEED = 10.5
local MAX_PUSH_SPEED = 11.0
local MAX_OFFSET = 1.9
local LOST_TIME = 0.50

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- pain and fatigue are 0..1
function StumbleBalance.GetProfile(pain: number, fatigue: number): Profile
	local p = math.clamp(pain, 0.0, 1.0)
	local f = math.clamp(fatigue, 0.0, 1.0)
	local worst = math.max(p, f)
	return {
		-- Pain tenses the body (fast, jerky); fatigue drains it (slow, heavy)
		Stiffness = math.clamp(26.0 + 8.0 * p - 12.0 * f, 12.0, 36.0),
		RollDamping = lerp(5.6, 4.8, worst),
		PitchDamping = lerp(6.2, 5.4, worst),
		SwayForce = 2.6 + 2.4 * worst,
		ArmGain = math.clamp(0.8 + 0.3 * p - 0.55 * f, 0.25, 1.1),
		HunchRad = 0.16 * p + 0.22 * f,
		HeadDroopRad = 0.08 * p + 0.28 * f,
		BreathRad = 0.015 + 0.055 * f,
		BreathHz = 0.35 + 0.45 * f,
		BuckleInterval = lerp(2.4, 0.8, worst),
		BuckleKick = 0.5 + 1.1 * worst,
		SpeedScale = math.clamp(1.0 - 0.25 * p - 0.45 * f, 0.4, 1.0),
	}
end

-- Semi-implicit Euler, substepped so low frame rates neither explode nor play in slow motion
function StumbleBalance.Spring(
	pos: number,
	vel: number,
	target: number,
	stiffness: number,
	damping: number,
	dt: number
): (number, number)
	local remaining = math.min(dt, MAX_FRAME_DT)
	while remaining > 1e-4 do
		local h = math.min(remaining, SUBSTEP)
		vel = math.clamp(vel + ((target - pos) * stiffness - vel * damping) * h, -4.5, 4.5)
		pos = math.clamp(pos + vel * h, -0.75, 0.75)
		remaining -= h
	end
	return pos, vel
end

local function clampMagnitude(v: Vector3, limit: number): Vector3
	local mag = v.Magnitude
	return if mag > limit and mag > 1e-4 then v * (limit / mag) else v
end

local function flatten(v: Vector3): Vector3
	return Vector3.new(v.X, 0.0, v.Z)
end

function StumbleBalance.NewState(): BalanceState
	return {
		Offset = Vector3.zero,
		Velocity = Vector3.zero,
		StepVelocity = Vector3.zero,
		Capture = Vector3.zero,
		IsStepping = false,
		ReactElapsed = 0.0,
		StepElapsed = 0.0,
		LostElapsed = 0.0,
		IsLost = false,
	}
end

function StumbleBalance.Push(state: BalanceState, worldVelocity: Vector3)
	state.Velocity = clampMagnitude(state.Velocity + flatten(worldVelocity), MAX_PUSH_SPEED)
end

local function integrateBalance(state: BalanceState, h: number, input: BalanceInput)
	local capacity = math.clamp(input.LegCapacity, 0.2, 1.0)
	local capture = state.Offset + state.Velocity / TOPPLE_RATE
	local dist = capture.Magnitude

	-- Ankles hold small errors; past the foot edge only a step can stop the fall
	local anklePush = clampMagnitude(capture * ANKLE_GAIN, ANKLE_RADIUS * capacity)
	local accel = (state.Offset - anklePush) * (TOPPLE_RATE * TOPPLE_RATE) + flatten(input.Force)
	state.Velocity = clampMagnitude(state.Velocity + accel * h, MAX_PUSH_SPEED)

	if state.IsStepping then
		state.StepElapsed += h
		if state.StepElapsed >= STEP_MIN_TIME and dist < STEP_SETTLE and state.Velocity.Magnitude < STEP_SETTLE_SPEED then
			state.IsStepping = false
			state.ReactElapsed = 0.0
		end
	elseif dist > STEP_TRIGGER then
		state.ReactElapsed += h
		if state.ReactElapsed >= REACTION_TIME then
			state.IsStepping = true
			state.StepElapsed = 0.0
		end
	else
		state.ReactElapsed = 0.0
	end

	local maxStep = MAX_STEP_SPEED * capacity * (1.0 - 0.3 * math.clamp(input.Fatigue, 0.0, 1.0))
	local wantStep = if state.IsStepping then clampMagnitude(capture * STEP_GAIN, maxStep) else Vector3.zero

	local wallNormal = input.WallNormal
	if wallNormal then
		-- A braced arm takes the load, so the body stops falling into the wall and the legs stop chasing it
		local intoWall = -state.Velocity:Dot(wallNormal)
		if intoWall > 0.0 then
			state.Velocity += wallNormal * (intoWall * (1.0 - math.exp(-9.0 * h)))
		end
		wantStep += wallNormal * math.max(0.0, -wantStep:Dot(wallNormal))
	end

	state.StepVelocity += (wantStep - state.StepVelocity) * (1.0 - math.exp(-STEP_RESPONSE * h))
	state.Offset = clampMagnitude(state.Offset + (state.Velocity - state.StepVelocity) * h, MAX_OFFSET)

	-- Beyond this distance the legs are too slow to ever get back under the body
	if dist > maxStep / TOPPLE_RATE then
		state.LostElapsed += h
	else
		state.LostElapsed = math.max(0.0, state.LostElapsed - h * 2.0)
	end
	state.IsLost = state.LostElapsed >= LOST_TIME
	state.Capture = state.Offset + state.Velocity / TOPPLE_RATE
end

function StumbleBalance.StepBalance(state: BalanceState, dt: number, input: BalanceInput)
	local remaining = math.min(dt, MAX_FRAME_DT)
	while remaining > 1e-4 do
		local h = math.min(remaining, SUBSTEP)
		integrateBalance(state, h, input)
		remaining -= h
	end
end

-- Bleeds off a fall that another system (shield, finisher, recovery grace) refuses to turn into a ragdoll
function StumbleBalance.Rescue(state: BalanceState, dt: number)
	state.Velocity *= math.exp(-6.0 * dt)
	state.Offset *= math.exp(-3.0 * dt)
end

-- Returns roll and pitch of the falling body in root space (positive pitch leans back)
function StumbleBalance.GetLean(state: BalanceState, rootCFrame: CFrame): (number, number)
	local localOffset = rootCFrame:VectorToObjectSpace(state.Offset)
	return -math.atan2(localOffset.X, COM_HEIGHT_STUDS), math.atan2(localOffset.Z, COM_HEIGHT_STUDS)
end

function StumbleBalance.GetDanger(state: BalanceState): number
	return math.clamp((state.Capture.Magnitude - 0.35) / 1.5, 0.0, 1.0)
end

-- localPush is the push direction in root space; returns roll and pitch velocity kicks
function StumbleBalance.HitKick(localPush: Vector3, strength: number): (number, number)
	local flat = Vector3.new(localPush.X, 0.0, localPush.Z)
	if flat.Magnitude < 0.01 then
		return 0.0, 0.0
	end
	local dir = flat.Unit
	return -dir.X * strength, dir.Z * strength
end

return StumbleBalance
