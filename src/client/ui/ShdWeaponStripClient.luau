--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local UiPlatform = require(script.Parent:WaitForChild("UiPlatform"))
local WeaponsFolder = script.Parent:WaitForChild("weapons")
local ShdWeaponStripPcLayout = require(WeaponsFolder:WaitForChild("ShdWeaponStripPcLayout"))
local WeaponsConfig = require(Shared:WaitForChild("WeaponsController"):WaitForChild("Config"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type WeaponStripOptions = {
	CanSwitchWeapon: (() -> boolean)?,
	Remotes: SurvivalRemoteBundle?,
}

export type WeaponSlotSnapshot = {
	Slot: number,
	Tool: Tool,
	WeaponId: string,
	ShortName: string,
	ShortCode: string,
	IsEquipped: boolean,
	IsMelee: boolean,
	AmmoInMag: number,
	MagSize: number,
	AmmoReserve: number,
	AmmoType: string,
	IsReloading: boolean,
}

export type ShdWeaponStripClient = {
	GetOrderedSlots: (self: ShdWeaponStripClient) -> { WeaponSlotSnapshot },
	EquipSlot: (self: ShdWeaponStripClient, slotNumber: number) -> (),
	EquipLastWeapon: (self: ShdWeaponStripClient) -> (),
	CycleNextWeapon: (self: ShdWeaponStripClient) -> (),
	MoveSlot: (self: ShdWeaponStripClient, slotNumber: number, delta: number) -> (),
	RevealTemporary: (self: ShdWeaponStripClient) -> (),
	Destroy: (self: ShdWeaponStripClient) -> (),
}

type ActiveStripLayout = {
	Refresh: (self: ActiveStripLayout, snaps: { any }, activeSnap: any) -> (),
	SetVisible: (self: ActiveStripLayout, visible: boolean) -> (),
	Destroy: (self: ActiveStripLayout) -> (),
}

type MobileSlotTile = {
	Button: TextButton,
	TopAccent: Frame,
	Stroke: UIStroke,
	GlyphHolder: Frame,
	Glyph: Frame?,
	CodeLbl: TextLabel,
	SubLbl: TextLabel,
	LastWeaponId: string,
}

local ShdWeaponStripClient = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local CANONICAL_PRIORITY: { [string]: number } = table.freeze({
	ScrapCleaverBlade = 1,
	BlockSMG = 2,
	BlockShotgun = 3,
	BlockPistol = 4,
	HeavySniper = 5,
	FrontierRifle = 6,
	TacticalHatchet = 7,
	TacticalCombatKnife = 8,
	ScrapGreatHammer = 9,
	Greatsword = 10,
	Warhammer = 11,
	Halberd = 12,
	TwinKatanas = 13,
})

local KEYCODE_TO_SLOT: { [Enum.KeyCode]: number } = table.freeze({
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
})

local MAX_SLOTS = BackpackConfig.MaxHotbarSlots

local REF_MOBILE_HEIGHT = 402.0
local MOBILE_HERO_W = 166
local MOBILE_HERO_H = 46
local MOBILE_SLOT_W = 44
local MOBILE_SLOT_H = 44
local MOBILE_SLOT_GAP = 3
local MOBILE_SEGMENTS = 8

-- Room the thumbstick and the thumb buttons need on each side of the dock
local MOBILE_THUMB_MARGIN = 165

local function computeMobileStripScale(visibleSlots: number): number
	local cam = Workspace.CurrentCamera
	local vp = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize else Vector2.new(874, REF_MOBILE_HEIGHT)
	local naturalW = MOBILE_HERO_W + 10 + visibleSlots * (MOBILE_SLOT_W + MOBILE_SLOT_GAP)
	local fitW = (vp.X - MOBILE_THUMB_MARGIN * 2) / naturalW
	return math.clamp(math.min(math.max(vp.Y / REF_MOBILE_HEIGHT, 1.0), fitW), 0.8, 1.05)
end

-- Compact Option 2 Split Focus Dock for Mobile bottom-center:
-- Merges special WeaponHud (3 combo diamonds + skill cooldown), fixed slots 1..N, and weapon silhouette icons
local function createBuiltInMobileWeaponLayout(
	playerGui: Instance,
	maxSlots: number,
	callbacks: { OnQuickCycle: () -> (), OnEquipSlot: (slotNumber: number) -> () }
): (ActiveStripLayout, { RBXScriptConnection })
	local conns: { RBXScriptConnection } = {}
	local slotCount = math.max(1, maxSlots)

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShdWeaponStripMobileHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 13
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local stripRoot = Instance.new("Frame")
	stripRoot.Name = "BottomCenterWeaponStrip"
	stripRoot.AnchorPoint = Vector2.new(0.5, 1)
	stripRoot.Position = UDim2.new(0.5, 0, 1, -10)
	stripRoot.AutomaticSize = Enum.AutomaticSize.X
	stripRoot.Size = UDim2.fromOffset(MOBILE_HERO_W, MOBILE_HERO_H)
	stripRoot.BackgroundTransparency = 1
	stripRoot.Parent = gui

	local stripScale = Instance.new("UIScale")
	stripScale.Scale = computeMobileStripScale(3)
	stripScale.Parent = stripRoot

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	listLayout.Padding = UDim.new(0, 4)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = stripRoot

	local heroCard = Instance.new("Frame")
	heroCard.Name = "ActiveWeaponHero"
	heroCard.LayoutOrder = 1
	heroCard.Size = UDim2.fromOffset(MOBILE_HERO_W, MOBILE_HERO_H)
	heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	heroCard.BackgroundTransparency = 0.14
	heroCard.BorderSizePixel = 0
	heroCard.Parent = stripRoot
	ShdUiTheme.AddCorner(heroCard, 4)
	local heroStroke = ShdUiTheme.AddStroke(heroCard, ShdUiTheme.Colors.HairlineBright, 1, 0.45)
	local heroAccent = ShdUiTheme.AddLeftAccent(heroCard, ShdUiTheme.Colors.SignalOrange, 3)

	local heroGlyphHolder = Instance.new("Frame")
	heroGlyphHolder.Position = UDim2.fromOffset(7, 5)
	heroGlyphHolder.Size = UDim2.fromOffset(24, 11)
	heroGlyphHolder.BackgroundTransparency = 1
	heroGlyphHolder.Parent = heroCard
	local heroGlyph: Frame? = nil
	local lastHeroWeaponId = ""

	local heroName = Instance.new("TextLabel")
	heroName.Position = UDim2.fromOffset(33, 3)
	heroName.Size = UDim2.new(1, -86, 0, 14)
	heroName.BackgroundTransparency = 1
	heroName.FontFace = ShdUiTheme.Fonts.Heavy
	heroName.TextSize = 13
	heroName.TextXAlignment = Enum.TextXAlignment.Left
	heroName.TextTruncate = Enum.TextTruncate.AtEnd
	heroName.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroName.Text = "UNARMED"
	heroName.Parent = heroCard

	local heroReadout = Instance.new("TextLabel")
	heroReadout.AnchorPoint = Vector2.new(1, 0)
	heroReadout.Position = UDim2.new(1, -6, 0, 3)
	heroReadout.Size = UDim2.fromOffset(50, 14)
	heroReadout.BackgroundTransparency = 1
	heroReadout.FontFace = ShdUiTheme.Fonts.Mono
	heroReadout.TextSize = 13
	heroReadout.TextXAlignment = Enum.TextXAlignment.Right
	heroReadout.TextColor3 = ShdUiTheme.Colors.TextPrimary
	heroReadout.Text = "--"
	heroReadout.Parent = heroCard

	local comboRow = Instance.new("Frame")
	comboRow.Name = "ComboPips"
	comboRow.AnchorPoint = Vector2.new(1, 0)
	comboRow.Position = UDim2.new(1, -6, 0, 5)
	comboRow.Size = UDim2.fromOffset(36, 10)
	comboRow.BackgroundTransparency = 1
	comboRow.Visible = false
	comboRow.Parent = heroCard
	local comboPips: { Frame } = {}
	for i = 1, 3 do
		local p = Instance.new("Frame")
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = UDim2.fromOffset((i - 1) * 12 + 5, 5)
		p.Size = UDim2.fromOffset(7, 7)
		p.Rotation = 45
		p.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		p.BorderSizePixel = 0
		p.Parent = comboRow
		ShdUiTheme.AddStroke(p, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		comboPips[i] = p
	end

	local segRow = Instance.new("Frame")
	segRow.Position = UDim2.fromOffset(7, 22)
	segRow.Size = UDim2.new(1, -13, 0, 4)
	segRow.BackgroundTransparency = 1
	segRow.Parent = heroCard
	local segLayout = Instance.new("UIListLayout")
	segLayout.FillDirection = Enum.FillDirection.Horizontal
	segLayout.Padding = UDim.new(0, 2)
	segLayout.SortOrder = Enum.SortOrder.LayoutOrder
	segLayout.Parent = segRow
	local segs: { Frame } = {}
	for i = 1, MOBILE_SEGMENTS do
		local s = Instance.new("Frame")
		s.LayoutOrder = i
		s.Size = UDim2.new(1 / MOBILE_SEGMENTS, -2, 1, 0)
		s.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
		s.BorderSizePixel = 0
		s.Parent = segRow
		segs[i] = s
	end

	local cdTrack = Instance.new("Frame")
	cdTrack.Name = "SkillCooldownTrack"
	cdTrack.Position = UDim2.fromOffset(7, 22)
	cdTrack.Size = UDim2.new(1, -13, 0, 4)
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
	heroSub.Position = UDim2.fromOffset(7, 30)
	heroSub.Size = UDim2.new(1, -13, 0, 11)
	heroSub.BackgroundTransparency = 1
	heroSub.FontFace = ShdUiTheme.Fonts.Mono
	heroSub.TextSize = 12
	heroSub.TextXAlignment = Enum.TextXAlignment.Left
	heroSub.TextTruncate = Enum.TextTruncate.AtEnd
	heroSub.TextColor3 = ShdUiTheme.Colors.TextMuted
	heroSub.Text = ""
	heroSub.Parent = heroCard

	local fixedStrip = Instance.new("Frame")
	fixedStrip.Name = "FixedWeaponStrip"
	fixedStrip.LayoutOrder = 2
	fixedStrip.AutomaticSize = Enum.AutomaticSize.X
	fixedStrip.Size = UDim2.fromOffset(0, MOBILE_SLOT_H + 6)
	fixedStrip.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	fixedStrip.BackgroundTransparency = 0.22
	fixedStrip.BorderSizePixel = 0
	fixedStrip.Parent = stripRoot
	ShdUiTheme.AddCorner(fixedStrip, 4)
	ShdUiTheme.AddStroke(fixedStrip, ShdUiTheme.Colors.Hairline, 1, 0.5)
	local rPad = Instance.new("UIPadding")
	rPad.PaddingLeft = UDim.new(0, 3)
	rPad.PaddingRight = UDim.new(0, 3)
	rPad.PaddingTop = UDim.new(0, 3)
	rPad.PaddingBottom = UDim.new(0, 3)
	rPad.Parent = fixedStrip
	local rLayout = Instance.new("UIListLayout")
	rLayout.FillDirection = Enum.FillDirection.Horizontal
	rLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rLayout.Padding = UDim.new(0, MOBILE_SLOT_GAP)
	rLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rLayout.Parent = fixedStrip

	local tiles: { MobileSlotTile } = {}
	for slotIdx = 1, slotCount do
		local btn = Instance.new("TextButton")
		btn.Name = "WeaponSlot_" .. tostring(slotIdx)
		btn.Size = UDim2.fromOffset(MOBILE_SLOT_W, MOBILE_SLOT_H)
		btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		btn.BackgroundTransparency = 0.22
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = slotIdx
		btn.Visible = false
		btn.ClipsDescendants = true
		btn.Parent = fixedStrip
		ShdUiTheme.AddCorner(btn, 3)

		local stroke = ShdUiTheme.AddStroke(btn, ShdUiTheme.Colors.Hairline, 1, 0.42)

		local topAccent = Instance.new("Frame")
		topAccent.Size = UDim2.new(1, 0, 0, 2)
		topAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		topAccent.BorderSizePixel = 0
		topAccent.Visible = false
		topAccent.Parent = btn

		local gHolder = Instance.new("Frame")
		gHolder.AnchorPoint = Vector2.new(0.5, 0)
		gHolder.Position = UDim2.new(0.5, 0, 0, 6)
		gHolder.Size = UDim2.fromOffset(24, 11)
		gHolder.BackgroundTransparency = 1
		gHolder.Parent = btn

		local codeLbl = Instance.new("TextLabel")
		codeLbl.Position = UDim2.fromOffset(2, 17)
		codeLbl.Size = UDim2.new(1, -4, 0, 14)
		codeLbl.BackgroundTransparency = 1
		codeLbl.FontFace = ShdUiTheme.Fonts.Bold
		codeLbl.TextSize = 12
		codeLbl.TextXAlignment = Enum.TextXAlignment.Center
		codeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		codeLbl.Text = "--"
		codeLbl.Parent = btn

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(2, 29)
		subLbl.Size = UDim2.new(1, -4, 0, 14)
		subLbl.BackgroundTransparency = 1
		subLbl.FontFace = ShdUiTheme.Fonts.Mono
		subLbl.TextSize = 12
		subLbl.TextXAlignment = Enum.TextXAlignment.Center
		subLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
		subLbl.Text = "EMPTY"
		subLbl.Visible = false
		subLbl.Parent = btn

		local capturedSlot = slotIdx
		table.insert(conns, btn.Activated:Connect(function()
			callbacks.OnEquipSlot(capturedSlot)
		end))

		tiles[slotIdx] = {
			Button = btn,
			TopAccent = topAccent,
			Stroke = stroke,
			GlyphHolder = gHolder,
			Glyph = nil,
			CodeLbl = codeLbl,
			SubLbl = subLbl,
			LastWeaponId = "",
		}
	end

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
			comboPips[i].BackgroundColor3 = if i <= (if typeof(step) == "number" then step else 0)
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

	local function refreshStripScale()
		local visibleSlots = 0
		for _, tile in tiles do
			if tile.Button.Visible then
				visibleSlots += 1
			end
		end
		stripScale.Scale = computeMobileStripScale(visibleSlots)
	end
	for _, tile in tiles do
		table.insert(conns, tile.Button:GetPropertyChangedSignal("Visible"):Connect(refreshStripScale))
	end

	local camConn: RBXScriptConnection? = nil
	local function bindViewportScale(cam: Camera?)
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		refreshStripScale()
		if cam then
			local c = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshStripScale)
			camConn = c
			table.insert(conns, c)
		end
	end
	bindViewportScale(Workspace.CurrentCamera)
	table.insert(conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindViewportScale(Workspace.CurrentCamera)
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

	local handle: ActiveStripLayout = {
		Refresh = function(_self: ActiveStripLayout, snaps: { any }, activeSnap: any)
			local infAmmo = localPlayer:GetAttribute("DevInfiniteAmmo") == true
			activeSpecialWeaponId = nil

			if activeSnap then
				local isMelee = activeSnap.IsMelee == true
				local reloading = activeSnap.IsReloading == true
				local inMag = math.max(0, math.floor(activeSnap.AmmoInMag or 0))
				local magSz = math.max(1, math.floor(activeSnap.MagSize or 1))
				local reserve = math.max(0, math.floor(activeSnap.AmmoReserve or 0))
				local isEmpty = (not isMelee) and (not infAmmo) and (not reloading) and inMag <= 0 and reserve <= 0
				local isMagDry = (not isMelee) and (not infAmmo) and (not reloading) and inMag <= 0 and reserve > 0
				local spCfg = WeaponsConfig.weapons[activeSnap.WeaponId]

				heroName.Text = ShdUiTheme.FormatWeaponName(activeSnap.WeaponId)

				if spCfg then
					activeSpecialWeaponId = activeSnap.WeaponId
					heroReadout.Visible = false
					comboRow.Visible = true
					segRow.Visible = false
					cdTrack.Visible = true
					heroAccent.BackgroundColor3 = spCfg.primaryColor
					heroStroke.Color = ShdUiTheme.Colors.HairlineBright
					heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					local skillName = if spCfg.skill then spCfg.skill.name else "Ready"
					local holdSkill = spCfg.skill ~= nil and spCfg.skill.kind == "solarWave"
					heroSub.Text = (if holdSkill then "Hold skill: " else "Skill: ") .. skillName
					updateHeroGlyph(activeSnap.WeaponId, spCfg.primaryColor)
				else
					heroReadout.Visible = true
					comboRow.Visible = false
					segRow.Visible = true
					cdTrack.Visible = false
					heroSub.Text = ShdUiTheme.FormatWeaponSubTag(activeSnap.WeaponId)

					local filled = MOBILE_SEGMENTS
					local segColor = ShdUiTheme.Colors.SignalOrange
					local glyphCol = ShdUiTheme.Colors.TextPrimary
					if isMelee then
						heroReadout.Text = "MELEE"
						heroReadout.TextColor3 = ShdUiTheme.Colors.TextSecondary
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
					elseif infAmmo then
						heroReadout.Text = "INF"
						heroReadout.TextColor3 = ShdUiTheme.Colors.SafeEmerald
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
						heroStroke.Color = ShdUiTheme.Colors.SafeEmerald
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SafeBg
						segColor = ShdUiTheme.Colors.SafeEmerald
						glyphCol = ShdUiTheme.Colors.SafeEmerald
					elseif reloading then
						heroReadout.Text = "Reload"
						heroReadout.TextColor3 = ShdUiTheme.Colors.SignalOrange
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.SignalOrange
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = 4
					elseif isEmpty then
						heroReadout.Text = "EMPTY"
						heroReadout.TextColor3 = ShdUiTheme.Colors.CriticalRed
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						segColor = ShdUiTheme.Colors.CriticalRed
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					elseif isMagDry then
						heroReadout.Text = string.format("00/%02d", reserve)
						heroReadout.TextColor3 = ShdUiTheme.Colors.CriticalRed
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
						heroStroke.Color = ShdUiTheme.Colors.CriticalRed
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						glyphCol = ShdUiTheme.Colors.CriticalRed
						filled = 0
					else
						heroReadout.Text = string.format("%02d/%02d", inMag, reserve)
						heroReadout.TextColor3 = ShdUiTheme.Colors.TextPrimary
						heroAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
						heroStroke.Color = ShdUiTheme.Colors.HairlineBright
						heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
						filled = math.clamp(math.ceil((inMag / magSz) * MOBILE_SEGMENTS), 1, MOBILE_SEGMENTS)
					end
					updateHeroGlyph(activeSnap.WeaponId, glyphCol)
					for i = 1, MOBILE_SEGMENTS do
						segs[i].BackgroundColor3 = if i <= filled then segColor else ShdUiTheme.Colors.TrackDark
					end
				end
			else
				heroName.Text = "UNARMED"
				heroReadout.Visible = true
				heroReadout.Text = "--"
				heroReadout.TextColor3 = ShdUiTheme.Colors.TextMuted
				comboRow.Visible = false
				segRow.Visible = true
				cdTrack.Visible = false
				heroSub.Text = ""
				heroAccent.BackgroundColor3 = ShdUiTheme.Colors.Hairline
				heroStroke.Color = ShdUiTheme.Colors.Hairline
				heroCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
				updateHeroGlyph("", ShdUiTheme.Colors.TextMuted)
				for i = 1, MOBILE_SEGMENTS do
					segs[i].BackgroundColor3 = ShdUiTheme.Colors.TrackDark
				end
			end

			-- Keep slots 1..N permanently fixed in order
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
					tile.CodeLbl.Text = tostring(snap.ShortCode or "---")
					tile.TopAccent.Visible = isEq or isEmpty
					tile.TopAccent.BackgroundColor3 = accentCol
					tile.SubLbl.Visible = isEmpty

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
					elseif isEq then
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
						tile.Button.BackgroundTransparency = 0.04
						tile.Stroke.Color = accentCol
						tile.Stroke.Transparency = 0.05
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
					else
						tile.Button.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
						tile.Button.BackgroundTransparency = 0.24
						tile.Stroke.Color = ShdUiTheme.Colors.Hairline
						tile.Stroke.Transparency = 0.42
						tile.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
					end
				else
					tile.Button.Visible = false
				end
			end
			fixedStrip.Visible = visibleCount > 0
		end,
		SetVisible = function(_self: ActiveStripLayout, visible: boolean)
			if gui.Enabled ~= visible then
				gui.Enabled = visible
			end
		end,
		Destroy = function(_self: ActiveStripLayout)
			gui:Destroy()
		end,
	}

	return handle, conns
end

local function disableLegacyCoreGuis()
	task.spawn(function()
		for _ = 1, 40 do
			local okA = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			local okB = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			end)
			local okC = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			end)
			if okA and okB and okC then
				break
			end
			task.wait(0.25)
		end
	end)
end

function ShdWeaponStripClient.new(options: WeaponStripOptions?): ShdWeaponStripClient
	local opts: WeaponStripOptions = options or {}
	local connections: { RBXScriptConnection } = {}
	local invConnections: { RBXScriptConnection } = {}
	local toolAttrConnections: { RBXScriptConnection } = {}
	local destroyed = false

	disableLegacyCoreGuis()

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local equipSlotInternal: (slotNumber: number) -> ()
	local cycleNextInternal: () -> ()

	local stripCallbacks = {
		OnQuickCycle = function()
			cycleNextInternal()
		end,
		OnEquipSlot = function(slotNumber: number)
			equipSlotInternal(slotNumber)
		end,
	}

	local isMobilePlatform = UiPlatform.Select(false, true)
	local activeLayout: ActiveStripLayout
	local layoutConnections: { RBXScriptConnection }

	if isMobilePlatform or typeof((ShdWeaponStripPcLayout :: any).Create) ~= "function" then
		activeLayout, layoutConnections = createBuiltInMobileWeaponLayout(playerGui, MAX_SLOTS, stripCallbacks)
	else
		activeLayout, layoutConnections = (ShdWeaponStripPcLayout :: any).Create(playerGui, MAX_SLOTS, stripCallbacks)
	end

	for _, conn in layoutConnections do
		table.insert(connections, conn)
	end

	local orderedTools: { Tool } = {}
	local customRankByName: { [string]: number } = {}
	local lastEquippedSlot = 1
	local currentEquippedSlot = 0

	local function resolveToolOrder(tool: Tool): number
		local serverSlot = tool:GetAttribute("HotbarSlotIndex")
		if typeof(serverSlot) == "number" and serverSlot >= 1 and serverSlot <= 8 then
			return serverSlot
		end
		local attrId = tool:GetAttribute("WeaponId")
		local key = if typeof(attrId) == "string" and attrId ~= "" then attrId else tool.Name
		local custom = customRankByName[key] or customRankByName[tool.Name]
		if custom then
			return custom
		end
		return CANONICAL_PRIORITY[key] or CANONICAL_PRIORITY[tool.Name] or 99
	end

	local function collectTools(): { Tool }
		local found: { Tool } = {}
		local seen: { [Tool]: boolean } = {}
		local char = localPlayer.Character
		local backpack = localPlayer:FindFirstChildOfClass("Backpack")

		local function scanContainer(container: Instance?)
			if not container then
				return
			end
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and not seen[child] then
					seen[child] = true
					table.insert(found, child)
				end
			end
		end

		scanContainer(char)
		scanContainer(backpack)

		table.sort(found, function(a: Tool, b: Tool)
			local oa = resolveToolOrder(a)
			local ob = resolveToolOrder(b)
			if oa ~= ob then
				return oa < ob
			end
			return a.Name < b.Name
		end)

		return found
	end

	local function buildSnapshotList(): { WeaponSlotSnapshot }
		local list = collectTools()
		orderedTools = list
		local char = localPlayer.Character
		local out: { WeaponSlotSnapshot } = {}
		for i = 1, math.min(#list, MAX_SLOTS) do
			local t = list[i]
			local attrId = t:GetAttribute("WeaponId")
			local wId = if typeof(attrId) == "string" and attrId ~= "" then attrId else t.Name
			local isEq = char ~= nil and t.Parent == char
			local isSpecialMelee = (typeof(attrId) == "string" and attrId ~= "" and t:GetAttribute("IsBallisticGun") ~= true)
			local isMelee = MeleeConfig.IsMeleeBlade(t) or isSpecialMelee
			local magSize = 0
			local ammoInMag = 0
			local ammoReserve = 0
			local ammoType = ""
			local reloading = false
			if not isMelee and WeaponConfig.IsBallisticGun(t) then
				local st = WeaponConfig.ReadFromTool(t)
				magSize = st.MagSize
				ammoType = st.AmmoType
				local rawAmmo = t:GetAttribute(ATTR.AmmoInMag)
				ammoInMag = if typeof(rawAmmo) == "number" then math.max(0, math.floor(rawAmmo)) else magSize
				local rawRes = localPlayer:GetAttribute(BackpackConfig.GetReserveAttrName(ammoType))
				ammoReserve = if typeof(rawRes) == "number" and rawRes == rawRes then math.max(0, math.floor(rawRes)) else 0
				reloading = t:GetAttribute(ATTR.IsReloading) == true
			end
			table.insert(out, {
				Slot = i,
				Tool = t,
				WeaponId = wId,
				ShortName = ShdUiTheme.FormatWeaponName(wId),
				ShortCode = ShdUiTheme.FormatWeaponCode(wId),
				IsEquipped = isEq,
				IsMelee = isMelee,
				AmmoInMag = ammoInMag,
				MagSize = magSize,
				AmmoReserve = ammoReserve,
				AmmoType = ammoType,
				IsReloading = reloading,
			})
		end
		return out
	end

	local function refreshLayout()
		local snaps = buildSnapshotList()
		local activeSnap: WeaponSlotSnapshot? = nil
		local newEquippedSlot = 0
		for _, s in snaps do
			if s.IsEquipped then
				activeSnap = s
				newEquippedSlot = s.Slot
				break
			end
		end
		if newEquippedSlot > 0 and newEquippedSlot ~= currentEquippedSlot then
			if currentEquippedSlot > 0 then
				lastEquippedSlot = currentEquippedSlot
			end
			currentEquippedSlot = newEquippedSlot
		elseif newEquippedSlot == 0 then
			currentEquippedSlot = 0
		end

		local slotIds: { string } = {}
		for i = 1, MAX_SLOTS do
			local snap = snaps[i]
			slotIds[i] = if snap then snap.WeaponId else ""
		end
		local joinedIds = table.concat(slotIds, ",")
		if localPlayer:GetAttribute("ShdHotbarWeaponIds") ~= joinedIds then
			localPlayer:SetAttribute("ShdHotbarWeaponIds", joinedIds)
		end

		activeLayout:Refresh(snaps :: any, activeSnap :: any)
	end

	equipSlotInternal = function(slotNumber: number)
		if opts.CanSwitchWeapon and not opts.CanSwitchWeapon() then
			return
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not char or not hum or hum.Health <= 0 then
			return
		end

		orderedTools = collectTools()
		local tool = orderedTools[slotNumber]
		if not tool or not tool.Parent then
			return
		end

		if tool.Parent == char then
			hum:UnequipTools()
		else
			if currentEquippedSlot > 0 and currentEquippedSlot ~= slotNumber then
				lastEquippedSlot = currentEquippedSlot
			end
			hum:EquipTool(tool)
		end
		localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
		refreshLayout()
	end

	cycleNextInternal = function()
		orderedTools = collectTools()
		local count = math.min(#orderedTools, MAX_SLOTS)
		if count <= 0 then
			return
		end
		local nextSlot = if currentEquippedSlot >= 1 and currentEquippedSlot < count
			then currentEquippedSlot + 1
			else 1
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local tool = orderedTools[nextSlot]
		if char and hum and hum.Health > 0 and tool and tool.Parent then
			if currentEquippedSlot > 0 and currentEquippedSlot ~= nextSlot then
				lastEquippedSlot = currentEquippedSlot
			end
			hum:EquipTool(tool)
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
			refreshLayout()
		end
	end

	local function equipLastInternal()
		if localPlayer:GetAttribute("ShdTerminalOpen") == true then
			return
		end
		orderedTools = collectTools()
		local count = math.min(#orderedTools, MAX_SLOTS)
		if count <= 0 then
			return
		end
		local target = math.clamp(lastEquippedSlot, 1, count)
		if target == currentEquippedSlot and count >= 2 then
			target = if currentEquippedSlot == 1 then 2 else 1
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local tool = orderedTools[target]
		if char and hum and hum.Health > 0 and tool and tool.Parent then
			if currentEquippedSlot > 0 then
				lastEquippedSlot = currentEquippedSlot
			end
			hum:EquipTool(tool)
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
			refreshLayout()
		end
	end

	local function clearToolAttrConnections()
		for _, c in toolAttrConnections do
			c:Disconnect()
		end
		table.clear(toolAttrConnections)
	end

	local function rebindToolAttributes()
		clearToolAttrConnections()
		for _, t in collectTools() do
			table.insert(toolAttrConnections, t:GetAttributeChangedSignal(ATTR.AmmoInMag):Connect(refreshLayout))
			table.insert(toolAttrConnections, t:GetAttributeChangedSignal(ATTR.IsReloading):Connect(refreshLayout))
			table.insert(toolAttrConnections, t:GetAttributeChangedSignal("HotbarSlotIndex"):Connect(refreshLayout))
		end
	end

	local function clearInvConnections()
		clearToolAttrConnections()
		for _, conn in invConnections do
			conn:Disconnect()
		end
		table.clear(invConnections)
	end

	local function bindInventoryWatchers()
		clearInvConnections()
		local char = localPlayer.Character
		local backpack = localPlayer:FindFirstChildOfClass("Backpack")

		local function onContainerChanged(c: Instance)
			if c:IsA("Tool") then
				rebindToolAttributes()
				refreshLayout()
			end
		end

		if char then
			table.insert(invConnections, char.ChildAdded:Connect(onContainerChanged))
			table.insert(invConnections, char.ChildRemoved:Connect(onContainerChanged))
		end
		if backpack then
			table.insert(invConnections, backpack.ChildAdded:Connect(onContainerChanged))
			table.insert(invConnections, backpack.ChildRemoved:Connect(onContainerChanged))
		end

		rebindToolAttributes()
		refreshLayout()
	end

	table.insert(
		connections,
		localPlayer.CharacterAdded:Connect(function()
			task.defer(bindInventoryWatchers)
		end)
	)
	table.insert(
		connections,
		localPlayer.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Backpack") then
				task.defer(bindInventoryWatchers)
			end
		end)
	)
	for _, ammoType in BackpackConfig.AmmoTypesOrder do
		table.insert(
			connections,
			localPlayer:GetAttributeChangedSignal(BackpackConfig.GetReserveAttrName(ammoType)):Connect(function()
				localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
				refreshLayout()
			end)
		)
	end
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("DevInfiniteAmmo"):Connect(refreshLayout)
	)
	bindInventoryWatchers()

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if
				localPlayer:GetAttribute("ShdTerminalOpen") == true
				or localPlayer:GetAttribute("ShdWorkbenchOpen") == true
				or localPlayer:GetAttribute("ShdStoreOpen") == true
			then
				return
			end
			local slot = KEYCODE_TO_SLOT[input.KeyCode]
			if slot then
				equipSlotInternal(slot)
			elseif input.KeyCode == Enum.KeyCode.Q then
				-- Q is heavy attack and parry while a melee weapon is in hand, so never quick-swap it away.
				local curChar = localPlayer.Character
				local curTool = if curChar then curChar:FindFirstChildOfClass("Tool") else nil
				if not (curTool and MeleeConfig.IsDuelBlade(curTool)) then
					equipLastInternal()
				end
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or input.UserInputType ~= Enum.UserInputType.MouseWheel then
				return
			end
			if localPlayer:GetAttribute("ShdTerminalOpen") == true then
				return
			end
			local altHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightAlt)
			if not altHeld then
				return
			end
			orderedTools = collectTools()
			local count = math.min(#orderedTools, MAX_SLOTS)
			if count == 0 then
				return
			end
			local step = if input.Position.Z > 0 then -1 else 1
			local nextIdx = currentEquippedSlot + step
			if nextIdx < 1 then
				nextIdx = count
			elseif nextIdx > count then
				nextIdx = 1
			end
			equipSlotInternal(nextIdx)
		end)
	)

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if destroyed then
				return
			end
			activeLayout:SetVisible(
				localPlayer:GetAttribute("ShdTerminalOpen") ~= true
					and localPlayer:GetAttribute("ShdScopeZoomActive") ~= true
					and localPlayer:GetAttribute("IsDrivingVehicle") ~= true
			)
		end)
	)

	local self: ShdWeaponStripClient = {
		GetOrderedSlots = function(_self: ShdWeaponStripClient): { WeaponSlotSnapshot }
			return buildSnapshotList()
		end,
		EquipSlot = function(_self: ShdWeaponStripClient, slotNumber: number)
			equipSlotInternal(slotNumber)
		end,
		EquipLastWeapon = function(_self: ShdWeaponStripClient)
			equipLastInternal()
		end,
		CycleNextWeapon = function(_self: ShdWeaponStripClient)
			cycleNextInternal()
		end,
		MoveSlot = function(_self: ShdWeaponStripClient, slotNumber: number, delta: number)
			local snaps = buildSnapshotList()
			local targetSlot = slotNumber + (if delta > 0 then 1 else -1)
			if slotNumber < 1 or slotNumber > #snaps or targetSlot < 1 or targetSlot > #snaps then
				return
			end
			customRankByName[snaps[slotNumber].WeaponId] = targetSlot
			customRankByName[snaps[targetSlot].WeaponId] = slotNumber
			if opts.Remotes then
				opts.Remotes.BackpackAction:FireServer("MoveHotbarSlot", slotNumber, delta)
			end
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
			refreshLayout()
		end,
		RevealTemporary = function(_self: ShdWeaponStripClient)
			localPlayer:SetAttribute("ShdHudWeaponPulseAt", os.clock())
		end,
		Destroy = function(_self: ShdWeaponStripClient)
			if destroyed then
				return
			end
			destroyed = true
			clearInvConnections()
			for _, c in connections do
				c:Disconnect()
			end
			table.clear(connections)
			activeLayout:Destroy()
		end,
	}

	return self
end

return ShdWeaponStripClient