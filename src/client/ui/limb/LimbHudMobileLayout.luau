--!strict

local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local LimbHudPcLayout = require(script.Parent:WaitForChild("LimbHudPcLayout"))

type TerminalTabId = LimbHudPcLayout.TerminalTabId
type TabNavEntry = LimbHudPcLayout.TabNavEntry
type LimbLayoutSpec = LimbHudPcLayout.LimbLayoutSpec
type ShellNavCallbacks = LimbHudPcLayout.ShellNavCallbacks
type ShellNavResult = LimbHudPcLayout.ShellNavResult

local LimbHudMobileLayout = {}
local activeWorkspaceTopY = 64
local lastWorkspaceFrame: Frame? = nil
local lastWorkspaceTab: TerminalTabId = "Body"

LimbHudMobileLayout.Spec = {
	WorkspaceTransparency = 0.04,
	-- 0.92 keeps the 48px+ rows at or above a 44px touch target
	ContentScale = 1.0,
	ArmorHeaderTextSize = 16,
	ArmorSlotsGridHeight = 104,
	ArmorSlotRowHeight = 48,
	ArmorSlotNameTextSize = 14,
	ArmorListTop = 156,
	ArmorCardHeight = 98,
	BackpackLeftColWidth = 0.37,
	BackpackHeaderTextSize = 15,
	BackpackSlotRowHeight = 54,
	BackpackSlotNameTextSize = 14,
	ShowBackpackMoveTag = false,
	PouchCardHeight = 58,
	PouchCellStepY = 18,
	BackpackWeaponsTabLabel = "WEAPONS",
	BackpackItemsTabLabel = "BAG",
	BackpackTabTextSize = 13,
	BackpackEquipRowHeight = 54,
	BackpackEquipTextSize = 15,
	SquadTitleTextSize = 16,
	StatValueTextSize = 16,
	FormatBandageBtn = function(count: number): string
		return string.format("B BANDAGE (%d)", count)
	end,
	FormatSplintBtn = function(count: number): string
		return string.format("S SPLINT (%d)", count)
	end,
	FormatMedkitBtn = function(count: number): string
		return string.format("M MEDKIT (%d)", count)
	end,
	BleedPrompt = "ACTIVE BLEEDING - TAP B BANDAGE",
	FracturePrompt = "FRACTURE DETECTED - TAP S SPLINT",
	DamagePrompt = "TISSUE DAMAGE - TAP M MEDKIT",
	ResolveStageViewMode = function(tab: TerminalTabId): string
		if tab == "Body" or tab == "Stats" or tab == "Squad" or tab == "Settings" then
			return "MobileLeft"
		elseif tab == "Arsenal" then
			return "Backpack"
		end
		return "Front"
	end,
	ApplyWorkspaceBounds = function(workspaceFrame: Frame, tab: TerminalTabId, _safeTopY: number): string
		lastWorkspaceFrame = workspaceFrame
		lastWorkspaceTab = tab
		local topY = activeWorkspaceTopY
		local padBot = topY + 10
		if tab == "Body" or tab == "Stats" or tab == "Squad" or tab == "Settings" then
			workspaceFrame.AnchorPoint = Vector2.new(1, 0)
			workspaceFrame.Position = UDim2.new(1, -10, 0, topY)
			workspaceFrame.Size = UDim2.new(0.61, -10, 1, -padBot)
			return "MobileLeft"
		elseif tab == "Arsenal" then
			workspaceFrame.AnchorPoint = Vector2.new(0, 0)
			workspaceFrame.Position = UDim2.fromOffset(10, topY)
			workspaceFrame.Size = UDim2.new(1, -20, 1, -padBot)
			return "Backpack"
		end
		workspaceFrame.AnchorPoint = Vector2.new(0, 0)
		workspaceFrame.Position = UDim2.fromOffset(10, topY)
		workspaceFrame.Size = UDim2.new(1, -20, 1, -padBot)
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
	topBar.Position = UDim2.fromOffset(216, 6)
	topBar.Size = UDim2.new(1, -224, 0, 52)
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
	closeBtn.Size = UDim2.fromOffset(48, 44)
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
	tabsHolder.Size = UDim2.new(1, -58, 0, 44)
	tabsHolder.BackgroundTransparency = 1
	tabsHolder.ZIndex = 13
	tabsHolder.Parent = topBar

	-- Keep Guide and all 6 tabs strictly outside Roblox's TopbarInset touch dead zone.
	local function applySafeTopBarGeometry()
		local host = vigRoot:FindFirstAncestorOfClass("ScreenGui")
		local hostOrigin = if host then host.AbsolutePosition else Vector2.zero
		local cam = Workspace.CurrentCamera
		local vpX = if cam and cam.ViewportSize.X > 1 then cam.ViewportSize.X else 733
		local topbar = GuiService.TopbarInset
		local minLeftX = math.ceil(math.max(0, topbar.Min.X - hostOrigin.X)) + 6
		local topbarBottomY = math.ceil(math.max(58, topbar.Max.Y - hostOrigin.Y))
		local guideW = 68
		local guideGap = 6

		if (vpX - minLeftX - 8) >= 440 then
			local barX = minLeftX + guideW + guideGap
			topBar.Position = UDim2.fromOffset(barX, 6)
			topBar.Size = UDim2.new(1, -(barX + 8), 0, 50)
			topBar:SetAttribute("GuideSlotX", minLeftX)
			topBar:SetAttribute("GuideSlotY", 9)
			topBar:SetAttribute("GuideSlotW", guideW)
			activeWorkspaceTopY = 62
		else
			local rowY = topbarBottomY + 4
			local barX = 10 + guideW + guideGap
			topBar.Position = UDim2.fromOffset(barX, rowY)
			topBar.Size = UDim2.new(1, -(barX + 10), 0, 50)
			topBar:SetAttribute("GuideSlotX", 10)
			topBar:SetAttribute("GuideSlotY", rowY + 3)
			topBar:SetAttribute("GuideSlotW", guideW)
			activeWorkspaceTopY = rowY + 56
		end

		if lastWorkspaceFrame and lastWorkspaceFrame.Parent then
			LimbHudMobileLayout.Spec.ApplyWorkspaceBounds(lastWorkspaceFrame, lastWorkspaceTab, 0)
		end
	end

	applySafeTopBarGeometry()
	local topbarConn = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applySafeTopBarGeometry)
	local vpConn: RBXScriptConnection? = nil
	local function bindCamViewport()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(applySafeTopBarGeometry)
		end
	end
	bindCamViewport()
	local camConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindCamViewport()
		applySafeTopBarGeometry()
	end)
	topBar.Destroying:Once(function()
		topbarConn:Disconnect()
		camConn:Disconnect()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
	end)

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
		tLbl.TextSize = 13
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
		ScoreXpLbl = nil,
		ScoreXpBar = nil,
		ScoreArmorLbl = nil,
		ScoreGoldLbl = nil,
		DirectiveTitleLbl = nil,
		DirectiveBodyLbl = nil,
		DevToggleBtn = nil,
	}
end

return LimbHudMobileLayout
