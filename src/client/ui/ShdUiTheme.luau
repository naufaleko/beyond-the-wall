--!strict

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local ShdUiTheme = {}

-- SHD Diegetic 3D Hologram & Tactical FUI Palette
ShdUiTheme.Colors = table.freeze({
	Obsidian = Color3.fromRGB(8, 10, 13),
	SmokeGlass = Color3.fromRGB(14, 17, 21),
	Surface = Color3.fromRGB(20, 24, 29),
	SurfaceAlt = Color3.fromRGB(30, 35, 42),
	TrackDark = Color3.fromRGB(34, 39, 46),
	Hairline = Color3.fromRGB(92, 100, 112),
	HairlineBright = Color3.fromRGB(170, 178, 190),
	SignalOrange = Color3.fromRGB(246, 116, 32),
	OrangeHover = Color3.fromRGB(255, 144, 66),
	OrangeGlow = Color3.fromRGB(255, 178, 112),
	DivisionAmber = Color3.fromRGB(242, 134, 24),
	DivisionAmberDark = Color3.fromRGB(178, 84, 12),
	OrangeDim = Color3.fromRGB(92, 42, 10),
	OrangeInk = Color3.fromRGB(7, 10, 14),
	TextPrimary = Color3.fromRGB(238, 240, 242),
	TextSecondary = Color3.fromRGB(204, 210, 218),
	TextMuted = Color3.fromRGB(146, 155, 168),
	SafeEmerald = Color3.fromRGB(56, 228, 164),
	SafeBg = Color3.fromRGB(12, 42, 32),
	CriticalRed = Color3.fromRGB(248, 68, 82),
	CriticalBg = Color3.fromRGB(68, 14, 20),
	PostureCyan = Color3.fromRGB(86, 212, 255),
	CyanBg = Color3.fromRGB(14, 38, 54),
	AcidLime = Color3.fromRGB(172, 238, 62),
	AmberWarning = Color3.fromRGB(255, 188, 32),
})

ShdUiTheme.Fonts = table.freeze({
	Display = Enum.Font.Oswald,
	Heavy = Enum.Font.BuilderSansBold,
	Bold = Enum.Font.BuilderSansBold,
	Body = Enum.Font.BuilderSansMedium,
	Mono = Enum.Font.RobotoMono,
})

