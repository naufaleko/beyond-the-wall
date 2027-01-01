--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MasteryConfig = require(SurvivalShared:WaitForChild("MasteryConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local Theme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local C = Theme.Colors
local ATTR = SurvivalTypes.Attributes
local player = Players.LocalPlayer

local AMBER = Color3.fromRGB(242, 169, 34)
local GOLD = Color3.fromRGB(247, 201, 72)

-- Change these to add or remove boxes
local HP_SEGMENTS = 10
local ENERGY_SEGMENTS = 20
local FOCUS_SEGMENTS = 12
local XP_SEGMENTS = 10

local ShdWaistVitals = {}

local function formatCommaInt(value: number): string
	local n = math.floor(value + 0.5)
	local s = tostring(n)
	local formatted = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
	while formatted ~= s do
		s = formatted
		formatted = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
	end
	return formatted
end

local function label(parent: Instance, x: number, y: number, h: number, color: Color3, right: boolean?, textSize: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.new(1, -x * 2, 0, h)
	l.Font = Theme.Fonts.Heavy
	l.TextSize = textSize or 13
	l.TextColor3 = color
	l.TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	l.ZIndex = 5
	Theme.StyleWorldText(l, 0.14)
	l.Parent = parent
	return l
end

local function row(parent: Instance, y: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(0, y)
	f.Size = UDim2.new(1, 0, 0, h)
	f.BackgroundColor3 = C.Obsidian
	f.BackgroundTransparency = 0.05
	f.BorderSizePixel = 0
	f.Parent = parent
	Theme.AddStroke(f, C.HairlineBright, 1, 0.42)
	return f
end

function ShdWaistVitals.Create(bars: Frame, root: Frame, compact: boolean)
	bars.Position = UDim2.fromOffset(120, 4)
	bars.Size = UDim2.new(1, -130, 0, 60)

	label(bars, 0, 0, 14, C.TextSecondary, false, 12).Text = "HP"
	local hpText = label(bars, 0, 0, 14, C.TextPrimary, true, 13)
	local hp = Theme.CreateSegmentedBar(bars, "HealthBoxes", UDim2.fromOffset(0, 15), UDim2.new(1, 0, 0, 15), HP_SEGMENTS, C.SignalOrange, 4)
	label(bars, 0, 33, 14, C.TextSecondary, false, 12).Text = "ENERGY"
	local energyText = label(bars, 0, 33, 14, C.TextPrimary, true, 13)
	local energy = Theme.CreateSegmentedBar(bars, "EnergyBoxes", UDim2.fromOffset(0, 48), UDim2.new(1, 0, 0, 9), ENERGY_SEGMENTS, C.TextPrimary, 3)

	local focusText: TextLabel?, statusText: TextLabel?, medText: TextLabel? = nil, nil, nil
	local focus: any = nil
	if not compact then
		local focusRow = row(root, 72, 26)
		Theme.AddLeftAccent(focusRow, C.PostureCyan, 3)
		label(focusRow, 10, 0, 26, C.PostureCyan, false, 13).Text = "FOCUS"
		focus = Theme.CreateSegmentedBar(focusRow, "FocusBoxes", UDim2.fromOffset(66, 8), UDim2.new(1, -158, 0, 10), FOCUS_SEGMENTS, C.PostureCyan, 4)
		focusText = label(focusRow, 8, 0, 26, C.TextPrimary, true, 12)
		local statusRow = row(root, 102, 24)
		statusText = label(statusRow, 10, 0, 24, C.SafeEmerald, false, 12)
		medText = label(statusRow, 8, 0, 24, C.TextPrimary, true, 12)
	end

	-- Local player's Level, segmented XP bar, and +XP popup inside the 3D waist HUD
	local xpRowY = if compact then 72 else 130
	local xpRowH = if compact then 32 else 36
	local xpRow = row(root, xpRowY, xpRowH)
	xpRow.Name = "WaistLevelXpRow"
	Theme.AddLeftAccent(xpRow, AMBER, 3)
	local xpRowStroke = Theme.AddStroke(xpRow, AMBER, 1.2, 0.45)

	local lvLbl = label(xpRow, 10, 2, 16, C.SignalOrange, false, 13)
	lvLbl.Font = Theme.Fonts.Mono
	lvLbl.Text = "LV 1"

	local xpLbl = label(xpRow, 10, 2, 16, AMBER, true, 12)
	xpLbl.Font = Theme.Fonts.Mono
	xpLbl.Text = "XP 0 / 120 (0%)"

	local xpBar = Theme.CreateSegmentedBar(
		xpRow,
		"WaistXpBoxes",
		UDim2.fromOffset(10, if compact then 20 else 22),
		UDim2.new(1, -18, 0, if compact then 8 else 9),
		XP_SEGMENTS,
		AMBER,
		4
	)

	local lastLv: number? = nil
	local lastXp: number? = nil
	local xpRefreshQueued = false

	local function spawnWaistXpPopup(text: string, isLevelUp: boolean)
		local col = if isLevelUp then GOLD else AMBER
		local pop = Instance.new("TextLabel")
		pop.AnchorPoint = Vector2.new(1, 1)
		pop.Position = UDim2.new(1, -2, 0, -2)
		pop.Size = UDim2.fromOffset(168, 22)
		pop.BackgroundTransparency = 1
		pop.Font = Theme.Fonts.Mono
		pop.TextSize = if isLevelUp then 15 else 13
		pop.TextXAlignment = Enum.TextXAlignment.Right
		pop.TextColor3 = col
		pop.TextStrokeColor3 = Color3.new(0, 0, 0)
		pop.TextStrokeTransparency = 0.1
		pop.Text = text
		pop.ZIndex = 12
		pop.Parent = xpRow

		TweenService:Create(
			pop,
			TweenInfo.new(if isLevelUp then 1.8 else 1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.new(1, -2, 0, -24), TextTransparency = 1, TextStrokeTransparency = 1 }
		):Play()
		task.delay(if isLevelUp then 1.85 else 1.3, function()
			if pop.Parent then
				pop:Destroy()
			end
		end)

		if isLevelUp then
			xpRowStroke.Color = GOLD
			task.delay(1.1, function()
				if xpRowStroke.Parent then
					xpRowStroke.Color = AMBER
				end
			end)
		end
	end

	local function refreshWaistXp(allowPopup: boolean)
		local lvRaw = player:GetAttribute(ATTR.AgentLevel)
		local xpRaw = player:GetAttribute(ATTR.AgentXp)
		local nextRaw = player:GetAttribute(ATTR.AgentNextXp)
		local lv = math.max(1, math.floor(if typeof(lvRaw) == "number" then lvRaw else (lastLv or 1)))
		local curXp = math.max(0, math.floor(if typeof(xpRaw) == "number" then xpRaw else (lastXp or 0)))
		local nextXp = if typeof(nextRaw) == "number" and nextRaw > 0
			then math.floor(nextRaw)
			elseif lv >= MasteryConfig.MaxAgentLevel then 0
			else MasteryConfig.GetAgentXpForNextLevel(lv)

		local popupMsg: string? = nil
		local isLvlUp = false
		if allowPopup and lastLv ~= nil and lastXp ~= nil then
			if lv > lastLv then
				popupMsg = string.format("LEVEL UP! LV %d", lv)
				isLvlUp = true
			elseif curXp > lastXp then
				popupMsg = string.format("+%d XP", curXp - lastXp)
			end
		end
		lastLv = lv
		lastXp = curXp

		lvLbl.Text = string.format("LV %d", lv)
		if nextXp <= 0 then
			xpLbl.Text = "XP MAX"
			xpBar.SetRatio(1, GOLD)
		else
			local pct = math.clamp(curXp / nextXp, 0, 1)
			xpLbl.Text = string.format("XP %s/%s (%d%%)", formatCommaInt(curXp), formatCommaInt(nextXp), math.floor(pct * 100 + 0.5))
			xpBar.SetRatio(pct, AMBER)
		end
		if popupMsg then
			spawnWaistXpPopup(popupMsg, isLvlUp)
		end
	end

	local function scheduleXpRefresh(allowPopup: boolean)
		if xpRefreshQueued then
			return
		end
		xpRefreshQueued = true
		task.defer(function()
			xpRefreshQueued = false
			if xpRow.Parent then
				refreshWaistXp(allowPopup)
			end
		end)
	end

	local conns: { RBXScriptConnection } = {
		player:GetAttributeChangedSignal(ATTR.AgentLevel):Connect(function()
			scheduleXpRefresh(true)
		end),
		player:GetAttributeChangedSignal(ATTR.AgentXp):Connect(function()
			scheduleXpRefresh(true)
		end),
		player:GetAttributeChangedSignal(ATTR.AgentNextXp):Connect(function()
			scheduleXpRefresh(false)
		end),
	}
	root.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
	end)
	refreshWaistXp(false)

	return function(data: any)
		hp.SetRatio(data.Hp, if data.Downed or data.Hp < 0.33 then C.CriticalRed else C.SignalOrange)
		hpText.Text = string.format("%d%%", math.floor(data.Hp * 100 + 0.5))
		energy.SetRatio(data.Energy, if data.ShieldBreak then C.CriticalRed elseif data.EnergyLow then C.AmberWarning else C.TextPrimary)
		energyText.Text = tostring(math.floor(data.EnergyValue + 0.5))
		if not (focus and focusText and statusText and medText) then
			return
		end

		local now = os.clock()
		local activeEnd = tonumber(player:GetAttribute("ShdFocusScanActiveUntil")) or 0
		local readyAt = tonumber(player:GetAttribute("ShdFocusScanCooldownUntil")) or 0
		local startedAt = tonumber(player:GetAttribute("ShdLastFocusScanAt")) or 0
		if now < activeEnd then
			focus.SetRatio((activeEnd - now) / math.max(0.1, activeEnd - startedAt), C.PostureCyan)
			focusText.Text = string.format("ON %dS", math.ceil(activeEnd - now))
		elseif now < readyAt then
			focus.SetRatio(0, C.SignalOrange)
			focusText.Text = "WAIT"
		else
			focus.SetRatio(1, C.PostureCyan)
			focusText.Text = "[C] READY"
		end

		local text, color = "BODY STABLE", C.SafeEmerald
		if data.Bleeding then
			text, color = "BLEEDING [H]", C.CriticalRed
		elseif data.Broken then
			text, color = "FRACTURE [T]", C.CriticalRed
		elseif data.Damaged then
			text, color = "WOUNDED [J]", C.AmberWarning
		end
		statusText.Text, statusText.TextColor3 = text, color
		medText.Text = string.format("BND %d  SPL %d  KIT %d", data.Counts.Bandage, data.Counts.Splint, data.Counts.FieldMedkit)
	end
end

return ShdWaistVitals
