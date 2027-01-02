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
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))
local SoundVariants = require(Shared:WaitForChild("SoundVariants"))
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))

type RigLightState = {
	Char: Model,
	Player: Player?,
	Hum: Humanoid,
	Hrp: BasePart,
	UpperTorso: BasePart,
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

local SHOULDER_LAMP_OPEN_ROOT = CFrame.Angles(math.rad(-18), math.rad(-78), math.rad(18))
local SHOULDER_LAMP_OPEN_ELBOW = CFrame.Angles(math.rad(112), math.rad(18), math.rad(-24))
local SHOULDER_LAMP_OPEN_HEAD = CFrame.Angles(math.rad(-72), 0, math.rad(8))
local SHD_LAMP_ARM_OPEN_TARGET = Vector3.new(0.994, 1.698, -0.297)
local SHD_LAMP_ARM_IK_POLE = Vector3.new(0.994, 1.698, 0.453)

local started = false
local actionRemote: RemoteEvent? = nil
local syncRemote: RemoteEvent? = nil

local mobileBtn: TextButton? = nil
local mobileBtnIcon: Frame? = nil
local mobileBtnLbl: TextLabel? = nil
local alertBanner: TextLabel? = nil
local alertAccent: Frame? = nil

local rigStates: { [Model]: RigLightState } = {}
local lastSentDir: Vector3? = nil
local lastSentAt = 0.0

local function playSirenTone(isUrgent: boolean)
	local primaryId = SoundAssets.Ids.AlertTone
	local variant = SoundVariants.Pick(primaryId)
	local baseVol = if isUrgent then 0.45 else 0.30
	local s = Instance.new("Sound")
	s.SoundId = if variant then variant.Id else primaryId
	s.Volume = baseVol * (if variant then variant.Gain else 1.0)
	s.PlaybackSpeed = if isUrgent then 0.90 else 1.0
	s.SoundGroup = SwordAudioClient.GetBus("SG_UI")
	s.Parent = SoundService
	local seekSec = if variant then variant.Seek else 0.0
	if seekSec > 0.0 and not s.IsLoaded then
		s.TimePosition = 0.0
		s.Loaded:Once(function()
			if s.Parent then
				s.TimePosition = seekSec
			end
		end)
	else
		s.TimePosition = seekSec
	end
	s:Play()
	task.delay(1.2, function()
		if s.Parent then
			s:Stop()
			s:Destroy()
		end
	end)
end

local function showBanner(text: string, bgColor: Color3)
	if not alertBanner then
		return
	end
	alertBanner.Text = text
	if alertAccent then
		alertAccent.BackgroundColor3 = bgColor
	end
	if not UiPlatform.IsMobileLayout() then
		-- A boss bar owns the top centre, so the alert drops below it and its timer
		local bossUp = Players.LocalPlayer:GetAttribute("ShdBossBarVisible") == true
		alertBanner.Position = UDim2.new(0.5, 0, 0, ShdUiTheme.GetSafeTopInsetY() + (if bossUp then 192 else 8))
	end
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
	local ink = if lightOn then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
	mobileBtn.BackgroundColor3 = if lightOn then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.Obsidian
	mobileBtn.BackgroundTransparency = if lightOn then 0.05 else 0.34
	if mobileBtnIcon and mobileBtnLbl then
		ShdIcons.SetColor(mobileBtnIcon, ink)
		mobileBtnLbl.TextColor3 = ink
		mobileBtnLbl.Text = if lightOn then "ON" else "LIGHT"
	end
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
	if not (hum and hum:IsA("Humanoid") and hrp and hrp:IsA("BasePart") and upperTorso and upperTorso:IsA("BasePart")) then
		return
	end
	if not char:IsDescendantOf(Workspace) then
		return
	end

	rigStates[char] = {
		Char = char,
		Player = player,
		Hum = hum,
		Hrp = hrp,
		UpperTorso = upperTorso,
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
			if not lightOn then
				st.CurrentLightDir = nil
				st.SwayTime = 0
			end
			if st.LampArmTarget and st.LampArmTarget.Parent then
				st.LampArmTarget.CFrame = CFrame.new(SHD_LAMP_ARM_OPEN_TARGET)
			end
			continue
		end

		if player and player ~= localPlayer and (camPos - st.Hrp.Position).Magnitude > DayNightConfig.FlashlightCullDist then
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

		-- Aim only the shoulder lamp IK target so the character's UpperTorso/Head stay independent
		local lampTarget = st.LampArmTarget
		if lampTarget and lampTarget.Parent then
			local localDir = st.UpperTorso.CFrame:VectorToObjectSpace(smoothedDir)
			if localDir.Magnitude > 1e-4 then
				localDir = localDir.Unit
				local upVec = if math.abs(localDir.Y) > 0.98 then Vector3.zAxis else Vector3.yAxis
				lampTarget.CFrame = CFrame.lookAt(SHD_LAMP_ARM_OPEN_TARGET, SHD_LAMP_ARM_OPEN_TARGET + localDir, upVec)
			end
		end

		local att = st.UpperTorso:FindFirstChild("SHDShoulderLightAttachment")
		if att and att:IsA("Attachment") then
			local lampLens = st.UpperTorso:FindFirstChild("LampLens")
			local originPos = if lampLens and lampLens:IsA("BasePart") then lampLens.Position else att.WorldPosition
			att.WorldCFrame = CFrame.lookAt(originPos, originPos + smoothedDir)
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

	gui.IgnoreGuiInset = true
	local banner = Instance.new("TextLabel")
	banner.Name = "PhaseAlertBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, ShdUiTheme.GetSafeTopInsetY() + 8)
	banner.Size = UDim2.fromOffset(480, 44)
	banner.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	banner.BackgroundTransparency = 0.12
	banner.BorderSizePixel = 0
	banner.FontFace = ShdUiTheme.Fonts.Bold
	banner.TextSize = 16
	banner.TextWrapped = true
	banner.TextColor3 = ShdUiTheme.Colors.TextPrimary
	banner.Visible = false
	banner.Parent = gui
	alertAccent = ShdUiTheme.AddLeftAccent(banner, ShdUiTheme.Colors.SignalOrange, 4)
	if UiPlatform.IsMobileLayout() then
		banner.TextSize = 14
		MobileHudLayout.PlaceBanner(banner, MobileHudLayout.BannerRow2, 340)
	end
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
		MobileHudLayout.PlaceTopRight(btn, "Flashlight")
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = true
		btn.Parent = buttonGui
		mobileBtnIcon, mobileBtnLbl = ShdIcons.Decorate(btn, "Torch", "LIGHT", ShdUiTheme.Colors.TextPrimary)

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 0)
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
			MobileHudLayout.PlaceTopRight(devButton, "DevTools")
			devButton.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			devButton.BackgroundTransparency = 0.34
			devButton.BorderSizePixel = 0
			devButton.AutoButtonColor = true
			devButton.Parent = buttonGui
			ShdIcons.Decorate(devButton, "Dev", "DEV", ShdUiTheme.Colors.TextPrimary)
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

	syncEv.OnClientEvent:Connect(function(rawPayload: unknown)
		if type(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: { [string]: any }
		if payload.EventKind == "DuskSiren" then
			playSirenTone(true)
			showBanner("Night falls in 2 minutes. Go to the shelter or switch on your light.", Color3.fromRGB(154, 74, 24))
		elseif payload.EventKind == "NightFall" then
			playSirenTone(true)
			showBanner("Night. Alpha hounds are hunting. Kills pay 35% more gold.", Color3.fromRGB(118, 28, 36))
		elseif payload.EventKind == "Dawn" then
			playSirenTone(false)
			showBanner("Morning. You can see clearly again.", Color3.fromRGB(46, 86, 114))
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.F and actionRemote then
			local lp = Players.LocalPlayer
			-- Vehicles use their own lights key
			if
				lp
				and (
					lp:GetAttribute("IsInVehicle") == true
					or lp:GetAttribute("IsDrivingVehicle") == true
				)
			then
				return
			end
			actionRemote:FireServer({ Action = "ToggleFlashlight" })
		end
	end)
end

return ShoulderLightClient
