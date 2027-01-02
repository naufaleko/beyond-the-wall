--!strict

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))
local SoundVariants = require(Shared:WaitForChild("SoundVariants"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local VehicleConfig = require(SurvivalShared:WaitForChild("VehicleConfig"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type TrailerCargoSnapshot = VehicleConfig.TrailerCargoSnapshot
type WheelMountDef = VehicleConfig.WheelMountDef

export type DevVehicleController = {
	Destroy: (self: DevVehicleController) -> (),
}

type WheelRuntimeState = {
	PrevCompression: number,
	SpinRad: number,
	MountAtt: Attachment?,
	ForceObj: VectorForce?,
}

type ActiveRigTrack = {
	RootModel: Model,
	PickupModel: Model,
	TrailerModel: Model?,
	PickupChassis: BasePart,
	TrailerChassis: BasePart?,
	Seat: VehicleSeat,
	Seats: { Seat | VehicleSeat },
	PickupForce: VectorForce,
	TrailerForce: VectorForce?,
	SteeringWheelAtt: Attachment?,
	WheelGripL: Attachment?,
	WheelGripR: Attachment?,
	DoorGripAtts: { [number]: Attachment },
	PickupWheels: { [string]: WheelRuntimeState },
	TrailerWheels: { [string]: WheelRuntimeState },
	HeadingYawRad: number,
	YawVelRad: number,
	SteerAngleRad: number,
	BodyRollRad: number,
	BodyRollVel: number,
	BodyPitchRad: number,
	BodyPitchVel: number,
	CurrentGrip: number,
	CurrentSurfaceName: string,
	CurrentSlipRatio: number,
	LastBrakingSent: boolean,
	LastSteerSent: number,
	LastSteerSentAt: number,
}

local DevVehicleController = {}

local ATTR = VehicleConfig.Attributes
local TWO_PI = math.pi * 2.0

local function formatMaterialName(matId: string): string
	local matDef = BackpackConfig.Materials[matId]
	if matDef and typeof(matDef.DisplayName) == "string" then
		return matDef.DisplayName
	end
	return matId
end

local function surfaceLabel(mat: Enum.Material): string
	if mat == Enum.Material.Asphalt or mat == Enum.Material.Concrete or mat == Enum.Material.Pavement or mat == Enum.Material.Cobblestone then
		return "ASPHALT"
	elseif mat == Enum.Material.Mud then
		return "MUD"
	elseif mat == Enum.Material.Sand then
		return "SAND"
	elseif mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass or mat == Enum.Material.Ground then
		return "OFFROAD"
	elseif mat == Enum.Material.Rock or mat == Enum.Material.Slate then
		return "ROCK"
	end
	return string.upper(mat.Name)
end

function DevVehicleController.new(survivalRemotes: SurvivalRemoteBundle): DevVehicleController
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local connections: { RBXScriptConnection } = {}
	local allRigs: { [Model]: ActiveRigTrack } = {}
	local activeRig: ActiveRigTrack? = nil
	local activeSeatIndex = 0

	local cargoActionRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleCargoAction, 10) :: RemoteEvent?
	local cargoSyncRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleCargoSync, 10) :: RemoteEvent?
	local lightToggleRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleLightToggle, 10) :: RemoteEvent?
	local seatActionRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleSeatAction, 10) :: RemoteEvent?
	local impactLaunchRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleImpactLaunch, 10) :: RemoteEvent?
	local impactReportRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleImpactReport, 10) :: RemoteEvent?
	local localImpactCooldowns: { [Model]: number } = {}

	if impactLaunchRemote then
		table.insert(
			connections,
			impactLaunchRemote.OnClientEvent:Connect(function(rawVel: unknown)
				if typeof(rawVel) ~= "Vector3" then
					return
				end
				local char = localPlayer.Character
				if not char then
					return
				end
				local launchVel = rawVel :: Vector3
				local hum = char:FindFirstChildOfClass("Humanoid")
				local function applyPlayerLaunch()
					if not char.Parent then
						return
					end
					if hum and hum.Health > 0 and launchVel.Magnitude >= 16.0 then
						hum:ChangeState(Enum.HumanoidStateType.Physics)
					end
					for _, pName in { "HumanoidRootPart", "UpperTorso", "LowerTorso" } do
						local limb = char:FindFirstChild(pName)
						if limb and limb:IsA("BasePart") and not limb.Anchored then
							limb.AssemblyLinearVelocity = launchVel
						end
					end
				end
				applyPlayerLaunch()
				task.defer(applyPlayerLaunch)
			end)
		)
	end

	-- =========================================================================
	-- 1. COMPACT DRIVING HUD (Speedometer, Gear, Traction Surface, Cargo Count)
	-- =========================================================================
	local hudGui = Instance.new("ScreenGui")
	hudGui.Name = "DevVehicleHudGui"
	hudGui.ResetOnSpawn = false
	hudGui.DisplayOrder = 32
	hudGui.Enabled = false
	hudGui.Parent = playerGui

	local hudCard = Instance.new("Frame")
	hudCard.AnchorPoint = Vector2.new(0.5, 1)
	hudCard.Position = UDim2.new(0.5, 0, 1, -24)
	hudCard.Size = UDim2.fromOffset(316, 104)
	hudCard.BackgroundColor3 = Color3.fromRGB(14, 15, 17)
	hudCard.BackgroundTransparency = 0.14
	hudCard.BorderSizePixel = 0
	hudCard.Parent = hudGui
	ShdUiTheme.AddCorner(hudCard, 8)
	ShdUiTheme.AddStroke(hudCard, ShdUiTheme.Colors.SignalOrange, 1.2, 0.28)

	-- Compact left telemetry column (speed, gear, surface, status)
	local speedLbl = Instance.new("TextLabel")
	speedLbl.Position = UDim2.fromOffset(10, 8)
	speedLbl.Size = UDim2.fromOffset(78, 32)
	speedLbl.BackgroundTransparency = 1
	speedLbl.FontFace = ShdUiTheme.Fonts.Heavy
	speedLbl.TextSize = 28
	speedLbl.TextXAlignment = Enum.TextXAlignment.Left
	speedLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	speedLbl.Text = "0"
	speedLbl.Parent = hudCard

	local unitLbl = Instance.new("TextLabel")
	unitLbl.Position = UDim2.fromOffset(10, 40)
	unitLbl.Size = UDim2.fromOffset(80, 16)
	unitLbl.BackgroundTransparency = 1
	unitLbl.FontFace = ShdUiTheme.Fonts.Body
	unitLbl.TextSize = 12
	unitLbl.TextXAlignment = Enum.TextXAlignment.Left
	unitLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	unitLbl.Text = "KM/H · N"
	unitLbl.Parent = hudCard

	local surfaceLbl = Instance.new("TextLabel")
	surfaceLbl.Position = UDim2.fromOffset(10, 58)
	surfaceLbl.Size = UDim2.fromOffset(80, 16)
	surfaceLbl.BackgroundTransparency = 1
	surfaceLbl.FontFace = ShdUiTheme.Fonts.Bold
	surfaceLbl.TextSize = 12
	surfaceLbl.TextXAlignment = Enum.TextXAlignment.Left
	surfaceLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
	surfaceLbl.Text = "ASPHALT"
	surfaceLbl.Parent = hudCard

	local cargoHudLbl = Instance.new("TextLabel")
	cargoHudLbl.Position = UDim2.fromOffset(10, 76)
	cargoHudLbl.Size = UDim2.fromOffset(80, 16)
	cargoHudLbl.BackgroundTransparency = 1
	cargoHudLbl.FontFace = ShdUiTheme.Fonts.Body
	cargoHudLbl.TextSize = 12
	cargoHudLbl.TextXAlignment = Enum.TextXAlignment.Left
	cargoHudLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	cargoHudLbl.Text = "CARGO: 0"
	cargoHudLbl.Parent = hudCard

	-- Sleek 2x2 PUBG-style cabin seat grid (DRV/FR front, RL/RR rear)
	local seatRow = Instance.new("Frame")
	seatRow.Name = "VehicleSeatGrid"
	seatRow.Position = UDim2.fromOffset(96, 8)
	seatRow.Size = UDim2.fromOffset(122, 86)
	seatRow.BackgroundTransparency = 1
	seatRow.Parent = hudCard

	local hoodBar = Instance.new("Frame")
	hoodBar.Name = "FrontIndicator"
	hoodBar.Position = UDim2.fromOffset(18, 0)
	hoodBar.Size = UDim2.fromOffset(86, 3)
	hoodBar.BackgroundColor3 = ShdUiTheme.Colors.HairlineBright
	hoodBar.BackgroundTransparency = 0.25
	hoodBar.BorderSizePixel = 0
	hoodBar.Parent = seatRow
	ShdUiTheme.AddCorner(hoodBar, 2)

	local seatBtns: { TextButton } = {}
	local seatStrokes: { UIStroke } = {}
	local gridCoords = {
		{ X = 0, Y = 8 }, -- DRV (front-left)
		{ X = 64, Y = 8 }, -- FR (front-right)
		{ X = 0, Y = 49 }, -- RL (rear-left)
		{ X = 64, Y = 49 }, -- RR (rear-right)
	}
	for i, sDef in VehicleConfig.SeatDefs do
		local gc = gridCoords[i] or { X = 0, Y = 8 }
		local sb = Instance.new("TextButton")
		sb.Name = "SeatBtn_" .. sDef.ShortLabel
		sb.Position = UDim2.fromOffset(gc.X, gc.Y)
		sb.Size = UDim2.fromOffset(58, 36)
		sb.BackgroundColor3 = Color3.fromRGB(29, 30, 32)
		sb.BorderSizePixel = 0
		sb.FontFace = ShdUiTheme.Fonts.Heavy
		sb.TextSize = 13
		sb.TextColor3 = ShdUiTheme.Colors.TextPrimary
		sb.Text = sDef.ShortLabel
		sb.AutoButtonColor = true
		sb.Parent = seatRow
		ShdUiTheme.AddCorner(sb, 5)
		local stStroke = ShdUiTheme.AddStroke(sb, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		local targetSeatIdx = sDef.Index
		sb.Activated:Connect(function()
			if not seatActionRemote or not activeRig or targetSeatIdx == activeSeatIndex then
				return
			end
			local sObj = activeRig.Seats[targetSeatIdx]
			if sObj and sObj.Occupant ~= nil then
				return
			end
			seatActionRemote:FireServer("SwitchSeat", targetSeatIdx)
		end)
		seatBtns[i] = sb
		seatStrokes[i] = stStroke
	end

	-- Right stacked action buttons (Access toggle + Exit [E])
	local accessBtn = Instance.new("TextButton")
	accessBtn.Name = "VehicleAccessBtn"
	accessBtn.AnchorPoint = Vector2.new(1, 0)
	accessBtn.Position = UDim2.new(1, -10, 0, 16)
	accessBtn.Size = UDim2.fromOffset(80, 36)
	accessBtn.BackgroundColor3 = Color3.fromRGB(33, 34, 36)
	accessBtn.BorderSizePixel = 0
	accessBtn.FontFace = ShdUiTheme.Fonts.Heavy
	accessBtn.TextSize = 13
	accessBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	accessBtn.Text = "ALL"
	accessBtn.AutoButtonColor = true
	accessBtn.Parent = hudCard
	ShdUiTheme.AddCorner(accessBtn, 5)
	ShdUiTheme.AddStroke(accessBtn, ShdUiTheme.Colors.SignalOrange, 1.2, 0.3)
	accessBtn.Activated:Connect(function()
		if not seatActionRemote or not activeRig then
			return
		end
		if activeRig.PickupModel:GetAttribute(ATTR.OwnerUserId) ~= localPlayer.UserId then
			return
		end
		local cur = activeRig.PickupModel:GetAttribute(ATTR.AccessMode)
		local nextMode = if cur == "All" then "Party" elseif cur == "Party" then "Friends" else "All"
		seatActionRemote:FireServer("SetAccessMode", nextMode)
	end)

	local exitBtn = Instance.new("TextButton")
	exitBtn.Name = "VehicleExitBtn"
	exitBtn.AnchorPoint = Vector2.new(1, 0)
	exitBtn.Position = UDim2.new(1, -10, 0, 57)
	exitBtn.Size = UDim2.fromOffset(80, 36)
	exitBtn.BackgroundColor3 = Color3.fromRGB(48, 24, 28)
	exitBtn.BorderSizePixel = 0
	exitBtn.FontFace = ShdUiTheme.Fonts.Heavy
	exitBtn.TextSize = 13
	exitBtn.TextColor3 = Color3.fromRGB(255, 168, 168)
	exitBtn.Text = "EXIT [E]"
	exitBtn.AutoButtonColor = true
	exitBtn.Parent = hudCard
	ShdUiTheme.AddCorner(exitBtn, 5)
	ShdUiTheme.AddStroke(exitBtn, Color3.fromRGB(226, 85, 85), 1.2, 0.25)

	local seatCountLbl = Instance.new("TextLabel")
	seatCountLbl.Name = "SeatCountLabel"
	seatCountLbl.Position = UDim2.fromOffset(96, 1)
	seatCountLbl.Size = UDim2.fromOffset(122, 12)
	seatCountLbl.BackgroundTransparency = 1
	seatCountLbl.FontFace = ShdUiTheme.Fonts.Body
	seatCountLbl.TextSize = 12
	seatCountLbl.TextXAlignment = Enum.TextXAlignment.Center
	seatCountLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	seatCountLbl.Text = "1/4"
	seatCountLbl.Visible = false
	seatCountLbl.Parent = hudCard

	local hintLbl = Instance.new("TextLabel")
	hintLbl.Size = UDim2.fromOffset(1, 1)
	hintLbl.Visible = false
	hintLbl.Parent = hudCard

	-- =========================================================================
	-- 2. TRAILER CARGO TRANSFER MODAL (Clean, 44px Tap Targets, WCAG AA)
	-- =========================================================================
	local cargoGui = Instance.new("ScreenGui")
	cargoGui.Name = "DevTrailerCargoGui"
	cargoGui.ResetOnSpawn = false
	cargoGui.DisplayOrder = 72
	cargoGui.Enabled = false
	cargoGui.Parent = playerGui

	local activeTrailerId: string? = nil

	local cargoPanel = Instance.new("Frame")
	cargoPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	cargoPanel.Position = UDim2.fromScale(0.5, 0.5)
	cargoPanel.Size = UDim2.fromOffset(660, 460)
	cargoPanel.BackgroundColor3 = Color3.fromRGB(14, 15, 17)
	cargoPanel.BackgroundTransparency = 0.04
	cargoPanel.BorderSizePixel = 0
	cargoPanel.Parent = cargoGui
	ShdUiTheme.AddStroke(cargoPanel, ShdUiTheme.Colors.SignalOrange, 1.4, 0.2)

	local cargoHeader = Instance.new("Frame")
	cargoHeader.Size = UDim2.new(1, 0, 0, 48)
	cargoHeader.BackgroundColor3 = Color3.fromRGB(22, 23, 25)
	cargoHeader.BorderSizePixel = 0
	cargoHeader.Parent = cargoPanel

	local cargoTitle = Instance.new("TextLabel")
	cargoTitle.Position = UDim2.fromOffset(16, 0)
	cargoTitle.Size = UDim2.new(1, -120, 1, 0)
	cargoTitle.BackgroundTransparency = 1
	cargoTitle.FontFace = ShdUiTheme.Fonts.Heavy
	cargoTitle.TextSize = 18
	cargoTitle.TextXAlignment = Enum.TextXAlignment.Left
	cargoTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
	cargoTitle.Text = "LOOT TRAILER CARGO BED (0 ITEMS)"
	cargoTitle.Parent = cargoHeader

	local cargoCloseBtn = Instance.new("TextButton")
	cargoCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
	cargoCloseBtn.Position = UDim2.new(1, -8, 0.5, 0)
	cargoCloseBtn.Size = UDim2.fromOffset(88, 44)
	cargoCloseBtn.BackgroundColor3 = Color3.fromRGB(35, 36, 38)
	cargoCloseBtn.BorderSizePixel = 0
	cargoCloseBtn.FontFace = ShdUiTheme.Fonts.Bold
	cargoCloseBtn.TextSize = 14
	cargoCloseBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	cargoCloseBtn.Text = "CLOSE"
	cargoCloseBtn.Parent = cargoHeader

	local function closeCargoModal()
		cargoGui.Enabled = false
		activeTrailerId = nil
		localPlayer:SetAttribute("ShdModalOpen", false)
	end

	cargoCloseBtn.Activated:Connect(closeCargoModal)

	-- Primary Bulk Action Bar
	local actionBar = Instance.new("Frame")
	actionBar.Position = UDim2.fromOffset(14, 58)
	actionBar.Size = UDim2.new(1, -28, 0, 44)
	actionBar.BackgroundTransparency = 1
	actionBar.Parent = cargoPanel

	local loadAllBtn = Instance.new("TextButton")
	loadAllBtn.Size = UDim2.new(0.5, -6, 1, 0)
	loadAllBtn.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	loadAllBtn.BorderSizePixel = 0
	loadAllBtn.FontFace = ShdUiTheme.Fonts.Bold
	loadAllBtn.TextSize = 14
	loadAllBtn.TextColor3 = Color3.fromRGB(13, 14, 16)
	loadAllBtn.Text = "LOAD ALL UNSECURED LOOT"
	loadAllBtn.Parent = actionBar

	local takeAllBtn = Instance.new("TextButton")
	takeAllBtn.Position = UDim2.new(0.5, 6, 0, 0)
	takeAllBtn.Size = UDim2.new(0.5, -6, 1, 0)
	takeAllBtn.BackgroundColor3 = Color3.fromRGB(37, 38, 40)
	takeAllBtn.BorderSizePixel = 0
	takeAllBtn.FontFace = ShdUiTheme.Fonts.Bold
	takeAllBtn.TextSize = 14
	takeAllBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	takeAllBtn.Text = "TAKE ALL TO BACKPACK"
	takeAllBtn.Parent = actionBar
	ShdUiTheme.AddStroke(takeAllBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.3)

	local function makeColumn(xScale: number, xOff: number, titleText: string): ScrollingFrame
		local col = Instance.new("Frame")
		col.Position = UDim2.new(xScale, xOff, 0, 114)
		col.Size = UDim2.new(0.5, -20, 1, -128)
		col.BackgroundColor3 = Color3.fromRGB(19, 20, 22)
		col.BorderSizePixel = 0
		col.Parent = cargoPanel
		ShdUiTheme.AddStroke(col, ShdUiTheme.Colors.HairlineBright, 1, 0.45)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 8)
		lbl.Size = UDim2.new(1, -24, 0, 24)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = ShdUiTheme.Fonts.Bold
		lbl.TextSize = 14
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
		lbl.Text = titleText
		lbl.Parent = col

		local sc = Instance.new("ScrollingFrame")
		sc.Position = UDim2.fromOffset(8, 36)
		sc.Size = UDim2.new(1, -16, 1, -44)
		sc.BackgroundTransparency = 1
		sc.BorderSizePixel = 0
		sc.ScrollBarThickness = 5
		sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
		sc.CanvasSize = UDim2.fromOffset(0, 0)
		sc.Parent = col

		local lay = Instance.new("UIListLayout")
		lay.Padding = UDim.new(0, 6)
		lay.SortOrder = Enum.SortOrder.Name
		lay.Parent = sc
		return sc
	end

	local bagScroll = makeColumn(0, 14, "IN YOUR BACKPACK (CLICK TO LOAD)")
	local trailerScroll = makeColumn(0.5, 6, "ON TRAILER BED (CLICK TO TAKE)")

	local function fireCargoAction(action: string, matId: string?)
		if cargoActionRemote and activeTrailerId then
			cargoActionRemote:FireServer({
				TrailerId = activeTrailerId,
				Action = action,
				MaterialId = matId,
			})
		end
	end

	loadAllBtn.Activated:Connect(function()
		fireCargoAction("DepositAllUnsecured", nil)
	end)
	takeAllBtn.Activated:Connect(function()
		fireCargoAction("WithdrawAll", nil)
	end)

	local function populateScroll(scroll: ScrollingFrame, mapData: { [string]: number }, btnLabel: string, onClick: (string) -> ())
		for _, child in scroll:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		local count = 0
		for matId, qty in mapData do
			if qty > 0 then
				count += 1
				local row = Instance.new("Frame")
				row.Name = formatMaterialName(matId)
				row.Size = UDim2.new(1, -4, 0, 44)
				row.BackgroundColor3 = Color3.fromRGB(26, 27, 29)
				row.BorderSizePixel = 0
				row.Parent = scroll

				local nameLbl = Instance.new("TextLabel")
				nameLbl.Position = UDim2.fromOffset(10, 0)
				nameLbl.Size = UDim2.new(1, -104, 1, 0)
				nameLbl.BackgroundTransparency = 1
				nameLbl.FontFace = ShdUiTheme.Fonts.Body
				nameLbl.TextSize = 14
				nameLbl.TextXAlignment = Enum.TextXAlignment.Left
				nameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
				nameLbl.Text = string.format("%s  (x%d)", formatMaterialName(matId), qty)
				nameLbl.Parent = row

				local actBtn = Instance.new("TextButton")
				actBtn.AnchorPoint = Vector2.new(1, 0.5)
				actBtn.Position = UDim2.new(1, -6, 0.5, 0)
				actBtn.Size = UDim2.fromOffset(82, 34)
				actBtn.BackgroundColor3 = Color3.fromRGB(36, 48, 68)
				actBtn.BorderSizePixel = 0
				actBtn.FontFace = ShdUiTheme.Fonts.Bold
				actBtn.TextSize = 14
				actBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
				actBtn.Text = btnLabel
				actBtn.Parent = row
				actBtn.Activated:Connect(function()
					onClick(matId)
				end)
			end
		end
		if count == 0 then
			local emptyLbl = Instance.new("TextLabel")
			emptyLbl.Size = UDim2.new(1, -8, 0, 44)
			emptyLbl.BackgroundTransparency = 1
			emptyLbl.FontFace = ShdUiTheme.Fonts.Body
			emptyLbl.TextSize = 14
			emptyLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
			emptyLbl.Text = "No materials here."
			emptyLbl.Parent = scroll
		end
	end

	if cargoSyncRemote then
		table.insert(
			connections,
			cargoSyncRemote.OnClientEvent:Connect(function(raw: unknown)
				if typeof(raw) ~= "table" then
					return
				end
				local snap = raw :: TrailerCargoSnapshot
				activeTrailerId = snap.TrailerId
				cargoTitle.Text = string.format("LOOT TRAILER CARGO BED (%d ITEMS)", snap.TotalItems)

				local combinedBag: { [string]: number } = {}
				for k, v in snap.PlayerUnsecured do
					combinedBag[k] = (combinedBag[k] or 0) + v
				end
				for k, v in snap.PlayerSecured do
					combinedBag[k] = (combinedBag[k] or 0) + v
				end

				populateScroll(bagScroll, combinedBag, "LOAD 1", function(matId: string)
					fireCargoAction("DepositOne", matId)
				end)
				populateScroll(trailerScroll, snap.TrailerMaterials, "TAKE 1", function(matId: string)
					fireCargoAction("WithdrawOne", matId)
				end)

				cargoGui.Enabled = true
				localPlayer:SetAttribute("ShdModalOpen", true)
			end)
		)
	end

	-- =========================================================================
	-- 3. VEHICLE DISCOVERY & REALISTIC RAYCAST PHYSICS SOLVER
	-- =========================================================================
	local function tryTrackRig(rootModel: Instance)
		if not rootModel:IsA("Model") or not string.find(rootModel.Name, "^DevVehicleRig_") then
			return
		end
		if allRigs[rootModel] then
			return
		end
		local pickup = rootModel:WaitForChild("Pickup4x4_Hilux", 5)
		if not pickup or not pickup:IsA("Model") then
			return
		end
		-- Track EVERY vehicle in Workspace (not just owned) so all players see grounded wheel/suspension/steer animation
		local pChassis = pickup:WaitForChild("Chassis", 5)
		local seat = pickup:WaitForChild("DriverSeat", 5)
		if not pChassis or not pChassis:IsA("BasePart") or not seat or not seat:IsA("VehicleSeat") then
			return
		end
		local seatsList: { Seat | VehicleSeat } = {}
		for _, sDef in VehicleConfig.SeatDefs do
			local found = pickup:FindFirstChild(sDef.Name)
			if found and (found:IsA("Seat") or found:IsA("VehicleSeat")) then
				table.insert(seatsList, found)
			elseif sDef.IsDriver then
				table.insert(seatsList, seat)
			end
		end
		local pForce = pChassis:WaitForChild("VehicleWorldForce", 5)
		if not (pForce and pForce:IsA("VectorForce")) then
			return
		end

		local trailerInst = rootModel:FindFirstChild("LootTrailer")
		local trailer: Model? = if trailerInst and trailerInst:IsA("Model") then trailerInst else nil
		local tChassis: BasePart? = nil
		local tForce: VectorForce? = nil
		if trailer then
			local tc = trailer:WaitForChild("TrailerChassis", 5)
			if tc and tc:IsA("BasePart") then
				tChassis = tc
				local tf = tc:WaitForChild("VehicleWorldForce", 5)
				if tf and tf:IsA("VectorForce") then
					tForce = tf
				end
			end
		end

		local pWheels: { [string]: WheelRuntimeState } = {}
		for _, w in VehicleConfig.Pickup.Wheels do
			local att = pChassis:WaitForChild("WheelMountAtt_" .. w.Id, 5)
			local wf = pChassis:WaitForChild("WheelForce_" .. w.Id, 5)
			pWheels[w.Id] = {
				PrevCompression = 0,
				SpinRad = 0,
				MountAtt = if att and att:IsA("Attachment") then att else nil,
				ForceObj = if wf and wf:IsA("VectorForce") then wf else nil,
			}
		end

		local tWheels: { [string]: WheelRuntimeState } = {}
		if tChassis then
			for _, w in VehicleConfig.Trailer.Wheels do
				local att = tChassis:WaitForChild("WheelMountAtt_" .. w.Id, 5)
				local wf = tChassis:WaitForChild("WheelForce_" .. w.Id, 5)
				tWheels[w.Id] = {
					PrevCompression = 0,
					SpinRad = 0,
					MountAtt = if att and att:IsA("Attachment") then att else nil,
					ForceObj = if wf and wf:IsA("VectorForce") then wf else nil,
				}
			end
		end

		-- Move tire force points below the center of mass so weight transfer is visible
		local function setRollArm(chassisPart: BasePart, wheels: { WheelMountDef }, arm: number)
			for _, w in wheels do
				local att = chassisPart:FindFirstChild("WheelForceAtt_" .. w.Id)
				if att and att:IsA("Attachment") then
					att.Position = Vector3.new(w.LocalPos.X, -arm, w.LocalPos.Z)
				end
			end
		end
		setRollArm(pChassis, VehicleConfig.Pickup.Wheels, VehicleConfig.Pickup.RollArm)
		if tChassis then
			setRollArm(tChassis, VehicleConfig.Trailer.Wheels, VehicleConfig.Trailer.RollArm)
		end

		local steerAtt = pChassis:FindFirstChild("SteeringWheelAtt")
		local steerHub = pickup:FindFirstChild("SteeringWheelHub")
		local gripL = if steerHub then steerHub:FindFirstChild("WheelGripL") else nil
		local gripR = if steerHub then steerHub:FindFirstChild("WheelGripR") else nil

		-- Create door-frame grip anchors so passengers brace their LeftHand on the car body during GTA lean-out drive-by
		local doorGripAtts: { [number]: Attachment } = {}
		local gripPositions: { [number]: Vector3 } = {
			[2] = Vector3.new(3.05, 2.38, -0.85), -- FR right front door sill
			[3] = Vector3.new(-3.05, 2.38, 1.95), -- RL left rear door sill
			[4] = Vector3.new(3.05, 2.38, 1.95), -- RR right rear door sill
		}
		for sIdx, localPos in gripPositions do
			local attName = "DriveByGripAtt_" .. tostring(sIdx)
			local existingAtt = pChassis:FindFirstChild(attName)
			if existingAtt and existingAtt:IsA("Attachment") then
				doorGripAtts[sIdx] = existingAtt
			else
				local att = Instance.new("Attachment")
				att.Name = attName
				att.Position = localPos
				att.Parent = pChassis
				doorGripAtts[sIdx] = att
			end
		end

		local _, initYaw, _ = pChassis.CFrame:ToOrientation()
		allRigs[rootModel] = {
			RootModel = rootModel,
			PickupModel = pickup,
			TrailerModel = trailer,
			PickupChassis = pChassis,
			TrailerChassis = tChassis,
			Seat = seat,
			Seats = seatsList,
			PickupForce = pForce,
			TrailerForce = tForce,
			SteeringWheelAtt = if steerAtt and steerAtt:IsA("Attachment") then steerAtt else nil,
			WheelGripL = if gripL and gripL:IsA("Attachment") then gripL else nil,
			WheelGripR = if gripR and gripR:IsA("Attachment") then gripR else nil,
			DoorGripAtts = doorGripAtts,
			PickupWheels = pWheels,
			TrailerWheels = tWheels,
			HeadingYawRad = initYaw,
			YawVelRad = 0,
			SteerAngleRad = 0,
			BodyRollRad = 0,
			BodyRollVel = 0,
			BodyPitchRad = 0,
			BodyPitchVel = 0,
			CurrentGrip = 1.0,
			CurrentSurfaceName = "ASPHALT",
			CurrentSlipRatio = 0,
			LastBrakingSent = false,
			LastSteerSent = 0,
			LastSteerSentAt = 0,
		}
	end

	for _, child in Workspace:GetChildren() do
		task.spawn(tryTrackRig, child)
	end
	table.insert(connections, Workspace.ChildAdded:Connect(function(child: Instance)
		task.spawn(tryTrackRig, child)
	end))
	local setVehicleSeatState: (hum: Humanoid?, rig: ActiveRigTrack?, seatIdx: number) -> ()
	local boundHum: Humanoid? = nil
	local lastSeatIdx = 0

	table.insert(connections, Workspace.ChildRemoved:Connect(function(child: Instance)
		local removed = if child:IsA("Model") then allRigs[child] else nil
		if removed then
			allRigs[child :: Model] = nil
			if activeRig == removed then
				activeRig = nil
				activeSeatIndex = 0
				hudGui.Enabled = false
				closeCargoModal()
				local char = localPlayer.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if setVehicleSeatState then
					setVehicleSeatState(hum, nil, 0)
				end
			end
		end
	end))

	table.insert(connections, localPlayer.CharacterRemoving:Connect(function(removingChar: Model)
		local removingHum = removingChar:FindFirstChildOfClass("Humanoid")
		if setVehicleSeatState and (removingHum == boundHum or removingChar:GetAttribute("IsInVehicle") == true) then
			setVehicleSeatState(removingHum, nil, 0)
		end
	end))

	local HANDBRAKE_ACTION = "DevVehicleHandbrakeSink"
	local handbrakeBound = false
	local handbrakeHeld = false
	local enteredSeatAt = 0.0
	local activeGripIkL: IKControl? = nil
	local activeGripIkR: IKControl? = nil
	local driveByLeanByChar: { [Model]: number } = {}
	local driveByIkByChar: { [Model]: IKControl } = {}
	local driveByAimIkByChar: { [Model]: IKControl } = {}
	local driveByAimAttByChar: { [Model]: Attachment } = {}
	local driveByTouchedChars: { [Model]: boolean } = {}
	local lastAimSentAt = 0.0
	local lastAimDirSent = Vector3.zero

	local function clearDriveByForChar(char: Model?)
		if not char then
			return
		end
		driveByLeanByChar[char] = nil
		driveByTouchedChars[char] = nil
		local ik = driveByIkByChar[char]
		if ik then
			ik:Destroy()
			driveByIkByChar[char] = nil
		end
		local aimIk = driveByAimIkByChar[char]
		if aimIk then
			aimIk:Destroy()
			driveByAimIkByChar[char] = nil
		end
		local aimAtt = driveByAimAttByChar[char]
		if aimAtt then
			aimAtt:Destroy()
			driveByAimAttByChar[char] = nil
		end
		if char.Parent then
			for _, jointName in { "Root", "Waist", "Neck", "LeftHip", "RightHip", "LeftKnee", "RightKnee" } do
				local j = char:FindFirstChild(jointName, true)
				if j and j:IsA("AnimationConstraint") then
					j.Transform = CFrame.identity
				end
			end
		end
	end

	local function playLocalImpactThud(worldPos: Vector3, speed: number)
	local anchor = Instance.new("Attachment")
	anchor.Name = "VehLocalThudAtt"
	anchor.WorldPosition = worldPos
	anchor.Parent = Workspace.Terrain

	local function emit(assetId: string?, volume: number, playbackSpeed: number)
		if typeof(assetId) ~= "string" or assetId == "" then
			return
		end
		local variant = SoundVariants.Pick(assetId)
		local s = Instance.new("Sound")
		if variant then
			s.SoundId = variant.Id
			s.Volume = volume * variant.Gain
			s.PlaybackSpeed = math.clamp(playbackSpeed, SoundVariants.PITCH_MIN, SoundVariants.PITCH_MAX)
		else
			s.SoundId = assetId
			s.Volume = volume
			s.PlaybackSpeed = math.clamp(playbackSpeed, SoundVariants.PITCH_MIN, SoundVariants.PITCH_MAX)
		end
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = 85
		s.Parent = anchor
		local seekSec = if variant then variant.Seek else 0.0
		if seekSec > 0.0 and not s.IsLoaded then
			s.TimePosition = 0.0
			s.Loaded:Once(function()
				if s.Parent then
					s.TimePosition = seekSec
				end
			end)
		elseif seekSec > 0.0 then
			s.TimePosition = seekSec
		end
		s:Play()
	end

	if speed >= 24.0 then
		emit(SoundAssets.Ids.BodyThudHeavy, 1.15, 0.86 + math.random() * 0.08)
		emit(SoundAssets.Ids.BodyThudCrack, 0.68, 0.92 + math.random() * 0.10)
	elseif speed >= 12.0 then
		emit(SoundAssets.Ids.BodyThudHeavy, 0.85, 0.94 + math.random() * 0.08)
	else
		emit(SoundAssets.Ids.BodyImpact, 0.55, 0.96 + math.random() * 0.08)
	end
	Debris:AddItem(anchor, 2.0)
