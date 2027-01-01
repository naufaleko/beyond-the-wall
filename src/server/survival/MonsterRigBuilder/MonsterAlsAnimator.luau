--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local MonsterAnimations = require(SurvivalShared:WaitForChild("MonsterAnimations"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))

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
local OPTIONAL_KEYS = { "ProwlL", "ProwlR", "Drag", "Pin", "Sonar", "Ram", "Skid", "Crash" }

-- A telegraph missing here keeps the running clip, false stops it
local KIT_TELEGRAPH_CLIPS: { [string]: { [string]: string | boolean } } = {
	StalkerHound = {
		Melee = "Attack1",
		Charge = "Attack2",
		Dragging = "Drag",
		Spit = "Attack3",
		None = false,
	},
	NocturnalAlphaHound = {
		Melee = "Attack1",
		Charge = "Attack2",
		Pinning = "Pin",
		Howl = "Attack3",
		None = false,
	},
	RukoLurker = {
		Melee = "Attack1",
		Charge = "Attack2",
		Pinning = "Pin",
		Scream = "Attack3",
		Sonar = "Sonar",
		None = false,
	},
	CiliwungCrawler = {
		Sweep = "Attack1",
		Charge = "Attack2",
		Pinning = "Pin",
		Spit = "Attack3",
		None = false,
	},
	ArmoredBehemoth = {
		Gore = "Attack1",
		Stomp = "Attack2",
		Charge = "Attack3",
		Charging = "Ram",
		Skidding = "Skid",
		Stunned = "Crash",
		None = false,
	},
}

-- Used when a species does not set TurnRadiusStuds
local PAW_RADIUS_STUDS = 2.0

local PROWL_SPEEDS: { [string]: number } = {
	StalkerHound = MonsterConfig.HoundKit.Circle.Speed,
	NocturnalAlphaHound = MonsterConfig.AlphaKit.Circle.Speed,
	RukoLurker = MonsterConfig.LurkerKit.Circle.Speed,
	CiliwungCrawler = MonsterConfig.CrawlerKit.Circle.Speed,
}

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

	for _, actionKey in OPTIONAL_KEYS do
		ctrl.Tracks[actionKey] = loadTrack(animator, speciesId, actionKey) :: any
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

local function stopActionClip(ctrl: MonsterAlsController, fadeSec: number)
	local track = if ctrl.ActiveActionKey then ctrl.Tracks[ctrl.ActiveActionKey] else nil
	if track and track.IsPlaying then
		track:Stop(fadeSec)
	end
	ctrl.ActiveActionKey = nil
end

local function stepKitTelegraph(ctrl: MonsterAlsController, clips: { [string]: string | boolean }, telegraphState: string)
	if telegraphState == ctrl.LastTelegraph then
		return
	end
	local previous = ctrl.LastTelegraph
	ctrl.LastTelegraph = telegraphState
	local clip = clips[telegraphState]
	if typeof(clip) == "string" then
		triggerActionClip(ctrl, clip, 1.0)
	elseif clip == false or previous == "Dragging" or previous == "Pinning" or (previous == "Spit" and telegraphState == "Charging") then
		stopActionClip(ctrl, 0.18)
	end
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
	local speciesDef = MonsterConfig.Species[ctrl.SpeciesId]
	local plantedClips = speciesDef ~= nil and speciesDef.PlantedClips == true
	if plantedClips then
		-- Walk and gallop step in a different order, so the mixed range is kept short
		local t = math.clamp((runBlend - 0.15) / 0.30, 0.0, 1.0)
		runBlend = t * t * (3.0 - 2.0 * t)
	end

	local absYaw = math.abs(yawRateRad)
	local isPivot = moveSpeed < (walkRef * 0.38)
	local turnCap = if isPivot then 0.95 elseif plantedClips then 0.20 else 0.65
	local turnClipRate = if speciesDef then speciesDef.TurnClipRate else nil
	local turnMag = math.clamp((absYaw - 0.18) / 1.65, 0.0, turnCap)
	if turnClipRate then
		-- Weighted by how much of the paw travel comes from turning, any other share lets the paws slide
		local turnTravel = math.max(0.0, absYaw - 0.18) * ((if speciesDef then speciesDef.TurnRadiusStuds else nil) or PAW_RADIUS_STUDS)
		turnMag = turnTravel / (turnTravel + moveSpeed + 0.4)
	end

	local idleBase = 1.0 - walkBlend
	local idleW = math.max(0.001, idleBase * (1.0 - turnMag * (if turnClipRate then 1.0 else 0.85)))
	local strideShare = if turnClipRate then 1.0 - turnMag else 1.0
	local walkW = math.max(0.001, walkBlend * (1.0 - runBlend) * strideShare)
	local runW = math.max(0.001, runBlend * strideShare)

	local prowlL, prowlR = ctrl.Tracks["ProwlL"], ctrl.Tracks["ProwlR"]
	if prowlL and prowlR then
		for side, track in { ProwlL = prowlL, ProwlR = prowlR } do
			if not track.IsPlaying then
				track:Play(0.18, 0.001, 1.0)
			end
			track:AdjustWeight(if actionPose == side then 1.0 else 0.001, 0.18)
			track:AdjustSpeed(math.clamp(moveSpeed / (PROWL_SPEEDS[ctrl.SpeciesId] or walkRef), 0.5, 1.4))
		end
		if actionPose == "ProwlL" or actionPose == "ProwlR" then
			idleW, walkW, runW, turnMag = 0.001, 0.001, 0.001, 0.0
		end
	end

	idleTrack:AdjustWeight(idleW, 0.16)
	walkTrack:AdjustWeight(walkW, 0.16)
	runTrack:AdjustWeight(runW, 0.14)

	walkTrack:AdjustSpeed(math.clamp(moveSpeed / walkRef, 0.65, 1.45))
	runTrack:AdjustSpeed(math.clamp(moveSpeed / runRef, if plantedClips then 0.5 else 0.78, 1.45))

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
		if turnClipRate then
			turnSpeed = math.clamp(absYaw / turnClipRate, 0.3, 1.75)
		end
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
	elseif KIT_TELEGRAPH_CLIPS[ctrl.SpeciesId] then
		stepKitTelegraph(ctrl, KIT_TELEGRAPH_CLIPS[ctrl.SpeciesId], telegraphState)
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
