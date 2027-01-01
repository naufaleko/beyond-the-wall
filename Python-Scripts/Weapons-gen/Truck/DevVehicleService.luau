--!strict

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local VehicleConfig = require(SurvivalShared:WaitForChild("VehicleConfig"))

local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type WheelMountDef = VehicleConfig.WheelMountDef

type ActiveVehicleEntry = {
	Owner: Player,
	RootModel: Model,
	PickupModel: Model,
	TrailerModel: Model?,
	PickupChassis: BasePart,
	TrailerChassis: BasePart?,
	HitchJoint: BallSocketConstraint?,
	HitchPrompt: ProximityPrompt?,
	IsTrailerAttached: boolean,
	Seat: VehicleSeat,
	TrailerId: string?,
	CargoMaterials: { [string]: number },
	CargoProps: { BasePart },
	Headlights: { SpotLight },
	HeadlightParts: { BasePart },
	BrakeLightParts: { BasePart },
	Connections: { RBXScriptConnection },
}

local DevVehicleService = {}

local ATTR = VehicleConfig.Attributes
local started = false
local remotesRef: SurvivalRemoteBundle? = nil
local cargoActionRemote: RemoteEvent? = nil
local cargoSyncRemote: RemoteEvent? = nil
local lightToggleRemote: RemoteEvent? = nil
local activeByUserId: { [number]: ActiveVehicleEntry } = {}
local activeByTrailerId: { [string]: ActiveVehicleEntry } = {}

local function isDevAllowed(player: Player): boolean
	return RunService:IsStudio() or DevAccessConfig.IsAuthorizedUserId(player.UserId)
end

local function sendToast(player: Player, category: string, message: string)
	if remotesRef and player.Parent then
		remotesRef.SurvivalToast:FireClient(player, category, message)
	end
end

local function makeBodyPart(
	parent: Model,
	name: string,
	size: Vector3,
	localCF: CFrame,
	mat: Enum.Material,
	col: Color3,
	canCollide: boolean,
	transparency: number?
): Part
	local chassis = parent.PrimaryPart :: BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = chassis.CFrame * localCF
	p.Material = mat
	p.Color = col
	p.Transparency = transparency or 0
	p.CanCollide = canCollide
	p.Massless = true
	p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent

	local wc = Instance.new("WeldConstraint")
	wc.Part0 = chassis
	wc.Part1 = p
	wc.Parent = p
	return p
end

local function buildWheelVisual(
	parent: Instance,
	chassis: BasePart,
	wheelDef: WheelMountDef,
	radius: number,
	width: number,
	useCloudWheelMesh: boolean?
): BasePart
	local mountAtt = Instance.new("Attachment")
	mountAtt.Name = "WheelMountAtt_" .. wheelDef.Id
	mountAtt.Position = wheelDef.LocalPos
	mountAtt.Parent = chassis

	local hub = Instance.new("Part")
	hub.Name = "WheelHub_" .. wheelDef.Id
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(width, radius * 2.0, radius * 2.0)
	hub.CFrame = chassis.CFrame * CFrame.new(wheelDef.LocalPos)
	hub.Material = Enum.Material.Rubber
	hub.Color = Color3.fromRGB(26, 28, 30)
	hub.CanCollide = false
	hub.Massless = true
	hub.Anchored = false
	hub.TopSurface = Enum.SurfaceType.Smooth
	hub.BottomSurface = Enum.SurfaceType.Smooth
	hub.Parent = parent

	local attachedCloudWheel = false
	if useCloudWheelMesh then
		local wheelTpl = CloudModelLoader.FindTemplate("Pickup4x4_Wheel")
		if wheelTpl then
			local cloned = wheelTpl:Clone()
			-- Mirror right-side wheel 180 deg around Y so outer alloy rim always faces outward
			local sideRot = if wheelDef.IsLeft then CFrame.identity else CFrame.Angles(0, math.pi, 0)
			local meshParts: { BasePart } = {}
			for _, desc in cloned:GetDescendants() do
				if desc:IsA("BasePart") then
					table.insert(meshParts, desc)
				end
			end
			if #meshParts > 0 then
				hub.Transparency = 1
				for _, mp in meshParts do
					mp.Anchored = false
					mp.CanCollide = false
					mp.Massless = true
					mp.CFrame = hub.CFrame * sideRot * mp.CFrame
					CloudModelLoader.ApplyPbrToPart(mp, "Pickup4x4_Wheel")
					mp.Parent = parent
					local wc = Instance.new("WeldConstraint")
					wc.Part0 = hub
					wc.Part1 = mp
					wc.Parent = mp
				end
				attachedCloudWheel = true
			end
			cloned:Destroy()
		end
	end

	if not attachedCloudWheel then
		-- Fallback offroad alloy rim + spoke stripe welded to wheel hub
		local rim = Instance.new("Part")
		rim.Name = "Rim_" .. wheelDef.Id
		rim.Shape = Enum.PartType.Cylinder
		rim.Size = Vector3.new(width + 0.08, radius * 1.16, radius * 1.16)
		rim.CFrame = hub.CFrame
		rim.Material = Enum.Material.Metal
		rim.Color = Color3.fromRGB(72, 76, 82)
		rim.CanCollide = false
		rim.Massless = true
		rim.Anchored = false
		rim.Parent = parent
		local rimWeld = Instance.new("WeldConstraint")
		rimWeld.Part0 = hub
		rimWeld.Part1 = rim
		rimWeld.Parent = rim

		local spoke = Instance.new("Part")
		spoke.Name = "Spoke_" .. wheelDef.Id
		spoke.Size = Vector3.new(width + 0.14, radius * 1.05, 0.24)
		spoke.CFrame = hub.CFrame
		spoke.Material = Enum.Material.Metal
		spoke.Color = Color3.fromRGB(168, 128, 56)
		spoke.CanCollide = false
		spoke.Massless = true
		spoke.Anchored = false
		spoke.Parent = parent
		local spokeWeld = Instance.new("WeldConstraint")
		spokeWeld.Part0 = hub
		spokeWeld.Part1 = spoke
		spokeWeld.Parent = spoke
	end

	local hubAtt = Instance.new("Attachment")
	hubAtt.Name = "HubAtt"
	hubAtt.Parent = hub

	-- RigidConstraint lets client PreSimulation animate suspension travel, Ackermann steer, and roll cleanly
	local rc = Instance.new("RigidConstraint")
	rc.Name = "WheelRigid_" .. wheelDef.Id
	rc.Attachment0 = mountAtt
	rc.Attachment1 = hubAtt
	rc.Parent = hub

	return hub
