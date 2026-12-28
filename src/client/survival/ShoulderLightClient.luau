--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

type RigLightState = {
	Char: Model,
	Player: Player?,
	Hum: Humanoid,
	Hrp: BasePart,
	UpperTorso: BasePart,
	Head: BasePart,
	HeadTarget: Part,
	HeadIK: IKControl,
	HeadW: number,
	CurrentPitch: number,
	CurrentYaw: number,
	CurrentLightDir: Vector3?,
	SwayTime: number,
	LampArmRoot: AnimationConstraint?,
	LampArmElbow: AnimationConstraint?,
	LampArmHead: AnimationConstraint?,
	LampArmBlend: number,
	LampArmIK: IKControl?,
	LampArmTarget: Attachment?,
	LampArmPole: Attachment?,
}

local ShoulderLightClient = {}

local UPPER_TORSO_YAW_LIMIT = math.rad(28)
local UPPER_TORSO_PITCH_LIMIT = math.rad(36)
local LOWER_TORSO_YAW_LIMIT = math.rad(20)
local UPPER_TORSO_YAW_SPEED = 0.55
local UPPER_TORSO_PITCH_SPEED = 0.45
local LOWER_TORSO_ACTIVATION_THRESHOLD = 0.5
local REF_HEAD_WEIGHT = 0.383
local SHOULDER_LAMP_OPEN_ROOT = CFrame.Angles(math.rad(-18), math.rad(-78), math.rad(18))
local SHOULDER_LAMP_OPEN_ELBOW = CFrame.Angles(math.rad(112), math.rad(18), math.rad(-24))
local SHOULDER_LAMP_OPEN_HEAD = CFrame.Angles(math.rad(-72), 0, math.rad(8))
local SHD_LAMP_ARM_OPEN_TARGET = Vector3.new(0.994, 1.698, -0.297)
local SHD_LAMP_ARM_IK_POLE = Vector3.new(0.994, 1.698, 0.453)

local started = false
local actionRemote: RemoteEvent? = nil
local syncRemote: RemoteEvent? = nil

local mobileBtn: TextButton? = nil
local alertBanner: TextLabel? = nil

local rigStates: { [Model]: RigLightState } = {}
local lastSentDir: Vector3? = nil
local lastSentAt = 0.0

