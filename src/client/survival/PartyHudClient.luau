--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local SurvivalShared = Shared:WaitForChild("survival")
local PartyConfig = require(SurvivalShared:WaitForChild("PartyConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local OutlawMarker = require(UiFolder:WaitForChild("OutlawMarker"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

export type PartyMemberInfo = PartyConfig.PartyMemberInfo
export type PartyStateSnapshot = PartyConfig.PartyStateSnapshot
export type PartyInvitePayload = PartyConfig.PartyInvitePayload
export type PartyRejoinOfferPayload = PartyConfig.PartyRejoinOfferPayload

type OutlawBadgeWidget = {
	Gui: BillboardGui,
	BountyLbl: TextLabel,
}

export type PartyHudClient = {
	GetSnapshot: (self: PartyHudClient) -> PartyStateSnapshot,
	GetPendingInvite: (self: PartyHudClient) -> PartyInvitePayload?,
	OnChanged: (self: PartyHudClient, fn: () -> ()) -> () -> (),
	SendInvite: (self: PartyHudClient, targetUserId: number) -> (),
	AcceptInvite: (self: PartyHudClient, inviterUserId: number?) -> (),
	DeclineInvite: (self: PartyHudClient, inviterUserId: number?) -> (),
	LeaveParty: (self: PartyHudClient) -> (),
	KickMember: (self: PartyHudClient, targetUserId: number) -> (),
	RejoinSquad: (self: PartyHudClient) -> (),
	DismissRejoin: (self: PartyHudClient) -> (),
	Destroy: (self: PartyHudClient) -> (),
}

type AllyChevronWidget = {
	Gui: BillboardGui,
	Card: Frame,
	CardStroke: UIStroke,
	AvatarImg: ImageLabel,
	NameLbl: TextLabel,
	StateLbl: TextLabel,
	HpFill: Frame,
	Diamond: Frame,
	FarWrap: Frame,
	FarStroke: UIStroke,
	FarAvatarImg: ImageLabel,
	FarHpFill: Frame,
	DownedHighlight: Highlight?,
}

type EnemyCircleWidget = {
	Gui: BillboardGui,
	Dot: Frame,
}

type RosterRowWidget = {
	Row: Frame,
	AvatarImg: ImageLabel,
	AvatarStroke: UIStroke,
	NameLbl: TextLabel,
	TagLbl: TextLabel,
	HpTrack: Frame,
	HpFill: Frame,
	OfflineLbl: TextLabel,
}

local ATTR = SurvivalTypes.Attributes
local SQUAD_CYAN = Color3.fromRGB(56, 189, 248)
local ENEMY_RED = ShdUiTheme.Colors.CriticalRed
local OFFLINE_GRAY = Color3.fromRGB(122, 134, 148)

local PartyHudClient = {}
local localPlayer = Players.LocalPlayer

-- Cache avatar headshots per UserId so HUD & world markers never re-fetch on heartbeat.
local avatarUrlCache: { [number]: string } = {}
local avatarFetching: { [number]: boolean } = {}

local function applyAvatarThumbnail(img: ImageLabel, userId: number)
	if userId <= 0 then
		img.Image = ""
		return
	end
	local cached = avatarUrlCache[userId]
	if cached then
		img.Image = cached
		return
	end
	if avatarFetching[userId] then
		task.delay(0.6, function()
			if img.Parent and avatarUrlCache[userId] then
				img.Image = avatarUrlCache[userId]
			end
		end)
		return
	end
	avatarFetching[userId] = true
	task.spawn(function()
		local ok, content = pcall(function()
			local url = Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			return url
		end)
		avatarFetching[userId] = false
		if ok and typeof(content) == "string" and content ~= "" then
			avatarUrlCache[userId] = content
			if img.Parent then
				img.Image = content
			end
		end
	end)
end

local function createAllyChevronGui(adornPart: BasePart, playerGui: Instance, displayName: string, userId: number): AllyChevronWidget
	local bill = Instance.new("BillboardGui")
	bill.Name = "ShdSquadChevron"
	bill.Adornee = adornPart
	bill.Size = UDim2.fromOffset(186, 46)
	bill.StudsOffsetWorldSpace = Vector3.new(0, 2.45, 0)
	bill.AlwaysOnTop = true
	bill.LightInfluence = 0
	bill.MaxDistance = 320
	bill.ResetOnSpawn = false
	bill.Parent = playerGui
	CollectionService:AddTag(bill, "ShdWorldBillboard")

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(178, 38)
	card.BackgroundColor3 = Color3.fromRGB(15, 16, 18)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = bill
	local cardStroke = ShdUiTheme.AddStroke(card, SQUAD_CYAN, 1.2, 0.20)
	ShdUiTheme.AddLeftAccent(card, SQUAD_CYAN, 2)

	local avatarWrap = Instance.new("Frame")
	avatarWrap.Position = UDim2.fromOffset(6, 5)
	avatarWrap.Size = UDim2.fromOffset(28, 28)
	avatarWrap.BackgroundColor3 = Color3.fromRGB(24, 25, 27)
	avatarWrap.BorderSizePixel = 0
	avatarWrap.Parent = card
	local avCorner = Instance.new("UICorner")
	avCorner.CornerRadius = UDim.new(0.5, 0)
	avCorner.Parent = avatarWrap
	ShdUiTheme.AddStroke(avatarWrap, SQUAD_CYAN, 1.1, 0.15)

	local avatarImg = Instance.new("ImageLabel")
	avatarImg.Size = UDim2.fromScale(1, 1)
	avatarImg.BackgroundTransparency = 1
	avatarImg.ScaleType = Enum.ScaleType.Crop
	avatarImg.Image = ""
	avatarImg.Parent = avatarWrap
	local avImgCorner = Instance.new("UICorner")
	avImgCorner.CornerRadius = UDim.new(0.5, 0)
	avImgCorner.Parent = avatarImg
	applyAvatarThumbnail(avatarImg, userId)

	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0, 0.5)
	diamond.Position = UDim2.new(0, 40, 0, 12)
	diamond.Size = UDim2.fromOffset(6, 6)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = SQUAD_CYAN
	diamond.BorderSizePixel = 0
	diamond.Parent = card

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.fromOffset(51, 4)
	nameLbl.Size = UDim2.new(1, -56, 0, 16)
	nameLbl.BackgroundTransparency = 1
	nameLbl.FontFace = ShdUiTheme.Fonts.Heavy
	nameLbl.TextSize = 13
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	nameLbl.Text = displayName
	nameLbl.Parent = card

	local barTrack = Instance.new("Frame")
	barTrack.Position = UDim2.fromOffset(40, 25)
	barTrack.Size = UDim2.new(1, -48, 0, 5)
	barTrack.BackgroundColor3 = Color3.fromRGB(28, 29, 31)
	barTrack.BorderSizePixel = 0
	barTrack.Parent = card

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
	hpFill.BorderSizePixel = 0
	hpFill.Parent = barTrack

	local stateLbl = Instance.new("TextLabel")
	stateLbl.AnchorPoint = Vector2.new(1, 0)
	stateLbl.Position = UDim2.new(1, -6, 0, 4)
	stateLbl.Size = UDim2.fromOffset(88, 16)
	stateLbl.BackgroundTransparency = 1
	stateLbl.FontFace = ShdUiTheme.Fonts.Mono
	stateLbl.TextSize = 12
	stateLbl.TextXAlignment = Enum.TextXAlignment.Right
	stateLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	stateLbl.Text = ""
	stateLbl.Visible = false
	stateLbl.Parent = card

	-- Compact far-distance marker: round avatar profile + HP bar underneath (shown beyond 45 studs)
	local farWrap = Instance.new("Frame")
	farWrap.Name = "FarProfileMarker"
	farWrap.AnchorPoint = Vector2.new(0.5, 0.5)
	farWrap.Position = UDim2.fromScale(0.5, 0.5)
	farWrap.Size = UDim2.fromOffset(44, 52)
	farWrap.BackgroundTransparency = 1
	farWrap.Visible = false
	farWrap.Parent = bill

	local farCircle = Instance.new("Frame")
	farCircle.AnchorPoint = Vector2.new(0.5, 0)
	farCircle.Position = UDim2.new(0.5, 0, 0, 0)
	farCircle.Size = UDim2.fromOffset(38, 38)
	farCircle.BackgroundColor3 = Color3.fromRGB(19, 20, 22)
	farCircle.BorderSizePixel = 0
	farCircle.Parent = farWrap
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0.5, 0)
	fc.Parent = farCircle
	local farStroke = ShdUiTheme.AddStroke(farCircle, SQUAD_CYAN, 2.0, 0.08)

	local farAvatarImg = Instance.new("ImageLabel")
	farAvatarImg.Size = UDim2.fromScale(1, 1)
	farAvatarImg.BackgroundTransparency = 1
	farAvatarImg.ScaleType = Enum.ScaleType.Crop
	farAvatarImg.Image = ""
	farAvatarImg.Parent = farCircle
	local fac = Instance.new("UICorner")
	fac.CornerRadius = UDim.new(0.5, 0)
	fac.Parent = farAvatarImg
	applyAvatarThumbnail(farAvatarImg, userId)

	local farTrack = Instance.new("Frame")
	farTrack.AnchorPoint = Vector2.new(0.5, 1)
	farTrack.Position = UDim2.new(0.5, 0, 1, 0)
	farTrack.Size = UDim2.fromOffset(40, 6)
	farTrack.BackgroundColor3 = Color3.fromRGB(23, 24, 26)
	farTrack.BorderSizePixel = 0
	farTrack.Parent = farWrap
	local ftc = Instance.new("UICorner")
	ftc.CornerRadius = UDim.new(0, 0)
	ftc.Parent = farTrack

	local farHpFill = Instance.new("Frame")
	farHpFill.Size = UDim2.fromScale(1, 1)
	farHpFill.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
	farHpFill.BorderSizePixel = 0
	farHpFill.Parent = farTrack
	local fhc = Instance.new("UICorner")
	fhc.CornerRadius = UDim.new(0, 0)
	fhc.Parent = farHpFill

	return {
		Gui = bill,
		Card = card,
		CardStroke = cardStroke,
		AvatarImg = avatarImg,
		NameLbl = nameLbl,
		StateLbl = stateLbl,
		HpFill = hpFill,
		Diamond = diamond,
		FarWrap = farWrap,
		FarStroke = farStroke,
		FarAvatarImg = farAvatarImg,
		FarHpFill = farHpFill,
		DownedHighlight = nil,
	}
