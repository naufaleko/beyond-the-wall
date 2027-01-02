--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local SurvivalUiFolder = script.Parent:WaitForChild("ui")
local DuelGuardPcLayout = require(SurvivalUiFolder:WaitForChild("DuelGuardPcLayout"))
local DuelGuardMobileLayout = require(SurvivalUiFolder:WaitForChild("DuelGuardMobileLayout"))

local guardLayoutSpec = UiPlatform.Select(DuelGuardPcLayout, DuelGuardMobileLayout).Spec

type GuardDirection = DuelConfig.GuardDirection

export type IncomingThreatInfo = {
	Direction: GuardDirection, -- Already mirrored into defender's screen direction
	IsHeavy: boolean,
	StartAt: number, -- Synchronized Workspace:GetServerTimeNow() timestamp
	Duration: number,
	VisualImpactRatio: number?,
	ImpactRatio: number?,
	ParryStartRatio: number,
	ParryEndRatio: number,
	AttackId: number,
}

export type DuelGuardWidgetClient = {
	SetLockedTarget: (self: DuelGuardWidgetClient, target: Model?) -> (),
	SetBladeContext: (self: DuelGuardWidgetClient, holdingBlade: boolean, hasTargetInRange: boolean) -> (),
	SetPlayerGuard: (self: DuelGuardWidgetClient, dir: GuardDirection) -> (),
	SetIncomingThreat: (self: DuelGuardWidgetClient, threat: IncomingThreatInfo?) -> (),
	ClearIncomingById: (self: DuelGuardWidgetClient, attackId: number?) -> (),
	TriggerEnemyExhaustStumble: (self: DuelGuardWidgetClient, durationSec: number) -> (),
	TriggerLocalExhaustStumble: (self: DuelGuardWidgetClient, durationSec: number) -> (),
	PulseExhaustScreen: (self: DuelGuardWidgetClient) -> (),
	IsEnemyShieldBroken: (self: DuelGuardWidgetClient) -> boolean,
	IsInParryWindow: (self: DuelGuardWidgetClient) -> boolean,
	PulseParryAttempt: (self: DuelGuardWidgetClient, matchedDir: boolean) -> (),
	ShowCallout: (self: DuelGuardWidgetClient, text: string, tone: "Parry" | "Block" | "Hit" | "Feint", durationSec: number?) -> (),
	Destroy: (self: DuelGuardWidgetClient) -> (),
}

local DuelGuardWidgetClient = {}

local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local WIDGET_SIZE = 216
local INNER_ARC_RADIUS = 52 -- Player active guard arc
local OUTER_ARC_RADIUS = 68 -- Enemy live stance & incoming attack arc
local ENERGY_ARC_RADIUS = 74 -- Diegetic bottom enemy stamina arc
local NOTCH_RADIUS = 38
local ARROW_RADIUS = 82
-- Dense abutting segments read as one clean arc per direction
local SEGMENTS_PER_ARC = 24
local ENERGY_ARC_SEGMENTS = 24

local COLOR_IDLE = ShdUiTheme.Colors.TextMuted
local COLOR_ACTIVE = ShdUiTheme.Colors.TextPrimary
local COLOR_AMBER = ShdUiTheme.Colors.SignalOrange
local COLOR_ENEMY_STANCE = ShdUiTheme.Colors.OrangeHover
local COLOR_ENERGY_STEEL = ShdUiTheme.Colors.PostureCyan
local COLOR_THREAT = ShdUiTheme.Colors.CriticalRed
local COLOR_THREAT_HEAVY = Color3.fromRGB(255, 86, 48)
local COLOR_PARRY = Color3.fromRGB(255, 244, 204)
local COLOR_BLOCK = ShdUiTheme.Colors.SafeEmerald
local COLOR_BG = ShdUiTheme.Colors.Obsidian

-- Screen-space radial angles (degrees, 0 = right, -90 = top, 180 = left)
local ARC_SPANS: { [GuardDirection]: { StartDeg: number, EndDeg: number, NotchDeg: number, ArrowIcon: string } } = table.freeze({
	Top = { StartDeg = -130, EndDeg = -50, NotchDeg = -90, ArrowIcon = "Down" },
	Left = { StartDeg = 140, EndDeg = 220, NotchDeg = 180, ArrowIcon = "Right" },
	Right = { StartDeg = -40, EndDeg = 40, NotchDeg = 0, ArrowIcon = "Left" },
})

local function buildArcSegments(
	parent: Instance,
	prefix: string,
	radius: number,
	segWidth: number,
	segHeight: number,
	zIndex: number
): { [GuardDirection]: { Frame } }
	local sectors: { [GuardDirection]: { Frame } } = {
		Top = {},
		Left = {},
		Right = {},
	}
	local center = WIDGET_SIZE * 0.5
	for _, dir in DuelConfig.Directions do
		local span = ARC_SPANS[dir]
		local list = sectors[dir]
		for i = 0, SEGMENTS_PER_ARC - 1 do
			local alpha = if SEGMENTS_PER_ARC > 1 then i / (SEGMENTS_PER_ARC - 1) else 0.5
			local deg = span.StartDeg + (span.EndDeg - span.StartDeg) * alpha
			local rad = math.rad(deg)
			local px = center + math.cos(rad) * radius
			local py = center + math.sin(rad) * radius

			local seg = Instance.new("Frame")
			seg.Name = prefix .. "_" .. dir .. "_Seg" .. tostring(i + 1)
			seg.AnchorPoint = Vector2.new(0.5, 0.5)
			seg.Position = UDim2.fromOffset(math.floor(px + 0.5), math.floor(py + 0.5))
			seg.Size = UDim2.fromOffset(segWidth, segHeight)
			seg.Rotation = deg + 90
			seg.BackgroundColor3 = COLOR_IDLE
			seg.BackgroundTransparency = 0.55
			seg.BorderSizePixel = 0
			seg.ZIndex = zIndex
			seg.Parent = parent

			table.insert(list, seg)
		end
	end
	return sectors
end

