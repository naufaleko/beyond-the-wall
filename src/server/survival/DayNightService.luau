--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))

type DayPhase = DayNightConfig.DayPhase
type LightingTarget = DayNightConfig.LightingTarget

local DayNightService = {}

local started = false
local timeFrozen = false
local cycleElapsedSec = DayNightConfig.InitialCycleElapsedSec
local currentPhase: DayPhase = "Day"
local actionRemote: RemoteEvent? = nil
local syncRemote: RemoteEvent? = nil
local accumulator = 0.0
local SYNC_INTERVAL_SEC = 1.0
local SHOULDER_LIGHT_ATTACHMENT_POSITION = Vector3.new(0.65, 0.55, -0.35)
local SHOULDER_LAMP_LENS_ON_COLOR = Color3.fromRGB(255, 144, 48)
local SHOULDER_LAMP_LENS_OFF_COLOR = Color3.fromRGB(52, 35, 25)
local SHOULDER_LAMP_BETA_SUPPORTED: boolean = (function()
	local probe = Instance.new("AnimationConstraint")
	local ok = pcall(function()
		local _ = (probe :: any).AngularStrength
	end)
	probe:Destroy()
	return ok
end)()

local function ensureAtmosphere(): Atmosphere
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atm then
		atm = Instance.new("Atmosphere")
		atm.Name = "SurvivalAtmosphere"
		atm.Parent = Lighting
	end
	return atm
end

local function lerpColor(a: Color3, b: Color3, alpha: number): Color3
	return a:Lerp(b, alpha)
end

