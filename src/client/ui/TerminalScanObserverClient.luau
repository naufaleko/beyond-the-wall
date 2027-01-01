--!strict
-- Renders a fixed world-space 3D hologram HUD in front of other players browsing menus,
-- using a skeleton loading UI layout (shimmer placeholder blocks) instead of a billboarded figure.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SurvivalTypes = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival"):WaitForChild("SurvivalTypes")
)

export type TerminalScanObserverClient = {
	Start: () -> (),
	CreateHud: (adornee: BasePart, parent: Instance, face: Enum.NormalId?, isBackFace: boolean?) -> SurfaceGui,
}

local TerminalScanObserverClient = {}
local localPlayer = Players.LocalPlayer

local TERMINAL_ATTRIBUTE = SurvivalTypes.Attributes.InMenuTerminal
local HOLO_FOLDER_NAME = "ShdClientTerminalHolos"
local CANVAS_SIZE = Vector2.new(520, 320)
local PANEL_SIZE_STUDS = Vector3.new(3.65, 2.25, 0.02)
local PANEL_OFFSET_LOCAL = Vector3.new(0.0, 0.92, -2.95)
local PANEL_TILT_RAD = math.rad(10)

local CYAN = Color3.fromRGB(72, 214, 245)
local ORANGE = Color3.fromRGB(255, 134, 42)
local GLASS_BG = Color3.fromRGB(8, 17, 27)
local BLOCK_BASE = Color3.fromRGB(34, 58, 78)
local BLOCK_ALT = Color3.fromRGB(26, 46, 64)
local BLOCK_BRIGHT = Color3.fromRGB(110, 178, 214)
local BLOCK_ACCENT = Color3.fromRGB(190, 112, 54)

type ObserverDisplay = {
	Character: Model,
	Root: BasePart,
	PanelPart: Part,
	FrontGui: SurfaceGui,
	BackGui: SurfaceGui,
	Shimmers: { UIGradient },
	PhaseOffset: number,
	Connections: { RBXScriptConnection },
}

local displays: { [Model]: ObserverDisplay } = {}
local characterConnections: { [Model]: { RBXScriptConnection } } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local renderConn: RBXScriptConnection? = nil
local holoFolder: Folder? = nil
local started = false

local function getOrCreateHoloFolder(): Folder
	if holoFolder and holoFolder.Parent then
		return holoFolder
	end
	local existing = Workspace:FindFirstChild(HOLO_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		holoFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = HOLO_FOLDER_NAME
	folder.Parent = Workspace
	holoFolder = folder
	return folder
end

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addShimmerBlock(
	parent: Instance,
	shimmers: { UIGradient },
	pos: UDim2,
	size: UDim2,
	baseColor: Color3,
	highlightColor: Color3,
	radius: number,
	transparency: number
): Frame
	local f = Instance.new("Frame")
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = baseColor
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	addCorner(f, radius)

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, baseColor),
		ColorSequenceKeypoint.new(0.35, baseColor),
		ColorSequenceKeypoint.new(0.5, highlightColor),
		ColorSequenceKeypoint.new(0.65, baseColor),
		ColorSequenceKeypoint.new(1.0, baseColor),
	})
	grad.Rotation = 16
	grad.Offset = Vector2.new(-1, 0)
	grad.Parent = f
	table.insert(shimmers, grad)

	return f
end

