--!strict

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local LimbHudPcLayout = require(script.Parent:WaitForChild("LimbHudPcLayout"))

type TerminalTabId = LimbHudPcLayout.TerminalTabId
type TabNavEntry = LimbHudPcLayout.TabNavEntry
type LimbLayoutSpec = LimbHudPcLayout.LimbLayoutSpec
type ShellNavCallbacks = LimbHudPcLayout.ShellNavCallbacks
type ShellNavResult = LimbHudPcLayout.ShellNavResult

local LimbHudMobileLayout = {}

LimbHudMobileLayout.Spec = {
	WorkspaceTransparency = 0.04,
	-- 0.92 keeps the 48px+ rows at or above a 44px touch target
	ContentScale = 0.92,
	ArmorHeaderTextSize = 15,
	ArmorSlotsGridHeight = 104,
	ArmorSlotRowHeight = 48,
	ArmorSlotNameTextSize = 13,
	ArmorListTop = 156,
	ArmorCardHeight = 98,
	BackpackLeftColWidth = 0.37,
	BackpackHeaderTextSize = 14,
	BackpackSlotRowHeight = 54,
	BackpackSlotNameTextSize = 13,
	ShowBackpackMoveTag = false,
	PouchCardHeight = 58,
	PouchCellStepY = 18,
	BackpackWeaponsTabLabel = "WEAPONS",
	BackpackItemsTabLabel = "ITEMS",
	BackpackTabTextSize = 12,
	BackpackEquipRowHeight = 54,
	BackpackEquipTextSize = 14,
	SquadTitleTextSize = 15,
	StatValueTextSize = 15,
	FormatBandageBtn = function(count: number): string
		return string.format("B BANDAGE (%d)", count)
	end,
	FormatSplintBtn = function(count: number): string
		return string.format("S SPLINT (%d)", count)
	end,
	FormatMedkitBtn = function(count: number): string
		return string.format("M MEDKIT (%d)", count)
	end,
	BleedPrompt = "ACTIVE BLEEDING // TAP B BANDAGE",
	FracturePrompt = "FRACTURE DETECTED // TAP S SPLINT",
	DamagePrompt = "TISSUE DAMAGE // TAP M MEDKIT",
	ResolveStageViewMode = function(tab: TerminalTabId): string
		if tab == "Body" or tab == "Stats" or tab == "Squad" or tab == "Settings" then
			return "MobileLeft"
		elseif tab == "Arsenal" then
			return "Backpack"
		end
		return "Front"
	end,
	ApplyWorkspaceBounds = function(workspaceFrame: Frame, tab: TerminalTabId, _safeTopY: number): string
		if tab == "Body" or tab == "Stats" or tab == "Squad" or tab == "Settings" then
			workspaceFrame.AnchorPoint = Vector2.new(1, 0)
			workspaceFrame.Position = UDim2.new(1, -10, 0, 64)
			workspaceFrame.Size = UDim2.new(0.61, -10, 1, -74)
			return "MobileLeft"
		elseif tab == "Arsenal" then
			workspaceFrame.AnchorPoint = Vector2.new(0, 0)
			workspaceFrame.Position = UDim2.fromOffset(10, 64)
			workspaceFrame.Size = UDim2.new(1, -20, 1, -74)
			return "Backpack"
		end
		workspaceFrame.AnchorPoint = Vector2.new(0, 0)
		workspaceFrame.Position = UDim2.fromOffset(10, 64)
		workspaceFrame.Size = UDim2.new(1, -20, 1, -74)
		return "Front"
	end,
} :: LimbLayoutSpec

function LimbHudMobileLayout.CreateShellNavigation(
	vigRoot: Frame,
	tabOrder: { TerminalTabId },
	_safeTopY: number,
	callbacks: ShellNavCallbacks
): ShellNavResult
	local tabNavs: { [TerminalTabId]: TabNavEntry } = {}

	local topBar = Instance.new("Frame")
	topBar.Name = "MobileStageTopBar"
	topBar.Position = UDim2.fromOffset(146, 6)
	topBar.Size = UDim2.new(1, -156, 0, 52)
	topBar.BackgroundColor3 = Color3.fromRGB(8, 12, 18)
	topBar.BackgroundTransparency = 0.05
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 12
	topBar.Parent = vigRoot
	ShdUiTheme.AddStroke(topBar, ShdUiTheme.Colors.HairlineBright, 1, 0.7)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "MobileCloseTerminalBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -4, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(58, 44)
	closeBtn.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
	closeBtn.BackgroundTransparency = 0.04
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = ShdUiTheme.Fonts.Heavy
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	closeBtn.Text = "[X]"
	closeBtn.ZIndex = 14
	closeBtn.Parent = topBar
	ShdUiTheme.AddStroke(closeBtn, ShdUiTheme.Colors.CriticalRed, 1.4, 0.08)
	closeBtn.Activated:Connect(callbacks.OnClose)

	local tabsHolder = Instance.new("Frame")
	tabsHolder.Position = UDim2.fromOffset(4, 4)
	tabsHolder.Size = UDim2.new(1, -70, 0, 44)
	tabsHolder.BackgroundTransparency = 1
	tabsHolder.ZIndex = 13
	tabsHolder.Parent = topBar

	local mobLabels: { [TerminalTabId]: string } = {
		Body = "ARM",
		Arsenal = "BAG",
		Stats = "STAT",
		Mastery = "TREE",
		Squad = "SQUAD",
		Settings = "SET",
	}
	local tabFrac = 1.0 / #tabOrder
	for idx, tabId in tabOrder do
		local btn = Instance.new("TextButton")
		btn.Name = "MobTab_" .. tabId
		btn.Position = UDim2.new((idx - 1) * tabFrac, 2, 0, 0)
		btn.Size = UDim2.new(tabFrac, -3, 1, 0)
		btn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
		btn.BackgroundTransparency = 0.14
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ZIndex = 14
		btn.Parent = tabsHolder
		local st = ShdUiTheme.AddStroke(btn, ShdUiTheme.Colors.HairlineBright, 1, 0.42)
		local topE, botE = ShdUiTheme.ApplyDivisionAmberBar(btn)

		local tLbl = Instance.new("TextLabel")
		tLbl.Position = UDim2.fromOffset(3, 0)
		tLbl.Size = UDim2.new(1, -6, 1, 0)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = ShdUiTheme.Fonts.Heavy
		tLbl.TextSize = 12
		tLbl.TextXAlignment = Enum.TextXAlignment.Center
		tLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		tLbl.Text = mobLabels[tabId]
		tLbl.ZIndex = 15
		tLbl.Parent = btn

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Visible = false
		tagLbl.Parent = btn

		tabNavs[tabId] = {
			Btn = btn,
			TitleLbl = tLbl,
			TagLbl = tagLbl,
			TopEdge = topE,
			BotEdge = botE,
			Stroke = st,
		}
		local chosen = tabId
		btn.Activated:Connect(function()
			callbacks.OnSelectTab(chosen)
		end)
	end

	return {
		MobileTopBar = topBar,
		LeftRail = nil,
		CloseTopBtn = closeBtn,
		TabNavs = tabNavs,
		TabPips = {},
		ScoreLevelLbl = nil,
		ScoreArmorLbl = nil,
		ScoreGoldLbl = nil,
		DirectiveTitleLbl = nil,
		DirectiveBodyLbl = nil,
		DevToggleBtn = nil,
	}
end

return LimbHudMobileLayout
