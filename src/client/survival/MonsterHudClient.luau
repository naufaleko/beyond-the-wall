--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local MonsterFocusClient = require(script.Parent:WaitForChild("MonsterFocusClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local SpatialProjector = require(UiFolder:WaitForChild("SpatialProjector"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

type MonsterFocusHandle = MonsterFocusClient.MonsterFocusClient
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type Spring2D = SpatialProjector.Spring2D
type LeaderLine2D = SpatialProjector.LeaderLine2D

export type MonsterHudClient = {
	Destroy: (self: MonsterHudClient) -> (),
}

type BossTier = "Regular" | "MiniBoss" | "BigBoss"

type RegularSpatialSlot = {
	Card: Frame,
	Accent: Frame,
	NameLbl: TextLabel,
	HpLbl: TextLabel,
	ArmorPipBar: ShdUiTheme.SegmentedBarHandle,
	HpBar: ShdUiTheme.SegmentedBarHandle,
	SubRow: Frame,
	ArmorTag: TextLabel,
	CoreTag: TextLabel,
	SacTag: TextLabel,
	LegTag: TextLabel,
	AlertBox: Frame,
	AlertTag: TextLabel,
	Leader: LeaderLine2D,
	Spring: Spring2D,
	BoundModel: Model?,
}

local ATTR = SurvivalTypes.Attributes
local BOSS_DISPLAY_RANGE_STUDS = 56.0
local REGULAR_AGGRO_DISPLAY_STUDS = 38.0
local ENGAGED_MEMORY_SEC = 10.0
local MAX_REGULAR_SPATIAL_CARDS = 3

local MonsterHudClient = {}
local localPlayer = Players.LocalPlayer

local function getMonsterPosition(model: Model): Vector3?
	local torso = model:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		return torso.Position
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	local body = model:FindFirstChild("BodyCore")
	if body and body:IsA("BasePart") then
		return body.Position
	end
	if model.PrimaryPart then
		return model.PrimaryPart.Position
	end
	local anyPart = model:FindFirstChildWhichIsA("BasePart", true)
	if anyPart then
		return anyPart.Position
	end
	return nil
end

local function readNumAttr(inst: Instance, name: string, fallback: number): number
	local raw = inst:GetAttribute(name)
	return if typeof(raw) == "number" then raw else fallback
end

local function readStrAttr(inst: Instance, name: string, fallback: string): string
	local raw = inst:GetAttribute(name)
	return if typeof(raw) == "string" and raw ~= "" then raw else fallback
end

local function resolveBossTier(model: Model): BossTier
	local explicit = model:GetAttribute("MonsterBossTier")
	if explicit == "BigBoss" or explicit == "MiniBoss" or explicit == "Regular" then
		return explicit :: BossTier
	end
	local speciesId = readStrAttr(model, ATTR.MonsterSpecies, "")
	local speciesTbl = (MonsterConfig.Species :: { [string]: any })[speciesId]
	if speciesTbl and (speciesTbl.BossTier == "BigBoss" or speciesTbl.BossTier == "MiniBoss") then
		return speciesTbl.BossTier
	end
	if speciesId == "ArmoredBehemoth" then
		return "MiniBoss"
	end
	return "Regular"
end

local function createBossComponentChip(parent: Instance, name: string, order: number): (Frame, Frame, TextLabel)
	local chip = Instance.new("Frame")
	chip.Name = name
	chip.Size = UDim2.new(0.25, -4, 1, 0)
	chip.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	chip.BackgroundTransparency = 0.45
	chip.BorderSizePixel = 0
	chip.LayoutOrder = order
	chip.Parent = parent
	ShdUiTheme.AddStroke(chip, ShdUiTheme.Colors.HairlineBright, 1, 0.58)

	local accent = ShdUiTheme.AddLeftAccent(chip, ShdUiTheme.Colors.TextMuted, 2)

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Position = UDim2.fromOffset(7, 0)
	label.Size = UDim2.new(1, -10, 1, 0)
	label.BackgroundTransparency = 1
	label.FontFace = ShdUiTheme.Fonts.Mono
	label.TextSize = 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = ShdUiTheme.Colors.TextPrimary
	label.Text = ""
	ShdUiTheme.StyleHoloText(label)
	label.Parent = chip

	return chip, accent, label
end

-- Builds The Division frameless smoke threat HUD (white armor pips above thick Signal-Orange HP segments)
local function createRegularSpatialSlot(parent: Instance, idx: number): RegularSpatialSlot
	local card = ShdUiTheme.CreateSmokeScrim(
		parent,
		"RegularMonsterSpatial_" .. tostring(idx),
		UDim2.fromOffset(208, 60),
		UDim2.fromOffset(0, 0),
		0.34,
		0.86
	)
	card.Visible = false
	card.ZIndex = 6
	local accent = ShdUiTheme.AddLeftAccent(card, ShdUiTheme.Colors.SignalOrange, 2)
	ShdUiTheme.AddTopBottomHairlines(card, ShdUiTheme.Colors.HairlineBright, 0.70)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.fromOffset(8, 2)
	nameLbl.Size = UDim2.new(0.68, -8, 0, 16)
	nameLbl.BackgroundTransparency = 1
	nameLbl.FontFace = ShdUiTheme.Fonts.Heavy
	nameLbl.TextSize = 13
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	nameLbl.Text = "+ STALKER HOUND"
	nameLbl.ZIndex = 7
	ShdUiTheme.StyleWorldText(nameLbl)
	ShdUiTheme.StyleHoloText(nameLbl)
	nameLbl.Parent = card

	local hpLbl = Instance.new("TextLabel")
	hpLbl.AnchorPoint = Vector2.new(1, 0)
	hpLbl.Position = UDim2.new(1, -6, 0, 2)
	hpLbl.Size = UDim2.new(0.32, -6, 0, 16)
	hpLbl.BackgroundTransparency = 1
	hpLbl.FontFace = ShdUiTheme.Fonts.Mono
	hpLbl.TextSize = 13
	hpLbl.TextXAlignment = Enum.TextXAlignment.Right
	hpLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	hpLbl.Text = "220"
	hpLbl.ZIndex = 7
	ShdUiTheme.StyleHoloText(hpLbl)
	hpLbl.Parent = card

	local armorPipBar = ShdUiTheme.CreateSegmentedBar(
		card,
		"WhiteArmorPips",
		UDim2.fromOffset(8, 20),
		UDim2.new(1, -14, 0, 3),
		4,
		ShdUiTheme.Colors.TextPrimary,
		7
	)

	local hpBar = ShdUiTheme.CreateSegmentedBar(
		card,
		"HpSegments",
		UDim2.fromOffset(8, 25),
		UDim2.new(1, -14, 0, 8),
		5,
		ShdUiTheme.Colors.SignalOrange,
		7
	)

	local subRow = Instance.new("Frame")
	subRow.Position = UDim2.fromOffset(8, 36)
	subRow.Size = UDim2.new(1, -14, 0, 20)
	subRow.BackgroundTransparency = 1
	subRow.ZIndex = 7
	subRow.Parent = card

	local function makeMiniTag(order: number): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(0, 1)
		lbl.AutomaticSize = Enum.AutomaticSize.X
		lbl.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
		lbl.BackgroundTransparency = 0.45
		lbl.BorderSizePixel = 0
		lbl.FontFace = ShdUiTheme.Fonts.Bold
		lbl.TextSize = 13
		lbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		lbl.Text = ""
		lbl.LayoutOrder = order
		lbl.ZIndex = 7
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.Parent = lbl
		ShdUiTheme.StyleHoloText(lbl)
		lbl.Parent = subRow
		return lbl
	end

	local subLayout = Instance.new("UIListLayout")
	subLayout.FillDirection = Enum.FillDirection.Horizontal
	subLayout.Padding = UDim.new(0, 4)
	subLayout.SortOrder = Enum.SortOrder.LayoutOrder
	subLayout.Parent = subRow

	local armorTag = makeMiniTag(1)
	local coreTag = makeMiniTag(2)
	local sacTag = makeMiniTag(3)
	local legTag = makeMiniTag(4)

	local alertBox = Instance.new("Frame")
	alertBox.Position = UDim2.fromOffset(8, 36)
	alertBox.Size = UDim2.new(1, -14, 0, 20)
	alertBox.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
	alertBox.BackgroundTransparency = 0.28
	alertBox.BorderSizePixel = 0
	alertBox.Visible = false
	alertBox.ZIndex = 8
	alertBox.Parent = card
	ShdUiTheme.AddHazardStripes(alertBox, ShdUiTheme.Colors.CriticalRed, 0.76, 10)

	local alertTag = Instance.new("TextLabel")
	alertTag.Size = UDim2.fromScale(1, 1)
	alertTag.BackgroundTransparency = 1
	alertTag.FontFace = ShdUiTheme.Fonts.Mono
	alertTag.TextSize = 13
	alertTag.TextColor3 = ShdUiTheme.Colors.TextPrimary
	alertTag.Text = ""
	alertTag.ZIndex = 9
	ShdUiTheme.StyleHoloText(alertTag)
	alertTag.Parent = alertBox

	local leader = SpatialProjector.NewLeaderLine(parent, ShdUiTheme.Colors.SignalOrange, 4)
	leader:SetVisible(false)

	return {
		Card = card,
		Accent = accent,
		NameLbl = nameLbl,
		HpLbl = hpLbl,
		ArmorPipBar = armorPipBar,
		HpBar = hpBar,
		SubRow = subRow,
		ArmorTag = armorTag,
		CoreTag = coreTag,
		SacTag = sacTag,
		LegTag = legTag,
		AlertBox = alertBox,
		AlertTag = alertTag,
		Leader = leader,
		Spring = SpatialProjector.NewSpring2D(26.0),
		BoundModel = nil,
	}
end

function MonsterHudClient.new(_remotes: SurvivalRemoteBundle, focusClient: MonsterFocusHandle): MonsterHudClient
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local connections: { RBXScriptConnection } = {}
	local destroyed = false

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShdMonsterCombatHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 8
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local topOffset = ShdUiTheme.GetSafeTopInsetY()
	local isMobile = UiPlatform.IsMobileLayout()

	-- Top-center Boss Hologram Header (Mini-Boss and Big-Boss only)
	local bossStack = Instance.new("Frame")
	bossStack.Name = "BossHeaderStack"
	bossStack.AnchorPoint = Vector2.new(0.5, 0)
	bossStack.Position = UDim2.new(0.5, 0, 0, topOffset)
	bossStack.Size = UDim2.fromOffset(436, 136)
	bossStack.BackgroundTransparency = 1
	bossStack.Parent = gui
	if isMobile then
		MobileHudLayout.PlaceBanner(bossStack, 0, 300)
	end

	local bossLayout = Instance.new("UIListLayout")
	bossLayout.FillDirection = Enum.FillDirection.Vertical
	bossLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bossLayout.Padding = UDim.new(0, if isMobile then 2 else 4)
	bossLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bossLayout.Parent = bossStack

	local bossCard, bossStroke = ShdUiTheme.CreateSharpPanel(
		bossStack,
		"BossTelemetryHeader",
		UDim2.new(1, 0, 0, if isMobile then 46 else 92),
		UDim2.fromOffset(0, 0),
		0.36,
		ShdUiTheme.Colors.SignalOrange
	)
	bossCard.Visible = false
	bossCard.LayoutOrder = 1
	ShdUiTheme.AddLeftAccent(bossCard, ShdUiTheme.Colors.SignalOrange, 3)
	ShdUiTheme.AddCornerBrackets(bossCard, ShdUiTheme.Colors.SignalOrange, 8)

	local bossNameLabel = Instance.new("TextLabel")
	-- A phone gets the same card 5 px tighter
	local lift = if isMobile then 5 else 0
	bossNameLabel.Position = UDim2.fromOffset(12, 5 - lift)
	bossNameLabel.Size = UDim2.new(if isMobile then 1 else 0.64, if isMobile then -24 else -12, 0, 20)
	bossNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	bossNameLabel.BackgroundTransparency = 1
	bossNameLabel.FontFace = ShdUiTheme.Fonts.Heavy
	bossNameLabel.TextSize = 15
	bossNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	bossNameLabel.TextColor3 = ShdUiTheme.Colors.TextPrimary
	bossNameLabel.Text = "MINI-BOSS - ARMORED BEHEMOTH"
	ShdUiTheme.StyleWorldText(bossNameLabel)
	bossNameLabel.Parent = bossCard

	local bossMetaLabel = Instance.new("TextLabel")
	bossMetaLabel.AnchorPoint = Vector2.new(1, 0)
	bossMetaLabel.Position = UDim2.new(1, -12, 0, 6)
	bossMetaLabel.Size = UDim2.new(0.36, -12, 0, 18)
	bossMetaLabel.BackgroundTransparency = 1
	bossMetaLabel.FontFace = ShdUiTheme.Fonts.Mono
	bossMetaLabel.TextSize = 13
	bossMetaLabel.TextXAlignment = Enum.TextXAlignment.Right
	bossMetaLabel.TextColor3 = ShdUiTheme.Colors.SignalOrange
	bossMetaLabel.Text = "RING 2 | 18m"
	ShdUiTheme.StyleHoloText(bossMetaLabel)
	bossMetaLabel.Visible = not isMobile
	bossMetaLabel.Parent = bossCard

	local bossArmorBar = ShdUiTheme.CreateSegmentedBar(
		bossCard,
		"BossWhiteArmorPips",
		UDim2.fromOffset(12, 28 - lift),
		UDim2.new(1, -118, 0, 4),
		6,
		ShdUiTheme.Colors.TextPrimary,
		3
	)

	local bossHpBar = ShdUiTheme.CreateSegmentedBar(
		bossCard,
		"BossHpSegments",
		UDim2.fromOffset(12, 34 - lift),
		UDim2.new(1, -118, 0, 12),
		10,
		ShdUiTheme.Colors.SignalOrange,
		3
	)

	local bossHpNumeric = Instance.new("TextLabel")
	bossHpNumeric.AnchorPoint = Vector2.new(1, 0)
	bossHpNumeric.Position = UDim2.new(1, -12, 0, 29 - lift)
	bossHpNumeric.Size = UDim2.fromOffset(98, 20)
	bossHpNumeric.BackgroundTransparency = 1
	bossHpNumeric.FontFace = ShdUiTheme.Fonts.Mono
	bossHpNumeric.TextSize = 14
	bossHpNumeric.TextXAlignment = Enum.TextXAlignment.Right
	bossHpNumeric.TextColor3 = ShdUiTheme.Colors.TextPrimary
	bossHpNumeric.Text = "580 / 580"
	ShdUiTheme.StyleHoloText(bossHpNumeric)
	bossHpNumeric.Parent = bossCard

	local chipRow = Instance.new("Frame")
	chipRow.Position = UDim2.fromOffset(12, 56)
	chipRow.Size = UDim2.new(1, -24, 0, 26)
	chipRow.BackgroundTransparency = 1
	-- The same weak points are marked on the monster itself, a phone has no room for both
	chipRow.Visible = not isMobile
	chipRow.Parent = bossCard

	local chipLayout = Instance.new("UIListLayout")
	chipLayout.FillDirection = Enum.FillDirection.Horizontal
	chipLayout.Padding = UDim.new(0, 5)
	chipLayout.SortOrder = Enum.SortOrder.LayoutOrder
	chipLayout.Parent = chipRow

	local _, armorAccent, armorText = createBossComponentChip(chipRow, "ArmorChip", 1)
	local _, coreAccent, coreText = createBossComponentChip(chipRow, "CoreChip", 2)
	local _, acidAccent, acidText = createBossComponentChip(chipRow, "AcidChip", 3)
	local _, legAccent, legText = createBossComponentChip(chipRow, "LegChip", 4)

	local bossAlertStrip, bossAlertStroke = ShdUiTheme.CreateSharpPanel(
		bossStack,
		"BossTelegraphBanner",
		UDim2.new(1, 0, 0, if isMobile then 22 else 26),
		UDim2.fromOffset(0, 0),
		0.28,
		ShdUiTheme.Colors.CriticalRed
	)
	bossAlertStrip.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
	bossAlertStrip.Visible = false
	bossAlertStrip.LayoutOrder = 2
	ShdUiTheme.AddHazardStripes(bossAlertStrip, ShdUiTheme.Colors.CriticalRed, 0.76, 14)

	local bossAlertText = Instance.new("TextLabel")
	bossAlertText.Size = UDim2.new(1, -16, 1, 0)
	bossAlertText.Position = UDim2.fromOffset(8, 0)
	bossAlertText.BackgroundTransparency = 1
	bossAlertText.FontFace = ShdUiTheme.Fonts.Bold
	bossAlertText.TextSize = if isMobile then 14 else 15
	bossAlertText.TextColor3 = ShdUiTheme.Colors.TextPrimary
	bossAlertText.ZIndex = 4
	bossAlertText.Text = ""
	ShdUiTheme.StyleHoloText(bossAlertText)
	bossAlertText.Parent = bossAlertStrip

	local evadeBadge, _ = ShdUiTheme.CreateSharpPanel(
		gui,
		"PerfectDodgeFuiChip",
		UDim2.fromOffset(316, 28),
		UDim2.new(0.5, 0, 1, -68),
		0.36,
		ShdUiTheme.Colors.SignalOrange
	)
	evadeBadge.AnchorPoint = Vector2.new(0.5, 1)
	evadeBadge.Visible = false
	if isMobile then
		MobileHudLayout.PlaceBanner(evadeBadge, MobileHudLayout.BannerRow3, 300)
	end
	ShdUiTheme.AddLeftAccent(evadeBadge, ShdUiTheme.Colors.SignalOrange, 3)

	local evadeLabel = Instance.new("TextLabel")
	evadeLabel.Size = UDim2.new(1, -16, 1, 0)
	evadeLabel.Position = UDim2.fromOffset(10, 0)
	evadeLabel.BackgroundTransparency = 1
	evadeLabel.FontFace = ShdUiTheme.Fonts.Mono
	evadeLabel.TextSize = 14
	evadeLabel.TextColor3 = ShdUiTheme.Colors.TextPrimary
	evadeLabel.Text = "PERFECT EVADE +25% COUNTER"
	ShdUiTheme.StyleHoloText(evadeLabel)
	evadeLabel.Parent = evadeBadge

	local regularSlots: { RegularSpatialSlot } = {}
	for i = 1, MAX_REGULAR_SPATIAL_CARDS do
		table.insert(regularSlots, createRegularSpatialSlot(gui, i))
	end

	local function collectMonsterTargets(): (Model?, number, { { Model: Model, Dist: number } })
		local regulars: { { Model: Model, Dist: number } } = {}
		if localPlayer:GetAttribute("ShdTerminalOpen") == true then
			return nil, math.huge, regulars
		end
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return nil, math.huge, regulars
		end

		local folder = Workspace:FindFirstChild(MonsterConfig.FolderName)
		if not folder then
			return nil, math.huge, regulars
		end

		local now = os.clock()
		local engaged, engagedAt = focusClient:GetLastEngagedMonster()
		local engagedFresh = engaged ~= nil and engaged.Parent ~= nil and (now - engagedAt) <= ENGAGED_MEMORY_SEC
		local scanActive = focusClient:IsScanActive()
		local scanRange = MonsterConfig.FocusScanBaseRangeStuds

		local bestBoss: Model? = nil
		local bestBossDist = math.huge

		for _, child in folder:GetChildren() do
			if not child:IsA("Model") or child:GetAttribute(ATTR.IsMonster) ~= true then
				continue
			end
			if child:GetAttribute(ATTR.MonsterAlive) ~= true then
				continue
			end
			local pos = getMonsterPosition(child)
			if not pos then
				continue
			end
			local dist = (pos - hrp.Position).Magnitude
			local tier = resolveBossTier(child)
			local isEngagedTarget = engagedFresh and child == engaged
			local isHighlighted = focusClient:IsModelHighlighted(child)

			if not isHighlighted then
				continue
			end

			if tier == "MiniBoss" or tier == "BigBoss" then
				if dist < bestBossDist or isEngagedTarget then
					bestBoss = child
					bestBossDist = dist
				end
			else
				table.insert(regulars, { Model = child, Dist = dist })
			end
		end

		table.sort(regulars, function(a, b)
			if engagedFresh then
				if a.Model == engaged and b.Model ~= engaged then
					return true
				elseif b.Model == engaged and a.Model ~= engaged then
					return false
				end
			end
			return a.Dist < b.Dist
		end)

		return bestBoss, bestBossDist, regulars
	end

	bossCard:GetPropertyChangedSignal("Visible"):Connect(function()
		localPlayer:SetAttribute("ShdBossBarVisible", bossCard.Visible)
	end)

	local function updateBossHeader(bossModel: Model?, dist: number)
		if not bossModel or localPlayer:GetAttribute("ShdTerminalOpen") == true then
			bossCard.Visible = false
			bossAlertStrip.Visible = false
			return
		end

		local cam = Workspace.CurrentCamera
		if cam and not isMobile then
			bossStack.Size = UDim2.fromOffset(math.clamp(cam.ViewportSize.X - 32, 300, 436), 136)
		end

		bossCard.Visible = true
		local tier = resolveBossTier(bossModel)
		local prefix = if tier == "BigBoss" then "BOSS - " else "MINI-BOSS - "
		local displayName = readStrAttr(bossModel, ATTR.MonsterDisplayName, "Behemoth")
		local zoneLabel = readStrAttr(bossModel, ATTR.MonsterZoneLabel, "RING 2")
		local hp = readNumAttr(bossModel, ATTR.MonsterHealth, 0)
		local maxHp = math.max(1, readNumAttr(bossModel, ATTR.MonsterMaxHealth, 1))
		local armorIntact = readNumAttr(bossModel, ATTR.MonsterArmorIntact, 0)
		local armorTotal = readNumAttr(bossModel, ATTR.MonsterArmorTotal, 0)
		local coreExposed = bossModel:GetAttribute(ATTR.MonsterCoreExposed) == true
		local sacBroken = bossModel:GetAttribute(ATTR.MonsterSacDestroyed) == true
		local tendonsIntact = readNumAttr(bossModel, ATTR.MonsterTendonsIntact, 0)
		local tendonsTotal = readNumAttr(bossModel, ATTR.MonsterTendonsTotal, 0)
		local crippled = bossModel:GetAttribute(ATTR.MonsterCrippled) == true
		local telegraph = readStrAttr(bossModel, ATTR.MonsterTelegraphState, "None")
		local staggeredUntil = readNumAttr(bossModel, ATTR.MonsterStaggeredUntil, 0)
		local isStaggered = Workspace:GetServerTimeNow() < staggeredUntil

		bossNameLabel.Text = prefix .. string.upper(displayName)
		bossMetaLabel.Text = string.format("%s | %dm", zoneLabel, math.floor(dist * 0.28 + 0.5))
		bossArmorBar.SetRatio(if armorTotal > 0 then math.clamp(armorIntact / armorTotal, 0, 1) else 0, ShdUiTheme.Colors.TextPrimary)
		bossHpBar.SetRatio(math.clamp(hp / maxHp, 0, 1), ShdUiTheme.Colors.SignalOrange)
		bossHpNumeric.Text = string.format("%d / %d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))

		armorText.Text = string.format("Armor %d/%d", armorIntact, armorTotal)
		armorAccent.BackgroundColor3 = if armorIntact > 0 then ShdUiTheme.Colors.TextPrimary else ShdUiTheme.Colors.Hairline
		armorText.TextColor3 = if armorIntact > 0 then ShdUiTheme.Colors.TextPrimary else ShdUiTheme.Colors.TextMuted

		coreText.Text = if coreExposed then "Core open" else "Core sealed"
		coreAccent.BackgroundColor3 = if coreExposed then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.Hairline
		coreText.TextColor3 = if coreExposed then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.TextMuted

		acidText.Text = if not sacBroken then "Acid active" else "Acid gone"
		acidAccent.BackgroundColor3 = if not sacBroken then ShdUiTheme.Colors.AcidLime else ShdUiTheme.Colors.Hairline
		acidText.TextColor3 = if not sacBroken then ShdUiTheme.Colors.AcidLime else ShdUiTheme.Colors.TextMuted

		if crippled then
			legText.Text = "Legs broken"
			legAccent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			legText.TextColor3 = ShdUiTheme.Colors.SignalOrange
		else
			legText.Text = string.format("Legs %d/%d", tendonsIntact, tendonsTotal)
			legAccent.BackgroundColor3 = ShdUiTheme.Colors.PostureCyan
			legText.TextColor3 = ShdUiTheme.Colors.PostureCyan
		end

		if isStaggered then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.SignalOrange
			bossAlertText.Text = if coreExposed
				then "STAGGERED - TARGET EXPOSED CORE"
				else "STAGGERED - SHATTER ARMOR PLATES"
			bossStroke.Color = ShdUiTheme.Colors.SignalOrange
		elseif telegraph == "Charge" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.CriticalRed
			bossAlertText.Text = "INCOMING CHARGE - SIDESTEP NOW"
			bossStroke.Color = ShdUiTheme.Colors.CriticalRed
		elseif telegraph == "Charging" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.CriticalRed
			bossAlertText.Text = "CHARGING - SIDESTEP INTO COVER"
			bossStroke.Color = ShdUiTheme.Colors.CriticalRed
		elseif telegraph == "Gore" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.CriticalRed
			bossAlertText.Text = "HORN TOSS - STEP TO THE SIDE"
			bossStroke.Color = ShdUiTheme.Colors.CriticalRed
		elseif telegraph == "Stomp" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.CriticalRed
			bossAlertText.Text = "GROUND STOMP - JUMP OVER THE SHOCKWAVE"
			bossStroke.Color = ShdUiTheme.Colors.CriticalRed
		elseif telegraph == "Stunned" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.SignalOrange
			bossAlertText.Text = "STUNNED BY THE WALL - ATTACK NOW"
			bossStroke.Color = ShdUiTheme.Colors.SignalOrange
		elseif telegraph == "Howl" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.SignalOrange
			bossAlertText.Text = "CALLING THE PACK - SHOOT TO INTERRUPT"
			bossStroke.Color = ShdUiTheme.Colors.SignalOrange
		elseif telegraph == "Sonar" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.SignalOrange
			bossAlertText.Text = "SONAR PULSE - STAND STILL"
			bossStroke.Color = ShdUiTheme.Colors.SignalOrange
		elseif telegraph == "Scream" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.CriticalRed
			bossAlertText.Text = "SCREAM - TAKE COVER OR HIT THE THROAT"
			bossStroke.Color = ShdUiTheme.Colors.CriticalRed
		elseif telegraph == "Sweep" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.CriticalRed
			bossAlertText.Text = "TAIL SWEEP - JUMP OR BACK OFF"
			bossStroke.Color = ShdUiTheme.Colors.CriticalRed
		elseif telegraph == "Pinning" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.SignalOrange
			bossAlertText.Text = "HOLDING A VICTIM - SHOOT TO FREE THEM"
			bossStroke.Color = ShdUiTheme.Colors.SignalOrange
		elseif telegraph == "Spit" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.AcidLime
			bossAlertText.Text = "ACID SPIT WINDUP - EVADE"
			bossStroke.Color = ShdUiTheme.Colors.AcidLime
		elseif telegraph == "Melee" then
			bossAlertStrip.Visible = true
			bossAlertStroke.Color = ShdUiTheme.Colors.CriticalRed
			bossAlertText.Text = "HEAVY SLAM INCOMING - DODGE"
			bossStroke.Color = ShdUiTheme.Colors.CriticalRed
		else
			bossAlertStrip.Visible = false
			bossStroke.Color = if coreExposed then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.SignalOrange
		end
		if isMobile and bossAlertStrip.Visible then
			-- On a narrow strip only the thing to do fits, and that is the part that matters
			bossAlertText.Text = string.match(bossAlertText.Text, "%- (.+)$") or bossAlertText.Text
		end
	end

	local function updateRegularSpatialSlots(dt: number, regulars: { { Model: Model, Dist: number } }, scanActive: boolean)
		local terminalOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
		for i = 1, MAX_REGULAR_SPATIAL_CARDS do
			local slot = regularSlots[i]
			-- One card on a phone: the banner lane is the only place it fits without covering anything
			local entry = if terminalOpen or (isMobile and i > 1) then nil else regulars[i]
			if not entry then
				slot.Card.Visible = false
				slot.Leader:SetVisible(false)
				slot.BoundModel = nil
				slot.Spring:Reset(nil)
				continue
			end

			local model = entry.Model
			local anchorWorld = getMonsterPosition(model)
			if not anchorWorld then
				slot.Card.Visible = false
				slot.Leader:SetVisible(false)
				continue
			end

			if slot.BoundModel ~= model then
				slot.BoundModel = model
				slot.Spring:Reset(nil)
			end

			local headWorld = anchorWorld + Vector3.new(0, 1.85, 0)
			local cardSize = Vector2.new(208, 60)
			local offset = Vector2.new(-104, -78)
			local anchorPx, targetPos, visible = SpatialProjector.ProjectWorldPoint(headWorld, offset, cardSize, true)

			if not visible then
				slot.Card.Visible = false
				slot.Leader:SetVisible(false)
				continue
			end

			if isMobile then
				local left = MobileHudLayout.GetBannerLeft()
				local row = if bossCard.Visible then MobileHudLayout.BannerRow2 else 0
				local top = MobileHudLayout.GetTop()
				targetPos = Vector2.new(
					math.clamp(targetPos.X, left, math.max(left, MobileHudLayout.GetBannerRight() - cardSize.X)),
					math.clamp(targetPos.Y, top + row, top + MobileHudLayout.BannerRow2)
				)
			end

			local smoothPos = slot.Spring:Step(targetPos, dt)
			slot.Card.Position = UDim2.fromOffset(math.floor(smoothPos.X + 0.5), math.floor(smoothPos.Y + 0.5))
			slot.Card.Visible = true

			local displayName = readStrAttr(model, ATTR.MonsterDisplayName, "Monster")
			local hp = readNumAttr(model, ATTR.MonsterHealth, 0)
			local maxHp = math.max(1, readNumAttr(model, ATTR.MonsterMaxHealth, 1))
			local armorIntact = readNumAttr(model, ATTR.MonsterArmorIntact, 0)
			local armorTotal = readNumAttr(model, ATTR.MonsterArmorTotal, 0)
			local coreExposed = model:GetAttribute(ATTR.MonsterCoreExposed) == true
			local sacBroken = model:GetAttribute(ATTR.MonsterSacDestroyed) == true
			local crippled = model:GetAttribute(ATTR.MonsterCrippled) == true
			local telegraph = readStrAttr(model, ATTR.MonsterTelegraphState, "None")
			local staggeredUntil = readNumAttr(model, ATTR.MonsterStaggeredUntil, 0)
			local isStaggered = Workspace:GetServerTimeNow() < staggeredUntil

			slot.NameLbl.Text = displayName
			slot.HpLbl.Text = tostring(math.floor(hp + 0.5))
			slot.ArmorPipBar.SetRatio(if armorTotal > 0 then math.clamp(armorIntact / armorTotal, 0, 1) else 0, ShdUiTheme.Colors.TextPrimary)
			slot.HpBar.SetRatio(math.clamp(hp / maxHp, 0, 1), ShdUiTheme.Colors.SignalOrange)

			if telegraph ~= "None" or isStaggered then
				slot.Card.Size = UDim2.fromOffset(208, 60)
				slot.SubRow.Visible = false
				slot.AlertBox.Visible = true
				if isStaggered then
					slot.AlertBox.BackgroundColor3 = ShdUiTheme.Colors.OrangeDim
					slot.AlertTag.Text = if coreExposed then "Staggered, hit the core" else "Staggered"
					slot.Accent.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
				else
					slot.AlertBox.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
					slot.AlertTag.Text = telegraph .. " incoming"
					slot.Accent.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
				end
			else
				slot.AlertBox.Visible = false
				local showTelemetry = scanActive or coreExposed or crippled or armorIntact < armorTotal or sacBroken
				slot.SubRow.Visible = showTelemetry
				slot.Card.Size = UDim2.fromOffset(208, if showTelemetry then 60 else 38)
				slot.Accent.BackgroundColor3 = if coreExposed then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.SignalOrange

				if showTelemetry then
					-- Only what changes how to fight it: a tag that says "nothing special" is noise
					slot.ArmorTag.Text = string.format("Armor %d/%d", armorIntact, armorTotal)
					slot.ArmorTag.Visible = armorTotal > 0
					slot.ArmorTag.TextColor3 = if armorIntact > 0 then ShdUiTheme.Colors.TextPrimary else ShdUiTheme.Colors.TextMuted
					slot.CoreTag.Text = "Core open"
					slot.CoreTag.Visible = coreExposed
					slot.CoreTag.TextColor3 = ShdUiTheme.Colors.CriticalRed
					slot.SacTag.Text = "Acid"
					slot.SacTag.Visible = not sacBroken
					slot.SacTag.TextColor3 = ShdUiTheme.Colors.AcidLime
					slot.LegTag.Text = "Limping"
					slot.LegTag.Visible = crippled
					slot.LegTag.TextColor3 = ShdUiTheme.Colors.SignalOrange
				end
			end

			local cardAttach = Vector2.new(smoothPos.X + cardSize.X * 0.5, smoothPos.Y + slot.Card.AbsoluteSize.Y)
			slot.Leader:SetVisible(true)
			slot.Leader:SetColor(slot.Accent.BackgroundColor3, 0.28)
			slot.Leader:Update(anchorPx, cardAttach, 0)
		end
	end

	local cachedBoss: Model? = nil
	local cachedBossDist = math.huge
	local cachedRegulars: { { Model: Model, Dist: number } } = {}
	local scanAccum = 0.0

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			if destroyed then
				return
			end
			scanAccum += dt
			if scanAccum >= 0.08 then
				scanAccum = 0.0
				cachedBoss, cachedBossDist, cachedRegulars = collectMonsterTargets()
				updateBossHeader(cachedBoss, cachedBossDist)
			end

			updateRegularSpatialSlots(dt, cachedRegulars, focusClient:IsScanActive())

			local localChar = localPlayer.Character
			local pdUntil = if localChar then readNumAttr(localChar, ATTR.PerfectDodgeUntil, 0) else 0
			local pdRemaining = pdUntil - Workspace:GetServerTimeNow()
			if pdRemaining > 0.05 and localPlayer:GetAttribute("ShdTerminalOpen") ~= true then
				evadeBadge.Visible = true
				evadeLabel.Text = string.format("PERFECT EVADE +25%% COUNTER (%.1fs)", pdRemaining)
			else
				evadeBadge.Visible = false
			end
		end)
	)

	local self = {} :: MonsterHudClient
	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		gui:Destroy()
	end
	return self
end

return MonsterHudClient
