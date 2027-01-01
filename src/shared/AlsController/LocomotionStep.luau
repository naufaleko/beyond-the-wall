--!strict
-- WalkSpeed/slope/pivot/braking update and camera-lock facing / discrete 90-deg turn-in-place logic.
local UserInputService = game:GetService('UserInputService')
local Config = require(script.Parent:WaitForChild('Config'))
local AnimationRig = require(script.Parent:WaitForChild('AnimationRig'))
local MonsterConfig = require(script.Parent.Parent:WaitForChild('survival'):WaitForChild('MonsterConfig'))

local LocomotionStep = {}

local function wrapRad(a)
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function LocomotionStep.updateSpeedAndMotion(self, stepDt, cam)

	-- Smooth WalkSpeed: default is natural walking (9.5); hold LeftShift to sprint (22.0).
	local sp = Config.speeds
	local sc = Config.slope
	local clk = Config.cameraLock
	local pvc = Config.pivot
	local sbc = Config.stopBrake
	local cam = workspace.CurrentCamera
	local isAiming = (self.character:GetAttribute('ShdFirearmEquipped') == true) and (game:GetService('Players').LocalPlayer and game:GetService('Players').LocalPlayer:GetAttribute('ShdIsAiming') == true)
	local effSprint = self.sprinting and not self.crouching and not self.prone and not isAiming
	local baseSpeed = if self.prone then (sp.prone or 4.5) elseif self.crouching then sp.crouch elseif effSprint then sp.sprint else sp.walk
	if self.useCameraLock and clk and not self.crouching and not self.prone and cam then
		local md = self.humanoid.MoveDirection
		if md.Magnitude > 0.1 then
			local cl = cam.CFrame.LookVector
			local camFlatYaw = math.atan2(-cl.X, -cl.Z)
			local lMove = CFrame.Angles(0, camFlatYaw, 0):VectorToObjectSpace(md)
			local fwdAmt = -lMove.Z
			local sideAmt = math.abs(lMove.X)
			if fwdAmt <= -0.25 then
				baseSpeed *= (clk.backSpeedScale or 0.85)
			elseif math.abs(fwdAmt) < 0.25 and sideAmt > 0.25 then
				baseSpeed *= (clk.strafeSpeedScale or 0.92)
			end
		end
	end
	local slowUntil = self.character:GetAttribute('MonsterSlowUntil')
	if typeof(slowUntil) == 'number' and slowUntil > workspace:GetServerTimeNow() then
		baseSpeed *= MonsterConfig.HoundKit.Bite.SlowMult
	end
	local slopeScale = 1.0
	local accelRate = sp.accelRate
	if sc and self.humanoid.FloorMaterial ~= Enum.Material.Air then
		local refSin = math.sin(math.rad(sc.refDeg))
		if self.slopeGrade > 0.04 then
			local t = math.clamp((self.slopeGrade - 0.04) / math.max(0.1, refSin - 0.04), 0, 1)
			slopeScale = 1 - t * (1 - sc.uphillMinScale)
			accelRate = sp.accelRate + (sc.uphillAccelRate - sp.accelRate) * t
		elseif self.slopeGrade < -0.04 then
			local t = math.clamp((-self.slopeGrade - 0.04) / math.max(0.1, refSin - 0.04), 0, 1)
			slopeScale = 1 + t * (sc.downhillMaxScale - 1)
		end
	end
	self.pivotScale += (1.0 - self.pivotScale) * (1 - math.exp(-((pvc and pvc.recoverRate) or 8.5) * stepDt))
	local weaponAttacking = (self.character:GetAttribute('WeaponAttacking') == true) or (self.character:GetAttribute('DuelActionLocked') == true)
	local targetSpeed = if weaponAttacking then 0 else baseSpeed * slopeScale * self.pivotScale
	if weaponAttacking then
		-- Hold locomotion steps while attacking so v3 footwork and weapon lunge drive movement.
		self.curWalkSpeed = 0
		self.humanoid.WalkSpeed = 0
		self.braking = false
		self.brakeForceStopPlant = false
		if self.brakeLV then self.brakeLV.Enabled = false end
	else
		self.curWalkSpeed += (targetSpeed - self.curWalkSpeed) * (1 - math.exp(-accelRate * stepDt))
		self.humanoid.WalkSpeed = self.curWalkSpeed
	end

	-- Smooth crouch / prone camera offset.
	local targetCamY = if self.prone then (Config.camera.proneOffsetY or -2.15) elseif self.crouching then Config.camera.crouchOffsetY else 0
	self.camOffsetY += (targetCamY - self.camOffsetY) * (1 - math.exp(-Config.camera.smoothRate * stepDt))
	self.humanoid.CameraOffset = Vector3.new(0, self.camOffsetY, 0)

	-- Velocity telemetry.
	local worldVel = self.root.AssemblyLinearVelocity
	local flatVel = Vector3.new(worldVel.X, 0, worldVel.Z)
	local speed = flatVel.Magnitude
	local localVel = self.root.CFrame:VectorToObjectSpace(flatVel)
	local rawAccel = (localVel - self.prevLocalVel) / stepDt
	self.prevLocalVel = localVel
	local smoothA = 1 - math.exp(-Config.lean.smoothRate * stepDt)
	self.smoothedAccel = self.smoothedAccel:Lerp(rawAccel, smoothA)
	self.smoothedYawRate += (self.root.AssemblyAngularVelocity.Y - self.smoothedYawRate) * smoothA

	local humState = self.humanoid:GetState()
	local airborne = (self.humanoid.FloorMaterial == Enum.Material.Air)
		or (humState == Enum.HumanoidStateType.Jumping)
		or (humState == Enum.HumanoidStateType.Freefall)

	-- Stop-plant, sprint-to-stop braking momentum carry-through, & sharp direction-reversal pivot plant.
	local moveDir = self.humanoid.MoveDirection
	local steering = moveDir.Magnitude > 0.1
	-- Pushing against a wall or a body: the keys say run, but the character is not going anywhere
	if steering and not airborne and not weaponAttacking and speed < 1.2 and self.curWalkSpeed > 3 then
		self.blockedTime = (self.blockedTime or 0) + stepDt
	else
		self.blockedTime = 0
	end
	if weaponAttacking then
		self.wasSteering = false
		self.lastSteerSpeed = 0
	elseif steering then
		self.braking = false
		self.brakeForceStopPlant = false
		if pvc and not airborne and not self.prone and self.prevMoveDir.Magnitude > 0.5 and speed >= (pvc.minSpeed or 6.0) then
			if moveDir:Dot(self.prevMoveDir) < (pvc.dotThreshold or -0.35) and (os.clock() - self.lastPivot >= (pvc.cooldown or 0.22)) then
				self.lastPivot = os.clock()
				self.pivotScale = pvc.speedDip or 0.34
				-- Apply instant WalkSpeed plant dip so feet grip immediately on A-D / W-S reversals.
				self.curWalkSpeed = math.min(self.curWalkSpeed, math.max(2.5, self.curWalkSpeed * self.pivotScale))
				self.humanoid.WalkSpeed = self.curWalkSpeed
				if self.brakeLV then self.brakeLV.Enabled = false end
				if self.mm then
					self.mm.lastSearch = -10
				end
				if self.footsteps and self.lastGroundHit then
					local scuffScale = if self.crouching then 0.45 else 1.0
					self.footsteps:playScuff(self.lastGroundHit.Position, self.lastGroundHit.Normal, self.lastGroundHit.Material, math.clamp(speed / 13.0, 0.75, 1.35) * scuffScale)
				end
			end
		end
		self.idleTimer = 0
		self.prevMoveDir = moveDir
		self.lastSteerDir = moveDir.Unit
		self.lastSteerSpeed = math.max(speed, self.lastSteerSpeed * 0.92)
		self.wasSteering = true
	else
		-- Enter smooth momentum braking when releasing movement keys (longer slide + StopPlant from sprint).
		if not weaponAttacking and self.wasSteering and not airborne and sbc and self.lastSteerDir.Magnitude > 0.5 and self.lastSteerSpeed >= 2.5 then
			local fromSprint = (not self.crouching and not self.prone) and self.lastSteerSpeed >= (sbc.sprintMinSpeed or 12.0)
			self.braking = true
			self.brakeBlockedTime = 0
			self.brakeDir = self.lastSteerDir
			self.brakeSpeed = math.max(speed, self.lastSteerSpeed)
			self.brakeDecelRate = if fromSprint then (sbc.sprintDecelRate or 5.6) else (sbc.walkDecelRate or 11.5)
			self.brakeForceStopPlant = fromSprint
			if fromSprint then
				if self.mm then self.mm.lastSearch = -10 end
				if self.footsteps and self.lastGroundHit then
					self.footsteps:playScuff(self.lastGroundHit.Position, self.lastGroundHit.Normal, self.lastGroundHit.Material, math.clamp(self.brakeSpeed / 16.0, 0.95, 1.45))
				end
			end
		end
		self.wasSteering = false
		self.lastSteerSpeed = 0
		self.idleTimer += stepDt
		if self.idleTimer > 0.25 then
			self.prevMoveDir = Vector3.zero
		end
	end

	-- Apply smooth horizontal braking glide via Plane LinearVelocity so Humanoid doesn't clamp it to 0 in 1 frame.
	if self.braking then
		if airborne or steering then
			self.braking = false
			self.brakeForceStopPlant = false
			if self.brakeLV then self.brakeLV.Enabled = false end
		else
			-- Stopped by a wall: braking on would place the feet for a slide that never happens
			self.brakeBlockedTime = if speed < self.brakeSpeed * 0.3 then (self.brakeBlockedTime or 0) + stepDt else 0
			if self.brakeBlockedTime >= 0.1 then
				self.brakeSpeed = speed
			end
			self.brakeSpeed = self.brakeSpeed * math.exp(-self.brakeDecelRate * stepDt)
			if self.brakeSpeed <= 0.7 then
				self.braking = false
				self.brakeSpeed = 0
				self.brakeForceStopPlant = false
				if self.brakeLV then self.brakeLV.Enabled = false end
			else
				if self.brakeLV then
					self.brakeLV.PlaneVelocity = Vector2.new(self.brakeDir.X * self.brakeSpeed, self.brakeDir.Z * self.brakeSpeed)
					self.brakeLV.Enabled = true
				end
				flatVel = Vector3.new(self.brakeDir.X * self.brakeSpeed, 0, self.brakeDir.Z * self.brakeSpeed)
				speed = self.brakeSpeed
				localVel = self.root.CFrame:VectorToObjectSpace(flatVel)
			end
		end
	elseif self.brakeLV and self.brakeLV.Enabled then
		self.brakeLV.Enabled = false
	end
	if not self.useProceduralGait and not airborne and not self.crouching then
		if speed > self.peakSpeed then
			self.peakSpeed = speed
		end
		if not steering and self.idleTimer >= 0.08 and self.peakSpeed >= Config.stopPlant.minPeakSpeed and speed <= Config.stopPlant.brakeSpeed then
			if os.clock() - self.lastStopPlant >= Config.stopPlant.cooldown then
				self.lastStopPlant = os.clock()
				AnimationRig.playTransition(self, 'StopPlant', 1.0)
			end
			self.peakSpeed = 0
		elseif not steering and speed < Config.stopPlant.brakeSpeed then
			self.peakSpeed = math.max(0, self.peakSpeed - stepDt * 8)
		end
	else
		self.peakSpeed = 0
	end
	return flatVel, speed, localVel, airborne, moveDir, steering, smoothA, weaponAttacking
