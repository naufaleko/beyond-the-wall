--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ClientRoot = script.Parent.Parent
local ShdUiTheme = require(ClientRoot:WaitForChild("ui"):WaitForChild("ShdUiTheme"))

local localPlayer = Players.LocalPlayer

export type ShdScopeWidgets = {
	Root: Frame,
	Lens: Frame,
	TopMask: Frame,
	BotMask: Frame,
	LeftMask: Frame,
	RightMask: Frame,
	ZoomLbl: TextLabel,
	RangeLbl: TextLabel,
	TargetTagLbl: TextLabel,
	BreathLbl: TextLabel,
}

export type ShdCurvedHitVitals = {
	Root: Frame,
	Segments: { Frame },
	HpLbl: TextLabel,
	TagLbl: TextLabel,
}

export type ShdReticleWidgets = {
	Gui: ScreenGui,
	CenterRoot: Frame,
	CenterPip: Frame,
	Ticks: { Top: Frame, Bottom: Frame, Left: Frame, Right: Frame },
	HitTicks: { Frame },
	ArcGroup: Frame,
	ArcFill: Frame,
	ArcAmmoLbl: TextLabel,
	ArcStateLbl: TextLabel,
	CurvedHit: ShdCurvedHitVitals,
	Scope: ShdScopeWidgets,
}

local CURVED_ARC_SEG_COUNT = 10