ShdUiTheme.Tweens = table.freeze({
	SnapOut = TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	FastOut = TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
	FadeOut = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	StageIn = TweenInfo.new(0.26, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
})

local WEAPON_SHORT_NAMES: { [string]: string } = table.freeze({
	ScrapCleaverBlade = "CLEAVER",
	TacticalCombatKnife = "COMBAT KNIFE",
	TacticalHatchet = "HATCHET",
	ScrapGreatHammer = "GREAT HAMMER",
	BlockSMG = "SMG-9",
	BlockShotgun = "SHOTGUN",
	BlockPistol = "PISTOL .45",
	FrontierRifle = "RIFLE .308",
	HeavySniper = "APEX .50 BMG",
	Greatsword = "SOLARIS BLADE",
	Warhammer = "FORGEBREAKER",
	Halberd = "TEMPEST LANCE",
	TwinKatanas = "OVERRIDE TWINS",
})

local WEAPON_CODES: { [string]: string } = table.freeze({
	ScrapCleaverBlade = "CLV",
	TacticalCombatKnife = "KNF",
	TacticalHatchet = "HTC",
	ScrapGreatHammer = "GHM",
	BlockSMG = "SMG",
	BlockShotgun = "SHT",
	BlockPistol = "PST",
	FrontierRifle = "RFL",
	HeavySniper = "SNP",
	Greatsword = "SLR",
	Warhammer = "FRG",
	Halberd = "TMP",
	TwinKatanas = "OVR",
})

local WEAPON_CALIBER_TAGS: { [string]: string } = table.freeze({
	ScrapCleaverBlade = "HEAVY BLADE - CQC",
	TacticalCombatKnife = "FAST BLADE - BLEED",
	TacticalHatchet = "FAST BLADE - TEAR",
	ScrapGreatHammer = "GREAT HAMMER - BREAKER",
	BlockSMG = "9x19MM - AUTO",
	BlockShotgun = "12G BUCK - BREACH",
	BlockPistol = ".45 ACP - SIDEARM",
	FrontierRifle = ".308 - MARKSMAN",
	HeavySniper = ".50 BMG - ANTI-MATERIEL",
	Greatsword = "GREATSWORD - SOLAR",
	Warhammer = "WARHAMMER - PYRO",
	Halberd = "HALBERD - STORM",
	TwinKatanas = "DUAL BLADE - ASTRAL",
})

function ShdUiTheme.FormatWeaponName(rawId: string): string
	return WEAPON_SHORT_NAMES[rawId] or string.upper(rawId)
end

function ShdUiTheme.FormatWeaponCode(rawId: string): string
	return WEAPON_CODES[rawId] or string.upper(string.sub(rawId, 1, 3))
end

function ShdUiTheme.FormatWeaponSubTag(rawId: string): string
	return WEAPON_CALIBER_TAGS[rawId] or "FIELD ISSUE"
end

-- Respects Roblox's modern Unibar TopbarInset so top banners never sit behind the Experience Controls pill
function ShdUiTheme.GetSafeTopInsetY(extraPadPx: number?): number
	local pad = extraPadPx or 10
	local legacyY = GuiService:GetGuiInset().Y
	local topbarY = 0
	local ok, rect = pcall(function()
		return GuiService.TopbarInset
	end)
	if ok and typeof(rect) == "Rect" then
		topbarY = rect.Max.Y
	end
	return math.max(58, legacyY + pad, topbarY + pad)
end

function ShdUiTheme.AddCorner(parent: Instance, radiusPx: number): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radiusPx)
	corner.Parent = parent
	return corner
end

function ShdUiTheme.AddStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	if color == ShdUiTheme.Colors.Hairline or color == ShdUiTheme.Colors.HairlineBright then
		stroke.Thickness = math.min(thickness, 1)
		stroke.Transparency = math.max(transparency or 0, 0.72)
	end
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

-- Crisp outline inside dark HUD panels
function ShdUiTheme.StyleHoloText(lbl: TextLabel | TextButton, strokeAlpha: number?)
	lbl.TextStrokeColor3 = ShdUiTheme.Colors.Obsidian
	lbl.TextStrokeTransparency = strokeAlpha or 0.72
end

-- Stronger dark outline for world-floating text rendered directly over sunlit ground or bright sky
function ShdUiTheme.StyleWorldText(lbl: TextLabel | TextButton, strokeAlpha: number?)
	lbl.TextStrokeColor3 = ShdUiTheme.Colors.Obsidian
	lbl.TextStrokeTransparency = strokeAlpha or 0.16
end

function ShdUiTheme.CreateSmokeScrim(
	parent: Instance,
	name: string,
	size: UDim2,
	position: UDim2,
	leftAlpha: number?,
	rightAlpha: number?
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	frame.BackgroundTransparency = 0
	frame.BorderSizePixel = 0
	frame.Parent = parent

	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, leftAlpha or 0.16),
		NumberSequenceKeypoint.new(0.75, ((leftAlpha or 0.16) + (rightAlpha or 0.42)) * 0.5),
		NumberSequenceKeypoint.new(1, rightAlpha or 0.50),
	})
	grad.Parent = frame
	return frame
end

