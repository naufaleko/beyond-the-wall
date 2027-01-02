--!strict
-- 3D AR Shelter Store Client:
-- 1) Initial 3D AR Shoulder Dialogue (ShdHoloPlane3D tethered to NPC shoulder, max-size clamped on zoom-out)
-- 2) Full 3D AR SHD Quartermaster Store Terminal (Option 1 grid + Option 3 x1/x2/x3 qty stepper)

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local ShelterStoreConfig = require(SurvivalShared:WaitForChild("ShelterStoreConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local UiFolder = script.Parent:WaitForChild("ui")
local ShdHoloPlane3D = require(UiFolder:WaitForChild("ShdHoloPlane3D"))
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))

type ShelterNpcDef = ShelterStoreConfig.ShelterNpcDef
type StoreCategory = ShelterStoreConfig.StoreCategory
type StoreItemDef = ShelterStoreConfig.StoreItemDef

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local isMobile = UiPlatform.IsMobileLayout()

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local ATTR = SurvivalTypes.Attributes

local ACCENT_ORANGE = Color3.fromRGB(255, 122, 26)
local ACCENT_AMBER = Color3.fromRGB(245, 158, 11)
local SURFACE_DARK = Color3.fromRGB(15, 16, 18)
local SURFACE_ALT = Color3.fromRGB(28, 29, 31)
local TEXT_PRIMARY = Color3.fromRGB(243, 247, 252)
local TEXT_MUTED = Color3.fromRGB(162, 181, 201)

-- 1x1 transparent modal button unlocks mouse cursor for clicking 3D AR SurfaceGui buttons cleanly
local cursorUnlockGui = Instance.new("ScreenGui")
cursorUnlockGui.Name = "ShdStoreCursorUnlockGui"
cursorUnlockGui.ResetOnSpawn = false
cursorUnlockGui.IgnoreGuiInset = true
cursorUnlockGui.Enabled = false
cursorUnlockGui.DisplayOrder = 25
cursorUnlockGui.Parent = playerGui

local modalBtn = Instance.new("TextButton")
modalBtn.Size = UDim2.fromOffset(1, 1)
modalBtn.BackgroundTransparency = 1
modalBtn.BorderSizePixel = 0
modalBtn.AutoButtonColor = false
modalBtn.Modal = true
modalBtn.Text = ""
modalBtn.Parent = cursorUnlockGui

-- =========================================================================
-- 1. 3D AR SHOULDER DIALOGUE PLANE (Tethered to NPC Shoulder, Max-Size Clamped)
-- =========================================================================
-- Phone canvases are close to screen points, so text and buttons keep their real size
local DIALOG_CANVAS = if isMobile then Vector2.new(440, 168) else Vector2.new(480, 200)
local dialogHolo = ShdHoloPlane3D.new({
	Name = "ShdNpcShoulderDialogue3D",
	CanvasSize = DIALOG_CANVAS,
	BaseSizeStuds = Vector2.new(2.1, 0.88),
	ParallaxDepthStuds = 0.04,
	AccentColor = ACCENT_ORANGE,
	EnableBackPlane = true,
	EnableTether = true,
	Interactive = true,
})
-- Keep 3D AR dialogue above player hair/character/walls so geometry never clips through the UI.
dialogHolo.FrontGui.AlwaysOnTop = true
dialogHolo.FrontGui.ZOffset = 2
if dialogHolo.BackGui then
	dialogHolo.BackGui.AlwaysOnTop = true
	dialogHolo.BackGui.ZOffset = 0
end

local dlgCard = Instance.new("Frame")
dlgCard.Size = UDim2.fromScale(1, 1)
dlgCard.BackgroundColor3 = SURFACE_DARK
dlgCard.BackgroundTransparency = 0.08
dlgCard.BorderSizePixel = 0
dlgCard.Active = true
dlgCard.ZIndex = 1
dlgCard.Parent = dialogHolo.Root
ShdUiTheme.AddCorner(dlgCard, 8)
local dlgStroke = ShdUiTheme.AddStroke(dlgCard, ACCENT_ORANGE, 2.0, 0.15)
local dlgAccent = ShdUiTheme.AddLeftAccent(dlgCard, ACCENT_ORANGE, 5)

local dlgHeader = Instance.new("TextLabel")
dlgHeader.Position = UDim2.fromOffset(18, 12)
dlgHeader.Size = UDim2.new(1, -36, 0, 24)
dlgHeader.BackgroundTransparency = 1
dlgHeader.FontFace = F.Mono
dlgHeader.TextSize = if isMobile then 14 else 16
dlgHeader.TextXAlignment = Enum.TextXAlignment.Left
dlgHeader.TextColor3 = ACCENT_ORANGE
dlgHeader.Text = "SGT. DARMA - QUARTERMASTER"
dlgHeader.ZIndex = 2
dlgHeader.Parent = dlgCard

