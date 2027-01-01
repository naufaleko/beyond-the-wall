--!strict
-- Track loading, avatar clip resolution, transitions, joint collection, and pause/resume for ALSController.
local Clips = require(script.Parent:WaitForChild('Clips'))
local Config = require(script.Parent:WaitForChild('Config'))

local AnimationRig = {}

local LOOP_KEYS = {
	'Idle', 'Walk_Fwd', 'Run_Fwd', 'Run_Bwd', 'Sprint_Fwd', 'Strafe_L', 'Strafe_R',
	'Crouch_Idle', 'Crouch_Walk_F', 'Crouch_Walk_B', 'Crouch_Walk_L', 'Crouch_Walk_R',
	'Prone_Idle', 'Prone_Crawl_F', 'Prone_Crawl_B', 'Prone_Rifle_IdleAim', 'Prone_Rifle_Crawl',
	'FallLoop',
}

local MM_EXTRA_KEYS = { 'StopPlant', 'Turn_L90', 'Turn_R90' }
local MM_ALIAS_KEYS = {
	{ key = 'Walk_Bwd', source = 'Walk_Fwd', looped = true },
}

local DEFAULT_AVATAR_IDS = {
	Idle     = 'http://www.roblox.com/asset/?id=507766388',
	Walk_Fwd = 'http://www.roblox.com/asset/?id=507777826',
	Run_Fwd  = 'http://www.roblox.com/asset/?id=507767714',
	JumpStart = 'http://www.roblox.com/asset/?id=507765000',
	FallLoop = 'http://www.roblox.com/asset/?id=507767968',
}

local function readAvatarAnimId(animate, folderName, childNames, fallback)
	if animate then
		local folder = animate:FindFirstChild(folderName)
		if folder then
			for _, name in childNames do
				local anim = folder:FindFirstChild(name)
				if anim and anim:IsA('Animation') and anim.AnimationId ~= '' then
					return anim.AnimationId
				end
			end
			local first = folder:FindFirstChildWhichIsA('Animation')
			if first and first.AnimationId ~= '' then
				return first.AnimationId
			end
		end
	end
	return fallback
end

AnimationRig.LOOP_KEYS = LOOP_KEYS
AnimationRig.MM_EXTRA_KEYS = MM_EXTRA_KEYS
AnimationRig.MM_ALIAS_KEYS = MM_ALIAS_KEYS

function AnimationRig.collectJoints(self)
	self.joints.Root = self.character:FindFirstChild('Root', true)
	self.joints.Waist = self.character:FindFirstChild('Waist', true)
	self.joints.Neck = self.character:FindFirstChild('Neck', true)
	if not self.joints.Root or not self.joints.Waist then
		task.spawn(function()
			local t0 = os.clock()
			while not self.destroyed and os.clock() - t0 < 5 do
				self.joints.Root = self.character:FindFirstChild('Root', true)
				self.joints.Waist = self.character:FindFirstChild('Waist', true)
				self.joints.Neck = self.character:FindFirstChild('Neck', true)
				if self.joints.Root and self.joints.Waist then break end
				task.wait(0.1)
			end
		end)
	end
end

function AnimationRig.captureAvatarIds(self)
	local animate = self.character:FindFirstChild('Animate')
	self.avatarIds = {
		Idle      = readAvatarAnimId(animate, 'idle', { 'Animation1', 'Animation2' }, DEFAULT_AVATAR_IDS.Idle),
		Walk_Fwd  = readAvatarAnimId(animate, 'walk', { 'WalkAnim' }, DEFAULT_AVATAR_IDS.Walk_Fwd),
		Run_Fwd   = readAvatarAnimId(animate, 'run', { 'RunAnim' }, DEFAULT_AVATAR_IDS.Run_Fwd),
		JumpStart = readAvatarAnimId(animate, 'jump', { 'JumpAnim' }, DEFAULT_AVATAR_IDS.JumpStart),
		FallLoop  = readAvatarAnimId(animate, 'fall', { 'FallAnim' }, DEFAULT_AVATAR_IDS.FallLoop),
	}
end

function AnimationRig.resolveClipId(self, key)
	-- Motion Matching (Option 1) always uses the full 18 Blender ALS clip library.
	if not self.useMotionMatching and self.fullRetarget and self.avatarIds[key] then
		return self.avatarIds[key]
	end
	local spec = Clips[key]
	if not spec then return nil end
	return 'rbxassetid://' .. tostring(spec.id)
end

function AnimationRig.disableDefaultAnimate(self)
	local animate = self.character:FindFirstChild('Animate')
	if animate and animate:IsA('BaseScript') then
		animate.Enabled = false
	end
	for _, tr in self.animator:GetPlayingAnimationTracks() do
		tr:Stop(0)
	end
end

