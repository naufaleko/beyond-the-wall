--!strict
-- Standalone mobile & Studio in-game tester for native 0.0-1.0 Roblox HapticEffect presets.
-- Flip ENABLED to false before public release.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ENABLED = false
if not ENABLED then
	return
end

local localPlayer = Players.LocalPlayer
if not localPlayer then
	return
end

local clientFolder = script.Parent
if not clientFolder then
	return
end

local HapticFeedbackClient = require(clientFolder:WaitForChild("HapticFeedbackClient") :: ModuleScript)
local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local HapticPresets = require(SharedFolder:WaitForChild("HapticPresets") :: ModuleScript)

local playerGui = localPlayer:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BTWHapticLabGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.DisplayOrder = 80
screenGui.Parent = playerGui

local intensityMult = 1.0

-- Toggle button (>= 44px touch target)
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ToggleHapticLab"
toggleBtn.Size = UDim2.fromOffset(112, 44)
toggleBtn.Position = UDim2.new(1, -124, 0, 12)
toggleBtn.BackgroundColor3 = Color3.fromRGB(13, 26, 35)
toggleBtn.BorderSizePixel = 0
toggleBtn.Font = Enum.Font.Code
toggleBtn.TextSize = 14
toggleBtn.TextColor3 = Color3.fromRGB(56, 189, 248)
toggleBtn.Text = "HAPTIC LAB"
toggleBtn.Parent = screenGui

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 8)
toggleCorner.Parent = toggleBtn

local toggleStroke = Instance.new("UIStroke")
toggleStroke.Color = Color3.fromRGB(56, 189, 248)
toggleStroke.Thickness = 1
toggleStroke.Parent = toggleBtn

-- Panel drawer
local panel = Instance.new("Frame")
panel.Name = "LabPanel"
panel.Size = UDim2.new(0, 340, 0.78, 0)
panel.Position = UDim2.new(1, -352, 0, 64)
panel.BackgroundColor3 = Color3.fromRGB(7, 16, 22)
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = screenGui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 12)
panelCorner.Parent = panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(45, 72, 92)
panelStroke.Thickness = 1
panelStroke.Parent = panel

local header = Instance.new("TextLabel")
header.Size = UDim2.new(1, -24, 0, 26)
header.Position = UDim2.fromOffset(12, 10)
header.BackgroundTransparency = 1
header.Font = Enum.Font.GothamBold
header.TextSize = 16
header.TextXAlignment = Enum.TextXAlignment.Left
header.TextColor3 = Color3.fromRGB(231, 241, 248)
header.Text = "Beyond the Wall Haptic Lab"
header.Parent = panel

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -24, 0, 20)
statusLbl.Position = UDim2.fromOffset(12, 36)
statusLbl.BackgroundTransparency = 1
statusLbl.Font = Enum.Font.Code
statusLbl.TextSize = 13
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.TextColor3 = Color3.fromRGB(164, 186, 200)
statusLbl.Text = if HapticFeedbackClient.IsSupported()
	then "Native HapticEffect: SUPPORTED (0.0-1.0)"
	else "Native HapticEffect: FALLBACK MODE"
statusLbl.Parent = panel

-- Intensity selector row (25% / 50% / 75% / 100%)
local multRow = Instance.new("Frame")
multRow.Size = UDim2.new(1, -24, 0, 44)
multRow.Position = UDim2.fromOffset(12, 62)
multRow.BackgroundTransparency = 1
multRow.Parent = panel

local multLayout = Instance.new("UIListLayout")
multLayout.FillDirection = Enum.FillDirection.Horizontal
multLayout.Padding = UDim.new(0, 6)
multLayout.Parent = multRow

local multButtons: { { btn: TextButton, val: number } } = {}
local multValues = { 0.25, 0.5, 0.75, 1.0 }

local function refreshMultButtons()
	for _, entry in ipairs(multButtons) do
		local active = math.abs(entry.val - intensityMult) < 0.01
		entry.btn.BackgroundColor3 = if active then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(18, 35, 47)
		entry.btn.TextColor3 = if active then Color3.fromRGB(6, 19, 28) else Color3.fromRGB(231, 241, 248)
	end