local function buildSkeletonTerminal(root: Frame, isBackFace: boolean): { UIGradient }
	local shimmers: { UIGradient } = {}
	local alphaBoost = if isBackFace then 0.16 else 0.0

	-- Outer translucent glass frame with clean glowing border
	local panel = Instance.new("Frame")
	panel.Name = "SkeletonPanel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = GLASS_BG
	panel.BackgroundTransparency = math.clamp(0.24 + alphaBoost, 0, 0.85)
	panel.BorderSizePixel = 0
	panel.Parent = root
	addCorner(panel, 10)

	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = 2.0
	stroke.Transparency = math.clamp(0.20 + alphaBoost, 0, 0.85)
	stroke.Parent = panel

	local topAccent = Instance.new("Frame")
	topAccent.Size = UDim2.new(1, 0, 0, 4)
	topAccent.BackgroundColor3 = ORANGE
	topAccent.BackgroundTransparency = math.clamp(0.15 + alphaBoost, 0, 0.85)
	topAccent.BorderSizePixel = 0
	topAccent.Parent = panel

	-- Top navigation tab skeleton pills
	local topBar = Instance.new("Frame")
	topBar.Position = UDim2.fromOffset(20, 18)
	topBar.Size = UDim2.new(1, -40, 0, 34)
	topBar.BackgroundTransparency = 1
	topBar.Parent = panel

	addShimmerBlock(topBar, shimmers, UDim2.fromOffset(0, 4), UDim2.fromOffset(78, 26), BLOCK_ACCENT, ORANGE, 5, 0.25 + alphaBoost)
	addShimmerBlock(topBar, shimmers, UDim2.fromOffset(88, 4), UDim2.fromOffset(70, 26), BLOCK_BASE, BLOCK_BRIGHT, 5, 0.30 + alphaBoost)
	addShimmerBlock(topBar, shimmers, UDim2.fromOffset(168, 4), UDim2.fromOffset(82, 26), BLOCK_BASE, BLOCK_BRIGHT, 5, 0.30 + alphaBoost)
	addShimmerBlock(topBar, shimmers, UDim2.fromOffset(260, 4), UDim2.fromOffset(66, 26), BLOCK_BASE, BLOCK_BRIGHT, 5, 0.30 + alphaBoost)
	addShimmerBlock(topBar, shimmers, UDim2.new(1, -34, 0, 4), UDim2.fromOffset(34, 26), BLOCK_ALT, BLOCK_BRIGHT, 5, 0.32 + alphaBoost)

	local divider = Instance.new("Frame")
	divider.Position = UDim2.fromOffset(20, 60)
	divider.Size = UDim2.new(1, -40, 0, 1)
	divider.BackgroundColor3 = CYAN
	divider.BackgroundTransparency = math.clamp(0.45 + alphaBoost, 0, 0.9)
	divider.BorderSizePixel = 0
	divider.Parent = panel

	-- Left column: profile / active item skeleton card
	local leftCard = Instance.new("Frame")
	leftCard.Position = UDim2.fromOffset(20, 74)
	leftCard.Size = UDim2.fromOffset(146, 198)
	leftCard.BackgroundColor3 = BLOCK_ALT
	leftCard.BackgroundTransparency = math.clamp(0.55 + alphaBoost, 0, 0.9)
	leftCard.BorderSizePixel = 0
	leftCard.Parent = panel
	addCorner(leftCard, 7)

	addShimmerBlock(leftCard, shimmers, UDim2.fromOffset(14, 14), UDim2.fromOffset(118, 76), BLOCK_BASE, BLOCK_BRIGHT, 6, 0.25 + alphaBoost)
	addShimmerBlock(leftCard, shimmers, UDim2.fromOffset(14, 102), UDim2.fromOffset(96, 14), BLOCK_BASE, BLOCK_BRIGHT, 4, 0.26 + alphaBoost)
	addShimmerBlock(leftCard, shimmers, UDim2.fromOffset(14, 124), UDim2.fromOffset(114, 10), BLOCK_BASE, BLOCK_BRIGHT, 4, 0.34 + alphaBoost)
	addShimmerBlock(leftCard, shimmers, UDim2.fromOffset(14, 142), UDim2.fromOffset(82, 10), BLOCK_BASE, BLOCK_BRIGHT, 4, 0.34 + alphaBoost)
	addShimmerBlock(leftCard, shimmers, UDim2.fromOffset(14, 166), UDim2.fromOffset(118, 18), BLOCK_ACCENT, ORANGE, 5, 0.28 + alphaBoost)

	-- Right column: 2x2 skeleton UI module cards
	local cardPositions = {
		Vector2.new(182, 74),
		Vector2.new(346, 74),
		Vector2.new(182, 178),
		Vector2.new(346, 178),
	}
	for idx, p in cardPositions do
		local card = Instance.new("Frame")
		card.Position = UDim2.fromOffset(p.X, p.Y)
		card.Size = UDim2.fromOffset(154, 94)
		card.BackgroundColor3 = BLOCK_ALT
		card.BackgroundTransparency = math.clamp(0.55 + alphaBoost, 0, 0.9)
		card.BorderSizePixel = 0
		card.Parent = panel
		addCorner(card, 7)

		local headerCol = if idx == 1 then BLOCK_ACCENT else BLOCK_BASE
		local headerHi = if idx == 1 then ORANGE else BLOCK_BRIGHT
		addShimmerBlock(card, shimmers, UDim2.fromOffset(12, 12), UDim2.fromOffset(74, 12), headerCol, headerHi, 4, 0.26 + alphaBoost)
		addShimmerBlock(card, shimmers, UDim2.fromOffset(12, 34), UDim2.fromOffset(130, 10), BLOCK_BASE, BLOCK_BRIGHT, 4, 0.34 + alphaBoost)
		addShimmerBlock(card, shimmers, UDim2.fromOffset(12, 50), UDim2.fromOffset(102, 10), BLOCK_BASE, BLOCK_BRIGHT, 4, 0.38 + alphaBoost)
		addShimmerBlock(card, shimmers, UDim2.fromOffset(12, 70), UDim2.fromOffset(58, 12), BLOCK_BASE, BLOCK_BRIGHT, 4, 0.30 + alphaBoost)
		addShimmerBlock(card, shimmers, UDim2.fromOffset(108, 70), UDim2.fromOffset(34, 12), BLOCK_BASE, BLOCK_BRIGHT, 4, 0.30 + alphaBoost)
	end

	-- Bottom loading progress bar track + shimmer sweep
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(20, 286)
	track.Size = UDim2.new(1, -40, 0, 14)
	track.BackgroundColor3 = BLOCK_ALT
	track.BackgroundTransparency = math.clamp(0.45 + alphaBoost, 0, 0.9)
	track.BorderSizePixel = 0
	track.Parent = panel
	addCorner(track, 5)

	addShimmerBlock(track, shimmers, UDim2.fromOffset(0, 0), UDim2.fromScale(0.68, 1), BLOCK_BASE, CYAN, 5, 0.16 + alphaBoost)
	return shimmers
