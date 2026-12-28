--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type MonsterTelegraphOptions = {
	OnPerfectDodgePunch: ((dirWorld: Vector3, intensity: number) -> ())?,
}

export type MonsterTelegraphClient = {
	Destroy: (self: MonsterTelegraphClient) -> (),
}

type ActiveTelegraph = {
	Model: Model,
	AttackKind: string,
	IsGroundSlam: boolean,
	TargetUserId: number,
	Origin: Vector3,
	Direction: Vector3,
	TargetPos: Vector3,
	StartServerAt: number,
	Duration: number,
	DodgeFlashSec: number,
	Range: number,
	Width: number,
	Locked: boolean,
	FlashFired: boolean,
	GroundY: number,
	Folder: Folder,
	RailLeftSegs: { BasePart },
	RailRightSegs: { BasePart },
	RailCapSegs: { BasePart },
	CenterAxisSegs: { BasePart },
	ChevronLeft: BasePart?,
	ChevronRight: BasePart?,
	CorridorLeftPts: { Vector3 },
	CorridorRightPts: { Vector3 },
	CorridorCenterPts: { Vector3 },
	CorridorCapPts: { Vector3 },
	RingSegments: { BasePart },
	CrossTicks: { BasePart },
	InnerSweepRing: { BasePart },
	RingOuterPts: { Vector3 },
	RingCenterPt: Vector3,
	LastSampleAnchor: Vector3,
	LastSampleDir: Vector3,
	RingGui: BillboardGui,
	OuterDiamond: Frame,
	OuterStroke: UIStroke,
	GlintH: Frame,
	GlintV: Frame,
	GlintCore: Frame,
}

-- SHD Diegetic Tactical AR Vector Palette (zero cartoonish thick yellow blocks)
local COLORS = {
	ShdOrange = Color3.fromRGB(255, 106, 0),
	ThreatRed = Color3.fromRGB(244, 63, 78),
	CorrosiveLime = Color3.fromRGB(163, 230, 53),
	FlashAmberWhite = Color3.fromRGB(255, 224, 182),
	White = Color3.fromRGB(246, 249, 252),
}

local RING_SEGMENT_COUNT = 28
local INNER_RING_COUNT = 16
local CORRIDOR_SEGMENTS = 8
local CAP_SEGMENTS = 4
local GROUND_CLEARANCE = 0.18
local OUTER_DIAMOND_START_PX = 64
local OUTER_DIAMOND_END_PX = 18

local MonsterTelegraphClient = {}
local localPlayer = Players.LocalPlayer

local function getHeadAnchor(model: Model): BasePart?
	local visor = model:FindFirstChild("OpticVisor")
	if visor and visor:IsA("BasePart") then
		return visor
	end
	local head = model:FindFirstChild("HeadPivot") or model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head
	end
	local torso = model:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		return torso
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function buildFloorRaycastParams(): RaycastParams
	local excludes: { Instance } = {}
	local mFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if mFolder then
		table.insert(excludes, mFolder)
	end
	local dFolder = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
	if dFolder then
		table.insert(excludes, dFolder)
	end
	local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zFolder then
		table.insert(excludes, zFolder)
	end
	local tFolder = Workspace:FindFirstChild("MonsterTelegraphFx")
	if tFolder then
		table.insert(excludes, tFolder)
	end
	local stageFolder = Workspace:FindFirstChild("ShdClientHoloStage")
	if stageFolder then
		table.insert(excludes, stageFolder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(excludes, p.Character)
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	return params
end

local function sampleFloorYWithParams(worldPos: Vector3, refY: number, params: RaycastParams): number
	local origin = Vector3.new(worldPos.X, refY + 18.0, worldPos.Z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -56.0, 0), params)
	if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide) then
		return hit.Position.Y + GROUND_CLEARANCE
	end
	return refY + GROUND_CLEARANCE
end

