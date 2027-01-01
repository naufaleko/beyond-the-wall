--!strict
-- Thin orchestrator for modular ALS locomotion (ControllerModules.*).
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')
local Config = require(script:WaitForChild('Config'))
local ProceduralGait = require(script:WaitForChild('ProceduralGait'))
local MotionMatcher = require(script:WaitForChild('MotionMatcher'))
local FootstepEffects = require(script:WaitForChild('FootstepEffects'))

local AnimationRig = require(script:WaitForChild('AnimationRig'))
local TerrainSensor = require(script:WaitForChild('TerrainSensor'))
local LocomotionStep = require(script:WaitForChild('LocomotionStep'))
local ClipMixer = require(script:WaitForChild('ClipMixer'))
local ClimbGuard = require(script:WaitForChild('ClimbGuard'))

local STANCE_TRANSITIONS = {
	['Stand->Crouch'] = 'Stance_StandToCrouch',
	['Crouch->Stand'] = 'Stance_CrouchToStand',
	['Stand->Prone'] = 'Stance_StandToProne',
	['Prone->Stand'] = 'Stance_ProneToStand',
	['Crouch->Prone'] = 'Stance_CrouchToProne',
	['Prone->Crouch'] = 'Stance_ProneToCrouch',
}

local ALSController = {}
ALSController.__index = ALSController

function ALSController.new(character)
	local self = setmetatable({}, ALSController)
	self.character = character
	self.humanoid = character:WaitForChild('Humanoid')
	self.root = character:WaitForChild('HumanoidRootPart')
	self.animator = self.humanoid:WaitForChild('Animator')
	self.tracks = {}
	self.weights = {}
	self.transTrack = nil
	self.paused = false
	self.crouching = false
	self.prone = false
	self.prevStance = 'Stand'
	self._syncingStance = false
	self.keyboardSprinting = false
	self.sprinting = false
	self.destroyed = false
	character:SetAttribute('SurvivalIsWalkToggled', false)
	character:SetAttribute('SurvivalProneToggled', false)
	character:SetAttribute('ALSStance', 'Stand')
	character:SetAttribute('ALSSprinting', false)

	-- Procedural state
	self.prevLocalVel = Vector3.zero
	self.smoothedAccel = Vector3.zero
	self.smoothedYawRate = 0
	self.leanPitch = 0
	self.bankRoll = 0
	self.slopePitch = 0
	self.slopeGrade = 0
	self.warpYaw = 0
	self.aimYaw = 0
	self.aimPitch = 0
	self.pelvisDrop = 0
	self.camOffsetY = 0
	self.curWalkSpeed = Config.speeds.walk
	self.peakSpeed = 0
	self.lastStopPlant = -10
	self.lastTurn = -10
	self.turnActive = false
	self.turnTimer = 0
	self.turnStartYaw = 0
	self.turnStepYaw = 0
	self.turnClip = nil
	self.turnStepFootFired = false
	self.turnCount = 0
	self.wasAir = false
	self.wasSteering = false
	self.lastSteerDir = Vector3.zero
	self.lastSteerSpeed = 0
	self.braking = false
	self.blockedTime = 0
	self.brakeDir = Vector3.zero
	self.brakeSpeed = 0
	self.brakeDecelRate = 8.0
	self.brakeForceStopPlant = false
	self.brakeLV = nil
	self.brakeAtt = self.root:FindFirstChild('RootRigAttachment')
	if self.brakeAtt then
		local lv = Instance.new('LinearVelocity')
		lv.Name = 'ALSBrakeVelocity'
		lv.Attachment0 = self.brakeAtt
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.xAxis
		lv.SecondaryTangentAxis = Vector3.zAxis
		lv.MaxForce = 55000
		lv.PlaneVelocity = Vector2.zero
		lv.Enabled = false
		lv.Parent = self.root
		self.brakeLV = lv
	end
	self.strayCheckUntil = os.clock() + 1.5
	self.idleTimer = 0
	self.lastOffsets = {}
	self.lastWritten = {}
	self.prevMoveDir = Vector3.zero
	self.lastPivot = -10
	self.pivotScale = 1.0
	self.lastGroundHit = nil
	self.conns = {}
	self.joints = {}
	self.useMotionMatching = Config.motionMatching and Config.motionMatching.enabled == true
	self.useProceduralGait = Config.proceduralGait and Config.proceduralGait.enabled == true
	self.retargetMode = (Config.proceduralGait and Config.proceduralGait.retargetMode) or 'procedural'
	self.fullRetarget = self.useProceduralGait and self.retargetMode == 'full'
	self.useCameraLock = Config.cameraLock and Config.cameraLock.enabled == true
	self.gait = nil
	self.mm = nil
	self.footsteps = nil
	self.mmTargetClip = 'Idle'
	self.mmFadeRate = 12.0
	self.avatarIds = {}

	if self.useCameraLock then
		self.humanoid.AutoRotate = false
	end
	if Config.slope and Config.slope.maxSlopeAngle then
		self.humanoid.MaxSlopeAngle = Config.slope.maxSlopeAngle
	end
	AnimationRig.collectJoints(self)
	if not self.useMotionMatching then
		AnimationRig.captureAvatarIds(self)
	end
	AnimationRig.disableDefaultAnimate(self)
	AnimationRig.loadTracks(self)
	if Config.footsteps and Config.footsteps.enabled then
		self.footsteps = FootstepEffects.new(character, Config.footsteps)
	end
	if self.useMotionMatching then
		self.mm = MotionMatcher.new(character, Config.motionMatching)
	end
	if self.useProceduralGait then
		self.gait = ProceduralGait.new(character, Config.proceduralGait)
	end
	self:bindEvents()
	return self
