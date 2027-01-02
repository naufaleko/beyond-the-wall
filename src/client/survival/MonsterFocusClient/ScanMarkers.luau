--!strict

-- Remembers what a scan found. A target has the full scan look first, then an upside-down triangle
-- and a soft glow until its marker time is over. A scanned monster stays known until it dies: from its
-- first hit on it keeps a small health bar, also when the marker is long gone.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local UiFolder = script.Parent.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local FocusHelpers = require(script.Parent.FocusHelpers)

local ATTR = SurvivalTypes.Attributes
local COLORS = ShdUiTheme.Colors

local BLINK_LAST_SEC = 4.0
local COMPONENT_CACHE_SEC = 0.5
-- A monster that streamed out may come back, so it stays known this long
local MISSING_SEC = 90.0
local HIT_MEMORY_SEC = 15.0
local MAX_LOOT_TRIANGLES = 18
local GUI_MAX_DISTANCE = 420.0
local BAR_WIDTH_NEAR = 58
local BAR_WIDTH_FAR = 34
local BAR_HEIGHT = 5

export type LootKind = "Drop" | "Satchel" | "Cache"

export type HighlightStyle = {
	FillColor: Color3,
	OutlineColor: Color3,
	FillTransparency: number,
	OutlineTransparency: number,
}

type ComponentPart = {
	Part: BasePart,
	Kind: string,
	Prio: number,
}

type ScanRecord = {
	Target: Instance,
	IsMonster: boolean,
	Loot: LootKind?,
	FullUntil: number,
	MarkedUntil: number,
	Attacked: boolean,
	LastHitAt: number,
	MissingSince: number?,
	Dist: number,
	Present: boolean,
	Gui: BillboardGui?,
	Triangle: TextLabel?,
	Bar: Frame?,
	BarFill: Frame?,
	BarLag: Frame?,
	BarRatio: number,
	Bracket: { Gui: BillboardGui, Tag: TextLabel, Warn: TextLabel }?,
	Components: { ComponentPart },
	ComponentsAt: number,
}

type ActiveHighlight = {
	Highlight: Highlight,
	Style: HighlightStyle,
}

type Candidate = {
	Target: Instance,
	Style: HighlightStyle,
	Score: number,
}

export type ScanMarkers = {
	MarkMonster: (self: ScanMarkers, model: Model, fullUntil: number) -> (),
	MarkLoot: (self: ScanMarkers, target: BasePart, kind: LootKind, fullUntil: number) -> (),
	NoteHit: (self: ScanMarkers, model: Model) -> (),
	Refresh: (self: ScanMarkers, now: number, viewerPos: Vector3?, hidden: boolean, maxHighlights: number) -> (),
	Step: (self: ScanMarkers, now: number) -> (),
	GetTrackedMonsters: (self: ScanMarkers) -> { Model },
	IsFullScan: (self: ScanMarkers, model: Model) -> boolean,
	HasAny: (self: ScanMarkers) -> boolean,
	Destroy: (self: ScanMarkers) -> (),
}

-- Weak points first, then sacs and tendons, plates last
local COMPONENT_PRIORITY: { [string]: number } = table.freeze({
	WeakpointCore = 1,
	AcidSac = 2,
	ElementalSac = 2,
	LegTendon = 3,
	ArmorPlate = 4,
})

local function style(fill: Color3, outline: Color3, fillAlpha: number, outlineAlpha: number): HighlightStyle
	return table.freeze({
		FillColor = fill,
		OutlineColor = outline,
		FillTransparency = fillAlpha,
		OutlineTransparency = outlineAlpha,
	}) :: HighlightStyle
end

local LIME_EDGE = Color3.fromRGB(220, 252, 165)
local CYAN_EDGE = Color3.fromRGB(165, 243, 252)

