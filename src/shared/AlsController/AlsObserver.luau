--!strict
-- Foot solve for other players' characters. Their animation tracks replicate, but the owner's solved legs do not,
-- so the same solver runs here on a state rebuilt from root velocity and the playing tracks.
local Clips = require(script.Parent:WaitForChild('Clips'))
local Config = require(script.Parent:WaitForChild('Config'))
local ProceduralGait = require(script.Parent:WaitForChild('ProceduralGait'))
local WeaponAnimations = require(script.Parent.Parent:WaitForChild('WeaponAnimations'))

local AlsObserver = {}
AlsObserver.__index = AlsObserver

local WALK_STOP_RATIO = 0.6
local STOP_CLIP_WEIGHT = 0.15
local PEAK_RECOVER_RATE = 4.0

local function assetNumber(animationId)
	return tonumber(string.match(animationId, '%d+'))
end

local CLIP_BY_ID = {}
for key, spec in Clips do
	CLIP_BY_ID[spec.id] = key
end
local DUEL_STANCE_IDS = {}
for key, clip in WeaponAnimations.Clips do
	if string.find(key, '^GS_DuelStance') then
		DUEL_STANCE_IDS[clip.RightAssetId] = true
		DUEL_STANCE_IDS[clip.LeftAssetId] = true
	end
end

function AlsObserver.new(character)
	local self = setmetatable({}, AlsObserver)
	self.character = character
	self.root = character:WaitForChild('HumanoidRootPart')
	self.animator = character:WaitForChild('Humanoid'):WaitForChild('Animator')
	self.gait = ProceduralGait.new(character, Config.proceduralGait)
	self.active = false
	self.braking = false
	self.brakeDecel = Config.stopBrake.walkDecelRate
	self.brakeLow = 0
	self.peak = 0
	self.stopWeight = 0
	return self
end

function AlsObserver:_readTracks()
	local clip, clipWeight, stopWeight, duelStance = nil, 0.05, 0, false
	for _, track in self.animator:GetPlayingAnimationTracks() do
		local animation = track.Animation
		local id = animation and assetNumber(animation.AnimationId)
		if not id then
			continue
		end
		local weight = track.WeightCurrent
		if DUEL_STANCE_IDS[id] and weight > 0.1 then
			duelStance = true
		end
		local key = CLIP_BY_ID[id]
		if key == 'Walk_Fwd' and track.Speed < 0 then
			key = 'Walk_Bwd'
		end
		if key == 'StopPlant' then
			stopWeight = math.max(stopWeight, weight)
		end
		if key and weight > clipWeight then
			clip, clipWeight = key, weight
		end
	end
	return clip, stopWeight, duelStance
end

function AlsObserver:_updateBraking(dt, speed, stopWeight)
	local brake = Config.stopBrake
	if self.braking then
		self.brakeLow = math.min(self.brakeLow, speed)
		-- Gaining speed again means the owner kept moving: this was a slowdown, not a stop
		if speed <= 0.7 or speed > self.brakeLow * 1.15 + 0.5 then
			self.braking = false
			self.peak = speed
		end
	else
		self.peak = if speed > self.peak then speed else self.peak + (speed - self.peak) * (1 - math.exp(-PEAK_RECOVER_RATE * dt))
		local stopClipStarted = stopWeight >= STOP_CLIP_WEIGHT and self.stopWeight < STOP_CLIP_WEIGHT
		if stopClipStarted and speed > 1 then
			self.braking = true
			self.brakeDecel = brake.sprintDecelRate
		elseif self.peak > 2.5 and self.peak < brake.sprintMinSpeed and speed > 0.7 and speed < self.peak * WALK_STOP_RATIO then
			self.braking = true
			self.brakeDecel = brake.walkDecelRate
		end
		self.brakeLow = speed
	end
	self.stopWeight = stopWeight
end

function AlsObserver:step(dt, airborne, velocity)
	local stepDt = math.clamp(dt, 1 / 240, 0.1)
	local raw = velocity or self.root.AssemblyLinearVelocity
	local flatVel = Vector3.new(raw.X, 0, raw.Z)
	local speed = flatVel.Magnitude
	local clip, stopWeight, duelStance = self:_readTracks()
	self:_updateBraking(stepDt, speed, stopWeight)

	local prone = clip ~= nil and string.find(clip, '^Prone') ~= nil
	local crouching = clip ~= nil and string.find(clip, '^Crouch') ~= nil
	local turning = clip == 'Turn_L90' or clip == 'Turn_R90'
	local moving = not self.braking and speed >= 1.5
	self.active = true
	self.gait:stepRetarget(stepDt, {
		legsOnly = true,
		airborne = airborne,
		crouching = crouching,
		prone = prone,
		sprinting = clip == 'Sprint_Fwd',
		flatVel = flatVel,
		moveDir = if moving then flatVel.Unit else Vector3.zero,
		activeClip = clip,
		braking = self.braking,
		brakeDecel = self.brakeDecel,
		turning = turning,
		idle = not airborne and not moving and not self.braking and not turning and speed < Config.blend.moveDeadzone,
		combatStance = duelStance,
		combatSwing = false,
	})
end

-- Gives the legs back to the plain animation, for example beyond the distance limit or while ragdolled.
function AlsObserver:release()
	if self.active then
		self.active = false
		self.braking = false
		self.peak = 0
		self.gait:reset()
	end
end

function AlsObserver:destroy()
	self.gait:destroy()
end

return AlsObserver
