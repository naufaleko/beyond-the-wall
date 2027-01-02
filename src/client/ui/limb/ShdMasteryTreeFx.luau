--!strict
-- Look and motion of the mastery tree: hex nodes, circuit links with running current, and the unlock sequence.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local ClientRoot = script.Parent.Parent.Parent
local SoundAssets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundAssets"))
local SwordAudioClient = require(ClientRoot:WaitForChild("survival"):WaitForChild("SwordAudioClient"))
local PerformanceTierClient = require(script.Parent.Parent:WaitForChild("PerformanceTierClient"))
local ShdIcons = require(script.Parent.Parent:WaitForChild("ShdIcons"))
local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

export type NodeState = "Owned" | "Dormant" | "Open" | "Locked"
export type LinkState = "Lit" | "Open" | "Locked"

export type NodeView = {
	Id: string,
	Pos: Vector2,
	Size: number,
	IsKeystone: boolean,
	State: NodeState,
	Equipped: boolean,
	Button: TextButton,
	Scale: UIScale,
	Fills: { Frame },
	Rim: Path2D,
	Inner: Path2D,
	Halo: Path2D,
	HaloBox: Frame,
	HaloBusy: boolean,
	Icon: Frame,
	Label: TextLabel,
}

export type LinkView = {
	ParentId: string,
	ChildId: string,
	State: LinkState,
	Points: { Vector2 },
	Length: number,
	Glow: Path2D,
	Core: Path2D,
	Spark: Path2D,
	Joints: { Frame },
	Phase: number,
	Busy: boolean,
}

type Step = (elapsed: number) -> boolean
type Runner = { StartAt: number, Run: Step }

local Fx = {}
Fx.__index = Fx

type FxData = {
	Canvas: Frame,
	Overlay: Frame,
	LinkLayer: Frame,
	FxLayer: Frame,
	CanvasSize: Vector2,
	Nodes: { [string]: NodeView },
	Links: { LinkView },
	Runners: { Runner },
	Reticle: Frame,
	ReticleScale: UIScale,
	Clock: number,
	Calm: boolean,
}
export type TreeFx = typeof(setmetatable({} :: FxData, Fx))