local function sampleFloorY(worldPos: Vector3): number
	local params = buildFloorRaycastParams()
	return sampleFloorYWithParams(worldPos, worldPos.Y, params)
end

local function placeSegment(part: BasePart, p0: Vector3, p1: Vector3, widthX: number, heightY: number, color: Color3)
	local delta = p1 - p0
	local len = delta.Magnitude
	if len < 0.02 then
		part.Size = Vector3.new(widthX, heightY, 0.05)
		part.CFrame = CFrame.new(p0)
	else
		part.Size = Vector3.new(widthX, heightY, len + 0.05)
		part.CFrame = CFrame.lookAt((p0 + p1) * 0.5, p1)
	end
	part.Color = color
end

local function evalPolyline(pts: { Vector3 }, frac: number): Vector3
	local n = #pts
	if n == 0 then
		return Vector3.zero
	elseif n == 1 then
		return pts[1]
	end
	local scaled = math.clamp(frac, 0.0, 1.0) * (n - 1)
	local idx = math.clamp(math.floor(scaled) + 1, 1, n - 1)
	local alpha = scaled - (idx - 1)
	return pts[idx]:Lerp(pts[idx + 1], alpha)
end

local function makeArHairline(parent: Instance, name: string, size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function createHeadTimingBillboard(adornee: BasePart, baseColor: Color3): (BillboardGui, Frame, UIStroke, Frame, Frame, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Name = "ShdTelegraphConvergenceGui"
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(92, 92)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.0, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 135
	gui.ResetOnSpawn = false

	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	gui.Parent = playerGui or adornee

	-- Sharp 45-deg SHD inner reference diamond
	local inner = Instance.new("Frame")
	inner.Name = "InnerTargetDiamond"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromOffset(OUTER_DIAMOND_END_PX, OUTER_DIAMOND_END_PX)
	inner.Rotation = 45
	inner.BackgroundTransparency = 1
	inner.BorderSizePixel = 0
	inner.Parent = gui

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Color = COLORS.White
	innerStroke.Thickness = 1.2
	innerStroke.Transparency = 0.38
	innerStroke.Parent = inner

	-- Contracting SHD outer timing diamond
	local outer = Instance.new("Frame")
	outer.Name = "OuterClosingDiamond"
	outer.AnchorPoint = Vector2.new(0.5, 0.5)
	outer.Position = UDim2.fromScale(0.5, 0.5)
	outer.Size = UDim2.fromOffset(OUTER_DIAMOND_START_PX, OUTER_DIAMOND_START_PX)
	outer.Rotation = 45
	outer.BackgroundTransparency = 1
	outer.BorderSizePixel = 0
	outer.Parent = gui

	local outerStroke = Instance.new("UIStroke")
	outerStroke.Color = baseColor
	outerStroke.Thickness = 1.6
	outerStroke.Transparency = 0.12
	outerStroke.Parent = outer

	-- Precision razor-thin cross flare on final 0.25s Dodge Window
	local glintH = Instance.new("Frame")
	glintH.Name = "ArGlintH"
	glintH.AnchorPoint = Vector2.new(0.5, 0.5)
	glintH.Position = UDim2.fromScale(0.5, 0.5)
	glintH.Size = UDim2.fromOffset(72, 2)
	glintH.BackgroundColor3 = COLORS.FlashAmberWhite
	glintH.BorderSizePixel = 0
	glintH.Visible = false
	glintH.Parent = gui

	local glintV = Instance.new("Frame")
	glintV.Name = "ArGlintV"
	glintV.AnchorPoint = Vector2.new(0.5, 0.5)
	glintV.Position = UDim2.fromScale(0.5, 0.5)
	glintV.Size = UDim2.fromOffset(2, 46)
	glintV.BackgroundColor3 = COLORS.FlashAmberWhite
	glintV.BorderSizePixel = 0
	glintV.Visible = false
	glintV.Parent = gui

	local glintCore = Instance.new("Frame")
	glintCore.Name = "ArGlintCore"
	glintCore.AnchorPoint = Vector2.new(0.5, 0.5)
	glintCore.Position = UDim2.fromScale(0.5, 0.5)
	glintCore.Size = UDim2.fromOffset(10, 10)
	glintCore.Rotation = 45
	glintCore.BackgroundColor3 = COLORS.ShdOrange
	glintCore.BorderSizePixel = 0
	glintCore.Visible = false
	glintCore.Parent = gui

	return gui, outer, outerStroke, glintH, glintV, glintCore
end

local function spawnPerfectDodgeBurst(char: Model)
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return
	end
	local pos = hrp.Position + Vector3.new(0, -2.2, 0)
	local ring = Instance.new("Part")
	ring.Name = "ShdPerfectDodgePulse"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = COLORS.ShdOrange
	ring.Transparency = 0.25
	ring.Size = Vector3.new(0.08, 2.4, 2.4)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	TweenService:Create(ring, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.04, 9.2, 9.2),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(ring, 0.28)
end

function MonsterTelegraphClient.new(
	remotes: SurvivalRemoteBundle,
	options: MonsterTelegraphOptions?
): MonsterTelegraphClient
	local opts: MonsterTelegraphOptions = options or {}
	local connections: { RBXScriptConnection } = {}
	local activeByModel: { [Model]: ActiveTelegraph } = {}
	local destroyed = false

	local fxRoot = Workspace:FindFirstChild("MonsterTelegraphFx")
	if not fxRoot or not fxRoot:IsA("Folder") then
		local folder = Instance.new("Folder")
		folder.Name = "MonsterTelegraphFx"
		folder.Parent = Workspace
		fxRoot = folder
	end

	-- Ultra-thin 3px SHD screen-edge warning hairlines during final 0.25s evade window
	local edgeGui = Instance.new("ScreenGui")
	edgeGui.Name = "MonsterDangerEdgePulse"
	edgeGui.ResetOnSpawn = false
	edgeGui.IgnoreGuiInset = true
	edgeGui.DisplayOrder = 14
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		edgeGui.Parent = playerGui
	end

	local edgeBars: { Frame } = {}
	local edgeDefs = {
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.new(1, 0, 0, 3) },
		{ Pos = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 3) },
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.new(0, 3, 1, 0) },
		{ Pos = UDim2.new(1, -3, 0, 0), Size = UDim2.new(0, 3, 1, 0) },
	}
	for idx, def in edgeDefs do
		local bar = Instance.new("Frame")
		bar.Name = "DangerEdge_" .. tostring(idx)
		bar.Position = def.Pos
		bar.Size = def.Size
		bar.BackgroundColor3 = COLORS.ShdOrange
		bar.BackgroundTransparency = 1.0
		bar.BorderSizePixel = 0
		bar.Parent = edgeGui
		table.insert(edgeBars, bar)
	end

	local function clearTelegraph(model: Model)
		local active = activeByModel[model]
		if not active then
			return
		end
		activeByModel[model] = nil
		if active.Folder.Parent then
			active.Folder:Destroy()
		end
		if active.RingGui.Parent then
			active.RingGui:Destroy()
		end
	end

	local function buildCorridorGeometry(
		folder: Folder,
		_range: number,
		width: number,
		color: Color3
	): ({ BasePart }, { BasePart }, { BasePart }, { BasePart }, BasePart, BasePart)
		local railLSegs: { BasePart } = {}
		local railRSegs: { BasePart } = {}
		local axisSegs: { BasePart } = {}
		local capSegs: { BasePart } = {}
		for i = 1, CORRIDOR_SEGMENTS do
			table.insert(railLSegs, makeArHairline(folder, "ArRailLeft_" .. tostring(i), Vector3.new(0.065, 0.04, 1.0), color, 0.28))
			table.insert(railRSegs, makeArHairline(folder, "ArRailRight_" .. tostring(i), Vector3.new(0.065, 0.04, 1.0), color, 0.28))
			table.insert(axisSegs, makeArHairline(folder, "ArCenterAxis_" .. tostring(i), Vector3.new(0.04, 0.03, 1.0), color, 0.54))
		end
		for i = 1, CAP_SEGMENTS do
			table.insert(capSegs, makeArHairline(folder, "ArRailCap_" .. tostring(i), Vector3.new(0.065, 0.04, 1.0), color, 0.24))
		end
		local chevLen = math.max(1.4, width * 0.38)
		local chevL = makeArHairline(folder, "ArChevronL", Vector3.new(0.07, 0.045, chevLen), color, 0.14)
		local chevR = makeArHairline(folder, "ArChevronR", Vector3.new(0.07, 0.045, chevLen), color, 0.14)
		return railLSegs, railRSegs, capSegs, axisSegs, chevL, chevR
	end

	local function buildRingGeometry(
		folder: Folder,
		radius: number,
		color: Color3
	): ({ BasePart }, { BasePart }, { BasePart })
		local segs: { BasePart } = {}
		local segLen = (2 * math.pi * radius) / RING_SEGMENT_COUNT * 0.90
		for i = 1, RING_SEGMENT_COUNT do
			local seg = makeArHairline(folder, "ArOuterArc_" .. tostring(i), Vector3.new(segLen, 0.03, 0.05), color, 0.32)
			table.insert(segs, seg)
		end

		local ticks: { BasePart } = {}
		for i = 1, 4 do
			local tick = makeArHairline(folder, "ArAxisTick_" .. tostring(i), Vector3.new(0.05, 0.03, 0.75), color, 0.20)
			table.insert(ticks, tick)
		end

		local innerSegs: { BasePart } = {}
		for i = 1, INNER_RING_COUNT do
			local iseg = makeArHairline(folder, "ArSweepArc_" .. tostring(i), Vector3.new(0.4, 0.025, 0.04), color, 0.45)
			table.insert(innerSegs, iseg)
		end

		return segs, ticks, innerSegs
	end

	local function sampleCorridorSurface(active: ActiveTelegraph, dir: Vector3)
		local params = buildFloorRaycastParams()
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local halfW = active.Width * 0.5
		local refY = active.Origin.Y

		table.clear(active.CorridorLeftPts)
		table.clear(active.CorridorRightPts)
		table.clear(active.CorridorCenterPts)
		table.clear(active.CorridorCapPts)

		local prevC = refY
		local prevL = refY
		local prevR = refY
		for i = 0, CORRIDOR_SEGMENTS do
			local d = (i / CORRIDOR_SEGMENTS) * active.Range
			local cXZ = active.Origin + dir * d
			local lXZ = cXZ - right * halfW
			local rXZ = cXZ + right * halfW

			local cY = sampleFloorYWithParams(cXZ, prevC, params)
			local lY = sampleFloorYWithParams(lXZ, prevL, params)
			local rY = sampleFloorYWithParams(rXZ, prevR, params)
			prevC, prevL, prevR = cY, lY, rY

			table.insert(active.CorridorCenterPts, Vector3.new(cXZ.X, cY, cXZ.Z))
			table.insert(active.CorridorLeftPts, Vector3.new(lXZ.X, lY, lXZ.Z))
			table.insert(active.CorridorRightPts, Vector3.new(rXZ.X, rY, rXZ.Z))
		end

		local capRefY = prevC
		for i = 0, CAP_SEGMENTS do
			local alpha = (i / CAP_SEGMENTS) * 2.0 - 1.0
			local pXZ = active.Origin + dir * active.Range + right * (halfW * alpha)
			local pY = sampleFloorYWithParams(pXZ, capRefY, params)
			capRefY = pY
			table.insert(active.CorridorCapPts, Vector3.new(pXZ.X, pY, pXZ.Z))
		end

		active.LastSampleAnchor = active.Origin
		active.LastSampleDir = dir
	end

	local function positionCorridor(active: ActiveTelegraph, windupFrac: number, color: Color3)
		local chevL = active.ChevronLeft
		local chevR = active.ChevronRight
		if #active.RailLeftSegs == 0 or not chevL or not chevR then
			return
		end

		local dir = Vector3.new(active.Direction.X, 0, active.Direction.Z)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 0, -1)
		else
			dir = dir.Unit
		end

		local needsSample = #active.CorridorCenterPts == 0
			or (active.Origin - active.LastSampleAnchor).Magnitude > 0.6
			or active.LastSampleDir:Dot(dir) < 0.995
		if needsSample then
			sampleCorridorSurface(active, dir)
		end

		for i = 1, CORRIDOR_SEGMENTS do
			placeSegment(active.RailLeftSegs[i], active.CorridorLeftPts[i], active.CorridorLeftPts[i + 1], 0.065, 0.04, color)
			placeSegment(active.RailRightSegs[i], active.CorridorRightPts[i], active.CorridorRightPts[i + 1], 0.065, 0.04, color)
			if active.CenterAxisSegs[i] then
				placeSegment(active.CenterAxisSegs[i], active.CorridorCenterPts[i], active.CorridorCenterPts[i + 1], 0.04, 0.03, color)
			end
		end
		for i = 1, CAP_SEGMENTS do
			placeSegment(active.RailCapSegs[i], active.CorridorCapPts[i], active.CorridorCapPts[i + 1], 0.065, 0.04, color)
		end

		-- Sweeping chevron rides along the exact terrain-sampled corridor slope
		local sweepFrac = math.clamp((1.2 + (active.Range - 2.0) * windupFrac) / math.max(active.Range, 1.0), 0.04, 0.96)
		local tipFrac = math.min(1.0, sweepFrac + math.clamp(1.25 / math.max(active.Range, 1.0), 0.03, 0.14))
		local tipPt = evalPolyline(active.CorridorCenterPts, tipFrac) + Vector3.new(0, 0.04, 0)
		local leftWingBase = evalPolyline(active.CorridorLeftPts, sweepFrac)
		local rightWingBase = evalPolyline(active.CorridorRightPts, sweepFrac)
		local centerBase = evalPolyline(active.CorridorCenterPts, sweepFrac)
		local leftWing = centerBase:Lerp(leftWingBase, 0.72) + Vector3.new(0, 0.04, 0)
		local rightWing = centerBase:Lerp(rightWingBase, 0.72) + Vector3.new(0, 0.04, 0)
		placeSegment(chevL, leftWing, tipPt, 0.07, 0.045, color)
		placeSegment(chevR, rightWing, tipPt, 0.07, 0.045, color)
	end

	local function sampleRingSurface(active: ActiveTelegraph, centerPos: Vector3)
		local params = buildFloorRaycastParams()
		local centerY = sampleFloorYWithParams(centerPos, centerPos.Y, params)
		active.RingCenterPt = Vector3.new(centerPos.X, centerY, centerPos.Z)
		table.clear(active.RingOuterPts)

		local radius = active.Range
		for idx = 1, RING_SEGMENT_COUNT do
			local angle = ((idx - 1) / RING_SEGMENT_COUNT) * math.pi * 2
			local pXZ = centerPos + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local pY = sampleFloorYWithParams(pXZ, centerY, params)
			table.insert(active.RingOuterPts, Vector3.new(pXZ.X, pY, pXZ.Z))
		end
		active.LastSampleAnchor = centerPos
	end

	local function positionRing(active: ActiveTelegraph, centerPos: Vector3, windupFrac: number, color: Color3)
		if #active.RingOuterPts ~= RING_SEGMENT_COUNT or (centerPos - active.LastSampleAnchor).Magnitude > 0.6 then
			sampleRingSurface(active, centerPos)
		end

		for idx, seg in active.RingSegments do
			local p0 = active.RingOuterPts[idx]
			local p1 = active.RingOuterPts[(idx % RING_SEGMENT_COUNT) + 1]
			placeSegment(seg, p0, p1, 0.06, 0.04, color)
		end

		local centerPt = active.RingCenterPt
		for idx, tick in active.CrossTicks do
			local outerIdx = math.clamp(math.floor(((idx - 1) / 4) * RING_SEGMENT_COUNT) + 1, 1, RING_SEGMENT_COUNT)
			local outerPt = active.RingOuterPts[outerIdx]
			local innerPt = outerPt:Lerp(centerPt, math.clamp(0.85 / math.max(active.Range, 1.0), 0.05, 0.30))
			placeSegment(tick, outerPt, innerPt, 0.06, 0.04, color)
		end

		local sweepFrac = math.clamp(0.14 + 0.86 * windupFrac, 0.14, 1.0)
		for idx, iseg in active.InnerSweepRing do
			local u0 = ((idx - 1) / INNER_RING_COUNT) * RING_SEGMENT_COUNT
			local u1 = (idx / INNER_RING_COUNT) * RING_SEGMENT_COUNT
			local i0 = (math.floor(u0) % RING_SEGMENT_COUNT) + 1
			local i1 = (math.floor(u1) % RING_SEGMENT_COUNT) + 1
			local p0 = centerPt:Lerp(active.RingOuterPts[i0], sweepFrac) + Vector3.new(0, 0.03, 0)
			local p1 = centerPt:Lerp(active.RingOuterPts[i1], sweepFrac) + Vector3.new(0, 0.03, 0)
			placeSegment(iseg, p0, p1, 0.045, 0.035, color)
		end
	end

	local function startOrUpdateTelegraph(model: Model, originPos: Vector3, attackKind: string, windupSec: number, meta: { [string]: any }?)
		if meta and meta.UpdateOnly == true then
			local existing = activeByModel[model]
			if existing then
				if meta.Locked == true then
					existing.Locked = true
				end
				if typeof(meta.Direction) == "Vector3" then
					existing.Direction = meta.Direction
				end
				if typeof(meta.TargetPos) == "Vector3" then
					existing.TargetPos = meta.TargetPos
					existing.GroundY = sampleFloorY(meta.TargetPos)
				end
				existing.Origin = originPos
			end
			return
		end

		clearTelegraph(model)
		local headAnchor = getHeadAnchor(model)
		if not headAnchor then
			return
		end

		local isGroundSlam = if meta then meta.IsGroundSlam == true else false
		local targetUserId = if meta and typeof(meta.TargetUserId) == "number" then meta.TargetUserId else 0
		local dir = if meta and typeof(meta.Direction) == "Vector3" then meta.Direction else headAnchor.CFrame.LookVector
		local targetPos = if meta and typeof(meta.TargetPos) == "Vector3" then meta.TargetPos else originPos
		local duration = if meta and typeof(meta.Duration) == "number" and meta.Duration > 0.1 then meta.Duration else windupSec
		local flashSec = if meta and typeof(meta.DodgeFlashSec) == "number" then meta.DodgeFlashSec else MonsterConfig.DodgeFlashWindowSec
		local range = if meta and typeof(meta.Range) == "number" then meta.Range else 10.0
		local width = if meta and typeof(meta.Width) == "number" then meta.Width else 6.4
		local serverStart = if meta and typeof(meta.ServerStartAt) == "number"
			then meta.ServerStartAt
			else Workspace:GetServerTimeNow()

		local baseColor = if attackKind == "Spit" then COLORS.CorrosiveLime else COLORS.ShdOrange
		local folder = Instance.new("Folder")
		folder.Name = "Telegraph_" .. model.Name
		folder.Parent = fxRoot

		local railLSegs: { BasePart } = {}
		local railRSegs: { BasePart } = {}
		local railCapSegs: { BasePart } = {}
		local axisSegs: { BasePart } = {}
		local chevL: BasePart? = nil
		local chevR: BasePart? = nil
		local ringSegs: { BasePart } = {}
		local crossTicks: { BasePart } = {}
		local innerSweep: { BasePart } = {}
		local groundY = if attackKind == "Spit" then sampleFloorY(targetPos) else sampleFloorY(originPos)

		if attackKind == "Spit" or isGroundSlam then
			ringSegs, crossTicks, innerSweep = buildRingGeometry(folder, range, baseColor)
		else
			railLSegs, railRSegs, railCapSegs, axisSegs, chevL, chevR = buildCorridorGeometry(folder, range, width, baseColor)
		end

		local ringGui, outerDiamond, outerStroke, glintH, glintV, glintCore = createHeadTimingBillboard(headAnchor, baseColor)

		local active: ActiveTelegraph = {
			Model = model,
			AttackKind = attackKind,
			IsGroundSlam = isGroundSlam,
			TargetUserId = targetUserId,
			Origin = originPos,
			Direction = dir,
			TargetPos = targetPos,
			StartServerAt = serverStart,
			Duration = duration,
			DodgeFlashSec = flashSec,
			Range = range,
			Width = width,
			Locked = if meta and meta.Locked ~= nil then meta.Locked == true else true,
			FlashFired = false,
			GroundY = groundY,
			Folder = folder,
			RailLeftSegs = railLSegs,
			RailRightSegs = railRSegs,
			RailCapSegs = railCapSegs,
			CenterAxisSegs = axisSegs,
			ChevronLeft = chevL,
			ChevronRight = chevR,
			CorridorLeftPts = {},
			CorridorRightPts = {},
			CorridorCenterPts = {},
			CorridorCapPts = {},
			RingSegments = ringSegs,
			CrossTicks = crossTicks,
			InnerSweepRing = innerSweep,
			RingOuterPts = {},
			RingCenterPt = Vector3.new(originPos.X, groundY, originPos.Z),
			LastSampleAnchor = Vector3.new(1e9, 1e9, 1e9),
			LastSampleDir = Vector3.zero,
			RingGui = ringGui,
			OuterDiamond = outerDiamond,
			OuterStroke = outerStroke,
			GlintH = glintH,
			GlintV = glintV,
			GlintCore = glintCore,
		}
		activeByModel[model] = active
	end

	table.insert(
		connections,
		remotes.MonsterEvent.OnClientEvent:Connect(function(
			kind: unknown,
			a1: unknown,
			a2: unknown,
			a3: unknown,
			a4: unknown,
			a5: unknown
		)
			if kind == "Telegraph" then
				local model = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
				local pos = if typeof(a2) == "Vector3" then a2 :: Vector3 else nil
				local atkKind = if typeof(a3) == "string" then a3 :: string else "Melee"
				local windup = if typeof(a4) == "number" then a4 :: number else 0.72
				local meta = if typeof(a5) == "table" then a5 :: { [string]: any } else nil
				if model and pos then
					startOrUpdateTelegraph(model, pos, atkKind, windup, meta)
				end
			elseif kind == "TelegraphCancel" or kind == "MonsterDeath" then
				local model = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
				if model then
					clearTelegraph(model)
				end
			elseif kind == "PerfectDodge" then
				local char = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else localPlayer.Character
				local sourcePos = if typeof(a2) == "Vector3" then a2 :: Vector3 else nil
				SwordAudioClient.PlayPerfectDodge()
				if char then
					spawnPerfectDodgeBurst(char)
					if opts.OnPerfectDodgePunch and sourcePos then
						local hrp = char:FindFirstChild("HumanoidRootPart")
						if hrp and hrp:IsA("BasePart") then
							local away = hrp.Position - sourcePos
							if away.Magnitude > 0.1 then
								opts.OnPerfectDodgePunch(away.Unit, 0.24)
							end
						end
					end
				end
			end
		end)
	)

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if destroyed then
				return
			end
			if not edgeGui.Parent then
				local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
				if pg then
					edgeGui.Parent = pg
				end
			end

			local nowServer = Workspace:GetServerTimeNow()
			local showEdgeAlpha = 1.0
			local edgeColor = COLORS.ThreatRed

			for model, active in activeByModel do
				if not model.Parent then
					clearTelegraph(model)
					continue
				end
				local elapsed = nowServer - active.StartServerAt
				local remaining = active.Duration - elapsed
				local expireThreshold = if active.AttackKind == "Spit" then -0.45 else -0.08
				if remaining <= expireThreshold then
					clearTelegraph(model)
					continue
				end

				local frac = math.clamp(elapsed / math.max(active.Duration, 0.1), 0.0, 1.0)
				local inDodgeFlash = remaining <= active.DodgeFlashSec and remaining > -0.04
				local baseColor = if active.AttackKind == "Spit"
					then COLORS.CorrosiveLime
					else COLORS.ShdOrange:Lerp(COLORS.ThreatRed, frac)
				local liveColor = if inDodgeFlash then COLORS.FlashAmberWhite else baseColor

				active.RingGui.Enabled = remaining > -0.04 and (localPlayer:GetAttribute("ShdTerminalOpen") ~= true)

				if not active.Locked and active.AttackKind ~= "Spit" then
					local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						active.Origin = root.Position
						active.Direction = root.CFrame.LookVector
					end
				end

				if active.AttackKind == "Spit" then
					positionRing(active, active.TargetPos, frac, liveColor)
				elseif active.IsGroundSlam then
					local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
					local center = if root and root:IsA("BasePart") then root.Position else active.Origin
					positionRing(active, center, frac, liveColor)
				else
					positionCorridor(active, frac, liveColor)
				end

				local diaPx = math.floor(OUTER_DIAMOND_START_PX + (OUTER_DIAMOND_END_PX - OUTER_DIAMOND_START_PX) * frac + 0.5)
				active.OuterDiamond.Size = UDim2.fromOffset(diaPx, diaPx)
				active.OuterStroke.Color = liveColor
				active.OuterStroke.Thickness = if inDodgeFlash then 2.4 else 1.6

				if inDodgeFlash then
					if not active.FlashFired then
						active.FlashFired = true
						local head = getHeadAnchor(model)
						if head then
							SwordAudioClient.PlayMonsterDodgeFlash(head.Position)
						end
					end
					local flashFrac = math.clamp(1.0 - (math.max(0.0, remaining) / math.max(active.DodgeFlashSec, 0.05)), 0.0, 1.0)
					local ease = 1.0 - (1.0 - flashFrac) * (1.0 - flashFrac)
					local glintW = math.floor(78 - 22 * ease + 0.5)
					local glintH = math.floor(46 - 14 * ease + 0.5)
					active.GlintH.Visible = true
					active.GlintV.Visible = true
					active.GlintCore.Visible = true
					active.GlintH.Size = UDim2.fromOffset(glintW, 2)
					active.GlintV.Size = UDim2.fromOffset(2, glintH)
					active.GlintCore.BackgroundColor3 = COLORS.ShdOrange

					if active.TargetUserId == localPlayer.UserId then
						showEdgeAlpha = math.min(showEdgeAlpha, 0.42 + 0.35 * ease)
						edgeColor = COLORS.ShdOrange
					end
				else
					active.GlintH.Visible = false
					active.GlintV.Visible = false
					active.GlintCore.Visible = false
				end
			end

			for _, bar in edgeBars do
				bar.BackgroundColor3 = edgeColor
				bar.BackgroundTransparency = showEdgeAlpha
			end
		end)
	)

	local self = {} :: MonsterTelegraphClient
	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		for model in activeByModel do
			clearTelegraph(model)
		end
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		edgeGui:Destroy()
	end
	return self
end

return MonsterTelegraphClient
