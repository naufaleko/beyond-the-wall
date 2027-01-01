--!strict
-- Animation clip selection (Motion Matching / legacy blendspace), track weights, lean, and gait application.
local UserInputService = game:GetService('UserInputService')
local Config = require(script.Parent:WaitForChild('Config'))
local AnimationRig = require(script.Parent:WaitForChild('AnimationRig'))
local LOOP_KEYS = AnimationRig.LOOP_KEYS
local MM_EXTRA_KEYS = AnimationRig.MM_EXTRA_KEYS
local MM_ALIAS_KEYS = AnimationRig.MM_ALIAS_KEYS

local AnimBridge
do
	local sh = game:GetService('ReplicatedStorage'):FindFirstChild('Shared')
	local wf = sh and sh:FindFirstChild('WeaponsController')
	local bm = wf and wf:FindFirstChild('AnimBridge')
	if bm then
		local ok, mod = pcall(require, bm)
		if ok then AnimBridge = mod end
	end
end

local LONG_GUN_NAMES = {
	FrontierRifle = true,
	HeavySniper = true,
	BlockShotgun = true,
	BlockSMG = true,
}

local STATIC_SPEED_KEYS = {
	Idle = true,
	Crouch_Idle = true,
	Prone_Idle = true,
	Prone_Rifle_IdleAim = true,
	FallLoop = true,
	StopPlant = true,
	Turn_L90 = true,
	Turn_R90 = true,
}

local function resolveProneClip(character, localVel, speed)
	local tool = character:FindFirstChildOfClass('Tool')
	local holdingLongGun = tool ~= nil and LONG_GUN_NAMES[tool.Name] == true
	if speed < 0.20 then
		return (if holdingLongGun then 'Prone_Rifle_IdleAim' else 'Prone_Idle'), 1.0
	end
	if holdingLongGun then
		return 'Prone_Rifle_Crawl', math.clamp(speed / 4.5, 0.65, 1.35)
	end
	local fwd = -localVel.Z
	return (if fwd >= -0.15 then 'Prone_Crawl_F' else 'Prone_Crawl_B'), math.clamp(speed / 4.5, 0.65, 1.35)
end

local ClipMixer = {}

