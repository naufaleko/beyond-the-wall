--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local MobileHudLayout = require(script.Parent.Parent:WaitForChild("MobileHudLayout"))
local ShdIcons = require(script.Parent.Parent:WaitForChild("ShdIcons"))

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
	Icon: Frame,
	CountLbl: TextLabel,
}

local ShdWaistHudMobileLayout = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local function ensureFullCircle(guiObj: GuiObject)
	local corner = guiObj:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = guiObj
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

ShdWaistHudMobileLayout.Spec = {
	TopRightSize = Vector2.new(MobileHudLayout.TelemetryWidth, 210),
	StealthEyePos = UDim2.new(0.5, 0, 1, -MobileHudLayout.StealthBottom),
	CanvasW = 296,
	CanvasH = 108,
	BaseSizeStuds = Vector2.new(1.78, 0.65),
	Interactive = false,
	ScanTrackY = 68,
	AmmoSubEmpty = "UNARMED",
	AngularHeightFrac = 0.178,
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

	-- ==================== 1. BAG (Focus Scan lives in MobileControlsClient) ====================
	local bagBtn = Instance.new("TextButton")
	bagBtn.Name = "BagTerminalBtn"
	bagBtn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	bagBtn.BackgroundTransparency = 0.34
	bagBtn.BorderSizePixel = 0
	bagBtn.Parent = gui
	ShdIcons.Decorate(bagBtn, "Bag", "BAG", ShdUiTheme.Colors.TextPrimary)
	MobileHudLayout.PlaceTopRight(bagBtn, "Bag")

	table.insert(
		conns,
		bagBtn.Activated:Connect(function()
			callbacks.OnOpenTerminal()
		end)
	)

	-- ==================== 2. CONDITIONAL MEDICAL PILL BAR (B/S/M) & CARRY DROP PILL ====================
	local medBar = Instance.new("Frame")
	medBar.Name = "MobileConditionalMedBar"
	medBar.AnchorPoint = Vector2.new(0.5, 1)
	medBar.Position = UDim2.new(0.5, MobileHudLayout.MedBarOffsetX, 1, -MobileHudLayout.RowBottom)
	medBar.Size = UDim2.fromOffset(172, 44)
	medBar.BackgroundTransparency = 1
	medBar.Visible = false
	medBar.Parent = gui

	local medScale = Instance.new("UIScale")
	medScale.Scale = 1
	medScale.Parent = medBar

	local medLayout = Instance.new("UIListLayout")
	medLayout.FillDirection = Enum.FillDirection.Horizontal
	medLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	medLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	medLayout.Padding = UDim.new(0, 5)
	medLayout.SortOrder = Enum.SortOrder.LayoutOrder
	medLayout.Parent = medBar

	local MED_SPECS: { { Id: MedicalItemId, Icon: string, Order: number } } = {
		{ Id = "Bandage", Icon = "Bandage", Order = 1 },
		{ Id = "Splint", Icon = "Splint", Order = 2 },
		{ Id = "FieldMedkit", Icon = "Medkit", Order = 3 },
	}

	local medSlots: { [MedicalItemId]: MedPillSlot } = {}
	for _, spec in MED_SPECS do
		local pill = Instance.new("TextButton")
		pill.Name = "Med_" .. spec.Id
		pill.Size = UDim2.fromOffset(54, 44)
		pill.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		pill.BackgroundTransparency = 0.14
		pill.BorderSizePixel = 0
		pill.Text = ""
		pill.AutoButtonColor = true
		pill.LayoutOrder = spec.Order
		pill.Parent = medBar
		ShdUiTheme.AddCorner(pill, 6)
		local pillStroke = ShdUiTheme.AddStroke(pill, ShdUiTheme.Colors.SafeEmerald, 1.1, 0.38)

		local medIcon = ShdIcons.Create(pill, spec.Icon, 22, ShdUiTheme.Colors.TextPrimary, pill.ZIndex + 1)
		medIcon.Position = UDim2.new(0, 18, 0.5, 0)

		local countLbl = Instance.new("TextLabel")
		countLbl.Position = UDim2.fromOffset(30, 0)
		countLbl.Size = UDim2.new(1, -35, 1, 0)
		countLbl.BackgroundTransparency = 1
		countLbl.FontFace = ShdUiTheme.Fonts.Heavy
		countLbl.TextSize = 16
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
			Icon = medIcon,
			CountLbl = countLbl,
		}
	end

	local carryBtn = Instance.new("TextButton")
	carryBtn.Name = "MobileCarryDropPill"
	carryBtn.AnchorPoint = Vector2.new(0, 1)
	carryBtn.Position = UDim2.new(0.5, MobileHudLayout.CarryLeftX, 1, -MobileHudLayout.CarryBottom)
	carryBtn.TextTruncate = Enum.TextTruncate.AtEnd
	carryBtn.Size = UDim2.fromOffset(142, 44)
	carryBtn.BorderSizePixel = 0
	carryBtn.FontFace = ShdUiTheme.Fonts.Heavy
	carryBtn.TextSize = 14
	carryBtn.Text = "Put down"
	carryBtn.AutoButtonColor = false
	carryBtn.Visible = false
	ShdUiTheme.ApplyDivisionAmberBar(carryBtn)
	ShdUiTheme.AddCorner(carryBtn, 6)
	carryBtn.Parent = gui

	table.insert(
		conns,
		carryBtn.Activated:Connect(function()
			callbacks.OnDropCarry()
		end)
	)

	-- ==================== 3. OPTION 2 STEALTH GLASS JUMP RING + DEFAULT JUMP SUPPRESSOR ====================
	local customJumpBtn = Instance.new("TextButton")
	customJumpBtn.Name = "ShdCustomJumpArcBtn"
	MobileHudLayout.PlaceThumb(customJumpBtn, "Jump")
	customJumpBtn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	customJumpBtn.BackgroundTransparency = 0.34
	customJumpBtn.BorderSizePixel = 0
	customJumpBtn.Text = ""
	customJumpBtn.AutoButtonColor = false
	customJumpBtn.Parent = gui
	ensureFullCircle(customJumpBtn)
	local jumpStroke = ensureStroke(customJumpBtn, ShdUiTheme.Colors.HairlineBright, 1.2, 0.56)

	local jumpIcon, jumpTextLbl = ShdIcons.Decorate(customJumpBtn, "Jump", "JUMP", ShdUiTheme.Colors.TextPrimary)

	local activeJumpInput: InputObject? = nil

	local function setJumpVisualPressed(pressed: boolean)
		local iconCol = if pressed then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextPrimary
		customJumpBtn.BackgroundColor3 = if pressed
			then Color3.fromRGB(14, 12, 10)
			else ShdUiTheme.Colors.Obsidian
		customJumpBtn.BackgroundTransparency = if pressed then 0.22 else 0.34
		jumpStroke.Color = if pressed then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.HairlineBright
		jumpStroke.Transparency = if pressed then 0.08 else 0.56
		jumpStroke.Thickness = if pressed then 1.6 else 1.2
		jumpTextLbl.TextColor3 = if pressed then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextSecondary
		ShdIcons.SetColor(jumpIcon, iconCol)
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

	-- Permanently hide Roblox's 70x70 TouchGui.TouchControlFrame.JumpButton while leaving DynamicThumbstick untouched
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

	table.insert(
		conns,
		playerGui.ChildAdded:Connect(function(child: Instance)
			if child.Name == "TouchGui" then
				hookTouchGui(child)
			end
		end)
	)

	table.insert(
		conns,
		RunService.RenderStepped:Connect(function()
			local terminalOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
			customJumpBtn.Visible = not terminalOpen
			bagBtn.Visible = not terminalOpen
			if activeJumpInput ~= nil then
				tryTriggerHumanoidJump()
			end
		end)
	)

	gui.Destroying:Connect(function()
		activeJumpInput = nil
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
			-- The downed interaction row borrows this space while it is open
			local downedMenuOpen = localPlayer:GetAttribute("ShdDownedMenuOpen") == true
			medBar.Visible = isWounded and not downedMenuOpen
			if isWounded then
				local pulse = (0.5 + 0.5 * math.sin(os.clock() * 8.5)) > 0.4
				for _, spec in MED_SPECS do
					local slot = medSlots[spec.Id]
					local cnt = counts[spec.Id] or 0
					local isUrgent = urgentMed[spec.Id] == true
					slot.CountLbl.Text = tostring(cnt)
					if cnt <= 0 then
						slot.Button.BackgroundTransparency = 0.48
						ShdIcons.SetColor(slot.Icon, ShdUiTheme.Colors.TextMuted)
						slot.CountLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
						slot.Stroke.Color = ShdUiTheme.Colors.Hairline
						slot.Stroke.Transparency = 0.65
					elseif isUrgent then
						slot.Button.BackgroundTransparency = 0.08
						ShdIcons.SetColor(slot.Icon, ShdUiTheme.Colors.SignalOrange)
						slot.CountLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
						slot.Stroke.Color = if pulse
							then ShdUiTheme.Colors.SignalOrange
							else ShdUiTheme.Colors.CriticalRed
						slot.Stroke.Transparency = 0.05
					else
						slot.Button.BackgroundTransparency = 0.16
						ShdIcons.SetColor(slot.Icon, ShdUiTheme.Colors.TextPrimary)
						slot.CountLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
						slot.Stroke.Color = ShdUiTheme.Colors.HairlineBright
						slot.Stroke.Transparency = 0.4
					end
				end
			end

			carryBtn.Visible = isCarrying
			if isCarrying then
				carryBtn.Text = string.format("Put down %s", carryingWho)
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
			-- Mobile keeps the 3D Waist Hologram to 1 compact vitals row; weapon slots & meds live in 2D thumb zones.
		end,
	}
end

return ShdWaistHudMobileLayout