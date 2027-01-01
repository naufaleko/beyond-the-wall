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

-- Compact SHD Mission Objective Card docked inside TopRightTelemetryRoot (right under the clock bar)
local cardW = if isMobile then 218 else 274
local card = Instance.new("Frame")
card.Name = "ShdMissionTrackerCard"
card.AnchorPoint = Vector2.new(1, 0)
card.Position = UDim2.new(1, if isMobile then -24 else -14, 0, safeTopY + (if isMobile then 30 else 332))
card.Size = UDim2.fromOffset(cardW, 82)
card.LayoutOrder = 2
card.BackgroundColor3 = Color3.fromRGB(8, 14, 22)
card.BackgroundTransparency = 0.08
card.BorderSizePixel = 0
card.Visible = false
card.Parent = screenGui
ShdUiTheme.AddStroke(card, C.SignalOrange, 1.2, 0.24)
ShdUiTheme.AddLeftAccent(card, C.SignalOrange, 3)

-- Dock into the same TopRightTelemetryRoot container as the World Clock so nothing ever overlaps.
task.spawn(function()
	local combatHud = playerGui:WaitForChild("ShdSpatialCombatHUD", 10)
	local topRight = if combatHud then combatHud:WaitForChild("TopRightTelemetryRoot", 10) else nil
	if topRight and topRight:IsA("GuiObject") then
		card.Size = UDim2.new(1, 0, 0, 82)
		card.Parent = topRight
	end
end)

local tagLbl = Instance.new("TextLabel")
tagLbl.Position = UDim2.fromOffset(12, 4)
tagLbl.Size = UDim2.new(1, -68, 0, 16)
tagLbl.BackgroundTransparency = 1
tagLbl.Font = F.Mono
tagLbl.TextSize = 12
tagLbl.TextXAlignment = Enum.TextXAlignment.Left
tagLbl.TextColor3 = C.SignalOrange
tagLbl.Text = "ACTIVE MISSION"
tagLbl.Parent = card

local progLbl = Instance.new("TextLabel")
progLbl.AnchorPoint = Vector2.new(1, 0)
progLbl.Position = UDim2.new(1, -10, 0, 4)
progLbl.Size = UDim2.fromOffset(52, 16)
progLbl.BackgroundTransparency = 1
progLbl.Font = F.Mono
progLbl.TextSize = 12
progLbl.TextXAlignment = Enum.TextXAlignment.Right
progLbl.TextColor3 = C.TextPrimary
progLbl.Text = "0/2"
progLbl.Parent = card

local titleLbl = Instance.new("TextLabel")
titleLbl.Position = UDim2.fromOffset(12, 20)
titleLbl.Size = UDim2.new(1, -22, 0, 19)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = F.Heavy
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
titleLbl.TextColor3 = C.TextPrimary
titleLbl.Text = ""
titleLbl.Parent = card

local descLbl = Instance.new("TextLabel")
descLbl.Position = UDim2.fromOffset(12, 39)
descLbl.Size = UDim2.new(1, -22, 0, 28)
descLbl.BackgroundTransparency = 1
descLbl.Font = F.Body
descLbl.TextSize = 12
descLbl.TextWrapped = true
descLbl.TextXAlignment = Enum.TextXAlignment.Left
descLbl.TextYAlignment = Enum.TextYAlignment.Top
descLbl.TextColor3 = C.TextSecondary
descLbl.Text = ""
descLbl.Parent = card

local barTrack = Instance.new("Frame")
barTrack.Position = UDim2.fromOffset(12, 68)
barTrack.Size = UDim2.new(1, -24, 0, 5)
barTrack.BackgroundColor3 = Color3.fromRGB(20, 28, 40)
barTrack.BorderSizePixel = 0
barTrack.Parent = card

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = C.SignalOrange
barFill.BorderSizePixel = 0
barFill.Parent = barTrack

-- Celebratory Sector Map Unlocked Banner (top-center, auto-dismisses after 4.2s)
local unlockBanner = Instance.new("Frame")
unlockBanner.Name = "SectorUnlockedBanner"
unlockBanner.AnchorPoint = Vector2.new(0.5, 0)
unlockBanner.Position = UDim2.new(0.5, 0, 0, safeTopY + 18)
unlockBanner.Size = UDim2.fromOffset(if isMobile then 296 else 368, 62)
unlockBanner.BackgroundColor3 = Color3.fromRGB(8, 16, 26)
unlockBanner.BackgroundTransparency = 0.06
unlockBanner.BorderSizePixel = 0
unlockBanner.Visible = false
unlockBanner.Parent = screenGui
ShdUiTheme.AddStroke(unlockBanner, C.SafeEmerald, 1.5, 0.14)
ShdUiTheme.AddLeftAccent(unlockBanner, C.SafeEmerald, 4)

local unlockHeader = Instance.new("TextLabel")
unlockHeader.Position = UDim2.fromOffset(14, 8)
unlockHeader.Size = UDim2.new(1, -24, 0, 18)
unlockHeader.BackgroundTransparency = 1
unlockHeader.Font = F.Mono
unlockHeader.TextSize = 13
unlockHeader.TextXAlignment = Enum.TextXAlignment.Left
unlockHeader.TextColor3 = C.SafeEmerald
unlockHeader.Text = "MAP UPDATED"
unlockHeader.Parent = unlockBanner

