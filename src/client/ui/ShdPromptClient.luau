--!strict
-- Replaces the default Roblox ProximityPrompt look with the SHD terminal style
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent:WaitForChild("ShdUiTheme"))
local C = Theme.Colors

local ShdPromptClient = {}
local MARK = "ShdStyledPrompt"

local function restyle(inst: Instance)
	if inst:IsA("ProximityPrompt") and inst.Style == Enum.ProximityPromptStyle.Default then
		inst:SetAttribute(MARK, true)
		inst.Style = Enum.ProximityPromptStyle.Custom
	end
end

local function label(parent: Instance, x: number, y: number, w: UDim, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.new(w.Scale, w.Offset, 0, size + 4)
	l.FontFace = Theme.Fonts.Heavy
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	local localPlayer = Players.LocalPlayer
	local gui = Instance.new("BillboardGui")
	gui.Name = "ShdPrompt"
	gui.Adornee = prompt.Parent :: any
	gui.Size = UDim2.fromOffset(230, 52)
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.ResetOnSpawn = false

	local card = Instance.new("TextButton")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = C.SmokeGlass
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.AutoButtonColor = false
	card.Text = ""
	card.Parent = gui
	Theme.AddStroke(card, C.HairlineBright, 1, 0.4)
	Theme.AddLeftAccent(card, C.SignalOrange, 3)

	local key = label(card, 12, 10, UDim.new(0, 32), 15, C.OrangeInk)
	key.Size = UDim2.fromOffset(32, 32)
	key.BackgroundTransparency = 0
	key.BackgroundColor3 = C.SignalOrange
	key.TextXAlignment = Enum.TextXAlignment.Center
	local action = label(card, 54, 8, UDim.new(1, -62), 15, C.TextPrimary)
	local object = label(card, 54, 29, UDim.new(1, -62), 11, C.TextMuted)

	local fill = Instance.new("Frame")
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.new(0, 0, 0, 3)
	fill.BackgroundColor3 = C.SignalOrange
	fill.BorderSizePixel = 0
	fill.Parent = card

	local function refresh()
		gui.Adornee = prompt.Parent :: any
		action.Text = string.upper(prompt.ActionText)
		object.Text = prompt.ObjectText
		if inputType == Enum.ProximityPromptInputType.Touch then
			key.Text = "TAP"
		elseif inputType == Enum.ProximityPromptInputType.Gamepad then
			key.Text = (string.gsub(prompt.GamepadKeyCode.Name, "Button", ""))
		else
			local str = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
			key.Text = if str ~= "" then str else prompt.KeyboardKeyCode.Name
		end
	end
	refresh()

	local function isVehiclePrompt(): boolean
		local pName = prompt.Name
		return string.sub(pName, 1, 11) == "SeatPrompt_"
			or pName == "PickupEnterPrompt"
			or pName == "PickupPassengerPrompt"
			or pName == "TrailerHitchPrompt"
			or pName == "TrailerCargoPrompt"
	end

	local function syncPromptVisibility()
		local storeOpen = localPlayer:GetAttribute("ShdStoreOpen") == true
		local inVehBlocked = localPlayer:GetAttribute("IsInVehicle") == true and isVehiclePrompt()
		local showPrompt = (not storeOpen) and (not inVehBlocked)
		gui.Enabled = showPrompt
		card.Active = showPrompt
	end
	syncPromptVisibility()

	local tween: Tween? = nil
	local conns = {
		prompt.Changed:Connect(refresh),
		localPlayer:GetAttributeChangedSignal("ShdStoreOpen"):Connect(syncPromptVisibility),
		localPlayer:GetAttributeChangedSignal("IsInVehicle"):Connect(syncPromptVisibility),
		prompt.PromptButtonHoldBegan:Connect(function()
			if prompt.HoldDuration > 0 then
				local t = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.new(1, 0, 0, 3) })
				tween = t
				t:Play()
			end
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			if tween then
				tween:Cancel()
			end
			fill.Size = UDim2.new(0, 0, 0, 3)
		end),
	}

	-- mouse and touch can press the card itself
	card.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			prompt:InputHoldBegin()
		end
	end)
	card.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			prompt:InputHoldEnd()
		end
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	prompt.PromptHidden:Once(function()
		for _, c in conns do
			c:Disconnect()
		end
		gui:Destroy()
	end)
end

function ShdPromptClient.Start()
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if prompt:GetAttribute(MARK) == true then
			show(prompt, inputType)
		end
	end)
	Workspace.DescendantAdded:Connect(restyle)
	for _, inst in Workspace:GetDescendants() do
		restyle(inst)
	end
end

return ShdPromptClient
