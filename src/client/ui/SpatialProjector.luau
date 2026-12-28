--!strict

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))

local SpatialProjector = {}

export type Spring2D = {
	Pos: Vector2,
	Vel: Vector2,
	Initialized: boolean,
	Omega: number,
	Reset: (self: Spring2D, initial: Vector2?) -> (),
	Step: (self: Spring2D, target: Vector2, dt: number) -> Vector2,
}

export type LeaderLine2D = {
	Root: Frame,
	AnchorDot: Frame,
	SegA: Frame,
	SegB: Frame,
	SetVisible: (self: LeaderLine2D, visible: boolean) -> (),
	SetColor: (self: LeaderLine2D, color: Color3, transparency: number?) -> (),
	Update: (self: LeaderLine2D, anchorPx: Vector2, cardAttachPx: Vector2, kneeOffsetX: number?) -> (),
	Destroy: (self: LeaderLine2D) -> (),
}

function SpatialProjector.NewSpring2D(omega: number?): Spring2D
	local w = omega or 22.0
	local spring: Spring2D = {
		Pos = Vector2.zero,
		Vel = Vector2.zero,
		Initialized = false,
		Omega = w,
		Reset = function(self: Spring2D, initial: Vector2?)
			if initial then
				self.Pos = initial
				self.Vel = Vector2.zero
				self.Initialized = true
			else
				self.Initialized = false
				self.Vel = Vector2.zero
			end
		end,
		Step = function(self: Spring2D, target: Vector2, dt: number): Vector2
			if not self.Initialized or dt <= 0 or dt > 0.35 then
				self.Pos = target
				self.Vel = Vector2.zero
				self.Initialized = true
				return target
			end
			-- Analytical critically damped 2D spring so frame drops never overshoot or oscillate
			local expTerm = math.exp(-self.Omega * dt)
			local delta = self.Pos - target
			local temp = (self.Vel + delta * self.Omega) * dt
			self.Pos = target + (delta + temp) * expTerm
			self.Vel = (self.Vel - temp * self.Omega) * expTerm
			return self.Pos
		end,
	}
	return spring
end