local unlockBody = Instance.new("TextLabel")
unlockBody.Position = UDim2.fromOffset(14, 28)
unlockBody.Size = UDim2.new(1, -24, 0, 24)
unlockBody.BackgroundTransparency = 1
unlockBody.Font = F.Heavy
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

local wpDiamond = Instance.new("Frame")
wpDiamond.AnchorPoint = Vector2.new(0.5, 0.5)
wpDiamond.Position = UDim2.new(0.5, 0, 0, 11)
wpDiamond.Size = UDim2.fromOffset(14, 14)
wpDiamond.Rotation = 45
wpDiamond.BackgroundColor3 = C.SignalOrange
wpDiamond.BorderSizePixel = 0
wpDiamond.Parent = waypointBill
ShdUiTheme.AddStroke(wpDiamond, Color3.fromRGB(255, 245, 230), 1.5, 0.1)

local wpTitleLbl = Instance.new("TextLabel")
wpTitleLbl.AnchorPoint = Vector2.new(0.5, 0)
wpTitleLbl.Position = UDim2.new(0.5, 0, 0, 22)
wpTitleLbl.Size = UDim2.new(1, 0, 0, 15)
wpTitleLbl.BackgroundTransparency = 1
wpTitleLbl.Font = F.Heavy
wpTitleLbl.TextSize = 13
wpTitleLbl.TextColor3 = C.SignalOrange
wpTitleLbl.Text = "MISSION"
wpTitleLbl.Parent = waypointBill
ShdUiTheme.StyleWorldText(wpTitleLbl, 0.1)

local wpDistLbl = Instance.new("TextLabel")
wpDistLbl.AnchorPoint = Vector2.new(0.5, 0)
wpDistLbl.Position = UDim2.new(0.5, 0, 0, 36)
wpDistLbl.Size = UDim2.new(1, 0, 0, 14)
wpDistLbl.BackgroundTransparency = 1
wpDistLbl.Font = F.Mono
wpDistLbl.TextSize = 12
wpDistLbl.TextColor3 = C.TextPrimary
wpDistLbl.Text = "0m"
wpDistLbl.Parent = waypointBill
ShdUiTheme.StyleWorldText(wpDistLbl, 0.1)

-- Off-screen screen-edge directional indicator (points toward mission when behind/outside camera)
local edgeIndicator = Instance.new("Frame")
edgeIndicator.Name = "MissionEdgeIndicator"
edgeIndicator.AnchorPoint = Vector2.new(0.5, 0.5)
edgeIndicator.Size = UDim2.fromOffset(76, 30)
edgeIndicator.BackgroundColor3 = Color3.fromRGB(8, 14, 22)
edgeIndicator.BackgroundTransparency = 0.12
edgeIndicator.BorderSizePixel = 0
edgeIndicator.Visible = false
edgeIndicator.Parent = screenGui
ShdUiTheme.AddCorner(edgeIndicator, 4)
local edgeStroke = ShdUiTheme.AddStroke(edgeIndicator, C.SignalOrange, 1.4, 0.12)

local edgeArrow = Instance.new("Frame")
edgeArrow.AnchorPoint = Vector2.new(0, 0.5)
edgeArrow.Position = UDim2.new(0, 8, 0.5, 0)
edgeArrow.Size = UDim2.fromOffset(9, 9)
edgeArrow.Rotation = 45
edgeArrow.BackgroundColor3 = C.SignalOrange
edgeArrow.BorderSizePixel = 0
edgeArrow.Parent = edgeIndicator

local edgeDistLbl = Instance.new("TextLabel")
edgeDistLbl.Position = UDim2.fromOffset(22, 0)
edgeDistLbl.Size = UDim2.new(1, -26, 1, 0)
edgeDistLbl.BackgroundTransparency = 1
edgeDistLbl.Font = F.Mono
edgeDistLbl.TextSize = 12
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
	wpDiamond.BackgroundColor3 = color
	wpTitleLbl.TextColor3 = color
	wpTitleLbl.Text = label
	edgeStroke.Color = color
	edgeArrow.BackgroundColor3 = color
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
		local halfW = math.max(40, cx - padX)
		local halfH = math.max(40, math.min(cy - padTop, vp.Y - cy - padBot))
		local scaleX = if math.abs(ux) > 1e-4 then halfW / math.abs(ux) else math.huge
		local scaleY = if math.abs(uy) > 1e-4 then halfH / math.abs(uy) else math.huge
		local s = math.min(scaleX, scaleY)
		edgeIndicator.Position = UDim2.fromOffset(cx + ux * s, cy + uy * s)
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
	unlockBanner.Position = UDim2.new(0.5, 0, 0, safeTopY + 6)

	TweenService:Create(unlockBanner, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, safeTopY + 20),
	}):Play()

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

		tagLbl.Text = if stepDef then stepDef.Title else string.format("REVEALS RING %d ON MAP", mDef.UnlocksRing)
		tagLbl.TextColor3 = C.SignalOrange
		titleLbl.Text = mDef.Title
		descLbl.Text = if stepDef then stepDef.Instruction else mDef.ObjectiveText
		progLbl.Text = string.format("%d/%d", stepProg, stepGoal)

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
		tagLbl.Text = "ALL MISSIONS COMPLETE"
		tagLbl.TextColor3 = C.SafeEmerald
		titleLbl.Text = "APEX CINDER GOLIATH"
		descLbl.Text = "Summon the boss at the Ground Zero beacon. You have 10 minutes to defeat it."
		progLbl.Text = "3/3"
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
