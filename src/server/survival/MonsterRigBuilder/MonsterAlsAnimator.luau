--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local MonsterAnimations = require(SurvivalShared:WaitForChild("MonsterAnimations"))

export type MonsterAlsController = {
	Animator: Animator,
	SpeciesId: string,
	IsBipedal: boolean,
	Tracks: { [string]: AnimationTrack },
	ActiveActionKey: string?,
	LastTelegraph: string,
	LastWendigoPose: string,
	LastActionPose: string,
	Initialized: boolean,
	IsReady: boolean,
}

local PRIORITY_MAP: { [string]: Enum.AnimationPriority } = {
	Movement = Enum.AnimationPriority.Movement,
	Action = Enum.AnimationPriority.Action,
	Action2 = Enum.AnimationPriority.Action2,
	Action3 = Enum.AnimationPriority.Action3,
	Action4 = Enum.AnimationPriority.Action4,
}

local REQUIRED_KEYS = { "Idle", "Walk", "Run", "TurnL", "TurnR", "Attack1", "Attack2", "Attack3", "Stagger" }

local MonsterAlsAnimator = {}

local function loadTrack(animator: Animator, speciesId: string, actionKey: string): AnimationTrack?
	local def = MonsterAnimations.GetSpeciesClip(speciesId, actionKey)
	if not def or def.AssetId <= 0 then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.Name = speciesId .. "_" .. actionKey
	anim.AnimationId = "rbxassetid://" .. tostring(def.AssetId)
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	anim:Destroy()
	if not ok or not track then
		return nil
	end
	track.Looped = def.Looped
	track.Priority = PRIORITY_MAP[def.Priority] or Enum.AnimationPriority.Movement
	return track
end

function MonsterAlsAnimator.Create(animator: Animator, speciesId: string, isBipedal: boolean): MonsterAlsController
	local ctrl: MonsterAlsController = {
		Animator = animator,
		SpeciesId = speciesId,
		IsBipedal = isBipedal,
		Tracks = {},
		ActiveActionKey = nil,
		LastTelegraph = "None",
		LastWendigoPose = "None",
		LastActionPose = "None",
		Initialized = false,
		IsReady = false,
	}

	if not MonsterAnimations.HasSpeciesClips(speciesId) then
		return ctrl
	end

	local allLoaded = true
	for _, actionKey in REQUIRED_KEYS do
		local track = loadTrack(animator, speciesId, actionKey)
		if track then
			ctrl.Tracks[actionKey] = track
		else
			allLoaded = false
		end
	end

	if allLoaded and ctrl.Tracks["Idle"] and ctrl.Tracks["Walk"] and ctrl.Tracks["Run"] then
		ctrl.Tracks["Idle"]:Play(0.1, 1.0, 1.0)
		ctrl.Tracks["Walk"]:Play(0.1, 0.001, 1.0)
		ctrl.Tracks["Run"]:Play(0.1, 0.001, 1.0)
		if ctrl.Tracks["TurnL"] then
			ctrl.Tracks["TurnL"]:Play(0.1, 0.001, 1.0)
		end
		if ctrl.Tracks["TurnR"] then
			ctrl.Tracks["TurnR"]:Play(0.1, 0.001, 1.0)
		end
		ctrl.Initialized = true
		ctrl.IsReady = true
	end

	return ctrl
end

local function triggerActionClip(ctrl: MonsterAlsController, actionKey: string, speedScale: number?)
	local track = ctrl.Tracks[actionKey]
	if not track then
		return
	end
	if ctrl.ActiveActionKey and ctrl.ActiveActionKey ~= actionKey then
		local prev = ctrl.Tracks[ctrl.ActiveActionKey]
		if prev and prev.IsPlaying then
			prev:Stop(0.12)
		end
	end
	local def = MonsterAnimations.GetSpeciesClip(ctrl.SpeciesId, actionKey)
	local fadeIn = if def then def.FadeInSec else 0.08
	track:Play(fadeIn, 1.0, speedScale or 1.0)
	ctrl.ActiveActionKey = actionKey
end

local function getWendigoActionKey(wendigoPose: string): string?
	if wendigoPose == "RakeWindup" then
		return "Attack1"
	elseif wendigoPose == "ShriekRoar" then
		return "Attack2"
	elseif wendigoPose == "PounceCrawlWindup" then
		return "Attack3"
	end
	return nil
end

function MonsterAlsAnimator.StopAll(ctrl: MonsterAlsController)
	for _, track in ctrl.Tracks do
		if track.IsPlaying then
			track:Stop(0.16)
		end
	end
	ctrl.ActiveActionKey = nil
end

