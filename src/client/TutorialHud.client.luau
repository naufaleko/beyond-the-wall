--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local MissionConfig = require(SurvivalShared:WaitForChild("MissionConfig"))
local OnboardingConfig = require(SurvivalShared:WaitForChild("OnboardingConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local TutorialConfig = require(SurvivalShared:WaitForChild("TutorialConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local UiFolder = script.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))
local OnboardingUi = UiFolder:WaitForChild("onboarding")
local InputLabels = require(OnboardingUi:WaitForChild("InputLabels"))
local PathTracker = require(OnboardingUi:WaitForChild("PathTracker"))

type OnboardingLesson = OnboardingConfig.OnboardingLesson
type OnboardingStep = OnboardingConfig.OnboardingStep
type OnboardingSync = OnboardingConfig.OnboardingSync
type FirstTimeTip = OnboardingConfig.FirstTimeTip

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local isMobile = UiPlatform.IsMobileLayout()
local safeTopY = ShdUiTheme.GetSafeTopInsetY()

local ATTR = SurvivalTypes.Attributes
local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local ACCENT = C.SignalOrange
local SURFACE = C.Obsidian
local SURFACE_ALT = C.SurfaceAlt
local LESSONS = OnboardingConfig.Lessons

local DONE_HOLD_SEC = 1.0
local WRONG_KEY_HOLD_SEC = 2.6
local TIP_HOLD_SEC = 9.0
local ALLY_SCAN_INTERVAL_SEC = 1.0
local WALK_TARGET_STUDS = 8.0
local KEY_HOLD_ACTION_SEC = 0.6

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ShdOnboardingHudGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 32
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Frees the mouse cursor when Welcome or Completion modal is open over a weapon.
local modalCursorGate = Instance.new("TextButton")
modalCursorGate.Name = "OnboardingCursorGate"
modalCursorGate.Size = UDim2.fromOffset(1, 1)
modalCursorGate.Position = UDim2.fromOffset(-10, -10)
modalCursorGate.BackgroundTransparency = 1
modalCursorGate.Text = ""
modalCursorGate.Modal = true
modalCursorGate.Visible = false
modalCursorGate.Parent = screenGui

-- Shelter Tutorial button (on mobile sits below the top-left minimap, clear of all HUD controls).
local shelterBtn = Instance.new("TextButton")
shelterBtn.Name = "SafeShelterTutorialBtn"
shelterBtn.AnchorPoint = Vector2.new(0, 0)
shelterBtn.Position = UDim2.new(0, 16, 0, safeTopY + 14)
shelterBtn.Size = UDim2.fromOffset(128, 44)
shelterBtn.BackgroundColor3 = SURFACE
shelterBtn.BackgroundTransparency = 0.06
shelterBtn.BorderSizePixel = 0
shelterBtn.FontFace = F.Heavy
shelterBtn.TextSize = 15
shelterBtn.TextColor3 = ACCENT
shelterBtn.Text = "Tutorial"
shelterBtn.AutoButtonColor = true
shelterBtn.Visible = false
shelterBtn.ZIndex = 12
shelterBtn.Parent = screenGui
if isMobile then
	-- No boss bar inside the shelter, so the banner lane is free
	MobileHudLayout.PlaceBanner(shelterBtn, 0, 112)
end
ShdUiTheme.AddCorner(shelterBtn, 6)
ShdUiTheme.AddStroke(shelterBtn, ACCENT, 1.5, 0.2)

-- Welcome modal
local welcomeBackdrop = Instance.new("Frame")
welcomeBackdrop.Name = "OnboardingWelcomeBackdrop"
welcomeBackdrop.Size = UDim2.fromScale(1, 1)
welcomeBackdrop.BackgroundColor3 = Color3.fromRGB(7, 8, 10)
welcomeBackdrop.BackgroundTransparency = 0.42
welcomeBackdrop.BorderSizePixel = 0
welcomeBackdrop.Visible = false
welcomeBackdrop.ZIndex = 40
welcomeBackdrop.Parent = screenGui

local welcomeCard = Instance.new("Frame")
welcomeCard.Name = "OnboardingWelcomeCard"
welcomeCard.AnchorPoint = Vector2.new(0.5, 0.5)
welcomeCard.Position = UDim2.fromScale(0.5, 0.5)
welcomeCard.Size = UDim2.new(0, if isMobile then 340 else 480, 0, 0)
welcomeCard.AutomaticSize = Enum.AutomaticSize.Y
welcomeCard.BackgroundColor3 = SURFACE
welcomeCard.BackgroundTransparency = 0.02
welcomeCard.BorderSizePixel = 0
welcomeCard.ZIndex = 41
welcomeCard.Parent = welcomeBackdrop
ShdUiTheme.AddCorner(welcomeCard, 8)
ShdUiTheme.AddStroke(welcomeCard, ACCENT, 2.0, 0.12)

local wPad = Instance.new("UIPadding")
wPad.PaddingTop = UDim.new(0, 22)
wPad.PaddingBottom = UDim.new(0, 22)
wPad.PaddingLeft = UDim.new(0, 24)
wPad.PaddingRight = UDim.new(0, 24)
wPad.Parent = welcomeCard

local wLayout = Instance.new("UIListLayout")
wLayout.FillDirection = Enum.FillDirection.Vertical
wLayout.SortOrder = Enum.SortOrder.LayoutOrder
wLayout.Padding = UDim.new(0, 14)
wLayout.Parent = welcomeCard

local welcomeTitle = Instance.new("TextLabel")
welcomeTitle.LayoutOrder = 1
welcomeTitle.Size = UDim2.new(1, 0, 0, 0)
welcomeTitle.AutomaticSize = Enum.AutomaticSize.Y
welcomeTitle.BackgroundTransparency = 1
welcomeTitle.FontFace = F.Heavy
welcomeTitle.TextSize = if isMobile then 22 else 26
welcomeTitle.TextWrapped = true
welcomeTitle.TextXAlignment = Enum.TextXAlignment.Left
welcomeTitle.TextColor3 = C.TextPrimary
welcomeTitle.Text = "Train before you leave the wall"
welcomeTitle.ZIndex = 42
welcomeTitle.Parent = welcomeCard

local welcomeBody = Instance.new("TextLabel")
welcomeBody.LayoutOrder = 2
welcomeBody.Size = UDim2.new(1, 0, 0, 0)
welcomeBody.AutomaticSize = Enum.AutomaticSize.Y
welcomeBody.BackgroundTransparency = 1
welcomeBody.FontFace = F.Body
welcomeBody.TextSize = 16
welcomeBody.LineHeight = 1.35
welcomeBody.TextWrapped = true
welcomeBody.TextXAlignment = Enum.TextXAlignment.Left
welcomeBody.TextColor3 = C.TextSecondary
welcomeBody.Text = "Learn moving, healing, fighting, hunting, crafting, and the map by trying each one."
welcomeBody.ZIndex = 42
welcomeBody.Parent = welcomeCard

local welcomeBtnRow = Instance.new("Frame")
welcomeBtnRow.LayoutOrder = 3
welcomeBtnRow.Size = UDim2.new(1, 0, 0, 48)
welcomeBtnRow.BackgroundTransparency = 1
welcomeBtnRow.ZIndex = 42
welcomeBtnRow.Parent = welcomeCard

local welcomeSkipBtn = Instance.new("TextButton")
welcomeSkipBtn.Name = "WelcomeSkipBtn"
welcomeSkipBtn.Position = UDim2.fromOffset(0, 2)
welcomeSkipBtn.Size = UDim2.fromOffset(if isMobile then 132 else 150, 44)
welcomeSkipBtn.BackgroundColor3 = SURFACE_ALT
welcomeSkipBtn.BorderSizePixel = 0
welcomeSkipBtn.FontFace = F.Bold
welcomeSkipBtn.TextSize = 15
welcomeSkipBtn.TextColor3 = C.TextPrimary
welcomeSkipBtn.Text = "Skip tutorial"
welcomeSkipBtn.AutoButtonColor = true
welcomeSkipBtn.ZIndex = 43
welcomeSkipBtn.Parent = welcomeBtnRow
ShdUiTheme.AddCorner(welcomeSkipBtn, 6)
ShdUiTheme.AddStroke(welcomeSkipBtn, C.HairlineBright, 1, 0.35)

local welcomeStartBtn = Instance.new("TextButton")
welcomeStartBtn.Name = "WelcomeStartBtn"
welcomeStartBtn.AnchorPoint = Vector2.new(1, 0)
welcomeStartBtn.Position = UDim2.new(1, 0, 0, 2)
welcomeStartBtn.Size = UDim2.fromOffset(if isMobile then 148 else 186, 44)
welcomeStartBtn.BackgroundColor3 = ACCENT
welcomeStartBtn.BorderSizePixel = 0
welcomeStartBtn.FontFace = F.Heavy
welcomeStartBtn.TextSize = 15
welcomeStartBtn.TextColor3 = C.OrangeInk
welcomeStartBtn.Text = "Start training"
welcomeStartBtn.AutoButtonColor = true
welcomeStartBtn.ZIndex = 43
welcomeStartBtn.Parent = welcomeBtnRow
ShdUiTheme.AddCorner(welcomeStartBtn, 6)

-- Completion modal
local completeBackdrop = Instance.new("Frame")
completeBackdrop.Name = "OnboardingCompleteBackdrop"
completeBackdrop.Size = UDim2.fromScale(1, 1)
completeBackdrop.BackgroundColor3 = Color3.fromRGB(7, 8, 10)
completeBackdrop.BackgroundTransparency = 0.42
completeBackdrop.BorderSizePixel = 0
completeBackdrop.Visible = false
completeBackdrop.ZIndex = 40
completeBackdrop.Parent = screenGui

