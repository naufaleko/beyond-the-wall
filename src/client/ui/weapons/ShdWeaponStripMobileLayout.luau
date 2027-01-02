--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

type MedicalItemId = SurvivalTypes.MedicalItemId

export type WaistLayoutCallbacks = {
	OnUseMedical: (itemId: MedicalItemId) -> (),
	OnOpenTerminal: () -> (),
	OnDropCarry: () -> (),
	OnEquipSlot: (slotIndex: number) -> (),
}

export type DockHandle = {
	UpdateMedsAndCarry: (
		self: DockHandle,
		isWounded: boolean,
		isCarrying: boolean,
		carryingWho: string,
		counts: { [MedicalItemId]: number },
		urgentMed: { [MedicalItemId]: boolean }
	) -> (),
	HideCarry: (self: DockHandle) -> (),
}

export type HoloExtrasHandle = {
	Update: (
		self: HoloExtrasHandle,
		snaps: { any },
		isWounded: boolean,
		isCarrying: boolean,
		carryingWho: string,
		counts: { [MedicalItemId]: number },
		urgentMed: { [MedicalItemId]: boolean }
	) -> (),
}

type MedPillSlot = {
	Button: TextButton,
	Stroke: UIStroke,
	CodeLbl: TextLabel,
	CountLbl: TextLabel,
}

type HarmonizedEntry = {
	Target: GuiObject,
	Kind: "Primary" | "Dodge" | "AdsHeavy" | "RldLock" | "Crouch" | "Prone" | "Flashlight" | "Suppressor" | "Swap" | "Decoy",
	ScaleInst: UIScale?,
	StrokeInst: UIStroke?,
}

local ShdWaistHudMobileLayout = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

-- Calibrated for iPhone 17 Pro Landscape (874 x 402 pt)
local REF_MOBILE_HEIGHT = 402.0

local function computeMobileScale(): number
	local cam = Workspace.CurrentCamera
	local vpY = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize.Y else REF_MOBILE_HEIGHT
	return math.clamp(vpY / REF_MOBILE_HEIGHT, 0.85, 1.08)
end

local function trimUpper(raw: string): string
	local stripped = string.gsub(raw, "^%s*(.-)%s*$", "%1")
	return string.upper(stripped)
end

local function ensureFullCircle(guiObj: GuiObject)
	local corner = guiObj:FindFirstChildOfClass("UICorner")
	if not corner then
		corner = Instance.new("UICorner")
		corner.Parent = guiObj
	end
	corner.CornerRadius = UDim.new(1, 0)
end

local function ensureRoundedCorner(guiObj: GuiObject, px: number)
	local corner = guiObj:FindFirstChildOfClass("UICorner")
	if not corner then
		corner = Instance.new("UICorner")
		corner.Parent = guiObj
	end
	corner.CornerRadius = UDim.new(0, px)
end

local function ensureStroke(guiObj: GuiObject, color: Color3, thickness: number, transparency: number): UIStroke
	local stroke = guiObj:FindFirstChildOfClass("UIStroke")
	if not stroke then
		stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = guiObj
	end
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	return stroke
end

-- Computes exact UDim2 inside any external ScreenGui/Frame regardless of IgnoreGuiInset or ScreenInsets
local function placeAtPhysicalBottomRight(target: GuiObject, rightPx: number, bottomPx: number, vp: Vector2)
	local parent = target.Parent
	local deltaRight = 0
	local deltaBottom = 0
	if parent and parent:IsA("GuiBase2d") then
		local pPos = parent.AbsolutePosition
		local pSize = parent.AbsoluteSize
		if pSize.X > 1 and pSize.Y > 1 then
			deltaRight = math.round(vp.X - (pPos.X + pSize.X))
			deltaBottom = math.round(vp.Y - (pPos.Y + pSize.Y))
		end
	end
	target.AnchorPoint = Vector2.new(1, 1)
	target.Position = UDim2.new(1, -rightPx + deltaRight, 1, -bottomPx + deltaBottom)
end

local function placeAtPhysicalTopRight(target: GuiObject, rightPx: number, topPx: number, vp: Vector2)
	local parent = target.Parent
	local deltaRight = 0
	local pTop = 0
	if parent and parent:IsA("GuiBase2d") then
		local pPos = parent.AbsolutePosition
		local pSize = parent.AbsoluteSize
		if pSize.X > 1 and pSize.Y > 1 then
			deltaRight = math.round(vp.X - (pPos.X + pSize.X))
			pTop = math.round(pPos.Y)
		end
	end
	target.AnchorPoint = Vector2.new(1, 0)
	target.Position = UDim2.new(1, -rightPx + deltaRight, 0, topPx - pTop)
end

local function placeAtPhysicalTopLeft(target: GuiObject, leftPx: number, topPx: number)
	local parent = target.Parent
	local pLeft = 0
	local pTop = 0
	if parent and parent:IsA("GuiBase2d") then
		local pPos = parent.AbsolutePosition
		if parent.AbsoluteSize.X > 1 then
			pLeft = math.round(pPos.X)
			pTop = math.round(pPos.Y)
		end
	end
	target.AnchorPoint = Vector2.new(0, 0)
	target.Position = UDim2.fromOffset(leftPx - pLeft, topPx - pTop)
