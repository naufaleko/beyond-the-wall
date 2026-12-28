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
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local ProceduralMeleeAnim = require(SurvivalShared:WaitForChild("ProceduralMeleeAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local DuelGuardWidgetClient = require(script.Parent:WaitForChild("DuelGuardWidgetClient"))
local FreeFlowTargetClient = require(script.Parent:WaitForChild("FreeFlowTargetClient"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

type GuardDirection = DuelConfig.GuardDirection
type DuelDodgeDir = DuelConfig.DuelDodgeDir
type DuelReactionKind = DuelConfig.DuelReactionKind
type DuelGuardWidget = DuelGuardWidgetClient.DuelGuardWidgetClient
type FreeFlowTarget = FreeFlowTargetClient.FreeFlowTargetClient
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type DuelClientOptions = {
	FreeFlowTarget: FreeFlowTarget?,
	GuardWidget: DuelGuardWidget,
	OnLockTargetChanged: ((target: Model?) -> ())?,
	OnLocalGuardChanged: ((dir: GuardDirection) -> ())?,
	OnLocalDuelAttack: ((
		dir: GuardDirection,
		isHeavy: boolean,
		durationSec: number,
		isRiposte: boolean?,
		targetModel: Model?,
		comboStep: number?
	) -> ())?,
	OnLocalDuelReaction: ((kind: DuelReactionKind, durationSec: number) -> ())?,
	OnLocalDuelDodge: ((dodgeDir: DuelDodgeDir, durationSec: number, stage: number?) -> ())?,
	OnRemoteDuelAttack: ((
		attackerChar: Model,
		dir: GuardDirection,
		isHeavy: boolean,
		durationSec: number,
		initialElapsedSec: number?,
		comboStep: number?
	) -> ())?,
	OnRemoteDuelReaction: ((targetChar: Model, kind: DuelReactionKind, durationSec: number) -> ())?,
	OnCameraPunch: ((dirWorld: Vector3, intensity: number) -> ())?,
	OnHitStop: ((durationSec: number) -> ())?,
	OnFreeFlowDeflected: ((extraCooldownSec: number) -> ())?,
	CanDuelAct: (() -> boolean)?,
	CanDuelDodge: (() -> boolean)?,
	OnBeforeDodgeSend: (() -> ())?,
}

export type DuelClient = {
	IsLockedOn: (self: DuelClient) -> boolean,
	GetLockedTarget: (self: DuelClient) -> Model?,
	GetPlayerGuard: (self: DuelClient) -> GuardDirection,
	IsEnemyShieldBroken: (self: DuelClient) -> boolean,
	IsIncomingParryWindow: (self: DuelClient) -> boolean,
	ToggleLockOn: (self: DuelClient) -> (),
	Unlock: (self: DuelClient) -> (),
	SetGuard: (self: DuelClient, dir: GuardDirection) -> (),
	TriggerLight: (self: DuelClient) -> (),
	TriggerHeavyOrParry: (self: DuelClient) -> (),
	TriggerDodge: (self: DuelClient) -> (),
	Destroy: (self: DuelClient) -> (),
}

local DuelClient = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes
local MOUSE_GUARD_DEADZONE_PX = 10.5

local function getRootPart(model: Model?): BasePart?
	if not model or not model:IsDescendantOf(Workspace) then
		return nil
	end
	local r = model:FindFirstChild("HumanoidRootPart")
	if r and r:IsA("BasePart") then
		return r
	end
	return nil
end

local function isLivingOpponent(localChar: Model, candidate: Model?): boolean
	if not candidate or candidate == localChar or not candidate:IsDescendantOf(Workspace) then
		return false
	end
	if candidate:GetAttribute(ATTR.IsMonster) == true then
		return false
	end
	local hum = candidate:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	if candidate:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return false
	end
	if RigUtils.AreInSameParty(localChar, candidate) then
		return false
	end
	return getRootPart(candidate) ~= nil
end


local DuelVfx = require(script.DuelVfx)
local WeaponsFolder = Shared:WaitForChild("WeaponsController")
local WeaponsConfig = require(WeaponsFolder:WaitForChild("Config"))
local WeaponsVFX = require(WeaponsFolder:WaitForChild("Vfx"))
local WeaponsAudio = require(WeaponsFolder:WaitForChild("Audio"))
local WeaponsFeel = require(WeaponsFolder:WaitForChild("Feel"))

local function getSpecialWeaponInfo(model: Model?): (string?, any?)
	if not model then
		return nil, nil
	end
	for _, child in model:GetChildren() do
		if child:IsA("Tool") then
			local attr = child:GetAttribute("WeaponId")
			if typeof(attr) == "string" and WeaponsConfig.weapons[attr] ~= nil then
				return attr, WeaponsConfig.weapons[attr]
			end
		end
	end
	local modelAttr = model:GetAttribute("WeaponId")
	if typeof(modelAttr) == "string" and WeaponsConfig.weapons[modelAttr] ~= nil then
		return modelAttr, WeaponsConfig.weapons[modelAttr]
	end
	local equippedAttr = model:GetAttribute("EquippedWeapon")
	if typeof(equippedAttr) == "string" and WeaponsConfig.weapons[equippedAttr] ~= nil then
		return equippedAttr, WeaponsConfig.weapons[equippedAttr]
	end
	return nil, nil
end

local function getSpecialComboSpec(wCfg: any, dir: GuardDirection, comboStep: number): any
	local combos = wCfg.combos
	if not combos or #combos == 0 then
		return nil
	end
	if comboStep >= 3 and combos[3] then
		return combos[3]
	end
	if dir == "Top" and combos[3] then
		return combos[3]
	elseif dir == "Right" and combos[2] then
		return combos[2]
	end
	return combos[math.clamp(comboStep, 1, #combos)] or combos[1]
end

local function setSpecialTrails(model: Model?, enabled: boolean)
	if not model then
		return
	end
	for _, child in model:GetChildren() do
		if (child:IsA("Tool") and child:GetAttribute("WeaponId") ~= nil) or child.Name == "EquippedOffhandKatana" then
			WeaponsVFX.setTrailsEnabled(child, enabled)
		end
	end
end

local function spawnSpecialGroundSlamFx(attacker: Model, root: BasePart, wid: string, wCfg: any, scale: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl: { Instance } = { attacker }
	for _, name in { "WeaponVFX", "CombatTestArena" } do
		local inst = Workspace:FindFirstChild(name)
		if inst then
			table.insert(excl, inst)
		end
	end
	params.FilterDescendantsInstances = excl
	local look = root.CFrame.LookVector
	local hit = Workspace:Raycast(root.Position + look * 2.8 + Vector3.new(0, 2, 0), Vector3.new(0, -16, 0), params)
	local pos = if hit then hit.Position else root.Position + look * 2.6 - Vector3.new(0, 2.8, 0)
	local norm = if hit then hit.Normal else Vector3.yAxis
	local mat = if hit then hit.Material else Enum.Material.Concrete
	local col = if hit and hit.Instance:IsA("BasePart") then hit.Instance.Color else Color3.fromRGB(130, 130, 128)
	WeaponsVFX.spawnGroundSlam(pos, norm, mat, col, wCfg, scale, if hit then hit.Instance else nil)
	if wid == "Warhammer" then
		WeaponsVFX.lavaCracks(pos, norm, (wCfg.slamRadius or 19) * scale * 0.8, wCfg)
	end
	WeaponsVFX.spawnElementBurst(pos + Vector3.new(0, 0.6, 0), wCfg, 1.8 * math.clamp(scale, 0.6, 1.6))
	WeaponsAudio.playSlam(pos, scale)
end

local function findNearestLockCandidate(localChar: Model): Model?
	local myRoot = getRootPart(localChar)
	if not myRoot then
		return nil
	end
	local cam = Workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else myRoot.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0.0, look.Z)
	if flatLook.Magnitude > 1e-3 then
		flatLook = flatLook.Unit
	end

	local bestModel: Model? = nil
	local bestScore = -math.huge
	local maxRange = DuelConfig.LockOn.MaxAcquireRangeStuds

	for _, child in Workspace:GetChildren() do
		if not child:IsA("Model") or child == localChar then
			continue
		end
		if child:GetAttribute("LimbHealthTracked") ~= true and Players:GetPlayerFromCharacter(child) == nil then
			continue
		end
		if not isLivingOpponent(localChar, child) then
			continue
		end
		local tRoot = getRootPart(child)
		if not tRoot then
			continue
		end
		local delta = tRoot.Position - myRoot.Position
		local dist = delta.Magnitude
		if dist > maxRange or dist < 0.5 then
			continue
		end
		local dot = flatLook:Dot(Vector3.new(delta.X, 0.0, delta.Z).Unit)
		local score = dot * 1.4 - (dist / maxRange) * 0.7
		if score > bestScore then
			bestScore = score
			bestModel = child
		end
	end
	return bestModel
end

function DuelClient.new(remotes: SurvivalRemoteBundle, options: DuelClientOptions): DuelClient
	local freeFlow = options.FreeFlowTarget
	local widget = options.GuardWidget
	SwordAudioClient.Preload()
	local connections: { RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}

	local equippedBlade: Tool? = nil
	local lockedTarget: Model? = nil
	local playerGuard: GuardDirection = "Top"
	local localAttackLockUntil = 0.0
	local pendingStepIsHeavy: boolean? = nil
	local pendingStepTarget: Model? = nil
	local pendingStepEndAt = 0.0
	local mouseDeltaAccumX = 0.0
	local mouseDeltaAccumY = 0.0
	local lastGuardSendAt = 0.0
	local pendingGuardSync: GuardDirection? = nil
	local incomingByAttacker: { [Model]: DuelGuardWidgetClient.IncomingThreatInfo } = {}
	local activeSwingSeqByAttacker: { [Model]: number } = {}
	local mouseLockBinding = "DuelMouseLock_" .. tostring(math.floor(os.clock() * 1000))
	local isMouseLockBound = false
	local destroyed = false

	local function isTouchOnlyDevice(): boolean
		return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	end

	local function releaseDuelMouseLock()
		if not isTouchOnlyDevice() then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
	end

	local function setLockedTarget(nextTarget: Model?)
		if lockedTarget == nextTarget then
			return
		end
		lockedTarget = nextTarget
		widget:SetLockedTarget(nextTarget)
		if options.OnLockTargetChanged then
			options.OnLockTargetChanged(nextTarget)
		end

		if nextTarget then
			-- Lock mouse cursor cleanly after CameraModule so mouse flicks drive 3-direction guard like For Honor
			if not isTouchOnlyDevice() then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
				UserInputService.MouseIconEnabled = false
			end
			-- If opponent already started swinging right before Lock-On, show the live incoming telegraph immediately
			local cachedThreat = incomingByAttacker[nextTarget]
			if cachedThreat and (Workspace:GetServerTimeNow() - cachedThreat.StartAt) < cachedThreat.Duration then
				widget:SetIncomingThreat(cachedThreat)
			end
			pendingGuardSync = nil
			remotes.DuelAction:FireServer("LockOn", nextTarget)
			remotes.DuelAction:FireServer("Guard", playerGuard)
		else
			releaseDuelMouseLock()
			pendingGuardSync = nil
			localAttackLockUntil = 0.0
			pendingStepIsHeavy = nil
			pendingStepTarget = nil
			pendingStepEndAt = 0.0
			remotes.DuelAction:FireServer("Unlock")
		end
	end

	local function clearCharConnections()
		for _, conn in charConnections do
			conn:Disconnect()
		end
		table.clear(charConnections)
	end

	local function watchCharacter(character: Model?)
		clearCharConnections()
		equippedBlade = nil
		setLockedTarget(nil)
		if not character then
			return
		end
		local function onChildAdded(child: Instance)
			if MeleeConfig.IsDuelBlade(child) then
				local wasEquipped = equippedBlade == child
				equippedBlade = child :: Tool
				if not wasEquipped then
					local r = getRootPart(character)
					local wid = child:GetAttribute("WeaponId")
					if typeof(wid) == "string" and WeaponsConfig.weapons[wid] ~= nil and r then
						WeaponsAudio.playEquip(r.Position)
					else
						SwordAudioClient.PlayEquip(if r then r.Position else nil)
					end
				end
			end
		end
		local function onChildRemoved(child: Instance)
			if child == equippedBlade then
				equippedBlade = nil
				setLockedTarget(nil)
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
			setLockedTarget(nil)
		end)
	)

	local function isReadyForDuel(): boolean
		local char = localPlayer.Character
		if not char or not equippedBlade or equippedBlade.Parent ~= char then
			return false
		end
		if options.CanDuelAct and not options.CanDuelAct() then
			return false
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health > 0
	end

	local lastConfirmedDodgeAt = 0.0
	local lastConfirmedDodgeStage = 0

	local function isReadyForDuelDodge(): boolean
		local char = localPlayer.Character
		if not char or not equippedBlade or equippedBlade.Parent ~= char then
			return false
		end
		local dodgeGate = options.CanDuelDodge or options.CanDuelAct
		if dodgeGate and not dodgeGate() then
			return false
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health > 0
	end

	local function isLocalExhausted(char: Model?): boolean
		if not char then
			return false
		end
		local nowServer = Workspace:GetServerTimeNow()
		local exhAttr = char:GetAttribute(ATTR.DuelExhaustUntil)
		if typeof(exhAttr) == "number" and exhAttr > nowServer then
			return true
		end
		if char:GetAttribute(ATTR.DuelOos) == true then
			local stamAttr = char:GetAttribute(ATTR.DuelStamina)
			local rawMaxStam = char:GetAttribute(ATTR.MaxStamina)
			local maxStam = if typeof(rawMaxStam) == "number" and rawMaxStam > 0 then rawMaxStam else DuelConfig.Stamina.Max
			if typeof(stamAttr) == "number" and stamAttr < maxStam - 1.0 then
				return true
			end
		end
		return false
	end

	local function applyLocalGuardVisual(dir: GuardDirection)
		if playerGuard == dir then
			return
		end
		playerGuard = dir
		widget:SetPlayerGuard(dir)
		if lockedTarget then
			local r = getRootPart(localPlayer.Character)
			SwordAudioClient.PlayGuardSwitch(if r then r.Position else nil)
		end
		if options.OnLocalGuardChanged then
			options.OnLocalGuardChanged(dir)
		end
	end

	local function setGuardInternal(dir: GuardDirection)
		if not DuelConfig.IsValidDirection(dir) then
			return
		end
		local now = os.clock()
		if now < localAttackLockUntil then
			return
		end
		local guardCd = DuelConfig.Timing.GuardSwitchCooldownSec
		if lockedTarget then
			if (now - lastGuardSendAt) >= guardCd then
				if playerGuard == dir then
					pendingGuardSync = nil
					return
				end
				applyLocalGuardVisual(dir)
				lastGuardSendAt = now
				pendingGuardSync = nil
				remotes.DuelAction:FireServer("Guard", dir)
			else
				applyLocalGuardVisual(dir)
				pendingGuardSync = dir
			end
		else
			applyLocalGuardVisual(dir)
		end
	end

	local function toggleLockOnInternal()
		if not isReadyForDuel() then
			setLockedTarget(nil)
			return
		end
		if lockedTarget then
			setLockedTarget(nil)
			return
		end
		local char = localPlayer.Character
		if not char then
			return
		end
		local preferred = if freeFlow then freeFlow:GetCurrentTarget() else nil
		local target = if isLivingOpponent(char, preferred) then preferred else findNearestLockCandidate(char)
		if target then
			setLockedTarget(target)
		elseif preferred and preferred:GetAttribute(ATTR.IsMonster) == true then
			widget:ShowCallout(
				if isTouchOnlyDevice()
					then "MONSTER: USE FREE-FLOW + SCAN"
					else "MONSTER: USE FREE-FLOW + [C] SCAN",
				"Feint",
				1.6
			)
		end
	end

	local function clearPendingStepAttack()
		pendingStepIsHeavy = nil
		pendingStepTarget = nil
		pendingStepEndAt = 0.0
	end

	local function getHorizontalTargetDist(char: Model, target: Model): (number, Vector3)
		local myRoot = getRootPart(char)
		local tAnchor: BasePart? = nil
		local tTorso = target:FindFirstChild("UpperTorso")
		if tTorso and tTorso:IsA("BasePart") then
			tAnchor = tTorso
		else
			tAnchor = getRootPart(target)
		end
		if not myRoot or not tAnchor then
			return 0.0, Vector3.zero
		end
		local delta = tAnchor.Position - myRoot.Position
		local flat = Vector3.new(delta.X, 0.0, delta.Z)
		local dist = flat.Magnitude
		if dist <= 1e-3 then
			return 0.0, Vector3.zero
		end
		return dist, flat / dist
	end

	local function fireCommittedDuelAttack(isHeavy: boolean, target: Model)
		if pendingGuardSync and os.clock() >= localAttackLockUntil then
			pendingGuardSync = nil
			lastGuardSendAt = os.clock()
			remotes.DuelAction:FireServer("Guard", playerGuard)
		end
		if isHeavy then
			remotes.DuelAction:FireServer("Parry", playerGuard, true, target, Workspace:GetServerTimeNow())
		else
			remotes.DuelAction:FireServer("Attack", playerGuard, false, target)
		end
	end

	local function tryBeginOneStepApproach(char: Model, target: Model, isHeavy: boolean): boolean
		local nowClock = os.clock()
		if nowClock < localAttackLockUntil or isLocalExhausted(char) then
			return false
		end
		if pendingStepIsHeavy ~= nil then
			return true
		end
		local dist, flatDir = getHorizontalTargetDist(char, target)
		if dist <= DuelConfig.LockOn.StepInTriggerDistStuds or flatDir.Magnitude < 0.5 then
			return false
		end
		pendingStepIsHeavy = isHeavy
		pendingStepTarget = target
		pendingStepEndAt = nowClock + DuelConfig.LockOn.StepInMaxSec
		return true
	end

	local function triggerLightInternal()
		if not lockedTarget or not isReadyForDuel() then
			return
		end
		local char = localPlayer.Character
		if not char then
			return
		end
		if char:GetAttribute(ATTR.GuardBroken) == true then
			widget:ShowCallout("ARMS BROKEN: DODGE ONLY", "Hit")
			return
		end
		if isLocalExhausted(char) then
			widget:PulseExhaustScreen()
			widget:ShowCallout("ENERGI HABIS! TUNGGU PULIH", "Hit", 0.85)
			return
		end
		if tryBeginOneStepApproach(char, lockedTarget, false) then
			return
		end
		fireCommittedDuelAttack(false, lockedTarget)
	end

	local function triggerHeavyOrParryInternal()
		if not lockedTarget or not isReadyForDuel() then
			return
		end
		local char = localPlayer.Character
		if not char then
			return
		end
		if char:GetAttribute(ATTR.GuardBroken) == true then
			widget:ShowCallout(if UserInputService.TouchEnabled then "GUARD BROKEN: DODGE" else "GUARD BROKEN: DODGE [SPACE]", "Hit")
			return
		end
		if isLocalExhausted(char) then
			widget:PulseExhaustScreen()
			widget:ShowCallout("ENERGI HABIS! TUNGGU PULIH", "Hit", 0.85)
			return
		end
		-- Flush any queued rapid guard flick before firing Parry so server receives the exact latest direction
		if pendingGuardSync then
			pendingGuardSync = nil
			lastGuardSendAt = os.clock()
			remotes.DuelAction:FireServer("Guard", playerGuard)
		end

		local nowServer = Workspace:GetServerTimeNow()
		-- Instant 0ms local tactile feedback when pressing Parry against an active incoming swing (never delay a live Parry!)
		local threat = incomingByAttacker[lockedTarget]
		local hasLiveThreat = false
		if threat then
			local elapsed = nowServer - threat.StartAt
			local maxLiveSec = threat.Duration * (threat.ImpactRatio or threat.ParryEndRatio) + 0.06
			if elapsed >= 0.0 and elapsed <= maxLiveSec then
				hasLiveThreat = true
				local matchedDir = (playerGuard == threat.Direction)
				widget:PulseParryAttempt(matchedDir)
				if matchedDir and (elapsed / math.max(threat.Duration, 0.1)) >= 0.12 and options.OnLocalDuelReaction then
					options.OnLocalDuelReaction("BlockRecoil", 0.13)
				end
			end
		end

		if hasLiveThreat then
			clearPendingStepAttack()
			remotes.DuelAction:FireServer("Parry", playerGuard, true, lockedTarget, nowServer)
			return
		end
		if tryBeginOneStepApproach(char, lockedTarget, true) then
			return
		end

		remotes.DuelAction:FireServer("Parry", playerGuard, true, lockedTarget, nowServer)
	end

	local function triggerDodgeInternal()
		if not lockedTarget or not isReadyForDuelDodge() then
			return
		end
		clearPendingStepAttack()
		local char = localPlayer.Character
		if isLocalExhausted(char) then
			widget:PulseExhaustScreen()
			widget:ShowCallout("ENERGI HABIS! TUNGGU PULIH", "Hit", 0.85)
			return
		end
		local nowClock = os.clock()
		if nowClock < localAttackLockUntil then
			return
		end
		local requiredCd = if lastConfirmedDodgeStage == 2
			then DuelConfig.Timing.RollDodgeCooldownSec
			else DuelConfig.Timing.DodgeCooldownSec
		if (nowClock - lastConfirmedDodgeAt) < (requiredCd - 0.03) then
			return
		end
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local root = getRootPart(char)
		local dodgeDir: DuelDodgeDir = "Back"
		if hum and root and hum.MoveDirection.Magnitude > 0.15 then
			local localMove = root.CFrame:VectorToObjectSpace(hum.MoveDirection)
			if localMove.X < -0.35 then
				dodgeDir = "Left"
			elseif localMove.X > 0.35 then
				dodgeDir = "Right"
			elseif localMove.Z > 0.25 then
				dodgeDir = "Back"
			else
				dodgeDir = if playerGuard == "Left" then "Right" else "Left"
			end
		end
		if options.OnBeforeDodgeSend then
			options.OnBeforeDodgeSend()
		end
		remotes.DuelAction:FireServer("Dodge", dodgeDir)
	end

	-- Desktop keyboard & mouse controls for Lock-On Duel (Opsi 1)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if
				GuiService.MenuIsOpen
				or UserInputService:GetFocusedTextBox() ~= nil
				or localPlayer:GetAttribute("ShdTerminalOpen") == true
				or localPlayer:GetAttribute("ShdModalOpen") == true
			then
				return
			end
			-- Tab and Space are marked gameProcessed by Roblox Leaderboard / Jump, so handle Duel bindings before gameProcessed gate
			if
				input.KeyCode == Enum.KeyCode.LeftAlt
				or input.KeyCode == Enum.KeyCode.Tab
				or input.UserInputType == Enum.UserInputType.MouseButton3
			then
				if equippedBlade and localPlayer.Character and equippedBlade.Parent == localPlayer.Character then
					toggleLockOnInternal()
				end
				return
			end
			if lockedTarget and input.KeyCode == Enum.KeyCode.Space then
				local char = localPlayer.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if hum then
					hum.Jump = false
				end
				triggerDodgeInternal()
				return
			end
			-- Bypass gameProcessed for RMB, Q, and MouseButton1 while Locked-On (cursor is locked & hidden) so Tool/HUD never swallows Parries or Counter-Attacks
			if lockedTarget and (input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.Q) then
				triggerHeavyOrParryInternal()
				return
			end
			if lockedTarget and input.UserInputType == Enum.UserInputType.MouseButton1 then
				triggerLightInternal()
				return
			end
		end)
	)

	-- Enforce LockCenter & cursor hide at Camera + 1 so CameraModule never unlocks mouse mid-duel
	RunService:BindToRenderStep(mouseLockBinding, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if destroyed then
			return
		end
		local char = localPlayer.Character
		local holdingBlade = char ~= nil and equippedBlade ~= nil and equippedBlade.Parent == char
		local hasNearbyTarget = false
		if holdingBlade and char then
			local ffTarget = if freeFlow then freeFlow:GetCurrentTarget() else nil
			hasNearbyTarget = isLivingOpponent(char, ffTarget) or findNearestLockCandidate(char) ~= nil
		end
		widget:SetBladeContext(holdingBlade, hasNearbyTarget)

		if not lockedTarget then
			return
		end
		if not holdingBlade or not char or not isLivingOpponent(char, lockedTarget) then
			setLockedTarget(nil)
			return
		end
		local myRoot = getRootPart(char)
		local tRoot = getRootPart(lockedTarget)
		if not myRoot or not tRoot or (tRoot.Position - myRoot.Position).Magnitude > DuelConfig.LockOn.MaxMaintainRangeStuds then
			setLockedTarget(nil)
			return
		end

		-- Suppress jumping while locked on so Space performs clean Sidestep Dodge
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Jump then
			hum.Jump = false
		end

		local nowClock = os.clock()
		-- Execute natural 1-step forward walk-in (hum:Move, same feel as tapping W) before launching out-of-range Duel strikes
		if pendingStepIsHeavy ~= nil then
			local stepTarget = pendingStepTarget
			if not stepTarget or stepTarget ~= lockedTarget or not isLivingOpponent(char, stepTarget) then
				clearPendingStepAttack()
			else
				local dist, flatDir = getHorizontalTargetDist(char, stepTarget)
				local wallBlocked = false
				if flatDir.Magnitude > 0.5 then
					local wp = RaycastParams.new()
					wp.FilterType = Enum.RaycastFilterType.Exclude
					wp.FilterDescendantsInstances = { char, stepTarget }
					wp.IgnoreWater = true
					local hitWall = Workspace:Raycast(myRoot.Position + Vector3.new(0, 0.4, 0), flatDir * 2.0, wp)
					if hitWall and hitWall.Instance.CanCollide and hitWall.Distance < 1.8 then
						wallBlocked = true
					end
				end
				if dist <= DuelConfig.LockOn.StepInStopDistStuds or nowClock >= pendingStepEndAt or wallBlocked then
					local isHeavyQueued = pendingStepIsHeavy == true
					clearPendingStepAttack()
					fireCommittedDuelAttack(isHeavyQueued, stepTarget)
				elseif hum and flatDir.Magnitude > 0.5 then
					hum:Move(flatDir, false)
				end
			end
		end

		local guardCd = DuelConfig.Timing.GuardSwitchCooldownSec
		if pendingGuardSync and nowClock >= localAttackLockUntil and (nowClock - lastGuardSendAt) >= guardCd then
			local flushDir = pendingGuardSync
			pendingGuardSync = nil
			lastGuardSendAt = nowClock
			applyLocalGuardVisual(flushDir)
			remotes.DuelAction:FireServer("Guard", flushDir)
		end

		if not isTouchOnlyDevice() then
			if
				GuiService.MenuIsOpen
				or localPlayer:GetAttribute("ShdTerminalOpen") == true
				or localPlayer:GetAttribute("ShdModalOpen") == true
			then
				releaseDuelMouseLock()
				return
			end
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
			-- Discard mouse drift while attack direction is committed so guard never flips mid-swing or snaps right on release
			if nowClock < localAttackLockUntil then
				mouseDeltaAccumX = 0.0
				mouseDeltaAccumY = 0.0
				return
			end
			-- Exponentially decay idle accumulator so tiny old drift never biases a quick parry flick
			local decay = math.exp(-14.0 * math.min(dt, 0.08))
			mouseDeltaAccumX *= decay
			mouseDeltaAccumY *= decay
			local delta = UserInputService:GetMouseDelta()
			mouseDeltaAccumX += delta.X
			mouseDeltaAccumY += delta.Y
			local mag = math.sqrt(mouseDeltaAccumX * mouseDeltaAccumX + mouseDeltaAccumY * mouseDeltaAccumY)
			if mag >= MOUSE_GUARD_DEADZONE_PX then
				if mouseDeltaAccumY < -7.5 and math.abs(mouseDeltaAccumY) >= math.abs(mouseDeltaAccumX) * 0.85 then
					setGuardInternal("Top")
				elseif mouseDeltaAccumX < -7.5 then
					setGuardInternal("Left")
				elseif mouseDeltaAccumX > 7.5 then
					setGuardInternal("Right")
				end
				mouseDeltaAccumX = 0.0
				mouseDeltaAccumY = 0.0
			end
		end
	end)
	isMouseLockBound = true

	-- Subscribe to authoritative DuelEvent broadcasts from DuelCombatService
	table.insert(
		connections,
		remotes.DuelEvent.OnClientEvent:Connect(
			function(kind: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown, a6: unknown, a7: unknown, a8: unknown, a9: unknown)
				local localChar = localPlayer.Character
				if kind == "AttackStart" then
					local attacker = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local target = if typeof(a2) == "Instance" and a2:IsA("Model") then a2 :: Model else nil
					local dir = if DuelConfig.IsValidDirection(a3) then a3 :: GuardDirection else "Top"
					local isHeavy = a4 == true
					local duration = if typeof(a5) == "number" then a5 else DuelConfig.Timing.LightDurationSec
					local attackId = if typeof(a6) == "number" then a6 else 0
					local isRiposte = a7 == true
					local nowServer = Workspace:GetServerTimeNow()
					local serverStartAt = if typeof(a8) == "number" then a8 else nowServer
					local comboStep = if typeof(a9) == "number" then math.clamp(math.floor(a9), 1, 3) else 1
					local initialElapsed = math.clamp(nowServer - serverStartAt, 0.0, duration * 0.45)

					-- Sync swing whoosh & slash arc VFX directly onto the explosive whip frame (not t=0 windup)
					if attacker then
						local nextSeq = (activeSwingSeqByAttacker[attacker] or 0) + 1
						activeSwingSeqByAttacker[attacker] = nextSeq
						local wid, wCfg = getSpecialWeaponInfo(attacker)
						local spec = if wCfg then getSpecialComboSpec(wCfg, dir, comboStep) else nil
						if wid and wCfg then
							setSpecialTrails(attacker, false)
							local startRoot = getRootPart(attacker)
							if startRoot and (isHeavy or comboStep >= 3) then
								WeaponsAudio.playWindup(startRoot.Position, wCfg.mass)
							end
						end
						local whipRatio = ProceduralMeleeAnim.GetDuelWhipStartRatio(isHeavy, comboStep, isRiposte)
						local animElapsed = if attacker == localChar then 0.0 else initialElapsed
						local whipDelay = math.max(0.0, duration * whipRatio - animElapsed - 0.025)
						local function fireWhipEffects()
							if destroyed or not attacker.Parent or activeSwingSeqByAttacker[attacker] ~= nextSeq then
								return
							end
							if attacker:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
								return
							end
							local aHum = attacker:FindFirstChildOfClass("Humanoid")
							if aHum and aHum.Health <= 0 then
								return
							end
							local liveRoot = getRootPart(attacker)
							if not liveRoot then
								return
							end
							if wid and wCfg and spec then
								local scale = if isRiposte then 1.3 elseif isHeavy then 1.2 else 1.0
								WeaponsAudio.playSwing(liveRoot.Position, spec.swingBank, wCfg.mass)
								WeaponsVFX.spawnSlashWave(liveRoot.CFrame, wCfg, spec, scale)
								setSpecialTrails(attacker, true)
								task.delay(duration * 0.36, function()
									if activeSwingSeqByAttacker[attacker] == nextSeq then
										setSpecialTrails(attacker, false)
									end
								end)
								if spec.groundSlamScale then
									task.delay(duration * 0.14, function()
										if destroyed or not attacker.Parent or activeSwingSeqByAttacker[attacker] ~= nextSeq then
											return
										end
										spawnSpecialGroundSlamFx(attacker, liveRoot, wid, wCfg, spec.groundSlamScale)
									end)
								end
							else
								SwordAudioClient.PlaySwing(liveRoot.Position + Vector3.new(0, 0.8, 0), isHeavy, comboStep)
								if isRiposte then
									DuelVfx.spawnRiposteSlashFlash(liveRoot, dir, isHeavy)
								else
									DuelVfx.spawnDuelSlashArc(liveRoot, dir, isHeavy, comboStep)
								end
							end
						end
						if whipDelay <= 0.015 then
							fireWhipEffects()
						else
							task.delay(whipDelay, fireWhipEffects)
						end
					end

					if attacker == localChar then
						local now = os.clock()
						local impactRatio = if isHeavy then DuelConfig.Timing.HeavyImpactRatio else DuelConfig.Timing.LightImpactRatio
						localAttackLockUntil = now + duration * impactRatio + DuelConfig.Timing.PostAttackGuardLockSec
						pendingGuardSync = nil
						mouseDeltaAccumX = 0.0
						mouseDeltaAccumY = 0.0
						if playerGuard ~= dir then
							playerGuard = dir
							widget:SetPlayerGuard(dir)
							if options.OnLocalGuardChanged then
								options.OnLocalGuardChanged(dir)
							end
						end
						if options.OnLocalDuelAttack then
							options.OnLocalDuelAttack(dir, isHeavy, duration, isRiposte, target or lockedTarget, comboStep)
						end
					elseif attacker and options.OnRemoteDuelAttack then
						options.OnRemoteDuelAttack(attacker, dir, isHeavy, duration, initialElapsed, comboStep)
					end

					if target == localChar and attacker then
						local incomingDir = DuelConfig.MirrorDirection(dir)
						local threatInfo: DuelGuardWidgetClient.IncomingThreatInfo = {
							Direction = incomingDir,
							IsHeavy = isHeavy,
							StartAt = serverStartAt,
							Duration = duration,
							VisualImpactRatio = if isHeavy
								then DuelConfig.Timing.HeavyVisualImpactRatio
								else DuelConfig.Timing.LightVisualImpactRatio,
							ImpactRatio = if isHeavy then DuelConfig.Timing.HeavyImpactRatio else DuelConfig.Timing.LightImpactRatio,
							ParryStartRatio = if isHeavy then DuelConfig.Timing.HeavyParryStartRatio else DuelConfig.Timing.LightParryStartRatio,
							ParryEndRatio = if isHeavy then DuelConfig.Timing.HeavyParryEndRatio else DuelConfig.Timing.LightParryEndRatio,
							AttackId = attackId,
						}
						incomingByAttacker[attacker] = threatInfo
						if attacker == lockedTarget then
							widget:SetIncomingThreat(threatInfo)
						end
					end
				elseif kind == "ParryMiss" then
					local defender = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local reason = a2
					local expectedDir = if DuelConfig.IsValidDirection(a3) then a3 :: GuardDirection else nil
					if defender == localChar and reason == "WrongSide" and expectedDir then
						widget:PulseParryAttempt(false)
						widget:ShowCallout("PARRY SALAH ARAH: " .. string.upper(expectedDir), "Hit")
					end
				elseif kind == "BlockClash" then
					local defender = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local attacker = if typeof(a2) == "Instance" and a2:IsA("Model") then a2 :: Model else nil
					local dir = if DuelConfig.IsValidDirection(a3) then a3 :: GuardDirection else "Top"
					local isHeavy = a4 == true
					local attackId = if typeof(a5) == "number" then a5 else nil
					local serverRecoilSec = if typeof(a6) == "number" and a6 > 0.0 then a6 else nil
					if attacker then
						incomingByAttacker[attacker] = nil
						setSpecialTrails(attacker, false)
					end
					local defRoot = getRootPart(defender)
					if defRoot then
						local clashPos = defRoot.Position + defRoot.CFrame.LookVector * 1.4 + Vector3.new(0, 0.7, 0)
						local _, atkCfg = getSpecialWeaponInfo(attacker)
						if atkCfg then
							DuelVfx.spawnClashSparks(clashPos, false, atkCfg.coreColor, atkCfg.primaryColor)
							WeaponsVFX.spawnElementBurst(clashPos, atkCfg, if isHeavy then 1.0 else 0.65)
							WeaponsAudio.playClash(clashPos, isHeavy)
						else
							DuelVfx.spawnClashSparks(clashPos, false)
							SwordAudioClient.PlayBlockClash(clashPos, isHeavy)
						end
					end
					if defender == localChar then
						widget:ClearIncomingById(attackId)
						widget:ShowCallout("BLOCKED (" .. string.upper(dir) .. ")", "Block")
						if options.OnLocalDuelReaction then
							options.OnLocalDuelReaction("BlockRecoil", DuelConfig.Timing.BlockRecoilDurationSec)
						end
						if options.OnCameraPunch and defRoot then
							options.OnCameraPunch(-defRoot.CFrame.LookVector, if isHeavy then 0.34 else 0.20)
						end
					elseif attacker == localChar then
						local recoilSec = serverRecoilSec
							or (if isHeavy then DuelConfig.Timing.BlockedHeavyRecoverySec else DuelConfig.Timing.BlockedLightRecoverySec)
						localAttackLockUntil = os.clock() + recoilSec
						local blockedSide = DuelConfig.MirrorDirection(dir)
						widget:ShowCallout("TERTANGKIS (" .. string.upper(blockedSide) .. ")", "Feint")
						if options.OnHitStop then
							options.OnHitStop(0.05)
						end
					end
					if defender and defender ~= localChar and options.OnRemoteDuelReaction then
						options.OnRemoteDuelReaction(defender, "BlockRecoil", DuelConfig.Timing.BlockRecoilDurationSec)
					end
				elseif kind == "FreeFlowDeflect" then
					local defender = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local attacker = if typeof(a2) == "Instance" and a2:IsA("Model") then a2 :: Model else nil
					local hitPos = if typeof(a3) == "Vector3" then a3 :: Vector3 else nil
					local defRoot = getRootPart(defender)
					local sparkPos = hitPos
						or (if defRoot then defRoot.Position + defRoot.CFrame.LookVector * 1.4 + Vector3.new(0, 0.7, 0) else nil)
					if sparkPos then
						DuelVfx.spawnClashSparks(sparkPos, false)
						SwordAudioClient.PlayFreeFlowDeflect(sparkPos)
					end
					if attacker == localChar then
						if options.OnFreeFlowDeflected then
							options.OnFreeFlowDeflected(DuelConfig.Timing.FreeFlowDeflectRecoilCooldownSec)
						end
						local hintMsg = if isTouchOnlyDevice()
							then "TERTANGKIS! TAP LOCK UNTUK DUEL"
							else "TERTANGKIS! LOCK-ON [TAB/ALT] UNTUK TEMBUS GUARD"
						widget:ShowCallout(hintMsg, "Feint", 1.75)
						if options.OnLocalDuelReaction then
							options.OnLocalDuelReaction("BlockRecoil", DuelConfig.Timing.BlockRecoilDurationSec)
						end
						if options.OnHitStop then
							options.OnHitStop(0.06)
						end
						local atkRoot = getRootPart(localChar)
						if options.OnCameraPunch and atkRoot then
							options.OnCameraPunch(-atkRoot.CFrame.LookVector, 0.30)
						end
					elseif defender == localChar then
						widget:ShowCallout("AUTO-TANGKIS (FREE-FLOW)", "Block", 1.2)
						if options.OnLocalDuelReaction then
							options.OnLocalDuelReaction("BlockRecoil", DuelConfig.Timing.BlockRecoilDurationSec)
						end
						if options.OnCameraPunch and defRoot then
							options.OnCameraPunch(-defRoot.CFrame.LookVector, 0.18)
						end
					end
					if defender and defender ~= localChar and options.OnRemoteDuelReaction then
						options.OnRemoteDuelReaction(defender, "BlockRecoil", DuelConfig.Timing.BlockRecoilDurationSec)
					end
				elseif kind == "ParrySuccess" then
					local defender = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local attacker = if typeof(a2) == "Instance" and a2:IsA("Model") then a2 :: Model else nil
					local attackId = if typeof(a5) == "number" then a5 else nil
					local parryStaggerSec = if typeof(a6) == "number" and a6 > 0.05 then a6 else DuelConfig.Timing.ParryStaggerMinSec
					if attacker then
						incomingByAttacker[attacker] = nil
						activeSwingSeqByAttacker[attacker] = (activeSwingSeqByAttacker[attacker] or 0) + 1
						setSpecialTrails(attacker, false)
					end
					local defRoot = getRootPart(defender)
					if defRoot then
						local parryPos = defRoot.Position + defRoot.CFrame.LookVector * 1.6 + Vector3.new(0, 0.9, 0)
						local _, atkCfg = getSpecialWeaponInfo(attacker)
						local _, defCfg = getSpecialWeaponInfo(defender)
						if atkCfg or defCfg then
							DuelVfx.spawnClashSparks(parryPos, true)
							if atkCfg then
								WeaponsVFX.spawnElementBurst(parryPos, atkCfg, 1.0)
							end
							if defCfg then
								WeaponsVFX.spawnElementBurst(parryPos, defCfg, 1.4)
							end
							WeaponsAudio.playParry(parryPos)
						else
							DuelVfx.spawnClashSparks(parryPos, true)
							SwordAudioClient.PlayParryClang(parryPos)
						end
					end
					if defender == localChar then
						widget:ClearIncomingById(attackId)
						widget:ShowCallout("PARRY! (+20 STAM)", "Parry", 1.25)
						if options.OnLocalDuelReaction then
							options.OnLocalDuelReaction("ParryRiposte", 0.24)
						end
						if options.OnHitStop then
							options.OnHitStop(0.065)
						end
						if options.OnCameraPunch and defRoot then
							options.OnCameraPunch(defRoot.CFrame.LookVector, 0.36)
						end
					elseif attacker == localChar then
						localAttackLockUntil = os.clock() + parryStaggerSec
						widget:ShowCallout(string.format("KENA PARRY (%.1fs)", parryStaggerSec), "Hit")
						if options.OnLocalDuelReaction then
							options.OnLocalDuelReaction("ParriedStagger", parryStaggerSec)
						end
						if options.OnCameraPunch and defRoot then
							options.OnCameraPunch(-defRoot.CFrame.LookVector, 0.42)
						end
					end
					if attacker and attacker ~= localChar and options.OnRemoteDuelReaction then
						options.OnRemoteDuelReaction(attacker, "ParriedStagger", parryStaggerSec)
					end
				elseif kind == "ExhaustStumble" then
					local exhaustedChar = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local durSec = if typeof(a2) == "number" then a2 else DuelConfig.Timing.ExhaustStumbleSec
					local awayFromChar = if typeof(a3) == "Instance" and a3:IsA("Model") then a3 :: Model else nil
					if exhaustedChar then
						incomingByAttacker[exhaustedChar] = nil
						activeSwingSeqByAttacker[exhaustedChar] = (activeSwingSeqByAttacker[exhaustedChar] or 0) + 1
						setSpecialTrails(exhaustedChar, false)
					end
					local eRoot = getRootPart(exhaustedChar)
					if eRoot then
						local breakPos = eRoot.Position + Vector3.new(0, 0.85, 0)
						local _, exCfg = getSpecialWeaponInfo(exhaustedChar)
						if exCfg then
							WeaponsVFX.spawnHitFX(breakPos, eRoot.CFrame.LookVector, exCfg, true)
							DuelVfx.spawnClashSparks(breakPos, true, exCfg.coreColor, exCfg.primaryColor)
							WeaponsAudio.playShieldBreak(breakPos)
						else
							DuelVfx.spawnClashSparks(breakPos, true)
							SwordAudioClient.PlayShieldBreak(breakPos)
						end
					end
					if exhaustedChar == localChar then
						localAttackLockUntil = os.clock() + durSec
						widget:TriggerLocalExhaustStumble(durSec)
						widget:ShowCallout("SHIELD BREAK! ENERGI HABIS", "Hit", 1.65)
						if options.OnLocalDuelReaction then
							options.OnLocalDuelReaction("ShieldBreakStumble", durSec)
						end
						if eRoot then
							local awayDir = -eRoot.CFrame.LookVector
							local otherRoot = getRootPart(awayFromChar)
							if otherRoot then
								local diff = eRoot.Position - otherRoot.Position
								local flat = Vector3.new(diff.X, 0.0, diff.Z)
								if flat.Magnitude > 1e-3 then
									awayDir = flat.Unit
								end
							end
							HitReactionController.TriggerStumbleImpulse(exhaustedChar, awayDir, 3.0)
						end
						if options.OnCameraPunch and eRoot then
							options.OnCameraPunch(-eRoot.CFrame.LookVector, 0.55)
						end
					elseif exhaustedChar and exhaustedChar == lockedTarget then
						widget:ClearIncomingById(nil)
						widget:TriggerEnemyExhaustStumble(durSec)
						widget:ShowCallout("SHIELD BREAK LAWAN! SERANG!", "Parry", 1.55)
						if options.OnHitStop then
							options.OnHitStop(0.085)
						end
						if options.OnCameraPunch and eRoot then
							options.OnCameraPunch(eRoot.CFrame.LookVector, 0.48)
						end
					end
					if exhaustedChar and exhaustedChar ~= localChar and options.OnRemoteDuelReaction then
						options.OnRemoteDuelReaction(exhaustedChar, "ShieldBreakStumble", durSec)
					end
				elseif kind == "DodgeEvade" then
					local dodger = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local dodgeDir = a2
					local evadedAttacker = if typeof(a3) == "Instance" and a3:IsA("Model") then a3 :: Model else nil
					local dodgeStage = if typeof(a3) == "number" and a3 == 2 then 2 else 1
					local dodgeDur = if dodgeStage == 2
						then DuelConfig.Timing.RollDodgeDurationSec
						else DuelConfig.Timing.DodgeDurationSec
					if dodgeDir == "Evaded" and evadedAttacker then
						incomingByAttacker[evadedAttacker] = nil
					end
					if dodger == localChar then
						if dodgeDir == "Evaded" then
							widget:ClearIncomingById(nil)
							widget:ShowCallout("SIDESTEP EVADE", "Block")
						elseif dodgeDir == "Left" or dodgeDir == "Right" or dodgeDir == "Back" then
							lastConfirmedDodgeAt = os.clock()
							lastConfirmedDodgeStage = dodgeStage
							local dRoot = getRootPart(dodger)
							if dRoot then
								SwordAudioClient.PlayDodgeWhoosh(dRoot.Position, dodgeStage)
							end
							if options.OnLocalDuelDodge then
								options.OnLocalDuelDodge(dodgeDir :: DuelDodgeDir, dodgeDur, dodgeStage)
							end
						elseif dodgeDir == "Forward" then
							lastConfirmedDodgeAt = os.clock()
							lastConfirmedDodgeStage = dodgeStage
						end
					elseif dodger and (dodgeDir == "Left" or dodgeDir == "Right" or dodgeDir == "Back" or dodgeDir == "Forward") then
						local dRoot = getRootPart(dodger)
						if dRoot then
							SwordAudioClient.PlayDodgeWhoosh(dRoot.Position, dodgeStage)
						end
					end
				elseif kind == "AttackHit" then
					local attacker = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
					local defender = if typeof(a2) == "Instance" and a2:IsA("Model") then a2 :: Model else nil
					local dir = if DuelConfig.IsValidDirection(a3) then a3 :: GuardDirection else "Top"
					local isHeavy = a4 == true
					local hitPos = if typeof(a5) == "Vector3" then a5 :: Vector3 else nil
					local hitLimb = if typeof(a6) == "string" then a6 :: string else nil
					local isCounterHit = a7 == true
					local comboCount = if typeof(a8) == "number" then math.floor(a8) else 1
					local isSpamDir = a9 == true
					if attacker then
						incomingByAttacker[attacker] = nil
					end
					local _, atkCfg = getSpecialWeaponInfo(attacker)
					if atkCfg and defender then
						WeaponsFeel.flashTarget(defender, atkCfg.primaryColor, if isHeavy or isCounterHit or comboCount >= 3 then 0.3 else 0.2)
					end
					if hitPos then
						if atkCfg then
							local from = getRootPart(attacker)
							local toward = if from then from.Position - hitPos else Vector3.zero
							local flat = Vector3.new(toward.X, 0, toward.Z)
							local normal = if flat.Magnitude > 0.05 then flat.Unit else Vector3.yAxis
							local heavyFx = isHeavy or isCounterHit or comboCount >= 3 or atkCfg.mass >= 22
							WeaponsVFX.spawnHitFX(hitPos, normal, atkCfg, heavyFx)
							WeaponsAudio.playHit(hitPos, atkCfg.element, heavyFx)
						else
							DuelVfx.spawnFleshImpactVfx(hitPos, isHeavy, isCounterHit or comboCount >= 3)
							SwordAudioClient.PlayFleshHit(hitPos, isHeavy, isCounterHit or comboCount >= 3, hitLimb)
						end
					end
					if attacker == localChar then
						localAttackLockUntil = os.clock() + DuelConfig.Timing.PostAttackGuardLockSec
						if options.OnHitStop then
							local stopSec = if isCounterHit or comboCount >= 3
								then 0.080
								elseif isHeavy then 0.070
								elseif comboCount == 2 then 0.060
								else 0.052
							options.OnHitStop(stopSec)
						end
						if options.OnCameraPunch and localChar then
							local r = getRootPart(localChar)
							if r then
								local punch = if isCounterHit or comboCount >= 3
									then 0.42
									elseif isHeavy then 0.36
									elseif comboCount == 2 then 0.28
									else 0.22
								options.OnCameraPunch(-r.CFrame.LookVector, punch)
							end
						end
						if isCounterHit then
							widget:ShowCallout("COUNTER! (+15% DMG)", "Parry")
						elseif isSpamDir then
							widget:ShowCallout("SPAM ARAH (-20% DMG)", "Feint")
						elseif comboCount >= 3 then
							widget:ShowCallout("3 HIT FINISHER! (+10% DMG)", "Parry")
						elseif comboCount == 2 then
							widget:ShowCallout("2 HIT COMBO", "Block")
						end
					elseif defender == localChar then
						widget:ClearIncomingById(nil)
						widget:ShowCallout(
							if isCounterHit then "KENA COUNTER" else "TERKENA " .. string.upper(dir),
							"Hit"
						)
					end
				end
			end
		)
	)

	local self = {} :: DuelClient

	function self:IsLockedOn(): boolean
		return lockedTarget ~= nil
	end

	function self:GetLockedTarget(): Model?
		return lockedTarget
	end

	function self:GetPlayerGuard(): GuardDirection
		return playerGuard
	end

	function self:IsEnemyShieldBroken(): boolean
		return lockedTarget ~= nil and widget:IsEnemyShieldBroken()
	end

	function self:IsIncomingParryWindow(): boolean
		return lockedTarget ~= nil and widget:IsInParryWindow()
	end

	function self:ToggleLockOn()
		toggleLockOnInternal()
	end

	function self:Unlock()
		setLockedTarget(nil)
	end

	function self:SetGuard(dir: GuardDirection)
		setGuardInternal(dir)
	end

	function self:TriggerLight()
		triggerLightInternal()
	end

	function self:TriggerHeavyOrParry()
		triggerHeavyOrParryInternal()
	end

	function self:TriggerDodge()
		triggerDodgeInternal()
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		if isMouseLockBound then
			isMouseLockBound = false
			RunService:UnbindFromRenderStep(mouseLockBinding)
		end
		setLockedTarget(nil)
		releaseDuelMouseLock()
		clearCharConnections()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		table.clear(activeSwingSeqByAttacker)
	end

	return self
end

return DuelClient