local completeCard = Instance.new("Frame")
completeCard.Name = "OnboardingCompleteCard"
completeCard.AnchorPoint = Vector2.new(0.5, 0.5)
completeCard.Position = UDim2.fromScale(0.5, 0.5)
completeCard.Size = UDim2.new(0, if isMobile then 340 else 450, 0, 0)
completeCard.AutomaticSize = Enum.AutomaticSize.Y
completeCard.BackgroundColor3 = SURFACE
completeCard.BackgroundTransparency = 0.02
completeCard.BorderSizePixel = 0
completeCard.ZIndex = 41
completeCard.Parent = completeBackdrop
ShdUiTheme.AddCorner(completeCard, 8)
ShdUiTheme.AddStroke(completeCard, ACCENT, 2.0, 0.12)

local cPad = Instance.new("UIPadding")
cPad.PaddingTop = UDim.new(0, 22)
cPad.PaddingBottom = UDim.new(0, 22)
cPad.PaddingLeft = UDim.new(0, 24)
cPad.PaddingRight = UDim.new(0, 24)
cPad.Parent = completeCard

local cLayout = Instance.new("UIListLayout")
cLayout.FillDirection = Enum.FillDirection.Vertical
cLayout.SortOrder = Enum.SortOrder.LayoutOrder
cLayout.Padding = UDim.new(0, 14)
cLayout.Parent = completeCard

local completeTitle = Instance.new("TextLabel")
completeTitle.LayoutOrder = 1
completeTitle.Size = UDim2.new(1, 0, 0, 0)
completeTitle.AutomaticSize = Enum.AutomaticSize.Y
completeTitle.BackgroundTransparency = 1
completeTitle.FontFace = F.Heavy
completeTitle.TextSize = if isMobile then 22 else 26
completeTitle.TextWrapped = true
completeTitle.TextXAlignment = Enum.TextXAlignment.Left
completeTitle.TextColor3 = C.TextPrimary
completeTitle.Text = "Training complete"
completeTitle.ZIndex = 42
completeTitle.Parent = completeCard

local completeBody = Instance.new("TextLabel")
completeBody.LayoutOrder = 2
completeBody.Size = UDim2.new(1, 0, 0, 0)
completeBody.AutomaticSize = Enum.AutomaticSize.Y
completeBody.BackgroundTransparency = 1
completeBody.FontFace = F.Body
completeBody.TextSize = 16
completeBody.LineHeight = 1.35
completeBody.TextWrapped = true
completeBody.TextXAlignment = Enum.TextXAlignment.Left
completeBody.TextColor3 = C.TextSecondary
completeBody.Text = "You finished every station. Open Tutorial from the shelter any time to practice again."
completeBody.ZIndex = 42
completeBody.Parent = completeCard

local completeBtnRow = Instance.new("Frame")
completeBtnRow.LayoutOrder = 3
completeBtnRow.Size = UDim2.new(1, 0, 0, 48)
completeBtnRow.BackgroundTransparency = 1
completeBtnRow.ZIndex = 42
completeBtnRow.Parent = completeCard

local completeAgainBtn = Instance.new("TextButton")
completeAgainBtn.Name = "CompleteTrainAgainBtn"
completeAgainBtn.Position = UDim2.fromOffset(0, 2)
completeAgainBtn.Size = UDim2.fromOffset(146, 44)
completeAgainBtn.BackgroundColor3 = SURFACE_ALT
completeAgainBtn.BorderSizePixel = 0
completeAgainBtn.FontFace = F.Bold
completeAgainBtn.TextSize = 15
completeAgainBtn.TextColor3 = C.TextPrimary
completeAgainBtn.Text = "Train again"
completeAgainBtn.AutoButtonColor = true
completeAgainBtn.ZIndex = 43
completeAgainBtn.Parent = completeBtnRow
ShdUiTheme.AddCorner(completeAgainBtn, 6)
ShdUiTheme.AddStroke(completeAgainBtn, C.HairlineBright, 1, 0.35)

local completeCloseBtn = Instance.new("TextButton")
completeCloseBtn.Name = "CompleteCloseBtn"
completeCloseBtn.AnchorPoint = Vector2.new(1, 0)
completeCloseBtn.Position = UDim2.new(1, 0, 0, 2)
completeCloseBtn.Size = UDim2.fromOffset(146, 44)
completeCloseBtn.BackgroundColor3 = ACCENT
completeCloseBtn.BorderSizePixel = 0
completeCloseBtn.FontFace = F.Heavy
completeCloseBtn.TextSize = 15
completeCloseBtn.TextColor3 = C.OrangeInk
completeCloseBtn.Text = "Close"
completeCloseBtn.AutoButtonColor = true
completeCloseBtn.ZIndex = 43
completeCloseBtn.Parent = completeBtnRow
ShdUiTheme.AddCorner(completeCloseBtn, 6)

-- Top center station bar (PC full 8-station bar + phone/narrow compact pill)
type StationButtonWidget = {
	Btn: TextButton,
	Stroke: UIStroke,
	TitleLbl: TextLabel,
	StatusLbl: TextLabel,
}

local stationBar = Instance.new("Frame")
stationBar.Name = "OnboardingStationBar"
stationBar.AnchorPoint = Vector2.new(0.5, 0)
stationBar.Position = UDim2.new(0.5, 0, 0, safeTopY + 10)
stationBar.Size = UDim2.fromOffset(0, 52)
stationBar.AutomaticSize = Enum.AutomaticSize.X
stationBar.BackgroundColor3 = SURFACE
stationBar.BackgroundTransparency = 0.08
stationBar.BorderSizePixel = 0
stationBar.Visible = false
stationBar.ZIndex = 20
stationBar.Parent = screenGui
ShdUiTheme.AddCorner(stationBar, 8)
ShdUiTheme.AddStroke(stationBar, C.HairlineBright, 1, 0.35)

local sbPad = Instance.new("UIPadding")
sbPad.PaddingLeft = UDim.new(0, 6)
sbPad.PaddingRight = UDim.new(0, 6)
sbPad.PaddingTop = UDim.new(0, 4)
sbPad.PaddingBottom = UDim.new(0, 4)
sbPad.Parent = stationBar

local sbList = Instance.new("UIListLayout")
sbList.FillDirection = Enum.FillDirection.Horizontal
sbList.VerticalAlignment = Enum.VerticalAlignment.Center
sbList.SortOrder = Enum.SortOrder.LayoutOrder
sbList.Padding = UDim.new(0, 4)
sbList.Parent = stationBar

local stationButtons: { StationButtonWidget } = {}
for idx, lesson in LESSONS do
	local btn = Instance.new("TextButton")
	btn.Name = "StationBtn_" .. lesson.Id
	btn.LayoutOrder = idx
	btn.Size = UDim2.fromOffset(0, 44)
	btn.AutomaticSize = Enum.AutomaticSize.X
	btn.BackgroundColor3 = SURFACE_ALT
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.ZIndex = 21
	btn.Parent = stationBar
	ShdUiTheme.AddCorner(btn, 6)
	local stroke = ShdUiTheme.AddStroke(btn, C.Hairline, 1, 0.45)

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = btn

	local inner = Instance.new("UIListLayout")
	inner.FillDirection = Enum.FillDirection.Vertical
	inner.HorizontalAlignment = Enum.HorizontalAlignment.Center
	inner.VerticalAlignment = Enum.VerticalAlignment.Center
	inner.SortOrder = Enum.SortOrder.LayoutOrder
	inner.Parent = btn

	local tLbl = Instance.new("TextLabel")
	tLbl.LayoutOrder = 1
	tLbl.Size = UDim2.fromOffset(0, 20)
	tLbl.AutomaticSize = Enum.AutomaticSize.X
	tLbl.BackgroundTransparency = 1
	tLbl.FontFace = F.Bold
	tLbl.TextSize = 14
	tLbl.TextColor3 = C.TextSecondary
	tLbl.Text = lesson.Title
	tLbl.ZIndex = 22
	tLbl.Parent = btn

	local sLbl = Instance.new("TextLabel")
	sLbl.LayoutOrder = 2
	sLbl.Size = UDim2.fromOffset(0, 16)
	sLbl.AutomaticSize = Enum.AutomaticSize.X
	sLbl.BackgroundTransparency = 1
	sLbl.FontFace = F.Mono
	sLbl.TextSize = 14
	sLbl.TextColor3 = C.TextSecondary
	sLbl.Text = ""
	sLbl.Visible = false
	sLbl.ZIndex = 22
	sLbl.Parent = btn

	stationButtons[idx] = {
		Btn = btn,
		Stroke = stroke,
		TitleLbl = tLbl,
		StatusLbl = sLbl,
	}
end

-- Compact phone / narrow-screen station chip
local compactStationPill = Instance.new("Frame")
compactStationPill.Name = "OnboardingStationCompact"
compactStationPill.AnchorPoint = Vector2.new(0.5, 0)
compactStationPill.Position = UDim2.new(0.5, 0, 0, safeTopY + 4)
compactStationPill.Size = UDim2.fromOffset(0, 28)
compactStationPill.AutomaticSize = Enum.AutomaticSize.X
compactStationPill.BackgroundColor3 = SURFACE
compactStationPill.BackgroundTransparency = 0.08
compactStationPill.BorderSizePixel = 0
compactStationPill.Visible = false
compactStationPill.ZIndex = 20
compactStationPill.Parent = screenGui
ShdUiTheme.AddCorner(compactStationPill, 6)
ShdUiTheme.AddStroke(compactStationPill, ACCENT, 1.4, 0.25)

local csPad = Instance.new("UIPadding")
csPad.PaddingLeft = UDim.new(0, 12)
csPad.PaddingRight = UDim.new(0, 12)
csPad.Parent = compactStationPill

local compactStationLbl = Instance.new("TextLabel")
compactStationLbl.Size = UDim2.fromOffset(0, 28)
compactStationLbl.AutomaticSize = Enum.AutomaticSize.X
compactStationLbl.BackgroundTransparency = 1
compactStationLbl.FontFace = F.Heavy
compactStationLbl.TextSize = 14
compactStationLbl.TextColor3 = C.TextPrimary
compactStationLbl.Text = "1 of 8  Move"
compactStationLbl.ZIndex = 21
compactStationLbl.Parent = compactStationPill