end

local function countTotalItems(cargo: { [string]: number }): number
	local total = 0
	for _, qty in cargo do
		if qty > 0 then
			total += qty
		end
	end
	return total
end

local function countStacks(cargo: { [string]: number }): number
	local stacks = 0
	for _, qty in cargo do
		if qty > 0 then
			stacks += 1
		end
	end
	return stacks
end

local function refreshTrailerCargoVisuals(entry: ActiveVehicleEntry)
	if not entry.TrailerModel or not entry.TrailerChassis then
		return
	end
	local total = countTotalItems(entry.CargoMaterials)
	entry.TrailerModel:SetAttribute(ATTR.TrailerItemCount, total)

	-- Progressively reveal 3D crates, bags, and drums on the trailer bed as loot piles up
	local visibleCount = if total <= 0 then 0 else math.clamp(math.ceil(total / 2), 1, #entry.CargoProps)
	for i, prop in entry.CargoProps do
		prop.Transparency = if i <= visibleCount then 0 else 1
		prop.CanCollide = (i <= visibleCount)
	end

	-- Scale trailer bed density slightly with cargo load so a full trailer feels heavier to tow
	local density = math.clamp(0.45 + total * 0.012, 0.45, 0.95)
	entry.TrailerChassis.CustomPhysicalProperties = PhysicalProperties.new(density, 0.35, 0.05, 1.0, 1.0)
end

local function sendCargoSnapshot(player: Player, entry: ActiveVehicleEntry)
	if not cargoSyncRemote or not player.Parent or not entry.TrailerId then
		return
	end
	local snap = BackpackService.GetSnapshot(player)
	cargoSyncRemote:FireClient(player, {
		TrailerId = entry.TrailerId,
		MaxStacks = VehicleConfig.Trailer.MaxCargoStacks,
		TotalItems = countTotalItems(entry.CargoMaterials),
		TrailerMaterials = table.clone(entry.CargoMaterials),
		PlayerUnsecured = table.clone(snap.UnsecuredMaterials),
		PlayerSecured = table.clone(snap.SecuredMaterials),
	})
end

local function applyHeadlightsState(entry: ActiveVehicleEntry, isOn: boolean)
	entry.PickupModel:SetAttribute(ATTR.HeadlightsOn, isOn)
	for _, sp in entry.Headlights do
		if sp.Parent then
			sp.Enabled = isOn
		end
	end
	for _, lp in entry.HeadlightParts do
		if lp.Parent then
			lp.Color = if isOn then Color3.fromRGB(255, 240, 198) else Color3.fromRGB(88, 92, 96)
		end
	end
end

local function applyBrakeLightsState(entry: ActiveVehicleEntry, isBraking: boolean)
	entry.PickupModel:SetAttribute(ATTR.Braking, isBraking)
	for _, bp in entry.BrakeLightParts do
		if bp.Parent then
			bp.Color = if isBraking then Color3.fromRGB(255, 42, 32) else Color3.fromRGB(116, 28, 24)
		end
	end
end

function DevVehicleService.DespawnPlayerVehicle(player: Player, silent: boolean?): boolean
	local entry = activeByUserId[player.UserId]
	if not entry then
		return false
	end

	-- Return any remaining loot stored in the trailer back to the player so items are never lost
	local returnedTotal = 0
	for matId, qty in entry.CargoMaterials do
		if qty > 0 then
			BackpackService.AddUnsecuredMaterial(player, matId, qty)
			returnedTotal += qty
		end
	end

	for _, c in entry.Connections do
		c:Disconnect()
	end
	table.clear(entry.Connections)
	activeByUserId[player.UserId] = nil
	if entry.TrailerId then
		activeByTrailerId[entry.TrailerId] = nil
	end

	if entry.RootModel.Parent then
		entry.RootModel:Destroy()
	end

	if not silent then
		if returnedTotal > 0 then
			sendToast(player, "Info", string.format("[DEV] Despawned Pickup + Trailer. Returned %d cargo item(s) to backpack.", returnedTotal))
		else
			sendToast(player, "Info", "[DEV] Despawned Pickup 4x4 + Trailer.")
		end
	end
	return true
end

function DevVehicleService.SpawnPickupWithTrailer(player: Player, withTrailer: boolean?): boolean
	local includeTrailer = if withTrailer == nil then true else withTrailer
	if not isDevAllowed(player) then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not hrp or not hrp:IsA("BasePart") then
		return false
	end

	DevVehicleService.DespawnPlayerVehicle(player, true)

	local forward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if forward.Magnitude < 0.05 then
		forward = Vector3.new(0, 0, -1)
	else
		forward = forward.Unit
	end

	-- Spawn 32 studs ahead oriented broadside so neither the Pickup nor the trailing Loot Trailer ever lands on the player
	local spawnXZ = hrp.Position + forward * 32.0
	local rcParams = RaycastParams.new()
	rcParams.FilterType = Enum.RaycastFilterType.Exclude
	rcParams.FilterDescendantsInstances = { char }
	local hit = Workspace:Raycast(Vector3.new(spawnXZ.X, hrp.Position.Y + 40.0, spawnXZ.Z), Vector3.new(0, -160.0, 0), rcParams)
	local groundY = if hit then hit.Position.Y else (hrp.Position.Y - 3.0)

	local yaw = math.atan2(-forward.X, -forward.Z) + math.pi * 0.5
	local pickupCF = CFrame.new(spawnXZ.X, groundY + VehicleConfig.Pickup.ChassisRideHeight, spawnXZ.Z) * CFrame.Angles(0, yaw, 0)

	local rootModel = Instance.new("Model")
	rootModel.Name = "DevVehicleRig_" .. player.Name

	-- =========================================================================
	-- 1. POST-APOCALYPTIC PICKUP 4x4 (Hilux / Triton Double-Cab Style)
	-- =========================================================================
	local pickupModel = Instance.new("Model")
	pickupModel.Name = "Pickup4x4_Hilux"
	pickupModel:SetAttribute(ATTR.IsDevPickup, true)
	pickupModel:SetAttribute(ATTR.OwnerUserId, player.UserId)
	pickupModel.Parent = rootModel

	local pCfg = VehicleConfig.Pickup
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = pCfg.ChassisSize
	chassis.CFrame = pickupCF
	chassis.Material = Enum.Material.Metal
	chassis.Color = Color3.fromRGB(42, 46, 44)
	chassis.CanCollide = true
	chassis.Anchored = false
	chassis.TopSurface = Enum.SurfaceType.Smooth
	chassis.BottomSurface = Enum.SurfaceType.Smooth
	-- Low center-of-mass density keeps the 4x4 planted on steep offroad slopes & highway turns
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.85, 0.35, 0.05, 1.0, 1.0)
	chassis.Parent = pickupModel
	pickupModel.PrimaryPart = chassis

	local bodyPaint = Color3.fromRGB(72, 82, 64) -- Dusty military olive drab
	local trimDark = Color3.fromRGB(34, 38, 42)
	local rustMetal = Color3.fromRGB(88, 66, 52)
	local glassCol = Color3.fromRGB(28, 38, 48)

	-- Ensure 3D Pickup4x4_Body & Pickup4x4_Wheel templates are loaded from Open Cloud
	CloudModelLoader.PreloadKeys({ "Pickup4x4_Body", "Pickup4x4_Wheel" }, "Pickup4x4_AlbedoDecal")

	local hitchBall = makeBodyPart(pickupModel, "TowHitchBall", Vector3.new(0.55, 0.55, 0.9), CFrame.new(0, -0.15, 9.6), Enum.Material.Metal, Color3.fromRGB(140, 144, 150), false, 1)

	local bodyTpl = CloudModelLoader.FindTemplate("Pickup4x4_Body")
	local mountedCloudBody = false
	if bodyTpl then
		local clonedBody = bodyTpl:Clone()
		local meshParts: { BasePart } = {}
		for _, desc in clonedBody:GetDescendants() do
			if desc:IsA("BasePart") then
				table.insert(meshParts, desc)
			end
		end
		if #meshParts > 0 then
			chassis.Transparency = 1
			-- Compensate Open Cloud glTF Z-mirror with 180 deg Y rotation around chassis origin (front -> -Z, hitch -> +Z)
			local mirrorFix = CFrame.Angles(0, math.pi, 0)
			for _, mp in meshParts do
				mp.Anchored = false
				mp.CanCollide = false
				mp.Massless = true
				mp.CFrame = chassis.CFrame * mirrorFix * mp.CFrame
				if string.find(mp.Name, "Glass") or string.find(mp.Name, "Windshield") then
					for _, sa in mp:GetChildren() do
						if sa:IsA("SurfaceAppearance") then
							sa:Destroy()
						end
					end
					mp.Material = Enum.Material.Glass
					mp.Color = glassCol
					mp.Transparency = 0.48
				else
					CloudModelLoader.ApplyPbrToPart(mp, "Pickup4x4_Body")
				end
				mp.Parent = pickupModel
				local wc = Instance.new("WeldConstraint")
				wc.Part0 = chassis
				wc.Part1 = mp
				wc.Parent = mp
			end
			-- Clean invisible exterior colliders for hood & cab roof (never blocking seat interior)
			makeBodyPart(pickupModel, "ColHood", Vector3.new(6.8, 2.0, 5.6), CFrame.new(0, 1.5, -6.4), Enum.Material.Metal, trimDark, true, 1)
			makeBodyPart(pickupModel, "ColRoof", Vector3.new(6.4, 0.5, 6.2), CFrame.new(0, 4.9, 0.05), Enum.Material.Metal, trimDark, true, 1)
			mountedCloudBody = true
		end
		clonedBody:Destroy()
	end

	if not mountedCloudBody then
		hitchBall.Transparency = 0
		-- Fallback procedural blockout if Open Cloud template is unavailable
		makeBodyPart(pickupModel, "Hood", Vector3.new(6.6, 1.6, 5.4), CFrame.new(0, 1.45, -6.1), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "FrontGrille", Vector3.new(5.8, 1.35, 0.4), CFrame.new(0, 1.3, -8.85), Enum.Material.DiamondPlate, trimDark, true)
		makeBodyPart(pickupModel, "FrontBumper", Vector3.new(7.4, 1.0, 1.1), CFrame.new(0, 0.45, -9.25), Enum.Material.Metal, trimDark, true)
		makeBodyPart(pickupModel, "CabLowerL", Vector3.new(0.55, 2.0, 6.8), CFrame.new(-3.1, 1.65, -0.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "CabLowerR", Vector3.new(0.55, 2.0, 6.8), CFrame.new(3.1, 1.65, -0.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "CabBackWall", Vector3.new(6.6, 4.1, 0.55), CFrame.new(0, 2.75, 3.05), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "CabRoof", Vector3.new(6.5, 0.4, 6.4), CFrame.new(0, 4.85, 0.05), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "BedFloor", Vector3.new(6.5, 0.35, 5.8), CFrame.new(0, 0.85, 6.2), Enum.Material.DiamondPlate, trimDark, true)
		makeBodyPart(pickupModel, "BedWallL", Vector3.new(0.45, 1.9, 6.0), CFrame.new(-3.1, 1.8, 6.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "BedWallR", Vector3.new(0.45, 1.9, 6.0), CFrame.new(3.1, 1.8, 6.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "BedTailgate", Vector3.new(6.5, 1.85, 0.4), CFrame.new(0, 1.8, 9.0), Enum.Material.Metal, bodyPaint, true)
	end

	-- Headlights, Roof LED Bar & Brake Lights
	local headlights: { SpotLight } = {}
	local headlightParts: { BasePart } = {}
	local brakeLightParts: { BasePart } = {}

	for _, xOff in { -2.35, 2.35 } do
		local hl = makeBodyPart(pickupModel, "Headlight", Vector3.new(1.15, 0.55, 0.25), CFrame.new(xOff, 1.35, -8.92), Enum.Material.Neon, Color3.fromRGB(255, 240, 198), false)
		local sp = Instance.new("SpotLight")
		sp.Face = Enum.NormalId.Front
		sp.Range = 95
		sp.Angle = 62
		sp.Brightness = 2.4
		sp.Color = Color3.fromRGB(255, 242, 206)
		sp.Shadows = false
		sp.Parent = hl
		table.insert(headlights, sp)
		table.insert(headlightParts, hl)

		local bl = makeBodyPart(pickupModel, "BrakeLight", Vector3.new(0.85, 0.75, 0.25), CFrame.new(xOff * 1.15, 1.65, 9.22), Enum.Material.Neon, Color3.fromRGB(116, 28, 24), false)
		table.insert(brakeLightParts, bl)
	end

	local ledBar = makeBodyPart(pickupModel, "RoofLedBar", Vector3.new(4.2, 0.34, 0.32), CFrame.new(0, 5.45, -2.55), Enum.Material.Neon, Color3.fromRGB(255, 244, 212), false)
	local roofSp = Instance.new("SpotLight")
	roofSp.Face = Enum.NormalId.Front
	roofSp.Range = 120
	roofSp.Angle = 72
	roofSp.Brightness = 1.8
	roofSp.Color = Color3.fromRGB(255, 246, 220)
	roofSp.Shadows = false
	roofSp.Parent = ledBar
	table.insert(headlights, roofSp)
	table.insert(headlightParts, ledBar)

	-- Driver VehicleSeat (Disabled = true so entry is strictly via [E] prompt, never accidental collision)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.2, 0.7, 2.2)
	seat.CFrame = chassis.CFrame * CFrame.new(-1.35, 1.35, -0.65)
	seat.Material = Enum.Material.Fabric
	seat.Color = Color3.fromRGB(48, 44, 40)
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.HeadsUpDisplay = false
	seat.Disabled = true
	seat.CanCollide = false
	seat.Massless = true
	seat.Parent = pickupModel
	local seatWeld = Instance.new("WeldConstraint")
	seatWeld.Part0 = chassis
	seatWeld.Part1 = seat
	seatWeld.Parent = seat

	-- Clean [E] Enter Driver Seat prompt on the cab side so player never has to climb over doors
	local enterPrompt = Instance.new("ProximityPrompt")
	enterPrompt.Name = "PickupEnterPrompt"
	enterPrompt.ObjectText = "Pickup 4x4 (Hilux)"
	enterPrompt.ActionText = "Get In Driver Seat"
	enterPrompt.KeyboardKeyCode = Enum.KeyCode.E
	enterPrompt.HoldDuration = 0.0
	enterPrompt.MaxActivationDistance = 12.0
	enterPrompt.RequiresLineOfSight = false
	enterPrompt.Parent = chassis

	-- Passenger seat disabled by default so walking near the cab never steals the driver from DriverSeat
	local passSeat = Instance.new("Seat")
	passSeat.Name = "PassengerSeat"
	passSeat.Size = Vector3.new(2.2, 0.7, 2.2)
	passSeat.CFrame = chassis.CFrame * CFrame.new(1.35, 1.35, -0.65)
	passSeat.Material = Enum.Material.Fabric
	passSeat.Color = Color3.fromRGB(48, 44, 40)
	passSeat.Disabled = true
	passSeat.CanCollide = false
	passSeat.Massless = true
	passSeat.Parent = pickupModel
	local passWeld = Instance.new("WeldConstraint")
	passWeld.Part0 = chassis
	passWeld.Part1 = passSeat
	passWeld.Parent = passSeat

	-- Physics VectorForce & Torque attachments on Pickup Chassis
	local physAtt = Instance.new("Attachment")
	physAtt.Name = "PhysicsCenterAtt"
	physAtt.Position = Vector3.new(0, -0.4, 0)
	physAtt.Parent = chassis

	local driveForce = Instance.new("VectorForce")
	driveForce.Name = "VehicleWorldForce"
	driveForce.Attachment0 = physAtt
	driveForce.RelativeTo = Enum.ActuatorRelativeTo.World
	driveForce.ApplyAtCenterOfMass = true
	driveForce.Force = Vector3.zero
	driveForce.Parent = chassis

	-- No artificial upright lock: Pickup runs 100% real 4-corner suspension physics (can genuinely sway, jump, and roll over on extreme terrain)
	-- Mount per-wheel VectorForces at Y = -0.35 (realistic 4x4 roll center) so cornering & braking naturally lean and squat the body
	for _, w in pCfg.Wheels do
		local wfAtt = Instance.new("Attachment")
		wfAtt.Name = "WheelForceAtt_" .. w.Id
		wfAtt.Position = Vector3.new(w.LocalPos.X, -0.35, w.LocalPos.Z)
		wfAtt.Parent = chassis

		local wf = Instance.new("VectorForce")
		wf.Name = "WheelForce_" .. w.Id
		wf.Attachment0 = wfAtt
		wf.RelativeTo = Enum.ActuatorRelativeTo.World
		wf.ApplyAtCenterOfMass = false
		wf.Force = Vector3.zero
		wf.Parent = chassis

		buildWheelVisual(pickupModel, chassis, w, pCfg.WheelRadius, pCfg.WheelWidth, true)
	end

	-- =========================================================================
	-- 2. OPTIONAL ARTICULATED 2-WHEEL LOOT TRAILER (BallSocketConstraint Hitch)
	-- =========================================================================
	local tCfg = VehicleConfig.Trailer
	local trailerId: string? = nil
	local trailerModel: Model? = nil
	local trailerChassis: BasePart? = nil
	local hitch: BallSocketConstraint? = nil
	local hitchPrompt: ProximityPrompt? = nil
	local cargoPrompt: ProximityPrompt? = nil
	local cargoProps: { BasePart } = {}

	if includeTrailer then
		local tid = HttpService:GenerateGUID(false)
		trailerId = tid
		local tModel = Instance.new("Model")
		tModel.Name = "LootTrailer"
		tModel:SetAttribute(ATTR.IsDevTrailer, true)
		tModel:SetAttribute(ATTR.OwnerUserId, player.UserId)
		tModel:SetAttribute(ATTR.TrailerId, tid)
		tModel:SetAttribute(ATTR.TrailerItemCount, 0)
		tModel:SetAttribute("TrailerAttached", true)
		tModel.Parent = rootModel
		trailerModel = tModel

		-- Place trailer aligned cleanly behind the pickup hitch
		local hitchWorldPos = (chassis.CFrame * CFrame.new(pCfg.HitchLocalPos)).Position
		local trailerCF = CFrame.new(hitchWorldPos) * (chassis.CFrame - chassis.CFrame.Position) * CFrame.new(-tCfg.CouplerLocalPos)

		local tChassis = Instance.new("Part")
		tChassis.Name = "TrailerChassis"
		tChassis.Size = tCfg.ChassisSize
		tChassis.CFrame = trailerCF
		tChassis.Material = Enum.Material.DiamondPlate
		tChassis.Color = Color3.fromRGB(54, 58, 62)
		tChassis.CanCollide = true
		tChassis.Anchored = false
		tChassis.TopSurface = Enum.SurfaceType.Smooth
		tChassis.BottomSurface = Enum.SurfaceType.Smooth
		tChassis.CustomPhysicalProperties = PhysicalProperties.new(0.45, 0.35, 0.05, 1.0, 1.0)
		tChassis.Parent = tModel
		tModel.PrimaryPart = tChassis
		trailerChassis = tChassis

		-- V-Frame Steel Drawbar connecting Trailer bed to Tow Hitch
		makeBodyPart(tModel, "DrawbarL", Vector3.new(0.32, 0.32, 4.1), CFrame.new(-1.1, -0.15, -6.9) * CFrame.Angles(0, math.rad(-26), 0), Enum.Material.Metal, trimDark, false)
		makeBodyPart(tModel, "DrawbarR", Vector3.new(0.32, 0.32, 4.1), CFrame.new(1.1, -0.15, -6.9) * CFrame.Angles(0, math.rad(26), 0), Enum.Material.Metal, trimDark, false)
		makeBodyPart(tModel, "CouplerHead", Vector3.new(0.75, 0.55, 0.9), CFrame.new(tCfg.CouplerLocalPos), Enum.Material.Metal, rustMetal, false)

		-- Trailer Cargo Bed Walls & Tailgate
		local bedPaint = Color3.fromRGB(82, 76, 62)
		makeBodyPart(tModel, "TrailerWallFront", Vector3.new(6.2, 2.2, 0.38), CFrame.new(0, 1.65, -5.45), Enum.Material.CorrodedMetal, bedPaint, true)
		makeBodyPart(tModel, "TrailerWallL", Vector3.new(0.38, 2.2, 11.2), CFrame.new(-2.95, 1.65, 0), Enum.Material.CorrodedMetal, bedPaint, true)
		makeBodyPart(tModel, "TrailerWallR", Vector3.new(0.38, 2.2, 11.2), CFrame.new(2.95, 1.65, 0), Enum.Material.CorrodedMetal, bedPaint, true)
		local tailgate = makeBodyPart(tModel, "TrailerTailgate", Vector3.new(6.2, 2.1, 0.4), CFrame.new(0, 1.6, 5.45), Enum.Material.CorrodedMetal, rustMetal, true)

		for _, xOff in { -2.4, 2.4 } do
			local tbl = makeBodyPart(tModel, "TrailerBrakeLight", Vector3.new(0.75, 0.5, 0.22), CFrame.new(xOff, 0.45, 5.68), Enum.Material.Neon, Color3.fromRGB(116, 28, 24), false)
			table.insert(brakeLightParts, tbl)
		end

		-- 8 Dynamic 3D Cargo Props revealed as player loads loot into the trailer
		local cargoLayout = {
			{ Pos = Vector3.new(-1.5, 1.45, -3.2), Sz = Vector3.new(2.4, 1.8, 2.4), Mat = Enum.Material.WoodPlanks, Col = Color3.fromRGB(132, 98, 64) },
			{ Pos = Vector3.new(1.4, 1.35, -3.0), Sz = Vector3.new(2.1, 1.6, 2.6), Mat = Enum.Material.Metal, Col = Color3.fromRGB(68, 86, 66) },
			{ Pos = Vector3.new(-1.4, 1.40, -0.2), Sz = Vector3.new(2.2, 1.7, 2.4), Mat = Enum.Material.Fabric, Col = Color3.fromRGB(112, 98, 72) },
			{ Pos = Vector3.new(1.4, 1.50, 0.2), Sz = Vector3.new(2.3, 1.9, 2.2), Mat = Enum.Material.WoodPlanks, Col = Color3.fromRGB(118, 84, 54) },
			{ Pos = Vector3.new(-1.4, 1.35, 2.8), Sz = Vector3.new(2.2, 1.6, 2.2), Mat = Enum.Material.Metal, Col = Color3.fromRGB(142, 54, 42) },
			{ Pos = Vector3.new(1.4, 1.40, 2.8), Sz = Vector3.new(2.0, 1.7, 2.4), Mat = Enum.Material.Fabric, Col = Color3.fromRGB(82, 88, 74) },
			{ Pos = Vector3.new(-0.3, 2.85, -1.6), Sz = Vector3.new(2.6, 1.3, 2.4), Mat = Enum.Material.Fabric, Col = Color3.fromRGB(98, 92, 68) },
			{ Pos = Vector3.new(0.2, 2.90, 1.6), Sz = Vector3.new(2.4, 1.4, 2.2), Mat = Enum.Material.WoodPlanks, Col = Color3.fromRGB(124, 92, 58) },
		}
		for i, spec in cargoLayout do
			local cp = makeBodyPart(tModel, "CargoProp_" .. i, spec.Sz, CFrame.new(spec.Pos), spec.Mat, spec.Col, false, 1)
			table.insert(cargoProps, cp)
		end

		-- Trailer Physics Force/Torque + 2 Independent Animated Wheels
		local tPhysAtt = Instance.new("Attachment")
		tPhysAtt.Name = "PhysicsCenterAtt"
		tPhysAtt.Position = tCfg.CouplerLocalPos
		tPhysAtt.Parent = tChassis

		local tForce = Instance.new("VectorForce")
		tForce.Name = "VehicleWorldForce"
		tForce.Attachment0 = tPhysAtt
		tForce.RelativeTo = Enum.ActuatorRelativeTo.World
		tForce.ApplyAtCenterOfMass = false -- jockey stand force at the coupler
		tForce.Force = Vector3.zero
		tForce.Parent = tChassis

		for _, w in tCfg.Wheels do
			local twAtt = Instance.new("Attachment")
			twAtt.Name = "WheelForceAtt_" .. w.Id
			twAtt.Position = Vector3.new(w.LocalPos.X, 0, w.LocalPos.Z)
			twAtt.Parent = tChassis

			local twf = Instance.new("VectorForce")
			twf.Name = "WheelForce_" .. w.Id
			twf.Attachment0 = twAtt
			twf.RelativeTo = Enum.ActuatorRelativeTo.World
			twf.ApplyAtCenterOfMass = false
			twf.Force = Vector3.zero
			twf.Parent = tChassis

			buildWheelVisual(tModel, tChassis, w, tCfg.WheelRadius, tCfg.WheelWidth)
		end

		-- Articulated BallSocketConstraint Hitch with anti-jackknife angular limits
		local pickupHitchAtt = Instance.new("Attachment")
		pickupHitchAtt.Name = "TowHitchAtt"
		pickupHitchAtt.Position = pCfg.HitchLocalPos
		pickupHitchAtt.Parent = chassis

		local trailerCouplerAtt = Instance.new("Attachment")
		trailerCouplerAtt.Name = "TrailerCouplerAtt"
		trailerCouplerAtt.Position = tCfg.CouplerLocalPos
		trailerCouplerAtt.Parent = tChassis

		local hJoint = Instance.new("BallSocketConstraint")
		hJoint.Name = "TrailerHitchJoint"
		hJoint.Attachment0 = pickupHitchAtt
		hJoint.Attachment1 = trailerCouplerAtt
		hJoint.LimitsEnabled = true
		hJoint.UpperAngle = tCfg.HitchUpperAngleDeg
		hJoint.TwistLimitsEnabled = true
		hJoint.TwistLowerAngle = -tCfg.HitchTwistDeg
		hJoint.TwistUpperAngle = tCfg.HitchTwistDeg
		hJoint.Restitution = 0.0
		hJoint.Parent = tChassis
		hitch = hJoint

		-- [E] Detach / Attach Trailer prompt on the rear tow hitch
		local hp = Instance.new("ProximityPrompt")
		hp.Name = "TrailerHitchPrompt"
		hp.ObjectText = "Tow Hitch"
		hp.ActionText = "Detach Trailer"
		hp.KeyboardKeyCode = Enum.KeyCode.E
		hp.HoldDuration = 0.0
		hp.MaxActivationDistance = 10.0
		hp.RequiresLineOfSight = false
		hp.Parent = hitchBall
		hitchPrompt = hp

		-- Interactive Tailgate Cargo Prompt
		local cp = Instance.new("ProximityPrompt")
		cp.Name = "TrailerCargoPrompt"
		cp.ObjectText = "Loot Trailer Cargo Bed"
		cp.ActionText = "Open Cargo Stash"
		cp.KeyboardKeyCode = Enum.KeyCode.E
		cp.HoldDuration = 0.0
		cp.MaxActivationDistance = 12.0
		cp.RequiresLineOfSight = false
		cp.Parent = tailgate
		cargoPrompt = cp
	end

	rootModel.Parent = Workspace

	local entry: ActiveVehicleEntry = {
		Owner = player,
		RootModel = rootModel,
		PickupModel = pickupModel,
		TrailerModel = trailerModel,
		PickupChassis = chassis,
		TrailerChassis = trailerChassis,
		HitchJoint = hitch,
		HitchPrompt = hitchPrompt,
		IsTrailerAttached = includeTrailer,
		Seat = seat,
		TrailerId = trailerId,
		CargoMaterials = {},
		CargoProps = cargoProps,
		Headlights = headlights,
		HeadlightParts = headlightParts,
		BrakeLightParts = brakeLightParts,
		Connections = {},
	}

	activeByUserId[player.UserId] = entry
	if trailerId then
		activeByTrailerId[trailerId] = entry
	end

	local isNight = Lighting:GetAttribute(DayNightConfig.Attributes.IsNight) == true
	applyHeadlightsState(entry, isNight)
	applyBrakeLightsState(entry, false)
	refreshTrailerCargoVisuals(entry)

	-- Grant network ownership of Pickup (and Trailer if present) to the driver so raycast suspension is zero-latency
	pcall(function()
		chassis:SetNetworkOwner(player)
		if trailerChassis then
			trailerChassis:SetNetworkOwner(player)
		end
	end)

	-- [E] Enter Driver Seat handler: keep seat.Disabled = false while occupied (setting Disabled = true ejects the occupant!)
	table.insert(
		entry.Connections,
		enterPrompt.Triggered:Connect(function(triggerPlayer: Player)
			if not isDevAllowed(triggerPlayer) then
				sendToast(triggerPlayer, "Danger", "Dev vehicle is restricted to developers.")
				return
			end
			if seat.Occupant ~= nil then
				return
			end
			local tChar = triggerPlayer.Character
			local tHum = if tChar then tChar:FindFirstChildOfClass("Humanoid") else nil
			if not tChar or not tHum or tHum.Health <= 0 then
				return
			end
			seat.Disabled = false
			enterPrompt.Enabled = false
			seat:Sit(tHum)
			pcall(function()
				chassis:SetNetworkOwner(triggerPlayer)
				if trailerChassis then
					trailerChassis:SetNetworkOwner(triggerPlayer)
				end
			end)
		end)
	)

	table.insert(
		entry.Connections,
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local occ = seat.Occupant
			if occ and occ.Parent then
				enterPrompt.Enabled = false
				if hitchPrompt then
					hitchPrompt.Enabled = false
				end
				local driver = Players:GetPlayerFromCharacter(occ.Parent)
				if driver then
					pcall(function()
						chassis:SetNetworkOwner(driver)
						if trailerChassis then
							trailerChassis:SetNetworkOwner(driver)
						end
					end)
				end
			else
				-- Only disable seat again AFTER occupant has left so accidental bumps never auto-sit
				seat.Disabled = true
				enterPrompt.Enabled = true
				if hitchPrompt then
					hitchPrompt.Enabled = true
				end
				applyBrakeLightsState(entry, false)
			end
		end)
	)

	if hitchPrompt and hitch and trailerChassis and trailerModel then
		table.insert(
			entry.Connections,
			hitchPrompt.Triggered:Connect(function(triggerPlayer: Player)
				if not isDevAllowed(triggerPlayer) then
					return
				end
				if entry.IsTrailerAttached then
					entry.IsTrailerAttached = false
					hitch.Enabled = false
					trailerModel:SetAttribute("TrailerAttached", false)
					hitchPrompt.ActionText = "Attach Trailer"
					sendToast(triggerPlayer, "Info", "Loot Trailer detached. Back up close to the coupler and press [E] to re-attach.")
				else
					local hitchPos = (chassis.CFrame * CFrame.new(pCfg.HitchLocalPos)).Position
					local couplerPos = (trailerChassis.CFrame * CFrame.new(tCfg.CouplerLocalPos)).Position
					if (hitchPos - couplerPos).Magnitude > 18.0 then
						sendToast(triggerPlayer, "Danger", "Back the Pickup closer to the trailer coupler to attach.")
						return
					end
					-- Snap trailer coupler cleanly onto tow ball before enabling BallSocketConstraint
					local alignTrailerCF = CFrame.new(hitchPos) * (chassis.CFrame - chassis.CFrame.Position) * CFrame.new(-tCfg.CouplerLocalPos)
					trailerChassis.CFrame = alignTrailerCF
					trailerChassis.AssemblyLinearVelocity = Vector3.zero
					trailerChassis.AssemblyAngularVelocity = Vector3.zero
					entry.IsTrailerAttached = true
					hitch.Enabled = true
					trailerModel:SetAttribute("TrailerAttached", true)
					hitchPrompt.ActionText = "Detach Trailer"
					sendToast(triggerPlayer, "Safe", "Loot Trailer attached to Pickup 4x4.")
				end
			end)
		)
	end

	if cargoPrompt then
		table.insert(
			entry.Connections,
			cargoPrompt.Triggered:Connect(function(triggerPlayer: Player)
				if not isDevAllowed(triggerPlayer) then
					sendToast(triggerPlayer, "Danger", "Dev vehicle cargo is restricted to developers.")
					return
				end
				sendCargoSnapshot(triggerPlayer, entry)
			end)
		)
	end

	if includeTrailer then
		sendToast(player, "Safe", "[DEV] Spawned Pickup 4x4 + Trailer. [E] Get In/Out, [E] at Tow Hitch to Detach/Attach, [Space] Handbrake, [L] Lights.")
	else
		sendToast(player, "Safe", "[DEV] Spawned Solo Pickup 4x4. [E] Get In/Out, [Space] Handbrake, [L] Lights.")
	end
	return true
end

function DevVehicleService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes

	-- Preload 3D Pickup4x4_Body & Pickup4x4_Wheel templates asynchronously so Dev Console spawn is instant
	task.spawn(function()
		CloudModelLoader.PreloadKeys({ "Pickup4x4_Body", "Pickup4x4_Wheel" }, "Pickup4x4_AlbedoDecal")
	end)

	local folder = survivalRemotes.Folder
	local function ensureRemote(name: string): RemoteEvent
		local existing = folder:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local rem = Instance.new("RemoteEvent")
		rem.Name = name
		rem.Parent = folder
		return rem
	end

	cargoActionRemote = ensureRemote(VehicleConfig.Remotes.VehicleCargoAction)
	cargoSyncRemote = ensureRemote(VehicleConfig.Remotes.VehicleCargoSync)
	lightToggleRemote = ensureRemote(VehicleConfig.Remotes.VehicleLightToggle)

	if lightToggleRemote then
		lightToggleRemote.OnServerEvent:Connect(function(player: Player, kind: unknown, state: unknown)
			local entry = activeByUserId[player.UserId]
			if not entry then
				return
			end
			if kind == "Headlights" and typeof(state) == "boolean" then
				applyHeadlightsState(entry, state)
			elseif kind == "Brake" and typeof(state) == "boolean" then
				applyBrakeLightsState(entry, state)
			elseif kind == "ExitVehicle" then
				local char = player.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hum and entry.Seat.Occupant == hum then
					-- Destroy SeatWeld cleanly and place player outside the left driver door on next frame
					local seatWeldObj = entry.Seat:FindFirstChild("SeatWeld")
					if seatWeldObj then
						seatWeldObj:Destroy()
					end
					hum.Sit = false
					task.defer(function()
						if hrp and hrp.Parent and entry.PickupChassis.Parent then
							local exitPos = (entry.PickupChassis.CFrame * CFrame.new(-6.0, 2.2, -0.5)).Position
							hrp.CFrame = CFrame.new(exitPos, exitPos + entry.PickupChassis.CFrame.LookVector)
							hrp.AssemblyLinearVelocity = Vector3.zero
						end
					end)
				end
			end
		end)
	end

	if cargoActionRemote then
		cargoActionRemote.OnServerEvent:Connect(function(player: Player, payload: unknown)
			if not isDevAllowed(player) or typeof(payload) ~= "table" then
				return
			end
			local req = payload :: { [string]: unknown }
			local trailerId = req.TrailerId
			if typeof(trailerId) ~= "string" then
				return
			end
			local entry = activeByTrailerId[trailerId]
			if not entry or not entry.TrailerChassis.Parent then
				return
			end
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not hrp or not hrp:IsA("BasePart") or (hrp.Position - entry.TrailerChassis.Position).Magnitude > 22.0 then
				sendToast(player, "Danger", "Move closer to the trailer tailgate to transfer cargo.")
				return
			end

			local action = req.Action
			if action == "DepositAllUnsecured" then
				local extracted, total = BackpackService.ExtractAllUnsecuredForDrop(player)
				if total <= 0 then
					sendToast(player, "Info", "No unsecured loot in your backpack to load.")
					sendCargoSnapshot(player, entry)
					return
				end
				for matId, qty in extracted do
					entry.CargoMaterials[matId] = (entry.CargoMaterials[matId] or 0) + qty
				end
				refreshTrailerCargoVisuals(entry)
				sendToast(player, "Safe", string.format("Loaded %d loot item(s) onto the trailer bed.", total))
				sendCargoSnapshot(player, entry)
			elseif action == "WithdrawAll" then
				local moved = 0
				for matId, qty in entry.CargoMaterials do
					if qty > 0 then
						BackpackService.AddUnsecuredMaterial(player, matId, qty)
						moved += qty
					end
				end
				table.clear(entry.CargoMaterials)
				refreshTrailerCargoVisuals(entry)
				if moved > 0 then
					sendToast(player, "Safe", string.format("Took %d loot item(s) from the trailer into backpack.", moved))
				end
				sendCargoSnapshot(player, entry)
			elseif action == "DepositOne" then
				local matId = req.MaterialId
				if typeof(matId) ~= "string" or matId == "" then
					return
				end
				if (entry.CargoMaterials[matId] or 0) == 0 and countStacks(entry.CargoMaterials) >= VehicleConfig.Trailer.MaxCargoStacks then
					sendToast(player, "Danger", "Trailer cargo bed is full.")
					return
				end
				if BackpackService.ConsumeMaterials(player, { [matId] = 1 }) then
					entry.CargoMaterials[matId] = (entry.CargoMaterials[matId] or 0) + 1
					refreshTrailerCargoVisuals(entry)
					sendCargoSnapshot(player, entry)
				end
			elseif action == "WithdrawOne" then
				local matId = req.MaterialId
				if typeof(matId) ~= "string" or (entry.CargoMaterials[matId] or 0) <= 0 then
					return
				end
				entry.CargoMaterials[matId] -= 1
				if entry.CargoMaterials[matId] <= 0 then
					entry.CargoMaterials[matId] = nil
				end
				BackpackService.AddUnsecuredMaterial(player, matId, 1)
				refreshTrailerCargoVisuals(entry)
				sendCargoSnapshot(player, entry)
			end
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		DevVehicleService.DespawnPlayerVehicle(player, true)
	end)
end

return DevVehicleService