function MonsterAlsAnimator.Step(
	ctrl: MonsterAlsController,
	moveSpeed: number,
	walkSpeedRef: number,
	runSpeedRef: number,
	yawRateRad: number,
	telegraphState: string,
	wendigoPose: string,
	actionPose: string,
	isStaggered: boolean,
	isRagdollOrDead: boolean
)
	if not ctrl.IsReady then
		return
	end

	if isRagdollOrDead then
		MonsterAlsAnimator.StopAll(ctrl)
		return
	end

	local idleTrack = ctrl.Tracks["Idle"]
	local walkTrack = ctrl.Tracks["Walk"]
	local runTrack = ctrl.Tracks["Run"]
	if not idleTrack.IsPlaying then
		idleTrack:Play(0.18, 1.0, 1.0)
	end
	if not walkTrack.IsPlaying then
		walkTrack:Play(0.18, 0.001, 1.0)
	end
	if not runTrack.IsPlaying then
		runTrack:Play(0.18, 0.001, 1.0)
	end

	-- Smooth 3-way ALS locomotion blending: Idle <-> Walk <-> Run + dominant TurnL/TurnR on pivots
	local walkRef = math.max(2.0, walkSpeedRef)
	local runRef = math.max(walkRef + 2.0, runSpeedRef)
	local walkBlend = math.clamp(moveSpeed / walkRef, 0.0, 1.0)
	local runBlend = math.clamp((moveSpeed - walkRef) / (runRef - walkRef), 0.0, 1.0)

	local absYaw = math.abs(yawRateRad)
	local isPivot = moveSpeed < (walkRef * 0.38)
	local turnCap = if isPivot then 0.95 else 0.65
	local turnMag = math.clamp((absYaw - 0.18) / 1.65, 0.0, turnCap)

	local idleBase = 1.0 - walkBlend
	local idleW = math.max(0.001, idleBase * (1.0 - turnMag * 0.85))
	local walkW = math.max(0.001, walkBlend * (1.0 - runBlend))
	local runW = math.max(0.001, runBlend)

	idleTrack:AdjustWeight(idleW, 0.16)
	walkTrack:AdjustWeight(walkW, 0.16)
	runTrack:AdjustWeight(runW, 0.14)

	walkTrack:AdjustSpeed(math.clamp(moveSpeed / walkRef, 0.65, 1.45))
	runTrack:AdjustSpeed(math.clamp(moveSpeed / runRef, 0.78, 1.45))

	-- Head-first TurnL / TurnR blending (strong during pivot-in-place, smooth banking on curves)
	local turnL = ctrl.Tracks["TurnL"]
	local turnR = ctrl.Tracks["TurnR"]
	if turnL and turnR then
		if not turnL.IsPlaying then
			turnL:Play(0.12, 0.001, 1.0)
		end
		if not turnR.IsPlaying then
			turnR:Play(0.12, 0.001, 1.0)
		end
		local leftW = if yawRateRad > 0.18 then math.max(0.001, turnMag) else 0.001
		local rightW = if yawRateRad < -0.18 then math.max(0.001, turnMag) else 0.001
		local turnSpeed = math.clamp(0.75 + absYaw * 0.28, 0.8, 1.65)
		turnL:AdjustWeight(leftW, 0.12)
		turnR:AdjustWeight(rightW, 0.12)
		turnL:AdjustSpeed(turnSpeed)
		turnR:AdjustSpeed(turnSpeed)
	end

	-- Species-specific Action & Telegraph overlays
	if isStaggered then
		if ctrl.ActiveActionKey ~= "Stagger" then
			triggerActionClip(ctrl, "Stagger", 1.0)
		end
	elseif ctrl.IsBipedal then
		if wendigoPose ~= ctrl.LastWendigoPose then
			ctrl.LastWendigoPose = wendigoPose
			local actionKey = getWendigoActionKey(wendigoPose)
			if actionKey then
				triggerActionClip(ctrl, actionKey, 1.0)
			end
		end
	else
		if telegraphState ~= ctrl.LastTelegraph then
			ctrl.LastTelegraph = telegraphState
			if telegraphState == "Melee" then
				triggerActionClip(ctrl, "Attack1", 1.0)
			elseif telegraphState == "Spit" then
				triggerActionClip(ctrl, "Attack2", 1.0)
			elseif telegraphState == "Charging" then
				triggerActionClip(ctrl, "Attack3", 1.0)
			end
		end
		if actionPose ~= ctrl.LastActionPose then
			ctrl.LastActionPose = actionPose
			if actionPose == "MeleeStrike" then
				triggerActionClip(ctrl, "Attack1", 1.1)
			elseif actionPose == "VolcanicGroundSlam" then
				triggerActionClip(ctrl, "Attack2", 1.0)
			elseif actionPose == "TailWhip" then
				triggerActionClip(ctrl, "Attack3", 1.05)
			end
		end
	end
end

return MonsterAlsAnimator