end

function LocomotionStep.updateFacingAndTurn(self, stepDt, cam, airborne, steering, speed, moveDir, weaponAttacking)
	local clk = Config.cameraLock
	-- Smooth waist-up camera lock, diagonal lower-body facing (pure A/D = side-step), and idle auto turn-in-place.
	local isShiftLockedNow = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	local holdingFirearm = self.character:GetAttribute('ShdFirearmEquipped') == true
	local localPlayer = game:GetService('Players').LocalPlayer
	local isAiming = holdingFirearm and localPlayer ~= nil and localPlayer:GetAttribute('ShdIsAiming') == true
	local firearmSprinting = holdingFirearm and self.sprinting and not self.crouching and not self.prone and not isAiming
	-- While sprinting with a firearm (not ADS), lower body follows WASD and only waist-up tracks the camera.
	local firearmUpperLock = holdingFirearm and not self.prone and not firearmSprinting
	self.firearmUpperLock = firearmUpperLock
	local turnDeltaRad = 0
	local aimYawT = 0
	local aimPitchT = 0
	local isPureStrafe = false
	if self.useCameraLock and self.humanoid.AutoRotate then
		self.humanoid.AutoRotate = false
	end

	if cam and not airborne then
		local camLook = cam.CFrame.LookVector
		local rootLook = self.root.CFrame.LookVector
		local cYaw = math.atan2(-camLook.X, -camLook.Z)
		local rYaw = math.atan2(-rootLook.X, -rootLook.Z)
		local relYaw = wrapRad(cYaw - rYaw)
		local camPitch = math.asin(math.clamp(camLook.Y, -0.82, 0.82))

		if firearmUpperLock then
			-- Read ShoulderCamera's bounded hip offset directly so rapid A-D/W-S flips never wrap or desync.
			local hipOff = self.character:GetAttribute('FirearmHipYawOffset')
			local maxHip = math.rad(72)
			self.aimYaw = if typeof(hipOff) == 'number'
				then math.clamp(-hipOff, -maxHip, maxHip)
				else math.clamp(relYaw, -maxHip, maxHip)
			self.aimPitch = 0
			self.turnTargetYaw = nil
			return turnDeltaRad, isPureStrafe
		end

		if self.useCameraLock and not weaponAttacking and not self.prone and not self.crouching and self.character:GetAttribute('DuelLockedOn') ~= true and (not holdingFirearm or firearmSprinting) then
			local maxAimYaw = math.rad(clk.maxAimYawDeg or 78)
			local maxAimPitch = math.rad(clk.maxAimPitchDeg or 42)
			aimYawT = math.clamp(relYaw, -maxAimYaw, maxAimYaw)
			aimPitchT = math.clamp(camPitch, -maxAimPitch, maxAimPitch)

			if steering or speed >= Config.blend.moveDeadzone then
				-- Cancel any active step-turn immediately when the player starts moving.
				self.turnActive = false
				self.turnClip = nil
				self.turnTargetYaw = nil
				local targetYaw = cYaw
				if steering and not isShiftLockedNow then
					local camMove = CFrame.Angles(0, cYaw, 0):VectorToObjectSpace(moveDir)
					local fwdAmt = -camMove.Z
					local sideAmt = math.abs(camMove.X)
					if math.abs(fwdAmt) < 0.25 and sideAmt > 0.25 then
						-- Pure A/D keeps hips facing camera for true side-step (Strafe_L/R).
						isPureStrafe = true
						targetYaw = cYaw
					elseif fwdAmt >= 0.25 then
						-- Forward & diagonal forward (W, W+A, W+D) align feet directly with travel direction.
						targetYaw = math.atan2(-moveDir.X, -moveDir.Z)
					else
						-- Backward & diagonal backward (S, S+A, S+D) align feet to back-step along the diagonal line.
						targetYaw = math.atan2(moveDir.X, moveDir.Z)
					end
				end
				if not isShiftLockedNow then
					local delta = wrapRad(targetYaw - rYaw)
					local stepYaw = rYaw + delta * (1 - math.exp(-(clk.rootFollowRate or 10.0) * stepDt))
					self.root.CFrame = CFrame.new(self.root.Position) * CFrame.Angles(0, stepYaw, 0)
				end
			else
				-- Discrete stepped 90-deg Turn-in-Place (waist leads first, then one planted step turn, no turntable sliding).
				local tip = Config.turnInPlace
				local stepDur = tip.stepDuration or 0.50
				local settlePause = tip.settlePause or 0.12
				local holdStart = tip.holdStart or 0.14
				local holdEnd = tip.holdEnd or 0.82
				local stepRad = math.rad(tip.stepDeg or 90)
				turnDeltaRad = relYaw

				if self.turnActive then
					self.turnTimer += stepDt
					local p = math.clamp(self.turnTimer / stepDur, 0, 1)
					local e = 0
					if p <= holdStart then
						e = 0
					elseif p >= holdEnd then
						e = 1
					else
						local u = (p - holdStart) / math.max(0.05, holdEnd - holdStart)
						e = u * u * (3 - 2 * u)
					end
					local newYaw = self.turnStartYaw + self.turnStepYaw * e
					self.root.CFrame = CFrame.new(self.root.Position) * CFrame.Angles(0, newYaw, 0)
					if p >= 0.72 and not self.turnStepFootFired then
						self.turnStepFootFired = true
						if self.footsteps and self.lastGroundHit then
							self.footsteps:playStep(self.lastGroundHit.Position, self.lastGroundHit.Normal, self.lastGroundHit.Material, 0.52, if self.turnStepYaw > 0 then 'Left' else 'Right')
						end
					end
					if self.turnTimer >= stepDur then
						self.turnActive = false
						self.turnClip = nil
						self.lastTurn = os.clock()
					end
				elseif math.abs(math.deg(relYaw)) >= (tip.thresholdDeg or 65) and (os.clock() - self.lastTurn >= settlePause) then
					self.turnActive = true
					self.turnTimer = 0
					self.turnStartYaw = rYaw
					local dirSign = if relYaw >= 0 then 1 else -1
					self.turnStepYaw = dirSign * stepRad
					self.turnClip = if dirSign > 0 then 'Turn_L90' else 'Turn_R90'
					self.turnStepFootFired = false
					self.turnCount += 1
					if self.mm then
						self.mm.lastSearch = -10
					end
					if not self.useMotionMatching then
						AnimationRig.playTransition(self, self.turnClip, 1.0)
					end
				end
			end
			self.character:SetAttribute('ALSTurning', self.turnActive)
			self.character:SetAttribute('ALSTurnCount', self.turnCount)
		elseif not weaponAttacking and self.character:GetAttribute('DuelLockedOn') ~= true and self.character:GetAttribute('ShdFirearmEquipped') ~= true and isShiftLockedNow and speed < Config.blend.moveDeadzone then
			turnDeltaRad = relYaw
			local delta = math.deg(relYaw)
			if math.abs(delta) >= (Config.turnInPlace.thresholdDeg or 65) and os.clock() - self.lastTurn >= (Config.turnInPlace.cooldown or 0.4) then
				self.lastTurn = os.clock()
				if not self.useMotionMatching then
					AnimationRig.playTransition(self, if delta > 0 then 'Turn_L90' else 'Turn_R90', 1.0)
				end
				self.turnTargetYaw = cYaw
			end
			if self.turnTargetYaw then
				local rem = wrapRad(self.turnTargetYaw - rYaw)
				if math.abs(rem) < math.rad(3) then
					self.turnTargetYaw = nil
				else
					local turnRate = Config.turnInPlace.turnRate or 10.0
					local stepYaw = rYaw + rem * (1 - math.exp(-turnRate * stepDt))
					self.root.CFrame = CFrame.new(self.root.Position) * CFrame.Angles(0, stepYaw, 0)
				end
			end
		else
			self.turnTargetYaw = nil
		end
	else
		self.turnTargetYaw = nil
	end

	local aimA = 1 - math.exp(-((clk and clk.smoothRate) or 11.0) * stepDt)
	self.aimYaw += (aimYawT - self.aimYaw) * aimA
	self.aimPitch += (aimPitchT - self.aimPitch) * aimA
	return turnDeltaRad, isPureStrafe
end

return LocomotionStep