local function lerpNumber(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function applyLightingBlend(fromTarget: LightingTarget, toTarget: LightingTarget, alpha: number)
	local t = math.clamp(alpha, 0, 1)
	local smoothT = t * t * (3.0 - 2.0 * t)
	Lighting.ClockTime = lerpNumber(fromTarget.ClockTime, toTarget.ClockTime, t) % 24.0
	Lighting.Brightness = lerpNumber(fromTarget.Brightness, toTarget.Brightness, smoothT)
	Lighting.Ambient = lerpColor(fromTarget.Ambient, toTarget.Ambient, smoothT)
	Lighting.OutdoorAmbient = lerpColor(fromTarget.OutdoorAmbient, toTarget.OutdoorAmbient, smoothT)
	Lighting.ColorShift_Top = lerpColor(fromTarget.ColorShiftTop, toTarget.ColorShiftTop, smoothT)

	local atm = ensureAtmosphere()
	atm.Density = lerpNumber(fromTarget.AtmosphereDensity, toTarget.AtmosphereDensity, smoothT)
	atm.Color = lerpColor(fromTarget.AtmosphereColor, toTarget.AtmosphereColor, smoothT)
	atm.Decay = lerpColor(fromTarget.AtmosphereDecay, toTarget.AtmosphereDecay, smoothT)
	atm.Glare = lerpNumber(fromTarget.AtmosphereGlare, toTarget.AtmosphereGlare, smoothT)
	atm.Haze = lerpNumber(fromTarget.AtmosphereHaze, toTarget.AtmosphereHaze, smoothT)
end

local function updateLightingForCycle(phase: DayPhase, phaseProgress: number)
	local keyframes = DayNightConfig.PhaseKeyframes[phase]
	if not keyframes or #keyframes == 0 then
		return
	end
	local p = math.clamp(phaseProgress, 0, 1)
	if #keyframes == 1 or p <= keyframes[1].Alpha then
		applyLightingBlend(keyframes[1].Target, keyframes[1].Target, 0)
		return
	end
	for i = 1, #keyframes - 1 do
		local k0 = keyframes[i]
		local k1 = keyframes[i + 1]
		if p <= k1.Alpha or i == #keyframes - 1 then
			local span = math.max(1e-4, k1.Alpha - k0.Alpha)
			local segAlpha = math.clamp((p - k0.Alpha) / span, 0, 1)
			applyLightingBlend(k0.Target, k1.Target, segAlpha)
			return
		end
	end
end

local function createShoulderLampJoint(
	name: string,
	part0: BasePart,
	part1: BasePart,
	jointWorldCFrame: CFrame,
	upperAngle: number,
	twistAngle: number
): AnimationConstraint
	local attachment0 = Instance.new("Attachment")
	attachment0.Name = name .. "RigAttachment"
	attachment0.CFrame = part0.CFrame:ToObjectSpace(jointWorldCFrame)
	attachment0.Parent = part0

	local attachment1 = Instance.new("Attachment")
	attachment1.Name = name .. "RigAttachment"
	attachment1.CFrame = part1.CFrame:ToObjectSpace(jointWorldCFrame)
	attachment1.Parent = part1

	local socket = Instance.new("BallSocketConstraint")
	socket.Name = name .. "_Socket"
	socket.Attachment0 = attachment0
	socket.Attachment1 = attachment1
	socket.LimitsEnabled = true
	socket.UpperAngle = upperAngle
	socket.TwistLimitsEnabled = true
	socket.TwistLowerAngle = -twistAngle
	socket.TwistUpperAngle = twistAngle
	socket.Enabled = true
	socket.Parent = part1

	local joint = Instance.new("AnimationConstraint")
	joint.Name = name
	joint.Attachment0 = attachment0
	joint.Attachment1 = attachment1
	joint.Enabled = true
	joint.Transform = CFrame.identity
	joint.IsKinematic = true
	joint.MaxTorque = 25000
	joint.MaxForce = 40000
	if SHOULDER_LAMP_BETA_SUPPORTED then
		local beta = joint :: any
		beta.AngularStrength = 1.0
		beta.AngularDamping = 1.0
		beta.LinearStrength = 1.0
		beta.LinearDamping = 1.0
	end
	joint.Parent = part1
	return joint
end

local function ensureShoulderLampArmMockup(
	upperTorso: BasePart,
	lightAttachment: Attachment
)
	local existingRoot = upperTorso:FindFirstChild("ArmLower")
	local existingElbow = upperTorso:FindFirstChild("ArmUpper")
	local existingHead = upperTorso:FindFirstChild("LampHead")
	local existingLens = upperTorso:FindFirstChild("LampLens")
	local hasOutdatedMockupLens = existingLens ~= nil
		and existingLens:GetAttribute("TemporaryMockup") == true
		and existingLens:GetAttribute("FrontGlowMarker") ~= true
	local function hasAnimationJoint(part: Instance?, name: string): boolean
		local joint = if part then part:FindFirstChild(name) else nil
		return joint ~= nil and joint:IsA("AnimationConstraint")
	end
	local hasCompleteRig = existingRoot ~= nil
		and existingRoot:IsA("BasePart")
		and existingElbow ~= nil
		and existingElbow:IsA("BasePart")
		and existingHead ~= nil
		and existingHead:IsA("BasePart")
		and hasAnimationJoint(existingRoot, "SHDShoulderLampArm_Root")
		and hasAnimationJoint(existingElbow, "SHDShoulderLampArm_Elbow")
		and hasAnimationJoint(existingHead, "SHDShoulderLampArm_Head")
		and not hasOutdatedMockupLens
	if hasCompleteRig then
		return
	end

	for _, child in upperTorso:GetChildren() do
		if child:GetAttribute("AssetKey") == "SHDShoulderLampArm_T1" and child:GetAttribute("TemporaryMockup") == true then
			child:Destroy()
		end
	end

	local function addBlock(
		name: string,
		size: Vector3,
		localCFrame: CFrame,
		color: Color3,
		material: Enum.Material
	): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = Enum.PartType.Block
		part.Size = size
		part.Color = color
		part.Material = material
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.RootPriority = -127
		part.CastShadow = true
		part:SetAttribute("AssetKey", "SHDShoulderLampArm_T1")
		part:SetAttribute("TemporaryMockup", true)
		part.CFrame = upperTorso.CFrame * localCFrame
		part.Parent = upperTorso
		return part
	end

	local lampPosition = lightAttachment.Position
	local lampHeadSize = Vector3.new(0.42, 0.62, 0.42)
	local lampHeadCenter = lampPosition + Vector3.new(0, 0, lampHeadSize.Z * 0.46)
	local mountSize = Vector3.new(
		math.min(0.55, upperTorso.Size.X * 0.45),
		math.min(0.45, upperTorso.Size.Y * 0.38),
		math.min(0.70, upperTorso.Size.Z * 0.70)
	)
	local mountCenter = Vector3.new(upperTorso.Size.X * 0.32, upperTorso.Size.Y * 0.28, upperTorso.Size.Z * 0.48)
	local rootPivot = mountCenter + Vector3.new(mountSize.X * 0.40, mountSize.Y * 0.35, -mountSize.Z * 0.18)
	local elbowPivot = rootPivot + Vector3.new(0.25, 0.50, 0.30)
	local jointSize = Vector3.new(0.18, 0.18, 0.18)
	local metalColor = Color3.fromRGB(38, 45, 52)
	local accentColor = Color3.fromRGB(201, 111, 32)

	local baseMount = addBlock("BaseMount", mountSize, CFrame.new(mountCenter), metalColor, Enum.Material.Metal)
	local rootPivotPart = addBlock("RootPivot", jointSize, CFrame.new(rootPivot), accentColor, Enum.Material.Metal)

	local function addArmSegment(
		name: string,
		startPoint: Vector3,
		endPoint: Vector3,
		crossSection: Vector2
	): Part
		local length = (endPoint - startPoint).Magnitude
		local center = (startPoint + endPoint) * 0.5
		local segmentCFrame = CFrame.lookAt(center, startPoint)
		return addBlock(
			name,
			Vector3.new(crossSection.X, crossSection.Y, length),
			segmentCFrame,
			metalColor,
			Enum.Material.Metal
		)
	end

	local armLower = addArmSegment("ArmLower", rootPivot, elbowPivot, Vector2.new(0.18, 0.22))
	local elbowPivotPart = addBlock("ElbowPivot", jointSize, CFrame.new(elbowPivot), accentColor, Enum.Material.Metal)
	local armUpper = addArmSegment("ArmUpper", elbowPivot, lampHeadCenter, Vector2.new(0.16, 0.18))
	local lampHead = addBlock("LampHead", lampHeadSize, CFrame.new(lampHeadCenter), metalColor, Enum.Material.Metal)

	local guardSize = Vector3.new(0.36, 0.36, 0.10)
	local guardCenter = lampPosition + Vector3.new(0, 0, 0.02)
	local lensProtector = addBlock(
		"LensProtector",
		guardSize,
		CFrame.new(guardCenter),
		Color3.fromRGB(25, 30, 35),
		Enum.Material.Metal
	)
	local lampLens = addBlock(
		"LampLens",
		Vector3.new(0.30, 0.30, 0.05),
		CFrame.new(lampPosition - Vector3.new(0, 0, 0.06)),
		SHOULDER_LAMP_LENS_ON_COLOR,
		Enum.Material.Neon
	)
	lampLens.CastShadow = false
	lampLens:SetAttribute("FrontGlowMarker", true)
	local sideSwitch = addBlock(
		"SideSwitch",
		Vector3.new(0.10, 0.14, 0.10),
		CFrame.new(lampHeadCenter + Vector3.new(lampHeadSize.X * 0.48, 0, 0.03)),
		accentColor,
		Enum.Material.SmoothPlastic
	)

	local function weldTo(part0: BasePart, part1: BasePart)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part0
		weld.Part1 = part1
		weld.Parent = part1
	end

	weldTo(upperTorso, baseMount)
	weldTo(baseMount, rootPivotPart)
	weldTo(armLower, elbowPivotPart)
	weldTo(lampHead, lensProtector)
	weldTo(lampHead, lampLens)
	weldTo(lampHead, sideSwitch)

	createShoulderLampJoint(
		"SHDShoulderLampArm_Root",
		baseMount,
		armLower,
		upperTorso.CFrame * CFrame.new(rootPivot),
		135,
		125
	)
	createShoulderLampJoint(
		"SHDShoulderLampArm_Elbow",
		armLower,
		armUpper,
		upperTorso.CFrame * CFrame.new(elbowPivot),
		145,
		135
	)
	createShoulderLampJoint(
		"SHDShoulderLampArm_Head",
		armUpper,
		lampHead,
		upperTorso.CFrame * CFrame.new(lampHeadCenter),
		110,
		100
	)
end

local function applyShoulderLightToCharacter(character: Model, enabled: boolean)
	local upperTorso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if not upperTorso or not upperTorso:IsA("BasePart") then
		return
	end
	local att = upperTorso:FindFirstChild("SHDShoulderLightAttachment")
	if not att or not att:IsA("Attachment") then
		local newAtt = Instance.new("Attachment")
		newAtt.Name = "SHDShoulderLightAttachment"
		newAtt.Position = SHOULDER_LIGHT_ATTACHMENT_POSITION
		newAtt.Parent = upperTorso
		att = newAtt
	end
	if upperTorso.Name == "UpperTorso" then
		ensureShoulderLampArmMockup(upperTorso, att :: Attachment)
		local lampLens = upperTorso:FindFirstChild("LampLens")
		if lampLens and lampLens:IsA("BasePart") and lampLens:GetAttribute("TemporaryMockup") == true then
			lampLens.Color = if enabled then SHOULDER_LAMP_LENS_ON_COLOR else SHOULDER_LAMP_LENS_OFF_COLOR
			lampLens.Material = if enabled then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end

	local spot = att:FindFirstChild("SHDShoulderSpotLight")
	if not spot or not spot:IsA("SpotLight") then
		local newSpot = Instance.new("SpotLight")
		newSpot.Name = "SHDShoulderSpotLight"
		newSpot.Face = Enum.NormalId.Front
		newSpot.Range = DayNightConfig.FlashlightRangeStuds
		newSpot.Angle = DayNightConfig.FlashlightAngleDeg
		newSpot.Brightness = DayNightConfig.FlashlightBrightness
		newSpot.Color = DayNightConfig.FlashlightColor
		newSpot.Shadows = true
		newSpot.Parent = att
		spot = newSpot
	end
	(spot :: SpotLight).Enabled = enabled

	local fill = att:FindFirstChild("SHDShoulderFillLight")
	if not fill or not fill:IsA("PointLight") then
		local newFill = Instance.new("PointLight")
		newFill.Name = "SHDShoulderFillLight"
		newFill.Range = 9.0
		newFill.Brightness = 0.42
		newFill.Color = DayNightConfig.FlashlightColor
		newFill.Shadows = false
		newFill.Parent = att
		fill = newFill
	end
	(fill :: PointLight).Enabled = enabled
end

local function setPlayerFlashlight(player: Player, enabled: boolean)
	player:SetAttribute(DayNightConfig.Attributes.FlashlightOn, enabled)
	local char = player.Character
	if char and char:IsDescendantOf(Workspace) then
		if not enabled then
			char:SetAttribute(DayNightConfig.Attributes.FlashlightDir, nil)
		end
		applyShoulderLightToCharacter(char, enabled)
	end
end

local function pushSync(targetPlayer: Player?, eventKind: string?)
	local phase, progress, remaining = DayNightConfig.ResolvePhase(cycleElapsedSec)
	Lighting:SetAttribute(DayNightConfig.Attributes.DayPhase, phase)
	Lighting:SetAttribute(DayNightConfig.Attributes.CycleProgress, progress)
	Lighting:SetAttribute(DayNightConfig.Attributes.PhaseRemainingSec, remaining)
	Lighting:SetAttribute(DayNightConfig.Attributes.IsNight, phase == "Night")
	Lighting:SetAttribute(DayNightConfig.Attributes.NightDropBonus, phase == "Night")

	if not syncRemote then
		return
	end
	if not targetPlayer and eventKind == nil then
		return
	end
	local payload = {
		Phase = phase,
		PhaseProgress = progress,
		RemainingSec = remaining,
		EventKind = eventKind,
	}
	if targetPlayer then
		syncRemote:FireClient(targetPlayer, payload)
	else
		syncRemote:FireAllClients(payload)
	end
end

local function handleAction(player: Player, rawPayload: unknown)
	if type(rawPayload) ~= "table" then
		return
	end
	local payload = rawPayload :: { [string]: any }
	if payload.Action == "ToggleFlashlight" then
		local current = player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true
		setPlayerFlashlight(player, not current)
		pushSync(player, nil)
	elseif payload.Action == "SetFlashlight" and type(payload.Enabled) == "boolean" then
		setPlayerFlashlight(player, payload.Enabled)
		pushSync(player, nil)
	elseif payload.Action == "UpdateDirection" and typeof(payload.Dir) == "Vector3" then
		local dir = payload.Dir :: Vector3
		local mag = dir.Magnitude
		if mag > 0.01 and mag < 10.0 and dir == dir then
			local char = player.Character
			if char and char:IsDescendantOf(Workspace) and player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true then
				char:SetAttribute(DayNightConfig.Attributes.FlashlightDir, dir / mag)
			end
		end
	elseif payload.Action == "SetPhase" then
		-- Open access for Team Test playtesting with friends; tighten before public release
		if not player or not player.Parent then
			return
		end
		if payload.Phase == "Day" then
			cycleElapsedSec = 60.0
		elseif payload.Phase == "Dusk" then
			cycleElapsedSec = DayNightConfig.DayDurationSec + 2.0
		elseif payload.Phase == "Night" then
			cycleElapsedSec = DayNightConfig.DayDurationSec + DayNightConfig.DuskDurationSec + 2.0
		end
		local newPhase, newProgress = DayNightConfig.ResolvePhase(cycleElapsedSec)
		currentPhase = newPhase
		updateLightingForCycle(newPhase, newProgress)
		pushSync(nil, if newPhase == "Dusk" then "DuskSiren" elseif newPhase == "Night" then "NightFall" else "Dawn")
	end
end

function DayNightService.GetCurrentPhase(): DayPhase
	return currentPhase
end

function DayNightService.IsTimeFrozen(): boolean
	return timeFrozen
end

function DayNightService.SetTimeFrozen(frozen: boolean)
	timeFrozen = (frozen == true)
	Workspace:SetAttribute("SurvivalTimeFrozen", timeFrozen)
end

function DayNightService.SetPhase(phase: DayPhase)
	if phase == "Day" then
		cycleElapsedSec = 60.0
	elseif phase == "Dusk" then
		cycleElapsedSec = DayNightConfig.DayDurationSec + 2.0
	elseif phase == "Night" then
		cycleElapsedSec = DayNightConfig.DayDurationSec + DayNightConfig.DuskDurationSec + 2.0
	else
		return
	end
	local newPhase, newProgress = DayNightConfig.ResolvePhase(cycleElapsedSec)
	currentPhase = newPhase
	updateLightingForCycle(newPhase, newProgress)
	pushSync(nil, if newPhase == "Dusk" then "DuskSiren" elseif newPhase == "Night" then "NightFall" else "Dawn")
end

function DayNightService.Start()
	if started then
		return
	end
	started = true

	local survivalFolder = ReplicatedStorage:WaitForChild("SurvivalSystemRemotes")
	local actionEv = survivalFolder:FindFirstChild(DayNightConfig.Remotes.DayNightAction)
	if not actionEv then
		actionEv = Instance.new("RemoteEvent")
		actionEv.Name = DayNightConfig.Remotes.DayNightAction
		actionEv.Parent = survivalFolder
	end
	actionRemote = actionEv :: RemoteEvent

	local syncEv = survivalFolder:FindFirstChild(DayNightConfig.Remotes.DayNightSync)
	if not syncEv then
		syncEv = Instance.new("RemoteEvent")
		syncEv.Name = DayNightConfig.Remotes.DayNightSync
		syncEv.Parent = survivalFolder
	end
	syncRemote = syncEv :: RemoteEvent

	(actionRemote :: RemoteEvent).OnServerEvent:Connect(handleAction)

	local function bindPlayer(player: Player)
		if player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == nil then
			player:SetAttribute(DayNightConfig.Attributes.FlashlightOn, false)
		end
		player.CharacterAdded:Connect(function(char: Model)
			task.delay(0.35, function()
				if char.Parent then
					applyShoulderLightToCharacter(char, player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true)
				end
			end)
		end)
		if player.Character then
			applyShoulderLightToCharacter(player.Character, player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true)
		end
		task.defer(function()
			pushSync(player, nil)
		end)
	end

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)

	Lighting.GeographicLatitude = DayNightConfig.GeographicLatitude
	local initPhase, initProg = DayNightConfig.ResolvePhase(cycleElapsedSec)
	currentPhase = initPhase
	updateLightingForCycle(initPhase, initProg)
	pushSync(nil, nil)

	RunService.Heartbeat:Connect(function(dt: number)
		if not timeFrozen then
			cycleElapsedSec = (cycleElapsedSec + dt) % DayNightConfig.CycleTotalSec
		end
		local phase, progress = DayNightConfig.ResolvePhase(cycleElapsedSec)
		updateLightingForCycle(phase, progress)

		accumulator += dt
		if accumulator < SYNC_INTERVAL_SEC then
			return
		end
		accumulator = 0.0

		local eventKind: string? = nil
		if phase ~= currentPhase then
			if phase == "Dusk" then
				eventKind = "DuskSiren"
			elseif phase == "Night" then
				eventKind = "NightFall"
			else
				eventKind = "Dawn"
			end
			currentPhase = phase
		end
		pushSync(nil, eventKind)
	end)
end

return DayNightService
