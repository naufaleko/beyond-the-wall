--!strict

local GuiService = game:GetService("GuiService")

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

export type HighlightCardContent = {
	StepCounter: string,
	Title: string,
	Purpose: string,
	Action: string,
	ShowBack: boolean,
	NextLabel: string,
	ShowClose: boolean,
}

export type HighlightCallbacks = {
	OnBack: () -> (),
	OnNext: () -> (),
	OnClose: () -> (),
}

export type HighlightOverlay = {
	Host: LayerCollector,
	IsAlive: (self: HighlightOverlay) -> boolean,
	SetContent: (self: HighlightOverlay, content: HighlightCardContent) -> (),
	UpdateTarget: (self: HighlightOverlay, target: GuiObject?, scrollIntoView: boolean, pulseClock: number) -> (),
	Destroy: (self: HighlightOverlay) -> (),
}

local HighlightOverlay = {}

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local ACCENT = C.SignalOrange
local SURFACE = C.Obsidian
local SURFACE_ALT = C.SurfaceAlt
local DIM_COLOR = Color3.fromRGB(7, 8, 10)
local DIM_ALPHA = 0.56
local PAD = 6
local CARD_GAP = 14
local MIN_CARD_W = 216
local MARGIN = 12

-- Check full ancestor visibility so hidden tabs never steal a target match.
function HighlightOverlay.IsObjectVisible(obj: GuiObject, host: LayerCollector): boolean
	if not obj.Visible or obj.AbsoluteSize.X < 4 or obj.AbsoluteSize.Y < 4 then
		return false
	end
	local cur: Instance? = obj.Parent
	while cur and cur ~= host do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		end
		cur = cur.Parent
	end
	return cur == host
end

function HighlightOverlay.FindFirstVisibleTarget(host: LayerCollector, targetNames: { string }): GuiObject?
	if #targetNames == 0 then
		return nil
	end
	local wanted: { [string]: boolean } = {}
	for _, n in targetNames do
		if n ~= "" then
			wanted[n] = true
		end
	end
	for _, desc in host:GetDescendants() do
		if desc:IsA("GuiObject") and wanted[desc.Name] and HighlightOverlay.IsObjectVisible(desc, host) then
			return desc
		end
	end
	return nil
end

