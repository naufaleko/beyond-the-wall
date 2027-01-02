--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ApexBossConfig = require(Shared:WaitForChild("survival"):WaitForChild("ApexBossConfig"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local UiFolder = script.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local RESULT_VISIBLE_SEC = 6.0
local LOW_TIME_SEC = 60

local localPlayer = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "ApexBossHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 22
gui.Enabled = false
gui.Parent = localPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0)
-- Below the boss health bar and its warning line, which share the top centre
panel.Position = UDim2.new(0.5, 0, 0, ShdUiTheme.GetSafeTopInsetY() + 130)
panel.Size = UDim2.fromOffset(300, 54)
local isMobile = UiPlatform.IsMobileLayout()
if isMobile then
	panel.Size = UDim2.fromOffset(300, 42)
	MobileHudLayout.PlaceBanner(panel, MobileHudLayout.BannerRow2, 300)
end
panel.BackgroundColor3 = C.Obsidian
panel.BackgroundTransparency = 0.2
panel.BorderSizePixel = 0
panel.Parent = gui
ShdUiTheme.AddCorner(panel, 4)
local stroke = ShdUiTheme.AddStroke(panel, C.CriticalRed, 1.2, 0.3)

local function makeLabel(y: number, size: number, font: Font): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(10, y)
	label.Size = UDim2.new(1, -20, 0, 22)
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = C.TextPrimary
	label.Parent = panel
	return label
end
local titleLbl = makeLabel(if isMobile then 1 else 5, if isMobile then 14 else 16, F.Heavy)
local detailLbl = makeLabel(if isMobile then 19 else 27, if isMobile then 14 else 15, F.Bold)

local resultUntil = 0.0
-- Only players who were in the arena during the fight should see how it ended
local sawFight = false

local function isInArena(): boolean
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - ApexBossConfig.ArenaCenter).Magnitude <= ApexBossConfig.ArenaRadiusStuds
end

local function isDead(): boolean
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	return char == nil or hum == nil or hum.Health <= 0 or char:GetAttribute(LimbConfig.IsDeadAttribute) == true
end

local function showResult(phase: unknown)
	local won = phase == "Won"
	titleLbl.Text = if won then "Boss defeated" else "Boss fight failed"
	detailLbl.Text = if won
		then "The beacon can be used again soon"
		elseif phase == "TimedOut" then "Time ran out"
		elseif phase == "Wiped" then "Everyone went down"
		else "The boss is gone"
	titleLbl.TextColor3 = if won then C.SafeEmerald else C.CriticalRed
	detailLbl.TextColor3 = C.TextSecondary
	stroke.Color = if won then C.SafeEmerald else C.CriticalRed
	resultUntil = os.clock() + RESULT_VISIBLE_SEC
end

local function refresh()
	local phase = Workspace:GetAttribute(ApexBossConfig.PhaseAttribute)
	local endsAt = Workspace:GetAttribute(ApexBossConfig.EndsAtAttribute)
	if phase == "Fight" and typeof(endsAt) == "number" then
		resultUntil = 0.0
		local inArena = isInArena()
		sawFight = sawFight or inArena
		-- The death banner uses the same spot on screen
		gui.Enabled = inArena and not isDead()
		local left = math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))
		titleLbl.Text = "Defeat the " .. ApexBossConfig.DisplayName
		titleLbl.TextColor3 = C.TextPrimary
		detailLbl.Text = string.format("Time left %d:%02d", left // 60, left % 60)
		detailLbl.TextColor3 = if left <= LOW_TIME_SEC then C.CriticalRed else C.AmberWarning
		stroke.Color = C.CriticalRed
		return
	end
	if sawFight then
		sawFight = false
		showResult(phase)
	end
	gui.Enabled = os.clock() < resultUntil and not isDead()
end

while true do
	refresh()
	task.wait(0.25)
end
