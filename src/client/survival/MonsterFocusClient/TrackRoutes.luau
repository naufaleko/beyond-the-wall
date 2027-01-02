--!strict

-- Draws the route the server really gave a monster: where it goes now, where it goes after that, and its footprints.
-- The text in TrackRoute and TrackTrail is written by RoutePublisher on the server.

local Workspace = game:GetService("Workspace")

local UiFolder = script.Parent.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local PerformanceTierClient = require(UiFolder:WaitForChild("PerformanceTierClient"))
local FocusHelpers = require(script.Parent.FocusHelpers)

local LINES_BY_TIER: { [string]: number } = table.freeze({ Full = 5, Balanced = 3, Minimal = 2 })
local MAIN_SEGMENTS = 44
local NEXT_SEGMENTS = 26
local ARROWS = 9
local PRINTS = 7

local SAMPLE_STUDS = 3.5
local CORNER_STUDS = 2.2
local ARROW_GAP = 8.0
local ARROW_SPEED = 9.0
local LIFT = 0.25
-- Farther off than this the monster does something else (a leap, a knockback), so the line would lie
local MAX_OFF_ROUTE = 12.0
local PARAMS_REFRESH_SEC = 1.0
local PARK_CF = CFrame.new(0, -10000, 0)

local COLOR_PATROL = ShdUiTheme.Colors.SignalOrange
local COLOR_CHASE = ShdUiTheme.Colors.CriticalRed
local COLOR_PRINTS = ShdUiTheme.Colors.PostureCyan

type Strip = {
	Atts: { Attachment },
	Beams: { Beam },
	Used: number,
}

type Line = {
	Model: Model?,
	RouteText: string,
	TrailText: string,
	Points: { Vector3 },
	Lengths: { number },
	Main: Strip,
	Next: Strip,
	Arrows: { ConeHandleAdornment },
	Ring: CylinderHandleAdornment,
	Prints: { CylinderHandleAdornment },
	FirstShown: number,
}

export type TrackRoutes = {
	Step: (self: TrackRoutes, now: number, models: { Model }) -> (),
	Hide: (self: TrackRoutes) -> (),
	Destroy: (self: TrackRoutes) -> (),
}

local function parsePoints(text: string?): { Vector3 }
	local points: { Vector3 } = {}
	if not text or text == "" then
		return points
	end
	for _, chunk in string.split(text, ";") do
		local xyz = string.split(chunk, ",")
		local x, y, z = tonumber(xyz[1]), tonumber(xyz[2]), tonumber(xyz[3])
		if x and y and z then
			table.insert(points, Vector3.new(x, y, z))
		end
	end
	return points
end