-- Projects a 3D world point into IgnoreGuiInset=true viewport coordinates with safe margin & Mobile thumb clearance
function SpatialProjector.ProjectWorldPoint(
	worldPos: Vector3,
	screenOffsetPx: Vector2,
	cardSizePx: Vector2,
	avoidMobileThumbs: boolean?,
	clampBehindCamera: boolean?
): (Vector2, Vector2, boolean, number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return Vector2.zero, Vector2.zero, false, 0
	end

	local vp = cam.ViewportSize
	local insetTop = GuiService:GetGuiInset()
	local raw, onScreen = cam:WorldToViewportPoint(worldPos)

	if raw.Z <= 0.15 and not clampBehindCamera then
		return Vector2.zero, Vector2.zero, false, raw.Z
	end

	local projX = raw.X
	local projY = raw.Y
	if raw.Z <= 0.15 then
		-- Keep essential player vitals clamped on-screen even if ragdolled torso tumbles behind camera lens
		projX = vp.X * 0.54
		projY = vp.Y * 0.60
	end

	local anchorPx = Vector2.new(projX, projY)
	local targetTopLeft = anchorPx + screenOffsetPx
	local minX = 12
	local minY = ShdUiTheme.GetSafeTopInsetY()
	local maxX = vp.X - cardSizePx.X - 12
	local maxY = vp.Y - cardSizePx.Y - 14

	-- Keep spatial HUD clear of BOTH left movement thumbstick and right combat buttons on Touch screens
	if avoidMobileThumbs and UserInputService.TouchEnabled then
		maxX = math.min(maxX, vp.X - cardSizePx.X - 236)
		maxY = math.min(maxY, vp.Y - cardSizePx.Y - 82)
		if targetTopLeft.Y > vp.Y - 230 - cardSizePx.Y then
			minX = math.max(minX, 184)
		end
	end

	if maxX < minX then
		maxX = minX
	end
	if maxY < minY then
		maxY = minY
	end

	local clamped = Vector2.new(
		math.clamp(targetTopLeft.X, minX, maxX),
		math.clamp(targetTopLeft.Y, minY, maxY)
	)

	local anchorVisible = raw.Z > 0.15
		and (onScreen or (raw.X >= -140 and raw.X <= vp.X + 140 and raw.Y >= -140 and raw.Y <= vp.Y + 140))
	return anchorPx, clamped, anchorVisible or (clampBehindCamera == true), raw.Z
end

local function positionLineSegment(seg: Frame, a: Vector2, b: Vector2, thicknessPx: number)
	local dx = b.X - a.X
	local dy = b.Y - a.Y
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1.0 then
		seg.Visible = false
		return
	end
	seg.Visible = true
	local midX = (a.X + b.X) * 0.5
	local midY = (a.Y + b.Y) * 0.5
	seg.Position = UDim2.fromOffset(math.floor(midX + 0.5), math.floor(midY + 0.5))
	seg.Size = UDim2.fromOffset(math.floor(len + 0.5), thicknessPx)
	seg.Rotation = math.deg(math.atan2(dy, dx))
end

function SpatialProjector.NewLeaderLine(parent: Instance, color: Color3?, zIndex: number?): LeaderLine2D
	local col = color or ShdUiTheme.Colors.SignalOrange
	local z = zIndex or 2

	local root = Instance.new("Frame")
	root.Name = "SpatialLeaderLine"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Active = false
	root.ZIndex = z
	root.Parent = parent

	local dot = Instance.new("Frame")
	dot.Name = "AnchorDot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.Rotation = 45
	dot.BackgroundColor3 = col
	dot.BorderSizePixel = 0
	dot.ZIndex = z + 1
	dot.Parent = root

	local dotStroke = Instance.new("UIStroke")
	dotStroke.Color = ShdUiTheme.Colors.Obsidian
	dotStroke.Thickness = 1.2
	dotStroke.Parent = dot

	local segA = Instance.new("Frame")
	segA.Name = "SegA"
	segA.AnchorPoint = Vector2.new(0.5, 0.5)
	segA.BackgroundColor3 = col
	segA.BackgroundTransparency = 0.22
	segA.BorderSizePixel = 0
	segA.ZIndex = z
	segA.Parent = root

	local segB = Instance.new("Frame")
	segB.Name = "SegB"
	segB.AnchorPoint = Vector2.new(0.5, 0.5)
	segB.BackgroundColor3 = col
	segB.BackgroundTransparency = 0.22
	segB.BorderSizePixel = 0
	segB.ZIndex = z
	segB.Parent = root

	local line: LeaderLine2D = {
		Root = root,
		AnchorDot = dot,
		SegA = segA,
		SegB = segB,
		SetVisible = function(self: LeaderLine2D, visible: boolean)
			self.Root.Visible = visible
		end,
		SetColor = function(self: LeaderLine2D, newColor: Color3, transparency: number?)
			local alpha = transparency or 0.22
			self.AnchorDot.BackgroundColor3 = newColor
			self.SegA.BackgroundColor3 = newColor
			self.SegB.BackgroundColor3 = newColor
			self.SegA.BackgroundTransparency = alpha
			self.SegB.BackgroundTransparency = alpha
		end,
		Update = function(self: LeaderLine2D, anchorPx: Vector2, cardAttachPx: Vector2, kneeOffsetX: number?)
			self.AnchorDot.Position = UDim2.fromOffset(math.floor(anchorPx.X + 0.5), math.floor(anchorPx.Y + 0.5))
			local dirSign = if cardAttachPx.X >= anchorPx.X then -1 else 1
			local elbowLen = kneeOffsetX or 18
			local knee = Vector2.new(cardAttachPx.X + dirSign * elbowLen, cardAttachPx.Y)
			positionLineSegment(self.SegA, anchorPx, knee, 1)
			positionLineSegment(self.SegB, knee, cardAttachPx, 1)
		end,
		Destroy = function(self: LeaderLine2D)
			self.Root:Destroy()
		end,
	}

	return line
end

return SpatialProjector
