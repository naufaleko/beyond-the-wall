--!strict

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local PerformanceConfig = require(Shared:WaitForChild("PerformanceConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local MasteryConfig = require(SurvivalShared:WaitForChild("MasteryConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local PartyConfig = require(SurvivalShared:WaitForChild("PartyConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local SurvivalClientFolder = script.Parent:WaitForChild("survival")
local PartyHudClient = require(SurvivalClientFolder:WaitForChild("PartyHudClient"))
local UiFolder = script.Parent:WaitForChild("ui")
local PerformanceTierClient = require(UiFolder:WaitForChild("PerformanceTierClient"))
local ShdStageAtmosphere = require(UiFolder:WaitForChild("ShdStageAtmosphere"))
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local ShdUiMotion = require(UiFolder:WaitForChild("ShdUiMotion"))
local ShdWeaponStripClient = require(UiFolder:WaitForChild("ShdWeaponStripClient"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local LimbUiFolder = UiFolder:WaitForChild("limb")
local LimbHudPcLayout = require(LimbUiFolder:WaitForChild("LimbHudPcLayout"))
local LimbHudMobileLayout = require(LimbUiFolder:WaitForChild("LimbHudMobileLayout"))
local ShdInventoryView = require(LimbUiFolder:WaitForChild("ShdInventoryView"))
local ShdWeaponBoard = require(LimbUiFolder:WaitForChild("ShdWeaponBoard"))
local ShdBagGrid = require(LimbUiFolder:WaitForChild("ShdBagGrid"))
local ShdTerminalHolo = require(LimbUiFolder:WaitForChild("ShdTerminalHolo"))
local ShdMasteryWeb = require(LimbUiFolder:WaitForChild("ShdMasteryWeb"))
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))
local ShdGyroSettingsPanel = require(LimbUiFolder:WaitForChild("ShdGyroSettingsPanel"))
local ShdTacticalMapClient = require(UiFolder:WaitForChild("ShdTacticalMapClient"))

type LimbName = LimbTypes.LimbName
type LimbStatus = LimbTypes.LimbStatus
type CharacterLimbState = LimbTypes.CharacterLimbState
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type MasterySnapshot = SurvivalTypes.MasterySnapshot
type MasteryTrack = SurvivalTypes.MasteryTrack
type AgentStatId = SurvivalTypes.AgentStatId
type ArmorSlotId = SurvivalTypes.ArmorSlotId
type BackpackSnapshot = SurvivalTypes.BackpackSnapshot
type MedicalItemId = SurvivalTypes.MedicalItemId
type StageAtmosphere = ShdStageAtmosphere.ShdStageAtmosphere
type WeaponStripHandle = ShdWeaponStripClient.ShdWeaponStripClient
type PartyHudHandle = PartyHudClient.PartyHudClient
type PerfPresetId = PerformanceConfig.PerformancePresetId

export type TerminalTabId = "Body" | "Arsenal" | "Stats" | "Mastery" | "Squad" | "Settings"
type BagCompartmentId = "Weapons" | "Loot" | "Items"

export type LimbHUDCallbacks = {
	OnLimbButtonClicked: (limbName: LimbName) -> (),
	OnResetClicked: () -> (),
	OnRecoverClicked: () -> (),
	OnSwitchTargetClicked: (() -> ())?,
	OnOpenChanged: ((isOpen: boolean) -> ())?,
}

type TabNavWidget = {
	Btn: TextButton,
	TitleLbl: TextLabel,
	TagLbl: TextLabel,
	TopEdge: Frame,
	BotEdge: Frame,
	Stroke: UIStroke,
	Icon: Frame,
}

type ArmorSlotWidget = {
	Icon: Frame,
	Btn: TextButton,
	Stroke: UIStroke,
	Accent: Frame,
	SlotTagLbl: TextLabel,
	NameLbl: TextLabel,
	MitLbl: TextLabel,
}

type HotbarSlotWidget = {
	Row: Frame,
	SelectBtn: TextButton,
	Stroke: UIStroke,
	Accent: Frame,
	GlyphRoot: Frame,
	SlotNumLbl: TextLabel,
	NameLbl: TextLabel,
	MetaLbl: TextLabel,
	UpBtn: TextButton,
	DownBtn: TextButton,
}

type StatRowWidget = {
	Row: Frame,
	RowStroke: UIStroke,
	CodeLbl: TextLabel,
	NameLbl: TextLabel,
	SummaryLbl: TextLabel,
	BonusLbl: TextLabel,
	ValueLbl: TextLabel,
	ProgressFill: Frame,
	SoftCapTag: TextLabel,
	MinusBtn: TextButton,
	MinusStroke: UIStroke,
	PlusBtn: TextButton,
	PlusStroke: UIStroke,
	PlusIcon: Frame,
}

type TreeNodeWidget = {
	PerkId: string,
	Btn: TextButton,
	Stroke: UIStroke,
	Accent: Frame,
	TierLbl: TextLabel,
	NameLbl: TextLabel,
	StateLbl: TextLabel,
	DescLbl: TextLabel?,
	ConnLineAbove: Frame?,
}

type SettingsPresetWidget = {
	Btn: TextButton,
	TitleLbl: TextLabel,
	SubLbl: TextLabel,
	Stroke: UIStroke,
}

type SettingsStepperWidget = {
	ValueLbl: TextLabel,
	MinusBtn: TextButton,
	PlusBtn: TextButton,
}

export type LimbHUDImpl = {
	__index: LimbHUDImpl,
	new: (callbacks: LimbHUDCallbacks) -> LimbHUD,
	SetTarget: (self: LimbHUD, targetCharacter: Model?, state: CharacterLimbState?) -> (),
	SetRuntimeStatus: (self: LimbHUD, modeLabel: string, limpLabel: string) -> (),
	UpdateState: (self: LimbHUD, state: CharacterLimbState, hitLimbName: LimbName?) -> (),
	SetHoveredLimb: (self: LimbHUD, limbName: LimbName?) -> (),
	BindSurvivalContext: (
		self: LimbHUD,
		remotes: SurvivalRemoteBundle,
		weaponStrip: WeaponStripHandle?,
		onOpenChanged: ((isOpen: boolean) -> ())?,
		partyHud: PartyHudHandle?
	) -> (),
	UpdateMasterySnapshot: (self: LimbHUD, snapshot: MasterySnapshot) -> (),
	UpdateBackpackSnapshot: (self: LimbHUD, snapshot: BackpackSnapshot) -> (),
	Open: (self: LimbHUD, tab: TerminalTabId?, fromStation: boolean?) -> (),
	Close: (self: LimbHUD) -> (),
	Toggle: (self: LimbHUD, tab: TerminalTabId?) -> (),
	IsOpen: (self: LimbHUD) -> boolean,
	Destroy: (self: LimbHUD) -> (),
	_closeImmediate: (self: LimbHUD) -> (),
	_setMovementLocked: (self: LimbHUD, locked: boolean) -> (),
	_buildUI: (self: LimbHUD) -> (),
	_setTab: (self: LimbHUD, tab: TerminalTabId) -> (),
	_cycleTab: (self: LimbHUD, delta: number) -> (),
	_toggleDevMode: (self: LimbHUD) -> (),
	_togglePerkEquip: (self: LimbHUD, perkId: string) -> (),
	_refreshAll: (self: LimbHUD) -> (),
	_refreshArmorPane: (self: LimbHUD) -> (),
	_refreshBackpackPane: (self: LimbHUD) -> (),
	_refreshStatsPane: (self: LimbHUD) -> (),
	_refreshMasteryPane: (self: LimbHUD) -> (),
	_refreshSquadPane: (self: LimbHUD) -> (),
	_refreshSettingsPane: (self: LimbHUD) -> (),
	_refreshSettingsTelemetry: (self: LimbHUD) -> (),
	_clearLimbHighlights: (self: LimbHUD) -> (),
	_stepLimbHighlights: (self: LimbHUD, targetModel: Model) -> (),
	_stepStage3D: (self: LimbHUD, dt: number) -> (),
}

export type LimbHUD = typeof(setmetatable(
	{} :: {
		Callbacks: LimbHUDCallbacks,
		SurvivalRemotes: SurvivalRemoteBundle?,
		WeaponStrip: WeaponStripHandle?,
		PartyHud: PartyHudHandle?,
		PerfUnsub: (() -> ())?,
		PartyUnsub: (() -> ())?,
		ScreenGui: ScreenGui,
		VignetteRoot: Frame,
		ModalCursorUnlocker: TextButton,
		StageAtmosphere: StageAtmosphere,
		HighlightFolder: Folder,
		LimbHighlights: { [BasePart]: Highlight },
		IsTouch: boolean,
		LayoutSpec: LimbHudPcLayout.LimbLayoutSpec,
		LayoutModule: any,
		LeftRail: Frame?,
		MobileTopBar: Frame?,
		CloseTopBtn: TextButton,
		RightWorkspace: Frame,
		TabNavs: { [TerminalTabId]: TabNavWidget },
		TabPips: { [TerminalTabId]: Frame },
		ScoreLevelLbl: TextLabel?,
		ScoreXpLbl: TextLabel?,
		ScoreXpBar: any,
		ScoreArmorLbl: TextLabel?,
		ScoreGoldLbl: TextLabel?,
		DirectiveTitleLbl: TextLabel?,
		DirectiveBodyLbl: TextLabel?,
		DevToggleBtn: TextButton?,
		DevTargetLabel: TextLabel?,
		ArmorPane: Frame,
		BackpackPane: Frame,
		StatsPane: Frame,
		MasteryPane: Frame,
		SquadPane: Frame,
		SettingsPane: Frame,
		SquadCountBadgeLbl: TextLabel,
		SquadContentScroll: ScrollingFrame,
		SettingsFpsValLbl: TextLabel,
		SettingsPingValLbl: TextLabel,
		SettingsHudModeValLbl: TextLabel,
		SettingsPresetSummaryLbl: TextLabel,
		SettingsPresetWidgets: { [PerfPresetId]: SettingsPresetWidget },
		SettingsSteppers: { [string]: SettingsStepperWidget },
		SettingsGyroPanel: ShdGyroSettingsPanel.GyroSettingsPanel?,
		SettingsTelemetryAccum: number,
		ArmorHeaderTotalLbl: TextLabel,
		ArmorInjuryHintLbl: TextLabel,
		ArmorSlotWidgets: { [ArmorSlotId]: ArmorSlotWidget },
		ArmorChoiceScroll: ScrollingFrame,
		ArmorTriageStrip: Frame,
		ArmorTriageSummaryLbl: TextLabel,
		ArmorMedButtons: { [MedicalItemId]: TextButton },
		ArmorMedFaces: { [string]: { Icon: Frame, Label: TextLabel, Name: string } },
		BagHotbarWidgets: { HotbarSlotWidget },
		BagAmmoValueLbls: { [string]: TextLabel },
		BagTabButtons: { [BagCompartmentId]: { Btn: TextButton, Stroke: UIStroke, Line: Frame } },
		BagZoneHintLbl: TextLabel,
		BagContentScroll: ScrollingFrame,
		StatsLevelLbl: TextLabel,
		StatsXpLbl: TextLabel,
		StatsXpFill: Frame,
		StatsSpBadgeLbl: TextLabel,
		StatsZoneRuleLbl: TextLabel,
		StatRowWidgets: { [AgentStatId]: StatRowWidget },
		StatsBpTitleLbl: TextLabel,
		StatsBpLines: { TextLabel },
		SelectedStatId: AgentStatId,
		StatsResetBtn: TextButton,
		StatsResetStroke: UIStroke,
		MasteryEquippedSummaryLbl: TextLabel,
		MasteryShelterRuleLbl: TextLabel,
		MasteryTrackLevels: { [MasteryTrack]: TextLabel },
		MasteryTrackBars: { [MasteryTrack]: Frame },
		MasteryMobileTrackBtns: { [MasteryTrack]: { Btn: TextButton, Stroke: UIStroke } },
		MasteryMobileScroll: ScrollingFrame?,
		TreeNodes: { [string]: TreeNodeWidget },
		InspectorTitleLbl: TextLabel?,
		InspectorMetaLbl: TextLabel?,
		InspectorDescLbl: TextLabel?,
		InspectorActionBtn: TextButton?,
		InspectorActionStroke: UIStroke?,
		ActiveTab: TerminalTabId,
		SelectedArmorSlot: ArmorSlotId,
		SelectedBagTab: BagCompartmentId,
		SelectedPerkId: string,
		PickedWeapon: string?,
		SelectedMobileTrack: MasteryTrack,
		OpenedFromStation: boolean,
		IsTerminalOpen: boolean,
		StageProgress: number,
		BlinkClock: number,
		ControlsLocked: boolean,
		IsDevMode: boolean,
		ActiveTarget: Model?,
		CurrentState: CharacterLimbState?,
		MasteryData: MasterySnapshot,
		BackpackData: BackpackSnapshot,
		RuntimeModeLabel: string,
		RuntimeLimpLabel: string,
		HoveredLimb: LimbName?,
		LastHitLimb: LimbName?,
		Connections: { RBXScriptConnection },
		RenderBindName: string,
		IsDestroyed: boolean,
	},
	{} :: LimbHUDImpl
))

local LimbHUD = {} :: LimbHUDImpl
LimbHUD.__index = LimbHUD

local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes
local TERMINAL_KEYS_ACTION = "ShdCharacterTerminalTabCycle"
local TAB_ORDER: { TerminalTabId } = { "Body", "Arsenal", "Stats", "Mastery", "Squad", "Settings" }
local SQUAD_CYAN = Color3.fromRGB(56, 189, 248)

local YELLOW_BLINK_COLOR = Color3.fromRGB(255, 192, 28)
local YELLOW_OUTLINE_COLOR = Color3.fromRGB(255, 220, 92)
local RED_BLINK_COLOR = Color3.fromRGB(248, 62, 74)
local RED_OUTLINE_COLOR = Color3.fromRGB(255, 128, 136)

local R15_LIMB_NAMES: { LimbName } = {
	"Head",
	"UpperTorso",
	"LowerTorso",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

local function createDefaultMasterySnapshot(): MasterySnapshot
	local tracks: { [MasteryTrack]: SurvivalTypes.MasteryTrackProgress } = {} :: any
	for _, t in MasteryConfig.TrackList do
		tracks[t] = {
			Level = 1,
			Xp = 0,
			NextLevelXp = MasteryConfig.GetXpForNextLevel(1),
		}
	end
	return {
		Tracks = tracks,
		ActivePerks = {},
		AgentLevel = 1,
		AgentXp = 0,
		AgentNextXp = MasteryConfig.GetAgentXpForNextLevel(1),
		StatPointsAvailable = MasteryConfig.StarterStatPoints,
		StatPointsTotal = MasteryConfig.StarterStatPoints,
		Stats = MasteryConfig.CreateDefaultStats(),
	}
end

local function createDefaultBackpackSnapshot(): BackpackSnapshot
	local hotbar: { string } = {}
	for _, wid in BackpackConfig.DefaultHotbar do
		table.insert(hotbar, wid)
	end
	local reserve: { string } = {}
	for _, wid in BackpackConfig.DefaultReserveWeapons do
		table.insert(reserve, wid)
	end
	local eq: { [ArmorSlotId]: string } = {
		Head = BackpackConfig.DefaultEquippedArmor.Head,
		Chest = BackpackConfig.DefaultEquippedArmor.Chest,
		Arms = BackpackConfig.DefaultEquippedArmor.Arms,
		Legs = BackpackConfig.DefaultEquippedArmor.Legs,
	}
	local owned: { [string]: boolean } = {}
	for armorId, def in BackpackConfig.ArmorItems :: { [string]: BackpackConfig.ArmorItemDef } do
		if def.StarterOwned then
			owned[armorId] = true
		end
	end
	local ownedWeapons: { [string]: boolean } = {}
	for wId, cat in BackpackConfig.Weapons do
		if cat.StarterOwned then
			ownedWeapons[wId] = true
		end
	end
	local ammoRes: { [string]: number } = {}
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		ammoRes[ammoType] = (BackpackConfig.StarterAmmoReserve :: { [string]: number })[ammoType] or 0
	end
	return {
		HotbarWeapons = hotbar,
		ReserveWeapons = reserve,
		AmmoReserve = ammoRes,
		OwnedWeapons = ownedWeapons,
		MonsterLoot = {},
		UnsecuredLoot = {},
		EquippedArmor = eq,
		OwnedArmor = owned,
	}
end

local function readMedCount(attrName: string, defaultCount: number): number
	local raw = localPlayer:GetAttribute(attrName)
	if typeof(raw) == "number" then
		return math.max(0, math.floor(raw))
	end
	return defaultCount
end

local function isInSafeShelter(): boolean
	local char = localPlayer.Character
	local z = if char then char:GetAttribute(ATTR.CurrentZone) else nil
	local def = ZoneConfig.GetZone(if typeof(z) == "string" then z else "SafeShelter")
	return def.AllowsPerkSwap
end

local function clearDynamicChildren(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local cachedPlayerControls: any = nil
local function getPlayerControls(): any
	if cachedPlayerControls ~= nil then
		return cachedPlayerControls
	end
	local ps = localPlayer:FindFirstChildOfClass("PlayerScripts")
	local pm = if ps then ps:FindFirstChild("PlayerModule") else nil
	if pm and pm:IsA("ModuleScript") then
		local ok, mod = pcall(require, pm)
		if ok and type(mod) == "table" and type((mod :: any).GetControls) == "function" then
			local okCtrl, ctrl = pcall(function()
				return (mod :: any):GetControls()
			end)
			if okCtrl and ctrl ~= nil then
				cachedPlayerControls = ctrl
			end
		end
	end
	return cachedPlayerControls
end

local function formatStatLiveBonus(statId: AgentStatId, pts: number): string
	local eff = MasteryConfig.GetEffectiveStatPoints(pts)
	if statId == "VIT" then
		return string.format("+%.0f health, %.0f%% less bleeding", eff * 4.0, math.min(55, eff * 2.5))
	elseif statId == "END" then
		return string.format("+%.0f stamina, %.0f%% less fracture damage", eff * 5.0, math.min(45, eff * 2.2))
	elseif statId == "STR" then
		return string.format("+%.0f%% melee damage and armor tear", eff * 3.5)
	elseif statId == "PRC" then
		return string.format("+%.0f%% weak point damage, %.0f%% faster reload", eff * 3.5, eff * 2.0)
	elseif statId == "AGI" then
		return string.format("+%.0f%% speed, %.0f%% cheaper dodge", eff * 1.8, math.min(50, eff * 2.5))
	elseif statId == "RES" then
		return string.format("+%.0f%% skill power, %.0f%% shorter cooldown", eff * 3.5, math.min(55, eff * 1.8))
	elseif statId == "COM" then
		return string.format("+%.0f%% balance, %.0f%% lighter blocking", eff * 3.5, math.min(55, eff * 2.0))
	else
		return string.format("%.0f%% less noise, %.0f%% faster field work", math.min(60, eff * 2.2), eff * 2.5)
	end
end

function LimbHUD.new(callbacks: LimbHUDCallbacks): LimbHUD
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local isTouch = UiPlatform.IsTouch()
	local layoutModule = UiPlatform.Select(LimbHudPcLayout, LimbHudMobileLayout)

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ShdCharacterTerminalHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	-- Draw mobile terminal above PlayerVitalHud (24) so the vital card never hides the screen guide.
	screenGui.DisplayOrder = if isTouch then 26 else 22
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	local hlFolder = Instance.new("Folder")
	hlFolder.Name = "ShdLimbTriageHighlights"
	hlFolder.Parent = Workspace

	local bindName = "ShdAgentStage3D_" .. tostring(math.random(1000, 9999))

	local self = setmetatable({
		Callbacks = callbacks,
		SurvivalRemotes = nil,
		WeaponStrip = nil,
		PartyHud = nil,
		PerfUnsub = nil,
		PartyUnsub = nil,
		ScreenGui = screenGui,
		VignetteRoot = nil :: any,
		ModalCursorUnlocker = nil :: any,
		StageAtmosphere = ShdStageAtmosphere.new(),
		HighlightFolder = hlFolder,
		LimbHighlights = {},
		IsTouch = isTouch,
		LayoutSpec = layoutModule.Spec,
		LayoutModule = layoutModule,
		LeftRail = nil,
		MobileTopBar = nil,
		CloseTopBtn = nil :: any,
		RightWorkspace = nil :: any,
		TabNavs = {} :: any,
		TabPips = {} :: any,
		ScoreLevelLbl = nil,
		ScoreXpLbl = nil,
		ScoreXpBar = nil,
		ScoreArmorLbl = nil,
		ScoreGoldLbl = nil,
		DirectiveTitleLbl = nil,
		DirectiveBodyLbl = nil,
		DevToggleBtn = nil,
		DevToggleBtn = nil,
		DevTargetLabel = nil,
		ArmorPane = nil :: any,
		BackpackPane = nil :: any,
		StatsPane = nil :: any,
		MasteryPane = nil :: any,
		SquadPane = nil :: any,
		SettingsPane = nil :: any,
		SquadCountBadgeLbl = nil :: any,
		SquadContentScroll = nil :: any,
		SettingsFpsValLbl = nil :: any,
		SettingsPingValLbl = nil :: any,
		SettingsHudModeValLbl = nil :: any,
		SettingsPresetSummaryLbl = nil :: any,
		SettingsPresetWidgets = {} :: any,
		SettingsSteppers = {},
		SettingsGyroPanel = nil,
		SettingsTelemetryAccum = 0.0,
		ArmorHeaderTotalLbl = nil :: any,
		ArmorInjuryHintLbl = nil :: any,
		ArmorSlotWidgets = {} :: any,
		ArmorChoiceScroll = nil :: any,
		ArmorTriageStrip = nil :: any,
		ArmorTriageSummaryLbl = nil :: any,
		ArmorMedButtons = {} :: any,
		ArmorMedFaces = {},
		BagHotbarWidgets = {},
		BagAmmoValueLbls = {},
		BagTabButtons = {} :: any,
		BagZoneHintLbl = nil :: any,
		BagContentScroll = nil :: any,
		StatsLevelLbl = nil :: any,
		StatsXpLbl = nil :: any,
		StatsXpFill = nil :: any,
		StatsSpBadgeLbl = nil :: any,
		StatsZoneRuleLbl = nil :: any,
		StatRowWidgets = {} :: any,
		StatsBpTitleLbl = nil :: any,
		StatsBpLines = {},
		SelectedStatId = "VIT" :: AgentStatId,
		StatsResetBtn = nil :: any,
		StatsResetStroke = nil :: any,
		MasteryEquippedSummaryLbl = nil :: any,
		MasteryShelterRuleLbl = nil :: any,
		MasteryTrackLevels = {} :: any,
		MasteryTrackBars = {} :: any,
		MasteryMobileTrackBtns = {} :: any,
		MasteryMobileScroll = nil,
		TreeNodes = {},
		InspectorTitleLbl = nil,
		InspectorMetaLbl = nil,
		InspectorDescLbl = nil,
		InspectorActionBtn = nil,
		InspectorActionStroke = nil,
		ActiveTab = "Body" :: TerminalTabId,
		SelectedArmorSlot = "Chest" :: ArmorSlotId,
		SelectedBagTab = "Items" :: BagCompartmentId,
		SelectedPerkId = "ArmorShatter",
		PickedWeapon = nil,
		SelectedMobileTrack = "Breaker" :: MasteryTrack,
		OpenedFromStation = false,
		IsTerminalOpen = false,
		StageProgress = 0.0,
		BlinkClock = 0.0,
		ControlsLocked = false,
		IsDevMode = false,
		ActiveTarget = nil,
		CurrentState = nil,
		MasteryData = createDefaultMasterySnapshot(),
		BackpackData = createDefaultBackpackSnapshot(),
		RuntimeModeLabel = "ActiveWalk",
		RuntimeLimpLabel = "None",
		HoveredLimb = nil,
		LastHitLimb = nil,
		Connections = {},
		RenderBindName = bindName,
		IsDestroyed = false,
	}, LimbHUD)

	self:_buildUI()

	self.PerfUnsub = PerformanceTierClient.OnSettingsChanged(function()
		if not self.IsDestroyed then
			self:_refreshSettingsPane()
		end
	end)

	-- Disable default Roblox PlayerList so [Tab] cleanly opens/closes the SHD Terminal on PC
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)

	local lastTabToggleAt = -10.0
	table.insert(
		self.Connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end

			if input.KeyCode == Enum.KeyCode.Tab then
				local now = os.clock()
				if (now - lastTabToggleAt) < 0.16 then
					return
				end
				if self.IsTerminalOpen then
					lastTabToggleAt = now
					self:Close()
				elseif
					not gameProcessed
					and localPlayer:GetAttribute("ShdMapOpen") ~= true
					and localPlayer:GetAttribute("ShdModalOpen") ~= true
				then
					local char = localPlayer.Character
					-- Prevent accidental inventory popup mid-duel while locked onto an opponent
					local duelLocked = char ~= nil
						and (char:GetAttribute("ShdDuelLocked") == true or char:GetAttribute("DuelLockedOn") == true)
					if not duelLocked then
						lastTabToggleAt = now
						self:Toggle()
					end
				end
				return
			elseif input.KeyCode == Enum.KeyCode.B then
				if self.IsTerminalOpen then
					if self.ActiveTab == "Arsenal" then
						self:Close()
					else
						self:_setTab("Arsenal")
					end
				elseif not gameProcessed and localPlayer:GetAttribute("ShdMapOpen") ~= true then
					local char = localPlayer.Character
					local duelLocked = char ~= nil
						and (char:GetAttribute("ShdDuelLocked") == true or char:GetAttribute("DuelLockedOn") == true)
					if not duelLocked and not (char and char:GetAttribute(SurvivalTypes.Attributes.IsCarrying) == true) then
						self:Open("Arsenal", false)
					end
				end
				return
			elseif input.KeyCode == Enum.KeyCode.M and self.IsTerminalOpen then
				-- Allow jumping directly from Terminal menu into Tactical Big Map [M]
				self:Close()
				ShdTacticalMapClient.OpenBigMap()
				return
			end
		end)
	)

	RunService:BindToRenderStep(self.RenderBindName, Enum.RenderPriority.Camera.Value + 9, function(dt: number)
		if not self.IsDestroyed and (self.IsTerminalOpen or self.StageProgress > 0.0001) then
			self:_stepStage3D(dt)
		end
	end)

	local function bindPlayerAttr(attrName: string)
		table.insert(
			self.Connections,
			localPlayer:GetAttributeChangedSignal(attrName):Connect(function()
				if self.IsTerminalOpen then
					self:_refreshAll()
				end
			end)
		)
	end
	bindPlayerAttr(ATTR.GoldBalance)
	bindPlayerAttr(ATTR.MedicalBandageCount)
	bindPlayerAttr(ATTR.MedicalSplintCount)
	bindPlayerAttr(ATTR.MedicalMedkitCount)
	bindPlayerAttr(ATTR.ThrowableDecoyCount)
	bindPlayerAttr(ATTR.ThrowableAcidCount)
	bindPlayerAttr(WorkbenchConfig.ShockCountAttribute)
	bindPlayerAttr(ATTR.SuppressorShots)
	bindPlayerAttr(ATTR.UnsecuredSalvageCount)
	bindPlayerAttr(BackpackConfig.BagUsedAttribute)
	bindPlayerAttr(BackpackConfig.BagCapacityAttribute)
	bindPlayerAttr(ATTR.AgentLevel)
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		bindPlayerAttr(BackpackConfig.GetReserveAttrName(ammoType))
	end

table.insert(
		self.Connections,
		localPlayer.CharacterRemoving:Connect(function()
			self:_closeImmediate()
		end)
	)

	table.insert(
		self.Connections,
		Players.PlayerAdded:Connect(function()
			if not self.IsDestroyed and self.IsTerminalOpen and self.ActiveTab == "Squad" then
				self:_refreshSquadPane()
			end
		end)
	)

	table.insert(
		self.Connections,
		Players.PlayerRemoving:Connect(function()
			if not self.IsDestroyed and self.IsTerminalOpen and self.ActiveTab == "Squad" then
				task.defer(function()
					if not self.IsDestroyed and self.IsTerminalOpen and self.ActiveTab == "Squad" then
						self:_refreshSquadPane()
					end
				end)
			end
		end)
	)

	return self
end

function LimbHUD:_buildUI()
	local isTouch = self.IsTouch
	local layoutSpec = self.LayoutSpec
	local safeTopY = UiPlatform.GetSafeTopInsetY()

	local vigRoot = Instance.new("Frame")
	vigRoot.Name = "TerminalStageRoot"
	vigRoot.Size = UDim2.fromScale(1, 1)
	vigRoot.BackgroundTransparency = 1
	vigRoot.Visible = false
	vigRoot.Active = false
	vigRoot.Parent = self.ScreenGui
	self.VignetteRoot = vigRoot

	local modalUnlock = Instance.new("TextButton")
	modalUnlock.Name = "ModalCursorGate"
	modalUnlock.Size = UDim2.fromOffset(1, 1)
	modalUnlock.Position = UDim2.fromOffset(-10, -10)
	modalUnlock.BackgroundTransparency = 1
	modalUnlock.Text = ""
	modalUnlock.Modal = true
	modalUnlock.Visible = false
	modalUnlock.Parent = vigRoot
	self.ModalCursorUnlocker = modalUnlock

	local nav = self.LayoutModule.CreateShellNavigation(vigRoot, TAB_ORDER, safeTopY, {
		OnSelectTab = function(chosen: TerminalTabId)
			self.OpenedFromStation = false
			self:_setTab(chosen)
		end,
		OnCycleTab = function(delta: number)
			self.OpenedFromStation = false
			self:_cycleTab(delta)
		end,
		OnClose = function()
			self:Close()
		end,
		OnToggleDev = function()
			self:_toggleDevMode()
		end,
	})
	self.MobileTopBar = nav.MobileTopBar
	self.LeftRail = nav.LeftRail
	self.CloseTopBtn = nav.CloseTopBtn :: any
	self.TabNavs = nav.TabNavs :: any
	self.TabPips = nav.TabPips
	self.ScoreLevelLbl = nav.ScoreLevelLbl
	self.ScoreXpLbl = (nav :: any).ScoreXpLbl
	self.ScoreXpBar = (nav :: any).ScoreXpBar
	self.ScoreArmorLbl = nav.ScoreArmorLbl
	self.ScoreGoldLbl = nav.ScoreGoldLbl
	self.DirectiveTitleLbl = nav.DirectiveTitleLbl
	self.DirectiveBodyLbl = nav.DirectiveBodyLbl
	self.DevToggleBtn = nav.DevToggleBtn

	-- ==================== RIGHT DYNAMIC SHD STAGE WORKSPACE ====================
	local workspaceFrame = Instance.new("Frame")
	workspaceFrame.Name = "RightStageWorkspace"
	workspaceFrame.BackgroundColor3 = Color3.fromRGB(10, 11, 13)
	workspaceFrame.BackgroundTransparency = layoutSpec.WorkspaceTransparency
	workspaceFrame.BorderSizePixel = 0
	workspaceFrame.ZIndex = 12
	workspaceFrame.Parent = vigRoot
	ShdUiTheme.AddStroke(workspaceFrame, ShdUiTheme.Colors.HairlineBright, 1, 0.75)
	-- Smaller content inside the same footprint leaves more breathing room
	local contentScale = Instance.new("UIScale")
	contentScale.Scale = layoutSpec.ContentScale
	contentScale.Parent = workspaceFrame
	self.RightWorkspace = workspaceFrame
	if not isTouch then
		ShdTerminalHolo.Attach(vigRoot, nav.LeftRail, workspaceFrame)
	end
	ShdUiMotion.Attach(vigRoot, workspaceFrame)
	if nav.LeftRail then
		ShdUiMotion.Watch(nav.LeftRail)
	end
	if nav.MobileTopBar then
		ShdUiMotion.Watch(nav.MobileTopBar)
	end

	local function makePane(name: string): Frame
		local p = Instance.new("Frame")
		p.Name = name
		p.Position = UDim2.fromOffset(12, 10)
		p.Size = UDim2.new(1, -24, 1, -20)
		p.BackgroundTransparency = 1
		p.Visible = false
		p.ZIndex = 13
		p.Parent = workspaceFrame
		return p
	end

	self.ArmorPane = makePane("ArmorLoadoutPane")
	self.BackpackPane = makePane("BackpackLootPane")
	self.StatsPane = makePane("AgentStatsPane")
	self.MasteryPane = makePane("MasteryTreePane")
	self.SquadPane = makePane("SquadPartyPane")
	self.SettingsPane = makePane("SettingsPerfPane")

	-- ==================== PANE 1: ARMOR LOADOUT + DIEGETIC AVATAR TRIAGE ====================
	do
		local hdr = Instance.new("TextLabel")
		hdr.Size = UDim2.new(1, -130, 0, 24)
		hdr.BackgroundTransparency = 1
		hdr.FontFace = ShdUiTheme.Fonts.Heavy
		hdr.TextSize = layoutSpec.ArmorHeaderTextSize
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.TextColor3 = ShdUiTheme.Colors.TextPrimary
		hdr.Text = "WORN ARMOR"
		hdr.Parent = self.ArmorPane

		local totLbl = Instance.new("TextLabel")
		totLbl.AnchorPoint = Vector2.new(1, 0)
		totLbl.Position = UDim2.new(1, 0, 0, 0)
		totLbl.Size = UDim2.fromOffset(180, 24)
		totLbl.BackgroundTransparency = 1
		totLbl.FontFace = ShdUiTheme.Fonts.Heavy
		totLbl.TextSize = 15
		totLbl.TextXAlignment = Enum.TextXAlignment.Right
		totLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
		totLbl.Text = "ARMOR 10%"
		totLbl.Parent = self.ArmorPane
		self.ArmorHeaderTotalLbl = totLbl

		local hint = Instance.new("TextLabel")
		hint.Position = UDim2.fromOffset(0, 24)
		hint.Size = UDim2.new(1, 0, 0, 18)
		hint.BackgroundTransparency = 1
		hint.FontFace = ShdUiTheme.Fonts.Bold
		hint.TextSize = 13
		hint.TextXAlignment = Enum.TextXAlignment.Left
		hint.TextColor3 = ShdUiTheme.Colors.TextSecondary
		hint.Text = "All limbs healthy"
		hint.Parent = self.ArmorPane
		self.ArmorInjuryHintLbl = hint

		local slotsGrid = Instance.new("Frame")
		slotsGrid.Position = UDim2.fromOffset(0, 46)
		slotsGrid.Size = UDim2.new(1, 0, 0, layoutSpec.ArmorSlotsGridHeight)
		slotsGrid.BackgroundTransparency = 1
		slotsGrid.Parent = self.ArmorPane

		for idx, slotId in BackpackConfig.ArmorSlotOrder do
			local col = (idx - 1) % 2
			local row = math.floor((idx - 1) / 2)
			local rowH = layoutSpec.ArmorSlotRowHeight
			local btn = Instance.new("TextButton")
			btn.Name = "ArmorSlot_" .. slotId
			btn.Position = UDim2.new(col * 0.5, if col == 0 then 0 else 4, 0, row * (rowH + 6))
			btn.Size = UDim2.new(0.5, -4, 0, rowH)
			btn.BackgroundColor3 = ShdUiTheme.Colors.Surface
			btn.BackgroundTransparency = 0.08
			btn.BorderSizePixel = 0
			btn.Text = ""
			btn.AutoButtonColor = false
			btn.Parent = slotsGrid
			local st = ShdUiTheme.AddStroke(btn, ShdUiTheme.Colors.HairlineBright, 1.2, 0.35)

			local acc = Instance.new("Frame")
			acc.Size = UDim2.new(0, 3, 1, 0)
			acc.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			acc.BorderSizePixel = 0
			acc.Parent = btn

			local slotIcon = ShdIcons.Create(btn, "Armor" .. slotId, 26, ShdUiTheme.Colors.TextSecondary, 3)
			slotIcon.Position = UDim2.new(0, 26, 0.5, 0)

			local sTag = Instance.new("TextLabel")
			sTag.Position = UDim2.fromOffset(50, 4)
			sTag.Size = UDim2.new(1, -106, 0, 17)
			sTag.BackgroundTransparency = 1
			sTag.FontFace = ShdUiTheme.Fonts.Heavy
			sTag.TextSize = 14
			sTag.TextXAlignment = Enum.TextXAlignment.Left
			sTag.TextColor3 = ShdUiTheme.Colors.TextMuted
			sTag.Text = BackpackConfig.ArmorSlotLabels[slotId]
			sTag.Parent = btn

			local mitL = Instance.new("TextLabel")
			mitL.AnchorPoint = Vector2.new(1, 0)
			mitL.Position = UDim2.new(1, -8, 0, 4)
			mitL.Size = UDim2.fromOffset(52, 16)
			mitL.BackgroundTransparency = 1
			mitL.FontFace = ShdUiTheme.Fonts.Heavy
			mitL.TextSize = 14
			mitL.TextXAlignment = Enum.TextXAlignment.Right
			mitL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			mitL.Text = "10%"
			mitL.Parent = btn

			local nLbl = Instance.new("TextLabel")
			nLbl.Position = UDim2.fromOffset(50, 22)
			nLbl.Size = UDim2.new(1, -56, 0, 22)
			nLbl.BackgroundTransparency = 1
			nLbl.FontFace = ShdUiTheme.Fonts.Bold
			nLbl.TextSize = layoutSpec.ArmorSlotNameTextSize
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			nLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
			nLbl.Text = "--"
			nLbl.Parent = btn

			self.ArmorSlotWidgets[slotId] = {
				Btn = btn,
				Stroke = st,
				Accent = acc,
				SlotTagLbl = sTag,
				NameLbl = nLbl,
				MitLbl = mitL,
				Icon = slotIcon,
			}

			local chosenSlot = slotId
			btn.Activated:Connect(function()
				self.SelectedArmorSlot = chosenSlot
				self:_refreshArmorPane()
			end)
		end

		local listTop = layoutSpec.ArmorListTop
		local choiceScroll = Instance.new("ScrollingFrame")
		choiceScroll.Name = "ArmorPieceChoices"
		choiceScroll.Position = UDim2.fromOffset(0, listTop)
		choiceScroll.Size = UDim2.new(1, 0, 1, -(listTop + 6))
		choiceScroll.BackgroundTransparency = 1
		choiceScroll.BorderSizePixel = 0
		choiceScroll.CanvasSize = UDim2.fromOffset(0, 0)
		choiceScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		choiceScroll.ScrollBarThickness = 4
		choiceScroll.Parent = self.ArmorPane
		self.ArmorChoiceScroll = choiceScroll

		local choiceLayout = Instance.new("UIListLayout")
		choiceLayout.FillDirection = Enum.FillDirection.Vertical
		choiceLayout.Padding = UDim.new(0, 8)
		choiceLayout.SortOrder = Enum.SortOrder.LayoutOrder
		choiceLayout.Parent = choiceScroll

		-- Conditional Quick-Triage Strip at bottom (shown ONLY when wounded/bleeding)
		local triage = Instance.new("Frame")
		triage.Name = "ConditionalTriageStrip"
		triage.AnchorPoint = Vector2.new(0, 1)
		triage.Position = UDim2.fromScale(0, 1)
		triage.Size = UDim2.new(1, 0, 0, 74)
		triage.BackgroundColor3 = Color3.fromRGB(22, 12, 14)
		triage.BackgroundTransparency = 0.06
		triage.BorderSizePixel = 0
		triage.Visible = false
		triage.Parent = self.ArmorPane
		ShdUiTheme.AddLeftAccent(triage, ShdUiTheme.Colors.CriticalRed, 3)
		self.ArmorTriageStrip = triage

		local trSum = Instance.new("TextLabel")
		trSum.Position = UDim2.fromOffset(12, 4)
		trSum.Size = UDim2.new(1, -16, 0, 18)
		trSum.BackgroundTransparency = 1
		trSum.FontFace = ShdUiTheme.Fonts.Heavy
		trSum.TextSize = 14
		trSum.TextXAlignment = Enum.TextXAlignment.Left
		trSum.TextColor3 = ShdUiTheme.Colors.CriticalRed
		trSum.Text = "You are hurt."
		trSum.Parent = triage
		self.ArmorTriageSummaryLbl = trSum

		local medIds: { MedicalItemId } = { "Bandage", "Splint", "FieldMedkit" }
		local medFace: { [MedicalItemId]: { string } } = {
			Bandage = { "Bandage", "Bandage", "H" },
			Splint = { "Splint", "Splint", "T" },
			FieldMedkit = { "Medkit", "Medkit", "J" },
		}
		for idx, itemId in medIds do
			local mb = Instance.new("TextButton")
			mb.Position = UDim2.new((idx - 1) / 3, if idx == 1 then 6 else 3, 0, 25)
			mb.Size = UDim2.new(1 / 3, if idx == 2 then -6 else -9, 0, 44)
			mb.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			mb.BorderSizePixel = 0
			mb.FontFace = ShdUiTheme.Fonts.Heavy
			mb.TextSize = 13
			mb.TextColor3 = ShdUiTheme.Colors.TextPrimary
			mb.Text = ""
			mb.Parent = triage
			local face = medFace[itemId]
			local medIcon = ShdIcons.Create(mb, face[1], 22, ShdUiTheme.Colors.TextPrimary, 4)
			medIcon.Position = UDim2.new(0, 22, 0.5, 0)
			local medLbl = Instance.new("TextLabel")
			medLbl.Name = "MedCountLbl"
			medLbl.Position = UDim2.fromOffset(42, 0)
			medLbl.Size = UDim2.new(1, -46, 1, 0)
			medLbl.BackgroundTransparency = 1
			medLbl.FontFace = ShdUiTheme.Fonts.Bold
			medLbl.TextSize = 15
			medLbl.TextXAlignment = Enum.TextXAlignment.Left
			medLbl.TextTruncate = Enum.TextTruncate.AtEnd
			medLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
			medLbl.Text = face[2]
			medLbl.Parent = mb
			if not isTouch then
				local cap = ShdUiTheme.CreateKeyCap(mb, face[3], 20)
				cap.AnchorPoint = Vector2.new(1, 0.5)
				cap.Position = UDim2.new(1, -10, 0.5, 0)
			end
			self.ArmorMedButtons[itemId] = mb
			self.ArmorMedFaces[itemId] = { Icon = medIcon, Label = medLbl, Name = face[2] }

			local chosenMed = itemId
			mb.Activated:Connect(function()
				if self.SurvivalRemotes then
					self.SurvivalRemotes.MedicalUse:FireServer(chosenMed)
				end
			end)
		end
	end

	-- ==================== PANE 2: FULL BACKPACK & LOOT (ACTIVE [1-4] + COMPARTMENTS) ====================
	do
		local leftColW = 0
		local leftCol = Instance.new("Frame")
		leftCol.Name = "HotbarActiveCol"
		leftCol.Visible = false
		leftCol.Size = UDim2.new(leftColW, -6, 1, 0)
		leftCol.BackgroundTransparency = 1
		leftCol.Parent = self.BackpackPane

		local leftHdr = Instance.new("TextLabel")
		leftHdr.Size = UDim2.new(1, 0, 0, 24)
		leftHdr.BackgroundTransparency = 1
		leftHdr.FontFace = ShdUiTheme.Fonts.Heavy
		leftHdr.TextSize = layoutSpec.BackpackHeaderTextSize
		leftHdr.TextXAlignment = Enum.TextXAlignment.Left
		leftHdr.TextColor3 = ShdUiTheme.Colors.SignalOrange
		leftHdr.Text = "EQUIPPED"
		leftHdr.Parent = leftCol

		local leftSub = Instance.new("TextLabel")
		leftSub.Position = UDim2.fromOffset(0, 22)
		leftSub.Size = UDim2.new(1, 0, 0, 16)
		leftSub.BackgroundTransparency = 1
		leftSub.FontFace = ShdUiTheme.Fonts.Body
		leftSub.TextSize = 13
		leftSub.TextXAlignment = Enum.TextXAlignment.Left
		leftSub.TextColor3 = ShdUiTheme.Colors.TextSecondary
		leftSub.Text = "Tap to draw. Arrows reorder."
		leftSub.Parent = leftCol

		local maxSlots = BackpackConfig.MaxHotbarSlots
		local slotRowH = layoutSpec.BackpackSlotRowHeight
		for i = 1, maxSlots do
			local row = Instance.new("Frame")
			row.Position = UDim2.fromOffset(0, 44 + (i - 1) * (slotRowH + 6))
			row.Size = UDim2.new(1, 0, 0, slotRowH)
			row.BackgroundColor3 = ShdUiTheme.Colors.Surface
			row.BackgroundTransparency = 0.08
			row.BorderSizePixel = 0
			row.Parent = leftCol
			local st = ShdUiTheme.AddStroke(row, ShdUiTheme.Colors.HairlineBright, 1.2, 0.38)

			local acc = Instance.new("Frame")
			acc.Size = UDim2.new(0, 3, 1, 0)
			acc.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			acc.BorderSizePixel = 0
			acc.Parent = row

			local selBtn = Instance.new("TextButton")
			selBtn.Size = UDim2.new(1, -42, 1, 0)
			selBtn.BackgroundTransparency = 1
			selBtn.Text = ""
			selBtn.Parent = row

			local sNum = Instance.new("TextLabel")
			sNum.Position = UDim2.fromOffset(8, 4)
			sNum.Size = UDim2.fromOffset(22, 18)
			sNum.BackgroundTransparency = 1
			sNum.FontFace = ShdUiTheme.Fonts.Heavy
			sNum.TextSize = 14
			sNum.TextXAlignment = Enum.TextXAlignment.Left
			sNum.TextColor3 = ShdUiTheme.Colors.SignalOrange
			sNum.Text = string.format("[%d]", i)
			sNum.Parent = selBtn

			local gRoot = Instance.new("Frame")
			gRoot.Position = UDim2.fromOffset(30, 4)
			gRoot.Size = UDim2.fromOffset(38, 18)
			gRoot.BackgroundTransparency = 1
			gRoot.Parent = selBtn

			local nLbl = Instance.new("TextLabel")
			nLbl.Position = UDim2.fromOffset(8, 22)
			nLbl.Size = UDim2.new(1, -12, 0, 18)
			nLbl.BackgroundTransparency = 1
			nLbl.FontFace = ShdUiTheme.Fonts.Heavy
			nLbl.TextSize = layoutSpec.BackpackSlotNameTextSize
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			nLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
			nLbl.Text = "--"
			nLbl.Parent = selBtn

			local mLbl = Instance.new("TextLabel")
			mLbl.Position = UDim2.fromOffset(8, 39)
			mLbl.Size = UDim2.new(1, -12, 0, 15)
			mLbl.BackgroundTransparency = 1
			mLbl.FontFace = ShdUiTheme.Fonts.Bold
			mLbl.TextSize = 14
			mLbl.TextXAlignment = Enum.TextXAlignment.Left
			mLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
			mLbl.Text = ""
			mLbl.Visible = layoutSpec.ShowBackpackMoveTag
			mLbl.Parent = selBtn

			local upB = Instance.new("TextButton")
			upB.AnchorPoint = Vector2.new(1, 0)
			upB.Position = UDim2.new(1, -3, 0, 3)
			upB.Size = UDim2.new(0, 36, 0.5, -4)
			upB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			upB.BorderSizePixel = 0
			upB.FontFace = ShdUiTheme.Fonts.Heavy
			upB.TextSize = 13
			upB.TextColor3 = ShdUiTheme.Colors.TextPrimary
			upB.Text = ""
			ShdIcons.Create(upB, "Up", 14, ShdUiTheme.Colors.TextPrimary, 3)
			upB.Visible = i > 1
			upB.Parent = row

			local dnB = Instance.new("TextButton")
			dnB.AnchorPoint = Vector2.new(1, 1)
			dnB.Position = UDim2.new(1, -3, 1, -3)
			dnB.Size = UDim2.new(0, 36, 0.5, -4)
			dnB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			dnB.BorderSizePixel = 0
			dnB.FontFace = ShdUiTheme.Fonts.Heavy
			dnB.TextSize = 13
			dnB.TextColor3 = ShdUiTheme.Colors.TextPrimary
			dnB.Text = ""
			ShdIcons.Create(dnB, "Down", 14, ShdUiTheme.Colors.TextPrimary, 3)
			dnB.Visible = i < maxSlots
			dnB.Parent = row

			table.insert(self.BagHotbarWidgets, {
				Row = row,
				SelectBtn = selBtn,
				Stroke = st,
				Accent = acc,
				GlyphRoot = gRoot,
				SlotNumLbl = sNum,
				NameLbl = nLbl,
				MetaLbl = mLbl,
				UpBtn = upB,
				DownBtn = dnB,
			})

			local slotIdx = i
			selBtn.Activated:Connect(function()
				local picked = self.PickedWeapon
				if picked and self.SurvivalRemotes then
					self.PickedWeapon = nil
					self.SurvivalRemotes.BackpackAction:FireServer("SwapReserveToSlot", picked, slotIdx)
					self:_refreshBackpackPane()
					return
				end
				if self.WeaponStrip then
					self.WeaponStrip:EquipSlot(slotIdx)
					task.delay(0.08, function()
						if self.IsTerminalOpen then
							self:_refreshBackpackPane()
						end
					end)
				end
			end)
			upB.Activated:Connect(function()
				if self.WeaponStrip then
					self.WeaponStrip:MoveSlot(slotIdx, -1)
				elseif self.SurvivalRemotes then
					self.SurvivalRemotes.BackpackAction:FireServer("MoveHotbarSlot", slotIdx, -1)
				end
				task.delay(0.08, function()
					if self.IsTerminalOpen then
						self:_refreshBackpackPane()
					end
				end)
			end)
			dnB.Activated:Connect(function()
				if self.WeaponStrip then
					self.WeaponStrip:MoveSlot(slotIdx, 1)
				elseif self.SurvivalRemotes then
					self.SurvivalRemotes.BackpackAction:FireServer("MoveHotbarSlot", slotIdx, 1)
				end
				task.delay(0.08, function()
					if self.IsTerminalOpen then
						self:_refreshBackpackPane()
					end
				end)
			end)
		end

		-- Compact 2x2 Reserve Ammo Pouch below the 3 active weapon slots (right-aligned counts per universal-ui-rules)
		local pouchY = 44 + maxSlots * (slotRowH + 6) + 2
		local pouchCard = Instance.new("Frame")
		pouchCard.Name = "ReserveAmmoPouchCard"
		pouchCard.Position = UDim2.fromOffset(0, pouchY)
		pouchCard.Size = UDim2.new(1, 0, 0, layoutSpec.PouchCardHeight)
		pouchCard.BackgroundColor3 = ShdUiTheme.Colors.Surface
		pouchCard.BackgroundTransparency = 0.08
		pouchCard.BorderSizePixel = 0
		pouchCard.Parent = leftCol
		ShdUiTheme.AddStroke(pouchCard, ShdUiTheme.Colors.HairlineBright, 1, 0.40)

		local pouchHdr = Instance.new("TextLabel")
		pouchHdr.Position = UDim2.fromOffset(8, 3)
		pouchHdr.Size = UDim2.new(1, -16, 0, 15)
		pouchHdr.BackgroundTransparency = 1
		pouchHdr.FontFace = ShdUiTheme.Fonts.Heavy
		pouchHdr.TextSize = 14
		pouchHdr.TextXAlignment = Enum.TextXAlignment.Left
		pouchHdr.TextColor3 = ShdUiTheme.Colors.SignalOrange
		pouchHdr.Text = "RESERVE AMMO POUCH"
		pouchHdr.Parent = pouchCard

		local shortAmmoLabels: { [string]: string } = {
			Light = "LIGHT",
			Shell = "12GA",
			Heavy = ".308",
			AntiMateriel = ".50",
		}
		for aIdx, ammoType in BackpackConfig.AmmoTypesOrder do
			local col = (aIdx - 1) % 2
			local rIdx = math.floor((aIdx - 1) / 2)
			local cellY = 20 + rIdx * layoutSpec.PouchCellStepY
			local cell = Instance.new("Frame")
			cell.Position = UDim2.new(col * 0.5, if col == 0 then 8 else 4, 0, cellY)
			cell.Size = UDim2.new(0.5, -10, 0, 18)
			cell.BackgroundTransparency = 1
			cell.Parent = pouchCard

			local kL = Instance.new("TextLabel")
			kL.Size = UDim2.new(0.48, 0, 1, 0)
			kL.BackgroundTransparency = 1
			kL.FontFace = ShdUiTheme.Fonts.Bold
			kL.TextSize = 14
			kL.TextXAlignment = Enum.TextXAlignment.Left
			kL.TextColor3 = ShdUiTheme.Colors.TextSecondary
			kL.Text = shortAmmoLabels[ammoType] or ammoType
			kL.Parent = cell

			local vL = Instance.new("TextLabel")
			vL.Position = UDim2.new(0.48, 0, 0, 0)
			vL.Size = UDim2.new(0.52, 0, 1, 0)
			vL.BackgroundTransparency = 1
			vL.FontFace = ShdUiTheme.Fonts.Heavy
			vL.TextSize = 13
			vL.TextXAlignment = Enum.TextXAlignment.Right
			vL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			vL.Text = string.format("00/%02d", BackpackConfig.GetAmmoCap(ammoType))
			vL.Parent = cell
			self.BagAmmoValueLbls[ammoType] = vL
		end

		local rightCol = Instance.new("Frame")
		rightCol.Name = "BackpackCompartmentCol"
		rightCol.Position = UDim2.new(leftColW, 6, 0, 0)
		rightCol.Size = UDim2.new(1 - leftColW, -6, 1, 0)
		rightCol.BackgroundTransparency = 1
		rightCol.Parent = self.BackpackPane

		local bagTabBar = Instance.new("Frame")
		bagTabBar.Name = "InventoryBagTabBar"
		bagTabBar.Size = UDim2.new(1, 0, 0, 44)
		bagTabBar.BackgroundTransparency = 1
		bagTabBar.Parent = rightCol

		local bagTabs: { { Id: BagCompartmentId, Label: string } } = {
			{ Id = "Items", Label = layoutSpec.BackpackItemsTabLabel },
			{ Id = "Weapons", Label = layoutSpec.BackpackWeaponsTabLabel },
			{ Id = "Loot", Label = "LOCKER" },
		}
		for idx, bt in bagTabs do
			local b = Instance.new("TextButton")
			b.Name = "BagTab_" .. bt.Id
			b.Position = UDim2.new((idx - 1) / 3, if idx == 1 then 0 else 4, 0, 0)
			b.Size = UDim2.new(1 / 3, -4, 1, 0)
			b.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			b.BorderSizePixel = 0
			b.FontFace = ShdUiTheme.Fonts.Heavy
			b.TextSize = layoutSpec.BackpackTabTextSize
			b.TextColor3 = ShdUiTheme.Colors.TextPrimary
			b.Text = bt.Label
			b.AutoButtonColor = false
			b.Parent = bagTabBar
			local st = ShdUiTheme.AddStroke(b, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
			local line = Instance.new("Frame")
			line.Name = "SelectedLine"
			line.AnchorPoint = Vector2.new(0, 1)
			line.Position = UDim2.fromScale(0, 1)
			line.Size = UDim2.new(1, 0, 0, 3)
			line.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			line.BorderSizePixel = 0
			line.Active = false
			line.Parent = b
			self.BagTabButtons[bt.Id] = { Btn = b, Stroke = st, Line = line }

			local chosenSub = bt.Id
			b.Activated:Connect(function()
				self.SelectedBagTab = chosenSub
				localPlayer:SetAttribute("SelectedInventoryBagTab", chosenSub)
				self:_refreshBackpackPane()
				ShdUiMotion.Blink(self.BagContentScroll)
			end)
		end

		local zoneHint = Instance.new("TextLabel")
		zoneHint.Position = UDim2.fromOffset(0, 48)
		zoneHint.Size = UDim2.new(1, 0, 0, 18)
		zoneHint.BackgroundTransparency = 1
		zoneHint.FontFace = ShdUiTheme.Fonts.Body
		zoneHint.TextSize = 14
		zoneHint.TextXAlignment = Enum.TextXAlignment.Left
		zoneHint.TextColor3 = ShdUiTheme.Colors.TextSecondary
		zoneHint.Text = ""
		zoneHint.Parent = rightCol
		self.BagZoneHintLbl = zoneHint

		local bagScroll = Instance.new("ScrollingFrame")
		bagScroll.Position = UDim2.fromOffset(0, 72)
		bagScroll.Size = UDim2.new(1, 0, 1, -72)
		bagScroll.BackgroundTransparency = 1
		bagScroll.BorderSizePixel = 0
		bagScroll.CanvasSize = UDim2.fromOffset(0, 0)
		bagScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		bagScroll.ScrollBarThickness = 4
		bagScroll.Parent = rightCol
		self.BagContentScroll = bagScroll

		local bagList = Instance.new("UIListLayout")
		bagList.FillDirection = Enum.FillDirection.Vertical
		bagList.Padding = UDim.new(0, 8)
		bagList.SortOrder = Enum.SortOrder.LayoutOrder
		bagList.Parent = bagScroll
	end

	-- ==================== PANE 3: AGENT STATS (+/- ALLOCATION) ====================
	do
		local topCard = Instance.new("Frame")
		topCard.Name = "AgentLevelCard"
		topCard.Size = UDim2.new(1, 0, 0, 74)
		topCard.BackgroundColor3 = ShdUiTheme.Colors.Surface
		topCard.BackgroundTransparency = 0.08
		topCard.BorderSizePixel = 0
		topCard.Parent = self.StatsPane
		ShdUiTheme.AddStroke(topCard, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

		local lvLbl = Instance.new("TextLabel")
		lvLbl.Position = UDim2.fromOffset(10, 6)
		lvLbl.Size = UDim2.fromOffset(160, 22)
		lvLbl.BackgroundTransparency = 1
		lvLbl.FontFace = ShdUiTheme.Fonts.Heavy
		lvLbl.TextSize = 17
		lvLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		lvLbl.Text = "AGENT LV 01"
		lvLbl.Parent = topCard
		self.StatsLevelLbl = lvLbl

		local spBadge = Instance.new("TextLabel")
		spBadge.AnchorPoint = Vector2.new(1, 0)
		spBadge.Position = UDim2.new(1, -10, 0, 6)
		spBadge.Size = UDim2.fromOffset(180, 22)
		spBadge.BackgroundTransparency = 1
		spBadge.FontFace = ShdUiTheme.Fonts.Heavy
		spBadge.TextSize = 16
		spBadge.TextXAlignment = Enum.TextXAlignment.Right
		spBadge.TextColor3 = ShdUiTheme.Colors.SignalOrange
		spBadge.Text = "3 SP AVAILABLE"
		spBadge.Parent = topCard
		self.StatsSpBadgeLbl = spBadge

		local xpBg = Instance.new("Frame")
		xpBg.Position = UDim2.fromOffset(10, 34)
		xpBg.Size = UDim2.new(1, -20, 0, 8)
		xpBg.BackgroundColor3 = Color3.fromRGB(31, 32, 34)
		xpBg.BorderSizePixel = 0
		xpBg.Parent = topCard

		local xpFill = Instance.new("Frame")
		xpFill.Size = UDim2.fromScale(0.2, 1)
		xpFill.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		xpFill.BorderSizePixel = 0
		xpFill.Parent = xpBg
		self.StatsXpFill = xpFill

		local xpLbl = Instance.new("TextLabel")
		xpLbl.Position = UDim2.fromOffset(10, 46)
		xpLbl.Size = UDim2.new(0.45, -10, 0, 20)
		xpLbl.BackgroundTransparency = 1
		xpLbl.FontFace = ShdUiTheme.Fonts.Bold
		xpLbl.TextSize = 13
		xpLbl.TextXAlignment = Enum.TextXAlignment.Left
		xpLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		xpLbl.Text = "0 / 120 XP"
		xpLbl.Parent = topCard
		self.StatsXpLbl = xpLbl

		local ruleLbl = Instance.new("TextLabel")
		ruleLbl.AnchorPoint = Vector2.new(1, 0)
		ruleLbl.Position = UDim2.new(1, -10, 0, 46)
		ruleLbl.Size = UDim2.new(0.55, -10, 0, 20)
		ruleLbl.BackgroundTransparency = 1
		ruleLbl.FontFace = ShdUiTheme.Fonts.Bold
		ruleLbl.TextSize = 13
		ruleLbl.TextXAlignment = Enum.TextXAlignment.Right
		ruleLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
		ruleLbl.Text = "+ Anywhere | -/Reset in Shelter"
		ruleLbl.Parent = topCard
		self.StatsZoneRuleLbl = ruleLbl

		local rowsScroll = Instance.new("ScrollingFrame")
		rowsScroll.Name = "StatRowsList"
		rowsScroll.Position = UDim2.fromOffset(0, 82)
		-- Phones are too short for fixed cards under the list, so the bonuses and reset scroll with it
		rowsScroll.Size = UDim2.new(1, 0, 1, if self.IsTouch then -82 else -242)
		rowsScroll.BackgroundTransparency = 1
		rowsScroll.BorderSizePixel = 0
		rowsScroll.CanvasSize = UDim2.fromOffset(0, 0)
		rowsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		rowsScroll.ScrollBarThickness = 4
		rowsScroll.Parent = self.StatsPane

		local rowsList = Instance.new("UIListLayout")
		rowsList.FillDirection = Enum.FillDirection.Vertical
		rowsList.Padding = UDim.new(0, 6)
		rowsList.SortOrder = Enum.SortOrder.LayoutOrder
		rowsList.Parent = rowsScroll

		local rowH = math.max(58, layoutSpec.BackpackEquipRowHeight)
		for idx, statId in MasteryConfig.StatOrder do
			local def = MasteryConfig.StatDefinitions[statId]
			local r = Instance.new("Frame")
			r.Size = UDim2.new(1, 0, 0, rowH)
			r.BackgroundColor3 = ShdUiTheme.Colors.Surface
			r.BackgroundTransparency = 0.08
			r.BorderSizePixel = 0
			r.LayoutOrder = idx * 10
			r.Parent = rowsScroll
			local rowSt = ShdUiTheme.AddStroke(r, ShdUiTheme.Colors.HairlineBright, 1, 0.42)

			local selectOverlay = Instance.new("TextButton")
			selectOverlay.Size = UDim2.new(1, -110, 1, 0)
			selectOverlay.BackgroundTransparency = 1
			selectOverlay.Text = ""
			selectOverlay.AutoButtonColor = false
			selectOverlay.ZIndex = 2
			selectOverlay.Parent = r

			local codeL = Instance.new("TextLabel")
			codeL.Position = UDim2.fromOffset(10, 5)
			codeL.Size = UDim2.fromOffset(42, 18)
			codeL.BackgroundTransparency = 1
			codeL.FontFace = ShdUiTheme.Fonts.Heavy
			codeL.TextSize = 15
			codeL.TextXAlignment = Enum.TextXAlignment.Left
			codeL.TextColor3 = ShdUiTheme.Colors.SignalOrange
			codeL.Text = def.ShortCode
			codeL.Visible = false
			codeL.Parent = r

			local nameL = Instance.new("TextLabel")
			nameL.Position = UDim2.fromOffset(10, 4)
			nameL.Size = UDim2.new(1, -210, 0, 18)
			nameL.BackgroundTransparency = 1
			nameL.FontFace = ShdUiTheme.Fonts.Heavy
			nameL.TextSize = 16
			nameL.TextXAlignment = Enum.TextXAlignment.Left
			nameL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			nameL.Text = string.upper(def.DisplayName)
			nameL.Parent = r

			local softTag = Instance.new("TextLabel")
			softTag.AnchorPoint = Vector2.new(1, 0)
			softTag.Position = UDim2.new(1, -108, 0, 5)
			softTag.Size = UDim2.fromOffset(64, 16)
			softTag.BackgroundTransparency = 1
			softTag.FontFace = ShdUiTheme.Fonts.Mono
			softTag.TextSize = 13
			softTag.TextXAlignment = Enum.TextXAlignment.Right
			softTag.TextColor3 = ShdUiTheme.Colors.AmberWarning
			softTag.Text = ""
			softTag.Parent = r

			local sumL = Instance.new("TextLabel")
			sumL.Position = UDim2.fromOffset(10, 24)
			sumL.Size = UDim2.new(1, -122, 0, 16)
			sumL.BackgroundTransparency = 1
			sumL.FontFace = ShdUiTheme.Fonts.Body
			sumL.TextSize = 15
			sumL.TextXAlignment = Enum.TextXAlignment.Left
			sumL.TextTruncate = Enum.TextTruncate.AtEnd
			sumL.TextColor3 = ShdUiTheme.Colors.TextSecondary
			sumL.Text = def.PerPointSummary
			sumL.Parent = r

			-- 20-point progress bar with Breakpoint ticks (5/10/15/20) and Soft Cap (12)
			local barBg = Instance.new("Frame")
			barBg.Position = UDim2.fromOffset(10, rowH - 12)
			barBg.Size = UDim2.new(1, -124, 0, 6)
			barBg.BackgroundColor3 = Color3.fromRGB(29, 30, 32)
			barBg.BorderSizePixel = 0
			barBg.Parent = r

			local barFill = Instance.new("Frame")
			barFill.Size = UDim2.fromScale(0, 1)
			barFill.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			barFill.BorderSizePixel = 0
			barFill.Parent = barBg

			for _, bpVal in MasteryConfig.BreakpointThresholds do
				if bpVal < MasteryConfig.MaxPointsPerStat then
					local tick = Instance.new("Frame")
					tick.AnchorPoint = Vector2.new(0.5, 0)
					tick.Position = UDim2.fromScale(bpVal / MasteryConfig.MaxPointsPerStat, 0)
					tick.Size = UDim2.new(0, 2, 1, 0)
					tick.BackgroundColor3 = Color3.fromRGB(18, 19, 21)
					tick.BorderSizePixel = 0
					tick.ZIndex = 3
					tick.Parent = barBg
				end
			end
			local scTick = Instance.new("Frame")
			scTick.AnchorPoint = Vector2.new(0.5, 0.5)
			scTick.Position = UDim2.fromScale(MasteryConfig.SoftCapThreshold / MasteryConfig.MaxPointsPerStat, 0.5)
			scTick.Size = UDim2.new(0, 2, 1, 4)
			scTick.BackgroundColor3 = ShdUiTheme.Colors.AmberWarning
			scTick.BorderSizePixel = 0
			scTick.ZIndex = 4
			scTick.Parent = barBg

			local bonL = Instance.new("TextLabel")
			bonL.Visible = false
			bonL.Parent = r

			-- Hidden legacy MinusBtn kept for strict struct compatibility (respec is 150G Reset All)
			local minusB = Instance.new("TextButton")
			minusB.Visible = false
			minusB.Parent = r
			local minSt = ShdUiTheme.AddStroke(minusB, ShdUiTheme.Colors.Hairline, 1, 0.8)

			local valL = Instance.new("TextLabel")
			valL.AnchorPoint = Vector2.new(1, 0.5)
			valL.Position = UDim2.new(1, -56, 0.5, 0)
			valL.Size = UDim2.fromOffset(52, 44)
			valL.BackgroundTransparency = 1
			valL.FontFace = ShdUiTheme.Fonts.Heavy
			valL.TextSize = 15
			valL.TextXAlignment = Enum.TextXAlignment.Right
			valL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			valL.Text = "0/20"
			valL.Parent = r

			local plusB = Instance.new("TextButton")
			plusB.AnchorPoint = Vector2.new(1, 0.5)
			plusB.Position = UDim2.new(1, -6, 0.5, 0)
			plusB.Size = UDim2.fromOffset(44, 44)
			plusB.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			plusB.BorderSizePixel = 0
			plusB.FontFace = ShdUiTheme.Fonts.Heavy
			plusB.TextSize = 18
			plusB.TextColor3 = ShdUiTheme.Colors.OrangeInk
			plusB.Text = ""
			plusB.AutoButtonColor = false
			plusB.ZIndex = 3
			plusB.Parent = r
			local plusSt = ShdUiTheme.AddStroke(plusB, ShdUiTheme.Colors.OrangeGlow, 1, 1)
			local plusIcon = ShdIcons.Create(plusB, "Plus", 20, ShdUiTheme.Colors.OrangeInk, 4)

			self.StatRowWidgets[statId] = {
				Row = r,
				RowStroke = rowSt,
				CodeLbl = codeL,
				NameLbl = nameL,
				SummaryLbl = sumL,
				BonusLbl = bonL,
				ValueLbl = valL,
				ProgressFill = barFill,
				SoftCapTag = softTag,
				MinusBtn = minusB,
				MinusStroke = minSt,
				PlusBtn = plusB,
				PlusStroke = plusSt,
				PlusIcon = plusIcon,
			}

			local chosenStat = statId
			selectOverlay.Activated:Connect(function()
				self.SelectedStatId = chosenStat
				self:_refreshStatsPane()
			end)
			plusB.Activated:Connect(function()
				self.SelectedStatId = chosenStat
				if self.SurvivalRemotes then
					self.SurvivalRemotes.StatAdjustRequest:FireServer("Add", chosenStat)
				end
			end)
		end

		-- Breakpoint Inspector Card (5 / 10 / 15 / 20) for the selected stat
		local bpCard = Instance.new("Frame")
		bpCard.Name = "StatBreakpointCard"
		bpCard.AnchorPoint = Vector2.new(0, 1)
		bpCard.Position = UDim2.new(0, 0, 1, -52)
		bpCard.Size = UDim2.new(1, if self.IsTouch then -8 else 0, 0, if self.IsTouch then 0 else 102)
		bpCard.BackgroundColor3 = ShdUiTheme.Colors.Surface
		bpCard.BackgroundTransparency = 0.06
		bpCard.BorderSizePixel = 0
		bpCard.Parent = if self.IsTouch then rowsScroll else self.StatsPane
		ShdUiTheme.AddStroke(bpCard, ShdUiTheme.Colors.HairlineBright, 1, 0.8)

		local bpTitle = Instance.new("TextLabel")
		bpTitle.Position = UDim2.fromOffset(10, 5)
		bpTitle.Size = UDim2.new(1, -20, 0, 16)
		bpTitle.BackgroundTransparency = 1
		bpTitle.FontFace = ShdUiTheme.Fonts.Heavy
		bpTitle.TextSize = 13
		bpTitle.TextXAlignment = Enum.TextXAlignment.Left
		bpTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
		bpTitle.Text = "VIT BREAKPOINTS (SOFT CAP 12)"
		bpTitle.Parent = bpCard
		self.StatsBpTitleLbl = bpTitle
		if self.IsTouch then
			bpCard.AutomaticSize = Enum.AutomaticSize.Y
			local bpList = Instance.new("UIListLayout")
			bpList.Padding = UDim.new(0, 4)
			bpList.SortOrder = Enum.SortOrder.LayoutOrder
			bpList.Parent = bpCard
			local bpPad = Instance.new("UIPadding")
			bpPad.PaddingLeft = UDim.new(0, 10)
			bpPad.PaddingTop = UDim.new(0, 6)
			bpPad.PaddingBottom = UDim.new(0, 8)
			bpPad.Parent = bpCard
		end

		self.StatsBpLines = {}
		for bpIdx = 1, 4 do
			local line = Instance.new("TextLabel")
			line.Position = UDim2.fromOffset(10, 22 + (bpIdx - 1) * 19)
			line.Size = UDim2.new(1, -20, 0, 18)
			line.LayoutOrder = bpIdx
			if self.IsTouch then
				line.TextWrapped = true
				line.AutomaticSize = Enum.AutomaticSize.Y
			end
			line.BackgroundTransparency = 1
			line.FontFace = ShdUiTheme.Fonts.Bold
			line.TextSize = 14
			line.TextXAlignment = Enum.TextXAlignment.Left
			line.TextTruncate = Enum.TextTruncate.AtEnd
			line.TextColor3 = ShdUiTheme.Colors.TextSecondary
			line.Text = ""
			line.Parent = bpCard
			self.StatsBpLines[bpIdx] = line
		end

		local resetBtn = Instance.new("TextButton")
		resetBtn.Name = "StatsResetBtn"
		resetBtn.AnchorPoint = Vector2.new(0, 1)
		resetBtn.Position = UDim2.fromScale(0, 1)
		resetBtn.Size = UDim2.new(1, if self.IsTouch then -8 else 0, 0, 44)
		resetBtn.LayoutOrder = 1000
		resetBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
		resetBtn.BorderSizePixel = 0
		resetBtn.FontFace = ShdUiTheme.Fonts.Heavy
		resetBtn.TextSize = 14
		resetBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
		resetBtn.Text = string.format("RESET ALL STATS (%d GOLD, SAFE SHELTER)", MasteryConfig.RespecGoldCost)
		resetBtn.AutoButtonColor = false
		resetBtn.Parent = if self.IsTouch then rowsScroll else self.StatsPane
		self.StatsResetStroke = ShdUiTheme.AddStroke(resetBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.38)
		self.StatsResetBtn = resetBtn

		resetBtn.Activated:Connect(function()
			if self.SurvivalRemotes then
				self.SurvivalRemotes.StatAdjustRequest:FireServer("Reset")
			end
		end)
	end

	-- ==================== PANE 4: 15-NODE 3-TIER CONNECTED MASTERY TREE ====================
	do
		local topStrip = Instance.new("Frame")
		topStrip.Size = UDim2.new(1, 0, 0, 28)
		topStrip.BackgroundTransparency = 1
		topStrip.Parent = self.MasteryPane

		local eqLbl = Instance.new("TextLabel")
		eqLbl.Size = UDim2.new(0.62, 0, 1, 0)
		eqLbl.BackgroundTransparency = 1
		eqLbl.FontFace = ShdUiTheme.Fonts.Heavy
		eqLbl.TextSize = layoutSpec.BackpackEquipTextSize
		eqLbl.TextXAlignment = Enum.TextXAlignment.Left
		eqLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		eqLbl.Text = "MASTERY SKILL TREE - ACTIVE PERKS 0/2"
		eqLbl.Parent = topStrip
		self.MasteryEquippedSummaryLbl = eqLbl

		local shLbl = Instance.new("TextLabel")
		shLbl.AnchorPoint = Vector2.new(1, 0)
		shLbl.Position = UDim2.new(1, 0, 0, 0)
		shLbl.Size = UDim2.new(0.38, 0, 1, 0)
		shLbl.BackgroundTransparency = 1
		shLbl.FontFace = ShdUiTheme.Fonts.Bold
		shLbl.TextSize = 13
		shLbl.TextXAlignment = Enum.TextXAlignment.Right
		shLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
		shLbl.Text = "SAFE SHELTER: EQUIP READY"
		shLbl.Parent = topStrip
		self.MasteryShelterRuleLbl = shLbl

		if isTouch then
			-- Mobile spacious Single-Discipline Tree view: 5 Discipline tabs + 3 large connected node cards
			local discBar = Instance.new("Frame")
			discBar.Position = UDim2.fromOffset(0, 32)
			discBar.Size = UDim2.new(1, 0, 0, 44)
			discBar.BackgroundTransparency = 1
			discBar.Parent = self.MasteryPane

			for idx, track in MasteryConfig.TrackList do
				local b = Instance.new("TextButton")
				b.Position = UDim2.new((idx - 1) * 0.2, if idx == 1 then 0 else 3, 0, 0)
				b.Size = UDim2.new(0.2, -3, 1, 0)
				b.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
				b.BorderSizePixel = 0
				b.FontFace = ShdUiTheme.Fonts.Heavy
				b.TextSize = 13
				b.TextColor3 = ShdUiTheme.Colors.TextPrimary
				b.Text = string.upper(track)
				b.AutoButtonColor = false
				b.Parent = discBar
				local st = ShdUiTheme.AddStroke(b, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
				self.MasteryMobileTrackBtns[track] = { Btn = b, Stroke = st }

				local chosenTrack = track
				b.Activated:Connect(function()
					self.SelectedMobileTrack = chosenTrack
					self:_refreshMasteryPane()
				end)
			end

			local mobScroll = Instance.new("ScrollingFrame")
			mobScroll.Position = UDim2.fromOffset(0, 82)
			mobScroll.Size = UDim2.new(1, 0, 1, -82)
			mobScroll.BackgroundTransparency = 1
			mobScroll.BorderSizePixel = 0
			mobScroll.CanvasSize = UDim2.fromOffset(0, 0)
			mobScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
			mobScroll.ScrollBarThickness = 4
			mobScroll.Parent = self.MasteryPane
			self.MasteryMobileScroll = mobScroll

			local mobList = Instance.new("UIListLayout")
			mobList.FillDirection = Enum.FillDirection.Vertical
			mobList.Padding = UDim.new(0, 10)
			mobList.SortOrder = Enum.SortOrder.LayoutOrder
			mobList.Parent = mobScroll
		else
			-- PC 5-Column x 3-Tier Connected Visual Circuit Tree (Left) + Node Inspector Sidebar (Right)
			local treeGrid = Instance.new("Frame")
			treeGrid.Position = UDim2.fromOffset(0, 34)
			treeGrid.Size = UDim2.new(1, -244, 1, -38)
			treeGrid.BackgroundTransparency = 1
			treeGrid.Parent = self.MasteryPane

			for colIdx, track in MasteryConfig.TrackList do
				local col = Instance.new("Frame")
				col.Position = UDim2.new((colIdx - 1) * 0.2, if colIdx == 1 then 0 else 4, 0, 0)
				col.Size = UDim2.new(0.2, -4, 1, 0)
				col.BackgroundTransparency = 1
				col.Parent = treeGrid

				local tHead = Instance.new("Frame")
				tHead.Size = UDim2.new(1, 0, 0, 42)
				tHead.BackgroundColor3 = ShdUiTheme.Colors.Surface
				tHead.BackgroundTransparency = 0.10
				tHead.BorderSizePixel = 0
				tHead.Parent = col
				ShdUiTheme.AddStroke(tHead, ShdUiTheme.Colors.HairlineBright, 1, 0.42)

				local tName = Instance.new("TextLabel")
				tName.Position = UDim2.fromOffset(6, 3)
				tName.Size = UDim2.new(1, -12, 0, 16)
				tName.BackgroundTransparency = 1
				tName.FontFace = ShdUiTheme.Fonts.Heavy
				tName.TextSize = 14
				tName.TextXAlignment = Enum.TextXAlignment.Left
				tName.TextColor3 = ShdUiTheme.Colors.SignalOrange
				tName.Text = string.upper(track)
				tName.Parent = tHead

				local tLv = Instance.new("TextLabel")
				tLv.Position = UDim2.fromOffset(6, 18)
				tLv.Size = UDim2.new(1, -12, 0, 14)
				tLv.BackgroundTransparency = 1
				tLv.FontFace = ShdUiTheme.Fonts.Bold
				tLv.TextSize = 14
				tLv.TextXAlignment = Enum.TextXAlignment.Left
				tLv.TextColor3 = ShdUiTheme.Colors.TextSecondary
				tLv.Text = "LV 01 | 0/100"
				tLv.Parent = tHead
				self.MasteryTrackLevels[track] = tLv

				local xpTrackBg = Instance.new("Frame")
				xpTrackBg.Position = UDim2.fromOffset(6, 34)
				xpTrackBg.Size = UDim2.new(1, -12, 0, 4)
				xpTrackBg.BackgroundColor3 = Color3.fromRGB(31, 32, 34)
				xpTrackBg.BorderSizePixel = 0
				xpTrackBg.Parent = tHead

				local xpTrackFill = Instance.new("Frame")
				xpTrackFill.Size = UDim2.fromScale(0.1, 1)
				xpTrackFill.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
				xpTrackFill.BorderSizePixel = 0
				xpTrackFill.Parent = xpTrackBg
				self.MasteryTrackBars[track] = xpTrackFill

				local branchIds = (MasteryConfig.TreeByTrack :: { [MasteryTrack]: { string } })[track]
				local nodeCount = math.max(1, #branchIds)
				local stepY = if nodeCount > 3 then (0.85 / nodeCount) else 0.29
				local nodeH = if nodeCount > 3 then (stepY - 0.04) else 0.23
				local lineGap = if nodeCount > 3 then 0.04 else 0.06
				for tierIdx, perkId in branchIds do
					local def = (MasteryConfig.Perks :: { [string]: MasteryConfig.PerkDefinition })[perkId]
					local connLine: Frame? = nil
					local yScaleStart = 0.14 + (tierIdx - 1) * stepY
					if tierIdx > 1 then
						local line = Instance.new("Frame")
						line.AnchorPoint = Vector2.new(0.5, 0)
						line.Position = UDim2.new(0.5, 0, yScaleStart - lineGap, 0)
						line.Size = UDim2.new(0, 3, lineGap, 0)
						line.BackgroundColor3 = ShdUiTheme.Colors.HairlineBright
						line.BorderSizePixel = 0
						line.Parent = col
						connLine = line
					end

					local nBtn = Instance.new("TextButton")
					nBtn.Name = "Node_" .. perkId
					nBtn.Position = UDim2.fromScale(0, yScaleStart)
					nBtn.Size = UDim2.fromScale(1, nodeH)
					nBtn.BackgroundColor3 = ShdUiTheme.Colors.Surface
					nBtn.BackgroundTransparency = 0.08
					nBtn.BorderSizePixel = 0
					nBtn.Text = ""
					nBtn.AutoButtonColor = false
					nBtn.Parent = col
					local st = ShdUiTheme.AddStroke(nBtn, ShdUiTheme.Colors.HairlineBright, 1.2, 0.35)

					local acc = Instance.new("Frame")
					acc.Size = UDim2.new(1, 0, 0, 3)
					acc.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
					acc.BorderSizePixel = 0
					acc.Parent = nBtn

					local tierLbl = Instance.new("TextLabel")
					tierLbl.Position = UDim2.fromOffset(6, 5)
					tierLbl.Size = UDim2.new(1, -12, 0, 14)
					tierLbl.BackgroundTransparency = 1
					tierLbl.FontFace = ShdUiTheme.Fonts.Bold
					tierLbl.TextSize = 14
					tierLbl.TextXAlignment = Enum.TextXAlignment.Left
					tierLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
					tierLbl.Text = string.format("%s - LV %d", def.NodeCode, def.UnlockLevel)
					tierLbl.Parent = nBtn

					local nmLbl = Instance.new("TextLabel")
					nmLbl.Position = UDim2.fromOffset(6, 20)
					nmLbl.Size = UDim2.new(1, -12, 0, 32)
					nmLbl.BackgroundTransparency = 1
					nmLbl.FontFace = ShdUiTheme.Fonts.Heavy
					nmLbl.TextSize = 14
					nmLbl.TextWrapped = true
					nmLbl.TextXAlignment = Enum.TextXAlignment.Left
					nmLbl.TextYAlignment = Enum.TextYAlignment.Top
					nmLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
					nmLbl.Text = def.DisplayName
					nmLbl.Parent = nBtn

					local stLbl = Instance.new("TextLabel")
					stLbl.AnchorPoint = Vector2.new(0, 1)
					stLbl.Position = UDim2.new(0, 6, 1, -4)
					stLbl.Size = UDim2.new(1, -12, 0, 14)
					stLbl.BackgroundTransparency = 1
					stLbl.FontFace = ShdUiTheme.Fonts.Heavy
					stLbl.TextSize = 14
					stLbl.TextXAlignment = Enum.TextXAlignment.Left
					stLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
					stLbl.Text = "READY"
					stLbl.Parent = nBtn

					self.TreeNodes[perkId] = {
						PerkId = perkId,
						Btn = nBtn,
						Stroke = st,
						Accent = acc,
						TierLbl = tierLbl,
						NameLbl = nmLbl,
						StateLbl = stLbl,
						DescLbl = nil,
						ConnLineAbove = connLine,
					}

					local chosenPerk = perkId
					nBtn.Activated:Connect(function()
						if self.SelectedPerkId == chosenPerk then
							self:_togglePerkEquip(chosenPerk)
						else
							self.SelectedPerkId = chosenPerk
							self:_refreshMasteryPane()
						end
					end)
				end
			end

			-- Right-Side Node Inspector + Equip Perk + Close
			local insp = Instance.new("Frame")
			insp.Name = "MasteryRightInspector"
			insp.AnchorPoint = Vector2.new(1, 0)
			insp.Position = UDim2.new(1, 0, 0, 34)
			insp.Size = UDim2.new(0, 232, 1, -38)
			insp.BackgroundColor3 = Color3.fromRGB(15, 16, 18)
			insp.BackgroundTransparency = 0.04
			insp.BorderSizePixel = 0
			insp.Parent = self.MasteryPane
			ShdUiTheme.AddStroke(insp, ShdUiTheme.Colors.SignalOrange, 1.2, 0.25)

			local iTitle = Instance.new("TextLabel")
			iTitle.Position = UDim2.fromOffset(12, 12)
			iTitle.Size = UDim2.new(1, -24, 0, 24)
			iTitle.BackgroundTransparency = 1
			iTitle.FontFace = ShdUiTheme.Fonts.Heavy
			iTitle.TextSize = 16
			iTitle.TextWrapped = true
			iTitle.TextXAlignment = Enum.TextXAlignment.Left
			iTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
			iTitle.Text = "Armor Shatter"
			iTitle.Parent = insp
			self.InspectorTitleLbl = iTitle

			local iMeta = Instance.new("TextLabel")
			iMeta.Position = UDim2.fromOffset(12, 40)
			iMeta.Size = UDim2.new(1, -24, 0, 18)
			iMeta.BackgroundTransparency = 1
			iMeta.FontFace = ShdUiTheme.Fonts.Bold
			iMeta.TextSize = 13
			iMeta.TextXAlignment = Enum.TextXAlignment.Left
			iMeta.TextColor3 = ShdUiTheme.Colors.SignalOrange
			iMeta.Text = "BREAKER - TIER I (LV 1)"
			iMeta.Parent = insp
			self.InspectorMetaLbl = iMeta

			local iDesc = Instance.new("TextLabel")
			iDesc.Position = UDim2.fromOffset(12, 66)
			iDesc.Size = UDim2.new(1, -24, 1, -182)
			iDesc.BackgroundTransparency = 1
			iDesc.FontFace = ShdUiTheme.Fonts.Body
			iDesc.TextSize = 14
			iDesc.TextWrapped = true
			iDesc.TextXAlignment = Enum.TextXAlignment.Left
			iDesc.TextYAlignment = Enum.TextYAlignment.Top
			iDesc.TextColor3 = ShdUiTheme.Colors.TextPrimary
			iDesc.Text = ""
			iDesc.Parent = insp
			self.InspectorDescLbl = iDesc

			local actBtn = Instance.new("TextButton")
			actBtn.AnchorPoint = Vector2.new(0.5, 1)
			actBtn.Position = UDim2.new(0.5, 0, 1, -60)
			actBtn.Size = UDim2.new(1, -24, 0, 44)
			actBtn.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			actBtn.BorderSizePixel = 0
			actBtn.FontFace = ShdUiTheme.Fonts.Heavy
			actBtn.TextSize = 14
			actBtn.TextColor3 = ShdUiTheme.Colors.OrangeInk
			actBtn.Text = "EQUIP PERK"
			actBtn.AutoButtonColor = false
			actBtn.Parent = insp
			self.InspectorActionStroke = ShdUiTheme.AddStroke(actBtn, ShdUiTheme.Colors.OrangeGlow, 1, 0.15)
			self.InspectorActionBtn = actBtn
			actBtn.Activated:Connect(function()
				self:_togglePerkEquip(self.SelectedPerkId)
			end)

			local exitBtn = Instance.new("TextButton")
			exitBtn.AnchorPoint = Vector2.new(0.5, 1)
			exitBtn.Position = UDim2.new(0.5, 0, 1, -10)
			exitBtn.Size = UDim2.new(1, -24, 0, 44)
			exitBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			exitBtn.BorderSizePixel = 0
			exitBtn.FontFace = ShdUiTheme.Fonts.Bold
			exitBtn.TextSize = 14
			exitBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
			exitBtn.Text = "CLOSE [TAB]"
			exitBtn.Parent = insp
			ShdUiTheme.AddStroke(exitBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.38)
			exitBtn.Activated:Connect(function()
				self:Close()
			end)
		end
	end

	-- ==================== PANE 5: CO-OP SQUAD (MAX 4 // 100% ANTI-FRIENDLY-FIRE) ====================
	do
		local topCard = Instance.new("Frame")
		topCard.Name = "SquadHeaderCard"
		topCard.Size = UDim2.new(1, 0, 0, 54)
		topCard.BackgroundColor3 = ShdUiTheme.Colors.Surface
		topCard.BackgroundTransparency = 0.08
		topCard.BorderSizePixel = 0
		topCard.Parent = self.SquadPane
		ShdUiTheme.AddLeftAccent(topCard, ShdUiTheme.Colors.HairlineBright, 3)

		local sqTitle = Instance.new("TextLabel")
		sqTitle.Position = UDim2.fromOffset(12, 5)
		sqTitle.Size = UDim2.new(1, -148, 0, 22)
		sqTitle.BackgroundTransparency = 1
		sqTitle.FontFace = ShdUiTheme.Fonts.Heavy
		sqTitle.TextSize = layoutSpec.SquadTitleTextSize
		sqTitle.TextXAlignment = Enum.TextXAlignment.Left
		sqTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
		sqTitle.Text = "YOUR SQUAD"
		sqTitle.Parent = topCard

		local sqBadge = Instance.new("TextLabel")
		sqBadge.AnchorPoint = Vector2.new(1, 0)
		sqBadge.Position = UDim2.new(1, -10, 0, 5)
		sqBadge.Size = UDim2.fromOffset(132, 22)
		sqBadge.BackgroundTransparency = 1
		sqBadge.FontFace = ShdUiTheme.Fonts.Heavy
		sqBadge.TextSize = 14
		sqBadge.TextXAlignment = Enum.TextXAlignment.Right
		sqBadge.TextColor3 = ShdUiTheme.Colors.TextSecondary
		sqBadge.Text = "1 of 4 players"
		sqBadge.Parent = topCard
		self.SquadCountBadgeLbl = sqBadge

		local sqRule = Instance.new("TextLabel")
		sqRule.Position = UDim2.fromOffset(12, 28)
		sqRule.Size = UDim2.new(1, -22, 0, 20)
		sqRule.BackgroundTransparency = 1
		sqRule.FontFace = ShdUiTheme.Fonts.Body
		sqRule.TextSize = 15
		sqRule.TextTruncate = Enum.TextTruncate.AtEnd
		sqRule.TextXAlignment = Enum.TextXAlignment.Left
		sqRule.TextColor3 = ShdUiTheme.Colors.TextSecondary
		sqRule.Text = "Squadmates cannot hurt each other. You can revive and carry them."
		sqRule.Parent = topCard

		local sqScroll = Instance.new("ScrollingFrame")
		sqScroll.Name = "SquadContentScroll"
		sqScroll.Position = UDim2.fromOffset(0, 62)
		sqScroll.Size = UDim2.new(1, 0, 1, -62)
		sqScroll.BackgroundTransparency = 1
		sqScroll.BorderSizePixel = 0
		sqScroll.CanvasSize = UDim2.fromOffset(0, 0)
		sqScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		sqScroll.ScrollBarThickness = 4
		sqScroll.Parent = self.SquadPane
		self.SquadContentScroll = sqScroll

		local sqLayout = Instance.new("UIListLayout")
		sqLayout.FillDirection = Enum.FillDirection.Vertical
		sqLayout.Padding = UDim.new(0, 8)
		sqLayout.SortOrder = Enum.SortOrder.LayoutOrder
		sqLayout.Parent = sqScroll
	end

	-- ==================== PANE 6: SETTINGS (VARIAN 2 // KPI -> PRESETS -> STEPPERS) ====================
	do
		-- Sticky Live Telemetry KPI Bar (right-aligned numeric values per universal-ui-rules)
		local kpiBar = Instance.new("Frame")
		kpiBar.Name = "SettingsLiveKpiBar"
		kpiBar.Size = UDim2.new(1, 0, 0, 56)
		kpiBar.BackgroundColor3 = ShdUiTheme.Colors.Surface
		kpiBar.BackgroundTransparency = 0.08
		kpiBar.BorderSizePixel = 0
		kpiBar.Parent = self.SettingsPane
		ShdUiTheme.AddStroke(kpiBar, ShdUiTheme.Colors.HairlineBright, 1, 0.34)

		local function makeKpiCol(colIdx: number, capText: string, defaultVal: string, valColor: Color3): TextLabel
			local col = Instance.new("Frame")
			col.Position = UDim2.new((colIdx - 1) / 3, if colIdx == 1 then 8 else 4, 0, 6)
			col.Size = UDim2.new(1 / 3, -10, 1, -12)
			col.BackgroundTransparency = 1
			col.Parent = kpiBar

			local capL = Instance.new("TextLabel")
			capL.Size = UDim2.new(1, 0, 0, 16)
			capL.BackgroundTransparency = 1
			capL.FontFace = ShdUiTheme.Fonts.Bold
			capL.TextSize = 14
			capL.TextXAlignment = Enum.TextXAlignment.Left
			capL.TextColor3 = ShdUiTheme.Colors.TextSecondary
			capL.Text = capText
			capL.Parent = col

			local valL = Instance.new("TextLabel")
			valL.Position = UDim2.fromOffset(0, 18)
			valL.Size = UDim2.new(1, 0, 0, 24)
			valL.BackgroundTransparency = 1
			valL.FontFace = ShdUiTheme.Fonts.Mono
			valL.TextSize = layoutSpec.StatValueTextSize
			valL.TextXAlignment = Enum.TextXAlignment.Left
			valL.TextColor3 = valColor
			valL.Text = defaultVal
			valL.Parent = col
			return valL
		end

		self.SettingsFpsValLbl = makeKpiCol(1, "Frame rate", "60 FPS", ShdUiTheme.Colors.SafeEmerald)
		self.SettingsPingValLbl = makeKpiCol(2, "Ping", "0 ms", ShdUiTheme.Colors.TextPrimary)
		self.SettingsHudModeValLbl = makeKpiCol(3, "HUD style", "3D DUAL", ShdUiTheme.Colors.TextPrimary)

		local setScroll = Instance.new("ScrollingFrame")
		setScroll.Name = "SettingsControlsScroll"
		setScroll.Position = UDim2.fromOffset(0, 64)
		setScroll.Size = UDim2.new(1, 0, 1, -64)
		setScroll.BackgroundTransparency = 1
		setScroll.BorderSizePixel = 0
		setScroll.CanvasSize = UDim2.fromOffset(0, 0)
		setScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		setScroll.ScrollBarThickness = 4
		setScroll.Parent = self.SettingsPane

		local setList = Instance.new("UIListLayout")
		setList.FillDirection = Enum.FillDirection.Vertical
		setList.Padding = UDim.new(0, 8)
		setList.SortOrder = Enum.SortOrder.LayoutOrder
		setList.Parent = setScroll

		local presetHdr = Instance.new("TextLabel")
		presetHdr.Size = UDim2.new(1, -4, 0, 20)
		presetHdr.BackgroundTransparency = 1
		presetHdr.FontFace = ShdUiTheme.Fonts.Heavy
		presetHdr.TextSize = 14
		presetHdr.TextXAlignment = Enum.TextXAlignment.Left
		presetHdr.TextColor3 = ShdUiTheme.Colors.TextPrimary
		presetHdr.Text = "GRAPHICS QUALITY"
		presetHdr.LayoutOrder = 1
		presetHdr.Parent = setScroll

		local presetRow = Instance.new("Frame")
		presetRow.Name = "SettingsPresetRow"
		presetRow.Size = UDim2.new(1, -4, 0, 54)
		presetRow.BackgroundTransparency = 1
		presetRow.LayoutOrder = 2
		presetRow.Parent = setScroll

		local presetMeta: { { Id: PerfPresetId, Title: string, Sub: string } } = {
			{ Id = "Lite", Title = "LITE", Sub = "Older phones" },
			{ Id = "Balanced", Title = "BALANCED", Sub = "Recommended" },
			{ Id = "High", Title = "HIGH", Sub = "All effects" },
		}
		for idx, pm in presetMeta do
			local pBtn = Instance.new("TextButton")
			pBtn.Name = "PresetBtn_" .. pm.Id
			pBtn.Position = UDim2.new((idx - 1) / 3, if idx == 1 then 0 else 4, 0, 0)
			pBtn.Size = UDim2.new(1 / 3, if idx == 3 then -4 else -4, 1, 0)
			pBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			pBtn.BorderSizePixel = 0
			pBtn.Text = ""
			pBtn.AutoButtonColor = false
			pBtn.Parent = presetRow
			local pSt = ShdUiTheme.AddStroke(pBtn, ShdUiTheme.Colors.HairlineBright, 1.2, 0.35)

			local tL = Instance.new("TextLabel")
			tL.Position = UDim2.fromOffset(6, 6)
			tL.Size = UDim2.new(1, -12, 0, 20)
			tL.BackgroundTransparency = 1
			tL.FontFace = ShdUiTheme.Fonts.Heavy
			tL.TextSize = 14
			tL.TextXAlignment = Enum.TextXAlignment.Center
			tL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			tL.Text = pm.Title
			tL.Parent = pBtn

			local sL = Instance.new("TextLabel")
			sL.Position = UDim2.fromOffset(4, 28)
			sL.Size = UDim2.new(1, -8, 0, 18)
			sL.BackgroundTransparency = 1
			sL.FontFace = ShdUiTheme.Fonts.Bold
			sL.TextSize = 14
			sL.TextXAlignment = Enum.TextXAlignment.Center
			sL.TextColor3 = ShdUiTheme.Colors.TextSecondary
			sL.Text = pm.Sub
			sL.Parent = pBtn

			self.SettingsPresetWidgets[pm.Id] = {
				Btn = pBtn,
				TitleLbl = tL,
				SubLbl = sL,
				Stroke = pSt,
			}
			local chosenPreset = pm.Id
			pBtn.Activated:Connect(function()
				PerformanceTierClient.SetPresetId(chosenPreset)
			end)
		end

		local sumBox = Instance.new("Frame")
		sumBox.Size = UDim2.new(1, -4, 0, 48)
		sumBox.BackgroundColor3 = ShdUiTheme.Colors.Surface
		sumBox.BackgroundTransparency = 0.08
		sumBox.BorderSizePixel = 0
		sumBox.LayoutOrder = 3
		sumBox.Parent = setScroll
		ShdUiTheme.AddStroke(sumBox, ShdUiTheme.Colors.HairlineBright, 1, 0.44)

		local sumLbl = Instance.new("TextLabel")
		sumLbl.Position = UDim2.fromOffset(10, 5)
		sumLbl.Size = UDim2.new(1, -20, 1, -10)
		sumLbl.BackgroundTransparency = 1
		sumLbl.FontFace = ShdUiTheme.Fonts.Body
		sumLbl.TextSize = 14
		sumLbl.TextWrapped = true
		sumLbl.TextXAlignment = Enum.TextXAlignment.Left
		sumLbl.TextYAlignment = Enum.TextYAlignment.Center
		sumLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		sumLbl.Text = ""
		sumLbl.Parent = sumBox
		self.SettingsPresetSummaryLbl = sumLbl

		local tuneHdr = Instance.new("TextLabel")
		tuneHdr.Size = UDim2.new(1, -4, 0, 20)
		tuneHdr.BackgroundTransparency = 1
		tuneHdr.FontFace = ShdUiTheme.Fonts.Heavy
		tuneHdr.TextSize = 14
		tuneHdr.TextXAlignment = Enum.TextXAlignment.Left
		tuneHdr.TextColor3 = ShdUiTheme.Colors.TextPrimary
		tuneHdr.Text = "CONTROLS AND SOUND"
		tuneHdr.LayoutOrder = 4
		tuneHdr.Parent = setScroll

		local function makeStepperRow(
			orderIdx: number,
			key: string,
			titleText: string,
			subText: string,
			onStep: (delta: number) -> ()
		)
			local r = Instance.new("Frame")
			r.Name = "SettingRow_" .. key
			r.Size = UDim2.new(1, -4, 0, 58)
			r.BackgroundColor3 = ShdUiTheme.Colors.Surface
			r.BackgroundTransparency = 0.08
			r.BorderSizePixel = 0
			r.LayoutOrder = orderIdx
			r.Parent = setScroll
			ShdUiTheme.AddStroke(r, ShdUiTheme.Colors.HairlineBright, 1, 0.42)

			local tL = Instance.new("TextLabel")
			tL.Position = UDim2.fromOffset(10, 7)
			tL.Size = UDim2.new(1, -172, 0, 20)
			tL.BackgroundTransparency = 1
			tL.FontFace = ShdUiTheme.Fonts.Heavy
			tL.TextSize = 14
			tL.TextXAlignment = Enum.TextXAlignment.Left
			tL.TextTruncate = Enum.TextTruncate.AtEnd
			tL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			tL.Text = titleText
			tL.Parent = r

			local sL = Instance.new("TextLabel")
			sL.Position = UDim2.fromOffset(10, 29)
			sL.Size = UDim2.new(1, -172, 0, 18)
			sL.BackgroundTransparency = 1
			sL.FontFace = ShdUiTheme.Fonts.Body
			sL.TextSize = 13
			sL.TextXAlignment = Enum.TextXAlignment.Left
			sL.TextTruncate = Enum.TextTruncate.AtEnd
			sL.TextColor3 = ShdUiTheme.Colors.TextSecondary
			sL.Text = subText
			sL.Parent = r

			local minusB = Instance.new("TextButton")
			minusB.Name = "Minus_" .. key
			minusB.AnchorPoint = Vector2.new(1, 0.5)
			minusB.Position = UDim2.new(1, -112, 0.5, 0)
			minusB.Size = UDim2.fromOffset(44, 44)
			minusB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			minusB.BorderSizePixel = 0
			minusB.FontFace = ShdUiTheme.Fonts.Heavy
			minusB.TextSize = 18
			minusB.TextColor3 = ShdUiTheme.Colors.TextPrimary
			minusB.Text = ""
			minusB.AutoButtonColor = true
			minusB.Parent = r
			ShdUiTheme.AddStroke(minusB, ShdUiTheme.Colors.HairlineBright, 1, 0.7)
			ShdIcons.Create(minusB, "Minus", 18, ShdUiTheme.Colors.TextPrimary, 3)

			local valL = Instance.new("TextLabel")
			valL.Name = "Val_" .. key
			valL.AnchorPoint = Vector2.new(1, 0.5)
			valL.Position = UDim2.new(1, -56, 0.5, 0)
			valL.Size = UDim2.fromOffset(52, 44)
			valL.BackgroundTransparency = 1
			valL.FontFace = ShdUiTheme.Fonts.Mono
			valL.TextSize = 15
			valL.TextXAlignment = Enum.TextXAlignment.Right
			valL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			valL.Text = "100%"
			valL.Parent = r

			local plusB = Instance.new("TextButton")
			plusB.Name = "Plus_" .. key
			plusB.AnchorPoint = Vector2.new(1, 0.5)
			plusB.Position = UDim2.new(1, -6, 0.5, 0)
			plusB.Size = UDim2.fromOffset(44, 44)
			plusB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			plusB.BorderSizePixel = 0
			plusB.Text = ""
			plusB.AutoButtonColor = true
			plusB.Parent = r
			ShdUiTheme.AddStroke(plusB, ShdUiTheme.Colors.HairlineBright, 1, 0.7)
			ShdIcons.Create(plusB, "Plus", 18, ShdUiTheme.Colors.TextPrimary, 3)

			self.SettingsSteppers[key] = {
				ValueLbl = valL,
				MinusBtn = minusB,
				PlusBtn = plusB,
			}
			minusB.Activated:Connect(function()
				onStep(-10)
			end)
			plusB.Activated:Connect(function()
				onStep(10)
			end)
		end

		makeStepperRow(5, "Sensitivity", "LOOK & TOUCH SENSITIVITY", "Hip, shoulder ADS, and 6x sniper scope speed", function(d: number)
			PerformanceTierClient.AdjustLookSensitivityPct(d)
		end)
		makeStepperRow(6, "CombatSfx", "COMBAT & WEAPONS SFX", "Gunfire, melee blades, hit confirms, and HUD ticks", function(d: number)
			PerformanceTierClient.AdjustCombatSfxPct(d)
		end)
		makeStepperRow(7, "AmbienceSfx", "MONSTERS & AMBIENCE", "Hound/Behemoth footsteps, roars, and world audio", function(d: number)
			PerformanceTierClient.AdjustAmbienceSfxPct(d)
		end)
		self.SettingsGyroPanel = ShdGyroSettingsPanel.Mount(setScroll, 8)
	end

	self:_setTab("Body")
end

function LimbHUD:BindSurvivalContext(
	remotes: SurvivalRemoteBundle,
	weaponStrip: WeaponStripHandle?,
	onOpenChanged: ((isOpen: boolean) -> ())?,
	partyHud: PartyHudHandle?
)
	self.SurvivalRemotes = remotes
	self.WeaponStrip = weaponStrip
	if self.PartyUnsub then
		self.PartyUnsub()
		self.PartyUnsub = nil
	end
	self.PartyHud = partyHud
	if partyHud then
		self.PartyUnsub = partyHud:OnChanged(function()
			if not self.IsDestroyed then
				self:_refreshSquadPane()
			end
		end)
	end
	self:_refreshSquadPane()
	if onOpenChanged then
		self.Callbacks.OnOpenChanged = onOpenChanged
	end

	table.insert(
		self.Connections,
		remotes.MasterySync.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) == "table" then
				self:UpdateMasterySnapshot(payload :: MasterySnapshot)
			end
		end)
	)
	table.insert(
		self.Connections,
		remotes.BackpackSync.OnClientEvent:Connect(function(payload: unknown)
			if typeof(payload) == "table" then
				self:UpdateBackpackSnapshot(payload :: BackpackSnapshot)
			end
		end)
	)

	-- Pull authoritative server state immediately in case PlayerAdded fired before UI finished binding
	remotes.StatAdjustRequest:FireServer("RequestSync")
	remotes.BackpackAction:FireServer("RequestSync")
end

function LimbHUD:UpdateMasterySnapshot(snapshot: MasterySnapshot)
	self.MasteryData = snapshot
	if self.IsTerminalOpen then
		self:_refreshAll()
	end
end

function LimbHUD:UpdateBackpackSnapshot(snapshot: BackpackSnapshot)
	self.BackpackData = snapshot
	if self.IsTerminalOpen then
		self:_refreshAll()
	end
end

function LimbHUD:_togglePerkEquip(perkId: string)
	if not self.SurvivalRemotes then
		return
	end
	local def = (MasteryConfig.Perks :: { [string]: MasteryConfig.PerkDefinition })[perkId]
	if not def then
		return
	end
	local snap = self.MasteryData
	local prog = snap.Tracks[def.Track]
	local lv = if prog then prog.Level else 1
	local active: { string } = {}
	for _, id in snap.ActivePerks do
		table.insert(active, id)
	end

	local existingIdx = table.find(active, perkId)
	if existingIdx then
		table.remove(active, existingIdx)
	else
		if lv < def.UnlockLevel then
			return
		end
		if def.PrerequisitePerkId then
			local preDef = (MasteryConfig.Perks :: { [string]: MasteryConfig.PerkDefinition })[def.PrerequisitePerkId]
			if preDef and lv < preDef.UnlockLevel then
				return
			end
		end
		if #active >= MasteryConfig.MaxActivePerks then
			table.remove(active, 1)
		end
		table.insert(active, perkId)
	end
	self.SurvivalRemotes.EquipPerksRequest:FireServer(active)
end

function LimbHUD:_setTab(tab: TerminalTabId)
	self.ActiveTab = tab
	localPlayer:SetAttribute("SelectedTerminalTab", tab)
	if tab == "Arsenal" then
		localPlayer:SetAttribute("SelectedInventoryBagTab", self.SelectedBagTab)
	end
	self.ArmorPane.Visible = (tab == "Body")
	self.BackpackPane.Visible = (tab == "Arsenal")
	self.StatsPane.Visible = (tab == "Stats")
	self.MasteryPane.Visible = (tab == "Mastery")
	self.SquadPane.Visible = (tab == "Squad")
	self.SettingsPane.Visible = (tab == "Settings")
	if self.SettingsGyroPanel then
		self.SettingsGyroPanel:SetTestActive(self.IsTerminalOpen and tab == "Settings")
	end

	local safeTopY = UiPlatform.GetSafeTopInsetY()
	local stageMode = self.LayoutSpec.ApplyWorkspaceBounds(self.RightWorkspace, tab, safeTopY)
	localPlayer:SetAttribute("ShdStageViewMode", stageMode)
	-- UIScale shrinks the frame too, so grow its layout size to keep the same on-screen bounds
	local inv = 1 / self.LayoutSpec.ContentScale
	local size = self.RightWorkspace.Size
	self.RightWorkspace.Size = UDim2.new(size.X.Scale * inv, math.round(size.X.Offset * inv), size.Y.Scale * inv, math.round(size.Y.Offset * inv))

	if self.DirectiveTitleLbl and self.DirectiveBodyLbl then
		if tab == "Body" then
			self.DirectiveTitleLbl.Text = "ARMOR"
			self.DirectiveBodyLbl.Text = "Pick a body part, then wear or craft armor."
		elseif tab == "Arsenal" then
			self.DirectiveTitleLbl.Text = "INVENTORY"
			self.DirectiveBodyLbl.Text = "Change weapons, check loot, use items."
		elseif tab == "Stats" then
			self.DirectiveTitleLbl.Text = "STATS"
			self.DirectiveBodyLbl.Text = "Spend points to get stronger."
		elseif tab == "Mastery" then
			self.DirectiveTitleLbl.Text = "MASTERY"
			self.DirectiveBodyLbl.Text = "Unlock perks with mastery points."
		elseif tab == "Squad" then
			self.DirectiveTitleLbl.Text = "SQUAD"
			self.DirectiveBodyLbl.Text = "Play with up to 3 friends."
		else
			self.DirectiveTitleLbl.Text = "SETTINGS"
			self.DirectiveBodyLbl.Text = "Graphics, controls and sound."
		end
	end

	for _, id in TAB_ORDER do
		local nav = self.TabNavs[id]
		local pip = self.TabPips[id]
		local selected = (id == tab)
		if nav then
			nav.Btn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			nav.Btn.BackgroundTransparency = if selected then 0.08 else 1
			nav.TopEdge.Visible = false
			nav.BotEdge.Visible = selected
			nav.BotEdge.Size = UDim2.new(1, 0, 0, 3)
			nav.BotEdge.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			nav.TitleLbl.TextColor3 = if selected then ShdUiTheme.Colors.TextPrimary else ShdUiTheme.Colors.TextSecondary
			nav.TagLbl.TextColor3 = if selected then ShdUiTheme.Colors.TextSecondary else ShdUiTheme.Colors.TextMuted
			ShdIcons.SetColor(nav.Icon, if selected then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextMuted)
		end
		if pip then
			pip.BackgroundColor3 = if selected then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
			pip.BackgroundTransparency = if selected then 0.0 else 0.30
			pip.Size = if selected then UDim2.fromOffset(16, 16) else UDim2.fromOffset(12, 12)
		end
	end

	if self.IsTerminalOpen then
		self:_refreshAll()
	end
end

function LimbHUD:_cycleTab(delta: number)
	local curIdx = table.find(TAB_ORDER, self.ActiveTab) or 1
	local nextIdx = ((curIdx - 1 + delta) % #TAB_ORDER) + 1
	self:_setTab(TAB_ORDER[nextIdx])
end

function LimbHUD:_toggleDevMode()
	if self.IsTerminalOpen then
		self:Close()
	end
	localPlayer:SetAttribute("ShdFloatingDevConsoleToggle", os.clock())
end

function LimbHUD:_setMovementLocked(locked: boolean)
	if self.ControlsLocked == locked then
		return
	end
	self.ControlsLocked = locked
	local controls = getPlayerControls()
	if locked then
		if controls then
			pcall(function()
				controls:Disable()
			end)
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			hum:Move(Vector3.zero, false)
			hum.Jump = false
		end
	else
		if controls then
			pcall(function()
				controls:Enable()
			end)
		end
	end
end

local function isCharacterIncapacitated(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return true
	end
	local activeMode = char:GetAttribute("ActiveRagdollMode")
	local ragdollState = char:GetAttribute("RagdollState")
	if activeMode == "FullRagdoll" or ragdollState == "FullRagdoll" then
		return true
	end
	local downed = char:GetAttribute(ATTR.DownedState)
	if typeof(downed) == "string" and downed ~= "" and downed ~= "None" then
		return true
	end
	return false
end

local function resolveStageViewMode(isTouch: boolean, tab: TerminalTabId): string
	if isTouch then
		if tab == "Body" or tab == "Stats" or tab == "Squad" or tab == "Settings" then
			return "MobileLeft"
		elseif tab == "Arsenal" then
			return "Backpack"
		end
		return "Front"
	else
		if tab == "Arsenal" then
			return "Backpack"
		end
		return "Front"
	end
end

local function fireTerminalStateRemote(hud: LimbHUD, isOpen: boolean)
	local termRemote: RemoteEvent? = if hud.SurvivalRemotes then hud.SurvivalRemotes.TerminalState else nil
	if not termRemote then
		local srFolder = ReplicatedStorage:FindFirstChild("SurvivalRemotes")
		local found = if srFolder then srFolder:FindFirstChild("TerminalState") else nil
		if found and found:IsA("RemoteEvent") then
			termRemote = found
		end
	end
	if termRemote then
		termRemote:FireServer(isOpen)
	end
end

function LimbHUD:Open(tab: TerminalTabId?, fromStation: boolean?)
	-- Behind the loading screen the character may still be moved around
	if self.IsDestroyed or localPlayer:GetAttribute("SurvivalLoadingActive") == true then
		return
	end
	local char = localPlayer.Character
	if not char or isCharacterIncapacitated(char) then
		return
	end

	if tab then
		self.ActiveTab = tab
	end
	if self.ActiveTab == "Arsenal" and localPlayer:GetAttribute("ShdOpenBagItemsRequested") == true then
		localPlayer:SetAttribute("ShdOpenBagItemsRequested", false)
		self.SelectedBagTab = "Items"
	end
	self.OpenedFromStation = (fromStation == true)
	self.PickedWeapon = nil
	self.IsTerminalOpen = true
	localPlayer:SetAttribute("SelectedTerminalTab", self.ActiveTab)
	localPlayer:SetAttribute("SelectedInventoryBagTab", self.SelectedBagTab)
	localPlayer:SetAttribute("ShdTerminalOpen", true)
	localPlayer:SetAttribute("ShdStageViewMode", self.LayoutSpec.ResolveStageViewMode(self.ActiveTab))
	fireTerminalStateRemote(self, true)
	if self.SurvivalRemotes then
		self.SurvivalRemotes.BackpackAction:FireServer("RequestSync")
	end

	self:_setMovementLocked(true)
	self.VignetteRoot.Visible = true
	self.ModalCursorUnlocker.Visible = true

	self.StageAtmosphere:SetActive(true, char)

	ContextActionService:BindActionAtPriority(
		TERMINAL_KEYS_ACTION,
		function(_actionName: string, inputState: Enum.UserInputState, inputObj: InputObject)
			if inputState == Enum.UserInputState.Begin then
				local kc = inputObj.KeyCode
				if kc == Enum.KeyCode.Backspace then
					self:Close()
				elseif kc == Enum.KeyCode.Q then
					self.OpenedFromStation = false
					self:_cycleTab(-1)
				elseif kc == Enum.KeyCode.E then
					if self.OpenedFromStation then
						self:Close()
					else
						self:_cycleTab(1)
					end
				elseif kc == Enum.KeyCode.One then
					self.OpenedFromStation = false
					self:_setTab("Body")
				elseif kc == Enum.KeyCode.Two then
					self.OpenedFromStation = false
					self:_setTab("Arsenal")
				elseif kc == Enum.KeyCode.Three then
					self.OpenedFromStation = false
					self:_setTab("Stats")
				elseif kc == Enum.KeyCode.Four then
					self.OpenedFromStation = false
					self:_setTab("Mastery")
				elseif kc == Enum.KeyCode.Five then
					self.OpenedFromStation = false
					self:_setTab("Squad")
				elseif kc == Enum.KeyCode.Six then
					self.OpenedFromStation = false
					self:_setTab("Settings")
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 50,
		Enum.KeyCode.Q,
		Enum.KeyCode.E,
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six,
		Enum.KeyCode.Backspace,
		Enum.KeyCode.W,
		Enum.KeyCode.A,
		Enum.KeyCode.S,
		Enum.KeyCode.D,
		Enum.KeyCode.Space,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.Thumbstick1
	)

	-- Camera first: whatever happens while a page draws, the player still sees their own character
	if self.Callbacks.OnOpenChanged then
		self.Callbacks.OnOpenChanged(true)
	end
	self:_setTab(self.ActiveTab)
end

function LimbHUD:_clearLimbHighlights()
	for _, hl in self.LimbHighlights do
		hl:Destroy()
	end
	table.clear(self.LimbHighlights)
end

function LimbHUD:_stepLimbHighlights(targetModel: Model)
	if not self.IsTerminalOpen or self.ActiveTab == "Arsenal" or self.ActiveTab == "Squad" or self.ActiveTab == "Settings" then
		self:_clearLimbHighlights()
		return
	end

	local isBleeding = targetModel:GetAttribute(LimbConfig.IsBleedingAttribute) == true
	local bleedLimbRaw = targetModel:GetAttribute(LimbConfig.WoundLimbAttribute)
	local bleedLimbName = if typeof(bleedLimbRaw) == "string" and bleedLimbRaw ~= "" then bleedLimbRaw else "UpperTorso"
	local yellowWave = 0.5 + 0.5 * math.sin(self.BlinkClock * math.pi * 2.0 * 2.1)
	local redWave = 0.5 + 0.5 * math.sin(self.BlinkClock * math.pi * 2.0 * 4.0)

	local activeParts: { [BasePart]: boolean } = {}
	for _, limbName in R15_LIMB_NAMES do
		local part = targetModel:FindFirstChild(limbName)
		if part and part:IsA("BasePart") then
			local def = LimbConfig.GetDefinition(limbName)
			local maxH = if def then def.MaxHealth else 100
			local curH = maxH
			local status: LimbStatus = "Healthy"

			local rawMax = part:GetAttribute("LimbMaxHealth")
			local rawCur = part:GetAttribute("LimbHealth")
			if typeof(rawCur) == "number" then
				if typeof(rawMax) == "number" and rawMax > 0 then
					maxH = rawMax
				end
				curH = rawCur
				status = LimbConfig.ComputeStatus(curH, maxH)
			elseif self.CurrentState and self.CurrentState[limbName] and (self.ActiveTarget == nil or self.ActiveTarget == targetModel) then
				local entry = self.CurrentState[limbName]
				curH = entry.Health
				maxH = entry.MaxHealth
				status = entry.Status
			end

			local severed = part:GetAttribute("LimbSevered") == true or part:GetAttribute("IsSevered") == true
			local ratio = if maxH > 0 then (curH / maxH) else 1.0
			local isCrit = severed
				or curH <= 0.1
				or status == "Broken"
				or (isBleeding and limbName == bleedLimbName)
			local isWarn = (not isCrit) and (ratio < 0.70)

			if isCrit or isWarn then
				activeParts[part] = true
				local hl = self.LimbHighlights[part]
				if not hl then
					local newHl = Instance.new("Highlight")
					newHl.Name = "TriageBlink_" .. limbName
					newHl.Adornee = part
					newHl.DepthMode = Enum.HighlightDepthMode.Occluded
					newHl.Parent = self.HighlightFolder
					hl = newHl
					self.LimbHighlights[part] = newHl
				end
				if isCrit then
					hl.FillColor = RED_BLINK_COLOR
					hl.OutlineColor = RED_OUTLINE_COLOR
					hl.FillTransparency = 0.26 + 0.50 * (1.0 - redWave)
					hl.OutlineTransparency = 0.05 + 0.48 * (1.0 - redWave)
				else
					hl.FillColor = YELLOW_BLINK_COLOR
					hl.OutlineColor = YELLOW_OUTLINE_COLOR
					hl.FillTransparency = 0.42 + 0.44 * (1.0 - yellowWave)
					hl.OutlineTransparency = 0.12 + 0.54 * (1.0 - yellowWave)
				end
			end
		end
	end

	for part, hl in self.LimbHighlights do
		if not activeParts[part] or not part:IsDescendantOf(Workspace) then
			hl:Destroy()
			self.LimbHighlights[part] = nil
		end
	end
end

function LimbHUD:_closeImmediate()
	local wasOpen = self.IsTerminalOpen
	self.IsTerminalOpen = false
	self.OpenedFromStation = false
	self.StageProgress = 0.0
	localPlayer:SetAttribute("ShdTerminalOpen", false)
	localPlayer:SetAttribute("ShdStageViewMode", "Front")
	if wasOpen then
		fireTerminalStateRemote(self, false)
	end
	ContextActionService:UnbindAction(TERMINAL_KEYS_ACTION)
	self:_setMovementLocked(false)
	self:_clearLimbHighlights()
	self.VignetteRoot.Visible = false
	self.ModalCursorUnlocker.Visible = false
	self.StageAtmosphere:SetActive(false, nil)
	if self.SettingsGyroPanel then
		self.SettingsGyroPanel:SetTestActive(false)
	end

	if wasOpen and self.Callbacks.OnOpenChanged then
		self.Callbacks.OnOpenChanged(false)
	end
end

function LimbHUD:Close()
	if not self.IsTerminalOpen then
		return
	end
	self.IsTerminalOpen = false
	self.OpenedFromStation = false
	localPlayer:SetAttribute("ShdTerminalOpen", false)
	fireTerminalStateRemote(self, false)
	ContextActionService:UnbindAction(TERMINAL_KEYS_ACTION)
	self:_setMovementLocked(false)
	self:_clearLimbHighlights()
	self.VignetteRoot.Visible = false
	self.ModalCursorUnlocker.Visible = false
	if self.SettingsGyroPanel then
		self.SettingsGyroPanel:SetTestActive(false)
	end

	if self.Callbacks.OnOpenChanged then
		self.Callbacks.OnOpenChanged(false)
	end
end

function LimbHUD:Toggle(tab: TerminalTabId?)
	if self.IsTerminalOpen then
		if tab and self.ActiveTab ~= tab then
			self:_setTab(tab)
		else
			self:Close()
		end
	else
		self:Open(tab, false)
	end
end

function LimbHUD:IsOpen(): boolean
	return self.IsTerminalOpen
end

function LimbHUD:_refreshArmorPane()
	local bag = self.BackpackData
	local totalMitSum = 0
	for _, slotId in BackpackConfig.ArmorSlotOrder do
		local equippedId = bag.EquippedArmor[slotId] or (BackpackConfig.DefaultEquippedArmor :: any)[slotId]
		local def = if typeof(equippedId) == "string" then BackpackConfig.GetArmorDef(equippedId) else nil
		local mit = if def then def.MitigationPct else 0
		totalMitSum += mit

		local w = self.ArmorSlotWidgets[slotId]
		if w then
			local selected = (self.SelectedArmorSlot == slotId)
			w.NameLbl.Text = if def then def.DisplayName else "Unarmored"
			w.MitLbl.Text = string.format("%d%%", mit)
			w.Stroke.Color = ShdUiTheme.Colors.HairlineBright
			w.Stroke.Transparency = if selected then 0.35 else 0.8
			w.Btn.BackgroundColor3 = if selected then ShdUiTheme.Colors.SurfaceAlt else ShdUiTheme.Colors.Surface
			w.Accent.Visible = selected
			ShdIcons.SetColor(w.Icon, if selected then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextSecondary)
		end
	end

	local avgArmor = math.floor(totalMitSum / 4 + 0.5)
	self.ArmorHeaderTotalLbl.Text = string.format("Blocks %d%% damage", avgArmor)
	if self.TabNavs.Body then
		self.TabNavs.Body.TagLbl.Text = string.format("%d%%", avgArmor)
	end
	if self.ScoreArmorLbl then
		self.ScoreArmorLbl.Text = string.format("%d%%", avgArmor)
	end

	-- Evaluate injuries for diegetic blink caption + conditional bottom triage strip from live part attributes first
	local injuredCount = 0
	local brokenCount = 0
	local damagedCount = 0
	local char = self.ActiveTarget or localPlayer.Character
	for _, def in LimbConfig.LimbList do
		local maxH = def.MaxHealth
		local curH = maxH
		local part = if char then char:FindFirstChild(def.Name) else nil
		local rawCur = if part then part:GetAttribute("LimbHealth") else nil
		local rawMax = if part then part:GetAttribute("LimbMaxHealth") else nil
		local severed = part ~= nil and (part:GetAttribute("LimbSevered") == true or part:GetAttribute("IsSevered") == true)
		if typeof(rawCur) == "number" then
			if typeof(rawMax) == "number" and rawMax > 0 then
				maxH = rawMax
			end
			curH = rawCur
		elseif self.CurrentState and self.CurrentState[def.Name] then
			curH = self.CurrentState[def.Name].Health
			maxH = self.CurrentState[def.Name].MaxHealth
		end
		local ratio = if maxH > 0 then (curH / maxH) else 1.0
		if severed or curH <= 0.1 then
			brokenCount += 1
		elseif ratio < 0.70 then
			injuredCount += 1
		elseif ratio < 0.995 then
			damagedCount += 1
		end
	end
	local isBleeding = char ~= nil and char:GetAttribute(LimbConfig.IsBleedingAttribute) == true
	local hasAnyTrauma = isBleeding or brokenCount > 0 or injuredCount > 0 or damagedCount > 0

	if isBleeding or brokenCount > 0 then
		self.ArmorInjuryHintLbl.Text = if brokenCount > 0
			then string.format("%d broken, %d injured. Hurt limbs glow on your character.", brokenCount, injuredCount)
			else "Bleeding. Hurt limbs glow on your character."
		self.ArmorInjuryHintLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
	elseif injuredCount > 0 then
		self.ArmorInjuryHintLbl.Text = string.format("%d injured. Hurt limbs glow on your character.", injuredCount)
		self.ArmorInjuryHintLbl.TextColor3 = YELLOW_BLINK_COLOR
	else
		self.ArmorInjuryHintLbl.Text = "All limbs healthy"
		self.ArmorInjuryHintLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
	end

	local listTop = self.LayoutSpec.ArmorListTop
	self.ArmorTriageStrip.Visible = hasAnyTrauma
	self.ArmorChoiceScroll.Size = UDim2.new(1, 0, 1, -(listTop + (if hasAnyTrauma then 82 else 6)))

	if hasAnyTrauma then
		local bCnt = readMedCount(ATTR.MedicalBandageCount, MedicalConfig.Items.Bandage.StartingCount)
		local sCnt = readMedCount(ATTR.MedicalSplintCount, MedicalConfig.Items.Splint.StartingCount)
		local mCnt = readMedCount(ATTR.MedicalMedkitCount, MedicalConfig.Items.FieldMedkit.StartingCount)
		for itemId, count in { Bandage = bCnt, Splint = sCnt, FieldMedkit = mCnt } :: { [string]: number } do
			local face = self.ArmorMedFaces[itemId]
			if face then
				-- An empty item stays in place but goes grey, so the buttons never move under the cursor
				local ink = if count > 0 then ShdUiTheme.Colors.TextPrimary else ShdUiTheme.Colors.TextMuted
				face.Label.Text = string.format("%s  x%d", face.Name, count)
				face.Label.TextColor3 = ink
				ShdIcons.SetColor(face.Icon, ink)
			end
		end
		self.ArmorTriageSummaryLbl.Text = if isBleeding
			then self.LayoutSpec.BleedPrompt
			elseif brokenCount > 0 then self.LayoutSpec.FracturePrompt
			else self.LayoutSpec.DamagePrompt
	end

	if self.DevTargetLabel then
		local tName = if self.ActiveTarget then self.ActiveTarget.Name else "Local"
		self.DevTargetLabel.Text = string.format("%s | %s | Limp:%s", tName, self.RuntimeModeLabel, self.RuntimeLimpLabel)
	end

	-- Populate Armor Choices for SelectedArmorSlot
	clearDynamicChildren(self.ArmorChoiceScroll)
	local slotIds = (BackpackConfig.ArmorBySlot :: { [ArmorSlotId]: { string } })[self.SelectedArmorSlot] or {}
	local currentEq = bag.EquippedArmor[self.SelectedArmorSlot]
	if not self.IsTouch then
		ShdInventoryView.Armor(self.ArmorChoiceScroll, bag, self.SelectedArmorSlot, self.SurvivalRemotes, math.max(340, math.floor(self.ArmorChoiceScroll.AbsoluteSize.Y / self.LayoutSpec.ContentScale) - 4))
		return
	end

	for idx, armorId in slotIds do
		local def = BackpackConfig.GetArmorDef(armorId)
		if def then
			local isEq = (currentEq == armorId)
			local isOwned = def.StarterOwned or bag.OwnedArmor[armorId] == true

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, self.LayoutSpec.ArmorCardHeight)
			card.BackgroundColor3 = ShdUiTheme.Colors.Surface
			card.BackgroundTransparency = 0.06
			card.BorderSizePixel = 0
			card.LayoutOrder = idx
			card.Parent = self.ArmorChoiceScroll
			ShdUiTheme.AddStroke(
				card,
				if isEq then ShdUiTheme.Colors.SafeEmerald elseif def.Tier >= 2 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.HairlineBright,
				1.2,
				if isEq then 0.05 else 0.35
			)

			local tBadge = Instance.new("TextLabel")
			tBadge.Position = UDim2.fromOffset(10, 6)
			tBadge.Size = UDim2.new(1, -90, 0, 18)
			tBadge.BackgroundTransparency = 1
			tBadge.FontFace = ShdUiTheme.Fonts.Heavy
			tBadge.TextSize = 14
			tBadge.TextXAlignment = Enum.TextXAlignment.Left
			tBadge.TextColor3 = if def.Tier >= 2 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextPrimary
			tBadge.Text = string.format("[T%d] %s", def.Tier, string.upper(def.DisplayName))
			tBadge.Parent = card

			local mitVal = Instance.new("TextLabel")
			mitVal.AnchorPoint = Vector2.new(1, 0)
			mitVal.Position = UDim2.new(1, -10, 0, 6)
			mitVal.Size = UDim2.fromOffset(76, 18)
			mitVal.BackgroundTransparency = 1
			mitVal.FontFace = ShdUiTheme.Fonts.Heavy
			mitVal.TextSize = 14
			mitVal.TextXAlignment = Enum.TextXAlignment.Right
			mitVal.TextColor3 = ShdUiTheme.Colors.SafeEmerald
			mitVal.Text = string.format("-%d%% DMG", def.MitigationPct)
			mitVal.Parent = card

			local desc = Instance.new("TextLabel")
			desc.Position = UDim2.fromOffset(10, 26)
			desc.Size = UDim2.new(1, -20, 0, 18)
			desc.BackgroundTransparency = 1
			desc.FontFace = ShdUiTheme.Fonts.Body
			desc.TextSize = 13
			desc.TextXAlignment = Enum.TextXAlignment.Left
			desc.TextTruncate = Enum.TextTruncate.AtEnd
			desc.TextColor3 = ShdUiTheme.Colors.TextSecondary
			desc.Text = def.BonusSummary
			desc.Parent = card

			local actB = Instance.new("TextButton")
			actB.Position = UDim2.fromOffset(10, 48)
			actB.Size = UDim2.new(1, -20, 0, 44)
			actB.BorderSizePixel = 0
			actB.FontFace = ShdUiTheme.Fonts.Heavy
			actB.TextSize = 14
			actB.AutoButtonColor = false
			actB.Parent = card

			if isEq then
				actB.BackgroundColor3 = Color3.fromRGB(16, 46, 36)
				actB.TextColor3 = ShdUiTheme.Colors.SafeEmerald
				actB.Text = "EQUIPPED"
			elseif isOwned then
				actB.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
				actB.TextColor3 = ShdUiTheme.Colors.OrangeInk
				actB.Text = "EQUIP ARMOR"
				local chosenArmor = armorId
				actB.Activated:Connect(function()
					if self.SurvivalRemotes then
						self.SurvivalRemotes.BackpackAction:FireServer("EquipArmor", chosenArmor)
					end
				end)
			else
				local matId = def.CraftMaterialId or ""
				local reqCnt = def.CraftMaterialCount or 1
				local matDef = BackpackConfig.GetMaterialDef(matId)
				local matName = if matDef then matDef.DisplayName else matId
				local haveCnt = bag.MonsterLoot[matId] or 0
				local bagCnt = if bag.UnsecuredLoot then (bag.UnsecuredLoot[matId] or 0) else 0
				local canCraft = haveCnt >= reqCnt
				actB.BackgroundColor3 = if canCraft then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
				actB.TextColor3 = if canCraft then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextSecondary
				actB.Text = if bagCnt > 0
					then string.format("CRAFT & EQUIP (%d+%d/%d %s)", haveCnt, bagCnt, reqCnt, matName)
					else string.format("CRAFT & EQUIP (%d/%d %s)", haveCnt, reqCnt, matName)
				local chosenArmor = armorId
				actB.Activated:Connect(function()
					if self.SurvivalRemotes then
						self.SurvivalRemotes.BackpackAction:FireServer("CraftArmor", chosenArmor)
					end
				end)
			end
		end
	end
end

function LimbHUD:_refreshBackpackPane()
	local bag = self.BackpackData
	local liveSlots = if self.WeaponStrip then self.WeaponStrip:GetOrderedSlots() else {}
	local inShelter = isInSafeShelter()

	if self.TabNavs.Arsenal then
		local rawUsed = localPlayer:GetAttribute(BackpackConfig.BagUsedAttribute)
		local rawCap = localPlayer:GetAttribute(BackpackConfig.BagCapacityAttribute)
		local used = if typeof(rawUsed) == "number" then math.max(0, math.floor(rawUsed)) else 0
		local cap = if typeof(rawCap) == "number" and rawCap > 0 then math.floor(rawCap) else BackpackConfig.BagSlots
		self.TabNavs.Arsenal.TagLbl.Text = string.format("%d/%d", used, cap)
	end

	-- 1. Left Column: Active Hotbar Slots [1-3] + Reserve Ammo Pouch
	for i, w in self.BagHotbarWidgets do
		local snap = liveSlots[i]
		local wid = if snap then snap.WeaponId else (bag.HotbarWeapons[i] or "")
		local cat = BackpackConfig.GetWeaponEntry(wid)
		clearDynamicChildren(w.GlyphRoot)
		if wid ~= "" then
			ShdUiTheme.CreateWeaponGlyph(
				w.GlyphRoot,
				wid,
				if snap and snap.IsEquipped then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextPrimary
			)
		end
		w.NameLbl.Text = if cat then cat.DisplayName elseif snap then snap.ShortName else "OPEN SLOT"
		if snap and (not snap.IsMelee) then
			w.MetaLbl.Text = string.format(
				"MAG %02d/%02d | RSV %02d - %s",
				snap.AmmoInMag or 0,
				snap.MagSize or 0,
				snap.AmmoReserve or 0,
				if snap.IsEquipped then "EQUIPPED" else "HOLSTER"
			)
		elseif cat then
			w.MetaLbl.Text = cat.RoleTag .. (if snap and snap.IsEquipped then " - EQUIPPED" else "")
		else
			w.MetaLbl.Text = "CRAFT OR ASSIGN WEAPON"
		end

		local eq = snap ~= nil and snap.IsEquipped
		w.Stroke.Color = if eq then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.HairlineBright
		w.Stroke.Transparency = if eq then 0.0 else 0.42
		w.Row.BackgroundColor3 = if eq then Color3.fromRGB(26, 22, 16) else ShdUiTheme.Colors.Surface
		if self.PickedWeapon then
			w.Stroke.Color = ShdUiTheme.Colors.SignalOrange
			w.Stroke.Transparency = 0.2
		end
	end

	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		local vL = self.BagAmmoValueLbls[ammoType]
		if vL then
			local attrVal = localPlayer:GetAttribute(BackpackConfig.GetReserveAttrName(ammoType))
			local cur = if typeof(attrVal) == "number" and attrVal == attrVal
				then math.max(0, math.floor(attrVal))
				else math.max(0, math.floor((bag.AmmoReserve and bag.AmmoReserve[ammoType]) or 0))
			local cap = BackpackConfig.GetAmmoCap(ammoType)
			vL.Text = string.format("%02d/%02d", cur, cap)
			vL.TextColor3 = if cur <= 0 then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.TextPrimary
		end
	end

	-- 2. Right Column Compartment Sub-Tabs
	for id, pair in self.BagTabButtons do
		local sel = (id == self.SelectedBagTab)
		pair.Btn.BackgroundColor3 = if sel then ShdUiTheme.Colors.SurfaceAlt else ShdUiTheme.Colors.Surface
		pair.Btn.BackgroundTransparency = if sel then 0 else 0.45
		pair.Btn.TextColor3 = if sel then ShdUiTheme.Colors.TextPrimary else ShdUiTheme.Colors.TextMuted
		pair.Stroke.Transparency = 1
		pair.Line.Visible = sel
	end

	clearDynamicChildren(self.BagContentScroll)
	-- Phones show no hint on Items, so the list takes that line to fit the Use button.
	local bagTop = if self.IsTouch and self.SelectedBagTab == "Items" then 48 else 72
	self.BagContentScroll.Position = UDim2.fromOffset(0, bagTop)
	self.BagContentScroll.Size = UDim2.new(1, 0, 1, -bagTop)

	if self.SelectedBagTab == "Weapons" then
		local ammo: { string } = {}
		for _, t in BackpackConfig.AmmoTypesOrder do
			table.insert(ammo, string.format("%s %d", string.upper(t), (bag.AmmoReserve and bag.AmmoReserve[t]) or 0))
		end
		self.BagZoneHintLbl.Text = table.concat(ammo, "   ")
		self.BagZoneHintLbl.TextColor3 = ShdUiTheme.Colors.TextMuted

		if not self.IsTouch then
			ShdWeaponBoard.Render(self.BagContentScroll, bag, liveSlots, self.WeaponStrip, self.SurvivalRemotes, function()
				if self.IsTerminalOpen then
					self:_refreshBackpackPane()
				end
			end, math.max(340, math.floor(self.BagContentScroll.AbsoluteSize.Y / self.LayoutSpec.ContentScale) - 4))
			return
		end

		local function renderMobileWeaponGroup(
			sectionName: string,
			headerText: string,
			layoutOrder: number,
			groupItems: { { Id: string, Slot: number? } },
			emptyText: string
		)
			local wrap = Instance.new("Frame")
			wrap.Name = sectionName
			wrap.LayoutOrder = layoutOrder
			wrap.Size = UDim2.new(1, -8, 0, 0)
			wrap.AutomaticSize = Enum.AutomaticSize.Y
			wrap.BackgroundTransparency = 1
			wrap.Parent = self.BagContentScroll

			local wLayout = Instance.new("UIListLayout")
			wLayout.FillDirection = Enum.FillDirection.Vertical
			wLayout.SortOrder = Enum.SortOrder.LayoutOrder
			wLayout.Padding = UDim.new(0, 6)
			wLayout.Parent = wrap

			local hdr = Instance.new("TextLabel")
			hdr.LayoutOrder = 1
			hdr.Size = UDim2.new(1, 0, 0, 20)
			hdr.BackgroundTransparency = 1
			hdr.FontFace = ShdUiTheme.Fonts.Heavy
			hdr.TextSize = 14
			hdr.TextXAlignment = Enum.TextXAlignment.Left
			hdr.TextColor3 = ShdUiTheme.Colors.SignalOrange
			hdr.Text = headerText
			hdr.Parent = wrap

			if #groupItems == 0 then
				local emptyLbl = Instance.new("TextLabel")
				emptyLbl.LayoutOrder = 2
				emptyLbl.Size = UDim2.new(1, 0, 0, 36)
				emptyLbl.BackgroundColor3 = ShdUiTheme.Colors.Surface
				emptyLbl.BackgroundTransparency = 0.35
				emptyLbl.BorderSizePixel = 0
				emptyLbl.FontFace = ShdUiTheme.Fonts.Body
				emptyLbl.TextSize = 14
				emptyLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
				emptyLbl.Text = emptyText
				emptyLbl.Parent = wrap
				return
			end

			local cells = #groupItems + (#groupItems % 2)
			local grid = Instance.new("Frame")
			grid.LayoutOrder = 2
			grid.Size = UDim2.new(1, 0, 0, (cells / 2) * 96)
			grid.BackgroundTransparency = 1
			grid.Parent = wrap
			local layout = Instance.new("UIGridLayout")
			layout.CellSize = UDim2.new(0.5, -4, 0, 88)
			layout.CellPadding = UDim2.fromOffset(8, 8)
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = grid

			for idx = 1, cells do
				local item = groupItems[idx]
				local cell = Instance.new("TextButton")
				cell.LayoutOrder = idx
				cell.Text = ""
				cell.AutoButtonColor = false
				cell.BorderSizePixel = 0
				cell.BackgroundColor3 = ShdUiTheme.Colors.Surface
				cell.BackgroundTransparency = if item then 0.05 else 0.65
				cell.Parent = grid
				if not item then
					continue
				end

				local wid, slot = item.Id, item.Slot
				local cat = BackpackConfig.GetWeaponEntry(wid)
				local snap = if slot then liveSlots[slot] else nil
				local open = self.PickedWeapon == wid
				ShdUiTheme.AddStroke(cell, if open then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.Hairline, 1, if open then 0 else 0.7)
				if snap and snap.IsEquipped then
					ShdUiTheme.AddLeftAccent(cell, ShdUiTheme.Colors.SignalOrange, 2)
				end

				local function label(y: number, text: string, size: number, color: Color3)
					local l = Instance.new("TextLabel")
					l.Position = UDim2.fromOffset(12, y)
					l.Size = UDim2.new(1, -24, 0, 18)
					l.BackgroundTransparency = 1
					l.FontFace = ShdUiTheme.Fonts.Bold
					l.TextSize = size
					l.TextXAlignment = Enum.TextXAlignment.Left
					l.TextTruncate = Enum.TextTruncate.AtEnd
					l.TextColor3 = color
					l.Text = text
					l.Parent = cell
				end
				label(10, if cat then cat.DisplayName else wid, 14, ShdUiTheme.Colors.TextPrimary)

				if not open then
					label(30, if cat then cat.RoleTag else "", 13, ShdUiTheme.Colors.TextMuted)
					label(62, if slot then "SLOT " .. slot else "IN BAG", 11, if slot then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextMuted)
					local gBox = Instance.new("Frame")
					gBox.Position = UDim2.new(1, -44, 0, 64)
					gBox.Size = UDim2.fromOffset(32, 14)
					gBox.BackgroundTransparency = 1
					gBox.Parent = cell
					ShdUiTheme.CreateWeaponGlyph(gBox, wid, ShdUiTheme.Colors.TextSecondary)
				else
					label(27, if cat then string.format("DMG %d   TEAR %d", cat.DamageLabel, cat.TearLabel) else "", 13, ShdUiTheme.Colors.TextMuted)
					local actions: { { Text: string, Run: () -> () } } = {}
					local function send(action: string, a: any, b: any)
						if self.SurvivalRemotes then
							self.SurvivalRemotes.BackpackAction:FireServer(action, a, b)
						end
					end
					if slot then
						table.insert(actions, { Text = "DRAW", Run = function()
							if self.WeaponStrip then
								self.WeaponStrip:EquipSlot(slot)
							end
						end })
						if slot > 1 then
							table.insert(actions, { Text = "MOVE UP", Run = function()
								send("MoveHotbarSlot", slot, -1)
							end })
						end
					else
						for s = 1, BackpackConfig.MaxHotbarSlots do
							table.insert(actions, { Text = "SLOT " .. s, Run = function()
								send("SwapReserveToSlot", wid, s)
							end })
						end
					end
					table.insert(actions, { Text = "DROP", Run = function()
						send("DropWeapon", wid, nil)
					end })

					local n = #actions
					for i, a in actions do
						local b = Instance.new("TextButton")
						b.Position = UDim2.new((i - 1) / n, 6, 1, -40)
						b.Size = UDim2.new(1 / n, -8, 0, 34)
						b.BorderSizePixel = 0
						b.BackgroundColor3 = if i == 1 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
						b.TextColor3 = if i == 1 then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
						b.FontFace = ShdUiTheme.Fonts.Bold
						b.TextSize = 14
						b.Text = a.Text
						b.Parent = cell
						b.Activated:Connect(function()
							self.PickedWeapon = nil
							a.Run()
							task.delay(0.15, function()
								if self.IsTerminalOpen then
									self:_refreshBackpackPane()
								end
							end)
						end)
					end
				end

				cell.Activated:Connect(function()
					self.PickedWeapon = if self.PickedWeapon == wid then nil else wid
					self:_refreshBackpackPane()
				end)
			end
		end

		local hotbarItems: { { Id: string, Slot: number? } } = {}
		for i, wid in bag.HotbarWeapons do
			table.insert(hotbarItems, { Id = wid, Slot = i })
		end
		local spareItems: { { Id: string, Slot: number? } } = {}
		for _, wid in bag.ReserveWeapons do
			table.insert(spareItems, { Id = wid, Slot = nil })
		end
		renderMobileWeaponGroup("WeaponEquippedList", "HOTBAR SLOTS", 1, hotbarItems, "No weapons in your hotbar.")
		renderMobileWeaponGroup("WeaponSpareList", "SPARES IN BAG", 2, spareItems, "No spare weapons in your bag.")
	elseif self.SelectedBagTab == "Loot" then
		self.BagZoneHintLbl.Text = if inShelter
			then "Stored here for good. Craft with it at the workbench, or sell it."
			else "Your Locker is in the shelter. You can sell from it there."
		self.BagZoneHintLbl.TextColor3 = if inShelter then ShdUiTheme.Colors.SafeEmerald else ShdUiTheme.Colors.SignalOrange

		local shown = 0
		for _, matId in BackpackConfig.MaterialsOrder do
			local securedCnt = bag.MonsterLoot[matId] or 0
			local count = securedCnt
			local def = BackpackConfig.GetMaterialDef(matId)
			if count > 0 and def then
				shown += 1
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -4, 0, 68)
				row.BackgroundColor3 = ShdUiTheme.Colors.Surface
				row.BackgroundTransparency = 0.06
				row.BorderSizePixel = 0
				row.LayoutOrder = shown
				row.Parent = self.BagContentScroll
				ShdUiTheme.AddStroke(
					row,
					if def.Tier >= 2 then ShdUiTheme.Colors.SignalOrange
						else ShdUiTheme.Colors.HairlineBright,
					1,
					0.32
				)

				local nm = Instance.new("TextLabel")
				nm.Position = UDim2.fromOffset(10, 6)
				nm.Size = UDim2.new(1, -210, 0, 20)
				nm.BackgroundTransparency = 1
				nm.FontFace = ShdUiTheme.Fonts.Heavy
				nm.TextSize = 14
				nm.TextXAlignment = Enum.TextXAlignment.Left
				nm.TextTruncate = Enum.TextTruncate.AtEnd
				nm.TextColor3 = if def.Tier >= 2 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextPrimary
				nm.Text = string.format("[T%d] %s", def.Tier, def.DisplayName)
				nm.Parent = row

				local qty = Instance.new("TextLabel")
				qty.AnchorPoint = Vector2.new(1, 0)
				qty.Position = UDim2.new(1, -150, 0, 6)
				qty.Size = UDim2.fromOffset(54, 20)
				qty.BackgroundTransparency = 1
				qty.FontFace = ShdUiTheme.Fonts.Heavy
				qty.TextSize = 15
				qty.TextXAlignment = Enum.TextXAlignment.Right
				qty.TextColor3 = ShdUiTheme.Colors.TextPrimary
				qty.Text = string.format("x%d", count)
				qty.Parent = row

				local desc = Instance.new("TextLabel")
				desc.Position = UDim2.fromOffset(10, 28)
				desc.Size = UDim2.new(1, -156, 0, 34)
				desc.BackgroundTransparency = 1
				desc.FontFace = ShdUiTheme.Fonts.Body
				desc.TextSize = 13
				desc.TextWrapped = true
				desc.TextXAlignment = Enum.TextXAlignment.Left
				desc.TextYAlignment = Enum.TextYAlignment.Top
				desc.TextColor3 = ShdUiTheme.Colors.TextSecondary
				desc.Text = if def.OriginHint and def.OriginHint ~= "" then ("Source: " .. def.OriginHint)
					else def.Description
				desc.Parent = row

				local sellBtn = Instance.new("TextButton")
				sellBtn.AnchorPoint = Vector2.new(1, 0.5)
				sellBtn.Position = UDim2.new(1, -8, 0.5, 0)
				sellBtn.Size = UDim2.fromOffset(134, 44)
				sellBtn.BackgroundColor3 = if inShelter and securedCnt > 0 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
				sellBtn.BorderSizePixel = 0
				sellBtn.FontFace = ShdUiTheme.Fonts.Heavy
				sellBtn.TextSize = 14
				sellBtn.TextColor3 = if inShelter and securedCnt > 0 then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextSecondary
				sellBtn.Text = if inShelter and securedCnt > 0
					then string.format("SELL +%d G", def.SellGold)
					else string.format("%d G (SHELTER)", def.SellGold)
				sellBtn.AutoButtonColor = false
				sellBtn.Parent = row

				local chosenMat = matId
				sellBtn.Activated:Connect(function()
					if self.SurvivalRemotes then
						self.SurvivalRemotes.BackpackAction:FireServer("SellLoot", chosenMat, 1)
					end
				end)
			end
		end

		if shown == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, -8, 0, 66)
			empty.BackgroundTransparency = 1
			empty.FontFace = ShdUiTheme.Fonts.Body
			empty.TextSize = 14
			empty.TextWrapped = true
			empty.TextXAlignment = Enum.TextXAlignment.Left
			empty.TextColor3 = ShdUiTheme.Colors.TextSecondary
			empty.Text = "Your Locker is empty. Bring materials back to the shelter and they are stored here."
			empty.Parent = self.BagContentScroll
		end
	else
		self.BagZoneHintLbl.Text = if self.IsTouch then "" else "Hotbar weapons, worn armor and ammo do not use bag slots."
		self.BagZoneHintLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		if self.SurvivalRemotes then
			ShdBagGrid.Render(self.BagContentScroll, bag, self.SurvivalRemotes, if self.IsTouch then 3 else 5, self.IsTouch, function()
				if self.IsTerminalOpen then
					self:_refreshBackpackPane()
				end
			end)
		end
	end
end

function LimbHUD:_refreshStatsPane()
	local snap = self.MasteryData
	local sp = snap.StatPointsAvailable or 0
	local totalSp = snap.StatPointsTotal or 5
	local lv = snap.AgentLevel or 1
	local xp = snap.AgentXp or 0
	local nextXp = math.max(1, snap.AgentNextXp or 120)
	local inShelter = isInSafeShelter()
	local rawGold = localPlayer:GetAttribute(ATTR.GoldBalance)
	local gold = if typeof(rawGold) == "number" then math.floor(rawGold) else 0
	local respecCost = MasteryConfig.RespecGoldCost

	self.StatsLevelLbl.Text = string.format("Level %d", lv)
	self.StatsXpLbl.Text = string.format("%d / %d XP to the next level", xp, nextXp)
	self.StatsXpFill.Size = UDim2.fromScale(math.clamp(xp / nextXp, 0, 1), 1)
	self.StatsSpBadgeLbl.Text = if sp == 1 then "1 point to spend" else string.format("%d points to spend", sp)
	self.StatsSpBadgeLbl.TextColor3 = if sp > 0 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextSecondary
	self.StatsZoneRuleLbl.Text = if inShelter
		then string.format("Points above %d in one stat give less.", MasteryConfig.SoftCapThreshold)
		else "You can spend points anywhere."
	self.StatsZoneRuleLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary

	if self.TabNavs.Stats then
		self.TabNavs.Stats.TagLbl.Text = if sp > 0 then string.format("%d to spend", sp) else string.format("Level %d", lv)
	end
	if self.ScoreLevelLbl then
		self.ScoreLevelLbl.Text = string.format("LV %02d", lv)
	end
	if self.ScoreXpLbl then
		if snap.AgentLevel >= MasteryConfig.MaxAgentLevel then
			self.ScoreXpLbl.Text = "XP MAX"
		else
			local pctInt = math.floor(math.clamp(xp / nextXp, 0, 1) * 100 + 0.5)
			self.ScoreXpLbl.Text = string.format("XP %d / %d (%d%%)", xp, nextXp, pctInt)
		end
	end
	if self.ScoreXpBar then
		local ratio = if snap.AgentLevel >= MasteryConfig.MaxAgentLevel then 1 else math.clamp(xp / nextXp, 0, 1)
		self.ScoreXpBar.SetRatio(ratio, Color3.fromRGB(242, 169, 34))
	end

	local spentTotal = 0
	local stats = snap.Stats or MasteryConfig.CreateDefaultStats()
	for _, statId in MasteryConfig.StatOrder do
		local pts = (stats :: any)[statId] or 0
		spentTotal += pts
		local w = self.StatRowWidgets[statId]
		local def = MasteryConfig.StatDefinitions[statId]
		if w and def then
			local isSelected = self.SelectedStatId == statId
			w.ValueLbl.Text = string.format("%d/%d", pts, def.MaxPoints)
			w.ValueLbl.TextColor3 = if pts >= def.MaxPoints
				then ShdUiTheme.Colors.SafeEmerald
				elseif pts > MasteryConfig.SoftCapThreshold then ShdUiTheme.Colors.AmberWarning
				else ShdUiTheme.Colors.TextPrimary
			w.SummaryLbl.Text = if pts > 0 then formatStatLiveBonus(statId, pts) else ("Each point: " .. formatStatLiveBonus(statId, 1))
			w.SummaryLbl.TextColor3 = if pts > 0 then ShdUiTheme.Colors.SafeEmerald else ShdUiTheme.Colors.TextSecondary
			w.ProgressFill.Size = UDim2.fromScale(math.clamp(pts / math.max(1, def.MaxPoints), 0, 1), 1)
			w.ProgressFill.BackgroundColor3 = if pts >= def.MaxPoints
				then ShdUiTheme.Colors.SafeEmerald
				elseif pts > MasteryConfig.SoftCapThreshold then ShdUiTheme.Colors.AmberWarning
				else ShdUiTheme.Colors.SignalOrange
			w.SoftCapTag.Text = if pts > MasteryConfig.SoftCapThreshold then "SOFT CAP" else ""
			w.RowStroke.Color = ShdUiTheme.Colors.HairlineBright
			w.RowStroke.Transparency = if isSelected then 0.3 else 0.85

			local canAdd = sp > 0 and pts < def.MaxPoints
			-- Eight solid orange blocks would shout over the numbers, so only the sign is orange
			w.PlusBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
			w.PlusBtn.BackgroundTransparency = if canAdd then 0 else 0.5
			ShdIcons.SetColor(w.PlusIcon, if canAdd then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.Hairline)
		end
	end

	-- Refresh Breakpoint Inspector Card for the selected stat
	local selId = self.SelectedStatId or "VIT"
	local selDef = MasteryConfig.StatDefinitions[selId]
	local selPts = (stats :: any)[selId] or 0
	local bps = (MasteryConfig.StatBreakpoints :: { [string]: { MasteryConfig.StatBreakpointDef } })[selId]
	if self.StatsBpTitleLbl and selDef then
		self.StatsBpTitleLbl.Text = string.format("%s BONUSES", string.upper(selDef.DisplayName))
		local card = self.StatsBpTitleLbl.Parent :: Frame
		-- On phones the card opens right under the chosen stat
		card.LayoutOrder = (table.find(MasteryConfig.StatOrder, self.SelectedStatId) or 0) * 10 + 1
	end
	if bps and self.StatsBpLines then
		for idx, line in self.StatsBpLines do
			local bp = bps[idx]
			if bp then
				local unlocked = selPts >= bp.Threshold
				line.Text = string.format("%d points: %s. %s", bp.Threshold, bp.Title, bp.Description)
				line.TextColor3 = if unlocked then ShdUiTheme.Colors.SafeEmerald else ShdUiTheme.Colors.TextMuted
			else
				line.Text = ""
			end
		end
	end

	local hasGold = gold >= respecCost
	local canReset = inShelter and spentTotal > 0 and hasGold
	self.StatsResetBtn.Text = if not inShelter
		then string.format("Reset all stats in the shelter for %d gold", respecCost)
		elseif spentTotal <= 0 then "No points spent yet"
		elseif not hasGold then string.format("Reset costs %d gold. You have %d.", respecCost, gold)
		else string.format("Reset all stats for %d gold", respecCost)
	self.StatsResetBtn.BackgroundColor3 = if canReset then Color3.fromRGB(36, 20, 22) else ShdUiTheme.Colors.SurfaceAlt
	self.StatsResetBtn.TextColor3 = if canReset then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.TextMuted
	self.StatsResetStroke.Color = if canReset then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.Hairline
end

function LimbHUD:_refreshMasteryPane()
	local snap = self.MasteryData
	local activePerks = snap.ActivePerks or {}
	local inShelter = isInSafeShelter()

	if self.TabNavs.Mastery then
		self.TabNavs.Mastery.TagLbl.Text = string.format("%d to spend", snap.MasteryPointsAvailable or 0)
	end

	ShdMasteryWeb.Render(self.MasteryPane, snap, inShelter, self.IsTouch, self.SurvivalRemotes, function()
		self:_refreshMasteryPane()
	end)
	return
end

function LimbHUD:_legacyUnusedMasteryPaneRefresh()
	local snap = self.MasteryData
	local activePerks = snap.ActivePerks or {}
	local inShelter = isInSafeShelter()

	if self.TabNavs.Mastery then
		self.TabNavs.Mastery.TagLbl.Text = string.format("%d/%d", #activePerks, MasteryConfig.MaxActivePerks)
	end

	local activeNames: { string } = {}
	for _, pid in activePerks do
		local d = (MasteryConfig.Perks :: { [string]: MasteryConfig.PerkDefinition })[pid]
		table.insert(activeNames, if d then d.DisplayName else pid)
	end
	local eqSuffix = if #activeNames > 0 then (" (" .. table.concat(activeNames, " + ") .. ")") else ""
	self.MasteryEquippedSummaryLbl.Text = string.format("ACTIVE PERKS %d/%d%s", #activePerks, MasteryConfig.MaxActivePerks, eqSuffix)
	self.MasteryShelterRuleLbl.Text = if inShelter then "SAFE SHELTER: EQUIP READY" else "RETURN TO SHELTER TO SWAP"
	self.MasteryShelterRuleLbl.TextColor3 = if inShelter then ShdUiTheme.Colors.SafeEmerald else ShdUiTheme.Colors.SignalOrange

	if self.IsTouch then
		for track, pair in self.MasteryMobileTrackBtns do
			local sel = (track == self.SelectedMobileTrack)
			pair.Btn.BackgroundColor3 = if sel then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
			pair.Btn.TextColor3 = if sel then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
			pair.Stroke.Color = if sel then ShdUiTheme.Colors.OrangeGlow else ShdUiTheme.Colors.HairlineBright
		end

		local mobScroll = self.MasteryMobileScroll
		if mobScroll then
			clearDynamicChildren(mobScroll)
			local track = self.SelectedMobileTrack
			local prog = snap.Tracks[track]
			local lv = if prog then prog.Level else 1
			local xp = if prog then prog.Xp else 0
			local nextXp = if prog and prog.NextLevelXp > 0 then prog.NextLevelXp else 100

			local trHdr = Instance.new("TextLabel")
			trHdr.Size = UDim2.new(1, -4, 0, 22)
			trHdr.BackgroundTransparency = 1
			trHdr.FontFace = ShdUiTheme.Fonts.Heavy
			trHdr.TextSize = 14
			trHdr.TextXAlignment = Enum.TextXAlignment.Left
			trHdr.TextColor3 = ShdUiTheme.Colors.SignalOrange
			trHdr.Text = string.format("%s DISCIPLINE - LV %02d (%d / %d XP)", string.upper(track), lv, xp, nextXp)
			trHdr.LayoutOrder = 0
			trHdr.Parent = mobScroll

			local branch = (MasteryConfig.TreeByTrack :: { [MasteryTrack]: { string } })[track]
			for idx, perkId in branch do
				local def = (MasteryConfig.Perks :: { [string]: MasteryConfig.PerkDefinition })[perkId]
				if def then
					local isEquipped = table.find(activePerks, perkId) ~= nil
					local isUnlocked = lv >= def.UnlockLevel

					local card = Instance.new("Frame")
					card.Size = UDim2.new(1, -4, 0, 92)
					card.BackgroundColor3 = ShdUiTheme.Colors.Surface
					card.BackgroundTransparency = 0.05
					card.BorderSizePixel = 0
					card.LayoutOrder = idx
					card.Parent = mobScroll
					ShdUiTheme.AddStroke(
						card,
						if isEquipped then ShdUiTheme.Colors.SignalOrange elseif isUnlocked then ShdUiTheme.Colors.SafeEmerald else ShdUiTheme.Colors.Hairline,
						1.4,
						if isEquipped then 0.0 else 0.35
					)

					local tLbl = Instance.new("TextLabel")
					tLbl.Position = UDim2.fromOffset(10, 6)
					tLbl.Size = UDim2.new(1, -138, 0, 20)
					tLbl.BackgroundTransparency = 1
					tLbl.FontFace = ShdUiTheme.Fonts.Heavy
					tLbl.TextSize = 15
					tLbl.TextXAlignment = Enum.TextXAlignment.Left
					tLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
					tLbl.Text = string.format("[T%d] %s", def.Tier, def.DisplayName)
					tLbl.Parent = card

					local dLbl = Instance.new("TextLabel")
					dLbl.Position = UDim2.fromOffset(10, 28)
					dLbl.Size = UDim2.new(1, -138, 0, 56)
					dLbl.BackgroundTransparency = 1
					dLbl.FontFace = ShdUiTheme.Fonts.Body
					dLbl.TextSize = 14
					dLbl.TextWrapped = true
					dLbl.TextXAlignment = Enum.TextXAlignment.Left
					dLbl.TextYAlignment = Enum.TextYAlignment.Top
					dLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
					dLbl.Text = def.Description
					dLbl.Parent = card

					local eqB = Instance.new("TextButton")
					eqB.AnchorPoint = Vector2.new(1, 0.5)
					eqB.Position = UDim2.new(1, -8, 0.5, 0)
					eqB.Size = UDim2.fromOffset(118, 46)
					eqB.BorderSizePixel = 0
					eqB.FontFace = ShdUiTheme.Fonts.Heavy
					eqB.TextSize = 14
					eqB.AutoButtonColor = false
					eqB.Parent = card

					if isEquipped then
						eqB.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						eqB.TextColor3 = ShdUiTheme.Colors.OrangeInk
						eqB.Text = "ACTIVE (TAP OFF)"
					elseif isUnlocked then
						eqB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
						eqB.TextColor3 = ShdUiTheme.Colors.SafeEmerald
						eqB.Text = "EQUIP PERK"
					else
						eqB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
						eqB.TextColor3 = ShdUiTheme.Colors.TextMuted
						eqB.Text = string.format("LOCKED LV %d", def.UnlockLevel)
					end

					local chosenPerk = perkId
					eqB.Activated:Connect(function()
						self:_togglePerkEquip(chosenPerk)
					end)
				end
			end
		end
	else
		for _, track in MasteryConfig.TrackList do
			local prog = snap.Tracks[track]
			local lv = if prog then prog.Level else 1
			local xp = if prog then prog.Xp else 0
			local nextXp = if prog and prog.NextLevelXp > 0 then prog.NextLevelXp else 100
			local lvLbl = self.MasteryTrackLevels[track]
			local bar = self.MasteryTrackBars[track]
			if lvLbl then
				lvLbl.Text = string.format("LV %02d | %d/%d", lv, xp, nextXp)
			end
			if bar then
				bar.Size = UDim2.fromScale(math.clamp(xp / nextXp, 0, 1), 1)
			end

			local branch = (MasteryConfig.TreeByTrack :: { [MasteryTrack]: { string } })[track]
			for _, perkId in branch do
				local node = self.TreeNodes[perkId]
				local def = (MasteryConfig.Perks :: { [string]: MasteryConfig.PerkDefinition })[perkId]
				if node and def then
					local isEquipped = table.find(activePerks, perkId) ~= nil
					local isUnlocked = lv >= def.UnlockLevel
					local isSelected = (self.SelectedPerkId == perkId)

					if node.ConnLineAbove then
						node.ConnLineAbove.BackgroundColor3 = if isUnlocked
							then ShdUiTheme.Colors.SignalOrange
							else ShdUiTheme.Colors.Hairline
						node.ConnLineAbove.BackgroundTransparency = if isUnlocked then 0.05 else 0.55
					end

					if isEquipped then
						node.Btn.BackgroundColor3 = Color3.fromRGB(36, 24, 12)
						node.Accent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						node.StateLbl.Text = "ACTIVE PERK"
						node.StateLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
						node.NameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
					elseif isUnlocked then
						node.Btn.BackgroundColor3 = ShdUiTheme.Colors.Surface
						node.Accent.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
						node.StateLbl.Text = "UNLOCKED"
						node.StateLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
						node.NameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
					else
						node.Btn.BackgroundColor3 = Color3.fromRGB(13, 14, 16)
						node.Accent.BackgroundColor3 = ShdUiTheme.Colors.Hairline
						node.StateLbl.Text = string.format("REQ LV %d", def.UnlockLevel)
						node.StateLbl.TextColor3 = ShdUiTheme.Colors.TextMuted
						node.NameLbl.TextColor3 = ShdUiTheme.Colors.TextMuted
					end

					node.Stroke.Color = if isSelected
						then ShdUiTheme.Colors.OrangeGlow
						elseif isEquipped then ShdUiTheme.Colors.SignalOrange
						elseif isUnlocked then ShdUiTheme.Colors.HairlineBright
						else ShdUiTheme.Colors.Hairline
					node.Stroke.Thickness = if isSelected then 2.0 else 1.2
					node.Stroke.Transparency = if isSelected or isEquipped then 0.0 else 0.40
				end
			end
		end

		local selDef = (MasteryConfig.Perks :: { [string]: MasteryConfig.PerkDefinition })[self.SelectedPerkId]
		if selDef and self.InspectorTitleLbl and self.InspectorMetaLbl and self.InspectorDescLbl and self.InspectorActionBtn and self.InspectorActionStroke then
			local prog = snap.Tracks[selDef.Track]
			local lv = if prog then prog.Level else 1
			local isEquipped = table.find(activePerks, selDef.Id) ~= nil
			local isUnlocked = lv >= selDef.UnlockLevel

			self.InspectorTitleLbl.Text = selDef.DisplayName
			self.InspectorMetaLbl.Text = string.format("%s - TIER %d (UNLOCK LV %d)", string.upper(selDef.Track), selDef.Tier, selDef.UnlockLevel)
			self.InspectorDescLbl.Text = selDef.Description

			if isEquipped then
				self.InspectorActionBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
				self.InspectorActionBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
				self.InspectorActionBtn.Text = if inShelter then "UNEQUIP PERK" else "ACTIVE (SWAP IN SHELTER)"
				self.InspectorActionStroke.Color = ShdUiTheme.Colors.SignalOrange
			elseif isUnlocked then
				self.InspectorActionBtn.BackgroundColor3 = if inShelter then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
				self.InspectorActionBtn.TextColor3 = if inShelter then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextSecondary
				self.InspectorActionBtn.Text = if inShelter then "EQUIP PERK" else "EQUIP IN SAFE SHELTER"
				self.InspectorActionStroke.Color = if inShelter then ShdUiTheme.Colors.OrangeGlow else ShdUiTheme.Colors.HairlineBright
			else
				self.InspectorActionBtn.BackgroundColor3 = ShdUiTheme.Colors.Surface
				self.InspectorActionBtn.TextColor3 = ShdUiTheme.Colors.TextMuted
				self.InspectorActionBtn.Text = string.format("LOCKED (%s LV %d)", string.upper(selDef.Track), selDef.UnlockLevel)
				self.InspectorActionStroke.Color = ShdUiTheme.Colors.Hairline
			end
		end
	end
end

function LimbHUD:_refreshSquadPane()
	local partyHud = self.PartyHud
	local snap: PartyConfig.PartyStateSnapshot = if partyHud
		then partyHud:GetSnapshot()
		else { PartyId = "", LeaderUserId = 0, Members = {} }
	local pendingInv = if partyHud then partyHud:GetPendingInvite() else nil
	local inParty = snap.PartyId ~= "" and #snap.Members >= 2
	local memberCount = if inParty then #snap.Members else 1

	if self.TabNavs.Squad then
		self.TabNavs.Squad.TagLbl.Text = if pendingInv
			then "New invite"
			elseif inParty then string.format("%d of %d", memberCount, PartyConfig.MaxMembers)
			else "Solo"
		if self.ActiveTab ~= "Squad" then
			self.TabNavs.Squad.TagLbl.TextColor3 = if pendingInv or inParty then SQUAD_CYAN else ShdUiTheme.Colors.TextSecondary
		end
	end

	if not self.IsTerminalOpen then
		return
	end

	self.SquadCountBadgeLbl.Text = string.format("%d of %d players", memberCount, PartyConfig.MaxMembers)
	self.SquadCountBadgeLbl.TextColor3 = if inParty then SQUAD_CYAN else ShdUiTheme.Colors.TextSecondary

	clearDynamicChildren(self.SquadContentScroll)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	-- 1. Pending Incoming Invite Card (44px ACCEPT / DECLINE)
	if pendingInv and partyHud then
		local invCard = Instance.new("Frame")
		invCard.Name = "PendingSquadInviteCard"
		invCard.Size = UDim2.new(1, -4, 0, 96)
		invCard.BackgroundColor3 = Color3.fromRGB(18, 19, 21)
		invCard.BackgroundTransparency = 0.04
		invCard.BorderSizePixel = 0
		invCard.LayoutOrder = nextOrder()
		invCard.Parent = self.SquadContentScroll
		ShdUiTheme.AddStroke(invCard, SQUAD_CYAN, 1.4, 0.10)
		ShdUiTheme.AddLeftAccent(invCard, SQUAD_CYAN, 3)

		local hL = Instance.new("TextLabel")
		hL.Position = UDim2.fromOffset(12, 6)
		hL.Size = UDim2.new(1, -24, 0, 18)
		hL.BackgroundTransparency = 1
		hL.FontFace = ShdUiTheme.Fonts.Mono
		hL.TextSize = 13
		hL.TextXAlignment = Enum.TextXAlignment.Left
		hL.TextColor3 = SQUAD_CYAN
		hL.Text = "INCOMING SQUAD INVITE"
		hL.Parent = invCard

		local fL = Instance.new("TextLabel")
		fL.Position = UDim2.fromOffset(12, 24)
		fL.Size = UDim2.new(1, -24, 0, 18)
		fL.BackgroundTransparency = 1
		fL.FontFace = ShdUiTheme.Fonts.Heavy
		fL.TextSize = 14
		fL.TextXAlignment = Enum.TextXAlignment.Left
		fL.TextTruncate = Enum.TextTruncate.AtEnd
		fL.TextColor3 = ShdUiTheme.Colors.TextPrimary
		fL.Text = string.format("%s (@%s) | %d/%d MEMBERS", pendingInv.InviterDisplayName, pendingInv.InviterName, pendingInv.MemberCount, PartyConfig.MaxMembers)
		fL.Parent = invCard

		local accB = Instance.new("TextButton")
		accB.Name = "SquadAcceptInviteBtn"
		accB.Position = UDim2.fromOffset(12, 46)
		accB.Size = UDim2.new(0.5, -16, 0, 44)
		accB.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
		accB.BorderSizePixel = 0
		accB.FontFace = ShdUiTheme.Fonts.Heavy
		accB.TextSize = 14
		accB.TextColor3 = Color3.fromRGB(12, 13, 15)
		accB.Text = "ACCEPT INVITE"
		accB.Parent = invCard

		local decB = Instance.new("TextButton")
		decB.Name = "SquadDeclineInviteBtn"
		decB.Position = UDim2.new(0.5, 4, 0, 46)
		decB.Size = UDim2.new(0.5, -16, 0, 44)
		decB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
		decB.BorderSizePixel = 0
		decB.FontFace = ShdUiTheme.Fonts.Heavy
		decB.TextSize = 14
		decB.TextColor3 = ShdUiTheme.Colors.TextPrimary
		decB.Text = "DECLINE"
		decB.Parent = invCard
		ShdUiTheme.AddStroke(decB, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

		local invUid = pendingInv.InviterUserId
		accB.Activated:Connect(function()
			partyHud:AcceptInvite(invUid)
		end)
		decB.Activated:Connect(function()
			partyHud:DeclineInvite(invUid)
		end)
	end

	-- 2. Current Squad Roster Section
	local rosterHdr = Instance.new("TextLabel")
	rosterHdr.Size = UDim2.new(1, -4, 0, 20)
	rosterHdr.BackgroundTransparency = 1
	rosterHdr.FontFace = ShdUiTheme.Fonts.Heavy
	rosterHdr.TextSize = 14
	rosterHdr.TextXAlignment = Enum.TextXAlignment.Left
	rosterHdr.TextColor3 = ShdUiTheme.Colors.TextPrimary
	rosterHdr.Text = "MEMBERS"
	rosterHdr.LayoutOrder = nextOrder()
	rosterHdr.Parent = self.SquadContentScroll

	local memberSet: { [number]: boolean } = {}
	if not inParty then
		local soloCard = Instance.new("Frame")
		soloCard.Size = UDim2.new(1, -4, 0, 58)
		soloCard.BackgroundColor3 = ShdUiTheme.Colors.Surface
		soloCard.BackgroundTransparency = 0.08
		soloCard.BorderSizePixel = 0
		soloCard.LayoutOrder = nextOrder()
		soloCard.Parent = self.SquadContentScroll
		ShdUiTheme.AddStroke(soloCard, ShdUiTheme.Colors.HairlineBright, 1, 0.42)

		local soloLbl = Instance.new("TextLabel")
		soloLbl.Position = UDim2.fromOffset(10, 6)
		soloLbl.Size = UDim2.new(1, -20, 1, -12)
		soloLbl.BackgroundTransparency = 1
		soloLbl.FontFace = ShdUiTheme.Fonts.Body
		soloLbl.TextSize = 14
		soloLbl.TextWrapped = true
		soloLbl.TextXAlignment = Enum.TextXAlignment.Left
		soloLbl.TextYAlignment = Enum.TextYAlignment.Center
		soloLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		soloLbl.Text = "You are playing alone. Invite someone below to team up."
		soloLbl.Parent = soloCard
	else
		local amLeader = (snap.LeaderUserId == localPlayer.UserId)
		for _, m in snap.Members do
			memberSet[m.UserId] = true
			local isMe = (m.UserId == localPlayer.UserId)
			local row = Instance.new("Frame")
			row.Name = "SquadMember_" .. tostring(m.UserId)
			row.Size = UDim2.new(1, -4, 0, 56)
			row.BackgroundColor3 = ShdUiTheme.Colors.Surface
			row.BackgroundTransparency = 0.06
			row.BorderSizePixel = 0
			row.LayoutOrder = nextOrder()
			row.Parent = self.SquadContentScroll
			ShdUiTheme.AddStroke(row, if m.IsLeader then ShdUiTheme.Colors.SignalOrange else SQUAD_CYAN, 1, 0.32)

			local nmL = Instance.new("TextLabel")
			nmL.Position = UDim2.fromOffset(10, 7)
			nmL.Size = UDim2.new(1, -120, 0, 20)
			nmL.BackgroundTransparency = 1
			nmL.FontFace = ShdUiTheme.Fonts.Heavy
			nmL.TextSize = 14
			nmL.TextXAlignment = Enum.TextXAlignment.Left
			nmL.TextTruncate = Enum.TextTruncate.AtEnd
			nmL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			nmL.Text = string.format("%s %s%s", if m.IsLeader then "[LDR]" else "[ALLY]", m.DisplayName, if isMe then " (YOU)" else "")
			nmL.Parent = row

			local mPlr: Player? = nil
			for _, candPlr in Players:GetPlayers() do
				if candPlr.UserId == m.UserId then
					mPlr = candPlr
					break
				end
			end
			local mChar = if mPlr then mPlr.Character else nil
			local rawZone = if mChar then mChar:GetAttribute(ATTR.CurrentZone) else nil
			local zDef = ZoneConfig.GetZone(if typeof(rawZone) == "string" then rawZone else "SafeShelter")
			local downedState = if mChar then mChar:GetAttribute(ATTR.DownedState) else nil
			local isDowned = mChar ~= nil
				and (
					(typeof(downedState) == "string" and downedState ~= "" and downedState ~= "None")
					or mChar:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				)
			local vitPct = 100
			if mChar then
				local ratioAttr = mChar:GetAttribute(LimbConfig.VitalityRatioAttribute)
				local hum = mChar:FindFirstChildOfClass("Humanoid")
				local ratio = if typeof(ratioAttr) == "number" and ratioAttr == ratioAttr
					then math.clamp(ratioAttr, 0.0, 1.0)
					elseif hum and hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0.0, 1.0)
					else 1.0
				vitPct = math.clamp(math.floor(ratio * 100.0 + 0.5), 0, 100)
			end

			local subL = Instance.new("TextLabel")
			subL.Position = UDim2.fromOffset(10, 28)
			subL.Size = UDim2.new(1, -120, 0, 18)
			subL.BackgroundTransparency = 1
			subL.FontFace = ShdUiTheme.Fonts.Body
			subL.TextSize = 13
			subL.TextXAlignment = Enum.TextXAlignment.Left
			subL.TextTruncate = Enum.TextTruncate.AtEnd
			subL.TextColor3 = if isDowned then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SafeEmerald
			subL.Text = if isDowned
				then string.format("@%s | %s | DOWNED", m.Name, zDef.ShortLabel)
				else string.format("@%s | %s | HP %d%% | FF: OFF", m.Name, zDef.ShortLabel, vitPct)
			subL.Parent = row

			if isMe and partyHud then
				local leaveB = Instance.new("TextButton")
				leaveB.Name = "LeaveSquadBtn"
				leaveB.AnchorPoint = Vector2.new(1, 0.5)
				leaveB.Position = UDim2.new(1, -8, 0.5, 0)
				leaveB.Size = UDim2.fromOffset(96, 44)
				leaveB.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
				leaveB.BorderSizePixel = 0
				leaveB.FontFace = ShdUiTheme.Fonts.Heavy
				leaveB.TextSize = 14
				leaveB.TextColor3 = ShdUiTheme.Colors.TextPrimary
				leaveB.Text = "LEAVE"
				leaveB.Parent = row
				ShdUiTheme.AddStroke(leaveB, ShdUiTheme.Colors.CriticalRed, 1.2, 0.16)
				leaveB.Activated:Connect(function()
					partyHud:LeaveParty()
				end)
			elseif amLeader and partyHud then
				local kickB = Instance.new("TextButton")
				kickB.Name = "KickMemberBtn_" .. tostring(m.UserId)
				kickB.AnchorPoint = Vector2.new(1, 0.5)
				kickB.Position = UDim2.new(1, -8, 0.5, 0)
				kickB.Size = UDim2.fromOffset(88, 44)
				kickB.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
				kickB.BorderSizePixel = 0
				kickB.FontFace = ShdUiTheme.Fonts.Heavy
				kickB.TextSize = 14
				kickB.TextColor3 = ShdUiTheme.Colors.CriticalRed
				kickB.Text = "KICK"
				kickB.Parent = row
				ShdUiTheme.AddStroke(kickB, ShdUiTheme.Colors.CriticalRed, 1, 0.35)
				local targetUid = m.UserId
				kickB.Activated:Connect(function()
					partyHud:KickMember(targetUid)
				end)
			end
		end
	end

	-- 3. Online Server Agents Section (44px + INVITE button)
	local srvHdr = Instance.new("TextLabel")
	srvHdr.Size = UDim2.new(1, -4, 0, 20)
	srvHdr.BackgroundTransparency = 1
	srvHdr.FontFace = ShdUiTheme.Fonts.Heavy
	srvHdr.TextSize = 14
	srvHdr.TextXAlignment = Enum.TextXAlignment.Left
	srvHdr.TextColor3 = ShdUiTheme.Colors.TextPrimary
	srvHdr.Text = "PLAYERS IN THIS SERVER"
	srvHdr.LayoutOrder = nextOrder()
	srvHdr.Parent = self.SquadContentScroll

	local candidates: { Player } = {}
	for _, plr in Players:GetPlayers() do
		if plr ~= localPlayer and not memberSet[plr.UserId] then
			table.insert(candidates, plr)
		end
	end

	local squadFull = inParty and (#snap.Members >= PartyConfig.MaxMembers)
	if #candidates == 0 then
		local emptyCard = Instance.new("Frame")
		emptyCard.Size = UDim2.new(1, -4, 0, 56)
		emptyCard.BackgroundColor3 = ShdUiTheme.Colors.Surface
		emptyCard.BackgroundTransparency = 0.08
		emptyCard.BorderSizePixel = 0
		emptyCard.LayoutOrder = nextOrder()
		emptyCard.Parent = self.SquadContentScroll
		ShdUiTheme.AddStroke(emptyCard, ShdUiTheme.Colors.HairlineBright, 1, 0.42)

		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Position = UDim2.fromOffset(10, 6)
		emptyLbl.Size = UDim2.new(1, -20, 1, -12)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.FontFace = ShdUiTheme.Fonts.Body
		emptyLbl.TextSize = 14
		emptyLbl.TextWrapped = true
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
		emptyLbl.TextYAlignment = Enum.TextYAlignment.Center
		emptyLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		emptyLbl.Text = if inParty
			then "All connected server agents are already in your squad."
			else "No other players in this server right now."
		emptyLbl.Parent = emptyCard
	else
		for _, plr in candidates do
			local row = Instance.new("Frame")
			row.Name = "InviteCandidate_" .. tostring(plr.UserId)
			row.Size = UDim2.new(1, -4, 0, 56)
			row.BackgroundColor3 = ShdUiTheme.Colors.Surface
			row.BackgroundTransparency = 0.06
			row.BorderSizePixel = 0
			row.LayoutOrder = nextOrder()
			row.Parent = self.SquadContentScroll
			ShdUiTheme.AddStroke(row, ShdUiTheme.Colors.HairlineBright, 1, 0.38)

			local nmL = Instance.new("TextLabel")
			nmL.Position = UDim2.fromOffset(10, 7)
			nmL.Size = UDim2.new(1, -126, 0, 20)
			nmL.BackgroundTransparency = 1
			nmL.FontFace = ShdUiTheme.Fonts.Heavy
			nmL.TextSize = 14
			nmL.TextXAlignment = Enum.TextXAlignment.Left
			nmL.TextTruncate = Enum.TextTruncate.AtEnd
			nmL.TextColor3 = ShdUiTheme.Colors.TextPrimary
			nmL.Text = plr.DisplayName
			nmL.Parent = row

			local pChar = plr.Character
			local rawZone = if pChar then pChar:GetAttribute(ATTR.CurrentZone) else nil
			local zDef = ZoneConfig.GetZone(if typeof(rawZone) == "string" then rawZone else "SafeShelter")
			local subL = Instance.new("TextLabel")
			subL.Position = UDim2.fromOffset(10, 28)
			subL.Size = UDim2.new(1, -126, 0, 18)
			subL.BackgroundTransparency = 1
			subL.FontFace = ShdUiTheme.Fonts.Body
			subL.TextSize = 13
			subL.TextXAlignment = Enum.TextXAlignment.Left
			subL.TextTruncate = Enum.TextTruncate.AtEnd
			subL.TextColor3 = ShdUiTheme.Colors.TextSecondary
			subL.Text = string.format("@%s | %s", plr.Name, zDef.ShortLabel)
			subL.Parent = row

			local canInvite = (not squadFull) and (partyHud ~= nil)
			local invB = Instance.new("TextButton")
			invB.Name = "InviteAgentBtn_" .. tostring(plr.UserId)
			invB.AnchorPoint = Vector2.new(1, 0.5)
			invB.Position = UDim2.new(1, -8, 0.5, 0)
			invB.Size = UDim2.fromOffset(106, 44)
			invB.BackgroundColor3 = if canInvite then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
			invB.BorderSizePixel = 0
			invB.FontFace = ShdUiTheme.Fonts.Heavy
			invB.TextSize = 14
			invB.TextColor3 = if canInvite then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextMuted
			invB.Text = if squadFull then "FULL" elseif partyHud == nil then "SYNCING" else "+ INVITE"
			invB.AutoButtonColor = canInvite
			invB.Parent = row
			if canInvite and partyHud then
				local targetUid = plr.UserId
				invB.Activated:Connect(function()
					partyHud:SendInvite(targetUid)
				end)
			end
		end
	end
end

function LimbHUD:_refreshSettingsTelemetry()
	local fps = PerformanceTierClient.GetSmoothedFps()
	local ping = PerformanceTierClient.GetPingMs()
	local spec = PerformanceTierClient.GetSpec()

	self.SettingsFpsValLbl.Text = string.format("%d FPS", fps)
	self.SettingsFpsValLbl.TextColor3 = if fps >= 45
		then ShdUiTheme.Colors.SafeEmerald
		elseif fps >= 28 then ShdUiTheme.Colors.SignalOrange
		else ShdUiTheme.Colors.CriticalRed

	self.SettingsPingValLbl.Text = string.format("%d ms", ping)
	self.SettingsPingValLbl.TextColor3 = if ping <= 120
		then ShdUiTheme.Colors.TextPrimary
		elseif ping <= 220 then ShdUiTheme.Colors.SignalOrange
		else ShdUiTheme.Colors.CriticalRed

	self.SettingsHudModeValLbl.Text = spec.HudModeLabel
end

function LimbHUD:_refreshSettingsPane()
	local presetId = PerformanceTierClient.GetPresetId()
	local spec = PerformanceTierClient.GetSpec()

	if self.TabNavs.Settings then
		self.TabNavs.Settings.TagLbl.Text = presetId
	end

	if not self.IsTerminalOpen then
		return
	end

	for id, w in self.SettingsPresetWidgets do
		local active = (id == presetId)
		w.Btn.BackgroundColor3 = if active then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
		w.TitleLbl.TextColor3 = if active then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
		w.SubLbl.TextColor3 = if active then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextSecondary
		w.Stroke.Color = if active then ShdUiTheme.Colors.OrangeGlow else ShdUiTheme.Colors.HairlineBright
		w.Stroke.Transparency = if active then 0.0 else 0.38
	end

	self.SettingsPresetSummaryLbl.Text = spec.Summary

	local sensW = self.SettingsSteppers.Sensitivity
	if sensW then
		sensW.ValueLbl.Text = string.format("%d%%", PerformanceTierClient.GetLookSensitivityPct())
	end
	local cSfxW = self.SettingsSteppers.CombatSfx
	if cSfxW then
		cSfxW.ValueLbl.Text = string.format("%d%%", PerformanceTierClient.GetCombatSfxPct())
	end
	local aSfxW = self.SettingsSteppers.AmbienceSfx
	if aSfxW then
		aSfxW.ValueLbl.Text = string.format("%d%%", PerformanceTierClient.GetAmbienceSfxPct())
	end

	if self.SettingsGyroPanel then
		self.SettingsGyroPanel:SetTestActive(self.IsTerminalOpen and self.ActiveTab == "Settings")
		self.SettingsGyroPanel:Refresh()
	end
	self:_refreshSettingsTelemetry()
end

function LimbHUD:_refreshAll()
	local rawGold = localPlayer:GetAttribute(ATTR.GoldBalance)
	local gold = if typeof(rawGold) == "number" then math.max(0, math.floor(rawGold)) else 150
	if self.ScoreGoldLbl then
		self.ScoreGoldLbl.Text = string.format("%d G", gold)
	end

	self:_refreshArmorPane()
	self:_refreshBackpackPane()
	self:_refreshStatsPane()
	self:_refreshMasteryPane()
	self:_refreshSquadPane()
	self:_refreshSettingsPane()
end

function LimbHUD:_stepStage3D(dt: number)
	local safeDt = math.min(dt, 0.1)
	self.BlinkClock += safeDt
	local localChar = localPlayer.Character
	local localHum = if localChar then localChar:FindFirstChildOfClass("Humanoid") else nil
	if not localChar or not localHum or localHum.Health <= 0 then
		self:_closeImmediate()
		return
	end
	if self.IsTerminalOpen and not self.IsDevMode then
		if isCharacterIncapacitated(localChar) then
			self:_closeImmediate()
			return
		end
	end

	if self.IsTerminalOpen then
		self.StageProgress = math.min(1.0, self.StageProgress + safeDt / 0.40)
	else
		self.StageProgress = math.max(0.0, self.StageProgress - safeDt / 0.30)
		if self.StageProgress <= 0.0001 then
			self.StageProgress = 0.0
			localPlayer:SetAttribute("ShdStageViewMode", "Front")
			self.StageAtmosphere:SetActive(false, nil)
			return
		end
	end

	local p = self.StageProgress
	local eased = if p < 0.5 then (4.0 * p * p * p) else (1.0 - ((-2.0 * p + 2.0) ^ 3) * 0.5)
	local targetModel = self.ActiveTarget or localChar
	local cam = Workspace.CurrentCamera
	if not targetModel or not cam then
		return
	end

	self.StageAtmosphere:SetBlend(eased)
	self.StageAtmosphere:Step(safeDt, localChar)
	self:_stepLimbHighlights(targetModel)
	if self.IsTerminalOpen and self.ActiveTab == "Settings" then
		self.SettingsTelemetryAccum += safeDt
		if self.SettingsTelemetryAccum >= 0.25 then
			self.SettingsTelemetryAccum = 0.0
			self:_refreshSettingsTelemetry()
		end
	end
end

function LimbHUD:SetTarget(targetCharacter: Model?, state: CharacterLimbState?)
	self.ActiveTarget = targetCharacter
	if state then
		self.CurrentState = state
	end
	if self.IsTerminalOpen then
		self:_refreshArmorPane()
	end
end

function LimbHUD:SetRuntimeStatus(modeLabel: string, limpLabel: string)
	self.RuntimeModeLabel = modeLabel
	self.RuntimeLimpLabel = limpLabel
	if string.find(modeLabel, "FullRagdoll", 1, true) ~= nil and self.IsTerminalOpen and not self.IsDevMode then
		self:_closeImmediate()
		return
	end
	if self.IsTerminalOpen then
		self:_refreshArmorPane()
	end
end

function LimbHUD:UpdateState(state: CharacterLimbState, hitLimbName: LimbName?)
	self.CurrentState = state
	if hitLimbName then
		self.LastHitLimb = hitLimbName
		if
			self.IsTerminalOpen
			and not self.IsDevMode
			and (self.ActiveTarget == nil or self.ActiveTarget == localPlayer.Character)
		then
			self:Close()
			return
		end
	end

	if self.IsTerminalOpen then
		self:_refreshArmorPane()
	end
end

function LimbHUD:SetHoveredLimb(limbName: LimbName?)
	self.HoveredLimb = limbName
end

function LimbHUD:Destroy()
	if self.IsDestroyed then
		return
	end
	self:_closeImmediate()
	self.IsDestroyed = true
	pcall(function()
		RunService:UnbindFromRenderStep(self.RenderBindName)
	end)
	if self.PerfUnsub then
		self.PerfUnsub()
		self.PerfUnsub = nil
	end
	if self.PartyUnsub then
		self.PartyUnsub()
		self.PartyUnsub = nil
	end
	for _, conn in self.Connections do
		conn:Disconnect()
	end
	table.clear(self.Connections)
	if self.SettingsGyroPanel then
		self.SettingsGyroPanel:Destroy()
		self.SettingsGyroPanel = nil
	end
	self.StageAtmosphere:Destroy()
	self.HighlightFolder:Destroy()
	self.ScreenGui:Destroy()
end

return LimbHUD