-- Applies high-contrast SHD orange active fill WITHOUT parenting a UIGradient onto target (prevents orange-on-orange text tinting!)
function ShdUiTheme.ApplyDivisionAmberBar(target: GuiObject): (Frame, Frame, UIGradient)
	target.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	target.BackgroundTransparency = 0.03

	if target:IsA("TextButton") or target:IsA("TextLabel") then
		target.TextColor3 = ShdUiTheme.Colors.OrangeInk
		target.TextStrokeTransparency = 1.0
	end

	local topLine = Instance.new("Frame")
	topLine.Name = "AmberTopEdge"
	topLine.Size = UDim2.new(1, 0, 0, 2)
	topLine.Position = UDim2.fromOffset(0, 0)
	topLine.BackgroundColor3 = ShdUiTheme.Colors.OrangeGlow
	topLine.BorderSizePixel = 0
	topLine.Active = false
	topLine.ZIndex = target.ZIndex + 2
	topLine.Parent = target

	-- Keep UIGradient strictly inside topLine so callers toggling grad.Enabled never tint target.TextColor3
	local grad = Instance.new("UIGradient")
	grad.Name = "DivisionAmberGrad"
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, ShdUiTheme.Colors.OrangeGlow),
		ColorSequenceKeypoint.new(1, ShdUiTheme.Colors.OrangeHover),
	})
	grad.Parent = topLine

	local botLine = Instance.new("Frame")
	botLine.Name = "AmberBottomEdge"
	botLine.Size = UDim2.new(1, 0, 0, 1)
	botLine.AnchorPoint = Vector2.new(0, 1)
	botLine.Position = UDim2.new(0, 0, 1, 0)
	botLine.BackgroundColor3 = ShdUiTheme.Colors.DivisionAmberDark
	botLine.BorderSizePixel = 0
	botLine.Active = false
	botLine.ZIndex = target.ZIndex + 2
	botLine.Parent = target

	return topLine, botLine, grad
end

-- Builds a lightweight geometric weapon silhouette out of crisp UI Frames (0 asset latency, dynamically recolorable)
function ShdUiTheme.CreateWeaponGlyph(parent: Instance, weaponId: string, color: Color3): Frame
	local root = Instance.new("Frame")
	root.Name = "WeaponGlyph"
	root.Size = UDim2.fromOffset(24, 11)
	root.BackgroundTransparency = 1
	root.Active = false
	root.Parent = parent

	local function part(x: number, y: number, w: number, h: number, rot: number?)
		local f = Instance.new("Frame")
		f.Name = "GlyphSeg"
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Rotation = rot or 0
		f.Active = false
		f.Parent = root
	end

	if weaponId == "ScrapCleaverBlade" then
		part(2, 6, 6, 2, 0)
		part(8, 2, 14, 6, 0)
	elseif weaponId == "TacticalHatchet" then
		part(3, 6, 15, 2, -8)
		part(14, 2, 7, 7, 0)
	elseif weaponId == "TacticalCombatKnife" then
		part(2, 5, 7, 2, 0)
		part(9, 3, 2, 6, 0)
		part(11, 4, 11, 3, -6)
	elseif weaponId == "ScrapGreatHammer" then
		part(1, 5, 15, 2, 0)
		part(15, 1, 6, 10, 0)
		part(21, 4, 3, 3, 0)
	elseif weaponId == "BlockSMG" then
		part(3, 3, 17, 3, 0)
		part(6, 6, 3, 4, 12)
		part(13, 6, 2, 5, -8)
	elseif weaponId == "BlockShotgun" then
		part(2, 5, 6, 3, 14)
		part(7, 4, 16, 3, 0)
	elseif weaponId == "FrontierRifle" then
		part(1, 5, 6, 3, 10)
		part(6, 4, 17, 2, 0)
		part(10, 2, 6, 2, 0)
	elseif weaponId == "HeavySniper" then
		part(0, 5, 5, 3, 0)
		part(5, 4, 17, 2, 0)
		part(8, 1, 8, 2, 0)
		part(9, 6, 3, 4, 4)
		part(17, 6, 2, 4, 24)
		part(21, 3, 3, 4, 0)
	elseif weaponId == "Greatsword" then
		part(1, 5, 5, 2, 0)
		part(6, 2, 2, 8, 0)
		part(8, 4, 13, 4, 0)
		part(20, 5, 3, 2, 0)
	elseif weaponId == "Warhammer" then
		part(1, 5, 16, 2, 0)
		part(16, 1, 6, 10, 0)
		part(22, 4, 2, 4, 0)
	elseif weaponId == "Halberd" then
		part(0, 5, 19, 2, 0)
		part(14, 1, 5, 5, -14)
		part(18, 4, 5, 3, 0)
		part(16, 6, 2, 4, 18)
	elseif weaponId == "TwinKatanas" then
		part(2, 4, 20, 2, -24)
		part(2, 5, 20, 2, 24)
		part(10, 3, 2, 5, 0)
	else
		part(6, 3, 13, 3, 0)
		part(7, 6, 4, 4, 14)
	end

	return root
