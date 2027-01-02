--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local ProceduralMeleeAnim = require(SurvivalShared:WaitForChild("ProceduralMeleeAnim"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local BleedOutClient = require(script.Parent:WaitForChild("BleedOutClient"))
local CraterPortalClient = require(script.Parent:WaitForChild("CraterPortalClient"))
local DownedActionWheelClient = require(script.Parent:WaitForChild("DownedActionWheelClient"))
local DevVehicleController = require(script.Parent:WaitForChild("DevVehicleController"))
local DuelClient = require(script.Parent:WaitForChild("DuelClient"))
local DuelGuardWidgetClient = require(script.Parent:WaitForChild("DuelGuardWidgetClient"))
local ForestCullingClient = require(script.Parent:WaitForChild("ForestCullingClient"))
local FreeFlowTargetClient = require(script.Parent:WaitForChild("FreeFlowTargetClient"))
local HubAmbientAudioClient = require(script.Parent:WaitForChild("HubAmbientAudioClient"))
local LimbReattachClient = require(script.Parent:WaitForChild("LimbReattachClient"))
local MeleeClient = require(script.Parent:WaitForChild("MeleeClient"))
local MobileControlsClient = require(script.Parent:WaitForChild("MobileControlsClient"))
local MonsterAnimClient = require(script.Parent:WaitForChild("MonsterAnimClient"))
local LurkerFxClient = require(script.Parent:WaitForChild("LurkerFxClient"))
local CrawlerFxClient = require(script.Parent:WaitForChild("CrawlerFxClient"))
local BehemothFxClient = require(script.Parent:WaitForChild("BehemothFxClient"))
local MonsterSlamFxClient = require(script.Parent:WaitForChild("MonsterSlamFxClient"))
local MonsterEyeClient = require(script.Parent:WaitForChild("MonsterEyeClient"))
local MonsterFocusClient = require(script.Parent:WaitForChild("MonsterFocusClient"))
local MonsterHudClient = require(script.Parent:WaitForChild("MonsterHudClient"))
local MonsterTelegraphClient = require(script.Parent:WaitForChild("MonsterTelegraphClient"))
local OutlawBoardClient = require(script.Parent:WaitForChild("OutlawBoardClient"))
local PartyHudClient = require(script.Parent:WaitForChild("PartyHudClient"))
local PlayerVitalHudClient = require(script.Parent:WaitForChild("PlayerVitalHudClient"))
local ProceduralFoliageClient = require(script.Parent:WaitForChild("ProceduralFoliageClient"))
local QuickDodgeClient = require(script.Parent:WaitForChild("QuickDodgeClient"))
local ShoulderLightClient = require(script.Parent:WaitForChild("ShoulderLightClient"))
local SurvivalAudioWatcherClient = require(script.Parent:WaitForChild("SurvivalAudioWatcherClient"))
local SurvivalHudClient = require(script.Parent:WaitForChild("SurvivalHudClient"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local VictimFeedbackClient = require(script.Parent:WaitForChild("VictimFeedbackClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local DevToolsConsoleClient = require(UiFolder:WaitForChild("DevToolsConsoleClient"))
local IsacShoulderBeaconClient = require(UiFolder:WaitForChild("IsacShoulderBeaconClient"))
local ShdWaistHudClient = require(UiFolder:WaitForChild("ShdWaistHudClient"))
local ShdWeaponStripClient = require(UiFolder:WaitForChild("ShdWeaponStripClient"))
local ShdWorldArClient = require(UiFolder:WaitForChild("ShdWorldArClient"))

type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
type GuardDirection = DuelConfig.GuardDirection
type DuelDodgeDir = DuelConfig.DuelDodgeDir
type DuelReactionKind = DuelConfig.DuelReactionKind
type MeleeAttackKind = ProceduralMeleeAnim.MeleeAttackKind
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type SurvivalClientOptions = {
	OnHitFlinch: ((hitDirWorld: Vector3, intensity: number) -> ())?,
	OnLocalMeleeSwing: ((
		comboStep: number,
		durationSec: number,
		attackKind: MeleeAttackKind,
		swingDirWorld: Vector3,
		freeFlowTarget: Model?
	) -> number?)?,
	OnLocalMeleeHitConfirm: ((hitPos: Vector3, comboStep: number, swingDirWorld: Vector3) -> ())?,
	OnRemoteMeleeSwing: ((attackerChar: Model, comboStep: number, attackKind: MeleeAttackKind?) -> ())?,
	OnMeleeCameraKick: ((swingDirWorld: Vector3, intensity: number) -> ())?,
	CanMeleeSwing: (() -> boolean)?,
	CanQuickDodge: (() -> boolean)?,
	OnBeforeQuickDodgeSend: (() -> ())?,
	-- Monster Hunting & Tactical World Action hooks
	OnLocalFocusScan: (() -> ())?,
	OnLocalPickUpDrop: (() -> ())?,
	OnLocalCarveStateChanged: ((active: boolean) -> ())?,
	-- For Honor Duel hooks
	OnDuelLockChanged: ((target: Model?) -> ())?,
	OnLocalDuelGuardChanged: ((dir: GuardDirection) -> ())?,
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
	OnDuelHitStop: ((durationSec: number) -> ())?,
	-- Downed Finisher hooks
	OnFinisherStarted: ((
		actorChar: Model,
		victimChar: Model,
		style: string,
		durationSec: number,
		impactDelaySec: number,
		approachSec: number,
		targetPartName: string
	) -> ())?,
	OnFinisherCameraKick: ((dirWorld: Vector3, intensity: number, fovPunchDeg: number?) -> ())?,
	-- Cross-platform Mobile gun & camera hooks
	OnGunTouchFireHeld: ((held: boolean) -> ())?,
	OnGunTouchToggleAds: (() -> boolean)?,
	OnGunTouchReload: (() -> ())?,
	OnTouchLookDelta: ((dx: number, dy: number) -> ())?,
	-- SHD 3D Character Terminal & Weapon Strip hooks
	CanSwitchWeapon: (() -> boolean)?,
	IsCharacterTerminalOpen: (() -> boolean)?,
	OnRequestOpenTerminal: ((tab: "Body" | "Arsenal" | "Mastery" | "Stats" | "Squad" | "Settings", fromStation: boolean?) -> ())?,
	OnSurvivalUiReady: ((
		remotes: SurvivalRemoteBundle,
		weaponStrip: ShdWeaponStripClient.ShdWeaponStripClient,
		partyHud: PartyHudClient.PartyHudClient?
	) -> ())?,
}

export type SurvivalClientHandle = {
	Remotes: SurvivalRemoteBundle,
	FreeFlowTarget: FreeFlowTargetClient.FreeFlowTargetClient,
	GuardWidget: DuelGuardWidgetClient.DuelGuardWidgetClient,
	Duel: DuelClient.DuelClient,
	Melee: MeleeClient.MeleeClient,
	MobileControls: MobileControlsClient.MobileControlsClient,
	VictimFeedback: VictimFeedbackClient.VictimFeedbackClient,
	DownedWheel: DownedActionWheelClient.DownedActionWheelClient,
	LimbReattach: LimbReattachClient.LimbReattachClient,
	MonsterAnim: MonsterAnimClient.MonsterAnimClient,
	LurkerFx: LurkerFxClient.LurkerFxClient,
	CrawlerFx: CrawlerFxClient.CrawlerFxClient,
	BehemothFx: BehemothFxClient.BehemothFxClient,
	MonsterSlamFx: MonsterSlamFxClient.MonsterSlamFxClient,
	MonsterEye: MonsterEyeClient.MonsterEyeClient,
	MonsterFocus: MonsterFocusClient.MonsterFocusClient,
	MonsterHud: MonsterHudClient.MonsterHudClient,
	MonsterTelegraph: MonsterTelegraphClient.MonsterTelegraphClient,
	ForestCulling: ForestCullingClient.ForestCullingClient,
	ProceduralFoliage: ProceduralFoliageClient.ProceduralFoliageClient,
	QuickDodge: QuickDodgeClient.QuickDodgeClient,
	AudioWatcher: SurvivalAudioWatcherClient.SurvivalAudioWatcherClient,
	Hud: SurvivalHudClient.SurvivalHudClient,
	IsacBeacon: IsacShoulderBeaconClient.IsacShoulderBeaconClient,
	PartyHud: PartyHudClient.PartyHudClient,
	PlayerVitalHud: PlayerVitalHudClient.PlayerVitalHudClient,
	WeaponStrip: ShdWeaponStripClient.ShdWeaponStripClient,
	WaistHud: ShdWaistHudClient.ShdWaistHudClient,
	WorldAr: ShdWorldArClient.ShdWorldArClient,
	Destroy: (self: SurvivalClientHandle) -> (),
}

local SurvivalClientBootstrap = {}

function SurvivalClientBootstrap.Start(
	charRemotes: CharacterRemoteBundle,
	options: SurvivalClientOptions?
): SurvivalClientHandle?
	local survivalRemotes = SurvivalRemotes.WaitForClientRemotes(15.0)
	if not survivalRemotes then
		warn("[SurvivalClient] Timed out waiting for SurvivalSystemRemotes from server.")
		return nil
	end

	local opts: SurvivalClientOptions = options or {}

	local freeFlowTarget = FreeFlowTargetClient.new()
	local guardWidget = DuelGuardWidgetClient.new()
	local forestCulling = ForestCullingClient.new()
	local proceduralFoliage = ProceduralFoliageClient.new()

	local meleeRef: MeleeClient.MeleeClient? = nil
	local activeCarvePrompt: ProximityPrompt? = nil

	local function handleBeforeAnyDodgeSend()
		local localChar = Players.LocalPlayer.Character
		if localChar then
			localChar:SetAttribute("LocalHoldLoopAction", "")
			localChar:SetAttribute("LocalCarvingMonster", false)
			SwordAudioClient.StopCharacterActionAudio(localChar)
		end
		local promptToCancel = activeCarvePrompt
		activeCarvePrompt = nil
		if promptToCancel and promptToCancel.Parent then
			pcall(function()
				promptToCancel:InputHoldEnd()
			end)
		end
		if opts.OnBeforeQuickDodgeSend then
			opts.OnBeforeQuickDodgeSend()
		end
	end

	local duel = DuelClient.new(survivalRemotes, {
		FreeFlowTarget = freeFlowTarget,
		GuardWidget = guardWidget,
		OnLockTargetChanged = opts.OnDuelLockChanged,
		OnLocalGuardChanged = opts.OnLocalDuelGuardChanged,
		OnLocalDuelAttack = opts.OnLocalDuelAttack,
		OnLocalDuelReaction = opts.OnLocalDuelReaction,
		OnLocalDuelDodge = opts.OnLocalDuelDodge,
		OnRemoteDuelAttack = opts.OnRemoteDuelAttack,
		OnRemoteDuelReaction = opts.OnRemoteDuelReaction,
		OnCameraPunch = opts.OnMeleeCameraKick,
		OnHitStop = opts.OnDuelHitStop,
		OnFreeFlowDeflected = function(extraCooldownSec: number)
			if meleeRef then
				meleeRef:ApplyDeflectRecoil(extraCooldownSec)
			end
		end,
		CanDuelAct = opts.CanMeleeSwing,
		CanDuelDodge = opts.CanQuickDodge or opts.CanMeleeSwing,
		OnBeforeDodgeSend = handleBeforeAnyDodgeSend,
	})

	local melee = MeleeClient.new(survivalRemotes, {
		FreeFlowTarget = freeFlowTarget,
		IsDuelLockedOn = function(): boolean
			return duel:IsLockedOn()
		end,
		OnLocalSwing = opts.OnLocalMeleeSwing,
		OnLocalHitConfirm = opts.OnLocalMeleeHitConfirm,
		OnRemoteSwing = opts.OnRemoteMeleeSwing,
		OnSwingCameraKick = opts.OnMeleeCameraKick,
		CanSwing = opts.CanMeleeSwing,
	})
	meleeRef = melee

	local monsterAnim = MonsterAnimClient.new({
		OnCameraTremor = opts.OnMeleeCameraKick,
	})
	local lurkerFx = LurkerFxClient.new(survivalRemotes)
	local crawlerFx = CrawlerFxClient.new(survivalRemotes)
	local behemothFx = BehemothFxClient.new(survivalRemotes, opts.OnMeleeCameraKick)
	local monsterSlamFx = MonsterSlamFxClient.new(survivalRemotes, opts.OnMeleeCameraKick)
	local monsterEye = MonsterEyeClient.new()
	local monsterFocus = MonsterFocusClient.new(survivalRemotes, opts.OnLocalFocusScan)
	local monsterHud = MonsterHudClient.new(survivalRemotes, monsterFocus)
	local monsterTelegraph = MonsterTelegraphClient.new(survivalRemotes, {
		OnPerfectDodgePunch = opts.OnMeleeCameraKick,
	})
	local quickDodge = QuickDodgeClient.new(survivalRemotes, {
		IsDuelLockedOn = function(): boolean
			return duel:IsLockedOn()
		end,
		OnLocalDodge = opts.OnLocalDuelDodge,
		CanDodge = opts.CanQuickDodge or opts.CanMeleeSwing,
		OnBeforeDodgeSend = handleBeforeAnyDodgeSend,
	})

	local mobileControls = MobileControlsClient.new({
		IsDuelLockedOn = function(): boolean
			return duel:IsLockedOn()
		end,
		GetDuelGuard = function(): GuardDirection
			return duel:GetPlayerGuard()
		end,
		IsDuelEnemyBroken = function(): boolean
			return duel:IsEnemyShieldBroken()
		end,
		IsDuelParryWindow = function(): boolean
			return duel:IsIncomingParryWindow()
		end,
		OnFreeFlowLight = function()
			melee:TriggerQuickAttack()
		end,
		OnFreeFlowHeavy = function()
			melee:TriggerHeavyAttack()
		end,
		OnDuelToggleLock = function()
			duel:ToggleLockOn()
		end,
		OnDuelSetGuard = function(dir: GuardDirection)
			duel:SetGuard(dir)
		end,
		OnDuelLight = function()
			duel:TriggerLight()
		end,
		OnDuelHeavyOrParry = function()
			duel:TriggerHeavyOrParry()
		end,
		OnDuelDodge = function()
			duel:TriggerDodge()
		end,
		OnGunFireHeld = function(held: boolean)
			if opts.OnGunTouchFireHeld then
				opts.OnGunTouchFireHeld(held)
			end
		end,
		OnGunToggleAds = function(): boolean
			if opts.OnGunTouchToggleAds then
				return opts.OnGunTouchToggleAds()
			end
			return false
		end,
		OnGunReload = function()
			if opts.OnGunTouchReload then
				opts.OnGunTouchReload()
			end
		end,
		OnTouchLookDelta = function(dx: number, dy: number)
			if opts.OnTouchLookDelta then
				opts.OnTouchLookDelta(dx, dy)
			end
		end,
		OnMonsterFocusScan = function()
			monsterFocus:TriggerFocusScan()
		end,
		GetMonsterScanRemaining = function(): number
			return monsterFocus:GetScanTimeLeft()
		end,
		OnQuickDodge = function()
			quickDodge:TriggerQuickDodge()
		end,
		OnSprintChanged = function(active: boolean)
			quickDodge:SetMobileSprintState(active)
		end,
		OnToggleCrouch = function()
			local char = localPlayer.Character
			if char and char:GetAttribute("SurvivalProneToggled") == true then
				char:SetAttribute("SurvivalProneToggled", false)
			end
			quickDodge:ToggleWalkMode()
		end,
		OnToggleProne = function()
			local char = localPlayer.Character
			if not char then
				return
			end
			local nextProne = char:GetAttribute("SurvivalProneToggled") ~= true
			char:SetAttribute("SurvivalProneToggled", nextProne)
			if nextProne and char:GetAttribute("SurvivalIsWalkToggled") == true then
				quickDodge:ToggleWalkMode()
			end
		end,
	})

	local feedback = VictimFeedbackClient.new(charRemotes, {
		OnHitFlinch = opts.OnHitFlinch,
	})

	local limbReattach = LimbReattachClient.new(survivalRemotes)
	local audioWatcher = SurvivalAudioWatcherClient.new(charRemotes)
	local hubAmbientAudio = HubAmbientAudioClient.new()
	local devVehicleController = DevVehicleController.new(survivalRemotes)
	task.spawn(ShoulderLightClient.Start)

	local downedWheel = DownedActionWheelClient.new(survivalRemotes, {
		OnFinisherStarted = opts.OnFinisherStarted,
		OnFinisherCameraKick = function(dirWorld: Vector3, intensity: number, fovPunchDeg: number?)
			if opts.OnFinisherCameraKick then
				opts.OnFinisherCameraKick(dirWorld, intensity, fovPunchDeg)
			elseif opts.OnMeleeCameraKick then
				opts.OnMeleeCameraKick(dirWorld, intensity)
			end
		end,
		HasExternalInteractPriority = function(): boolean
			return limbReattach:HasActiveInteractPrompt()
		end,
		OnVictimRevived = function(victimChar: Model)
			audioWatcher:MarkVictimRevivePlayed(victimChar)
		end,
	})

	local weaponStrip = ShdWeaponStripClient.new({
		CanSwitchWeapon = opts.CanSwitchWeapon,
		Remotes = survivalRemotes,
	})
	local isacBeacon = IsacShoulderBeaconClient.new({
		IsFocusScanActive = function(): boolean
			return monsterFocus:IsScanActive()
		end,
		GetFocusScanCooldown = function(): number
			return monsterFocus:GetScanCooldownLeft()
		end,
	})
	local waistHud = ShdWaistHudClient.new(survivalRemotes, {
		IsTerminalOpen = opts.IsCharacterTerminalOpen,
		OnRequestOpenTerminal = opts.OnRequestOpenTerminal,
		WeaponStrip = weaponStrip,
	})
	local hud = SurvivalHudClient.new(survivalRemotes, {
		OnRequestOpenTerminal = opts.OnRequestOpenTerminal,
		OnPushToast = function(category: string, message: string)
			waistHud:PushToast(category, message)
		end,
	})
	local worldAr = ShdWorldArClient.new({
		IsFocusScanActive = function(): boolean
			return monsterFocus:IsScanActive()
		end,
		IsTerminalOpen = opts.IsCharacterTerminalOpen,
	})
	local partyHud = PartyHudClient.new(survivalRemotes.Folder)
	local outlawBoard = OutlawBoardClient.new(survivalRemotes.Folder)
	local bleedOut = BleedOutClient.new(survivalRemotes)
	local craterPortal = CraterPortalClient.new()
	local playerVitalHud = PlayerVitalHudClient.new(survivalRemotes, {
		IsTerminalOpen = opts.IsCharacterTerminalOpen,
	})
	local devConsole: DevToolsConsoleClient.DevToolsConsoleClient? = nil
	local function ensureDevConsole()
		if devConsole then
			return
		end
		local created = DevToolsConsoleClient.new()
		created:BindRemotes(survivalRemotes)
		devConsole = created
	end
	if DevAccessConfig.IsAuthorizedUserId(localPlayer.UserId) or localPlayer:GetAttribute("DevIsAdmin") == true then
		ensureDevConsole()
	end
	if opts.OnSurvivalUiReady then
		opts.OnSurvivalUiReady(survivalRemotes, weaponStrip, partyHud)
	end
	local promptConnections: { RBXScriptConnection } = {}
	table.insert(
		promptConnections,
		localPlayer:GetAttributeChangedSignal("DevIsAdmin"):Connect(function()
			if localPlayer:GetAttribute("DevIsAdmin") == true then
				ensureDevConsole()
			elseif devConsole then
				devConsole:Destroy()
				devConsole = nil
			end
		end)
	)
	table.insert(
		promptConnections,
		localPlayer:GetAttributeChangedSignal("ShdFloatingDevConsoleToggle"):Connect(function()
			if devConsole then
				devConsole:Toggle()
			end
		end)
	)

	local function setLocalCarveActive(active: boolean)
		local char = localPlayer.Character
		if char then
			char:SetAttribute("LocalCarvingMonster", active)
			if not active then
				SwordAudioClient.StopCharacterActionAudio(char)
			end
		end
		if opts.OnLocalCarveStateChanged then
			opts.OnLocalCarveStateChanged(active)
		end
	end

	table.insert(
		promptConnections,
		ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt, playerWhoTriggered: Player)
			if playerWhoTriggered ~= localPlayer then
				return
			end
			if prompt.Name == "MonsterCarvePrompt" then
				activeCarvePrompt = prompt
				setLocalCarveActive(true)
			end
		end)
	)
	table.insert(
		promptConnections,
		ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt: ProximityPrompt, playerWhoTriggered: Player)
			if playerWhoTriggered ~= localPlayer then
				return
			end
			if prompt.Name == "MonsterCarvePrompt" then
				if activeCarvePrompt == prompt then
					activeCarvePrompt = nil
				end
				setLocalCarveActive(false)
			end
		end)
	)
	table.insert(
		promptConnections,
		ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
			if prompt == activeCarvePrompt or prompt.Name == "MonsterCarvePrompt" then
				if activeCarvePrompt == prompt then
					activeCarvePrompt = nil
				end
				setLocalCarveActive(false)
			end
		end)
	)
	table.insert(
		promptConnections,
		ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, playerWhoTriggered: Player)
			if playerWhoTriggered ~= localPlayer then
				return
			end
			if prompt.Name == "MonsterCarvePrompt" then
				if activeCarvePrompt == prompt then
					activeCarvePrompt = nil
				end
				setLocalCarveActive(false)
			elseif prompt.Name == "MonsterDropPickup" then
				local parentPart = prompt.Parent
				if parentPart and parentPart:IsA("BasePart") then
					SwordAudioClient.PlayMonsterDropPickUp(parentPart.Position, 0.10)
				end
				if opts.OnLocalPickUpDrop then
					opts.OnLocalPickUpDrop()
				end
			end
		end)
	)

	local handle: SurvivalClientHandle = {
		Remotes = survivalRemotes,
		FreeFlowTarget = freeFlowTarget,
		GuardWidget = guardWidget,
		Duel = duel,
		Melee = melee,
		MobileControls = mobileControls,
		VictimFeedback = feedback,
		DownedWheel = downedWheel,
		LimbReattach = limbReattach,
		MonsterAnim = monsterAnim,
		LurkerFx = lurkerFx,
		CrawlerFx = crawlerFx,
		BehemothFx = behemothFx,
		MonsterSlamFx = monsterSlamFx,
		MonsterEye = monsterEye,
		MonsterFocus = monsterFocus,
		MonsterHud = monsterHud,
		MonsterTelegraph = monsterTelegraph,
		ForestCulling = forestCulling,
		ProceduralFoliage = proceduralFoliage,
		QuickDodge = quickDodge,
		AudioWatcher = audioWatcher,
		Hud = hud,
		IsacBeacon = isacBeacon,
		PartyHud = partyHud,
		PlayerVitalHud = playerVitalHud,
		WeaponStrip = weaponStrip,
		WaistHud = waistHud,
		WorldAr = worldAr,
		Destroy = function(self: SurvivalClientHandle)
			activeCarvePrompt = nil
			for _, conn in promptConnections do
				conn:Disconnect()
			end
			table.clear(promptConnections)
			if opts.OnLocalCarveStateChanged then
				opts.OnLocalCarveStateChanged(false)
			end
			self.MobileControls:Destroy()
			self.Melee:Destroy()
			self.Duel:Destroy()
			self.GuardWidget:Destroy()
			self.FreeFlowTarget:Destroy()
			self.VictimFeedback:Destroy()
			self.DownedWheel:Destroy()
			self.LimbReattach:Destroy()
			self.QuickDodge:Destroy()
			self.ProceduralFoliage:Destroy()
			self.ForestCulling:Destroy()
			self.MonsterTelegraph:Destroy()
			self.MonsterHud:Destroy()
			self.MonsterFocus:Destroy()
			self.LurkerFx:Destroy()
			self.CrawlerFx:Destroy()
			self.BehemothFx:Destroy()
			self.MonsterSlamFx:Destroy()
			self.MonsterEye:Destroy()
			self.MonsterAnim:Destroy()
			self.AudioWatcher:Destroy()
			hubAmbientAudio:Destroy()
			devVehicleController:Destroy()
			self.WorldAr:Destroy()
			self.WaistHud:Destroy()
			self.WeaponStrip:Destroy()
			self.PartyHud:Destroy()
			outlawBoard:Destroy()
			bleedOut:Destroy()
			craterPortal:Destroy()
			self.PlayerVitalHud:Destroy()
			if devConsole then
				devConsole:Destroy()
			end
			self.IsacBeacon:Destroy()
			self.Hud:Destroy()
		end,
	}

	return handle
end

return SurvivalClientBootstrap
