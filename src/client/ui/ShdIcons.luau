--!strict
-- The only icon set of the game: one 24 unit grid, one line weight, square joints.
-- Drawn with Path2D, so there is nothing to upload and every icon can be recoloured live.

local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))

local ShdIcons = {}

-- l = open line, p = closed outline, e = ellipse (cx, cy, rx, ry), a = arc (cx, cy, r, fromDeg, toDeg), d = solid square (cx, cy, size)
type Op = { any }

local GRID = 24
local KAPPA = 0.5523

local KINDS: { [string]: { Op } } = {
	-- Combat actions
	Blade = { { "l", 20, 4, 4, 20 }, { "l", 5.5, 12.5, 11.5, 18.5 } },
	Hammer = { { "p", 12, 3, 21, 12, 17, 16, 8, 7 }, { "l", 12.5, 11.5, 4, 20 } },
	Bolt = { { "p", 13, 3, 6, 13, 12, 13, 11, 21, 18, 10, 12, 10 } },
	Bullet = { { "p", 12, 3, 16, 9, 16, 21, 8, 21, 8, 9 }, { "l", 8, 16, 16, 16 } },
	Ammo = { { "p", 8, 4, 11, 9, 11, 20, 5, 20, 5, 9 }, { "p", 16, 4, 19, 9, 19, 20, 13, 20, 13, 9 } },
	Reticle = {
		{ "e", 12, 12, 6.5, 6.5 },
		{ "l", 12, 2, 12, 7 },
		{ "l", 12, 17, 12, 22 },
		{ "l", 2, 12, 7, 12 },
		{ "l", 17, 12, 22, 12 },
		{ "d", 12, 12, 3 },
	},
	Lock = {
		{ "l", 4, 9, 4, 4, 9, 4 },
		{ "l", 15, 4, 20, 4, 20, 9 },
		{ "l", 20, 15, 20, 20, 15, 20 },
		{ "l", 9, 20, 4, 20, 4, 15 },
		{ "d", 12, 12, 5 },
	},
	Close = { { "l", 5, 5, 19, 19 }, { "l", 19, 5, 5, 19 } },
	Plus = { { "l", 12, 5, 12, 19 }, { "l", 5, 12, 19, 12 } },
	Minus = { { "l", 5, 12, 19, 12 } },
	Fit = { { "l", 4, 9, 4, 4, 9, 4 }, { "l", 15, 4, 20, 4, 20, 9 }, { "l", 20, 15, 20, 20, 15, 20 }, { "l", 9, 20, 4, 20, 4, 15 } },
	Shield = { { "p", 12, 3, 20, 6, 20, 12, 12, 21, 4, 12, 4, 6 }, { "l", 8, 11, 11, 14, 16, 8.5 } },
	Parry = { { "p", 12, 3, 20, 6, 20, 12, 12, 21, 4, 12, 4, 6 }, { "l", 15, 7, 9, 15 } },
	Reload = { { "a", 12, 12.5, 7.5, -50, 240 }, { "l", 17.5, 2.5, 17.5, 7.5, 12.5, 7.5 } },
	Dodge = { { "l", 4, 5, 11, 12, 4, 19 }, { "l", 12, 5, 19, 12, 12, 19 } },
	Grenade = { { "e", 11, 14.5, 6.5, 6.5 }, { "l", 8.5, 8, 8.5, 4, 14, 4, 19, 9 } },
	Acid = { { "p", 12, 3, 18, 12, 18, 16.5, 14.5, 21, 9.5, 21, 6, 16.5, 6, 12 }, { "l", 9.5, 15, 12, 17.5 } },
	Decoy = { { "p", 4, 9, 8, 9, 13, 4, 13, 20, 8, 15, 4, 15 }, { "a", 13, 12, 4, -55, 55 }, { "a", 13, 12, 8, -50, 50 } },
	Radar = { { "e", 12, 12, 9, 9 }, { "e", 12, 12, 4, 4 }, { "l", 12, 12, 18, 6 } },
	Gyro = { { "p", 7, 3, 17, 3, 17, 21, 7, 21 }, { "l", 2, 9, 2, 15 }, { "l", 22, 9, 22, 15 } },
	Jump = { { "l", 4, 13, 12, 5, 20, 13 }, { "l", 5, 19, 19, 19 } },
	Stand = { { "e", 12, 4.5, 2, 2 }, { "l", 12, 8, 12, 14 }, { "l", 7, 21, 12, 14, 17, 21 }, { "l", 7, 10.5, 17, 10.5 } },
	Crouch = { { "e", 15, 5, 2, 2 }, { "l", 14, 9, 8, 12, 14, 15, 10, 21 }, { "l", 12, 11, 18, 13 } },
	Prone = { { "e", 19, 12, 2, 2 }, { "l", 15, 15, 9, 15, 3, 18 }, { "l", 14, 15, 18, 18 } },

	-- Navigation
	Menu = { { "l", 4, 6, 20, 6 }, { "l", 4, 12, 20, 12 }, { "l", 4, 18, 14, 18 } },
	Map = { { "p", 3, 6, 9, 4, 15, 6, 21, 4, 21, 18, 15, 20, 9, 18, 3, 20 }, { "l", 9, 4, 9, 18 }, { "l", 15, 6, 15, 20 } },
	Bag = { { "p", 5, 10, 8, 6, 16, 6, 19, 10, 19, 21, 5, 21 }, { "l", 9.5, 6, 9.5, 3, 14.5, 3, 14.5, 6 }, { "l", 9, 14, 15, 14 } },
	Armor = { { "p", 8, 3, 10, 6, 14, 6, 16, 3, 20, 6, 18, 11, 18, 21, 6, 21, 6, 11, 4, 6 }, { "l", 12, 11, 12, 21 } },
	ArmorHead = { { "a", 12, 13, 8, 180, 360 }, { "l", 4, 13, 4, 19, 8, 19, 8, 14, 16, 14, 16, 19, 20, 19, 20, 13 } },
	ArmorChest = { { "p", 8, 3, 10, 6, 14, 6, 16, 3, 20, 6, 18, 11, 18, 21, 6, 21, 6, 11, 4, 6 }, { "l", 12, 11, 12, 21 } },
	ArmorArms = { { "p", 7, 3, 17, 3, 15.5, 13, 18, 16, 16, 21, 8, 21, 6, 16, 8.5, 13 }, { "l", 8.5, 13, 15.5, 13 } },
	ArmorLegs = { { "p", 8, 3, 16, 3, 15, 15, 19, 18, 19, 21, 8, 21 }, { "l", 8, 9, 15.5, 9 } },
	Stats = { { "l", 5, 20, 5, 13 }, { "l", 12, 20, 12, 4 }, { "l", 19, 20, 19, 9 } },
	Star = { { "p", 12, 3, 14.6, 9, 21, 9.6, 16.2, 13.8, 17.6, 20.4, 12, 17, 6.4, 20.4, 7.8, 13.8, 3, 9.6, 9.4, 9 } },
	Squad = {
		{ "e", 9, 8, 3, 3 },
		{ "l", 3, 20, 5, 14.5, 13, 14.5, 15, 20 },
		{ "a", 16, 8, 3, -90, 90 },
		{ "l", 17, 14.5, 19, 14.5, 21, 20 },
	},
	Settings = { { "p", 12, 2.5, 20.2, 7.2, 20.2, 16.8, 12, 21.5, 3.8, 16.8, 3.8, 7.2 }, { "e", 12, 12, 3.2, 3.2 } },
	Up = { { "l", 5, 15, 12, 8, 19, 15 } },
	Down = { { "l", 5, 9, 12, 16, 19, 9 } },
	Left = { { "l", 15, 5, 8, 12, 15, 19 } },
	Right = { { "l", 9, 5, 16, 12, 9, 19 } },
	Info = { { "e", 12, 12, 9, 9 }, { "l", 12, 11, 12, 17 }, { "d", 12, 7.5, 2.4 } },
	Swap = { { "l", 15, 3, 20, 8, 4, 8 }, { "l", 9, 21, 4, 16, 20, 16 } },
	Torch = {
		{ "p", 2, 9.5, 11, 9.5, 15, 6, 15, 18, 11, 14.5, 2, 14.5 },
		{ "l", 18, 12, 22, 12 },
		{ "l", 18, 7, 21, 5 },
		{ "l", 18, 17, 21, 19 },
	},
	Dev = { { "l", 8, 6, 2, 12, 8, 18 }, { "l", 16, 6, 22, 12, 16, 18 }, { "l", 14, 4, 10, 20 } },
	Drop = { { "l", 12, 3, 12, 14 }, { "l", 7, 9.5, 12, 14.5, 17, 9.5 }, { "l", 4, 15, 4, 20, 20, 20, 20, 15 } },
	Check = { { "l", 4, 12, 10, 18, 20, 6 } },
	Warning = { { "p", 12, 3, 22, 20, 2, 20 }, { "l", 12, 9, 12, 14 }, { "d", 12, 17, 2.2 } },
	Timer = { { "e", 12, 12, 9, 9 }, { "l", 12, 7, 12, 12, 15.5, 14.5 } },
	Eye = { { "p", 2, 12, 7, 6.5, 17, 6.5, 22, 12, 17, 17.5, 7, 17.5 }, { "e", 12, 12, 2.6, 2.6 } },
	Hidden = { { "p", 2, 12, 7, 6.5, 17, 6.5, 22, 12, 17, 17.5, 7, 17.5 }, { "l", 5, 20, 19, 4 } },

	-- Medical
	Cross = { { "p", 9, 3, 15, 3, 15, 9, 21, 9, 21, 15, 15, 15, 15, 21, 9, 21, 9, 15, 3, 15, 3, 9, 9, 9 } },
	Bandage = { { "p", 3, 15, 15, 3, 21, 9, 9, 21 }, { "d", 10.5, 13.5, 2 }, { "d", 13.5, 10.5, 2 } },
	Splint = { { "l", 8.5, 3, 8.5, 21 }, { "l", 15.5, 3, 15.5, 21 }, { "l", 5, 8, 19, 8 }, { "l", 5, 16, 19, 16 } },
	Medkit = {
		{ "p", 3, 8, 21, 8, 21, 20, 3, 20 },
		{ "l", 8.5, 8, 8.5, 4, 15.5, 4, 15.5, 8 },
		{ "l", 12, 11, 12, 17 },
		{ "l", 9, 14, 15, 14 },
	},

	-- Places and mastery nodes
	Home = { { "l", 3, 12, 12, 4, 21, 12 }, { "l", 6, 10, 6, 20, 18, 20, 18, 10 } },
	Gate = { { "l", 4, 21, 4, 4, 20, 4, 20, 21 }, { "l", 12, 4, 12, 21 }, { "l", 4, 12, 20, 12 } },
	Anvil = { { "p", 2, 7, 21, 7, 21, 10, 15, 12, 15, 15, 18, 20, 6, 20, 9, 15, 9, 12, 5, 11 } },
	Pistol = { { "p", 3, 7, 21, 7, 21, 11, 13, 11, 12, 14, 9, 14, 8, 20, 3.5, 20, 5, 11, 3, 11 } },
	Coin = { { "e", 12, 12, 9, 9 }, { "p", 12, 7.5, 15.5, 12, 12, 16.5, 8.5, 12 } },
	Skull = {
		{ "p", 7, 3, 17, 3, 21, 8, 21, 12, 16.5, 16, 16.5, 21, 7.5, 21, 7.5, 16, 3, 12, 3, 8 },
		{ "d", 8.5, 10.5, 3.2 },
		{ "d", 15.5, 10.5, 3.2 },
	},
	Swords = { { "l", 4, 4, 20, 20 }, { "l", 20, 4, 4, 20 }, { "l", 4, 15, 9, 20 }, { "l", 20, 15, 15, 20 } },
	Flag = { { "l", 5, 3, 5, 21 }, { "l", 5, 4, 19, 4, 15.5, 8.5, 19, 13, 5, 13 } },
	Objective = { { "p", 12, 2.5, 21.5, 12, 12, 21.5, 2.5, 12 }, { "d", 12, 12, 4 } },
	Pin = { { "p", 12, 22, 5, 12, 5, 7, 9, 3, 15, 3, 19, 7, 19, 12 }, { "d", 12, 9.5, 4 } },
	Crown = { { "p", 4, 19, 4, 6, 8.5, 12, 12, 4, 15.5, 12, 20, 6, 20, 19 } },
	Gem = { { "p", 7, 4, 17, 4, 22, 10, 12, 21, 2, 10 }, { "l", 2, 10, 22, 10 } },
	Flame = { { "p", 12, 2, 18, 10, 18.5, 15, 15, 21, 9, 21, 5.5, 15, 7.5, 9.5, 10.5, 12 } },
	Recycle = { { "l", 8.5, 9.5, 12, 3.5, 15.5, 9.5 }, { "l", 17.5, 13, 21, 19.5, 14, 19.5 }, { "l", 10, 19.5, 3, 19.5, 6.5, 13 } },
}

