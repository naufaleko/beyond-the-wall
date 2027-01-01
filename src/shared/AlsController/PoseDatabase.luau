--!strict
-- Clip metadata, FK chain binding, database seeding, and live pose recording for MotionMatcher.
local Clips = require(script.Parent:WaitForChild('Clips'))

local PoseDatabase = {}

-- Local R15 axes: -Z forward, +Z back, -X left, +X right.
local CLIP_META = {
	Idle          = { dir = Vector2.new(0, 0),  refSpeed = 0.0,  crouch = 0, oneShot = false },
	-- playRef is the speed the clip's stride covers at rate 1, lower than the speed it is picked at
	Walk_Fwd      = { dir = Vector2.new(0, -1), refSpeed = 9.5,  playRef = 6.0, crouch = 0, oneShot = false },
	Walk_Bwd      = { dir = Vector2.new(0, 1),  refSpeed = 8.2,  playRef = 6.0, crouch = 0, oneShot = false, reverse = true, sourceKey = 'Walk_Fwd' },
	Run_Fwd       = { dir = Vector2.new(0, -1), refSpeed = 15.5, crouch = 0, oneShot = false },
	Sprint_Fwd    = { dir = Vector2.new(0, -1), refSpeed = 22.0, crouch = 0, oneShot = false },
	Run_Bwd       = { dir = Vector2.new(0, 1),  refSpeed = 16.5, crouch = 0, oneShot = false },
	Strafe_L      = { dir = Vector2.new(-1, 0), refSpeed = 10.5, playRef = 5.5, crouch = 0, oneShot = false },
	Strafe_R      = { dir = Vector2.new(1, 0),  refSpeed = 10.5, playRef = 5.5, crouch = 0, oneShot = false },
	Crouch_Idle   = { dir = Vector2.new(0, 0),  refSpeed = 0.0,  crouch = 1, oneShot = false },
	Crouch_Walk_F = { dir = Vector2.new(0, -1), refSpeed = 7.5,  crouch = 1, oneShot = false },
	Crouch_Walk_B = { dir = Vector2.new(0, 1),  refSpeed = 7.5,  crouch = 1, oneShot = false },
	Crouch_Walk_L = { dir = Vector2.new(-1, 0), refSpeed = 7.5,  crouch = 1, oneShot = false },
	Crouch_Walk_R = { dir = Vector2.new(1, 0),  refSpeed = 7.5,  crouch = 1, oneShot = false },
	StopPlant     = { dir = Vector2.new(0, -1), refSpeed = 14.0, crouch = 0, oneShot = true, decel = true },
	Turn_L90      = { dir = Vector2.new(0, 0),  refSpeed = 0.0,  crouch = 0, oneShot = true, turnYaw = math.rad(90) },
	Turn_R90      = { dir = Vector2.new(0, 0),  refSpeed = 0.0,  crouch = 0, oneShot = true, turnYaw = -math.rad(90) },
}

local DATABASE_KEYS = {
	'Idle', 'Walk_Fwd', 'Walk_Bwd', 'Run_Fwd', 'Sprint_Fwd', 'Run_Bwd', 'Strafe_L', 'Strafe_R',
	'Crouch_Idle', 'Crouch_Walk_F', 'Crouch_Walk_B', 'Crouch_Walk_L', 'Crouch_Walk_R',
	'StopPlant', 'Turn_L90', 'Turn_R90',
}

PoseDatabase.CLIP_META = CLIP_META
PoseDatabase.DATABASE_KEYS = DATABASE_KEYS

local function acStep(parentCF, ac)
	if not (ac and ac.Attachment0 and ac.Attachment1) then
		return parentCF
	end
	return parentCF * ac.Attachment0.CFrame * ac.Transform * ac.Attachment1.CFrame:Inverse()
end