local function playSirenTone(isUrgent: boolean)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = if isUrgent then 0.45 else 0.30
	s.PlaybackSpeed = if isUrgent then 0.58 else 0.92
	s.Parent = SoundService
	s:Play()
	task.delay(2.5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function showBanner(text: string, bgColor: Color3)
	if not alertBanner then
		return
	end
	alertBanner.Text = text
	alertBanner.BackgroundColor3 = bgColor
	alertBanner.Visible = true
	task.delay(5.0, function()
		if alertBanner and alertBanner.Text == text then
			alertBanner.Visible = false
		end
	end)
end

local function refreshMobileButton()
	if not mobileBtn then
		return
	end
	local lp = Players.LocalPlayer
	local lightOn = if lp then lp:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true else false
	mobileBtn.Text = if lightOn then "FL ON" else "FL"
	mobileBtn.BackgroundColor3 = if lightOn then Color3.fromRGB(196, 138, 42) else Color3.fromRGB(28, 32, 40)
	mobileBtn.TextColor3 = if lightOn then Color3.fromRGB(18, 20, 24) else Color3.fromRGB(232, 236, 242)
end

local function cleanupRigState(char: Model)
	local st = rigStates[char]
	if st then
		if st.LampArmIK then
			st.LampArmIK:Destroy()
		end
		if st.LampArmTarget then
			st.LampArmTarget:Destroy()
		end
		if st.LampArmPole then
			st.LampArmPole:Destroy()
		end
		if st.HeadTarget.Parent then
			st.HeadTarget:Destroy()
		end
		if st.HeadIK.Parent then
			st.HeadIK:Destroy()
		end
		rigStates[char] = nil
	end
end

local function findShoulderLampJoint(char: Model, name: string): AnimationConstraint?
	local joint = char:FindFirstChild(name, true)
	return if joint and joint:IsA("AnimationConstraint") then joint else nil
end

local function setupRigState(player: Player, char: Model)
	cleanupRigState(char)
	local hum = char:WaitForChild("Humanoid", 8)
	local hrp = char:WaitForChild("HumanoidRootPart", 8)
	local upperTorso = char:WaitForChild("UpperTorso", 8)
	local head = char:WaitForChild("Head", 8)
	if not (hum and hum:IsA("Humanoid") and hrp and hrp:IsA("BasePart") and upperTorso and upperTorso:IsA("BasePart") and head and head:IsA("BasePart")) then
		return
	end
	if not char:IsDescendantOf(Workspace) then
		return
	end

	local target = Instance.new("Part")
	target.Name = char.Name .. "_SHDLightHeadTarget"
	target.Size = Vector3.new(0.1, 0.1, 0.1)
	target.Transparency = 1
	target.CanCollide = false
	target.CanQuery = false
	target.CanTouch = false
	target.Anchored = true
	target.Parent = Workspace

	local headIK = Instance.new("IKControl")
	headIK.Name = "SHDFlashlightHeadIK"
	headIK.Type = Enum.IKControlType.LookAt
	headIK.ChainRoot = upperTorso
	headIK.EndEffector = head
	headIK.Target = target
	headIK.SmoothTime = 0.1
	headIK.Weight = 0
	headIK.Priority = 6
	headIK.Enabled = false
	headIK.Parent = hum

	rigStates[char] = {
		Char = char,
		Player = player,
		Hum = hum,
		Hrp = hrp,
		UpperTorso = upperTorso,
		Head = head,
		HeadTarget = target,
		HeadIK = headIK,
		HeadW = 0,
		CurrentPitch = 0,
		CurrentYaw = 0,
		CurrentLightDir = nil,
		SwayTime = 0,
		LampArmRoot = findShoulderLampJoint(char, "SHDShoulderLampArm_Root"),
		LampArmElbow = findShoulderLampJoint(char, "SHDShoulderLampArm_Elbow"),
		LampArmHead = findShoulderLampJoint(char, "SHDShoulderLampArm_Head"),
		LampArmBlend = if player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true then 1.0 else 0.0,
		LampArmIK = nil,
		LampArmTarget = nil,
		LampArmPole = nil,
	}
end

local function destroyLampArmIK(st: RigLightState)
	if st.LampArmIK then
		st.LampArmIK:Destroy()
		st.LampArmIK = nil
	end
	if st.LampArmTarget then
		st.LampArmTarget:Destroy()
		st.LampArmTarget = nil
	end
	if st.LampArmPole then
		st.LampArmPole:Destroy()
		st.LampArmPole = nil
	end
end

local function createLampArmIK(st: RigLightState): IKControl?
	if st.LampArmIK and st.LampArmIK.Parent then
		return st.LampArmIK
	end

	local baseMount = st.UpperTorso:FindFirstChild("BaseMount")
	local lampHead = st.UpperTorso:FindFirstChild("LampHead")
	if not baseMount or not baseMount:IsA("BasePart") or not lampHead or not lampHead:IsA("BasePart") then
		return nil
	end

	local target = Instance.new("Attachment")
	target.Name = "SHD_LAMP_ARM_IK_TARGET"
	target.Position = SHD_LAMP_ARM_OPEN_TARGET
	target.CFrame = CFrame.new(target.Position)
	target.Parent = st.UpperTorso

	local pole = Instance.new("Attachment")
	pole.Name = "SHD_LAMP_ARM_IK_POLE"
	pole.Position = SHD_LAMP_ARM_IK_POLE
	pole.Parent = st.UpperTorso

	local ik = Instance.new("IKControl")
	ik.Name = "SHD_LAMP_ARM_IK_CONTROL"
	ik.Type = Enum.IKControlType.Transform
	ik.ChainRoot = baseMount
	ik.EndEffector = lampHead
	ik.Target = target
	ik.Pole = pole
	ik.SmoothTime = 0.045
	ik.Weight = st.LampArmBlend
	ik.Priority = 12
	ik.Enabled = true
	ik.Parent = st.Hum

	st.LampArmTarget = target
	st.LampArmPole = pole
	st.LampArmIK = ik
	return ik
end

local function stepShoulderLampArmPreSimulation(dt: number)
	local safeDt = math.clamp(dt, 1 / 240, 0.1)
	local alpha = 1.0 - math.exp(-safeDt * 6.0)

	for char, st in rigStates do
		if not char.Parent then
			continue
		end

		if not st.LampArmRoot or not st.LampArmRoot.Parent then
			st.LampArmRoot = findShoulderLampJoint(char, "SHDShoulderLampArm_Root")
		end
		if not st.LampArmElbow or not st.LampArmElbow.Parent then
			st.LampArmElbow = findShoulderLampJoint(char, "SHDShoulderLampArm_Elbow")
		end
		if not st.LampArmHead or not st.LampArmHead.Parent then
			st.LampArmHead = findShoulderLampJoint(char, "SHDShoulderLampArm_Head")
		end

		local rootJoint = st.LampArmRoot
		local elbowJoint = st.LampArmElbow
		local headJoint = st.LampArmHead
		local player = st.Player
		if not rootJoint or not elbowJoint or not headJoint or not player then
			continue
		end

		local target = if player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true then 1.0 else 0.0
		st.LampArmBlend += (target - st.LampArmBlend) * alpha
		local blend = math.clamp(st.LampArmBlend, 0.0, 1.0)
		if target > 0 then
			local ik = st.LampArmIK or createLampArmIK(st)
			if ik then
				ik.Weight = blend
			end
		else
			destroyLampArmIK(st)
		end
		rootJoint.Transform = CFrame.identity:Lerp(SHOULDER_LAMP_OPEN_ROOT, blend)
		elbowJoint.Transform = CFrame.identity:Lerp(SHOULDER_LAMP_OPEN_ELBOW, blend)
		headJoint.Transform = CFrame.identity:Lerp(SHOULDER_LAMP_OPEN_HEAD, blend)
	end
end

local function isCharacterBlockedForAim(char: Model, hum: Humanoid): boolean
	if hum.Health <= 0 then
		return true
	end
	local mode = char:GetAttribute(RagdollConfig.ModeAttributeName)
	if mode == "FullRagdoll" or mode == "Stumble" then
		return true
	end
	if char:GetAttribute("SurvivalDowned") == true or char:GetAttribute("SurvivalInMenuTerminal") == true then
		return true
	end
	return false
end

local function hasActiveActionTrack(hum: Humanoid): boolean
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		return false
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		local prio = track.Priority
		if track.IsPlaying and prio ~= Enum.AnimationPriority.Core and prio.Value >= Enum.AnimationPriority.Action.Value then
			return true
		end
	end
	return false
end

local function stepShoulderLightAim(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local localPlayer = Players.LocalPlayer
	local nowClock = os.clock()

	for char, st in rigStates do
		if not char.Parent then
			cleanupRigState(char)
			continue
		end

		local player = st.Player
		local lightOn = player ~= nil and player:GetAttribute(DayNightConfig.Attributes.FlashlightOn) == true
		local blocked = isCharacterBlockedForAim(char, st.Hum)
		local active = lightOn and not blocked

		if not active then
			st.HeadW = st.HeadW + (0 - st.HeadW) * math.clamp(dt * 10, 0, 1)
			st.HeadIK.Weight = st.HeadW
			st.HeadIK.Enabled = st.HeadW > 0.01
			if not lightOn then
				st.CurrentLightDir = nil
				st.SwayTime = 0
			end
			continue
		end

		if player and player ~= localPlayer and (camPos - st.Hrp.Position).Magnitude > DayNightConfig.FlashlightCullDist then
			st.HeadIK.Weight = 0
			st.HeadIK.Enabled = false
			continue
		end

		local rawDir: Vector3
		if player == localPlayer then
			rawDir = cam.CFrame.LookVector
			if actionRemote and (nowClock - lastSentAt) >= DayNightConfig.FlashlightAimSyncIntervalSec then
				if not lastSentDir or lastSentDir:Dot(rawDir) < 0.9985 then
					lastSentDir = rawDir
					lastSentAt = nowClock
					actionRemote:FireServer({ Action = "UpdateDirection", Dir = rawDir })
				end
			end
		else
			local repDir = char:GetAttribute(DayNightConfig.Attributes.FlashlightDir)
			rawDir = if typeof(repDir) == "Vector3" and repDir.Magnitude > 0.01
				then (repDir :: Vector3).Unit
				else st.Hrp.CFrame.LookVector
		end

		local hrpCF = st.Hrp.CFrame
		local localLook = hrpCF:VectorToObjectSpace(rawDir)
		local yaw = math.clamp(math.atan2(localLook.X, -localLook.Z), math.rad(-110), math.rad(110))
		local pitch = math.clamp(math.asin(math.clamp(localLook.Y, -1, 1)), math.rad(-85), math.rad(85))
		st.CurrentYaw = yaw
		st.CurrentPitch = pitch

		local cosP = math.cos(pitch)
		local clampedDir = hrpCF:VectorToWorldSpace(Vector3.new(math.sin(yaw) * cosP, math.sin(pitch), -math.cos(yaw) * cosP))

		local desiredDir = clampedDir
		if player == localPlayer then
			local horizSpeed = Vector3.new(st.Hrp.AssemblyLinearVelocity.X, 0, st.Hrp.AssemblyLinearVelocity.Z).Magnitude
			if horizSpeed > 1.0 then
				local isSprinting = horizSpeed > 18.0
				st.SwayTime += dt * (if isSprinting then 12.0 else 6.0)
				local intensity = if isSprinting then 0.055 else 0.014
				local swayOffset = cam.CFrame.RightVector * (math.sin(st.SwayTime) * intensity)
					+ cam.CFrame.UpVector * (math.cos(st.SwayTime * 0.5) * intensity * 0.6)
				desiredDir = (clampedDir + swayOffset).Unit
			else
				st.SwayTime = 0
			end
		end

		if not st.CurrentLightDir then
			st.CurrentLightDir = desiredDir
		else
			st.CurrentLightDir = (st.CurrentLightDir :: Vector3):Lerp(desiredDir, math.clamp(dt * DayNightConfig.FlashlightLerpSpeed, 0, 1)).Unit
		end

		local smoothedDir = st.CurrentLightDir :: Vector3
		local att = st.UpperTorso:FindFirstChild("SHDShoulderLightAttachment")
		if att and att:IsA("Attachment") then
			local attWorldPos = att.WorldPosition
			att.WorldCFrame = CFrame.lookAt(attWorldPos, attWorldPos + smoothedDir)
		end

		local targetWeight = if hasActiveActionTrack(st.Hum) then 0.0 else REF_HEAD_WEIGHT
		st.HeadW = st.HeadW + (targetWeight - st.HeadW) * math.clamp(dt * 10, 0, 1)
		st.HeadIK.Weight = st.HeadW
		st.HeadIK.Enabled = st.HeadW > 0.01
		if st.HeadIK.Enabled then
			st.HeadTarget.Position = st.Head.Position + smoothedDir * 10.0
		end
	end
end

local function stepTorsoAimPreSimulation()
	for char, st in rigStates do
		if not char.Parent or st.HeadW <= 0.01 then
			continue
		end
		if hasActiveActionTrack(st.Hum) or isCharacterBlockedForAim(char, st.Hum) then
			continue
		end

		local waist = st.UpperTorso:FindFirstChild("Waist")
		local lowerTorso = char:FindFirstChild("LowerTorso")
		local rootJoint = if lowerTorso then lowerTorso:FindFirstChild("Root") else nil

		local rawWaistTwist = -st.CurrentYaw * UPPER_TORSO_YAW_SPEED * (st.HeadW / REF_HEAD_WEIGHT)
		local clampedWaistTwist = math.clamp(rawWaistTwist, -UPPER_TORSO_YAW_LIMIT, UPPER_TORSO_YAW_LIMIT)
		local rawWaistPitch = st.CurrentPitch * UPPER_TORSO_PITCH_SPEED * (st.HeadW / REF_HEAD_WEIGHT)
		local clampedWaistPitch = math.clamp(rawWaistPitch, -UPPER_TORSO_PITCH_LIMIT, UPPER_TORSO_PITCH_LIMIT)

		if waist and waist:IsA("AnimationConstraint") then
			waist.Transform = waist.Transform * CFrame.Angles(clampedWaistPitch, clampedWaistTwist, 0)
		end

		if rootJoint and rootJoint:IsA("AnimationConstraint") then
			local threshold = UPPER_TORSO_YAW_LIMIT * LOWER_TORSO_ACTIVATION_THRESHOLD
			local excess = 0.0
			if rawWaistTwist > threshold then
				excess = rawWaistTwist - threshold
			elseif rawWaistTwist < -threshold then
				excess = rawWaistTwist + threshold
			end
			if math.abs(excess) > 0.001 then
				local clampedRootTwist = math.clamp(excess, -LOWER_TORSO_YAW_LIMIT, LOWER_TORSO_YAW_LIMIT)
				rootJoint.Transform = rootJoint.Transform * CFrame.Angles(0, clampedRootTwist, 0)
			end
		end
	end
end

local function buildMinimalAlertsAndMobileToggle()
	local player = Players.LocalPlayer
	if not player then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ShoulderLightAlertsGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 18
	gui.Parent = playerGui

	local banner = Instance.new("TextLabel")
	banner.Name = "PhaseAlertBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 74)
	banner.Size = UDim2.fromOffset(480, 44)
	banner.BackgroundColor3 = Color3.fromRGB(142, 62, 28)
	banner.BackgroundTransparency = 0.08
	banner.Font = Enum.Font.BuilderSansBold
	banner.TextSize = 16
	banner.TextColor3 = Color3.fromRGB(255, 244, 224)
	banner.Visible = false
	banner.Parent = gui

	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0, 8)
	bCorner.Parent = banner
	alertBanner = banner

	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local btn = Instance.new("TextButton")
		btn.Name = "MobileFlashlightBtn"
		local buttonGui = Instance.new("ScreenGui")
		buttonGui.Name = "ShdMobileUtilityButtons"
		buttonGui.ResetOnSpawn = false
		buttonGui.IgnoreGuiInset = true
		buttonGui.DisplayOrder = 18
		buttonGui.Parent = playerGui
		local function syncHidden()
			buttonGui.Enabled = player:GetAttribute("ShdTerminalOpen") ~= true
		end
		player:GetAttributeChangedSignal("ShdTerminalOpen"):Connect(syncHidden)
		syncHidden()
		MobileHudLayout.PlaceTopRight(btn, "Flashlight", ShdUiTheme.GetSafeTopInsetY())
		btn.Font = Enum.Font.BuilderSansBold
		btn.TextSize = 11
		btn.Text = "FL"
		btn.AutoButtonColor = true
		btn.Parent = buttonGui

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = btn
		mobileBtn = btn

		btn.Activated:Connect(function()
			if actionRemote then
				actionRemote:FireServer({ Action = "ToggleFlashlight" })
			end
		end)

		if DevAccessConfig.IsAuthorizedUserId(player.UserId) then
			local devButton = Instance.new("TextButton")
			devButton.Name = "MobileDevToolsBtn"
			MobileHudLayout.PlaceTopRight(devButton, "DevTools", ShdUiTheme.GetSafeTopInsetY())
			devButton.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			devButton.BackgroundTransparency = 0.14
			devButton.BorderSizePixel = 0
			devButton.AutoButtonColor = true
			devButton.Font = ShdUiTheme.Fonts.Heavy
			devButton.TextSize = 12
			devButton.TextColor3 = ShdUiTheme.Colors.SignalOrange
			devButton.Text = "DEV"
			devButton.Parent = buttonGui
			ShdUiTheme.AddCorner(devButton, 6)
			ShdUiTheme.AddStroke(devButton, ShdUiTheme.Colors.SignalOrange, 1.1, 0.25)
			devButton.Activated:Connect(function()
				player:SetAttribute("ShdFloatingDevConsoleToggle", os.clock())
			end)
		end
	end
end

function ShoulderLightClient.Start()
	if started then
		return
	end
	started = true

	local survivalFolder = ReplicatedStorage:WaitForChild("SurvivalSystemRemotes")
	local actionEv = survivalFolder:WaitForChild(DayNightConfig.Remotes.DayNightAction) :: RemoteEvent
	local syncEv = survivalFolder:WaitForChild(DayNightConfig.Remotes.DayNightSync) :: RemoteEvent
	actionRemote = actionEv
	syncRemote = syncEv

	buildMinimalAlertsAndMobileToggle()
	refreshMobileButton()

	local function bindPlayer(p: Player)
		if p == Players.LocalPlayer then
			p:GetAttributeChangedSignal(DayNightConfig.Attributes.FlashlightOn):Connect(function()
				refreshMobileButton()
			end)
		end
		if p.Character then
			task.spawn(setupRigState, p, p.Character)
		end
		p.CharacterAdded:Connect(function(char: Model)
			task.spawn(setupRigState, p, char)
		end)
		p.CharacterRemoving:Connect(cleanupRigState)
	end

	for _, p in Players:GetPlayers() do
		bindPlayer(p)
	end
	Players.PlayerAdded:Connect(bindPlayer)

	RunService:BindToRenderStep("SHDShoulderLightAim", Enum.RenderPriority.Last.Value, stepShoulderLightAim)
	RunService.PreSimulation:Connect(stepShoulderLampArmPreSimulation)
	RunService.PreSimulation:Connect(stepTorsoAimPreSimulation)

	syncEv.OnClientEvent:Connect(function(rawPayload: unknown)
		if type(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: { [string]: any }
		if payload.EventKind == "DuskSiren" then
			playSirenTone(true)
			showBanner("WATCHTOWER SIREN: Dusk in 2 minutes. Return to shelter or ready shoulder light.", Color3.fromRGB(154, 74, 24))
		elseif payload.EventKind == "NightFall" then
			playSirenTone(true)
			showBanner("NIGHTFALL: Alpha Hounds hunting. Kill bonus active (1.35x Gold).", Color3.fromRGB(118, 28, 36))
		elseif payload.EventKind == "Dawn" then
			playSirenTone(false)
			showBanner("DAWN BREAKS: Daylight visibility restored.", Color3.fromRGB(46, 86, 114))
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.F and actionRemote then
			actionRemote:FireServer({ Action = "ToggleFlashlight" })
		end
	end)
end

return ShoulderLightClient
