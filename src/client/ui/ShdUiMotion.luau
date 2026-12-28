--!strict
-- Clip-safe hover depth, press feedback, SHD unfold, per-button orange blink-in, and per-char text decode.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("ShdUiTheme"))

local ShdUiMotion = {}
local FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local UNFOLD = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local GLYPHS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ/#_[]"
local GLYPH_LEN = #GLYPHS
local token = 0

local function randGlyph(): string
	local idx = math.random(1, GLYPH_LEN)
	return string.sub(GLYPHS, idx, idx)
end

-- Returns true if an ancestor clips descendants (e.g. ScrollingFrame or clipped card), so hover scale won't clip borders
local function isInsideClippedParent(inst: Instance): boolean
	local p = inst.Parent
	local depth = 0
	while p and depth < 4 do
		if p:IsA("ScrollingFrame") then
			return true
		end
		if p:IsA("GuiObject") and p.ClipsDescendants then
			return true
		end
		p = p.Parent
		depth += 1
	end
	return false
end

local function overlay(button: GuiButton): Frame?
	if button:GetAttribute("ShdSkipHoverFx") == true then
		return nil
	end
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
	f.Active = false
	f.ZIndex = math.max(button.ZIndex + 2, 20)
	-- Match button corner radius so circular/rounded buttons never get a square glow box
	local srcCorner = button:FindFirstChildOfClass("UICorner")
	if srcCorner then
		local c = Instance.new("UICorner")
		c.CornerRadius = srcCorner.CornerRadius
		c.Parent = f
	end
	f.Parent = button
	return f
end

local function animate(button: GuiButton)
	if button:GetAttribute("ShdMotion") or button:GetAttribute("ShdSkipHoverFx") == true then
		return
	end
	if button:FindFirstChildOfClass("UIScale") then
		return
	end
	button:SetAttribute("ShdMotion", true)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local baseZ = button.ZIndex
	local hovering = false
	local clipped = isInsideClippedParent(button)
	-- Never scale > 1.0 inside clipped cards/scrollframes so borders & strokes stay crisp and unclipped
	local hoverScale = if clipped then 1.0 else 1.015

	local function to(value: number, glow: number)
		TweenService:Create(scale, FAST, { Scale = value }):Play()
		local fx = overlay(button)
		if fx then
			TweenService:Create(fx, FAST, { BackgroundTransparency = glow }):Play()
		end
	end

	button.MouseEnter:Connect(function()
		hovering = true
		if not clipped then
			button.ZIndex = baseZ + 2
		end
		to(hoverScale, 0.92)
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		if not clipped then
			button.ZIndex = baseZ
		end
		to(1, 1)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.97, 0.82)
	end)
	button.MouseButton1Up:Connect(function()
		to(if hovering then hoverScale else 1, if hovering then 0.92 else 1)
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
			-- Wait a frame so the builder finishes setting attributes/corners before attaching motion
			task.defer(animate, d)
		end
	end)
end