end

-- Uniform red circle marker for all non-squad / enemy-squad players (1 single visual type).
local function createEnemyCircleGui(adornPart: BasePart, playerGui: Instance): EnemyCircleWidget
	local bill = Instance.new("BillboardGui")
	bill.Name = "ShdEnemyCircleMarker"
	bill.Adornee = adornPart
	bill.Size = UDim2.fromOffset(22, 22)
	bill.StudsOffsetWorldSpace = Vector3.new(0, 2.35, 0)
	bill.AlwaysOnTop = true
	bill.LightInfluence = 0
	bill.MaxDistance = PartyConfig.EnemyWorldMarkerMaxDist
	bill.ResetOnSpawn = false
	bill.Parent = playerGui
	CollectionService:AddTag(bill, "ShdWorldBillboard")

	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(18, 18)
	ring.BackgroundColor3 = ENEMY_RED
	ring.BackgroundTransparency = 0.72
	ring.BorderSizePixel = 0
	ring.Parent = bill
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	ShdUiTheme.AddStroke(ring, ENEMY_RED, 1.5, 0.12)

	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(10, 10)
	dot.BackgroundColor3 = ENEMY_RED
	dot.BorderSizePixel = 0
	dot.Parent = ring
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(0.5, 0)
	dotCorner.Parent = dot
	ShdUiTheme.AddStroke(dot, Color3.fromRGB(255, 210, 210), 1.0, 0.35)

	return {
		Gui = bill,
		Dot = dot,
	}
end

