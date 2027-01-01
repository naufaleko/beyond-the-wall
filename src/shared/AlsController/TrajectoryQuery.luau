--!strict
-- Trajectory prediction, cost scoring, and speed scaling for MotionMatcher.
local Clips = require(script.Parent:WaitForChild('Clips'))
local PoseDatabase = require(script.Parent:WaitForChild('PoseDatabase'))
local CLIP_META = PoseDatabase.CLIP_META

local TrajectoryQuery = {}

local function v2DistSq(a, b)
	local dx = a.X - b.X
	local dy = a.Y - b.Y
	return dx * dx + dy * dy
end

local function v3DistSq(a, b)
	local dx = a.X - b.X
	local dy = a.Y - b.Y
	local dz = a.Z - b.Z
	return dx * dx + dy * dy + dz * dz
end

function TrajectoryQuery.computeDesiredSpeedScale(self, clipKey, actualSpeed)
	local meta = CLIP_META[clipKey]
	if not meta or meta.oneShot or meta.refSpeed < 0.5 then
		return 1.0
	end
	local s = math.clamp(actualSpeed / (meta.playRef or meta.refSpeed), 0.70, 1.85)
	return if meta.reverse then -s else s
end

function TrajectoryQuery.query(self, dt, qState)
	PoseDatabase.sampleLivePose(self, dt)

	local now = os.clock()
	local cfg = self.cfg
	local activeTrack = qState.activeTrack
	local activeMeta = CLIP_META[self.activeClip]
	local activeSpec = activeMeta and Clips[activeMeta.sourceKey or self.activeClip]

	local curTimePos = if activeTrack then activeTrack.TimePosition else 0
	if activeSpec and activeSpec.dur > 0 then
		self.activePhase = (curTimePos % activeSpec.dur) / activeSpec.dur
	end

	-- Lock discrete step-turn animation for the full duration of Controller's 90-deg turn state.
	if qState.forceTurnClip then
		if self.activeClip ~= qState.forceTurnClip then
			self.activeClip = qState.forceTurnClip
			self.activePhase = 0
			self.lastTurn = now
			self.lastTransition = now
			return {
				clip = qState.forceTurnClip,
				timePos = 0,
				fade = 0.08,
				cost = 0,
				phase = 0,
				oneShot = true,
			}
		end
		return nil
	end

	-- Refine active bucket with the real measured FK pose while dominant.
	if activeTrack and activeTrack.WeightCurrent >= 0.72 then
		PoseDatabase.recordSample(self, self.activeClip, curTimePos, activeTrack.WeightCurrent)
	end

	local localVel2 = Vector2.new(qState.localVel.X, qState.localVel.Z)
	local desiredVel2 = Vector2.new(qState.desiredLocalVel.X, qState.desiredLocalVel.Z)
	local speed = localVel2.Magnitude
	local desiredSpeed = desiredVel2.Magnitude
	local moving = desiredSpeed > 0.6 or speed > 0.9
	local desiredDir = if desiredSpeed > 0.5 then desiredVel2 / desiredSpeed else Vector2.zero

	local dirFlipped = desiredDir.Magnitude > 0.5
		and self.prevDesiredDir.Magnitude > 0.5
		and desiredDir:Dot(self.prevDesiredDir) < 0.35
	local stateChanged = (qState.crouching ~= self.lastCrouch)
		or (qState.sprinting ~= self.lastSprint)
		or (moving ~= self.wasMoving)
		or dirFlipped
		or (qState.turnDeltaRad ~= 0 and math.abs(qState.turnDeltaRad) >= math.rad(55) and now - self.lastTurn >= 0.42)
		or (qState.forceStopPlant == true and self.activeClip ~= 'StopPlant' and now - self.lastStopPlant >= 0.22)

	local oneShotFinished = activeMeta and activeMeta.oneShot and activeSpec and (curTimePos >= activeSpec.dur - 0.05)
	if activeMeta and activeMeta.decel and desiredSpeed > 1.5 then
		-- Cancel StopPlant immediately if player starts steering again.
		oneShotFinished = true
	end

	local searchInterval = cfg.searchInterval or 0.08
	local shouldSearch = stateChanged or oneShotFinished or (now - self.lastSearch >= searchInterval)

	self.lastCrouch = qState.crouching
	self.lastSprint = qState.sprinting
	self.wasMoving = moving
	if desiredDir.Magnitude > 0.5 then
		self.prevDesiredDir = desiredDir
	elseif not moving then
		self.prevDesiredDir = Vector2.zero
	end

	if not shouldSearch then
		return nil
	end
	self.lastSearch = now

	-- Exponentially predicted future trajectory from current velocity -> desired velocity.
	local rate = cfg.trajAccelRate or 9.0
	local function predictVel(ahead)
		local a = 1 - math.exp(-rate * ahead)
		return localVel2:Lerp(desiredVel2, a)
	end

	local qVel10 = predictVel(0.10)
	local qVel25 = predictVel(0.25)
	local qVel45 = predictVel(0.45)
	local qFace25 = math.clamp(qState.turnDeltaRad * 0.55, -math.rad(90), math.rad(90))
	local qFace45 = math.clamp(qState.turnDeltaRad * 0.90, -math.rad(90), math.rad(90))
	local qCrouch = if qState.crouching then 1 else 0
	local p = self.curPose

	local wTrajVel = cfg.wTrajVel or 1.45
	local wFace = cfg.wFace or 35.0
	local wCrouch = cfg.wCrouch or 120.0
	local wFootPos = cfg.wFootPos or 2.8
	local wFootVel = cfg.wFootVel or 0.08
	local wHandPos = cfg.wHandPos or 0.65
	local stayBias = cfg.stayBias or 26.0

	local stoppingFromFast = (not qState.crouching)
		and ((speed >= 11.5 and desiredSpeed < 1.0) or qState.forceStopPlant == true)
		and (now - self.lastStopPlant >= 0.22)
	local keepSteppingOnBrake = qState.braking == true and speed > 1.8 and desiredSpeed < 1.0
	local allowTurns = (not qState.crouching) and speed < 1.5 and desiredSpeed < 0.8 and (now - self.lastTurn >= 0.42)

	local bestEntry = nil
	local bestCost = math.huge

	for _, f in self.db do
		local meta = f.meta
		-- Keep legs stepping through StopPlant or Walk during braking coast instead of skating in Idle.
		if keepSteppingOnBrake and f.clip == 'Idle' then
			continue
		end
		-- Only enter one-shot transition clips near their beginning unless already playing them.
		if meta.oneShot and f.clip ~= self.activeClip then
			if f.normT > 0.25 then continue end
			if meta.decel and not stoppingFromFast then continue end
			if meta.turnYaw and not allowTurns then continue end
			if meta.turnYaw and math.abs(qState.turnDeltaRad) < math.rad(55) then continue end
			if meta.turnYaw and (meta.turnYaw > 0) ~= (qState.turnDeltaRad > 0) then continue end
		end
		if meta.oneShot and f.clip == self.activeClip and oneShotFinished then
			continue
		end

		local trajCost = wTrajVel * (
			v2DistSq(qVel10, f.vel10) * 0.40
			+ v2DistSq(qVel25, f.vel25) * 0.35
			+ v2DistSq(qVel45, f.vel45) * 0.25
		)
		local faceCost = wFace * ((qFace25 - f.face25) ^ 2 + (qFace45 - f.face45) ^ 2)
		local crouchCost = wCrouch * ((qCrouch - f.crouch) ^ 2)

		-- Weight pose higher once a bucket contains real measured FK frames.
		local poseScale = if f.measured then 1.0 else 0.35
		local poseCost = poseScale * (
			wFootPos * (v3DistSq(p.lFoot, f.lFoot) + v3DistSq(p.rFoot, f.rFoot))
			+ wFootVel * (v3DistSq(p.lFootVel, f.lFootVel) + v3DistSq(p.rFootVel, f.rFootVel))
			+ wHandPos * (v3DistSq(p.lHand, f.lHand) + v3DistSq(p.rHand, f.rHand))
		)

		local cost = trajCost + faceCost + crouchCost + poseCost

		if qState.forceStopPlant and meta.decel then
			cost -= 45.0
		end

		-- Stay bias keeps the active clip flowing naturally unless another clip/phase wins decisively.
		if f.clip == self.activeClip and not oneShotFinished then
			local dtAhead = (f.timePos - curTimePos) % f.dur
			if dtAhead <= 0.16 or (f.dur - dtAhead) <= 0.06 then
				cost -= stayBias
			else
				cost -= stayBias * 0.25
			end
		end

		if cost < bestCost then
			bestCost = cost
			bestEntry = f
		end
	end

	if not bestEntry then
		return nil
	end

	self.activeCost = bestCost
	local sameClip = (bestEntry.clip == self.activeClip)
	if sameClip and not oneShotFinished then
		-- Avoid resetting TimePosition on the same clip if it is already flowing right nearby.
		local diff = math.abs(bestEntry.timePos - curTimePos)
		local wrapDiff = math.min(diff, bestEntry.dur - diff)
		if wrapDiff < 0.26 then
			return nil
		end
	end

	-- Guard against rapid oscillation when state didn't change.
	if not stateChanged and not oneShotFinished and (now - self.lastTransition) < 0.14 then
		return nil
	end

	if bestEntry.meta.decel then
		self.lastStopPlant = now
	elseif bestEntry.meta.turnYaw then
		self.lastTurn = now
	end

	self.activeClip = bestEntry.clip
	self.activePhase = bestEntry.normT
	self.lastTransition = now

	local fade = if stateChanged then (cfg.fastFade or 0.09) else (cfg.transitionFade or 0.14)
	return {
		clip = bestEntry.clip,
		timePos = bestEntry.timePos,
		fade = fade,
		cost = bestCost,
		phase = bestEntry.normT,
		oneShot = bestEntry.meta.oneShot == true,
	}
end

return TrajectoryQuery