end

function TerminalScanObserverClient.CreateHud(
	adornee: BasePart,
	parent: Instance,
	face: Enum.NormalId?,
	isBackFace: boolean?
): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = if isBackFace then "TerminalHoloBackHud" else "TerminalHoloFrontHud"
	gui.Adornee = adornee
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = CANVAS_SIZE
	gui.LightInfluence = 0
	gui.Brightness = if isBackFace then 1.15 else 1.45
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false
	gui.Active = false
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	local root = Instance.new("Frame")
	root.Name = "HoloRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui

	buildSkeletonTerminal(root, isBackFace == true)
	return gui
end

local function computePanelCFrame(root: BasePart, bobY: number): CFrame
	local panelPos = root.CFrame:PointToWorldSpace(PANEL_OFFSET_LOCAL + Vector3.new(0, bobY, 0))
	local lookTarget = root.CFrame:PointToWorldSpace(Vector3.new(0, 0.92 + bobY, 0))
	-- Enum.NormalId.Front (-Z) points straight back at the player reading the hologram
	return CFrame.lookAt(panelPos, lookTarget, root.CFrame.UpVector) * CFrame.Angles(PANEL_TILT_RAD, 0, 0)
end

local function stopRenderLoopIfIdle()
	if renderConn and next(displays) == nil then
		renderConn:Disconnect()
		renderConn = nil
	end
end

local function ensureRenderLoop()
	if renderConn then
		return
	end
	renderConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for char, disp in displays do
			if not char.Parent or not disp.Root.Parent or not disp.PanelPart.Parent then
				continue
			end
			local phase = now * 1.15 + disp.PhaseOffset
			local bobY = math.sin(phase * 1.4) * 0.05
			disp.PanelPart.CFrame = computePanelCFrame(disp.Root, bobY)

			-- Sweep shimmer smoothly left-to-right across skeleton UI blocks
			local sweep = -1.2 + ((phase * 0.72) % 2.4)
			for i, grad in disp.Shimmers do
				local stagger = ((i - 1) % 6) * 0.05
				grad.Offset = Vector2.new(sweep - stagger, 0)
			end
		end
	end)
end

local function removeDisplay(character: Model)
	local display = displays[character]
	if display then
		for _, connection in display.Connections do
			connection:Disconnect()
		end
		display.FrontGui:Destroy()
		display.BackGui:Destroy()
		display.PanelPart:Destroy()
		displays[character] = nil
	end
	stopRenderLoopIfIdle()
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

local function makeFaceSurface(
	adornee: BasePart,
	parent: Instance,
	face: Enum.NormalId,
	isBackFace: boolean
): (SurfaceGui, { UIGradient })
	local gui = Instance.new("SurfaceGui")
	gui.Name = if isBackFace then "TerminalHoloBackHud" else "TerminalHoloFrontHud"
	gui.Adornee = adornee
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = CANVAS_SIZE
	gui.LightInfluence = 0
	gui.Brightness = if isBackFace then 1.15 else 1.45
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false
	gui.Active = false
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	local root = Instance.new("Frame")
	root.Name = "HoloRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui

	local shimmers = buildSkeletonTerminal(root, isBackFace)
	return gui, shimmers
end

local function createDisplay(character: Model)
	if character == localPlayer.Character or displays[character] then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("UpperTorso")
	if not root or not root:IsA("BasePart") then
		return
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end

	local panelPart = Instance.new("Part")
	panelPart.Name = "TerminalHoloPlane_" .. character.Name
	panelPart.Size = PANEL_SIZE_STUDS
	panelPart.Transparency = 1
	panelPart.Anchored = true
	panelPart.CanCollide = false
	panelPart.CanTouch = false
	panelPart.CanQuery = false
	panelPart.CastShadow = false
	panelPart.Massless = true
	panelPart.CFrame = computePanelCFrame(root, 0)
	panelPart.Parent = getOrCreateHoloFolder()

	local frontGui, frontShimmers = makeFaceSurface(panelPart, playerGui, Enum.NormalId.Front, false)
	local backGui, backShimmers = makeFaceSurface(panelPart, playerGui, Enum.NormalId.Back, true)

	local allShimmers: { UIGradient } = {}
	for _, g in frontShimmers do
		table.insert(allShimmers, g)
	end
	for _, g in backShimmers do
		table.insert(allShimmers, g)
	end

	local attrConnection = character:GetAttributeChangedSignal(TERMINAL_ATTRIBUTE):Connect(function()
		if character:GetAttribute(TERMINAL_ATTRIBUTE) ~= true then
			removeDisplay(character)
		end
	end)

	displays[character] = {
		Character = character,
		Root = root,
		PanelPart = panelPart,
		FrontGui = frontGui,
		BackGui = backGui,
		Shimmers = allShimmers,
		PhaseOffset = (math.random() * 1.5),
		Connections = { attrConnection },
	}
	ensureRenderLoop()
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