-- Names used by older callers
local ALIASES: { [string]: string } = {
	Atk = "Blade",
	Fire = "Bullet",
	Skill = "Bolt",
	Heavy = "Hammer",
	Ads = "Reticle",
	Steady = "Lock",
	Unlock = "Close",
	Cancel = "Close",
	Throw = "Grenade",
	Scan = "Radar",
	Stance = "Crouch",
	cross = "Cross",
	target = "Reticle",
	sword = "Blade",
	hammer = "Hammer",
	shield = "Shield",
	bolt = "Bolt",
	crown = "Crown",
	gem = "Gem",
	gear = "Settings",
	anvil = "Anvil",
	ammo = "Ammo",
	flame = "Flame",
	eye = "Eye",
	recycle = "Recycle",
	skull = "Skull",
	Clinic = "Cross",
	Ordnance = "Grenade",
	Exchange = "Coin",
	Forge = "Anvil",
	Armory = "Pistol",
	Warden = "Shield",
	Base = "Home",
	Boss = "Skull",
	Lawless = "Swords",
	Perimeter = "Flag",
	FieldMedkit = "Medkit",
	AcidVial = "Acid",
	DecoyCan = "Decoy",
	ShockBomb = "Bolt",
}

type Ink = { Paths: { Path2D }, Dots: { Frame } }
local inkByIcon: { [Frame]: Ink } = setmetatable({}, { __mode = "k" }) :: any