-- Scroll ancestor ScrollingFrames along both axes (respecting AutomaticCanvasSize) so clipped targets become visible.
-- Returns (didScroll, needsRetry, syntheticShift) where syntheticShift compensates if AbsolutePosition has not updated yet.
local function scrollTargetIntoView(target: GuiObject, host: LayerCollector): (boolean, boolean, Vector2)
	local didScroll = false
	local needsRetry = false
	local syntheticShift = Vector2.zero
	local scrollPad = 10

	local cur: Instance? = target.Parent
	while cur and cur ~= host do
		if cur:IsA("ScrollingFrame") then
			local sf = cur
			local winW = sf.AbsoluteWindowSize.X
			local winH = sf.AbsoluteWindowSize.Y
			if winW < 4 then
				winW = sf.AbsoluteSize.X
			end
			if winH < 4 then
				winH = sf.AbsoluteSize.Y
			end

			local contentW = sf.AbsoluteCanvasSize.X
			local contentH = sf.AbsoluteCanvasSize.Y
			local layout = sf:FindFirstChildOfClass("UIGridStyleLayout")
			if layout then
				local pad = sf:FindFirstChildOfClass("UIPadding")
				local padX = if pad then (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) else 0
				local padY = if pad then (pad.PaddingTop.Offset + pad.PaddingBottom.Offset) else 0
				contentW = math.max(contentW, layout.AbsoluteContentSize.X + padX)
				contentH = math.max(contentH, layout.AbsoluteContentSize.Y + padY)
			end
			local maxScrollX = math.max(0, contentW - winW)
			local maxScrollY = math.max(0, contentH - winH)

			local dir = sf.ScrollingDirection
			local allowX = dir == Enum.ScrollingDirection.X or dir == Enum.ScrollingDirection.XY
			local allowY = dir == Enum.ScrollingDirection.Y or dir == Enum.ScrollingDirection.XY

			local sfLeft = sf.AbsolutePosition.X
			local sfRight = sfLeft + winW
			local sfTop = sf.AbsolutePosition.Y
			local sfBottom = sfTop + winH

			local tLeft = target.AbsolutePosition.X
			local tRight = tLeft + target.AbsoluteSize.X
			local tTop = target.AbsolutePosition.Y
			local tBottom = tTop + target.AbsoluteSize.Y

			local deltaX = 0
			if allowX then
				if tLeft < sfLeft + scrollPad then
					deltaX = tLeft - (sfLeft + scrollPad)
				elseif tRight > sfRight - scrollPad then
					deltaX = tRight - (sfRight - scrollPad)
				end
				if deltaX ~= 0 and maxScrollX <= 0.5 then
					-- AutomaticCanvasSize has not finished its layout pass yet; retry on next tick.
					needsRetry = true
				end
			end

			local deltaY = 0
			if allowY then
				if tTop < sfTop + scrollPad then
					deltaY = tTop - (sfTop + scrollPad)
				elseif tBottom > sfBottom - scrollPad then
					deltaY = tBottom - (sfBottom - scrollPad)
				end
				if deltaY ~= 0 and maxScrollY <= 0.5 then
					needsRetry = true
				end
			end

			local oldCanvas = sf.CanvasPosition
			local newX = if allowX and maxScrollX > 0.5
				then math.clamp(oldCanvas.X + deltaX, 0, maxScrollX)
				else oldCanvas.X
			local newY = if allowY and maxScrollY > 0.5
				then math.clamp(oldCanvas.Y + deltaY, 0, maxScrollY)
				else oldCanvas.Y

			if math.abs(newX - oldCanvas.X) > 0.5 or math.abs(newY - oldCanvas.Y) > 0.5 then
				local beforePos = target.AbsolutePosition
				sf.CanvasPosition = Vector2.new(newX, newY)
				didScroll = true
				local afterPos = target.AbsolutePosition
				local expectedShift = Vector2.new(oldCanvas.X - newX, oldCanvas.Y - newY)
				local actualShift = afterPos - beforePos
				if (actualShift - expectedShift).Magnitude > 2.0 then
					syntheticShift += expectedShift - actualShift
				end
			end
		end
		cur = cur.Parent
	end

	return didScroll, needsRetry, syntheticShift
end

-- Returns the bottom Y (host-local) of a top header or horizontal tab bar if target lives inside one.
local function findTopBarBottomY(target: GuiObject, host: LayerCollector, hostH: number): number?
	local hostY = host.AbsolutePosition.Y
	local topBottom: number? = nil
	local cur: Instance? = target.Parent
	while cur and cur ~= host do
		if cur:IsA("GuiObject") then
			local isTopHeader = cur.Name == "HeaderBar"
				or cur.Name == "CategoryTabs"
				or cur.Name == "MobileStageTopBar"
				or cur.Name == "TopFilterRibbon"
				or (cur:IsA("ScrollingFrame") and cur.ScrollingDirection == Enum.ScrollingDirection.X)
			if isTopHeader then
				local bottomLocal = (cur.AbsolutePosition.Y - hostY) + cur.AbsoluteSize.Y
				if bottomLocal > 0 and bottomLocal <= hostH * 0.45 then
					topBottom = math.max(topBottom or 0, bottomLocal)
				end
			end
		end
		cur = cur.Parent
	end
	return topBottom
end

