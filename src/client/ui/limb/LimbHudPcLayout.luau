--!strict

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

export type TerminalTabId = "Body" | "Arsenal" | "Stats" | "Mastery" | "Squad" | "Settings"

export type TabNavEntry = {
	Btn: TextButton,
	TitleLbl: TextLabel,
	TagLbl: TextLabel,
	TopEdge: Frame,
	BotEdge: Frame,
	Stroke: UIStroke,
}

export type LimbLayoutSpec = {
	WorkspaceTransparency: number,
	ContentScale: number,
	ArmorHeaderTextSize: number,
	ArmorSlotsGridHeight: number,
	ArmorSlotRowHeight: number,
	ArmorSlotNameTextSize: number,
	ArmorListTop: number,
	ArmorCardHeight: number,
	BackpackLeftColWidth: number,
	BackpackHeaderTextSize: number,
	BackpackSlotRowHeight: number,
	BackpackSlotNameTextSize: number,
	ShowBackpackMoveTag: boolean,
	PouchCardHeight: number,
	PouchCellStepY: number,
	BackpackWeaponsTabLabel: string,
	BackpackItemsTabLabel: string,
	BackpackTabTextSize: number,
	BackpackEquipRowHeight: number,
	BackpackEquipTextSize: number,
	SquadTitleTextSize: number,
	StatValueTextSize: number,
	FormatBandageBtn: (count: number) -> string,
	FormatSplintBtn: (count: number) -> string,
	FormatMedkitBtn: (count: number) -> string,
	BleedPrompt: string,
	FracturePrompt: string,
	DamagePrompt: string,
	ResolveStageViewMode: (tab: TerminalTabId) -> string,
	ApplyWorkspaceBounds: (workspaceFrame: Frame, tab: TerminalTabId, safeTopY: number) -> string,
}

export type ShellNavCallbacks = {
	OnSelectTab: (tab: TerminalTabId) -> (),
	OnCycleTab: (delta: number) -> (),
	OnClose: () -> (),
	OnToggleDev: () -> (),
}

export type ShellNavResult = {
	MobileTopBar: Frame?,
	LeftRail: Frame?,
	CloseTopBtn: TextButton?,
	TabNavs: { [TerminalTabId]: TabNavEntry },
	TabPips: { [TerminalTabId]: Frame },
	ScoreLevelLbl: TextLabel?,
	ScoreXpLbl: TextLabel?,
	ScoreXpBar: any,
	ScoreArmorLbl: TextLabel?,
	ScoreGoldLbl: TextLabel?,
	DirectiveTitleLbl: TextLabel?,
	DirectiveBodyLbl: TextLabel?,
	DevToggleBtn: TextButton?,
}

local LimbHudPcLayout = {}

LimbHudPcLayout.Spec = {
	WorkspaceTransparency = 0.08,
	ContentScale = 1.0,
	ArmorHeaderTextSize = 18,
	ArmorSlotsGridHeight = 118,
	ArmorSlotRowHeight = 54,
	ArmorSlotNameTextSize = 15,
	ArmorListTop = 172,
	ArmorCardHeight = 104,
	BackpackLeftColWidth = 0.38,
	BackpackHeaderTextSize = 16,
	BackpackSlotRowHeight = 64,
	BackpackSlotNameTextSize = 15,
	ShowBackpackMoveTag = true,
	PouchCardHeight = 68,
	PouchCellStepY = 22,
	BackpackWeaponsTabLabel = "WEAPONS",
	BackpackItemsTabLabel = "BAG",
	BackpackTabTextSize = 14,
	BackpackEquipRowHeight = 58,
	BackpackEquipTextSize = 16,
	SquadTitleTextSize = 18,
	StatValueTextSize = 18,
	FormatBandageBtn = function(count: number): string
		return string.format("B BANDAGE [H] (%d)", count)
	end,
	FormatSplintBtn = function(count: number): string
		return string.format("S SPLINT [T] (%d)", count)
	end,
	FormatMedkitBtn = function(count: number): string
		return string.format("M MEDKIT [J] (%d)", count)
	end,
	BleedPrompt = "ACTIVE BLEEDING - CLICK OR [H] BANDAGE",
	FracturePrompt = "FRACTURE DETECTED - CLICK OR [T] SPLINT",
	DamagePrompt = "TISSUE DAMAGE - CLICK OR [J] MEDKIT",
	ResolveStageViewMode = function(tab: TerminalTabId): string
		return if tab == "Arsenal" then "Backpack" else "AR"
	end,
	ApplyWorkspaceBounds = function(workspaceFrame: Frame, tab: TerminalTabId, _safeTopY: number): string
		workspaceFrame.AnchorPoint = Vector2.zero
		workspaceFrame.Position = UDim2.fromOffset(8, 60)
		workspaceFrame.Size = UDim2.new(1, -16, 1, -68)
		return if tab == "Arsenal" then "Backpack" else "AR"
	end,
} :: LimbLayoutSpec

