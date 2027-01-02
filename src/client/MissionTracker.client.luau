--!strict
-- Standalone SHD Mission Objective Tracker HUD & Sector Map Unlock celebration banner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local MissionConfig = require(SurvivalShared:WaitForChild("MissionConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local TutorialConfig = require(SurvivalShared:WaitForChild("TutorialConfig"))

local UiFolder = script.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local PcHudLayout = require(UiFolder:WaitForChild("PcHudLayout"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))

type MissionSyncSnapshot = MissionConfig.MissionSyncSnapshot

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local isMobile = UiPlatform.IsMobileLayout()
local safeTopY = ShdUiTheme.GetSafeTopInsetY()

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ShdMissionTrackerGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 19
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Mission text, docked inside TopRightTelemetryRoot right under the clock bar
local cardW = if isMobile then MobileHudLayout.TelemetryWidth else PcHudLayout.ColumnWidth
local CARD_PAD = if isMobile then 9 else 12
local TITLE_PX = if isMobile then 14 else 18
local STEP_PX = if isMobile then 13 else 15
local DESC_PX = if isMobile then 13 else 15
local card = Instance.new("Frame")
card.Name = "ShdMissionTrackerCard"
card.AnchorPoint = Vector2.new(1, 0)
card.Position = UDim2.new(1, -24, 0, safeTopY + 32)
card.Size = UDim2.fromOffset(cardW, 82)
card.LayoutOrder = 2
card.BackgroundTransparency = 1
card.BorderSizePixel = 0
card.Visible = false
card.Parent = screenGui
-- Darkest at the edge the text starts from, so it reads over bright ground without a hard box in the view
ShdUiTheme.CreateSmokeScrim(
	card,
	"MissionScrim",
	UDim2.fromScale(1, 1),
	UDim2.fromScale(0, 0),
	if isMobile then 0.26 else 0.72,
	if isMobile then 0.62 else 0.26
)
local cardAccent = (if isMobile then ShdUiTheme.AddLeftAccent else ShdUiTheme.AddRightAccent)(card, C.SignalOrange, 3)

-- Dock into the same TopRightTelemetryRoot container as the World Clock so nothing ever overlaps.
task.spawn(function()
	local combatHud = playerGui:WaitForChild("ShdSpatialCombatHUD", 10)
	local topRight = if combatHud then combatHud:WaitForChild("TopRightTelemetryRoot", 10) else nil
	if topRight and topRight:IsA("GuiObject") then
		card.Parent = topRight
		card.Size = UDim2.new(1, 0, 0, card.Size.Y.Offset)
	end
end)

local function missionLine(face: Font, px: number, color: Color3): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.FontFace = face
	lbl.TextSize = px
	lbl.TextXAlignment = if isMobile then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.TextColor3 = color
	lbl.Text = ""
	lbl.ZIndex = 2
	lbl.Parent = card
	ShdUiTheme.StyleWorldText(lbl, 0.55)
	return lbl
end

local titleLbl = missionLine(F.Heavy, TITLE_PX, C.TextPrimary)
titleLbl.TextWrapped = true
local stepLbl = missionLine(F.Bold, STEP_PX, C.SignalOrange)
stepLbl.TextWrapped = true
local descLbl = missionLine(F.Body, DESC_PX, C.TextPrimary)
descLbl.TextWrapped = true

local function setMissionText(title: string, step: string, desc: string, color: Color3)
	local innerW = math.max(80, (if card.Parent == screenGui then cardW else ((card.Parent :: GuiObject).Size.X.Offset)) - CARD_PAD * 2)
	titleLbl.Text = title
	stepLbl.Text = step
	stepLbl.TextColor3 = color
	descLbl.Text = desc
	cardAccent.BackgroundColor3 = color

	local function heightOf(text: string, px: number, face: Font): number
		return ShdUiTheme.MeasureText(text, px, face, Vector2.new(innerW - 2, 400)).Y + 2
	end
	local y = 6
	for _, item in
		{
			{ titleLbl, heightOf(title, TITLE_PX, F.Heavy) },
			{ stepLbl, heightOf(step, STEP_PX, F.Bold) },
			{ descLbl, heightOf(desc, DESC_PX, F.Body) },
		} :: { { any } }
	do
		item[1].Position = UDim2.fromOffset(CARD_PAD, y)
		item[1].Size = UDim2.new(1, -CARD_PAD * 2, 0, item[2])
		y += item[2]
	end
	card.Size = UDim2.new(card.Size.X, UDim.new(0, y + (if isMobile then 24 else 14)))
end

local barTrack = Instance.new("Frame")
barTrack.AnchorPoint = Vector2.new(if isMobile then 0 else 1, 1)
barTrack.Position = UDim2.new(if isMobile then 0 else 1, if isMobile then CARD_PAD else -CARD_PAD, 1, if isMobile then -10 else -6)
barTrack.Size = UDim2.new(0.5, 0, 0, 3)
barTrack.ZIndex = 2
barTrack.BackgroundColor3 = C.TrackDark
barTrack.BorderSizePixel = 0
barTrack.Parent = card

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = C.SignalOrange
barFill.BorderSizePixel = 0
barFill.ZIndex = 2
barFill.Parent = barTrack

-- Celebratory Sector Map Unlocked Banner (top-center, auto-dismisses after 4.2s)
local unlockBanner = Instance.new("Frame")
unlockBanner.Name = "SectorUnlockedBanner"
unlockBanner.AnchorPoint = Vector2.new(0.5, 0)
unlockBanner.Position = UDim2.new(0.5, 0, 0, safeTopY + 18)
unlockBanner.Size = UDim2.fromOffset(if isMobile then 296 else 368, 62)
unlockBanner.BackgroundColor3 = Color3.fromRGB(15, 16, 18)
unlockBanner.BackgroundTransparency = 0.06
unlockBanner.BorderSizePixel = 0
unlockBanner.Visible = false
unlockBanner.Parent = screenGui
if isMobile then
	MobileHudLayout.PlaceBanner(unlockBanner, MobileHudLayout.BannerRow2, 296)
end
ShdUiTheme.AddStroke(unlockBanner, C.SafeEmerald, 1.5, 0.14)
ShdUiTheme.AddLeftAccent(unlockBanner, C.SafeEmerald, 4)

local unlockHeader = Instance.new("TextLabel")
unlockHeader.Position = UDim2.fromOffset(14, 8)
unlockHeader.Size = UDim2.new(1, -24, 0, 18)
unlockHeader.BackgroundTransparency = 1
unlockHeader.FontFace = F.Mono
unlockHeader.TextSize = 14
unlockHeader.TextXAlignment = Enum.TextXAlignment.Left
unlockHeader.TextColor3 = C.SafeEmerald
unlockHeader.Text = "MAP UPDATED"
unlockHeader.Parent = unlockBanner

local unlockBody = Instance.new("TextLabel")
unlockBody.Position = UDim2.fromOffset(14, 28)
unlockBody.Size = UDim2.new(1, -24, 0, 24)
unlockBody.BackgroundTransparency = 1
unlockBody.FontFace = F.Heavy
unlockBody.TextSize = 15
unlockBody.TextXAlignment = Enum.TextXAlignment.Left
unlockBody.TextColor3 = C.TextPrimary
unlockBody.Text = ""
unlockBody.Parent = unlockBanner

local currentSnap: MissionSyncSnapshot? = nil
local bannerSeq = 0

-- =========================================================================
-- 3D WORLD MISSION WAYPOINT BEACON + OFF-SCREEN DIRECTIONAL EDGE TRACKER
-- =========================================================================
local waypointAnchor = Instance.new("Part")
waypointAnchor.Name = "ShdMissionWaypointAnchor"
waypointAnchor.Size = Vector3.new(1, 1, 1)
waypointAnchor.Transparency = 1
waypointAnchor.Anchored = true
waypointAnchor.CanCollide = false
waypointAnchor.CanQuery = false
waypointAnchor.CanTouch = false
waypointAnchor.Parent = Workspace

local waypointBeam = Instance.new("Part")
waypointBeam.Name = "ShdMissionWaypointBeam"
waypointBeam.Size = Vector3.new(1.1, 140, 1.1)
waypointBeam.Material = Enum.Material.Neon
waypointBeam.Color = C.SignalOrange
waypointBeam.Transparency = 0.68
waypointBeam.Anchored = true
waypointBeam.CanCollide = false
waypointBeam.CanQuery = false
waypointBeam.CanTouch = false
waypointBeam.Parent = waypointAnchor

local waypointBill = Instance.new("BillboardGui")
waypointBill.Name = "ShdMissionWaypointBill"
waypointBill.Adornee = waypointAnchor
waypointBill.Size = UDim2.fromOffset(172, 48)
waypointBill.StudsOffsetWorldSpace = Vector3.new(0, 14, 0)
waypointBill.AlwaysOnTop = true
waypointBill.LightInfluence = 0
waypointBill.MaxDistance = 12000
waypointBill.Enabled = false
waypointBill.Parent = playerGui

local wpIcon = ShdIcons.Create(waypointBill, "Objective", 20, C.SignalOrange)
wpIcon.Position = UDim2.new(0.5, 0, 0, 11)

local wpTitleLbl = Instance.new("TextLabel")
wpTitleLbl.AnchorPoint = Vector2.new(0.5, 0)
wpTitleLbl.Position = UDim2.new(0.5, 0, 0, 22)
wpTitleLbl.Size = UDim2.new(1, 0, 0, 15)
wpTitleLbl.BackgroundTransparency = 1
wpTitleLbl.FontFace = F.Heavy
wpTitleLbl.TextSize = 14
wpTitleLbl.TextColor3 = C.TextPrimary
wpTitleLbl.Text = "MISSION"
wpTitleLbl.Parent = waypointBill
ShdUiTheme.StyleWorldText(wpTitleLbl, 0.1)

local wpDistLbl = Instance.new("TextLabel")
wpDistLbl.AnchorPoint = Vector2.new(0.5, 0)
wpDistLbl.Position = UDim2.new(0.5, 0, 0, 36)
wpDistLbl.Size = UDim2.new(1, 0, 0, 14)
wpDistLbl.BackgroundTransparency = 1
wpDistLbl.FontFace = F.Mono
wpDistLbl.TextSize = 13
wpDistLbl.TextColor3 = C.TextPrimary
wpDistLbl.Text = "0m"
wpDistLbl.Parent = waypointBill
ShdUiTheme.StyleWorldText(wpDistLbl, 0.1)

-- Off-screen screen-edge directional indicator (points toward mission when behind/outside camera)
local edgeIndicator = Instance.new("Frame")
edgeIndicator.Name = "MissionEdgeIndicator"
edgeIndicator.AnchorPoint = Vector2.new(0.5, 0.5)
edgeIndicator.Size = UDim2.fromOffset(84, 28)
edgeIndicator.BackgroundColor3 = C.Obsidian
edgeIndicator.BackgroundTransparency = 0.3
edgeIndicator.BorderSizePixel = 0
edgeIndicator.Visible = false
edgeIndicator.Parent = screenGui
ShdUiTheme.AddCorner(edgeIndicator, 4)
if isMobile then
	-- A phone has no free ring around the centre, so the arrow lives in the mission card
	edgeIndicator.AnchorPoint = Vector2.new(1, 1)
	edgeIndicator.Position = UDim2.new(1, -2, 1, 0)
	edgeIndicator.Size = UDim2.fromOffset(74, 22)
	edgeIndicator.BackgroundTransparency = 1
	edgeIndicator.ZIndex = 3
	edgeIndicator.Parent = card
end

-- Chevron that turns toward the target, so the side of the screen is not the only hint
local edgeArrow = ShdIcons.Create(edgeIndicator, "Up", 18, C.SignalOrange)
edgeArrow.Position = UDim2.new(0, 16, 0.5, 0)

local edgeDistLbl = Instance.new("TextLabel")
edgeDistLbl.Position = UDim2.fromOffset(31, 0)
edgeDistLbl.Size = UDim2.new(1, -35, 1, 0)
edgeDistLbl.BackgroundTransparency = 1
edgeDistLbl.FontFace = F.Bold
edgeDistLbl.TextSize = if isMobile then 14 else 15
edgeDistLbl.TextXAlignment = Enum.TextXAlignment.Left
edgeDistLbl.TextColor3 = C.TextPrimary
edgeDistLbl.Text = "0m"
edgeDistLbl.Parent = edgeIndicator

local activeWaypointWorld: Vector3? = nil
local activeWaypointColor = C.SignalOrange

local function setMissionWaypoint(xz: Vector2?, label: string, color: Color3)
	if not xz then
		activeWaypointWorld = nil
		waypointBill.Enabled = false
		waypointBeam.Transparency = 1
		edgeIndicator.Visible = false
		return
	end
	local gy = JakartaTerrainData.SampleHeight(xz.X, xz.Y)
	local pos = Vector3.new(xz.X, gy + 2.0, xz.Y)
	activeWaypointWorld = pos
	activeWaypointColor = color
	waypointAnchor.CFrame = CFrame.new(pos)
	waypointBeam.CFrame = CFrame.new(pos + Vector3.new(0, 70, 0))
	waypointBeam.Color = color
	ShdIcons.SetColor(wpIcon, color)
	wpTitleLbl.Text = label
	ShdIcons.SetColor(edgeArrow, color)
end

-- Terrain height is only known once the target area has streamed in
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
task.spawn(function()
	while true do
		task.wait(1.0)
		local wp = activeWaypointWorld
		if wp then
			local hit = Workspace:Raycast(Vector3.new(wp.X, 1200.0, wp.Z), Vector3.new(0, -2400.0, 0), groundParams)
			if hit and math.abs(hit.Position.Y + 2.0 - wp.Y) > 0.5 then
				local pos = hit.Position + Vector3.new(0, 2.0, 0)
				activeWaypointWorld = pos
				waypointAnchor.CFrame = CFrame.new(pos)
				waypointBeam.CFrame = CFrame.new(pos + Vector3.new(0, 70, 0))
			end
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local wp = activeWaypointWorld
	local hide = not wp
		or localPlayer:GetAttribute("ShdTerminalOpen") == true
		or localPlayer:GetAttribute("ShdMapOpen") == true
		or localPlayer:GetAttribute(TutorialConfig.InTutorialAttribute) == true
	if hide or not wp then
		waypointBill.Enabled = false
		waypointBeam.Transparency = 1
		edgeIndicator.Visible = false
		return
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local distM = 0
	if hrp and hrp:IsA("BasePart") then
		-- Flat distance, because the client has no terrain height for unstreamed targets
		distM = math.floor(Vector3.new(wp.X - hrp.Position.X, 0, wp.Z - hrp.Position.Z).Magnitude * 0.28 + 0.5)
	end
	local distText = string.format("%dm", distM)
	wpDistLbl.Text = distText
	edgeDistLbl.Text = distText
	waypointBeam.Transparency = if distM < 25 then 0.92 else 0.68

	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local screenPt, onScreen = cam:WorldToViewportPoint(wp + Vector3.new(0, 12, 0))
	local vp = cam.ViewportSize
	local padX = 56
	local padTop = safeTopY + 34
	local padBot = 64

	local strictlyOnScreen = onScreen
		and screenPt.Z > 0
		and screenPt.X >= padX
		and screenPt.X <= (vp.X - padX)
		and screenPt.Y >= padTop
		and screenPt.Y <= (vp.Y - padBot)

	if strictlyOnScreen then
		waypointBill.Enabled = true
		edgeIndicator.Visible = false
	else
		waypointBill.Enabled = false
	end
	if isMobile or not strictlyOnScreen then
		local cx, cy = vp.X * 0.5, vp.Y * 0.5
		local dx = screenPt.X - cx
		local dy = screenPt.Y - cy
		if screenPt.Z < 0 then
			dx = -dx
			dy = -dy
		end
		local mag = math.sqrt(dx * dx + dy * dy)
		if mag < 1e-3 then
			dx, dy, mag = 0, -1, 1
		end
		local ux, uy = dx / mag, dy / mag
		if not isMobile then
			-- An ellipse around the centre keeps the marker clear of every HUD corner
			edgeIndicator.Position = UDim2.fromOffset(cx + ux * vp.X * 0.31, cy + uy * vp.Y * 0.33)
		end
		edgeArrow.Rotation = math.deg(math.atan2(ux, -uy))
		edgeIndicator.Visible = true
	end
end)

local function showUnlockBanner(ringNum: number)
	bannerSeq += 1
	local mySeq = bannerSeq
	local label = if ringNum == 1
		then "RING 1 IS NOW ON YOUR MAP"
		elseif ringNum == 2 then "RING 2 IS NOW ON YOUR MAP"
		else "RING 3 IS NOW ON YOUR MAP"
	unlockBody.Text = label
	unlockBanner.Visible = true
	unlockBanner.BackgroundTransparency = 0.06
	if not isMobile then
		-- The boss card uses the same spot, so the banner drops below it
		local top = safeTopY + (if localPlayer:GetAttribute("ShdBossBarVisible") == true then 156 else 20)
		unlockBanner.Position = UDim2.new(0.5, 0, 0, top - 14)
		TweenService:Create(unlockBanner, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, top),
		}):Play()
	end

	task.delay(4.2, function()
		if mySeq ~= bannerSeq then
			return
		end
		local fade = TweenService:Create(unlockBanner, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
		})
		fade.Completed:Connect(function()
			if mySeq == bannerSeq then
				unlockBanner.Visible = false
			end
		end)
		fade:Play()
	end)
