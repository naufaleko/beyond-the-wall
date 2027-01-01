--!strict
-- Thin orchestrator for modular procedural foot-stepping and FK terrain retargeting (GaitModules.*).
local GaitMath = require(script.Parent:WaitForChild('GaitMath'))
local GaitCalibrator = require(script.Parent:WaitForChild('GaitCalibrator'))
local RetargetSolver = require(script.Parent:WaitForChild('RetargetSolver'))
local StepEngine = require(script.Parent:WaitForChild('StepEngine'))

local UP = GaitMath.UP
local makeRayParams = GaitMath.makeRayParams

local ProceduralGait = {}
ProceduralGait.__index = ProceduralGait

function ProceduralGait.new(character, config)
	local self = setmetatable({}, ProceduralGait)
	self.character = character
	self.cfg = config
	self.humanoid = character:WaitForChild('Humanoid')
	self.hrp = character:WaitForChild('HumanoidRootPart')
	self.rootAtt = self.hrp:WaitForChild('RootRigAttachment')
	self.origRootAttCF = self.rootAtt.CFrame

	self.ready = false
	self.destroyed = false
	self.active = false
	self.limitsRelaxed = false
	self.ikWeight = 0

	self.legs = {}
	self.joints = {}
	self.legBalls = {}
	self.lastOffsets = {}
	self.lastWritten = {}

	-- Dynamic rig dimensions (populated in calibrate()).
	self.hipHeight = self.humanoid.HipHeight
	self.hrpHalfY = self.hrp.Size.Y * 0.5
	self.avgLegLen = 2.9
	self.maxLegReach = 2.55
	self.crouchDropMax = 0.95
	self.stanceWidth = 0.54
	self.footHalfY = 0.19
	self.sensorSize = Vector3.new(0.45, 0.08, 0.50)
	self.bodyScale = 1

	-- Dynamic pelvis & upper-body spring state.
	self.pelvisDropY = 0
	self.pelvisShiftX = 0
	self.pelvisBobY = 0
	self.pelvisRoll = 0
	self.pelvisPitch = 0
	self.pelvisYawTwist = 0
	self.springY = 0
	self.springVelY = 0
	self.crouchAmt = 0
	self.smoothedGroundNormal = UP
	self.gaitPhase = 0
	self.armSwingPhase = 0
	self.armAmp = 0
	self.armFlare = 0
	self.lastStepSide = 'Right'
	self.stepCount = 0

	self.rayParams = makeRayParams(character)

	GaitCalibrator.calibrate(self)
	if not self.ready then
		task.spawn(function()
			local t0 = os.clock()
			while not self.destroyed and not self.ready and os.clock() - t0 < 5 do
				task.wait(0.1)
				GaitCalibrator.calibrate(self)
			end
		end)
	end

	return self
end

function ProceduralGait:reset()
	self.active = false
	self.ikWeight = 0
	self.pelvisDropY = 0
	self.pelvisShiftX = 0
	self.pelvisBobY = 0
	self.pelvisRoll = 0
	self.pelvisPitch = 0
	self.pelvisYawTwist = 0
	self.springY = 0
	self.springVelY = 0
	self.armAmp = 0
	self.armFlare = 0
	table.clear(self.lastOffsets)
	table.clear(self.lastWritten)
	self.stopPlan = nil
	self.stopWasBraking = false

	if self.rootAtt and self.rootAtt.Parent then
		self.rootAtt.CFrame = self.origRootAttCF
	end
	for _, leg in self.legs do
		leg.stepping = false
		leg.stepT = 0
		leg.initialized = false
		leg.retargetGroundY = nil
		leg.retargetNormal = UP
		leg.stanceLocked = false
		leg.idleLocked = false
		leg.idleFootFwd = nil
		leg.idlePlantAlpha = 0
		leg.drawnFootLocal = nil
		leg.stopRelease = nil
		leg.gaitOffset = nil
		leg.stanceSpent = false
		table.clear(leg.jointWritten)
		if leg.ik and leg.ik.Parent then
			leg.ik.Weight = 0
			leg.ik.Enabled = false
		end
	end
	GaitCalibrator.setLegLimitsRelaxed(self, false)
end

function ProceduralGait:stepRetarget(dt, state)
	return RetargetSolver.stepRetarget(self, dt, state)
end

function ProceduralGait:addLandingImpulse(fallSpeed)
	local kick = math.clamp(math.abs(fallSpeed) * 0.14, 0.8, 5.5)
	self.springVelY -= kick
	-- Re-anchor feet to new landing spot on the next grounded frame.
	for _, leg in self.legs do
		leg.initialized = false
	end
end

function ProceduralGait:step(dt, state)
	return StepEngine.step(self, dt, state)
end

function ProceduralGait:destroy()
	self.destroyed = true
	self:reset()
	for _, leg in self.legs do
		if leg.ik then leg.ik:Destroy() end
		if leg.targetAtt then leg.targetAtt:Destroy() end
		if leg.poleAtt then leg.poleAtt:Destroy() end
	end
	table.clear(self.legs)
end

return ProceduralGait