function LimbHudPcLayout.CreateShellNavigation(
	vigRoot: Frame,
	tabOrder: { TerminalTabId },
	safeTopY: number,
	callbacks: ShellNavCallbacks
): ShellNavResult
	local tabNavs: { [TerminalTabId]: TabNavEntry } = {}
	local tabPips: { [TerminalTabId]: Frame } = {}

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseTerminalButton"
	-- Top-left, under the Roblox buttons: the holo panel owns the right side
	closeBtn.Position = UDim2.fromOffset(22, math.max(14, safeTopY) + 56)
	closeBtn.Size = UDim2.fromOffset(132, 44)
	closeBtn.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
	closeBtn.BackgroundTransparency = 0.06
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = ShdUiTheme.Fonts.Heavy
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	closeBtn.Text = "[X] CLOSE [TAB]"
	closeBtn.ZIndex = 16
	closeBtn.Parent = vigRoot
	ShdUiTheme.AddStroke(closeBtn, ShdUiTheme.Colors.SignalOrange, 1.4, 0.15)
	ShdUiTheme.AddCornerBrackets(closeBtn, ShdUiTheme.Colors.SignalOrange, 6)
	closeBtn.Activated:Connect(callbacks.OnClose)

	local rail = Instance.new("Frame")
	rail.Name = "LeftShdNavRail"
	rail.Position = UDim2.new(0, 22, 0, math.max(14, safeTopY))
	rail.Size = UDim2.new(1, -196, 0, 44)
	rail.BackgroundTransparency = 1
	rail.ZIndex = 12
	rail.Parent = vigRoot

	local pagerBar = Instance.new("Frame")
	pagerBar.Size = UDim2.new(1, 0, 0, 44)
	pagerBar.BackgroundTransparency = 1
	pagerBar.Parent = rail

	local qBtn = Instance.new("TextButton")
	qBtn.Size = UDim2.fromOffset(44, 44)
	qBtn.BackgroundColor3 = Color3.fromRGB(12, 17, 25)
	qBtn.BackgroundTransparency = 0.10
	qBtn.BorderSizePixel = 0
	qBtn.Font = ShdUiTheme.Fonts.Heavy
	qBtn.TextSize = 15
	qBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	qBtn.Text = "Q"
	qBtn.Parent = pagerBar
	ShdUiTheme.AddStroke(qBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.30)
	qBtn.Activated:Connect(function()
		callbacks.OnCycleTab(-1)
	end)

	local eBtn = Instance.new("TextButton")
	eBtn.AnchorPoint = Vector2.new(1, 0)
	eBtn.Position = UDim2.new(1, 0, 0, 0)
	eBtn.Size = UDim2.fromOffset(44, 44)
	eBtn.BackgroundColor3 = Color3.fromRGB(12, 17, 25)
	eBtn.BackgroundTransparency = 0.10
	eBtn.BorderSizePixel = 0
	eBtn.Font = ShdUiTheme.Fonts.Heavy
	eBtn.TextSize = 15
	eBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	eBtn.Text = "E"
	eBtn.Parent = pagerBar
	ShdUiTheme.AddStroke(eBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.30)
	eBtn.Activated:Connect(function()
		callbacks.OnCycleTab(1)
	end)

	local pipRow = Instance.new("Frame")
	pipRow.AnchorPoint = Vector2.new(0.5, 0.5)
	pipRow.Position = UDim2.fromScale(0.5, 0.5)
	pipRow.Size = UDim2.fromOffset(148, 24)
	pipRow.BackgroundTransparency = 1
	pipRow.Visible = false
	pipRow.Parent = pagerBar

	local pipLayout = Instance.new("UIListLayout")
	pipLayout.FillDirection = Enum.FillDirection.Horizontal
	pipLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pipLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pipLayout.Padding = UDim.new(0, 6)
	pipLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pipLayout.Parent = pipRow

	for idx, tabId in tabOrder do
		local pip = Instance.new("Frame")
		pip.Size = UDim2.fromOffset(12, 12)
		pip.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
		pip.BackgroundTransparency = 0.25
		pip.BorderSizePixel = 0
		pip.LayoutOrder = idx
		pip.Parent = pipRow
		ShdUiTheme.AddStroke(pip, ShdUiTheme.Colors.TextPrimary, 1, 0.35)
		tabPips[tabId] = pip
	end

	local pcLabels: { [TerminalTabId]: string } = {
		Body = "ARMOR",
		Arsenal = "INVENTORY",
		Stats = "STATS",
		Mastery = "MASTERY",
		Squad = "SQUAD",
		Settings = "SETTINGS",
	}
	for idx, tabId in tabOrder do
		local rowBtn = Instance.new("TextButton")
		rowBtn.Name = "TabBtn_" .. tabId
		rowBtn.Position = UDim2.new((idx - 1) / 6, math.round(50 - (idx - 1) * 100 / 6), 0, 0)
		rowBtn.Size = UDim2.new(1 / 6, -21, 0, 44)
		rowBtn.BackgroundColor3 = Color3.fromRGB(10, 15, 22)
		rowBtn.BackgroundTransparency = 0.14
		rowBtn.BorderSizePixel = 0
		rowBtn.Text = ""
		rowBtn.AutoButtonColor = false
		rowBtn.Parent = rail

		local st = ShdUiTheme.AddStroke(rowBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.42)
		local topE, botE = ShdUiTheme.ApplyDivisionAmberBar(rowBtn)

		local tLbl = Instance.new("TextLabel")
		tLbl.Position = UDim2.fromOffset(10, 0)
		tLbl.Size = UDim2.new(1, -20, 1, 0)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = ShdUiTheme.Fonts.Heavy
		tLbl.TextSize = 15
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		tLbl.Text = pcLabels[tabId]
		tLbl.Parent = rowBtn

		local tagLbl = Instance.new("TextLabel")
		tagLbl.AnchorPoint = Vector2.new(1, 0)
		tagLbl.Position = UDim2.new(1, -8, 0, 0)
		tagLbl.Size = UDim2.fromOffset(38, 44)
		tagLbl.BackgroundTransparency = 1
		tagLbl.Font = ShdUiTheme.Fonts.Heavy
		tagLbl.TextSize = 13
		tagLbl.TextXAlignment = Enum.TextXAlignment.Right
		tagLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
		tagLbl.Text = ""
		tagLbl.Parent = rowBtn

		tabNavs[tabId] = {
			Btn = rowBtn,
			TitleLbl = tLbl,
			TagLbl = tagLbl,
			TopEdge = topE,
			BotEdge = botE,
			Stroke = st,
		}
		local chosen = tabId
		rowBtn.Activated:Connect(function()
			callbacks.OnSelectTab(chosen)
		end)
	end

	local scoreCard = Instance.new("Frame")
	scoreCard.Position = UDim2.new(0, 22, 1, -152)
	scoreCard.Size = UDim2.fromOffset(252, 82)
	scoreCard.ZIndex = 12
	scoreCard.BackgroundColor3 = Color3.fromRGB(9, 13, 20)
	scoreCard.BackgroundTransparency = 0.12
	scoreCard.BorderSizePixel = 0
	scoreCard.Parent = vigRoot
	ShdUiTheme.AddStroke(scoreCard, ShdUiTheme.Colors.HairlineBright, 1, 0.42)
	ShdUiTheme.AddCornerBrackets(scoreCard, ShdUiTheme.Colors.SignalOrange, 5)

	local function makeMetricCol(xScale: number, titleText: string, valColor: Color3): TextLabel
		local col = Instance.new("Frame")
		col.Position = UDim2.fromScale(xScale, 0)
		col.Size = UDim2.fromScale(0.333, 1)
		col.BackgroundTransparency = 1
		col.Parent = scoreCard

		local cap = Instance.new("TextLabel")
		cap.Position = UDim2.fromOffset(0, 6)
		cap.Size = UDim2.new(1, 0, 0, 14)
		cap.BackgroundTransparency = 1
		cap.Font = ShdUiTheme.Fonts.Bold
		cap.TextSize = 12
		cap.TextColor3 = ShdUiTheme.Colors.TextSecondary
		cap.Text = titleText
		cap.Parent = col

		local val = Instance.new("TextLabel")
		val.Position = UDim2.fromOffset(0, 22)
		val.Size = UDim2.new(1, 0, 0, 26)
		val.BackgroundTransparency = 1
		val.Font = ShdUiTheme.Fonts.Heavy
		val.TextSize = 17
		val.TextColor3 = valColor
		val.Text = "--"
		val.Parent = col
		return val
	end

	local scoreLevelLbl = makeMetricCol(0.0, "AGENT LV", ShdUiTheme.Colors.TextPrimary)
	local scoreArmorLbl = makeMetricCol(0.333, "ARMOR", ShdUiTheme.Colors.SafeEmerald)
	local scoreGoldLbl = makeMetricCol(0.666, "CREDITS", ShdUiTheme.Colors.SignalOrange)

	local scoreXpLbl = Instance.new("TextLabel")
	scoreXpLbl.Position = UDim2.fromOffset(10, 50)
	scoreXpLbl.Size = UDim2.new(1, -20, 0, 14)
	scoreXpLbl.BackgroundTransparency = 1
	scoreXpLbl.Font = ShdUiTheme.Fonts.Mono
	scoreXpLbl.TextSize = 11
	scoreXpLbl.TextXAlignment = Enum.TextXAlignment.Left
	scoreXpLbl.TextColor3 = Color3.fromRGB(242, 169, 34)
	scoreXpLbl.Text = "XP 0 / 120 (0%)"
	scoreXpLbl.Parent = scoreCard

	local scoreXpBar = ShdUiTheme.CreateSegmentedBar(
		scoreCard,
		"ScoreXpBoxes",
		UDim2.fromOffset(10, 66),
		UDim2.new(1, -20, 0, 8),
		10,
		Color3.fromRGB(242, 169, 34),
		3
	)

	local dirBlock = Instance.new("Frame")
	dirBlock.Position = UDim2.new(0, 24, 1, -226)
	dirBlock.Size = UDim2.fromOffset(248, 68)
	dirBlock.ZIndex = 12
	dirBlock.BackgroundTransparency = 1
	dirBlock.Parent = vigRoot

	local dirTitle = Instance.new("TextLabel")
	dirTitle.Size = UDim2.new(1, 0, 0, 18)
	dirTitle.BackgroundTransparency = 1
	dirTitle.Font = ShdUiTheme.Fonts.Heavy
	dirTitle.TextSize = 14
	dirTitle.TextXAlignment = Enum.TextXAlignment.Left
	dirTitle.TextColor3 = ShdUiTheme.Colors.SignalOrange
	dirTitle.Text = "ARMOR & TRIAGE"
	ShdUiTheme.StyleWorldText(dirTitle)
	dirTitle.Parent = dirBlock

	local dirBody = Instance.new("TextLabel")
	dirBody.Position = UDim2.fromOffset(0, 20)
	dirBody.Size = UDim2.new(1, 0, 0, 48)
	dirBody.BackgroundTransparency = 1
	dirBody.Font = ShdUiTheme.Fonts.Body
	dirBody.TextSize = 14
	dirBody.TextWrapped = true
	dirBody.TextXAlignment = Enum.TextXAlignment.Left
	dirBody.TextYAlignment = Enum.TextYAlignment.Top
	dirBody.TextColor3 = ShdUiTheme.Colors.TextPrimary
	dirBody.Text = "Equip regional armor plates. Injured avatar limbs pulse Yellow or Red directly on body."
	ShdUiTheme.StyleWorldText(dirBody)
	dirBody.Parent = dirBlock

	local devToggle = Instance.new("TextButton")
	devToggle.Position = UDim2.new(0, 22, 1, -60)
	devToggle.Size = UDim2.fromOffset(252, 40)
	devToggle.ZIndex = 12
	devToggle.BackgroundColor3 = Color3.fromRGB(10, 14, 21)
	devToggle.BackgroundTransparency = 0.22
	devToggle.BorderSizePixel = 0
	devToggle.Font = ShdUiTheme.Fonts.Bold
	devToggle.TextSize = 14
	devToggle.TextColor3 = ShdUiTheme.Colors.TextSecondary
	devToggle.Text = "[F8] Open Dev Console"
	devToggle.Parent = vigRoot
	ShdUiTheme.AddStroke(devToggle, ShdUiTheme.Colors.HairlineBright, 1, 0.45)
	devToggle.Activated:Connect(callbacks.OnToggleDev)

	return {
		MobileTopBar = nil,
		LeftRail = rail,
		CloseTopBtn = closeBtn,
		TabNavs = tabNavs,
		TabPips = tabPips,
		ScoreLevelLbl = scoreLevelLbl,
		ScoreXpLbl = scoreXpLbl,
		ScoreXpBar = scoreXpBar,
		ScoreArmorLbl = scoreArmorLbl,
		ScoreGoldLbl = scoreGoldLbl,
		DirectiveTitleLbl = dirTitle,
		DirectiveBodyLbl = dirBody,
		DevToggleBtn = devToggle,
	}
end

return LimbHudPcLayout