end

local function renderTracker()
	local termOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
	local inTutorial = localPlayer:GetAttribute(TutorialConfig.InTutorialAttribute) == true
	-- Hide mission tracker while the tutorial runs so mobile HUD space stays clear.
	if termOpen or inTutorial or not currentSnap then
		card.Visible = false
		if inTutorial then
			setMissionWaypoint(nil, "", C.SignalOrange)
		end
		return
	end

	local mDef = MissionConfig.ById[currentSnap.ActiveMissionId]
	if mDef then
		card.Visible = true
		local stepIdx = math.clamp(currentSnap.StepIndex or 1, 1, math.max(1, #mDef.Steps))
		local stepDef = mDef.Steps[stepIdx]
		local stepGoal = if stepDef then stepDef.Goal else math.max(1, currentSnap.GoalCount)
		local stepProg = currentSnap.StepProgress or 0

		local stepTitle = if stepDef then stepDef.Title else string.format("REVEALS RING %d ON MAP", mDef.UnlocksRing)
		if isMobile then
			-- The bar under the text already shows which step this is
			stepTitle = string.match(stepTitle, "^STEP %d+/%d+ %- (.+)$") or stepTitle
		end
		setMissionText(
			mDef.Title,
			string.format("%s  %d/%d", stepTitle, stepProg, stepGoal),
			if stepDef
				then (if isMobile and stepDef.TouchInstruction then stepDef.TouchInstruction else stepDef.Instruction)
				else mDef.ObjectiveText,
			C.SignalOrange
		)

		local totalFraction = ((stepIdx - 1) + (stepProg / math.max(1, stepGoal))) / math.max(1, #mDef.Steps)
		TweenService:Create(barFill, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(math.clamp(totalFraction, 0, 1), 1),
		}):Play()
		barFill.BackgroundColor3 = C.SignalOrange

		local wpTarget = if stepDef then stepDef.WaypointXZ else mDef.WaypointXZ
		local wpLabel = if stepDef then stepDef.Title else mDef.Title
		setMissionWaypoint(wpTarget, wpLabel, C.SignalOrange)
	elseif currentSnap.UnlockedRings >= 3 then
		card.Visible = true
		setMissionText(
			"APEX CINDER GOLIATH",
			"ALL MISSIONS COMPLETE",
			"Summon the boss at the Ground Zero beacon. You have 10 minutes to defeat it.",
			C.SafeEmerald
		)
		barFill.Size = UDim2.fromScale(1, 1)
		barFill.BackgroundColor3 = C.SafeEmerald
		setMissionWaypoint(MissionConfig.BossWaypointXZ, "BOSS BEACON", C.SafeEmerald)
	else
		card.Visible = false
		setMissionWaypoint(nil, "", C.SignalOrange)
	end
end

localPlayer:GetAttributeChangedSignal("ShdTerminalOpen"):Connect(renderTracker)
localPlayer:GetAttributeChangedSignal(TutorialConfig.InTutorialAttribute):Connect(renderTracker)

task.spawn(function()
	local survRemotes = SurvivalRemotes.WaitForClientRemotes(15.0)
	if not survRemotes then
		return
	end
	local syncRem, actRem = MissionConfig.WaitForRemotes(survRemotes.Folder, 12.0)
	if not syncRem or not actRem then
		return
	end

	syncRem.OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		local snap = payload :: MissionSyncSnapshot
		currentSnap = snap
		renderTracker()
		if typeof(snap.JustUnlockedRing) == "number" and snap.JustUnlockedRing > 0 then
			showUnlockBanner(snap.JustUnlockedRing)
		end
	end)

	actRem:FireServer("RequestSync")
end)
