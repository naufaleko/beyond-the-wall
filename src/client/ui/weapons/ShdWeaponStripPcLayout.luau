--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local PcHudLayout = require(script.Parent.Parent:WaitForChild("PcHudLayout"))
local WeaponsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponsController"):WaitForChild("Config"))

export type WeaponLayoutSlot = {
	Slot: number,
	WeaponId: string,
	ShortCode: string,
	IsEquipped: boolean,
	IsMelee: boolean,
	AmmoInMag: number,
	MagSize: number,
	AmmoReserve: number,
	IsReloading: boolean,
}

export type WeaponStripLayout = {
	Gui: ScreenGui,
	Refresh: (self: WeaponStripLayout, snaps: { WeaponLayoutSlot }, activeSnap: WeaponLayoutSlot?) -> (),
	SetVisible: (self: WeaponStripLayout, visible: boolean) -> (),
	Destroy: (self: WeaponStripLayout) -> (),
}

export type WeaponStripLayoutCallbacks = {
	OnQuickCycle: () -> (),
	OnEquipSlot: (slotNumber: number) -> (),
}

type FixedSlotTile = {
	Button: TextButton,
	TopBar: Frame,
	Stroke: UIStroke,
	KeyLbl: TextLabel,
	GlyphHolder: Frame,
	Glyph: Frame?,
	CodeLbl: TextLabel,
	EmptyTag: TextLabel,
	LastWeaponId: string,
}

local ShdWeaponStripPcLayout = {}

local SEGMENT_COUNT = 8
local HERO_W = PcHudLayout.ColumnWidth
local HERO_H = 72
local SLOT_W = 46
local SLOT_H = 46
local SLOT_GAP = 4