-- Instruction card: beside the minimap on a phone, above the weapon strip on PC
local stepCard = Instance.new("Frame")
stepCard.Name = "OnboardingStepCard"
stepCard.AnchorPoint = Vector2.new(0.5, if isMobile then 0 else 1)
stepCard.Position = UDim2.new(0.5, 0, 1, -82)
stepCard.Size = UDim2.new(0, 720, 0, 0)
stepCard.AutomaticSize = Enum.AutomaticSize.Y
stepCard.BackgroundColor3 = SURFACE
stepCard.BackgroundTransparency = 0.06
stepCard.BorderSizePixel = 0
stepCard.Visible = false
stepCard.ZIndex = 20
stepCard.Parent = screenGui
if isMobile then
	MobileHudLayout.PlaceWideBanner(stepCard, 440)
end
ShdUiTheme.AddCorner(stepCard, 8)
ShdUiTheme.AddStroke(stepCard, ACCENT, 1.6, 0.16)

local scPad = Instance.new("UIPadding")
scPad.PaddingTop = UDim.new(0, 6)
scPad.PaddingBottom = UDim.new(0, 6)
scPad.PaddingLeft = UDim.new(0, 10)
scPad.PaddingRight = UDim.new(0, 10)
scPad.Parent = stepCard

local scLayout = Instance.new("UIListLayout")
scLayout.FillDirection = Enum.FillDirection.Vertical
scLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
scLayout.SortOrder = Enum.SortOrder.LayoutOrder
scLayout.Padding = UDim.new(0, 4)
scLayout.Parent = stepCard

local cardTopRow = Instance.new("Frame")
cardTopRow.LayoutOrder = 1
cardTopRow.Size = UDim2.new(1, 0, 0, 0)
cardTopRow.AutomaticSize = Enum.AutomaticSize.Y
cardTopRow.BackgroundTransparency = 1
cardTopRow.ZIndex = 21
cardTopRow.Parent = stepCard

local cardTopMin = Instance.new("UISizeConstraint")
cardTopMin.MinSize = Vector2.new(0, 44)
cardTopMin.Parent = cardTopRow

local titleLeftRow = Instance.new("Frame")
titleLeftRow.Size = UDim2.new(1, if isMobile then -72 else -392, 0, 0)
titleLeftRow.AutomaticSize = Enum.AutomaticSize.Y
titleLeftRow.BackgroundTransparency = 1
titleLeftRow.ZIndex = 22
titleLeftRow.Parent = cardTopRow

local tlList = Instance.new("UIListLayout")
tlList.FillDirection = if isMobile then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
tlList.VerticalAlignment = if isMobile then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Center
tlList.SortOrder = Enum.SortOrder.LayoutOrder
tlList.Padding = UDim.new(0, if isMobile then 3 else 8)
tlList.Parent = titleLeftRow

-- On mobile, show the station header inside the card so no extra pill overlaps BAG or the top bar.
local mobileStationLbl = Instance.new("TextLabel")
mobileStationLbl.Name = "MobileStationHeader"
mobileStationLbl.LayoutOrder = 1
mobileStationLbl.Size = UDim2.new(1, 0, 0, 0)
mobileStationLbl.AutomaticSize = Enum.AutomaticSize.Y
mobileStationLbl.BackgroundTransparency = 1
mobileStationLbl.FontFace = F.Bold
mobileStationLbl.TextSize = 14
mobileStationLbl.TextWrapped = true
mobileStationLbl.TextXAlignment = Enum.TextXAlignment.Left
mobileStationLbl.TextColor3 = ACCENT
mobileStationLbl.Text = ""
mobileStationLbl.Visible = isMobile
mobileStationLbl.ZIndex = 22
mobileStationLbl.Parent = titleLeftRow

local keyBox = Instance.new("Frame")
keyBox.Name = "StepKeyBox"
keyBox.LayoutOrder = 2
keyBox.Size = UDim2.fromOffset(0, if isMobile then 28 else 32)
keyBox.AutomaticSize = Enum.AutomaticSize.X
keyBox.BackgroundColor3 = Color3.fromRGB(28, 19, 12)
keyBox.BorderSizePixel = 0
keyBox.ZIndex = 22
keyBox.Parent = titleLeftRow
ShdUiTheme.AddCorner(keyBox, 5)
ShdUiTheme.AddStroke(keyBox, ACCENT, 1.8, 0.05)

local kbPad = Instance.new("UIPadding")
kbPad.PaddingTop = UDim.new(0, 4)
kbPad.PaddingBottom = UDim.new(0, 4)
kbPad.PaddingLeft = UDim.new(0, 10)
kbPad.PaddingRight = UDim.new(0, 10)
kbPad.Parent = keyBox

local keyBoxLbl = Instance.new("TextLabel")
keyBoxLbl.Size = UDim2.new(0, 0, 1, 0)
keyBoxLbl.AutomaticSize = Enum.AutomaticSize.X
keyBoxLbl.BackgroundTransparency = 1
keyBoxLbl.FontFace = F.Heavy
keyBoxLbl.TextSize = 14
keyBoxLbl.TextWrapped = false
keyBoxLbl.TextXAlignment = Enum.TextXAlignment.Left
keyBoxLbl.TextYAlignment = Enum.TextYAlignment.Center
keyBoxLbl.TextColor3 = ACCENT
keyBoxLbl.Text = "W A S D"
keyBoxLbl.ZIndex = 23
keyBoxLbl.Parent = keyBox

-- Mobile gives the step title full card width below the key chip so long titles never clip.
local stepTitleLbl = Instance.new("TextLabel")
stepTitleLbl.LayoutOrder = if isMobile then 2 else 3
stepTitleLbl.Size = if isMobile then UDim2.new(1, 0, 0, 0) else UDim2.fromOffset(0, 34)
stepTitleLbl.AutomaticSize = if isMobile then Enum.AutomaticSize.Y else Enum.AutomaticSize.X
stepTitleLbl.BackgroundTransparency = 1
stepTitleLbl.FontFace = F.Heavy
stepTitleLbl.TextSize = if isMobile then 16 else 20
stepTitleLbl.TextWrapped = isMobile
stepTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
stepTitleLbl.TextColor3 = C.TextPrimary
stepTitleLbl.Text = ""
stepTitleLbl.ZIndex = 22
stepTitleLbl.Parent = if isMobile then stepCard else titleLeftRow

-- Mobile uses a single 44px "More" button pinned top-right so it stays reachable even when titles wrap.
local mobileMoreBtn = Instance.new("TextButton")
mobileMoreBtn.Name = "MobileMoreBtn"
mobileMoreBtn.AnchorPoint = Vector2.new(1, 0)
mobileMoreBtn.Position = UDim2.new(1, 0, 0, 0)
mobileMoreBtn.Size = UDim2.fromOffset(66, 44)
mobileMoreBtn.BackgroundColor3 = SURFACE_ALT
mobileMoreBtn.BorderSizePixel = 0
mobileMoreBtn.FontFace = F.Bold
mobileMoreBtn.TextSize = 14
mobileMoreBtn.TextColor3 = C.TextPrimary
mobileMoreBtn.Text = "More"
mobileMoreBtn.AutoButtonColor = true
mobileMoreBtn.Visible = isMobile
mobileMoreBtn.ZIndex = 23
mobileMoreBtn.Parent = cardTopRow
ShdUiTheme.AddCorner(mobileMoreBtn, 6)
ShdUiTheme.AddStroke(mobileMoreBtn, C.HairlineBright, 1, 0.35)

local cornerBtns = Instance.new("Frame")
cornerBtns.Name = "StepActionBtns"
cornerBtns.LayoutOrder = 5
cornerBtns.AnchorPoint = Vector2.new(1, 0)
cornerBtns.Position = if isMobile then UDim2.new(1, 0, 1, 6) else UDim2.new(1, 0, 0, 0)
cornerBtns.Size = UDim2.fromOffset(0, 44)
cornerBtns.AutomaticSize = Enum.AutomaticSize.X
cornerBtns.BackgroundColor3 = SURFACE
cornerBtns.BackgroundTransparency = if isMobile then 0.04 else 1
cornerBtns.BorderSizePixel = 0
cornerBtns.Visible = not isMobile
cornerBtns.ZIndex = 26
cornerBtns.Parent = if isMobile then stepCard else cardTopRow
if isMobile then
	ShdUiTheme.AddCorner(cornerBtns, 6)
	ShdUiTheme.AddStroke(cornerBtns, ACCENT, 1.4, 0.2)
	local cbp = Instance.new("UIPadding")
	cbp.PaddingLeft = UDim.new(0, 6)
	cbp.PaddingRight = UDim.new(0, 6)
	cbp.PaddingTop = UDim.new(0, 4)
	cbp.PaddingBottom = UDim.new(0, 4)
	cbp.Parent = cornerBtns
	cornerBtns.AutomaticSize = Enum.AutomaticSize.XY
end

local cbList = Instance.new("UIListLayout")
cbList.FillDirection = Enum.FillDirection.Horizontal
cbList.VerticalAlignment = Enum.VerticalAlignment.Center
cbList.SortOrder = Enum.SortOrder.LayoutOrder
cbList.Padding = UDim.new(0, 6)
cbList.Parent = cornerBtns

local skipStationBtn = Instance.new("TextButton")
skipStationBtn.Name = "SkipStationBtn"
skipStationBtn.LayoutOrder = 1
skipStationBtn.Size = UDim2.fromOffset(0, 44)
skipStationBtn.AutomaticSize = Enum.AutomaticSize.X
skipStationBtn.BackgroundColor3 = SURFACE_ALT
skipStationBtn.BorderSizePixel = 0
skipStationBtn.FontFace = F.Bold
skipStationBtn.TextSize = 14
skipStationBtn.TextColor3 = C.TextPrimary
skipStationBtn.Text = "Skip this station"
skipStationBtn.AutoButtonColor = true
skipStationBtn.ZIndex = 27
skipStationBtn.Parent = cornerBtns
ShdUiTheme.AddCorner(skipStationBtn, 6)
ShdUiTheme.AddStroke(skipStationBtn, C.HairlineBright, 1, 0.35)
local skipPad = Instance.new("UIPadding")
skipPad.PaddingLeft = UDim.new(0, 10)
skipPad.PaddingRight = UDim.new(0, 10)
skipPad.Parent = skipStationBtn

