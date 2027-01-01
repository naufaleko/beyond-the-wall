--!strict

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ShdHoloPlane3D = require(script.Parent:WaitForChild("ShdHoloPlane3D"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local ShdWeaponStripClient = require(script.Parent:WaitForChild("ShdWeaponStripClient"))
local SpatialProjector = require(script.Parent:WaitForChild("SpatialProjector"))
local UiPlatform = require(script.Parent:WaitForChild("UiPlatform"))
local WaistFolder = script.Parent:WaitForChild("waist")
local ShdWaistHudPcLayout = require(WaistFolder:WaitForChild("ShdWaistHudPcLayout"))
local ShdWaistHudMobileLayout = require(WaistFolder:WaitForChild("ShdWaistHudMobileLayout"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type MedicalItemId = SurvivalTypes.MedicalItemId
type WitnessAlertPayload = SurvivalTypes.WitnessAlertPayload
type WeaponStripHandle = ShdWeaponStripClient.ShdWeaponStripClient

export type ShdWaistHudOptions = {
	IsTerminalOpen: (() -> boolean)?,
	OnRequestOpenTerminal: ((tab: "Body" | "Arsenal" | "Mastery" | "Stats" | "Squad" | "Settings") -> ())?,
	WeaponStrip: WeaponStripHandle?,
}

export type ShdWaistHudClient = {
	PushToast: (self: ShdWaistHudClient, category: string, message: string) -> (),
	RevealTelemetry: (self: ShdWaistHudClient) -> (),
	Destroy: (self: ShdWaistHudClient) -> (),
}

type BodyRegionParts = {
	Key: string,
	Parts: { string },
}

local ShdWaistHudClient = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes
local TELEMETRY_HOLD_SEC = 3.2
local WAIST_UPDATE_HOLD_SEC = 3.0
local RENDER_BIND_NAME = "ShdWaistHoloPlaneStep"

local BOXY_BODY_REGIONS: { BodyRegionParts } = {
	{ Key = "Head", Parts = { "Head" } },
	{ Key = "Torso", Parts = { "UpperTorso", "LowerTorso" } },
	{ Key = "LArm", Parts = { "LeftUpperArm", "LeftLowerArm", "LeftHand" } },
	{ Key = "RArm", Parts = { "RightUpperArm", "RightLowerArm", "RightHand" } },
	{ Key = "LLeg", Parts = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" } },
	{ Key = "RLeg", Parts = { "RightUpperLeg", "RightLowerLeg", "RightFoot" } },
}

-- Returns (ratio 0..1, hasAnyDamage, hasBrokenOrSevered)
local function evaluateRegionDamage(char: Model, partNames: { string }): (number, boolean, boolean)
	local curSum = 0.0
	local maxSum = 0.0
	local hasDamage = false
	local hasBroken = false
	for _, pName in partNames do
		local def = LimbConfig.GetDefinition(pName :: any)
		local maxHp = if def then def.MaxHealth else 50
		local part = char:FindFirstChild(pName)
		local curHp = maxHp
		if part then
			local rawMax = part:GetAttribute("LimbMaxHealth")
			if typeof(rawMax) == "number" and rawMax > 0 then
				maxHp = rawMax
			end
			local raw = part:GetAttribute("LimbHealth")
			if typeof(raw) == "number" then
				curHp = math.clamp(raw, 0, maxHp)
			end
			if part:GetAttribute("LimbSevered") == true or part:GetAttribute("IsSevered") == true or curHp <= 0 then
				curHp = 0
				hasBroken = true
				hasDamage = true
			elseif curHp < maxHp - 0.25 then
				hasDamage = true
			end
		end
		curSum += curHp
		maxSum += maxHp
	end
	local ratio = if maxSum > 0 then math.clamp(curSum / maxSum, 0.0, 1.0) else 1.0
	return ratio, hasDamage, hasBroken
end

function ShdWaistHudClient.new(remotes: SurvivalRemoteBundle, options: ShdWaistHudOptions?): ShdWaistHudClient
	local opts: ShdWaistHudOptions = options or {}
	local connections: { RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}
	local suppressedCarriedNpcs: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = {}
	local destroyed = false
	local layoutModule = UiPlatform.Select(ShdWaistHudPcLayout, ShdWaistHudMobileLayout)
	local layoutSpec = layoutModule.Spec
	local isMobileLayout = not layoutSpec.Interactive

	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShdSpatialCombatHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- ==================== 1. TOP-RIGHT LANE A: READ-ONLY TELEMETRY COLUMN (right: -24 on iPhone 17 Pro) ====================
	local safeTopY = ShdUiTheme.GetSafeTopInsetY()
	local rightEdgeInset = if isMobileLayout then 24 else 14
	local clockRowHeight = if isMobileLayout then 24 else 28
	local alertRowHeight = if isMobileLayout then 22 else 28
	local barFontSize = if isMobileLayout then 10 else 12
	-- On PC, stack the World Clock & Toast Notifications cleanly beneath the 290px-tall Minimap HUD
	local minimapReserveY = if isMobileLayout then 0 else 298

	local topRightRoot = Instance.new("Frame")
	topRightRoot.Name = "TopRightTelemetryRoot"
	topRightRoot.AnchorPoint = Vector2.new(1, 0)
	topRightRoot.Position = UDim2.new(1, -rightEdgeInset, 0, safeTopY + minimapReserveY)

	-- Bottom-left semi-transparent Keybinds HUD (desktop only; hidden on mobile & Studio phone emulator)
	local keybindsExpanded = true
	local keybindsPanel = Instance.new("Frame")
	keybindsPanel.Name = "KeybindsHudPanel"
	keybindsPanel.AnchorPoint = Vector2.new(0, 1)
	keybindsPanel.Position = UDim2.new(0, 16, 1, -16)
	keybindsPanel.Size = UDim2.fromOffset(204, 307)
	keybindsPanel.ClipsDescendants = true
	keybindsPanel.BackgroundColor3 = Color3.fromRGB(10, 13, 18)
	keybindsPanel.BackgroundTransparency = 0.58
	keybindsPanel.BorderSizePixel = 0
	keybindsPanel.Visible = (not isMobileLayout) and UserInputService.KeyboardEnabled
	keybindsPanel.Parent = gui

	local kbCorner = Instance.new("UICorner")
	kbCorner.CornerRadius = UDim.new(0, 6)
	kbCorner.Parent = keybindsPanel

	local kbStroke = Instance.new("UIStroke")
	kbStroke.Color = Color3.fromRGB(68, 76, 88)
	kbStroke.Thickness = 1
	kbStroke.Transparency = 0.62
	kbStroke.Parent = keybindsPanel

	local kbAccent = Instance.new("Frame")
	kbAccent.Name = "LeftAccent"
	kbAccent.Size = UDim2.new(0, 2, 1, 0)
	kbAccent.Position = UDim2.fromOffset(0, 0)
	kbAccent.BackgroundColor3 = Color3.fromRGB(230, 155, 46)
	kbAccent.BackgroundTransparency = 0.15
	kbAccent.BorderSizePixel = 0
	kbAccent.Parent = keybindsPanel

	local kbHeader = Instance.new("Frame")
	kbHeader.Name = "Header"
	kbHeader.Position = UDim2.fromOffset(10, 6)
	kbHeader.Size = UDim2.new(1, -18, 0, 20)
	kbHeader.BackgroundTransparency = 1
	kbHeader.Parent = keybindsPanel

	local kbTitle = Instance.new("TextLabel")
	kbTitle.Size = UDim2.new(1, -60, 1, 0)
	kbTitle.BackgroundTransparency = 1
	kbTitle.Font = ShdUiTheme.Fonts.Bold
	kbTitle.TextSize = 13
	kbTitle.TextXAlignment = Enum.TextXAlignment.Left
	kbTitle.TextColor3 = Color3.fromRGB(230, 155, 46)
	kbTitle.Text = "KEYBINDS"
	kbTitle.Parent = kbHeader

	local kbToggleBtn = Instance.new("TextButton")
	kbToggleBtn.Name = "ToggleBtn"
	kbToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	kbToggleBtn.Position = UDim2.new(1, 0, 0.5, 0)
	kbToggleBtn.Size = UDim2.fromOffset(58, 20)
	kbToggleBtn.BackgroundColor3 = Color3.fromRGB(24, 29, 38)
	kbToggleBtn.BackgroundTransparency = 0.25
	kbToggleBtn.Font = ShdUiTheme.Fonts.Mono
	kbToggleBtn.TextSize = 11
	kbToggleBtn.TextColor3 = Color3.fromRGB(205, 214, 226)
	kbToggleBtn.Text = "[U] HIDE"
	kbToggleBtn.AutoButtonColor = true
	kbToggleBtn.Parent = kbHeader

	local kbBtnCorner = Instance.new("UICorner")
	kbBtnCorner.CornerRadius = UDim.new(0, 4)
	kbBtnCorner.Parent = kbToggleBtn

	local kbListFrame = Instance.new("Frame")
	kbListFrame.Name = "Rows"
	kbListFrame.Position = UDim2.fromOffset(10, 30)
	kbListFrame.Size = UDim2.new(1, -18, 0, 271)
	kbListFrame.BackgroundTransparency = 1
	kbListFrame.Parent = keybindsPanel

	local kbRowsLayout = Instance.new("UIListLayout")
	kbRowsLayout.FillDirection = Enum.FillDirection.Vertical
	kbRowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	kbRowsLayout.Padding = UDim.new(0, 3)
	kbRowsLayout.Parent = kbListFrame

	local KEYBIND_ITEMS = {
		{ Key = "WASD", Desc = "Move" },
		{ Key = "SHIFT", Desc = "Sprint" },
		{ Key = "Z", Desc = "Crouch (Stealth)" },
		{ Key = "X", Desc = "Prone (Tiarap)" },
		{ Key = "2x WASD", Desc = "Quick Dodge" },
		{ Key = "F", Desc = "Flashlight" },
		{ Key = "C", Desc = "Focus Scan" },
		{ Key = "E", Desc = "Interact / Carve" },
		{ Key = "V", Desc = "Special Skill" },
		{ Key = "R", Desc = "Reload" },
		{ Key = "G", Desc = "Throwable (Aim)" },
		{ Key = "ALT/MMB", Desc = "Lock-On (Melee)" },
		{ Key = "TAB", Desc = "Character Menu" },
		{ Key = "B", Desc = "Backpack" },
		{ Key = "M", Desc = "Tactical Map" },
	}

	for idx, item in KEYBIND_ITEMS do
		local row = Instance.new("Frame")
		row.Name = "Row_" .. item.Key
		row.Size = UDim2.new(1, 0, 0, 19)
		row.BackgroundTransparency = 1
		row.LayoutOrder = idx
		row.Parent = kbListFrame

		local badge = Instance.new("TextLabel")
		badge.Size = UDim2.fromOffset(56, 18)
		badge.Position = UDim2.fromOffset(0, 0)
		badge.BackgroundColor3 = Color3.fromRGB(28, 34, 44)
		badge.BackgroundTransparency = 0.42
		badge.Font = ShdUiTheme.Fonts.Mono
		badge.TextSize = 11
		badge.TextColor3 = Color3.fromRGB(240, 244, 250)
		badge.Text = item.Key
		badge.Parent = row

		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 3)
		bc.Parent = badge

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, -64, 1, 0)
		descLbl.Position = UDim2.fromOffset(64, 0)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = ShdUiTheme.Fonts.Body
		descLbl.TextSize = 13
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = Color3.fromRGB(214, 222, 232)
		descLbl.Text = item.Desc
		descLbl.Parent = row
	end

	local function toggleKeybindsPanel()
		keybindsExpanded = not keybindsExpanded
		kbListFrame.Visible = keybindsExpanded
		keybindsPanel.Size = if keybindsExpanded then UDim2.fromOffset(220, 366) else UDim2.fromOffset(220, 34)
		kbToggleBtn.Text = if keybindsExpanded then "[U] HIDE" else "[U] SHOW"
	end

	-- Prevent Roblox built-in BackSlash UI navigation box from hijacking PC keyboard controls.
	if not isMobileLayout then
		pcall(function()
			GuiService.GuiNavigationEnabled = false
		end)
	end

	table.insert(connections, kbToggleBtn.MouseButton1Click:Connect(toggleKeybindsPanel))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if
				input.KeyCode == Enum.KeyCode.U
				and localPlayer:GetAttribute("ShdTerminalOpen") ~= true
				and localPlayer:GetAttribute("ShdMapOpen") ~= true
				and localPlayer:GetAttribute("ShdModalOpen") ~= true
			then
				toggleKeybindsPanel()
			end
		end)
	)

	topRightRoot.Size = UDim2.fromOffset(layoutSpec.TopRightSize.X, layoutSpec.TopRightSize.Y)
	topRightRoot.BackgroundTransparency = 1
	topRightRoot.Active = false
	topRightRoot.Parent = gui

	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Vertical
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	topLayout.Padding = UDim.new(0, 4)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = topRightRoot

	-- Bottom-center Stealth / Hidden Eye Icon Badge (96x22 at bottom -52 on mobile, 6px above Weapon Strip)
	local stealthEyePill = Instance.new("Frame")
	stealthEyePill.Name = "StealthHiddenEyeBadge"
	stealthEyePill.AnchorPoint = Vector2.new(0.5, 1)
	stealthEyePill.Position = layoutSpec.StealthEyePos
	stealthEyePill.Size = if isMobileLayout then UDim2.fromOffset(96, 22) else UDim2.fromOffset(118, 28)
	stealthEyePill.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	stealthEyePill.BackgroundTransparency = if isMobileLayout then 0.16 else 0.35
	stealthEyePill.BorderSizePixel = 0
	stealthEyePill.Visible = false
	stealthEyePill.Parent = gui
	ShdUiTheme.AddCorner(stealthEyePill, 5)
	local _stealthEyeStroke = ShdUiTheme.AddStroke(stealthEyePill, ShdUiTheme.Colors.PostureCyan, 1.2, 0.25)

	local eyeBox = Instance.new("Frame")
	eyeBox.Position = if isMobileLayout then UDim2.fromOffset(8, 4) else UDim2.fromOffset(10, 6)
	eyeBox.Size = if isMobileLayout then UDim2.fromOffset(18, 14) else UDim2.fromOffset(22, 16)
	eyeBox.BackgroundTransparency = 1
	eyeBox.Parent = stealthEyePill

	local eyeOuter = Instance.new("Frame")
	eyeOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	eyeOuter.Position = UDim2.fromScale(0.5, 0.5)
	eyeOuter.Size = if isMobileLayout then UDim2.fromOffset(16, 10) else UDim2.fromOffset(20, 12)
	eyeOuter.BackgroundTransparency = 1
	eyeOuter.Parent = eyeBox
	ShdUiTheme.AddCorner(eyeOuter, 6)
	local _eyeOuterStroke = ShdUiTheme.AddStroke(eyeOuter, ShdUiTheme.Colors.PostureCyan, 1.5, 0.0)

	local eyePupil = Instance.new("Frame")
	eyePupil.AnchorPoint = Vector2.new(0.5, 0.5)
	eyePupil.Position = UDim2.fromScale(0.5, 0.5)
	eyePupil.Size = if isMobileLayout then UDim2.fromOffset(5, 5) else UDim2.fromOffset(6, 6)
	eyePupil.BackgroundColor3 = ShdUiTheme.Colors.PostureCyan
	eyePupil.BorderSizePixel = 0
	eyePupil.Parent = eyeBox
	ShdUiTheme.AddCorner(eyePupil, 3)

	local eyeSlash = Instance.new("Frame")
	eyeSlash.AnchorPoint = Vector2.new(0.5, 0.5)
	eyeSlash.Position = UDim2.fromScale(0.5, 0.5)
	eyeSlash.Size = if isMobileLayout then UDim2.fromOffset(18, 2) else UDim2.fromOffset(22, 2)
	eyeSlash.Rotation = -35
	eyeSlash.BackgroundColor3 = ShdUiTheme.Colors.PostureCyan
	eyeSlash.BorderSizePixel = 0
	eyeSlash.ZIndex = 3
	eyeSlash.Parent = eyeBox

	local stealthEyeLbl = Instance.new("TextLabel")
	stealthEyeLbl.Position = if isMobileLayout then UDim2.fromOffset(30, 0) else UDim2.fromOffset(38, 0)
	stealthEyeLbl.Size = if isMobileLayout then UDim2.new(1, -34, 1, 0) else UDim2.new(1, -44, 1, 0)
	stealthEyeLbl.BackgroundTransparency = 1
	stealthEyeLbl.Font = ShdUiTheme.Fonts.Heavy
	stealthEyeLbl.TextSize = if isMobileLayout then 10 else 12
	stealthEyeLbl.TextXAlignment = Enum.TextXAlignment.Left
	stealthEyeLbl.TextColor3 = ShdUiTheme.Colors.PostureCyan
	stealthEyeLbl.Text = "HIDDEN"
	ShdUiTheme.StyleWorldText(stealthEyeLbl)
	stealthEyeLbl.Parent = stealthEyePill

	-- Persistent World Clock + Zone Bar (Top of Lane A: 168x24 on Mobile)
	local clockZoneBar = Instance.new("Frame")
	clockZoneBar.Name = "PersistentClockZoneBar"
	clockZoneBar.Size = UDim2.new(1, 0, 0, clockRowHeight)
	clockZoneBar.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	clockZoneBar.BackgroundTransparency = if isMobileLayout then 0.14 else 0.08
	clockZoneBar.BorderSizePixel = 0
	clockZoneBar.LayoutOrder = 1
	clockZoneBar.Parent = topRightRoot
	local zoneAccent = ShdUiTheme.AddRightAccent(clockZoneBar, ShdUiTheme.Colors.SafeEmerald, 3)
	ShdUiTheme.AddStroke(clockZoneBar, ShdUiTheme.Colors.Hairline, 1, 0.35)

	local zoneTitleLbl = Instance.new("TextLabel")
	zoneTitleLbl.AnchorPoint = Vector2.new(1, 0)
	zoneTitleLbl.Position = UDim2.new(1, -8, 0, 0)
	zoneTitleLbl.Size = UDim2.new(1, -14, 1, 0)
	zoneTitleLbl.BackgroundTransparency = 1
	zoneTitleLbl.Font = ShdUiTheme.Fonts.Heavy
	zoneTitleLbl.TextSize = barFontSize
	zoneTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	zoneTitleLbl.TextXAlignment = Enum.TextXAlignment.Right
	zoneTitleLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	zoneTitleLbl.Text = "SAFE SHELTER"
	ShdUiTheme.StyleWorldText(zoneTitleLbl)
	zoneTitleLbl.Parent = clockZoneBar

	-- Auto-Fade Gold Update Pill (118x20 on Mobile)
	local fadeGroup = Instance.new("CanvasGroup")
	fadeGroup.Name = "AutoFadeZoneGroup"
	fadeGroup.Size = if isMobileLayout then UDim2.fromOffset(118, 20) else UDim2.fromOffset(146, 26)
	fadeGroup.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	fadeGroup.BackgroundTransparency = if isMobileLayout then 0.12 else 0.08
	fadeGroup.BorderSizePixel = 0
	fadeGroup.GroupTransparency = 1.0
	fadeGroup.LayoutOrder = 2
	fadeGroup.Parent = topRightRoot
	ShdUiTheme.AddRightAccent(fadeGroup, ShdUiTheme.Colors.SignalOrange, 3)
	ShdUiTheme.AddStroke(fadeGroup, ShdUiTheme.Colors.Hairline, 1, 0.35)

	local goldLbl = Instance.new("TextLabel")
	goldLbl.Position = UDim2.fromOffset(6, 0)
	goldLbl.Size = UDim2.new(1, -14, 1, 0)
	goldLbl.BackgroundTransparency = 1
	goldLbl.Font = ShdUiTheme.Fonts.Heavy
	goldLbl.TextSize = if isMobileLayout then 10 else 13
	goldLbl.TextXAlignment = Enum.TextXAlignment.Right
	goldLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	goldLbl.Text = "150 G"
	ShdUiTheme.StyleWorldText(goldLbl)
	goldLbl.Parent = fadeGroup

	-- Persistent Wanted Rogue Agent Banner
	local wantedCard = Instance.new("Frame")
	wantedCard.Name = "WantedHazardStrip"
	wantedCard.Size = UDim2.new(1, 0, 0, alertRowHeight)
	wantedCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
	wantedCard.BackgroundTransparency = 0.08
	wantedCard.BorderSizePixel = 0
	wantedCard.Visible = false
	wantedCard.LayoutOrder = 3
	wantedCard.Parent = topRightRoot
	ShdUiTheme.AddRightAccent(wantedCard, ShdUiTheme.Colors.CriticalRed, 3)
	ShdUiTheme.AddHazardStripes(wantedCard, ShdUiTheme.Colors.CriticalRed, 0.72, 12)

	local wantedLbl = Instance.new("TextLabel")
	wantedLbl.Position = UDim2.fromOffset(6, 0)
	wantedLbl.Size = UDim2.new(1, -14, 1, 0)
	wantedLbl.BackgroundTransparency = 1
	wantedLbl.Font = ShdUiTheme.Fonts.Heavy
	wantedLbl.TextSize = barFontSize
	wantedLbl.TextXAlignment = Enum.TextXAlignment.Right
	wantedLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	wantedLbl.ZIndex = 3
	wantedLbl.Text = "ROGUE [*] | 0 G"
	ShdUiTheme.StyleWorldText(wantedLbl)
	wantedLbl.Parent = wantedCard

	-- SHD Wanted-Style Combat-Tag & Unsafe Logout Hazard Card
	local combatTagCard = Instance.new("CanvasGroup")
	combatTagCard.Name = "CombatTagHazardStrip"
	combatTagCard.Size = UDim2.new(1, 0, 0, alertRowHeight)
	combatTagCard.BackgroundColor3 = Color3.fromRGB(48, 22, 8)
	combatTagCard.BackgroundTransparency = 0.08
	combatTagCard.GroupTransparency = 1
	combatTagCard.BorderSizePixel = 0
	combatTagCard.Visible = false
	combatTagCard.LayoutOrder = 3
	combatTagCard.Parent = topRightRoot
	local combatTagAccent = ShdUiTheme.AddRightAccent(combatTagCard, ShdUiTheme.Colors.SignalOrange, 3)
	local combatTagStripes = ShdUiTheme.AddHazardStripes(combatTagCard, ShdUiTheme.Colors.SignalOrange, 0.74, 12)

	local combatTagLbl = Instance.new("TextLabel")
	combatTagLbl.Position = UDim2.fromOffset(6, 0)
	combatTagLbl.Size = UDim2.new(1, -14, 1, 0)
	combatTagLbl.BackgroundTransparency = 1
	combatTagLbl.Font = ShdUiTheme.Fonts.Heavy
	combatTagLbl.TextSize = barFontSize
	combatTagLbl.TextXAlignment = Enum.TextXAlignment.Right
	combatTagLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	combatTagLbl.ZIndex = 3
	combatTagLbl.Text = "COMBAT TAG | 15s"
	ShdUiTheme.StyleWorldText(combatTagLbl)
	combatTagLbl.Parent = combatTagCard

	local combatTagShowing = false
	local combatTagMode: "None" | "Timer" | "Critical" = "None"
	local combatTagFadeTween: Tween? = nil

	local function setCombatTagStripeColor(col: Color3)
		combatTagAccent.BackgroundColor3 = col
		for _, child in combatTagStripes:GetChildren() do
			if child:IsA("Frame") then
				child.BackgroundColor3 = col
			end
		end
	end

	-- Witness Report Strip
	local witnessBtnW = if isMobileLayout then 66 else 98
	local witnessTextLeft = witnessBtnW + 8

	local witnessCard = Instance.new("Frame")
	witnessCard.Name = "WitnessReportStrip"
	witnessCard.Size = UDim2.new(1, 0, 0, if isMobileLayout then 44 else 52)
	witnessCard.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	witnessCard.BackgroundTransparency = 0.06
	witnessCard.BorderSizePixel = 0
	witnessCard.Visible = false
	witnessCard.LayoutOrder = 4
	witnessCard.Parent = topRightRoot
	ShdUiTheme.AddRightAccent(witnessCard, ShdUiTheme.Colors.SignalOrange, 3)
	ShdUiTheme.AddStroke(witnessCard, ShdUiTheme.Colors.SignalOrange, 1, 0.35)

	local witnessBtn = Instance.new("TextButton")
	witnessBtn.AnchorPoint = Vector2.new(0, 0.5)
	witnessBtn.Position = UDim2.new(0, 4, 0.5, 0)
	witnessBtn.Size = UDim2.fromOffset(witnessBtnW, if isMobileLayout then 36 else 44)
	witnessBtn.BorderSizePixel = 0
	witnessBtn.Font = ShdUiTheme.Fonts.Heavy
	witnessBtn.TextSize = if isMobileLayout then 10 else 12
	witnessBtn.Text = if isMobileLayout then "REPORT" else "[K] REPORT"
	witnessBtn.AutoButtonColor = false
	ShdUiTheme.ApplyDivisionAmberBar(witnessBtn)
	witnessBtn.Parent = witnessCard

	local witnessTitle = Instance.new("TextLabel")
	witnessTitle.Position = UDim2.fromOffset(witnessTextLeft, if isMobileLayout then 4 else 5)
	witnessTitle.Size = UDim2.new(1, -(witnessTextLeft + 8), 0, if isMobileLayout then 17 else 19)
	witnessTitle.BackgroundTransparency = 1
	witnessTitle.Font = ShdUiTheme.Fonts.Heavy
	witnessTitle.TextSize = if isMobileLayout then 10 else 11
	witnessTitle.TextTruncate = Enum.TextTruncate.AtEnd
	witnessTitle.TextXAlignment = Enum.TextXAlignment.Right
	witnessTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
	witnessTitle.Text = "CRIME WITNESSED"
	ShdUiTheme.StyleWorldText(witnessTitle)
	witnessTitle.Parent = witnessCard

	local witnessTimer = Instance.new("TextLabel")
	witnessTimer.Position = UDim2.fromOffset(witnessTextLeft, if isMobileLayout then 22 else 25)
	witnessTimer.Size = UDim2.new(1, -(witnessTextLeft + 8), 0, 17)
	witnessTimer.BackgroundTransparency = 1
	witnessTimer.Font = ShdUiTheme.Fonts.Heavy
	witnessTimer.TextSize = if isMobileLayout then 10 else 11
	witnessTimer.TextXAlignment = Enum.TextXAlignment.Right
	witnessTimer.TextColor3 = ShdUiTheme.Colors.SignalOrange
	witnessTimer.Text = "45s"
	ShdUiTheme.StyleWorldText(witnessTimer)
	witnessTimer.Parent = witnessCard

	local toastStack = Instance.new("Frame")
	toastStack.Name = "ShdToastStack"
	toastStack.Size = UDim2.new(1, 0, 0, if isMobileLayout then 78 else 96)
	toastStack.BackgroundTransparency = 1
	toastStack.Active = false
	toastStack.LayoutOrder = 5
	toastStack.Parent = topRightRoot

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Vertical
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	toastLayout.Padding = UDim.new(0, 4)
	toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toastLayout.Parent = toastStack

	-- ==================== 2. DOCK, TOP-RIGHT LANE B, PILIHAN 1 CUSTOM SHD JUMP & MED/CARRY BAR ====================
	local layoutCallbacks = {
		OnUseMedical = function(itemId: MedicalItemId)
			remotes.MedicalUse:FireServer(itemId)
		end,
		OnOpenTerminal = function()
			if opts.OnRequestOpenTerminal then
				if isMobileLayout then
					-- Mobile BAG button opens the bag Items tab directly instead of Armor.
					localPlayer:SetAttribute("ShdOpenBagItemsRequested", true)
					opts.OnRequestOpenTerminal("Arsenal")
				else
					opts.OnRequestOpenTerminal("Body")
				end
			end
		end,
		OnDropCarry = function()
			remotes.DownedInteract:FireServer("Drop")
		end,
		OnEquipSlot = function(slotIndex: number)
			if opts.WeaponStrip then
				opts.WeaponStrip:EquipSlot(slotIndex)
			end
		end,
	}
	local dockHandle = layoutModule.CreateDockAndCarry(gui, safeTopY, layoutCallbacks)

	-- ==================== 3. COMPACT VARIAN 3 TRUE 3D WAIST HOLOGRAM ====================
	local CANVAS_W = layoutSpec.CanvasW
	local CANVAS_H = layoutSpec.CanvasH
	local waistHolo = ShdHoloPlane3D.new({
		Name = "ShdSpatialWaistRig3D",
		CanvasSize = Vector2.new(CANVAS_W, CANVAS_H),
		BaseSizeStuds = layoutSpec.BaseSizeStuds,
		ParallaxDepthStuds = 0.038,
		AccentColor = ShdUiTheme.Colors.SignalOrange,
		EnableBackPlane = true,
		EnableTether = true,
		Interactive = layoutSpec.Interactive,
	})

	local holoRoot = waistHolo.Root

	local vitalsCard = Instance.new("Frame")
	vitalsCard.Name = "CompactVitalsRow"
	vitalsCard.Size = UDim2.new(1, 0, 0, 68)
	vitalsCard.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	vitalsCard.BackgroundTransparency = 0.08
	vitalsCard.BorderSizePixel = 0
	vitalsCard.Parent = holoRoot
	local coreAccent = ShdUiTheme.AddLeftAccent(vitalsCard, ShdUiTheme.Colors.SignalOrange, 3)
	ShdUiTheme.AddStroke(vitalsCard, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

	local bodyBoxFrame = Instance.new("Frame")
	bodyBoxFrame.Name = "BoxyR15InjuryIcon"
	bodyBoxFrame.Position = UDim2.fromOffset(8, 10)
	bodyBoxFrame.Size = UDim2.fromOffset(32, 46)
	bodyBoxFrame.BackgroundColor3 = ShdUiTheme.Colors.Surface
	bodyBoxFrame.BackgroundTransparency = 0.12
	bodyBoxFrame.BorderSizePixel = 0
	bodyBoxFrame.Parent = vitalsCard
	local bodyBoxStroke = ShdUiTheme.AddStroke(bodyBoxFrame, ShdUiTheme.Colors.Hairline, 1, 0.35)

	local function makeLimbSquare(name: string, pos: UDim2, sz: UDim2): Frame
		local sq = Instance.new("Frame")
		sq.Name = "LimbSq_" .. name
		sq.Position = pos
		sq.Size = sz
		sq.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
		sq.BorderSizePixel = 0
		sq.Parent = bodyBoxFrame
		return sq
	end

	local limbSquares: { [string]: Frame } = {
		Head = makeLimbSquare("Head", UDim2.fromOffset(11, 3), UDim2.fromOffset(10, 9)),
		LArm = makeLimbSquare("LArm", UDim2.fromOffset(4, 14), UDim2.fromOffset(5, 14)),
		Torso = makeLimbSquare("Torso", UDim2.fromOffset(11, 14), UDim2.fromOffset(10, 14)),
		RArm = makeLimbSquare("RArm", UDim2.fromOffset(23, 14), UDim2.fromOffset(5, 14)),
		LLeg = makeLimbSquare("LLeg", UDim2.fromOffset(10, 30), UDim2.fromOffset(5, 13)),
		RLeg = makeLimbSquare("RLeg", UDim2.fromOffset(17, 30), UDim2.fromOffset(5, 13)),
	}

	local ammoCol = Instance.new("Frame")
	ammoCol.Name = "BoldAmmoCol"
	ammoCol.Position = UDim2.fromOffset(44, 8)
	ammoCol.Size = UDim2.fromOffset(66, 52)
	ammoCol.BackgroundTransparency = 1
	ammoCol.Parent = vitalsCard

	local ammoBigLbl = Instance.new("TextLabel")
	ammoBigLbl.Position = UDim2.fromOffset(0, 1)
	ammoBigLbl.Size = UDim2.new(1, -6, 0, 29)
	ammoBigLbl.BackgroundTransparency = 1
	ammoBigLbl.Font = ShdUiTheme.Fonts.Heavy
	ammoBigLbl.TextSize = 26
	ammoBigLbl.TextXAlignment = Enum.TextXAlignment.Right
	ammoBigLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	ammoBigLbl.Text = "---"
	ShdUiTheme.StyleWorldText(ammoBigLbl, 0.14)
	ammoBigLbl.Parent = ammoCol

	local ammoSubLbl = Instance.new("TextLabel")
	ammoSubLbl.Position = UDim2.fromOffset(0, 30)
	ammoSubLbl.Size = UDim2.new(1, -6, 0, 16)
	ammoSubLbl.BackgroundTransparency = 1
	ammoSubLbl.Font = ShdUiTheme.Fonts.Heavy
	ammoSubLbl.TextSize = 12
	ammoSubLbl.TextXAlignment = Enum.TextXAlignment.Right
	ammoSubLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	ammoSubLbl.Text = layoutSpec.AmmoSubEmpty
	ShdUiTheme.StyleWorldText(ammoSubLbl, 0.22)
	ammoSubLbl.Parent = ammoCol

	local vDivider = Instance.new("Frame")
	vDivider.Position = UDim2.fromOffset(112, 8)
	vDivider.Size = UDim2.fromOffset(1, 52)
	vDivider.BackgroundColor3 = ShdUiTheme.Colors.Hairline
	vDivider.BackgroundTransparency = 0.35
	vDivider.BorderSizePixel = 0
	vDivider.Parent = vitalsCard

	local barsWrap = Instance.new("Frame")
	barsWrap.Position = UDim2.fromOffset(115, 11)
	barsWrap.Size = UDim2.new(1, -124, 0, 36)
	barsWrap.BackgroundTransparency = 1
	barsWrap.Parent = vitalsCard

	local updateVitals = (require(script.Parent:WaitForChild("waist"):WaitForChild("ShdWaistVitals")) :: any)
		.Create(barsWrap, holoRoot, isMobileLayout)

	local holoExtras = layoutModule.CreateHoloExtras(holoRoot, layoutCallbacks)

	local localPosSpring = SpatialProjector.NewSpring2D(20.0)
	local tiltSpring = SpatialProjector.NewSpring2D(16.0)
	local prevCamLook: Vector3? = nil

	local waistVisibleUntil = os.clock() + WAIST_UPDATE_HOLD_SEC
	local prevHpRatio = -1.0
	local prevStamVal = -1.0
	local prevLimbHash = -1.0
	local prevWeaponPulseAt = 0.0
	local prevAmmoSnap = -1
	local prevXpSnap = -1

	local telemetryHideAt = os.clock() + TELEMETRY_HOLD_SEC
	local fadeTween: Tween? = nil
	local lastKnownZone = ""
	local lastKnownGold = -1
	local activeWitnessId: string? = nil
	local activeWitnessExpiresAt = 0.0
	local toastSeq = 0
	local lastMKeyPressedAt = -10.0
	local lastRemoteToastMsg = ""
	local lastRemoteToastAt = -10.0

	local function restoreCarriedNpcNameplates()
		for hum, prevMode in suppressedCarriedNpcs do
			if hum.Parent then
				hum.DisplayDistanceType = prevMode
			end
		end
		table.clear(suppressedCarriedNpcs)
	end

	local function suppressNearbyCarriedNpcNameplates(char: Model)
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not hrp or not hrp:IsA("BasePart") then
			return
		end
		for _, inst in Workspace:GetChildren() do
			if inst:IsA("Model") and inst ~= char and Players:GetPlayerFromCharacter(inst) == nil then
				local hum = inst:FindFirstChildOfClass("Humanoid")
				local root = inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChild("UpperTorso")
				if hum and root and root:IsA("BasePart") and (root.Position - hrp.Position).Magnitude <= 7.5 then
					if suppressedCarriedNpcs[hum] == nil and hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
						suppressedCarriedNpcs[hum] = hum.DisplayDistanceType
						hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					end
				end
			end
		end
	end

	local function revealTopTelemetry()
		if destroyed then
			return
		end
		telemetryHideAt = os.clock() + TELEMETRY_HOLD_SEC
		if fadeTween then
			fadeTween:Cancel()
			fadeTween = nil
		end
		fadeGroup.Visible = true
		local tw = TweenService:Create(fadeGroup, ShdUiTheme.Tweens.SnapOut, {
			GroupTransparency = 0.0,
		})
		fadeTween = tw
		tw:Play()
	end

	local function pushFuiToast(category: string, message: string)
		if destroyed or message == "" then
			return
		end
		local existing: { Frame } = {}
		for _, child in toastStack:GetChildren() do
			if child:IsA("Frame") then
				table.insert(existing, child)
			end
		end
		if #existing >= 3 then
			existing[1]:Destroy()
		end

		toastSeq += 1
		local accentCol = if category == "Danger" or category == "Crime"
			then ShdUiTheme.Colors.CriticalRed
			elseif category == "Safe" or category == "Medical" then ShdUiTheme.Colors.SafeEmerald
			elseif category == "Mastery" then ShdUiTheme.Colors.SignalOrange
			else ShdUiTheme.Colors.PostureCyan

		local row = Instance.new("Frame")
		row.Name = "ShdToast_" .. tostring(toastSeq)
		row.Size = UDim2.new(1, 0, 0, alertRowHeight)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		row.BackgroundTransparency = if isMobileLayout then 0.12 else 0.08
		row.BorderSizePixel = 0
		row.LayoutOrder = toastSeq
		row.Parent = toastStack
		ShdUiTheme.AddRightAccent(row, accentCol, 3)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(6, 0)
		lbl.Size = UDim2.new(1, -14, 0, alertRowHeight)
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.BackgroundTransparency = 1
		lbl.Font = ShdUiTheme.Fonts.Bold
		lbl.TextSize = barFontSize
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Right
		lbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		lbl.Text = message
		ShdUiTheme.StyleWorldText(lbl)
		lbl.Parent = row

		revealTopTelemetry()
		-- Wrapped messages need longer to read than one-line ones
		task.delay(if #message > 50 then 6.5 else 4.0, function()
			if row.Parent then
				row:Destroy()
			end
		end)
	end

	local displayGoldVal = Instance.new("NumberValue")
	displayGoldVal.Name = "DisplayGold"
	displayGoldVal.Value = 150
	displayGoldVal.Parent = fadeGroup

	local function formatGoldComma(amount: number): string
		local rounded = math.max(0, math.floor(amount + 0.5))
		local raw = tostring(rounded)
		return raw:reverse():gsub("%d%d%d", "%1,"):reverse():gsub("^,", "")
	end

	local goldDeltaSeq = 0
	displayGoldVal:GetPropertyChangedSignal("Value"):Connect(function()
		goldLbl.Text = formatGoldComma(displayGoldVal.Value) .. " G"
	end)

	local function formatWorldClockTag(): string
		local ct = Lighting.ClockTime % 24
		local h = math.floor(ct)
		local m = math.floor((ct - h) * 60)
		local rawPhase = Lighting:GetAttribute(DayNightConfig.Attributes.DayPhase)
		local phaseShort = if rawPhase == "Night" then "NIGHT" elseif rawPhase == "Dusk" then "DUSK" else "DAY"
		return string.format("%02d:%02d %s", h, m, phaseShort)
	end

	local function refreshZoneAndBounty()
		local char = localPlayer.Character
		local zoneRaw = if char then char:GetAttribute(ATTR.CurrentZone) else nil
		local zoneId = if typeof(zoneRaw) == "string" then zoneRaw else "SafeShelter"
		local def = ZoneConfig.GetZone(zoneId)

		zoneTitleLbl.Text = string.format("%s | %s", formatWorldClockTag(), string.upper(def.ShortLabel))
		zoneAccent.BackgroundColor3 = def.BadgeColor

		local rawGold = localPlayer:GetAttribute(ATTR.GoldBalance)
		local gold = if typeof(rawGold) == "number" then math.max(0, math.floor(rawGold)) else 150
		if lastKnownGold >= 0 and gold ~= lastKnownGold then
			local diff = gold - lastKnownGold
			local sign = if diff > 0 then "+" else "-"
			goldDeltaSeq += 1
			local seq = goldDeltaSeq
			goldLbl.Text = string.format("%s G (%s%s)", formatGoldComma(displayGoldVal.Value), sign, formatGoldComma(math.abs(diff)))
			revealTopTelemetry()
			task.delay(0.9, function()
				if goldDeltaSeq ~= seq or not displayGoldVal.Parent then
					return
				end
				TweenService:Create(displayGoldVal, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
					Value = gold,
				}):Play()
			end)
		else
			displayGoldVal.Value = gold
			goldLbl.Text = formatGoldComma(gold) .. " G"
		end
		if zoneId ~= lastKnownZone then
			lastKnownZone = zoneId
		end
		lastKnownGold = gold

		local rawWanted = localPlayer:GetAttribute(ATTR.WantedLevel)
		local wanted = if typeof(rawWanted) == "number" then math.clamp(math.floor(rawWanted), 0, 3) else 0
		local rawBounty = localPlayer:GetAttribute(ATTR.BountyGold)
		local bounty = if typeof(rawBounty) == "number" then math.max(0, math.floor(rawBounty)) else 0

		if wanted > 0 then
			wantedCard.Visible = true
			wantedLbl.Text = string.format("WANTED [%s] | %d G", string.rep("*", wanted), bounty)
		else
			wantedCard.Visible = false
		end
	end

	local function submitWitnessReportNow()
		if activeWitnessId then
			local id = activeWitnessId
			activeWitnessId = nil
			activeWitnessExpiresAt = 0.0
			witnessCard.Visible = false
			remotes.ReportBandit:FireServer(id)
		end
	end

	-- PC Gameplay Hotkeys: [H] Bandage, [T] Splint, [J] Medkit, [K] Report Bandit, [B] Drop Carried
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if input.KeyCode == Enum.KeyCode.Tab then
				lastMKeyPressedAt = os.clock()
				return
			end
			if
				gameProcessed
				or GuiService.MenuIsOpen
				or UserInputService:GetFocusedTextBox() ~= nil
				or localPlayer:GetAttribute("ShdTerminalOpen") == true
				or localPlayer:GetAttribute("ShdModalOpen") == true
			then
				return
			end
			if input.KeyCode == Enum.KeyCode.K and activeWitnessId ~= nil then
				submitWitnessReportNow()
			elseif input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.J then
				-- Holster held weapon and disarm throwable immediately so medical prop/anim never overlaps weapons.
				localPlayer:SetAttribute("ShdThrowableArmed", false)
				local char = localPlayer.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if hum then
					hum:UnequipTools()
				end
				if input.KeyCode == Enum.KeyCode.H then
					remotes.MedicalUse:FireServer("Bandage")
				elseif input.KeyCode == Enum.KeyCode.T then
					remotes.MedicalUse:FireServer("Splint")
				else
					remotes.MedicalUse:FireServer("FieldMedkit")
				end
			elseif input.KeyCode == Enum.KeyCode.B then
				local char = localPlayer.Character
				if char and char:GetAttribute(ATTR.IsCarrying) == true then
					remotes.DownedInteract:FireServer("Drop")
				end
			end
		end)
	)

	table.insert(
		connections,
		remotes.SurvivalToast.OnClientEvent:Connect(function(category: unknown, message: unknown)
			if typeof(message) == "string" and message ~= "" then
				lastRemoteToastMsg = message
				lastRemoteToastAt = os.clock()
				pushFuiToast(if typeof(category) == "string" then category else "Info", message)
			end
		end)
	)

	witnessBtn.Activated:Connect(submitWitnessReportNow)

	table.insert(
		connections,
		remotes.WitnessAlert.OnClientEvent:Connect(function(rawPayload: unknown)
			if typeof(rawPayload) ~= "table" then
				return
			end
			local payload = rawPayload :: WitnessAlertPayload
			if typeof(payload.AlertId) ~= "string" then
				return
			end
			activeWitnessId = payload.AlertId
			local dur = if typeof(payload.DurationSec) == "number" then payload.DurationSec else 45.0
			activeWitnessExpiresAt = os.clock() + dur
			witnessTitle.Text = string.upper(string.format("%s: %s", tostring(payload.CrimeKind), tostring(payload.SuspectName)))
			witnessTimer.Text = string.format("%ds", math.ceil(dur))
			witnessCard.Visible = true
		end)
	)

	table.insert(connections, remotes.ZoneChanged.OnClientEvent:Connect(refreshZoneAndBounty))
	table.insert(connections, remotes.BountySync.OnClientEvent:Connect(refreshZoneAndBounty))
	table.insert(connections, localPlayer:GetAttributeChangedSignal(ATTR.GoldBalance):Connect(refreshZoneAndBounty))
	table.insert(connections, localPlayer:GetAttributeChangedSignal(ATTR.WantedLevel):Connect(refreshZoneAndBounty))
	table.insert(connections, localPlayer:GetAttributeChangedSignal(ATTR.BountyGold):Connect(refreshZoneAndBounty))
	table.insert(connections, Lighting:GetAttributeChangedSignal(DayNightConfig.Attributes.DayPhase):Connect(refreshZoneAndBounty))
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("ShdLastFocusScanAt"):Connect(function()
			waistVisibleUntil = os.clock() + WAIST_UPDATE_HOLD_SEC
		end)
	)
	task.spawn(function()
		while (not destroyed) and fadeGroup.Parent do
			local char = localPlayer.Character
			local zoneRaw = if char then char:GetAttribute(ATTR.CurrentZone) else nil
			local zoneId = if typeof(zoneRaw) == "string" then zoneRaw else "SafeShelter"
			local def = ZoneConfig.GetZone(zoneId)
			zoneTitleLbl.Text = string.format("%s | %s", formatWorldClockTag(), string.upper(def.ShortLabel))
			task.wait(2.0)
		end
	end)

	local function bindCharacter(char: Model?)
		for _, c in charConnections do
			c:Disconnect()
		end
		table.clear(charConnections)
		restoreCarriedNpcNameplates()
		localPosSpring:Reset(nil)
		tiltSpring:Reset(nil)
		prevCamLook = nil
		prevHpRatio = -1.0
		prevStamVal = -1.0
		prevLimbHash = -1.0
		waistVisibleUntil = os.clock() + WAIST_UPDATE_HOLD_SEC
		if not char then
			return
		end
		table.insert(charConnections, char:GetAttributeChangedSignal(ATTR.CurrentZone):Connect(refreshZoneAndBounty))
		refreshZoneAndBounty()
	end

	if localPlayer.Character then
		bindCharacter(localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(bindCharacter))

	RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Camera.Value + 8, function(dt: number)
		if destroyed then
			return
		end

		local now = os.clock()
		if fadeGroup.Visible and telemetryHideAt > 0 and now >= telemetryHideAt then
			telemetryHideAt = 0
			if fadeTween then
				fadeTween:Cancel()
			end
			local tw = TweenService:Create(fadeGroup, ShdUiTheme.Tweens.FadeOut, {
				GroupTransparency = 1.0,
			})
			fadeTween = tw
			tw.Completed:Connect(function(st: Enum.PlaybackState)
				if st == Enum.PlaybackState.Completed and telemetryHideAt == 0 then
					fadeGroup.Visible = false
				end
			end)
			tw:Play()
		end

		if activeWitnessId then
			local rem = activeWitnessExpiresAt - now
			if rem <= 0 then
				activeWitnessId = nil
				witnessCard.Visible = false
			else
				witnessTimer.Text = string.format("%ds", math.ceil(rem))
			end
		end

		local terminalOpen = (if opts.IsTerminalOpen then opts.IsTerminalOpen() else false)
			or (localPlayer:GetAttribute("ShdTerminalOpen") == true)
		local scopeZoomActive = localPlayer:GetAttribute("ShdScopeZoomActive") == true
		local hudVisible = (not terminalOpen) and (not scopeZoomActive)
		if gui.Enabled ~= hudVisible then
			gui.Enabled = hudVisible
		end
		if topRightRoot.Visible ~= hudVisible then
			topRightRoot.Visible = hudVisible
		end
		local rawDock = dockHandle :: any
		if typeof(rawDock) == "table" then
			if typeof(rawDock.SetVisible) == "function" then
				rawDock:SetVisible(hudVisible)
			elseif typeof(rawDock.Root) == "Instance" and rawDock.Root:IsA("GuiObject") then
				if rawDock.Root.Visible ~= hudVisible then
					rawDock.Root.Visible = hudVisible
				end
			end
		end

		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local cam = Workspace.CurrentCamera

		-- Live SHD Combat-Tag & Unsafe Logout Banner evaluation
		do
			local rawEndsAt = localPlayer:GetAttribute(ATTR.CombatTagEndsAt)
			local remSec = if typeof(rawEndsAt) == "number" then (rawEndsAt - Workspace:GetServerTimeNow()) else 0.0
			local charDownedRaw = if char then char:GetAttribute(ATTR.DownedState) else nil
			local charIsDowned = (typeof(charDownedRaw) == "string" and charDownedRaw ~= "" and charDownedRaw ~= "None")
				or (char ~= nil and char:GetAttribute("ActiveRagdollMode") == "FullRagdoll")
			local charIsBleeding = char ~= nil and char:GetAttribute(LimbConfig.IsBleedingAttribute) == true
			local charAlive = hum ~= nil and hum.Health > 0 and (char == nil or char:GetAttribute(LimbConfig.IsDeadAttribute) ~= true)

			if charAlive and (charIsDowned or charIsBleeding or remSec > 0.05) then
				local targetMode: "Timer" | "Critical" = if (charIsDowned or charIsBleeding) then "Critical" else "Timer"
				if targetMode ~= combatTagMode then
					combatTagMode = targetMode
					if targetMode == "Critical" then
						combatTagCard.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
						setCombatTagStripeColor(ShdUiTheme.Colors.CriticalRed)
					else
						combatTagCard.BackgroundColor3 = Color3.fromRGB(48, 22, 8)
						setCombatTagStripeColor(ShdUiTheme.Colors.SignalOrange)
					end
				end
				if charIsDowned then
					combatTagLbl.Text = "DOWNED - UNSAFE EXIT"
				elseif charIsBleeding then
					combatTagLbl.Text = "BLEEDING - UNSAFE EXIT"
				else
					combatTagLbl.Text = string.format("COMBAT TAG | %02ds", math.max(1, math.ceil(remSec)))
				end
				if not combatTagShowing then
					combatTagShowing = true
					if combatTagFadeTween then
						combatTagFadeTween:Cancel()
						combatTagFadeTween = nil
					end
					combatTagCard.GroupTransparency = 0
					combatTagCard.Visible = true
				end
			elseif combatTagShowing then
				combatTagShowing = false
				combatTagMode = "None"
				if combatTagFadeTween then
					combatTagFadeTween:Cancel()
				end
				local tw = TweenService:Create(combatTagCard, ShdUiTheme.Tweens.SnapOut, {
					GroupTransparency = 1,
				})
				combatTagFadeTween = tw
				tw.Completed:Connect(function(playbackState: Enum.PlaybackState)
					if playbackState == Enum.PlaybackState.Completed and not combatTagShowing then
						combatTagCard.Visible = false
					end
				end)
				tw:Play()
			end
		end

		if terminalOpen or not char or not hum or hum.Health <= 0 or not cam then
			stealthEyePill.Visible = false
			waistHolo:SetVisible(false)
			dockHandle:HideCarry()
			return
		end

		local hipPart = char:FindFirstChild("LowerTorso")
			or char:FindFirstChild("UpperTorso")
			or char:FindFirstChild("HumanoidRootPart")
		if not hipPart or not hipPart:IsA("BasePart") then
			waistHolo:SetVisible(false)
			return
		end

		local vitAttr = char:GetAttribute(LimbConfig.VitalityRatioAttribute)
		local hpRatio = if typeof(vitAttr) == "number"
			then math.clamp(vitAttr, 0, 1)
			elseif hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0, 1)
			else 1.0
		local downedRaw = char:GetAttribute(ATTR.DownedState)
		local isDowned = typeof(downedRaw) == "string" and downedRaw ~= "None"
		local isBleeding = char:GetAttribute(LimbConfig.IsBleedingAttribute) == true
		local isCarrying = char:GetAttribute(ATTR.IsCarrying) == true

		if isCarrying then
			suppressNearbyCarriedNpcNameplates(char)
		elseif next(suppressedCarriedNpcs) ~= nil then
			restoreCarriedNpcNameplates()
		end

		local hasAnyLimbDamage = false
		local hasAnyBrokenLimb = false
		local limbHash = 0.0
		local critPulse = (0.5 + 0.5 * math.sin(now * 9.5)) > 0.38
		for idx, reg in BOXY_BODY_REGIONS do
			local rRatio, rDmg, rBrk = evaluateRegionDamage(char, reg.Parts)
			if rDmg then
				hasAnyLimbDamage = true
			end
			if rBrk then
				hasAnyBrokenLimb = true
			end
			limbHash += math.floor(rRatio * 100) * (idx * 17)
			local sq = limbSquares[reg.Key]
			if sq then
				if rBrk or rRatio <= 0.01 then
					sq.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
					sq.BackgroundTransparency = if critPulse then 0.0 else 0.48
				elseif rRatio < 0.85 or rDmg then
					sq.BackgroundColor3 = ShdUiTheme.Colors.AmberWarning
					sq.BackgroundTransparency = 0.0
				else
					sq.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
					sq.BackgroundTransparency = 0.08
				end
			end
		end
		bodyBoxStroke.Color = if hasAnyBrokenLimb or isBleeding
			then ShdUiTheme.Colors.CriticalRed
			elseif hasAnyLimbDamage then ShdUiTheme.Colors.AmberWarning
			else ShdUiTheme.Colors.Hairline

		local isWounded = (hpRatio < 0.995) or isBleeding or hasAnyLimbDamage or isDowned

		local rawMaxStam = char:GetAttribute(ATTR.MaxStamina)
		local maxStam = if typeof(rawMaxStam) == "number" and rawMaxStam > 0 then rawMaxStam else DuelConfig.Stamina.Max
		local stamRaw = char:GetAttribute(ATTR.DuelStamina)
		local stamVal = if typeof(stamRaw) == "number" then math.clamp(stamRaw, 0, maxStam) else maxStam
		local stamRatio = math.clamp(stamVal / math.max(1, maxStam), 0, 1)
		local shieldBreak = char:GetAttribute("ShdDuelShieldBreak") == true

		local bCount = localPlayer:GetAttribute(ATTR.MedicalBandageCount)
		local sCount = localPlayer:GetAttribute(ATTR.MedicalSplintCount)
		local mCount = localPlayer:GetAttribute(ATTR.MedicalMedkitCount)
		local counts: { [MedicalItemId]: number } = {
			Bandage = if typeof(bCount) == "number" then math.max(0, math.floor(bCount)) else MedicalConfig.Items.Bandage.StartingCount,
			Splint = if typeof(sCount) == "number" then math.max(0, math.floor(sCount)) else MedicalConfig.Items.Splint.StartingCount,
			FieldMedkit = if typeof(mCount) == "number" then math.max(0, math.floor(mCount)) else MedicalConfig.Items.FieldMedkit.StartingCount,
		}
		local urgentMed: { [MedicalItemId]: boolean } = {
			Bandage = isBleeding,
			Splint = hasAnyBrokenLimb,
			FieldMedkit = (not isBleeding and not hasAnyBrokenLimb and hpRatio < 0.65),
		}

		local tName = char:GetAttribute(ATTR.CarryingTargetName)
		local carryingWho = if typeof(tName) == "string" and tName ~= "" then string.upper(tName) else "NPC"
		dockHandle:UpdateMedsAndCarry(isWounded, isCarrying, carryingWho, counts, urgentMed)

		local tool = char:FindFirstChildOfClass("Tool")
		local curAmmoSnap = -2
		if tool and WeaponConfig.IsBallisticGun(tool) then
			local stats = WeaponConfig.ReadFromTool(tool)
			local rawAmmo = tool:GetAttribute(ATTR.AmmoInMag)
			local ammo = if typeof(rawAmmo) == "number" then math.max(0, math.floor(rawAmmo)) else stats.MagSize
			local rawRes = localPlayer:GetAttribute(BackpackConfig.GetReserveAttrName(stats.AmmoType))
			local reserve = if typeof(rawRes) == "number" and rawRes == rawRes then math.max(0, math.floor(rawRes)) else 0
			local reloading = tool:GetAttribute(ATTR.IsReloading) == true
			curAmmoSnap = if reloading then -3 else (ammo * 1000 + reserve)
			if reloading then
				ammoBigLbl.Text = "RLD"
				ammoBigLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
				ammoSubLbl.Text = string.format("/%02d", reserve)
				ammoSubLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
			else
				ammoBigLbl.Text = string.format("%02d", ammo)
				ammoBigLbl.TextColor3 = if ammo <= 0 then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.TextPrimary
				if ammo <= 0 and reserve <= 0 then
					ammoSubLbl.Text = "EMPTY"
					ammoSubLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
				elseif ammo <= 0 then
					ammoSubLbl.Text = if isMobileLayout
						then string.format("RLD /%02d", reserve)
						else string.format("[R]/%02d", reserve)
					ammoSubLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
				else
					ammoSubLbl.Text = string.format("/%02d", reserve)
					ammoSubLbl.TextColor3 = if reserve <= 0 then ShdUiTheme.Colors.AmberWarning else ShdUiTheme.Colors.TextSecondary
				end
			end
		elseif tool and MeleeConfig.IsMeleeBlade(tool) then
			curAmmoSnap = -1
			ammoBigLbl.Text = "BLD"
			ammoBigLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
			ammoSubLbl.Text = ShdUiTheme.FormatWeaponCode(tool.Name)
			ammoSubLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
		else
			curAmmoSnap = 0
			ammoBigLbl.Text = "---"
			ammoBigLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
			ammoSubLbl.Text = layoutSpec.AmmoSubEmpty
			ammoSubLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
		end

		local isAiming = localPlayer:GetAttribute("ShdIsAiming") == true
		local weaponPulseAttr = localPlayer:GetAttribute("ShdHudWeaponPulseAt")
		local weaponPulseAt = if typeof(weaponPulseAttr) == "number" then weaponPulseAttr else 0.0

		if prevHpRatio >= 0 and math.abs(hpRatio - prevHpRatio) > 0.002 then
			waistVisibleUntil = now + WAIST_UPDATE_HOLD_SEC
		end
		if prevStamVal >= 0 and math.abs(stamVal - prevStamVal) > 0.4 and not isAiming then
			waistVisibleUntil = now + WAIST_UPDATE_HOLD_SEC
		end
		if prevLimbHash >= 0 and limbHash ~= prevLimbHash then
			waistVisibleUntil = now + WAIST_UPDATE_HOLD_SEC
		end
		local xpValRaw = localPlayer:GetAttribute(ATTR.AgentXp)
		local lvValRaw = localPlayer:GetAttribute(ATTR.AgentLevel)
		local curXpSnap = (if typeof(lvValRaw) == "number" then lvValRaw else 1) * 100000
			+ (if typeof(xpValRaw) == "number" then math.floor(xpValRaw) else 0)
		if prevXpSnap ~= -1 and curXpSnap ~= prevXpSnap then
			waistVisibleUntil = now + WAIST_UPDATE_HOLD_SEC
		end
		prevXpSnap = curXpSnap

		if weaponPulseAt > prevWeaponPulseAt or (not isAiming and prevAmmoSnap ~= -1 and curAmmoSnap ~= prevAmmoSnap) then
			waistVisibleUntil = now + 2.6
		end

		prevHpRatio = hpRatio
		prevStamVal = stamVal
		prevLimbHash = limbHash
		prevWeaponPulseAt = weaponPulseAt
		prevAmmoSnap = curAmmoSnap

		if isAiming or scopeZoomActive then
			stealthEyePill.Visible = false
			waistHolo:SetVisible(false)
			return
		end

		local isCrouching = char:GetAttribute(ATTR.IsWalkToggled) == true
		local isProne = char:GetAttribute("SurvivalProneToggled") == true
		local isVehPass = localPlayer:GetAttribute("IsVehiclePassenger") == true
		stealthEyePill.Visible = isCrouching or isProne
		stealthEyeLbl.Text = if isProne then "PRONE" else "HIDDEN"
		local humNow = char:FindFirstChildOfClass("Humanoid")
		if isVehPass and humNow then
			local seatIdxRaw = localPlayer:GetAttribute("VehicleSeatIndex")
			local sideSign = if seatIdxRaw == 3 then -1.0 else 1.0
			local hasTool = char:FindFirstChildOfClass("Tool") ~= nil or localPlayer:GetAttribute("ShdThrowableArmed") == true
			local targetOff = if hasTool then Vector3.new(sideSign * 4.1, 1.6, 0) else Vector3.new(sideSign * 2.2, 0.85, 0)
			humNow.CameraOffset = humNow.CameraOffset:Lerp(targetOff, math.clamp(dt * 10, 0, 1))
		elseif isProne then
			if humNow then
				humNow.CameraOffset = humNow.CameraOffset:Lerp(Vector3.new(0, -2.55, 0), math.clamp(dt * 10, 0, 1))
				if humNow.WalkSpeed > 5.2 then
					humNow.WalkSpeed = 5.0
				end
			end
		elseif isCrouching then
			if humNow then
				humNow.CameraOffset = humNow.CameraOffset:Lerp(Vector3.new(0, -1.05, 0), math.clamp(dt * 10, 0, 1))
			end
		else
			if humNow and humNow.CameraOffset.Magnitude > 0.01 then
				humNow.CameraOffset = humNow.CameraOffset:Lerp(Vector3.zero, math.clamp(dt * 12, 0, 1))
			end
		end

		local rawScanActive = localPlayer:GetAttribute("ShdFocusScanActiveUntil")
		local rawScanCd = localPlayer:GetAttribute("ShdFocusScanCooldownUntil")
		local scanActiveEnd = if typeof(rawScanActive) == "number" then rawScanActive else 0.0
		local scanCdEnd = if typeof(rawScanCd) == "number" then rawScanCd else 0.0
		local SCAN_FADE_SEC = 0.28
		local scanBarNeeded = (now < scanCdEnd + SCAN_FADE_SEC)

		local keepWaistActive = isWounded
			or (stamRatio < 0.995)
			or shieldBreak
			or isCarrying
			or scanBarNeeded
			or (now < waistVisibleUntil)

		if not keepWaistActive then
			waistHolo:SetVisible(false)
			return
		end

		updateVitals({
			Hp = hpRatio,
			Downed = isDowned,
			Energy = stamRatio,
			EnergyValue = stamVal,
			EnergyLow = stamVal <= DuelConfig.Stamina.LowEnergyThreshold,
			ShieldBreak = shieldBreak,
			Bleeding = isBleeding,
			Broken = hasAnyBrokenLimb,
			Damaged = hasAnyLimbDamage,
			Counts = counts,
		})

		local snaps = if opts.WeaponStrip then opts.WeaponStrip:GetOrderedSlots() else {}
		holoExtras:Update(snaps :: any, isWounded, isCarrying, carryingWho, counts, urgentMed)

		local borderDanger = isBleeding or hasAnyBrokenLimb or shieldBreak or isDowned
		local liveAccent = if borderDanger then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.SignalOrange
		coreAccent.BackgroundColor3 = liveAccent
		waistHolo:SetAccentColor(liveAccent)

		local camCF = cam.CFrame
		local hipAnchor = hipPart.Position + camCF.RightVector * 0.36 + Vector3.new(0, 0.16, 0)
		local hipInCam = camCF:PointToObjectSpace(hipAnchor)

		local hipDepthZ = math.clamp(-hipInCam.Z, 2.5, 16.0)
		local renderDepthZ = 2.15
		local projScale = renderDepthZ / hipDepthZ

		local halfH = renderDepthZ * math.tan(math.rad(cam.FieldOfView * 0.5))
		local vp = cam.ViewportSize
		local aspect = vp.X / math.max(1, vp.Y)
		local halfW = halfH * aspect

		local angularHeightFrac = layoutSpec.AngularHeightFrac
		-- Scale down gently as camera zooms out and cap max screen height so Waist HUD never looks oversized
		local zoomScale = math.clamp(9.2 / math.max(hipDepthZ, 6.2), 0.56, 1.0)
		local maxPlaneH = halfH * math.min(angularHeightFrac, if isMobileLayout then 0.28 else 0.31)
		local planeH = math.min(halfH * angularHeightFrac * zoomScale, maxPlaneH)
		local planeW = planeH * (CANVAS_W / CANVAS_H)

		local offsetRight = planeW * 0.64
		local rawTargetX = hipInCam.X * projScale + offsetRight
		local rawTargetY = hipInCam.Y * projScale + planeH * layoutSpec.TargetYOffsetFactor

		local minX, maxX, minY, maxY = layoutSpec.ComputeClampBounds(halfW, halfH, planeW, planeH)

		local clampedTarget = Vector2.new(
			math.clamp(rawTargetX, math.min(minX, maxX), maxX),
			math.clamp(rawTargetY, math.min(minY, maxY), maxY)
		)

		local smoothLocal = localPosSpring:Step(clampedTarget, dt)
		local planeWorldPos = camCF:PointToWorldSpace(Vector3.new(smoothLocal.X, smoothLocal.Y, -renderDepthZ))

		local curLook = camCF.LookVector
		local swayYawDeg = 0.0
		local swayPitchDeg = 0.0
		if prevCamLook and dt > 0.0005 then
			local delta = curLook - prevCamLook
			local rightVel = math.clamp(delta:Dot(camCF.RightVector) / dt, -5.0, 5.0)
			local upVel = math.clamp(delta:Dot(camCF.UpVector) / dt, -5.0, 5.0)
			swayYawDeg = -rightVel * 1.4
			swayPitchDeg = upVel * 1.0
		end
		prevCamLook = curLook

		local baseTiltYaw = if not layoutSpec.Interactive then layoutSpec.BaseTiltYaw elseif isAiming then 13.0 else layoutSpec.BaseTiltYaw
		local smoothTilt = tiltSpring:Step(Vector2.new(baseTiltYaw + swayYawDeg, 2.5 + swayPitchDeg), dt)

		local baseFacing = CFrame.lookAt(planeWorldPos, camCF.Position, camCF.UpVector)
		local tiltedCF = baseFacing * CFrame.Angles(math.rad(smoothTilt.Y), math.rad(-smoothTilt.X), 0)

		waistHolo:SetInteractive(layoutSpec.Interactive and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter)
		waistHolo:SetVisible(true)
		waistHolo:SetTransform(tiltedCF, Vector2.new(planeW, planeH))

		if -hipInCam.Z > 0.5 then
			waistHolo:UpdateTether(hipAnchor, Vector3.new(planeW * 0.5, planeH * 0.24, 0), liveAccent)
		else
			waistHolo:UpdateTether(nil, nil, nil)
		end
	end)

	local self: ShdWaistHudClient = {
		PushToast = function(_self: ShdWaistHudClient, category: string, message: string)
			pushFuiToast(category, message)
		end,
		RevealTelemetry = function(_self: ShdWaistHudClient)
			revealTopTelemetry()
		end,
		Destroy = function(_self: ShdWaistHudClient)
			if destroyed then
				return
			end
			destroyed = true
			pcall(function()
				RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
			end)
			restoreCarriedNpcNameplates()
			for _, c in charConnections do
				c:Disconnect()
			end
			table.clear(charConnections)
			for _, c in connections do
				c:Disconnect()
			end
			table.clear(connections)
			if fadeTween then
				fadeTween:Cancel()
			end
			if combatTagFadeTween then
				combatTagFadeTween:Cancel()
			end
			waistHolo:Destroy()
			gui:Destroy()
		end,
	}

	return self
end

return ShdWaistHudClient