local HEX: { Vector2 } = {}
for i = 0, 5 do
	local a = math.rad(60 * i - 90)
	table.insert(HEX, Vector2.new(0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
end
local DIAMOND = { Vector2.new(0.5, 0), Vector2.new(1, 0.5), Vector2.new(0.5, 1), Vector2.new(0, 0.5) }

local function frame(parent: Instance, name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Active = false
	f.ZIndex = z
	f.Parent = parent
	return f
end

-- Scripts may not write Path2D.Transparency. The tree sits on solid black glass, so mixing toward it looks the same.
local function ink(path: Path2D, color: Color3, fade: number)
	path.Color3 = color:Lerp(C.Obsidian, math.clamp(fade, 0, 1))
	path.Visible = fade < 0.98
end

local function outline(parent: Instance, shape: { Vector2 }, color: Color3, thickness: number, transparency: number, z: number): Path2D
	local path = Instance.new("Path2D")
	path.Closed = true
	path.Thickness = thickness
	ink(path, color, transparency)
	path.ZIndex = z
	path.Parent = parent
	local points: { Path2DControlPoint } = {}
	for _, v in shape do
		table.insert(points, Path2DControlPoint.new(UDim2.fromScale(v.X, v.Y)))
	end
	path:SetControlPoints(points)
	return path
end

-- A hexagon is exactly three overlapping bars, a diamond is one turned square
local function fillShape(parent: Frame, isDiamond: boolean, color: Color3, z: number): { Frame }
	local out: { Frame } = {}
	for _, turn in if isDiamond then { 45 } else { 0, 60, 120 } do
		local bar = frame(parent, "Fill", z)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = if isDiamond then UDim2.fromScale(0.7071, 0.7071) else UDim2.fromScale(0.866, 0.5)
		bar.Rotation = turn
		bar.BackgroundColor3 = color
		bar.BackgroundTransparency = 0
		table.insert(out, bar)
	end
	return out
end

local function pathLength(points: { Vector2 }): number
	local total = 0
	for i = 2, #points do
		total += (points[i] - points[i - 1]).Magnitude
	end
	return total
end

-- The part of a route between two distances from its start
local function slice(points: { Vector2 }, from: number, to: number): { Vector2 }
	local out: { Vector2 } = {}
	local walked = 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local len = (b - a).Magnitude
		if len > 0 and walked + len >= from and walked <= to then
			if #out == 0 then
				table.insert(out, a:Lerp(b, math.clamp((from - walked) / len, 0, 1)))
			end
			table.insert(out, a:Lerp(b, math.clamp((to - walked) / len, 0, 1)))
		end
		walked += len
	end
	return out
end

local function easeOut(x: number): number
	return 1 - (1 - math.clamp(x, 0, 1)) ^ 3
end

-- Down, across a shared bus line, down again, with cut corners: reads as one tree instead of crossing strings
function Fx.Route(from: Vector2, to: Vector2, busY: number): { Vector2 }
	local dx = to.X - from.X
	if math.abs(dx) < 2 then
		return { from, to }
	end
	local cut = math.min(9, math.abs(dx) / 2, math.abs(to.Y - busY) / 2)
	local side = if dx > 0 then 1 else -1
	return {
		from,
		Vector2.new(from.X, busY - cut),
		Vector2.new(from.X + side * cut, busY),
		Vector2.new(to.X - side * cut, busY),
		Vector2.new(to.X, busY + cut),
		to,
	}
end

function Fx.new(canvas: Frame, overlay: Frame, canvasSize: Vector2): TreeFx
	local linkLayer = frame(canvas, "LinkLayer", 1)
	linkLayer.Size = UDim2.fromScale(1, 1)
	local fxLayer = frame(canvas, "FxLayer", 8)
	fxLayer.Size = UDim2.fromScale(1, 1)

	-- Selection reticle: four brackets that glide to the chosen node
	local reticle = frame(canvas, "SelectReticle", 7)
	reticle.AnchorPoint = Vector2.new(0.5, 0.5)
	reticle.Visible = false
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		for _, size in { UDim2.fromOffset(12, 2), UDim2.fromOffset(2, 12) } do
			local arm = frame(reticle, "Arm", 7)
			arm.AnchorPoint = corner
			arm.Position = UDim2.fromScale(corner.X, corner.Y)
			arm.Size = size
			arm.BackgroundColor3 = C.TextPrimary
			arm.BackgroundTransparency = 0
		end
	end
	local reticleScale = Instance.new("UIScale")
	reticleScale.Parent = reticle

	return setmetatable({
		Canvas = canvas,
		Overlay = overlay,
		LinkLayer = linkLayer,
		FxLayer = fxLayer,
		CanvasSize = canvasSize,
		Nodes = {},
		Links = {},
		Runners = {},
		Reticle = reticle,
		ReticleScale = reticleScale,
		Clock = 0,
		Calm = GuiService.ReducedMotionEnabled or PerformanceTierClient.GetPresetId() == "Lite",
	} :: FxData, Fx)
end

function Fx._toPath(self: TreeFx, path: Path2D, points: { Vector2 })
	if #points < 2 then
		path.Visible = false
		return
	end
	local out: { Path2DControlPoint } = {}
	for _, p in points do
		-- Scale units, so the line follows the canvas at every zoom level
		table.insert(out, Path2DControlPoint.new(UDim2.fromScale(p.X / self.CanvasSize.X, p.Y / self.CanvasSize.Y)))
	end
	path:SetControlPoints(out)
	path.Visible = true
end

function Fx._line(self: TreeFx, name: string, color: Color3, thickness: number, transparency: number, z: number): Path2D
	local path = Instance.new("Path2D")
	path.Name = name
	path.Thickness = thickness
	ink(path, color, transparency)
	path.ZIndex = z
	path.Parent = self.LinkLayer
	return path
end

-- Runs a step function every frame after a delay until it returns true
function Fx.Run(self: TreeFx, delaySec: number, step: Step)
	table.insert(self.Runners, { StartAt = self.Clock + delaySec, Run = step })
end

function Fx.AddLink(self: TreeFx, parentId: string, childId: string, points: { Vector2 }, joints: { Vector2 }, state: LinkState)
	local channel = self:_line("Channel", C.TrackDark, 7, 0.55, 1)
	self:_toPath(channel, points)
	local bed = self:_line("Bed", C.Obsidian, 4, 0, 2)
	self:_toPath(bed, points)

	local link: LinkView = {
		ParentId = parentId,
		ChildId = childId,
		State = state,
		Points = points,
		Length = pathLength(points),
		Glow = self:_line("Glow", C.SignalOrange, 11, 0.8, 3),
		Core = self:_line("Core", C.SignalOrange, 2.5, 0, 4),
		Spark = self:_line("Spark", C.TextPrimary, 3, 0, 5),
		Joints = {},
		Phase = #self.Links * 0.53,
		Busy = false,
	}
	link.Spark.Visible = false
	for _, p in joints do
		local joint = frame(self.LinkLayer, "Joint", 6)
		joint.AnchorPoint = Vector2.new(0.5, 0.5)
		joint.Position = UDim2.fromScale(p.X / self.CanvasSize.X, p.Y / self.CanvasSize.Y)
		joint.Size = UDim2.fromOffset(8, 8)
		joint.Rotation = 45
		joint.BackgroundTransparency = 0
		table.insert(link.Joints, joint)
	end
	table.insert(self.Links, link)
	self:SetLinkState(link, state)
end

function Fx.SetLinkState(self: TreeFx, link: LinkView, state: LinkState)
	link.State = state
	if state == "Lit" then
		ink(link.Core, C.SignalOrange, 0)
	elseif state == "Open" then
		ink(link.Core, C.HairlineBright, 0.1)
	else
		ink(link.Core, C.Hairline, 0.6)
	end
	link.Core.Thickness = if state == "Lit" then 3 elseif state == "Open" then 2 else 1.5
	link.Spark.Color3 = if state == "Lit" then Color3.fromRGB(255, 226, 200) else C.SignalOrange
	self:_toPath(link.Core, link.Points)
	self:_toPath(link.Glow, link.Points)
	link.Glow.Visible = state == "Lit"
	for _, joint in link.Joints do
		joint.BackgroundColor3 = if state == "Lit" then C.SignalOrange elseif state == "Open" then C.HairlineBright else C.TrackDark
	end
end

-- Draws the lit part up to a fraction of the way, for the draw-on effects
function Fx._revealLink(self: TreeFx, link: LinkView, fraction: number)
	local part = slice(link.Points, 0, link.Length * math.clamp(fraction, 0, 1))
	self:_toPath(link.Core, part)
	if link.State == "Lit" then
		self:_toPath(link.Glow, part)
	end
end

function Fx.AddNode(self: TreeFx, info: { Id: string, Pos: Vector2, Size: number, IsKeystone: boolean, IconKey: string, Name: string, LabelRight: boolean }): NodeView
	local btn = Instance.new("TextButton")
	btn.Name = "MasteryNode_" .. info.Id
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.Position = UDim2.fromOffset(info.Pos.X, info.Pos.Y)
	btn.Size = UDim2.fromOffset(info.Size, info.Size)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Selectable = true
	btn.ZIndex = 3
	btn:SetAttribute("ShdSkipHoverFx", true)
	btn.Parent = self.Canvas
	local scale = Instance.new("UIScale")
	scale.Parent = btn

	local shape = if info.IsKeystone then DIAMOND else HEX
	local haloBox = frame(btn, "Halo", 2)
	haloBox.AnchorPoint = Vector2.new(0.5, 0.5)
	haloBox.Position = UDim2.fromScale(0.5, 0.5)
	haloBox.Size = UDim2.fromScale(1.24, 1.24)
	local innerBox = frame(btn, "Inner", 4)
	innerBox.AnchorPoint = Vector2.new(0.5, 0.5)
	innerBox.Position = UDim2.fromScale(0.5, 0.5)
	innerBox.Size = UDim2.fromScale(0.82, 0.82)

	local label = Instance.new("TextLabel")
	label.Name = "NodeName"
	label.BackgroundColor3 = C.Obsidian
	label.BackgroundTransparency = 0
	label.BorderSizePixel = 0
	label.FontFace = F.Bold
	label.TextSize = 15
	label.Text = info.Name
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Active = false
	label.ZIndex = 2
	local width = math.min(ShdUiTheme.MeasureText(info.Name, 15, F.Bold, Vector2.new(400, 40)).X + 12, 138)
	label.Size = UDim2.fromOffset(width, 20)
	if info.LabelRight then
		label.AnchorPoint = Vector2.new(0, 0.5)
		label.Position = UDim2.fromOffset(info.Pos.X + info.Size / 2 + 12, info.Pos.Y)
	else
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.fromOffset(info.Pos.X, info.Pos.Y + info.Size / 2 + 5)
	end
	label.Parent = self.Canvas

	local node: NodeView = {
		Id = info.Id,
		Pos = info.Pos,
		Size = info.Size,
		IsKeystone = info.IsKeystone,
		State = "Locked",
		Equipped = false,
		Button = btn,
		Scale = scale,
		Fills = fillShape(btn, info.IsKeystone, C.Surface, 3),
		Rim = outline(btn, shape, C.Hairline, 2, 0, 4),
		Inner = outline(innerBox, shape, C.Hairline, 1, 0.7, 4),
		Halo = outline(haloBox, shape, C.SignalOrange, 1.5, 1, 2),
		HaloBox = haloBox,
		HaloBusy = false,
		Icon = ShdIcons.Create(btn, info.IconKey, math.floor(info.Size * 0.46), C.TextMuted, 5),
		Label = label,
	}
	self.Nodes[info.Id] = node

	btn.MouseEnter:Connect(function()
		TweenService:Create(scale, ShdUiTheme.Tweens.SnapOut, { Scale = 1.1 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(scale, ShdUiTheme.Tweens.SnapOut, { Scale = 1 }):Play()
	end)
	return node
end

-- Owned is filled, open is a bright outline, locked is dim: the three states differ in shape, not only in colour
function Fx.SetNodeState(_self: TreeFx, node: NodeView, state: NodeState, equipped: boolean)
	node.State = state
	node.Equipped = equipped
	local fill = if state == "Owned" then C.SignalOrange elseif state == "Dormant" then C.OrangeDim elseif state == "Open" then C.SurfaceAlt else C.SmokeGlass
	for _, bar in node.Fills do
		bar.BackgroundColor3 = fill
	end
	local rimInk = if state == "Owned" then C.OrangeGlow elseif state == "Dormant" then C.SignalOrange elseif state == "Open" then C.TextPrimary else C.Hairline
	node.Rim.Thickness = if state == "Locked" then 1.5 else 2.5
	ink(node.Rim, rimInk, if state == "Locked" then 0.55 else 0)
	if state == "Owned" then
		node.Inner.Color3 = C.DivisionAmberDark
		node.Inner.Visible = true
	else
		ink(node.Inner, rimInk, if state == "Locked" then 1 else 0.7)
	end
	ink(node.Halo, if equipped then C.TextPrimary else C.SignalOrange, if equipped then 0.1 elseif state == "Owned" then 0.6 elseif state == "Open" then 0.5 else 1)
	node.Halo.Thickness = if equipped then 2.5 else 1.5
	ShdIcons.SetColor(node.Icon, if state == "Owned" then C.OrangeInk elseif state == "Dormant" then C.SignalOrange elseif state == "Open" then C.TextPrimary else C.Hairline:Lerp(C.SmokeGlass, 0.3))
	node.Label.TextColor3 = if state == "Locked" then C.TextMuted else C.TextPrimary
end

function Fx.Select(self: TreeFx, nodeId: string, instant: boolean)
	local node = self.Nodes[nodeId]
	if not node then
		return
	end
	local size = node.Size + 20
	local goal = { Position = UDim2.fromOffset(node.Pos.X, node.Pos.Y), Size = UDim2.fromOffset(size, size) }
	if instant or not self.Reticle.Visible or self.Calm then
		self.Reticle.Position = goal.Position
		self.Reticle.Size = goal.Size
	else
		TweenService:Create(self.Reticle, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal):Play()
	end
	self.Reticle.Visible = true
	self.ReticleScale.Scale = 1.25
	TweenService:Create(self.ReticleScale, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function playSound(key: string, volume: number, speed: number)
	local id = (SoundAssets.Ids :: { [string]: string })[key]
	if not id then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "MasteryFx_" .. key
	sound.SoundId = id
	sound.Volume = volume
	sound.SoundGroup = SwordAudioClient.GetBus("SG_UI")
	sound.PlaybackSpeed = speed
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(6, function()
		sound:Destroy()
	end)
end

-- The tree powers up from the root, row by row
function Fx.PlayIntro(self: TreeFx)
	if self.Calm then
		return
	end
	local height = self.CanvasSize.Y
	for _, node in self.Nodes do
		local wait = node.Pos.Y / height * 0.5
		node.Scale.Scale = 0
		self:Run(wait, function(t: number): boolean
			local x = math.clamp(t / 0.3, 0, 1)
			-- Small overshoot, then settle
			node.Scale.Scale = x + math.sin(x * math.pi) * 0.22
			return x >= 1
		end)
	end
	for _, link in self.Links do
		link.Busy = true
		link.Glow.Visible = false
		link.Core.Visible = false
		self:Run(link.Points[1].Y / height * 0.5 + 0.1, function(t: number): boolean
			self:_revealLink(link, easeOut(t / 0.3))
			if t >= 0.3 then
				link.Busy = false
				self:SetLinkState(link, link.State)
				return true
			end
			return false
		end)
	end
end

function Fx._shockwave(self: TreeFx, node: NodeView, wait: number, reach: number, color: Color3)
	self:Run(wait, function(_t: number): boolean
		local box = frame(self.FxLayer, "Wave", 8)
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromOffset(node.Pos.X, node.Pos.Y)
		local ring = outline(box, if node.IsKeystone then DIAMOND else HEX, color, 5, 0, 8)
		self:Run(0, function(t: number): boolean
			local x = math.clamp(t / 0.6, 0, 1)
			local size = node.Size * (1 + (reach - 1) * easeOut(x))
			box.Size = UDim2.fromOffset(size, size)
			ink(ring, color, x)
			ring.Thickness = 1 + 4 * (1 - x)
			if x >= 1 then
				box:Destroy()
				return true
			end
			return false
		end)
		return true
	end)
end

function Fx._shards(self: TreeFx, node: NodeView, count: number)
	for i = 1, count do
		local shard = frame(self.FxLayer, "Shard", 9)
		shard.AnchorPoint = Vector2.new(0.5, 0.5)
		local size = math.random(4, 8)
		shard.Size = UDim2.fromOffset(size, size)
		shard.Rotation = 45
		shard.BackgroundColor3 = if i % 3 == 0 then C.TextPrimary else C.SignalOrange
		shard.BackgroundTransparency = 0
		local angle = (i / count) * math.pi * 2 + math.random() * 0.5
		local dir = Vector2.new(math.cos(angle), math.sin(angle))
		local from = node.Pos + dir * node.Size * 0.45
		local to = node.Pos + dir * (node.Size * 0.9 + math.random(20, 70))
		shard.Position = UDim2.fromOffset(from.X, from.Y)
		local tween = TweenService:Create(shard, TweenInfo.new(0.45 + math.random() * 0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(to.X, to.Y),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(2, 2),
		})
		tween.Completed:Once(function()
			shard:Destroy()
		end)
		tween:Play()
	end
end

-- Letters settle one by one, like a terminal decoding a message
function Fx._decode(self: TreeFx, label: TextLabel, text: string, wait: number)
	local glyphs = "ABCDEFGHKLMNPRSTXZ0123456789"
	self:Run(wait, function(t: number): boolean
		local shown = math.floor(t / 0.022)
		if shown >= #text or self.Calm then
			label.Text = text
			return true
		end
		local tail = ""
		for _ = 1, math.min(3, #text - shown) do
			local k = math.random(1, #glyphs)
			tail ..= string.sub(glyphs, k, k)
		end
		label.Text = string.sub(text, 1, shown) .. tail
		return false
	end)
end

function Fx.ShowBanner(self: TreeFx, caption: string, title: string)
	local old = self.Overlay:FindFirstChild("UnlockBanner")
	if old then
		old:Destroy()
	end
	local width = math.clamp(ShdUiTheme.MeasureText(title, 22, F.Display, Vector2.new(600, 40)).X + 96, 240, 380)
	local banner = frame(self.Overlay, "UnlockBanner", 30)
	banner.AnchorPoint = Vector2.new(0.5, 1)
	banner.Position = UDim2.new(0.5, 0, 1, -14)
	banner.Size = UDim2.fromOffset(0, 56)
	banner.BackgroundColor3 = C.Obsidian
	banner.BackgroundTransparency = 0.04
	banner.ClipsDescendants = true
	local block = frame(banner, "Block", 31)
	block.Size = UDim2.fromOffset(56, 56)
	block.BackgroundColor3 = C.SignalOrange
	block.BackgroundTransparency = 0
	ShdIcons.Create(block, "Check", 28, C.OrangeInk, 32)

	local function line(y: number, h: number, size: number, face: Font, color: Color3): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(70, y)
		lbl.Size = UDim2.fromOffset(width - 80, h)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = face
		lbl.TextSize = size
		lbl.TextColor3 = color
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Text = ""
		lbl.ZIndex = 31
		lbl.Parent = banner
		return lbl
	end
	local cap = line(8, 16, 14, F.Body, C.TextSecondary)
	cap.Text = caption
	self:_decode(line(24, 26, 22, F.Display, C.TextPrimary), title, 0.12)

	TweenService:Create(banner, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(width, 56) }):Play()
	self:Run(2.4, function(): boolean
		TweenService:Create(banner, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromOffset(0, 56) }):Play()
		self:Run(0.24, function(): boolean
			banner:Destroy()
			return true
		end)
		return true
	end)
end

-- Current runs in from the parent, the node locks in with a burst, then power moves on to what just opened up
function Fx.PlayUnlock(self: TreeFx, nodeId: string, name: string, equipped: boolean)
	local node = self.Nodes[nodeId]
	if not node then
		return
	end
	local finalState = node.State
	local caption = if node.IsKeystone then "Keystone unlocked" else "Perk unlocked"
	if self.Calm then
		self:ShowBanner(caption, name)
		playSound("FocusPing", 0.4, 1.1)
		return
	end

	local incoming: { LinkView } = {}
	local outgoing: { LinkView } = {}
	for _, link in self.Links do
		if link.ChildId == nodeId and link.State == "Lit" then
			table.insert(incoming, link)
		elseif link.ParentId == nodeId and link.State == "Open" then
			local child = self.Nodes[link.ChildId]
			if child then
				table.insert(outgoing, link)
			end
		end
	end

	self:SetNodeState(node, "Open", false)
	local opened: { [NodeView]: boolean } = {}
	for _, link in outgoing do
		self:SetLinkState(link, "Locked")
		link.Busy = true
		local child = self.Nodes[link.ChildId]
		if child.State == "Open" and not opened[child] then
			opened[child] = true
			self:SetNodeState(child, "Locked", false)
		end
	end

	playSound("FocusScanSwell", 0.3, 1.5)
	local surge = 0.5
	for _, link in incoming do
		link.Busy = true
		link.Glow.Visible = false
		link.Core.Visible = false
		link.Spark.Thickness = 5
		self:Run(0, function(t: number): boolean
			local reach = easeOut(t / surge)
			self:_revealLink(link, reach)
			local head = link.Length * reach
			self:_toPath(link.Spark, slice(link.Points, math.max(0, head - 46), head))
			if t >= surge then
				link.Spark.Visible = false
				link.Spark.Thickness = 3
				link.Busy = false
				self:SetLinkState(link, "Lit")
				return true
			end
			return false
		end)
	end
	-- The halo closes in on the node while the current travels
	node.HaloBusy = true
	self:Run(0, function(t: number): boolean
		local x = math.clamp(t / surge, 0, 1)
		local size = 2.3 - 1.06 * easeOut(x)
		node.HaloBox.Size = UDim2.fromScale(size, size)
		ink(node.Halo, C.TextPrimary, 1 - x)
		return x >= 1
	end)

	self:Run(surge, function(): boolean
		node.HaloBusy = false
		self:SetNodeState(node, finalState, equipped)
		playSound("FocusPing", 0.5, if node.IsKeystone then 0.85 else 1.15)
		playSound(if node.IsKeystone then "MonsterPerfectDodge" else "SteelShift", 0.22, 1.2)

		local flash = fillShape(node.Button, node.IsKeystone, C.TextPrimary, 6)
		for _, bar in flash do
			TweenService:Create(bar, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		end
		self:Run(0.55, function(): boolean
			for _, bar in flash do
				bar:Destroy()
			end
			return true
		end)
		self:Run(0, function(t: number): boolean
			local x = math.clamp(t / 0.5, 0, 1)
			node.Scale.Scale = 1 + 0.42 * (1 - x) ^ 2 * math.cos(x * math.pi * 2.2)
			return x >= 1
		end)
		self:_shockwave(node, 0, if node.IsKeystone then 4.2 else 2.8, C.TextPrimary)
		self:_shockwave(node, 0.1, if node.IsKeystone then 3.2 else 2.1, C.SignalOrange)
		self:_shards(node, if node.IsKeystone then 22 else 13)

		if node.IsKeystone then
			-- A keystone is a build choice, so it lights the whole row
			local beam = frame(self.FxLayer, "Beam", 7)
			beam.AnchorPoint = Vector2.new(0.5, 0.5)
			beam.Position = UDim2.fromOffset(node.Pos.X, node.Pos.Y)
			beam.Size = UDim2.fromOffset(0, 3)
			beam.BackgroundColor3 = C.OrangeGlow
			beam.BackgroundTransparency = 0.1
			TweenService:Create(beam, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(self.CanvasSize.X * 2, 3) }):Play()
			TweenService:Create(beam, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			self:Run(0.75, function(): boolean
				beam:Destroy()
				return true
			end)
		end
		self:ShowBanner(caption, name)

		for _, link in outgoing do
			self:Run(0.18, function(t: number): boolean
				if t == 0 or link.State == "Locked" then
					self:SetLinkState(link, "Open")
				end
				self:_revealLink(link, easeOut(t / 0.45))
				if t >= 0.45 then
					link.Busy = false
					self:SetLinkState(link, "Open")
					local child = self.Nodes[link.ChildId]
					if opened[child] then
						opened[child] = nil
						self:SetNodeState(child, "Open", false)
						self:Run(0, function(u: number): boolean
							local x = math.clamp(u / 0.35, 0, 1)
							child.Scale.Scale = 1 + 0.18 * math.sin(x * math.pi)
							return x >= 1
						end)
					end
					return true
				end
				return false
			end)
		end
		return true
	end)
end

-- Smaller answer for putting a keystone on
function Fx.PlayEquip(self: TreeFx, nodeId: string, name: string)
	local node = self.Nodes[nodeId]
	if not node then
		return
	end
	playSound("SteelShift", 0.3, 1.1)
	if not self.Calm then
		self:_shockwave(node, 0, 2.2, C.TextPrimary)
	end
	self:ShowBanner("Keystone equipped", name)
end

function Fx.Step(self: TreeFx, dt: number)
	self.Clock += math.min(dt, 0.1)
	local now = self.Clock
	local keep: { Runner } = {}
	local current = self.Runners
	self.Runners = {}
	for _, runner in current do
		local elapsed = now - runner.StartAt
		if elapsed < 0 or not runner.Run(elapsed) then
			table.insert(keep, runner)
		end
	end
	-- Steps may queue new ones while they run, so join both lists
	for _, runner in self.Runners do
		table.insert(keep, runner)
	end
	self.Runners = keep

	if self.Calm then
		return
	end
	for _, link in self.Links do
		if link.Busy or link.State == "Locked" then
			continue
		end
		local speed = if link.State == "Lit" then 120 else 150
		local dash = if link.State == "Lit" then 22 else 14
		local cycle = (link.Length + dash) / speed + (if link.State == "Lit" then 2.1 else 1.1)
		local head = ((now + link.Phase) % cycle) * speed
		if head > link.Length + dash then
			link.Spark.Visible = false
		else
			self:_toPath(link.Spark, slice(link.Points, math.max(0, head - dash), math.min(link.Length, head)))
		end
	end
	local breath = 0.5 + 0.5 * math.sin(now * 2.8)
	for _, node in self.Nodes do
		if node.State == "Open" and not node.HaloBusy then
			ink(node.Halo, C.SignalOrange, 0.15 + 0.7 * breath)
			local size = 1.2 + 0.1 * breath
			node.HaloBox.Size = UDim2.fromScale(size, size)
		end
	end
end

return Fx
