--!strict

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

type DuelDodgeDir = DuelConfig.DuelDodgeDir
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type QuickDodgeOptions = {
	IsDuelLockedOn: (() -> boolean)?,
	OnLocalDodge: ((dodgeDir: DuelDodgeDir, durationSec: number, stage: number?) -> ())?,
	CanDodge: (() -> boolean)?,
	OnBeforeDodgeSend: (() -> ())?,
}

export type QuickDodgeClient = {
	TriggerQuickDodge: (self: QuickDodgeClient, explicitDir: DuelDodgeDir?) -> (),
	CancelSprint: (self: QuickDodgeClient) -> (),
	ToggleWalkMode: (self: QuickDodgeClient) -> (),
	SetMobileSprintState: (self: QuickDodgeClient, active: boolean) -> (),
	Destroy: (self: QuickDodgeClient) -> (),
}

local ATTR = SurvivalTypes.Attributes
local LOCAL_RATE_GUARD_SEC = 0.16
local DOUBLE_TAP_WINDOW_SEC = 0.24
local SMART_SHIFT_HOLD_SEC = 0.18

local KEY_TO_DODGE_DIR: { [Enum.KeyCode]: DuelDodgeDir } = table.freeze({
	[Enum.KeyCode.W] = "Forward",
	[Enum.KeyCode.S] = "Back",
	[Enum.KeyCode.A] = "Left",
	[Enum.KeyCode.D] = "Right",
})

local QuickDodgeClient = {}
local localPlayer = Players.LocalPlayer

