--!strict
-- Hover depth, press squash and spawn-style blink for the terminal (M menu)
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("ShdUiTheme"))

local ShdUiMotion = {}
local FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local token = 0

local function overlay(button: GuiButton): Frame?
	if button:FindFirstChildWhichIsA("UIGridStyleLayout") then
		return nil
	end
	local found = button:FindFirstChild("ShdFx")
	if found and found:IsA("Frame") then
		return found
	end
	local f = Instance.new("Frame")
	f.Name = "ShdFx"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Theme.Colors.SignalOrange
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = 50
	f.Parent = button
	return f
end

local function animate(button: GuiButton)
	if button:GetAttribute("ShdMotion") or button:FindFirstChildOfClass("UIScale") then
		return
	end
	button:SetAttribute("ShdMotion", true)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local baseZ = button.ZIndex
	local hovering = false

	local function to(value: number, glow: number)
		TweenService:Create(scale, FAST, { Scale = value }):Play()
		local fx = overlay(button)
		if fx then
			TweenService:Create(fx, FAST, { BackgroundTransparency = glow }):Play()
		end
	end

	button.MouseEnter:Connect(function()
		hovering = true
		button.ZIndex = baseZ + 5
		to(1.03, 0.9)
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		button.ZIndex = baseZ
		to(1, 1)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.95, 0.75)
	end)
	button.MouseButton1Up:Connect(function()
		to(if hovering then 1.03 else 1, if hovering then 0.9 else 1)
	end)
end

function ShdUiMotion.Watch(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") then
			animate(d)
		end
	end
	root.DescendantAdded:Connect(function(d: Instance)
		if d:IsA("GuiButton") then
			-- wait a frame so the builder has finished setting it up
			task.defer(animate, d)
		end
	end)
end

function ShdUiMotion.Blink(target: Instance)
	token += 1
	local mine = token
	task.defer(function()
		local buttons: { GuiButton } = {}
		for _, d in target:GetDescendants() do
			if d:IsA("GuiButton") and d.Visible then
				table.insert(buttons, d)
			end
		end
		table.sort(buttons, function(a, b)
			return a.AbsolutePosition.Y < b.AbsolutePosition.Y
		end)
		for i, button in buttons do
			local fx = overlay(button)
			if not fx then
				continue
			end
			task.spawn(function()
				task.wait(math.min(i * 0.015, 0.25))
				for _, alpha in { 0.2, 1, 0.4, 1, 0.65, 1 } do
					if not fx.Parent then
						return
					end
					fx.BackgroundTransparency = alpha
					task.wait(0.055)
					if token ~= mine then
						break
					end
				end
				fx.BackgroundTransparency = 1
			end)
		end
	end)
end

function ShdUiMotion.Attach(vigRoot: Frame, workspaceFrame: Frame)
	ShdUiMotion.Watch(workspaceFrame)
	local function watchPane(pane: Instance)
		if pane:IsA("Frame") then
			pane:GetPropertyChangedSignal("Visible"):Connect(function()
				if pane.Visible and vigRoot.Visible then
					ShdUiMotion.Blink(pane)
				end
			end)
		end
	end
	workspaceFrame.ChildAdded:Connect(watchPane)
	vigRoot:GetPropertyChangedSignal("Visible"):Connect(function()
		if vigRoot.Visible then
			ShdUiMotion.Blink(workspaceFrame)
		end
	end)
end

return ShdUiMotion