local exitTutorialBtn = Instance.new("TextButton")
exitTutorialBtn.Name = "ExitTutorialBtn"
exitTutorialBtn.LayoutOrder = 2
exitTutorialBtn.Size = UDim2.fromOffset(0, 44)
exitTutorialBtn.AutomaticSize = Enum.AutomaticSize.X
exitTutorialBtn.BackgroundColor3 = SURFACE_ALT
exitTutorialBtn.BorderSizePixel = 0
exitTutorialBtn.FontFace = F.Bold
exitTutorialBtn.TextSize = 14
exitTutorialBtn.TextColor3 = C.TextSecondary
exitTutorialBtn.Text = "Exit tutorial"
exitTutorialBtn.AutoButtonColor = true
exitTutorialBtn.ZIndex = 27
exitTutorialBtn.Parent = cornerBtns
ShdUiTheme.AddCorner(exitTutorialBtn, 6)
ShdUiTheme.AddStroke(exitTutorialBtn, C.Hairline, 1, 0.4)
local exitPad = Instance.new("UIPadding")
exitPad.PaddingLeft = UDim.new(0, 10)
exitPad.PaddingRight = UDim.new(0, 10)
exitPad.Parent = exitTutorialBtn

local whyLbl = Instance.new("TextLabel")
whyLbl.LayoutOrder = 3
whyLbl.Size = UDim2.new(1, 0, 0, 0)
whyLbl.AutomaticSize = Enum.AutomaticSize.Y
whyLbl.BackgroundTransparency = 1
whyLbl.FontFace = F.Body
whyLbl.TextSize = if isMobile then 14 else 15
whyLbl.LineHeight = 1.2
whyLbl.TextWrapped = true
whyLbl.TextXAlignment = Enum.TextXAlignment.Left
whyLbl.TextColor3 = C.TextSecondary
whyLbl.Text = ""
whyLbl.ZIndex = 22
whyLbl.Parent = stepCard

local feedbackLbl = Instance.new("TextLabel")
feedbackLbl.LayoutOrder = 4
feedbackLbl.Size = UDim2.new(1, 0, 0, 0)
feedbackLbl.AutomaticSize = Enum.AutomaticSize.Y
feedbackLbl.BackgroundTransparency = 1
feedbackLbl.FontFace = F.Bold
feedbackLbl.TextSize = 14
feedbackLbl.TextWrapped = true
feedbackLbl.TextXAlignment = Enum.TextXAlignment.Left
feedbackLbl.TextColor3 = C.TextPrimary
feedbackLbl.Text = ""
feedbackLbl.Visible = false
feedbackLbl.ZIndex = 22
feedbackLbl.Parent = stepCard

-- First-time tip card (one at a time, hidden during menus)
local tipCard = Instance.new("Frame")
tipCard.Name = "OnboardingTipCard"
tipCard.AnchorPoint = Vector2.new(0.5, 0)
tipCard.Position = UDim2.new(0.5, 0, 0, safeTopY + 72)
tipCard.Size = UDim2.new(0, 410, 0, 0)
tipCard.AutomaticSize = Enum.AutomaticSize.Y
tipCard.BackgroundColor3 = SURFACE
tipCard.BackgroundTransparency = 0.04
tipCard.BorderSizePixel = 0
tipCard.Visible = false
tipCard.ZIndex = 25
tipCard.Parent = screenGui
if isMobile then
	MobileHudLayout.PlaceBanner(tipCard, 0, 332)
end
ShdUiTheme.AddCorner(tipCard, 8)
ShdUiTheme.AddStroke(tipCard, ACCENT, 1.5, 0.18)

local tPad = Instance.new("UIPadding")
tPad.PaddingTop = UDim.new(0, 12)
tPad.PaddingBottom = UDim.new(0, 12)
tPad.PaddingLeft = UDim.new(0, 14)
tPad.PaddingRight = UDim.new(0, 14)
tPad.Parent = tipCard

local tLayout = Instance.new("UIListLayout")
tLayout.FillDirection = Enum.FillDirection.Vertical
tLayout.SortOrder = Enum.SortOrder.LayoutOrder
tLayout.Padding = UDim.new(0, 6)
tLayout.Parent = tipCard

local tipTitleLbl = Instance.new("TextLabel")
tipTitleLbl.LayoutOrder = 1
tipTitleLbl.Size = UDim2.new(1, 0, 0, 0)
tipTitleLbl.AutomaticSize = Enum.AutomaticSize.Y
tipTitleLbl.BackgroundTransparency = 1
tipTitleLbl.FontFace = F.Heavy
tipTitleLbl.TextSize = 16
tipTitleLbl.TextWrapped = true
tipTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
tipTitleLbl.TextColor3 = ACCENT
tipTitleLbl.Text = ""
tipTitleLbl.ZIndex = 26
tipTitleLbl.Parent = tipCard

local tipBodyLbl = Instance.new("TextLabel")
tipBodyLbl.LayoutOrder = 2
tipBodyLbl.Size = UDim2.new(1, 0, 0, 0)
tipBodyLbl.AutomaticSize = Enum.AutomaticSize.Y
tipBodyLbl.BackgroundTransparency = 1
tipBodyLbl.FontFace = F.Body
tipBodyLbl.TextSize = 14
tipBodyLbl.LineHeight = 1.3
tipBodyLbl.TextWrapped = true
tipBodyLbl.TextXAlignment = Enum.TextXAlignment.Left
tipBodyLbl.TextColor3 = C.TextPrimary
tipBodyLbl.Text = ""
tipBodyLbl.ZIndex = 26
tipBodyLbl.Parent = tipCard

local tipFooter = Instance.new("Frame")
tipFooter.LayoutOrder = 3
tipFooter.Size = UDim2.new(1, 0, 0, 44)
tipFooter.BackgroundTransparency = 1
tipFooter.ZIndex = 26
tipFooter.Parent = tipCard

local tipKeyLbl = Instance.new("TextLabel")
tipKeyLbl.Size = UDim2.new(1, -104, 1, 0)
tipKeyLbl.BackgroundTransparency = 1
tipKeyLbl.FontFace = F.Mono
tipKeyLbl.TextSize = 14
tipKeyLbl.TextWrapped = true
tipKeyLbl.TextXAlignment = Enum.TextXAlignment.Left
tipKeyLbl.TextColor3 = C.TextSecondary
tipKeyLbl.Text = ""
tipKeyLbl.ZIndex = 27
tipKeyLbl.Parent = tipFooter

local tipGotItBtn = Instance.new("TextButton")
tipGotItBtn.Name = "TipGotItBtn"
tipGotItBtn.AnchorPoint = Vector2.new(1, 0.5)
tipGotItBtn.Position = UDim2.new(1, 0, 0.5, 0)
tipGotItBtn.Size = UDim2.fromOffset(92, 44)
tipGotItBtn.BackgroundColor3 = ACCENT
tipGotItBtn.BorderSizePixel = 0
tipGotItBtn.FontFace = F.Heavy
tipGotItBtn.TextSize = 14
tipGotItBtn.TextColor3 = C.OrangeInk
tipGotItBtn.Text = "Got it"
tipGotItBtn.AutoButtonColor = true
tipGotItBtn.ZIndex = 27
tipGotItBtn.Parent = tipFooter
ShdUiTheme.AddCorner(tipGotItBtn, 6)

-- Runtime state
local pathTracker = PathTracker.new(screenGui)
local actionRemote: RemoteEvent? = nil
local syncState: OnboardingSync? = nil
local hasPostLoadSync = false
local seenSet: { [string]: boolean } = {}
local finishedLessonSet: { [number]: boolean } = {}
local completionVisible = false
local userClickedExit = false
local mobileMoreOpen = false
local activeMissionTitle = ""
local holdSkipStartAt: number? = nil
local holdExitStartAt: number? = nil

local displayedLessonIdx = 0
local displayedStepIdx = 0
local doneHoldUntil = 0.0
local doneTitleText = ""
local wrongKeyText = ""
local wrongKeyUntil = 0.0
local lastPrereqKey = ""

local sentSignalForStepKey = ""
local stepConns: { RBXScriptConnection } = {}
local walkOriginPos: Vector3? = nil
local walkAccumStuds = 0.0
local stepBoolNeedsReset: { [string]: boolean } = {}
local stepInitialScanAt: unknown = nil
local stepMinSalvageCount = 0
local stepLastGunTool: Tool? = nil
local stepLastGunAmmo = -1
local stepInitialWaypointPos: Vector3? = nil
local stepHadWaypointAtStart = false

local activeTipKey: string? = nil
local activeTipExpiresAt = 0.0
local prevWantedLevel = 0
local lastAllyCheckAt = 0.0

local function isInSafeShelter(): boolean
	local char = localPlayer.Character
	local z = if char then char:GetAttribute(ATTR.CurrentZone) else nil
	local def = ZoneConfig.GetZone(if typeof(z) == "string" then z else "SafeShelter")
	return def.AllowsPerkSwap
end

local function isAnyMenuOpen(): boolean
	if localPlayer:GetAttribute("ShdWorkbenchOpen") == true then
		return true
	end
	if localPlayer:GetAttribute("ShdTerminalOpen") == true then
		return true
	end
	if localPlayer:GetAttribute("ShdMapOpen") == true then
		return true
	end
	if localPlayer:GetAttribute("ShdStoreOpen") == true then
		return true
	end
	local outlawGui = playerGui:FindFirstChild("OutlawBoardGui")
	if outlawGui and outlawGui:IsA("ScreenGui") and outlawGui.Enabled then
		return true
	end
	return false
end

local function getActiveLessonAndStep(): (OnboardingLesson?, OnboardingStep?)
	local st = syncState
	if not st or not st.Active then
		return nil, nil
	end
	local lesson = LESSONS[st.LessonIndex]
	if not lesson then
		return nil, nil
	end
	return lesson, lesson.Steps[st.StepIndex]
