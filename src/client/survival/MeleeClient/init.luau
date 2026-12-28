--!strict

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local ProceduralMeleeAnim = require(SurvivalShared:WaitForChild("ProceduralMeleeAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local FreeFlowTargetClient = require(script.Parent:WaitForChild("FreeFlowTargetClient"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local Vfx = require(script.Vfx)

type FreeFlowTargetHandle = FreeFlowTargetClient.FreeFlowTargetClient
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type MeleeAttackKind = ProceduralMeleeAnim.MeleeAttackKind
type MeleeAttackMode = MeleeConfig.MeleeAttackMode

export type MeleeClientOptions = {
	FreeFlowTarget: FreeFlowTargetHandle?,
	IsDuelLockedOn: (() -> boolean)?,
	OnLocalSwing: ((
		comboStep: number,
		durationSec: number,
		attackKind: MeleeAttackKind,
		swingDirWorld: Vector3,
		freeFlowTarget: Model?
	) -> number?)?,
	OnLocalHitConfirm: ((hitPos: Vector3, comboStep: number, swingDirWorld: Vector3) -> ())?,
	OnRemoteSwing: ((attackerChar: Model, comboStep: number, attackKind: MeleeAttackKind?) -> ())?,
	OnSwingCameraKick: ((swingDirWorld: Vector3, intensity: number) -> ())?,
	CanSwing: (() -> boolean)?,
}

export type MeleeClient = {
	TriggerQuickAttack: (self: MeleeClient) -> (),
	TriggerHeavyAttack: (self: MeleeClient) -> (),
	ApplyDeflectRecoil: (self: MeleeClient, extraSec: number) -> (),
	Destroy: (self: MeleeClient) -> (),
}

local MeleeClient = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local function isCharacterBlockedFromMelee(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if
		character:GetAttribute(LimbConfig.IsDeadAttribute) == true
		or character:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
	then
		return true
	end
	local downedState = character:GetAttribute(ATTR.DownedState)
	if typeof(downedState) == "string" and downedState ~= "None" then
		return true
	end
	if character:GetAttribute(ATTR.IsCarrying) == true or character:GetAttribute(ATTR.FinisherActive) == true then
		return true
	end
	local mode = character:GetAttribute("ActiveRagdollMode")
	if mode == "FullRagdoll" then
		return true
	end
	-- Allow fighting left-handed if right arm is broken/severed; only block once both fighting arms are broken
	return character:GetAttribute(ATTR.GuardBroken) == true
end

local function computeAttackOriginAndDir(char: Model, lockedTarget: Model?): (Vector3, Vector3)
	local rootInst = char:FindFirstChild("HumanoidRootPart")
	local rootPart = if rootInst and rootInst:IsA("BasePart") then rootInst :: BasePart else nil
	local camera = Workspace.CurrentCamera
	local origin = if rootPart
		then rootPart.Position + Vector3.new(0, 0.8, 0)
		elseif camera then camera.CFrame.Position
		else Vector3.zero

	if lockedTarget and lockedTarget:IsDescendantOf(Workspace) and rootPart then
		local tRoot = lockedTarget:FindFirstChild("HumanoidRootPart") or lockedTarget:FindFirstChild("UpperTorso")
		if tRoot and tRoot:IsA("BasePart") then
			local toTarget = tRoot.Position - rootPart.Position
			local flat = Vector3.new(toTarget.X, toTarget.Y * 0.25, toTarget.Z)
			if flat.Magnitude > 1e-3 then
				return origin, flat.Unit
			end
		end
	end

	local dir = if camera
		then Vector3.new(camera.CFrame.LookVector.X, camera.CFrame.LookVector.Y * 0.45, camera.CFrame.LookVector.Z)
		elseif rootPart then rootPart.CFrame.LookVector
		else Vector3.new(0, 0, -1)
	if dir.Magnitude > 1e-4 then
		return origin, dir.Unit
	end
	return origin, Vector3.new(0, 0, -1)
end

function MeleeClient.new(remotes: SurvivalRemoteBundle, options: MeleeClientOptions?): MeleeClient
	local opts: MeleeClientOptions = options or {}
	local freeFlow = opts.FreeFlowTarget
	local connections: { RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}
	local equippedBlade: Tool? = nil
	local nextAttackAllowedAt = 0.0
	local lastQuickSwingAt = 0.0
	local comboStep = 0
	local heavyToggle = false
	local swingSeq = 0
	local rmbDownAt: number? = nil
	local rmbDownPos: Vector2? = nil

	local function clearCharConnections()
		for _, conn in charConnections do
			conn:Disconnect()
		end
		table.clear(charConnections)
	end

	local preloadedBladeTools: { [Tool]: boolean } = {}

	local function preloadBladeSurfaceTextures(tool: Tool)
		if preloadedBladeTools[tool] then
			return
		end
		preloadedBladeTools[tool] = true
		task.spawn(function()
			local meshes: { Instance } = {}
			for _, desc in tool:GetDescendants() do
				if desc:IsA("MeshPart") then
					table.insert(meshes, desc)
				end
			end
			if #meshes > 0 then
				pcall(function()
					ContentProvider:PreloadAsync(meshes)
				end)
			end
		end)
	end

	local function watchCharacter(character: Model?)
		clearCharConnections()
		equippedBlade = nil
		if freeFlow then
			freeFlow:SetCanChangeTarget(true)
		end
		if not character then
			return
		end

		local function onChildAdded(child: Instance)
			if MeleeConfig.IsMeleeBlade(child) then
				local bladeTool = child :: Tool
				equippedBlade = bladeTool
				preloadBladeSurfaceTextures(bladeTool)
			end
		end

		local function onChildRemoved(child: Instance)
			if child == equippedBlade then
				equippedBlade = nil
				if freeFlow then
					freeFlow:SetCanChangeTarget(true)
				end
			end
		end

		for _, child in character:GetChildren() do
			onChildAdded(child)
		end

		table.insert(charConnections, character.ChildAdded:Connect(onChildAdded))
		table.insert(charConnections, character.ChildRemoved:Connect(onChildRemoved))
	end

	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(watchCharacter))
	table.insert(
		connections,
		localPlayer.CharacterRemoving:Connect(function()
			clearCharConnections()
			equippedBlade = nil
		end)
	)

	local function executeAttack(isHeavy: boolean)
		if opts.IsDuelLockedOn and opts.IsDuelLockedOn() then
			return
		end
		if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		local blade = equippedBlade
		local char = localPlayer.Character
		if not blade or not char or blade.Parent ~= char then
			return
		end
		if isCharacterBlockedFromMelee(char) then
			return
		end
		if opts.CanSwing and not opts.CanSwing() then
			return
		end

		local stats = MeleeConfig.ReadFromTool(blade)
		local ffCfg = MeleeConfig.FreeFlow
		local now = os.clock()
		if now < nextAttackAllowedAt then
			return
		end

		local rootInst = char:FindFirstChild("HumanoidRootPart")
		local rootPart = if rootInst and rootInst:IsA("BasePart") then rootInst :: BasePart else nil
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local isAirborne = humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air
		local planarSpeed = 0.0
		if rootPart then
			local v = rootPart.AssemblyLinearVelocity
			planarSpeed = math.sqrt(v.X * v.X + v.Z * v.Z)
		end

		local lockedTarget = if freeFlow then freeFlow:GetCurrentTarget() else nil
		local attackKind: MeleeAttackKind
		local attackMode: MeleeAttackMode
		local stepForAnim: number
		local swingDur: number
		local cooldownSec: number

		local lengthMult = MeleeConfig.GetLengthDurationMult(stats.BladeLengthStuds)
		local baseCooldown = stats.CooldownSec * lengthMult

		if isHeavy and not isAirborne then
			heavyToggle = not heavyToggle
			if heavyToggle then
				attackKind = "HeavySlam"
				attackMode = "HeavySlam"
				stepForAnim = 6
				swingDur = 0.60 * lengthMult
			else
				attackKind = "HeavyWhirlwind"
				attackMode = "HeavyWhirlwind"
				stepForAnim = 7
				swingDur = 0.66 * lengthMult
			end
			comboStep = 0
			cooldownSec = baseCooldown * ffCfg.HeavyCooldownMult
		else
			if (now - lastQuickSwingAt) <= stats.ComboWindowSec then
				comboStep = (comboStep % 3) + 1
			else
				comboStep = 1
			end
			lastQuickSwingAt = now
			stepForAnim = comboStep
			attackMode = "Quick"
			if isAirborne then
				attackKind = "Jump"
				swingDur = math.min(baseCooldown * 0.96, 0.54 * lengthMult)
			elseif comboStep == 1 and planarSpeed >= ProceduralMeleeAnim.RunningSlashSpeedThreshold and lockedTarget == nil then
				attackKind = "Running"
				swingDur = math.min(baseCooldown * 0.86, 0.46 * lengthMult)
			else
				attackKind = "Normal"
				swingDur = if comboStep == 3
					then math.min(baseCooldown * 0.96, 0.54 * lengthMult)
					else math.min(baseCooldown * 0.86, 0.46 * lengthMult)
			end
			cooldownSec = baseCooldown
		end

		local startOrigin, startDir = computeAttackOriginAndDir(char, lockedTarget)

		-- Trigger Free-Flow gap-closer dash + animation; returns dashDur (0 if already close or no target)
		local dashDur = 0.0
		if opts.OnLocalSwing then
			local ret = opts.OnLocalSwing(stepForAnim, swingDur, attackKind, startDir, lockedTarget)
			if typeof(ret) == "number" and ret > 0.0 then
				dashDur = ret
			end
		end

		-- Lock cooldown & target switching cleanly across the dash + active slash window so follow-up server hits never drop
		nextAttackAllowedAt = now + dashDur + cooldownSec
		swingSeq += 1
		local mySeq = swingSeq
		if freeFlow then
			freeFlow:SetCanChangeTarget(false)
			task.delay(dashDur + swingDur * 0.62, function()
				if swingSeq == mySeq and freeFlow then
					freeFlow:SetCanChangeTarget(true)
				end
			end)
		end

		if dashDur > 0.02 then
			Vfx.SpawnDashBurst(startOrigin, startDir)
		end

		-- Sync server hitbox check & slash VFX to arrival + blade crossing (like PerformAttack Animation Event)
		local impactDelay = if dashDur > 0.02
			then (dashDur + (if attackKind == "HeavySlam" then 0.10 else 0.06))
			elseif attackKind == "HeavySlam" then 0.18
			elseif attackKind == "HeavyWhirlwind" then 0.14
			else 0.07

		task.delay(impactDelay, function()
			if swingSeq ~= mySeq then
				return
			end
			local liveChar = localPlayer.Character
			if not liveChar or liveChar ~= char or not equippedBlade or equippedBlade.Parent ~= liveChar then
				return
			end
			if isCharacterBlockedFromMelee(liveChar) then
				return
			end

			local hitOrigin, hitDir = computeAttackOriginAndDir(liveChar, lockedTarget)
			Vfx.SpawnSlashVisual(hitOrigin, hitDir, stepForAnim, nil, attackKind)
			SwordAudioClient.PlaySwing(hitOrigin, isHeavy, stepForAnim)
			if opts.OnSwingCameraKick then
				local rightVec = Vector3.new(-hitDir.Z, 0, hitDir.X)
				local kickDir = if attackKind == "HeavySlam" or attackKind == "Jump" or stepForAnim == 3
					then hitDir
					elseif stepForAnim == 2 then -rightVec
					else rightVec
				local kickStrength = if attackKind == "HeavySlam"
					then 0.40
					elseif attackKind == "HeavyWhirlwind" then 0.36
					elseif attackKind == "Jump" then 0.34
					elseif stepForAnim == 3 then 0.28
					elseif attackKind == "Running" then 0.24
					else 0.17
				opts.OnSwingCameraKick(kickDir, kickStrength)
			end
			remotes.MeleeSwing:FireServer(hitOrigin, hitDir, stepForAnim, attackMode)
		end)
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				executeAttack(false)
			elseif input.KeyCode == Enum.KeyCode.Q then
				executeAttack(true)
			elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
				if equippedBlade and localPlayer.Character and equippedBlade.Parent == localPlayer.Character then
					if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
						executeAttack(true)
					else
						rmbDownAt = os.clock()
						rmbDownPos = UserInputService:GetMouseLocation()
					end
				end
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.MouseButton2 then
				return
			end
			local downAt = rmbDownAt
			local downPos = rmbDownPos
			rmbDownAt = nil
			rmbDownPos = nil
			if not downAt or not downPos then
				return
			end
			-- Quick tap RMB (< 0.22s, < 10px drag) triggers Heavy Attack; holding/dragging RMB still orbits camera cleanly
			local elapsed = os.clock() - downAt
			local movedPx = (UserInputService:GetMouseLocation() - downPos).Magnitude
			if elapsed <= 0.22 and movedPx <= 10.0 then
				executeAttack(true)
			end
		end)
	)

	table.insert(
		connections,
		remotes.MeleeVisual.OnClientEvent:Connect(
			function(
				attackerChar: unknown,
				origin: unknown,
				dir: unknown,
				comboIdx: unknown,
				hitPos: unknown,
				rawAttackMode: unknown,
				rawHitLimb: unknown
			)
				if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
					return
				end
				local resolvedHit = if typeof(hitPos) == "Vector3" then hitPos :: Vector3 else nil
				local hitLimb = if typeof(rawHitLimb) == "string" then rawHitLimb :: string else nil
				local idx = if typeof(comboIdx) == "number" then math.clamp(math.floor(comboIdx), 1, 7) else 1
				local remoteKind: MeleeAttackKind? = if rawAttackMode == "HeavyWhirlwind" or idx == 7
					then "HeavyWhirlwind"
					elseif rawAttackMode == "HeavySlam" or idx == 6 then "HeavySlam"
					else nil

				if attackerChar == localPlayer.Character then
					if resolvedHit then
						Vfx.SpawnHitSparks(resolvedHit)
						if hitLimb ~= "Monster" then
							SwordAudioClient.PlayFleshHit(resolvedHit, idx >= 6, idx == 3 or idx >= 6, hitLimb)
						end
						if opts.OnLocalHitConfirm then
							opts.OnLocalHitConfirm(resolvedHit, idx, dir :: Vector3)
						end
					end
					return
				end
				if typeof(attackerChar) == "Instance" and attackerChar:IsA("Model") and opts.OnRemoteSwing then
					opts.OnRemoteSwing(attackerChar :: Model, idx, remoteKind)
				end
				Vfx.SpawnSlashVisual(origin :: Vector3, dir :: Vector3, idx, resolvedHit, remoteKind)
				SwordAudioClient.PlaySwing(origin :: Vector3, idx >= 6, idx)
				if resolvedHit and hitLimb ~= "Monster" then
					SwordAudioClient.PlayFleshHit(resolvedHit, idx >= 6, idx == 3 or idx >= 6, hitLimb)
				end
			end
		)
	)

	SwordAudioClient.Preload()

	local self = {} :: MeleeClient
	function self:TriggerQuickAttack()
		executeAttack(false)
	end
	function self:TriggerHeavyAttack()
		executeAttack(true)
	end
	function self:ApplyDeflectRecoil(extraSec: number)
		-- Sync client swing lock with server FreeFlowDeflect recoil so follow-up clicks never get silently dropped
		nextAttackAllowedAt = math.max(nextAttackAllowedAt, os.clock() + math.max(extraSec, 0.0))
	end
	function self:Destroy()
		clearCharConnections()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		equippedBlade = nil
	end
	return self
end

return MeleeClient