function PoseDatabase.bindChains(self)
	if self.chainsReady then return end
	local lt = self.character:FindFirstChild('LowerTorso')
	local ut = self.character:FindFirstChild('UpperTorso')
	if not (lt and ut) then return end

	local rootAC = lt:FindFirstChild('Root')
	local waistAC = ut:FindFirstChild('Waist')
	if not (rootAC and waistAC) then return end

	local function getChain(partsAndJoints)
		local list = {}
		for _, pair in partsAndJoints do
			local p = self.character:FindFirstChild(pair[1])
			local ac = p and p:FindFirstChild(pair[2])
			if not ac then return nil end
			table.insert(list, ac)
		end
		return list
	end

	local lLeg = getChain({ {'LeftUpperLeg','LeftHip'}, {'LeftLowerLeg','LeftKnee'}, {'LeftFoot','LeftAnkle'} })
	local rLeg = getChain({ {'RightUpperLeg','RightHip'}, {'RightLowerLeg','RightKnee'}, {'RightFoot','RightAnkle'} })
	local lArm = getChain({ {'LeftUpperArm','LeftShoulder'}, {'LeftLowerArm','LeftElbow'}, {'LeftHand','LeftWrist'} })
	local rArm = getChain({ {'RightUpperArm','RightShoulder'}, {'RightLowerArm','RightElbow'}, {'RightHand','RightWrist'} })
	if not (lLeg and rLeg and lArm and rArm) then return end

	self.chains = {
		rootAC = rootAC,
		waistAC = waistAC,
		lLeg = lLeg,
		rLeg = rLeg,
		lArm = lArm,
		rArm = rArm,
	}
	self.chainsReady = true
end

function PoseDatabase.buildDatabase(self)
	table.clear(self.db)
	table.clear(self.clipBuckets)
	self.measuredCount = 0

	for _, key in DATABASE_KEYS do
		local meta = CLIP_META[key]
		local spec = meta and Clips[meta.sourceKey or key]
		if not (spec and meta) then continue end
		local count = if meta.oneShot then math.max(8, math.floor(self.samplesPerClip * 0.5)) else self.samplesPerClip
		local buckets = {}
		self.clipBuckets[key] = buckets

		for i = 0, count - 1 do
			local normT = i / count
			local timePos = normT * spec.dur
			local phaseRad = 2 * math.pi * normT

			-- Analytical future trajectory vectors in character-local XZ.
			local function sampleTrajVel(dtAhead)
				if meta.decel then
					local f = math.max(0, 1 - (timePos + dtAhead) / math.max(0.05, spec.dur))
					return meta.dir * (meta.refSpeed * f)
				end
				return meta.dir * meta.refSpeed
			end

			local function sampleFaceDelta(dtAhead)
				if not meta.turnYaw then return 0 end
				local f = math.clamp(dtAhead / math.max(0.05, spec.dur), 0, 1)
				return meta.turnYaw * f * math.max(0, 1 - normT)
			end

			-- Analytical seed pose (phase-matched L/R alternating stride) used before live FK refines each bucket.
			local amp = if meta.refSpeed > 0.5 then math.clamp(meta.refSpeed / 16.0, 0.35, 1.35) else 0
			local strideX = meta.dir.X * 0.95 * amp
			local strideZ = meta.dir.Y * 0.95 * amp
			local s = math.sin(phaseRad)
			local c = math.cos(phaseRad)
			local lFootY = -2.7 + math.max(0, c) * 0.45 * amp
			local rFootY = -2.7 + math.max(0, -c) * 0.45 * amp
			local crouchY = if meta.crouch == 1 then 0.55 else 0

			local entry = {
				clip = key,
				meta = meta,
				dur = spec.dur,
				normT = normT,
				timePos = timePos,
				crouch = meta.crouch,
				vel10 = sampleTrajVel(0.10),
				vel25 = sampleTrajVel(0.25),
				vel45 = sampleTrajVel(0.45),
				face25 = sampleFaceDelta(0.25),
				face45 = sampleFaceDelta(0.45),
				lFoot = Vector3.new(-0.45 + strideX * s, lFootY + crouchY, strideZ * s),
				rFoot = Vector3.new(0.45 - strideX * s, rFootY + crouchY, -strideZ * s),
				lFootVel = Vector3.new(strideX * c * 6, 0, strideZ * c * 6),
				rFootVel = Vector3.new(-strideX * c * 6, 0, -strideZ * c * 6),
				lHand = Vector3.new(-1.1 - strideX * s * 0.45, -0.3 + crouchY * 0.5, -strideZ * s * 0.45),
				rHand = Vector3.new(1.1 + strideX * s * 0.45, -0.3 + crouchY * 0.5, strideZ * s * 0.45),
				measured = false,
			}
			table.insert(self.db, entry)
			buckets[i + 1] = entry
		end
	end
