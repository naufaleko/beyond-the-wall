--!strict
-- MMORPG 70-node Hybrid Mastery Talent Web with Zoom/Pan, pixel-locked connector lines, and procedural vector icons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MasteryConfig = require(SurvivalShared:WaitForChild("MasteryConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

type MasterySnapshot = SurvivalTypes.MasterySnapshot
type MasteryTrack = SurvivalTypes.MasteryTrack
type PerkDefinition = MasteryConfig.PerkDefinition

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

local CANVAS_W = 860
local CANVAS_H = 580

local ShdMasteryWeb = {}

local selectedTrack: MasteryTrack = "Artisan"
local selectedNodeId: string = "AlloyBlueprints"
local zoomFactor: number = 1.0 -- 1.0 = exact full-fit view (min zoom out)
local panOffset: Vector2 = Vector2.zero
local activeConnections: { RBXScriptConnection } = {}
local activeSpringTween: Tween? = nil

local MAX_ZOOM_FACTOR = 2.15
local RUBBER_MAX_STRETCH = 110

local function cleanupConnections()
	for _, conn in activeConnections do
		conn:Disconnect()
	end
	table.clear(activeConnections)
	if activeSpringTween then
		activeSpringTween:Cancel()
		activeSpringTween = nil
	end
end

-- Asymptotic rubber-band curve so dragging past bounds feels elastic instead of hitting a hard wall
local function applyRubberBand(value: number, limit: number): number
	if value > limit then
		local over = value - limit
		return limit + (RUBBER_MAX_STRETCH * over) / (over + RUBBER_MAX_STRETCH * 1.45)
	elseif value < -limit then
		local over = -limit - value
		return -limit - (RUBBER_MAX_STRETCH * over) / (over + RUBBER_MAX_STRETCH * 1.45)
	end
	return value
end

local function make(className: string, parent: Instance, props: { [string]: any }): any
	local inst = Instance.new(className) :: any
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function isInList(list: { string }?, target: string): boolean
	if not list then
		return false
	end
	return table.find(list, target) ~= nil
end

-- Crisp procedural vector icon renderer (pure Roblox Gui primitives so icons stay razor-sharp at any zoom)
local function buildVectorIcon(parent: GuiObject, iconKey: string, color: Color3, sizePx: number, counterRotate: number?)
	local box: Frame = make("Frame", parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(sizePx, sizePx),
		Rotation = counterRotate or 0,
		BackgroundTransparency = 1,
		ZIndex = 4,
	})

	local function bar(x: number, y: number, w: number, h: number, rot: number?, radius: number?)
		local f = make("Frame", box, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			Rotation = rot or 0,
			BackgroundColor3 = color,
			ZIndex = 5,
		})
		if radius then
			ShdUiTheme.AddCorner(f, radius)
		end
		return f
	end

	local function ring(x: number, y: number, w: number, h: number, thick: number, radius: number, rot: number?)
		local f = make("Frame", box, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			Rotation = rot or 0,
			BackgroundTransparency = 1,
			ZIndex = 5,
		})
		ShdUiTheme.AddCorner(f, radius)
		ShdUiTheme.AddStroke(f, color, thick, 0)
		return f
	end

	if iconKey == "cross" then
		bar(0.5, 0.5, 0.72, 0.24, 0, 2)
		bar(0.5, 0.5, 0.24, 0.72, 0, 2)
	elseif iconKey == "target" then
		ring(0.5, 0.5, 0.66, 0.66, 2, 999)
		bar(0.5, 0.5, 0.16, 0.16, 0, 999)
		bar(0.5, 0.10, 0.10, 0.22)
		bar(0.5, 0.90, 0.10, 0.22)
		bar(0.10, 0.5, 0.22, 0.10)
		bar(0.90, 0.5, 0.22, 0.10)
	elseif iconKey == "sword" then
		bar(0.55, 0.45, 0.14, 0.76, 45, 1)
		bar(0.36, 0.64, 0.42, 0.12, 45, 1)
		bar(0.24, 0.76, 0.12, 0.26, 45, 1)
	elseif iconKey == "hammer" then
		bar(0.45, 0.58, 0.14, 0.68, 45, 1)
		bar(0.64, 0.34, 0.52, 0.26, 45, 2)
	elseif iconKey == "shield" then
		ring(0.5, 0.48, 0.62, 0.72, 2.2, 6)
		bar(0.5, 0.48, 0.12, 0.44, 0, 1)
		bar(0.5, 0.44, 0.36, 0.12, 0, 1)
	elseif iconKey == "bolt" then
		bar(0.54, 0.28, 0.14, 0.42, 24)
		bar(0.50, 0.50, 0.36, 0.12, 0)
		bar(0.46, 0.72, 0.14, 0.42, 24)
	elseif iconKey == "crown" then
		bar(0.5, 0.76, 0.74, 0.16, 0, 2)
		bar(0.22, 0.52, 0.14, 0.44, -14, 1)
		bar(0.50, 0.46, 0.14, 0.54, 0, 1)
		bar(0.78, 0.52, 0.14, 0.44, 14, 1)
	elseif iconKey == "gem" then
		ring(0.5, 0.5, 0.56, 0.56, 2, 3, 45)
		bar(0.5, 0.5, 0.24, 0.24, 45, 2)
	elseif iconKey == "gear" then
		ring(0.5, 0.5, 0.46, 0.46, 2.2, 999)
		bar(0.5, 0.5, 0.14, 0.82, 0, 1)
		bar(0.5, 0.5, 0.82, 0.14, 0, 1)
		bar(0.5, 0.5, 0.14, 0.74, 45, 1)
		bar(0.5, 0.5, 0.74, 0.14, 45, 1)
	elseif iconKey == "anvil" then
		bar(0.5, 0.36, 0.76, 0.22, 0, 2)
		bar(0.5, 0.56, 0.36, 0.22, 0, 1)
		bar(0.5, 0.76, 0.64, 0.16, 0, 2)
	elseif iconKey == "ammo" then
		bar(0.35, 0.56, 0.20, 0.58, 0, 3)
		bar(0.65, 0.56, 0.20, 0.58, 0, 3)
		bar(0.35, 0.24, 0.14, 0.18, 0, 999)
		bar(0.65, 0.24, 0.14, 0.18, 0, 999)
	elseif iconKey == "flame" then
		bar(0.5, 0.54, 0.44, 0.44, 45, 5)
		bar(0.5, 0.34, 0.26, 0.26, 45, 4)
	elseif iconKey == "eye" then
		ring(0.5, 0.5, 0.78, 0.44, 2, 999)
		bar(0.5, 0.5, 0.24, 0.24, 0, 999)
	elseif iconKey == "recycle" then
		ring(0.5, 0.5, 0.64, 0.64, 2, 999)
		bar(0.5, 0.20, 0.20, 0.20, 45)
		bar(0.76, 0.66, 0.20, 0.20, 45)
		bar(0.24, 0.66, 0.20, 0.20, 45)
	elseif iconKey == "skull" then
		ring(0.5, 0.42, 0.56, 0.52, 2, 999)
		bar(0.38, 0.42, 0.12, 0.12, 0, 999)
		bar(0.62, 0.42, 0.12, 0.12, 0, 999)
		bar(0.5, 0.76, 0.34, 0.16, 0, 2)
	else
		-- Star / Keystone default
		bar(0.5, 0.5, 0.52, 0.52, 45, 2)
		bar(0.5, 0.5, 0.52, 0.52, 0, 2)
	end