local function at(x: number, y: number): UDim2
	return UDim2.fromScale(x / GRID, y / GRID)
end

local function curvePoints(cx: number, cy: number, rx: number, ry: number): { Path2DControlPoint }
	local kx, ky = rx * KAPPA, ry * KAPPA
	return {
		Path2DControlPoint.new(at(cx, cy - ry), at(-kx, 0), at(kx, 0)),
		Path2DControlPoint.new(at(cx + rx, cy), at(0, -ky), at(0, ky)),
		Path2DControlPoint.new(at(cx, cy + ry), at(kx, 0), at(-kx, 0)),
		Path2DControlPoint.new(at(cx - rx, cy), at(0, ky), at(0, -ky)),
	}
end

local function arcPoints(cx: number, cy: number, r: number, fromDeg: number, toDeg: number): { Path2DControlPoint }
	local points: { Path2DControlPoint } = {}
	local steps = math.max(2, math.ceil(math.abs(toDeg - fromDeg) / 20))
	for i = 0, steps do
		local a = math.rad(fromDeg + (toDeg - fromDeg) * i / steps)
		table.insert(points, Path2DControlPoint.new(at(cx + math.cos(a) * r, cy + math.sin(a) * r)))
	end
	return points
end

local function resolve(kind: string): { Op }
	return KINDS[kind] or KINDS[ALIASES[kind] or ""] or KINDS.Objective
