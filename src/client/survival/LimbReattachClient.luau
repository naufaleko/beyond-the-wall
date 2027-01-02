--!strict

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local ShdIcons = require(UiFolder:WaitForChild("ShdIcons"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))
local SpatialProjector = require(UiFolder:WaitForChild("SpatialProjector"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type LimbReattachClient = {
	HasActiveInteractPrompt: (self: LimbReattachClient) -> boolean,
	Destroy: (self: LimbReattachClient) -> (),
}

type PieceVisual = {
	Piece: Model,
	Highlight: Highlight,
	Card: Frame,
	Stroke: UIStroke,
	KeyBadge: TextLabel,
	KeyIcon: Frame,
	TitleLabel: TextLabel,
	SubLabel: TextLabel,
	TimerFill: Frame,
	HoldFill: Frame,
	Leader: SpatialProjector.LeaderLine2D,
	Spring: SpatialProjector.Spring2D,
	IsCloseMode: boolean,
}

local LimbReattachClient = {}

local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes
local REATTACH = MedicalConfig.LimbReattach

local COLOR_BG = ShdUiTheme.Colors.Obsidian
local COLOR_EMERALD = ShdUiTheme.Colors.SafeEmerald
local COLOR_EMERALD_BG = ShdUiTheme.Colors.SafeBg
local COLOR_TEXT = ShdUiTheme.Colors.TextPrimary
local COLOR_MUTED = ShdUiTheme.Colors.TextMuted
local COLOR_GOLD = ShdUiTheme.Colors.SignalOrange
local COLOR_CRIMSON = ShdUiTheme.Colors.CriticalRed
local COLOR_CRIMSON_BG = ShdUiTheme.Colors.CriticalBg

local REGION_LABELS: { [string]: string } = table.freeze({
	LeftLeg = "LEFT LEG",
	RightLeg = "RIGHT LEG",
	LeftArm = "LEFT ARM",
	RightArm = "RIGHT ARM",
})

local REGION_SHORT_LABELS: { [string]: string } = table.freeze({
	LeftLeg = "Left Leg",
	RightLeg = "Right Leg",
	LeftArm = "Left Arm",
	RightArm = "Right Arm",
})

local getTorso = SwordAudioClient.GetCharacterAnchorPart

local function getPiecePrimary(piece: Model): BasePart?
	local primary = piece.PrimaryPart
	if primary and primary.Parent then
		return primary
	end
	return piece:FindFirstChildWhichIsA("BasePart")
end

local function horizontalDistance(a: Vector3, b: Vector3): (number, number)
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz), math.abs(a.Y - b.Y)
end

local function isCharacterAlive(character: Model?): boolean
	if not character or not character:IsDescendantOf(Workspace) then
		return false
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil
		and hum.Health > 0
		and character:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
		and character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) ~= true
end

local function readPieceOwner(piece: Model): Model?
	local ref = piece:FindFirstChild("SeveredOwnerModel")
	if ref and ref:IsA("ObjectValue") and typeof(ref.Value) == "Instance" and ref.Value:IsA("Model") then
		return ref.Value :: Model
	end
	return nil
end

local function spawnReattachStitchVfx(targetChar: Model, rootLimbName: string)
	local anchorInst = targetChar:FindFirstChild(rootLimbName)
	local anchor: BasePart? = if anchorInst and anchorInst:IsA("BasePart") then anchorInst else getTorso(targetChar)
	if not anchor then
		return
	end
	local pos = anchor.Position

	local ring = Instance.new("Part")
	ring.Name = "LimbReattachRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = COLOR_EMERALD
	ring.Transparency = 0.16
	ring.Size = Vector3.new(0.10, 1.0, 1.0)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi * 0.5)
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, 3.6, 3.6),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(ring, 0.42)

	for i = 1, 8 do
		local spark = Instance.new("Part")
		spark.Name = "LimbReattachSpark"
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.CanTouch = false
		spark.CastShadow = false
		spark.Material = Enum.Material.Neon
		spark.Color = if i % 2 == 0 then COLOR_EMERALD else COLOR_GOLD
		spark.Size = Vector3.new(0.14, 0.14, 0.14)
		spark.Position = pos
		spark.Parent = Workspace
		local angle = (i / 8) * math.pi * 2.0
		local targetPos = pos + Vector3.new(math.cos(angle) * 1.4, 0.6 + math.random() * 0.8, math.sin(angle) * 1.4)
		TweenService:Create(spark, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = targetPos,
			Size = Vector3.new(0.03, 0.03, 0.03),
			Transparency = 1.0,
		}):Play()
		Debris:AddItem(spark, 0.34)
	end
end