local function buildCenterAimDot(): ShdReticleWidgets
	local gui = Instance.new("ScreenGui")
	gui.Name = "GtaShoulderAimDot"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 16
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	-- Place scope mask at ZIndex 2 so center hit-confirm ticks and crosshair-side gauges remain readable above the lens
	local scopeRoot = Instance.new("Frame")
	scopeRoot.Name = "ShdSniperScopeOverlay"
	scopeRoot.Size = UDim2.fromScale(1, 1)
	scopeRoot.BackgroundTransparency = 1
	scopeRoot.Visible = false
	scopeRoot.ZIndex = 2
	scopeRoot.Parent = gui

	local function makeMask(name: string): Frame
		local m = Instance.new("Frame")
		m.Name = name
		m.BackgroundColor3 = Color3.fromRGB(5, 7, 11)
		m.BackgroundTransparency = 0.0
		m.BorderSizePixel = 0
		m.ZIndex = 2
		m.Parent = scopeRoot
		return m
	end

	local topMask = makeMask("TopMask")
	local botMask = makeMask("BotMask")
	local leftMask = makeMask("LeftMask")
	local rightMask = makeMask("RightMask")

	local scopeLens = Instance.new("Frame")
	scopeLens.Name = "ScopeLensAperture"
	scopeLens.AnchorPoint = Vector2.new(0.5, 0.5)
	scopeLens.Position = UDim2.fromScale(0.5, 0.5)
	scopeLens.Size = UDim2.fromOffset(520, 520)
	scopeLens.BackgroundTransparency = 1
	scopeLens.ZIndex = 3
	scopeLens.Parent = scopeRoot

	local lensCorner = Instance.new("UICorner")
	lensCorner.CornerRadius = UDim.new(1, 0)
	lensCorner.Parent = scopeLens

	-- Fully opaque circular border seals the 4 square corners cleanly without double-alpha overlap seams
	local lensOuterMaskStroke = Instance.new("UIStroke")
	lensOuterMaskStroke.Color = Color3.fromRGB(5, 7, 11)
	lensOuterMaskStroke.Thickness = 210
	lensOuterMaskStroke.Transparency = 0.0
	lensOuterMaskStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	lensOuterMaskStroke.Parent = scopeLens

	local lensInnerRing = Instance.new("Frame")
	lensInnerRing.Name = "ShdOpticRing"
	lensInnerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	lensInnerRing.Position = UDim2.fromScale(0.5, 0.5)
	lensInnerRing.Size = UDim2.new(1, -6, 1, -6)
	lensInnerRing.BackgroundTransparency = 1
	lensInnerRing.ZIndex = 4
	lensInnerRing.Parent = scopeLens

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(1, 0)
	innerCorner.Parent = lensInnerRing

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Color = Color3.fromRGB(255, 112, 12)
	innerStroke.Thickness = 1.6
	innerStroke.Transparency = 0.35
	innerStroke.Parent = lensInnerRing

	local function makeStadia(name: string, pos: UDim2, size: UDim2, anchor: Vector2)
		local s = Instance.new("Frame")
		s.Name = name
		s.AnchorPoint = anchor
		s.Position = pos
		s.Size = size
		s.BackgroundColor3 = Color3.fromRGB(226, 236, 248)
		s.BackgroundTransparency = 0.38
		s.BorderSizePixel = 0
		s.ZIndex = 4
		s.Parent = scopeLens
	end
	makeStadia("StadiaLeft", UDim2.new(0.5, -24, 0.5, 0), UDim2.new(0.42, 0, 0, 1), Vector2.new(1, 0.5))
	makeStadia("StadiaRight", UDim2.new(0.5, 24, 0.5, 0), UDim2.new(0.42, 0, 0, 1), Vector2.new(0, 0.5))
	makeStadia("StadiaTop", UDim2.new(0.5, 0, 0.5, -24), UDim2.new(0, 1, 0.36, 0), Vector2.new(0.5, 1))
	makeStadia("StadiaBottom", UDim2.new(0.5, 0, 0.5, 24), UDim2.new(0, 1, 0.40, 0), Vector2.new(0.5, 0))

	for i = 1, 4 do
		local off = 24 + i * 28
		makeStadia("MilL_" .. tostring(i), UDim2.new(0.5, -off, 0.5, 0), UDim2.fromOffset(1, if i % 2 == 0 then 8 else 5), Vector2.new(0.5, 0.5))
		makeStadia("MilR_" .. tostring(i), UDim2.new(0.5, off, 0.5, 0), UDim2.fromOffset(1, if i % 2 == 0 then 8 else 5), Vector2.new(0.5, 0.5))
		makeStadia("DropB_" .. tostring(i), UDim2.new(0.5, 0, 0.5, off), UDim2.fromOffset(if i % 2 == 0 then 10 else 6, 1), Vector2.new(0.5, 0.5))
	end

	local function makeScopeLabel(name: string, pos: UDim2, size: UDim2, anchor: Vector2, align: Enum.TextXAlignment, col: Color3, textSize: number): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.AnchorPoint = anchor
		lbl.Position = pos
		lbl.Size = size
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.RobotoMono
		lbl.TextSize = textSize
		lbl.TextXAlignment = align
		lbl.TextColor3 = col
		lbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
		lbl.TextStrokeTransparency = 0.16
		lbl.ZIndex = 5
		lbl.Parent = scopeLens
		return lbl
	end

	local scopeZoomLbl = makeScopeLabel(
		"ScopeZoomLbl",
		UDim2.new(0.80, 0, 0.22, 0),
		UDim2.fromOffset(164, 20),
		Vector2.new(1, 0.5),
		Enum.TextXAlignment.Right,
		Color3.fromRGB(255, 112, 12),
		14
	)
	scopeZoomLbl.Text = "6.0X // OPTIC"

	local scopeTargetTagLbl = makeScopeLabel(
		"ScopeTargetTagLbl",
		UDim2.new(0.20, 0, 0.72, 0),
		UDim2.fromOffset(216, 20),
		Vector2.new(0, 0.5),
		Enum.TextXAlignment.Left,
		Color3.fromRGB(248, 68, 82),
		14
	)
	scopeTargetTagLbl.Text = ""

	local scopeRangeLbl = makeScopeLabel(
		"ScopeRangeLbl",
		UDim2.new(0.20, 0, 0.78, 0),
		UDim2.fromOffset(184, 20),
		Vector2.new(0, 0.5),
		Enum.TextXAlignment.Left,
		Color3.fromRGB(236, 244, 252),
		14
	)
	scopeRangeLbl.Text = "RNG // ---m"

	local scopeBreathLbl = makeScopeLabel(
		"ScopeBreathLbl",
		UDim2.new(0.5, 0, 0.88, 0),
		UDim2.fromOffset(240, 20),
		Vector2.new(0.5, 0.5),
		Enum.TextXAlignment.Center,
		Color3.fromRGB(186, 202, 222),
		14
	)
	scopeBreathLbl.Text = "[SHIFT] HOLD BREATH"

	local center = Instance.new("Frame")
	center.Name = "ReticleRoot"
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.5)
	center.Size = UDim2.fromOffset(2, 2)
	center.BackgroundTransparency = 1
	center.ZIndex = 8
	center.Parent = gui

	local pip = Instance.new("Frame")
	pip.Name = "Dot"
	pip.Size = UDim2.fromOffset(3, 3)
	pip.AnchorPoint = Vector2.new(0.5, 0.5)
	pip.Position = UDim2.fromScale(0.5, 0.5)
	pip.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
	pip.BorderSizePixel = 0
	pip.Parent = center

	local function makeTick(name: string, w: number, h: number, anchor: Vector2): Frame
		local t = Instance.new("Frame")
		t.Name = name
		t.AnchorPoint = anchor
		t.Size = UDim2.fromOffset(w, h)
		t.BackgroundColor3 = Color3.fromRGB(246, 249, 252)
		t.BackgroundTransparency = 0.14
		t.BorderSizePixel = 0
		t.Parent = center
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(8, 11, 15)
		st.Thickness = 1
		st.Transparency = 0.45
		st.Parent = t
		return t
	end

	local tickTop = makeTick("TickTop", 2, 8, Vector2.new(0.5, 1))
	local tickBot = makeTick("TickBottom", 2, 8, Vector2.new(0.5, 0))
	local tickLeft = makeTick("TickLeft", 8, 2, Vector2.new(1, 0.5))
	local tickRight = makeTick("TickRight", 8, 2, Vector2.new(0, 0.5))

	-- 4 diagonal X hit-confirm ticks
	local hitTicks: { Frame } = {}
	local diagAngles = { 45, 135, 225, 315 }
	for idx, ang in diagAngles do
		local rad = math.rad(ang)
		local ht = Instance.new("Frame")
		ht.Name = "HitTick_" .. tostring(idx)
		ht.AnchorPoint = Vector2.new(0.5, 0.5)
		ht.Position = UDim2.new(0.5, math.floor(math.cos(rad) * 10 + 0.5), 0.5, math.floor(math.sin(rad) * 10 + 0.5))
		ht.Size = UDim2.fromOffset(7, 2)
		ht.Rotation = ang
		ht.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
		ht.BackgroundTransparency = 1
		ht.BorderSizePixel = 0
		ht.Parent = center
		table.insert(hitTicks, ht)
	end

	-- Reticle-attached vertical magazine & reload gauge (visible on RMB Aim or active reload)
	local arcGroup = Instance.new("Frame")
	arcGroup.Name = "ShdAimAmmoGauge"
	arcGroup.AnchorPoint = Vector2.new(0, 0.5)
	arcGroup.Position = UDim2.new(0.5, 28, 0.5, 0)
	arcGroup.Size = UDim2.fromOffset(66, 36)
	arcGroup.BackgroundTransparency = 1
	arcGroup.Visible = false
	arcGroup.ZIndex = 9
	arcGroup.Parent = gui

	local barTrack = Instance.new("Frame")
	barTrack.Size = UDim2.fromOffset(4, 34)
	barTrack.Position = UDim2.fromOffset(0, 1)
	barTrack.BackgroundColor3 = Color3.fromRGB(10, 14, 20)
	barTrack.BackgroundTransparency = 0.35
	barTrack.BorderSizePixel = 0
	barTrack.Parent = arcGroup

	local barStroke = Instance.new("UIStroke")
	barStroke.Color = Color3.fromRGB(124, 142, 168)
	barStroke.Thickness = 1
	barStroke.Transparency = 0.55
	barStroke.Parent = barTrack

	local barFill = Instance.new("Frame")
	barFill.AnchorPoint = Vector2.new(0, 1)
	barFill.Position = UDim2.new(0, 0, 1, 0)
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
	barFill.BorderSizePixel = 0
	barFill.Parent = barTrack

	local ammoLbl = Instance.new("TextLabel")
	ammoLbl.Position = UDim2.fromOffset(8, 1)
	ammoLbl.Size = UDim2.fromOffset(56, 18)
	ammoLbl.BackgroundTransparency = 1
	ammoLbl.Font = Enum.Font.BuilderSansBold
	ammoLbl.TextSize = 15
	ammoLbl.TextXAlignment = Enum.TextXAlignment.Left
	ammoLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	ammoLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	ammoLbl.TextStrokeTransparency = 0.14
	ammoLbl.Text = "00"
	ammoLbl.Parent = arcGroup

	local stateLbl = Instance.new("TextLabel")
	stateLbl.Position = UDim2.fromOffset(8, 19)
	stateLbl.Size = UDim2.fromOffset(56, 15)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = Enum.Font.BuilderSansBold
	stateLbl.TextSize = 12
	stateLbl.TextXAlignment = Enum.TextXAlignment.Left
	stateLbl.TextColor3 = Color3.fromRGB(255, 112, 12)
	stateLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	stateLbl.TextStrokeTransparency = 0.14
	stateLbl.Text = "RDY"
	stateLbl.Parent = arcGroup

	-- Mirror the right-side ammo gauge on the left of the crosshair so damage feedback stays in peripheral fovea during Clean ADS
	local curvedRoot = Instance.new("Frame")
	curvedRoot.Name = "ShdCurvedHitVitalsArc"
	curvedRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	curvedRoot.Position = UDim2.fromScale(0.5, 0.5)
	curvedRoot.Size = UDim2.fromOffset(2, 2)
	curvedRoot.BackgroundTransparency = 1
	curvedRoot.Visible = false
	curvedRoot.ZIndex = 10
	curvedRoot.Parent = gui

	local curvedSegments: { Frame } = {}
	local arcRadiusPx = 28.0
	local startPhiDeg = 46.0
	local endPhiDeg = -46.0
	for i = 1, CURVED_ARC_SEG_COUNT do
		local t = (i - 0.5) / CURVED_ARC_SEG_COUNT
		local phiDeg = startPhiDeg + (endPhiDeg - startPhiDeg) * t
		local phiRad = math.rad(phiDeg)
		local sx = -arcRadiusPx * math.cos(phiRad)
		local sy = arcRadiusPx * math.sin(phiRad)

		local seg = Instance.new("Frame")
		seg.Name = string.format("ArcSeg_%02d", i)
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.new(0.5, math.floor(sx + 0.5), 0.5, math.floor(sy + 0.5))
		seg.Size = UDim2.fromOffset(3, 5)
		seg.Rotation = -phiDeg
		seg.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
		seg.BorderSizePixel = 0
		seg.ZIndex = 10
		seg.Parent = curvedRoot

		local segStroke = Instance.new("UIStroke")
		segStroke.Color = Color3.fromRGB(6, 9, 14)
		segStroke.Thickness = 1
		segStroke.Transparency = 0.35
		segStroke.Parent = seg

		table.insert(curvedSegments, seg)
	end

	local curvedHpLbl = Instance.new("TextLabel")
	curvedHpLbl.Name = "CurvedHpPct"
	curvedHpLbl.AnchorPoint = Vector2.new(1, 1)
	curvedHpLbl.Position = UDim2.new(0.5, -36, 0.5, 1)
	curvedHpLbl.Size = UDim2.fromOffset(64, 18)
	curvedHpLbl.BackgroundTransparency = 1
	curvedHpLbl.Font = Enum.Font.BuilderSansBold
	curvedHpLbl.TextSize = 14
	curvedHpLbl.TextXAlignment = Enum.TextXAlignment.Right
	curvedHpLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	curvedHpLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	curvedHpLbl.TextStrokeTransparency = 0.14
	curvedHpLbl.Text = "100%"
	curvedHpLbl.ZIndex = 10
	curvedHpLbl.Parent = curvedRoot

	local curvedTagLbl = Instance.new("TextLabel")
	curvedTagLbl.Name = "CurvedHitTag"
	curvedTagLbl.AnchorPoint = Vector2.new(1, 0)
	curvedTagLbl.Position = UDim2.new(0.5, -36, 0.5, 1)
	curvedTagLbl.Size = UDim2.fromOffset(64, 18)
	curvedTagLbl.BackgroundTransparency = 1
	curvedTagLbl.Font = Enum.Font.BuilderSansBold
	curvedTagLbl.TextSize = 14
	curvedTagLbl.TextXAlignment = Enum.TextXAlignment.Right
	curvedTagLbl.TextColor3 = Color3.fromRGB(255, 112, 12)
	curvedTagLbl.TextStrokeColor3 = Color3.fromRGB(4, 6, 10)
	curvedTagLbl.TextStrokeTransparency = 0.14
	curvedTagLbl.Text = "HIT"
	curvedTagLbl.ZIndex = 10
	curvedTagLbl.Parent = curvedRoot

	return {
		Gui = gui,
		CenterRoot = center,
		CenterPip = pip,
		Ticks = { Top = tickTop, Bottom = tickBot, Left = tickLeft, Right = tickRight },
		HitTicks = hitTicks,
		ArcGroup = arcGroup,
		ArcFill = barFill,
		ArcAmmoLbl = ammoLbl,
		ArcStateLbl = stateLbl,
		CurvedHit = {
			Root = curvedRoot,
			Segments = curvedSegments,
			HpLbl = curvedHpLbl,
			TagLbl = curvedTagLbl,
		},
		Scope = {
			Root = scopeRoot,
			Lens = scopeLens,
			TopMask = topMask,
			BotMask = botMask,
			LeftMask = leftMask,
			RightMask = rightMask,
			ZoomLbl = scopeZoomLbl,
			RangeLbl = scopeRangeLbl,
			TargetTagLbl = scopeTargetTagLbl,
			BreathLbl = scopeBreathLbl,
		},
	}
end


return {
	CURVED_ARC_SEG_COUNT = CURVED_ARC_SEG_COUNT,
	buildCenterAimDot = buildCenterAimDot,
}