end

-- Centred in its parent. Move or anchor the returned frame to place it elsewhere.
function ShdIcons.Create(parent: Instance, kind: string, sizePx: number, color: Color3, zIndex: number?): Frame
	local z = zIndex or 2
	local icon = Instance.new("Frame")
	icon.Name = "ShdIcon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(sizePx, sizePx)
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.Active = false
	icon.ZIndex = z

	local ink: Ink = { Paths = {}, Dots = {} }
	local thickness = math.clamp(sizePx / 11, 1.5, 6)
	for _, op in resolve(kind) do
		local shape = op[1]
		if shape == "d" then
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = at(op[2], op[3])
			dot.Size = at(op[4], op[4])
			dot.BackgroundColor3 = color
			dot.BorderSizePixel = 0
			dot.Active = false
			dot.ZIndex = z
			dot.Parent = icon
			table.insert(ink.Dots, dot)
			continue
		end
		local path = Instance.new("Path2D")
		path.Color3 = color
		path.Thickness = thickness
		path.ZIndex = z
		path.Closed = shape == "p" or shape == "e"
		path.Parent = icon
		if shape == "e" then
			path:SetControlPoints(curvePoints(op[2], op[3], op[4], op[5]))
		elseif shape == "a" then
			path:SetControlPoints(arcPoints(op[2], op[3], op[4], op[5], op[6]))
		else
			local points: { Path2DControlPoint } = {}
			for i = 2, #op, 2 do
				table.insert(points, Path2DControlPoint.new(at(op[i], op[i + 1])))
			end
			path:SetControlPoints(points)
		end
		table.insert(ink.Paths, path)
	end
	inkByIcon[icon] = ink
	icon.Parent = parent
	return icon