end

local function isTwoHandedFirearm(tool: Tool?): boolean
		if not tool then
			return false
		end
		local rawId = tool:GetAttribute("WeaponId")
		local key = string.lower((if typeof(rawId) == "string" then rawId else "") .. " " .. tool.Name)
		if string.find(key, "pistol") or string.find(key, "revolver") or string.find(key, "sidearm") then
			return false
		end
		return string.find(key, "smg") ~= nil
			or string.find(key, "shotgun") ~= nil
			or string.find(key, "rifle") ~= nil
			or string.find(key, "sniper") ~= nil
			or string.find(key, "carbine") ~= nil
			or string.find(key, "dmr") ~= nil
			or string.find(key, "heavy") ~= nil
	end

	local function stepAllPassengerDriveByPoses(stepDt: number, localChar: Model?)
		local activePassengers: { [Model]: boolean } = {}
		local cam = Workspace.CurrentCamera
		local camPitch = if cam then math.clamp(cam.CFrame.LookVector.Y * 0.45, -0.35, 0.35) else 0.0

		for _, rig in allRigs do
			for sIdx = 2, #rig.Seats do
				local sObj = rig.Seats[sIdx]
				local occ = if sObj then sObj.Occupant else nil
				local pChar = if occ and occ.Parent and occ.Parent:IsA("Model") then occ.Parent else nil
				if not pChar or not occ or occ.Health <= 0 then
					continue
				end
				activePassengers[pChar] = true
				driveByTouchedChars[pChar] = true

				local equippedTool = pChar:FindFirstChildOfClass("Tool")
				local isThrowArmed = (pChar == localChar and localPlayer:GetAttribute("ShdThrowableArmed") == true)
					or pChar:GetAttribute("ShdThrowableArmed") == true
				local holdingTool = equippedTool ~= nil or isThrowArmed
				local twoHanded = (not isThrowArmed) and isTwoHandedFirearm(equippedTool)
				local targetLean = if holdingTool then 1.0 else 0.0
				local prevLean = driveByLeanByChar[pChar] or 0.0
				local blend = 1.0 - math.exp(-10.0 * stepDt)
				local lean = prevLean + (targetLean - prevLean) * blend
				if math.abs(lean) < 0.01 and targetLean == 0 then
					lean = 0.0
				end
				driveByLeanByChar[pChar] = lean

				-- Right-side seats (FR/RR) lean out +X; left-side seat (RL) leans out -X
				local sideSign = if sIdx == 3 then -1.0 else 1.0
				local pitchOffset = if pChar == localChar then (camPitch * lean) else 0.0
				local outX = if twoHanded then 1.28 else 1.18
				local liftY = if twoHanded then 0.48 else 0.28
				local twistDeg = if twoHanded then 34.0 else 28.0
				local rollDeg = if twoHanded then 14.0 else 18.0

				local rootJ = pChar:FindFirstChild("Root", true)
				if rootJ and rootJ:IsA("AnimationConstraint") then
					rootJ.Transform = CFrame.new(sideSign * outX * lean, liftY * lean, -0.18 * lean)
						* CFrame.Angles(math.rad(-10) * lean, 0, -sideSign * math.rad(16) * lean)
				end
				local waistJ = pChar:FindFirstChild("Waist", true)
				if waistJ and waistJ:IsA("AnimationConstraint") then
					waistJ.Transform = CFrame.Angles(math.rad(-8) * lean + pitchOffset, -sideSign * math.rad(twistDeg) * lean, -sideSign * math.rad(rollDeg) * lean)
				end
				local neckJ = pChar:FindFirstChild("Neck", true)
				if neckJ and neckJ:IsA("AnimationConstraint") then
					neckJ.Transform = CFrame.Angles(-pitchOffset * 0.5, sideSign * math.rad(14) * lean, sideSign * math.rad(rollDeg) * lean)
				end
				for _, hipName in { "LeftHip", "RightHip" } do
					local hip = pChar:FindFirstChild(hipName, true)
					if hip and hip:IsA("AnimationConstraint") then
						hip.Transform = CFrame.Angles(math.rad(78), 0, 0)
					end
				end
				for _, kneeName in { "LeftKnee", "RightKnee" } do
					local knee = pChar:FindFirstChild(kneeName, true)
					if knee and knee:IsA("AnimationConstraint") then
						knee.Transform = CFrame.Angles(math.rad(-78), 0, 0)
					end
				end

				-- 1-hand sidearms brace LeftHand on the door frame; long guns keep BOTH hands on the weapon
				local gripAtt = rig.DoorGripAtts[sIdx]
				if not twoHanded and lean > 0.15 and gripAtt and gripAtt.Parent then
					local ik = driveByIkByChar[pChar]
					if not ik or not ik.Parent then
						local lHand = pChar:FindFirstChild("LeftHand")
						local lUpper = pChar:FindFirstChild("LeftUpperArm")
						if lHand and lHand:IsA("BasePart") and lUpper and lUpper:IsA("BasePart") then
							local newIk = Instance.new("IKControl")
							newIk.Name = "DevDriveByGripL"
							newIk.Type = Enum.IKControlType.Position
							newIk.ChainRoot = lUpper
							newIk.EndEffector = lHand
							newIk.Target = gripAtt
							newIk.SmoothTime = 0.08
							newIk.Priority = 18
							newIk.Weight = math.clamp((lean - 0.15) / 0.55, 0, 1)
							newIk.Parent = occ
							driveByIkByChar[pChar] = newIk
						end
					else
						ik.Target = gripAtt
						ik.Weight = math.clamp((lean - 0.15) / 0.55, 0, 1)
					end
				else
					local oldIk = driveByIkByChar[pChar]
					if oldIk then
						oldIk:Destroy()
						driveByIkByChar[pChar] = nil
					end
				end

				-- Point the passenger's right shooting arm smoothly toward camera aim direction (replicated via AimSync)
				local aimDir: Vector3? = nil
				if pChar == localChar and cam and holdingTool then
					aimDir = cam.CFrame.LookVector
					local nowClock = os.clock()
					if seatActionRemote and ((nowClock - lastAimSentAt) > 0.10 or aimDir:Dot(lastAimDirSent) < 0.992) then
						lastAimSentAt = nowClock
						lastAimDirSent = aimDir
						seatActionRemote:FireServer("AimSync", aimDir)
					end
				elseif holdingTool then
					local attrDir = pChar:GetAttribute("DriveByAimDir")
					if typeof(attrDir) == "Vector3" and attrDir.Magnitude > 0.1 then
						aimDir = attrDir.Unit
					end
				end

				local rUpper = pChar:FindFirstChild("RightUpperArm")
				local rHand = pChar:FindFirstChild("RightHand")
				if holdingTool and lean > 0.20 and aimDir and rUpper and rUpper:IsA("BasePart") and rHand and rHand:IsA("BasePart") then
					local aimAtt = driveByAimAttByChar[pChar]
					if not aimAtt or not aimAtt.Parent then
						aimAtt = Instance.new("Attachment")
						aimAtt.Name = "DriveByAimTargetAtt"
						aimAtt.Parent = Workspace.Terrain
						driveByAimAttByChar[pChar] = aimAtt
					end
					-- Lift slightly (+0.30 Y) so the firearm barrel lines up dead-level with the camera crosshair
					aimAtt.WorldPosition = rUpper.Position + aimDir * 2.2 + Vector3.new(0, 0.30, 0)

					local aimIk = driveByAimIkByChar[pChar]
					if not aimIk or not aimIk.Parent then
						aimIk = Instance.new("IKControl")
						aimIk.Name = "DevDriveByAimR"
						-- Position IK extends the arm straight along aimDir (LookAt twists R15 hand -Z downward)
						aimIk.Type = Enum.IKControlType.Position
						aimIk.ChainRoot = rUpper
						aimIk.EndEffector = rHand
						aimIk.Target = aimAtt
						aimIk.SmoothTime = 0.03
						aimIk.Priority = 22
						aimIk.Weight = math.clamp((lean - 0.15) / 0.45, 0, 1)
						aimIk.Parent = occ
						driveByAimIkByChar[pChar] = aimIk
					else
						aimIk.Target = aimAtt
						aimIk.Weight = math.clamp((lean - 0.15) / 0.45, 0, 1)
					end
				else
					local oldAimIk = driveByAimIkByChar[pChar]
					if oldAimIk then
						oldAimIk:Destroy()
						driveByAimIkByChar[pChar] = nil
					end
					local oldAimAtt = driveByAimAttByChar[pChar]
					if oldAimAtt then
						oldAimAtt:Destroy()
						driveByAimAttByChar[pChar] = nil
					end
				end
			end
		end

		for trackedChar in driveByTouchedChars do
			if not activePassengers[trackedChar] then
				clearDriveByForChar(trackedChar)
			end
		end
	end

	local function clearDriverPoseAndIk(char: Model?)
		if activeGripIkL then
			activeGripIkL:Destroy()
			activeGripIkL = nil
		end
		if activeGripIkR then
			activeGripIkR:Destroy()
			activeGripIkR = nil
		end
		if char then
			for _, jointName in { "LeftHip", "RightHip", "LeftKnee", "RightKnee" } do
				local j = char:FindFirstChild(jointName, true)
				if j and j:IsA("AnimationConstraint") then
					j.Transform = CFrame.identity
				end
			end
		end
	end

	local function ensureDriverHandIk(char: Model, hum: Humanoid, rig: ActiveRigTrack)
		if not rig.WheelGripL or not rig.WheelGripR then
			return
		end
		if not activeGripIkL or not activeGripIkL.Parent then
			local lHand = char:FindFirstChild("LeftHand")
			local lUpper = char:FindFirstChild("LeftUpperArm")
			if lHand and lHand:IsA("BasePart") and lUpper and lUpper:IsA("BasePart") then
				local ik = Instance.new("IKControl")
				ik.Name = "DevVehicleGripL"
				ik.Type = Enum.IKControlType.Position
				ik.EndEffector = lHand
				ik.ChainRoot = lUpper
				ik.Target = rig.WheelGripL
				ik.SmoothTime = 0.05
				ik.Weight = 1.0
				ik.Priority = 20
				ik.Parent = hum
				activeGripIkL = ik
			end
		end
		if not activeGripIkR or not activeGripIkR.Parent then
			local rHand = char:FindFirstChild("RightHand")
			local rUpper = char:FindFirstChild("RightUpperArm")
			if rHand and rHand:IsA("BasePart") and rUpper and rUpper:IsA("BasePart") then
				local ik = Instance.new("IKControl")
				ik.Name = "DevVehicleGripR"
				ik.Type = Enum.IKControlType.Position
				ik.EndEffector = rHand
				ik.ChainRoot = rUpper
				ik.Target = rig.WheelGripR
				ik.SmoothTime = 0.05
				ik.Weight = 1.0
				ik.Priority = 20
				ik.Parent = hum
				activeGripIkR = ik
			end
		end
	end

	local function publishSeatAttrs(char: Model?, inVeh: boolean, isDriver: boolean, seatIdx: number)
		localPlayer:SetAttribute("IsInVehicle", inVeh)
		localPlayer:SetAttribute("IsDrivingVehicle", isDriver)
		localPlayer:SetAttribute("IsVehiclePassenger", inVeh and not isDriver)
		localPlayer:SetAttribute("VehicleSeatIndex", seatIdx)
		if char then
			char:SetAttribute("IsInVehicle", inVeh)
			char:SetAttribute("IsDrivingVehicle", isDriver)
			char:SetAttribute("IsVehiclePassenger", inVeh and not isDriver)
			char:SetAttribute("VehicleSeatIndex", seatIdx)
		end
	end

	setVehicleSeatState = function(hum: Humanoid?, _rig: ActiveRigTrack?, seatIdx: number)
		local inVeh = seatIdx > 0
		local isDriver = seatIdx == 1
		local wasDriver = handbrakeBound
		if seatIdx == lastSeatIdx and (isDriver == wasDriver) then
			return
		end
		lastSeatIdx = seatIdx
		local c = localPlayer.Character
		publishSeatAttrs(c, inVeh, isDriver, seatIdx)

		if inVeh then
			boundHum = hum
			enteredSeatAt = os.clock()
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
			end
		else
			local prevHum = boundHum
			boundHum = nil
			local targetHum = hum or prevHum
			local targetChar = if targetHum and targetHum.Parent and targetHum.Parent:IsA("Model")
				then targetHum.Parent
				else c
			if targetChar then
				publishSeatAttrs(targetChar, false, false, 0)
			end
			clearDriverPoseAndIk(targetChar)
			if targetHum and targetHum.Parent and targetHum.Health > 0 then
				local activeLimp = if targetChar then targetChar:GetAttribute("ActiveLimpSide") else nil
				local jumpBlocked = targetChar ~= nil
					and (
						targetChar:GetAttribute("SurvivalProneToggled") == true
						or targetChar:GetAttribute("ActiveIsCrawling") == true
						or (typeof(activeLimp) == "string" and activeLimp ~= "" and activeLimp ~= "None")
					)
				if not jumpBlocked then
					targetHum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
				end
			end
		end

		if isDriver and not wasDriver then
			handbrakeBound = true
			if hum then
				-- Driver cannot hold guns; Passengers keep weapons for drive-by shooting
				hum:UnequipTools()
			end
			ContextActionService:BindActionAtPriority(
				HANDBRAKE_ACTION,
				function(_actionName: string, inputState: Enum.UserInputState, _inputObj: InputObject)
					if inputState == Enum.UserInputState.Begin then
						handbrakeHeld = true
					elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
						handbrakeHeld = false
					end
					return Enum.ContextActionResult.Sink
				end,
				false,
				Enum.ContextActionPriority.High.Value + 500,
				Enum.KeyCode.Space
			)
		elseif not isDriver and wasDriver then
			handbrakeBound = false
			handbrakeHeld = false
			ContextActionService:UnbindAction(HANDBRAKE_ACTION)
			clearDriverPoseAndIk(c)
		end
	end

	local function cycleToNextOpenSeat(rig: ActiveRigTrack)
		if not seatActionRemote then
			return
		end
		local count = #rig.Seats
		if count <= 1 then
			return
		end
		for step = 1, count - 1 do
			local candIdx = ((activeSeatIndex - 1 + step) % count) + 1
			local candSeat = rig.Seats[candIdx]
			if candSeat and candSeat.Occupant == nil then
				seatActionRemote:FireServer("SwitchSeat", candIdx)
				return
			end
		end
	end

	local function requestExitCurrentSeat()
		if not activeRig or activeSeatIndex == 0 then
			return
		end
		if (os.clock() - enteredSeatAt) <= 0.35 then
			return
		end
		local rig = activeRig
		local isDriver = (activeSeatIndex == 1)
		if seatActionRemote then
			seatActionRemote:FireServer("ExitSeat", rig.PickupModel)
		elseif lightToggleRemote and isDriver then
			lightToggleRemote:FireServer("ExitVehicle", true)
		end
	end

	exitBtn.Activated:Connect(requestExitCurrentSeat)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if input.KeyCode == Enum.KeyCode.Escape and cargoGui.Enabled then
				closeCargoModal()
				return
			end
			if not activeRig or activeSeatIndex == 0 then
				return
			end
			-- Allow [E] exit even if a tool/prompt marks gameProcessed=true (only skip typing in TextBox)
			if input.KeyCode == Enum.KeyCode.E and not UserInputService:GetFocusedTextBox() then
				requestExitCurrentSeat()
				return
			end
			if gameProcessed then
				return
			end
			local rig = activeRig
			local isDriver = (activeSeatIndex == 1)
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if not char or not hum then
				return
			end

			if input.KeyCode == Enum.KeyCode.C then
				cycleToNextOpenSeat(rig)
			elseif input.KeyCode == Enum.KeyCode.L and isDriver then
				local curOn = rig.PickupModel:GetAttribute(ATTR.HeadlightsOn) == true
				if lightToggleRemote then
					lightToggleRemote:FireServer("Headlights", not curOn)
				end
			elseif input.KeyCode == Enum.KeyCode.R and isDriver then
				local pc = rig.PickupChassis
				if pc.CFrame.UpVector.Y < 0.45 then
					local _, yaw, _ = pc.CFrame:ToOrientation()
					pc.CFrame = CFrame.new(pc.Position + Vector3.new(0, 4.0, 0)) * CFrame.Angles(0, yaw, 0)
					pc.AssemblyLinearVelocity = Vector3.zero
					pc.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end)
	)

	-- Largest velocity-proportional gain (1/s) that stays stable when forces are held for one frame
	local function stableGain(dt: number): number
		return math.min(18.0, 0.5 / dt)
	end

	-- Slip angle tire curve: builds to a peak, then eases off so a slide stays catchable
	local function tireLateral(vLong: number, vLat: number, limit: number, surfGrip: number, maxByVel: number): number
		local onRoad = surfGrip >= 0.85
		local peak = math.rad(if onRoad then 8.0 else 15.0)
		local slideRatio = if onRoad then 0.85 else 0.90
		local alpha = math.atan2(math.abs(vLat), math.max(math.abs(vLong), 6.0))
		local shape: number
		if alpha <= peak then
			local x = alpha / peak
			shape = x * (2.0 - x)
		else
			shape = 1.0 - (1.0 - slideRatio) * math.clamp((alpha - peak) / (peak * 3.0), 0.0, 1.0)
		end
		return -math.sign(vLat) * math.min(limit * shape, math.abs(vLat) * maxByVel)
	end

	local function getDriverMass(char: Model?): number
		local total = 0.0
		if char then
			for _, d in char:GetDescendants() do
				if d:IsA("BasePart") and not d.Massless then
					total += d.Mass
				end
			end
		end
		return total
	end

	-- Skip players, NPCs, monsters, and vehicles during wheel raycasts so bodies near tires never spike springs
	local function raycastGroundOnly(origin: Vector3, direction: Vector3, baseParams: RaycastParams): RaycastResult?
		local curParams = baseParams
		local extraExcludes: { Instance }? = nil
		for _ = 1, 4 do
			local hit = Workspace:Raycast(origin, direction, curParams)
			if not hit then
				return nil
			end
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			local isNonGround = model ~= nil and (
				model:FindFirstChildOfClass("Humanoid") ~= nil
				or model:GetAttribute(ATTR.IsDevPickup) == true
				or model:GetAttribute(ATTR.IsDevTrailer) == true
			)
			if not isNonGround then
				return hit
			end
			if not extraExcludes then
				extraExcludes = table.clone(baseParams.FilterDescendantsInstances)
				local cloned = RaycastParams.new()
				cloned.FilterType = baseParams.FilterType
				cloned.IgnoreWater = baseParams.IgnoreWater
				cloned.RespectCanCollide = baseParams.RespectCanCollide
				cloned.CollisionGroup = baseParams.CollisionGroup
				curParams = cloned
			end
			table.insert(extraExcludes :: { Instance }, model :: Instance)
			curParams.FilterDescendantsInstances = extraExcludes :: { Instance }
		end
		return nil
	end

	local function stepPickupPhysics(
		dt: number,
		rig: ActiveRigTrack,
		rcParams: RaycastParams,
		throttleInput: number,
		handbrake: boolean,
		driverMass: number
	): (number, string, number)
		local chassis = rig.PickupChassis
		local pCfg = VehicleConfig.Pickup
		local mass = chassis.Mass + driverMass
		local cf = chassis.CFrame
		local upDir = cf.UpVector
		local linVel = chassis.AssemblyLinearVelocity
		local angVel = chassis.AssemblyAngularVelocity
		local com = chassis.AssemblyCenterOfMass
		local grav = Workspace.Gravity
		local forwardSpeed = linVel:Dot(cf.LookVector)
		local cornerMass = mass * 0.25
		local staticLoad = cornerMass * grav
		local gain = stableGain(dt)

		local mountY = -0.35
		local wheelbase = 11.2
		local trackWidth = 7.3
		local halfTrack = trackWidth * 0.5
		local halfBase = wheelbase * 0.5

		-- Exact ZOH discrete stability cap: keeping omega * dt <= 0.65 with zeta ~ 0.80 guarantees spectral radius < 0.45 at 15..240 FPS
		local maxOmega = 0.65 / dt
		local omegaH = math.min(pCfg.HeaveFreq, maxOmega)
		local omegaR = math.min(pCfg.RollFreq, maxOmega)
		local omegaP = math.min(pCfg.PitchFreq, maxOmega)

		-- Real rigid-body roll/pitch inertia from chassis box + seated driver offset mass
		local sz = chassis.Size
		local chassisIroll = chassis.Mass * (sz.X * sz.X + sz.Y * sz.Y) / 12.0
		local chassisIpitch = chassis.Mass * (sz.Z * sz.Z + sz.Y * sz.Y) / 12.0
		local iRoll = chassisIroll + driverMass * (1.35 * 1.35 + 2.0 * 2.0)
		local iPitch = chassisIpitch + driverMass * (0.65 * 0.65 + 2.0 * 2.0)

		-- Per-corner modal mass, stiffness, and damping for orthogonal Hadamard modes (Heave, Roll, Pitch, Warp)
		local mH = mass * 0.25
		local mR = iRoll / (4.0 * halfTrack * halfTrack)
		local mP = iPitch / (4.0 * halfBase * halfBase)

		local kH = mH * omegaH * omegaH
		local dH = mH * 2.0 * pCfg.HeaveDamping * omegaH
		local kR = mR * omegaR * omegaR
		local dR = mR * 2.0 * pCfg.RollDamping * omegaR
		local kP = mP * omegaP * omegaP
		local dP = mP * 2.0 * pCfg.PitchDamping * omegaP
		local kW = kR * 0.55

		-- Compute static sag from live omegaH so ride height stays locked at ChassisRideHeight across all frame rates
		local staticSag = grav / (omegaH * omegaH)
		local restRayDist = pCfg.ChassisRideHeight + mountY + staticSag
		local maxRayDist = restRayDist + 0.85

		local hits: { [string]: RaycastResult? } = {}
		local compressions: { [string]: number } = {}
		local hubVelsUp: { [string]: number } = {}
		local wheelSteers: { [string]: number } = {}
		local gripSum = 0.0
		local groundedCount = 0
		local sampleSurface = "AIRBORNE"
		local baseSteer = rig.SteerAngleRad

		-- Pass 1: raycast all 4 corners and sample vertical hub velocities
		for _, w in pCfg.Wheels do
			local st = rig.PickupWheels[w.Id]
			if not st.ForceObj then
				local wf = chassis:FindFirstChild("WheelForce_" .. w.Id)
				if wf and wf:IsA("VectorForce") then
					st.ForceObj = wf
				end
			end
			if not st.MountAtt then
				local att = chassis:FindFirstChild("WheelMountAtt_" .. w.Id)
				if att and att:IsA("Attachment") then
					st.MountAtt = att
				end
			end

			local wheelSteer = 0.0
			if w.IsFront and math.abs(baseSteer) > 0.004 then
				local turnRadius = wheelbase / math.tan(math.abs(baseSteer))
				local isInner = (baseSteer < 0 and not w.IsLeft) or (baseSteer > 0 and w.IsLeft)
				local adjRadius = if isInner then math.max(3.5, turnRadius - trackWidth * 0.5) else (turnRadius + trackWidth * 0.5)
				wheelSteer = math.atan(wheelbase / adjRadius) * math.sign(baseSteer)
			end
			wheelSteers[w.Id] = wheelSteer

			local mountWorld = cf:PointToWorldSpace(Vector3.new(w.LocalPos.X, mountY, w.LocalPos.Z))
			local hit = raycastGroundOnly(mountWorld, -upDir * maxRayDist, rcParams)
			hits[w.Id] = hit
			local hubVel = linVel + angVel:Cross(mountWorld - com)
			hubVelsUp[w.Id] = hubVel:Dot(upDir)
			if hit then
				compressions[w.Id] = math.max(0.0, restRayDist - hit.Distance)
			else
				compressions[w.Id] = 0.0
			end
		end

		-- Exact Hadamard orthogonal decomposition: isolates Heave, Roll, Pitch, and Warp so roll inertia never causes low-FPS hopping
		local cFL = compressions["FL"] or 0.0
		local cFR = compressions["FR"] or 0.0
		local cRL = compressions["RL"] or 0.0
		local cRR = compressions["RR"] or 0.0

		local vFL = hubVelsUp["FL"] or 0.0
		local vFR = hubVelsUp["FR"] or 0.0
		local vRL = hubVelsUp["RL"] or 0.0
		local vRR = hubVelsUp["RR"] or 0.0

		local cH = 0.25 * (cFL + cFR + cRL + cRR)
		local cR = 0.25 * ((cFL + cRL) - (cFR + cRR))
		local cP = 0.25 * ((cFL + cFR) - (cRL + cRR))
		local cW = 0.25 * ((cFL + cRR) - (cFR + cRL))

		local vH = 0.25 * (vFL + vFR + vRL + vRR)
		local vR = 0.25 * ((vFL + vRL) - (vFR + vRR))
		local vP = 0.25 * ((vFL + vFR) - (vRL + vRR))

		local fH = kH * cH - dH * vH
		local fR = kR * cR - dR * vR
		local fP = kP * cP - dP * vP
		local fW = kW * cW

		local modalForces: { [string]: number } = {
			FL = fH + fR + fP + fW,
			FR = fH - fR + fP - fW,
			RL = fH + fR - fP - fW,
			RR = fH - fR - fP + fW,
		}

		-- Pass 2: apply strictly non-negative per-wheel suspension load and slip-angle tire forces
		for _, w in pCfg.Wheels do
			local st = rig.PickupWheels[w.Id]
			local wheelSteer = wheelSteers[w.Id] or 0.0
			local hit = hits[w.Id]
			local localWheelY = -2.65
			local rearLocked = handbrake and not w.IsFront

			if hit and st.ForceObj then
				local surfGrip = VehicleConfig.GetSurfaceGrip(hit.Material)
				local normal = hit.Normal
				local compression = compressions[w.Id] or 0.0

				local contactVel = chassis:GetVelocityAtPosition(hit.Position)
				local springF = 0.0
				if compression > 0 then
					springF = math.clamp(modalForces[w.Id] or 0.0, 0.0, staticLoad * 3.2)
					-- Uneven soft ground works the suspension (position based, so no jitter when parked)
					if surfGrip < 0.8 then
						local bump = math.noise(hit.Position.X / 5.0, hit.Position.Z / 5.0)
						local speedT = math.clamp(math.abs(forwardSpeed) / 25.0, 0.0, 1.0)
						springF = math.max(0.0, springF + bump * cornerMass * 32.0 * (1.0 - surfGrip) * speedT)
					end
				end

				gripSum += surfGrip
				groundedCount += 1
				sampleSurface = surfaceLabel(hit.Material)

				local wheelCF = cf * CFrame.Angles(0, wheelSteer, 0)
				local wFwd = wheelCF.LookVector - normal * wheelCF.LookVector:Dot(normal)
				wFwd = if wFwd.Magnitude < 0.01 then wheelCF.LookVector else wFwd.Unit
				local wRight = wFwd:Cross(normal).Unit
				-- Velocity at the force point keeps the tire damping stable with body roll
				local forcePos = cf:PointToWorldSpace(Vector3.new(w.LocalPos.X, -pCfg.RollArm, w.LocalPos.Z))
				local tireVel = linVel + angVel:Cross(forcePos - com)
				local vLong = tireVel:Dot(wFwd)
				local vLat = tireVel:Dot(wRight)
				local planar = math.sqrt(vLong * vLong + vLat * vLat)

				-- Load from this spring drives grip, with slight load sensitivity
				local load = springF
				local loadRatio = load / staticLoad
				local mu = pCfg.TireMu * surfGrip * (if w.IsFront then pCfg.FrontGripBias else pCfg.RearGripBias)
				mu *= 1.0 - 0.10 * math.clamp(loadRatio - 1.0, -1.0, 1.0)
				-- Power on soft ground at speed loosens the rear
				if not w.IsFront and throttleInput > 0.05 then
					mu *= 1.0 - throttleInput * (1.0 - surfGrip) * 0.5 * math.clamp(planar / 45.0, 0.0, 1.0)
				end
				local limit = mu * load

				local latForce = 0.0
				local longForce = 0.0
				local parked = planar < 3.0 and (rearLocked or math.abs(throttleInput) < 0.05)

				if load <= 0 then
					latForce, longForce = 0.0, 0.0
				elseif parked then
					local gravVec = Vector3.new(0, -grav, 0)
					longForce = -cornerMass * gravVec:Dot(wFwd) - vLong * cornerMass * gain
					latForce = -cornerMass * gravVec:Dot(wRight) - vLat * cornerMass * gain
				elseif rearLocked then
					-- Locked wheel: friction opposes the sliding direction
					local mag = math.min(limit * pCfg.LockedSlideRatio, planar * cornerMass * gain)
					longForce = -mag * vLong / planar
					latForce = -mag * vLat / planar
				else
					latForce = tireLateral(vLong, vLat, limit, surfGrip, cornerMass * gain)
					-- On banked slopes at low speed, counter sideways gravity creep so reversing + steering (S + A/D) holds its line
					if planar < 16.0 then
						local slopeHoldBlend = 1.0 - math.clamp(planar / 16.0, 0.0, 1.0)
						local gravLat = Vector3.new(0, -grav, 0):Dot(wRight)
						latForce += (-cornerMass * gravLat * slopeHoldBlend)
					end

					local braking = (throttleInput > 0.05 and forwardSpeed < -1.5) or (throttleInput < -0.05 and forwardSpeed > 1.5)
					local driveShare = (if w.IsFront then 1.0 - pCfg.RearDriveShare else pCfg.RearDriveShare) * 2.0
					local contact = math.clamp(loadRatio, 0.0, 1.25)
					local gravLong = Vector3.new(0, -grav, 0):Dot(wFwd)
					if braking then
						local brakeF = load * (pCfg.BrakeDecel / grav) * surfGrip
						longForce = -math.sign(vLong) * math.min(brakeF, math.abs(vLong) * cornerMass * gain)
					elseif throttleInput > 0.05 then
						local ratio = math.clamp(forwardSpeed / pCfg.MaxForwardSpeed, 0.0, 1.0)
						-- Heavy diesel 4x4 curve: strong low-range & hill torque, progressive tapered pull toward 120 km/h
						local lowBoost = 1.0 + 0.95 * math.exp(-ratio * 7.5)
						local topTaper = math.pow(math.max(0.0, 1.0 - ratio), 1.35)
						local torque = lowBoost * (0.12 + 0.88 * topTaper)
						local hillAssist = if gravLong < 0 and planar < 32.0 then (-cornerMass * gravLong * 1.25) else 0.0
						if forwardSpeed >= pCfg.MaxForwardSpeed then
							local overspeed = forwardSpeed - pCfg.MaxForwardSpeed
							longForce = -cornerMass * math.min(28.0, 6.0 + overspeed * 4.5)
						else
							longForce = cornerMass * pCfg.MaxDriveAccel * torque * throttleInput * surfGrip * driveShare * contact + hillAssist
						end
					elseif throttleInput < -0.05 then
						local ratio = math.clamp(-forwardSpeed / pCfg.MaxReverseSpeed, 0.0, 1.0)
						local revBoost = 1.0 + 0.75 * math.exp(-ratio * 4.0)
						local hillAssist = if gravLong > 0 and planar < 28.0 then (-cornerMass * gravLong * 1.15) else 0.0
						longForce = cornerMass * pCfg.ReverseAccel * revBoost * (1.0 - 0.85 * ratio) * throttleInput * surfGrip * contact + hillAssist
					else
						local engine = math.min(math.abs(vLong) * cornerMass * 1.8, cornerMass * pCfg.EngineBrakeDecel)
						local rolling = math.abs(vLong) * cornerMass * pCfg.RollingDrag * (8.0 + 24.0 * (1.0 - surfGrip))
						longForce = -math.sign(vLong) * math.min(engine + rolling, math.abs(vLong) * cornerMass * gain)
					end
				end

				-- Combined grip: allow full longitudinal torque during low-speed hill crawling while keeping lateral stability
				if load > 0 and (parked or not rearLocked) then
					local lowSpeedCrawl = planar < 20.0 and math.abs(throttleInput) > 0.05
					local longCap = limit
					longForce = math.clamp(longForce, -longCap, longCap)
					local used = math.abs(longForce) / math.max(limit, 0.001)
					local ellipseFactor = if lowSpeedCrawl then 0.50 else 0.75
					local latRoom = limit * math.sqrt(math.max(0.0, 1.0 - ellipseFactor * used * used))
					latForce = math.clamp(latForce, -latRoom, latRoom)
				end

				st.ForceObj.Force = normal * springF + wFwd * longForce + wRight * latForce

				local wheelCenterLocal = cf:PointToObjectSpace(hit.Position + upDir * pCfg.WheelRadius)
				localWheelY = math.clamp(wheelCenterLocal.Y, -2.9, -0.55)

				if not rearLocked then
					st.SpinRad = (st.SpinRad - (contactVel:Dot(wFwd) / pCfg.WheelRadius) * dt) % TWO_PI
				end
			else
				if st.ForceObj then
					st.ForceObj.Force = Vector3.zero
				end
				st.SpinRad = (st.SpinRad - (forwardSpeed / pCfg.WheelRadius) * dt * 0.5) % TWO_PI
			end

			if st.MountAtt then
				st.MountAtt.CFrame = CFrame.new(w.LocalPos.X, localWheelY, w.LocalPos.Z)
					* CFrame.Angles(0, wheelSteer, 0)
					* CFrame.Angles(st.SpinRad, 0, 0)
			end
		end

		local speed = linVel.Magnitude
		rig.PickupForce.Force = if speed > 1.0 then -linVel.Unit * (speed * speed * mass * pCfg.AeroDrag) else Vector3.zero

		local avgGrip = if groundedCount > 0 then (gripSum / groundedCount) else 0.0
		return avgGrip, sampleSurface, forwardSpeed
	end

	local function stepTrailerPhysics(
		dt: number,
		rig: ActiveRigTrack,
		rcParams: RaycastParams,
		parked: boolean,
		serviceBrake: boolean
	)
		local chassis = rig.TrailerChassis
		local jockey = rig.TrailerForce
		if not chassis or not jockey or not chassis.Parent then
			return
		end
		local tCfg = VehicleConfig.Trailer
		local mass = chassis.Mass
		local isAttached = rig.TrailerModel ~= nil and rig.TrailerModel:GetAttribute("TrailerAttached") ~= false
		local hold = parked or not isAttached
		local cf = chassis.CFrame
		local upDir = cf.UpVector
		local linVel = chassis.AssemblyLinearVelocity
		local angVel = chassis.AssemblyAngularVelocity
		local com = chassis.AssemblyCenterOfMass
		local grav = Workspace.Gravity
		local gain = stableGain(dt)
		local cornerMass = mass * 0.5

		-- Axle carries 8.8 / 10.05 of the weight, the rest sits on the hitch as tongue weight
		local axleZ = tCfg.Wheels[1].LocalPos.Z
		local axleShare = -tCfg.CouplerLocalPos.Z / (axleZ - tCfg.CouplerLocalPos.Z)
		local wheelStatic = mass * grav * axleShare * 0.5
		local maxOmega = 0.65 / dt
		local omegaH = math.min(tCfg.HeaveFreq, maxOmega)
		local omegaR = math.min(tCfg.RollFreq, maxOmega)
		local tHalfTrack = math.abs(tCfg.Wheels[1].LocalPos.X)
		local tSz = chassis.Size
		local tIroll = mass * (tSz.X * tSz.X + tSz.Y * tSz.Y) / 12.0
		local mH = mass * axleShare * 0.5
		local mR = tIroll / (2.0 * tHalfTrack * tHalfTrack)
		local kH = mH * omegaH * omegaH
		local dH = mH * 2.0 * tCfg.HeaveDamping * omegaH
		local kR = mR * omegaR * omegaR
		local dR = mR * 2.0 * tCfg.RollDamping * omegaR
		local mountY = -0.35
		local staticSag = wheelStatic / math.max(kH, 1.0)
		local restRayDist = tCfg.ChassisRideHeight + mountY + staticSag

		-- Reversing assist: gently damps jackknifing relative to the pickup
		local assist = Vector3.zero
		local pickup = rig.PickupChassis
		if isAttached and not hold and linVel:Dot(cf.LookVector) < -1.0 then
			local rel = cf:VectorToObjectSpace(pickup.CFrame.LookVector)
			local psi = math.atan2(rel.X, -rel.Z)
			local relRate = angVel:Dot(upDir) - pickup.AssemblyAngularVelocity:Dot(upDir)
			local accel = math.clamp(-psi * 6.0 - relRate * 8.0, -20.0, 20.0)
			assist = cf.RightVector * (accel * cornerMass)
		end

		local tHits: { [string]: RaycastResult? } = {}
		local tComps: { [string]: number } = {}
		local tVels: { [string]: number } = {}
		for _, w in tCfg.Wheels do
			local mountWorld = cf:PointToWorldSpace(Vector3.new(w.LocalPos.X, mountY, w.LocalPos.Z))
			local hit = raycastGroundOnly(mountWorld, -upDir * (restRayDist + 0.8), rcParams)
			tHits[w.Id] = hit
			local hubVel = linVel + angVel:Cross(mountWorld - com)
			tVels[w.Id] = hubVel:Dot(upDir)
			tComps[w.Id] = if hit then math.max(0.0, restRayDist - hit.Distance) else 0.0
		end

		local tcH = 0.5 * ((tComps["TL"] or 0.0) + (tComps["TR"] or 0.0))
		local tcR = 0.5 * ((tComps["TL"] or 0.0) - (tComps["TR"] or 0.0))
		local tvH = 0.5 * ((tVels["TL"] or 0.0) + (tVels["TR"] or 0.0))
		local tvR = 0.5 * ((tVels["TL"] or 0.0) - (tVels["TR"] or 0.0))
		local tfH = kH * tcH - dH * tvH
		local tfR = kR * tcR - dR * tvR
		local tModal: { [string]: number } = {
			TL = tfH + tfR,
			TR = tfH - tfR,
		}

		for _, w in tCfg.Wheels do
			local st = rig.TrailerWheels[w.Id]
			local hit = tHits[w.Id]
			local localWheelY = -2.6
			if hit and st.ForceObj then
				local surfGrip = VehicleConfig.GetSurfaceGrip(hit.Material)
				local normal = hit.Normal
				local compression = tComps[w.Id] or 0.0
				local load = 0.0
				if compression > 0 then
					load = math.clamp(tModal[w.Id] or 0.0, 0.0, wheelStatic * 3.2)
				end

				local fwd = cf.LookVector - normal * cf.LookVector:Dot(normal)
				fwd = if fwd.Magnitude < 0.01 then cf.LookVector else fwd.Unit
				local right = fwd:Cross(normal).Unit
				local forcePos = cf:PointToWorldSpace(Vector3.new(w.LocalPos.X, -tCfg.RollArm, w.LocalPos.Z))
				local tireVel = linVel + angVel:Cross(forcePos - com)
				local vLong = tireVel:Dot(fwd)
				local vLat = tireVel:Dot(right)
				local limit = tCfg.TireMu * surfGrip * load

				local latForce = tireLateral(vLong, vLat, limit, surfGrip, cornerMass * gain)
				local longForce = -math.sign(vLong) * math.abs(vLong) * cornerMass * tCfg.RollingDrag * 8.0
				if load > 0 and hold and math.abs(vLong) < 3.5 then
					local gravVec = Vector3.new(0, -grav, 0)
					longForce = -cornerMass * gravVec:Dot(fwd) - vLong * cornerMass * gain
					latForce = -cornerMass * gravVec:Dot(right) - vLat * cornerMass * gain
				elseif hold or serviceBrake then
					-- Parking brake when detached, overrun brake while the pickup is braking
					local brakeF = load * (VehicleConfig.Pickup.BrakeDecel / grav) * surfGrip
					longForce = -math.sign(vLong) * math.min(brakeF, math.abs(vLong) * cornerMass * gain)
				end
				longForce = math.clamp(longForce, -limit, limit)
				latForce = math.clamp(latForce, -limit, limit)

				st.ForceObj.Force = normal * load + fwd * longForce + right * latForce + (if load > 0 then assist else Vector3.zero)

				local wheelCenterLocal = cf:PointToObjectSpace(hit.Position + upDir * tCfg.WheelRadius)
				localWheelY = math.clamp(wheelCenterLocal.Y, -2.8, -1.4)
				st.SpinRad = (st.SpinRad - (vLong / tCfg.WheelRadius) * dt) % TWO_PI
			elseif st.ForceObj then
				st.ForceObj.Force = Vector3.zero
			end
			if st.MountAtt then
				st.MountAtt.CFrame = CFrame.new(w.LocalPos.X, localWheelY, w.LocalPos.Z) * CFrame.Angles(st.SpinRad, 0, 0)
			end
		end

		-- Front stand holds the coupler up while detached (ZOH-stable frequency cap for low FPS)
		local jockeyForce = Vector3.zero
		if not isAttached then
			local tongue = mass * grav * (axleZ / (axleZ - tCfg.CouplerLocalPos.Z))
			local jOmega = math.min(math.sqrt(tCfg.JockeySpringRate), maxOmega)
			local jK = mass * jOmega * jOmega
			local jD = mass * 2.0 * 0.80 * jOmega
			local sag = tongue / math.max(jK, 1.0)
			local restDist = tCfg.ChassisRideHeight + tCfg.CouplerLocalPos.Y + sag
			local couplerPos = cf:PointToWorldSpace(tCfg.CouplerLocalPos)
			local hit = raycastGroundOnly(couplerPos, Vector3.new(0, -(restDist + 0.8), 0), rcParams)
			if hit and hit.Distance < restDist then
				local vel = chassis:GetVelocityAtPosition(couplerPos)
				local force = jK * (restDist - hit.Distance) - jD * vel.Y
				jockeyForce = Vector3.yAxis * math.clamp(force, 0.0, tongue * 4.0)
			end
		end
		jockey.Force = jockeyForce
	end

	-- Observer wheel/suspension grounding solver: runs on EVERY client so non-drivers never see floating/frozen vehicles
	local function stepObserverWheelVisuals(dt: number, rig: ActiveRigTrack, rcParams: RaycastParams)
		local pCfg = VehicleConfig.Pickup
		local pChassis = rig.PickupChassis
		if pChassis.Parent then
			local cf = pChassis.CFrame
			local upDir = cf.UpVector
			local fwdSpeed = pChassis.AssemblyLinearVelocity:Dot(cf.LookVector)
			local steerAttr = rig.PickupModel:GetAttribute(ATTR.SteerAngleRad)
			local targetSteer = if typeof(steerAttr) == "number" then steerAttr else 0.0
			rig.SteerAngleRad += (targetSteer - rig.SteerAngleRad) * (1.0 - math.exp(-12.0 * dt))

			local mountY = -0.35
			local restRayDist = pCfg.ChassisRideHeight + mountY + 0.95
			for _, w in pCfg.Wheels do
				local st = rig.PickupWheels[w.Id]
				if not st or not st.MountAtt then
					continue
				end
				local mountWorld = cf:PointToWorldSpace(Vector3.new(w.LocalPos.X, mountY, w.LocalPos.Z))
				local hit = raycastGroundOnly(mountWorld, -upDir * (restRayDist + 1.4), rcParams)
				local localWheelY = -2.2
				if hit then
					local wheelCenterLocal = cf:PointToObjectSpace(hit.Position + upDir * pCfg.WheelRadius)
					localWheelY = math.clamp(wheelCenterLocal.Y, -2.9, -0.55)
				end
				st.SpinRad = (st.SpinRad - (fwdSpeed / pCfg.WheelRadius) * dt) % TWO_PI
				local wheelSteer = if w.IsFront then rig.SteerAngleRad else 0.0
				st.MountAtt.CFrame = CFrame.new(w.LocalPos.X, localWheelY, w.LocalPos.Z)
					* CFrame.Angles(0, wheelSteer, 0)
					* CFrame.Angles(st.SpinRad, 0, 0)
			end
			if rig.SteeringWheelAtt and rig.SteeringWheelAtt.Parent then
				local wheelVisualRad = math.clamp(rig.SteerAngleRad * 5.2, math.rad(-210), math.rad(210))
				rig.SteeringWheelAtt.CFrame = CFrame.new(-1.35, 2.25, -2.08) * CFrame.Angles(math.rad(-26), 0, wheelVisualRad)
			end
		end

		local tCfg = VehicleConfig.Trailer
		local tChassis = rig.TrailerChassis
		if tChassis and tChassis.Parent then
			local tcf = tChassis.CFrame
			local tup = tcf.UpVector
			local tFwdSpeed = tChassis.AssemblyLinearVelocity:Dot(tcf.LookVector)
			local tRestDist = tCfg.ChassisRideHeight - 0.35 + 0.95
			for _, w in tCfg.Wheels do
				local st = rig.TrailerWheels[w.Id]
				if not st or not st.MountAtt then
					continue
				end
				local mountWorld = tcf:PointToWorldSpace(Vector3.new(w.LocalPos.X, -0.35, w.LocalPos.Z))
				local hit = raycastGroundOnly(mountWorld, -tup * (tRestDist + 1.4), rcParams)
				local localWheelY = -2.1
				if hit then
					local wheelCenterLocal = tcf:PointToObjectSpace(hit.Position + tup * tCfg.WheelRadius)
					localWheelY = math.clamp(wheelCenterLocal.Y, -2.8, -1.4)
				end
				st.SpinRad = (st.SpinRad - (tFwdSpeed / tCfg.WheelRadius) * dt) % TWO_PI
				st.MountAtt.CFrame = CFrame.new(w.LocalPos.X, localWheelY, w.LocalPos.Z) * CFrame.Angles(st.SpinRad, 0, 0)
			end
		end
	end

	table.insert(
		connections,
		RunService.PreSimulation:Connect(function(dt: number)
			local stepDt = math.clamp(dt, 1 / 240, 1 / 10)
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil

			-- Find which vehicle & seat index the local player is occupying right now
			local seatedRig: ActiveRigTrack? = nil
			local seatedIdx = 0
			for rootM, r in allRigs do
				if not rootM.Parent or not r.PickupChassis.Parent then
					allRigs[rootM] = nil
					continue
				end
				if hum and hum.SeatPart then
					for idx, sObj in r.Seats do
						if sObj == hum.SeatPart then
							seatedRig = r
							seatedIdx = idx
							break
						end
					end
				end
			end

			activeRig = seatedRig
			activeSeatIndex = seatedIdx
			setVehicleSeatState(hum, seatedRig, seatedIdx)

			-- Animate ALL vehicles: full physics for driver/owner-parked vehicle, live ground-snapped visuals for every observer
			for _, rig in allRigs do
				local rcParams = RaycastParams.new()
				rcParams.FilterType = Enum.RaycastFilterType.Exclude
				rcParams.RespectCanCollide = true
				rcParams.CollisionGroup = "DevVehicleBody"
				local excludes: { Instance } = { rig.RootModel }
				for _, plr in Players:GetPlayers() do
					if plr.Character then
						table.insert(excludes, plr.Character)
					end
				end
				rcParams.FilterDescendantsInstances = excludes

				local isDrivingThis = (rig == seatedRig and seatedIdx == 1)
				local isOwnerParked = (not isDrivingThis) and (rig.Seat.Occupant == nil) and (rig.PickupModel:GetAttribute(ATTR.OwnerUserId) == localPlayer.UserId)

				if isDrivingThis or isOwnerParked then
					local curVel = rig.PickupChassis.AssemblyLinearVelocity
					local curFlatSpeed = Vector3.new(curVel.X, 0, curVel.Z).Magnitude
					local throttle = 0.0
					local steerInput = 0.0
					-- Let driverless moving vehicles coast and roll naturally; lock parking brake only once nearly stopped
					local handbrake = curFlatSpeed < 8.0

					if isDrivingThis then
						throttle = rig.Seat.ThrottleFloat
						steerInput = -rig.Seat.SteerFloat
						-- Fallback to direct WASD/Arrow keys in case VehicleSeat binding lags after Passenger -> Driver switch
						if not UserInputService:GetFocusedTextBox() then
							if math.abs(throttle) < 0.01 then
								local fwd = if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then 1 else 0
								local back = if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then 1 else 0
								throttle = fwd - back
							end
							if math.abs(steerInput) < 0.01 then
								local left = if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then 1 else 0
								local right = if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then 1 else 0
								steerInput = left - right
							end
						end
						handbrake = handbrakeHeld
					end

					local pCfg = VehicleConfig.Pickup
					local vel = rig.PickupChassis.AssemblyLinearVelocity
					local localVel = rig.PickupChassis.CFrame:VectorToObjectSpace(vel)
					local speedT = math.clamp(vel.Magnitude / pCfg.SteerHighSpeedRef, 0.0, 1.0)
					local maxSteerDeg = pCfg.SteerAngleLowSpeedDeg * (1.0 - speedT) + pCfg.SteerAngleHighSpeedDeg * speedT
					local slip = math.atan2(localVel.X, math.max(-localVel.Z, 1.0))
					if -localVel.Z > 8.0 and steerInput * slip < 0 then
						local slideT = math.clamp((math.abs(slip) - math.rad(8)) / math.rad(20), 0.0, 1.0)
						maxSteerDeg += (pCfg.SteerAngleLowSpeedDeg - maxSteerDeg) * slideT
					end
					local targetSteerRad = math.rad(maxSteerDeg) * steerInput
					rig.SteerAngleRad += (targetSteerRad - rig.SteerAngleRad) * (1.0 - math.exp(-pCfg.SteerResponsiveness * stepDt))

					local driverMass = if isDrivingThis then getDriverMass(char) else 0.0
					local avgGrip, surfName, fwdSpeed = stepPickupPhysics(stepDt, rig, rcParams, throttle, handbrake, driverMass)
					local serviceBrake = (throttle < -0.05 and fwdSpeed > 2.0) or (throttle > 0.05 and fwdSpeed < -2.0)
					local trailerPark = (not isDrivingThis) and handbrake
					stepTrailerPhysics(stepDt, rig, rcParams, trailerPark, serviceBrake)

					rig.CurrentGrip = avgGrip
					rig.CurrentSurfaceName = surfName

					if isDrivingThis then
						-- Replicate steering angle (~10 Hz or on change) so other players see wheels & steering wheel turn
						local nowClock = os.clock()
						if seatActionRemote and (math.abs(rig.SteerAngleRad - rig.LastSteerSent) > 0.025 or (nowClock - rig.LastSteerSentAt) > 0.14) then
							rig.LastSteerSent = rig.SteerAngleRad
							rig.LastSteerSentAt = nowClock
							seatActionRemote:FireServer("SteerSync", rig.SteerAngleRad)
						end
						local isBraking = handbrake or (throttle < -0.05 and fwdSpeed > 2.5)
						if isBraking ~= rig.LastBrakingSent then
							rig.LastBrakingSent = isBraking
							if lightToggleRemote then
								lightToggleRemote:FireServer("Brake", isBraking)
							end
						end
					end
				else
					stepObserverWheelVisuals(stepDt, rig, rcParams)
				end
			end

			stepAllPassengerDriveByPoses(stepDt, char)

			local rig = seatedRig
			if not rig or seatedIdx == 0 then
				hudGui.Enabled = false
				return
			end
			local isDriving = (seatedIdx == 1)
			local vel = rig.PickupChassis.AssemblyLinearVelocity
			local fwdSpeed = vel:Dot(rig.PickupChassis.CFrame.LookVector)
			local avgGrip = rig.CurrentGrip
			local surfName = rig.CurrentSurfaceName

			if isDriving and char and hum then
				-- Instant client-side bumper contact report removes server replication lag when nudging/ramming NPCs/Bandits/Monsters
				if impactReportRemote and vel.Magnitude >= 2.5 then
					local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
					if flatSpeed >= 2.5 then
						local extraAhead = math.clamp(flatSpeed * 0.06, 0.0, 4.5)
						local ovParams = OverlapParams.new()
						ovParams.FilterType = Enum.RaycastFilterType.Exclude
						local ovExcludes: { Instance } = { rig.RootModel, char }
						ovParams.FilterDescendantsInstances = ovExcludes
						local sweepCF = rig.PickupChassis.CFrame * CFrame.new(0, 1.5, -0.5 - extraAhead * 0.5)
						local hitParts = Workspace:GetPartBoundsInBox(sweepCF, Vector3.new(8.6, 5.2, 20.6 + extraAhead), ovParams)
						local nowClock = os.clock()
						local hitCd = if flatSpeed < 12.0 then 0.4 else 0.65
						local seen: { [Model]: boolean } = {}
						for _, hp in hitParts do
							local m = hp:FindFirstAncestorOfClass("Model")
							if not m or seen[m] then
								continue
							end
							seen[m] = true
							local lastT = localImpactCooldowns[m]
							if lastT and (nowClock - lastT) < hitCd then
								continue
							end
							local mHum = m:FindFirstChildOfClass("Humanoid")
							local mHrp = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("LowerTorso") or m.PrimaryPart
							if not mHum or mHum.Health <= 0 or not mHrp or not mHrp:IsA("BasePart") then
								continue
							end
							if mHrp:FindFirstChild("StationPinAtt") or mHrp:FindFirstChild("GuardPinAtt") or m:GetAttribute("IsInVehicle") == true or mHum.SeatPart ~= nil then
								continue
							end
							localImpactCooldowns[m] = nowClock
							local limbHitName = if m:FindFirstChild(hp.Name) and hp.Name ~= "HumanoidRootPart" then hp.Name else nil
							impactReportRemote:FireServer(m, vel, limbHitName)
							playLocalImpactThud(mHrp.Position, flatSpeed)

							-- Frame-0 client knockback prediction eliminates server round-trip ghosting against NPCs/Monsters
							local targetIsPlayer = Players:GetPlayerFromCharacter(m) ~= nil
							local isProtectedPlayer = targetIsPlayer and m:GetAttribute("CurrentZone") == "SafeShelter"
							if not isProtectedPlayer and not mHrp.Anchored then
								local flatVel = Vector3.new(vel.X, 0, vel.Z)
								local velDir = flatVel.Unit
								local awayVec = Vector3.new(mHrp.Position.X - rig.PickupChassis.Position.X, 0, mHrp.Position.Z - rig.PickupChassis.Position.Z)
								local awayDir = if awayVec.Magnitude > 0.1 then awayVec.Unit else velDir
								local impactDir = (velDir * 0.72 + awayDir * 0.28).Unit
								local isSlow = flatSpeed < 12.0
								local hLaunch = if isSlow then (flatSpeed * 1.15 + 7.5) else (flatSpeed * 1.25 + 12.0)
								local uLaunch = if isSlow then 4.0 else math.clamp(flatSpeed * 0.28 + 5.5, 6.5, 22.0)
								local predVel = impactDir * hLaunch + Vector3.new(0, uLaunch, 0)
								for _, pName in { "HumanoidRootPart", "UpperTorso", "LowerTorso" } do
									local limb = m:FindFirstChild(pName)
									if limb and limb:IsA("BasePart") and not limb.Anchored then
										limb.AssemblyLinearVelocity = predVel
									end
								end
							end
						end
					end
				end

				-- Rotate 3D steering wheel in sync with A/D steering and attach driver's hands via IKControl
				if rig.SteeringWheelAtt and rig.SteeringWheelAtt.Parent then
					local wheelVisualRad = math.clamp(rig.SteerAngleRad * 5.2, math.rad(-210), math.rad(210))
					rig.SteeringWheelAtt.CFrame = CFrame.new(-1.35, 2.25, -2.08) * CFrame.Angles(math.rad(-26), 0, wheelVisualRad)
				end
				ensureDriverHandIk(char, hum, rig)
				for _, hipName in { "LeftHip", "RightHip" } do
					local hip = char:FindFirstChild(hipName, true)
					if hip and hip:IsA("AnimationConstraint") then
						hip.Transform = CFrame.Angles(math.rad(82), 0, 0)
					end
				end
				for _, kneeName in { "LeftKnee", "RightKnee" } do
					local knee = char:FindFirstChild(kneeName, true)
					if knee and knee:IsA("AnimationConstraint") then
						knee.Transform = CFrame.Angles(math.rad(-80), 0, 0)
					end
				end
			else
				-- Only clear driver IK/grip; passenger hips/knees/lean are driven by stepAllPassengerDriveByPoses
				if activeGripIkL then
					activeGripIkL:Destroy()
					activeGripIkL = nil
				end
				if activeGripIkR then
					activeGripIkR:Destroy()
					activeGripIkR = nil
				end
			end

			-- Update compact Vehicle HUD (sits neatly above weapon strip for Passengers)
			hudGui.Enabled = true
			hudCard.Position = if isDriving then UDim2.new(0.5, 0, 1, -18) else UDim2.new(0.5, 0, 1, -84)

			local occupiedCount = 0
			for i, sb in seatBtns do
				local sDef = VehicleConfig.SeatDefs[i]
				local sObj = rig.Seats[i]
				local stStroke = seatStrokes[i]
				local isYou = (i == seatedIdx)
				local isOccupied = sObj ~= nil and sObj.Occupant ~= nil
				if isOccupied then
					occupiedCount += 1
				end
				local shortLbl = if sDef then sDef.ShortLabel else tostring(i)
				if isYou then
					sb.Text = shortLbl
					sb.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
					sb.TextColor3 = Color3.fromRGB(11, 12, 14)
					sb.Active = false
					sb.AutoButtonColor = false
					if stStroke then
						stStroke.Color = ShdUiTheme.Colors.SignalOrange
					end
				elseif isOccupied then
					sb.Text = "OCC"
					sb.BackgroundColor3 = Color3.fromRGB(48, 28, 30)
					sb.TextColor3 = Color3.fromRGB(245, 168, 168)
					sb.Active = false
					sb.AutoButtonColor = false
					if stStroke then
						stStroke.Color = Color3.fromRGB(226, 85, 85)
					end
				else
					sb.Text = shortLbl
					sb.BackgroundColor3 = Color3.fromRGB(29, 30, 32)
					sb.TextColor3 = ShdUiTheme.Colors.TextPrimary
					sb.Active = true
					sb.AutoButtonColor = true
					if stStroke then
						stStroke.Color = ShdUiTheme.Colors.HairlineBright
					end
				end
			end

			local isOwner = (rig.PickupModel:GetAttribute(ATTR.OwnerUserId) == localPlayer.UserId)
			local accRaw = rig.PickupModel:GetAttribute(ATTR.AccessMode)
			local accStr = if typeof(accRaw) == "string" then string.upper(accRaw) else "ALL"
			accessBtn.Text = if accStr == "FRIENDS" then "FRIEND" else accStr
			accessBtn.Active = isOwner
			accessBtn.AutoButtonColor = isOwner
			accessBtn.TextColor3 = if isOwner then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextSecondary

			local kmh = math.floor(math.abs(fwdSpeed) * 1.008 + 0.5)
			speedLbl.Text = tostring(kmh)
			local gearStr = "N"
			if fwdSpeed < -1.5 then
				gearStr = "R"
			elseif kmh >= 95 then
				gearStr = "5"
			elseif kmh >= 70 then
				gearStr = "4"
			elseif kmh >= 45 then
				gearStr = "3"
			elseif kmh >= 22 then
				gearStr = "2"
			elseif kmh >= 1 then
				gearStr = "1"
			end
			unitLbl.Text = string.format("KM/H · %s", gearStr)
			local gripPct = math.floor(avgGrip * 100 + 0.5)
			surfaceLbl.Text = string.format("%s %d%%", surfName, gripPct)
			surfaceLbl.TextColor3 = if gripPct >= 85
				then ShdUiTheme.Colors.SafeEmerald
				elseif gripPct >= 60 then ShdUiTheme.Colors.AmberWarning
				else ShdUiTheme.Colors.CriticalRed

			local itemCnt = if rig.TrailerModel then rig.TrailerModel:GetAttribute(ATTR.TrailerItemCount) else nil
			cargoHudLbl.Text = if isDriving and handbrakeHeld
				then "BRAKE"
				elseif not isDriving then string.format("SEATS %d/4", occupiedCount)
				elseif rig.TrailerModel == nil then string.format("SEATS %d/4", occupiedCount)
				elseif rig.TrailerModel:GetAttribute("TrailerAttached") == false then "DETACHED"
				else string.format("CARGO: %d", if typeof(itemCnt) == "number" then itemCnt else 0)
			cargoHudLbl.TextColor3 = if isDriving and handbrakeHeld
				then ShdUiTheme.Colors.CriticalRed
				elseif not isDriving then ShdUiTheme.Colors.PostureCyan
				else ShdUiTheme.Colors.SignalOrange
		end)
	)

	return {
		Destroy = function()
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			setVehicleSeatState(hum, nil, 0)
			for _, c in connections do
				c:Disconnect()
			end
			table.clear(connections)
			closeCargoModal()
			hudGui:Destroy()
			cargoGui:Destroy()
		end,
	}
end

return DevVehicleController