-- Bottom-right weapon cluster: the active weapon with a large round count, and under it
-- slots 1..6, which never change place. Special melee weapons swap the rounds for combo pips.
function ShdWeaponStripPcLayout.Create(
	playerGui: Instance,
	maxSlots: number,
	callbacks: WeaponStripLayoutCallbacks
): (WeaponStripLayout, { RBXScriptConnection })
	local localPlayer = Players.LocalPlayer
	local conns: { RBXScriptConnection } = {}
	local slotCount = math.max(1, maxSlots)

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShdWeaponSelectorGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 14
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true
	gui.Parent = playerGui
	PcHudLayout.BindScale(gui)

	local dock = Instance.new("Frame")
	dock.Name = "SplitFocusWeaponDock"
	dock.AnchorPoint = Vector2.new(1, 1)
	dock.Position = UDim2.new(1, -PcHudLayout.Margin, 1, -PcHudLayout.Margin)
	dock.Size = UDim2.fromOffset(HERO_W, PcHudLayout.WeaponDockH)
	dock.BackgroundTransparency = 1
	dock.Parent = gui

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Vertical
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	dockLayout.Padding = UDim.new(0, SLOT_GAP)
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Parent = dock

	-- Left compact Active Weapon Hero (merges WeaponHud combo pips + skill cooldown)
	local heroCard = Instance.new("Frame")
	heroCard.Name = "ActiveWeaponHero"
	heroCard.LayoutOrder = 1
	heroCard.Size = UDim2.fromOffset(HERO_W, HERO_H)
	heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	heroCard.BackgroundTransparency = 0.25
	heroCard.BorderSizePixel = 0
	heroCard.Parent = dock
	ShdUiTheme.AddCorner(heroCard, 4)

	local heroStroke = ShdUiTheme.AddStroke(heroCard, ShdUiTheme.Colors.HairlineBright, 1, 0.42)
	local heroAccent = ShdUiTheme.AddLeftAccent(heroCard, ShdUiTheme.Colors.SignalOrange, 3)

	local heroGlyphHolder = Instance.new("Frame")
	heroGlyphHolder.Position = UDim2.fromOffset(14, 12)
	heroGlyphHolder.Size = UDim2.fromOffset(24, 11)
	heroGlyphHolder.BackgroundTransparency = 1
	heroGlyphHolder.Parent = heroCard
	local heroGlyphScale = Instance.new("UIScale")
	heroGlyphScale.Scale = 1.5
	heroGlyphScale.Parent = heroGlyphHolder
	local heroGlyph: Frame? = nil
	local lastHeroWeaponId = ""

	local heroName = Instance.new("TextLabel")
	heroName.Name = "WeaponName"
	heroName.Position = UDim2.fromOffset(58, 9)
	heroName.Size = UDim2.new(1, -176, 0, 20)
	heroName.BackgroundTransparency = 1
	heroName.FontFace = ShdUiTheme.Fonts.Heavy
	heroName.TextSize = 17
	heroName.TextXAlignment = Enum.TextXAlignment.Left
	heroName.TextTruncate = Enum.TextTruncate.AtEnd
	heroName.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroName.Text = "UNARMED"
	heroName.Parent = heroCard

	local heroReadout = Instance.new("TextLabel")
	heroReadout.Name = "WeaponReadout"
	heroReadout.AnchorPoint = Vector2.new(1, 0)
	heroReadout.Position = UDim2.new(1, -56, 0, 6)
	heroReadout.Size = UDim2.fromOffset(110, 42)
	heroReadout.BackgroundTransparency = 1
	heroReadout.FontFace = ShdUiTheme.Fonts.Heavy
	heroReadout.TextSize = 40
	heroReadout.TextXAlignment = Enum.TextXAlignment.Right
	heroReadout.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroReadout.Text = "--"
	heroReadout.Parent = heroCard

	local heroReserve = Instance.new("TextLabel")
	heroReserve.Name = "WeaponReserve"
	heroReserve.AnchorPoint = Vector2.new(1, 0)
	heroReserve.Position = UDim2.new(1, -12, 0, 22)
	heroReserve.Size = UDim2.fromOffset(42, 22)
	heroReserve.BackgroundTransparency = 1
	heroReserve.FontFace = ShdUiTheme.Fonts.Mono
	heroReserve.TextSize = 20
	heroReserve.TextXAlignment = Enum.TextXAlignment.Right
	heroReserve.TextColor3 = ShdUiTheme.Colors.TextSecondary
	heroReserve.Text = ""
	heroReserve.Parent = heroCard

	-- Words take the small size on the right edge, numbers the large one beside the reserve
	local function setReadout(main: string, reserve: string?, color: Color3)
		local isWord = reserve == nil
		heroReadout.Text = main
		heroReadout.TextSize = if isWord then 20 else 40
		heroReadout.Position = UDim2.new(1, if isWord then -12 else -56, 0, if isWord then 0 else 6)
		heroReadout.TextColor3 = color
		heroReserve.Text = reserve or ""
	end

	-- 3 Combo Diamonds (visible when special melee weapon is active)
	local comboRow = Instance.new("Frame")
	comboRow.Name = "ComboPips"
	comboRow.AnchorPoint = Vector2.new(1, 0)
	comboRow.Position = UDim2.new(1, -14, 0, 20)
	comboRow.Size = UDim2.fromOffset(66, 18)
	comboRow.BackgroundTransparency = 1
	comboRow.Visible = false
	comboRow.Parent = heroCard
	local comboPips: { Frame } = {}
	for i = 1, 3 do
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = UDim2.fromOffset((i - 1) * 23 + 10, 9)
		p.Size = UDim2.fromOffset(12, 12)
		p.Rotation = 45
		p.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		p.BorderSizePixel = 0
		p.Parent = comboRow
		ShdUiTheme.AddStroke(p, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		comboPips[i] = p
	end

	-- Ammo segments (for firearms)
	local segRow = Instance.new("Frame")
	segRow.Name = "AmmoSegments"
	segRow.Position = UDim2.fromOffset(14, 58)
	segRow.Size = UDim2.new(1, -26, 0, 5)
	segRow.BackgroundTransparency = 1
	segRow.Parent = heroCard

	local segLayout = Instance.new("UIListLayout")
	segLayout.FillDirection = Enum.FillDirection.Horizontal
	segLayout.Padding = UDim.new(0, 2)
	segLayout.SortOrder = Enum.SortOrder.LayoutOrder
	segLayout.Parent = segRow

	local segments: { Frame } = {}
	for i = 1, SEGMENT_COUNT do
		local seg = Instance.new("Frame")
		seg.LayoutOrder = i
		seg.Size = UDim2.new(1 / SEGMENT_COUNT, -2, 1, 0)
		seg.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		seg.BorderSizePixel = 0
		seg.Parent = segRow
		segments[i] = seg
	end

	-- Skill cooldown bar (for special melee weapons)
	local cdTrack = Instance.new("Frame")
	cdTrack.Name = "SkillCooldownTrack"
	cdTrack.Position = UDim2.fromOffset(14, 58)
	cdTrack.Size = UDim2.new(1, -26, 0, 5)
	cdTrack.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
	cdTrack.BorderSizePixel = 0
	cdTrack.Visible = false
	cdTrack.Parent = heroCard
	local cdFill = Instance.new("Frame")
	cdFill.Size = UDim2.fromScale(1, 1)
	cdFill.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	cdFill.BorderSizePixel = 0
	cdFill.Parent = cdTrack

	local heroSub = Instance.new("TextLabel")
	heroSub.Name = "WeaponSubTag"
	heroSub.Position = UDim2.fromOffset(14, 33)
	heroSub.Size = UDim2.new(1, -124, 0, 18)
	heroSub.BackgroundTransparency = 1
	heroSub.FontFace = ShdUiTheme.Fonts.Mono
	heroSub.TextSize = 14
	heroSub.TextXAlignment = Enum.TextXAlignment.Left
	heroSub.TextTruncate = Enum.TextTruncate.AtEnd
	heroSub.TextColor3 = ShdUiTheme.Colors.TextMuted
	heroSub.Text = ""
	heroSub.Parent = heroCard

	-- Right Fixed Slot Strip (slots stay permanently in positions 1..6)
	local fixedStrip = Instance.new("Frame")
	fixedStrip.Name = "FixedWeaponStrip"
	fixedStrip.LayoutOrder = 2
	fixedStrip.AutomaticSize = Enum.AutomaticSize.X
	fixedStrip.Size = UDim2.fromOffset(0, SLOT_H)
	fixedStrip.BackgroundTransparency = 1
	fixedStrip.BorderSizePixel = 0
	fixedStrip.Parent = dock

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Padding = UDim.new(0, SLOT_GAP)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Parent = fixedStrip

	local tiles: { FixedSlotTile } = {}
	for i = 1, slotCount do
		local btn = Instance.new("TextButton")
		btn.Name = "FixedSlot_" .. tostring(i)
		btn.LayoutOrder = i
		btn.Size = UDim2.fromOffset(SLOT_W, SLOT_H)
		btn.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
		btn.BackgroundTransparency = 0.25
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Visible = false
		btn.ClipsDescendants = true
		btn.Parent = fixedStrip
		ShdUiTheme.AddCorner(btn, 3)

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(1, 0, 0, 2)
		topBar.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		topBar.BorderSizePixel = 0
		topBar.Visible = false
		topBar.Parent = btn

		local stroke = ShdUiTheme.AddStroke(btn, ShdUiTheme.Colors.Hairline, 1, 0.45)

		local keyLbl = Instance.new("TextLabel")
		keyLbl.Position = UDim2.fromOffset(4, 2)
		keyLbl.Size = UDim2.fromOffset(16, 13)
		keyLbl.BackgroundTransparency = 1
		keyLbl.FontFace = ShdUiTheme.Fonts.Mono
		keyLbl.TextSize = 13
		keyLbl.TextXAlignment = Enum.TextXAlignment.Left
		keyLbl.TextColor3 = ShdUiTheme.Colors.TextMuted
		keyLbl.Text = tostring(i)
		keyLbl.Parent = btn

		local gHolder = Instance.new("Frame")
		gHolder.AnchorPoint = Vector2.new(0.5, 0)
		gHolder.Position = UDim2.new(0.5, 2, 0, 15)
		gHolder.Size = UDim2.fromOffset(24, 11)
		gHolder.BackgroundTransparency = 1
		gHolder.Parent = btn

		local codeLbl = Instance.new("TextLabel")
		codeLbl.Position = UDim2.fromOffset(2, 30)
		codeLbl.Size = UDim2.new(1, -4, 0, 13)
		codeLbl.BackgroundTransparency = 1
		codeLbl.FontFace = ShdUiTheme.Fonts.Bold
		codeLbl.TextSize = 12
		codeLbl.TextXAlignment = Enum.TextXAlignment.Center
		codeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		codeLbl.Text = "---"
		codeLbl.Parent = btn

		local emptyTag = Instance.new("TextLabel")
		emptyTag.Position = UDim2.fromOffset(2, 30)
		emptyTag.Size = UDim2.new(1, -4, 0, 13)
		emptyTag.BackgroundTransparency = 1
		emptyTag.FontFace = ShdUiTheme.Fonts.Mono
		emptyTag.TextSize = 12
		emptyTag.TextXAlignment = Enum.TextXAlignment.Center
		emptyTag.TextColor3 = ShdUiTheme.Colors.CriticalRed
		emptyTag.Text = "EMPTY"
		emptyTag.Visible = false
		emptyTag.Parent = btn

		local capturedSlot = i
		table.insert(conns, btn.Activated:Connect(function()
			callbacks.OnEquipSlot(capturedSlot)
		end))

		tiles[i] = {
			Button = btn,
			TopBar = topBar,
			Stroke = stroke,
			KeyLbl = keyLbl,
			GlyphHolder = gHolder,
			Glyph = nil,
			CodeLbl = codeLbl,
			EmptyTag = emptyTag,
			LastWeaponId = "",
		}
	end

	-- Live special-weapon combo pips & skill cooldown updater
	local activeSpecialWeaponId: string? = nil
	table.insert(conns, RunService.RenderStepped:Connect(function()
		if not activeSpecialWeaponId then
			return
		end
		local char = localPlayer.Character
		if not char then
			return
		end
		local wCfg = WeaponsConfig.weapons[activeSpecialWeaponId]
		if not wCfg then
			return
		end
		local step = char:GetAttribute("WeaponComboStep") or 0
		for i = 1, 3 do
			local pip = comboPips[i]
			pip.BackgroundColor3 = if i <= (if typeof(step) == "number" then step else 0)
				then wCfg.primaryColor
				else ShdUiTheme.Colors.TrackDark
		end
		local readyAt = char:GetAttribute("WeaponSlamReadyAt")
		local cd = math.max(0.1, wCfg.slamCooldown or 5.0)
		if typeof(readyAt) == "number" and readyAt > os.clock() then
			local rem = readyAt - os.clock()
			cdFill.Size = UDim2.new(math.clamp(1 - rem / cd, 0, 1), 0, 1, 0)
			cdFill.BackgroundColor3 = ShdUiTheme.Colors.HairlineBright
		else
			cdFill.Size = UDim2.fromScale(1, 1)
			cdFill.BackgroundColor3 = wCfg.primaryColor or ShdUiTheme.Colors.SignalOrange
		end
	end))


	local function updateHeroGlyph(wId: string, color: Color3)
		if lastHeroWeaponId ~= wId then
			lastHeroWeaponId = wId
			if heroGlyph then
				heroGlyph:Destroy()
				heroGlyph = nil
			end
			if wId ~= "" then
				heroGlyph = ShdUiTheme.CreateWeaponGlyph(heroGlyphHolder, wId, color)
			end
		elseif heroGlyph then
			ShdUiTheme.SetWeaponGlyphColor(heroGlyph, color)
		end
	end

	local layout: WeaponStripLayout = {
		Gui = gui,
		Refresh = function(_self: WeaponStripLayout, snaps: { WeaponLayoutSlot }, activeSnap: WeaponLayoutSlot?)
			local infAmmo = localPlayer:GetAttribute("DevInfiniteAmmo") == true
			activeSpecialWeaponId = nil

			if activeSnap then
				local isMelee = activeSnap.IsMelee == true
				local isReloading = activeSnap.IsReloading == true
				local inMag = math.max(0, math.floor(activeSnap.AmmoInMag or 0))
				local magSz = math.max(1, math.floor(activeSnap.MagSize or 1))
				local reserve = math.max(0, math.floor(activeSnap.AmmoReserve or 0))
				local isEmpty = (not isMelee) and (not infAmmo) and (not isReloading) and inMag <= 0 and reserve <= 0
				local isMagDry = (not isMelee) and (not infAmmo) and (not isReloading) and inMag <= 0 and reserve > 0
				local specialCfg = WeaponsConfig.weapons[activeSnap.WeaponId]

				heroName.Text = ShdUiTheme.FormatWeaponName(activeSnap.WeaponId)
				heroName.Position = UDim2.fromOffset(58, 9)

				if specialCfg then
					activeSpecialWeaponId = activeSnap.WeaponId
					setReadout("", nil, ShdUiTheme.Colors.TextPrimary)
					comboRow.Visible = true
					segRow.Visible = false
					cdTrack.Visible = true
					heroAccent.BackgroundColor3 = specialCfg.primaryColor
					heroStroke.Color = ShdUiTheme.Colors.HairlineBright
					heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					local skillName = if specialCfg.skill then string.upper(specialCfg.skill.name) else "SKILL"
					heroSub.Text = "[V] " .. skillName
					updateHeroGlyph(activeSnap.WeaponId, specialCfg.primaryColor)
				else
					comboRow.Visible = false
					segRow.Visible = true
					cdTrack.Visible = false
					heroSub.Text = ShdUiTheme.FormatWeaponSubTag(activeSnap.WeaponId)

					local filled = SEGMENT_COUNT
					local segColor = ShdUiTheme.Colors.TextPrimary
					local glyphCol = ShdUiTheme.Colors.TextPrimary
					if isMelee then
						setReadout("MELEE", nil, ShdUiTheme.Colors.TextSecondary)
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					elseif infAmmo then
						setReadout("INF", nil, ShdUiTheme.Colors.SafeEmerald)
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
						heroStroke.Color = ShdUiTheme.Colors.SafeEmerald
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SafeBg
						segColor = ShdUiTheme.Colors.SafeEmerald
						glyphCol = ShdUiTheme.Colors.SafeEmerald
					elseif isReloading then
						setReadout("RELOADING", nil, ShdUiTheme.Colors.SignalOrange)
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.SignalOrange
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = 4
					elseif isEmpty then
						setReadout("EMPTY", nil, ShdUiTheme.Colors.CriticalRed)
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						segColor = ShdUiTheme.Colors.CriticalRed
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					elseif isMagDry then
						setReadout("0", tostring(reserve), ShdUiTheme.Colors.CriticalRed)
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						heroSub.Text = "[R] RELOAD"
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					else
						setReadout(tostring(inMag), tostring(reserve), ShdUiTheme.Colors.TextPrimary)
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = math.clamp(math.ceil((inMag / magSz) * SEGMENT_COUNT), 1, SEGMENT_COUNT)
					end
					updateHeroGlyph(activeSnap.WeaponId, glyphCol)
					for i = 1, SEGMENT_COUNT do
						segments[i].BackgroundColor3 = if i <= filled then segColor else ShdUiTheme.Colors.TrackDark
					end
				end
			else
				heroName.Text = "UNARMED"
				heroName.Position = UDim2.fromOffset(14, 9)
				setReadout("", nil, ShdUiTheme.Colors.TextMuted)
				comboRow.Visible = false
				segRow.Visible = false
				cdTrack.Visible = false
				heroSub.Text = "Press a number to draw"
				heroAccent.BackgroundColor3 = ShdUiTheme.Colors.Hairline
				heroStroke.Color = ShdUiTheme.Colors.Hairline
				heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
				updateHeroGlyph("", ShdUiTheme.Colors.TextMuted)
				for i = 1, SEGMENT_COUNT do
					segments[i].BackgroundColor3 = ShdUiTheme.Colors.TrackDark
				end
			end

			-- Fixed slots 1..N never jump or reorder when switching active weapon
			local visibleCount = 0
			for i = 1, slotCount do
				local tile = tiles[i]
				local snap = snaps[i]
				if snap then
					visibleCount += 1
					local isEq = snap.IsEquipped == true
					local isEmpty = (not snap.IsMelee) and (not infAmmo) and (not snap.IsReloading) and (snap.AmmoInMag or 0) <= 0 and (snap.AmmoReserve or 0) <= 0
					local spCfg = WeaponsConfig.weapons[snap.WeaponId]
					local accentCol = if isEmpty
						then ShdUiTheme.Colors.CriticalRed
						elseif spCfg then spCfg.primaryColor
						else ShdUiTheme.Colors.SignalOrange

					tile.Button.Visible = true
					tile.KeyLbl.Text = tostring(snap.Slot)
					tile.CodeLbl.Text = snap.ShortCode
					tile.CodeLbl.Visible = not isEmpty
					tile.TopBar.Visible = isEq or isEmpty
					tile.TopBar.BackgroundColor3 = accentCol
					tile.EmptyTag.Visible = isEmpty

					local iconColor = if isEmpty
						then ShdUiTheme.Colors.CriticalRed
						elseif isEq then accentCol
						else ShdUiTheme.Colors.TextSecondary

					if tile.LastWeaponId ~= snap.WeaponId then
						tile.LastWeaponId = snap.WeaponId
						if tile.Glyph then
							tile.Glyph:Destroy()
						end
						tile.Glyph = ShdUiTheme.CreateWeaponGlyph(tile.GlyphHolder, snap.WeaponId, iconColor)
					elseif tile.Glyph then
						ShdUiTheme.SetWeaponGlyphColor(tile.Glyph, iconColor)
					end

					if isEmpty then
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						tile.Button.BackgroundTransparency = 0.06
						tile.Stroke.Color = ShdUiTheme.Colors.CriticalRed
						tile.Stroke.Transparency = 0.08
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
						tile.KeyLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
					elseif isEq then
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
						tile.Button.BackgroundTransparency = 0.04
						tile.Stroke.Color = accentCol
						tile.Stroke.Transparency = 0.05
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
						tile.KeyLbl.TextColor3 = accentCol
					else
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						tile.Button.BackgroundTransparency = 0.25
						tile.Stroke.Color = ShdUiTheme.Colors.Hairline
						tile.Stroke.Transparency = 0.45
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
						tile.KeyLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
					end
				else
					tile.Button.Visible = false
				end
			end
			fixedStrip.Visible = visibleCount > 0
		end,
		SetVisible = function(_self: WeaponStripLayout, visible: boolean)
			if gui.Enabled ~= visible then
				gui.Enabled = visible
			end
		end,
		Destroy = function(_self: WeaponStripLayout)
			if gui.Parent then
				gui:Destroy()
			end
		end,
	}

	return layout, conns
end

return ShdWeaponStripPcLayout