-- A monster leans into a corner, it does not turn on the spot
local function roundCorners(points: { Vector3 }): { Vector3 }
	if #points < 3 then
		return points
	end
	local out: { Vector3 } = { points[1] }
	for i = 2, #points - 1 do
		local corner = points[i]
		local before, after = points[i - 1] - corner, points[i + 1] - corner
		local cut = math.min(CORNER_STUDS, before.Magnitude * 0.4, after.Magnitude * 0.4)
		if cut < 0.4 then
			table.insert(out, corner)
			continue
		end
		local a, b = corner + before.Unit * cut, corner + after.Unit * cut
		table.insert(out, a)
		table.insert(out, a * 0.25 + corner * 0.5 + b * 0.25)
		table.insert(out, b)
	end
	table.insert(out, points[#points])
	return out
end

local function resample(points: { Vector3 }, maxSegments: number): { Vector3 }
	local total = 0.0
	for i = 2, #points do
		total += (points[i] - points[i - 1]).Magnitude
	end
	local step = math.max(SAMPLE_STUDS, total / math.max(1, maxSegments - #points))
	local out: { Vector3 } = { points[1] }
	for i = 2, #points do
		local from, to = points[i - 1], points[i]
		local pieces = math.max(1, math.floor((to - from).Magnitude / step + 0.5))
		for k = 1, pieces do
			if #out > maxSegments then
				break
			end
			table.insert(out, from:Lerp(to, k / pieces))
		end
	end
	return out
end

local TrackRoutes = {}

function TrackRoutes.new(folder: Instance): TrackRoutes
	local terrain = Workspace.Terrain
	local lines: { Line } = {}
	local anyVisible = false
	local rayParams = RaycastParams.new()
	local paramsAt = -math.huge

	local function createStrip(name: string, segments: number, width: number): Strip
		local atts: { Attachment } = table.create(segments + 1)
		local beams: { Beam } = table.create(segments)
		for i = 1, segments + 1 do
			local att = Instance.new("Attachment")
			att.Name = name .. "Att"
			att.Parent = terrain
			atts[i] = att
		end
		for i = 1, segments do
			local beam = Instance.new("Beam")
			beam.Name = name .. "Beam"
			beam.Attachment0, beam.Attachment1 = atts[i], atts[i + 1]
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Brightness = 2.4
			beam.Width0, beam.Width1 = width, width
			beam.Segments = 1
			beam.FaceCamera = true
			beam.Enabled = false
			beam.Parent = terrain
			beams[i] = beam
		end
		return { Atts = atts, Beams = beams, Used = 0 }
	end

	local function createDisc(name: string, radius: number, inner: number): CylinderHandleAdornment
		local disc = Instance.new("CylinderHandleAdornment")
		disc.Name = name
		disc.Adornee = terrain
		disc.Radius = radius
		disc.InnerRadius = inner
		disc.Height = 0.12
		disc.AlwaysOnTop = true
		disc.ZIndex = 5
		disc.Visible = false
		disc.CFrame = PARK_CF
		disc.Parent = folder
		return disc
	end

	local function createLine(): Line
		local arrows: { ConeHandleAdornment } = {}
		for i = 1, ARROWS do
			local arrow = Instance.new("ConeHandleAdornment")
			arrow.Name = "TrackScanArrow"
			arrow.Adornee = terrain
			arrow.Radius = 0.55
			arrow.Height = 1.7
			arrow.AlwaysOnTop = true
			arrow.ZIndex = 6
			arrow.Visible = false
			arrow.CFrame = PARK_CF
			arrow.Parent = folder
			arrows[i] = arrow
		end
		local prints: { CylinderHandleAdornment } = {}
		for i = 1, PRINTS do
			local dot = createDisc("TrackScanPrint", 0.5, 0.0)
			dot.Color3 = COLOR_PRINTS
			prints[i] = dot
		end
		return {
			Model = nil,
			RouteText = "",
			TrailText = "",
			Points = {},
			Lengths = {},
			Main = createStrip("TrackRoute", MAIN_SEGMENTS, 0.34),
			Next = createStrip("TrackNext", NEXT_SEGMENTS, 0.22),
			Arrows = arrows,
			Ring = createDisc("TrackScanGoal", 2.0, 1.55),
			Prints = prints,
			FirstShown = 1,
		}
	end

	local function toGround(point: Vector3): Vector3
		local hit = Workspace:Raycast(point + Vector3.new(0, 2.4, 0), Vector3.new(0, -6.0, 0), rayParams)
		return (if hit then hit.Position else point) + Vector3.new(0, LIFT, 0)
	end

	local function setStrip(strip: Strip, points: { Vector3 }, color: Color3, alpha: number)
		local segments = math.max(0, #points - 1)
		for i = 1, #points do
			strip.Atts[i].WorldPosition = points[i]
		end
		local colorSeq, alphaSeq = ColorSequence.new(color), NumberSequence.new(alpha)
		for i, beam in strip.Beams do
			if i <= segments then
				beam.Color = colorSeq
				beam.Transparency = alphaSeq
				beam.Enabled = true
			elseif beam.Enabled then
				beam.Enabled = false
			end
		end
		strip.Used = segments
	end

	local function hideRoute(line: Line)
		setStrip(line.Main, {}, COLOR_PATROL, 1.0)
		setStrip(line.Next, {}, COLOR_PATROL, 1.0)
		for _, arrow in line.Arrows do
			arrow.Visible = false
		end
		line.Ring.Visible = false
		line.Points = {}
	end

	local function hideLine(line: Line)
		if line.Model == nil then
			return
		end
		line.Model = nil
		line.RouteText, line.TrailText = "", ""
		hideRoute(line)
		for _, dot in line.Prints do
			dot.Visible = false
		end
	end

	local function buildGrounded(points: { Vector3 }, maxSegments: number): { Vector3 }
		local hasRoom = #points * 3 <= maxSegments
		local out = resample(if hasRoom then roundCorners(points) else points, maxSegments)
		for i, point in out do
			out[i] = toGround(point)
		end
		return out
	end

	local function rebuildRoute(line: Line, feet: Vector3)
		local fields = string.split(line.RouteText, "|")
		local current, after = parsePoints(fields[2]), parsePoints(fields[3])
		-- A monster that rests has no current way, so the next one starts right where it stands
		if #current < 2 and #after > 0 then
			current, after = { feet }, after
			table.move(after, 1, #after, 2, current)
			after = {}
		end
		if #current < 2 then
			hideRoute(line)
			return
		end
		local isChase = fields[1] == "C"
		local color = if isChase then COLOR_CHASE else COLOR_PATROL
		local points = buildGrounded(current, MAIN_SEGMENTS)
		local lengths: { number } = { 0.0 }
		for i = 2, #points do
			lengths[i] = lengths[i - 1] + (points[i] - points[i - 1]).Magnitude
		end
		line.Points, line.Lengths = points, lengths
		line.FirstShown = 1
		setStrip(line.Main, points, color, 0.22)

		if #after > 0 then
			local nextPoints = { current[#current] }
			table.move(after, 1, #after, 2, nextPoints)
			setStrip(line.Next, buildGrounded(nextPoints, NEXT_SEGMENTS), color, 0.62)
		else
			setStrip(line.Next, {}, color, 1.0)
		end

		for _, arrow in line.Arrows do
			arrow.Color3 = color
		end
		-- The end of a chase is the prey itself, a ring there would only move around with the player
		line.Ring.Visible = not isChase
		line.Ring.Color3 = color
		line.Ring.CFrame = CFrame.new(points[#points]) * CFrame.Angles(math.pi * 0.5, 0, 0)
	end

	local function rebuildTrail(line: Line)
		local points = parsePoints(line.TrailText)
		for i, dot in line.Prints do
			local point = points[#points - i + 1]
			dot.Visible = point ~= nil
			if point then
				dot.CFrame = CFrame.new(toGround(point)) * CFrame.Angles(math.pi * 0.5, 0, 0)
				dot.Transparency = 0.15 + 0.1 * i
				dot.Radius = 0.58 - 0.045 * i
			end
		end
	end

	-- Where the monster is on its route: segment, length from the start, and how far off it stands
	local function locate(line: Line, feet: Vector3): (number, number, number)
		local bestSegment, bestLength, bestOff = 1, 0.0, math.huge
		for i = 1, #line.Points - 1 do
			local a, b = line.Points[i], line.Points[i + 1]
			local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local rel = Vector3.new(feet.X - a.X, 0, feet.Z - a.Z)
			local t = math.clamp(rel:Dot(ab) / math.max(ab:Dot(ab), 1e-4), 0.0, 1.0)
			local off = (rel - ab * t).Magnitude
			if off < bestOff - 1e-3 then
				bestSegment, bestOff = i, off
				bestLength = line.Lengths[i] + (line.Lengths[i + 1] - line.Lengths[i]) * t
			end
		end
		return bestSegment, bestLength, bestOff
	end

	local function pointAt(line: Line, length: number, fromSegment: number): (Vector3?, Vector3)
		for i = fromSegment, #line.Points - 1 do
			if length <= line.Lengths[i + 1] then
				local a, b = line.Points[i], line.Points[i + 1]
				local span = math.max(line.Lengths[i + 1] - line.Lengths[i], 1e-4)
				local dir = b - a
				return a:Lerp(b, math.clamp((length - line.Lengths[i]) / span, 0.0, 1.0)),
					if dir.Magnitude > 1e-3 then dir.Unit else Vector3.zAxis
			end
		end
		return nil, Vector3.zAxis
	end

	local function stepLine(line: Line, model: Model, anchor: BasePart, now: number)
		local routeRaw, trailRaw = model:GetAttribute("TrackRoute"), model:GetAttribute("TrackTrail")
		local routeText = if typeof(routeRaw) == "string" then routeRaw else ""
		local trailText = if typeof(trailRaw) == "string" then trailRaw else ""
		local isNew = line.Model ~= model
		if isNew then
			hideLine(line)
			line.Model = model
		end
		if isNew or routeText ~= line.RouteText then
			line.RouteText = routeText
			rebuildRoute(line, anchor.Position - Vector3.new(0, anchor.Size.Y * 0.5, 0))
		end
		if isNew or trailText ~= line.TrailText then
			line.TrailText = trailText
			rebuildTrail(line)
		end
		if #line.Points < 2 then
			return
		end

		local segment, length, off = locate(line, anchor.Position)
		local shown = off <= MAX_OFF_ROUTE
		-- Everything behind the monster is walked already
		local first = if shown then segment else math.huge
		if first ~= line.FirstShown then
			line.FirstShown = first
			for i = 1, line.Main.Used do
				line.Main.Beams[i].Enabled = i >= first
			end
		end
		if not shown then
			for _, arrow in line.Arrows do
				arrow.Visible = false
			end
			return
		end
		local start = pointAt(line, length, segment)
		if start then
			line.Main.Atts[segment].WorldPosition = start
		end

		-- The arrows glide along the route, so the direction is clear even from one of them
		local total = line.Lengths[#line.Lengths]
		local offset = (now * ARROW_SPEED) % ARROW_GAP
		for i, arrow in line.Arrows do
			local ahead = offset + (i - 1) * ARROW_GAP
			local at, dir = pointAt(line, length + ahead, segment)
			if at and ahead > 1.5 and length + ahead < total - 0.5 then
				arrow.Transparency = math.clamp(0.08 + ahead / (ARROWS * ARROW_GAP) * 0.6, 0.0, 0.8)
				arrow.CFrame = CFrame.lookAlong(at + Vector3.new(0, 0.3, 0), dir)
				arrow.Visible = true
			else
				arrow.Visible = false
			end
		end
		line.Ring.Transparency = 0.25 + 0.25 * math.sin(now * 4.0)
	end

	local self = {} :: TrackRoutes

	function self:Step(now: number, models: { Model })
		if now - paramsAt > PARAMS_REFRESH_SEC then
			paramsAt = now
			FocusHelpers.setGroundFilter(rayParams, folder)
		end
		local limit = LINES_BY_TIER[PerformanceTierClient.GetSpec().StageEffects] or 3
		local wanted: { [Model]: BasePart } = {}
		local count = 0
		for _, model in models do
			if count >= limit then
				break
			end
			local anchor = FocusHelpers.getMonsterAnchorPart(model)
			if anchor and model:IsDescendantOf(Workspace) then
				wanted[model] = anchor
				count += 1
			end
		end

		-- A monster keeps its own line, or every change in distance would rebuild all of them
		for _, line in lines do
			local model = line.Model
			if model then
				local anchor = wanted[model]
				if anchor then
					wanted[model] = nil
					stepLine(line, model, anchor, now)
				else
					hideLine(line)
				end
			end
		end
		for model, anchor in wanted do
			local free: Line? = nil
			for _, line in lines do
				if not line.Model then
					free = line
					break
				end
			end
			-- Only players with the perk ever get here, so nobody else pays for the parts of a line
			if not free then
				free = createLine()
				table.insert(lines, free)
			end
			stepLine(free, model, anchor, now)
		end
		anyVisible = count > 0
	end

	function self:Hide()
		if anyVisible then
			anyVisible = false
			for _, line in lines do
				hideLine(line)
			end
		end
	end

	function self:Destroy()
		for _, line in lines do
			for _, strip in { line.Main, line.Next } do
				for _, beam in strip.Beams do
					beam:Destroy()
				end
				for _, att in strip.Atts do
					att:Destroy()
				end
			end
			for _, arrow in line.Arrows do
				arrow:Destroy()
			end
			for _, dot in line.Prints do
				dot:Destroy()
			end
			line.Ring:Destroy()
		end
		table.clear(lines)
	end

	return self
end

return TrackRoutes