end

function ALSController:setPaused(paused)
	AnimationRig.setPaused(self, paused)
end

function ALSController:setStance(nextStance, playTransition)
	local target = if nextStance == 'Prone' or nextStance == 'Crouch' then nextStance else 'Stand'
	local prev = self.prevStance or 'Stand'
	if prev == target then
		return
	end
	self.prevStance = target
	self.crouching = (target == 'Crouch')
	self.prone = (target == 'Prone')
	if target ~= 'Stand' then
		self.keyboardSprinting = false
		self.sprinting = false
	end
	if self.humanoid and self.humanoid.Parent then
		self.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not self.prone)
		if self.prone then
			self.humanoid.Jump = false
		end
	end
	self._syncingStance = true
	self.character:SetAttribute('SurvivalIsWalkToggled', self.crouching)
	self.character:SetAttribute('SurvivalProneToggled', self.prone)
	self.character:SetAttribute('ALSStance', target)
	self._syncingStance = false
	if playTransition ~= false and not self.paused and self.humanoid.FloorMaterial ~= Enum.Material.Air then
		local transKey = STANCE_TRANSITIONS[prev .. '->' .. target]
		if transKey then
			AnimationRig.playTransition(self, transKey, 1.0)
		end
	end
end

local function isRagdollBlockingAls(character: Model): boolean
	local activeMode = character:GetAttribute('ActiveRagdollMode')
	if activeMode ~= nil and activeMode ~= 'ActiveWalk' then
		return true
	end
	local ragState = character:GetAttribute('RagdollState')
	if ragState ~= nil and ragState ~= 'ActiveWalk' then
		return true
	end
	if character:GetAttribute('RagdollStaggering') == true then
		return true
	end
	if character:GetAttribute('ActiveRagdollRecovering') == true then
		return true
	end
	if character:GetAttribute('ActiveIsCrawling') == true then
		return true
	end
	local activeLimp = character:GetAttribute('ActiveLimpSide')
	if type(activeLimp) == 'string' and activeLimp ~= '' and activeLimp ~= 'None' then
		return true
	end
	local simLimp = character:GetAttribute('ActiveSimulatedLimp')
	if type(simLimp) == 'string' and simLimp ~= '' and simLimp ~= 'None' then
		return true
	end
	local downed = character:GetAttribute('SurvivalDownedState')
	if type(downed) == 'string' and downed ~= '' and downed ~= 'None' then
		return true
	end
	return false
end

function ALSController:bindEvents()
	table.insert(self.conns, self.humanoid.StateChanged:Connect(function(_old, new)
		if self.paused or self.destroyed then return end
		if new == Enum.HumanoidStateType.Jumping then
			AnimationRig.playTransition(self, 'JumpStart', 1.0)
			self.wasAir = true
		elseif new == Enum.HumanoidStateType.Freefall then
			self.wasAir = true
		elseif (new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running) and self.wasAir then
			self.wasAir = false
			local vy = self.root.AssemblyLinearVelocity.Y
			if self.gait then
				self.gait:addLandingImpulse(vy)
			end
			if self.footsteps and self.lastGroundHit then
				self.footsteps:playLand(self.lastGroundHit.Position, self.lastGroundHit.Normal, self.lastGroundHit.Material, vy)
			end
			AnimationRig.playTransition(self, 'Land', 1.0)
		end
	end))

	table.insert(self.conns, UserInputService.InputBegan:Connect(function(input, processed)
		if processed or self.destroyed then return end
		local plr = Players.LocalPlayer
		if plr ~= nil and (plr:GetAttribute('ShdTerminalOpen') == true or plr:GetAttribute('IsInVehicle') == true or plr:GetAttribute('IsDrivingVehicle') == true or plr:GetAttribute('ShdDownedMenuOpen') == true) then return end
		if self.humanoid.SeatPart ~= nil then return end
		if input.KeyCode == Enum.KeyCode.Z then
			if self.paused or isRagdollBlockingAls(self.character) then return end
			self:setStance(if self.crouching then 'Stand' else 'Crouch', true)
		elseif input.KeyCode == Enum.KeyCode.X then
			if self.paused or isRagdollBlockingAls(self.character) then return end
			self:setStance(if self.prone then 'Stand' else 'Prone', true)
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			if not self.crouching and not self.prone then
				self.keyboardSprinting = true
				self.sprinting = true
			end
		end
	end))

	table.insert(self.conns, self.character:GetAttributeChangedSignal('SurvivalProneToggled'):Connect(function()
		if self._syncingStance or self.destroyed then return end
		local wantProne = self.character:GetAttribute('SurvivalProneToggled') == true
		local nextStance = if wantProne then 'Prone' elseif self.crouching then 'Crouch' else 'Stand'
		self:setStance(nextStance, not self.paused)
	end))

	table.insert(self.conns, self.character:GetAttributeChangedSignal('SurvivalIsWalkToggled'):Connect(function()
		if self._syncingStance or self.destroyed then return end
		local wantCrouch = self.character:GetAttribute('SurvivalIsWalkToggled') == true
		local nextStance = if wantCrouch then 'Crouch' elseif self.prone then 'Prone' else 'Stand'
		self:setStance(nextStance, not self.paused)
	end))

	table.insert(self.conns, UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			self.keyboardSprinting = false
		end
	end))

	table.insert(self.conns, self.character:GetAttributeChangedSignal('WeaponRecoilTick'):Connect(function()
		if self.paused or self.destroyed then return end
		local vy = self.character:GetAttribute('WeaponRecoilVy')
		if self.gait and type(vy) == 'number' then
			self.gait:addLandingImpulse(vy)
		end
	end))

	table.insert(self.conns, RunService.PreSimulation:Connect(function(dt)
		self:step(dt)
	end))