end

ShdWaistHudMobileLayout.Spec = {
	TopRightSize = Vector2.new(168, 210),
	StealthEyePos = UDim2.new(0.5, 0, 1, -78),
	CanvasW = 244,
	CanvasH = 62,
	BaseSizeStuds = Vector2.new(1.48, 0.37),
	Interactive = false,
	ScanTrackY = 59,
	AmmoSubEmpty = "UNARMED",
	AngularHeightFrac = 0.145,
	TargetYOffsetFactor = 0.08,
	BaseTiltYaw = 9.5,
	ComputeClampBounds = function(halfW: number, halfH: number, planeW: number, planeH: number): (number, number, number, number)
		local padX = planeW * 0.56
		local padY = planeH * 0.65
		local minX = -halfW * 0.34 + padX
		local maxX = halfW * 0.48 - padX
		local minY = -halfH * 0.56 + padY
		local maxY = halfH * 0.46 - padY
		return minX, maxX, minY, maxY
	end,
}

function ShdWaistHudMobileLayout.CreateDockAndCarry(
	gui: ScreenGui,
	safeTopY: number,
	callbacks: WaistLayoutCallbacks
): DockHandle
	local conns: { RBXScriptConnection } = {}
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	-- ==================== 1. TOP-RIGHT LANE B: BAG · SCAN (Zero-Overlap with Lane A!) ====================
	-- Lane A occupies [right - 24 - 168 .. right - 24] = [right - 192 .. right - 24].
	-- Lane B starts at right - 202 (10 px clear gap) and grows leftward horizontally!
	local utilityRow = Instance.new("Frame")
	utilityRow.Name = "MobileTopRightUtilityLaneB"
	utilityRow.AnchorPoint = Vector2.new(1, 0)
	utilityRow.Position = UDim2.new(1, -202, 0, safeTopY)
	utilityRow.Size = UDim2.fromOffset(100, 26)
	utilityRow.BackgroundTransparency = 1
	utilityRow.Parent = gui

	local utilityScale = Instance.new("UIScale")
	utilityScale.Scale = computeMobileScale()
	utilityScale.Parent = utilityRow

	local utilityList = Instance.new("UIListLayout")
	utilityList.FillDirection = Enum.FillDirection.Horizontal
	utilityList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	utilityList.VerticalAlignment = Enum.VerticalAlignment.Center
	utilityList.Padding = UDim.new(0, 6)
	utilityList.SortOrder = Enum.SortOrder.LayoutOrder
	utilityList.Parent = utilityRow

	-- [BAG] Button (Replaces old bottom-center [M] PC square)
	local bagBtn = Instance.new("TextButton")
	bagBtn.Name = "BagTerminalBtn"
	bagBtn.Size = UDim2.fromOffset(44, 26)
	bagBtn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	bagBtn.BackgroundTransparency = 0.14
	bagBtn.BorderSizePixel = 0
	bagBtn.FontFace = ShdUiTheme.Fonts.Heavy
	bagBtn.TextSize = 12
	bagBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	bagBtn.Text = "BAG"
	bagBtn.AutoButtonColor = true
	bagBtn.LayoutOrder = 1
	bagBtn.Parent = utilityRow
	ShdUiTheme.AddCorner(bagBtn, 6)
	ShdUiTheme.AddStroke(bagBtn, ShdUiTheme.Colors.SignalOrange, 1.2, 0.25)
	ShdUiTheme.StyleWorldText(bagBtn)

	table.insert(
		conns,
		bagBtn.Activated:Connect(function()
			callbacks.OnOpenTerminal()
		end)
	)

	-- [SCAN] Focus Scan Button with live cooldown bar
	local scanBtn = Instance.new("TextButton")
	scanBtn.Name = "FocusScanMobileBtn"
	scanBtn.Size = UDim2.fromOffset(48, 26)
	scanBtn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	scanBtn.BackgroundTransparency = 0.16
	scanBtn.BorderSizePixel = 0
	scanBtn.FontFace = ShdUiTheme.Fonts.Heavy
	scanBtn.TextSize = 12
	scanBtn.TextColor3 = ShdUiTheme.Colors.PostureCyan
	scanBtn.Text = "SCAN"
	scanBtn.AutoButtonColor = true
	scanBtn.ClipsDescendants = true
	scanBtn.LayoutOrder = 2
	scanBtn.Parent = utilityRow
	ShdUiTheme.AddCorner(scanBtn, 6)
	local scanStroke = ShdUiTheme.AddStroke(scanBtn, ShdUiTheme.Colors.PostureCyan, 1.1, 0.35)
	ShdUiTheme.StyleWorldText(scanBtn)

	local scanCdFill = Instance.new("Frame")
	scanCdFill.Name = "CooldownBar"
	scanCdFill.AnchorPoint = Vector2.new(0, 1)
	scanCdFill.Position = UDim2.fromScale(0, 1)
	scanCdFill.Size = UDim2.new(0, 0, 0, 2)
	scanCdFill.BackgroundColor3 = ShdUiTheme.Colors.PostureCyan
	scanCdFill.BorderSizePixel = 0
	scanCdFill.Visible = false
	scanCdFill.Parent = scanBtn

	local externalFocusScanBtn: TextButton? = nil

	table.insert(
		conns,
		scanBtn.Activated:Connect(function()
			if localPlayer:GetAttribute("ShdTerminalOpen") == true then
				return
			end
			-- Trigger any adopted FocusScanGui button or signal MonsterFocusClient via attribute/BindableEvent
			if externalFocusScanBtn and externalFocusScanBtn.Parent then
				local rawClick = (externalFocusScanBtn :: any)
				if typeof(rawClick) == "Instance" then
					local bindable = localPlayer:FindFirstChild("ShdMobileFocusScanTrigger")
					if bindable and bindable:IsA("BindableEvent") then
						bindable:Fire()
					end
				end
			else
				local bindable = localPlayer:FindFirstChild("ShdMobileFocusScanTrigger")
				if not bindable then
					local created = Instance.new("BindableEvent")
					created.Name = "ShdMobileFocusScanTrigger"
					created.Parent = localPlayer
					bindable = created
				end
				if bindable and bindable:IsA("BindableEvent") then
					bindable:Fire()
				end
			end
			localPlayer:SetAttribute("ShdMobileFocusScanRequestedAt", os.clock())
		end)
	)

	-- ==================== 2. CONDITIONAL MEDICAL PILL BAR & CARRY DROP PILL ====================
	local medBar = Instance.new("Frame")
	medBar.Name = "MobileConditionalMedBar"
	medBar.AnchorPoint = Vector2.new(0.5, 1)
	medBar.Position = UDim2.new(0.5, 0, 1, -48)
	medBar.Size = UDim2.fromOffset(176, 26)
	medBar.BackgroundTransparency = 1
	medBar.Visible = false
	medBar.Parent = gui

	local medScale = Instance.new("UIScale")
	medScale.Scale = utilityScale.Scale
	medScale.Parent = medBar

	local medLayout = Instance.new("UIListLayout")
	medLayout.FillDirection = Enum.FillDirection.Horizontal
	medLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	medLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	medLayout.Padding = UDim.new(0, 5)
	medLayout.SortOrder = Enum.SortOrder.LayoutOrder
	medLayout.Parent = medBar

	local MED_SPECS: { { Id: MedicalItemId, Code: string, Order: number } } = {
		{ Id = "Bandage", Code = "BND", Order = 1 },
		{ Id = "Splint", Code = "SPL", Order = 2 },
		{ Id = "FieldMedkit", Code = "MED", Order = 3 },
	}

	local medSlots: { [MedicalItemId]: MedPillSlot } = {}
	for _, spec in MED_SPECS do
		local pill = Instance.new("TextButton")
		pill.Name = "Med_" .. spec.Id
		pill.Size = UDim2.fromOffset(54, 26)
		pill.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		pill.BackgroundTransparency = 0.14
		pill.BorderSizePixel = 0
		pill.Text = ""
		pill.AutoButtonColor = true
		pill.LayoutOrder = spec.Order
		pill.Parent = medBar
		ShdUiTheme.AddCorner(pill, 6)
		local pillStroke = ShdUiTheme.AddStroke(pill, ShdUiTheme.Colors.SafeEmerald, 1.1, 0.38)

		local codeLbl = Instance.new("TextLabel")
		codeLbl.Position = UDim2.fromOffset(6, 0)
		codeLbl.Size = UDim2.fromOffset(26, 26)
		codeLbl.BackgroundTransparency = 1
		codeLbl.FontFace = ShdUiTheme.Fonts.Heavy
		codeLbl.TextSize = 12
		codeLbl.TextXAlignment = Enum.TextXAlignment.Left
		codeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		codeLbl.Text = spec.Code
		ShdUiTheme.StyleWorldText(codeLbl)
		codeLbl.Parent = pill

		local countLbl = Instance.new("TextLabel")
		countLbl.Position = UDim2.fromOffset(30, 0)
		countLbl.Size = UDim2.new(1, -35, 1, 0)
		countLbl.BackgroundTransparency = 1
		countLbl.FontFace = ShdUiTheme.Fonts.Heavy
		countLbl.TextSize = 12
		countLbl.TextXAlignment = Enum.TextXAlignment.Right
		countLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
		countLbl.Text = "0"
		ShdUiTheme.StyleWorldText(countLbl)
		countLbl.Parent = pill

		local itemId = spec.Id
		table.insert(
			conns,
			pill.Activated:Connect(function()
				callbacks.OnUseMedical(itemId)
			end)
		)

		medSlots[itemId] = {
			Button = pill,
			Stroke = pillStroke,
			CodeLbl = codeLbl,
			CountLbl = countLbl,
		}
	end

	local carryBtn = Instance.new("TextButton")
	carryBtn.Name = "MobileCarryDropPill"
	carryBtn.AnchorPoint = Vector2.new(0.5, 1)
	carryBtn.Position = UDim2.new(0.5, 0, 1, -80)
	carryBtn.Size = UDim2.fromOffset(142, 28)
	carryBtn.BorderSizePixel = 0
	carryBtn.FontFace = ShdUiTheme.Fonts.Heavy
	carryBtn.TextSize = 12
	carryBtn.Text = "DROP CARRIED"
	carryBtn.AutoButtonColor = false
	carryBtn.Visible = false
	ShdUiTheme.ApplyDivisionAmberBar(carryBtn)
	ShdUiTheme.AddCorner(carryBtn, 6)
	carryBtn.Parent = gui

	local carryScale = Instance.new("UIScale")
	carryScale.Scale = utilityScale.Scale
	carryScale.Parent = carryBtn

	table.insert(
		conns,
		carryBtn.Activated:Connect(function()
			callbacks.OnDropCarry()
		end)
	)

	-- ==================== 3. PILIHAN 1: CUSTOM SHD JUMP (42x42) + ROBLOX DEFAULT JUMP SUPPRESSOR ====================
	local customJumpBtn = Instance.new("TextButton")
	customJumpBtn.Name = "ShdCustomJumpArcBtn"
	customJumpBtn.AnchorPoint = Vector2.new(1, 1)
	customJumpBtn.Position = UDim2.new(1, -16, 1, -86)
	customJumpBtn.Size = UDim2.fromOffset(42, 42)
	customJumpBtn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	customJumpBtn.BackgroundTransparency = 0.22
	customJumpBtn.BorderSizePixel = 0
	customJumpBtn.FontFace = ShdUiTheme.Fonts.Heavy
	customJumpBtn.TextSize = 12
	customJumpBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	customJumpBtn.Text = "JUMP"
	customJumpBtn.AutoButtonColor = false
	customJumpBtn.Parent = gui
	ensureFullCircle(customJumpBtn)
	local jumpStroke = ensureStroke(customJumpBtn, ShdUiTheme.Colors.HairlineBright, 1.3, 0.28)
	ShdUiTheme.StyleWorldText(customJumpBtn)

	local activeJumpInput: InputObject? = nil

	local function setJumpVisualPressed(pressed: boolean)
		customJumpBtn.BackgroundColor3 = if pressed
			then Color3.fromRGB(48, 30, 14)
			else ShdUiTheme.Colors.Obsidian
		customJumpBtn.BackgroundTransparency = if pressed then 0.08 else 0.22
		customJumpBtn.TextColor3 = if pressed
			then ShdUiTheme.Colors.SignalOrange
			else ShdUiTheme.Colors.TextPrimary
		jumpStroke.Color = if pressed
			then ShdUiTheme.Colors.SignalOrange
			else ShdUiTheme.Colors.HairlineBright
		jumpStroke.Transparency = if pressed then 0.05 else 0.28
	end

	local function tryTriggerHumanoidJump()
		if
			localPlayer:GetAttribute("ShdTerminalOpen") == true
			or localPlayer:GetAttribute("ShdModalOpen") == true
		then
			return
		end
		local char = localPlayer.Character
		if not char or char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
			return
		end
		local downedRaw = char:GetAttribute(ATTR.DownedState)
		if typeof(downedRaw) == "string" and downedRaw ~= "" and downedRaw ~= "None" then
			return
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Jump = true
		end
	end

	table.insert(
		conns,
		customJumpBtn.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				activeJumpInput = input
				setJumpVisualPressed(true)
				tryTriggerHumanoidJump()
			end
		end)
	)

	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if activeJumpInput ~= nil and input == activeJumpInput then
				activeJumpInput = nil
				setJumpVisualPressed(false)
			end
		end)
	)

	-- Keep Roblox's default TouchGui.TouchControlFrame.JumpButton permanently hidden offscreen without touching DynamicThumbstick
	local watchedJumpButtons: { [GuiObject]: boolean } = {}

	local function suppressDefaultRobloxJumpButton(inst: Instance)
		if not inst:IsA("GuiObject") or inst.Name ~= "JumpButton" then
			return
		end
		if watchedJumpButtons[inst] then
			return
		end
		watchedJumpButtons[inst] = true

		local function enforceHidden()
			if not inst.Parent then
				return
			end
			if inst.Visible then
				inst.Visible = false
			end
			if inst.Active then
				inst.Active = false
			end
			if inst.Position.X.Scale < 1.8 then
				inst.Position = UDim2.fromScale(2.5, 2.5)
			end
		end

		enforceHidden()
		table.insert(conns, inst:GetPropertyChangedSignal("Visible"):Connect(enforceHidden))
		table.insert(conns, inst:GetPropertyChangedSignal("Position"):Connect(enforceHidden))
	end

	local function hookTouchGui(touchGui: Instance)
		for _, desc in touchGui:GetDescendants() do
			if desc.Name == "JumpButton" then
				suppressDefaultRobloxJumpButton(desc)
			end
		end
		table.insert(
			conns,
			touchGui.DescendantAdded:Connect(function(desc: Instance)
				if desc.Name == "JumpButton" then
					suppressDefaultRobloxJumpButton(desc)
				end
			end)
		)
	end

	local existingTouchGui = playerGui:FindFirstChild("TouchGui")
	if existingTouchGui then
		hookTouchGui(existingTouchGui)
	end

	-- ==================== 4. IN-PLACE MOBILE HUD HARMONIZER (Combat Arc + Posture + FL + Top-Left Decoy/Suppressor) ====================
	local harmonized: { [GuiObject]: HarmonizedEntry } = {}
	local textReentryGuard: { [TextButton]: boolean } = {}
	local hasExternalFlashlightBtn = false
	local hiddenExternalGuis: { [ScreenGui]: boolean } = {}

	local IGNORED_GUI_KEYWORDS = {
		"limb",
		"terminal",
		"workbench",
		"shop",
		"convoy",
		"board",
		"modal",
		"dialog",
		"chat",
		"freecam",
	}

	local function isEligibleHudDescendant(inst: Instance): (boolean, ScreenGui?)
		local sg = inst:FindFirstAncestorOfClass("ScreenGui")
		if not sg then
			return false, nil
		end
		if sg == gui or sg.Name == "TouchGui" or sg.Name == "ShdWeaponStripMobileHUD" then
			return false, nil
		end
		local lowerName = string.lower(sg.Name)
		for _, kw in IGNORED_GUI_KEYWORDS do
			if string.find(lowerName, kw, 1, true) ~= nil then
				return false, nil
			end
		end
		if inst:FindFirstAncestorOfClass("ScrollingFrame") ~= nil then
			return false, nil
		end
		return true, sg
	end

	local function relaxParentContainerIfNeeded(target: GuiObject)
		local p = target.Parent
		if not p or p:IsA("ScreenGui") or not p:IsA("Frame") then
			return
		end
		-- Only expand invisible wrapper frames that have no visible background/stroke
		if p.BackgroundTransparency >= 0.95 and p:FindFirstChildOfClass("UIStroke") == nil then
			local list = p:FindFirstChildOfClass("UIListLayout")
			if list then
				list:Destroy()
			end
			local grid = p:FindFirstChildOfClass("UIGridLayout")
			if grid then
				grid:Destroy()
			end
			p.AnchorPoint = Vector2.zero
			p.Position = UDim2.fromScale(0, 0)
			p.Size = UDim2.fromScale(1, 1)
		end
	end

	local function applyAllHarmonizedPositions()
		local cam = Workspace.CurrentCamera
		local vp = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize else Vector2.new(874, 402)
		local sc = computeMobileScale()

		utilityScale.Scale = sc
		medScale.Scale = sc
		carryScale.Scale = sc

		-- Shift BAG + SCAN left by 44px when external FL button is docked at right = -202
		local laneBRight = if hasExternalFlashlightBtn then math.round(202 + 44 * sc) else 202
		utilityRow.Position = UDim2.new(1, -laneBRight, 0, safeTopY)

		-- Pilihan 1 Custom SHD Jump (42x42 scaled on outer thumb arc)
		local jumpSz = math.round(42 * sc)
		customJumpBtn.Size = UDim2.fromOffset(jumpSz, jumpSz)
		customJumpBtn.Position = UDim2.new(1, -math.round(16 * sc), 1, -math.round(86 * sc))
		customJumpBtn.TextSize = math.clamp(math.round(10 * sc), 9, 12)

		for obj, entry in harmonized do
			if not obj.Parent then
				harmonized[obj] = nil
				continue
			end
			local kind = entry.Kind
			if kind == "Primary" then
				local sz = math.round(64 * sc)
				obj.Size = UDim2.fromOffset(sz, sz)
				placeAtPhysicalBottomRight(obj, math.round(52 * sc), math.round(24 * sc), vp)
			elseif kind == "Dodge" then
				local sz = math.round(46 * sc)
				obj.Size = UDim2.fromOffset(sz, sz)
				placeAtPhysicalBottomRight(obj, math.round(128 * sc), math.round(18 * sc), vp)
			elseif kind == "AdsHeavy" then
				local sz = math.round(46 * sc)
				obj.Size = UDim2.fromOffset(sz, sz)
				placeAtPhysicalBottomRight(obj, math.round(122 * sc), math.round(76 * sc), vp)
			elseif kind == "RldLock" then
				local sz = math.round(44 * sc)
				obj.Size = UDim2.fromOffset(sz, sz)
				placeAtPhysicalBottomRight(obj, math.round(68 * sc), math.round(104 * sc), vp)
			elseif kind == "Crouch" then
				local sz = math.round(38 * sc)
				obj.Size = UDim2.fromOffset(sz, sz)
				placeAtPhysicalBottomRight(obj, math.round(182 * sc), math.round(18 * sc), vp)
			elseif kind == "Prone" then
				local sz = math.round(38 * sc)
				obj.Size = UDim2.fromOffset(sz, sz)
				placeAtPhysicalBottomRight(obj, math.round(226 * sc), math.round(18 * sc), vp)
			elseif kind == "Flashlight" then
				obj.Size = UDim2.fromOffset(math.round(38 * sc), math.round(26 * sc))
				placeAtPhysicalTopRight(obj, 202, safeTopY, vp)
			elseif kind == "Suppressor" then
				if entry.ScaleInst then
					entry.ScaleInst.Scale = 0.76 * sc
				end
				placeAtPhysicalTopLeft(obj, 64, 54)
			elseif kind == "Swap" then
				obj.Size = UDim2.fromOffset(math.round(34 * sc), math.round(30 * sc))
				placeAtPhysicalTopLeft(obj, 64, 82)
			elseif kind == "Decoy" then
				if entry.ScaleInst then
					entry.ScaleInst.Scale = 0.78 * sc
				end
				placeAtPhysicalTopLeft(obj, 64 + math.round(38 * sc), 82)
			end
		end
	end

	local function registerHarmonizedButton(btn: TextButton)
		if harmonized[btn] then
			return
		end
		local ok, sg = isEligibleHudDescendant(btn)
		if not ok or not sg then
			return
		end

		local t = trimUpper(btn.Text)

		-- Adopt standalone FocusScanGui button if present so it doesn't block Bottom-Center Weapon Strip
		if sg.Name == "FocusScanGui" or string.find(t, "FOCUS SCAN", 1, true) ~= nil then
			externalFocusScanBtn = btn
			btn.Visible = false
			return
		end

		if t == "FIRE" or t == "LIGHT" or t == "ATK" then
			relaxParentContainerIfNeeded(btn)
			ensureFullCircle(btn)
			btn.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
			btn.BackgroundTransparency = 0.06
			btn.TextColor3 = Color3.fromRGB(14, 14, 16)
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 14
			local st = ensureStroke(btn, Color3.fromRGB(255, 196, 120), 1.6, 0.15)
			if t == "LIGHT" then
				textReentryGuard[btn] = true
				btn.Text = "ATK"
				textReentryGuard[btn] = false
			end
			table.insert(
				conns,
				btn:GetPropertyChangedSignal("Text"):Connect(function()
					if textReentryGuard[btn] then
						return
					end
					if trimUpper(btn.Text) == "LIGHT" then
						textReentryGuard[btn] = true
						btn.Text = "ATK"
						textReentryGuard[btn] = false
					end
				end)
			)
			harmonized[btn] = { Target = btn, Kind = "Primary", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		elseif t == "DODGE" then
			relaxParentContainerIfNeeded(btn)
			ensureFullCircle(btn)
			btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			btn.BackgroundTransparency = 0.22
			btn.TextColor3 = ShdUiTheme.Colors.TextPrimary
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 12
			local st = ensureStroke(btn, ShdUiTheme.Colors.HairlineBright, 1.2, 0.28)
			harmonized[btn] = { Target = btn, Kind = "Dodge", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		elseif t == "ADS" or t == "HEAVY" then
			relaxParentContainerIfNeeded(btn)
			ensureFullCircle(btn)
			btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			btn.BackgroundTransparency = 0.22
			btn.TextColor3 = ShdUiTheme.Colors.TextPrimary
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 12
			local st = ensureStroke(btn, ShdUiTheme.Colors.HairlineBright, 1.2, 0.28)
			harmonized[btn] = { Target = btn, Kind = "AdsHeavy", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		elseif t == "LOCK" or string.sub(t, 1, 3) == "RLD" then
			relaxParentContainerIfNeeded(btn)
			ensureFullCircle(btn)
			btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			btn.BackgroundTransparency = 0.22
			btn.TextColor3 = ShdUiTheme.Colors.SignalOrange
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 11
			local st = ensureStroke(btn, ShdUiTheme.Colors.SignalOrange, 1.1, 0.35)
			harmonized[btn] = { Target = btn, Kind = "RldLock", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		elseif t == "CROUCH" then
			relaxParentContainerIfNeeded(btn)
			ensureFullCircle(btn)
			btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			btn.BackgroundTransparency = 0.26
			btn.TextColor3 = ShdUiTheme.Colors.PostureCyan
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 11
			textReentryGuard[btn] = true
			btn.Text = "CRCH"
			textReentryGuard[btn] = false
			local st = ensureStroke(btn, ShdUiTheme.Colors.PostureCyan, 1.1, 0.38)
			harmonized[btn] = { Target = btn, Kind = "Crouch", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		elseif t == "PRONE" then
			relaxParentContainerIfNeeded(btn)
			ensureFullCircle(btn)
			btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			btn.BackgroundTransparency = 0.26
			btn.TextColor3 = ShdUiTheme.Colors.PostureCyan
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 11
			textReentryGuard[btn] = true
			btn.Text = "PRN"
			textReentryGuard[btn] = false
			local st = ensureStroke(btn, ShdUiTheme.Colors.PostureCyan, 1.1, 0.38)
			harmonized[btn] = { Target = btn, Kind = "Prone", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		elseif string.sub(t, 1, 6) == "LIGHT:" then
			hasExternalFlashlightBtn = true
			relaxParentContainerIfNeeded(btn)
			ensureRoundedCorner(btn, 6)
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 12
			local st = ensureStroke(btn, ShdUiTheme.Colors.HairlineBright, 1.1, 0.32)

			local function syncFlAppearance(rawText: string)
				local upper = trimUpper(rawText)
				local isOn = string.find(upper, "ON", 1, true) ~= nil
				btn.BackgroundColor3 = if isOn
					then Color3.fromRGB(52, 32, 12)
					else ShdUiTheme.Colors.Obsidian
				btn.BackgroundTransparency = if isOn then 0.08 else 0.18
				btn.TextColor3 = if isOn
					then ShdUiTheme.Colors.SignalOrange
					else ShdUiTheme.Colors.TextPrimary
				st.Color = if isOn
					then ShdUiTheme.Colors.SignalOrange
					else ShdUiTheme.Colors.HairlineBright
				st.Transparency = if isOn then 0.08 else 0.35
				textReentryGuard[btn] = true
				btn.Text = "FL"
				textReentryGuard[btn] = false
			end

			syncFlAppearance(t)
			table.insert(
				conns,
				btn:GetPropertyChangedSignal("Text"):Connect(function()
					if textReentryGuard[btn] then
						return
					end
					syncFlAppearance(btn.Text)
				end)
			)
			harmonized[btn] = { Target = btn, Kind = "Flashlight", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		elseif t == "SWAP" then
			relaxParentContainerIfNeeded(btn)
			ensureRoundedCorner(btn, 6)
			btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
			btn.BackgroundTransparency = 0.22
			btn.TextColor3 = ShdUiTheme.Colors.TextPrimary
			btn.FontFace = ShdUiTheme.Fonts.Heavy
			btn.TextSize = 11
			textReentryGuard[btn] = true
			btn.Text = "SWP"
			textReentryGuard[btn] = false
			local st = ensureStroke(btn, ShdUiTheme.Colors.HairlineBright, 1.0, 0.35)
			harmonized[btn] = { Target = btn, Kind = "Swap", ScaleInst = nil, StrokeInst = st }
			applyAllHarmonizedPositions()
		end
	end

	local function findTopLevelHudCard(labelInst: TextLabel): GuiObject?
		local cur: Instance? = labelInst.Parent
		local candidate: GuiObject? = nil
		while cur and not cur:IsA("ScreenGui") do
			if cur:IsA("GuiObject") then
				if cur.BackgroundTransparency < 0.92 or cur:FindFirstChildOfClass("UIStroke") ~= nil then
					candidate = cur
				end
			end
			cur = cur.Parent
		end
		return candidate
	end

	local function registerHarmonizedLabelCard(lbl: TextLabel)
		local ok, _sg = isEligibleHudDescendant(lbl)
		if not ok then
			return
		end
		local t = trimUpper(lbl.Text)
		if string.sub(t, 1, 11) == "SUPPRESSOR:" then
			local card = findTopLevelHudCard(lbl)
			if card and not harmonized[card] then
				relaxParentContainerIfNeeded(card)
				local scInst = card:FindFirstChildOfClass("UIScale")
				if not scInst then
					scInst = Instance.new("UIScale")
					scInst.Parent = card
				end
				harmonized[card] = { Target = card, Kind = "Suppressor", ScaleInst = scInst, StrokeInst = nil }
				applyAllHarmonizedPositions()
			end
		elseif
			string.find(t, "THROW ", 1, true) ~= nil
			or string.find(t, "DECOY", 1, true) ~= nil
			or string.find(t, "SOUND LURE", 1, true) ~= nil
		then
			local card = findTopLevelHudCard(lbl)
			if card and not harmonized[card] then
				relaxParentContainerIfNeeded(card)
				local scInst = card:FindFirstChildOfClass("UIScale")
				if not scInst then
					scInst = Instance.new("UIScale")
					scInst.Parent = card
				end
				harmonized[card] = { Target = card, Kind = "Decoy", ScaleInst = scInst, StrokeInst = nil }
				applyAllHarmonizedPositions()
			end
		end
	end

	local function inspectGuiDescendant(inst: Instance)
		if inst:IsA("TextButton") then
			registerHarmonizedButton(inst)
			table.insert(
				conns,
				inst:GetPropertyChangedSignal("Text"):Connect(function()
					if not harmonized[inst] then
						registerHarmonizedButton(inst)
					end
				end)
			)
		elseif inst:IsA("TextLabel") then
			registerHarmonizedLabelCard(inst)
		end
	end

	for _, desc in playerGui:GetDescendants() do
		inspectGuiDescendant(desc)
	end

	table.insert(
		conns,
		playerGui.ChildAdded:Connect(function(child: Instance)
			if child.Name == "TouchGui" then
				hookTouchGui(child)
			end
		end)
	)
	table.insert(conns, playerGui.DescendantAdded:Connect(inspectGuiDescendant))

	local camNow = Workspace.CurrentCamera
	if camNow then
		table.insert(conns, camNow:GetPropertyChangedSignal("ViewportSize"):Connect(applyAllHarmonizedPositions))
	end
	table.insert(
		conns,
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			local c = Workspace.CurrentCamera
			if c then
				table.insert(conns, c:GetPropertyChangedSignal("ViewportSize"):Connect(applyAllHarmonizedPositions))
				applyAllHarmonizedPositions()
			end
		end)
	)

	-- Live frame update: sustain hold-to-jump, update SCAN cooldown bar, and auto-hide harmonized combat GUIs during SHD Terminal
	table.insert(
		conns,
		RunService.RenderStepped:Connect(function()
			local now = os.clock()
			if activeJumpInput ~= nil then
				tryTriggerHumanoidJump()
			end

			-- Update SCAN button active / cooldown bar
			local rawActive = localPlayer:GetAttribute("ShdFocusScanActiveUntil")
			local rawCd = localPlayer:GetAttribute("ShdFocusScanCooldownUntil")
			local activeUntil = if typeof(rawActive) == "number" then rawActive else 0.0
			local cdUntil = if typeof(rawCd) == "number" then rawCd else 0.0

			if now < activeUntil then
				local dur = math.max(0.1, MonsterConfig.FocusScanDurationSec)
				local ratio = math.clamp((activeUntil - now) / dur, 0.0, 1.0)
				scanCdFill.Visible = true
				scanCdFill.BackgroundColor3 = ShdUiTheme.Colors.PostureCyan
				scanCdFill.Size = UDim2.new(ratio, 0, 0, 2)
				scanBtn.Text = "ON"
				scanBtn.TextColor3 = ShdUiTheme.Colors.PostureCyan
				scanStroke.Color = ShdUiTheme.Colors.PostureCyan
			elseif now < cdUntil then
				local cd = math.max(0.1, MonsterConfig.FocusScanCooldownSec)
				local rem = cdUntil - now
				local ratio = math.clamp(rem / cd, 0.0, 1.0)
				scanCdFill.Visible = true
				scanCdFill.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
				scanCdFill.Size = UDim2.new(ratio, 0, 0, 2)
				scanBtn.Text = string.format("%ds", math.max(1, math.ceil(rem)))
				scanBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
				scanStroke.Color = ShdUiTheme.Colors.SignalOrange
			else
				if scanCdFill.Visible then
					scanCdFill.Visible = false
					scanBtn.Text = "SCAN"
					scanBtn.TextColor3 = ShdUiTheme.Colors.PostureCyan
					scanStroke.Color = ShdUiTheme.Colors.PostureCyan
				end
			end

			-- Auto-hide harmonized external combat ScreenGuis when SHD Terminal [BAG] is open
			local hideForTerminal = (localPlayer:GetAttribute("ShdTerminalOpen") == true)
			if hideForTerminal then
				for obj in harmonized do
					local sg = obj:FindFirstAncestorOfClass("ScreenGui")
					if sg and sg.Enabled then
						sg.Enabled = false
						hiddenExternalGuis[sg] = true
					end
				end
			elseif next(hiddenExternalGuis) ~= nil then
				for sg in hiddenExternalGuis do
					if sg.Parent then
						sg.Enabled = true
					end
				end
				table.clear(hiddenExternalGuis)
			end
		end)
	)

	applyAllHarmonizedPositions()

	gui.Destroying:Connect(function()
		activeJumpInput = nil
		for sg in hiddenExternalGuis do
			if sg.Parent then
				sg.Enabled = true
			end
		end
		table.clear(hiddenExternalGuis)
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
	end)

	local handle: DockHandle = {
		UpdateMedsAndCarry = function(
			_self: DockHandle,
			isWounded: boolean,
			isCarrying: boolean,
			carryingWho: string,
			counts: { [MedicalItemId]: number },
			urgentMed: { [MedicalItemId]: boolean }
		)
			medBar.Visible = isWounded
			if isWounded then
				local pulse = (0.5 + 0.5 * math.sin(os.clock() * 8.5)) > 0.4
				for _, spec in MED_SPECS do
					local slot = medSlots[spec.Id]
					local cnt = counts[spec.Id] or 0
					local isUrgent = urgentMed[spec.Id] == true
					slot.CountLbl.Text = tostring(cnt)
					if cnt <= 0 then
						slot.Button.BackgroundTransparency = 0.48
						slot.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
						slot.CountLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
						slot.Stroke.Color = ShdUiTheme.Colors.Hairline
						slot.Stroke.Transparency = 0.65
					elseif isUrgent then
						slot.Button.BackgroundTransparency = 0.08
						slot.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
						slot.CountLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
						slot.Stroke.Color = if pulse
							then ShdUiTheme.Colors.SignalOrange
							else ShdUiTheme.Colors.CriticalRed
						slot.Stroke.Transparency = 0.05
					else
						slot.Button.BackgroundTransparency = 0.16
						slot.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
						slot.CountLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
						slot.Stroke.Color = ShdUiTheme.Colors.SafeEmerald
						slot.Stroke.Transparency = 0.4
					end
				end
			end

			carryBtn.Visible = isCarrying
			if isCarrying then
				carryBtn.Position = if isWounded
					then UDim2.new(0.5, 0, 1, -80)
					else UDim2.new(0.5, 0, 1, -48)
				carryBtn.Text = string.format("DROP %s", carryingWho)
			end
		end,
		HideCarry = function(_self: DockHandle)
			medBar.Visible = false
			carryBtn.Visible = false
		end,
	}

	return handle
end

function ShdWaistHudMobileLayout.CreateHoloExtras(
	_holoRoot: Frame,
	_callbacks: WaistLayoutCallbacks
): HoloExtrasHandle
	return {
		Update = function(
			_self: HoloExtrasHandle,
			_snaps: { any },
			_isWounded: boolean,
			_isCarrying: boolean,
			_carryingWho: string,
			_counts: { [MedicalItemId]: number },
			_urgentMed: { [MedicalItemId]: boolean }
		)
			-- Mobile keeps the 3D Waist Hologram compact (1 vitals row only); weapons & meds live in 2D thumb zones.
		end,
	}
end

return ShdWaistHudMobileLayout