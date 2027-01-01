--!strict
-- Joint collection, pose capture, cubic crossfade blending, carry loops, and PreSimulation pose driver.
local WeaponsFolder = script.Parent
local AnimData = require(WeaponsFolder:WaitForChild('AnimData'))


local PoseDriver = {}

local function easeInOutCubic(t)
	t = math.clamp(t, 0, 1)
	if t < 0.5 then
		return 4 * t * t * t
	end
	local f = -2 * t + 2
	return 1 - (f * f * f) * 0.5
end

function PoseDriver.isAirborne(humanoid)
	local st = humanoid:GetState()
	return (humanoid.FloorMaterial == Enum.Material.Air)
		or (st == Enum.HumanoidStateType.Jumping)
		or (st == Enum.HumanoidStateType.Freefall)
end

function PoseDriver.collectJoints(self)
	for _, b in AnimData.BONES do
		local j = self.character:FindFirstChild(b, true)
		if j and j:IsA('AnimationConstraint') then
			self.joints[b] = j
		end
	end
	if not self.joints.RightShoulder then
		task.spawn(function()
			local t0 = os.clock()
			while not self.destroyed and os.clock() - t0 < 4 do
				local okAll = true
				for _, b in AnimData.BONES do
					if not self.joints[b] then
						local j = self.character:FindFirstChild(b, true)
						if j and j:IsA('AnimationConstraint') then
							self.joints[b] = j
						else
							okAll = false
						end
					end
				end
				if okAll then break end
				task.wait(0.1)
			end
		end)
	end
end

function PoseDriver.captureLivePose(self, outTable)
	for _, b in AnimData.BONES do
		local j = self.joints[b]
		if j and j.Parent and j.IsKinematic then
			outTable[b] = j.Transform
		else
			outTable[b] = CFrame.identity
		end
	end
end

function PoseDriver.beginBlendIn(self, dur, fullBody)
	PoseDriver.captureLivePose(self, self.blendFromPose)
	self.blendInElapsed = 0
	self.blendInDur = dur or 0.12
	self.blendOutActive = false
	self.curFullBody = fullBody == true
	self.lastAttackFullBody = self.curFullBody
	self.lowerBodyBlend = if fullBody == true then 1.0 else (self.overrideWeight or 0.0)
	self.lastAttackLowerBlend = self.lowerBodyBlend
end

function PoseDriver.beginBlendOut(self, dur)
	for _, b in AnimData.BONES do
		self.blendOutFromPose[b] = self.lastPose[b] or (self.joints[b] and self.joints[b].Transform) or CFrame.identity
	end
	self.lastAttackLowerBlend = self.lowerBodyBlend
	self.blendOutActive = true
	self.blendOutElapsed = 0
	self.blendOutDur = dur or 0.26
end

function PoseDriver.setupToolPoses(self, wId)
	table.clear(self.holdBuf)
	local readyKey = ({ Greatsword = 'READY_2H', Warhammer = 'READY_HEAVY', Halberd = 'READY_POLE', TwinKatanas = 'READY_TWIN' })[wId]
	local readyName = readyKey and AnimData.resolve(wId, readyKey)
	local readyPose = (readyName and AnimData.READY and AnimData.READY[readyName]) or AnimData.HOLD_POSES[wId]
	if readyPose then
		AnimData.poseToTransforms(readyPose, self.holdBuf)
	end
	table.clear(self.holdWalkBuf)
	local hwp = AnimData.HOLD_WALK_POSES and AnimData.HOLD_WALK_POSES[wId]
	if hwp then
		AnimData.poseToTransforms(hwp, self.holdWalkBuf)
		self.holdWalkMask = AnimData.HOLD_WALK_BONES and AnimData.HOLD_WALK_BONES[wId] or nil
	else
		-- Default mask keeps upper body locked on weapon while releasing legs to ALS on movement.
		local hp = AnimData.HOLD_POSES[wId] or readyPose
		if hp then
			AnimData.poseToTransforms(hp, self.holdWalkBuf)
			-- Preserve READY torso orientation when walking hands Root back to ALS, keeping heavy weapons trailing behind.
			if readyPose and self.holdWalkBuf.Waist then
				local ry = math.rad(readyPose.RootYaw or 0)
				local rp = math.rad(readyPose.RootPitch or 0)
				local rr = math.rad(readyPose.RootRoll or 0)
				self.holdWalkBuf.Waist = CFrame.Angles(rp, ry, rr) * self.holdWalkBuf.Waist
			end
		end
		self.holdWalkMask = {
			Waist = true, Neck = true,
			RightShoulder = true, RightElbow = true, RightWrist = true,
			LeftShoulder = true, LeftElbow = true, LeftWrist = true,
		}
	end
	self.holdWalkAlpha = 0
	self.carryTime = 0
	self.carryWalkTime = 0
	local idleName = AnimData.VARIANTS and AnimData.VARIANTS[wId] and AnimData.VARIANTS[wId].IDLE
	local walkName = AnimData.VARIANTS and AnimData.VARIANTS[wId] and AnimData.VARIANTS[wId].WALK
	self.carryIdleClip = if idleName and AnimData.CLIPS[idleName] and AnimData.CLIPS[idleName].frames then idleName else nil
	self.carryWalkClip = if walkName and AnimData.CLIPS[walkName] and AnimData.CLIPS[walkName].frames then walkName else nil
	if self.carryIdleClip then
		AnimData.sampleClip(self.carryIdleClip, 0, self.holdBuf, wId)
	end
	if self.carryWalkClip then
		AnimData.sampleClip(self.carryWalkClip, 0, self.sampleBuf, wId)
		for _, b in AnimData.BONES do
			if not AnimData.LOWER_BODY[b] then
				self.holdWalkBuf[b] = self.sampleBuf[b]
			end
		end
		-- Keep left arm and legs driven by ALS while moving.
		self.holdWalkMask = {
			Waist = true, Neck = true,
			RightShoulder = true, RightElbow = true, RightWrist = true,
		}
	end
