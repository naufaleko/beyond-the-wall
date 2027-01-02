--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type BleedOutClient = {
	Destroy: (self: BleedOutClient) -> (),
}

local ATTR = SurvivalTypes.Attributes
local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local GIVE_UP_KEY = Enum.KeyCode.Backspace
local HOLD_SEC = MedicalConfig.DownedActions.GiveUpHoldSec

local localPlayer = Players.LocalPlayer

local BleedOutClient = {}

local function hasText(value: unknown): boolean
	return typeof(value) == "string" and value ~= ""
end

local function describe(char: Model): (string, Color3)
	if hasText(char:GetAttribute(ATTR.BeingTreatedBy)) then
		return "Someone is reviving you", C.SafeEmerald
	end
	local suppressUntil = char:GetAttribute(ATTR.AdrenalineSuppressUntil)
	if
		hasText(char:GetAttribute(ATTR.BeingCarriedBy))
		or (typeof(suppressUntil) == "number" and suppressUntil > Workspace:GetServerTimeNow())
	then
		return "Bleeding paused", C.TextSecondary
	end
	local left = char:GetAttribute(ATTR.BleedOutSec)
	if typeof(left) == "number" and left > 0 then
		return string.format("You bleed out in %d:%02d", left // 60, left % 60), C.TextPrimary
	end
	return "You are not bleeding. Wait for a revive.", C.TextSecondary
end

function BleedOutClient.new(remotes: SurvivalRemoteBundle): BleedOutClient
	local connections: { RBXScriptConnection } = {}
	local holdStartedAt: number? = nil
	local sent = false

	local gui = Instance.new("ScreenGui")
	gui.Name = "BleedOutHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 24
	gui.Enabled = false
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.66)
	panel.Size = UDim2.fromOffset(300, 122)
	panel.BackgroundColor3 = C.Obsidian
	panel.BackgroundTransparency = 0.16
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local isPhone = UiPlatform.IsMobileLayout()
	if isPhone then
		panel.Size = UDim2.fromOffset(300, 90)
		MobileHudLayout.PlaceBanner(panel, MobileHudLayout.BannerRow2, 300)
	end
	ShdUiTheme.AddCorner(panel, 4)
	ShdUiTheme.AddStroke(panel, C.CriticalRed, 1.2, 0.3)

	local function label(y: number, height: number, font: Font, size: number, color: Color3, text: string): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(10, y)
		lbl.Size = UDim2.new(1, -20, 0, height)
		lbl.FontFace = font
		lbl.TextSize = size
		lbl.TextColor3 = color
		lbl.Text = text
		lbl.Parent = panel
		return lbl
	end
	label(if isPhone then 2 else 8, if isPhone then 20 else 24, F.Heavy, if isPhone then 16 else 20, C.TextPrimary, "You are down")
	local statusLbl = label(if isPhone then 20 else 34, 20, F.Bold, if isPhone then 14 else 16, C.TextPrimary, "")

	local button = Instance.new("TextButton")
	button.Name = "GiveUpButton"
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, if isPhone then -3 else -10)
	button.Size = UDim2.new(1, if isPhone then -8 else -20, 0, 46)
	button.BackgroundColor3 = C.SurfaceAlt
	button.BorderSizePixel = 0
	button.ClipsDescendants = true
	button.Text = ""
	button.Parent = panel
	ShdUiTheme.AddCorner(button, 3)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(150, 30, 42)
	fill.BorderSizePixel = 0
	fill.Parent = button

	local buttonLbl = Instance.new("TextLabel")
	buttonLbl.BackgroundTransparency = 1
	buttonLbl.Size = UDim2.fromScale(1, 1)
	buttonLbl.FontFace = F.Bold
	buttonLbl.TextSize = 16
	buttonLbl.TextColor3 = C.TextPrimary
	buttonLbl.ZIndex = 2
	buttonLbl.Parent = button

	local function stopHold()
		holdStartedAt = nil
		fill.Size = UDim2.fromScale(0, 1)
	end
	local function startHold()
		if gui.Enabled and not sent then
			holdStartedAt = os.clock()
		end
	end
	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end

	button.InputBegan:Connect(function(input: InputObject)
		if isPointer(input) then
			startHold()
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if isPointer(input) or input.UserInputType == Enum.UserInputType.MouseMovement then
			stopHold()
		end
	end)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if input.KeyCode == GIVE_UP_KEY and UserInputService:GetFocusedTextBox() == nil then
				startHold()
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.KeyCode == GIVE_UP_KEY then
				stopHold()
			end
		end)
	)

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			local char = localPlayer.Character
			local visible = char ~= nil
				and char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				and char:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
				and char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) ~= true
			if gui.Enabled ~= visible then
				gui.Enabled = visible
				sent = false
				stopHold()
			end
			if not visible or not char then
				return
			end

			local text, color = describe(char)
			statusLbl.Text = text
			statusLbl.TextColor3 = color
			buttonLbl.Text = if UiPlatform.IsMobileLayout() then "Hold to give up" else "Hold Backspace to give up"

			local startedAt = holdStartedAt
			if startedAt then
				local progress = math.clamp((os.clock() - startedAt) / HOLD_SEC, 0.0, 1.0)
				fill.Size = UDim2.fromScale(progress, 1)
				if progress >= 1.0 then
					stopHold()
					sent = true
					remotes.DownedInteract:FireServer("GiveUp")
				end
			end
		end)
	)

	local self = {} :: BleedOutClient
	function self:Destroy()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		gui:Destroy()
	end
	return self
end

return BleedOutClient
