--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local OutlawMarker = require(UiFolder:WaitForChild("OutlawMarker"))
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))

export type OutlawBoardClient = {
	Destroy: (self: OutlawBoardClient) -> (),
}

type BoardEntry = {
	UserId: number,
	PlayerName: string,
	WantedLevel: number,
	BountyGold: number,
}

local CLOSE_RANGE_STUDS = 26.0
local ROW_H = 60

local localPlayer = Players.LocalPlayer
local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

local OutlawBoardClient = {}

local function makeLabel(parent: Instance, text: string, font: Font, size: number, color: Color3, position: UDim2, extent: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = extent
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, text: string, bg: Color3, fg: Color3): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = bg
	button.BorderSizePixel = 0
	button.FontFace = F.Bold
	button.TextSize = 15
	button.TextColor3 = fg
	button.Text = text
	button.Parent = parent
	ShdUiTheme.AddCorner(button, 3)
	return button
end

function OutlawBoardClient.new(remotesFolder: Instance): OutlawBoardClient
	local connections: { RBXScriptConnection } = {}
	local destroyed = false
	local remote: RemoteEvent? = nil
	local boardPos: Vector3? = nil

	local gui = Instance.new("ScreenGui")
	gui.Name = "OutlawBoardGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	-- Modal releases the locked combat cursor while the board is open
	local backdrop = Instance.new("TextButton")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = C.Obsidian
	backdrop.BackgroundTransparency = 0.5
	backdrop.AutoButtonColor = false
	backdrop.Modal = true
	backdrop.Text = ""
	backdrop.Parent = gui

	local panel = Instance.new("TextButton")
	panel.Name = "Panel"
	panel.AutoButtonColor = false
	panel.Text = ""
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(0.94, 0, 0.86, 0)
	panel.BackgroundColor3 = C.Obsidian
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(480, 380)
	limit.Parent = panel
	ShdUiTheme.AddCorner(panel, 4)
	ShdUiTheme.AddStroke(panel, C.Hairline, 1, 0.3)

	makeLabel(panel, "Bounty board", F.Heavy, 24, C.TextPrimary, UDim2.fromOffset(18, 14), UDim2.new(1, -130, 0, 30))
	local help = makeLabel(
		panel,
		string.format(
			"Track one Outlaw at a time. Your map shows their area and updates every %d seconds.",
			CrimeConfig.OutlawTrackRefreshSec
		),
		F.Body,
		14,
		C.TextSecondary,
		UDim2.fromOffset(18, 58),
		UDim2.new(1, -36, 0, 38)
	)
	help.TextWrapped = true
	help.TextYAlignment = Enum.TextYAlignment.Top

	local closeBtn = makeButton(panel, "Close", C.SurfaceAlt, C.TextPrimary)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 8)
	closeBtn.Size = UDim2.fromOffset(84, 44)

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(12, 104)
	list.Size = UDim2.new(1, -24, 1, -116)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = C.Hairline
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local function close()
		gui.Enabled = false
		boardPos = nil
	end

	local function render(entries: { BoardEntry }, trackedUserId: number)
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for index, entry in entries do
			local isTracked = entry.UserId == trackedUserId
			local row = Instance.new("Frame")
			row.LayoutOrder = index
			row.Size = UDim2.new(1, -6, 0, ROW_H)
			row.BackgroundColor3 = C.Surface
			row.BorderSizePixel = 0
			row.Parent = list
			ShdUiTheme.AddCorner(row, 3)

			local iconHost = Instance.new("Frame")
			iconHost.BackgroundTransparency = 1
			iconHost.Position = UDim2.fromOffset(10, 14)
			iconHost.Size = UDim2.fromOffset(32, 32)
			iconHost.Parent = row
			OutlawMarker.CreateIcon(iconHost, 32, 2)

			local name = makeLabel(row, entry.PlayerName, F.Bold, 16, C.TextPrimary, UDim2.fromOffset(54, 8), UDim2.new(1, -262, 0, 22))
			name.TextScaled = true
			local nameLimit = Instance.new("UITextSizeConstraint")
			nameLimit.MaxTextSize = 16
			nameLimit.MinTextSize = 12
			nameLimit.Parent = name
			makeLabel(
				row,
				string.format("Wanted level %d", entry.WantedLevel),
				F.Body,
				14,
				C.TextSecondary,
				UDim2.fromOffset(54, 31),
				UDim2.new(1, -262, 0, 20)
			)
			local gold = makeLabel(
				row,
				string.format("%d Gold", entry.BountyGold),
				F.Bold,
				16,
				C.AmberWarning,
				UDim2.new(1, -206, 0, 0),
				UDim2.new(0, 90, 1, 0)
			)
			gold.TextXAlignment = Enum.TextXAlignment.Right

			local action = makeButton(
				row,
				if isTracked then "Stop" else "Track",
				if isTracked then C.SurfaceAlt else C.SignalOrange,
				if isTracked then C.TextPrimary else C.OrangeInk
			)
			action.Name = if isTracked then "StopButton" else "TrackButton"
			action.AnchorPoint = Vector2.new(1, 0.5)
			action.Position = UDim2.new(1, -8, 0.5, 0)
			action.Size = UDim2.fromOffset(96, 44)
			action.Activated:Connect(function()
				if remote then
					if isTracked then
						remote:FireServer("Stop")
					else
						remote:FireServer("Track", entry.UserId)
					end
				end
				close()
			end)
		end
	end

	closeBtn.Activated:Connect(close)
	backdrop.Activated:Connect(close)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if gui.Enabled and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB) then
				close()
			end
		end)
	)

	task.spawn(function()
		local found = remotesFolder:WaitForChild(CrimeConfig.OutlawTrackRemoteName, 20)
		if destroyed or not found or not found:IsA("RemoteEvent") then
			return
		end
		remote = found
		table.insert(
			connections,
			found.OnClientEvent:Connect(function(kind: string, a1: any, a2: any, a3: any)
				if kind == "Board" then
					boardPos = a3
					render(a1, a2)
					gui.Enabled = true
				elseif kind == "Area" then
					OutlawMarker.SetTrackedArea(a1)
				elseif kind == "Clear" then
					OutlawMarker.SetTrackedArea(nil)
				end
			end)
		)
		while not destroyed do
			task.wait(0.3)
			if gui.Enabled then
				local char = localPlayer.Character
				local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if
					not boardPos
					or not root
					or not root:IsA("BasePart")
					or (root.Position - boardPos).Magnitude > CLOSE_RANGE_STUDS
				then
					close()
				end
			end
		end
	end)

	local self = {} :: OutlawBoardClient
	function self:Destroy()
		destroyed = true
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		OutlawMarker.SetTrackedArea(nil)
		gui:Destroy()
	end
	return self
end

return OutlawBoardClient