local MONSTER_SCAN_STYLE = style(COLORS.SignalOrange, COLORS.OrangeGlow, 0.86, 0.24)
local MONSTER_MARKED_STYLE = style(COLORS.SignalOrange, COLORS.OrangeGlow, 0.94, 0.38)

local LOOT_SCAN_STYLES: { [string]: HighlightStyle } = table.freeze({
	Drop = style(COLORS.AcidLime, LIME_EDGE, 0.50, 0.08),
	Satchel = style(COLORS.SignalOrange, COLORS.OrangeGlow, 0.48, 0.08),
	Cache = style(COLORS.PostureCyan, CYAN_EDGE, 0.72, 0.14),
})

local LOOT_MARKED_STYLES: { [string]: HighlightStyle } = table.freeze({
	Drop = style(COLORS.AcidLime, LIME_EDGE, 0.66, 0.16),
	Satchel = style(COLORS.SignalOrange, COLORS.OrangeGlow, 0.66, 0.16),
	Cache = style(COLORS.PostureCyan, CYAN_EDGE, 0.82, 0.26),
})

local LOOT_COLORS: { [string]: Color3 } = table.freeze({
	Drop = COLORS.AcidLime,
	Satchel = COLORS.OrangeGlow,
	Cache = COLORS.PostureCyan,
})

local localPlayer = Players.LocalPlayer

local componentStyles: { [string]: HighlightStyle } = {}
for kind, spec in MonsterConfig.HighlightStyles :: { [string]: MonsterConfig.ComponentHighlightStyle } do
	local isArmor = kind == "ArmorPlate"
	componentStyles[kind] = style(
		if isArmor then COLORS.SignalOrange else spec.FillColor,
		if isArmor then COLORS.OrangeGlow else spec.OutlineColor,
		spec.FillTransparency,
		spec.OutlineTransparency
	)
end

-- The mesh players see is a sibling of the invisible collider that carries the tag
local function visiblePartOf(target: BasePart): BasePart?
	local parent = target.Parent
	if parent then
		local visual = parent:FindFirstChild(target.Name .. "_Visual3D")
		if visual and visual:IsA("BasePart") and visual.Transparency < 0.95 then
			return visual
		end
	end
	return if target.Transparency < 0.95 then target else nil
end

local function topOffset(part: BasePart): number
	local cf, size = part.CFrame, part.Size
	return 0.5 * (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z)
end

local function readNumber(inst: Instance, name: string, fallback: number): number
	local raw = inst:GetAttribute(name)
	return if typeof(raw) == "number" then raw else fallback
end

local ScanMarkers = {}

