--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SurvivalTypes = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival"):WaitForChild("SurvivalTypes")
)

export type TerminalScanObserverClient = {
	Start: () -> (),
	CreateHud: (adornee: Attachment, parent: Instance) -> BillboardGui,
}

local TerminalScanObserverClient = {}
local localPlayer = Players.LocalPlayer
local CYAN = Color3.fromRGB(75, 226, 255)
local AMBER = Color3.fromRGB(255, 170, 72)
local TERMINAL_ATTRIBUTE = SurvivalTypes.Attributes.InMenuTerminal

type ObserverDisplay = {
	Attachment: Attachment,
	Gui: BillboardGui,
	Connections: { RBXScriptConnection },
}

type ScanLine = {
	X1: number,
	Y1: number,
	X2: number,
	Y2: number,
	Color: Color3,
}

local displays: { [Model]: ObserverDisplay } = {}
local characterConnections: { [Model]: { RBXScriptConnection } } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local started = false

local function addLine(parent: GuiObject, x1: number, y1: number, x2: number, y2: number, color: Color3)
	local dx = x2 - x1
	local dy = y2 - y1
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
	line.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 2)
	line.Rotation = math.deg(math.atan2(dy, dx))
	line.BackgroundColor3 = color
	line.BorderSizePixel = 0
	line.Parent = parent
end

function TerminalScanObserverClient.CreateHud(adornee: Attachment, parent: Instance): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "TerminalScanHud"
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(168, 220)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false
	gui.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = Color3.fromRGB(7, 23, 34)
	panel.BackgroundTransparency = 0.16
	panel.BorderSizePixel = 0
	panel.Parent = gui

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = CYAN
	panelStroke.Thickness = 1.5
	panelStroke.Transparency = 0.12
	panelStroke.Parent = panel

	local header = Instance.new("TextLabel")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(10, 7)
	header.Size = UDim2.new(1, -20, 0, 22)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.RobotoMono
	header.Text = "SHD  /  BODY SCAN"
	header.TextColor3 = CYAN
	header.TextSize = 13
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = panel

	local separator = Instance.new("Frame")
	separator.Position = UDim2.fromOffset(10, 31)
	separator.Size = UDim2.new(1, -20, 0, 1)
	separator.BackgroundColor3 = CYAN
	separator.BackgroundTransparency = 0.28
	separator.BorderSizePixel = 0
	separator.Parent = panel

	local skeleton = Instance.new("Frame")
	skeleton.Name = "Skeleton"
	skeleton.Position = UDim2.fromOffset(0, 34)
	skeleton.Size = UDim2.new(1, 0, 0, 150)
	skeleton.BackgroundTransparency = 1
	skeleton.Parent = panel

	local head = Instance.new("Frame")
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.fromOffset(84, 23)
	head.Size = UDim2.fromOffset(14, 14)
	head.BackgroundTransparency = 1
	head.BorderSizePixel = 0
	head.Parent = skeleton
	local headStroke = Instance.new("UIStroke")
	headStroke.Color = AMBER
	headStroke.Thickness = 1.5
	headStroke.Parent = head
	local headCorner = Instance.new("UICorner")
	headCorner.CornerRadius = UDim.new(1, 0)
	headCorner.Parent = head

	local points: { ScanLine } = {
		{ X1 = 84, Y1 = 31, X2 = 84, Y2 = 74, Color = AMBER },
		{ X1 = 84, Y1 = 42, X2 = 60, Y2 = 53, Color = CYAN },
		{ X1 = 60, Y1 = 53, X2 = 49, Y2 = 79, Color = CYAN },
		{ X1 = 84, Y1 = 42, X2 = 108, Y2 = 53, Color = CYAN },
		{ X1 = 108, Y1 = 53, X2 = 119, Y2 = 79, Color = CYAN },
		{ X1 = 84, Y1 = 74, X2 = 65, Y2 = 92, Color = AMBER },
		{ X1 = 65, Y1 = 92, X2 = 63, Y2 = 128, Color = CYAN },
		{ X1 = 84, Y1 = 74, X2 = 103, Y2 = 92, Color = AMBER },
		{ X1 = 103, Y1 = 92, X2 = 105, Y2 = 128, Color = CYAN },
	}
	for _, point in points do
		addLine(skeleton, point.X1, point.Y1, point.X2, point.Y2, point.Color)
	end

	local scanLine = Instance.new("Frame")
	scanLine.Position = UDim2.fromOffset(18, 79)
	scanLine.Size = UDim2.new(1, -36, 0, 1)
	scanLine.BackgroundColor3 = AMBER
	scanLine.BackgroundTransparency = 0.18
	scanLine.BorderSizePixel = 0
	scanLine.Parent = skeleton

	local footer = Instance.new("TextLabel")
	footer.Name = "Footer"
	footer.Position = UDim2.new(0, 10, 1, -28)
	footer.Size = UDim2.new(1, -20, 0, 18)
	footer.BackgroundTransparency = 1
	footer.Font = Enum.Font.RobotoMono
	footer.Text = "LIMB MAP  /  LINK ACTIVE"
	footer.TextColor3 = CYAN
	footer.TextSize = 11
	footer.TextXAlignment = Enum.TextXAlignment.Left
	footer.Parent = panel

	return gui