end

for _, val in ipairs(multValues) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.25, -5, 1, 0)
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.Code
	btn.TextSize = 14
	btn.Text = string.format("%d%%", math.round(val * 100))
	btn.Parent = multRow

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = btn

	btn.Activated:Connect(function()
		intensityMult = val
		refreshMultButtons()
	end)

	table.insert(multButtons, { btn = btn, val = val })
end
refreshMultButtons()

-- Scrolling preset list
local list = Instance.new("ScrollingFrame")
list.Size = UDim2.new(1, -24, 1, -168)
list.Position = UDim2.fromOffset(12, 114)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.fromOffset(0, 0)
list.Parent = panel

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 8)
listLayout.Parent = list

for _, presetId in ipairs(HapticPresets.Order) do
	local preset = HapticPresets.ById[presetId]
	if preset then
		local item = Instance.new("TextButton")
		item.Name = "Cue_" .. preset.Id
		item.Size = UDim2.new(1, -6, 0, 52)
		item.BackgroundColor3 = Color3.fromRGB(13, 26, 35)
		item.BorderSizePixel = 0
		item.AutoButtonColor = true
		item.Text = ""
		item.Parent = list

		local itemCorner = Instance.new("UICorner")
		itemCorner.CornerRadius = UDim.new(0, 8)
		itemCorner.Parent = item

		local itemStroke = Instance.new("UIStroke")
		itemStroke.Color = Color3.fromRGB(36, 58, 74)
		itemStroke.Thickness = 1
		itemStroke.Parent = item

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -78, 0, 22)
		title.Position = UDim2.fromOffset(12, 6)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamMedium
		title.TextSize = 15
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = Color3.fromRGB(231, 241, 248)
		title.Text = preset.Name
		title.Parent = item

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(1, -78, 0, 18)
		sub.Position = UDim2.fromOffset(12, 28)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.Gotham
		sub.TextSize = 13
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextColor3 = Color3.fromRGB(164, 186, 200)
		sub.Text = preset.Group .. " / " .. preset.Profile
		sub.Parent = item

		local dur = Instance.new("TextLabel")
		dur.Size = UDim2.fromOffset(64, 24)
		dur.Position = UDim2.new(1, -72, 0.5, -12)
		dur.BackgroundTransparency = 1
		dur.Font = Enum.Font.Code
		dur.TextSize = 13
		dur.TextXAlignment = Enum.TextXAlignment.Right
		dur.TextColor3 = Color3.fromRGB(56, 189, 248)
		dur.Text = string.format("%dms", math.round(preset.DurationSec * 1000))
		dur.Parent = item

		item.Activated:Connect(function()
			local ok = HapticFeedbackClient.Play(preset.Id, intensityMult)
			statusLbl.Text = string.format(
				"Played %s (%d%%) [%s]",
				preset.Name,
				math.round(intensityMult * 100),
				if ok then "HapticEffect" else "Fallback"
			)
		end)
	end
end

-- Stop button at bottom
local stopBtn = Instance.new("TextButton")
stopBtn.Name = "StopAllHaptics"
stopBtn.Size = UDim2.new(1, -24, 0, 44)
stopBtn.Position = UDim2.new(0, 12, 1, -52)
stopBtn.BackgroundColor3 = Color3.fromRGB(18, 35, 47)
stopBtn.BorderSizePixel = 0
stopBtn.Font = Enum.Font.GothamMedium
stopBtn.TextSize = 14
stopBtn.TextColor3 = Color3.fromRGB(248, 113, 113)
stopBtn.Text = "Stop all haptics"
stopBtn.Parent = panel

local stopCorner = Instance.new("UICorner")
stopCorner.CornerRadius = UDim.new(0, 8)
stopCorner.Parent = stopBtn

stopBtn.Activated:Connect(function()
	HapticFeedbackClient.StopAll()
	statusLbl.Text = "Stopped all active haptics"
end)

toggleBtn.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)
