--!strict

local Players = game:GetService("Players")

local ShdIcons = require(script.Parent.Parent:WaitForChild("ShdIcons"))
local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

export type TerminalTabId = "Body" | "Arsenal" | "Stats" | "Mastery" | "Squad" | "Settings"

export type TabNavEntry = {
	Btn: TextButton,
	TitleLbl: TextLabel,
	TagLbl: TextLabel,
	TopEdge: Frame,
	BotEdge: Frame,
	Stroke: UIStroke,
	Icon: Frame,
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

LimbHudPcLayout.TabIcons = table.freeze({
	Body = "Armor",
	Arsenal = "Bag",
	Stats = "Stats",
	Mastery = "Star",
	Squad = "Squad",
	Settings = "Settings",
}) :: { [TerminalTabId]: string }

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
	BleedPrompt = "You are bleeding. Use a bandage.",
	FracturePrompt = "Broken limb. Use a splint.",
	DamagePrompt = "You are hurt. Use a medkit.",
	ResolveStageViewMode = function(tab: TerminalTabId): string
		return if tab == "Arsenal" then "Backpack" else "AR"
	end,
	ApplyWorkspaceBounds = function(workspaceFrame: Frame, tab: TerminalTabId, _safeTopY: number): string
		workspaceFrame.AnchorPoint = Vector2.zero
		workspaceFrame.Position = UDim2.fromOffset(8, 64)
		workspaceFrame.Size = UDim2.new(1, -16, 1, -72)
		return if tab == "Arsenal" then "Backpack" else "AR"
	end,
} :: LimbLayoutSpec