local function buildRadialArcBillboard(): (
	BillboardGui,
	{ [GuardDirection]: { Frame } },
	{ [GuardDirection]: { Frame } },
	{ [GuardDirection]: TextLabel },
	Frame,
	Frame,
	UIStroke,
	TextLabel,
	Frame,
	TextLabel,
	TextLabel,
	{ Frame },
	TextLabel,
	UIStroke
)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DuelGuardWidget_VariasiB"
	billboard.Size = UDim2.fromOffset(WIDGET_SIZE, WIDGET_SIZE)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 0.25, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = DuelConfig.LockOn.MaxMaintainRangeStuds + 14
	billboard.ResetOnSpawn = false
	billboard.Enabled = false

	local root = Instance.new("Frame")
	root.Name = "ArcRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = billboard

	local guide = Instance.new("Frame")
	guide.Name = "GuideRing"
	guide.AnchorPoint = Vector2.new(0.5, 0.5)
	guide.Position = UDim2.fromScale(0.5, 0.5)
	guide.Size = UDim2.fromOffset(INNER_ARC_RADIUS * 2, INNER_ARC_RADIUS * 2)
	guide.BackgroundTransparency = 1
	guide.Parent = root
	local guideCorner = Instance.new("UICorner")
	guideCorner.CornerRadius = UDim.new(1, 0)
	guideCorner.Parent = guide
	local guideStroke = Instance.new("UIStroke")
	guideStroke.Thickness = 1.4
	guideStroke.Color = COLOR_ACTIVE
	guideStroke.Transparency = 0.92
	guideStroke.Parent = guide

	local contractRing = Instance.new("Frame")
	contractRing.Name = "ParryContractionRing"
	contractRing.AnchorPoint = Vector2.new(0.5, 0.5)
	contractRing.Position = UDim2.fromScale(0.5, 0.5)
	contractRing.Size = UDim2.fromOffset(OUTER_ARC_RADIUS * 2 + 34, OUTER_ARC_RADIUS * 2 + 34)
	contractRing.BackgroundTransparency = 1
	contractRing.Visible = false
	contractRing.ZIndex = 4
	contractRing.Parent = root
	local contractCorner = Instance.new("UICorner")
	contractCorner.CornerRadius = UDim.new(1, 0)
	contractCorner.Parent = contractRing
	local contractStroke = Instance.new("UIStroke")
	contractStroke.Thickness = 2.6
	contractStroke.Color = COLOR_THREAT
	contractStroke.Transparency = 0.06
	contractStroke.Parent = contractRing

	local innerSectors = buildArcSegments(root, "PlayerArc", INNER_ARC_RADIUS, 6, 3, 2)
	local outerSectors = buildArcSegments(root, "EnemyArc", OUTER_ARC_RADIUS, 6, 3, 3)

	local threatArrows: { [GuardDirection]: TextLabel } = {} :: any
	local center = WIDGET_SIZE * 0.5
	for _, dir in DuelConfig.Directions do
		local span = ARC_SPANS[dir]
		local rad = math.rad(span.NotchDeg)
		local ax = center + math.cos(rad) * ARROW_RADIUS
		local ay = center + math.sin(rad) * ARROW_RADIUS

		local arrow = Instance.new("TextLabel")
		arrow.Name = "ThreatArrow_" .. dir
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.Position = UDim2.fromOffset(math.floor(ax + 0.5), math.floor(ay + 0.5))
		arrow.Size = UDim2.fromOffset(26, 26)
		arrow.BackgroundColor3 = COLOR_THREAT
		arrow.BackgroundTransparency = 0.08
		arrow.TextColor3 = Color3.fromRGB(255, 255, 255)
		arrow.FontFace = ShdUiTheme.Fonts.Bold
		arrow.TextSize = 15
		arrow.Text = ""
		arrow.Visible = false
		arrow.ZIndex = 6
		arrow.Parent = root
		local arrowIcon = ShdIcons.Create(arrow, span.ArrowIcon, 18, arrow.TextColor3, 7)
		arrow:GetPropertyChangedSignal("TextColor3"):Connect(function()
			ShdIcons.SetColor(arrowIcon, arrow.TextColor3)
		end)

		local aCorner = Instance.new("UICorner")
		aCorner.CornerRadius = UDim.new(1, 0)
		aCorner.Parent = arrow
		local aStroke = Instance.new("UIStroke")
		aStroke.Thickness = 1.4
		aStroke.Color = COLOR_BG
		aStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		aStroke.Parent = arrow

		threatArrows[dir] = arrow
	end

	local notch = Instance.new("Frame")
	notch.Name = "GuardNotch"
	notch.AnchorPoint = Vector2.new(0.5, 0.5)
	notch.Size = UDim2.fromOffset(10, 10)
	notch.BackgroundColor3 = COLOR_AMBER
	notch.BorderSizePixel = 0
	notch.ZIndex = 5
	notch.Parent = root
	local notchCorner = Instance.new("UICorner")
	notchCorner.CornerRadius = UDim.new(1, 0)
	notchCorner.Parent = notch
	local notchStroke = Instance.new("UIStroke")
	notchStroke.Thickness = 1.6
	notchStroke.Color = COLOR_BG
	notchStroke.Parent = notch

	local centerDot = Instance.new("Frame")
	centerDot.Name = "CenterDot"
	centerDot.AnchorPoint = Vector2.new(0.5, 0.5)
	centerDot.Position = UDim2.fromScale(0.5, 0.5)
	centerDot.Size = UDim2.fromOffset(4, 4)
	centerDot.BackgroundColor3 = COLOR_ACTIVE
	centerDot.BackgroundTransparency = 0.35
	centerDot.BorderSizePixel = 0
	centerDot.Parent = root
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = centerDot

	-- Cracked Shield icon displayed when player's guard is broken (both arms broken or 0% stamina Shield Break)
	local shieldBreakBadge = Instance.new("Frame")
	shieldBreakBadge.Name = "ShieldBreakBadge"
	shieldBreakBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	shieldBreakBadge.Position = UDim2.fromScale(0.5, 0.5)
	shieldBreakBadge.Size = UDim2.fromOffset(72, 62)
	shieldBreakBadge.BackgroundTransparency = 1
	shieldBreakBadge.Visible = false
	shieldBreakBadge.ZIndex = 8
	shieldBreakBadge.Parent = root

	local shieldBody = Instance.new("Frame")
	shieldBody.Name = "ShieldPlate"
	shieldBody.AnchorPoint = Vector2.new(0.5, 0)
	shieldBody.Position = UDim2.new(0.5, 0, 0, 2)
	shieldBody.Size = UDim2.fromOffset(36, 38)
	shieldBody.BackgroundColor3 = Color3.fromRGB(64, 14, 18)
	shieldBody.BorderSizePixel = 0
	shieldBody.ZIndex = 8
	shieldBody.Parent = shieldBreakBadge
	local sbCorner = Instance.new("UICorner")
	sbCorner.CornerRadius = UDim.new(0, 0)
	sbCorner.Parent = shieldBody
	local sbStroke = Instance.new("UIStroke")
	sbStroke.Thickness = 2.4
	sbStroke.Color = COLOR_THREAT
	sbStroke.Parent = shieldBody

	local crack1 = Instance.new("Frame")
	crack1.Name = "CrackUpper"
	crack1.AnchorPoint = Vector2.new(0.5, 0.5)
	crack1.Position = UDim2.fromOffset(17, 11)
	crack1.Size = UDim2.fromOffset(3, 16)
	crack1.Rotation = 22
	crack1.BackgroundColor3 = Color3.fromRGB(255, 224, 220)
	crack1.BorderSizePixel = 0
	crack1.ZIndex = 9
	crack1.Parent = shieldBody

	local crack2 = Instance.new("Frame")
	crack2.Name = "CrackMid"
	crack2.AnchorPoint = Vector2.new(0.5, 0.5)
	crack2.Position = UDim2.fromOffset(19, 20)
	crack2.Size = UDim2.fromOffset(3, 11)
	crack2.Rotation = -40
	crack2.BackgroundColor3 = Color3.fromRGB(255, 224, 220)
	crack2.BorderSizePixel = 0
	crack2.ZIndex = 9
	crack2.Parent = shieldBody

	local crack3 = Instance.new("Frame")
	crack3.Name = "CrackLower"
	crack3.AnchorPoint = Vector2.new(0.5, 0.5)
	crack3.Position = UDim2.fromOffset(18, 29)
	crack3.Size = UDim2.fromOffset(3, 14)
	crack3.Rotation = 26
	crack3.BackgroundColor3 = Color3.fromRGB(255, 224, 220)
	crack3.BorderSizePixel = 0
	crack3.ZIndex = 9
	crack3.Parent = shieldBody

	local shieldLabel = Instance.new("TextLabel")
	shieldLabel.Name = "Label"
	shieldLabel.AnchorPoint = Vector2.new(0.5, 1)
	shieldLabel.Position = UDim2.new(0.5, 0, 1, 0)
	shieldLabel.Size = UDim2.fromOffset(92, 18)
	shieldLabel.BackgroundColor3 = Color3.fromRGB(56, 12, 16)
	shieldLabel.BackgroundTransparency = 0.08
	shieldLabel.FontFace = ShdUiTheme.Fonts.Mono
	shieldLabel.TextSize = 13
	shieldLabel.TextColor3 = Color3.fromRGB(255, 212, 208)
	shieldLabel.Text = "SHIELD BREAK"
	shieldLabel.ZIndex = 9
	shieldLabel.Parent = shieldBreakBadge

	local offHandTag = Instance.new("TextLabel")
	offHandTag.Name = "OffHandTag"
	offHandTag.AnchorPoint = Vector2.new(0.5, 0.5)
	offHandTag.Position = UDim2.new(0.5, 0, 0.5, 18)
	offHandTag.Size = UDim2.fromOffset(92, 18)
	offHandTag.BackgroundColor3 = COLOR_BG
	offHandTag.BackgroundTransparency = 0.08
	offHandTag.FontFace = ShdUiTheme.Fonts.Mono
	offHandTag.TextSize = 13
	offHandTag.TextColor3 = COLOR_AMBER
	offHandTag.Text = "OFF-HAND [L]"
	offHandTag.Visible = false
	offHandTag.ZIndex = 7
	offHandTag.Parent = root
	local ohCorner = Instance.new("UICorner")
	ohCorner.CornerRadius = UDim.new(0, 0)
	ohCorner.Parent = offHandTag
	local ohStroke = Instance.new("UIStroke")
	ohStroke.Thickness = 1.0
	ohStroke.Color = COLOR_AMBER
	ohStroke.Transparency = 0.25
	ohStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ohStroke.Parent = offHandTag

	local parryTag = Instance.new("TextLabel")
	parryTag.Name = "ParryTag"
	parryTag.AnchorPoint = Vector2.new(0.5, 1)
	parryTag.Position = UDim2.new(0.5, 0, 0, 6)
	parryTag.Size = UDim2.fromOffset(108, 22)
	parryTag.BackgroundColor3 = COLOR_PARRY
	parryTag.BackgroundTransparency = 0.06
	parryTag.TextColor3 = COLOR_BG
	parryTag.FontFace = ShdUiTheme.Fonts.Mono
	parryTag.TextSize = 12
	parryTag.Text = "PARRY"
	parryTag.Visible = false
	parryTag.ZIndex = 7
	parryTag.Parent = root
	local tagCorner = Instance.new("UICorner")
	tagCorner.CornerRadius = UDim.new(0, 0)
	tagCorner.Parent = parryTag
	local tagStroke = Instance.new("UIStroke")
	tagStroke.Thickness = 1.0
	tagStroke.Color = COLOR_BG
	tagStroke.Transparency = 0.2
	tagStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tagStroke.Parent = parryTag

	-- Diegetic bottom Enemy Stamina Arc nestled cleanly beneath the Guard Wheel
	local energyArcSegments: { Frame } = {}
	local startDeg = 120
	local endDeg = 60
	for i = 1, ENERGY_ARC_SEGMENTS do
		local frac = (i - 0.5) / ENERGY_ARC_SEGMENTS
		local deg = startDeg + (endDeg - startDeg) * frac
		local rad = math.rad(deg)
		local px = center + math.cos(rad) * ENERGY_ARC_RADIUS
		local py = center + math.sin(rad) * ENERGY_ARC_RADIUS

		local seg = Instance.new("Frame")
		seg.Name = "EnemyEnergySeg_" .. tostring(i)
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.fromOffset(math.floor(px + 0.5), math.floor(py + 0.5))
		seg.Size = UDim2.fromOffset(4, 3)
		seg.Rotation = deg + 90
		seg.BackgroundColor3 = COLOR_ENERGY_STEEL
		seg.BackgroundTransparency = 0.46
		seg.BorderSizePixel = 0
		seg.ZIndex = 5
		seg.Parent = root
		table.insert(energyArcSegments, seg)
	end

	-- Compact status pill below wheel: hidden when enemy stamina > 30%, red LOW STAMINA <= 30%, gold SHIELD BREAK at 0%
	local energyBadge = Instance.new("TextLabel")
	energyBadge.Name = "EnemyEnergyBadge"
	energyBadge.AnchorPoint = Vector2.new(0.5, 1)
	energyBadge.Position = UDim2.new(0.5, 0, 1, -2)
	energyBadge.Size = UDim2.fromOffset(158, 22)
	energyBadge.BackgroundColor3 = Color3.fromRGB(56, 16, 20)
	energyBadge.BackgroundTransparency = 0.05
	energyBadge.FontFace = ShdUiTheme.Fonts.Mono
	energyBadge.TextSize = 13
	energyBadge.TextColor3 = Color3.fromRGB(255, 214, 210)
	energyBadge.Text = "LOW STAMINA"
	energyBadge.Visible = false
	energyBadge.ZIndex = 9
	energyBadge.Parent = root
	local ebCorner = Instance.new("UICorner")
	ebCorner.CornerRadius = UDim.new(0, 0)
	ebCorner.Parent = energyBadge
	local ebStroke = Instance.new("UIStroke")
	ebStroke.Thickness = 1.1
	ebStroke.Color = COLOR_THREAT
	ebStroke.Transparency = 0.25
	ebStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ebStroke.Parent = energyBadge

	return billboard, innerSectors, outerSectors, threatArrows, notch, contractRing, contractStroke, parryTag, shieldBreakBadge, shieldLabel, offHandTag, energyArcSegments, energyBadge, ebStroke