-- Build Opsi B Anatomical Pulse Pin on a severed floor limb
local function createPieceVisual(piece: Model, billboardContainer: Instance, highlightContainer: Instance): PieceVisual
	local hl = Instance.new("Highlight")
	hl.Name = "SeveredLimbHighlight"
	hl.Adornee = piece
	hl.FillColor = COLOR_EMERALD
	hl.FillTransparency = 0.84
	hl.OutlineColor = COLOR_EMERALD
	hl.OutlineTransparency = 0.14
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = highlightContainer

	local card = Instance.new("Frame")
	card.Name = "PinCard"
	card.Size = UDim2.fromOffset(168, 46)
	card.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	card.BackgroundTransparency = 0.38
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.Visible = false
	card.ZIndex = 5
	card.Parent = billboardContainer
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.0
	stroke.Transparency = 0.38
	stroke.Color = COLOR_EMERALD
	stroke.Parent = card
	ShdUiTheme.AddLeftAccent(card, COLOR_EMERALD, 2)

	local holdFill = Instance.new("Frame")
	holdFill.Name = "HoldFill"
	holdFill.Size = UDim2.fromScale(0, 1)
	holdFill.BackgroundColor3 = COLOR_EMERALD
	holdFill.BackgroundTransparency = 0.52
	holdFill.BorderSizePixel = 0
	holdFill.ZIndex = 6
	holdFill.Parent = card

	local keyBadge = Instance.new("TextLabel")
	keyBadge.Name = "KeyBadge"
	keyBadge.AnchorPoint = Vector2.new(0, 0.5)
	keyBadge.Position = UDim2.new(0, 8, 0.5, -1)
	keyBadge.Size = UDim2.fromOffset(22, 22)
	keyBadge.BackgroundColor3 = COLOR_EMERALD_BG
	keyBadge.BorderSizePixel = 0
	keyBadge.TextColor3 = COLOR_EMERALD
	keyBadge.FontFace = ShdUiTheme.Fonts.Mono
	keyBadge.TextSize = 13
	keyBadge.Text = ""
	keyBadge.ZIndex = 7
	keyBadge.Parent = card
	local keyIcon = ShdIcons.Create(keyBadge, "Medkit", 15, COLOR_EMERALD, 8)
	local kbStroke = Instance.new("UIStroke")
	kbStroke.Thickness = 1.0
	kbStroke.Color = COLOR_EMERALD
	kbStroke.Parent = keyBadge

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(36, 5)
	title.Size = UDim2.new(1, -42, 0, 16)
	title.BackgroundTransparency = 1
	title.FontFace = ShdUiTheme.Fonts.Bold
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR_TEXT
	title.Text = "SEVERED LIMB"
	title.ZIndex = 7
	title.Parent = card

	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Position = UDim2.fromOffset(36, 22)
	sub.Size = UDim2.new(1, -42, 0, 15)
	sub.BackgroundTransparency = 1
	sub.FontFace = ShdUiTheme.Fonts.Mono
	sub.TextSize = 13
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = COLOR_MUTED
	sub.Text = "0m"
	sub.ZIndex = 7
	sub.Parent = card

	local timerFill = Instance.new("Frame")
	timerFill.Name = "FreshnessBar"
	timerFill.Position = UDim2.new(0, 0, 1, -3)
	timerFill.Size = UDim2.new(1, 0, 0, 3)
	timerFill.BackgroundColor3 = COLOR_EMERALD
	timerFill.BorderSizePixel = 0
	timerFill.ZIndex = 8
	timerFill.Parent = card

	local leader = SpatialProjector.NewLeaderLine(billboardContainer, COLOR_EMERALD, 4)
	leader:SetVisible(false)

	return {
		Piece = piece,
		Highlight = hl,
		Card = card,
		Stroke = stroke,
		KeyBadge = keyBadge,
		KeyIcon = keyIcon,
		TitleLabel = title,
		SubLabel = sub,
		TimerFill = timerFill,
		HoldFill = holdFill,
		Leader = leader,
		Spring = SpatialProjector.NewSpring2D(26.0),
		IsCloseMode = false,
	}
end