end

local function clearStepConns()
	for _, c in stepConns do
		c:Disconnect()
	end
	table.clear(stepConns)
end

local function fireClientSignal(signalId: string, stepId: string)
	local st = syncState
	if not st or not st.Active or not actionRemote then
		return
	end
	local key = string.format("%d:%d:%s", st.LessonIndex, st.StepIndex, stepId)
	if sentSignalForStepKey == key then
		return
	end
	sentSignalForStepKey = key
	actionRemote:FireServer("Signal", signalId, stepId)
end

local function readBoolAttr(inst: Instance?, attrName: string): boolean
	return inst ~= nil and inst:GetAttribute(attrName) == true
end

local function getEquippedTool(char: Model?): Tool?
	if not char then
		return nil
	end
	return char:FindFirstChildOfClass("Tool")
end

-- Snapshot starting states so already-active toggles can still be completed by turning off and on.
local function resetStepWatchers(lesson: OnboardingLesson?, step: OnboardingStep?)
	clearStepConns()
	table.clear(stepBoolNeedsReset)
	walkOriginPos = nil
	walkAccumStuds = 0.0
	stepLastGunTool = nil
	stepLastGunAmmo = -1
	stepHadWaypointAtStart = false
	stepInitialWaypointPos = nil

	if not lesson or not step then
		return
	end

	local char = localPlayer.Character
	local sig = step.Signal

	if sig == "Walk" then
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			walkOriginPos = hrp.Position
		end
	elseif sig == "Sprint" then
		stepBoolNeedsReset[sig] = readBoolAttr(char, ATTR.IsSprinting)
	elseif sig == "Crouch" then
		stepBoolNeedsReset[sig] = readBoolAttr(char, ATTR.IsWalkToggled)
	elseif sig == "Prone" then
		stepBoolNeedsReset[sig] = readBoolAttr(char, "SurvivalProneToggled")
	elseif sig == "Flashlight" then
		stepBoolNeedsReset[sig] = readBoolAttr(localPlayer, DayNightConfig.Attributes.FlashlightOn)
	elseif sig == "DrawMelee" then
		local tool = getEquippedTool(char)
		stepBoolNeedsReset[sig] = tool ~= nil and MeleeConfig.IsDuelBlade(tool)
	elseif sig == "DrawGun" then
		local tool = getEquippedTool(char)
		stepBoolNeedsReset[sig] = tool ~= nil and WeaponConfig.IsBallisticGun(tool)
	elseif sig == "Aim" then
		stepBoolNeedsReset[sig] = readBoolAttr(localPlayer, "ShdIsAiming")
	elseif sig == "Reload" then
		local tool = getEquippedTool(char)
		stepBoolNeedsReset[sig] = tool ~= nil and readBoolAttr(tool, ATTR.IsReloading)
	elseif sig == "Scan" then
		stepInitialScanAt = localPlayer:GetAttribute("ShdLastFocusScanAt")
	elseif sig == "Loot" then
		local raw = localPlayer:GetAttribute(ATTR.UnsecuredSalvageCount)
		stepMinSalvageCount = if typeof(raw) == "number" then raw else 0
	elseif sig == "Waypoint" then
		local wp = Workspace:FindFirstChild("ShdClientWaypointBeacon")
		if wp and wp:IsA("BasePart") then
			stepHadWaypointAtStart = true
			stepInitialWaypointPos = wp.Position
		end
	end
end

local function checkToggleSignal(sig: string, stepId: string, isNowTrue: boolean)
	if stepBoolNeedsReset[sig] then
		if not isNowTrue then
			stepBoolNeedsReset[sig] = false
		end
		return
	end
	if isNowTrue then
		fireClientSignal(sig, stepId)
	end
end

local function pollActiveStepSignal(char: Model?)
	local lesson, step = getActiveLessonAndStep()
	if not lesson or not step then
		return
	end
	local sig = step.Signal
	if not OnboardingConfig.ClientSignals[sig] then
		return
	end

	if sig == "Walk" then
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			if walkOriginPos == nil then
				walkOriginPos = hrp.Position
			else
				local delta = Vector3.new(hrp.Position.X - walkOriginPos.X, 0, hrp.Position.Z - walkOriginPos.Z).Magnitude
				walkOriginPos = hrp.Position
				if delta > 0.05 and delta < 20.0 then
					walkAccumStuds += delta
				end
				if walkAccumStuds >= WALK_TARGET_STUDS then
					fireClientSignal("Walk", step.Id)
				end
			end
		end
	elseif sig == "Sprint" then
		checkToggleSignal(sig, step.Id, readBoolAttr(char, ATTR.IsSprinting))
	elseif sig == "Crouch" then
		checkToggleSignal(sig, step.Id, readBoolAttr(char, ATTR.IsWalkToggled))
	elseif sig == "Prone" then
		checkToggleSignal(sig, step.Id, readBoolAttr(char, "SurvivalProneToggled"))
	elseif sig == "Flashlight" then
		checkToggleSignal(sig, step.Id, readBoolAttr(localPlayer, DayNightConfig.Attributes.FlashlightOn))
	elseif sig == "DrawMelee" then
		local tool = getEquippedTool(char)
		checkToggleSignal(sig, step.Id, tool ~= nil and MeleeConfig.IsDuelBlade(tool))
	elseif sig == "DrawGun" then
		local tool = getEquippedTool(char)
		checkToggleSignal(sig, step.Id, tool ~= nil and WeaponConfig.IsBallisticGun(tool))
	elseif sig == "Aim" then
		checkToggleSignal(sig, step.Id, readBoolAttr(localPlayer, "ShdIsAiming"))
	elseif sig == "Fire" then
		local tool = getEquippedTool(char)
		if tool and WeaponConfig.IsBallisticGun(tool) then
			local rawAmmo = tool:GetAttribute(ATTR.AmmoInMag)
			if typeof(rawAmmo) == "number" then
				if stepLastGunTool ~= tool then
					stepLastGunTool = tool
					stepLastGunAmmo = rawAmmo
				else
					if rawAmmo < stepLastGunAmmo then
						fireClientSignal("Fire", step.Id)
					end
					stepLastGunAmmo = rawAmmo
				end
			end
		else
			stepLastGunTool = nil
			stepLastGunAmmo = -1
		end
	elseif sig == "Reload" then
		local tool = getEquippedTool(char)
		checkToggleSignal(sig, step.Id, tool ~= nil and readBoolAttr(tool, ATTR.IsReloading))
	elseif sig == "Scan" then
		local cur = localPlayer:GetAttribute("ShdLastFocusScanAt")
		if cur ~= nil and cur ~= stepInitialScanAt then
			fireClientSignal("Scan", step.Id)
		end
	elseif sig == "Loot" then
		local raw = localPlayer:GetAttribute(ATTR.UnsecuredSalvageCount)
		local count = if typeof(raw) == "number" then raw else 0
		if count < stepMinSalvageCount then
			stepMinSalvageCount = count
		elseif count > stepMinSalvageCount then
			fireClientSignal("Loot", step.Id)
		end
	elseif sig == "InShelter" then
		if isInSafeShelter() then
			fireClientSignal("InShelter", step.Id)
		end
	elseif sig == "Waypoint" then
		local wp = Workspace:FindFirstChild("ShdClientWaypointBeacon")
		if wp and wp:IsA("BasePart") then
			if not stepHadWaypointAtStart then
				fireClientSignal("Waypoint", step.Id)
			elseif stepInitialWaypointPos and (wp.Position - stepInitialWaypointPos).Magnitude > 2.0 then
				fireClientSignal("Waypoint", step.Id)
			end
		else
			stepHadWaypointAtStart = false
			stepInitialWaypointPos = nil
		end
	end
end

-- First-time Tips management
-- On a phone the tip shares its spot with the tutorial step and the boss bar, and waits for both
local function isTipSpotTaken(): boolean
	if isAnyMenuOpen() then
		return true
	end
	return isMobile
		and ((syncState ~= nil and syncState.Active) or localPlayer:GetAttribute("ShdBossBarVisible") == true
			or localPlayer:GetAttribute("ShdSquadBannerVisible") == true)
end

local function dismissActiveTip()
	local key = activeTipKey
	activeTipKey = nil
	activeTipExpiresAt = 0.0
	tipCard.Visible = false
	if key then
		local seenId = "Tip:" .. key
		if not seenSet[seenId] then
			seenSet[seenId] = true
			if actionRemote then
				actionRemote:FireServer("MarkSeen", seenId)
			end
		end
	end
end

local function refreshTipLabels()
	if not activeTipKey then
		return
	end
	local tip = (OnboardingConfig.Tips :: { [string]: FirstTimeTip })[activeTipKey]
	if not tip then
		return
	end
	tipTitleLbl.Text = tip.Title
	tipBodyLbl.Text = tip.Text
	tipKeyLbl.Text = InputLabels.GetTipKey(tip)
end

local function tryShowTip(tipKey: string): boolean
	if activeTipKey ~= nil then
		return false
	end
	if isTipSpotTaken() then
		return false
	end
	local seenId = "Tip:" .. tipKey
	if seenSet[seenId] then
		return false
	end
	local tip = (OnboardingConfig.Tips :: { [string]: FirstTimeTip })[tipKey]
	if not tip then
		return false
	end
	activeTipKey = tipKey
	activeTipExpiresAt = os.clock() + TIP_HOLD_SEC
	refreshTipLabels()
	tipCard.Visible = true
	return true
end

local function isCharacterDowned(char: Model?): boolean
	if not char or not char.Parent then
		return false
	end
	local ds = char:GetAttribute(ATTR.DownedState)
	if typeof(ds) == "string" and ds ~= "" and ds ~= "None" then
		return true
	end
	return char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
end