end

function ShdUiTheme.SetWeaponGlyphColor(glyph: Frame, color: Color3)
	for _, child in glyph:GetChildren() do
		if child:IsA("Frame") then
			child.BackgroundColor3 = color
		end
	end
end

function ShdUiTheme.CreateSharpPanel(
	parent: Instance,
	name: string,
	size: UDim2,
	position: UDim2,
	bgTransparency: number?,
	borderColor: Color3?
): (Frame, UIStroke)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	frame.BackgroundTransparency = bgTransparency or 0.14
	frame.BorderSizePixel = 0
	frame.Parent = parent

	local stroke = ShdUiTheme.AddStroke(frame, borderColor or ShdUiTheme.Colors.Hairline, 1, 0.35)
	return frame, stroke
end

function ShdUiTheme.AddLeftAccent(parent: GuiObject, color: Color3, widthPx: number?): Frame
	local bar = Instance.new("Frame")
	bar.Name = "AccentEdge"
	bar.Size = UDim2.new(0, widthPx or 2, 1, 0)
	bar.Position = UDim2.fromOffset(0, 0)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Active = false
	bar.ZIndex = parent.ZIndex + 1
	bar.Parent = parent
	return bar
end

function ShdUiTheme.AddRightAccent(parent: GuiObject, color: Color3, widthPx: number?): Frame
	local w = widthPx or 3
	local bar = Instance.new("Frame")
	bar.Name = "RightAccentEdge"
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Size = UDim2.new(0, w, 1, 0)
	bar.Position = UDim2.new(1, 0, 0, 0)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Active = false
	bar.ZIndex = parent.ZIndex + 1
	bar.Parent = parent
	return bar
end

function ShdUiTheme.AddTopBottomHairlines(parent: GuiObject, color: Color3, alpha: number?): (Frame, Frame)
	local tr = alpha or 0.55
	local topLine = Instance.new("Frame")
	topLine.Name = "TopHairline"
	topLine.Size = UDim2.new(1, 0, 0, 1)
	topLine.BackgroundColor3 = color
	topLine.BackgroundTransparency = tr
	topLine.BorderSizePixel = 0
	topLine.Active = false
	topLine.ZIndex = parent.ZIndex + 1
	topLine.Parent = parent

	local botLine = Instance.new("Frame")
	botLine.Name = "BottomHairline"
	botLine.AnchorPoint = Vector2.new(0, 1)
	botLine.Position = UDim2.new(0, 0, 1, 0)
	botLine.Size = UDim2.new(1, 0, 0, 1)
	botLine.BackgroundColor3 = color
	botLine.BackgroundTransparency = tr
	botLine.BorderSizePixel = 0
	botLine.Active = false
	botLine.ZIndex = parent.ZIndex + 1
	botLine.Parent = parent
	return topLine, botLine
end

function ShdUiTheme.AddCornerBrackets(parent: GuiObject, color: Color3, armLenPx: number?): { Frame }
	local len = math.min(armLenPx or 5, 5)
	local z = parent.ZIndex + 2
	local specs = {
		{ Pos = UDim2.new(0, 0, 0, 0), Anchor = Vector2.new(0, 0), Size = UDim2.fromOffset(len, 1) },
		{ Pos = UDim2.new(0, 0, 0, 0), Anchor = Vector2.new(0, 0), Size = UDim2.fromOffset(1, len) },
		{ Pos = UDim2.new(1, 0, 1, 0), Anchor = Vector2.new(1, 1), Size = UDim2.fromOffset(len, 1) },
		{ Pos = UDim2.new(1, 0, 1, 0), Anchor = Vector2.new(1, 1), Size = UDim2.fromOffset(1, len) },
	}
	local ticks: { Frame } = {}
	for i, spec in specs do
		local f = Instance.new("Frame")
		f.Name = "BracketTick_" .. tostring(i)
		f.AnchorPoint = spec.Anchor
		f.Position = spec.Pos
		f.Size = spec.Size
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 0.5
		f.BorderSizePixel = 0
		f.Active = false
		f.ZIndex = z
		f.Parent = parent
		table.insert(ticks, f)
	end
	return ticks