end

local function removeDisplay(character: Model)
	local display = displays[character]
	if display then
		for _, connection in display.Connections do
			connection:Disconnect()
		end
		display.Gui:Destroy()
		display.Attachment:Destroy()
		displays[character] = nil
	end
end

local function unbindCharacter(character: Model)
	removeDisplay(character)
	local connections = characterConnections[character]
	if connections then
		for _, connection in connections do
			connection:Disconnect()
		end
		characterConnections[character] = nil
	end
end

local function createDisplay(character: Model)
	if character == localPlayer.Character or displays[character] then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("UpperTorso")
	if not root or not root:IsA("BasePart") then
		return
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "LocalTerminalScanHudAnchor"
	attachment.Position = Vector3.new(2.2, 1.45, -3.2)
	attachment.Parent = root

	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		attachment:Destroy()
		return
	end

	local gui = TerminalScanObserverClient.CreateHud(attachment, playerGui)
	local attrConnection = character:GetAttributeChangedSignal(TERMINAL_ATTRIBUTE):Connect(function()
		if character:GetAttribute(TERMINAL_ATTRIBUTE) ~= true then
			removeDisplay(character)
		end
	end)
	displays[character] = {
		Attachment = attachment,
		Gui = gui,
		Connections = { attrConnection },
	}
end

local function bindCharacter(player: Player, character: Model)
	removeDisplay(character)
	local function sync()
		if player ~= localPlayer and character:GetAttribute(TERMINAL_ATTRIBUTE) == true then
			createDisplay(character)
		else
			removeDisplay(character)
		end
	end

	characterConnections[character] = {
		character:GetAttributeChangedSignal(TERMINAL_ATTRIBUTE):Connect(sync),
		character.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				unbindCharacter(character)
			end
		end),
		character.ChildAdded:Connect(function(child)
			if child.Name == "HumanoidRootPart" or child.Name == "UpperTorso" then
				sync()
			end
		end),
	}
	task.defer(sync)
end

local function bindPlayer(player: Player)
	local connections: { RBXScriptConnection } = {
		player.CharacterAdded:Connect(function(character)
			bindCharacter(player, character)
		end),
		player.CharacterRemoving:Connect(function(character)
			unbindCharacter(character)
		end),
	}
	playerConnections[player] = connections
	if player.Character then
		bindCharacter(player, player.Character)
	end
end

function TerminalScanObserverClient.Start()
	if started then
		return
	end
	started = true

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		local connections = playerConnections[player]
		if connections then
			for _, connection in connections do
				connection:Disconnect()
			end
			playerConnections[player] = nil
		end
		local character = player.Character
		if character then
			unbindCharacter(character)
		end
	end)
end

return TerminalScanObserverClient