local function checkTipTriggers(nowClock: number)
	if not hasPostLoadSync then
		return
	end
	if activeTipKey ~= nil then
		if isTipSpotTaken() then
			tipCard.Visible = false
			-- A hidden tip must not run out unread
			activeTipExpiresAt = math.max(activeTipExpiresAt, nowClock + 4)
		else
			tipCard.Visible = true
			if nowClock >= activeTipExpiresAt then
				dismissActiveTip()
			end
		end
		return
	end
	if isAnyMenuOpen() then
		return
	end

	local char = localPlayer.Character
	if isCharacterDowned(char) and tryShowTip("Downed") then
		return
	end

	local usedRaw = localPlayer:GetAttribute(BackpackConfig.BagUsedAttribute)
	local capRaw = localPlayer:GetAttribute(BackpackConfig.BagCapacityAttribute)
	local used = if typeof(usedRaw) == "number" then usedRaw else 0
	local cap = if typeof(capRaw) == "number" and capRaw > 0 then capRaw else BackpackConfig.BagSlots
	if used >= cap then
		if tryShowTip("BagFull") then
			return
		end
	elseif used >= BackpackConfig.LoudBagSlots then
		if tryShowTip("BagHeavy") then
			return
		end
	end

	local wantedRaw = localPlayer:GetAttribute(ATTR.WantedLevel)
	local wanted = if typeof(wantedRaw) == "number" then wantedRaw else 0
	if wanted > 0 and prevWantedLevel <= 0 then
		prevWantedLevel = wanted
		if tryShowTip("Outlaw") then
			return
		end
	else
		prevWantedLevel = wanted
	end

	if char then
		local ring = char:GetAttribute(ATTR.DangerRing)
		if ring == 2 and tryShowTip("RingTwo") then
			return
		end
		local tool = getEquippedTool(char)
		if tool and MeleeConfig.IsSpecialMeleeBlade(tool) and tryShowTip("WeaponSkill") then
			return
		end
	end

	if (nowClock - lastAllyCheckAt) >= ALLY_SCAN_INTERVAL_SEC then
		lastAllyCheckAt = nowClock
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			for _, other in Players:GetPlayers() do
				if other ~= localPlayer and other.Character and isCharacterDowned(other.Character) then
					local otherHrp = other.Character:FindFirstChild("HumanoidRootPart")
					if otherHrp and otherHrp:IsA("BasePart") and (otherHrp.Position - hrp.Position).Magnitude <= 30.0 then
						if tryShowTip("AllyDowned") then
							return
						end
					end
				end
			end
		end
	end
end

-- Visual rendering
local function applySafeTopLayout()
	safeTopY = ShdUiTheme.GetSafeTopInsetY()
	if not isMobile then
		shelterBtn.Position = UDim2.new(0, 16, 0, safeTopY + 14)
	end
	compactStationPill.Position = UDim2.new(0.5, 0, 0, safeTopY + 4)
	stationBar.Position = UDim2.new(0.44, 0, 0, safeTopY + 10)
	if not isMobile then
		stepCard.Position = UDim2.new(0.5, 0, 1, -82)
	end
end
applySafeTopLayout()
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applySafeTopLayout)

local function updateStationBarLayout(lessonIdx: number, showBar: boolean)
	if not showBar then
		stationBar.Visible = false
		compactStationPill.Visible = false
		return
	end

	local cam = Workspace.CurrentCamera
	local vpX = if cam then cam.ViewportSize.X else 1280
	local curLesson = LESSONS[lessonIdx]
	local compactText = string.format(
		"%d of %d  %s",
		lessonIdx,
		#LESSONS,
		if curLesson then curLesson.Title else ""
	)

	if isMobile then
		stationBar.Visible = false
		compactStationPill.Visible = false
		mobileStationLbl.Text = compactText
		return
	end

	-- Use the compact station pill on narrow desktop windows so it clears the minimap.
	if vpX < 1140 then
		stationBar.Visible = false
		compactStationPill.Visible = true
		compactStationLbl.Text = compactText
		return
	end

	compactStationPill.Visible = false
	stationBar.Visible = true
	-- Shift slightly left of center when needed to leave the top-right minimap and mission card clear.
	stationBar.Position = UDim2.new(0.44, 0, 0, safeTopY + 10)

	for idx, widget in stationButtons do
		local lesson = LESSONS[idx]
		local isDone = finishedLessonSet[idx] == true
		if idx == lessonIdx then
			widget.Btn.BackgroundColor3 = ACCENT
			widget.Stroke.Color = C.OrangeGlow
			widget.Stroke.Transparency = 0.0
			widget.TitleLbl.Text = lesson.Title
			widget.TitleLbl.TextColor3 = C.OrangeInk
			widget.StatusLbl.Text = if isDone then "Done" else ""
			widget.StatusLbl.TextColor3 = C.OrangeInk
			widget.StatusLbl.Visible = isDone
		elseif isDone then
			widget.Btn.BackgroundColor3 = Color3.fromRGB(16, 32, 26)
			widget.Stroke.Color = C.SafeEmerald
			widget.Stroke.Transparency = 0.25
			widget.TitleLbl.Text = lesson.Title
			widget.TitleLbl.TextColor3 = C.TextPrimary
			widget.StatusLbl.Text = "Done"
			widget.StatusLbl.TextColor3 = C.SafeEmerald
			widget.StatusLbl.Visible = true
		else
			widget.Btn.BackgroundColor3 = SURFACE_ALT
			widget.Stroke.Color = C.Hairline
			widget.Stroke.Transparency = 0.45
			widget.TitleLbl.Text = lesson.Title
			widget.TitleLbl.TextColor3 = C.TextSecondary
			widget.StatusLbl.Visible = false
		end
	end
end

local function updateCornerButtonLabels()
	if InputLabels.IsTouch() then
		skipStationBtn.Text = "Skip this station"
		exitTutorialBtn.Text = "Exit tutorial"
	else
		skipStationBtn.Text = "Skip this station (hold P)"
		exitTutorialBtn.Text = "Exit tutorial (hold O)"
	end
end
updateCornerButtonLabels()

local function findHotbarSlotForKind(wantMelee: boolean): number?
	local raw = localPlayer:GetAttribute("ShdHotbarWeaponIds")
	if typeof(raw) == "string" and raw ~= "" then
		local parts = string.split(raw, ",")
		for slotIdx, wid in parts do
			if wid ~= "" then
				local entry = BackpackConfig.GetWeaponEntry(wid)
				if entry and entry.IsMelee == wantMelee then
					return slotIdx
				end
			end
		end
		return nil
	end
	return nil
end

local function updateCompletionCopy()
	local skipped: { string } = {}
	for idx, lesson in LESSONS do
		if not finishedLessonSet[idx] then
			table.insert(skipped, lesson.Title)
		end
	end
	local missionLine = if activeMissionTitle ~= "" then ("\nNext mission: " .. activeMissionTitle .. ".") else ""
	if #skipped == 0 then
		completeTitle.Text = "Training complete"
		completeBody.Text = "You finished every station." .. missionLine .. "\nOpen Tutorial in the shelter any time to practice again."
	else
		completeTitle.Text = "Training ended"
		completeBody.Text = "Skipped: "
			.. table.concat(skipped, ", ")
			.. "."
			.. missionLine
			.. "\nOpen Tutorial in the shelter any time to practice them."
	end
end

-- Computes dynamic title, key chip, explanation, and prerequisite tag for loadout and duel steps.
local function resolveDynamicStepDisplay(step: OnboardingStep): (string, string, string, string)
	local keyText, whyText = InputLabels.GetStepPrompt(step)
	local titleText = step.Title
	local prereqKey = ""
	local touch = InputLabels.IsTouch()
	local char = localPlayer.Character
	local heldTool = getEquippedTool(char)
	local holdingMelee = heldTool ~= nil and MeleeConfig.IsDuelBlade(heldTool)

	if step.Id == "DrawMelee" then
		local slot = findHotbarSlotForKind(true)
		if slot then
			titleText = "Draw your melee weapon"
			keyText = if touch then ("Slot " .. tostring(slot)) else tostring(slot)
			prereqKey = "NeedMelee"
		else
			titleText = "Equip a melee weapon"
			keyText = if touch then "Bag > Weapons" else "B, then Weapons"
			whyText = "No melee weapon is on your hotbar. Open Bag, choose Weapons, and equip one."
			prereqKey = "NeedEquipMelee"
		end
	elseif step.Id == "DrawGun" then
		local slot = findHotbarSlotForKind(false)
		if slot then
			titleText = "Draw your gun"
			keyText = if touch then ("Slot " .. tostring(slot)) else tostring(slot)
			prereqKey = "NeedGun"
		else
			titleText = "Equip a gun"
			keyText = if touch then "Bag > Weapons" else "B, then Weapons"
			whyText = "No gun is on your hotbar. Open Bag, choose Weapons, and equip one."
			prereqKey = "NeedEquipGun"
		end
	elseif step.Id == "LockOn" and not holdingMelee then
		local slot = findHotbarSlotForKind(true)
		if slot then
			titleText = "Draw your melee weapon first"
			keyText = if touch then ("Slot " .. tostring(slot)) else tostring(slot)
			whyText = "Hold a melee weapon before you lock on to the dummy."
			prereqKey = "NeedMelee"
		else
			titleText = "Equip a melee weapon first"
			keyText = if touch then "Bag > Weapons" else "B, then Weapons"
			whyText = "Open Bag, choose Weapons, and equip a melee weapon first."
			prereqKey = "NeedEquipMelee"
		end
	elseif step.Id == "Guard" or step.Id == "Parry" then
		if not holdingMelee then
			local slot = findHotbarSlotForKind(true)
			if slot then
				titleText = "Draw your melee weapon first"
				keyText = if touch then ("Slot " .. tostring(slot)) else tostring(slot)
				whyText = "Hold a melee weapon before you lock on, guard, or parry."
				prereqKey = "NeedMelee"
			else
				titleText = "Equip a melee weapon first"
				keyText = if touch then "Bag > Weapons" else "B, then Weapons"
				whyText = "Open Bag, choose Weapons, and equip a melee weapon first."
				prereqKey = "NeedEquipMelee"
			end
		elseif char == nil or char:GetAttribute(ATTR.DuelLockedOn) ~= true then
			titleText = "Lock on first"
			keyText = if touch then "LOCK" else "Left Alt"
			whyText = "Lock on to the training dummy before you guard or parry."
			prereqKey = "NeedLockOn"
		end
	end

	return titleText, keyText, whyText, prereqKey