end

function ShdUiTheme.AddHazardStripes(parent: GuiObject, stripeColor: Color3, transparency: number?, count: number?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "HazardStripeOverlay"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	holder.ZIndex = parent.ZIndex
	holder.Active = false
	holder.Parent = parent

	local stripeCount = math.max(3, count or 14)
	local denom = math.max(1, stripeCount - 2)
	local alpha = transparency or 0.86
	for i = 1, stripeCount do
		local bar = Instance.new("Frame")
		bar.Name = "Stripe_" .. tostring(i)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new((i - 1.5) / denom, 0, 0.5, 0)
		bar.Size = UDim2.fromOffset(6, 120)
		bar.Rotation = 36
		bar.BackgroundColor3 = stripeColor
		bar.BackgroundTransparency = alpha
		bar.BorderSizePixel = 0
		bar.ZIndex = parent.ZIndex
		bar.Active = false
		bar.Parent = holder
	end

	return holder
end

export type SegmentedBarHandle = {
	Container: Frame,
	Segments: { Frame },
	Fills: { Frame },
	SetRatio: (ratio: number, fillColor: Color3?) -> (),
}

function ShdUiTheme.CreateSegmentedBar(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	segmentCount: number,
	defaultColor: Color3,
	zIndex: number?
): SegmentedBarHandle
	local count = math.max(1, segmentCount)
	local z = zIndex or 2

	local container = Instance.new("Frame")
	container.Name = name
	container.Position = position
	container.Size = size
	container.BackgroundTransparency = 1
	container.ZIndex = z
	container.Parent = parent

	local gapPx = 2
	local segments: { Frame } = {}
	local fills: { Frame } = {}

	for i = 1, count do
		local seg = Instance.new("Frame")
		seg.Name = "Seg_" .. tostring(i)
		local scaleW = 1 / count
		local isLast = i == count
		seg.Position = UDim2.new((i - 1) * scaleW, 0, 0, 0)
		seg.Size = UDim2.new(scaleW, if isLast then 0 else -gapPx, 1, 0)
		seg.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		seg.BackgroundTransparency = 0.25
		seg.BorderSizePixel = 0
		seg.ZIndex = z
		seg.Parent = container

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = defaultColor
		fill.BorderSizePixel = 0
		fill.ZIndex = z + 1
		fill.Parent = seg

		table.insert(segments, seg)
		table.insert(fills, fill)
	end

	local currentColor = defaultColor
	local function setRatio(ratio: number, fillColor: Color3?)
		local clamped = math.clamp(ratio, 0.0, 1.0)
		if fillColor then
			currentColor = fillColor
		end
		local scaled = clamped * count
		for i = 1, count do
			local segFill = math.clamp(scaled - (i - 1), 0.0, 1.0)
			local f = fills[i]
			f.Size = UDim2.fromScale(segFill, 1)
			f.BackgroundColor3 = currentColor
			f.Visible = segFill > 0.005
		end
	end

	return {
		Container = container,
		Segments = segments,
		Fills = fills,
		SetRatio = setRatio,
	}
end

function ShdUiTheme.TweenOpacity(guiObj: GuiObject, targetBgAlpha: number)
	TweenService:Create(guiObj, ShdUiTheme.Tweens.FastOut, {
		BackgroundTransparency = targetBgAlpha,
	}):Play()
end

return ShdUiTheme
