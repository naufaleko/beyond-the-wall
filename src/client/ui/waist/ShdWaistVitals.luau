--!strict
local Players = game:GetService("Players")

local Theme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local C = Theme.Colors
local player = Players.LocalPlayer

-- Change these to add or remove boxes
local HP_SEGMENTS = 10
local ENERGY_SEGMENTS = 20
local FOCUS_SEGMENTS = 12

local ShdWaistVitals = {}

local function label(parent: Instance, x: number, y: number, h: number, color: Color3, right: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.new(1, -x * 2, 0, h)
	l.Font = Theme.Fonts.Heavy
	l.TextSize = 11
	l.TextColor3 = color
	l.TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	l.ZIndex = 5
	l.Parent = parent
	return l
end

local function row(parent: Instance, y: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(0, y)
	f.Size = UDim2.new(1, 0, 0, h)
	f.BackgroundColor3 = C.Obsidian
	f.BackgroundTransparency = 0.08
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

function ShdWaistVitals.Create(bars: Frame, root: Frame, compact: boolean)
	bars.Position = UDim2.fromOffset(115, 5)
	bars.Size = UDim2.new(1, -124, 0, 48)

	label(bars, 0, 0, 11, C.TextMuted).Text = "HP"
	local hpText = label(bars, 0, 0, 11, C.TextPrimary, true)
	local hp = Theme.CreateSegmentedBar(bars, "HealthBoxes", UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, 14), HP_SEGMENTS, C.SignalOrange, 4)
	label(bars, 0, 28, 11, C.TextMuted).Text = "ENERGY"
	local energyText = label(bars, 0, 28, 11, C.TextPrimary, true)
	local energy = Theme.CreateSegmentedBar(bars, "EnergyBoxes", UDim2.fromOffset(0, 40), UDim2.new(1, 0, 0, 7), ENERGY_SEGMENTS, C.TextPrimary, 4)

	local focusText: TextLabel?, statusText: TextLabel?, medText: TextLabel? = nil, nil, nil
	local focus: any = nil
	if not compact then
		local focusRow = row(root, 62, 22)
		Theme.AddLeftAccent(focusRow, C.PostureCyan, 3)
		label(focusRow, 9, 0, 22, C.PostureCyan).Text = "FOCUS"
		focus = Theme.CreateSegmentedBar(focusRow, "FocusBoxes", UDim2.fromOffset(58, 7), UDim2.new(1, -134, 0, 8), FOCUS_SEGMENTS, C.PostureCyan, 4)
		focusText = label(focusRow, 7, 0, 22, C.TextPrimary, true)
		local statusRow = row(root, 88, 20)
		statusText = label(statusRow, 9, 0, 20, C.SafeEmerald)
		medText = label(statusRow, 7, 0, 20, C.TextSecondary, true)
	end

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
			-- Use the real scan length so the bar drains from the first second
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
			text, color = "FRACTURE [G]", C.CriticalRed
		elseif data.Damaged then
			text, color = "WOUNDED [J]", C.AmberWarning
		end
		statusText.Text, statusText.TextColor3 = text, color
		medText.Text = string.format("BND %d  SPL %d  KIT %d", data.Counts.Bandage, data.Counts.Splint, data.Counts.FieldMedkit)
	end
end

return ShdWaistVitals