function LimbReattachClient.new(remotes: SurvivalRemoteBundle): LimbReattachClient
	local connections: { RBXScriptConnection } = {}
	local pieceVisuals: { [Model]: PieceVisual } = {}
	local destroyed = false

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "LimbReattachHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 19
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- 2D screen-space container (ResetOnSpawn=false) for 2.5D spatial leader-line callout cards
	local worldFolder = Instance.new("Frame")
	worldFolder.Name = "LimbReattachWorldMarkers"
	worldFolder.Size = UDim2.fromScale(1, 1)
	worldFolder.BackgroundTransparency = 1
	worldFolder.Active = false
	worldFolder.Parent = screenGui

	-- Local client-only Highlight container in Workspace so Highlights survive respawn and render reliably
	local highlightFolder = Instance.new("Folder")
	highlightFolder.Name = "LimbReattachHighlights"
	highlightFolder.Parent = Workspace

	-- Owner Match 2.5D Spatial Callout Card shown tethered to the living victim whose limb you are carrying
	local matchCard = Instance.new("Frame")
	matchCard.Name = "MatchCard"
	matchCard.Size = UDim2.fromOffset(238, 50)
	matchCard.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	matchCard.BackgroundTransparency = 0.36
	matchCard.BorderSizePixel = 0
	matchCard.ClipsDescendants = true
	matchCard.Visible = false
	matchCard.ZIndex = 7
	matchCard.Parent = worldFolder
	local mcStroke = Instance.new("UIStroke")
	mcStroke.Thickness = 1.0
	mcStroke.Transparency = 0.35
	mcStroke.Color = COLOR_EMERALD
	mcStroke.Parent = matchCard
	ShdUiTheme.AddLeftAccent(matchCard, COLOR_EMERALD, 2)

	local matchLeader = SpatialProjector.NewLeaderLine(worldFolder, COLOR_EMERALD, 6)
	matchLeader:SetVisible(false)
	local matchSpring = SpatialProjector.NewSpring2D(26.0)

	local matchHoldFill = Instance.new("Frame")
	matchHoldFill.Name = "MatchHoldFill"
	matchHoldFill.Size = UDim2.fromScale(0, 1)
	matchHoldFill.BackgroundColor3 = COLOR_EMERALD
	matchHoldFill.BackgroundTransparency = 0.45
	matchHoldFill.BorderSizePixel = 0
	matchHoldFill.ZIndex = 8
	matchHoldFill.Parent = matchCard

	local matchTitle = Instance.new("TextLabel")
	matchTitle.Name = "Title"
	matchTitle.Position = UDim2.fromOffset(10, 5)
	matchTitle.Size = UDim2.new(1, -18, 0, 18)
	matchTitle.BackgroundTransparency = 1
	matchTitle.FontFace = ShdUiTheme.Fonts.Bold
	matchTitle.TextSize = 14
	matchTitle.TextXAlignment = Enum.TextXAlignment.Left
	matchTitle.TextColor3 = COLOR_TEXT
	matchTitle.Text = "MATCH: MISSING RIGHT LEG"
	matchTitle.ZIndex = 9
	matchTitle.Parent = matchCard

	local matchSub = Instance.new("TextLabel")
	matchSub.Name = "Sub"
	matchSub.Position = UDim2.fromOffset(10, 26)
	matchSub.Size = UDim2.new(1, -18, 0, 16)
	matchSub.BackgroundTransparency = 1
	matchSub.FontFace = ShdUiTheme.Fonts.Mono
	matchSub.TextSize = 13
	matchSub.TextXAlignment = Enum.TextXAlignment.Left
	matchSub.TextColor3 = COLOR_EMERALD
	matchSub.Text = "[E] HOLD TO REATTACH (+35% HP)"
	matchSub.ZIndex = 9
	matchSub.Parent = matchCard

	-- Bottom-center Carried Limb Banner (sharp SHD FUI panel with tappable Drop [B] button)
	local carryBanner = Instance.new("Frame")
	carryBanner.Name = "CarriedLimbBanner"
	carryBanner.AnchorPoint = Vector2.new(0.5, 1)
	carryBanner.Position = UDim2.new(0.5, 0, 1, -96)
	carryBanner.Size = UDim2.fromOffset(348, 54)
	carryBanner.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	carryBanner.BackgroundTransparency = 0.36
	carryBanner.BorderSizePixel = 0
	carryBanner.Visible = false
	carryBanner.ZIndex = 12
	carryBanner.Parent = screenGui
	local isPhone = UiPlatform.IsMobileLayout()
	if isPhone then
		carryBanner.Size = UDim2.fromOffset(348, 44)
		MobileHudLayout.PlaceBanner(carryBanner, MobileHudLayout.BannerRow2, 348)
	end
	local cbStroke = Instance.new("UIStroke")
	cbStroke.Thickness = 1.0
	cbStroke.Transparency = 0.35
	cbStroke.Color = COLOR_EMERALD
	cbStroke.Parent = carryBanner
	ShdUiTheme.AddLeftAccent(carryBanner, COLOR_EMERALD, 2)

	local carryTitle = Instance.new("TextLabel")
	carryTitle.Name = "Title"
	carryTitle.Position = UDim2.fromOffset(14, if isPhone then 3 else 7)
	carryTitle.TextTruncate = Enum.TextTruncate.AtEnd
	carryTitle.Size = UDim2.new(1, if isPhone then -84 else -118, 0, 18)
	carryTitle.BackgroundTransparency = 1
	carryTitle.FontFace = ShdUiTheme.Fonts.Bold
	carryTitle.TextSize = 14
	carryTitle.TextXAlignment = Enum.TextXAlignment.Left
	carryTitle.TextColor3 = COLOR_TEXT
	carryTitle.Text = "CARRYING: Right Leg"
	carryTitle.ZIndex = 13
	carryTitle.Parent = carryBanner

	local carrySub = Instance.new("TextLabel")
	carrySub.Name = "Sub"
	carrySub.Position = UDim2.fromOffset(14, if isPhone then 23 else 28)
	carrySub.TextTruncate = Enum.TextTruncate.AtEnd
	carrySub.Size = UDim2.new(1, if isPhone then -84 else -118, 0, 16)
	carrySub.BackgroundTransparency = 1
	carrySub.FontFace = ShdUiTheme.Fonts.Mono
	carrySub.TextSize = 13
	carrySub.TextXAlignment = Enum.TextXAlignment.Left
	carrySub.TextColor3 = COLOR_MUTED
	carrySub.Text = "Owner: Target | 45s left"
	carrySub.ZIndex = 13
	carrySub.Parent = carryBanner

	local dropBtn = Instance.new("TextButton")
	dropBtn.Name = "DropLimbBtn"
	dropBtn.AnchorPoint = Vector2.new(1, 0.5)
	dropBtn.Position = UDim2.new(1, -6, 0.5, 0)
	dropBtn.Size = UDim2.fromOffset(if isPhone then 60 else 96, 44)
	dropBtn.BackgroundColor3 = COLOR_CRIMSON_BG
	dropBtn.BorderSizePixel = 0
	dropBtn.AutoButtonColor = false
	dropBtn.FontFace = ShdUiTheme.Fonts.Mono
	dropBtn.TextSize = 14
	dropBtn.TextColor3 = Color3.fromRGB(255, 214, 212)
	dropBtn.Text = "[B] DROP"
	dropBtn.ZIndex = 14
	dropBtn.Parent = carryBanner
	local dbStroke = Instance.new("UIStroke")
	dbStroke.Thickness = 1.0
	dbStroke.Color = COLOR_CRIMSON
	dbStroke.Parent = dropBtn

	-- Primary Mobile / Self-Reattach Action Button (>= 54px sharp SHD FUI tap target)
	local actionBtn = Instance.new("TextButton")
	actionBtn.Name = "LimbContextActionButton"
	actionBtn.AnchorPoint = Vector2.new(1, 1)
	actionBtn.Position = UDim2.new(1, -18, 1, -172)
	actionBtn.Size = UDim2.fromOffset(208, if isPhone then 44 else 54)
	actionBtn.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	actionBtn.BackgroundTransparency = 0.36
	actionBtn.BorderSizePixel = 0
	actionBtn.AutoButtonColor = false
	actionBtn.ClipsDescendants = true
	actionBtn.Text = ""
	actionBtn.Visible = false
	actionBtn.ZIndex = 15
	actionBtn.Parent = screenGui
	if isPhone then
		MobileHudLayout.PlaceBanner(actionBtn, MobileHudLayout.BannerRow3, 264)
	end
	local abStroke = Instance.new("UIStroke")
	abStroke.Thickness = 1.2
	abStroke.Color = COLOR_EMERALD
	abStroke.Parent = actionBtn
	ShdUiTheme.AddLeftAccent(actionBtn, COLOR_EMERALD, 3)

	local abFill = Instance.new("Frame")
	abFill.Name = "HoldFill"
	abFill.Size = UDim2.fromScale(0, 1)
	abFill.BackgroundColor3 = COLOR_EMERALD
	abFill.BackgroundTransparency = 0.45
	abFill.BorderSizePixel = 0
	abFill.ZIndex = 16
	abFill.Parent = actionBtn

	local abTitle = Instance.new("TextLabel")
	abTitle.Name = "Title"
	abTitle.Position = UDim2.fromOffset(12, if isPhone then 3 else 7)
	abTitle.TextTruncate = Enum.TextTruncate.AtEnd
	abTitle.Size = UDim2.new(1, -20, 0, 20)
	abTitle.BackgroundTransparency = 1
	abTitle.FontFace = ShdUiTheme.Fonts.Bold
	abTitle.TextSize = 14
	abTitle.TextXAlignment = Enum.TextXAlignment.Left
	abTitle.TextColor3 = COLOR_TEXT
	abTitle.Text = "PICK UP RIGHT LEG"
	abTitle.ZIndex = 17
	abTitle.Parent = actionBtn

	local abSub = Instance.new("TextLabel")
	abSub.Name = "Sub"
	abSub.Position = UDim2.fromOffset(12, if isPhone then 23 else 29)
	abSub.Size = UDim2.new(1, -20, 0, 16)
	abSub.BackgroundTransparency = 1
	abSub.FontFace = ShdUiTheme.Fonts.Mono
	abSub.TextSize = 13
	abSub.TextXAlignment = Enum.TextXAlignment.Left
	abSub.TextColor3 = COLOR_EMERALD
	abSub.Text = "[E] HOLD / TAP"
	abSub.ZIndex = 17
	abSub.Parent = actionBtn

	local lastInputWasTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	table.insert(
		connections,
		UserInputService.LastInputTypeChanged:Connect(function(lastType: Enum.UserInputType)
			if lastType == Enum.UserInputType.Touch then
				lastInputWasTouch = true
			elseif
				lastType == Enum.UserInputType.Keyboard
				or lastType == Enum.UserInputType.MouseMovement
				or lastType == Enum.UserInputType.MouseButton1
			then
				lastInputWasTouch = false
			end
		end)
	)

	-- Active context mode: "None" | "FloorPickup" | "FloorSelfReattach" | "CarryReattach"
	local promptMode = "None"
	local promptPiece: Model? = nil
	local promptOwner: Model? = nil
	local promptRegion = ""
	local holdingReattach = false
	local holdStartedAt = 0.0
	local holdPiece: Model? = nil
	local holdTarget: Model? = nil
	local holdViaTouch = false
	local holdIsSelf = false

	local function destroyPieceVisual(piece: Model)
		local vis = pieceVisuals[piece]
		if not vis then
			return
		end
		pieceVisuals[piece] = nil
		vis.Highlight:Destroy()
		vis.Leader:Destroy()
		vis.Card:Destroy()
	end

	local function resetHoldFills()
		abFill.Size = UDim2.fromScale(0, 1)
		matchHoldFill.Size = UDim2.fromScale(0, 1)
		for _, vis in pieceVisuals do
			vis.HoldFill.Size = UDim2.fromScale(0, 1)
		end
	end

	local function clearLocalReattachAudio()
		local localChar = localPlayer.Character
		if localChar then
			if localChar:GetAttribute("LocalHoldLoopAction") == "Reattach" then
				localChar:SetAttribute("LocalHoldLoopAction", "")
			end
			SwordAudioClient.StopCharacterActionAudio(localChar)
		end
	end

	local function cancelReattachHold(notifyServer: boolean)
		if not holdingReattach then
			return
		end
		holdingReattach = false
		holdPiece = nil
		holdTarget = nil
		holdViaTouch = false
		holdIsSelf = false
		resetHoldFills()
		clearLocalReattachAudio()
		if notifyServer then
			remotes.LimbReattach:FireServer("HoldCancel")
		end
	end

	local function triggerPrimaryInteract(viaTouch: boolean)
		if promptMode == "FloorPickup" and promptPiece then
			remotes.LimbReattach:FireServer("PickUp", promptPiece)
			return
		end
		if (promptMode == "CarryReattach" or promptMode == "FloorSelfReattach") and promptPiece and promptOwner then
			if holdingReattach and holdPiece == promptPiece then
				return
			end
			holdingReattach = true
			holdStartedAt = os.clock()
			holdPiece = promptPiece
			holdTarget = promptOwner
			holdViaTouch = viaTouch
			holdIsSelf = promptOwner == localPlayer.Character
			if localPlayer.Character then
				localPlayer.Character:SetAttribute("LocalHoldLoopAction", "Reattach")
			end
			remotes.LimbReattach:FireServer("HoldStart", promptPiece, promptOwner, viaTouch)
		end
	end

	dropBtn.Activated:Connect(function()
		cancelReattachHold(true)
		remotes.LimbReattach:FireServer("Drop")
	end)

	actionBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenService:Create(actionBtn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(190, 52),
			}):Play()
			triggerPrimaryInteract(input.UserInputType == Enum.UserInputType.Touch or lastInputWasTouch)
		end
	end)

	actionBtn.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenService:Create(actionBtn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(208, 54),
			}):Play()
			if holdingReattach then
				cancelReattachHold(true)
			end
		end
	end)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if
				gameProcessed
				or GuiService.MenuIsOpen
				or UserInputService:GetFocusedTextBox() ~= nil
				or localPlayer:GetAttribute("ShdTerminalOpen") == true
			then
				return
			end
			local char = localPlayer.Character
			if input.KeyCode == Enum.KeyCode.B then
				if char then
					local carryReg = char:GetAttribute(ATTR.CarryingLimbRegion)
					if typeof(carryReg) == "string" and carryReg ~= "" then
						cancelReattachHold(true)
						remotes.LimbReattach:FireServer("Drop")
					end
				end
				return
			end
			if input.KeyCode == Enum.KeyCode.E and promptMode ~= "None" then
				triggerPrimaryInteract(false)
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.E and holdingReattach then
				cancelReattachHold(true)
			end
		end)
	)

	table.insert(
		connections,
		remotes.LimbReattach.OnClientEvent:Connect(function(kind: unknown, targetChar: unknown, _region: unknown, rootLimb: unknown)
			if kind == "Reattached" and typeof(targetChar) == "Instance" and targetChar:IsA("Model") then
				local targetModel = targetChar :: Model
				local limbName = if typeof(rootLimb) == "string" then rootLimb else "UpperTorso"
				spawnReattachStitchVfx(targetModel, limbName)
				local limbPart = targetModel:FindFirstChild(limbName)
				local anchor: BasePart? = if limbPart and limbPart:IsA("BasePart")
					then limbPart
					else getTorso(targetModel)
				if anchor then
					SwordAudioClient.PlayLimbReattachSnap(anchor.Position)
				end
			end
		end)
	)

	local function findCarriedPieceModel(localUserIdStr: string): Model?
		local folder = Workspace:FindFirstChild("SeveredLimbDebris")
		if not folder then
			return nil
		end
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute(ATTR.SeveredPieceHeldBy) == localUserIdStr then
				return child
			end
		end
		return nil
	end

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			if destroyed then
				return
			end
			local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
			if pg and not screenGui.Parent then
				screenGui.Parent = pg
			end

			local localChar = localPlayer.Character
			local localTorso = getTorso(localChar)
			local nowServer = Workspace:GetServerTimeNow()
			local cam = Workspace.CurrentCamera
			local useMobileLayout = UiPlatform.IsMobileLayout(lastInputWasTouch)

			local termOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
			local aliveReady = localChar ~= nil and localTorso ~= nil and isCharacterAlive(localChar)
			if termOpen or not aliveReady then
				promptMode = "None"
				promptPiece = nil
				promptOwner = nil
				promptRegion = ""
				cancelReattachHold(termOpen and aliveReady)
				carryBanner.Visible = false
				matchCard.Visible = false
				matchLeader:SetVisible(false)
				actionBtn.Visible = false
				for piece in pieceVisuals do
					destroyPieceVisual(piece)
				end
				return
			end

			local carryRegionAttr = localChar:GetAttribute(ATTR.CarryingLimbRegion)
			local isCarryingLimb = typeof(carryRegionAttr) == "string" and carryRegionAttr ~= ""
			local isBusyOther = localChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
				or localChar:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				or localChar:GetAttribute(ATTR.IsCarrying) == true
				or localChar:GetAttribute(ATTR.FinisherActive) == true

			-- 1. Update floor limb Anatomical Pulse Pins
			local seenPieces: { [Model]: boolean } = {}
			local bestFloorPiece: Model? = nil
			local bestFloorOwner: Model? = nil
			local bestFloorRegion = ""
			local bestFloorDist = REATTACH.PickupRangeStuds + 0.5

			local debrisFolder = Workspace:FindFirstChild("SeveredLimbDebris")
			if debrisFolder and not isBusyOther then
				for _, child in debrisFolder:GetChildren() do
					if not child:IsA("Model") then
						continue
					end
					local heldBy = child:GetAttribute(ATTR.SeveredPieceHeldBy)
					if typeof(heldBy) == "string" and heldBy ~= "" then
						continue
					end
					local regionAttr = child:GetAttribute(ATTR.SeveredPieceRegion)
					if typeof(regionAttr) ~= "string" or REGION_LABELS[regionAttr] == nil then
						continue
					end
					local expAttr = child:GetAttribute(ATTR.SeveredPieceExpiresAt)
					local remainSec = if typeof(expAttr) == "number" then (expAttr - nowServer) else 0.0
					if remainSec <= 0.1 then
						continue
					end
					local ownerChar = readPieceOwner(child)
					if not ownerChar or not isCharacterAlive(ownerChar) then
						continue
					end
					local primary = getPiecePrimary(child)
					if not primary then
						continue
					end
					local horiz, vert = horizontalDistance(primary.Position, localTorso.Position)
					if horiz > REATTACH.BeaconMaxRangeStuds or vert > 16.0 then
						continue
					end

					seenPieces[child] = true
					local vis = pieceVisuals[child]
					if not vis then
						vis = createPieceVisual(child, worldFolder, highlightFolder)
						pieceVisuals[child] = vis
					end

					local isMine = ownerChar == localChar
					local ownerNameAttr = child:GetAttribute(ATTR.SeveredPieceOwnerName)
					local ownerLabel = if isMine
						then "YOUR LIMB"
						elseif typeof(ownerNameAttr) == "string" and ownerNameAttr ~= "" then ownerNameAttr
						else ownerChar.Name
					local closeEligible = (not isCarryingLimb) and horiz <= REATTACH.PickupRangeStuds and vert <= 6.5

					if closeEligible and horiz < bestFloorDist then
						bestFloorDist = horiz
						bestFloorPiece = child
						bestFloorOwner = ownerChar
						bestFloorRegion = regionAttr
					end

					if vis.IsCloseMode ~= closeEligible then
						vis.IsCloseMode = closeEligible
						local targetSize = if closeEligible then UDim2.fromOffset(186, 50) else UDim2.fromOffset(162, 46)
						TweenService:Create(vis.Card, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Size = targetSize,
						}):Play()
					end

					local cardSizeVec = if closeEligible then Vector2.new(186, 50) else Vector2.new(162, 46)
					local anchorPx, targetPos, onScreen = SpatialProjector.ProjectWorldPoint(
						primary.Position + Vector3.new(0, 0.30, 0),
						Vector2.new(26, -52),
						cardSizeVec,
						true
					)
					if onScreen then
						local smoothPos = vis.Spring:Step(targetPos, dt)
						vis.Card.Position = UDim2.fromOffset(math.floor(smoothPos.X + 0.5), math.floor(smoothPos.Y + 0.5))
						vis.Card.Visible = true
						vis.Leader:SetVisible(true)
						vis.Leader:Update(anchorPx, Vector2.new(smoothPos.X, smoothPos.Y + 22), 16)
					else
						vis.Card.Visible = false
						vis.Leader:SetVisible(false)
					end

					local freshFrac = math.clamp(remainSec / math.max(REATTACH.DebrisLifetimeSec, 1.0), 0.0, 1.0)
					vis.TimerFill.Size = UDim2.new(freshFrac, 0, 0, 3)

					if closeEligible and not useMobileLayout then
						vis.KeyBadge.Text = "E"
						vis.KeyIcon.Visible = false
						vis.KeyBadge.BackgroundColor3 = COLOR_EMERALD
						vis.KeyBadge.TextColor3 = COLOR_BG
						vis.TitleLabel.Text = if isMine
							then ("REATTACH " .. REGION_LABELS[regionAttr])
							else ("PICK UP " .. REGION_LABELS[regionAttr])
						vis.SubLabel.Text = if isMine
							then string.format("Hold E (%ds left)", math.ceil(remainSec))
							else string.format("%s | %ds left", ownerLabel, math.ceil(remainSec))
					else
						vis.KeyBadge.Text = ""
						vis.KeyIcon.Visible = true
						vis.KeyBadge.BackgroundColor3 = COLOR_EMERALD_BG
						vis.KeyBadge.TextColor3 = COLOR_EMERALD
						vis.TitleLabel.Text = REGION_LABELS[regionAttr]
						vis.SubLabel.Text = string.format("%dm | %s", math.floor(horiz + 0.5), ownerLabel)
					end
				end
			end

			for piece in pieceVisuals do
				if not seenPieces[piece] then
					destroyPieceVisual(piece)
				end
			end

			-- 2. Resolve Carried Limb HUD, Owner Match Badge, and Active Context Prompt
			promptMode = "None"
			promptPiece = nil
			promptOwner = nil
			promptRegion = ""

			if isCarryingLimb and not isBusyOther then
				local regStr = carryRegionAttr :: string
				local niceName = REGION_SHORT_LABELS[regStr] or regStr
				local ownerNameAttr = localChar:GetAttribute(ATTR.CarryingLimbOwnerName)
				local ownerName = if typeof(ownerNameAttr) == "string" and ownerNameAttr ~= "" then ownerNameAttr else "Owner"
				local expAttr = localChar:GetAttribute(ATTR.CarryingLimbExpiresAt)
				local remainSec = if typeof(expAttr) == "number" then math.max(0, math.ceil(expAttr - nowServer)) else 0

				carryBanner.Visible = true
				carryTitle.Text = "CARRYING: " .. niceName
				carrySub.Text = string.format("Owner: %s | %ds left", ownerName, remainSec)
				dropBtn.Text = if useMobileLayout then "Drop" else "Drop [B]"

				local myPiece = findCarriedPieceModel(tostring(localPlayer.UserId))
				local myOwner = if myPiece then readPieceOwner(myPiece) else nil
				if myPiece and myOwner and isCharacterAlive(myOwner) then
					local isSelf = myOwner == localChar
					local ownerTorso = getTorso(myOwner)
					if isSelf then
						matchCard.Visible = false
						matchLeader:SetVisible(false)
						promptMode = "CarryReattach"
						promptPiece = myPiece
						promptOwner = myOwner
						promptRegion = regStr
					elseif ownerTorso then
						local oh, ov = horizontalDistance(ownerTorso.Position, localTorso.Position)
						matchTitle.Text = "MATCH: MISSING " .. (REGION_LABELS[regStr] or regStr)
						if oh <= REATTACH.AttachRangeStuds and ov <= 6.5 then
							promptMode = "CarryReattach"
							promptPiece = myPiece
							promptOwner = myOwner
							promptRegion = regStr
							matchSub.Text = if useMobileLayout
								then "HOLD REATTACH BUTTON (+35% HP)"
								else "[E] HOLD TO REATTACH (+35% HP)"
							mcStroke.Color = COLOR_GOLD
						else
							matchSub.Text = string.format("Bring %dm closer to reattach", math.floor(oh + 0.5))
							mcStroke.Color = COLOR_EMERALD
						end
						local anchorPx, targetPos, onScreen = SpatialProjector.ProjectWorldPoint(
							ownerTorso.Position + Vector3.new(0, 0.75, 0),
							Vector2.new(30, -58),
							Vector2.new(234, 50),
							true
						)
						if onScreen then
							local smoothPos = matchSpring:Step(targetPos, dt)
							matchCard.Position = UDim2.fromOffset(math.floor(smoothPos.X + 0.5), math.floor(smoothPos.Y + 0.5))
							matchCard.Visible = true
							matchLeader:SetVisible(true)
							matchLeader:SetColor(mcStroke.Color, 0.24)
							matchLeader:Update(anchorPx, Vector2.new(smoothPos.X, smoothPos.Y + 24), 18)
						else
							matchCard.Visible = false
							matchLeader:SetVisible(false)
						end
					else
						matchCard.Visible = false
						matchLeader:SetVisible(false)
					end
				else
					matchCard.Visible = false
					matchLeader:SetVisible(false)
				end
			else
				carryBanner.Visible = false
				matchCard.Visible = false
				matchLeader:SetVisible(false)
				if bestFloorPiece and bestFloorOwner then
					promptPiece = bestFloorPiece
					promptOwner = bestFloorOwner
					promptRegion = bestFloorRegion
					promptMode = if bestFloorOwner == localChar then "FloorSelfReattach" else "FloorPickup"
				end
			end

			-- 3. Show Touch / Self-Reattach Action Button whenever relevant
			local showScreenButton = (promptMode ~= "None") and (useMobileLayout or (promptMode == "CarryReattach" and promptOwner == localChar))
			if showScreenButton then
				actionBtn.Visible = true
				local label = REGION_LABELS[promptRegion] or "LIMB"
				if promptMode == "FloorPickup" then
					abTitle.Text = "PICK UP " .. label
					abSub.Text = "Tap to carry limb"
				elseif promptMode == "FloorSelfReattach" then
					abTitle.Text = "REATTACH OWN " .. label
					abSub.Text = if useMobileLayout then "Hold to stitch (+35% HP)" else "Hold [E] to stitch (+35% HP)"
				else
					abTitle.Text = "REATTACH " .. label
					abSub.Text = if useMobileLayout then "Hold to stitch (+35% HP)" else "Hold [E] to stitch (+35% HP)"
				end
			else
				actionBtn.Visible = false
			end

			-- 4. Step active Reattach Hold progress bar & fire Confirm
			if holdingReattach then
				if promptMode ~= "CarryReattach" and promptMode ~= "FloorSelfReattach" then
					cancelReattachHold(true)
					return
				end
				if holdPiece ~= promptPiece or holdTarget ~= promptOwner then
					cancelReattachHold(true)
					return
				end
				local holdDur = if holdViaTouch
					then REATTACH.MobileHoldSec
					elseif holdIsSelf then REATTACH.SelfAttachHoldSec
					else REATTACH.AttachHoldSec
				local frac = math.clamp((os.clock() - holdStartedAt) / math.max(holdDur, 0.1), 0.0, 1.0)
				abFill.Size = UDim2.fromScale(frac, 1)
				matchHoldFill.Size = UDim2.fromScale(frac, 1)
				if holdPiece and pieceVisuals[holdPiece] then
					pieceVisuals[holdPiece].HoldFill.Size = UDim2.fromScale(frac, 1)
				end

				if frac >= 1.0 then
					local confirmPiece = holdPiece
					local confirmTarget = holdTarget
					local confirmTouch = holdViaTouch
					holdingReattach = false
					holdPiece = nil
					holdTarget = nil
					holdViaTouch = false
					holdIsSelf = false
					resetHoldFills()
					clearLocalReattachAudio()
					remotes.LimbReattach:FireServer("Confirm", confirmPiece, confirmTarget, confirmTouch)
				end
			end
		end)
	)

	local self = {} :: LimbReattachClient

	function self:HasActiveInteractPrompt(): boolean
		return promptMode ~= "None"
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		cancelReattachHold(false)
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		for piece in pieceVisuals do
			destroyPieceVisual(piece)
		end
		highlightFolder:Destroy()
		worldFolder:Destroy()
		screenGui:Destroy()
	end

	return self
end

return LimbReattachClient
