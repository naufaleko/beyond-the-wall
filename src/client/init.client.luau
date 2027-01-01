--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActiveRagdollController = require(Shared:WaitForChild("ActiveRagdollController"))
local AlsController = require(Shared:WaitForChild("AlsController"))
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalTypes = require(Shared:WaitForChild("survival"):WaitForChild("SurvivalTypes"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local BloodCubeFx = require(script:WaitForChild("BloodCubeFx"))
local LimbHUD = require(script:WaitForChild("LimbHUD"))
local PistolClient = require(script:WaitForChild("PistolClient"))
local SmoothCameraController = require(script:WaitForChild("SmoothCameraController"))
local SurvivalClientBootstrap = require(script:WaitForChild("survival"):WaitForChild("SurvivalClientBootstrap"))
local TerminalScanObserverClient = require(script:WaitForChild("ui"):WaitForChild("TerminalScanObserverClient"))

BloodCubeFx.Start()
TerminalScanObserverClient.Start()
require(script:WaitForChild("ui"):WaitForChild("ShdPromptClient")).Start()
require(script:WaitForChild("ui"):WaitForChild("ShdTacticalMapClient")).Start()

type LimbName = LimbTypes.LimbName
type CharacterLimbState = LimbTypes.CharacterLimbState
type RagdollMode = RagdollConfig.RagdollMode
type Controller = ActiveRagdollController.ActiveRagdollController

type ObserverRecord = {
	Controller: Controller?,
	Connections: { RBXScriptConnection },
	Generation: number,
}

local localPlayer = Players.LocalPlayer
local remotes = CharacterRemotes.WaitForClientRemotes(15.0)
if not remotes then
	warn("[ClientSystem] Timed out waiting for CharacterSystemRemotes from server.")
	return
end

-- Keep BindableEvent strongly referenced at module scope and register early so Esc -> Reset Character routes cleanly
local resetButtonBindable = Instance.new("BindableEvent")
resetButtonBindable.Event:Connect(function()
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	print(string.format(
		"[DEBUG-RESET][CLIENT] ResetButtonCallback FIRED | mode=%s state=%s hp=%.1f",
		tostring(if char then char:GetAttribute(RagdollConfig.ModeAttributeName) else nil),
		if hum then hum:GetState().Name else "nil",
		if hum then hum.Health else -1
	))
	remotes.ResetCharacterRequest:FireServer()
end)
task.spawn(function()
	local registered = false
	for _ = 1, 60 do
		local ok = pcall(function()
			StarterGui:SetCore("ResetButtonCallback", resetButtonBindable)
		end)
		if ok then
			registered = true
			break
		end
		task.wait(0.25)
	end
	print("[DEBUG-RESET][CLIENT] ResetButtonCallback registered=" .. tostring(registered))
end)

local stateByCharacter: { [Model]: CharacterLimbState } = {}
local activeTarget: Model? = nil
local activeCharacter: Model? = nil
local activeController: Controller? = nil
local activeAlsController: any = nil
local activeCamera: SmoothCameraController.SmoothCameraController? = nil
local isPistolAimLocked = false
local isPistolAdsHeld = false
local isPistolTriggerHeld = false
local activeRigConnections: { RBXScriptConnection } = {}
local localSpawnGeneration = 0

local observersByCharacter: { [Model]: ObserverRecord } = {}
local observerGenerationSeq = 0

local hud: LimbHUD.LimbHUD
local _survivalClient: SurvivalClientBootstrap.SurvivalClientHandle? = nil

local function readStateFromAttributes(character: Model): CharacterLimbState
	local state: CharacterLimbState = {}
	for _, def in LimbConfig.LimbList do
		local part = character:FindFirstChild(def.Name)
		local attrHealth = if part then part:GetAttribute("LimbHealth") else nil
		local attrMax = if part then part:GetAttribute("LimbMaxHealth") else nil

		local maxHealth = if typeof(attrMax) == "number" then attrMax else def.MaxHealth
		local health = if typeof(attrHealth) == "number" then attrHealth else maxHealth

		state[def.Name] = {
			Health = health,
			MaxHealth = maxHealth,
			Status = LimbConfig.ComputeStatus(health, maxHealth),
		}
	end
	return state
end

local LIMP_CYCLE_ORDER: { RagdollConfig.LimpSide } = table.freeze({ "None", "Left", "Right", "Both" })

local function getControllerForTarget(target: Model?): Controller?
	if not target then
		return nil
	end
	if target == activeCharacter then
		return activeController
	end
	local record = observersByCharacter[target]
	return if record then record.Controller else nil
end

local function syncHudRuntimeStatus()
	local target = activeTarget or activeCharacter or localPlayer.Character
	local ctrl = getControllerForTarget(target)
	if not ctrl then
		local modeAttr = if target then target:GetAttribute(RagdollConfig.ModeAttributeName) else nil
		local limpAttr = if target then target:GetAttribute(RagdollConfig.SimulatedLimpAttributeName) else nil
		hud:SetRuntimeStatus(
			if typeof(modeAttr) == "string" then modeAttr else "ActiveWalk",
			if typeof(limpAttr) == "string" then limpAttr else "None"
		)
		return
	end

	local vitRatio, isBleeding, isDying, isAgony = ctrl:GetVitalityState()
	local modeLabel: string
	if isDying then
		modeLabel = "Dying (0%)"
	elseif isAgony then
		modeLabel = string.format("Curling in Pain (%.0f%%)", vitRatio * 100.0)
	elseif ctrl:GetIsCrawling() then
		modeLabel = "Crawl (Ngesot)"
	elseif isBleeding then
		modeLabel = string.format("%s | Bleed %.0f%%", tostring(ctrl:GetInternalState()), vitRatio * 100.0)
	else
		modeLabel = tostring(ctrl:GetInternalState())
	end
	local limpSide = ctrl:GetLimpState()
	hud:SetRuntimeStatus(modeLabel, limpSide)
end

local function selectTarget(character: Model?)
	activeTarget = character
	if not character then
		hud:SetTarget(nil, nil)
		syncHudRuntimeStatus()
		return
	end

	local state = stateByCharacter[character] or readStateFromAttributes(character)
	stateByCharacter[character] = state
	hud:SetTarget(character, state)
	syncHudRuntimeStatus()
end

local function collectTrackedTargets(): { Model }
	local targets: { Model } = {}
	local seen: { [Model]: boolean } = {}

	local localChar = localPlayer.Character
	if localChar and localChar:IsDescendantOf(Workspace) then
		table.insert(targets, localChar)
		seen[localChar] = true
	end

	local npcTargets: { Model } = {}
	local otherTargets: { Model } = {}
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and not seen[child] then
			if
				child:GetAttribute("LimbHealthTracked") == true
				or stateByCharacter[child] ~= nil
				or observersByCharacter[child] ~= nil
			then
				seen[child] = true
				if child:GetAttribute("IsInjuryNPC") == true then
					table.insert(npcTargets, child)
				else
					table.insert(otherTargets, child)
				end
			end
		end
	end

	for _, npc in npcTargets do
		table.insert(targets, npc)
	end
	for _, other in otherTargets do
		table.insert(targets, other)
	end
	return targets
end

local function cycleHudTarget()
	local targets = collectTrackedTargets()
	if #targets == 0 then
		selectTarget(nil)
		return
	end

	local currentIdx = 0
	if activeTarget then
		for i, candidate in targets do
			if candidate == activeTarget then
				currentIdx = i
				break
			end
		end
	end

	local nextTarget = targets[(currentIdx % #targets) + 1]
	selectTarget(nextTarget)
end

local function isControllableNpc(target: Model?): boolean
	return target ~= nil
		and target ~= activeCharacter
		and target:IsDescendantOf(Workspace)
		and Players:GetPlayerFromCharacter(target) == nil
		and target:GetAttribute("LimbHealthTracked") == true
end

local function requestMode(mode: RagdollMode, muscleMode: ActiveRagdollController.MuscleMode?)
	if not remotes then
		return
	end

	local target = activeTarget or activeCharacter
	if isControllableNpc(target) then
		print(string.format("[CharacterSystem] NPC (%s) Mode -> %s", (target :: Model).Name, mode))
		remotes.ModeRequest:FireServer(mode, nil, target)
		return
	end

	if not activeController then
		return
	end

	-- Apply immediately on network owner for zero-latency response, then replicate intent to server
	activeController:SetMode(mode, muscleMode)
	syncHudRuntimeStatus()
	print("[CharacterSystem] Mode -> " .. mode)
	remotes.ModeRequest:FireServer(mode, activeController:GetSessionId())
end

local function applyReplicatedMode(character: Model, controller: Controller)
	local currentSession = character:GetAttribute(RagdollConfig.SessionAttributeName)
	local trackedSession = controller:GetSessionId()
	if typeof(trackedSession) == "number" and typeof(currentSession) == "number" and currentSession ~= trackedSession then
		return
	end

	local modeAttr = character:GetAttribute(RagdollConfig.ModeAttributeName)
	if typeof(modeAttr) == "string" and RagdollConfig.Presets[modeAttr :: RagdollMode] ~= nil then
		local nextMode = modeAttr :: RagdollMode
		if controller:GetMode() ~= nextMode then
			controller:SetMode(nextMode)
			if character == activeTarget then
				syncHudRuntimeStatus()
			end
		end
	end
end

local function detachObserverCharacter(character: Model)
	local record = observersByCharacter[character]
	if not record then
		return
	end
	observersByCharacter[character] = nil

	for _, conn in record.Connections do
		conn:Disconnect()
	end
	table.clear(record.Connections)

	if record.Controller then
		record.Controller:Destroy()
		record.Controller = nil
	end

	if activeTarget == character and character ~= localPlayer.Character then
		selectTarget(localPlayer.Character)
	end
end

local function attachObserverCharacter(character: Model)
	if character == localPlayer.Character or character == activeCharacter then
		return
	end
	if observersByCharacter[character] then
		return
	end

	observerGenerationSeq += 1
	local myGen = observerGenerationSeq
	local record: ObserverRecord = {
		Controller = nil,
		Connections = {},
		Generation = myGen,
	}
	observersByCharacter[character] = record

	task.spawn(function()
		local controller = ActiveRagdollController.new(character, false)
		if not controller:Initialize() then
			controller:Destroy()
			if observersByCharacter[character] == record then
				detachObserverCharacter(character)
			end
			return
		end

		if
			observersByCharacter[character] ~= record
			or record.Generation ~= myGen
			or character == localPlayer.Character
			or not character.Parent
		then
			controller:Destroy()
			return
		end

		record.Controller = controller

		controller:SetStatusChangedCallback(function()
			if observersByCharacter[character] == record and activeTarget == character then
				syncHudRuntimeStatus()
			end
		end)

		controller:SetLimpChangedCallback(function()
			if observersByCharacter[character] == record and activeTarget == character then
				syncHudRuntimeStatus()
			end
		end)

		table.insert(
			record.Connections,
			character:GetAttributeChangedSignal(RagdollConfig.ModeAttributeName):Connect(function()
				if observersByCharacter[character] == record then
					applyReplicatedMode(character, controller)
				end
			end)
		)

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			table.insert(
				record.Connections,
				humanoid.Died:Connect(function()
					detachObserverCharacter(character)
				end)
			)
		end

		table.insert(
			record.Connections,
			character.AncestryChanged:Connect(function(_, newParent: Instance?)
				if newParent == nil then
					stateByCharacter[character] = nil
					detachObserverCharacter(character)
				end
			end)
		)

		table.insert(
			record.Connections,
			character.Destroying:Connect(function()
				stateByCharacter[character] = nil
				detachObserverCharacter(character)
			end)
		)

		applyReplicatedMode(character, controller)
	end)
end

local function bindRemotePlayer(player: Player)
	if player == localPlayer then
		return
	end

	if player.Character then
		attachObserverCharacter(player.Character)
	end

	player.CharacterAdded:Connect(function(character: Model)
		attachObserverCharacter(character)
	end)

	player.CharacterRemoving:Connect(function(character: Model)
		detachObserverCharacter(character)
	end)
end

local function cleanupActiveLocalRig()
	for _, conn in activeRigConnections do
		conn:Disconnect()
	end
	table.clear(activeRigConnections)

	if activeCamera then
		activeCamera:Destroy()
		activeCamera = nil
	end

	if activeAlsController then
		activeAlsController:destroy()
		activeAlsController = nil
	end

	if activeController then
		activeController:Destroy()
		activeController = nil
	end

	activeCharacter = nil
end

local function bindLocalCharacter(character: Model)
	detachObserverCharacter(character)
	cleanupActiveLocalRig()
	localSpawnGeneration += 1
	local myGen = localSpawnGeneration

	selectTarget(character)

	task.spawn(function()
		local controller = ActiveRagdollController.new(character, true)
		if not controller:Initialize() then
			controller:Destroy()
			return
		end

		if myGen ~= localSpawnGeneration or not character.Parent then
			controller:Destroy()
			return
		end

		activeCharacter = character
		activeController = controller
		activeAlsController = AlsController.new(character)
		controller:SetWeaponAdsActive(isPistolAdsHeld)
		controller:SetWeaponTriggerActive(isPistolTriggerHeld)

		local cam = SmoothCameraController.new(
			character,
			function(): boolean
				return controller:GetInternalState() == "FullRagdoll"
			end,
			function(): boolean
				local state = controller:GetInternalState()
				return state ~= "FullRagdoll"
					and state ~= "Recovering"
					and not controller:GetIsCrawling()
					and not controller:GetIsCatchStepping()
					and not controller:IsAlsControllingRootYaw()
			end
		)
		cam:SetAimLockActive(isPistolAimLocked)
		cam:SetCharacterTerminalActive(hud ~= nil and hud:IsOpen())
		cam:Start()
		activeCamera = cam

		controller:SetAutoModeCallback(function(mode: RagdollMode, reason: string)
			if myGen ~= localSpawnGeneration then
				return
			end
			syncHudRuntimeStatus()
			print(string.format("[CharacterSystem] Auto Mode -> %s (%s)", mode, reason))
			remotes.ModeRequest:FireServer(mode, controller:GetSessionId())
		end)

		controller:SetLimpChangedCallback(function(side: RagdollConfig.LimpSide, reason: string)
			if myGen ~= localSpawnGeneration then
				return
			end
			local _, leftInjury, rightInjury = controller:GetLimpState()
			syncHudRuntimeStatus()
			print(
				string.format(
					"[CharacterSystem] Limp -> %s (%s) | severity L %.0f%% / R %.0f%%",
					side,
					reason,
					leftInjury * 100.0,
					rightInjury * 100.0
				)
			)
		end)

		controller:SetStatusChangedCallback(function()
			if myGen == localSpawnGeneration then
				syncHudRuntimeStatus()
			end
		end)

		controller:SetMedicalCancelCallback(function()
			if myGen == localSpawnGeneration and _survivalClient then
				_survivalClient.Remotes.MedicalUse:FireServer("Cancel")
			end
		end)

		table.insert(
			activeRigConnections,
			character:GetAttributeChangedSignal(RagdollConfig.ModeAttributeName):Connect(function()
				if myGen == localSpawnGeneration then
					applyReplicatedMode(character, controller)
				end
			end)
		)

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			table.insert(
				activeRigConnections,
				humanoid.Died:Connect(function()
					if myGen == localSpawnGeneration then
						cleanupActiveLocalRig()
						syncHudRuntimeStatus()
					end
				end)
			)
		end

		table.insert(
			activeRigConnections,
			character.AncestryChanged:Connect(function(_, newParent: Instance?)
				if newParent == nil then
					stateByCharacter[character] = nil
					if myGen == localSpawnGeneration then
						cleanupActiveLocalRig()
						syncHudRuntimeStatus()
					end
				end
			end)
		)

		table.insert(
			activeRigConnections,
			character.Destroying:Connect(function()
				stateByCharacter[character] = nil
				if myGen == localSpawnGeneration then
					cleanupActiveLocalRig()
					syncHudRuntimeStatus()
				end
			end)
		)

		applyReplicatedMode(character, controller)
		syncHudRuntimeStatus()
		print("[CharacterSystem] Ready on " .. character.Name .. " | Z = Crouch, X = Prone, N = Ragdoll, C = Focus Scan")
	end)
end

hud = LimbHUD.new({
	OnLimbButtonClicked = function(limbName: LimbName)
		local target = activeTarget or localPlayer.Character
		if not target then
			return
		end

		if activeTarget ~= target then
			selectTarget(target)
		end

		remotes.LimbHit:FireServer(target, limbName)
	end,

	OnResetClicked = function()
		local target = activeTarget or localPlayer.Character
		if target then
			remotes.LimbReset:FireServer(target)
		end
		if isControllableNpc(target) then
			remotes.LimpSimulateRequest:FireServer("None", nil, target)
			remotes.ModeRequest:FireServer("ActiveWalk", nil, target)
		elseif activeController and (target == nil or target == activeCharacter) then
			activeController:SetSimulatedLimp("None")
			remotes.LimpSimulateRequest:FireServer("None", activeController:GetSessionId())
			requestMode("ActiveWalk")
		end
	end,

	OnRecoverClicked = function()
		requestMode("ActiveWalk")
	end,

	OnSwitchTargetClicked = function()
		cycleHudTarget()
	end,

	OnOpenChanged = function(isOpen: boolean)
		if isOpen and _survivalClient then
			_survivalClient.QuickDodge:CancelSprint()
		end
		if activeCamera then
			activeCamera:SetCharacterTerminalActive(isOpen)
		end
	end,
})

remotes.LimbStateSync.OnClientEvent:Connect(function(character: unknown, state: unknown, hitLimbName: unknown)
	if typeof(character) ~= "Instance" or not character:IsA("Model") or typeof(state) ~= "table" then
		return
	end

	local typedState = state :: CharacterLimbState
	stateByCharacter[character] = typedState

	if not Players:GetPlayerFromCharacter(character) and not observersByCharacter[character] then
		if character:GetAttribute("LimbHealthTracked") == true then
			attachObserverCharacter(character)
		end
	end

	if activeTarget == nil and character == localPlayer.Character then
		selectTarget(character)
		return
	end

	if activeTarget == character then
		local validHitLimb: LimbName? = if typeof(hitLimbName) == "string" and LimbConfig.IsValidLimbName(hitLimbName)
			then hitLimbName :: LimbName
			else nil
		hud:UpdateState(typedState, validHitLimb)
		syncHudRuntimeStatus()
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if not activeController and not isControllableNpc(activeTarget) then
		return
	end

	if input.KeyCode == Enum.KeyCode.Z then
		if
			localPlayer:GetAttribute("IsInVehicle") == true
			or localPlayer:GetAttribute("IsDrivingVehicle") == true
			or localPlayer:GetAttribute("ShdDownedMenuOpen") == true
		then
			return
		end
		if activeController and activeController:GetMode() ~= "ActiveWalk" then
			activeController:SetMode("ActiveWalk")
			syncHudRuntimeStatus()
			print("[CharacterSystem] Mode -> ActiveWalk")
			remotes.ModeRequest:FireServer("ActiveWalk", activeController:GetSessionId())
		elseif isControllableNpc(activeTarget) then
			requestMode("ActiveWalk")
		elseif not activeAlsController and _survivalClient then
			if activeCharacter then
				activeCharacter:SetAttribute("SurvivalProneToggled", false)
			end
			_survivalClient.QuickDodge:ToggleWalkMode()
		end
	elseif input.KeyCode == Enum.KeyCode.X then
		if
			localPlayer:GetAttribute("IsInVehicle") == true
			or localPlayer:GetAttribute("IsDrivingVehicle") == true
			or localPlayer:GetAttribute("ShdDownedMenuOpen") == true
		then
			return
		end
		-- AlsController owns the X prone toggle when active to prevent instant false->true->false double-toggle.
		if not activeAlsController and activeCharacter and activeCharacter.Parent then
			local nextProne = activeCharacter:GetAttribute("SurvivalProneToggled") ~= true
			activeCharacter:SetAttribute("SurvivalProneToggled", nextProne)
			if nextProne and activeCharacter:GetAttribute(SurvivalTypes.Attributes.IsWalkToggled) == true and _survivalClient then
				_survivalClient.QuickDodge:ToggleWalkMode()
			end
		end
	elseif input.KeyCode == Enum.KeyCode.N then
		requestMode("FullRagdoll", "Manual")
	end
end)

-- Wire GTA V over-the-shoulder camera, ADS zoom, recoil, weapon aim pitch, and NPC HUD focus
local pistolClient = PistolClient.new(remotes, {
	OnNpcHit = function(npcModel: Model)
		selectTarget(npcModel)
	end,
	OnAimLockChanged = function(active: boolean)
		isPistolAimLocked = active
		if not active then
			isPistolAdsHeld = false
			isPistolTriggerHeld = false
		end
		if activeCamera then
			activeCamera:SetAimLockActive(active)
		end
		if not active and activeController then
			activeController:SetWeaponAimPitch(nil)
			activeController:SetWeaponAdsActive(false)
			activeController:SetWeaponTriggerActive(false)
		end
	end,
	OnAdsChanged = function(active: boolean)
		isPistolAdsHeld = active
		if active and _survivalClient then
			_survivalClient.QuickDodge:CancelSprint()
		end
		if activeCamera then
			activeCamera:SetAdsActive(active)
		end
		if activeController then
			activeController:SetWeaponAdsActive(active)
		end
	end,
	OnTriggerChanged = function(active: boolean)
		isPistolTriggerHeld = active
		if active and _survivalClient then
			_survivalClient.QuickDodge:CancelSprint()
		end
		if activeController then
			activeController:SetWeaponTriggerActive(active)
		end
	end,
	OnRemoteWeaponFired = function(shooterChar: Model, weaponId: string, shotDir: Vector3)
		local rec = observersByCharacter[shooterChar]
		local obsCtrl = if rec then rec.Controller else nil
		if obsCtrl then
			local remotePitch: number? = nil
			if shotDir.Magnitude > 1e-3 then
				local unitDir = shotDir.Unit
				remotePitch = math.asin(math.clamp(unitDir.Y, -0.95, 0.95))
			end
			obsCtrl:TriggerRemoteWeaponFire(weaponId, remotePitch, WeaponConfig.GetPreset(weaponId).BodyRecoil)
		end
	end,
	OnZoomWheel = function(deltaSteps: number)
		if activeCamera then
			activeCamera:AdjustShoulderZoom(deltaSteps)
		end
	end,
	OnRecoilKick = function(
		pitchRad: number,
		yawRad: number,
		shakeStrength: number?,
		fovPunchDeg: number?,
		bodyRecoil: number?,
		weaponId: string?
	)
		if activeCamera then
			activeCamera:AddRecoilKick(pitchRad, yawRad, shakeStrength, fovPunchDeg)
		end
		if activeController and bodyRecoil and bodyRecoil > 0.01 then
			activeController:TriggerWeaponFireRecoil(bodyRecoil, weaponId)
		end
	end,
	OnWeaponEquipped = function(weaponId: string)
		if activeController then
			activeController:TriggerWeaponEquip(weaponId)
		end
	end,
	OnReloadStarted = function(weaponId: string, reloadTimeSec: number)
		if _survivalClient then
			_survivalClient.QuickDodge:CancelSprint()
		end
		if activeController then
			activeController:TriggerWeaponReload(weaponId, reloadTimeSec)
		end
	end,
	OnReloadCancelled = function()
		if activeController then
			activeController:CancelWeaponReload()
		end
	end,
	OnAimPitchUpdated = function(pitchRad: number?)
		if activeController then
			activeController:SetWeaponAimPitch(pitchRad)
		end
	end,
	CanCameraRotateCharacter = function(): boolean
		if hud and hud:IsOpen() then
			return false
		end
		if not activeController then
			return true
		end
		local state = activeController:GetInternalState()
		return state ~= "FullRagdoll" and state ~= "Recovering" and not activeController:GetIsCrawling()
	end,
})

-- Wire Phase 1 Survival client modules asynchronously so WaitForClientRemotes never delays CharacterAdded binding
task.spawn(function()
	_survivalClient = SurvivalClientBootstrap.Start(remotes, {
		OnHitFlinch = function(hitDirWorld: Vector3, intensity: number)
			if hud and hud:IsOpen() then
				hud:Close()
			end
			if activeCamera then
				activeCamera:AddHitFlinch(hitDirWorld, intensity)
			end
		end,
		OnLocalMeleeSwing = function(
			comboStep: number,
			durationSec: number,
			attackKind: string,
			swingDirWorld: Vector3,
			freeFlowTarget: Model?
		): number?
			if _survivalClient then
				_survivalClient.QuickDodge:CancelSprint()
			end
			if activeController then
				return activeController:TriggerMeleeSwing(comboStep, durationSec, attackKind, swingDirWorld, freeFlowTarget)
			end
			return 0.0
		end,
		OnLocalMeleeHitConfirm = function(_hitPos: Vector3, comboStep: number, swingDirWorld: Vector3)
			local isHeavy = comboStep >= 6
			if activeController then
				local stopDur = if isHeavy then 0.085 elseif comboStep == 3 then 0.075 else 0.055
				activeController:TriggerMeleeHitStop(stopDur)
			end
			if activeCamera then
				local punch = if isHeavy then 0.48 elseif comboStep == 3 then 0.42 else 0.28
				activeCamera:AddHitFlinch(-swingDirWorld, punch)
			end
		end,
		OnRemoteMeleeSwing = function(attackerChar: Model, comboStep: number, attackKind: string?)
			local ctrl = getControllerForTarget(attackerChar)
			if ctrl then
				ctrl:TriggerMeleeSwing(comboStep, nil, attackKind, nil, nil)
			end
		end,
		OnMeleeCameraKick = function(swingDirWorld: Vector3, intensity: number)
			if activeCamera then
				activeCamera:AddHitFlinch(swingDirWorld, intensity)
			end
		end,
		CanMeleeSwing = function(): boolean
			if hud and hud:IsOpen() then
				return false
			end
			if not activeController then
				return true
			end
			local state = activeController:GetInternalState()
			return state ~= "FullRagdoll"
				and state ~= "Recovering"
				and not activeController:GetIsCrawling()
				and not activeController:IsWeaponActionLocked()
		end,
		CanQuickDodge = function(): boolean
			if hud and hud:IsOpen() then
				return false
			end
			if not activeController then
				return true
			end
			local state = activeController:GetInternalState()
			return state ~= "FullRagdoll" and state ~= "Recovering" and not activeController:GetIsCrawling()
		end,
		OnBeforeQuickDodgeSend = function()
			if hud and hud:IsOpen() then
				hud:Close()
			end
			if activeController then
				activeController:CancelTacticalWorldAction()
			end
		end,
		OnLocalFocusScan = function()
			if activeController then
				activeController:TriggerSurvivalWorldAction("FocusScan")
			end
		end,
		OnLocalPickUpDrop = function()
			if activeController then
				activeController:TriggerSurvivalWorldAction("PickUpDrop")
			end
		end,
		OnLocalCarveStateChanged = function(active: boolean)
			if activeController then
				activeController:SetMonsterCarving(active)
			end
		end,
		OnDuelLockChanged = function(target: Model?)
			if target ~= nil then
				if _survivalClient then
					_survivalClient.QuickDodge:CancelSprint()
				end
				if hud and hud:IsOpen() then
					hud:Close()
				end
			end
			if activeCamera then
				activeCamera:SetDuelLockTarget(target)
			end
			if activeController then
				activeController:SetDuelState(target ~= nil, nil, target)
			end
		end,
		OnLocalDuelGuardChanged = function(dir: string)
			if activeController then
				activeController:SetDuelState(true, dir)
			end
		end,
		OnLocalDuelAttack = function(
			dir: string,
			isHeavy: boolean,
			durationSec: number,
			isRiposte: boolean?,
			targetModel: Model?,
			comboStep: number?
		)
			if activeController then
				activeController:TriggerDuelAttack(dir, isHeavy, durationSec, isRiposte, targetModel, nil, comboStep)
			end
		end,
		OnLocalDuelReaction = function(kind: string, durationSec: number)
			if activeController then
				activeController:TriggerDuelReaction(kind, durationSec)
			end
		end,
		OnLocalDuelDodge = function(dodgeDir: string, durationSec: number, stage: number?)
			if activeController then
				activeController:TriggerDuelDodge(dodgeDir, durationSec, stage)
			end
		end,
		OnRemoteDuelAttack = function(
			attackerChar: Model,
			dir: string,
			isHeavy: boolean,
			durationSec: number,
			initialElapsedSec: number?,
			comboStep: number?
		)
			local ctrl = getControllerForTarget(attackerChar)
			if ctrl then
				ctrl:TriggerDuelAttack(dir, isHeavy, durationSec, false, nil, initialElapsedSec, comboStep)
			end
		end,
		OnRemoteDuelReaction = function(targetChar: Model, kind: string, durationSec: number)
			local ctrl = getControllerForTarget(targetChar)
			if ctrl then
				ctrl:TriggerDuelReaction(kind, durationSec)
			end
		end,
		OnDuelHitStop = function(durationSec: number)
			if activeController then
				activeController:TriggerMeleeHitStop(durationSec)
			end
		end,
		OnFinisherStarted = function(
			actorChar: Model,
			victimChar: Model,
			style: string,
			durationSec: number,
			impactDelaySec: number,
			approachSec: number,
			targetPartName: string
		)
			local ctrl = getControllerForTarget(actorChar)
			if ctrl then
				ctrl:TriggerFinisher(style, victimChar, durationSec, impactDelaySec, approachSec, targetPartName)
			end
		end,
		OnFinisherCameraKick = function(dirWorld: Vector3, intensity: number, fovPunchDeg: number?)
			if activeCamera then
				activeCamera:AddHitFlinch(dirWorld, intensity)
				activeCamera:AddRecoilKick(0.0, 0.0, math.min(intensity * 0.45, 0.55), fovPunchDeg or 2.0)
			end
		end,
		OnGunTouchFireHeld = function(held: boolean)
			pistolClient:SetTouchFireHeld(held)
		end,
		OnGunTouchToggleAds = function(): boolean
			return pistolClient:ToggleTouchAds()
		end,
		OnGunTouchReload = function()
			pistolClient:RequestReload()
		end,
		OnTouchLookDelta = function(dx: number, dy: number)
			if activeCamera then
				activeCamera:AddTouchLookDelta(dx, dy)
			end
		end,
		CanSwitchWeapon = function(): boolean
			if not activeController then
				return true
			end
			local state = activeController:GetInternalState()
			return state ~= "FullRagdoll"
				and state ~= "Recovering"
				and not activeController:GetIsCrawling()
				and not activeController:IsWeaponActionLocked()
		end,
		IsCharacterTerminalOpen = function(): boolean
			return hud ~= nil and hud:IsOpen()
		end,
		OnRequestOpenTerminal = function(tab: "Body" | "Arsenal" | "Mastery" | "Stats" | "Squad" | "Settings", fromStation: boolean?)
			if hud then
				hud:Open(tab, fromStation)
			end
		end,
		OnSurvivalUiReady = function(survRemotes, weaponStrip, partyHud)
			if hud then
				hud:BindSurvivalContext(survRemotes, weaponStrip, nil, partyHud)
			end
		end,
	})
end)

if localPlayer.Character then
	bindLocalCharacter(localPlayer.Character)
end

localPlayer.CharacterAdded:Connect(bindLocalCharacter)
localPlayer.CharacterRemoving:Connect(function(removingChar: Model)
	if activeCharacter == removingChar then
		cleanupActiveLocalRig()
		syncHudRuntimeStatus()
	end
end)

for _, player in Players:GetPlayers() do
	bindRemotePlayer(player)
end
Players.PlayerAdded:Connect(bindRemotePlayer)
Players.PlayerRemoving:Connect(function(player: Player)
	if player.Character then
		detachObserverCharacter(player.Character)
	end
end)

-- Also observe non-player R15 dummies tracked by server LimbHealth/Ragdoll
local function tryObserveDummy(inst: Instance)
	if not inst:IsA("Model") or Players:GetPlayerFromCharacter(inst) then
		return
	end
	if inst:GetAttribute("IsMonster") == true then
		return
	end
	if inst:GetAttribute("LimbHealthTracked") == true then
		attachObserverCharacter(inst)
		return
	end
	if inst:FindFirstChildOfClass("Humanoid") then
		local attrConn: RBXScriptConnection? = nil
		local ancestryConn: RBXScriptConnection? = nil
		local function clearPendingConns()
			if attrConn then
				attrConn:Disconnect()
				attrConn = nil
			end
			if ancestryConn then
				ancestryConn:Disconnect()
				ancestryConn = nil
			end
		end
		attrConn = inst:GetAttributeChangedSignal("LimbHealthTracked"):Connect(function()
			if inst:GetAttribute("LimbHealthTracked") == true then
				clearPendingConns()
				attachObserverCharacter(inst)
			end
		end)
		ancestryConn = inst.AncestryChanged:Connect(function(_, newParent: Instance?)
			if newParent == nil then
				clearPendingConns()
			end
		end)
	end
end

for _, child in Workspace:GetChildren() do
	tryObserveDummy(child)
end
Workspace.ChildAdded:Connect(function(child: Instance)
	task.defer(tryObserveDummy, child)
end)