end

local function isInputAllowedForPrereq(input: InputObject, prereqKey: string): boolean
	if prereqKey == "NeedLockOn" then
		return input.KeyCode == Enum.KeyCode.LeftAlt
			or input.KeyCode == Enum.KeyCode.RightAlt
			or input.UserInputType == Enum.UserInputType.MouseButton3
	elseif prereqKey == "NeedMelee" or prereqKey == "NeedGun" then
		return input.KeyCode == Enum.KeyCode.One
			or input.KeyCode == Enum.KeyCode.Two
			or input.KeyCode == Enum.KeyCode.Three
			or input.KeyCode == Enum.KeyCode.Four
			or input.KeyCode == Enum.KeyCode.Five
	elseif prereqKey == "NeedEquipMelee" or prereqKey == "NeedEquipGun" then
		return input.KeyCode == Enum.KeyCode.B
			or input.KeyCode == Enum.KeyCode.Tab
			or input.KeyCode == Enum.KeyCode.One
			or input.KeyCode == Enum.KeyCode.Two
			or input.KeyCode == Enum.KeyCode.Three
			or input.KeyCode == Enum.KeyCode.Four
			or input.KeyCode == Enum.KeyCode.Five
	end
	return false
end

local function updateStepCardText(nowClock: number)
	local st = syncState
	if not st or not st.Active then
		return
	end

	local inDoneHold = nowClock < doneHoldUntil and doneTitleText ~= ""
	local lIdx = if inDoneHold and displayedLessonIdx > 0 then displayedLessonIdx else st.LessonIndex
	local sIdx = if inDoneHold and displayedStepIdx > 0 then displayedStepIdx else st.StepIndex
	local lesson = LESSONS[lIdx]
	local step = if lesson then lesson.Steps[sIdx] else nil
	if not lesson or not step then
		return
	end

	local titleText, keyText, whyText, prereqKey = resolveDynamicStepDisplay(step)
	if prereqKey ~= lastPrereqKey then
		lastPrereqKey = prereqKey
		wrongKeyText = ""
		wrongKeyUntil = 0.0
	end
	stepTitleLbl.Text = titleText
	keyBoxLbl.Text = keyText

	local cam = Workspace.CurrentCamera
	local vpX = if cam then cam.ViewportSize.X else (if isMobile then 733 else 1280)
	local leftColW = if isMobile
		then math.max(180, math.clamp(vpX - 356, 300, 384) - 20 - 72)
		else (math.clamp(vpX - 260, 680, 820) - 20 - 392)
	local maxKeyBoxW = math.min(leftColW, if isMobile then 292 else 360)

	-- Keep keyBox strictly one line when text fits; only wrap at explicit maxKeyBoxW to avoid phantom blank lines.
	local singleLineH = if isMobile then 28 else 32
	local singleW = math.ceil(#keyText * 8.2)
	local okSingle, singleBounds = pcall(function()
		return ShdUiTheme.MeasureText(keyText, 14, F.Heavy, Vector2.new(10000, 40))
	end)
	if okSingle and typeof(singleBounds) == "Vector2" then
		singleW = math.ceil(singleBounds.X)
	end
	if (singleW + 22) <= maxKeyBoxW then
		keyBox.AutomaticSize = Enum.AutomaticSize.X
		keyBox.Size = UDim2.fromOffset(0, singleLineH)
		keyBoxLbl.TextWrapped = false
		keyBoxLbl.AutomaticSize = Enum.AutomaticSize.X
		keyBoxLbl.Size = UDim2.new(0, 0, 1, 0)
		-- If BuilderSansBold renders wider than estimated, fall back to explicit-width wrapping after layout.
		local expectedKeyText = keyText
		task.defer(function()
			if keyBoxLbl.Text == expectedKeyText and (not keyBoxLbl.TextWrapped) and keyBox.AbsoluteSize.X > (maxKeyBoxW + 2) then
				keyBox.AutomaticSize = Enum.AutomaticSize.None
				keyBoxLbl.TextWrapped = true
				keyBoxLbl.AutomaticSize = Enum.AutomaticSize.None
				keyBoxLbl.Size = UDim2.new(1, 0, 1, 0)
				local exactH = math.max(singleLineH, math.ceil(keyBoxLbl.TextBounds.Y) + 10)
				keyBox.Size = UDim2.fromOffset(maxKeyBoxW, exactH)
			end
		end)
	else
		local innerW = math.max(80, maxKeyBoxW - 20)
		local estH = singleLineH
		local okWrap, wrapBounds = pcall(function()
			return ShdUiTheme.MeasureText(keyText, 14, F.Heavy, Vector2.new(innerW, 120))
		end)
		if okWrap and typeof(wrapBounds) == "Vector2" then
			estH = math.max(singleLineH, math.ceil(wrapBounds.Y) + 10)
		else
			local lines = math.max(1, math.ceil(singleW / innerW))
			estH = math.max(singleLineH, lines * 18 + 10)
		end
		keyBox.AutomaticSize = Enum.AutomaticSize.None
		keyBox.Size = UDim2.fromOffset(maxKeyBoxW, estH)
		keyBoxLbl.TextWrapped = true
		keyBoxLbl.AutomaticSize = Enum.AutomaticSize.None
		keyBoxLbl.Size = UDim2.new(1, 0, 1, 0)
		local expectedKeyText = keyText
		task.defer(function()
			if keyBoxLbl.Text == expectedKeyText and keyBoxLbl.TextWrapped and keyBoxLbl.TextBounds.Y > 0 then
				local exactH = math.max(singleLineH, math.ceil(keyBoxLbl.TextBounds.Y) + 10)
				if math.abs(exactH - keyBox.Size.Y.Offset) >= 2 then
					keyBox.Size = UDim2.fromOffset(maxKeyBoxW, exactH)
				end
			end
		end)
	end

	-- On PC stack the title below the key chip whenever both would exceed the left column width.
	if not isMobile then
		local estimatedInlineW = (math.min(singleW + 22, maxKeyBoxW) + 10) + (#titleText * 11.5)
		local stackPcTitle = estimatedInlineW > leftColW
		if stackPcTitle then
			tlList.FillDirection = Enum.FillDirection.Vertical
			tlList.VerticalAlignment = Enum.VerticalAlignment.Top
			tlList.Padding = UDim.new(0, 4)
			stepTitleLbl.Size = UDim2.new(1, 0, 0, 0)
			stepTitleLbl.AutomaticSize = Enum.AutomaticSize.Y
			stepTitleLbl.TextWrapped = true
		else
			tlList.FillDirection = Enum.FillDirection.Horizontal
			tlList.VerticalAlignment = Enum.VerticalAlignment.Center
			tlList.Padding = UDim.new(0, 8)
			stepTitleLbl.Size = UDim2.fromOffset(0, 34)
			stepTitleLbl.AutomaticSize = Enum.AutomaticSize.X
			stepTitleLbl.TextWrapped = false
		end
	end

	if inDoneHold then
		whyLbl.Visible = false
		feedbackLbl.Visible = true
		feedbackLbl.TextColor3 = C.SafeEmerald
		feedbackLbl.Text = "Done: " .. doneTitleText
	elseif nowClock < wrongKeyUntil and wrongKeyText ~= "" then
		whyLbl.Visible = not isMobile
		whyLbl.Text = string.format("Step %d/%d: %s", sIdx, #lesson.Steps, whyText)
		feedbackLbl.Visible = true
		feedbackLbl.TextColor3 = C.AmberWarning
		feedbackLbl.Text = wrongKeyText
	else
		whyLbl.Visible = true
		whyLbl.Text = string.format("Step %d/%d: %s", sIdx, #lesson.Steps, whyText)
		feedbackLbl.Visible = false
		feedbackLbl.Text = ""
	end
end

local function refreshUiVisibility(nowClock: number)
	local menuOpen = isAnyMenuOpen()
	local st = syncState

	if not st then
		welcomeBackdrop.Visible = false
		completeBackdrop.Visible = false
		stationBar.Visible = false
		compactStationPill.Visible = false
		stepCard.Visible = false
		shelterBtn.Visible = false
		modalCursorGate.Visible = false
		return
	end

	local showWelcome = st.WelcomePending and (not st.Active) and (not menuOpen)
	local showComplete = completionVisible and (not st.Active) and (not showWelcome) and (not menuOpen)
	welcomeBackdrop.Visible = showWelcome
	completeBackdrop.Visible = showComplete
	modalCursorGate.Visible = showWelcome or showComplete

	local showActive = st.Active and (not menuOpen)
	updateStationBarLayout(st.LessonIndex, showActive)
	stepCard.Visible = showActive
	if not showActive then
		mobileMoreOpen = false
	end
	if isMobile then
		cornerBtns.Visible = showActive and mobileMoreOpen
		mobileMoreBtn.Text = if mobileMoreOpen then "Less" else "More"
	else
		local cam = Workspace.CurrentCamera
		local vpX = if cam then cam.ViewportSize.X else 1280
		stepCard.Size = UDim2.new(0, math.clamp(vpX - 260, 680, 820), 0, 0)
	end
	if showActive then
		updateStepCardText(nowClock)
	end

	shelterBtn.Visible = (not st.Active)
		and (not st.WelcomePending)
		and (not completionVisible)
		and (not menuOpen)
		and not (isMobile and (tipCard.Visible or localPlayer:GetAttribute("ShdSquadBannerVisible") == true))
		and isInSafeShelter()

	if not isMobile then
		tipCard.Position = UDim2.new(0.5, 0, 0, safeTopY + (if showActive then 72 else 14))
	end
end

local function updatePathTarget(char: Model?, nowClock: number)
	local lesson, step = getActiveLessonAndStep()
	if not lesson or not step then
		pathTracker:Clear()
		return
	end

	local stepKey = string.format("%s:%s", lesson.Id, step.Id)
	if step.TargetName or step.TargetPosition then
		pathTracker:SetStaticTarget(stepKey, step.TargetName, step.TargetPosition, step.TargetLabel)
	elseif lesson.Id == "Hunt" and (step.Id == "Scan" or step.Id == "HitPart" or step.Id == "Carve") then
		local ov = localPlayer:FindFirstChild(TutorialConfig.PracticeMonsterValueName)
		local monster = if ov and ov:IsA("ObjectValue") and ov.Value and ov.Value:IsA("Model")
			then ov.Value :: Model
			else nil
		if monster and monster.Parent then
			pathTracker:SetModelTarget(stepKey, monster, "Practice monster")
		else
			pathTracker:Clear()
		end
	else
		pathTracker:Clear()
	end

	pathTracker:Update(char, nowClock)
end

local function applySyncPayload(payload: OnboardingSync)
	local prev = syncState
	local wasActive = prev ~= nil and prev.Active
	local prevLessonIdx = if prev then prev.LessonIndex else 0
	local prevStepIdx = if prev then prev.StepIndex else 0

	syncState = payload
	if localPlayer:GetAttribute(ATTR.ProfileLoaded) == true then
		hasPostLoadSync = true
	end

	table.clear(seenSet)
	for _, id in payload.Seen do
		seenSet[id] = true
	end

	table.clear(finishedLessonSet)
	if payload.FinishedLessons then
		for _, idx in payload.FinishedLessons do
			finishedLessonSet[idx] = true
		end
	end

	local nowClock = os.clock()
	if wasActive and payload.Active then
		local advanced = (payload.LessonIndex > prevLessonIdx)
			or (payload.LessonIndex == prevLessonIdx and payload.StepIndex > prevStepIdx)
		if advanced then
			local prevLesson = LESSONS[prevLessonIdx]
			local prevStep = if prevLesson then prevLesson.Steps[prevStepIdx] else nil
			if prevStep then
				displayedLessonIdx = prevLessonIdx
				displayedStepIdx = prevStepIdx
				doneTitleText = prevStep.Title
				doneHoldUntil = nowClock + DONE_HOLD_SEC
			end
		else
			doneHoldUntil = 0.0
			doneTitleText = ""
		end
	elseif wasActive and (not payload.Active) then
		doneHoldUntil = 0.0
		doneTitleText = ""
		holdSkipStartAt = nil
		holdExitStartAt = nil
		pathTracker:Clear()
		clearStepConns()
		if payload.Completed and not userClickedExit then
			updateCompletionCopy()
			completionVisible = true
		end
	elseif payload.Active then
		completionVisible = false
		doneHoldUntil = 0.0
		doneTitleText = ""
	end
	userClickedExit = false

	if payload.Active then
		if (not wasActive) or payload.LessonIndex ~= prevLessonIdx or payload.StepIndex ~= prevStepIdx then
			wrongKeyText = ""
			wrongKeyUntil = 0.0
			lastPrereqKey = ""
			sentSignalForStepKey = ""
			local lesson, step = getActiveLessonAndStep()
			resetStepWatchers(lesson, step)
		end
	else
		resetStepWatchers(nil, nil)
	end

	refreshUiVisibility(nowClock)
end

-- Button handlers
shelterBtn.Activated:Connect(function()
	if actionRemote then
		completionVisible = false
		actionRemote:FireServer("Start")
	end
end)

welcomeStartBtn.Activated:Connect(function()
	if actionRemote then
		completionVisible = false
		actionRemote:FireServer("Start")
	end
end)

welcomeSkipBtn.Activated:Connect(function()
	if actionRemote then
		actionRemote:FireServer("DismissWelcome")
	end
end)

completeCloseBtn.Activated:Connect(function()
	completionVisible = false
	refreshUiVisibility(os.clock())
end)

completeAgainBtn.Activated:Connect(function()
	completionVisible = false
	if actionRemote then
		actionRemote:FireServer("Start")
	end
end)

mobileMoreBtn.Activated:Connect(function()
	mobileMoreOpen = not mobileMoreOpen
	refreshUiVisibility(os.clock())
end)

skipStationBtn.Activated:Connect(function()
	mobileMoreOpen = false
	if actionRemote then
		doneHoldUntil = 0.0
		actionRemote:FireServer("SkipLesson")
	end
end)

exitTutorialBtn.Activated:Connect(function()
	mobileMoreOpen = false
	if actionRemote then
		userClickedExit = true
		doneHoldUntil = 0.0
		actionRemote:FireServer("Exit")
	end
end)

for idx, widget in stationButtons do
	local targetIdx = idx
	widget.Btn.Activated:Connect(function()
		if actionRemote then
			doneHoldUntil = 0.0
			actionRemote:FireServer("StartLesson", targetIdx)
		end
	end)
end

tipGotItBtn.Activated:Connect(function()
	dismissActiveTip()
end)

-- Wrong-key feedback and hold-P skip / hold-O exit during active steps
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or isAnyMenuOpen() or UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	local _, step = getActiveLessonAndStep()
	if not step then
		return
	end
	if not InputLabels.IsTouch() and input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.P then
			holdSkipStartAt = os.clock()
			return
		elseif input.KeyCode == Enum.KeyCode.O then
			holdExitStartAt = os.clock()
			return
		end
	end
	local _, expectedKey, _, prereqKey = resolveDynamicStepDisplay(step)
	if prereqKey ~= "" and isInputAllowedForPrereq(input, prereqKey) then
		return
	end
	-- Never flag lock-on keys as wrong during Guard/Parry since toggling lock-on changes the active prerequisite.
	if
		(step.Id == "Guard" or step.Id == "Parry")
		and (
			input.KeyCode == Enum.KeyCode.LeftAlt
			or input.KeyCode == Enum.KeyCode.RightAlt
			or input.UserInputType == Enum.UserInputType.MouseButton3
		)
	then
		return
	end
	local isWrong, pressedName = InputLabels.IsWrongGameplayInput(input, step)
	if isWrong and pressedName then
		wrongKeyText = string.format("That was %s. For this step: %s.", pressedName, expectedKey)
		wrongKeyUntil = os.clock() + WRONG_KEY_HOLD_SEC
		updateStepCardText(os.clock())
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.P then
		holdSkipStartAt = nil
	elseif input.KeyCode == Enum.KeyCode.O then
		holdExitStartAt = nil
	end
end)

InputLabels.OnPreferredInputChanged(function()
	updateCornerButtonLabels()
	updateStepCardText(os.clock())
	refreshTipLabels()
end)

localPlayer:GetAttributeChangedSignal("ShdHotbarWeaponIds"):Connect(function()
	if syncState and syncState.Active then
		updateStepCardText(os.clock())
	end
end)

localPlayer:GetAttributeChangedSignal(ATTR.ProfileLoaded):Connect(function()
	if localPlayer:GetAttribute(ATTR.ProfileLoaded) == true and not hasPostLoadSync and actionRemote then
		actionRemote:FireServer("RequestSync")
	end
end)

localPlayer.CharacterRemoving:Connect(function()
	pathTracker:Clear()
end)

localPlayer.CharacterAdded:Connect(function()
	task.delay(0.5, function()
		local lesson, step = getActiveLessonAndStep()
		if lesson and step then
			resetStepWatchers(lesson, step)
		end
	end)
end)

-- Heartbeat update
local lastHudTick = 0.0
RunService.Heartbeat:Connect(function()
	local nowClock = os.clock()
	local char = localPlayer.Character

	if syncState and syncState.Active then
		pollActiveStepSignal(char)
		if isAnyMenuOpen() or UserInputService:GetFocusedTextBox() ~= nil then
			holdSkipStartAt = nil
			holdExitStartAt = nil
		else
			if holdSkipStartAt and (nowClock - holdSkipStartAt) >= KEY_HOLD_ACTION_SEC then
				holdSkipStartAt = nil
				doneHoldUntil = 0.0
				if actionRemote then
					actionRemote:FireServer("SkipLesson")
				end
			elseif holdExitStartAt and (nowClock - holdExitStartAt) >= KEY_HOLD_ACTION_SEC then
				holdExitStartAt = nil
				userClickedExit = true
				doneHoldUntil = 0.0
				if actionRemote then
					actionRemote:FireServer("Exit")
				end
			end
		end
	else
		holdSkipStartAt = nil
		holdExitStartAt = nil
	end

	if (nowClock - lastHudTick) >= 0.10 then
		lastHudTick = nowClock
		refreshUiVisibility(nowClock)
		if syncState and syncState.Active and not isAnyMenuOpen() then
			updatePathTarget(char, nowClock)
		else
			pathTracker:Clear()
		end
		checkTipTriggers(nowClock)
	end
end)

-- Connect to server remotes
task.spawn(function()
	local survRemotes = SurvivalRemotes.WaitForClientRemotes(15.0)
	if not survRemotes then
		return
	end
	local syn, act = TutorialConfig.WaitForRemotes(survRemotes.Folder, 12.0)
	if not syn or not act then
		return
	end
	actionRemote = act

	syn.OnClientEvent:Connect(function(rawPayload: unknown)
		if typeof(rawPayload) ~= "table" then
			return
		end
		applySyncPayload(rawPayload :: OnboardingSync)
	end)

	act:FireServer("RequestSync")

	local missionSync, missionAct = MissionConfig.WaitForRemotes(survRemotes.Folder, 12.0)
	if missionSync and missionAct then
		missionSync.OnClientEvent:Connect(function(rawSnap: unknown)
			if typeof(rawSnap) ~= "table" then
				return
			end
			local snap = rawSnap :: MissionConfig.MissionSyncSnapshot
			local mDef = MissionConfig.ById[snap.ActiveMissionId]
			activeMissionTitle = if mDef then mDef.Title elseif snap.UnlockedRings >= 3 then "APEX CINDER GOLIATH" else ""
			if completionVisible then
				updateCompletionCopy()
			end
		end)
		missionAct:FireServer("RequestSync")
	end
end)
