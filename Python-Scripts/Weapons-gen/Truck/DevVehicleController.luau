--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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
	PickupForce: VectorForce,
	TrailerForce: VectorForce?,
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
	local trackedRig: ActiveRigTrack? = nil

	local cargoActionRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleCargoAction, 10) :: RemoteEvent?
	local cargoSyncRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleCargoSync, 10) :: RemoteEvent?
	local lightToggleRemote = survivalRemotes.Folder:WaitForChild(VehicleConfig.Remotes.VehicleLightToggle, 10) :: RemoteEvent?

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
	hudCard.Size = UDim2.fromOffset(320, 92)
	hudCard.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
	hudCard.BackgroundTransparency = 0.12
	hudCard.BorderSizePixel = 0
	hudCard.Parent = hudGui
	ShdUiTheme.AddStroke(hudCard, ShdUiTheme.Colors.SignalOrange, 1.3, 0.25)

	local speedLbl = Instance.new("TextLabel")
	speedLbl.Position = UDim2.fromOffset(14, 8)
	speedLbl.Size = UDim2.fromOffset(130, 42)
	speedLbl.BackgroundTransparency = 1
	speedLbl.Font = ShdUiTheme.Fonts.Heavy
	speedLbl.TextSize = 34
	speedLbl.TextXAlignment = Enum.TextXAlignment.Left
	speedLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	speedLbl.Text = "0"
	speedLbl.Parent = hudCard

	local unitLbl = Instance.new("TextLabel")
	unitLbl.Position = UDim2.fromOffset(14, 48)
	unitLbl.Size = UDim2.fromOffset(120, 18)
	unitLbl.BackgroundTransparency = 1
	unitLbl.Font = ShdUiTheme.Fonts.Body
	unitLbl.TextSize = 13
	unitLbl.TextXAlignment = Enum.TextXAlignment.Left
	unitLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	unitLbl.Text = "KM/H  |  GEAR N"
	unitLbl.Parent = hudCard

	local surfaceLbl = Instance.new("TextLabel")
	surfaceLbl.Position = UDim2.fromOffset(148, 12)
	surfaceLbl.Size = UDim2.fromOffset(158, 22)
	surfaceLbl.BackgroundTransparency = 1
	surfaceLbl.Font = ShdUiTheme.Fonts.Bold
	surfaceLbl.TextSize = 14
	surfaceLbl.TextXAlignment = Enum.TextXAlignment.Right
	surfaceLbl.TextColor3 = ShdUiTheme.Colors.SafeEmerald
	surfaceLbl.Text = "ASPHALT 100%"
	surfaceLbl.Parent = hudCard

	local cargoHudLbl = Instance.new("TextLabel")
	cargoHudLbl.Position = UDim2.fromOffset(148, 36)
	cargoHudLbl.Size = UDim2.fromOffset(158, 20)
	cargoHudLbl.BackgroundTransparency = 1
	cargoHudLbl.Font = ShdUiTheme.Fonts.Body
	cargoHudLbl.TextSize = 13
	cargoHudLbl.TextXAlignment = Enum.TextXAlignment.Right
	cargoHudLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	cargoHudLbl.Text = "TRAILER CARGO: 0"
	cargoHudLbl.Parent = hudCard

	local hintLbl = Instance.new("TextLabel")
	hintLbl.Position = UDim2.fromOffset(14, 68)
	hintLbl.Size = UDim2.new(1, -28, 0, 18)
	hintLbl.BackgroundTransparency = 1
	hintLbl.Font = ShdUiTheme.Fonts.Body
	hintLbl.TextSize = 12
	hintLbl.TextXAlignment = Enum.TextXAlignment.Center
	hintLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
	hintLbl.Text = "[E] Get Out   [SPACE] Handbrake   [L] Lights   [R] Flip"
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
	cargoPanel.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
	cargoPanel.BackgroundTransparency = 0.04
	cargoPanel.BorderSizePixel = 0
	cargoPanel.Parent = cargoGui
	ShdUiTheme.AddStroke(cargoPanel, ShdUiTheme.Colors.SignalOrange, 1.4, 0.2)

	local cargoHeader = Instance.new("Frame")
	cargoHeader.Size = UDim2.new(1, 0, 0, 48)
	cargoHeader.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	cargoHeader.BorderSizePixel = 0
	cargoHeader.Parent = cargoPanel

	local cargoTitle = Instance.new("TextLabel")
	cargoTitle.Position = UDim2.fromOffset(16, 0)
	cargoTitle.Size = UDim2.new(1, -120, 1, 0)
	cargoTitle.BackgroundTransparency = 1
	cargoTitle.Font = ShdUiTheme.Fonts.Heavy
	cargoTitle.TextSize = 18
	cargoTitle.TextXAlignment = Enum.TextXAlignment.Left
	cargoTitle.TextColor3 = ShdUiTheme.Colors.TextPrimary
	cargoTitle.Text = "LOOT TRAILER CARGO BED (0 ITEMS)"
	cargoTitle.Parent = cargoHeader

	local cargoCloseBtn = Instance.new("TextButton")
	cargoCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
	cargoCloseBtn.Position = UDim2.new(1, -8, 0.5, 0)
	cargoCloseBtn.Size = UDim2.fromOffset(88, 44)
	cargoCloseBtn.BackgroundColor3 = Color3.fromRGB(28, 36, 52)
	cargoCloseBtn.BorderSizePixel = 0
	cargoCloseBtn.Font = ShdUiTheme.Fonts.Bold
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
	loadAllBtn.Font = ShdUiTheme.Fonts.Bold
	loadAllBtn.TextSize = 14
	loadAllBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
	loadAllBtn.Text = "LOAD ALL UNSECURED LOOT"
	loadAllBtn.Parent = actionBar

	local takeAllBtn = Instance.new("TextButton")
	takeAllBtn.Position = UDim2.new(0.5, 6, 0, 0)
	takeAllBtn.Size = UDim2.new(0.5, -6, 1, 0)
	takeAllBtn.BackgroundColor3 = Color3.fromRGB(28, 38, 54)
	takeAllBtn.BorderSizePixel = 0
	takeAllBtn.Font = ShdUiTheme.Fonts.Bold
	takeAllBtn.TextSize = 14
	takeAllBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	takeAllBtn.Text = "TAKE ALL TO BACKPACK"
	takeAllBtn.Parent = actionBar
	ShdUiTheme.AddStroke(takeAllBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.3)

	local function makeColumn(xScale: number, xOff: number, titleText: string): ScrollingFrame
		local col = Instance.new("Frame")
		col.Position = UDim2.new(xScale, xOff, 0, 114)
		col.Size = UDim2.new(0.5, -20, 1, -128)
		col.BackgroundColor3 = Color3.fromRGB(14, 19, 29)
		col.BorderSizePixel = 0
		col.Parent = cargoPanel
		ShdUiTheme.AddStroke(col, ShdUiTheme.Colors.HairlineBright, 1, 0.45)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 8)
		lbl.Size = UDim2.new(1, -24, 0, 24)
		lbl.BackgroundTransparency = 1
		lbl.Font = ShdUiTheme.Fonts.Bold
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
				row.BackgroundColor3 = Color3.fromRGB(20, 27, 40)
				row.BorderSizePixel = 0
				row.Parent = scroll

				local nameLbl = Instance.new("TextLabel")
				nameLbl.Position = UDim2.fromOffset(10, 0)
				nameLbl.Size = UDim2.new(1, -104, 1, 0)
				nameLbl.BackgroundTransparency = 1
				nameLbl.Font = ShdUiTheme.Fonts.Body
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
				actBtn.Font = ShdUiTheme.Fonts.Bold
				actBtn.TextSize = 13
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
			emptyLbl.Font = ShdUiTheme.Fonts.Body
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
		local pickup = rootModel:WaitForChild("Pickup4x4_Hilux", 5)
		if not pickup or not pickup:IsA("Model") then
			return
		end
		if pickup:GetAttribute(ATTR.OwnerUserId) ~= localPlayer.UserId then
			return
		end
		local pChassis = pickup:WaitForChild("Chassis", 5)
		local seat = pickup:WaitForChild("DriverSeat", 5)
		if not pChassis or not pChassis:IsA("BasePart") or not seat or not seat:IsA("VehicleSeat") then
			return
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

		local _, initYaw, _ = pChassis.CFrame:ToOrientation()
		trackedRig = {
			RootModel = rootModel,
			PickupModel = pickup,
			TrailerModel = trailer,
			PickupChassis = pChassis,
			TrailerChassis = tChassis,
			Seat = seat,
			PickupForce = pForce,
			TrailerForce = tForce,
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
		}
	end

	for _, child in Workspace:GetChildren() do
		task.spawn(tryTrackRig, child)
	end
	table.insert(connections, Workspace.ChildAdded:Connect(function(child: Instance)
		task.spawn(tryTrackRig, child)
	end))
	table.insert(connections, Workspace.ChildRemoved:Connect(function(child: Instance)
		if trackedRig and trackedRig.RootModel == child then
			trackedRig = nil
			hudGui.Enabled = false
			closeCargoModal()
		end
	end))

	local HANDBRAKE_ACTION = "DevVehicleHandbrakeSink"
	local handbrakeBound = false
	local handbrakeHeld = false
	local enteredSeatAt = 0.0

	local function setDrivingControlsBound(hum: Humanoid?, bound: boolean)
		if bound == handbrakeBound then
			return
		end
		handbrakeBound = bound
		if bound then
			enteredSeatAt = os.clock()
			-- Sink Space at higher priority than Roblox ControlModule so [Space] never triggers Jump/Seat-Exit and works strictly as Handbrake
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
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
			end
		else
			handbrakeHeld = false
			ContextActionService:UnbindAction(HANDBRAKE_ACTION)
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			end
		end
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if input.KeyCode == Enum.KeyCode.Escape and cargoGui.Enabled then
				closeCargoModal()
				return
			end
			if gameProcessed or not trackedRig then
				return
			end
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum and trackedRig.Seat.Occupant == hum then
				if input.KeyCode == Enum.KeyCode.L then
					local curOn = trackedRig.PickupModel:GetAttribute(ATTR.HeadlightsOn) == true
					if lightToggleRemote then
						lightToggleRemote:FireServer("Headlights", not curOn)
					end
				elseif input.KeyCode == Enum.KeyCode.R then
					-- Upright flip recovery if player rolled the 4x4 upside down
					local pc = trackedRig.PickupChassis
					if pc.CFrame.UpVector.Y < 0.45 then
						local _, yaw, _ = pc.CFrame:ToOrientation()
						pc.CFrame = CFrame.new(pc.Position + Vector3.new(0, 4.0, 0)) * CFrame.Angles(0, yaw, 0)
						pc.AssemblyLinearVelocity = Vector3.zero
						pc.AssemblyAngularVelocity = Vector3.zero
					end
				elseif input.KeyCode == Enum.KeyCode.E and (os.clock() - enteredSeatAt) > 0.45 then
					local exitChassis = trackedRig.PickupChassis
					setDrivingControlsBound(hum, false)
					if lightToggleRemote then
						lightToggleRemote:FireServer("ExitVehicle", true)
					end
					-- Immediately unseat and teleport local client character outside the left driver door (zero stuck-in-cab)
					local hrp = char:FindFirstChild("HumanoidRootPart")
					hum.Sit = false
					task.delay(0.05, function()
						if hrp and hrp:IsA("BasePart") and hrp.Parent and exitChassis and exitChassis.Parent then
							local sidePos = (exitChassis.CFrame * CFrame.new(-6.4, 2.5, -0.5)).Position
							local rcExit = RaycastParams.new()
							rcExit.FilterType = Enum.RaycastFilterType.Exclude
							rcExit.FilterDescendantsInstances = { char, trackedRig and trackedRig.RootModel or exitChassis }
							local gHit = Workspace:Raycast(sidePos + Vector3.new(0, 4, 0), Vector3.new(0, -16, 0), rcExit)
							local safeY = if gHit then (gHit.Position.Y + 3.2) else sidePos.Y
							local finalPos = Vector3.new(sidePos.X, safeY, sidePos.Z)
							hrp.CFrame = CFrame.new(finalPos, finalPos + exitChassis.CFrame.LookVector)
							hrp.AssemblyLinearVelocity = Vector3.zero
							hrp.AssemblyAngularVelocity = Vector3.zero
						end
					end)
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

		local kCorner = mass * pCfg.SpringRate
		-- Damper is capped by frame time so body roll cannot ring at low FPS
		local cCorner = mass * math.min(pCfg.DamperRate, 0.06 / dt)
		local mountY = -0.35
		local restRayDist = pCfg.ChassisRideHeight + mountY + grav / (4.0 * pCfg.SpringRate)
		local maxRayDist = restRayDist + 0.8
		local wheelbase = 11.2
		local trackWidth = 7.3

		local compressions: { [string]: number } = {}
		local gripSum = 0.0
		local groundedCount = 0
		local sampleSurface = "AIRBORNE"
		local baseSteer = rig.SteerAngleRad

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

			-- Ackermann front steering angles
			local wheelSteer = 0.0
			if w.IsFront and math.abs(baseSteer) > 0.004 then
				local turnRadius = wheelbase / math.tan(math.abs(baseSteer))
				local isInner = (baseSteer < 0 and not w.IsLeft) or (baseSteer > 0 and w.IsLeft)
				local adjRadius = if isInner then math.max(3.5, turnRadius - trackWidth * 0.5) else (turnRadius + trackWidth * 0.5)
				wheelSteer = math.atan(wheelbase / adjRadius) * math.sign(baseSteer)
			end

			local mountWorld = cf:PointToWorldSpace(Vector3.new(w.LocalPos.X, mountY, w.LocalPos.Z))
			local hit = Workspace:Raycast(mountWorld, -upDir * maxRayDist, rcParams)
			local localWheelY = -2.65
			local rearLocked = handbrake and not w.IsFront

			if hit and st.ForceObj then
				local surfGrip = VehicleConfig.GetSurfaceGrip(hit.Material)
				local normal = hit.Normal
				local compression = math.max(0.0, restRayDist - hit.Distance)
				compressions[w.Id] = compression

				local contactVel = chassis:GetVelocityAtPosition(hit.Position)
				local hubVel = linVel + angVel:Cross(mountWorld - com)
				local springF = 0.0
				if compression > 0 then
					springF = math.clamp(kCorner * compression - cCorner * hubVel:Dot(upDir), 0.0, staticLoad * 3.2)
					-- Uneven soft ground works the suspension (position based, so no jitter when parked)
					if surfGrip < 0.8 then
						local bump = math.noise(hit.Position.X / 5.0, hit.Position.Z / 5.0)
						local speedT = math.clamp(math.abs(forwardSpeed) / 25.0, 0.0, 1.0)
						springF = math.max(0.0, springF + bump * cornerMass * 45.0 * (1.0 - surfGrip) * speedT)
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

					local braking = (throttleInput > 0.05 and forwardSpeed < -2.0) or (throttleInput < -0.05 and forwardSpeed > 2.0)
					local driveShare = (if w.IsFront then 1.0 - pCfg.RearDriveShare else pCfg.RearDriveShare) * 2.0
					local contact = math.clamp(loadRatio, 0.0, 1.2)
					if braking then
						local brakeF = load * (pCfg.BrakeDecel / grav) * surfGrip
						longForce = -math.sign(vLong) * math.min(brakeF, math.abs(vLong) * cornerMass * gain)
					elseif throttleInput > 0.05 then
						local ratio = math.clamp(forwardSpeed / pCfg.MaxForwardSpeed, 0.0, 1.0)
						local boost = 1.0 + 0.38 * math.exp(-ratio * 4.5)
						local torque = (1.0 - 0.72 * ratio * ratio) * boost
						longForce = cornerMass * pCfg.MaxDriveAccel * torque * throttleInput * surfGrip * driveShare * contact
					elseif throttleInput < -0.05 then
						local ratio = math.clamp(-forwardSpeed / pCfg.MaxReverseSpeed, 0.0, 1.0)
						longForce = cornerMass * pCfg.ReverseAccel * (1.0 - ratio) * throttleInput * surfGrip * contact
					else
						local engine = math.min(math.abs(vLong) * cornerMass * 1.8, cornerMass * pCfg.EngineBrakeDecel)
						local rolling = math.abs(vLong) * cornerMass * pCfg.RollingDrag * (8.0 + 24.0 * (1.0 - surfGrip))
						longForce = -math.sign(vLong) * math.min(engine + rolling, math.abs(vLong) * cornerMass * gain)
					end
				end

				-- Combined grip: drive and brake force use up part of the cornering grip
				if load > 0 and (parked or not rearLocked) then
					longForce = math.clamp(longForce, -limit, limit)
					local used = math.abs(longForce) / math.max(limit, 0.001)
					local latRoom = limit * math.sqrt(math.max(0.0, 1.0 - 0.75 * used * used))
					latForce = math.clamp(latForce, -latRoom, latRoom)
				end

				st.ForceObj.Force = normal * springF + wFwd * longForce + wRight * latForce

				local wheelCenterLocal = cf:PointToObjectSpace(hit.Position + upDir * pCfg.WheelRadius)
				localWheelY = math.clamp(wheelCenterLocal.Y, -2.9, -0.55)

				if not rearLocked then
					st.SpinRad = (st.SpinRad - (contactVel:Dot(wFwd) / pCfg.WheelRadius) * dt) % TWO_PI
				end
			else
				compressions[w.Id] = 0.0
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

		-- Anti-roll bar, only while both wheels of an axle carry load
		local function applyArb(idL: string, idR: string)
			local cL = compressions[idL] or 0.0
			local cR = compressions[idR] or 0.0
			local stL = rig.PickupWheels[idL]
			local stR = rig.PickupWheels[idR]
			if cL > 0 and cR > 0 and stL.ForceObj and stR.ForceObj then
				local arbF = (cL - cR) * kCorner * pCfg.AntiRollRatio
				stL.ForceObj.Force += upDir * arbF
				stR.ForceObj.Force -= upDir * arbF
			end
		end
		applyArb("FL", "FR")
		applyArb("RL", "RR")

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
		local wheelStatic = mass * grav * (-tCfg.CouplerLocalPos.Z / (axleZ - tCfg.CouplerLocalPos.Z)) * 0.5
		local kWheel = wheelStatic / tCfg.SpringSag
		local cWheel = mass * math.min(tCfg.DamperRate, 0.1 / dt)
		local mountY = -0.35
		local restRayDist = tCfg.ChassisRideHeight + mountY + tCfg.SpringSag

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

		for _, w in tCfg.Wheels do
			local st = rig.TrailerWheels[w.Id]
			local mountWorld = cf:PointToWorldSpace(Vector3.new(w.LocalPos.X, mountY, w.LocalPos.Z))
			local hit = Workspace:Raycast(mountWorld, -upDir * (restRayDist + 0.8), rcParams)
			local localWheelY = -2.6
			if hit and st.ForceObj then
				local surfGrip = VehicleConfig.GetSurfaceGrip(hit.Material)
				local normal = hit.Normal
				local compression = math.max(0.0, restRayDist - hit.Distance)
				local hubVel = linVel + angVel:Cross(mountWorld - com)
				local load = 0.0
				if compression > 0 then
					load = math.clamp(kWheel * compression - cWheel * hubVel:Dot(upDir), 0.0, wheelStatic * 3.2)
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

		-- Front stand holds the coupler up while detached
		local jockeyForce = Vector3.zero
		if not isAttached then
			local tongue = mass * grav * (axleZ / (axleZ - tCfg.CouplerLocalPos.Z))
			local sag = tongue / (mass * tCfg.JockeySpringRate)
			local restDist = tCfg.ChassisRideHeight + tCfg.CouplerLocalPos.Y + sag
			local couplerPos = cf:PointToWorldSpace(tCfg.CouplerLocalPos)
			local hit = Workspace:Raycast(couplerPos, Vector3.new(0, -(restDist + 0.8), 0), rcParams)
			if hit and hit.Distance < restDist then
				local vel = chassis:GetVelocityAtPosition(couplerPos)
				local force = mass * tCfg.JockeySpringRate * (restDist - hit.Distance) - mass * math.min(3.0, 0.1 / dt) * vel.Y
				jockeyForce = Vector3.yAxis * math.clamp(force, 0.0, tongue * 4.0)
			end
		end
		jockey.Force = jockeyForce
	end

	table.insert(
		connections,
		RunService.PreSimulation:Connect(function(dt: number)
			local rig = trackedRig
			if not rig or not rig.PickupChassis.Parent then
				return
			end
			local stepDt = math.clamp(dt, 1 / 240, 1 / 10)

			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local isDriving = hum ~= nil and rig.Seat.Occupant == hum
			setDrivingControlsBound(hum, isDriving)

			local throttle = 0.0
			local steerInput = 0.0
			local handbrake = false

			if isDriving then
				throttle = rig.Seat.ThrottleFloat
				steerInput = -rig.Seat.SteerFloat
				handbrake = handbrakeHeld
			else
				-- Engage parking brake when unoccupied so vehicle stays put on slopes
				handbrake = true
			end

			local pCfg = VehicleConfig.Pickup

			-- Speed-sensitive steering limit, with extra lock available for counter-steer
			local vel = rig.PickupChassis.AssemblyLinearVelocity
			local localVel = rig.PickupChassis.CFrame:VectorToObjectSpace(vel)
			local speedT = math.clamp(vel.Magnitude / pCfg.SteerHighSpeedRef, 0.0, 1.0)
			local maxSteerDeg = pCfg.SteerAngleLowSpeedDeg * (1.0 - speedT) + pCfg.SteerAngleHighSpeedDeg * speedT
			-- Positive slip means sliding right of the nose, so counter-steer is to the right (negative)
			local slip = math.atan2(localVel.X, math.max(-localVel.Z, 1.0))
			if -localVel.Z > 8.0 and steerInput * slip < 0 then
				local slideT = math.clamp((math.abs(slip) - math.rad(8)) / math.rad(20), 0.0, 1.0)
				maxSteerDeg += (pCfg.SteerAngleLowSpeedDeg - maxSteerDeg) * slideT
			end
			local targetSteerRad = math.rad(maxSteerDeg) * steerInput
			rig.SteerAngleRad += (targetSteerRad - rig.SteerAngleRad) * (1.0 - math.exp(-pCfg.SteerResponsiveness * stepDt))

			local rcParams = RaycastParams.new()
			rcParams.FilterType = Enum.RaycastFilterType.Exclude
			local excludes: { Instance } = { rig.RootModel }
			if char then
				table.insert(excludes, char)
			end
			rcParams.FilterDescendantsInstances = excludes

			local driverMass = if isDriving then getDriverMass(char) else 0.0
			local avgGrip, surfName, fwdSpeed = stepPickupPhysics(stepDt, rig, rcParams, throttle, handbrake, driverMass)
			local serviceBrake = (throttle < -0.05 and fwdSpeed > 2.0) or (throttle > 0.05 and fwdSpeed < -2.0)
			stepTrailerPhysics(stepDt, rig, rcParams, not isDriving, serviceBrake)

			rig.CurrentGrip = avgGrip
			rig.CurrentSurfaceName = surfName

			-- Brake light replication
			local isBraking = isDriving and (handbrake or (throttle < -0.05 and fwdSpeed > 2.5))
			if isBraking ~= rig.LastBrakingSent then
				rig.LastBrakingSent = isBraking
				if lightToggleRemote then
					lightToggleRemote:FireServer("Brake", isBraking)
				end
			end

			-- Update Driving HUD
			hudGui.Enabled = isDriving
			if isDriving then
				local kmh = math.floor(math.abs(fwdSpeed) * 1.008 + 0.5)
				speedLbl.Text = tostring(kmh)
				local gearStr = "N"
				if fwdSpeed < -1.5 then
					gearStr = "R"
				elseif kmh >= 72 then
					gearStr = "5"
				elseif kmh >= 52 then
					gearStr = "4"
				elseif kmh >= 34 then
					gearStr = "3"
				elseif kmh >= 16 then
					gearStr = "2"
				elseif kmh >= 1 then
					gearStr = "1"
				end
				unitLbl.Text = string.format("KM/H  |  GEAR %s", gearStr)
				local gripPct = math.floor(avgGrip * 100 + 0.5)
				surfaceLbl.Text = string.format("%s %d%%", surfName, gripPct)
				surfaceLbl.TextColor3 = if gripPct >= 85
					then ShdUiTheme.Colors.SafeEmerald
					elseif gripPct >= 60 then ShdUiTheme.Colors.AmberWarning
					else ShdUiTheme.Colors.CriticalRed

				local itemCnt = if rig.TrailerModel then rig.TrailerModel:GetAttribute(ATTR.TrailerItemCount) else nil
				cargoHudLbl.Text = if handbrakeHeld
					then "HANDBRAKE ACTIVE"
					elseif rig.TrailerModel == nil then "SOLO 4X4 MODE"
					elseif rig.TrailerModel:GetAttribute("TrailerAttached") == false then "TRAILER DETACHED"
					else string.format("TRAILER CARGO: %d", if typeof(itemCnt) == "number" then itemCnt else 0)
				cargoHudLbl.TextColor3 = if handbrakeHeld then ShdUiTheme.Colors.CriticalRed else ShdUiTheme.Colors.SignalOrange
			end
		end)
	)

	return {
		Destroy = function()
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			setDrivingControlsBound(hum, false)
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