function AnimationRig.loadTracks(self)
	for _, key in LOOP_KEYS do
		local spec = Clips[key]
		if spec then
			local animId = AnimationRig.resolveClipId(self, key)
			if not animId then continue end
			local anim = Instance.new('Animation')
			anim.AnimationId = animId
			local ok, tr = pcall(function()
				return self.animator:LoadAnimation(anim)
			end)
			if ok and tr then
				tr.Priority = spec.prio
				tr.Looped = true
				local initW = if key == 'Idle' then 1.0 else Config.blend.minWeight
				local okPlay = pcall(function() tr:Play(spec.fade, initW, 1.0) end)
				if okPlay then
					self.tracks[key] = tr
					self.weights[key] = initW
				end
			end
		end
	end
	if self.useMotionMatching then
		for _, key in MM_EXTRA_KEYS do
			local spec = Clips[key]
			if spec then
				local animId = AnimationRig.resolveClipId(self, key)
				if not animId then continue end
				local anim = Instance.new('Animation')
				anim.AnimationId = animId
				local ok, tr = pcall(function()
					return self.animator:LoadAnimation(anim)
				end)
				if ok and tr then
					tr.Priority = spec.prio
					tr.Looped = false
					local okPlay = pcall(function() tr:Play(0.05, Config.blend.minWeight, 1.0) end)
					if okPlay then
						self.tracks[key] = tr
						self.weights[key] = Config.blend.minWeight
					end
				end
			end
		end
		-- Load alias tracks (e.g. Walk_Bwd plays Walk_Fwd in reverse for calm backward walking).
		for _, alias in MM_ALIAS_KEYS do
			local spec = Clips[alias.source]
			if spec then
				local anim = Instance.new('Animation')
				anim.AnimationId = 'rbxassetid://' .. tostring(spec.id)
				local ok, tr = pcall(function()
					return self.animator:LoadAnimation(anim)
				end)
				if ok and tr then
					tr.Priority = spec.prio
					tr.Looped = alias.looped
					local okPlay = pcall(function() tr:Play(0.08, Config.blend.minWeight, -0.85) end)
					if okPlay then
						self.tracks[alias.key] = tr
						self.weights[alias.key] = Config.blend.minWeight
					end
				end
			end
		end
	end
	local alsIds = {}
	for _, tr in self.tracks do
		alsIds[tr.Animation.AnimationId] = true
	end
	for _, tr in self.animator:GetPlayingAnimationTracks() do
		if not alsIds[tr.Animation.AnimationId] then
			pcall(function() tr:Stop(0) end)
		end
	end
end

function AnimationRig.playTransition(self, key, speed)
	local spec = Clips[key]
	if not spec then return end
	if self.transTrack and self.transTrack.IsPlaying then
		pcall(function() self.transTrack:Stop(0.06) end)
	end
	local animId = AnimationRig.resolveClipId(self, key)
	if not animId then return end
	local anim = Instance.new('Animation')
	anim.AnimationId = animId
	local ok, tr = pcall(function()
		return self.animator:LoadAnimation(anim)
	end)
	if ok and tr then
		tr.Priority = spec.prio
		tr.Looped = false
		pcall(function() tr:Play(spec.fade, 1.0, math.clamp(speed or 1.0, 0.5, 1.8)) end)
		self.transTrack = tr
	end
end

function AnimationRig.setPaused(self, paused)
	if self.paused == paused then return end
	self.paused = paused
	if paused then
		if self.transTrack and self.transTrack.IsPlaying then
			pcall(function() self.transTrack:Stop(0.06) end)
		end
		-- Stop ALS loop tracks fully so their keyframe poses never fight ProceduralFootIK during Limp/Stumble
		for key, tr in self.tracks do
			pcall(function() tr:Stop(0.10) end)
			self.weights[key] = Config.blend.minWeight
		end
		self.leanPitch = 0
		self.bankRoll = 0
		self.slopePitch = 0
		self.slopeGrade = 0
		self.warpYaw = 0
		self.aimYaw = 0
		self.aimPitch = 0
		self.turnTargetYaw = nil
		self.turnActive = false
		self.turnClip = nil
		self.turnTimer = 0
		self.character:SetAttribute('ALSTurning', false)
		self.pelvisDrop = 0
		self.peakSpeed = 0
		self.braking = false
		self.brakeSpeed = 0
		self.brakeForceStopPlant = false
		self.wasSteering = false
		if self.brakeLV then self.brakeLV.Enabled = false end
		table.clear(self.lastOffsets)
		table.clear(self.lastWritten)
		if self.gait then
			self.gait:reset()
		end
		if self.mm then
			self.mm:reset()
			self.mmTargetClip = 'Idle'
		end
		self.humanoid.CameraOffset = Vector3.zero
		-- Release camera-lock AutoRotate so Stumble/Limp/Crawl can rotate toward movement normally
		if self.useCameraLock and self.character:GetAttribute('DuelLockedOn') ~= true and self.character:GetAttribute('ShdFirearmEquipped') ~= true then
			self.humanoid.AutoRotate = true
		end
	else
		if self.useCameraLock then
			self.humanoid.AutoRotate = false
		end
		-- Re-disable default Animate and stop any stray non-ALS tracks.
		local animate = self.character:FindFirstChild('Animate')
		if animate and animate:IsA('BaseScript') then
			animate.Enabled = false
		end
		local alsIds = {}
		for key, tr in self.tracks do
			alsIds[tr.Animation.AnimationId] = true
			-- Replay tracks that are stopped or still fading out from Stop(0.10) on fast ragdoll -> get-up cycles
			if not tr.IsPlaying or tr.WeightTarget <= 0.0001 then
				local initW = if key == 'Idle' then 1.0 else Config.blend.minWeight
				local initSpeed = if key == 'Walk_Bwd' then -0.85 else 1.0
				pcall(function() tr:Play(0.14, initW, initSpeed) end)
				self.weights[key] = initW
			end
		end
		for _, tr in self.animator:GetPlayingAnimationTracks() do
			if not alsIds[tr.Animation.AnimationId] then
				pcall(function() tr:Stop(0.05) end)
			end
		end
	end
end

return AnimationRig
