--!strict

export type WheelMountDef = {
	Id: string,
	LocalPos: Vector3,
	IsFront: boolean,
	IsLeft: boolean,
}

export type TrailerCargoSnapshot = {
	TrailerId: string,
	MaxStacks: number,
	TotalItems: number,
	TrailerMaterials: { [string]: number },
	PlayerUnsecured: { [string]: number },
	PlayerSecured: { [string]: number },
}

local VehicleConfig = {}

VehicleConfig.Remotes = table.freeze({
	VehicleCargoAction = "DevVehicleCargoAction",
	VehicleCargoSync = "DevVehicleCargoSync",
	VehicleLightToggle = "DevVehicleLightToggle",
})

VehicleConfig.Attributes = table.freeze({
	IsDevPickup = "IsDevPickup4x4",
	IsDevTrailer = "IsDevLootTrailer",
	OwnerUserId = "VehicleOwnerUserId",
	HeadlightsOn = "VehicleHeadlightsOn",
	Braking = "VehicleBraking",
	TrailerId = "DevTrailerId",
	TrailerItemCount = "DevTrailerItemCount",
})

-- Post-Apocalyptic Pickup 4x4 (Hilux/Triton double-cab proportions, ~18.5 studs long x 7.8 studs wide)
VehicleConfig.Pickup = table.freeze({
	ChassisSize = Vector3.new(6.8, 1.5, 17.6),
	WheelRadius = 1.85,
	WheelWidth = 1.25,
	-- Suspension. SpringRate and DamperRate are per corner, multiplied by sprung mass.
	-- Static sag = Workspace.Gravity / (4 * SpringRate) = 2.72 studs.
	ChassisRideHeight = 3.85, -- chassis center above ground at rest
	SpringRate = 18.0,
	DamperRate = 3.0,
	AntiRollRatio = 0.45,
	-- How far below chassis center the tire forces act. Raise for more roll, dive and squat.
	RollArm = 1.1,
	-- Drive & handling
	MaxForwardSpeed = 96.0, -- ~97 km/h
	MaxReverseSpeed = 28.0,
	MaxDriveAccel = 44.0,
	ReverseAccel = 24.0,
	BrakeDecel = 68.0,
	EngineBrakeDecel = 14.0,
	RollingDrag = 0.014,
	AeroDrag = 0.0014,
	-- Speed-sensitive Ackermann steering
	SteerAngleLowSpeedDeg = 38.0,
	SteerAngleHighSpeedDeg = 17.0,
	SteerHighSpeedRef = 85.0,
	SteerResponsiveness = 9.0,
	-- Tires (slip angle model)
	TireMu = 1.00,
	FrontGripBias = 1.00,
	RearGripBias = 1.10, -- rear above front = natural understeer at the limit
	RearDriveShare = 0.60,
	LockedSlideRatio = 0.70, -- handbraked rear tire friction while sliding
	HitchLocalPos = Vector3.new(0, -0.15, 9.6),
	Wheels = table.freeze({
		table.freeze({ Id = "FL", LocalPos = Vector3.new(-3.65, -0.45, -5.65), IsFront = true, IsLeft = true }) :: WheelMountDef,
		table.freeze({ Id = "FR", LocalPos = Vector3.new(3.65, -0.45, -5.65), IsFront = true, IsLeft = false }) :: WheelMountDef,
		table.freeze({ Id = "RL", LocalPos = Vector3.new(-3.65, -0.45, 5.55), IsFront = false, IsLeft = true }) :: WheelMountDef,
		table.freeze({ Id = "RR", LocalPos = Vector3.new(3.65, -0.45, 5.55), IsFront = false, IsLeft = false }) :: WheelMountDef,
	}),
})

-- Articulated 2-Wheel Utility Loot Trailer (coupled via BallSocketConstraint with anti-jackknife limits)
VehicleConfig.Trailer = table.freeze({
	ChassisSize = Vector3.new(6.2, 1.1, 11.2),
	WheelRadius = 1.65,
	WheelWidth = 1.10,
	ChassisRideHeight = 3.85, -- matches pickup hitch height so the trailer rides level
	SpringSag = 2.2,
	DamperRate = 4.5,
	RollArm = 1.0,
	TireMu = 1.15,
	JockeySpringRate = 20.0, -- front stand, used only while detached
	RollingDrag = 0.015,
	CouplerLocalPos = Vector3.new(0, -0.15, -8.8),
	HitchUpperAngleDeg = 56,
	HitchTwistDeg = 22,
	MaxCargoStacks = 30,
	Wheels = table.freeze({
		table.freeze({ Id = "TL", LocalPos = Vector3.new(-3.45, -0.35, 1.25), IsFront = false, IsLeft = true }) :: WheelMountDef,
		table.freeze({ Id = "TR", LocalPos = Vector3.new(3.45, -0.35, 1.25), IsFront = false, IsLeft = false }) :: WheelMountDef,
	}),
})

-- Surface grip multipliers: Jakarta Tollway asphalt vs Ciliwung offroad terrain
VehicleConfig.SurfaceGrip = table.freeze({
	[Enum.Material.Asphalt] = 1.00,
	[Enum.Material.Concrete] = 0.98,
	[Enum.Material.Pavement] = 0.96,
	[Enum.Material.Cobblestone] = 0.92,
	[Enum.Material.Metal] = 0.88,
	[Enum.Material.WoodPlanks] = 0.85,
	[Enum.Material.Ground] = 0.72,
	[Enum.Material.Grass] = 0.70,
	[Enum.Material.LeafyGrass] = 0.68,
	[Enum.Material.Sand] = 0.62,
	[Enum.Material.Mud] = 0.54,
	[Enum.Material.Rock] = 0.82,
	[Enum.Material.Slate] = 0.84,
	[Enum.Material.Snow] = 0.48,
	[Enum.Material.Ice] = 0.32,
})

function VehicleConfig.GetSurfaceGrip(material: Enum.Material): number
	local mult = (VehicleConfig.SurfaceGrip :: { [Enum.Material]: number })[material]
	return if mult ~= nil then mult else 0.82
end

return table.freeze(VehicleConfig)
