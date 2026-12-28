--!strict

export type LimpStepProfile = {
	LeftInjury: number,
	RightInjury: number,
	JitterScale: number,
}

export type LegIKTransforms = {
	LeftHip: CFrame,
	LeftKnee: CFrame,
	LeftAnkle: CFrame,
	RightHip: CFrame,
	RightKnee: CFrame,
	RightAnkle: CFrame,
	JustPlantedSide: number,
	SteppingWeight: number,
	LeftIsStepping: boolean,
	RightIsStepping: boolean,
	LeftSwingArc: number,
	RightSwingArc: number,
	HipTwistBias: number,
}

export type LegChain = {
	SideSign: number,
	FootPart: BasePart,
	HipAttach0: Attachment,
	HipAttach1: Attachment,
	KneeAttach0: Attachment,
	KneeAttach1: Attachment,
	AnkleAttach0: Attachment,
	AnkleAttach1: Attachment,
	ThighLength: number,
	ShinLength: number,
	SoleOffset: number,
	PlantedPos: Vector3,
	PlantedNormal: Vector3,
	IsStepping: boolean,
	StepProgress: number,
	StepDuration: number,
	StepArcHeight: number,
	StepStartPos: Vector3,
	StepStartNormal: Vector3,
	StepTargetPos: Vector3,
	StepTargetNormal: Vector3,
	Initialized: boolean,
	TerrainLockedXZ: Vector3,
	TerrainLockedHeading: Vector3,
	TerrainLockedPart: BasePart?,
	TerrainLockedPartLocalPos: Vector3,
	TerrainLockedPartLocalHeading: Vector3,
	TerrainIsLocked: boolean,
	TerrainLockAlpha: number,
	TerrainIkAlpha: number,
	SmoothedGroundY: number?,
}

export type CrawlLegTransforms = {
	LeftHip: CFrame,
	LeftKnee: CFrame,
	LeftAnkle: CFrame,
	RightHip: CFrame,
	RightKnee: CFrame,
	RightAnkle: CFrame,
}

export type HealthyTerrainIKResult = {
	Applied: boolean,
	PelvisOffsetY: number,
	LocalPelvisDelta: Vector3,
	LeftBlend: number,
	RightBlend: number,
	LeftHip: CFrame,
	LeftKnee: CFrame,
	LeftAnkle: CFrame,
	RightHip: CFrame,
	RightKnee: CFrame,
	RightAnkle: CFrame,
}

export type ProceduralFootIKImpl = {
	__index: ProceduralFootIKImpl,
	new: (character: Model, rootPart: BasePart, lowerTorso: BasePart) -> ProceduralFootIK?,
	Reset: (self: ProceduralFootIK) -> (),
	ResetTerrainState: (self: ProceduralFootIK) -> (),
	GetLegScale: (self: ProceduralFootIK) -> number,
	Step: (
		self: ProceduralFootIK,
		dt: number,
		rootTransform: CFrame,
		isGrounded: boolean,
		danger: number,
		downhillDir: Vector3,
		slopeAngleDeg: number,
		limpProfile: LimpStepProfile?
	) -> LegIKTransforms,
	StepCrawl: (
		self: ProceduralFootIK,
		rootTransform: CFrame,
		crawlPhase: number,
		moveBlend: number,
		yawRate: number
	) -> CrawlLegTransforms,
	SolveWorldFoot: (
		self: ProceduralFootIK,
		sideSign: number,
		rootWorldCF: CFrame,
		rootTransform: CFrame,
		footGroundPos: Vector3,
		floorNormal: Vector3,
		facingLookFlat: Vector3,
		facingRightFlat: Vector3,
		toePitchRad: number?
	) -> (CFrame, CFrame, CFrame),
	StepHealthyTerrainIK: (
		self: ProceduralFootIK,
		dt: number,
		nominalFloorY: number,
		baseRootTransform: CFrame,
		leftHipBase: CFrame,
		leftKneeBase: CFrame,
		leftAnkleBase: CFrame,
		rightHipBase: CFrame,
		rightKneeBase: CFrame,
		rightAnkleBase: CFrame,
		isGrounded: boolean,
		planarSpeed: number,
		maxPelvisDrop: number,
		lockHeightThresh: number,
		unlockHeightThresh: number,
		maxLockDrift: number,
		idlePlantTarget: number?
	) -> HealthyTerrainIKResult,
	_sampleFoothold: (self: ProceduralFootIK, xzPos: Vector3, refY: number) -> (Vector3, Vector3, boolean),
	_updateLegFoothold: (
		self: ProceduralFootIK,
		leg: LegChain,
		otherLeg: LegChain,
		dt: number,
		rootPos: Vector3,
		rightFlat: Vector3,
		lookFlat: Vector3,
		velXZ: Vector3,
		isGrounded: boolean,
		danger: number,
		downhillDir: Vector3,
		slopeAngleDeg: number,
		legInjury: number,
		otherInjury: number,
		jitterScale: number
	) -> (Vector3, Vector3, boolean),
}

export type ProceduralFootIK = typeof(setmetatable(
	{} :: {
		Character: Model,
		RootPart: BasePart,
		LowerTorso: BasePart,
		RootAttach0: Attachment,
		RootAttach1: Attachment,
		LeftLeg: LegChain,
		RightLeg: LegChain,
		RayParams: RaycastParams,
		SmoothedPelvisOffsetY: number,
		SmoothedIdlePlantAlpha: number,
		SmoothedIdleFloatGap: number,
		WasIdlePlanting: boolean,
		SmoothedFkStanceReachY: number,
		FkStanceCalibrated: boolean,
		SmoothedVelXZ: Vector3,
		AirTime: number,
		WasUnevenTerrain: boolean,
		LiveLegScale: number,
		LastMetricsRefreshClock: number,
	},
	{} :: ProceduralFootIKImpl
))

return {}