-- Sits above the ally card so a squadmate with a bounty shows both
local function createOutlawBadge(adornPart: BasePart, playerGui: Instance): OutlawBadgeWidget
	local bill = Instance.new("BillboardGui")
	bill.Name = "ShdOutlawBadge"
	bill.Adornee = adornPart
	bill.Size = UDim2.fromOffset(140, 56)
	bill.StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0)
	bill.AlwaysOnTop = true
	bill.LightInfluence = 0
	bill.MaxDistance = PartyConfig.EnemyWorldMarkerMaxDist
	bill.ResetOnSpawn = false
	bill.Parent = playerGui
	CollectionService:AddTag(bill, "ShdWorldBillboard")

	local icon = OutlawMarker.CreateIcon(bill, 30, 1)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 2)

	local bountyLbl = Instance.new("TextLabel")
	bountyLbl.BackgroundTransparency = 1
	bountyLbl.Position = UDim2.fromOffset(0, 36)
	bountyLbl.Size = UDim2.new(1, 0, 0, 18)
	bountyLbl.FontFace = ShdUiTheme.Fonts.Bold
	bountyLbl.TextSize = 15
	bountyLbl.TextColor3 = ShdUiTheme.Colors.AmberWarning
	bountyLbl.Parent = bill
	ShdUiTheme.StyleWorldText(bountyLbl, 0.1)

	return { Gui = bill, BountyLbl = bountyLbl }
end

local function findPlayerByUserId(userId: number): Player?
	for _, plr in Players:GetPlayers() do
		if plr.UserId == userId then
			return plr
		end
	end
	return nil
end

