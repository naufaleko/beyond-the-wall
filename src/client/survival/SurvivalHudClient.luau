--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type SurvivalHudOptions = {
	OnRequestOpenTerminal: ((tab: "Body" | "Arsenal" | "Mastery" | "Stats" | "Squad" | "Settings", fromStation: boolean?) -> ())?,
	OnPushToast: ((category: string, message: string) -> ())?,
}

export type SurvivalHudClient = {
	PushToast: (self: SurvivalHudClient, category: string, message: string) -> (),
	Destroy: (self: SurvivalHudClient) -> (),
}

local SurvivalHudClient = {}
local localPlayer = Players.LocalPlayer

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

function SurvivalHudClient.new(_remotes: SurvivalRemoteBundle, options: SurvivalHudOptions?): SurvivalHudClient
	local opts: SurvivalHudOptions = options or {}
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local connections: { RBXScriptConnection } = {}
	local holdsPromptLock = false
	local controlsLocked = false

	local function setConvoyInputLocked(locked: boolean)
		localPlayer:SetAttribute("ShdModalOpen", locked)
		if locked then
			if not holdsPromptLock then
				holdsPromptLock = true
				local countAttr = localPlayer:GetAttribute("ShdPromptLockCount")
				local nextCount = (if typeof(countAttr) == "number" then countAttr else 0) + 1
				localPlayer:SetAttribute("ShdPromptLockCount", nextCount)
				ProximityPromptService.Enabled = false
			end
			if not controlsLocked then
				controlsLocked = true
				local controls = getPlayerControls()
				if controls then
					pcall(function()
						controls:Disable()
					end)
				end
				local char = localPlayer.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if hum then
					hum:Move(Vector3.zero, false)
				end
			end
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		else
			if holdsPromptLock then
				holdsPromptLock = false
				local countAttr = localPlayer:GetAttribute("ShdPromptLockCount")
				local nextCount = math.max(0, (if typeof(countAttr) == "number" then countAttr else 1) - 1)
				localPlayer:SetAttribute("ShdPromptLockCount", nextCount)
				if nextCount <= 0 then
					ProximityPromptService.Enabled = true
				end
			end
			if controlsLocked then
				controlsLocked = false
				local controls = getPlayerControls()
				if controls then
					pcall(function()
						controls:Enable()
					end)
				end
			end
		end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "SurvivalStatusHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Invisible Modal=true gate frees mouse cursor even when player holds an active firearm
	local modalUnlock = Instance.new("TextButton")
	modalUnlock.Name = "ConvoyModalCursorGate"
	modalUnlock.Size = UDim2.fromOffset(1, 1)
	modalUnlock.Position = UDim2.fromOffset(-10, -10)
	modalUnlock.BackgroundTransparency = 1
	modalUnlock.Text = ""
	modalUnlock.Modal = true
	modalUnlock.Visible = false
	modalUnlock.Parent = gui

	-- SHD Tactical Convoy Drop-Off Dispatch Panel (WCAG AA >= 44px tap targets, right-aligned distances)
	local convoyPanel = Instance.new("Frame")
	convoyPanel.Name = "ConvoyDispatchPanel"
	convoyPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	convoyPanel.Position = UDim2.fromScale(0.5, 0.5)
	convoyPanel.Size = UDim2.new(0.92, 0, 0.84, 0)
	convoyPanel.BackgroundColor3 = Color3.fromRGB(10, 11, 13)
	convoyPanel.BackgroundTransparency = 0.03
	convoyPanel.BorderSizePixel = 0
	convoyPanel.Visible = false
	convoyPanel.ZIndex = 14
	convoyPanel.Parent = gui
	ShdUiTheme.AddStroke(convoyPanel, ShdUiTheme.Colors.SignalOrange, 1.5, 0.12)
	ShdUiTheme.AddCornerBrackets(convoyPanel, ShdUiTheme.Colors.SignalOrange, 8)

	local convoySizeCap = Instance.new("UISizeConstraint")
	convoySizeCap.MaxSize = Vector2.new(504, 412)
	convoySizeCap.MinSize = Vector2.new(310, 260)
	convoySizeCap.Parent = convoyPanel

	local topAccent = Instance.new("Frame")
	topAccent.Size = UDim2.new(1, 0, 0, 3)
	topAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	topAccent.BorderSizePixel = 0
	topAccent.ZIndex = 15
	topAccent.Parent = convoyPanel

	local convoyTitle = Instance.new("TextLabel")
	convoyTitle.Position = UDim2.fromOffset(16, 12)
	convoyTitle.Size = UDim2.new(1, -124, 0, 24)
	convoyTitle.BackgroundTransparency = 1
	convoyTitle.FontFace = ShdUiTheme.Fonts.Heavy
	convoyTitle.TextSize = 17
	convoyTitle.TextXAlignment = Enum.TextXAlignment.Left
	convoyTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
	convoyTitle.Text = "CONVOY TACTICAL DISPATCH"
	convoyTitle.ZIndex = 15
	convoyTitle.Parent = convoyPanel

	local convoySub = Instance.new("TextLabel")
	convoySub.Position = UDim2.fromOffset(16, 36)
	convoySub.Size = UDim2.new(1, -124, 0, 18)
	convoySub.BackgroundTransparency = 1
	convoySub.FontFace = ShdUiTheme.Fonts.Body
	convoySub.TextSize = 14
	convoySub.TextXAlignment = Enum.TextXAlignment.Left
	convoySub.TextColor3 = ShdUiTheme.Colors.TextSecondary
	convoySub.Text = "Select tactical drop-off sector across South Jakarta"
	convoySub.ZIndex = 15
	convoySub.Parent = convoyPanel

	local convoyCloseBtn = Instance.new("TextButton")
	convoyCloseBtn.Name = "CloseConvoyPanelButton"
	convoyCloseBtn.AnchorPoint = Vector2.new(1, 0)
	convoyCloseBtn.Position = UDim2.new(1, -12, 0, 12)
	convoyCloseBtn.Size = UDim2.fromOffset(96, 44)
	convoyCloseBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	convoyCloseBtn.BorderSizePixel = 0
	convoyCloseBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	convoyCloseBtn.FontFace = ShdUiTheme.Fonts.Heavy
	convoyCloseBtn.TextSize = 14
	convoyCloseBtn.Text = "[X] CLOSE"
	convoyCloseBtn.AutoButtonColor = true
	convoyCloseBtn.ZIndex = 15
	convoyCloseBtn.Parent = convoyPanel
	ShdUiTheme.AddStroke(convoyCloseBtn, ShdUiTheme.Colors.SignalOrange, 1.2, 0.25)

	local convoyListFrame = Instance.new("ScrollingFrame")
	convoyListFrame.Name = "ConvoyStopList"
	convoyListFrame.Position = UDim2.fromOffset(14, 68)
	convoyListFrame.Size = UDim2.new(1, -28, 1, -82)
	convoyListFrame.BackgroundTransparency = 1
	convoyListFrame.BorderSizePixel = 0
	convoyListFrame.CanvasSize = UDim2.fromOffset(0, 0)
	convoyListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	convoyListFrame.ScrollBarThickness = 4
	convoyListFrame.ZIndex = 15
	convoyListFrame.Parent = convoyPanel

	local convoyListLayout = Instance.new("UIListLayout")
	convoyListLayout.FillDirection = Enum.FillDirection.Vertical
	convoyListLayout.Padding = UDim.new(0, 8)
	convoyListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	convoyListLayout.Parent = convoyListFrame

	local activeConvoyBoardPart: BasePart? = nil
	local convoyRowButtons: { [string]: { Btn: TextButton, DistLbl: TextLabel, Stroke: UIStroke, Accent: Frame } } = {}

	local function closeConvoyPanel()
		if not convoyPanel.Visible then
			return
		end
		convoyPanel.Visible = false
		modalUnlock.Visible = false
		activeConvoyBoardPart = nil
		setConvoyInputLocked(false)
	end

	local function fireConvoyDeploy(stopId: string)
		local folder = ReplicatedStorage:FindFirstChild(SurvivalRemotes.FolderName)
		local ev = if folder then folder:FindFirstChild(ZoneConfig.ConvoyDeployRemoteName) else nil
		if ev and ev:IsA("RemoteEvent") then
			ev:FireServer(stopId)
		end
		closeConvoyPanel()
	end

	for idx, stop in JakartaTerrainData.ConvoyStops do
		local rowBtn = Instance.new("TextButton")
		rowBtn.Name = "ConvoyStopBtn_" .. stop.Id
		rowBtn.Size = UDim2.new(1, -4, 0, 56)
		rowBtn.BackgroundColor3 = ShdUiTheme.Colors.Surface
		rowBtn.BorderSizePixel = 0
		rowBtn.Text = ""
		rowBtn.AutoButtonColor = true
		rowBtn.LayoutOrder = idx
		rowBtn.ZIndex = 15
		rowBtn.Parent = convoyListFrame
		local rowStroke = ShdUiTheme.AddStroke(rowBtn, ShdUiTheme.Colors.HairlineBright, 1.2, 0.35)
		local rowAccent = ShdUiTheme.AddLeftAccent(rowBtn, ShdUiTheme.Colors.SignalOrange, 3)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(12, 6)
		nameLbl.Size = UDim2.new(1, -148, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.FontFace = ShdUiTheme.Fonts.Heavy
		nameLbl.TextSize = 15
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		nameLbl.Text = stop.DisplayName
		nameLbl.ZIndex = 16
		nameLbl.Parent = rowBtn

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(12, 29)
		descLbl.Size = UDim2.new(1, -148, 0, 20)
		descLbl.BackgroundTransparency = 1
		descLbl.FontFace = ShdUiTheme.Fonts.Bold
		descLbl.TextSize = 14
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		descLbl.Text = stop.ZoneLabel
		descLbl.ZIndex = 16
		descLbl.Parent = rowBtn

		local distLbl = Instance.new("TextLabel")
		distLbl.Name = "DistanceValue"
		distLbl.AnchorPoint = Vector2.new(1, 0.5)
		distLbl.Position = UDim2.new(1, -12, 0.5, 0)
		distLbl.Size = UDim2.fromOffset(124, 40)
		distLbl.BackgroundTransparency = 1
		distLbl.FontFace = ShdUiTheme.Fonts.Heavy
		distLbl.TextSize = 14
		distLbl.TextXAlignment = Enum.TextXAlignment.Right
		distLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
		distLbl.Text = "DEPLOY"
		distLbl.ZIndex = 16
		distLbl.Parent = rowBtn

		convoyRowButtons[stop.Id] = { Btn = rowBtn, DistLbl = distLbl, Stroke = rowStroke, Accent = rowAccent }
		table.insert(
			connections,
			rowBtn.Activated:Connect(function()
				if not rowBtn.Active then
					return
				end
				fireConvoyDeploy(stop.Id)
			end)
		)
	end

	local function openConvoyPanel(boardPart: BasePart?)
		activeConvoyBoardPart = boardPart
		local currentStopAttr = if boardPart then boardPart:GetAttribute("CurrentStopId") else nil
		local currentStopId = if typeof(currentStopAttr) == "string" then currentStopAttr else ""
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local originPos = if root and root:IsA("BasePart")
			then root.Position
			elseif boardPart then boardPart.Position
			else Vector3.zero

		for _, stop in JakartaTerrainData.ConvoyStops do
			local entry = convoyRowButtons[stop.Id]
			if entry then
				local isHere = stop.Id == currentStopId
				local meters = math.floor(((stop.Position - originPos).Magnitude * 0.28) + 0.5)
				entry.Btn.Active = not isHere
				entry.Btn.AutoButtonColor = not isHere
				if isHere then
					entry.Btn.BackgroundColor3 = Color3.fromRGB(12, 24, 20)
					entry.Stroke.Color = ShdUiTheme.Colors.SafeEmerald
					entry.Accent.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
					entry.DistLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
					entry.DistLbl.Text = "CURRENT"
				else
					entry.Btn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
					entry.Stroke.Color = ShdUiTheme.Colors.HairlineBright
					entry.Accent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
					entry.DistLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
					entry.DistLbl.Text = string.format("DEPLOY - %dm", meters)
				end
			end
		end

		modalUnlock.Visible = true
		convoyPanel.Visible = true
		setConvoyInputLocked(true)
	end

	table.insert(connections, convoyCloseBtn.Activated:Connect(closeConvoyPanel))

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if not convoyPanel.Visible or GuiService.MenuIsOpen then
				return
			end
			if not gameProcessed and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.M) then
				closeConvoyPanel()
			end
		end)
	)

	table.insert(
		connections,
		ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, playerWhoTriggered: Player)
			if playerWhoTriggered ~= localPlayer then
				return
			end
			if prompt.Name == "PerkBenchPrompt" then
				closeConvoyPanel()
				if opts.OnRequestOpenTerminal then
					opts.OnRequestOpenTerminal("Mastery", true)
				end
			elseif prompt.Name == "ConvoyDropOffPrompt" then
				local parentPart = if prompt.Parent and prompt.Parent:IsA("BasePart") then (prompt.Parent :: BasePart) else nil
				openConvoyPanel(parentPart)
			end
		end)
	)

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			if not convoyPanel.Visible then
				return
			end
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			if activeConvoyBoardPart then
				local char = localPlayer.Character
				local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if
					not activeConvoyBoardPart.Parent
					or (root and root:IsA("BasePart") and (root.Position - activeConvoyBoardPart.Position).Magnitude > 22.0)
				then
					closeConvoyPanel()
				end
			end
		end)
	)

	table.insert(
		connections,
		localPlayer.CharacterRemoving:Connect(function()
			closeConvoyPanel()
		end)
	)

	local self = {} :: SurvivalHudClient

	function self:PushToast(category: string, message: string)
		if opts.OnPushToast then
			opts.OnPushToast(category, message)
		end
	end

	function self:Destroy()
		closeConvoyPanel()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		gui:Destroy()
	end

	return self
end

return SurvivalHudClient