end

local function drawConnectorLine(parent: GuiObject, x1: number, y1: number, x2: number, y2: number, color: Color3, thickness: number, alpha: number)
	local dx = x2 - x1
	local dy = y2 - y1
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 2 then
		return
	end
	make("Frame", parent, {
		Name = "WebLine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5),
		Size = UDim2.fromOffset(dist, thickness),
		Rotation = math.deg(math.atan2(dy, dx)),
		BackgroundColor3 = color,
		BackgroundTransparency = alpha,
		ZIndex = 1,
	})
end

function ShdMasteryWeb.Render(
	hostPane: Frame,
	snap: MasterySnapshot,
	inShelter: boolean,
	isTouch: boolean,
	remotes: any,
	onRefresh: () -> ()
)
	cleanupConnections()
	local existing = hostPane:FindFirstChild("ShdMasteryWebRoot")
	if existing then
		existing:Destroy()
	end
	for _, child in hostPane:GetChildren() do
		if child:IsA("GuiObject") and child.Name ~= "ShdMasteryWebRoot" then
			child.Visible = false
		end
	end

	local perksMap: { [string]: PerkDefinition } = MasteryConfig.Perks :: any
	local unlocked = snap.UnlockedNodes or {}
	local activeKeystones = snap.ActivePerks or {}
	local availMp = snap.MasteryPointsAvailable or 0

	local root: Frame = make("Frame", hostPane, {
		Name = "ShdMasteryWebRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
	})

	-- Top Header: 5 Track Tabs + Global MP + Respec
	local topBar: Frame = make("Frame", root, {
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.08,
	})
	ShdUiTheme.AddStroke(topBar, C.Hairline, 1, 0.45)

	local trackTabs = make("Frame", topBar, {
		Position = UDim2.fromOffset(8, 5),
		Size = UDim2.new(1, -290, 0, 38),
		BackgroundTransparency = 1,
	})
	local tLayout = Instance.new("UIListLayout")
	tLayout.FillDirection = Enum.FillDirection.Horizontal
	tLayout.Padding = UDim.new(0, 8)
	tLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tLayout.Parent = trackTabs

	for _, track in MasteryConfig.TrackList do
		local prog = snap.Tracks[track]
		local lv = if prog then prog.Level else 1
		local isSel = track == selectedTrack
		local btn: TextButton = make("TextButton", trackTabs, {
			Size = UDim2.fromOffset(if isTouch then 92 else 118, 36),
			BackgroundColor3 = if isSel then C.SignalOrange else C.Surface,
			TextColor3 = if isSel then C.OrangeInk else C.TextPrimary,
			Font = F.Bold,
			TextSize = 13,
			Text = string.format("%s LV%d", string.upper(string.sub(track, 1, 3)), lv),
			AutoButtonColor = false,
		})
		ShdUiTheme.AddCorner(btn, 4)
		btn.Activated:Connect(function()
			selectedTrack = track
			zoomFactor = 1.0
			panOffset = Vector2.zero
			local list = (MasteryConfig.TreeByTrack :: { [MasteryTrack]: { string } })[track]
			if list and #list > 0 then
				selectedNodeId = list[1]
			end
			onRefresh()
		end)
	end

	make("TextLabel", topBar, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -126, 0.5, 0),
		Size = UDim2.fromOffset(146, 34),
		BackgroundColor3 = C.Surface,
		Font = F.Mono,
		TextSize = 14,
		TextColor3 = C.SignalOrange,
		Text = string.format("MP: %d | KS: %d/%d", availMp, #activeKeystones, MasteryConfig.MaxActivePerks),
	})

	local respecBtn: TextButton = make("TextButton", topBar, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(110, 36),
		BackgroundColor3 = if inShelter then C.SurfaceAlt else C.Surface,
		TextColor3 = if inShelter then C.TextPrimary else C.TextMuted,
		Font = F.Bold,
		TextSize = 12,
		Text = if inShelter then "RESPEC MP" else "SHELTER ONLY",
		AutoButtonColor = false,
	})
	ShdUiTheme.AddCorner(respecBtn, 4)
	ShdUiTheme.AddStroke(respecBtn, C.Hairline, 1, 0.35)
	respecBtn.Activated:Connect(function()
		if inShelter and remotes and remotes.StatAdjustRequest then
			remotes.StatAdjustRequest:FireServer("RespecNodes", nil)
		end
	end)

	-- Zoomable & Pannable Viewport Frame (Left/Center)
	local bodyY = 56
	local inspWidth = if isTouch then 240 else 296
	local viewport: Frame = make("Frame", root, {
		Name = "WebViewport",
		Position = UDim2.fromOffset(0, bodyY),
		Size = UDim2.new(1, -(inspWidth + 10), 1, -bodyY),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0.08,
		ClipsDescendants = true,
	})
	ShdUiTheme.AddStroke(viewport, C.Hairline, 1, 0.4)

	-- Fixed-space Graph Canvas centered inside viewport + driven by UIScale so Lines & Nodes NEVER misalign!
	local canvas: Frame = make("Frame", viewport, {
		Name = "GraphCanvas",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, panOffset.X, 0.5, panOffset.Y),
		Size = UDim2.fromOffset(CANVAS_W, CANVAS_H),
		BackgroundTransparency = 1,
	})
	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1.0
	uiScale.Parent = canvas

	local function getFitScale(): number
		local vp = viewport.AbsoluteSize
		if vp.X < 60 or vp.Y < 60 then
			return 1.0
		end
		local sx = (vp.X * 0.94) / CANVAS_W
		local sy = (vp.Y * 0.94) / CANVAS_H
		return math.clamp(math.min(sx, sy), 0.72, 1.45)
	end

	local function getPanBounds(): (number, number)
		local vp = viewport.AbsoluteSize
		local actualScale = getFitScale() * zoomFactor
		local scaledW = CANVAS_W * actualScale
		local scaledH = CANVAS_H * actualScale
		-- At 100% fit view, bounds are (0, 0) so any drag rubber-bands right back to center
		local maxX = math.max(0, (scaledW - vp.X) * 0.5 + 16)
		local maxY = math.max(0, (scaledH - vp.Y) * 0.5 + 16)
		if zoomFactor <= 1.01 then
			return 0, 0
		end
		return maxX, maxY
	end

	local zoomLbl: TextLabel
	local rawDragOffset: Vector2 = panOffset

	local function applyZoomAndPan(allowOvershoot: boolean?, animateSnap: boolean?)
		-- Max zoom out is strictly locked to full-fit (zoomFactor >= 1.0)
		zoomFactor = math.clamp(zoomFactor, 1.0, MAX_ZOOM_FACTOR)
		local actualScale = getFitScale() * zoomFactor
		uiScale.Scale = actualScale

		local maxX, maxY = getPanBounds()
		if allowOvershoot then
			panOffset = Vector2.new(
				applyRubberBand(rawDragOffset.X, maxX),
				applyRubberBand(rawDragOffset.Y, maxY)
			)
			if activeSpringTween then
				activeSpringTween:Cancel()
				activeSpringTween = nil
			end
			canvas.Position = UDim2.new(0.5, panOffset.X, 0.5, panOffset.Y)
		else
			local clampedX = math.clamp(panOffset.X, -maxX, maxX)
			local clampedY = math.clamp(panOffset.Y, -maxY, maxY)
			local target = Vector2.new(clampedX, clampedY)
			local needsSnap = (target - panOffset).Magnitude > 0.5
			panOffset = target
			rawDragOffset = target
			if activeSpringTween then
				activeSpringTween:Cancel()
				activeSpringTween = nil
			end
			local targetPos = UDim2.new(0.5, target.X, 0.5, target.Y)
			if animateSnap and needsSnap then
				local tw = TweenService:Create(
					canvas,
					TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Position = targetPos }
				)
				activeSpringTween = tw
				tw:Play()
			else
				canvas.Position = targetPos
			end
		end

		if zoomLbl then
			zoomLbl.Text = string.format("%d%%", math.floor(zoomFactor * 100 + 0.5))
		end
	end

	-- Zoom Controls Overlay (Top-Right inside Viewport)
	local zoomBar: Frame = make("Frame", viewport, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(176, 36),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.1,
		ZIndex = 10,
	})
	ShdUiTheme.AddCorner(zoomBar, 4)
	ShdUiTheme.AddStroke(zoomBar, C.Hairline, 1, 0.35)
	local zLayout = Instance.new("UIListLayout")
	zLayout.FillDirection = Enum.FillDirection.Horizontal
	zLayout.Padding = UDim.new(0, 4)
	zLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	zLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	zLayout.Parent = zoomBar

	local zOut: TextButton = make("TextButton", zoomBar, {
		Size = UDim2.fromOffset(32, 28), BackgroundColor3 = C.SurfaceAlt, TextColor3 = C.TextPrimary,
		Font = F.Bold, TextSize = 16, Text = "-", AutoButtonColor = false, ZIndex = 11,
	})
	ShdUiTheme.AddCorner(zOut, 3)
	zoomLbl = make("TextLabel", zoomBar, {
		Size = UDim2.fromOffset(48, 28), BackgroundTransparency = 1, TextColor3 = C.SignalOrange,
		Font = F.Mono, TextSize = 12, Text = string.format("%d%%", math.floor(zoomFactor * 100 + 0.5)), ZIndex = 11,
	})
	local zIn: TextButton = make("TextButton", zoomBar, {
		Size = UDim2.fromOffset(32, 28), BackgroundColor3 = C.SurfaceAlt, TextColor3 = C.TextPrimary,
		Font = F.Bold, TextSize = 16, Text = "+", AutoButtonColor = false, ZIndex = 11,
	})
	ShdUiTheme.AddCorner(zIn, 3)
	local zReset: TextButton = make("TextButton", zoomBar, {
		Size = UDim2.fromOffset(46, 28), BackgroundColor3 = C.Surface, TextColor3 = C.TextSecondary,
		Font = F.Mono, TextSize = 11, Text = "FIT", AutoButtonColor = false, ZIndex = 11,
	})
	ShdUiTheme.AddCorner(zReset, 3)

	zOut.Activated:Connect(function()
		zoomFactor -= 0.18
		applyZoomAndPan(false, true)
	end)
	zIn.Activated:Connect(function()
		zoomFactor += 0.18
		applyZoomAndPan(false, true)
	end)
	zReset.Activated:Connect(function()
		zoomFactor = 1.0
		panOffset = Vector2.zero
		rawDragOffset = Vector2.zero
		applyZoomAndPan(false, true)
	end)

	-- Sync fit scale on initial layout & viewport resize
	applyZoomAndPan(false, false)
	table.insert(activeConnections, viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		applyZoomAndPan(false, false)
	end))

	-- Mouse wheel zoom & elastic rubber-band drag-pan on viewport
	local draggingPan = false
	local lastPanPos = Vector2.zero
	viewport.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingPan = true
			if activeSpringTween then
				activeSpringTween:Cancel()
				activeSpringTween = nil
			end
			rawDragOffset = panOffset
			lastPanPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	viewport.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomFactor += input.Position.Z * 0.14
			applyZoomAndPan(false, true)
		end
	end)
	table.insert(activeConnections, UserInputService.InputChanged:Connect(function(input: InputObject)
		if draggingPan and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local cur = Vector2.new(input.Position.X, input.Position.Y)
			rawDragOffset += (cur - lastPanPos)
			lastPanPos = cur
			applyZoomAndPan(true, false)
		end
	end))
	table.insert(activeConnections, UserInputService.InputEnded:Connect(function(input: InputObject)
		if draggingPan and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			draggingPan = false
			-- Spring elastically back inside bounds (or recenter to 0,0 at fit zoom)
			applyZoomAndPan(false, true)
		end
	end))
	root.Destroying:Connect(cleanupConnections)

	-- Helper converting normalized PosX/PosY into exact pixel coordinates shared by BOTH lines and nodes!
	local function nodeXY(def: PerkDefinition): (number, number)
		return def.PosX * CANVAS_W, 40 + def.PosY * (CANVAS_H - 64)
	end

	-- Branch headers inside canvas
	local branches = (MasteryConfig.TrackBranches :: { [MasteryTrack]: { string } })[selectedTrack]
	if branches then
		local xs = { 0.19, 0.50, 0.81 }
		for i = 1, 3 do
			make("TextLabel", canvas, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(CANVAS_W * xs[i], 6),
				Size = UDim2.fromOffset(172, 22),
				BackgroundColor3 = C.SmokeGlass,
				BackgroundTransparency = 0.2,
				Font = F.Mono,
				TextSize = 11,
				TextColor3 = C.TextMuted,
				Text = branches[i] or "",
				ZIndex = 2,
			})
		end
	end

	local trackNodes = (MasteryConfig.TreeByTrack :: { [MasteryTrack]: { string } })[selectedTrack] or {}
	local trackProg = snap.Tracks[selectedTrack]
	local trackLv = if trackProg then trackProg.Level else 1

	-- 1. Draw Pixel-Locked Constellation Lines (exact same nodeXY as nodes!)
	for _, nId in trackNodes do
		local def = perksMap[nId]
		if def and def.Parents then
			local x2, y2 = nodeXY(def)
			for _, pId in def.Parents do
				local pDef = perksMap[pId]
				if pDef then
					local x1, y1 = nodeXY(pDef)
					local bothOwned = isInList(unlocked, nId) and isInList(unlocked, pId)
					local pOwned = isInList(unlocked, pId)
					local col = if bothOwned then C.SafeEmerald elseif pOwned then C.SignalOrange else C.Hairline
					drawConnectorLine(canvas, x1, y1, x2, y2, col, if bothOwned then 3 else 2, if pOwned then 0.12 else 0.52)
				end
			end
		end
	end

	if not isInList(trackNodes, selectedNodeId) and #trackNodes > 0 then
		selectedNodeId = trackNodes[1]
	end

	-- 2. Draw 14 Circular / Diamond Nodes with Procedural Vector Icons (exact same nodeXY!)
	for _, nId in trackNodes do
		local def = perksMap[nId]
		if not def then
			continue
		end
		local cx, cy = nodeXY(def)
		local isOwned = isInList(unlocked, nId)
		local isEquipped = isInList(activeKeystones, nId)
		local parentOk = true
		if def.Parents and #def.Parents > 0 then
			parentOk = false
			for _, pId in def.Parents do
				if isInList(unlocked, pId) then
					parentOk = true
					break
				end
			end
		end
		local canBuy = not isOwned and parentOk and trackLv >= def.UnlockLevel and availMp >= (def.CostMP or 1)
		local isSel = selectedNodeId == nId

		local sz = if def.IsKeystone then 60 elseif def.IsMinor then 48 else 54
		local bgCol = if isEquipped
			then C.OrangeDim
			elseif isOwned then C.SafeBg
			elseif canBuy then C.SurfaceAlt
			else C.Surface
		local strokeCol = if isSel
			then C.OrangeGlow
			elseif isEquipped then C.AmberWarning
			elseif isOwned then C.SafeEmerald
			elseif canBuy then C.SignalOrange
			else C.Hairline
		local iconCol = if isEquipped
			then C.AmberWarning
			elseif isOwned then C.SafeEmerald
			elseif canBuy then C.SignalOrange
			else C.TextMuted

		local nodeBtn: TextButton = make("TextButton", canvas, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx, cy),
			Size = UDim2.fromOffset(sz, sz),
			Rotation = if def.IsKeystone then 45 else 0,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			ZIndex = 3,
		})
		nodeBtn:SetAttribute("ShdSkipHoverFx", true)

		-- Shape-matched clean concentric halo ring (avoids square bounding-box glow bleed on 3D SurfaceGui)
		local isLit = isEquipped or isOwned or canBuy or isSel
		local haloStroke: UIStroke? = nil
		if isLit then
			local halo: Frame = make("Frame", nodeBtn, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(sz + 8, sz + 8),
				BackgroundTransparency = 1,
				ZIndex = 2,
			})
			local haloCorner = Instance.new("UICorner")
			haloCorner.CornerRadius = if def.IsKeystone then UDim.new(0, 10) else UDim.new(0.5, 0)
			haloCorner.Parent = halo
			haloStroke = ShdUiTheme.AddStroke(halo, strokeCol, if isSel then 2.0 else 1.4, if isSel then 0.42 else 0.68)
		end

		-- Clean circular/diamond body using exact UDim(0.5, 0) radius so no square corners bleed
		local bodyFrame: Frame = make("Frame", nodeBtn, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = bgCol,
			BackgroundTransparency = 0,
			ZIndex = 3,
		})
		local bodyCorner = Instance.new("UICorner")
		bodyCorner.CornerRadius = if def.IsKeystone then UDim.new(0, 8) else UDim.new(0.5, 0)
		bodyCorner.Parent = bodyFrame
		local bodyStroke = ShdUiTheme.AddStroke(bodyFrame, strokeCol, if isSel then 2.6 else 1.8, 0.04)

		-- Subtle inner bevel ring for active/unlocked nodes
		if isOwned or isEquipped then
			local innerRing: Frame = make("Frame", bodyFrame, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(sz - 8, sz - 8),
				BackgroundTransparency = 1,
				ZIndex = 3,
			})
			local innerCorner = Instance.new("UICorner")
			innerCorner.CornerRadius = if def.IsKeystone then UDim.new(0, 6) else UDim.new(0.5, 0)
			innerCorner.Parent = innerRing
			ShdUiTheme.AddStroke(innerRing, strokeCol, 1, 0.65)
		end

		buildVectorIcon(bodyFrame, def.IconKey, iconCol, math.floor(sz * 0.54), if def.IsKeystone then -45 else 0)

		nodeBtn.MouseEnter:Connect(function()
			TweenService:Create(bodyStroke, ShdUiTheme.Tweens.SnapOut, { Thickness = 3.0 }):Play()
			if haloStroke then
				TweenService:Create(haloStroke, ShdUiTheme.Tweens.SnapOut, { Transparency = 0.25 }):Play()
			end
		end)
		nodeBtn.MouseLeave:Connect(function()
			TweenService:Create(bodyStroke, ShdUiTheme.Tweens.SnapOut, { Thickness = if isSel then 2.6 else 1.8 }):Play()
			if haloStroke then
				TweenService:Create(haloStroke, ShdUiTheme.Tweens.SnapOut, { Transparency = if isSel then 0.42 else 0.68 }):Play()
			end
		end)

		make("TextLabel", canvas, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(cx, cy + sz * 0.5 + 6),
			Size = UDim2.fromOffset(138, 18),
			BackgroundTransparency = 1,
			Font = F.Bold,
			TextSize = 12,
			TextColor3 = if isOwned or isSel then C.TextPrimary else C.TextSecondary,
			Text = def.DisplayName,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 4,
		})

		nodeBtn.Activated:Connect(function()
			selectedNodeId = nId
			onRefresh()
		end)
	end

	-- Right Inspector Panel
	local insp: Frame = make("Frame", root, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, bodyY),
		Size = UDim2.new(0, inspWidth, 1, -bodyY),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.06,
	})
	ShdUiTheme.AddStroke(insp, C.Hairline, 1, 0.35)

	local cur = perksMap[selectedNodeId]
	if cur then
		local isOwned = isInList(unlocked, cur.Id)
		local isEquipped = isInList(activeKeystones, cur.Id)
		local parentOk = true
		local parentNames: { string } = {}
		if cur.Parents and #cur.Parents > 0 then
			parentOk = false
			for _, pId in cur.Parents do
				local pDef = perksMap[pId]
				table.insert(parentNames, if pDef then pDef.DisplayName else pId)
				if isInList(unlocked, pId) then
					parentOk = true
				end
			end
		end
		local lvOk = trackLv >= cur.UnlockLevel
		local mpCost = cur.CostMP or 1
		local canUnlock = not isOwned and parentOk and lvOk and availMp >= mpCost

		local badgeIconBox: Frame = make("Frame", insp, {
			Position = UDim2.fromOffset(14, 14),
			Size = UDim2.fromOffset(42, 42),
			BackgroundColor3 = C.Surface,
		})
		ShdUiTheme.AddCorner(badgeIconBox, 6)
		ShdUiTheme.AddStroke(badgeIconBox, if cur.IsKeystone then C.AmberWarning else C.SignalOrange, 1.4, 0.2)
		buildVectorIcon(badgeIconBox, cur.IconKey, if cur.IsKeystone then C.AmberWarning else C.SignalOrange, 26, 0)

		make("TextLabel", insp, {
			Position = UDim2.fromOffset(66, 14),
			Size = UDim2.new(1, -80, 0, 16),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if cur.IsKeystone then C.AmberWarning else C.SignalOrange,
			Text = string.format("%s // %s", cur.NodeCode, if cur.IsKeystone then "KEYSTONE" else "PASSIVE"),
		})

		make("TextLabel", insp, {
			Position = UDim2.fromOffset(66, 32),
			Size = UDim2.new(1, -80, 0, 26),
			BackgroundTransparency = 1,
			Font = F.Bold,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextPrimary,
			Text = cur.DisplayName,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})

		make("TextLabel", insp, {
			Position = UDim2.fromOffset(14, 72),
			Size = UDim2.new(1, -28, 0, 88),
			BackgroundTransparency = 1,
			Font = F.Body,
			TextSize = 14,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = C.TextSecondary,
			Text = cur.Description,
		})

		make("TextLabel", insp, {
			Position = UDim2.fromOffset(14, 168),
			Size = UDim2.new(1, -28, 0, 22),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if lvOk then C.SafeEmerald else C.CriticalRed,
			Text = string.format("TRACK LEVEL: %d / %d", trackLv, cur.UnlockLevel),
		})

		make("TextLabel", insp, {
			Position = UDim2.fromOffset(14, 194),
			Size = UDim2.new(1, -28, 0, 40),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if parentOk then C.SafeEmerald else C.CriticalRed,
			Text = "PARENT: " .. (if #parentNames > 0 then table.concat(parentNames, " OR ") else "ROOT NODE"),
		})

		local actBtn: TextButton = make("TextButton", insp, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -16),
			Size = UDim2.new(1, -28, 0, 48),
			BackgroundColor3 = if canUnlock or (isOwned and cur.IsKeystone and inShelter) then C.SignalOrange else C.SurfaceAlt,
			TextColor3 = if canUnlock or (isOwned and cur.IsKeystone and inShelter) then C.OrangeInk else C.TextMuted,
			Font = F.Bold,
			TextSize = 15,
			AutoButtonColor = false,
		})
		ShdUiTheme.AddCorner(actBtn, 4)

		if not isOwned then
			actBtn.Text = if canUnlock
				then string.format("UNLOCK NODE (%d MP)", mpCost)
				elseif not lvOk then string.format("REQUIRES %s LV %d", string.upper(cur.Track), cur.UnlockLevel)
				elseif not parentOk then "UNLOCK PARENT FIRST"
				else string.format("NEED %d GLOBAL MP", mpCost)
			actBtn.Activated:Connect(function()
				if canUnlock and remotes and remotes.StatAdjustRequest then
					remotes.StatAdjustRequest:FireServer("UnlockNode", cur.Id)
				end
			end)
		elseif cur.IsKeystone then
			actBtn.Text = if not inShelter
				then "RETURN TO SHELTER TO SWAP"
				elseif isEquipped then "UNEQUIP KEYSTONE"
				else "EQUIP KEYSTONE"
			actBtn.Activated:Connect(function()
				if not inShelter or not remotes or not remotes.EquipPerksRequest then
					return
				end
				local nextList = table.clone(activeKeystones)
				local idx = table.find(nextList, cur.Id)
				if idx then
					table.remove(nextList, idx)
				else
					if #nextList >= MasteryConfig.MaxActivePerks then
						table.remove(nextList, 1)
					end
					table.insert(nextList, cur.Id)
				end
				remotes.EquipPerksRequest:FireServer(nextList)
			end)
		else
			actBtn.Text = "PERMANENT PASSIVE ACTIVE"
		end
	end
end

return ShdMasteryWeb