-- Tighten layout containers to visible children and clamp to clipping ancestors (ScrollingFrames).
local function computeClampedRect(target: GuiObject, host: LayerCollector, extraOffset: Vector2?): (number, number, number, number)
	local offX = if extraOffset then extraOffset.X else 0
	local offY = if extraOffset then extraOffset.Y else 0
	local minX, minY, maxX, maxY: number
	if target:FindFirstChildOfClass("UIListLayout") or target:FindFirstChildOfClass("UIGridLayout") then
		minX, minY = math.huge, math.huge
		maxX, maxY = -math.huge, -math.huge
		local count = 0
		for _, ch in target:GetChildren() do
			if ch:IsA("GuiObject") and ch.Visible and ch.AbsoluteSize.X > 4 and ch.AbsoluteSize.Y > 4 then
				local p = ch.AbsolutePosition
				local s = ch.AbsoluteSize
				minX = math.min(minX, p.X + offX)
				minY = math.min(minY, p.Y + offY)
				maxX = math.max(maxX, p.X + offX + s.X)
				maxY = math.max(maxY, p.Y + offY + s.Y)
				count += 1
			end
		end
		if count == 0 then
			local p = target.AbsolutePosition
			local s = target.AbsoluteSize
			minX, minY, maxX, maxY = p.X + offX, p.Y + offY, p.X + offX + s.X, p.Y + offY + s.Y
		end
	else
		local p = target.AbsolutePosition
		local s = target.AbsoluteSize
		minX, minY, maxX, maxY = p.X + offX, p.Y + offY, p.X + offX + s.X, p.Y + offY + s.Y
	end

	local cur: Instance? = target.Parent
	while cur and cur ~= host do
		if cur:IsA("GuiObject") and (cur.ClipsDescendants or cur:IsA("ScrollingFrame")) then
			local cp = cur.AbsolutePosition
			local cs = cur.AbsoluteSize
			minX = math.max(minX, cp.X)
			minY = math.max(minY, cp.Y)
			maxX = math.min(maxX, cp.X + cs.X)
			maxY = math.min(maxY, cp.Y + cs.Y)
		end
		cur = cur.Parent
	end

	local hostOrigin = host.AbsolutePosition
	local hostSize = host.AbsoluteSize
	local rx = math.clamp(minX - hostOrigin.X - PAD, 0, hostSize.X)
	local ry = math.clamp(minY - hostOrigin.Y - PAD, 0, hostSize.Y)
	local rMaxX = math.clamp(maxX - hostOrigin.X + PAD, rx, hostSize.X)
	local rMaxY = math.clamp(maxY - hostOrigin.Y + PAD, ry, hostSize.Y)
	return rx, ry, math.max(0, rMaxX - rx), math.max(0, rMaxY - ry)
end