end

local function buildDuelHudScreenGui(): (
	ScreenGui,
	Frame,
	UIStroke,
	Frame,
	TextLabel,
	TextLabel,
	Frame,
	TextLabel,
	Frame,
	Frame,
	TextLabel,
	Frame,
	UIStroke
)
	local gui = Instance.new("ScreenGui")
	gui.Name = "DuelStatusHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 18

	-- Compact bottom-center duel stamina & stance bar (safely above Backpack hotbar)
	local stamCard = Instance.new("Frame")
	stamCard.Name = "DuelStaminaCard"
	stamCard.AnchorPoint = Vector2.new(0.5, 1)
	stamCard.Position = UDim2.new(0.5, 0, 1, -112)
	stamCard.Size = UDim2.fromOffset(392, 48)
	stamCard.BackgroundColor3 = COLOR_BG
	stamCard.BackgroundTransparency = 0.14
	stamCard.BorderSizePixel = 0
	stamCard.Visible = false
	stamCard.Parent = gui
	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 0)
	cardCorner.Parent = stamCard
	local cardStroke = Instance.new("UIStroke")
	cardStroke.Thickness = 1.2
	cardStroke.Color = Color3.fromRGB(64, 70, 78)
	cardStroke.Transparency = 0.45
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Parent = stamCard

	local stamLabel = Instance.new("TextLabel")
	stamLabel.Name = "StaminaLabel"
	stamLabel.Position = UDim2.fromOffset(12, 4)
	stamLabel.Size = UDim2.fromOffset(204, 20)
	stamLabel.BackgroundTransparency = 1
	stamLabel.FontFace = ShdUiTheme.Fonts.Body
	stamLabel.TextSize = 14
	stamLabel.TextXAlignment = Enum.TextXAlignment.Left
	stamLabel.TextColor3 = COLOR_ACTIVE
	stamLabel.Text = "Stamina 100 / 100"
	stamLabel.Parent = stamCard

	local guardText = Instance.new("TextLabel")
	guardText.Name = "GuardText"
	guardText.Position = UDim2.new(1, -180, 0, 4)
	guardText.Size = UDim2.fromOffset(168, 20)
	guardText.BackgroundTransparency = 1
	guardText.FontFace = ShdUiTheme.Fonts.Bold
	guardText.TextSize = 14
	guardText.TextXAlignment = Enum.TextXAlignment.Right
	guardText.TextColor3 = COLOR_AMBER
	guardText.Text = "YOU: TOP | FOE: TOP"
	guardText.Parent = stamCard

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(12, 30)
	track.Size = UDim2.new(1, -24, 0, 8)
	track.BackgroundColor3 = Color3.fromRGB(50, 51, 53)
	track.BorderSizePixel = 0
	track.Parent = stamCard
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 0)
	trackCorner.Parent = track

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = COLOR_BLOCK
	fill.BorderSizePixel = 0
	fill.Parent = track
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 0)
	fillCorner.Parent = fill

	-- Top-center combat callout strip (Option 2 Diegetic Scrim: gradient scrim + hairline ticks + diamond pips)
	local calloutWrap = Instance.new("Frame")
	calloutWrap.Name = "DuelCallout"
	calloutWrap.AnchorPoint = Vector2.new(0.5, 0)
	calloutWrap.Position = UDim2.new(0.5, 0, 0, 74)
	calloutWrap.Size = UDim2.fromOffset(0, 30)
	calloutWrap.AutomaticSize = Enum.AutomaticSize.X
	calloutWrap.BackgroundColor3 = COLOR_BG
	calloutWrap.BackgroundTransparency = 0
	calloutWrap.BorderSizePixel = 0
	calloutWrap.Visible = false
	calloutWrap.Parent = gui
	if UiPlatform.IsMobileLayout() then
		-- Above the guard pads
		gui.IgnoreGuiInset = true
		MobileHudLayout.PlaceInBannerLane(calloutWrap, 0)
	end

	local scrimGrad = Instance.new("UIGradient")
	scrimGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.18, 0.20),
		NumberSequenceKeypoint.new(0.82, 0.20),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	scrimGrad.Parent = calloutWrap

	local topHairline = Instance.new("Frame")
	topHairline.Size = UDim2.new(1, 0, 0, 1)
	topHairline.Position = UDim2.fromOffset(0, 0)
	topHairline.BackgroundColor3 = COLOR_ACTIVE
	topHairline.BackgroundTransparency = 0.84
	topHairline.BorderSizePixel = 0
	topHairline.Parent = calloutWrap
	scrimGrad:Clone().Parent = topHairline

	local botHairline = Instance.new("Frame")
	botHairline.AnchorPoint = Vector2.new(0, 1)
	botHairline.Size = UDim2.new(1, 0, 0, 1)
	botHairline.Position = UDim2.fromScale(0, 1)
	botHairline.BackgroundColor3 = COLOR_ACTIVE
	botHairline.BackgroundTransparency = 0.84
	botHairline.BorderSizePixel = 0
	botHairline.Parent = calloutWrap
	scrimGrad:Clone().Parent = botHairline

	local callRow = Instance.new("Frame")
	callRow.Name = "Row"
	callRow.Size = UDim2.fromOffset(0, 30)
	callRow.AutomaticSize = Enum.AutomaticSize.X
	callRow.BackgroundTransparency = 1
	callRow.Parent = calloutWrap

	local callPad = Instance.new("UIPadding")
	callPad.PaddingLeft = UDim.new(0, 26)
	callPad.PaddingRight = UDim.new(0, 26)
	callPad.Parent = callRow

	local callLayout = Instance.new("UIListLayout")
	callLayout.FillDirection = Enum.FillDirection.Horizontal
	callLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	callLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	callLayout.Padding = UDim.new(0, 10)
	callLayout.SortOrder = Enum.SortOrder.LayoutOrder
	callLayout.Parent = callRow

	local callDiaLeft = Instance.new("Frame")
	callDiaLeft.Name = "DiamondLeft"
	callDiaLeft.LayoutOrder = 1
	callDiaLeft.Size = UDim2.fromOffset(6, 6)
	callDiaLeft.Rotation = 45
	callDiaLeft.BackgroundColor3 = COLOR_AMBER
	callDiaLeft.BorderSizePixel = 0
	callDiaLeft.Parent = callRow

	local callout = Instance.new("TextLabel")
	callout.Name = "Text"
	callout.LayoutOrder = 2
	callout.Size = UDim2.fromOffset(0, 26)
	callout.AutomaticSize = Enum.AutomaticSize.X
	callout.BackgroundTransparency = 1
	callout.BorderSizePixel = 0
	callout.FontFace = ShdUiTheme.Fonts.Mono
	callout.TextSize = 14
	callout.TextColor3 = COLOR_ACTIVE
	callout.Text = ""
	ShdUiTheme.StyleHoloText(callout, 0.58)
	callout.Parent = callRow

	local callDiaRight = Instance.new("Frame")
	callDiaRight.Name = "DiamondRight"
	callDiaRight.LayoutOrder = 3
	callDiaRight.Size = UDim2.fromOffset(6, 6)
	callDiaRight.Rotation = 45
	callDiaRight.BackgroundColor3 = COLOR_AMBER
	callDiaRight.BorderSizePixel = 0
	callDiaRight.Parent = callRow

	-- Desktop contextual keybind hint pill in sharp FUI style (hidden on Touch-only devices)
	local hintPill = Instance.new("TextLabel")
	hintPill.Name = "DuelControlHint"
	hintPill.AnchorPoint = Vector2.new(0.5, 1)
	hintPill.Position = UDim2.new(0.5, 0, 1, -56)
	hintPill.Size = UDim2.fromOffset(454, 26)
	hintPill.BackgroundColor3 = COLOR_BG
	hintPill.BackgroundTransparency = 0.14
	hintPill.BorderSizePixel = 0
	hintPill.FontFace = ShdUiTheme.Fonts.Mono
	hintPill.TextSize = 13
	hintPill.TextColor3 = COLOR_ACTIVE
	hintPill.Text = "[LeftAlt / MMB] DUEL LOCK-ON"
	hintPill.Visible = false
	hintPill.Parent = gui
	local hintCorner = Instance.new("UICorner")
	hintCorner.CornerRadius = UDim.new(0, 0)
	hintCorner.Parent = hintPill
	local hintStroke = Instance.new("UIStroke")
	hintStroke.Thickness = 1.0
	hintStroke.Color = Color3.fromRGB(54, 65, 82)
	hintStroke.Transparency = 0.35
	hintStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	hintStroke.Parent = hintPill

	-- Brief golden screen-edge flash when enemy enters Shield Break
	local edgeFlash = Instance.new("Frame")
	edgeFlash.Name = "CounterEdgeFlash"
	edgeFlash.Size = UDim2.fromScale(1, 1)
	edgeFlash.BackgroundTransparency = 1
	edgeFlash.BorderSizePixel = 0
	edgeFlash.Visible = false
	edgeFlash.ZIndex = 2
	edgeFlash.Parent = gui
	local edgeStroke = Instance.new("UIStroke")
	edgeStroke.Thickness = 10
	edgeStroke.Color = COLOR_PARRY
	edgeStroke.Transparency = 0.32
	edgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edgeStroke.Parent = edgeFlash

	return gui, stamCard, cardStroke, fill, stamLabel, guardText, calloutWrap, callout, callDiaLeft, callDiaRight, hintPill, edgeFlash, edgeStroke