function ScanMarkers.new(folder: Instance, onDetected: (isThreat: boolean) -> ()): ScanMarkers
	local records: { [Instance]: ScanRecord } = {}
	local highlights: { [Instance]: ActiveHighlight } = {}
	local tracked: { Model } = {}
	local isHidden = false

	local function getPlayerGui(): PlayerGui?
		return localPlayer:FindFirstChildOfClass("PlayerGui")
	end

	-- ------------------------------------------------------------------ marker gui
	local function createGui(record: ScanRecord, anchor: BasePart, playerGui: Instance)
		local lift: number
		if record.IsMonster then
			local boxCf, boxSize = (record.Target :: Model):GetBoundingBox()
			lift = math.clamp(boxCf.Y + boxSize.Y * 0.5 - anchor.Position.Y, 1.0, 14.0) + 0.9
		else
			lift = topOffset(anchor) + 0.8
		end

		local gui = Instance.new("BillboardGui")
		gui.Name = "ScanMarker"
		gui.Adornee = anchor
		gui.Size = UDim2.fromOffset(72, 56)
		gui.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
		-- The bottom edge sits on the target, so the triangle tip points at it from any distance
		gui.SizeOffset = Vector2.new(0, 0.5)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.MaxDistance = GUI_MAX_DISTANCE
		gui.ResetOnSpawn = false
		gui.Enabled = not isHidden

		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Vertical
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Bottom
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, 2)
		list.Parent = gui

		local triangle = Instance.new("TextLabel")
		triangle.Name = "Triangle"
		triangle.LayoutOrder = 1
		triangle.Size = UDim2.fromOffset(28, if record.IsMonster then 20 else 17)
		triangle.BackgroundTransparency = 1
		triangle.FontFace = ShdUiTheme.Fonts.Heavy
		triangle.TextSize = if record.IsMonster then 22 else 18
		triangle.TextColor3 = if record.Loot then LOOT_COLORS[record.Loot] else COLORS.SignalOrange
		triangle.Text = "▼"
		ShdUiTheme.StyleHoloText(triangle, 0.35)
		triangle.Visible = false
		triangle.Parent = gui

		if record.IsMonster then
			local bar = Instance.new("Frame")
			bar.Name = "HealthBar"
			bar.LayoutOrder = 2
			bar.Size = UDim2.fromOffset(BAR_WIDTH_NEAR, BAR_HEIGHT)
			bar.BackgroundColor3 = COLORS.Obsidian
			bar.BackgroundTransparency = 0.25
			bar.BorderSizePixel = 0
			bar.Visible = false
			bar.Parent = gui

			local stroke = Instance.new("UIStroke")
			stroke.Color = COLORS.Obsidian
			stroke.Transparency = 0.35
			stroke.Thickness = 1
			stroke.Parent = bar

			-- The pale strip behind the fill follows late, so the size of a hit can be read
			local lag = Instance.new("Frame")
			lag.Name = "Lag"
			lag.Size = UDim2.fromScale(1, 1)
			lag.BackgroundColor3 = COLORS.TextPrimary
			lag.BackgroundTransparency = 0.25
			lag.BorderSizePixel = 0
			lag.Parent = bar

			local fill = Instance.new("Frame")
			fill.Name = "Fill"
			fill.Size = UDim2.fromScale(1, 1)
			fill.BackgroundColor3 = COLORS.SignalOrange
			fill.BorderSizePixel = 0
			fill.ZIndex = 2
			fill.Parent = bar

			record.Bar, record.BarFill, record.BarLag = bar, fill, lag
		end

		gui.Parent = playerGui
		CollectionService:AddTag(gui, "ShdWorldBillboard")
		record.Gui, record.Triangle = gui, triangle
		record.BarRatio = -1.0
	end

	local function removeGui(record: ScanRecord)
		if record.Gui then
			record.Gui:Destroy()
		end
		record.Gui, record.Triangle = nil, nil
		record.Bar, record.BarFill, record.BarLag = nil, nil, nil
	end

	local function removeBracket(record: ScanRecord)
		if record.Bracket then
			record.Bracket.Gui:Destroy()
			record.Bracket = nil
		end
	end

	local function updateBar(record: ScanRecord)
		local bar, fill, lag = record.Bar, record.BarFill, record.BarLag
		if not bar or not fill or not lag then
			return
		end
		local near = math.clamp((record.Dist - 50.0) / 150.0, 0.0, 1.0)
		bar.Size = UDim2.fromOffset(
			math.floor(BAR_WIDTH_NEAR + (BAR_WIDTH_FAR - BAR_WIDTH_NEAR) * near + 0.5),
			if near > 0.7 then BAR_HEIGHT - 1 else BAR_HEIGHT
		)
		local maxHealth = math.max(1.0, readNumber(record.Target, ATTR.MonsterMaxHealth, 1.0))
		local ratio = math.clamp(readNumber(record.Target, ATTR.MonsterHealth, maxHealth) / maxHealth, 0.0, 1.0)
		if ratio == record.BarRatio then
			return
		end
		local first = record.BarRatio < 0.0
		record.BarRatio = ratio
		fill.Size = UDim2.fromScale(ratio, 1)
		if first then
			lag.Size = UDim2.fromScale(ratio, 1)
		else
			TweenService:Create(
				lag,
				TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.18),
				{ Size = UDim2.fromScale(ratio, 1) }
			):Play()
		end
	end

	-- ------------------------------------------------------------------ highlights
	local function removeHighlight(target: Instance, instant: boolean)
		local active = highlights[target]
		if not active then
			return
		end
		highlights[target] = nil
		local hl = active.Highlight
		if instant or not target:IsDescendantOf(Workspace) then
			hl:Destroy()
			return
		end
		local tween = TweenService:Create(
			hl,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ FillTransparency = 1.0, OutlineTransparency = 1.0 }
		)
		tween.Completed:Connect(function()
			hl:Destroy()
		end)
		tween:Play()
	end

	local function applyHighlight(target: Instance, wanted: HighlightStyle)
		local active = highlights[target]
		if active and active.Highlight.Parent and active.Style == wanted then
			return
		end
		local hl: Highlight
		if active and active.Highlight.Parent then
			hl = active.Highlight
		else
			hl = Instance.new("Highlight")
			hl.Name = "MonsterFocusHighlight"
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.FillTransparency = 1.0
			hl.OutlineTransparency = 1.0
			hl.Adornee = target
			hl.Parent = folder
		end
		hl.FillColor = wanted.FillColor
		hl.OutlineColor = wanted.OutlineColor
		highlights[target] = { Highlight = hl, Style = wanted }
		TweenService:Create(hl, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FillTransparency = wanted.FillTransparency,
			OutlineTransparency = wanted.OutlineTransparency,
		}):Play()
	end

	local function getComponents(record: ScanRecord, now: number): { ComponentPart }
		if now - record.ComponentsAt < COMPONENT_CACHE_SEC then
			return record.Components
		end
		record.ComponentsAt = now
		local found: { ComponentPart } = {}
		for _, desc in record.Target:GetDescendants() do
			if not desc:IsA("BasePart") or desc.Transparency >= 0.95 then
				continue
			end
			local kind = desc:GetAttribute(ATTR.MonsterComponentKind)
			if
				typeof(kind) == "string"
				and componentStyles[kind]
				and desc:GetAttribute(ATTR.MonsterComponentBroken) ~= true
			then
				table.insert(found, { Part = desc, Kind = kind, Prio = COMPONENT_PRIORITY[kind] or 9 })
			end
		end
		table.sort(found, function(a, b)
			return a.Prio < b.Prio
		end)
		record.Components = found
		return found
	end

	-- ------------------------------------------------------------------ records
	local function dropRecord(target: Instance)
		local record = records[target]
		if record then
			removeGui(record)
			removeBracket(record)
			records[target] = nil
		end
	end

	local function getRecord(target: Instance, isMonster: boolean, loot: LootKind?): (ScanRecord, boolean)
		local found = records[target]
		if found then
			return found, false
		end
		local created: ScanRecord = {
			Target = target,
			IsMonster = isMonster,
			Loot = loot,
			FullUntil = 0.0,
			MarkedUntil = 0.0,
			Attacked = false,
			LastHitAt = -math.huge,
			MissingSince = nil,
			Dist = math.huge,
			Present = false,
			Gui = nil,
			Triangle = nil,
			Bar = nil,
			BarFill = nil,
			BarLag = nil,
			BarRatio = -1.0,
			Bracket = nil,
			Components = {},
			ComponentsAt = -math.huge,
		}
		records[target] = created
		return created, true
	end

	local function extend(record: ScanRecord, fullUntil: number)
		record.FullUntil = math.max(record.FullUntil, fullUntil)
		record.MarkedUntil = math.max(record.MarkedUntil, fullUntil + MonsterConfig.FocusScanMarkerSec)
	end

	-- False when there is nothing left to show for this target
	local function checkRecord(record: ScanRecord, now: number): boolean
		local target = record.Target
		record.Present = target:IsDescendantOf(Workspace)
		if record.Present then
			record.MissingSince = nil
		elseif not record.MissingSince then
			record.MissingSince = now
		end

		if record.IsMonster then
			if record.Present then
				if target:GetAttribute(ATTR.MonsterAlive) ~= true then
					return false
				end
				local maxHealth = readNumber(target, ATTR.MonsterMaxHealth, 0.0)
				local isHurt = readNumber(target, ATTR.MonsterHealth, maxHealth) < maxHealth
				record.Attacked = isHurt or (now - record.LastHitAt) < HIT_MEMORY_SEC
			end
			return record.Present or now - (record.MissingSince or now) < MISSING_SEC
		end

		local depletedUntil = target:GetAttribute(ATTR.SalvageCacheDepletedUntil)
		if typeof(depletedUntil) == "number" and Workspace:GetServerTimeNow() < depletedUntil then
			return false
		end
		return now < record.MarkedUntil
	end

	local function updateBracket(record: ScanRecord, anchor: BasePart, playerGui: Instance)
		local model = record.Target :: Model
		local bracket = record.Bracket
		if not bracket then
			local gui, tag, warn = FocusHelpers.createArTargetBracketGui(anchor, playerGui)
			gui.MaxDistance = GUI_MAX_DISTANCE
			bracket = { Gui = gui, Tag = tag, Warn = warn }
			record.Bracket = bracket
		end
		bracket.Gui.Enabled = not isHidden
		bracket.Warn.Visible = localPlayer:GetAttribute("SurvivalTrackScanner") == true
			and model:GetAttribute("MonsterAlertState") == "Spotted"
		local armor = model:GetAttribute(ATTR.MonsterArmorIntact)
		local weakness = if model:GetAttribute(ATTR.MonsterCoreExposed) == true
			then "CORE!"
			elseif typeof(armor) == "number" and armor > 0 then string.format("ARM %d", math.floor(armor))
			else "WEAKPOINT"
		bracket.Tag.Text =
			string.format("SCAN %dm | %s", math.max(1, math.floor(record.Dist * 0.28 + 0.5)), weakness)
	end

	local self = {} :: ScanMarkers

	function self:MarkMonster(model: Model, fullUntil: number)
		local record, isNew = getRecord(model, true, nil)
		if isNew or os.clock() >= record.FullUntil then
			onDetected(true)
		end
		extend(record, fullUntil)
	end

	function self:MarkLoot(target: BasePart, kind: LootKind, fullUntil: number)
		local record, isNew = getRecord(target, false, kind)
		if isNew then
			onDetected(false)
		end
		extend(record, fullUntil)
	end

	function self:NoteHit(model: Model)
		local record = records[model]
		if record then
			record.LastHitAt = os.clock()
			record.Attacked = true
		end
	end

	function self:Refresh(now: number, viewerPos: Vector3?, hidden: boolean, maxHighlights: number)
		isHidden = hidden
		table.clear(tracked)
		local monsters: { ScanRecord } = {}
		local loot: { ScanRecord } = {}

		for target, record in records do
			if not checkRecord(record, now) then
				dropRecord(target)
				continue
			end
			if not record.Present then
				removeGui(record)
				removeBracket(record)
				continue
			end
			local pos = if record.IsMonster then (target :: Model):GetPivot().Position else (target :: BasePart).Position
			record.Dist = if viewerPos then (pos - viewerPos).Magnitude else math.huge
			table.insert(if record.IsMonster then monsters else loot, record)
		end

		local function byDistance(a: ScanRecord, b: ScanRecord): boolean
			return a.Dist < b.Dist
		end
		table.sort(monsters, byDistance)
		table.sort(loot, byDistance)

		-- Scores mix near bodies, near loot and weak points, so one monster cannot use up every highlight
		local candidates: { Candidate } = {}
		local function offer(target: Instance, wanted: HighlightStyle, score: number)
			-- Something that already glows keeps its place, or two targets at the same distance flicker
			local kept = if highlights[target] then 0.9 else 0.0
			table.insert(candidates, { Target = target, Style = wanted, Score = score - kept })
		end

		local playerGui = getPlayerGui()
		for i, record in monsters do
			local model = record.Target :: Model
			local isFull = now < record.FullUntil
			local isMarked = now < record.MarkedUntil
			-- While the scan runs, the bracket and the full health card already say all the marker would
			local wantsGui = not isFull and (isMarked or record.Attacked)
			local anchor = FocusHelpers.getMonsterAnchorPart(model)
			if not anchor or not playerGui then
				continue
			end
			if isMarked then
				table.insert(tracked, model)
				offer(model, if isFull then MONSTER_SCAN_STYLE else MONSTER_MARKED_STYLE, i)
			end
			if isFull then
				for k, component in getComponents(record, now) do
					offer(component.Part, componentStyles[component.Kind], i + 0.6 + k * 0.35)
				end
				updateBracket(record, anchor, playerGui)
			else
				removeBracket(record)
			end

			if record.Gui and (not wantsGui or record.Gui.Adornee ~= anchor) then
				removeGui(record)
			end
			if wantsGui and not record.Gui then
				createGui(record, anchor, playerGui)
			end
			if record.Gui and record.Triangle and record.Bar then
				record.Gui.Enabled = not hidden
				record.Triangle.Visible = isMarked
				record.Bar.Visible = record.Attacked
				if record.Attacked then
					updateBar(record)
				end
			end
		end

		for i, record in loot do
			local visual = visiblePartOf(record.Target :: BasePart)
			if not visual or not playerGui or not record.Loot then
				removeGui(record)
				continue
			end
			local styles = if now < record.FullUntil then LOOT_SCAN_STYLES else LOOT_MARKED_STYLES
			offer(visual, styles[record.Loot], 0.5 + i * 1.3)
			if i > MAX_LOOT_TRIANGLES or (record.Gui and record.Gui.Adornee ~= visual) then
				removeGui(record)
			end
			if i <= MAX_LOOT_TRIANGLES and not record.Gui then
				createGui(record, visual, playerGui)
			end
			if record.Gui and record.Triangle then
				record.Gui.Enabled = not hidden
				record.Triangle.Visible = true
			end
		end

		local wanted: { [Instance]: HighlightStyle } = {}
		if not hidden then
			table.sort(candidates, function(a, b)
				return a.Score < b.Score
			end)
			for i = 1, math.min(#candidates, maxHighlights) do
				wanted[candidates[i].Target] = candidates[i].Style
			end
		end
		for target in highlights do
			if not wanted[target] or not target:IsDescendantOf(Workspace) then
				removeHighlight(target, hidden)
			end
		end
		for target, wantedStyle in wanted do
			applyHighlight(target, wantedStyle)
		end
	end

	-- The last seconds blink, so nobody is surprised when a marker goes away
	function self:Step(now: number)
		for _, record in records do
			local triangle = record.Triangle
			if triangle then
				local left = record.MarkedUntil - now
				local alpha = if left < BLINK_LAST_SEC and left > 0.0
					then 0.5 - 0.5 * math.cos((BLINK_LAST_SEC - left) * math.pi * 3.0)
					else 0.0
				triangle.TextTransparency = alpha * 0.85
				triangle.TextStrokeTransparency = 0.35 + alpha * 0.6
			end
		end
	end

	function self:GetTrackedMonsters(): { Model }
		return tracked
	end

	function self:IsFullScan(model: Model): boolean
		local record = records[model]
		return record ~= nil and not isHidden and record.Present and os.clock() < record.FullUntil
	end

	function self:HasAny(): boolean
		return next(records) ~= nil or next(highlights) ~= nil
	end

	function self:Destroy()
		for target in records do
			dropRecord(target)
		end
		for target in highlights do
			removeHighlight(target, true)
		end
		table.clear(tracked)
	end

	return self
end

return ScanMarkers