-- Container unfolds from 0 height to full size while each button blinks from empty with orange flashes until locked
function ShdUiMotion.BootIn(target: Instance)
	if not target:IsA("GuiObject") then
		return
	end
	token += 1
	local mine = token

	task.defer(function()
		if token ~= mine or not target.Parent then
			return
		end

		local origSize = target.Size
		local origClips = target.ClipsDescendants
		local buttons: { GuiButton } = {}
		local labels: { { Obj: TextLabel, OrigText: string, OrigAlpha: number } } = {}
		for _, d in target:GetDescendants() do
			if d:IsA("GuiButton") and d.Visible then
				table.insert(buttons, d)
			elseif d:IsA("TextLabel") and d.Visible and not d.RichText and #d.Text > 0 then
				-- Skip labels inside buttons that already blink as a unit? Keep all crisp headers/readouts!
				if not d:FindFirstAncestorWhichIsA("GuiButton") then
					table.insert(labels, {
						Obj = d,
						OrigText = d.Text,
						OrigAlpha = d.TextTransparency,
					})
				end
			end
		end

		-- Fisher-Yates shuffle so buttons & text labels boot sequentially in a random organic order
		for i = #buttons, 2, -1 do
			local j = math.random(1, i)
			buttons[i], buttons[j] = buttons[j], buttons[i]
		end
		for i = #labels, 2, -1 do
			local j = math.random(1, i)
			labels[i], labels[j] = labels[j], labels[i]
		end

		-- Start every button & label hidden (empty) so they materialize via orange blinks & char decode
		for _, btn in buttons do
			btn.Visible = false
		end
		for _, entry in labels do
			entry.Obj.Visible = false
		end

		-- Unfold container from 0 height to full size
		target.ClipsDescendants = true
		target.Size = UDim2.new(origSize.X.Scale, origSize.X.Offset, 0, 0)
		local unfoldTween = TweenService:Create(target, UNFOLD, { Size = origSize })
		unfoldTween:Play()

		local function finishContainer()
			if target.Parent then
				target.Size = origSize
				target.ClipsDescendants = origClips
			end
		end
		unfoldTween.Completed:Connect(finishContainer)

		-- Tight random-order sequential spread so every button has its own offset without dragging out total duration
		local count = #buttons
		local totalSpread = math.min(count * 0.015, 0.15)
		local stepDelay = if count > 1 then totalSpread / (count - 1) else 0
		local glowDecay = TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

		for i, button in buttons do
			local fx = overlay(button)
			local btnScale = button:FindFirstChildOfClass("UIScale")
			local startDelay = 0.02 + (i - 1) * stepDelay + math.random() * 0.012
			local twoPulses = (math.random() < 0.65)
			local tOn1 = 0.024 + math.random() * 0.016
			local tOff1 = 0.018 + math.random() * 0.014
			local tOn2 = 0.022 + math.random() * 0.014
			local tOff2 = 0.016 + math.random() * 0.012

			task.spawn(function()
				task.wait(startDelay)

				local steps = if twoPulses
					then {
						{ vis = true, fx = 0.24, dt = tOn1 },
						{ vis = false, fx = 1.0, dt = tOff1 },
						{ vis = true, fx = 0.48, dt = tOn2 },
						{ vis = false, fx = 1.0, dt = tOff2 },
					}
					else {
						{ vis = true, fx = 0.28, dt = tOn1 },
						{ vis = false, fx = 1.0, dt = tOff1 },
					}

				for _, step in steps do
					if token ~= mine or not button.Parent then
						if button.Parent then
							button.Visible = true
						end
						if fx and fx.Parent then
							fx.BackgroundTransparency = 1
						end
						if btnScale and btnScale.Parent then
							btnScale.Scale = 1
						end
						return
					end
					button.Visible = step.vis
					if fx and fx.Parent then
						fx.BackgroundTransparency = step.fx
					end
					task.wait(step.dt)
				end

				if not button.Parent then
					return
				end
				-- Smooth final lock-in with electric orange afterglow fade instead of a stiff pop
				button.Visible = true
				if fx and fx.Parent then
					fx.BackgroundTransparency = 0.42
					TweenService:Create(fx, glowDecay, { BackgroundTransparency = 1 }):Play()
				end
				if btnScale and btnScale.Parent then
					btnScale.Scale = 0.96
					TweenService:Create(btnScale, glowDecay, { Scale = 1 }):Play()
				end
			end)
		end

		-- Per-character 1-frame decode + micro-blink on TextLabels
		local lblCount = #labels
		local lblSpread = math.min(lblCount * 0.014, 0.14)
		local lblStep = if lblCount > 1 then lblSpread / (lblCount - 1) else 0

		for i, entry in labels do
			local lbl = entry.Obj
			local origText = entry.OrigText
			local origAlpha = entry.OrigAlpha
			local startDelay = 0.02 + (i - 1) * lblStep + math.random() * 0.012
			local len = #origText
			-- Step 1 char/frame for short words, scale stride for longer sentences so total decode stays snappy (~10-14 frames)
			local stride = math.max(1, math.ceil(len / 14))

			task.spawn(function()
				task.wait(startDelay)
				if token ~= mine or not lbl.Parent then
					if lbl.Parent then
						lbl.Text = origText
						lbl.TextTransparency = origAlpha
						lbl.Visible = true
					end
					return
				end

				-- 1-frame micro-blink before decode stream locks in
				lbl.Visible = true
				lbl.TextTransparency = math.min(origAlpha + 0.45, 0.85)
				lbl.Text = randGlyph()
				RunService.RenderStepped:Wait()
				if token ~= mine or not lbl.Parent then
					if lbl.Parent then
						lbl.Text = origText
						lbl.TextTransparency = origAlpha
						lbl.Visible = true
					end
					return
				end
				lbl.Visible = false
				RunService.RenderStepped:Wait()
				lbl.Visible = true
				lbl.TextTransparency = origAlpha

				-- Per-character 1-frame decode with 2-char scrambled frontier & subtle mid-word blink
				local resolved = 0
				while resolved < len do
					if token ~= mine or not lbl.Parent then
						break
					end
					resolved = math.min(len, resolved + stride)
					local buf = table.create(math.min(len, resolved + 2))
					for c = 1, resolved do
						buf[c] = string.sub(origText, c, c)
					end
					-- 2-character scrambled decode frontier right ahead of resolved text
					for f = 1, 2 do
						local pos = resolved + f
						if pos <= len then
							local ch = string.sub(origText, pos, pos)
							buf[pos] = if ch == " " or ch == "\n" then ch else randGlyph()
						end
					end
					lbl.Text = table.concat(buf)
					-- Occasional 1-frame micro-flicker transparency inside the word while decoding
					lbl.TextTransparency = if math.random() < 0.2 then math.min(origAlpha + 0.35, 0.75) else origAlpha
					RunService.RenderStepped:Wait()
				end

				if lbl.Parent then
					lbl.Text = origText
					lbl.TextTransparency = origAlpha
					lbl.Visible = true
				end
			end)
		end

		-- Safety guarantee in case token gets preempted mid-unfold
		task.delay(0.28, function()
			if token ~= mine then
				unfoldTween:Cancel()
				finishContainer()
				for _, btn in buttons do
					if btn.Parent then
						btn.Visible = true
						local fx = btn:FindFirstChild("ShdFx")
						if fx and fx:IsA("Frame") then
							fx.BackgroundTransparency = 1
						end
						local sc = btn:FindFirstChildOfClass("UIScale")
						if sc then
							sc.Scale = 1
						end
					end
				end
				for _, entry in labels do
					if entry.Obj.Parent then
						entry.Obj.Text = entry.OrigText
						entry.Obj.TextTransparency = entry.OrigAlpha
						entry.Obj.Visible = true
					end
				end
			end
		end)
	end)
end

-- Backwards-compatible alias
ShdUiMotion.Blink = ShdUiMotion.BootIn

function ShdUiMotion.Attach(vigRoot: Frame, workspaceFrame: Frame)
	ShdUiMotion.Watch(workspaceFrame)
	local function watchPane(pane: Instance)
		if pane:IsA("Frame") then
			pane:GetPropertyChangedSignal("Visible"):Connect(function()
				if pane.Visible and vigRoot.Visible then
					ShdUiMotion.BootIn(pane)
				end
			end)
		end
	end
	workspaceFrame.ChildAdded:Connect(watchPane)
	vigRoot:GetPropertyChangedSignal("Visible"):Connect(function()
		if vigRoot.Visible then
			ShdUiMotion.BootIn(workspaceFrame)
		end
	end)
end

return ShdUiMotion
