--!strict
-- Mastery tree screen: class tabs, the pan and zoom tree, and the details of the chosen perk.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MasteryConfig = require(SurvivalShared:WaitForChild("MasteryConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local ShdIcons = require(script.Parent.Parent:WaitForChild("ShdIcons"))
local ShdMasteryTreeFx = require(script.Parent:WaitForChild("ShdMasteryTreeFx"))

type MasterySnapshot = SurvivalTypes.MasterySnapshot
type MasteryTrack = SurvivalTypes.MasteryTrack
type PerkDefinition = MasteryConfig.PerkDefinition

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

local CANVAS_W = 700
local CANVAS_H = 540
-- Row centres in canvas pixels, keyed by the row's PosY in MasteryConfig
local ROW_Y = table.freeze({ [9] = 62, [25] = 158, [45] = 262, [66] = 366, [86] = 470 }) :: { [number]: number }

local TRACK_ICONS = table.freeze({
	Breaker = "Hammer",
	Medic = "Medkit",
	Scout = "Eye",
	Warden = "Shield",
	Artisan = "Anvil",
}) :: { [string]: string }

local ShdMasteryWeb = {}

type Mount = { Host: Frame, Root: Frame, Signature: string, Track: MasteryTrack }

local selectedTrack: MasteryTrack = "Artisan"
local selectedNodeId: string = "AlloyBlueprints"
local zoomFactor: number = 1.0 -- 1.0 shows the whole tree when it fits
local panOffset: Vector2 = Vector2.zero
local activeConnections: { RBXScriptConnection } = {}
local activeSpringTween: Tween? = nil
local mount: Mount? = nil
-- What the last drawn snapshot had, so a fresh unlock can be told apart from a plain redraw
local seenUnlocked: { [string]: boolean }? = nil
local seenEquipped: { [string]: boolean } = {}
local lastUnlock: { Id: string, At: number }? = nil

local MIN_ZOOM_FACTOR = 0.70
local MAX_ZOOM_FACTOR = 2.40
local RUBBER_MAX_STRETCH = 110
local WHEEL_SINK_ACTION = "ShdMasteryWebWheelSink"

local function cleanupConnections()
	ContextActionService:UnbindAction(WHEEL_SINK_ACTION)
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

local function toSet(list: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, id in list do
		set[id] = true
	end
	return set
end

local function signatureOf(snap: MasterySnapshot, inShelter: boolean): string
	local parts: { string } = { selectedTrack, tostring(inShelter), tostring(snap.MasteryPointsAvailable or 0) }
	for _, track in MasteryConfig.TrackList do
		local prog = snap.Tracks[track]
		table.insert(parts, tostring(if prog then prog.Level else 1))
	end
	table.insert(parts, table.concat(snap.UnlockedNodes or {}, ","))
	table.insert(parts, table.concat(snap.ActivePerks or {}, ","))
	return table.concat(parts, "|")
end

local function nodePos(def: PerkDefinition): Vector2
	local y = ROW_Y[math.round(def.PosY * 100)] or (62 + (def.PosY - 0.09) * 530)
	return Vector2.new(math.round(def.PosX * CANVAS_W), y)
end

local function parentReady(def: PerkDefinition, unlocked: { string }): boolean
	if not def.Parents or #def.Parents == 0 then
		return true
	end
	for _, parentId in def.Parents do
		if isInList(unlocked, parentId) then
			return true
		end
	end
	return false
end

function ShdMasteryWeb.Render(
	hostPane: Frame,
	snap: MasterySnapshot,
	inShelter: boolean,
	isTouch: boolean,
	remotes: any,
	onRefresh: () -> ()
)
	local signature = signatureOf(snap, inShelter)
	local previous = mount
	if previous and previous.Host == hostPane and previous.Root.Parent == hostPane and previous.Signature == signature then
		-- Gold or bag changes refresh the whole menu. The tree did not change, so its motion keeps running.
		return
	end
	local isNewTrack = previous == nil or previous.Root.Parent == nil or previous.Track ~= selectedTrack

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
	mount = { Host = hostPane, Root = root, Signature = signature, Track = selectedTrack }

	-- Header: five classes, points to spend, reset
	local HEADER_H = 48
	local sideW = if isTouch then 210 else 262
	local topBar: Frame = make("Frame", root, {
		Size = UDim2.new(1, 0, 0, HEADER_H),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.2,
	})

	if Players.LocalPlayer then
		Players.LocalPlayer:SetAttribute("SelectedMasteryTrack", selectedTrack)
	end

	local trackTabs = make("Frame", topBar, {
		Name = "MasteryTrackTabs",
		Size = UDim2.new(1, -sideW, 1, 0),
		BackgroundTransparency = 1,
	})
	local trackCount = #MasteryConfig.TrackList
	for index, track in MasteryConfig.TrackList do
		local prog = snap.Tracks[track]
		local lv = if prog then prog.Level else 1
		local isSel = track == selectedTrack
		local btn: TextButton = make("TextButton", trackTabs, {
			Name = "MasteryTrackBtn_" .. track,
			Position = UDim2.fromScale((index - 1) / trackCount, 0),
			Size = UDim2.new(1 / trackCount, -2, 1, 0),
			BackgroundColor3 = C.SurfaceAlt,
			BackgroundTransparency = if isSel then 0.05 else 1,
			Text = "",
			AutoButtonColor = false,
			ClipsDescendants = true,
		})
		local textX = 8
		if not isTouch then
			local icon = ShdIcons.Create(btn, TRACK_ICONS[track] or "Star", 20, if isSel then C.SignalOrange else C.TextMuted, 4)
			icon.Position = UDim2.new(0, 18, 0.5, 0)
			textX = 35
		end
		make("TextLabel", btn, {
			Position = UDim2.fromOffset(textX, 6), Size = UDim2.new(1, -textX, 0, 19), BackgroundTransparency = 1,
			FontFace = F.Bold, TextSize = 15, TextColor3 = if isSel then C.TextPrimary else C.TextSecondary,
			TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(track),
		})
		make("TextLabel", btn, {
			Position = UDim2.fromOffset(textX, 25), Size = UDim2.new(1, -textX, 0, 16), BackgroundTransparency = 1,
			FontFace = F.Body, TextSize = 13, TextColor3 = C.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Left, Text = string.format("Level %d", lv),
		})
		if isSel then
			make("Frame", btn, {
				AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3),
				BackgroundColor3 = C.SignalOrange, Active = false,
			})
		end
		btn.Activated:Connect(function()
			if selectedTrack == track then
				return
			end
			selectedTrack = track
			if Players.LocalPlayer then
				Players.LocalPlayer:SetAttribute("SelectedMasteryTrack", selectedTrack)
			end
			zoomFactor = 1.0
			panOffset = Vector2.zero
			local list = (MasteryConfig.TreeByTrack :: { [MasteryTrack]: { string } })[track]
			if list and #list > 0 then
				selectedNodeId = list[1]
			end
			onRefresh()
		end)
	end

	local resetW = if isTouch then 92 else 116
	make("TextLabel", topBar, {
		Name = "MasteryPointsLbl",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -resetW - 12, 0, 5),
		Size = UDim2.fromOffset(sideW - resetW - 20, 20),
		BackgroundTransparency = 1,
		FontFace = F.Bold,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = if availMp > 0 then C.SignalOrange else C.TextPrimary,
		Text = if availMp == 1 then "1 point" else string.format("%d points", availMp),
	})
	make("TextLabel", topBar, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -resetW - 12, 0, 25),
		Size = UDim2.fromOffset(sideW - resetW - 20, 16),
		BackgroundTransparency = 1,
		FontFace = F.Body,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.TextMuted,
		Text = string.format("Keystones %d / %d", #activeKeystones, MasteryConfig.MaxActivePerks),
	})

	local respecBtn: TextButton = make("TextButton", topBar, {
		Name = "MasteryRespecBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(resetW, 44),
		BackgroundColor3 = C.SurfaceAlt,
		BackgroundTransparency = if inShelter then 0 else 0.6,
		Text = "",
		AutoButtonColor = inShelter,
	})
	local respecInk = if inShelter then C.TextPrimary else C.TextMuted
	local respecIcon = ShdIcons.Create(respecBtn, if inShelter then "Reload" else "Lock", 18, respecInk, 4)
	respecIcon.Position = UDim2.new(0, 18, 0.5, 0)
	make("TextLabel", respecBtn, {
		Position = UDim2.fromOffset(33, 0), Size = UDim2.new(1, -35, 1, 0), BackgroundTransparency = 1,
		FontFace = F.Bold, TextSize = 14, TextColor3 = respecInk, TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true, Text = if inShelter then "Reset points" elseif isTouch then "Shelter only" else "Reset in shelter",
	})
	respecBtn.Activated:Connect(function()
		if inShelter and remotes and remotes.StatAdjustRequest then
			remotes.StatAdjustRequest:FireServer("RespecNodes", nil)
		end
	end)

	-- Tree viewport
	local bodyY = HEADER_H + 8
	local inspWidth = if isTouch then 230 else 270
	local viewport: Frame = make("Frame", root, {
		Name = "WebViewport",
		Position = UDim2.fromOffset(0, bodyY),
		Size = UDim2.new(1, -(inspWidth + 8), 1, -bodyY),
		BackgroundColor3 = C.Obsidian,
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		Active = true,
	})
	ShdUiTheme.AddStroke(viewport, C.Hairline, 1, 0.7)

	ShdIcons.Create(viewport, TRACK_ICONS[selectedTrack] or "Star", 320, C.Obsidian:Lerp(C.TextPrimary, 0.045), 0)

	-- Full-size interactive drag catcher behind nodes so SurfaceGui reliably receives pointer & wheel input
	local dragCatcher: TextButton = make("TextButton", viewport, {
		Name = "PanDragCatcher",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		Selectable = false,
		ZIndex = 0,
	})
	dragCatcher:SetAttribute("ShdSkipHoverFx", true)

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
		local sx = (vp.X * 0.985) / CANVAS_W
		local sy = (vp.Y * 0.97) / CANVAS_H
		-- Below this the names get too small to read, so a phone pans instead of shrinking further
		return math.clamp(math.min(sx, sy), 0.78, 1.45)
	end

	local function getPanBounds(): (number, number)
		local vp = viewport.AbsoluteSize
		local actualScale = getFitScale() * zoomFactor
		local scaledW = CANVAS_W * actualScale
		local scaledH = CANVAS_H * actualScale
		-- Allow comfortable panning at 100% fit zoom too, expanding naturally when zoomed in
		local maxX = math.max(140, (scaledW - vp.X) * 0.5 + 80)
		local maxY = math.max(110, (scaledH - vp.Y) * 0.5 + 80)
		return maxX, maxY
	end

	local rawDragOffset: Vector2 = panOffset

	local function applyZoomAndPan(allowOvershoot: boolean?, animateSnap: boolean?)
		if not root.Parent then
			return
		end
		zoomFactor = math.clamp(zoomFactor, MIN_ZOOM_FACTOR, MAX_ZOOM_FACTOR)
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
					TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Position = targetPos }
				)
				activeSpringTween = tw
				tw:Play()
			else
				canvas.Position = targetPos
			end
		end

	end

	-- Keeps a node in view when the tree is larger than the viewport
	local function focusNode(nodeId: string, animate: boolean)
		local def = perksMap[nodeId]
		if not def then
			return
		end
		local vp = viewport.AbsoluteSize
		local scale = getFitScale() * zoomFactor
		local roomX = math.max(0, (CANVAS_W * scale - vp.X) * 0.5 + 8)
		local roomY = math.max(0, (CANVAS_H * scale - vp.Y) * 0.5 + 8)
		local at = nodePos(def)
		panOffset = Vector2.new(
			math.clamp((CANVAS_W * 0.5 - at.X) * scale, -roomX, roomX),
			math.clamp((CANVAS_H * 0.5 - at.Y) * scale, -roomY, roomY)
		)
		rawDragOffset = panOffset
		local goal = { Position = UDim2.new(0.5, panOffset.X, 0.5, panOffset.Y) }
		if animate then
			if activeSpringTween then
				activeSpringTween:Cancel()
			end
			local tween = TweenService:Create(canvas, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal)
			activeSpringTween = tween
			tween:Play()
		else
			canvas.Position = goal.Position
		end
	end

	-- Zoom buttons sit in the corner the tree leaves empty
	local zoomPx = if isTouch then 44 else 34
	local zoomBar: Frame = make("Frame", viewport, {
		Name = "ZoomBar",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -8),
		-- Touch zooms with two fingers, so phones only need the button that resets the view
		Size = UDim2.fromOffset(zoomPx, if isTouch then zoomPx else zoomPx * 3 + 4),
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 10,
	})
	local function zoomButton(slot: number, kind: string, onPress: () -> ())
		local btn: TextButton = make("TextButton", zoomBar, {
			Name = "Zoom" .. kind,
			Position = UDim2.fromOffset(0, slot * (zoomPx + 2)),
			Size = UDim2.fromOffset(zoomPx, zoomPx),
			BackgroundColor3 = C.SurfaceAlt,
			BackgroundTransparency = 0.15,
			Text = "",
			Active = true,
			ZIndex = 11,
		})
		ShdIcons.Create(btn, kind, 16, C.TextPrimary, 12)
		btn.Activated:Connect(onPress)
	end
	if not isTouch then
		zoomButton(0, "Plus", function()
			zoomFactor += 0.18
			applyZoomAndPan(false, true)
		end)
		zoomButton(1, "Minus", function()
			zoomFactor -= 0.18
			applyZoomAndPan(false, true)
		end)
	end
	zoomButton(if isTouch then 0 else 2, "Fit", function()
		zoomFactor = 1.0
		panOffset = Vector2.zero
		rawDragOffset = Vector2.zero
		applyZoomAndPan(false, true)
	end)

	-- Sync fit scale on initial layout, deferred first frame, & viewport resize
	applyZoomAndPan(false, false)
	task.defer(function()
		applyZoomAndPan(false, false)
		if isNewTrack then
			focusNode(selectedNodeId, false)
		end
	end)
	table.insert(activeConnections, viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		applyZoomAndPan(false, false)
		-- The first focus can run before the pane has its real size, which left the tree off center
		focusNode(selectedNodeId, false)
	end))

	local function isViewportInteractable(): boolean
		if not root.Parent or not viewport.Parent or not hostPane.Visible then
			return false
		end
		local cur: Instance? = viewport
		while cur do
			if cur:IsA("GuiObject") and not cur.Visible then
				return false
			elseif cur:IsA("LayerCollector") and not cur.Enabled then
				return false
			end
			cur = cur.Parent
		end
		return true
	end

	-- Sink camera wheel zoom while Mastery tab is visible so scroll wheel zooms the constellation on 3D SurfaceGui
	ContextActionService:BindActionAtPriority(
		WHEEL_SINK_ACTION,
		function(_actionName: string, _inputState: Enum.UserInputState, input: InputObject)
			if not isViewportInteractable() then
				return Enum.ContextActionResult.Pass
			end
			if input.UserInputType == Enum.UserInputType.MouseWheel and input.Position.Z ~= 0 then
				zoomFactor += input.Position.Z * 0.16
				applyZoomAndPan(false, false)
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end,
		false,
		Enum.ContextActionPriority.High.Value + 500,
		Enum.UserInputType.MouseWheel
	)

	-- Consistent screen-space drag-pan + 2-finger pinch zoom (works identically on 3D SurfaceGui & 2D ScreenGui)
	local draggingPan = false
	local dragIsTouch = false
	local lastPanPos = Vector2.zero
	local dragMovedPx = 0
	local lastCompletedDragPx = 0
	local activeTouches: { [InputObject]: Vector2 } = {}
	local lastPinchDist: number? = nil
	local isSurfaceGui = viewport:FindFirstAncestorOfClass("SurfaceGui") ~= nil
	local panGain = if isSurfaceGui then 1.25 else 1.0

	local function startMouseDrag()
		if not isViewportInteractable() then
			return
		end
		draggingPan = true
		dragIsTouch = false
		dragMovedPx = 0
		lastCompletedDragPx = 0
		if activeSpringTween then
			activeSpringTween:Cancel()
			activeSpringTween = nil
		end
		rawDragOffset = panOffset
		lastPanPos = UserInputService:GetMouseLocation()
	end

	local function beginViewportDrag(input: InputObject)
		if not isViewportInteractable() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			startMouseDrag()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local pt = Vector2.new(input.Position.X, input.Position.Y)
			activeTouches[input] = pt
			local pts: { Vector2 } = {}
			for _, v in activeTouches do
				table.insert(pts, v)
			end
			if #pts >= 2 then
				lastPinchDist = (pts[1] - pts[2]).Magnitude
				draggingPan = false
			else
				lastPinchDist = nil
				draggingPan = true
				dragIsTouch = true
				dragMovedPx = 0
				lastCompletedDragPx = 0
				if activeSpringTween then
					activeSpringTween:Cancel()
					activeSpringTween = nil
				end
				rawDragOffset = panOffset
				lastPanPos = pt
			end
		end
	end

	dragCatcher.MouseButton1Down:Connect(startMouseDrag)
	dragCatcher.InputBegan:Connect(beginViewportDrag)
	viewport.InputBegan:Connect(beginViewportDrag)

	-- Drive mouse click-drag every frame via RenderStepped so 3D SurfaceGui never drops MouseMovement events
	table.insert(activeConnections, RunService.RenderStepped:Connect(function()
		if not draggingPan or dragIsTouch then
			return
		end
		if not isViewportInteractable() or not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			draggingPan = false
			lastCompletedDragPx = dragMovedPx
			applyZoomAndPan(false, true)
			return
		end
		local cur = UserInputService:GetMouseLocation()
		local delta = cur - lastPanPos
		if delta.Magnitude > 0.01 then
			dragMovedPx += delta.Magnitude
			rawDragOffset += delta * panGain
			lastPanPos = cur
			applyZoomAndPan(true, false)
		end
	end))

	-- Fallback wheel handler for direct 2D ScreenGui hover
	viewport.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseWheel and isViewportInteractable() then
			zoomFactor += input.Position.Z * 0.16
			applyZoomAndPan(false, false)
		end
	end)

	table.insert(activeConnections, UserInputService.InputChanged:Connect(function(input: InputObject)
		if not isViewportInteractable() then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch and activeTouches[input] then
			local pt = Vector2.new(input.Position.X, input.Position.Y)
			activeTouches[input] = pt
			local pts: { Vector2 } = {}
			for _, v in activeTouches do
				table.insert(pts, v)
			end
			if #pts >= 2 then
				local dist = (pts[1] - pts[2]).Magnitude
				if lastPinchDist and lastPinchDist > 12 then
					local ratio = dist / lastPinchDist
					zoomFactor *= math.clamp(ratio, 0.85, 1.15)
					applyZoomAndPan(false, false)
				end
				lastPinchDist = dist
				return
			elseif draggingPan and dragIsTouch then
				local delta = pt - lastPanPos
				dragMovedPx += delta.Magnitude
				rawDragOffset += delta
				lastPanPos = pt
				applyZoomAndPan(true, false)
			end
		elseif draggingPan and not dragIsTouch and input.UserInputType == Enum.UserInputType.MouseMovement then
			local cur = UserInputService:GetMouseLocation()
			local delta = cur - lastPanPos
			dragMovedPx += delta.Magnitude
			rawDragOffset += delta * panGain
			lastPanPos = cur
			applyZoomAndPan(true, false)
		end
	end))

	table.insert(activeConnections, UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			activeTouches[input] = nil
			lastPinchDist = nil
			if draggingPan and dragIsTouch then
				draggingPan = false
				lastCompletedDragPx = dragMovedPx
				applyZoomAndPan(false, true)
			end
		elseif draggingPan and not dragIsTouch and input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingPan = false
			lastCompletedDragPx = dragMovedPx
			applyZoomAndPan(false, true)
		end
	end))
	-- Destroying can arrive after the next tree is already wired, so only the live tree may clean up
	root.Destroying:Connect(function()
		if mount and mount.Root == root then
			cleanupConnections()
		end
	end)

	local fx = ShdMasteryTreeFx.new(canvas, viewport, Vector2.new(CANVAS_W, CANVAS_H))

	-- Faint survey marks: depth for the glass, without competing with the lines
	for gx = 1, 6 do
		for gy = 1, 4 do
			local x, y = gx * CANVAS_W / 7, 34 + gy * (CANVAS_H - 40) / 5
			for _, size in { UDim2.fromOffset(7, 1), UDim2.fromOffset(1, 7) } do
				make("Frame", canvas, {
					Name = "GridMark", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = size,
					BackgroundColor3 = C.Hairline, BackgroundTransparency = 0.72, ZIndex = 0, Active = false,
				})
			end
		end
	end

	local branches = (MasteryConfig.TrackBranches :: { [MasteryTrack]: { string } })[selectedTrack]
	if branches then
		for i, x in { 0.17, 0.5, 0.83 } do
			make("TextLabel", canvas, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(CANVAS_W * x, 4),
				Size = UDim2.fromOffset(200, 18),
				BackgroundTransparency = 1,
				FontFace = F.Bold,
				TextSize = 13,
				TextColor3 = C.TextMuted,
				Text = branches[i] or "",
				ZIndex = 2,
				Active = false,
			})
		end
	end

	local trackNodes = (MasteryConfig.TreeByTrack :: { [MasteryTrack]: { string } })[selectedTrack] or {}
	local trackProg = snap.Tracks[selectedTrack]
	local trackLv = if trackProg then trackProg.Level else 1
	if not isInList(trackNodes, selectedNodeId) and #trackNodes > 0 then
		selectedNodeId = trackNodes[1]
	end

	local function canBuy(def: PerkDefinition): boolean
		return not isInList(unlocked, def.Id) and parentReady(def, unlocked) and trackLv >= def.UnlockLevel and availMp >= (def.CostMP or 1)
	end

	-- Links first, so the nodes cover their ends
	local childCount: { [string]: number } = {}
	for _, nodeId in trackNodes do
		local def = perksMap[nodeId]
		if def and def.Parents then
			for _, parentId in def.Parents do
				childCount[parentId] = (childCount[parentId] or 0) + 1
			end
		end
	end
	for _, nodeId in trackNodes do
		local def = perksMap[nodeId]
		if not def or not def.Parents then
			continue
		end
		local to = nodePos(def)
		for _, parentId in def.Parents do
			local parentDef = perksMap[parentId]
			if not parentDef then
				continue
			end
			local from = nodePos(parentDef)
			local busY = to.Y - 41
			local joints: { Vector2 } = {}
			if (childCount[parentId] or 0) > 1 and math.abs(from.X - to.X) > 2 then
				table.insert(joints, Vector2.new(from.X, busY - 9))
			end
			local state = if isInList(unlocked, nodeId) and isInList(unlocked, parentId)
				then "Lit"
				elseif isInList(unlocked, parentId) and canBuy(def) then "Open"
				else "Locked"
			fx:AddLink(parentId, nodeId, ShdMasteryTreeFx.Route(from, to, busY), joints, state :: any)
		end
	end

	local selectNode: (nodeId: string) -> ()
	for _, nodeId in trackNodes do
		local def = perksMap[nodeId]
		if not def then
			continue
		end
		local isOwned = isInList(unlocked, nodeId)
		local isEquipped = isInList(activeKeystones, nodeId)
		local isRoot = not def.Parents or #def.Parents == 0
		local node = fx:AddNode({
			Id = nodeId,
			Pos = nodePos(def),
			Size = if def.IsKeystone then 70 elseif isRoot then 64 elseif def.IsMinor then 50 else 56,
			IsKeystone = def.IsKeystone == true,
			IconKey = if def.IconKey == "" then "Star" else def.IconKey,
			Name = def.DisplayName,
			LabelRight = isRoot,
		})
		-- An owned keystone that is not worn does nothing yet, so it must not look finished
		local state = if isOwned
			then (if def.IsKeystone and not isEquipped then "Dormant" else "Owned")
			elseif canBuy(def) then "Open"
			else "Locked"
		fx:SetNodeState(node, state :: any, isEquipped)

		node.Button.MouseButton1Down:Connect(startMouseDrag)
		node.Button.InputBegan:Connect(beginViewportDrag)
		node.Button.Activated:Connect(function()
			if lastCompletedDragPx < 10 then
				selectNode(nodeId)
			end
		end)
	end

	-- Details of the chosen perk
	local insp: Frame = make("Frame", root, {
		Name = "MasteryInspectorPanel",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, bodyY),
		Size = UDim2.new(0, inspWidth, 1, -bodyY),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.06,
		ClipsDescendants = true,
	})

	local function renderInspector()
		for _, child in insp:GetChildren() do
			child:Destroy()
		end
		local cur = perksMap[selectedNodeId]
		if not cur then
			return
		end
		local isOwned = isInList(unlocked, cur.Id)
		local isEquipped = isInList(activeKeystones, cur.Id)
		local isReady = parentReady(cur, unlocked)
		local lvOk = trackLv >= cur.UnlockLevel
		local mpCost = cur.CostMP or 1
		local canUnlock = canBuy(cur)
		local isWearable = isOwned and cur.IsKeystone == true
		local accent = if isOwned or canUnlock then C.SignalOrange else C.Hairline

		make("Frame", insp, { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = accent })
		local badge: Frame = make("Frame", insp, {
			Position = UDim2.fromOffset(12, 14),
			Size = UDim2.fromOffset(46, 46),
			BackgroundColor3 = if isOwned then C.SignalOrange else C.SurfaceAlt,
		})
		ShdIcons.Create(badge, if cur.IconKey == "" then "Star" else cur.IconKey, 26, if isOwned then C.OrangeInk else C.TextPrimary, 5)
		make("TextLabel", insp, {
			Position = UDim2.fromOffset(68, 12), Size = UDim2.new(1, -76, 0, 18), BackgroundTransparency = 1,
			FontFace = F.Body, TextSize = 14, TextColor3 = C.TextMuted, TextXAlignment = Enum.TextXAlignment.Left,
			Text = (if cur.IsKeystone then "Keystone" else "Perk") .. (if isEquipped then ", equipped" elseif isWearable then ", not equipped" elseif isOwned then ", active" else ""),
		})
		make("TextLabel", insp, {
			Position = UDim2.fromOffset(68, 30), Size = UDim2.new(1, -76, 0, 32), BackgroundTransparency = 1,
			FontFace = F.Display, TextSize = 20, TextColor3 = C.TextPrimary, TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.AtEnd, Text = cur.DisplayName,
		})

		-- Scrolls only when a phone screen is too short for the whole text
		local body: ScrollingFrame = make("ScrollingFrame", insp, {
			Position = UDim2.fromOffset(12, 70), Size = UDim2.new(1, -16, 1, -70 - 64), BackgroundTransparency = 1,
			CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
			ScrollBarImageColor3 = C.Hairline,
		})
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 7)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = body
		make("TextLabel", body, {
			LayoutOrder = 1, Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
			FontFace = F.Body, TextSize = 16, TextWrapped = true, TextColor3 = C.TextSecondary,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = cur.Description,
		})

		if not isOwned then
			make("Frame", body, { LayoutOrder = 2, Size = UDim2.new(1, -10, 0, 1), BackgroundColor3 = C.Hairline, BackgroundTransparency = 0.6 })
			local order = 3
			local function need(isMet: boolean, text: string)
				local row: Frame = make("Frame", body, { LayoutOrder = order, Size = UDim2.new(1, -10, 0, 20), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
				order += 1
				local mark = ShdIcons.Create(row, if isMet then "Check" else "Lock", 15, if isMet then C.SafeEmerald else C.AmberWarning, 5)
				mark.Position = UDim2.fromOffset(8, 10)
				make("TextLabel", row, {
					Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -24, 0, 20), AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1, FontFace = F.Body, TextSize = 15, TextWrapped = true,
					TextColor3 = if isMet then C.TextSecondary else C.TextPrimary, TextXAlignment = Enum.TextXAlignment.Left, Text = text,
				})
			end
			need(lvOk, string.format("%s level %d (you have %d)", cur.Track, cur.UnlockLevel, trackLv))
			if cur.Parents and #cur.Parents > 0 then
				local names: { string } = {}
				for _, parentId in cur.Parents do
					local parentDef = perksMap[parentId]
					table.insert(names, if parentDef then parentDef.DisplayName else parentId)
				end
				need(isReady, table.concat(names, " or ") .. " first")
			end
			need(availMp >= mpCost, if mpCost == 1 then "1 point" else string.format("%d points", mpCost))
		end

		local isCallToAction = canUnlock or (isWearable and inShelter)
		local actBtn: TextButton = make("TextButton", insp, {
			Name = "MasteryUnlockActionBtn",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -12),
			Size = UDim2.new(1, -24, 0, 46),
			BackgroundColor3 = if isCallToAction then C.SignalOrange else C.SurfaceAlt,
			BackgroundTransparency = if isCallToAction then 0 else 0.5,
			TextColor3 = if isCallToAction then C.OrangeInk else C.TextMuted,
			FontFace = F.Bold,
			TextSize = 17,
			AutoButtonColor = isCallToAction,
		})
		if not isOwned then
			actBtn.Text = if canUnlock
				then string.format("UNLOCK FOR %d %s", mpCost, if mpCost == 1 then "POINT" else "POINTS")
				else "LOCKED"
			local sentAt = 0.0
			actBtn.Activated:Connect(function()
				if canUnlock and remotes and remotes.StatAdjustRequest and os.clock() - sentAt > 2 then
					sentAt = os.clock()
					actBtn.Text = "UNLOCKING..."
					remotes.StatAdjustRequest:FireServer("UnlockNode", cur.Id)
					task.delay(2, function()
						if actBtn.Parent then
							actBtn.Text = "TRY AGAIN"
						end
					end)
				end
			end)
		elseif isWearable then
			actBtn.Text = if not inShelter then "CHANGE IN SHELTER" elseif isEquipped then "TAKE OFF" else "EQUIP"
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
			actBtn.Text = "ACTIVE"
		end
	end

	selectNode = function(nodeId: string)
		if nodeId == selectedNodeId then
			return
		end
		selectedNodeId = nodeId
		fx:Select(nodeId, false)
		focusNode(nodeId, true)
		renderInspector()
	end
	fx:Select(selectedNodeId, true)
	renderInspector()

	-- Motion only runs while the page is on screen
	table.insert(activeConnections, RunService.PreRender:Connect(function(dt: number)
		if isViewportInteractable() then
			fx:Step(dt)
		end
	end))
	table.insert(activeConnections, hostPane:GetPropertyChangedSignal("Visible"):Connect(function()
		if hostPane.Visible then
			fx:PlayIntro()
		end
	end))

	local fresh: string? = nil
	local equippedNow: string? = nil
	local before = seenUnlocked
	if before then
		for _, id in unlocked do
			if not before[id] and isInList(trackNodes, id) then
				fresh = id
			end
		end
	end
	for _, id in activeKeystones do
		if not seenEquipped[id] and before and before[id] then
			equippedNow = id
		end
	end
	seenUnlocked = toSet(unlocked)
	seenEquipped = toSet(activeKeystones)
	if fresh then
		lastUnlock = { Id = fresh, At = os.clock() }
	elseif lastUnlock and os.clock() - lastUnlock.At < 0.6 then
		-- A second sync right after the unlock redraws the tree, so pick the sequence up again
		fresh = lastUnlock.Id
	end

	if fresh and perksMap[fresh] then
		local target = fresh
		-- The new page has no size until the next layout pass
		task.delay(0.05, function()
			if root.Parent then
				focusNode(target, true)
			end
		end)
		fx:PlayUnlock(fresh, perksMap[fresh].DisplayName, isInList(activeKeystones, fresh))
	elseif equippedNow and isInList(trackNodes, equippedNow) then
		fx:PlayEquip(equippedNow, perksMap[equippedNow].DisplayName)
	elseif isNewTrack then
		fx:PlayIntro()
	end
end

return ShdMasteryWeb