end

local function buildLowEnergyVignetteGui(): (ScreenGui, { Frame })
	local vigGui = Instance.new("ScreenGui")
	vigGui.Name = "DuelLowEnergyVignette"
	vigGui.ResetOnSpawn = false
	vigGui.IgnoreGuiInset = true
	vigGui.ScreenInsets = Enum.ScreenInsets.None
	-- Keep behind SurvivalStatusHUD (4) and DuelStatusHud (18) so HUD text stays crisp while sitting above blood vignette (2)
	vigGui.DisplayOrder = 3
	vigGui.Enabled = false

	local edgeSeq = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.0),
		NumberSequenceKeypoint.new(0.45, 0.56),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})

	local edges: { Frame } = {}
	local specs = {
		{ Name = "TopEdge", Anchor = Vector2.new(0, 0), Pos = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.24), Rot = 90 },
		{ Name = "BottomEdge", Anchor = Vector2.new(0, 1), Pos = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.24), Rot = -90 },
		{ Name = "LeftEdge", Anchor = Vector2.new(0, 0), Pos = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.20, 1), Rot = 0 },
		{ Name = "RightEdge", Anchor = Vector2.new(1, 0), Pos = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.20, 1), Rot = 180 },
	}
	for _, spec in specs do
		local frame = Instance.new("Frame")
		frame.Name = spec.Name
		frame.AnchorPoint = spec.Anchor
		frame.Position = spec.Pos
		frame.Size = spec.Size
		frame.BackgroundColor3 = Color3.fromRGB(18, 19, 21)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Active = false
		frame.ZIndex = 1
		frame.Parent = vigGui

		local grad = Instance.new("UIGradient")
		grad.Rotation = spec.Rot
		grad.Transparency = edgeSeq
		grad.Parent = frame
		table.insert(edges, frame)
	end

	return vigGui, edges
