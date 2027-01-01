--!strict

export type ScanRig = {
	Render: (self: ScanRig, frame: RigFrame) -> (),
	Destroy: (self: ScanRig) -> (),
}

export type RigFrame = {
	Center: Vector3,
	Top: number,
	Bottom: number,
	ScanY: number,
	-- 0 to 1 while the projector opens, stays at 1 during the sweep, and returns to 0 when it closes
	Power: number,
	-- 0 to 1 during the light column and shockwave, nil outside of it
	Burst: number?,
	Time: number,
}

type Ring = {
	Part: Part,
	SetDepthBias: (studs: number) -> (),
	SetRadius: (radius: number) -> (),
	SetTransparency: (value: number) -> (),
}

local ScanRigFx = {}

local CYAN = Color3.fromRGB(70, 206, 255)
local WHITE_CYAN = Color3.fromRGB(196, 244, 255)
local DEEP_BLUE = Color3.fromRGB(38, 112, 255)
local PARKED = CFrame.new(0, -5000, 0)
local CORE_RADIUS = 2.5
local PROJECTOR_HEIGHT = 3.6

local function makeHolder(folder: Instance, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = PARKED
	part.Parent = folder
	return part
end

local function makeBeam(parent: Part, a0: Attachment, a1: Attachment, width0: number, width1: number, color: Color3): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = width0
	beam.Width1 = width1
	beam.Color = ColorSequence.new(color)
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 2.5
	beam.Parent = parent
	return beam
end

local function makeAttachment(parent: Part, cf: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.CFrame = cf
	attachment.Parent = parent
	return attachment
end

-- Coverage below 1 leaves gaps between the arcs, which is what makes the spin readable
local function makeRing(folder: Instance, name: string, arcs: number, coverage: number, width: number, color: Color3): Ring
	local holder = makeHolder(folder, name)
	local arcAngle = (math.pi * 2 / arcs) * coverage
	local entries = {}
	for i = 1, arcs do
		local from = (i - 1) * math.pi * 2 / arcs
		local a0 = makeAttachment(holder, CFrame.identity)
		local a1 = makeAttachment(holder, CFrame.identity)
		local beam = makeBeam(holder, a0, a1, width, width, color)
		beam.Segments = 14
		table.insert(entries, { From = from, A0 = a0, A1 = a1, Beam = beam })
	end

	local lastRadius = -1.0
	local lastTransparency = -1.0
	local function frameAt(angle: number, radius: number): CFrame
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		return CFrame.fromMatrix(Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius, tangent, Vector3.yAxis)
	end

	local function setRadius(radius: number)
		if math.abs(radius - lastRadius) < 0.01 then
			return
		end
		lastRadius = radius
		-- Bezier handle length that approximates a circular arc
		local curve = 4 / 3 * math.tan(arcAngle / 4) * radius
		for _, entry in entries do
			entry.A0.CFrame = frameAt(entry.From, radius)
			entry.A1.CFrame = frameAt(entry.From + arcAngle, radius)
			entry.Beam.CurveSize0 = curve
			entry.Beam.CurveSize1 = curve
		end
	end
	local function setTransparency(value: number)
		if math.abs(value - lastTransparency) < 0.01 then
			return
		end
		lastTransparency = value
		for _, entry in entries do
			entry.Beam.Transparency = NumberSequence.new(value)
		end
	end
	local function setDepthBias(studs: number)
		for _, entry in entries do
			entry.Beam.ZOffset = studs
		end
	end
	return { Part = holder, SetDepthBias = setDepthBias, SetRadius = setRadius, SetTransparency = setTransparency }
end

local function fade(base: number, power: number): number
	return 1.0 - (1.0 - base) * power
end

function ScanRigFx.new(character: Model, folder: Instance, lowDetail: boolean): ScanRig
	local core = makeRing(folder, "ScanCoreRing", 4, 1.0, 0.09, WHITE_CYAN)
	local inner = makeRing(folder, "ScanInnerRing", 3, 0.7, 0.2, CYAN)
	local outer = makeRing(folder, "ScanOuterRing", 8, 0.45, 0.1, DEEP_BLUE)
	local lens = makeRing(folder, "ScanLensRing", 3, 0.6, 0.08, WHITE_CYAN)
	local shock = makeRing(folder, "ScanShockRing", 6, 1.0, 0.35, WHITE_CYAN)
	local shockTrail = makeRing(folder, "ScanShockTrail", 6, 1.0, 0.16, CYAN)
	-- Keeps the wide ground rings visible over small bumps in the terrain
	shock.SetDepthBias(2.0)
	shockTrail.SetDepthBias(2.0)
	local ghosts = {}
	for i = 1, if lowDetail then 1 else 3 do
		ghosts[i] = makeRing(folder, "ScanGhostRing", 4, 1.0, 0.05, CYAN)
	end

	-- Light curtain that hangs above the scan line
	local curtain = makeHolder(folder, "ScanCurtain")
	local curtainBeams: { Beam } = {}
	local segments = if lowDetail then 12 else 24
	local segmentWidth = 2 * CORE_RADIUS * math.tan(math.pi / segments) * 1.02
	for i = 1, segments do
		local base = CFrame.Angles(0, i / segments * math.pi * 2, 0)
			* CFrame.new(0, 0, CORE_RADIUS)
			* CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis, -Vector3.zAxis)
		local a0 = makeAttachment(curtain, base)
		local a1 = makeAttachment(curtain, base + Vector3.new(0, 1.9, 0))
		local beam = makeBeam(curtain, a0, a1, segmentWidth, segmentWidth, CYAN)
		beam.FaceCamera = false
		beam.Brightness = 1.2
		table.insert(curtainBeams, beam)
	end

	-- Laser grid inside the scan plane
	local grid = makeHolder(folder, "ScanGrid")
	local gridBeams: { Beam } = {}
	local lines = if lowDetail then 1 else 3
	for i = -lines, lines do
		local offset = i / (lines + 1) * CORE_RADIUS
		local half = math.sqrt(CORE_RADIUS * CORE_RADIUS - offset * offset)
		for _, axis in { 0, math.pi * 0.5 } do
			local spin = CFrame.Angles(0, axis, 0)
			local a0 = makeAttachment(grid, spin * CFrame.new(-half, 0, offset))
			local a1 = makeAttachment(grid, spin * CFrame.new(half, 0, offset))
			table.insert(gridBeams, makeBeam(grid, a0, a1, 0.035, 0.035, CYAN))
		end
	end

	-- Fan of light from the projector down to the spinning ring
	local projector = makeHolder(folder, "ScanProjector")
	projector.Size = Vector3.one * 0.42
	projector.Material = Enum.Material.Neon
	projector.Color = WHITE_CYAN
	local apex = makeAttachment(projector, CFrame.identity)
	local fanBeams: { Beam } = {}
	local fanCount = if lowDetail then 4 else 9
	local fanHolder = makeHolder(folder, "ScanFan")
	for i = 1, fanCount do
		local angle = i / fanCount * math.pi * 2
		local edge = makeAttachment(fanHolder, CFrame.new(math.cos(angle) * CORE_RADIUS, 0, math.sin(angle) * CORE_RADIUS))
		table.insert(fanBeams, makeBeam(fanHolder, apex, edge, 0.04, 0.75, CYAN))
	end

	local column = makeHolder(folder, "ScanColumn")
	local columnBase = makeAttachment(column, CFrame.identity)
	local columnTop = makeAttachment(column, CFrame.new(0, 22, 0))
	local columnGlow = makeBeam(column, columnBase, columnTop, 0, 0, CYAN)
	local columnCore = makeBeam(column, columnBase, columnTop, 0, 0, WHITE_CYAN)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(WHITE_CYAN, DEEP_BLUE)
	sparks.Size = NumberSequence.new(0.28, 0)
	sparks.Transparency = NumberSequence.new(0.1, 1)
	sparks.Lifetime = NumberRange.new(0.35, 0.8)
	sparks.Speed = NumberRange.new(2.5, 6)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.Acceleration = Vector3.new(0, 7, 0)
	sparks.Rate = if lowDetail then 25 else 80
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Enabled = false
	local sparkSource = makeHolder(folder, "ScanSparks")
	sparkSource.Size = Vector3.new(3.6, 0.1, 3.6)
	sparks.Parent = sparkSource

	local light = Instance.new("PointLight")
	light.Color = CYAN
	light.Range = 14
	light.Brightness = 0
	light.Shadows = false
	light.Parent = curtain

	local outline = Instance.new("Highlight")
	outline.FillColor = CYAN
	outline.OutlineColor = WHITE_CYAN
	outline.FillTransparency = 1
	outline.OutlineTransparency = 1
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Adornee = character
	outline.Parent = folder

	local self = {} :: ScanRig

	function self:Render(frame: RigFrame)
		local power = math.clamp(frame.Power, 0.0, 1.0)
		local open = 1.0 - (1.0 - power) ^ 3
		local t = frame.Time
		local visible = power > 0.01
		local plane = if visible
			then CFrame.new(frame.Center.X, math.max(frame.ScanY, frame.Bottom + 0.08), frame.Center.Z)
			else PARKED
		local flicker = 0.92 + 0.08 * math.sin(t * 47.0)

		core.Part.CFrame = plane
		core.SetRadius(CORE_RADIUS * open)
		core.SetTransparency(fade(0.0, power))
		inner.Part.CFrame = plane * CFrame.Angles(0, t * 4.2, 0)
		inner.SetRadius(2.95 * open)
		inner.SetTransparency(fade(0.1, power))
		-- A slight tilt gives the outer ring a gyroscope wobble
		outer.Part.CFrame = plane * CFrame.Angles(0, -t * 2.6, 0) * CFrame.Angles(0.09, 0, 0)
		outer.SetRadius(3.4 * open)
		outer.SetTransparency(fade(0.15, power))
		for i, ghost in ghosts do
			local lift = i * 0.42 + 0.12 * math.sin(t * 9.0 + i)
			ghost.Part.CFrame = if visible then plane + Vector3.new(0, lift, 0) else PARKED
			ghost.SetRadius((CORE_RADIUS - i * 0.16) * open)
			ghost.SetTransparency(fade(0.35 + i * 0.16, power))
		end

		curtain.CFrame = plane
		local curtainTransparency = NumberSequence.new(fade(0.55, power * flicker), 1)
		for _, beam in curtainBeams do
			beam.Transparency = curtainTransparency
		end
		grid.CFrame = plane * CFrame.Angles(0, t * 0.7, 0)
		local gridTransparency = NumberSequence.new(fade(0.3, power * flicker))
		for _, beam in gridBeams do
			beam.Transparency = gridTransparency
		end

		local projectorPos = Vector3.new(frame.Center.X, frame.Top + PROJECTOR_HEIGHT, frame.Center.Z)
		projector.Transparency = if visible then 0.0 else 1.0
		projector.Size = Vector3.one * math.max(0.42 * open, 0.05)
		projector.CFrame = if visible
			then CFrame.new(projectorPos) * CFrame.Angles(t * 2.4, t * 3.1, math.pi * 0.25)
			else PARKED
		lens.Part.CFrame = if visible then CFrame.new(projectorPos) * CFrame.Angles(0, -t * 5.0, 0) else PARKED
		lens.SetRadius(0.8 * open)
		lens.SetTransparency(fade(0.05, power))
		fanHolder.CFrame = plane * CFrame.Angles(0, t * 1.5, 0)
		local fanTransparency = NumberSequence.new(fade(0.55, power * flicker), fade(0.93, power))
		for _, beam in fanBeams do
			beam.Transparency = fanTransparency
		end

		sparkSource.CFrame = plane
		sparks.Enabled = power > 0.6
		outline.OutlineTransparency = fade(0.05, power)
		outline.FillTransparency = fade(0.7 + 0.1 * math.sin(t * 22.0), power)

		local burst = frame.Burst
		local glow = power * 1.6
		if burst then
			local out = 1.0 - (1.0 - burst) ^ 3
			local ground = CFrame.new(frame.Center.X, frame.Bottom + 0.15, frame.Center.Z)
			shock.Part.CFrame = ground
			shock.SetRadius(0.4 + 7.0 * out)
			shock.SetTransparency(burst * burst)
			shockTrail.Part.CFrame = ground
			shockTrail.SetRadius(0.3 + 5.2 * out)
			shockTrail.SetTransparency(0.25 + 0.75 * burst)
			column.CFrame = ground
			local thickness = math.sin(math.min(burst * 1.6, 1.0) * math.pi)
			columnGlow.Width0, columnGlow.Width1 = 3.4 * thickness, 2.2 * thickness
			columnCore.Width0, columnCore.Width1 = 0.9 * thickness, 0.5 * thickness
			columnGlow.Transparency = NumberSequence.new(0.55, 1)
			columnCore.Transparency = NumberSequence.new(0.05, 1)
			glow += 5.0 * thickness
			curtain.CFrame = if visible then plane else ground
		else
			shock.Part.CFrame = PARKED
			shockTrail.Part.CFrame = PARKED
			column.CFrame = PARKED
		end
		light.Brightness = glow
	end

	function self:Destroy()
		-- The owner destroys the folder that holds every part of the rig
		sparks.Enabled = false
	end

	return self
end

return ScanRigFx