end

function ALSController:step(dt)
	if self.destroyed or not self.character.Parent or self.humanoid.Health <= 0 then
		return
	end
	local isSeatedInVehicle = self.humanoid.Sit
		or self.humanoid.SeatPart ~= nil
		or self.character:GetAttribute('IsDrivingVehicle') == true
	if isRagdollBlockingAls(self.character) or isSeatedInVehicle then
		if self.crouching or self.prone then
			self:setStance('Stand', false)
		end
		if self.character:GetAttribute('ALSSprinting') == true then
			self.character:SetAttribute('ALSSprinting', false)
		end
		ClimbGuard.release(self)
		AnimationRig.setPaused(self, true)
		return
	elseif self.paused then
		AnimationRig.setPaused(self, false)
	end

	local plr = Players.LocalPlayer
	local isAiming = plr ~= nil and plr:GetAttribute('ShdIsAiming') == true
	local wantMobileSprint = self.character:GetAttribute('MobileSprintRequested') == true
	local effSprint = (self.keyboardSprinting or wantMobileSprint) and not self.crouching and not self.prone and not isAiming
	self.sprinting = effSprint
	if self.character:GetAttribute('ALSSprinting') ~= effSprint then
		self.character:SetAttribute('ALSSprinting', effSprint)
	end

	local stepDt = math.clamp(dt, 1 / 240, 0.1)
	ClimbGuard.step(self, stepDt)
	if self.strayCheckUntil and os.clock() < self.strayCheckUntil then
		local animate = self.character:FindFirstChild('Animate')
		if animate and animate:IsA('BaseScript') and animate.Enabled then
			animate.Enabled = false
		end
		local alsIds = {}
		for _, tr in self.tracks do
			alsIds[tr.Animation.AnimationId] = true
		end
		if self.transTrack and self.transTrack.Animation then
			alsIds[self.transTrack.Animation.AnimationId] = true
		end
		for _, tr in self.animator:GetPlayingAnimationTracks() do
			if tr.Animation and not alsIds[tr.Animation.AnimationId] then
				pcall(function() tr:Stop(0) end)
			end
		end
	end

	TerrainSensor.sampleTerrain(self, stepDt)
	local cam = workspace.CurrentCamera
	local flatVel, speed, localVel, airborne, moveDir, steering, smoothA, weaponAttacking = LocomotionStep.updateSpeedAndMotion(self, stepDt, cam)
	local turnDeltaRad, isPureStrafe = LocomotionStep.updateFacingAndTurn(self, stepDt, cam, airborne, steering, speed, moveDir, weaponAttacking)
	ClipMixer.updateAndApply(self, stepDt, airborne, steering, speed, flatVel, localVel, moveDir, smoothA, turnDeltaRad, isPureStrafe)
end

function ALSController:destroy()
	self.destroyed = true
	ClimbGuard.release(self)
	if self.useCameraLock and self.humanoid and self.humanoid.Parent then
		self.humanoid.AutoRotate = true
	end
	if self.gait then
		self.gait:destroy()
		self.gait = nil
	end
	if self.footsteps then
		self.footsteps:destroy()
		self.footsteps = nil
	end
	if self.brakeLV then
		self.brakeLV:Destroy()
		self.brakeLV = nil
	end
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for _, tr in self.tracks do
		pcall(function() tr:Stop(0.1) end)
	end
	if self.transTrack then
		pcall(function() self.transTrack:Stop(0.1) end)
	end
	if self.humanoid and self.humanoid.Parent then
		self.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		self.humanoid.CameraOffset = Vector3.zero
	end
end

return ALSController