end

function DuelGuardWidgetClient.new(): DuelGuardWidgetClient
	local billboard, innerSectors, outerSectors, threatArrows, notch, contractRing, contractStroke, parryTag, shieldBreakBadge, shieldLabel, offHandTag, energyArcSegments, energyBadge, ebStroke =
		buildRadialArcBillboard()
	local hudGui, stamCard, cardStroke, stamFill, stamLabel, guardText, calloutWrap, calloutLabel, callDiaLeft, callDiaRight, hintPill, edgeFlash, edgeStroke =
		buildDuelHudScreenGui()
	local vignetteGui, vignetteEdges = buildLowEnergyVignetteGui()

	-- Local post-processing for progressive Low Stamina & Black & White + Blur exhaustion feedback
	local exhaustColorCorrection = Instance.new("ColorCorrectionEffect")
	exhaustColorCorrection.Name = "DuelExhaustColorCorrection"
	exhaustColorCorrection.Saturation = 0
	exhaustColorCorrection.Contrast = 0
	exhaustColorCorrection.Brightness = 0
	exhaustColorCorrection.Enabled = false
	exhaustColorCorrection.Parent = Lighting

	local exhaustBlur = Instance.new("BlurEffect")
	exhaustBlur.Name = "DuelExhaustBlur"
	exhaustBlur.Size = 0
	exhaustBlur.Enabled = false
	exhaustBlur.Parent = Lighting

	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		billboard.Parent = playerGui
		hudGui.Parent = playerGui
		vignetteGui.Parent = playerGui
	end

	local lockedTarget: Model? = nil
	local holdingBladeFlag = false
	local hasNearbyTargetFlag = false
	local playerGuard: GuardDirection = "Top"
	local incoming: IncomingThreatInfo? = nil
	local exhaustFlashStartAt = -10.0
	local exhaustFallbackUntilServer = 0.0
	local enemyShieldBrokenFlag = false
	local localExhaustTriggeredAt = -10.0
	local localExhaustFallbackUntilServer = 0.0
	local localExhaustScreenAlpha = 0.0
	local localLowScreenAlpha = 0.0
	local wasLocalLowStamina = false
	local wasLocalExhausted = false
	local exhaustBlurPulseUntil = 0.0
	local inParryNow = false
	local parryAttemptPulseUntil = 0.0
	local parryAttemptMatched = true
	local calloutHideAt = 0.0
	local destroyed = false

	local function updateNotchPosition()
		local span = ARC_SPANS[playerGuard]
		local rad = math.rad(span.NotchDeg)
		local center = WIDGET_SIZE * 0.5
		local nx = center + math.cos(rad) * NOTCH_RADIUS
		local ny = center + math.sin(rad) * NOTCH_RADIUS
		notch.Position = UDim2.fromOffset(math.floor(nx + 0.5), math.floor(ny + 0.5))
	end

	local function targetHasBlade(target: Model?): boolean
		if not target or not target.Parent then
			return false
		end
		for _, child in target:GetChildren() do
			if MeleeConfig.IsMeleeBlade(child) then
				return true
			end
		end
		return false
	end

	local function readEnemyMirroredGuard(enemyHasBlade: boolean): GuardDirection?
		local target = lockedTarget
		if not target or not target.Parent or not enemyHasBlade then
			return nil
		end
		if target:GetAttribute("ActiveRagdollMode") == "Stumble" or target:GetAttribute(ATTR.GuardBroken) == true then
			return nil
		end
		local nowServer = Workspace:GetServerTimeNow()
		local eExh = target:GetAttribute(ATTR.DuelExhaustUntil)
		if typeof(eExh) == "number" and eExh > nowServer then
			return nil
		end
		local ePain = target:GetAttribute(ATTR.PainStumbleUntil)
		if typeof(ePain) == "number" and ePain > nowServer then
			return nil
		end
		local raw = target:GetAttribute(ATTR.DuelGuard)
		if raw == "Left" or raw == "Top" or raw == "Right" then
			return DuelConfig.MirrorDirection(raw :: GuardDirection)
		end
		return nil
	end

	local function updateExhaustScreenEffect(dt: number, now: number, localChar: Model?, localStamVal: number, localShieldBreak: boolean)
		local alive = false
		if localChar and localChar.Parent then
			local hum = localChar:FindFirstChildOfClass("Humanoid")
			alive = hum ~= nil and hum.Health > 0 and localChar:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
		end
		if not alive then
			localExhaustFallbackUntilServer = 0.0
		end
		local exhaustedActive = alive and localShieldBreak
		if exhaustedActive and not wasLocalExhausted then
			SwordAudioClient.PlayExhaustGasp()
		end
		wasLocalExhausted = exhaustedActive

		-- Progressive Low Energy intensity when stamina drops to <= 30% (1.0 near 0%, 0.0 above threshold)
		local lowThresh = DuelConfig.Stamina.LowEnergyThreshold
		local isLowNow = alive and not exhaustedActive and localStamVal <= lowThresh
		if isLowNow and not wasLocalLowStamina then
			SwordAudioClient.PlayLowStaminaWarning()
		end
		wasLocalLowStamina = isLowNow

		local rawLowTarget = if isLowNow
			then math.clamp(1.0 - (localStamVal / math.max(lowThresh, 1.0)), 0.0, 1.0)
			else 0.0
		local lowRate = if rawLowTarget > localLowScreenAlpha then 7.5 else 4.5
		localLowScreenAlpha += (rawLowTarget - localLowScreenAlpha) * (1.0 - math.exp(-lowRate * math.min(dt, 0.1)))

		local exhTarget = if exhaustedActive then 1.0 else 0.0
		local exhRate = if exhaustedActive then 14.0 else 6.5
		localExhaustScreenAlpha += (exhTarget - localExhaustScreenAlpha) * (1.0 - math.exp(-exhRate * math.min(dt, 0.1)))

		-- Drive unified local heartbeat + tired breathing SFX (combined cleanly with VictimFeedbackClient low-HP channel)
		SwordAudioClient.SetLowStaminaState(dt, localLowScreenAlpha, exhaustedActive, alive)

		local pulseFrac = if alive and now < exhaustBlurPulseUntil
			then math.clamp((exhaustBlurPulseUntil - now) / 0.24, 0.0, 1.0)
			else 0.0
		local exhAlpha = math.max(localExhaustScreenAlpha, pulseFrac * 0.72)
		local combinedAlpha = math.max(exhAlpha, localLowScreenAlpha)

		-- Audio-locked lub-dub double-beat throb derived directly from HeartbeatLoop.TimePosition
		local heartThrob = SwordAudioClient.GetHeartbeatThrob()

		if combinedAlpha > 0.01 then
			exhaustColorCorrection.Enabled = true
			local lowSat = -0.42 * localLowScreenAlpha
			local exhSat = -0.96 * exhAlpha
			exhaustColorCorrection.Saturation = math.min(lowSat, exhSat)
			exhaustColorCorrection.Contrast = math.max(0.06 * localLowScreenAlpha, 0.14 * exhAlpha)
			exhaustColorCorrection.Brightness = -math.max(
				(0.025 + 0.020 * heartThrob) * localLowScreenAlpha,
				0.06 * exhAlpha
			) - 0.04 * pulseFrac

			local recoverFrac = math.clamp(localStamVal / math.max(DuelConfig.Stamina.Max, 1.0), 0.0, 1.0)
			local lowBlur = (3.4 + 1.0 * heartThrob) * localLowScreenAlpha
			local exhBlur = (11.5 - 4.5 * recoverFrac + 1.6 * heartThrob) * exhAlpha + 4.5 * pulseFrac
			exhaustBlur.Enabled = true
			exhaustBlur.Size = math.clamp(math.max(lowBlur, exhBlur), 0.0, 18.0)

			-- Cold dark slate tunnel for Low Stamina (distinct from VictimFeedback crimson blood) -> deep charcoal on Shield Break
			vignetteGui.Enabled = true
			local vigColor = Color3.fromRGB(18, 19, 21):Lerp(Color3.fromRGB(10, 11, 13), math.clamp(exhAlpha, 0.0, 1.0))
			local vigOpacity = math.max(
				(0.26 + 0.30 * localLowScreenAlpha + 0.14 * heartThrob * localLowScreenAlpha) * math.min(localLowScreenAlpha * 3.0, 1.0),
				(0.64 + 0.14 * heartThrob) * exhAlpha + 0.16 * pulseFrac
			)
			local vigTrans = math.clamp(1.0 - vigOpacity, 0.16, 1.0)
			for _, edge in vignetteEdges do
				edge.BackgroundColor3 = vigColor
				edge.BackgroundTransparency = vigTrans
			end
		else
			localExhaustScreenAlpha = 0.0
			localLowScreenAlpha = 0.0
			exhaustColorCorrection.Enabled = false
			exhaustColorCorrection.Saturation = 0
			exhaustColorCorrection.Contrast = 0
			exhaustColorCorrection.Brightness = 0
			exhaustBlur.Enabled = false
			exhaustBlur.Size = 0
			vignetteGui.Enabled = false
		end
	end

	local function refreshVisuals(dt: number)
		local now = os.clock()
		local nowServer = Workspace:GetServerTimeNow()
		local threat = incoming
		local threatDir: GuardDirection? = nil
		local impactProgress = 0.0
		local threatOnsetPulse = false
		local parryFlashBurst = false
		inParryNow = false

		if threat then
			local elapsed = math.max(0.0, nowServer - threat.StartAt)
			local serverImpactRatio = threat.ImpactRatio or threat.ParryEndRatio
			local visualImpactRatio = threat.VisualImpactRatio or serverImpactRatio
			local serverImpactSec = math.max(threat.Duration * serverImpactRatio, 0.08)
			local visualImpactSec = math.max(threat.Duration * visualImpactRatio, 0.08)
			if elapsed >= serverImpactSec + 0.08 then
				incoming = nil
				threat = nil
			else
				threatDir = threat.Direction
				local ratio = math.clamp(elapsed / math.max(threat.Duration, 0.1), 0.0, 1.0)
				impactProgress = math.clamp(elapsed / visualImpactSec, 0.0, 1.0)
				threatOnsetPulse = elapsed <= 0.16
				inParryNow = ratio >= threat.ParryStartRatio and ratio <= serverImpactRatio
				local parryOpenElapsed = elapsed - (threat.Duration * threat.ParryStartRatio)
				parryFlashBurst = inParryNow and parryOpenElapsed >= 0.0 and parryOpenElapsed <= 0.095
			end
		end

		local enemyHasBlade = targetHasBlade(lockedTarget)
		local enemyMirroredGuard = readEnemyMirroredGuard(enemyHasBlade)
		local localChar = localPlayer.Character
		local localGuardBroken = localChar ~= nil and localChar:GetAttribute(ATTR.GuardBroken) == true
		local localLeftHand = localChar ~= nil and localChar:GetAttribute(ATTR.MeleeHand) == "Left"
		local rawMaxStam = if localChar then localChar:GetAttribute(ATTR.MaxStamina) else nil
		local localMaxStam = if typeof(rawMaxStam) == "number" and rawMaxStam > 0 then rawMaxStam else DuelConfig.Stamina.Max
		local localStamRaw = if localChar then localChar:GetAttribute(ATTR.DuelStamina) else nil
		local localStamVal = if typeof(localStamRaw) == "number" then math.clamp(localStamRaw, 0, localMaxStam) else localMaxStam
		local localExhAttr = if localChar then localChar:GetAttribute(ATTR.DuelExhaustUntil) else nil
		local localServerExhActive = typeof(localExhAttr) == "number" and localExhAttr > nowServer
		local localOosAttr = localChar ~= nil and localChar:GetAttribute(ATTR.DuelOos) == true
		if (now - localExhaustTriggeredAt) > 0.25 and not localServerExhActive and (not localOosAttr or localStamVal >= localMaxStam - 1.0) then
			localExhaustFallbackUntilServer = 0.0
		end
		local localExhaustShieldBreak = localServerExhActive
			or localExhaustFallbackUntilServer > nowServer
			or (localOosAttr and localStamVal < localMaxStam - 1.0)
		local localNoGuard = localGuardBroken or localExhaustShieldBreak
		local enemyGuardBroken = enemyHasBlade and lockedTarget ~= nil and lockedTarget.Parent ~= nil and lockedTarget:GetAttribute(ATTR.GuardBroken) == true

		-- Update local Low Energy vignette/heartbeat & Shield Break Black & White + Blur screen effect
		updateExhaustScreenEffect(dt, now, localChar, localStamVal, localExhaustShieldBreak)

		-- Clean 2-state enemy Stamina readout: Normal (>0%) vs Shield Break (0%->100%)
		local enemyEnergy = DuelConfig.Stamina.Max
		local enemyExhaustUntil = exhaustFallbackUntilServer
		if enemyHasBlade and lockedTarget and lockedTarget.Parent then
			local eStam = lockedTarget:GetAttribute(ATTR.DuelStamina)
			if typeof(eStam) == "number" then
				enemyEnergy = math.clamp(eStam, 0.0, DuelConfig.Stamina.Max)
			end
			local eExh = lockedTarget:GetAttribute(ATTR.DuelExhaustUntil)
			local eOos = lockedTarget:GetAttribute(ATTR.DuelOos) == true
			local serverExhActive = typeof(eExh) == "number" and eExh > nowServer
			if (now - exhaustFlashStartAt) > 0.25 and not serverExhActive and (not eOos or enemyEnergy >= DuelConfig.Stamina.Max - 1.0) then
				exhaustFallbackUntilServer = 0.0
				enemyExhaustUntil = 0.0
			elseif typeof(eExh) == "number" and eExh > enemyExhaustUntil then
				enemyExhaustUntil = eExh
			end
		else
			enemyExhaustUntil = 0.0
		end
		local enemyExhaustRemain = math.max(0.0, enemyExhaustUntil - nowServer)
		local enemyStumbling = enemyHasBlade and lockedTarget ~= nil and enemyExhaustRemain > 0.02
		enemyShieldBrokenFlag = enemyStumbling
		local enemyExhaustFrac = math.clamp(enemyExhaustRemain / math.max(DuelConfig.Timing.ExhaustStumbleSec, 0.2), 0.0, 1.0)
		local enemyEnergyFrac = math.clamp(enemyEnergy / math.max(DuelConfig.Stamina.Max, 1.0), 0.0, 1.0)
		local enemyLowEnergy = enemyHasBlade
			and lockedTarget ~= nil
			and not enemyStumbling
			and enemyEnergy > 0.5
			and enemyEnergy <= DuelConfig.Stamina.LowEnergyThreshold

		-- Render curved bottom Enemy Stamina Arc
		local lowPulse = 0.5 + 0.5 * math.sin(now * 14.0)
		local arcFillCount = math.ceil(enemyEnergyFrac * ENERGY_ARC_SEGMENTS - 0.001)
		local arcColor = if enemyStumbling
			then COLOR_PARRY
			elseif enemyLowEnergy then COLOR_THREAT
			elseif enemyEnergyFrac <= 0.60 then COLOR_AMBER
			else COLOR_ENERGY_STEEL
		for idx, seg in energyArcSegments do
			if not enemyHasBlade then
				seg.Visible = false
			else
				seg.Visible = lockedTarget ~= nil
				local filled = idx <= arcFillCount
				seg.BackgroundColor3 = if filled then arcColor else COLOR_BG
				seg.BackgroundTransparency = if not filled
					then 0.78
					elseif enemyStumbling then (0.04 + lowPulse * 0.14)
					elseif enemyLowEnergy then (0.04 + lowPulse * 0.14)
					else 0.46
				local h = if (enemyStumbling or enemyLowEnergy) and filled then 5 else 3
				seg.Size = UDim2.fromOffset(4, h)
			end
		end

		if enemyStumbling then
			energyBadge.Visible = true
			energyBadge.Size = UDim2.fromOffset(168, 24)
			energyBadge.BackgroundColor3 = COLOR_PARRY
			energyBadge.TextColor3 = COLOR_BG
			ebStroke.Color = Color3.fromRGB(255, 248, 214)
			energyBadge.Text = string.format("SHIELD BREAK (%d%%)", math.floor(enemyEnergy + 0.5))
		elseif enemyLowEnergy then
			energyBadge.Visible = true
			energyBadge.Size = UDim2.fromOffset(148, 22)
			energyBadge.BackgroundColor3 = Color3.fromRGB(84, 18, 20)
			energyBadge.TextColor3 = Color3.fromRGB(255, 220, 216)
			ebStroke.Color = COLOR_THREAT
			energyBadge.Text = string.format("LOW STAMINA (%d%%)", math.floor(enemyEnergy + 0.5))
		else
			energyBadge.Visible = false
		end

		shieldBreakBadge.Visible = localNoGuard
		if localNoGuard then
			shieldLabel.Text = if localGuardBroken then "GUARD BROKEN" else "SHIELD BREAK"
		end
		notch.Visible = not localNoGuard
		offHandTag.Visible = localLeftHand and not localNoGuard

		-- Inner arc = Player Guard; Outer arc = Enemy Guard & incoming strike telegraph
		for _, dir in DuelConfig.Directions do
			local isPlayer = (dir == playerGuard)
			local isEnemyStance = (dir == enemyMirroredGuard)
			local isThreat = (dir == threatDir)
			local flashParry = isThreat and inParryNow and not localNoGuard

			local innerColor = if localNoGuard
				then COLOR_THREAT
				elseif flashParry then COLOR_PARRY
				elseif isThreat and isPlayer then Color3.fromRGB(255, 198, 128)
				elseif isPlayer and localLeftHand then COLOR_AMBER
				elseif isPlayer then COLOR_ACTIVE
				else COLOR_IDLE
			local innerThickness = if localNoGuard
				then 3
				elseif flashParry then 7
				elseif isPlayer then 6
				else 3
			local innerTrans = if localNoGuard
				then 0.35
				elseif isPlayer or flashParry then 0.02
				else 0.68

			for idx, seg in innerSectors[dir] do
				seg.Visible = if localNoGuard then ((idx - 1) % 6 < 4) else true
				seg.BackgroundColor3 = innerColor
				seg.BackgroundTransparency = innerTrans
				seg.Size = UDim2.fromOffset(6, innerThickness)
			end

			local outerVisible = isThreat or isEnemyStance
			local outerColor = if flashParry
				then COLOR_PARRY
				elseif isThreat and threatOnsetPulse then Color3.fromRGB(255, 118, 92)
				elseif isThreat then (if threat and threat.IsHeavy then COLOR_THREAT_HEAVY else COLOR_THREAT)
				else COLOR_ENEMY_STANCE
			local outerThickness = if flashParry or (isThreat and threatOnsetPulse) then 8 elseif isThreat then 6 else 2
			local outerTrans = if flashParry then 0.0 elseif isThreat then 0.02 else 0.34

			for _, seg in outerSectors[dir] do
				seg.Visible = outerVisible
				if outerVisible then
					seg.BackgroundColor3 = outerColor
					seg.BackgroundTransparency = outerTrans
					seg.Size = UDim2.fromOffset(6, outerThickness)
				end
			end

			local arrow = threatArrows[dir]
			if isThreat then
				arrow.Visible = true
				arrow.BackgroundColor3 = if flashParry
					then COLOR_PARRY
					elseif threatOnsetPulse then Color3.fromRGB(255, 92, 72)
					else COLOR_THREAT
				arrow.TextColor3 = if flashParry then COLOR_BG else Color3.fromRGB(255, 255, 255)
				local arrowSize = if flashParry or threatOnsetPulse then 31 else 26
				arrow.Size = UDim2.fromOffset(arrowSize, arrowSize)
			else
				arrow.Visible = false
			end
		end

		if threat then
			local guardMatchesThreat = (playerGuard == threat.Direction)
			local attemptPulseActive = now < parryAttemptPulseUntil
			contractRing.Visible = true
			local ringDiam = math.floor((OUTER_ARC_RADIUS * 2) + (1.0 - impactProgress) * 42 + 0.5)
			if attemptPulseActive then
				ringDiam = math.max(OUTER_ARC_RADIUS * 2, ringDiam - 6)
			end
			contractRing.Size = UDim2.fromOffset(ringDiam, ringDiam)
			if attemptPulseActive then
				contractStroke.Color = if parryAttemptMatched then Color3.fromRGB(255, 255, 255) else COLOR_THREAT
				contractStroke.Thickness = 5.0
			elseif parryFlashBurst and not localNoGuard then
				contractStroke.Color = Color3.fromRGB(255, 252, 224)
				contractStroke.Thickness = 4.6
			elseif inParryNow and not localNoGuard then
				contractStroke.Color = if guardMatchesThreat then COLOR_PARRY else COLOR_AMBER
				contractStroke.Thickness = if guardMatchesThreat then 4.0 else 3.2
			else
				contractStroke.Color = COLOR_THREAT
				contractStroke.Thickness = 2.4
			end
			parryTag.Visible = true
			if localGuardBroken then
				parryTag.Size = UDim2.fromOffset(158, 22)
				parryTag.BackgroundColor3 = COLOR_THREAT
				parryTag.TextColor3 = Color3.fromRGB(255, 255, 255)
				parryTag.Text = guardLayoutSpec.BlockBrokenText
			elseif localExhaustShieldBreak then
				parryTag.Size = UDim2.fromOffset(156, 22)
				parryTag.BackgroundColor3 = COLOR_THREAT
				parryTag.TextColor3 = Color3.fromRGB(255, 255, 255)
				parryTag.Text = "SHIELD BREAK: OPEN"
			elseif inParryNow then
				if guardMatchesThreat then
					parryTag.BackgroundColor3 = if parryFlashBurst then Color3.fromRGB(255, 252, 224) else COLOR_PARRY
					parryTag.TextColor3 = COLOR_BG
					parryTag.Size = guardLayoutSpec.ParrySize
					parryTag.Text = guardLayoutSpec.ParryText
				else
					parryTag.BackgroundColor3 = COLOR_AMBER
					parryTag.TextColor3 = COLOR_BG
					parryTag.Size = UDim2.fromOffset(158, 24)
					parryTag.Text = "GUARD " .. string.upper(threat.Direction) .. " + PARRY"
				end
			else
				parryTag.Size = UDim2.fromOffset(116, 22)
				parryTag.BackgroundColor3 = COLOR_THREAT
				parryTag.TextColor3 = Color3.fromRGB(255, 255, 255)
				parryTag.Text = (if threat.IsHeavy then "HEAVY " else "LIGHT ") .. string.upper(threat.Direction)
			end
			edgeFlash.Visible = false
		elseif enemyStumbling then
			contractRing.Visible = true
			local ringDiam = math.floor((INNER_ARC_RADIUS * 2) + enemyExhaustFrac * 56 + 0.5)
			contractRing.Size = UDim2.fromOffset(ringDiam, ringDiam)
			contractStroke.Color = COLOR_PARRY
			contractStroke.Thickness = 4.0
			parryTag.Visible = false

			local flashElapsed = now - exhaustFlashStartAt
			if flashElapsed >= 0.0 and flashElapsed < 0.22 then
				edgeFlash.Visible = true
				edgeStroke.Transparency = 0.26 + (flashElapsed / 0.22) * 0.74
			else
				edgeFlash.Visible = false
			end
		else
			contractRing.Visible = false
			parryTag.Visible = false
			edgeFlash.Visible = false
		end

		-- Compute concise stance string directly for Opsi A Spatial Waist HUD without styling hidden bottom-center card
		stamCard.Visible = false
		local stanceStatus = ""
		if localGuardBroken then
			stanceStatus = if threat
				then string.format("GUARD BROKEN | DODGE %s", string.upper(threat.Direction))
				else "GUARD BROKEN | DODGE ONLY"
		elseif enemyStumbling then
			stanceStatus = string.format("FOE SHIELD BREAK (%d%%)", math.floor(enemyEnergy + 0.5))
		elseif threat then
			stanceStatus = string.format(
				"INCOMING: %s (%s)",
				string.upper(threat.Direction),
				if threat.IsHeavy then "HVY" else "LGT"
			)
		elseif enemyLowEnergy then
			stanceStatus = string.format("FOE LOW STAMINA (%d%%)", math.floor(enemyEnergy + 0.5))
		elseif enemyGuardBroken then
			stanceStatus = string.format("YOU: %s | FOE: BROKEN", string.upper(playerGuard))
		elseif lockedTarget ~= nil and not enemyHasBlade then
			local handTag = if localLeftHand then " [L]" else ""
			stanceStatus = string.format("YOU: %s%s | FOE: UNARMED", string.upper(playerGuard), handTag)
		elseif enemyMirroredGuard then
			local handTag = if localLeftHand then " [L]" else ""
			stanceStatus = string.format("YOU: %s%s | FOE: %s", string.upper(playerGuard), handTag, string.upper(enemyMirroredGuard))
		else
			stanceStatus = "GUARD: " .. string.upper(playerGuard) .. (if localLeftHand then " [L]" else "")
		end

		if localChar then
			localChar:SetAttribute("ShdDuelLocked", lockedTarget ~= nil)
			localChar:SetAttribute("ShdDuelGuardStatus", if lockedTarget ~= nil or holdingBladeFlag then stanceStatus else "")
			localChar:SetAttribute("ShdDuelShieldBreak", localExhaustShieldBreak)
		end

		local terminalOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
		hudGui.Enabled = not terminalOpen
		if terminalOpen then
			billboard.Enabled = false
		elseif lockedTarget and lockedTarget.Parent and billboard.Adornee then
			billboard.Enabled = true
		end

		if calloutWrap.Visible and now >= calloutHideAt then
			calloutWrap.Visible = false
		end

		if terminalOpen or not guardLayoutSpec.ShowKeyboardHintPill then
			hintPill.Visible = false
		elseif lockedTarget ~= nil then
			hintPill.Visible = true
			hintPill.Size = UDim2.fromOffset(472, 26)
			hintPill.Text = "Mouse: Guard | LMB Light | RMB/Q Heavy & Parry | Space Dodge | Alt/MMB Unlock"
			hintPill.TextColor3 = COLOR_PARRY
		elseif holdingBladeFlag and hasNearbyTargetFlag then
			hintPill.Visible = true
			hintPill.Size = UDim2.fromOffset(268, 26)
			hintPill.Text = "[LeftAlt / MMB] DUEL LOCK-ON"
			hintPill.TextColor3 = COLOR_AMBER
		else
			hintPill.Visible = false
		end
	end

	updateNotchPosition()

	local renderConn = RunService.RenderStepped:Connect(function(dt: number)
		if destroyed then
			return
		end
		if not billboard.Parent then
			local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
			if pg then
				billboard.Parent = pg
				hudGui.Parent = pg
				vignetteGui.Parent = pg
			end
		end
		refreshVisuals(dt)
	end)

	local self = {} :: DuelGuardWidgetClient

	function self:SetLockedTarget(target: Model?)
		if lockedTarget ~= target then
			incoming = nil
			inParryNow = false
			exhaustFallbackUntilServer = 0.0
			enemyShieldBrokenFlag = false
		end
		lockedTarget = target
		if not target or not target.Parent then
			billboard.Enabled = false
			billboard.Adornee = nil
			return
		end
		local attach = target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")
		if attach and attach:IsA("BasePart") then
			billboard.Adornee = attach
			billboard.Enabled = true
		else
			billboard.Enabled = false
			billboard.Adornee = nil
		end
	end

	function self:SetBladeContext(holdingBlade: boolean, hasTargetInRange: boolean)
		holdingBladeFlag = holdingBlade
		hasNearbyTargetFlag = hasTargetInRange
	end

	function self:SetPlayerGuard(dir: GuardDirection)
		if playerGuard == dir then
			return
		end
		playerGuard = dir
		updateNotchPosition()
	end

	function self:SetIncomingThreat(threat: IncomingThreatInfo?)
		incoming = threat
	end

	function self:ClearIncomingById(attackId: number?)
		if incoming and (attackId == nil or incoming.AttackId == attackId) then
			incoming = nil
			inParryNow = false
		end
	end

	function self:TriggerEnemyExhaustStumble(durationSec: number)
		exhaustFlashStartAt = os.clock()
		exhaustFallbackUntilServer = Workspace:GetServerTimeNow() + math.max(durationSec, 0.2)
	end

	function self:TriggerLocalExhaustStumble(durationSec: number)
		localExhaustTriggeredAt = os.clock()
		localExhaustFallbackUntilServer = Workspace:GetServerTimeNow() + math.max(durationSec, 0.25)
		exhaustBlurPulseUntil = os.clock() + 0.30
		SwordAudioClient.PlayExhaustGasp()
	end

	function self:PulseExhaustScreen()
		exhaustBlurPulseUntil = os.clock() + 0.24
		SwordAudioClient.PlayTiredBreathPulse()
	end

	function self:IsEnemyShieldBroken(): boolean
		return enemyShieldBrokenFlag
	end

	function self:IsInParryWindow(): boolean
		return inParryNow
	end

	function self:PulseParryAttempt(matchedDir: boolean)
		parryAttemptMatched = matchedDir
		parryAttemptPulseUntil = os.clock() + 0.14
	end

	function self:ShowCallout(text: string, tone: "Parry" | "Block" | "Hit" | "Feint", durationSec: number?)
		calloutLabel.Text = string.upper(text)
		local toneColor: Color3
		if tone == "Parry" then
			toneColor = COLOR_PARRY
		elseif tone == "Block" then
			toneColor = COLOR_BLOCK
		elseif tone == "Hit" then
			toneColor = Color3.fromRGB(255, 138, 132)
		else
			toneColor = COLOR_AMBER
		end
		calloutLabel.TextColor3 = toneColor
		callDiaLeft.BackgroundColor3 = toneColor
		callDiaRight.BackgroundColor3 = toneColor
		calloutWrap.Visible = true
		calloutHideAt = os.clock() + (if durationSec and durationSec > 0 then durationSec else 1.15)
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		renderConn:Disconnect()
		SwordAudioClient.StopLowEnergyAudio()
		exhaustColorCorrection:Destroy()
		exhaustBlur:Destroy()
		vignetteGui:Destroy()
		billboard:Destroy()
		hudGui:Destroy()
	end

	return self
end

return DuelGuardWidgetClient