end

function PoseDriver.clearToolPoses(self)
	self.holdWeight = 0
	self.holdWalkMask = nil
	self.carryIdleClip = nil
	self.carryWalkClip = nil
	self.carryTime = 0
	self.carryWalkTime = 0
end

-- Runs deterministically right after ALS + ProceduralGait on the exact same PreSimulation frame!
function PoseDriver.applyAnimPose(self, dt)
	if self.destroyed or not self.character.Parent or self.humanoid.Health <= 0 then return end
	if self.character:GetAttribute('DuelLockedOn') == true or self.character:GetAttribute('SurvivalDuelLockedOn') == true then return end
	local activeMode = self.character:GetAttribute('ActiveRagdollMode')
	local ragState = self.character:GetAttribute('RagdollState')
	local downed = self.character:GetAttribute('SurvivalDownedState')
	local blocked = (activeMode ~= nil and activeMode ~= 'ActiveWalk')
		or (ragState ~= nil and ragState ~= 'ActiveWalk')
		or self.character:GetAttribute('RagdollStaggering') == true
		or (type(downed) == 'string' and downed ~= '' and downed ~= 'None')
	if blocked then
		self.overrideWeight = 0
		self.holdWeight = 0
		self.character:SetAttribute('WeaponOverrideWeight', 0)
		return
	end

	-- A lower cap drops real time below 20 fps and draws the weapon in slow motion
	local stepDt = math.min(dt, 0.1)

	-- Keep locomotion carry alpha live even during attacks so blend-out lands on the true state.
	local targetHold = 0
	local hasWalkHold = self.holdWalkMask ~= nil
	local vel = self.hrp.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local moveMag = self.humanoid.MoveDirection.Magnitude
	local isMoving = (moveMag > 0.12) or (flatSpeed > 1.8 and not self.attacking)
	local targetWalkAlpha = if hasWalkHold and (moveMag > 0.12 or (flatSpeed > 1.8 and not self.attacking)) then 1 else 0
	self.holdWalkAlpha += (targetWalkAlpha - self.holdWalkAlpha) * (1 - math.exp(-7.5 * stepDt))
	if self.equippedTool and self.weaponId and AnimData.HOLD_POSES[self.weaponId] then
		if hasWalkHold then
			targetHold = if PoseDriver.isAirborne(self.humanoid) then 0.35 else 1.0
		elseif AnimData.HOLD_WEIGHT_2H then
			-- Exported holds keep arms locked to weapon grip at full weight so the off-hand stays seated.
			local movingFast = moveMag > 0.2 and flatSpeed > 14
			targetHold = if PoseDriver.isAirborne(self.humanoid) then AnimData.HOLD_WEIGHT_2H.air
				elseif movingFast then AnimData.HOLD_WEIGHT_2H.sprint
				else AnimData.HOLD_WEIGHT_2H.idle
		else
			local movingFast = moveMag > 0.2 and flatSpeed > 14
			targetHold = if PoseDriver.isAirborne(self.humanoid) then 0.22 elseif movingFast then 0.42 else 0.88
		end
	end
	if self.character:GetAttribute('SurvivalProneToggled') == true then
		targetHold = 0
	end
	self.holdWeight += (targetHold - self.holdWeight) * (1 - math.exp(-7.5 * stepDt))

	-- Advance looping shoulder-carry clips outside attacks so blend-out lands on live carry pose.
	if not self.attacking then
		if self.carryIdleClip then
			local ic = AnimData.CLIPS[self.carryIdleClip]
			if ic and ic.dur and ic.dur > 0 then
				self.carryTime = (self.carryTime + stepDt) % ic.dur
				AnimData.sampleClip(self.carryIdleClip, self.carryTime, self.holdBuf, self.weaponId)
			end
		end
		if self.carryWalkClip then
			local wc = AnimData.CLIPS[self.carryWalkClip]
			if wc and wc.dur and wc.dur > 0 then
				self.carryWalkTime = (self.carryWalkTime + stepDt) % wc.dur
				AnimData.sampleClip(self.carryWalkClip, self.carryWalkTime, self.sampleBuf, self.weaponId)
				for _, b in AnimData.BONES do
					if not AnimData.LOWER_BODY[b] then
						self.holdWalkBuf[b] = self.sampleBuf[b]
					end
				end
			end
		end
	end

	-- 1. Active combat clip (smooth easeInOutCubic blend-in + continuous lower-body walk blend).
	if self.attacking and self.animClipName then
		AnimData.sampleClip(self.animClipName, self.animTime, self.sampleBuf, self.weaponId)
		local inAlpha = if self.blendInDur > 1e-4 then easeInOutCubic(self.blendInElapsed / self.blendInDur) else 1
		if self.blendInElapsed < self.blendInDur then
			self.blendInElapsed += stepDt
		end
		-- Keep full-body v3 footwork/steps active on every attack, even when holding WASD.
		local targetLower = 1.0
		self.lowerBodyBlend += (targetLower - self.lowerBodyBlend) * (1 - math.exp(-10.0 * stepDt))
		self.overrideWeight = inAlpha * self.lowerBodyBlend
		self.lastAttackFullBody = (self.lowerBodyBlend > 0.35)
		self.character:SetAttribute('WeaponOverrideWeight', self.overrideWeight)

		for _, b in AnimData.BONES do
			local j = self.joints[b]
			local targetCF = self.sampleBuf[b]
			if j and j.Parent and j.IsKinematic and targetCF then
				local liveCF = j.Transform
				if AnimData.LOWER_BODY[b] then
					-- Blend from captured pre-attack/chained leg pose to avoid flashing ALS walk between combos.
					local fromCF = self.blendFromPose[b] or liveCF
					j.Transform = fromCF:Lerp(targetCF, inAlpha * self.lowerBodyBlend)
				else
					local fromCF = self.blendFromPose[b] or liveCF
					j.Transform = fromCF:Lerp(targetCF, inAlpha)
				end
				self.lastPose[b] = j.Transform
			end
		end
		return
	end

	-- 2. Smooth blend-out after attack finishes (returns gracefully to ready/walk hold or ALS!).
	if self.blendOutActive then
		self.blendOutElapsed += stepDt
		local u = math.clamp(self.blendOutElapsed / math.max(0.05, self.blendOutDur), 0, 1)
		local e = easeInOutCubic(u)
		local remain = 1 - e
		local lbRemain = (self.lastAttackLowerBlend or 0) * remain
		self.lowerBodyBlend = lbRemain
		self.overrideWeight = lbRemain
		self.character:SetAttribute('WeaponOverrideWeight', self.overrideWeight)

		for _, b in AnimData.BONES do
			local j = self.joints[b]
			if j and j.Parent and j.IsKinematic then
				local baseCF = j.Transform
				local holdCF = self.holdBuf[b]
				if holdCF and self.holdWeight > 0.01 then
					if self.holdWalkMask and self.holdWalkAlpha > 0.01 then
						if self.holdWalkMask[b] and self.holdWalkBuf[b] then
							baseCF = baseCF:Lerp(holdCF:Lerp(self.holdWalkBuf[b], self.holdWalkAlpha), self.holdWeight)
						else
							baseCF = baseCF:Lerp(holdCF, self.holdWeight * (1 - self.holdWalkAlpha))
						end
					else
						baseCF = baseCF:Lerp(holdCF, self.holdWeight)
					end
				end
				local fromCF = self.blendOutFromPose[b] or baseCF
				if AnimData.LOWER_BODY[b] then
					j.Transform = baseCF:Lerp(fromCF, lbRemain)
				else
					j.Transform = fromCF:Lerp(baseCF, e)
				end
				self.lastPose[b] = j.Transform
			end
		end
		if u >= 1 then
			self.blendOutActive = false
			self.overrideWeight = 0
			self.lowerBodyBlend = 0
			self.lastAttackLowerBlend = 0
			self.character:SetAttribute('WeaponOverrideWeight', 0)
		end
		return
	end

	-- 3. Calm athletic weapon carry hold (crossfades idle <-> walk carry when defined; keeps ALS legs & free arm alive).
	self.overrideWeight = 0
	self.character:SetAttribute('WeaponOverrideWeight', 0)
	if self.holdWeight > 0.01 and self.equippedTool then
		local wa = self.holdWalkAlpha
		for b, holdCF in self.holdBuf do
			local j = self.joints[b]
			if j and j.Parent and j.IsKinematic then
				local w = self.holdWeight
				if self.holdWalkMask and wa > 0.01 then
					if self.holdWalkMask[b] and self.holdWalkBuf[b] then
						local blended = holdCF:Lerp(self.holdWalkBuf[b], wa)
						j.Transform = j.Transform:Lerp(blended, w)
					else
						-- Fade non-masked bones (e.g. left arm on 1H shoulder carry) cleanly back to ALS swing
						j.Transform = j.Transform:Lerp(holdCF, w * (1 - wa))
					end
				else
					j.Transform = j.Transform:Lerp(holdCF, w)
				end
				self.lastPose[b] = j.Transform
			end
		end
	end
end

return PoseDriver