local dlgQuote = Instance.new("TextLabel")
dlgQuote.Position = UDim2.fromOffset(18, if isMobile then 36 else 40)
dlgQuote.Size = UDim2.new(1, -36, 0, if isMobile then 64 else 88)
dlgQuote.BackgroundTransparency = 1
dlgQuote.FontFace = F.Body
dlgQuote.TextSize = if isMobile then 17 else 22
dlgQuote.LineHeight = 1.15
dlgQuote.TextWrapped = true
dlgQuote.TextXAlignment = Enum.TextXAlignment.Left
dlgQuote.TextYAlignment = Enum.TextYAlignment.Top
dlgQuote.TextColor3 = TEXT_PRIMARY
dlgQuote.Text = ""
dlgQuote.ZIndex = 2
dlgQuote.Parent = dlgCard

local dlgBtnRow = Instance.new("Frame")
dlgBtnRow.Position = UDim2.new(0, 18, 1, -62)
dlgBtnRow.Size = UDim2.new(1, -36, 0, 48)
dlgBtnRow.BackgroundTransparency = 1
dlgBtnRow.ZIndex = 3
dlgBtnRow.Parent = dlgCard

local function makeDlgBtn(xScale: number, wScale: number, text: string, bg: Color3, fg: Color3, strokeCol: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.Position = UDim2.fromScale(xScale, 0)
	b.Size = UDim2.new(wScale, -6, 1, 0)
	b.BackgroundColor3 = bg
	b.BorderSizePixel = 0
	b.FontFace = F.Heavy
	b.TextSize = 17
	b.TextColor3 = fg
	b.Text = text
	b.AutoButtonColor = true
	b.Active = true
	b.ZIndex = 5
	b.Parent = dlgBtnRow
	ShdUiTheme.AddCorner(b, 6)
	if strokeCol then
		ShdUiTheme.AddStroke(b, strokeCol, 1.4, 0.25)
	end
	return b
end

local dlgOpenStoreBtn = makeDlgBtn(0.0, 0.43, "OPEN STORE", ACCENT_ORANGE, Color3.fromRGB(11, 12, 14), nil)
local dlgIntelBtn = makeDlgBtn(0.44, 0.32, "ASK INTEL", SURFACE_ALT, TEXT_PRIMARY, C.PostureCyan)
local dlgLeaveBtn = makeDlgBtn(0.77, 0.23, "LEAVE", SURFACE_ALT, TEXT_MUTED, C.HairlineBright)

-- =========================================================================
-- 2. 3D AR QUARTERMASTER STORE TERMINAL (Option 1 Grid + Option 3 Qty Stepper)
-- =========================================================================
local STORE_CANVAS = if isMobile then Vector2.new(640, 312) else Vector2.new(1020, 620)
local storeHolo = ShdHoloPlane3D.new({
	Name = "ShdQuartermasterStore3D",
	CanvasSize = STORE_CANVAS,
	BaseSizeStuds = Vector2.new(4.9, 2.98),
	ParallaxDepthStuds = 0.06,
	AccentColor = ACCENT_ORANGE,
	EnableBackPlane = true,
	EnableTether = true,
	Interactive = true,
})
-- Keep 3D AR store terminal above player hair/character/walls so nothing clips through the store UI.
storeHolo.FrontGui.AlwaysOnTop = true
storeHolo.FrontGui.ZOffset = 2
if storeHolo.BackGui then
	storeHolo.BackGui.AlwaysOnTop = true
	storeHolo.BackGui.ZOffset = 0
end

local storeShell = Instance.new("Frame")
storeShell.Size = UDim2.fromScale(1, 1)
storeShell.BackgroundColor3 = SURFACE_DARK
storeShell.BackgroundTransparency = 0.05
storeShell.BorderSizePixel = 0
storeShell.Active = true
storeShell.ZIndex = 1
storeShell.Parent = storeHolo.Root
ShdUiTheme.AddCorner(storeShell, 10)
local storeStroke = ShdUiTheme.AddStroke(storeShell, ACCENT_ORANGE, 2.0, 0.2)

local topBarAccent = Instance.new("Frame")
topBarAccent.Size = UDim2.new(1, 0, 0, 4)
topBarAccent.BackgroundColor3 = ACCENT_ORANGE
topBarAccent.BorderSizePixel = 0
topBarAccent.Parent = storeShell

-- NPC Comms Header Strip
local npcStrip = Instance.new("Frame")
npcStrip.Position = UDim2.fromOffset(0, 4)
npcStrip.Size = UDim2.new(1, 0, 0, 88)
npcStrip.BackgroundColor3 = Color3.fromRGB(12, 13, 15)
npcStrip.BorderSizePixel = 0
npcStrip.Parent = storeShell

local avatarBox = Instance.new("TextLabel")
avatarBox.Position = UDim2.fromOffset(20, 16)
avatarBox.Size = UDim2.fromOffset(56, 56)
avatarBox.BackgroundColor3 = SURFACE_ALT
avatarBox.BorderSizePixel = 0
avatarBox.FontFace = F.Heavy
avatarBox.TextSize = 20
avatarBox.TextColor3 = ACCENT_ORANGE
avatarBox.Text = "SD"
avatarBox.Parent = npcStrip
ShdUiTheme.AddCorner(avatarBox, 8)
local avatarStroke = ShdUiTheme.AddStroke(avatarBox, ACCENT_ORANGE, 2.0, 0.1)

local storeNpcName = Instance.new("TextLabel")
storeNpcName.Position = UDim2.fromOffset(90, 14)
-- Leave right header space for the ScreenGuide button next to Gold and Close.
storeNpcName.Size = UDim2.new(1, -468, 0, 20)
storeNpcName.BackgroundTransparency = 1
storeNpcName.FontFace = F.Mono
storeNpcName.TextSize = 14
storeNpcName.TextXAlignment = Enum.TextXAlignment.Left
storeNpcName.TextColor3 = ACCENT_ORANGE
storeNpcName.Text = ""
storeNpcName.Parent = npcStrip

local storeNpcQuote = Instance.new("TextLabel")
storeNpcQuote.Position = UDim2.fromOffset(90, 36)
storeNpcQuote.Size = UDim2.new(1, -468, 0, 42)
storeNpcQuote.BackgroundTransparency = 1
storeNpcQuote.FontFace = F.Body
storeNpcQuote.TextSize = 15
storeNpcQuote.TextWrapped = true
storeNpcQuote.TextXAlignment = Enum.TextXAlignment.Left
storeNpcQuote.TextYAlignment = Enum.TextYAlignment.Top
storeNpcQuote.TextColor3 = TEXT_PRIMARY
storeNpcQuote.Text = ""
storeNpcQuote.Parent = npcStrip

local goldPill = Instance.new("TextLabel")
goldPill.AnchorPoint = Vector2.new(1, 0.5)
goldPill.Position = UDim2.new(1, -132, 0.5, 0)
goldPill.Size = UDim2.fromOffset(146, 46)
goldPill.BackgroundColor3 = Color3.fromRGB(38, 28, 12)
goldPill.BorderSizePixel = 0
goldPill.FontFace = F.Heavy
goldPill.TextSize = 17
goldPill.TextColor3 = ACCENT_AMBER
goldPill.Text = "0 GOLD"
goldPill.Parent = npcStrip
ShdUiTheme.AddCorner(goldPill, 6)
ShdUiTheme.AddStroke(goldPill, ACCENT_AMBER, 1.4, 0.2)

local closeStoreBtn = Instance.new("TextButton")
closeStoreBtn.Name = "CloseShelterStoreBtn"
closeStoreBtn.AnchorPoint = Vector2.new(1, 0.5)
closeStoreBtn.Position = UDim2.new(1, -20, 0.5, 0)
closeStoreBtn.Size = UDim2.fromOffset(100, 46)
closeStoreBtn.BackgroundColor3 = SURFACE_ALT
closeStoreBtn.BorderSizePixel = 0
closeStoreBtn.FontFace = F.Heavy
closeStoreBtn.TextSize = 14
closeStoreBtn.TextColor3 = TEXT_PRIMARY
closeStoreBtn.Text = "CLOSE [X]"
closeStoreBtn.AutoButtonColor = true
closeStoreBtn.Active = true
closeStoreBtn.ZIndex = 5
closeStoreBtn.Parent = npcStrip
ShdUiTheme.AddCorner(closeStoreBtn, 6)
ShdUiTheme.AddStroke(closeStoreBtn, C.HairlineBright, 1.2, 0.35)

-- Category Filter Tabs + Option 3 Qty Stepper Bar
local controlStrip = Instance.new("Frame")
controlStrip.Position = UDim2.fromOffset(0, 92)
controlStrip.Size = UDim2.new(1, 0, 0, 62)
controlStrip.BackgroundColor3 = Color3.fromRGB(16, 17, 19)
controlStrip.BorderSizePixel = 0
controlStrip.Parent = storeShell

local tabsFrame = Instance.new("Frame")
tabsFrame.Position = UDim2.fromOffset(20, 9)
tabsFrame.Size = UDim2.new(1, -268, 0, 44)
tabsFrame.BackgroundTransparency = 1
tabsFrame.Parent = controlStrip

local sectionBadge = Instance.new("TextLabel")
sectionBadge.Name = "StoreSectionBadge"
sectionBadge.Position = UDim2.fromOffset(0, 0)
sectionBadge.Size = UDim2.new(1, 0, 1, 0)
sectionBadge.BackgroundTransparency = 1
sectionBadge.FontFace = F.Heavy
sectionBadge.TextSize = 16
sectionBadge.TextXAlignment = Enum.TextXAlignment.Left
sectionBadge.TextColor3 = ACCENT_ORANGE
sectionBadge.Text = "SPECIALTY STOCK"
sectionBadge.Parent = tabsFrame

local qtyFrame = Instance.new("Frame")
qtyFrame.AnchorPoint = Vector2.new(1, 0.5)
qtyFrame.Position = UDim2.new(1, -20, 0.5, 0)
qtyFrame.Size = UDim2.fromOffset(224, 44)
qtyFrame.BackgroundTransparency = 1
qtyFrame.Parent = controlStrip

local qtyLbl = Instance.new("TextLabel")
qtyLbl.Size = UDim2.fromOffset(52, 44)
qtyLbl.BackgroundTransparency = 1
qtyLbl.FontFace = F.Mono
qtyLbl.TextSize = 14
qtyLbl.TextColor3 = TEXT_MUTED
qtyLbl.Text = "QTY:"
qtyLbl.Parent = qtyFrame

local qtyBtns: { [number]: TextButton } = {}
for q = 1, 3 do
	local qb = Instance.new("TextButton")
	qb.Position = UDim2.fromOffset(54 + (q - 1) * 56, 0)
	qb.Size = UDim2.fromOffset(50, 44)
	qb.BackgroundColor3 = SURFACE_ALT
	qb.BorderSizePixel = 0
	qb.FontFace = F.Heavy
	qb.TextSize = 14
	qb.TextColor3 = TEXT_PRIMARY
	qb.Text = "x" .. tostring(q)
	qb.AutoButtonColor = true
	qb.Parent = qtyFrame
	ShdUiTheme.AddCorner(qb, 6)
	ShdUiTheme.AddStroke(qb, C.HairlineBright, 1.2, 0.3)
	qtyBtns[q] = qb
end

if isMobile then
	-- The Roblox menu buttons sit over the top left corner, so the header text starts to the right of them
	npcStrip.Size = UDim2.new(1, 0, 0, 52)
	avatarBox.Visible = false
	storeNpcQuote.Visible = false
	storeNpcName.Position = UDim2.fromOffset(104, 4)
	storeNpcName.Size = UDim2.new(1, -428, 0, 44)
	storeNpcName.TextWrapped = true
	goldPill.Position = UDim2.new(1, -108, 0.5, 0)
	goldPill.Size = UDim2.fromOffset(112, 44)
	goldPill.TextSize = 15
	closeStoreBtn.Position = UDim2.new(1, -12, 0.5, 0)
	closeStoreBtn.Size = UDim2.fromOffset(88, 44)
	closeStoreBtn.Text = "CLOSE"
	controlStrip.Position = UDim2.fromOffset(0, 56)
	controlStrip.Size = UDim2.new(1, 0, 0, 48)
	tabsFrame.Position = UDim2.fromOffset(12, 2)
	sectionBadge.TextSize = 14
	qtyFrame.Position = UDim2.new(1, -12, 0.5, 0)
end

-- Scrollable item grid: 3 columns on PC, 2 on phones
local gridScroll = Instance.new("ScrollingFrame")
gridScroll.Position = if isMobile then UDim2.fromOffset(12, 110) else UDim2.fromOffset(20, 166)
gridScroll.Size = if isMobile then UDim2.new(1, -24, 1, -116) else UDim2.new(1, -40, 1, -184)
gridScroll.BackgroundTransparency = 1
gridScroll.BorderSizePixel = 0
gridScroll.ScrollBarThickness = 6
gridScroll.ScrollBarImageColor3 = ACCENT_ORANGE
gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
gridScroll.CanvasSize = UDim2.fromOffset(0, 0)
gridScroll.Parent = storeShell

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = if isMobile then UDim2.fromOffset(298, 152) else UDim2.fromOffset(314, 152)
gridLayout.CellPadding = if isMobile then UDim2.fromOffset(10, 10) else UDim2.fromOffset(14, 14)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = gridScroll

-- =========================================================================
-- 3. STATE & RENDERING
-- =========================================================================
local actionRemoteRef: RemoteEvent? = nil
local mode: "Closed" | "Dialogue" | "Store" = "Closed"
local activeNpcDef: ShelterNpcDef? = nil
local activeNpcModel: Model? = nil
local activePrompt: ProximityPrompt? = nil
local activeCategory: StoreCategory = "ALL"
local selectedQty = 1
local currentGold = 0
local ownedWeaponsMap: { [string]: boolean } = {}
local intelIndex = 0
local tabButtons: { [StoreCategory]: TextButton } = {}

local function getLiveGold(): number
	local raw = localPlayer:GetAttribute(ATTR.GoldBalance)
	if typeof(raw) == "number" then
		return math.floor(raw)
	end
	return currentGold
end

local function findNpcModelByShopId(shopId: string): Model?
	local folder = Workspace:FindFirstChild(ShelterStoreConfig.NpcFolderName)
	if not folder then
		return nil
	end
	local found = folder:FindFirstChild("ShopNpc_" .. shopId)
	if found and found:IsA("Model") then
		return found
	end
	return nil
end

local function setActivePromptEnabled(npcModel: Model?, enabled: boolean)
	if enabled then
		if activePrompt and activePrompt.Parent then
			activePrompt.Enabled = true
		end
		activePrompt = nil
		return
	end
	if activePrompt and activePrompt.Parent then
		activePrompt.Enabled = true
	end
	activePrompt = nil
	if npcModel then
		local found = npcModel:FindFirstChild("ShelterNpcTalkPrompt", true)
		if found and found:IsA("ProximityPrompt") then
			found.Enabled = false
			activePrompt = found
		end
	end
end

local KEY_SINK = "ShdStoreKeys"

local ownsMenuFlag = false

-- ShdTerminalOpen hides the whole HUD, which would otherwise draw over the shop
local function setHudHidden(hidden: boolean)
	if hidden == ownsMenuFlag then
		return
	end
	ownsMenuFlag = hidden
	localPlayer:SetAttribute("ShdTerminalOpen", hidden)
end

local function closeAll()
	mode = "Closed"
	setHudHidden(false)
	ContextActionService:UnbindAction(KEY_SINK)
	activeNpcDef = nil
	activeNpcModel = nil
	setActivePromptEnabled(nil, true)
	localPlayer:SetAttribute("ShdStoreOpen", false)
	dialogHolo:SetVisible(false)
	storeHolo:SetVisible(false)
	cursorUnlockGui.Enabled = false
end

local function renderStoreGrid()
	local def = activeNpcDef
	local stockSet: { [string]: boolean } = {}
	local stockCount = 0
	if def then
		for _, sid in def.StockIds do
			stockSet[sid] = true
			if ShelterStoreConfig.ItemsById[sid] then
				stockCount += 1
			end
		end
		sectionBadge.Text = string.format(if isMobile then "%s   |   %d ITEMS" else "%s   |   %d ITEMS   |   BUY & SELL", def.StoreSectionTitle, stockCount)
		sectionBadge.TextColor3 = def.AccentColor
	end

	local gold = getLiveGold()
	goldPill.Text = string.format("%d GOLD", gold)

	for _, btn in tabButtons do
		btn.Visible = false
	end

	for q, btn in qtyBtns do
		local isAct = (q == selectedQty)
		btn.BackgroundColor3 = if isAct then ACCENT_ORANGE else SURFACE_ALT
		btn.TextColor3 = if isAct then Color3.fromRGB(11, 12, 14) else TEXT_PRIMARY
	end

	for _, ch in gridScroll:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end

	local order = 0
	for _, item in ShelterStoreConfig.Items do
		if def and not stockSet[item.Id] then
			continue
		end
		order += 1
		local isSellItem = item.IsSellItem == true
		local isOwnedWeapon = item.WeaponId ~= nil and ownedWeaponsMap[item.WeaponId] == true
		local effectiveQty = if item.SupportsQty then math.clamp(selectedQty, 1, item.MaxQty) else 1
		local totalCost = item.PriceGold * effectiveQty
		local canAfford = (not isOwnedWeapon) and (isSellItem or gold >= totalCost)

		local card = Instance.new("Frame")
		card.Name = "StoreCard_" .. item.Id
		card.LayoutOrder = order
		card.BackgroundColor3 = SURFACE_ALT
		card.BorderSizePixel = 0
		card.Parent = gridScroll
		ShdUiTheme.AddCorner(card, 7)
		ShdUiTheme.AddStroke(card, C.HairlineBright, 1.1, 0.35)
		ShdUiTheme.AddLeftAccent(card, item.AccentColor, 4)

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Position = UDim2.fromOffset(14, 10)
		tagLbl.Size = UDim2.new(1, -110, 0, 16)
		tagLbl.BackgroundTransparency = 1
		tagLbl.FontFace = F.Mono
		tagLbl.TextSize = 12
		tagLbl.TextXAlignment = Enum.TextXAlignment.Left
		tagLbl.TextColor3 = item.AccentColor
		tagLbl.Text = item.Tag
		tagLbl.Parent = card

		local priceLbl = Instance.new("TextLabel")
		priceLbl.AnchorPoint = Vector2.new(1, 0)
		priceLbl.Position = UDim2.new(1, -12, 0, 8)
		priceLbl.Size = UDim2.fromOffset(92, 20)
		priceLbl.BackgroundTransparency = 1
		priceLbl.FontFace = F.Heavy
		priceLbl.TextSize = 15
		priceLbl.TextXAlignment = Enum.TextXAlignment.Right
		priceLbl.TextColor3 = if isSellItem
			then C.SafeEmerald
			elseif totalCost == 0 then C.SafeEmerald
			else ACCENT_AMBER
		priceLbl.Text = if isSellItem
			then (item.SellPayoutLabel or "SELL")
			elseif totalCost == 0 then "FREE"
			else string.format("%d G", totalCost)
		priceLbl.Parent = card

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(14, 28)
		nameLbl.Size = UDim2.new(1, -24, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.FontFace = F.Heavy
		nameLbl.TextSize = 16
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextColor3 = TEXT_PRIMARY
		nameLbl.Text = if effectiveQty > 1 then string.format("%s (x%d)", item.DisplayName, effectiveQty) else item.DisplayName
		nameLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(14, 52)
		descLbl.Size = UDim2.new(1, -24, 0, 42)
		descLbl.BackgroundTransparency = 1
		descLbl.FontFace = F.Body
		descLbl.TextSize = 14
		descLbl.TextWrapped = true
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.TextColor3 = TEXT_MUTED
		descLbl.Text = item.Description
		descLbl.Parent = card

		local buyBtn = Instance.new("TextButton")
		buyBtn.Position = UDim2.new(0, 14, 1, -52)
		buyBtn.Size = UDim2.new(1, -28, 0, 44)
		buyBtn.BackgroundColor3 = if isOwnedWeapon
			then Color3.fromRGB(16, 68, 44)
			elseif isSellItem then Color3.fromRGB(16, 98, 66)
			elseif canAfford then ACCENT_ORANGE
			else Color3.fromRGB(46, 47, 49)
		buyBtn.BorderSizePixel = 0
		buyBtn.FontFace = F.Heavy
		buyBtn.TextSize = 14
		buyBtn.TextColor3 = if isOwnedWeapon or isSellItem
			then Color3.fromRGB(220, 252, 231)
			elseif canAfford then Color3.fromRGB(11, 12, 14)
			else TEXT_MUTED
		buyBtn.Text = if isOwnedWeapon
			then "OWNED"
			elseif isSellItem then (if item.SellPayoutLabel and item.SellPayoutLabel ~= "SELL" then "SELL  (" .. item.SellPayoutLabel .. ")" else "SELL FOR GOLD")
			elseif not canAfford then string.format("LOW GOLD (%d G)", totalCost)
			elseif totalCost == 0 then "CLAIM / USE"
			else string.format("BUY  (%d G)", totalCost)
		buyBtn.AutoButtonColor = canAfford
		buyBtn.Active = canAfford
		buyBtn.Parent = card
		ShdUiTheme.AddCorner(buyBtn, 6)

		buyBtn.Activated:Connect(function()
			if not canAfford or not actionRemoteRef or not activeNpcDef then
				return
			end
			actionRemoteRef:FireServer("Purchase", item.Id, effectiveQty, activeNpcDef.ShopId)
		end)
	end
end

-- Single-specialty vendor mode: no multi-category tab strip needed
-- (tabButtons map retained empty for clean type compatibility)

for q, qb in qtyBtns do
	qb.Activated:Connect(function()
		selectedQty = q
		renderStoreGrid()
	end)
end

local bindStoreKeys: () -> ()

local function openDialogueForShop(shopId: string, goldAmt: number)
	if mode == "Store" and activeNpcDef and activeNpcDef.ShopId == shopId then
		return
	end
	local def = ShelterStoreConfig.NpcsByShopId[shopId] or ShelterStoreConfig.Npcs[1]
	activeNpcDef = def
	activeNpcModel = findNpcModelByShopId(def.ShopId)
	currentGold = goldAmt
	intelIndex = 0
	mode = "Dialogue"
	-- Hide the active NPC's ProximityPrompt so its AlwaysOnTop BillboardGui cannot steal SurfaceGui clicks
	setActivePromptEnabled(activeNpcModel, false)
	localPlayer:SetAttribute("ShdStoreOpen", true)
	bindStoreKeys()
	setHudHidden(isMobile)

	dlgHeader.Text = string.upper(def.NpcName .. " - " .. def.Role)
	dlgHeader.TextColor3 = def.AccentColor
	dlgStroke.Color = def.AccentColor
	dlgAccent.BackgroundColor3 = def.AccentColor
	dlgQuote.Text = '"' .. def.Greeting .. '"'
	dialogHolo:SetAccentColor(def.AccentColor)

	storeHolo:SetVisible(false)
	dialogHolo:SetVisible(true)
	cursorUnlockGui.Enabled = true
end

local function openStoreTerminal()
	local def = activeNpcDef
	if not def then
		return
	end
	mode = "Store"
	setHudHidden(true)
	activeCategory = def.DefaultCategory
	selectedQty = 1

	avatarBox.Text = def.Initials
	avatarBox.TextColor3 = def.AccentColor
	avatarStroke.Color = def.AccentColor
	storeStroke.Color = def.AccentColor
	topBarAccent.BackgroundColor3 = def.AccentColor
	storeHolo:SetAccentColor(def.AccentColor)
	storeNpcName.Text = string.upper(if isMobile then def.NpcName else def.NpcName .. " - " .. def.Role)
	storeNpcName.TextColor3 = def.AccentColor
	storeNpcQuote.Text = '"' .. def.Greeting .. '"'

	dialogHolo:SetVisible(false)
	storeHolo:SetVisible(true)
	cursorUnlockGui.Enabled = true
	renderStoreGrid()
end

local function bindHoloButton(btn: TextButton, handler: () -> ())
	local lastAt = 0.0
	local function run()
		local now = os.clock()
		if (now - lastAt) < 0.18 then
			return
		end
		lastAt = now
		handler()
	end
	btn.Activated:Connect(run)
	btn.MouseButton1Click:Connect(run)
end

bindHoloButton(dlgOpenStoreBtn, openStoreTerminal)
bindHoloButton(dlgIntelBtn, function()
	local def = activeNpcDef
	if not def or #def.IntelLines == 0 then
		return
	end
	intelIndex = (intelIndex % #def.IntelLines) + 1
	dlgQuote.Text = '"' .. def.IntelLines[intelIndex] .. '"'
end)
bindHoloButton(dlgLeaveBtn, closeAll)
bindHoloButton(closeStoreBtn, closeAll)

-- X also means prone and 1 also draws a weapon, so the shop keeps these keys to itself while it is open
bindStoreKeys = function()
	ContextActionService:BindActionAtPriority(KEY_SINK, function(_name: string, state: Enum.UserInputState, input: InputObject)
		if state == Enum.UserInputState.Begin then
			if input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.Escape then
				closeAll()
			elseif mode == "Dialogue" and (input.KeyCode == Enum.KeyCode.One or input.KeyCode == Enum.KeyCode.Return) then
				openStoreTerminal()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.X, Enum.KeyCode.Escape, Enum.KeyCode.One, Enum.KeyCode.Return, Enum.KeyCode.Tab, Enum.KeyCode.B, Enum.KeyCode.M)
end

localPlayer:GetAttributeChangedSignal(ATTR.GoldBalance):Connect(function()
	if mode == "Store" then
		renderStoreGrid()
	end
end)

-- =========================================================================
-- 4. 3D AR HOLOGRAM PLACEMENT STEP (Max-Size Clamped on Zoom-Out)
-- =========================================================================
RunService.RenderStepped:Connect(function()
	if mode == "Closed" or not activeNpcDef then
		return
	end
	local cam = Workspace.CurrentCamera
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not cam or not hrp or not hrp:IsA("BasePart") then
		closeAll()
		return
	end

	-- Auto-close if player walks away from the shopkeeper
	local npcAnchorPos: Vector3
	local npcModel = activeNpcModel
	if npcModel and npcModel.Parent then
		local shoulder = npcModel:FindFirstChild("RightUpperArm") or npcModel:FindFirstChild("UpperTorso") or npcModel.PrimaryPart
		if shoulder and shoulder:IsA("BasePart") then
			npcAnchorPos = shoulder.Position + Vector3.new(0, 0.45, 0)
		else
			npcAnchorPos = Vector3.new(activeNpcDef.X, hrp.Position.Y + 1.2, activeNpcDef.Z)
		end
	else
		npcAnchorPos = Vector3.new(activeNpcDef.X, hrp.Position.Y + 1.2, activeNpcDef.Z)
	end

	if (hrp.Position - npcAnchorPos).Magnitude > 22.0 then
		closeAll()
		return
	end

	local camCF = cam.CFrame
	local halfHAtDepth = function(depthZ: number): number
		return depthZ * math.tan(math.rad(cam.FieldOfView * 0.5))
	end

	if mode == "Dialogue" then
		-- Readable 3D AR Shoulder Dialogue with strong zoom-out floor and offset clear of the [E] prompt
		local npcInCam = camCF:PointToObjectSpace(npcAnchorPos)
		local npcDist = math.clamp(-npcInCam.Z, 3.0, 22.0)
		local renderDepth = 2.6
		local halfH = halfHAtDepth(renderDepth)
		local vp = cam.ViewportSize
		local halfW = halfH * (vp.X / math.max(1, vp.Y))
		local zoomScale = math.clamp(10.0 / math.max(npcDist, 5.5), 0.85, 1.0)
		local minDlgH = halfH * (if isMobile then 0.36 else 0.30)
		local maxDlgH = halfH * (if isMobile then 0.42 else 0.36)
		local planeH = math.clamp(halfH * (if isMobile then 0.40 else 0.34) * zoomScale, minDlgH, maxDlgH)
		local planeW = planeH * (DIALOG_CANVAS.X / DIALOG_CANVAS.Y)
		local maxWFrac = if isMobile then 0.78 else 0.66
		if planeW > halfW * maxWFrac then
			planeW = halfW * maxWFrac
			planeH = planeW * (DIALOG_CANVAS.Y / DIALOG_CANVAS.X)
		end

		if isMobile then
			local pointScale = math.clamp(vp.Y / 360, 1.0, 1.4)
			planeH = halfH * 2 * DIALOG_CANVAS.Y * pointScale / math.max(1, vp.Y)
			planeW = planeH * (DIALOG_CANVAS.X / DIALOG_CANVAS.Y)
		end

		local projScale = renderDepth / npcDist
		local localX = math.clamp(npcInCam.X * projScale + planeW * 0.68, -halfW * 0.25, halfW - planeW * 0.58)
		local localY = math.clamp(npcInCam.Y * projScale + planeH * 0.22, -halfH * 0.45, halfH - planeH * 0.58)
		local planePos = camCF:PointToWorldSpace(Vector3.new(localX, localY, -renderDepth))
		local facing = CFrame.lookAt(planePos, camCF.Position, camCF.UpVector) * CFrame.Angles(0, math.rad(-5), 0)
		if isMobile then
			-- A large panel at the side of a phone tilts off screen, so it sits flat at the bottom, right of the thumbstick
			local studsPerPoint = halfH * 2 / math.max(1, vp.Y)
			planePos = camCF:PointToWorldSpace(Vector3.new(24 * studsPerPoint, planeH * 0.5 - halfH + 12 * studsPerPoint, -renderDepth))
			facing = CFrame.lookAt(planePos, planePos - camCF.LookVector, camCF.UpVector)
		end

		dialogHolo:SetTransform(facing, Vector2.new(planeW, planeH))
		dialogHolo:UpdateTether(npcAnchorPos, Vector3.new(-planeW * 0.46, -planeH * 0.22, 0), activeNpcDef.AccentColor)
	elseif mode == "Store" then
		-- Full 3D AR Quartermaster Terminal floating cleanly in front of camera, max-size clamped
		local renderDepth = 3.2
		local halfH = halfHAtDepth(renderDepth)
		local vp = cam.ViewportSize
		local aspect = vp.X / math.max(1, vp.Y)
		local halfW = halfH * aspect

		local targetH = math.min(halfH * (if isMobile then 1.38 else 1.28), 2.95)
		local targetW = targetH * (STORE_CANVAS.X / STORE_CANVAS.Y)
		if targetW > halfW * 1.72 then
			targetW = halfW * 1.72
			targetH = targetW * (STORE_CANVAS.Y / STORE_CANVAS.X)
		end

		if isMobile then
			local pointScale = math.min(vp.Y * 0.94 / STORE_CANVAS.Y, vp.X * 0.92 / STORE_CANVAS.X, 1.5)
			targetH = halfH * 2 * STORE_CANVAS.Y * pointScale / math.max(1, vp.Y)
			targetW = targetH * (STORE_CANVAS.X / STORE_CANVAS.Y)
		end

		local planePos = camCF:PointToWorldSpace(Vector3.new(0, if isMobile then 0 else 0.04, -renderDepth))
		local facing = CFrame.lookAt(planePos, camCF.Position, camCF.UpVector) * CFrame.Angles(math.rad(1.5), 0, 0)
		storeHolo:SetTransform(facing, Vector2.new(targetW, targetH))
		storeHolo:UpdateTether(npcAnchorPos, Vector3.new(-targetW * 0.46, -targetH * 0.35, 0), activeNpcDef.AccentColor)
	end
end)

-- =========================================================================
-- 5. REMOTE SYNC WIRING
-- =========================================================================
task.spawn(function()
	local survRemotes = SurvivalRemotes.WaitForClientRemotes(15.0)
	if not survRemotes then
		return
	end
	local act, syn = ShelterStoreConfig.WaitForRemotes(survRemotes.Folder, 12.0)
	if not act or not syn then
		return
	end
	actionRemoteRef = act

	syn.OnClientEvent:Connect(function(kind: unknown, payload: unknown)
		if typeof(kind) ~= "string" or typeof(payload) ~= "table" then
			return
		end
		local data = payload :: { [string]: any }
		if kind == "OpenDialogue" and typeof(data.ShopId) == "string" then
			if typeof(data.OwnedWeapons) == "table" then
				ownedWeaponsMap = data.OwnedWeapons :: { [string]: boolean }
			end
			openDialogueForShop(data.ShopId, if typeof(data.Gold) == "number" then data.Gold else getLiveGold())
		elseif kind == "PurchaseResult" then
			if typeof(data.Gold) == "number" then
				currentGold = data.Gold
			end
			if typeof(data.OwnedWeapons) == "table" then
				ownedWeaponsMap = data.OwnedWeapons :: { [string]: boolean }
			end
			if typeof(data.Quote) == "string" and data.Quote ~= "" then
				storeNpcQuote.Text = '"' .. data.Quote .. '"'
				if isMobile then
					-- The phone header has room for one text, so the purchase result takes the place of the name
					storeNpcName.Text = data.Quote
					storeNpcName.TextColor3 = if data.Ok == true then TEXT_PRIMARY else C.CriticalRed
				end
			end
			if mode == "Store" then
				renderStoreGrid()
			end
		end
	end)
end)