function PartyHudClient.new(remotesFolder: Instance): PartyHudClient
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local partyAction, partySync = PartyConfig.WaitForRemotes(remotesFolder, 10.0)
	local connections: { RBXScriptConnection } = {}
	local listeners: { () -> () } = {}
	local chevronsByModel: { [Model]: AllyChevronWidget } = {}
	local enemyCirclesByModel: { [Model]: EnemyCircleWidget } = {}
	local outlawBadgesByModel: { [Model]: OutlawBadgeWidget } = {}
	local rosterRows: { RosterRowWidget } = {}
	local destroyed = false

	local currentSnapshot: PartyStateSnapshot = {
		PartyId = "",
		LeaderUserId = 0,
		Members = {},
	}
	local activeInvite: PartyInvitePayload? = nil
	local inviteExpiresClock = 0.0
	local activeRejoinOffer: PartyRejoinOfferPayload? = nil

	local function notifyListeners()
		for _, fn in listeners do
			task.spawn(fn)
		end
	end

	local isMobile = UiPlatform.IsMobileLayout()
	local safeTopY = ShdUiTheme.GetSafeTopInsetY()

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ShdPartyInviteGui"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 22
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	-- =====================================================================
	-- 1. SHD IN-SQUAD ROSTER PANEL (with Player Profile Photos + OFFLINE)
	-- =====================================================================
	-- A phone shows portraits with a health bar under the minimap. Names are in the Squad tab and over their heads.
	local PHONE_CHIP_W = 28
	local PHONE_CHIP_GAP = 2
	local rosterW = 236
	local rosterPanel = Instance.new("Frame")
	rosterPanel.Name = "ShdSquadRosterPanel"
	rosterPanel.AnchorPoint = Vector2.new(0, 0)
	rosterPanel.Position = UDim2.fromOffset(16, safeTopY + 88)
	rosterPanel.Size = UDim2.fromOffset(rosterW, 34)
	rosterPanel.BackgroundColor3 = Color3.fromRGB(13, 14, 16)
	rosterPanel.BackgroundTransparency = 0.08
	rosterPanel.BorderSizePixel = 0
	rosterPanel.Visible = false
	rosterPanel.Parent = screenGui
	if isMobile then
		rosterPanel.BackgroundTransparency = 1
		MobileHudLayout.PlaceUnderMinimap(rosterPanel, 18)
	else
		ShdUiTheme.AddStroke(rosterPanel, SQUAD_CYAN, 1.3, 0.22)
		ShdUiTheme.AddLeftAccent(rosterPanel, SQUAD_CYAN, 3)
	end

	local rosterHeader = Instance.new("Frame")
	rosterHeader.Position = UDim2.fromOffset(0, 0)
	rosterHeader.Size = UDim2.new(1, 0, 0, 26)
	rosterHeader.BackgroundColor3 = Color3.fromRGB(20, 21, 23)
	rosterHeader.BackgroundTransparency = 0.25
	rosterHeader.BorderSizePixel = 0
	rosterHeader.Visible = not isMobile
	rosterHeader.Parent = rosterPanel

	local squadDot = Instance.new("Frame")
	squadDot.AnchorPoint = Vector2.new(0, 0.5)
	squadDot.Position = UDim2.new(0, 10, 0.5, 0)
	squadDot.Size = UDim2.fromOffset(7, 7)
	squadDot.Rotation = 45
	squadDot.BackgroundColor3 = SQUAD_CYAN
	squadDot.BorderSizePixel = 0
	squadDot.Parent = rosterHeader

	local rosterTitleLbl = Instance.new("TextLabel")
	rosterTitleLbl.Position = UDim2.fromOffset(24, 0)
	rosterTitleLbl.Size = UDim2.new(1, -74, 1, 0)
	rosterTitleLbl.BackgroundTransparency = 1
	rosterTitleLbl.FontFace = ShdUiTheme.Fonts.Mono
	rosterTitleLbl.TextSize = 12
	rosterTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	rosterTitleLbl.TextColor3 = SQUAD_CYAN
	rosterTitleLbl.Text = "IN SQUAD"
	rosterTitleLbl.Parent = rosterHeader

	local rosterCountLbl = Instance.new("TextLabel")
	rosterCountLbl.AnchorPoint = Vector2.new(1, 0)
	rosterCountLbl.Position = UDim2.new(1, -8, 0, 0)
	rosterCountLbl.Size = UDim2.fromOffset(56, 26)
	rosterCountLbl.BackgroundTransparency = 1
	rosterCountLbl.FontFace = ShdUiTheme.Fonts.Mono
	rosterCountLbl.TextSize = 12
	rosterCountLbl.TextXAlignment = Enum.TextXAlignment.Right
	rosterCountLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	rosterCountLbl.Text = "0/4"
	rosterCountLbl.Parent = rosterHeader

	local rosterList = Instance.new("Frame")
	rosterList.Position = if isMobile then UDim2.fromOffset(0, 0) else UDim2.fromOffset(8, 30)
	rosterList.Size = UDim2.new(1, if isMobile then 0 else -16, 0, 0)
	rosterList.BackgroundTransparency = 1
	rosterList.Parent = rosterPanel

	local rowH = 40
	local rowGap = 4
	for i = 1, PartyConfig.MaxMembers do
		local row = Instance.new("Frame")
		row.Name = "SquadRow_" .. tostring(i)
		row.Position = UDim2.fromOffset(0, (i - 1) * (rowH + rowGap))
		row.Size = UDim2.new(1, 0, 0, rowH)
		row.BackgroundColor3 = Color3.fromRGB(18, 19, 21)
		row.BackgroundTransparency = 0.22
		row.BorderSizePixel = 0
		row.Visible = false
		row.Parent = rosterList
		ShdUiTheme.AddStroke(row, ShdUiTheme.Colors.Hairline, 1, 0.35)

		local avFrame = Instance.new("Frame")
		avFrame.Position = UDim2.fromOffset(6, 5)
		avFrame.Size = UDim2.fromOffset(30, 30)
		avFrame.BackgroundColor3 = Color3.fromRGB(26, 27, 29)
		avFrame.BorderSizePixel = 0
		avFrame.Parent = row
		local avCorner = Instance.new("UICorner")
		avCorner.CornerRadius = UDim.new(0.5, 0)
		avCorner.Parent = avFrame
		local avStroke = ShdUiTheme.AddStroke(avFrame, SQUAD_CYAN, 1.2, 0.15)

		local avImg = Instance.new("ImageLabel")
		avImg.Size = UDim2.fromScale(1, 1)
		avImg.BackgroundTransparency = 1
		avImg.ScaleType = Enum.ScaleType.Crop
		avImg.Image = ""
		avImg.Parent = avFrame
		local avImgCorner = Instance.new("UICorner")
		avImgCorner.CornerRadius = UDim.new(0.5, 0)
		avImgCorner.Parent = avImg

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(42, 4)
		nameLbl.Size = UDim2.new(1, -92, 0, 17)
		nameLbl.BackgroundTransparency = 1
		nameLbl.FontFace = ShdUiTheme.Fonts.Heavy
		nameLbl.TextSize = 14
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		nameLbl.Text = ""
		nameLbl.Parent = row

		local tagLbl = Instance.new("TextLabel")
		tagLbl.AnchorPoint = Vector2.new(1, 0)
		tagLbl.Position = UDim2.new(1, -6, 0, 5)
		tagLbl.Size = UDim2.fromOffset(42, 15)
		tagLbl.BackgroundTransparency = 1
		tagLbl.FontFace = ShdUiTheme.Fonts.Mono
		tagLbl.TextSize = 12
		tagLbl.TextXAlignment = Enum.TextXAlignment.Right
		tagLbl.TextColor3 = SQUAD_CYAN
		tagLbl.Text = ""
		tagLbl.Parent = row

		local hpTrack = Instance.new("Frame")
		hpTrack.Position = UDim2.fromOffset(42, 26)
		hpTrack.Size = UDim2.new(1, -50, 0, 5)
		hpTrack.BackgroundColor3 = Color3.fromRGB(28, 29, 31)
		hpTrack.BorderSizePixel = 0
		hpTrack.Parent = row

		local hpFill = Instance.new("Frame")
		hpFill.Size = UDim2.fromScale(1, 1)
		hpFill.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
		hpFill.BorderSizePixel = 0
		hpFill.Parent = hpTrack

		local offlineLbl = Instance.new("TextLabel")
		offlineLbl.Position = UDim2.fromOffset(42, 21)
		offlineLbl.Size = UDim2.new(1, -50, 0, 14)
		offlineLbl.BackgroundTransparency = 1
		offlineLbl.FontFace = ShdUiTheme.Fonts.Mono
		offlineLbl.TextSize = 12
		offlineLbl.TextXAlignment = Enum.TextXAlignment.Left
		offlineLbl.TextColor3 = OFFLINE_GRAY
		offlineLbl.Text = "OFFLINE - SAVED IN SQUAD"
		offlineLbl.Visible = false
		offlineLbl.Parent = row

		if isMobile then
			row.Position = UDim2.fromOffset((i - 1) * (PHONE_CHIP_W + PHONE_CHIP_GAP), 0)
			row.Size = UDim2.fromOffset(PHONE_CHIP_W, 36)
			avFrame.Position = UDim2.fromOffset(2, 2)
			avFrame.Size = UDim2.fromOffset(24, 24)
			hpTrack.Position = UDim2.fromOffset(2, 29)
			hpTrack.Size = UDim2.new(1, -4, 0, 5)
			nameLbl.Visible = false
			tagLbl.Visible = false
			offlineLbl.Position = UDim2.fromOffset(0, 24)
			offlineLbl.Size = UDim2.new(1, 0, 0, 12)
			offlineLbl.TextXAlignment = Enum.TextXAlignment.Center
			offlineLbl.Text = "Off"
		end

		table.insert(rosterRows, {
			Row = row,
			AvatarImg = avImg,
			AvatarStroke = avStroke,
			NameLbl = nameLbl,
			TagLbl = tagLbl,
			HpTrack = hpTrack,
			HpFill = hpFill,
			OfflineLbl = offlineLbl,
		})
	end

	-- =====================================================================
	-- 2. INCOMING SQUAD INVITE BANNER (44px tap targets)
	-- =====================================================================
	local banner = Instance.new("Frame")
	banner.Name = "IncomingPartyInviteBanner"
	banner.AnchorPoint = Vector2.new(1, 0)
	banner.Position = UDim2.new(1, -14, 0, safeTopY + 230)
	banner.Size = UDim2.fromOffset(252, 96)
	banner.BackgroundColor3 = Color3.fromRGB(13, 14, 16)
	banner.BackgroundTransparency = 0.04
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.Parent = screenGui
	ShdUiTheme.AddStroke(banner, SQUAD_CYAN, 1.4, 0.14)
	ShdUiTheme.AddLeftAccent(banner, SQUAD_CYAN, 3)

	if isMobile then
		banner.Size = UDim2.fromOffset(252, 78)
		MobileHudLayout.PlaceBanner(banner, MobileHudLayout.BannerRow2, 252)
	end

	local invTitle = Instance.new("TextLabel")
	invTitle.Position = UDim2.fromOffset(12, 6)
	invTitle.Size = UDim2.new(1, -20, 0, 18)
	invTitle.BackgroundTransparency = 1
	invTitle.FontFace = ShdUiTheme.Fonts.Mono
	invTitle.TextSize = 13
	invTitle.TextXAlignment = Enum.TextXAlignment.Left
	invTitle.TextColor3 = SQUAD_CYAN
	invTitle.Text = "SQUAD INVITE"
	invTitle.Visible = not isMobile
	invTitle.Parent = banner

	local invFromLbl = Instance.new("TextLabel")
	invFromLbl.Position = UDim2.fromOffset(12, if isMobile then 6 else 24)
	invFromLbl.Size = UDim2.new(1, -20, 0, 18)
	invFromLbl.BackgroundTransparency = 1
	invFromLbl.FontFace = ShdUiTheme.Fonts.Heavy
	invFromLbl.TextSize = 14
	invFromLbl.TextXAlignment = Enum.TextXAlignment.Left
	invFromLbl.TextTruncate = Enum.TextTruncate.AtEnd
	invFromLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	invFromLbl.Text = ""
	invFromLbl.Parent = banner

	local acceptBtn = Instance.new("TextButton")
	acceptBtn.Name = "AcceptPartyInviteBtn"
	acceptBtn.Position = UDim2.new(0, 10, 1, -50)
	acceptBtn.Size = UDim2.new(0.5, -14, 0, 44)
	acceptBtn.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
	acceptBtn.BorderSizePixel = 0
	acceptBtn.FontFace = ShdUiTheme.Fonts.Heavy
	acceptBtn.TextSize = 14
	acceptBtn.TextColor3 = Color3.fromRGB(12, 13, 15)
	acceptBtn.Text = "ACCEPT"
	acceptBtn.AutoButtonColor = true
	acceptBtn.Parent = banner

	local declineBtn = Instance.new("TextButton")
	declineBtn.Name = "DeclinePartyInviteBtn"
	declineBtn.Position = UDim2.new(0.5, 4, 1, -50)
	declineBtn.Size = UDim2.new(0.5, -14, 0, 44)
	declineBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	declineBtn.BorderSizePixel = 0
	declineBtn.FontFace = ShdUiTheme.Fonts.Heavy
	declineBtn.TextSize = 14
	declineBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	declineBtn.Text = "DECLINE"
	declineBtn.AutoButtonColor = true
	declineBtn.Parent = banner
	ShdUiTheme.AddStroke(declineBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

	-- =====================================================================
	-- 3. CROSS-SERVER REJOIN SQUAD BANNER (DC reconnect to active team)
	-- =====================================================================
	local rejoinBanner = Instance.new("Frame")
	rejoinBanner.Name = "RejoinSquadBanner"
	rejoinBanner.AnchorPoint = Vector2.new(1, 0)
	rejoinBanner.Position = UDim2.new(1, -14, 0, safeTopY + 334)
	rejoinBanner.Size = UDim2.fromOffset(252, 96)
	rejoinBanner.BackgroundColor3 = Color3.fromRGB(13, 14, 16)
	rejoinBanner.BackgroundTransparency = 0.04
	rejoinBanner.BorderSizePixel = 0
	rejoinBanner.Visible = false
	rejoinBanner.Parent = screenGui
	ShdUiTheme.AddStroke(rejoinBanner, ShdUiTheme.Colors.SignalOrange, 1.4, 0.14)
	ShdUiTheme.AddLeftAccent(rejoinBanner, ShdUiTheme.Colors.SignalOrange, 3)

	if isMobile then
		rejoinBanner.Size = UDim2.fromOffset(252, 78)
		MobileHudLayout.PlaceBanner(rejoinBanner, MobileHudLayout.BannerRow2, 252)
	end

	local rejoinTitle = Instance.new("TextLabel")
	rejoinTitle.Position = UDim2.fromOffset(12, 6)
	rejoinTitle.Size = UDim2.new(1, -20, 0, 18)
	rejoinTitle.BackgroundTransparency = 1
	rejoinTitle.FontFace = ShdUiTheme.Fonts.Mono
	rejoinTitle.TextSize = 13
	rejoinTitle.TextXAlignment = Enum.TextXAlignment.Left
	rejoinTitle.TextColor3 = ShdUiTheme.Colors.SignalOrange
	rejoinTitle.Text = "YOUR SQUAD IS STILL PLAYING"
	rejoinTitle.Visible = not isMobile
	rejoinTitle.Parent = rejoinBanner

	local rejoinSubLbl = Instance.new("TextLabel")
	rejoinSubLbl.Position = UDim2.fromOffset(12, if isMobile then 6 else 24)
	rejoinSubLbl.Size = UDim2.new(1, -20, 0, 18)
	rejoinSubLbl.BackgroundTransparency = 1
	rejoinSubLbl.FontFace = ShdUiTheme.Fonts.Heavy
	rejoinSubLbl.TextSize = 14
	rejoinSubLbl.TextXAlignment = Enum.TextXAlignment.Left
	rejoinSubLbl.TextTruncate = Enum.TextTruncate.AtEnd
	rejoinSubLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	rejoinSubLbl.Text = ""
	rejoinSubLbl.Parent = rejoinBanner

	local rejoinBtn = Instance.new("TextButton")
	rejoinBtn.Name = "RejoinSquadBtn"
	rejoinBtn.Position = UDim2.new(0, 10, 1, -50)
	rejoinBtn.Size = UDim2.new(0.5, -14, 0, 44)
	rejoinBtn.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
	rejoinBtn.BorderSizePixel = 0
	rejoinBtn.FontFace = ShdUiTheme.Fonts.Heavy
	rejoinBtn.TextSize = 14
	rejoinBtn.TextColor3 = Color3.fromRGB(12, 13, 15)
	rejoinBtn.Text = "REJOIN"
	rejoinBtn.AutoButtonColor = true
	rejoinBtn.Parent = rejoinBanner

	local dismissRejoinBtn = Instance.new("TextButton")
	dismissRejoinBtn.Name = "DismissRejoinBtn"
	dismissRejoinBtn.Position = UDim2.new(0.5, 4, 1, -50)
	dismissRejoinBtn.Size = UDim2.new(0.5, -14, 0, 44)
	dismissRejoinBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	dismissRejoinBtn.BorderSizePixel = 0
	dismissRejoinBtn.FontFace = ShdUiTheme.Fonts.Heavy
	dismissRejoinBtn.TextSize = 14
	dismissRejoinBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	dismissRejoinBtn.Text = "DISMISS"
	dismissRejoinBtn.AutoButtonColor = true
	dismissRejoinBtn.Parent = rejoinBanner
	ShdUiTheme.AddStroke(dismissRejoinBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

	-- Phone only: top row when it is free, one row lower under a boss bar, never over the guard pads
	local function placePhoneBanner(target: Frame)
		if not isMobile then
			return
		end
		local row = if localPlayer:GetAttribute("ShdBossBarVisible") == true then MobileHudLayout.BannerRow2 else 0
		target.Position = UDim2.fromOffset(target.Position.X.Offset, MobileHudLayout.GetTop() + row)
		if localPlayer:GetAttribute("ShdDuelHudActive") == true then
			target.Visible = false
		end
		localPlayer:SetAttribute("ShdSquadBannerVisible", banner.Visible or rejoinBanner.Visible)
	end

	local function refreshInviteBanner()
		if activeInvite and os.clock() < inviteExpiresClock then
			invFromLbl.Text = string.format(
				if isMobile then "Invite from %s (%d/%d)" else "%s (%d/%d)",
				activeInvite.InviterDisplayName,
				activeInvite.MemberCount,
				PartyConfig.MaxMembers
			)
			banner.Visible = localPlayer:GetAttribute("ShdTerminalOpen") ~= true
		else
			activeInvite = nil
			banner.Visible = false
		end
		placePhoneBanner(banner)
	end

	local function refreshRejoinBanner()
		if activeRejoinOffer and currentSnapshot.PartyId == "" then
			rejoinSubLbl.Text = string.format(
				"%s's Squad (%d/%d online)",
				activeRejoinOffer.LeaderDisplayName,
				activeRejoinOffer.OnlineCount,
				activeRejoinOffer.TotalCount
			)
			rejoinBanner.Visible = localPlayer:GetAttribute("ShdTerminalOpen") ~= true and not (isMobile and banner.Visible)
		else
			rejoinBanner.Visible = false
		end
		placePhoneBanner(rejoinBanner)
	end

	local function refreshSquadRoster()
		local terminalOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
		local members = currentSnapshot.Members
		if isMobile then
			-- Own health is in the dock already, so the three portraits fit under the minimap
			local mates = {}
			for _, m in members do
				if m.UserId ~= localPlayer.UserId then
					table.insert(mates, m)
				end
			end
			members = mates
		end
		if terminalOpen or currentSnapshot.PartyId == "" or #members == 0 then
			rosterPanel.Visible = false
			return
		end

		local onlineCount = 0
		for _, m in members do
			if m.IsOnline then
				onlineCount += 1
			end
		end
		rosterTitleLbl.Text = "IN SQUAD"
		rosterCountLbl.Text = string.format("%d/%d ON", onlineCount, #members)

		local count = math.min(#members, #rosterRows)
		rosterPanel.Size = if isMobile
			then UDim2.fromOffset(count * (PHONE_CHIP_W + PHONE_CHIP_GAP), 36)
			else UDim2.fromOffset(rosterW, 34 + count * rowH + math.max(0, count - 1) * rowGap + 6)
		rosterList.Size = UDim2.new(1, -16, 0, count * rowH + math.max(0, count - 1) * rowGap)
		rosterPanel.Visible = true

		for i = 1, #rosterRows do
			local rw = rosterRows[i]
			local m = members[i]
			if not m then
				rw.Row.Visible = false
			else
				rw.Row.Visible = true
				applyAvatarThumbnail(rw.AvatarImg, m.UserId)
				rw.NameLbl.Text = m.DisplayName

				if m.IsOnline then
					rw.Row.BackgroundTransparency = 0.22
					rw.AvatarImg.ImageTransparency = 0.0
					rw.AvatarStroke.Color = SQUAD_CYAN
					rw.NameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
					rw.TagLbl.Text = if m.IsLeader then "LDR" elseif m.UserId == localPlayer.UserId then "YOU" else "ON"
					rw.TagLbl.TextColor3 = if m.IsLeader then ShdUiTheme.Colors.SignalOrange else SQUAD_CYAN
					rw.HpTrack.Visible = true
					rw.OfflineLbl.Visible = false

					local plr = findPlayerByUserId(m.UserId)
					local ch = if plr then plr.Character else nil
					local ratio = 1.0
					local isDowned = false
					if ch then
						local ratioAttr = ch:GetAttribute(LimbConfig.VitalityRatioAttribute)
						local hum = ch:FindFirstChildOfClass("Humanoid")
						if typeof(ratioAttr) == "number" and ratioAttr == ratioAttr then
							ratio = math.clamp(ratioAttr, 0.0, 1.0)
						elseif hum and hum.MaxHealth > 0 then
							ratio = math.clamp(hum.Health / hum.MaxHealth, 0.0, 1.0)
						end
						local downedState = ch:GetAttribute(ATTR.DownedState)
						isDowned = (typeof(downedState) == "string" and downedState ~= "" and downedState ~= "None")
							or ch:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
					end
					rw.HpFill.Size = UDim2.fromScale(ratio, 1)
					rw.HpFill.BackgroundColor3 = if isDowned
						then ShdUiTheme.Colors.CriticalRed
						elseif ratio < 0.35 then ShdUiTheme.Colors.SignalOrange
						else ShdUiTheme.Colors.SafeEmerald
				else
					-- Disconnected teammate stays in persistent squad roster clearly marked OFFLINE.
					rw.Row.BackgroundTransparency = 0.45
					rw.AvatarImg.ImageTransparency = 0.55
					rw.AvatarStroke.Color = OFFLINE_GRAY
					rw.NameLbl.TextColor3 = OFFLINE_GRAY
					rw.TagLbl.Text = "OFF"
					rw.TagLbl.TextColor3 = OFFLINE_GRAY
					rw.HpTrack.Visible = false
					rw.OfflineLbl.Visible = true
				end
			end
		end
	end

	local function clearAllWorldMarkers()
		for m, w in chevronsByModel do
			if w.DownedHighlight then
				w.DownedHighlight:Destroy()
				w.DownedHighlight = nil
			end
			if w.Gui.Parent then
				w.Gui:Destroy()
			end
			chevronsByModel[m] = nil
		end
		for m, w in enemyCirclesByModel do
			if w.Gui.Parent then
				w.Gui:Destroy()
			end
			enemyCirclesByModel[m] = nil
		end
		for m, w in outlawBadgesByModel do
			w.Gui:Destroy()
			outlawBadgesByModel[m] = nil
		end
	end

	local function refreshWorldMarkers()
		local localChar = localPlayer.Character
		if localPlayer:GetAttribute("ShdTerminalOpen") == true then
			clearAllWorldMarkers()
			return
		end

		local myParty = RigUtils.GetCharacterPartyId(localChar)
		local myRoot = if localChar then localChar:FindFirstChild("HumanoidRootPart") else nil
		local myPos = if myRoot and myRoot:IsA("BasePart") then myRoot.Position else nil

		local desiredAllies: { [Model]: { Name: string, UserId: number } } = {}
		local desiredEnemies: { [Model]: boolean } = {}
		local desiredOutlaws: { [Model]: number } = {}

		for _, plr in Players:GetPlayers() do
			if plr ~= localPlayer and plr.Character and plr.Character:IsDescendantOf(Workspace) then
				local ch = plr.Character
				local hum = ch:FindFirstChildOfClass("Humanoid")
				if not hum or hum.Health > 0 then
					local otherParty = RigUtils.GetCharacterPartyId(ch)
					local bounty = OutlawMarker.GetBounty(plr)
					if bounty then
						desiredOutlaws[ch] = bounty
					end
					if myParty ~= nil and myParty ~= "" and otherParty == myParty then
						desiredAllies[ch] = { Name = plr.DisplayName, UserId = plr.UserId }
					elseif not bounty then
						local otherRoot = ch:FindFirstChild("HumanoidRootPart")
						if myPos and otherRoot and otherRoot:IsA("BasePart") then
							if (otherRoot.Position - myPos).Magnitude <= PartyConfig.EnemyWorldMarkerMaxDist then
								desiredEnemies[ch] = true
							end
						end
					end
				end
			end
		end

		if myParty and myParty ~= "" then
			for _, tagged in CollectionService:GetTagged("ShdSyntheticPartyRig") do
				if tagged:IsA("Model") and tagged ~= localChar and not desiredAllies[tagged] and tagged:IsDescendantOf(Workspace) then
					if tagged:GetAttribute(PartyConfig.PartyIdAttribute) == myParty then
						desiredAllies[tagged] = { Name = tagged.Name, UserId = 0 }
					end
				end
			end
		end

		-- Prune stale ally markers
		for m, w in chevronsByModel do
			if not desiredAllies[m] or not m.Parent then
				if w.DownedHighlight then
					w.DownedHighlight:Destroy()
					w.DownedHighlight = nil
				end
				if w.Gui.Parent then
					w.Gui:Destroy()
				end
				chevronsByModel[m] = nil
			end
		end

		for m, w in outlawBadgesByModel do
			if not desiredOutlaws[m] or not m.Parent then
				w.Gui:Destroy()
				outlawBadgesByModel[m] = nil
			end
		end
		for model, bounty in desiredOutlaws do
			local head = model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model.PrimaryPart
			if head and head:IsA("BasePart") then
				local w = outlawBadgesByModel[model]
				if not w then
					w = createOutlawBadge(head, playerGui)
					outlawBadgesByModel[model] = w
				end
				w.Gui.Adornee = head
				w.BountyLbl.Text = string.format("%d Gold", bounty)
			end
		end

		-- Prune stale enemy red-circle markers
		for m, w in enemyCirclesByModel do
			if not desiredEnemies[m] or not m.Parent then
				if w.Gui.Parent then
					w.Gui:Destroy()
				end
				enemyCirclesByModel[m] = nil
			end
		end

		-- Update ally markers (Cyan SHD card + Avatar + HP)
		for model, info in desiredAllies do
			local head = model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model.PrimaryPart
			if head and head:IsA("BasePart") then
				local w = chevronsByModel[model]
				if not w then
					w = createAllyChevronGui(head, playerGui, info.Name, info.UserId)
					chevronsByModel[model] = w
				elseif w.Gui.Adornee ~= head then
					w.Gui.Adornee = head
				end

				local ratioAttr = model:GetAttribute(LimbConfig.VitalityRatioAttribute)
				local hum = model:FindFirstChildOfClass("Humanoid")
				local ratio = if typeof(ratioAttr) == "number" and ratioAttr == ratioAttr
					then math.clamp(ratioAttr, 0.0, 1.0)
					elseif hum and hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0.0, 1.0)
					else 1.0
				w.HpFill.Size = UDim2.fromScale(ratio, 1)
				w.FarHpFill.Size = UDim2.fromScale(ratio, 1)

				-- Switch to compact round profile + HP bar when squadmate is far away (> 45 studs)
				local distToAlly = if myPos then (head.Position - myPos).Magnitude else 0.0
				local useFarMode = distToAlly > 45.0
				w.Card.Visible = not useFarMode
				w.FarWrap.Visible = useFarMode
				w.Gui.Size = if useFarMode then UDim2.fromOffset(52, 60) else UDim2.fromOffset(186, 46)

				local downedState = model:GetAttribute(ATTR.DownedState)
				local isDowned = (typeof(downedState) == "string" and downedState ~= "" and downedState ~= "None")
					or model:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				if isDowned then
					w.HpFill.BackgroundColor3 = ENEMY_RED
					w.FarHpFill.BackgroundColor3 = ENEMY_RED
					w.CardStroke.Color = ENEMY_RED
					w.FarStroke.Color = ENEMY_RED
					w.Diamond.BackgroundColor3 = ENEMY_RED
					w.StateLbl.TextColor3 = ENEMY_RED
					w.StateLbl.Text = "DOWNED"
					w.StateLbl.Visible = true
					w.NameLbl.Size = UDim2.new(1, -116, 0, 16)
					if not w.DownedHighlight or not w.DownedHighlight.Parent then
						local hl = Instance.new("Highlight")
						hl.Name = "ShdDownedAllyRedHighlight"
						hl.Adornee = model
						hl.FillColor = ENEMY_RED
						hl.FillTransparency = 0.68
						hl.OutlineColor = ENEMY_RED
						hl.OutlineTransparency = 0.05
						hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						hl.Parent = model
						w.DownedHighlight = hl
					end
				else
					local hpCol = if ratio < 0.35
						then ShdUiTheme.Colors.SignalOrange
						else ShdUiTheme.Colors.SafeEmerald
					w.HpFill.BackgroundColor3 = hpCol
					w.FarHpFill.BackgroundColor3 = hpCol
					w.CardStroke.Color = SQUAD_CYAN
					w.FarStroke.Color = SQUAD_CYAN
					w.Diamond.BackgroundColor3 = SQUAD_CYAN
					w.StateLbl.Visible = false
					w.NameLbl.Size = UDim2.new(1, -56, 0, 16)
					if w.DownedHighlight then
						w.DownedHighlight:Destroy()
						w.DownedHighlight = nil
					end
				end
			end
		end

		-- Update uniform enemy red-circle markers
		for model in desiredEnemies do
			local head = model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model.PrimaryPart
			if head and head:IsA("BasePart") then
				local w = enemyCirclesByModel[model]
				if not w then
					w = createEnemyCircleGui(head, playerGui)
					enemyCirclesByModel[model] = w
				elseif w.Gui.Adornee ~= head then
					w.Gui.Adornee = head
				end
			end
		end
	end

	local self = {} :: PartyHudClient

	function self:GetSnapshot(): PartyStateSnapshot
		return currentSnapshot
	end

	function self:GetPendingInvite(): PartyInvitePayload?
		if activeInvite and os.clock() < inviteExpiresClock then
			return activeInvite
		end
		return nil
	end

	function self:OnChanged(fn: () -> ()): () -> ()
		table.insert(listeners, fn)
		return function()
			local idx = table.find(listeners, fn)
			if idx then
				table.remove(listeners, idx)
			end
		end
	end

	function self:SendInvite(targetUserId: number)
		if partyAction then
			partyAction:FireServer("Invite", targetUserId)
		end
	end

	function self:AcceptInvite(inviterUserId: number?)
		local uid = inviterUserId or (if activeInvite then activeInvite.InviterUserId else nil)
		activeInvite = nil
		refreshInviteBanner()
		if partyAction and uid then
			partyAction:FireServer("Accept", uid)
		end
		notifyListeners()
	end

	function self:DeclineInvite(inviterUserId: number?)
		local uid = inviterUserId or (if activeInvite then activeInvite.InviterUserId else nil)
		activeInvite = nil
		refreshInviteBanner()
		if partyAction and uid then
			partyAction:FireServer("Decline", uid)
		end
		notifyListeners()
	end

	function self:LeaveParty()
		if partyAction then
			partyAction:FireServer("Leave")
		end
	end

	function self:KickMember(targetUserId: number)
		if partyAction then
			partyAction:FireServer("Kick", targetUserId)
		end
	end

	function self:RejoinSquad()
		activeRejoinOffer = nil
		refreshRejoinBanner()
		if partyAction then
			partyAction:FireServer("RejoinSquad")
		end
	end

	function self:DismissRejoin()
		activeRejoinOffer = nil
		refreshRejoinBanner()
		if partyAction then
			partyAction:FireServer("DismissRejoin")
		end
	end

	table.insert(
		connections,
		acceptBtn.Activated:Connect(function()
			self:AcceptInvite(nil)
		end)
	)
	table.insert(
		connections,
		declineBtn.Activated:Connect(function()
			self:DeclineInvite(nil)
		end)
	)
	table.insert(
		connections,
		rejoinBtn.Activated:Connect(function()
			self:RejoinSquad()
		end)
	)
	table.insert(
		connections,
		dismissRejoinBtn.Activated:Connect(function()
			self:DismissRejoin()
		end)
	)

	if partySync then
		table.insert(
			connections,
			partySync.OnClientEvent:Connect(function(kind: unknown, payload: unknown)
				if kind == "State" and typeof(payload) == "table" then
					currentSnapshot = payload :: PartyStateSnapshot
					refreshSquadRoster()
					refreshRejoinBanner()
					refreshWorldMarkers()
					notifyListeners()
				elseif kind == "Invite" and typeof(payload) == "table" then
					local inv = payload :: PartyInvitePayload
					activeInvite = inv
					inviteExpiresClock = os.clock() + math.max(5.0, inv.ExpiresInSec or 30.0)
					refreshInviteBanner()
					notifyListeners()
				elseif kind == "InviteCleared" then
					if activeInvite and (payload == nil or activeInvite.InviterUserId == payload) then
						activeInvite = nil
						refreshInviteBanner()
						notifyListeners()
					end
				elseif kind == "RejoinOffer" and typeof(payload) == "table" then
					activeRejoinOffer = payload :: PartyRejoinOfferPayload
					refreshRejoinBanner()
				elseif kind == "RejoinCleared" then
					activeRejoinOffer = nil
					refreshRejoinBanner()
				end
			end)
		)
	end

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("ShdTerminalOpen"):Connect(function()
			refreshInviteBanner()
			refreshRejoinBanner()
			refreshSquadRoster()
			refreshWorldMarkers()
		end)
	)
	table.insert(
		connections,
		Players.PlayerAdded:Connect(function()
			notifyListeners()
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function()
			notifyListeners()
		end)
	)

	local accum = 0.0
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			accum += dt
			if accum < 0.20 then
				return
			end
			accum = 0.0
			if activeInvite and os.clock() >= inviteExpiresClock then
				refreshInviteBanner()
				notifyListeners()
			end
			refreshSquadRoster()
			refreshWorldMarkers()
		end)
	)

	if partyAction then
		partyAction:FireServer("RequestSync")
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		table.clear(listeners)
		clearAllWorldMarkers()
		screenGui:Destroy()
	end

	return self
end

return PartyHudClient