end

function ShdIcons.SetColor(icon: Frame, color: Color3)
	local ink = inkByIcon[icon]
	if not ink then
		return
	end
	for _, path in ink.Paths do
		path.Color3 = color
	end
	for _, dot in ink.Dots do
		dot.BackgroundColor3 = color
	end
end

function ShdIcons.SetTransparency(icon: Frame, transparency: number)
	local ink = inkByIcon[icon]
	if not ink then
		return
	end
	for _, path in ink.Paths do
		-- Scripts may not write Path2D.Transparency, so a line is either shown or hidden. Use SetColor to dim one.
		path.Visible = transparency < 0.5
	end
	for _, dot in ink.Dots do
		dot.BackgroundTransparency = transparency
	end
end

-- Icon on top, short caption below: the face of every touch button
function ShdIcons.Decorate(button: TextButton, kind: string, caption: string, color: Color3, iconPx: number?): (Frame, TextLabel)
	button.Text = ""
	local icon = ShdIcons.Create(button, kind, iconPx or 20, color, button.ZIndex + 1)
	icon.Position = UDim2.fromScale(0.5, 0.39)
	local lbl = Instance.new("TextLabel")
	lbl.Name = "SubLabel"
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, -4)
	lbl.Size = UDim2.new(1, -4, 0, 11)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = ShdUiTheme.Fonts.Bold
	lbl.TextSize = 11
	lbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Text = caption
	lbl.Active = false
	lbl.ZIndex = button.ZIndex + 1
	lbl.Parent = button
	ShdUiTheme.StyleHoloText(lbl, 0.6)
	return icon, lbl
end

-- For contact sheets and tests
function ShdIcons.ListKinds(): { string }
	local names: { string } = {}
	for name in KINDS do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

return ShdIcons