function HighlightOverlay.new(host: LayerCollector, callbacks: HighlightCallbacks): HighlightOverlay
	local root = Instance.new("Frame")
	root.Name = "__ScreenGuideOverlay"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Active = false
	root.ZIndex = 180
	root.Parent = host

	-- Non-active dim panels leave the target clickable and never swallow menu close keys or buttons.
	local function makeDim(name: string): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = DIM_COLOR
		f.BackgroundTransparency = DIM_ALPHA
		f.BorderSizePixel = 0
		f.Active = false
		f.ZIndex = 181
		f.Parent = root
		return f
	end

	local dimTop = makeDim("DimTop")
	local dimBottom = makeDim("DimBottom")
	local dimLeft = makeDim("DimLeft")
	local dimRight = makeDim("DimRight")

	local frameBox = Instance.new("Frame")
	frameBox.Name = "HighlightFrame"
	frameBox.BackgroundTransparency = 1
	frameBox.BorderSizePixel = 0
	frameBox.Active = false
	frameBox.ZIndex = 184
	frameBox.Parent = root
	ShdUiTheme.AddCorner(frameBox, 6)
	local frameStroke = ShdUiTheme.AddStroke(frameBox, ACCENT, 2.0, 0.0)

	local card = Instance.new("Frame")
	card.Name = "GuideCard"
	card.Size = UDim2.fromOffset(340, 260)
	card.BackgroundColor3 = SURFACE
	card.BackgroundTransparency = 0.03
	card.BorderSizePixel = 0
	card.Active = true
	card.ZIndex = 190
	card.Parent = root
	ShdUiTheme.AddCorner(card, 8)
	ShdUiTheme.AddStroke(card, ACCENT, 2.0, 0.12)

	local cardPad = Instance.new("UIPadding")
	cardPad.PaddingTop = UDim.new(0, 14)
	cardPad.PaddingBottom = UDim.new(0, 14)
	cardPad.PaddingLeft = UDim.new(0, 16)
	cardPad.PaddingRight = UDim.new(0, 16)
	cardPad.Parent = card

	local cardLayout = Instance.new("UIListLayout")
	cardLayout.FillDirection = Enum.FillDirection.Vertical
	cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cardLayout.Padding = UDim.new(0, 8)
	cardLayout.Parent = card

	local topRow = Instance.new("Frame")
	topRow.LayoutOrder = 1
	topRow.Size = UDim2.new(1, 0, 0, 44)
	topRow.BackgroundTransparency = 1
	topRow.ZIndex = 191
	topRow.Parent = card

	local stepLbl = Instance.new("TextLabel")
	stepLbl.Size = UDim2.new(1, -96, 1, 0)
	stepLbl.BackgroundTransparency = 1
	stepLbl.FontFace = F.Mono
	stepLbl.TextSize = 14
	stepLbl.TextXAlignment = Enum.TextXAlignment.Left
	stepLbl.TextColor3 = ACCENT
	stepLbl.Text = "1 of 1"
	stepLbl.ZIndex = 192
	stepLbl.Parent = topRow

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "GuideCloseBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(88, 44)
	closeBtn.BackgroundColor3 = SURFACE_ALT
	closeBtn.BorderSizePixel = 0
	closeBtn.FontFace = F.Bold
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = C.TextPrimary
	closeBtn.Text = "Close"
	closeBtn.AutoButtonColor = true
	closeBtn.ZIndex = 193
	closeBtn.Parent = topRow
	ShdUiTheme.AddCorner(closeBtn, 6)
	ShdUiTheme.AddStroke(closeBtn, C.HairlineBright, 1, 0.35)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.LayoutOrder = 2
	titleLbl.Size = UDim2.new(1, 0, 0, 0)
	titleLbl.AutomaticSize = Enum.AutomaticSize.Y
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = F.Heavy
	titleLbl.TextSize = 19
	titleLbl.TextWrapped = true
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = C.TextPrimary
	titleLbl.Text = ""
	titleLbl.ZIndex = 192
	titleLbl.Parent = card

	local purposeHeader = Instance.new("TextLabel")
	purposeHeader.LayoutOrder = 3
	purposeHeader.Size = UDim2.new(1, 0, 0, 18)
	purposeHeader.BackgroundTransparency = 1
	purposeHeader.FontFace = F.Bold
	purposeHeader.TextSize = 14
	purposeHeader.TextXAlignment = Enum.TextXAlignment.Left
	purposeHeader.TextColor3 = C.TextSecondary
	purposeHeader.Text = "What it is for"
	purposeHeader.ZIndex = 192
	purposeHeader.Parent = card

	local purposeLbl = Instance.new("TextLabel")
	purposeLbl.LayoutOrder = 4
	purposeLbl.Size = UDim2.new(1, 0, 0, 0)
	purposeLbl.AutomaticSize = Enum.AutomaticSize.Y
	purposeLbl.BackgroundTransparency = 1
	purposeLbl.FontFace = F.Body
	purposeLbl.TextSize = 15
	purposeLbl.LineHeight = 1.25
	purposeLbl.TextWrapped = true
	purposeLbl.TextXAlignment = Enum.TextXAlignment.Left
	purposeLbl.TextColor3 = C.TextPrimary
	purposeLbl.Text = ""
	purposeLbl.ZIndex = 192
	purposeLbl.Parent = card

	local actionHeader = Instance.new("TextLabel")
	actionHeader.LayoutOrder = 5
	actionHeader.Size = UDim2.new(1, 0, 0, 18)
	actionHeader.BackgroundTransparency = 1
	actionHeader.FontFace = F.Bold
	actionHeader.TextSize = 14
	actionHeader.TextXAlignment = Enum.TextXAlignment.Left
	actionHeader.TextColor3 = ACCENT
	actionHeader.Text = "What to do"
	actionHeader.ZIndex = 192
	actionHeader.Parent = card

	local actionLbl = Instance.new("TextLabel")
	actionLbl.LayoutOrder = 6
	actionLbl.Size = UDim2.new(1, 0, 0, 0)
	actionLbl.AutomaticSize = Enum.AutomaticSize.Y
	actionLbl.BackgroundTransparency = 1
	actionLbl.FontFace = F.Body
	actionLbl.TextSize = 15
	actionLbl.LineHeight = 1.25
	actionLbl.TextWrapped = true
	actionLbl.TextXAlignment = Enum.TextXAlignment.Left
	actionLbl.TextColor3 = C.TextPrimary
	actionLbl.Text = ""
	actionLbl.ZIndex = 192
	actionLbl.Parent = card

	local btnRow = Instance.new("Frame")
	btnRow.LayoutOrder = 7
	btnRow.Size = UDim2.new(1, 0, 0, 48)
	btnRow.BackgroundTransparency = 1
	btnRow.ZIndex = 192
	btnRow.Parent = card

	local backBtn = Instance.new("TextButton")
	backBtn.Name = "GuideBackBtn"
	backBtn.Position = UDim2.fromOffset(0, 4)
	backBtn.Size = UDim2.fromOffset(104, 44)
	backBtn.BackgroundColor3 = SURFACE_ALT
	backBtn.BorderSizePixel = 0
	backBtn.FontFace = F.Bold
	backBtn.TextSize = 15
	backBtn.TextColor3 = C.TextPrimary
	backBtn.Text = "Back"
	backBtn.AutoButtonColor = true
	backBtn.ZIndex = 193
	backBtn.Parent = btnRow
	ShdUiTheme.AddCorner(backBtn, 6)
	ShdUiTheme.AddStroke(backBtn, C.HairlineBright, 1, 0.35)

	local nextBtn = Instance.new("TextButton")
	nextBtn.Name = "GuideNextBtn"
	nextBtn.AnchorPoint = Vector2.new(1, 0)
	nextBtn.Position = UDim2.new(1, 0, 0, 4)
	nextBtn.Size = UDim2.fromOffset(140, 44)
	nextBtn.BackgroundColor3 = ACCENT
	nextBtn.BorderSizePixel = 0
	nextBtn.FontFace = F.Heavy
	nextBtn.TextSize = 15
	nextBtn.TextColor3 = C.OrangeInk
	nextBtn.Text = "Next"
	nextBtn.AutoButtonColor = true
	nextBtn.ZIndex = 193
	nextBtn.Parent = btnRow
	ShdUiTheme.AddCorner(nextBtn, 6)

	local conns: { RBXScriptConnection } = {}
	local function bindButton(btn: TextButton, fn: () -> ())
		local lastAt = 0.0
		local function run()
			local now = os.clock()
			if (now - lastAt) < 0.16 then
				return
			end
			lastAt = now
			fn()
		end
		table.insert(conns, btn.Activated:Connect(run))
		table.insert(conns, btn.MouseButton1Click:Connect(run))
	end

	bindButton(backBtn, callbacks.OnBack)
	bindButton(nextBtn, callbacks.OnNext)
	bindButton(closeBtn, callbacks.OnClose)

	local self = {} :: HighlightOverlay
	self.Host = host

	local pendingScrollTarget: GuiObject? = nil
	local pendingScrollRetries = 0

	function self:IsAlive(): boolean
		return root.Parent == host
	end

	function self:SetContent(content: HighlightCardContent)
		stepLbl.Text = content.StepCounter
		titleLbl.Text = content.Title
		purposeHeader.Visible = content.Purpose ~= ""
		purposeLbl.Visible = content.Purpose ~= ""
		purposeLbl.Text = content.Purpose
		actionHeader.Visible = content.Action ~= ""
		actionLbl.Visible = content.Action ~= ""
		actionLbl.Text = content.Action
		backBtn.Visible = content.ShowBack
		closeBtn.Visible = content.ShowClose
		nextBtn.Visible = content.NextLabel ~= ""
		nextBtn.Text = content.NextLabel
		btnRow.Visible = content.ShowBack or (content.NextLabel ~= "")
	end

	function self:UpdateTarget(target: GuiObject?, scrollIntoView: boolean, pulseClock: number)
		if root.Parent ~= host then
			return
		end
		local hostSize = host.AbsoluteSize
		local hostW = math.max(320, hostSize.X)
		local hostH = math.max(240, hostSize.Y)
		local isShortHost = hostH <= 480

		-- Compact card proportions on short phone viewports so it fits cleanly beneath top tab bars.
		if isShortHost then
			cardPad.PaddingTop = UDim.new(0, 8)
			cardPad.PaddingBottom = UDim.new(0, 8)
			cardPad.PaddingLeft = UDim.new(0, 12)
			cardPad.PaddingRight = UDim.new(0, 12)
			cardLayout.Padding = UDim.new(0, 4)
			titleLbl.TextSize = 16
			purposeHeader.Size = UDim2.new(1, 0, 0, 16)
			actionHeader.Size = UDim2.new(1, 0, 0, 16)
			purposeLbl.TextSize = 14
			purposeLbl.LineHeight = 1.15
			actionLbl.TextSize = 14
			actionLbl.LineHeight = 1.15
		else
			cardPad.PaddingTop = UDim.new(0, 14)
			cardPad.PaddingBottom = UDim.new(0, 14)
			cardPad.PaddingLeft = UDim.new(0, 16)
			cardPad.PaddingRight = UDim.new(0, 16)
			cardLayout.Padding = UDim.new(0, 8)
			titleLbl.TextSize = 19
			purposeHeader.Size = UDim2.new(1, 0, 0, 18)
			actionHeader.Size = UDim2.new(1, 0, 0, 18)
			purposeLbl.TextSize = 15
			purposeLbl.LineHeight = 1.25
			actionLbl.TextSize = 15
			actionLbl.LineHeight = 1.25
		end

		local cardW = if isShortHost
			then math.clamp(math.floor(hostW * 0.44), 300, math.min(380, hostW - MARGIN * 2))
			else math.clamp(math.floor(hostW * 0.34), 288, math.min(376, hostW - MARGIN * 2))
		card.Size = UDim2.new(0, cardW, 0, 0)
		card.AutomaticSize = Enum.AutomaticSize.Y
		-- The title already says what the part is, so short screens spend that line on the target instead
		purposeHeader.Visible = not isShortHost
		backBtn.Size = UDim2.fromOffset(104, 44)
		nextBtn.Size = UDim2.fromOffset(140, 44)
		local fallbackCardH = if btnRow.Visible
			then (if isShortHost then 210 else 248)
			else (if isShortHost then 156 else 188)
		local measuredCardH = if card.AbsoluteSize.Y > 40 then card.AbsoluteSize.Y else fallbackCardH
		local estCardH = math.clamp(measuredCardH, 120, hostH - MARGIN * 2)

		if target and HighlightOverlay.IsObjectVisible(target, host) then
			if scrollIntoView then
				pendingScrollTarget = target
				pendingScrollRetries = 3
			end
			local syntheticShift = Vector2.zero
			if pendingScrollTarget == target and pendingScrollRetries > 0 then
				local _, needsRetry, shift = scrollTargetIntoView(target, host)
				syntheticShift = shift
				if needsRetry then
					pendingScrollRetries -= 1
				else
					pendingScrollRetries = 0
				end
			end

			local rx, ry, rw, rh = computeClampedRect(target, host, syntheticShift)
			if rw >= 8 and rh >= 8 then
				dimTop.Visible = true
				dimBottom.Visible = true
				dimLeft.Visible = true
				dimRight.Visible = true
				frameBox.Visible = true

				dimTop.Position = UDim2.fromOffset(0, 0)
				dimTop.Size = UDim2.fromOffset(hostW, ry)
				dimBottom.Position = UDim2.fromOffset(0, ry + rh)
				dimBottom.Size = UDim2.fromOffset(hostW, math.max(0, hostH - (ry + rh)))
				dimLeft.Position = UDim2.fromOffset(0, ry)
				dimLeft.Size = UDim2.fromOffset(rx, rh)
				dimRight.Position = UDim2.fromOffset(rx + rw, ry)
				dimRight.Size = UDim2.fromOffset(math.max(0, hostW - (rx + rw)), rh)

				frameBox.Position = UDim2.fromOffset(rx, ry)
				frameBox.Size = UDim2.fromOffset(rw, rh)
				if GuiService.ReducedMotionEnabled then
					frameStroke.Thickness = 2.0
				else
					frameStroke.Thickness = 2.0 + math.abs(math.sin(pulseClock * 3.0)) * 0.8
				end

				-- Targets inside a top header or horizontal tab bar keep the card below the entire bar so tabs stay tappable.
				local topBarBottom = findTopBarBottomY(target, host, hostH)
				local cx: number
				local cy: number
				if topBarBottom ~= nil then
					local clearY = math.max(ry + rh, topBarBottom) + 8
					cx = rx + (rw - cardW) * 0.5
					cy = clearY
					cx = math.clamp(math.floor(cx), MARGIN, math.max(MARGIN, hostW - cardW - MARGIN))
					local maxY = math.max(clearY, hostH - estCardH - MARGIN)
					cy = math.clamp(math.floor(cy), clearY, maxY)
					card.AnchorPoint = Vector2.new(0, 0)
					card.Position = UDim2.fromOffset(cx, cy)
					return
				end

				-- Place the card on whichever side of the target has the most room inside the host.
				local spaceRight = hostW - (rx + rw)
				local spaceLeft = rx
				local spaceBottom = hostH - (ry + rh)
				local spaceTop = ry

				local bestHoriz = math.max(spaceRight, spaceLeft)
				local bestVert = math.max(spaceBottom, spaceTop)

				-- Phones rarely have room for the full card, so a narrower one keeps the explained part in view
				local sideRoom = bestHoriz - CARD_GAP - MARGIN
				if sideRoom < cardW and sideRoom >= MIN_CARD_W and bestVert < estCardH + CARD_GAP + MARGIN then
					cardW = math.floor(sideRoom)
					card.Size = UDim2.new(0, cardW, 0, 0)
					backBtn.Size = UDim2.fromOffset(72, 44)
					nextBtn.Size = UDim2.fromOffset(cardW - 24 - 72 - 8, 44)
				end

				if bestHoriz >= cardW + CARD_GAP + MARGIN and bestHoriz >= bestVert then
					if spaceRight >= spaceLeft then
						cx = rx + rw + CARD_GAP
					else
						cx = rx - cardW - CARD_GAP
					end
					cy = ry + (rh - estCardH) * 0.5
				elseif bestVert >= estCardH + CARD_GAP + MARGIN then
					cx = rx + (rw - cardW) * 0.5
					if spaceBottom >= spaceTop then
						cy = ry + rh + CARD_GAP
					else
						cy = ry - estCardH - CARD_GAP
					end
				elseif spaceRight >= spaceLeft and spaceRight >= spaceBottom and spaceRight >= spaceTop then
					cx = rx + rw + CARD_GAP
					cy = ry
				elseif spaceLeft >= spaceBottom and spaceLeft >= spaceTop then
					cx = rx - cardW - CARD_GAP
					cy = ry
				elseif spaceBottom >= spaceTop then
					cx = rx + (rw - cardW) * 0.5
					cy = ry + rh + CARD_GAP
				else
					cx = rx + (rw - cardW) * 0.5
					cy = ry - estCardH - CARD_GAP
				end

				cx = math.clamp(math.floor(cx), MARGIN, math.max(MARGIN, hostW - cardW - MARGIN))
				cy = math.clamp(math.floor(cy), MARGIN, math.max(MARGIN, hostH - estCardH - MARGIN))
				card.AnchorPoint = Vector2.new(0, 0)
				card.Position = UDim2.fromOffset(cx, cy)
				return
			end
		end

		-- Missing or invisible target: explain centered without a broken highlight.
		dimTop.Visible = false
		dimBottom.Visible = false
		dimLeft.Visible = false
		dimRight.Visible = false
		frameBox.Visible = false
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromScale(0.5, 0.5)
	end

	function self:Destroy()
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		if root.Parent then
			root:Destroy()
		end
	end

	return self
end

return HighlightOverlay
