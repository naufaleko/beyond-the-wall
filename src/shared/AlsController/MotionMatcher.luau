--!strict
-- Thin orchestrator for the modular runtime FK Motion Matching engine (MotionModules.*).
local PoseDatabase = require(script.Parent:WaitForChild('PoseDatabase'))
local TrajectoryQuery = require(script.Parent:WaitForChild('TrajectoryQuery'))

local MotionMatcher = {}
MotionMatcher.__index = MotionMatcher
MotionMatcher.DATABASE_KEYS = PoseDatabase.DATABASE_KEYS
MotionMatcher.CLIP_META = PoseDatabase.CLIP_META

function MotionMatcher.new(character, config)
	local self = setmetatable({}, MotionMatcher)
	self.character = character
	self.cfg = config or {}
	self.hrp = character:WaitForChild('HumanoidRootPart')
	self.origRootAttCF = self.hrp:WaitForChild('RootRigAttachment').CFrame

	self.samplesPerClip = self.cfg.samplesPerClip or 16
	self.db = {}
	self.clipBuckets = {}
	self.measuredCount = 0

	self.activeClip = 'Idle'
	self.activePhase = 0
	self.activeCost = 0
	self.lastSearch = -10
	self.lastTransition = -10
	self.lastStopPlant = -10
	self.lastTurn = -10
	self.lastCrouch = false
	self.lastSprint = false
	self.wasMoving = false
	self.prevDesiredDir = Vector2.zero

	-- Live pose FK cache & velocities (in HRP local space).
	self.chainsReady = false
	self.chains = {}
	self.prevPose = nil
	self.curPose = {
		lFoot = Vector3.new(-0.45, -2.7, 0),
		rFoot = Vector3.new(0.45, -2.7, 0),
		lFootVel = Vector3.zero,
		rFootVel = Vector3.zero,
		lHand = Vector3.new(-1.1, -0.3, 0),
		rHand = Vector3.new(1.1, -0.3, 0),
	}

	PoseDatabase.buildDatabase(self)
	PoseDatabase.bindChains(self)
	return self
end

function MotionMatcher:getMeasuredPct()
	if #self.db == 0 then return 0 end
	return math.floor((self.measuredCount / #self.db) * 100 + 0.5)
end

function MotionMatcher:computeDesiredSpeedScale(clipKey, actualSpeed)
	return TrajectoryQuery.computeDesiredSpeedScale(self, clipKey, actualSpeed)
end

function MotionMatcher:query(dt, qState)
	return TrajectoryQuery.query(self, dt, qState)
end

function MotionMatcher:reset()
	self.activeClip = 'Idle'
	self.activePhase = 0
	self.activeCost = 0
	self.lastSearch = -10
	self.lastTransition = -10
	self.prevPose = nil
	self.wasMoving = false
	self.prevDesiredDir = Vector2.zero
end

return MotionMatcher