local function isIncapacitated(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return true
	end
	if
		char:GetAttribute(LimbConfig.IsDeadAttribute) == true
		or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
		or char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
	then
		return true
	end
	local mode = char:GetAttribute("ActiveRagdollMode")
	if mode == "FullRagdoll" then
		return true
	end
	local downed = char:GetAttribute(ATTR.DownedState)
	if typeof(downed) == "string" and downed ~= "None" then
		return true
	end
	if char:GetAttribute(ATTR.IsCarrying) == true or char:GetAttribute(ATTR.FinisherActive) == true then
		return true
	end
	local nowServer = Workspace:GetServerTimeNow()
	local exhUntil = char:GetAttribute(ATTR.DuelExhaustUntil)
	if typeof(exhUntil) == "number" and exhUntil > nowServer then
		return true
	end
	return false
end

local function spawnDashStepFx(root: BasePart, dir: DuelDodgeDir, stage: number)
	local cam = Workspace.CurrentCamera
	local refCF = if cam then cam.CFrame else root.CFrame
	local vec = if dir == "Left"
		then -refCF.RightVector
		elseif dir == "Right" then refCF.RightVector
		elseif dir == "Forward" then refCF.LookVector
		else -refCF.LookVector
	local flat = Vector3.new(vec.X, 0, vec.Z)
	local forward = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local isRoll = stage == 2

	local streak = Instance.new("Part")
	streak.Name = if isRoll then "QuickDodgeRollStreakFx" else "QuickDodgeStreakFx"
	streak.Anchored = true
	streak.CanCollide = false
	streak.CanTouch = false
	streak.CanQuery = false
	streak.CastShadow = false
	streak.Material = Enum.Material.Neon
	streak.Color = if isRoll then Color3.fromRGB(251, 191, 36) else Color3.fromRGB(203, 213, 225)
	streak.Transparency = if isRoll then 0.28 else 0.45
	streak.Size = if isRoll then Vector3.new(0.65, 0.18, 3.0) else Vector3.new(0.42, 0.14, 2.2)
	local basePos = root.Position + Vector3.new(0, -1.7, 0)
	streak.CFrame = CFrame.lookAt(basePos, basePos + forward * 4.0)
	streak.Parent = Workspace

	TweenService:Create(streak, TweenInfo.new(if isRoll then 0.24 else 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = if isRoll then Vector3.new(0.14, 0.05, 6.8) else Vector3.new(0.12, 0.05, 4.6),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(streak, 0.28)

	-- Stage 2 Long Evasive Roll adds a distinct low burst ring at takeoff
	if isRoll then
		local ring = Instance.new("Part")
		ring.Name = "RollTakeoffRingFx"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanTouch = false
		ring.CanQuery = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(245, 158, 11)
		ring.Transparency = 0.32
		ring.Size = Vector3.new(0.12, 2.2, 2.2)
		ring.CFrame = CFrame.new(basePos) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = Workspace
		TweenService:Create(ring, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.04, 7.2, 7.2),
			Transparency = 1.0,
		}):Play()
		Debris:AddItem(ring, 0.26)
	end
end

function QuickDodgeClient.new(
	remotes: SurvivalRemoteBundle,
	options: QuickDodgeOptions?
): QuickDodgeClient
	local opts: QuickDodgeOptions = options or {}
	local connections: { RBXScriptConnection } = {}
	local lastTriggerAt = 0.0
	local lastConfirmedDodgeAt = 0.0
	local lastConfirmedDodgeStage = 0
	local lastKeyTapAt: { [Enum.KeyCode]: number } = {}
	local idleSideToggle = false
	local shiftDown = false
	local shiftPressedAt = 0.0
	local shiftSprintTriggered = false
	local mobileSprintRequested = false
	local sentSprintState = false
	local lastSprintRequestAt = 0.0
	local destroyed = false

	local function canLocalCharacterSprint(char: Model): boolean
		if isIncapacitated(char) then
			return false
		end
		if opts.IsDuelLockedOn and opts.IsDuelLockedOn() then
			return false
		end
		if opts.CanDodge and not opts.CanDodge() then
			return false
		end
		local mode = char:GetAttribute("ActiveRagdollMode")
		if mode ~= nil and mode ~= "ActiveWalk" then
			return false
		end
		local simLimp = char:GetAttribute("ActiveSimulatedLimp")
		if typeof(simLimp) == "string" and simLimp ~= "None" then
			return false
		end
		for partName in LimbConfig.LegNameSet do
			local part = char:FindFirstChild(partName)
			if part and part:IsA("BasePart") then
				if part:GetAttribute("LimbSevered") == true then
					return false
				end
				local hp = part:GetAttribute("LimbHealth")
				local maxHp = part:GetAttribute("LimbMaxHealth")
				if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0.0 then
					if (hp / maxHp) <= LimbConfig.InjuredThresholdRatio then
						return false
					end
				end
			end
		end
		local actorAction = char:GetAttribute(ATTR.DownedActorAction)
		if typeof(actorAction) == "string" and actorAction ~= "" then
			return false
		end
		if char:GetAttribute(ATTR.CarvingMonster) == true or char:GetAttribute("LocalCarvingMonster") == true then
			return false
		end
		local medEnds = char:GetAttribute(ATTR.MedicalActionEndsAt)
		if typeof(medEnds) == "number" and Workspace:GetServerTimeNow() < medEnds then
			return false
		end
		local tool = char:FindFirstChildOfClass("Tool")
		if tool and tool:GetAttribute(ATTR.IsReloading) == true then
			return false
		end
		if localPlayer:GetAttribute("ShdIsAiming") == true or localPlayer:GetAttribute("ShdTriggerHeld") == true then
			return false
		end
		local reloadPend = localPlayer:GetAttribute("ShdReloadPendingUntil")
		if typeof(reloadPend) == "number" and os.clock() < reloadPend then
			return false
		end
		local stamAttr = char:GetAttribute(ATTR.DuelStamina)
		local minStam = if sentSprintState or char:GetAttribute(ATTR.IsSprinting) == true
			then DuelConfig.Stamina.SprintStopFloorStamina + 0.25
			else DuelConfig.Stamina.SprintMinStartStamina
		if typeof(stamAttr) == "number" and stamAttr < minStam then
			return false
		end
		return true
	end

	local function sendSprintState(active: boolean)
		if sentSprintState == active then
			return
		end
		sentSprintState = active
		lastSprintRequestAt = os.clock()
		remotes.DuelAction:FireServer("SprintState", active)
	end

	local function cancelSprintInternal()
		mobileSprintRequested = false
		if shiftSprintTriggered then
			-- Require a fresh Shift press or kept-down recovery after explicit combat cancel
			shiftDown = false
			shiftSprintTriggered = false
		end
		local char = localPlayer.Character
		if sentSprintState or (char ~= nil and char:GetAttribute(ATTR.IsSprinting) == true) then
			sentSprintState = false
			remotes.DuelAction:FireServer("SprintState", false)
		end
	end

	local function resolveDodgeDir(char: Model, explicitDir: DuelDodgeDir?): DuelDodgeDir
		if explicitDir and explicitDir ~= "None" then
			return explicitDir
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart")
		if hum and root and root:IsA("BasePart") and hum.MoveDirection.Magnitude > 0.15 then
			local localMove = root.CFrame:VectorToObjectSpace(hum.MoveDirection)
			if localMove.X < -0.35 then
				return "Left"
			elseif localMove.X > 0.35 then
				return "Right"
			elseif localMove.Z < -0.35 then
				return "Forward"
			else
				return "Back"
			end
		end
		-- Alternate lateral sidestep when stationary so idle dodges step out of Charge corridors cleanly
		idleSideToggle = not idleSideToggle
		return if idleSideToggle then "Right" else "Left"
	end

	local function isInVehicle(char: Model?): boolean
		if
			localPlayer:GetAttribute("IsInVehicle") == true
			or localPlayer:GetAttribute("IsDrivingVehicle") == true
			or localPlayer:GetAttribute("ShdDownedMenuOpen") == true
		then
			return true
		end
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		return hum ~= nil and hum.SeatPart ~= nil
	end

	local function triggerQuickDodgeInternal(explicitDir: DuelDodgeDir?)
		if opts.IsDuelLockedOn and opts.IsDuelLockedOn() then
			return
		end
		if opts.CanDodge and not opts.CanDodge() then
			return
		end
		local now = os.clock()
		if (now - lastTriggerAt) < LOCAL_RATE_GUARD_SEC then
			return
		end
		local char = localPlayer.Character
		if not char or isIncapacitated(char) then
			return
		end
		if char:GetAttribute(ATTR.DuelOos) == true then
			local stamAttr = char:GetAttribute(ATTR.DuelStamina)
			if typeof(stamAttr) == "number" and stamAttr < DuelConfig.Stamina.DodgeCost then
				return
			end
		end
		local tCfg = DuelConfig.Timing
		local sinceConfirmed = now - lastConfirmedDodgeAt
		local isChainRoll = lastConfirmedDodgeStage == 1
			and sinceConfirmed >= (tCfg.DodgeChainMinSec - 0.02)
			and sinceConfirmed <= (tCfg.DodgeChainWindowSec + 0.02)
		if not isChainRoll then
			local requiredCd = if lastConfirmedDodgeStage == 2 then tCfg.RollDodgeCooldownSec else tCfg.DodgeCooldownSec
			if sinceConfirmed < (requiredCd - 0.03) then
				return
			end
		end
		lastTriggerAt = now
		if isInVehicle(char) then
			return
		end
		cancelSprintInternal()
		local dir = resolveDodgeDir(char, explicitDir)
		if opts.OnBeforeDodgeSend then
			opts.OnBeforeDodgeSend()
		end
		remotes.DuelAction:FireServer("QuickDodge", dir)
	end

	-- PC Multi-Input: Smart LeftShift (tap < 0.18s = Quick Dodge, hold >= 0.18s = ALS Sprint), LeftControl, or Double-Tap WASD
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if isInVehicle(localPlayer.Character) then
				return
			end
			local key = input.KeyCode
			if key == Enum.KeyCode.LeftShift then
				if localPlayer:GetAttribute("ShdScopeZoomActive") == true then
					return
				end
				shiftDown = true
				shiftPressedAt = os.clock()
				shiftSprintTriggered = false
				return
			elseif key == Enum.KeyCode.LeftControl then
				triggerQuickDodgeInternal(nil)
				return
			end
			local tapDir = KEY_TO_DODGE_DIR[key]
			if tapDir then
				local now = os.clock()
				local prev = lastKeyTapAt[key] or 0.0
				if (now - prev) <= DOUBLE_TAP_WINDOW_SEC then
					lastKeyTapAt[key] = 0.0
					triggerQuickDodgeInternal(tapDir)
				else
					lastKeyTapAt[key] = now
				end
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.KeyCode ~= Enum.KeyCode.LeftShift then
				return
			end
			local wasDown = shiftDown
			local wasSprint = shiftSprintTriggered
			local heldSec = os.clock() - shiftPressedAt
			shiftDown = false
			shiftSprintTriggered = false
			if not mobileSprintRequested then
				sendSprintState(false)
			end
			if
				wasDown
				and not wasSprint
				and heldSec < SMART_SHIFT_HOLD_SEC
				and localPlayer:GetAttribute("ShdScopeZoomActive") ~= true
				and not GuiService.MenuIsOpen
				and UserInputService:GetFocusedTextBox() == nil
			then
				triggerQuickDodgeInternal(nil)
			end
		end)
	)

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			if destroyed then
				return
			end
			if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				if shiftDown or mobileSprintRequested or sentSprintState then
					shiftDown = false
					shiftSprintTriggered = false
					cancelSprintInternal()
				end
				return
			end

			local now = os.clock()
			if shiftDown and not shiftSprintTriggered and (now - shiftPressedAt) >= SMART_SHIFT_HOLD_SEC then
				shiftSprintTriggered = true
			end

			local char = localPlayer.Character
			if not char then
				sentSprintState = false
				return
			end

			-- Sync local sent flag if server force-stopped Sprint (e.g. Stamina hit 2.0 floor)
			if sentSprintState and char:GetAttribute(ATTR.IsSprinting) ~= true and (now - lastSprintRequestAt) > 0.35 then
				sentSprintState = false
			end

			local hum = char:FindFirstChildOfClass("Humanoid")
			local hasMoveIntent = hum ~= nil and hum.MoveDirection.Magnitude >= 0.12
			local wantsSprint = (shiftSprintTriggered or mobileSprintRequested)
				and hasMoveIntent
				and canLocalCharacterSprint(char)

			if wantsSprint then
				sendSprintState(true)
			elseif sentSprintState then
				sendSprintState(false)
			end
		end)
	)

	-- DuelClient handles Left/Right/Back audio+movement; QuickDodgeClient handles Forward + Stage 1/2 VFX
	table.insert(
		connections,
		remotes.DuelEvent.OnClientEvent:Connect(function(kind: unknown, a1: unknown, a2: unknown, a3: unknown)
			if kind ~= "DodgeEvade" then
				return
			end
			local dodger = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
			local localChar = localPlayer.Character
			if not dodger or dodger ~= localChar then
				return
			end
			local dir = a2
			if dir ~= "Left" and dir ~= "Right" and dir ~= "Back" and dir ~= "Forward" then
				return
			end
			local stage = if typeof(a3) == "number" and a3 == 2 then 2 else 1
			lastConfirmedDodgeAt = os.clock()
			lastConfirmedDodgeStage = stage
			local dur = if stage == 2 then DuelConfig.Timing.RollDodgeDurationSec else DuelConfig.Timing.DodgeDurationSec

			local root = dodger:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				spawnDashStepFx(root, dir :: DuelDodgeDir, stage)
				-- Apply planar LinearVelocity dash relative to Camera so Left/Right/Forward/Back match player view
				local cam = Workspace.CurrentCamera
				local refCF = if cam then cam.CFrame else root.CFrame
				local rawVec = if dir == "Left"
					then -refCF.RightVector
					elseif dir == "Right" then refCF.RightVector
					elseif dir == "Forward" then refCF.LookVector
					else -refCF.LookVector
				local flat = Vector3.new(rawVec.X, 0, rawVec.Z)
				local dashDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
				local dashSpeed = if stage == 2 then DuelConfig.Timing.RollDodgeSpeedStuds else DuelConfig.Timing.DodgeSpeedStuds
				local dashDur = dur * 0.82

				local oldAtt = root:FindFirstChild("QuickDodgeDashAttachment")
				if oldAtt then
					oldAtt:Destroy()
				end
				local dashAtt = Instance.new("Attachment")
				dashAtt.Name = "QuickDodgeDashAttachment"
				dashAtt.Parent = root

				local lv = Instance.new("LinearVelocity")
				lv.Name = "QuickDodgeLinearVelocity"
				lv.Attachment0 = dashAtt
				lv.RelativeTo = Enum.ActuatorRelativeTo.World
				lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
				lv.PrimaryTangentAxis = Vector3.xAxis
				lv.SecondaryTangentAxis = Vector3.zAxis
				lv.PlaneVelocity = Vector2.new(dashDir.X * dashSpeed, dashDir.Z * dashSpeed)
				lv.MaxForce = 45000
				lv.Parent = dashAtt
				Debris:AddItem(dashAtt, dashDur)

				if dir == "Forward" then
					SwordAudioClient.PlayDodgeWhoosh(root.Position, stage)
				end
			end
			if dir == "Forward" and opts.OnLocalDodge then
				opts.OnLocalDodge("Forward", dur, stage)
			end
		end)
	)

	local self = {} :: QuickDodgeClient

	function self:TriggerQuickDodge(explicitDir: DuelDodgeDir?)
		triggerQuickDodgeInternal(explicitDir)
	end

	function self:CancelSprint()
		cancelSprintInternal()
	end

	function self:ToggleWalkMode()
		local char = localPlayer.Character
		if not char or isIncapacitated(char) then
			return
		end
		if opts.CanDodge and not opts.CanDodge() then
			return
		end
		local nextWalk = char:GetAttribute(ATTR.IsWalkToggled) ~= true
		if nextWalk then
			cancelSprintInternal()
		end
		remotes.DuelAction:FireServer("WalkToggle", nextWalk)
	end

	function self:SetMobileSprintState(active: boolean)
		mobileSprintRequested = active
		if not active and not shiftSprintTriggered then
			sendSprintState(false)
		end
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		cancelSprintInternal()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
	end

	return self
end

return QuickDodgeClient