function LimbHudPcLayout.CreateShellNavigation(
	vigRoot: Frame,
	tabOrder: { TerminalTabId },
	safeTopY: number,
	callbacks: ShellNavCallbacks
): ShellNavResult
	local C = ShdUiTheme.Colors
	local F = ShdUiTheme.Fonts
	local tabNavs: { [TerminalTabId]: TabNavEntry } = {}

	-- Keeps the page title and key hints readable over any part of the world
	local scrim = ShdUiTheme.CreateSmokeScrim(vigRoot, "MenuLeftScrim", UDim2.new(0, 420, 1, 0), UDim2.fromScale(0, 0), 0.3, 1)
	scrim.ZIndex = 1
	scrim.Active = false

	-- Tab row: one glass strip, so the selected tab is the only thing that stands out
	local rail = Instance.new("Frame")
	rail.Name = "LeftShdNavRail"
	rail.Position = UDim2.new(0, 22, 0, math.max(14, safeTopY))
	rail.Size = UDim2.new(1, -196, 0, 48)
	rail.BackgroundColor3 = C.Obsidian
	rail.BackgroundTransparency = 0.14
	rail.BorderSizePixel = 0
	rail.ZIndex = 12
	rail.Parent = vigRoot
	local baseLine = Instance.new("Frame")
	baseLine.Name = "TabBaseLine"
	baseLine.AnchorPoint = Vector2.new(0, 1)
	baseLine.Position = UDim2.fromScale(0, 1)
	baseLine.Size = UDim2.new(1, 0, 0, 1)
	baseLine.BackgroundColor3 = C.Hairline
	baseLine.BackgroundTransparency = 0.45
	baseLine.BorderSizePixel = 0
	baseLine.Parent = rail

	local function makePager(key: string, atRight: boolean, delta: number)
		local btn = Instance.new("TextButton")
		btn.Name = "Pager" .. key
		btn.AnchorPoint = Vector2.new(if atRight then 1 else 0, 0)
		btn.Position = UDim2.fromScale(if atRight then 1 else 0, 0)
		btn.Size = UDim2.new(0, 44, 1, 0)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.Parent = rail
		local cap = ShdUiTheme.CreateKeyCap(btn, key, 22)
		cap.AnchorPoint = Vector2.new(0.5, 0.5)
		cap.Position = UDim2.fromScale(0.5, 0.5)
		btn.Activated:Connect(function()
			callbacks.OnCycleTab(delta)
		end)
	end
	makePager("Q", false, -1)
	makePager("E", true, 1)

	local pcLabels: { [TerminalTabId]: string } = {
		Body = "ARMOR",
		Arsenal = "INVENTORY",
		Stats = "STATS",
		Mastery = "MASTERY",
		Squad = "SQUAD",
		Settings = "SETTINGS",
	}
	local tabCount = #tabOrder
	for idx, tabId in tabOrder do
		local rowBtn = Instance.new("TextButton")
		rowBtn.Name = "TabBtn_" .. tabId
		rowBtn.Position = UDim2.new((idx - 1) / tabCount, math.round(46 - (idx - 1) * 92 / tabCount), 0, 0)
		rowBtn.Size = UDim2.new(1 / tabCount, -math.ceil(92 / tabCount) - 2, 1, 0)
		rowBtn.BackgroundColor3 = C.SurfaceAlt
		rowBtn.BackgroundTransparency = 1
		rowBtn.BorderSizePixel = 0
		rowBtn.Text = ""
		rowBtn.AutoButtonColor = false
		rowBtn.Parent = rail
		local st = ShdUiTheme.AddStroke(rowBtn, C.HairlineBright, 1, 1)
		local topE, botE = ShdUiTheme.ApplyDivisionAmberBar(rowBtn)

		local icon = ShdIcons.Create(rowBtn, LimbHudPcLayout.TabIcons[tabId], 22, C.TextMuted, 3)
		icon.Position = UDim2.new(0, 20, 0.5, 0)

		local tLbl = Instance.new("TextLabel")
		tLbl.Position = UDim2.fromOffset(38, 6)
		tLbl.Size = UDim2.new(1, -40, 0, 20)
		tLbl.BackgroundTransparency = 1
		tLbl.FontFace = F.Heavy
		tLbl.TextSize = 16
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.TextTruncate = Enum.TextTruncate.AtEnd
		tLbl.TextColor3 = C.TextPrimary
		tLbl.Text = pcLabels[tabId]
		tLbl.Parent = rowBtn

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Position = UDim2.fromOffset(38, 25)
		tagLbl.Size = UDim2.new(1, -40, 0, 16)
		tagLbl.BackgroundTransparency = 1
		tagLbl.FontFace = F.Body
		tagLbl.TextSize = 13
		tagLbl.TextXAlignment = Enum.TextXAlignment.Left
		tagLbl.TextColor3 = C.TextMuted
		tagLbl.Text = ""
		tagLbl.Parent = rowBtn

		tabNavs[tabId] = { Btn = rowBtn, TitleLbl = tLbl, TagLbl = tagLbl, TopEdge = topE, BotEdge = botE, Stroke = st, Icon = icon }
		local chosen = tabId
		rowBtn.Activated:Connect(function()
			callbacks.OnSelectTab(chosen)
		end)
	end

	-- Page title sits under the profile card, where the eye goes after the avatar
	local titleY = math.max(14, safeTopY) + 142
	local dirTitle = Instance.new("TextLabel")
	dirTitle.Name = "MenuPageTitle"
	dirTitle.Position = UDim2.fromOffset(22, titleY)
	dirTitle.Size = UDim2.fromOffset(300, 34)
	dirTitle.BackgroundTransparency = 1
	dirTitle.FontFace = F.Display
	dirTitle.TextSize = 32
	dirTitle.TextXAlignment = Enum.TextXAlignment.Left
	dirTitle.TextColor3 = C.TextPrimary
	dirTitle.Text = "ARMOR"
	dirTitle.ZIndex = 12
	ShdUiTheme.StyleWorldText(dirTitle)
	dirTitle.Parent = vigRoot

	local dirBody = Instance.new("TextLabel")
	dirBody.Name = "MenuPageHint"
	dirBody.Position = UDim2.fromOffset(22, titleY + 38)
	dirBody.Size = UDim2.fromOffset(230, 44)
	dirBody.BackgroundTransparency = 1
	dirBody.FontFace = F.Body
	dirBody.TextSize = 16
	dirBody.TextWrapped = true
	dirBody.TextXAlignment = Enum.TextXAlignment.Left
	dirBody.TextYAlignment = Enum.TextYAlignment.Top
	dirBody.TextColor3 = C.TextSecondary
	dirBody.Text = ""
	dirBody.ZIndex = 12
	ShdUiTheme.StyleWorldText(dirBody)
	dirBody.Parent = vigRoot

	-- Key bar: the same keys work on every page, so they stay in one fixed corner
	local keyBar = Instance.new("Frame")
	keyBar.Name = "MenuKeyBar"
	keyBar.AnchorPoint = Vector2.new(0, 1)
	keyBar.Position = UDim2.new(0, 22, 1, -22)
	keyBar.Size = UDim2.new(0, 480, 0, 44)
	keyBar.BackgroundTransparency = 1
	keyBar.ZIndex = 12
	keyBar.Parent = vigRoot
	local keyLayout = Instance.new("UIListLayout")
	keyLayout.FillDirection = Enum.FillDirection.Horizontal
	keyLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	keyLayout.Padding = UDim.new(0, 8)
	keyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	keyLayout.Parent = keyBar

	local function makeKeyButton(name: string, key: string, label: string, order: number, onPress: () -> ()): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.LayoutOrder = order
		btn.BackgroundColor3 = C.Obsidian
		btn.BackgroundTransparency = 0.2
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.ZIndex = 13
		btn.Parent = keyBar
		ShdUiTheme.AddStroke(btn, C.Hairline, 1, 0.55)
		local hint = ShdUiTheme.CreateKeyHint(btn, key, label, 22)
		hint.AnchorPoint = Vector2.new(0, 0.5)
		hint.Position = UDim2.new(0, 11, 0.5, 0)
		hint.ZIndex = 14
		btn.Size = UDim2.fromOffset(hint.Size.X.Offset + 22, 44)
		btn.Activated:Connect(onPress)
		return btn
	end
	local closeBtn = makeKeyButton("CloseTerminalButton", "TAB", "Close", 1, callbacks.OnClose)
	local devToggle = makeKeyButton("DevConsoleButton", "F8", "Dev tools", 3, callbacks.OnToggleDev)
	local function syncDevButton()
		devToggle.Visible = Players.LocalPlayer:GetAttribute("DevIsAdmin") == true
	end
	syncDevButton()
	local devConn = Players.LocalPlayer:GetAttributeChangedSignal("DevIsAdmin"):Connect(syncDevButton)
	devToggle.Destroying:Once(function()
		devConn:Disconnect()
	end)

	-- Level, XP and credits live in the profile card only, so there is one place to read them
	return {
		MobileTopBar = nil,
		LeftRail = rail,
		CloseTopBtn = closeBtn,
		TabNavs = tabNavs,
		TabPips = {},
		ScoreLevelLbl = nil,
		ScoreXpLbl = nil,
		ScoreXpBar = nil,
		ScoreArmorLbl = nil,
		ScoreGoldLbl = nil,
		DirectiveTitleLbl = dirTitle,
		DirectiveBodyLbl = dirBody,
		DevToggleBtn = devToggle,
	}
end

return LimbHudPcLayout