end

function PoseDatabase.sampleLivePose(self, dt)
	if not self.chainsReady then
		PoseDatabase.bindChains(self)
		if not self.chainsReady then return end
	end
	local ch = self.chains
	if not (ch.rootAC.IsKinematic and ch.waistAC.IsKinematic) then
		return
	end

	-- Evaluate FK in HRP local space from raw Animator AnimationConstraint.Transform values.
	local ltCF = acStep(self.origRootAttCF, ch.rootAC)
	local utCF = acStep(ltCF, ch.waistAC)

	local function runChain(startCF, list)
		local cf = startCF
		for _, ac in list do
			cf = acStep(cf, ac)
		end
		return cf.Position
	end

	local lFoot = runChain(ltCF, ch.lLeg)
	local rFoot = runChain(ltCF, ch.rLeg)
	local lHand = runChain(utCF, ch.lArm)
	local rHand = runChain(utCF, ch.rArm)

	local invDt = 1 / math.max(dt, 1 / 240)
	local prev = self.prevPose
	local lVel = if prev then (lFoot - prev.lFoot) * invDt else Vector3.zero
	local rVel = if prev then (rFoot - prev.rFoot) * invDt else Vector3.zero
	-- Clamp velocity spikes right after spawn/teleport/ragdoll recovery.
	if lVel.Magnitude > 45 then lVel = Vector3.zero end
	if rVel.Magnitude > 45 then rVel = Vector3.zero end

	self.prevPose = { lFoot = lFoot, rFoot = rFoot }
	local smoothV = 1 - math.exp(-16 * dt)
	local p = self.curPose
	p.lFoot = lFoot
	p.rFoot = rFoot
	p.lFootVel = p.lFootVel:Lerp(lVel, smoothV)
	p.rFootVel = p.rFootVel:Lerp(rVel, smoothV)
	p.lHand = lHand
	p.rHand = rHand
end

function PoseDatabase.recordSample(self, clipKey, timePos, weight)
	if not self.chainsReady or weight < 0.72 then return end
	local buckets = self.clipBuckets[clipKey]
	local meta = CLIP_META[clipKey]
	local spec = meta and Clips[meta.sourceKey or clipKey]
	if not (buckets and spec and spec.dur > 0) then return end

	local count = #buckets
	local normT = (timePos % spec.dur) / spec.dur
	local idx = math.floor(normT * count) + 1
	idx = math.clamp(idx, 1, count)
	local entry = buckets[idx]
	local p = self.curPose

	if not entry.measured then
		entry.lFoot = p.lFoot
		entry.rFoot = p.rFoot
		entry.lFootVel = p.lFootVel
		entry.rFootVel = p.rFootVel
		entry.lHand = p.lHand
		entry.rHand = p.rHand
		entry.measured = true
		self.measuredCount += 1
	else
		local a = 0.25
		entry.lFoot = entry.lFoot:Lerp(p.lFoot, a)
		entry.rFoot = entry.rFoot:Lerp(p.rFoot, a)
		entry.lFootVel = entry.lFootVel:Lerp(p.lFootVel, a)
		entry.rFootVel = entry.rFootVel:Lerp(p.rFootVel, a)
		entry.lHand = entry.lHand:Lerp(p.lHand, a)
		entry.rHand = entry.rHand:Lerp(p.rHand, a)
	end
end

return PoseDatabase