function ClipMixer.updateAndApply(self, stepDt, airborne, steering, speed, flatVel, localVel, moveDir, smoothA, turnDeltaRad, isPureStrafe)
	local sp = Config.speeds
	local clk = Config.cameraLock

	-- Animation selection: Motion Matching (Option 1) or legacy blendspace.
	local targets = {}
	for _, key in LOOP_KEYS do
		targets[key] = Config.blend.minWeight
	end
	if self.useMotionMatching then
		for _, key in MM_EXTRA_KEYS do
			targets[key] = Config.blend.minWeight
		end
		for _, alias in MM_ALIAS_KEYS do
			targets[alias.key] = Config.blend.minWeight
		end
	end

	local customSpeeds = {}
	if self.prone and not airborne then
		local pKey, pRate = resolveProneClip(self.character, localVel, speed)
		targets[pKey] = 1.0
		customSpeeds[pKey] = pRate
		if self.mm then
			self.mm.lastSearch = -10
		end
	elseif self.mm then
		if airborne then
			self.mmTargetClip = 'FallLoop'
			self.mm.lastSearch = -10
			targets.FallLoop = 1.0
		else
			if self.mmTargetClip == 'FallLoop' then
				self.mmTargetClip = self.mm.activeClip
				self.mm.lastSearch = -10
			end
			local blocked = (self.blockedTime or 0) >= 0.25
			local desiredWorld = if blocked then Vector3.zero else moveDir * self.curWalkSpeed
			local desiredLocal = self.root.CFrame:VectorToObjectSpace(desiredWorld)
			local choice = self.mm:query(stepDt, {
				localVel = localVel,
				desiredLocalVel = desiredLocal,
				crouching = self.crouching,
				sprinting = self.sprinting and not blocked,
				turnDeltaRad = turnDeltaRad,
				forceStopPlant = self.brakeForceStopPlant,
				braking = self.braking,
				forceTurnClip = if self.turnActive then self.turnClip else nil,
				activeTrack = self.tracks[self.mmTargetClip],
			})
			if choice then
				self.mmTargetClip = choice.clip
				self.mmFadeRate = 1 / math.max(0.05, choice.fade * 0.45)
				local tr = self.tracks[choice.clip]
				if tr then
					pcall(function()
						if not tr.IsPlaying then
							tr:Play(0.04, self.weights[choice.clip] or Config.blend.minWeight, 1.0)
						end
						tr.TimePosition = choice.timePos
					end)
				end
			end
			targets[self.mmTargetClip] = 1.0
			self.character:SetAttribute('MMClip', self.mmTargetClip)
			self.character:SetAttribute('MMPhase', math.floor(self.mm.activePhase * 100 + 0.5) / 100)
			self.character:SetAttribute('MMCost', math.floor(self.mm.activeCost * 100 + 0.5) / 100)
			self.character:SetAttribute('MMMeasured', self.mm:getMeasuredPct())
		end
	elseif self.fullRetarget then
		-- Mode 2: drive full-body with the avatar's real Idle/Walk/Run + ALS crouch clips; IK retargets feet to terrain.
		if airborne then
			targets.FallLoop = 1.0
		elseif speed < Config.blend.moveDeadzone then
			if self.crouching then
				targets.Crouch_Idle = 1.0
			else
				targets.Idle = 1.0
			end
		elseif self.crouching then
			local fwd = math.max(0, -localVel.Z) / speed
			local bwd = math.max(0, localVel.Z) / speed
			local left = math.max(0, -localVel.X) / speed
			local right = math.max(0, localVel.X) / speed
			targets.Crouch_Walk_F = math.max(Config.blend.minWeight, fwd)
			targets.Crouch_Walk_B = math.max(Config.blend.minWeight, bwd)
			targets.Crouch_Walk_L = math.max(Config.blend.minWeight, left)
			targets.Crouch_Walk_R = math.max(Config.blend.minWeight, right)
		else
			local runT = math.clamp((speed - 8.5) / 6.0, 0, 1)
			local walkT = 1 - runT
			targets.Walk_Fwd = math.max(Config.blend.minWeight, walkT)
			targets.Run_Fwd = math.max(Config.blend.minWeight, runT)
		end
	elseif self.useProceduralGait then
		-- Pure procedural mode: keep Idle playing softly for natural breathing/hand pose.
		if airborne then
			targets.FallLoop = 1.0
		else
			targets.Idle = 1.0
		end
	elseif airborne then
		targets.FallLoop = 1.0
	elseif speed < Config.blend.moveDeadzone then
		if self.crouching then
			targets.Crouch_Idle = 1.0
		else
			targets.Idle = 1.0
		end
	else
		local fwd = math.max(0, -localVel.Z) / speed
		local bwd = math.max(0, localVel.Z) / speed
		local left = math.max(0, -localVel.X) / speed
		local right = math.max(0, localVel.X) / speed

		if self.crouching then
			targets.Crouch_Walk_F = math.max(Config.blend.minWeight, fwd)
			targets.Crouch_Walk_B = math.max(Config.blend.minWeight, bwd)
			targets.Crouch_Walk_L = math.max(Config.blend.minWeight, left)
			targets.Crouch_Walk_R = math.max(Config.blend.minWeight, right)
		else
			local walkT = math.clamp(1 - (speed - sp.walk) / math.max(1, sp.jog - sp.walk), 0, 1)
			local sprintT = math.clamp((speed - sp.jog) / math.max(1, sp.sprint - sp.jog), 0, 1)
			local runT = math.max(0, 1 - walkT - sprintT)

			targets.Walk_Fwd = math.max(Config.blend.minWeight, fwd * walkT)
			targets.Run_Fwd = math.max(Config.blend.minWeight, fwd * runT)
			targets.Sprint_Fwd = math.max(Config.blend.minWeight, fwd * sprintT)
			targets.Run_Bwd = math.max(Config.blend.minWeight, bwd)
			targets.Strafe_L = math.max(Config.blend.minWeight, left)
			targets.Strafe_R = math.max(Config.blend.minWeight, right)
		end
	end

	local wRate = if self.mm then self.mmFadeRate else Config.blend.weightRate
	local wAlpha = 1 - math.exp(-wRate * stepDt)
	local speedScale = math.clamp(speed / 14.0, 0.55, 1.45)
	for key, tr in self.tracks do
		local targetW = targets[key] or Config.blend.minWeight
		local cur = self.weights[key] or Config.blend.minWeight
		local nxt = cur + (targetW - cur) * wAlpha
		self.weights[key] = nxt
		local clipSpeed = customSpeeds[key]
			or (if key == 'StopPlant' and self.braking then math.clamp(speed / 14.5, 0.48, 1.25)
				elseif string.sub(key, 1, 12) == 'Crouch_Walk_' then math.clamp(speed / 8.5, 0.70, 1.35)
				elseif self.mm then self.mm:computeDesiredSpeedScale(key, speed)
				else speedScale)
		pcall(function()
			-- Revive any track stopped externally when it is actively targeted
			if not tr.IsPlaying and targetW > Config.blend.minWeight then
				local playSpeed = if STATIC_SPEED_KEYS[key] and not (key == 'StopPlant' and self.braking) then 1.0 else clipSpeed
				tr:Play(0.08, math.max(nxt, Config.blend.minWeight), playSpeed)
			end
			tr:AdjustWeight(nxt, 0)
			if key == 'StopPlant' and self.braking then
				tr:AdjustSpeed(clipSpeed)
			elseif not STATIC_SPEED_KEYS[key] then
				tr:AdjustSpeed(clipSpeed)
			end
		end)
	end

	-- Procedural lean, bank, and orientation warp.
	local lc = Config.lean
	local isShiftLocked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	local pitchT = 0
	local bankT = 0
	local warpT = 0
	if not airborne and speed >= Config.blend.moveDeadzone and steering then
		local fwdAccel = -self.smoothedAccel.Z
		local sprintBonus = if self.sprinting then lc.sprintExtraPitch else 0
		pitchT = math.clamp(-(fwdAccel * lc.accelPitchGain) + sprintBonus + self.slopePitch, -lc.maxPitch, lc.maxPitch)
		bankT = math.clamp(self.smoothedYawRate * lc.turnBankGain * math.clamp(speed / 12, 0, 1), -lc.maxBank, lc.maxBank)
		-- Subtle hip orientation warp only when pure strafing under Shift-Lock; skip while firearm locks upper body.
		if self.firearmUpperLock then
			warpT = 0
		elseif isShiftLocked and not self.useCameraLock then
			local moveYaw = math.atan2(-localVel.X, -localVel.Z)
			warpT = math.clamp(moveYaw * 0.45, -math.rad(Config.warp.maxDeg), math.rad(Config.warp.maxDeg))
		elseif self.useCameraLock and isPureStrafe then
			local moveYaw = math.atan2(-localVel.X, -localVel.Z)
			warpT = math.clamp(moveYaw * 0.14, -math.rad(12), math.rad(12))
		end
	elseif not airborne and self.braking and speed > 1.2 then
		-- Counter-lean backward while braking from a sprint so the torso braces behind the lead foot
		local brakePitch = math.clamp((speed / Config.speeds.sprint) * 0.16, 0, 0.16)
		pitchT = math.clamp(brakePitch + self.slopePitch * 0.35, -lc.maxPitch, lc.maxPitch)
	elseif not airborne then
		-- Subtle counter-lean while standing idle on steep slopes.
		pitchT = math.clamp(self.slopePitch * 0.35, -lc.maxPitch, lc.maxPitch)
	end
	if self.prone then
		self.leanPitch = 0
		self.bankRoll = 0
		self.warpYaw = 0
	else
		self.leanPitch += (pitchT - self.leanPitch) * smoothA
		self.bankRoll += (bankT - self.bankRoll) * smoothA
		self.warpYaw += (warpT - self.warpYaw) * (1 - math.exp(-Config.warp.smoothRate * stepDt))
	end

	if self.gait then
		local wepW = if AnimBridge then AnimBridge.getOverrideWeight(self.character) else 0
		local gaitState = {
			airborne = airborne,
			crouching = self.crouching,
			prone = self.prone,
			sprinting = self.sprinting,
			flatVel = flatVel,
			moveDir = moveDir,
			slopeGrade = self.slopeGrade,
			leanPitch = self.leanPitch,
			bankRoll = self.bankRoll,
			warpYaw = self.warpYaw,
			aimYaw = self.aimYaw,
			aimPitch = self.aimPitch,
			waistYawShare = (clk and clk.waistYawShare) or 0.52,
			waistPitchShare = (clk and clk.waistPitchShare) or 0.38,
			firearmUpperLock = self.firearmUpperLock == true,
			activeClip = if self.mm then self.mmTargetClip else nil,
			braking = self.braking == true,
			brakeDecel = self.brakeDecelRate,
			turning = self.turnActive or (self.turnTargetYaw ~= nil),
			idle = (not airborne) and (not steering) and (not self.braking) and (not self.turnActive) and (self.turnTargetYaw == nil) and speed < Config.blend.moveDeadzone,
			weaponOverride = wepW,
			combatStance = self.character:GetAttribute('DuelCombatStance') == true,
			combatSwing = self.character:GetAttribute('DuelActionLocked') == true,
			onStep = if self.footsteps and not self.prone then function(hitPos, normal, material, intensity, side)
				self.footsteps:playStep(hitPos, normal, material, intensity, side)
			end else nil,
		}
		if self.fullRetarget then
			self.gait:stepRetarget(stepDt, gaitState)
		else
			self.gait:step(stepDt, gaitState)
		end
	else
		-- Apply offset cleanly without accumulating if Animator skipped overwriting Transform this frame.
		local function applyDelta(key, joint, offset)
			if not joint or not joint.IsKinematic then return end
			local base = joint.Transform
			local prevWritten = self.lastWritten[key]
			local prevOffset = self.lastOffsets[key]
			if prevWritten and prevOffset and (base.Position - prevWritten.Position).Magnitude < 1e-4 then
				local dot = math.clamp(base.LookVector:Dot(prevWritten.LookVector), -1, 1)
				if dot > 0.9999 then
					base = base * prevOffset:Inverse()
				end
			end
			local finalCF = base * offset
			joint.Transform = finalCF
			self.lastOffsets[key] = offset
			self.lastWritten[key] = finalCF
		end

		applyDelta('Root', self.joints.Root, CFrame.new(0, -self.pelvisDrop, 0) * CFrame.Angles(self.leanPitch * 0.3, self.warpYaw, self.bankRoll * 0.5))
		applyDelta('Waist', self.joints.Waist, CFrame.Angles(self.leanPitch * 0.7, -self.warpYaw * 0.75, self.bankRoll * 0.5))
		applyDelta('Neck', self.joints.Neck, CFrame.Angles(-self.leanPitch * 0.45, -self.warpYaw * 0.2, -self.bankRoll * 0.55))
	end

	-- Guaranteed post-ALS weapon pose & animation blend on the exact same PreSimulation frame.
	if AnimBridge then
		AnimBridge.applyAfterALS(self.character, stepDt)
	end

end

return ClipMixer
