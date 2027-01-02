--!strict

local GuiService = game:GetService("GuiService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

export type PathTracker = {
	SetStaticTarget: (
		self: PathTracker,
		stepKey: string,
		targetName: string?,
		fallbackPos: Vector3?,
		label: string?
	) -> (),
	SetModelTarget: (self: PathTracker, stepKey: string, model: Model?, label: string?) -> (),
	Update: (self: PathTracker, char: Model?, nowClock: number) -> number?,
	Clear: (self: PathTracker) -> (),
	Destroy: (self: PathTracker) -> (),
}

local PathTracker = {}

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts
local ACCENT = C.SignalOrange
local ACCENT_GLOW = C.OrangeGlow
local SURFACE = C.Obsidian
local RETRY_RESOLVE_SEC = 2.0
local PATH_RECOMPUTE_SEC = 0.85
local STUDS_PER_METRE = 3.57

local function getModelWorldPos(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local pp = inst.PrimaryPart
			or inst:FindFirstChild("HumanoidRootPart")
			or inst:FindFirstChild("LowerTorso")
			or inst:FindFirstChildWhichIsA("BasePart")
		if pp and pp:IsA("BasePart") then
			return pp.Position
		end
	end
	return nil
end

local SEARCH_PLAYER_RANGE_STUDS = 250.0
local SEARCH_FALLBACK_RADIUS_STUDS = 40.0

local function matchesPrefix(name: string, lowerPrefix: string, prefixLen: number): boolean
	local lowerName = string.lower(name)
	return lowerName == lowerPrefix or string.sub(lowerName, 1, prefixLen) == lowerPrefix
end

-- Uses spatial radius bounds instead of scanning all Workspace descendants.
local function findNearestNamedTarget(targetName: string, searchCenter: Vector3, radiusStuds: number, refPos: Vector3): (Instance?, Vector3?)
	if targetName == "" then
		return nil, nil
	end
	local lowerPrefix = string.lower(targetName)
	local prefixLen = #lowerPrefix
	local bestInst: Instance? = nil
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	local visited: { [Instance]: boolean } = {}

	local function consider(inst: Instance)
		if visited[inst] then
			return
		end
		visited[inst] = true
		if matchesPrefix(inst.Name, lowerPrefix, prefixLen) then
			local pos = getModelWorldPos(inst)
			if pos then
				local d = (pos - refPos).Magnitude
				if d < bestDist then
					bestDist = d
					bestInst = inst
					bestPos = pos
				end
			end
		end
	end

	for _, part in Workspace:GetPartBoundsInRadius(searchCenter, radiusStuds) do
		consider(part)
		local cur: Instance? = part.Parent
		while cur and cur ~= Workspace do
			if cur:IsA("Model") then
				consider(cur)
			end
			cur = cur.Parent
		end
	end

	return bestInst, bestPos
end

function PathTracker.new(_hostGui: ScreenGui): PathTracker
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local trackerFolder: Folder? = nil
	local pathNodeParts: { Part } = {}
	local pathBeams: { Beam } = {}
	local pathChevrons: { Part } = {}
	local beaconRing: Part? = nil
	local beaconPillar: Part? = nil
	local beaconGui: BillboardGui? = nil
	local beaconTitleLbl: TextLabel? = nil
	local beaconDistLbl: TextLabel? = nil

	local activeKey = ""
	local targetName: string? = nil
	local fallbackPos: Vector3? = nil
	local targetLabel = ""
	local trackedModel: Model? = nil
	local resolvedInst: Instance? = nil
	local resolvedPos: Vector3? = nil
	local nextResolveAt = 0.0

	local latestPoints: { Vector3 } = {}
	local lastPlayerPathPos: Vector3? = nil
	local lastTargetPathPos: Vector3? = nil
	local lastPathAt = 0.0
	local pathInFlight = false
	local pendingRecompute = false
	local latestStartPos: Vector3? = nil
	local latestTargetGroundPos: Vector3? = nil
	local latestChar: Model? = nil
	local destroyed = false

	local function ensureFolder(): Folder
		if trackerFolder and trackerFolder.Parent then
			return trackerFolder
		end
		local existing = Workspace:FindFirstChild("__LocalOnboardingPath")
		if existing and existing:IsA("Folder") then
			trackerFolder = existing
			return existing
		end
		local f = Instance.new("Folder")
		f.Name = "__LocalOnboardingPath"
		f.Parent = Workspace
		trackerFolder = f
		return f
	end

	local function clearTrail()
		for _, b in pathBeams do
			if b.Parent then
				b:Destroy()
			end
		end
		table.clear(pathBeams)
		for _, p in pathNodeParts do
			if p.Parent then
				p:Destroy()
			end
		end
		table.clear(pathNodeParts)
		for _, c in pathChevrons do
			if c.Parent then
				c:Destroy()
			end
		end
		table.clear(pathChevrons)
	end

	local function clearVisuals()
		clearTrail()
		if beaconRing then
			beaconRing:Destroy()
			beaconRing = nil
		end
		if beaconPillar then
			beaconPillar:Destroy()
			beaconPillar = nil
		end
		if beaconGui then
			beaconGui:Destroy()
			beaconGui = nil
			beaconTitleLbl = nil
			beaconDistLbl = nil
		end
		table.clear(latestPoints)
		lastPlayerPathPos = nil
		lastTargetPathPos = nil
		lastPathAt = 0.0
		latestStartPos = nil
		latestTargetGroundPos = nil
		latestChar = nil
	end

	local function sampleGround(worldPos: Vector3, char: Model?): Vector3
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local excl: { Instance } = {}
		if char then
			table.insert(excl, char)
		end
		if trackerFolder then
			table.insert(excl, trackerFolder)
		end
		if trackedModel and trackedModel.Parent then
			table.insert(excl, trackedModel)
		end
		-- Exclude the resolved target model so the beacon lands on the floor, never on roofs or heads.
		if resolvedInst and resolvedInst.Parent then
			local rootModel = if resolvedInst:IsA("Model") then resolvedInst else resolvedInst:FindFirstAncestorOfClass("Model")
			table.insert(excl, rootModel or resolvedInst)
		end
		params.FilterDescendantsInstances = excl
		params.IgnoreWater = true

		local hit = Workspace:Raycast(Vector3.new(worldPos.X, worldPos.Y + 4.0, worldPos.Z), Vector3.new(0, -48.0, 0), params)
		if hit then
			return hit.Position
		end
		local retryHit = Workspace:Raycast(Vector3.new(worldPos.X, worldPos.Y + 12.0, worldPos.Z), Vector3.new(0, -64.0, 0), params)
		if retryHit then
			return retryHit.Position
		end
		return worldPos
	end

	local function ensureBeacon(groundPos: Vector3, labelText: string, distMetres: number, nowClock: number)
		local folder = ensureFolder()
		local reduced = GuiService.ReducedMotionEnabled

		if not beaconRing or not beaconRing.Parent then
			local ring = Instance.new("Part")
			ring.Name = "OnboardingBeaconRing"
			ring.Shape = Enum.PartType.Cylinder
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CanTouch = false
			ring.CastShadow = false
			ring.Material = Enum.Material.Neon
			ring.Color = ACCENT
			ring.Transparency = 0.22
			ring.Size = Vector3.new(0.22, 8.2, 8.2)
			ring.Parent = folder
			beaconRing = ring
		end

		if not beaconPillar or not beaconPillar.Parent then
			local pillar = Instance.new("Part")
			pillar.Name = "OnboardingBeaconPillar"
			pillar.Shape = Enum.PartType.Cylinder
			pillar.Anchored = true
			pillar.CanCollide = false
			pillar.CanQuery = false
			pillar.CanTouch = false
			pillar.CastShadow = false
			pillar.Material = Enum.Material.Neon
			pillar.Color = ACCENT_GLOW
			pillar.Transparency = 0.72
			pillar.Size = Vector3.new(16.0, 1.2, 1.2)
			pillar.Parent = folder
			beaconPillar = pillar
		end

		if beaconRing then
			local radius = if reduced then 8.2 else (8.2 + math.sin(nowClock * 3.0) * 0.7)
			beaconRing.Size = Vector3.new(0.22, radius, radius)
			beaconRing.CFrame = CFrame.new(groundPos + Vector3.new(0, 0.22, 0)) * CFrame.Angles(0, 0, math.rad(90))
		end
		if beaconPillar then
			beaconPillar.CFrame = CFrame.new(groundPos + Vector3.new(0, 8.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		end

		if not beaconGui or not beaconGui.Parent then
			local bb = Instance.new("BillboardGui")
			bb.Name = "OnboardingDestinationMarker"
			bb.ResetOnSpawn = false
			bb.Size = UDim2.fromOffset(224, 58)
			bb.StudsOffsetWorldSpace = Vector3.new(0, 6.8, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 600
			bb.Adornee = beaconRing
			bb.Parent = playerGui
			beaconGui = bb

			local pill = Instance.new("Frame")
			pill.Size = UDim2.fromScale(1, 1)
			pill.BackgroundColor3 = SURFACE
			pill.BackgroundTransparency = 0.08
			pill.BorderSizePixel = 0
			pill.Parent = bb
			ShdUiTheme.AddCorner(pill, 6)
			ShdUiTheme.AddStroke(pill, ACCENT, 1.8, 0.08)

			local tLbl = Instance.new("TextLabel")
			tLbl.Position = UDim2.fromOffset(10, 6)
			tLbl.Size = UDim2.new(1, -20, 0, 22)
			tLbl.BackgroundTransparency = 1
			tLbl.FontFace = F.Heavy
			tLbl.TextSize = 15
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextColor3 = C.TextPrimary
			tLbl.Text = labelText
			tLbl.Parent = pill
			beaconTitleLbl = tLbl

			local dLbl = Instance.new("TextLabel")
			dLbl.Position = UDim2.fromOffset(10, 30)
			dLbl.Size = UDim2.new(1, -20, 0, 20)
			dLbl.BackgroundTransparency = 1
			dLbl.FontFace = F.Mono
			dLbl.TextSize = 14
			dLbl.TextXAlignment = Enum.TextXAlignment.Left
			dLbl.TextColor3 = ACCENT
			dLbl.Text = string.format("%d m", distMetres)
			dLbl.Parent = pill
			beaconDistLbl = dLbl
		else
			beaconGui.Adornee = beaconRing
			if beaconTitleLbl then
				beaconTitleLbl.Text = labelText
			end
			if beaconDistLbl then
				beaconDistLbl.Text = string.format("%d m", distMetres)
			end
		end
	end

	local function rebuildTrail(points: { Vector3 })
		clearTrail()
		if #points < 2 then
			return
		end
		local folder = ensureFolder()
		local reduced = GuiService.ReducedMotionEnabled
		local prevAtt: Attachment? = nil
		local accumChevronDist = 0.0

		for i, pt in points do
			local node = Instance.new("Part")
			node.Name = "PathNode_" .. tostring(i)
			node.Anchored = true
			node.CanCollide = false
			node.CanQuery = false
			node.CanTouch = false
			node.CastShadow = false
			node.Transparency = 1.0
			node.Size = Vector3.new(0.4, 0.4, 0.4)
			node.Position = pt
			node.Parent = folder
			table.insert(pathNodeParts, node)

			local att = Instance.new("Attachment")
			att.Parent = node

			if prevAtt then
				local b = Instance.new("Beam")
				b.Name = "TrailBeam_" .. tostring(i)
				b.Attachment0 = prevAtt
				b.Attachment1 = att
				b.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, ACCENT_GLOW),
					ColorSequenceKeypoint.new(0.5, ACCENT),
					ColorSequenceKeypoint.new(1, ACCENT_GLOW),
				})
				b.Width0 = 0.68
				b.Width1 = 0.68
				b.FaceCamera = true
				b.LightEmission = 1.0
				b.LightInfluence = 0.0
				b.TextureMode = Enum.TextureMode.Wrap
				b.TextureLength = 5.0
				b.TextureSpeed = if reduced then 0.0 else 2.2
				b.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.14),
					NumberSequenceKeypoint.new(0.5, 0.05),
					NumberSequenceKeypoint.new(1, 0.14),
				})
				b.Parent = node
				table.insert(pathBeams, b)

				local prevPt = points[i - 1]
				local segVec = pt - prevPt
				local segLen = segVec.Magnitude
				accumChevronDist += segLen
				if accumChevronDist >= 10.0 and i < #points and segLen > 0.25 then
					accumChevronDist = 0.0
					local midPt = prevPt:Lerp(pt, 0.5) + Vector3.new(0, 0.45, 0)
					local chev = Instance.new("Part")
					chev.Name = "TrailChevron_" .. tostring(i)
					chev.Anchored = true
					chev.CanCollide = false
					chev.CanQuery = false
					chev.CanTouch = false
					chev.CastShadow = false
					chev.Material = Enum.Material.Neon
					chev.Color = ACCENT
					chev.Transparency = 0.18
					chev.Size = Vector3.new(1.15, 0.16, 1.9)
					chev.CFrame = CFrame.lookAt(midPt, midPt + segVec.Unit)
					chev.Parent = folder
					table.insert(pathChevrons, chev)
				end
			end

			prevAtt = att
		end
	end

	local function buildDirectPoints(startPos: Vector3, endPos: Vector3, char: Model?): { Vector3 }
		local pts: { Vector3 } = {}
		local totalDist = (endPos - startPos).Magnitude
		local steps = math.clamp(math.ceil(totalDist / 9.0), 2, 28)
		for i = 0, steps do
			local raw = startPos:Lerp(endPos, i / steps)
			table.insert(pts, sampleGround(raw, char) + Vector3.new(0, 0.6, 0))
		end
		return pts
	end

	local function refreshPathAsync(startPos: Vector3, targetGroundPos: Vector3, char: Model?, expectedKey: string)
		latestStartPos = startPos
		latestTargetGroundPos = targetGroundPos
		latestChar = char
		if pathInFlight then
			pendingRecompute = true
			return
		end
		pendingRecompute = false
		local dist = (targetGroundPos - startPos).Magnitude
		if dist <= 24.0 then
			latestPoints = buildDirectPoints(startPos, targetGroundPos, char)
			rebuildTrail(latestPoints)
			return
		end

		if #latestPoints < 2 then
			latestPoints = buildDirectPoints(startPos, targetGroundPos, char)
			rebuildTrail(latestPoints)
		end

		pathInFlight = true
		task.spawn(function()
			local computed: { Vector3 }? = nil
			local ok = pcall(function()
				local path = PathfindingService:CreatePath({
					AgentRadius = 2.6,
					AgentHeight = 5.0,
					AgentCanJump = true,
					WaypointSpacing = 10.0,
				})
				path:ComputeAsync(startPos, targetGroundPos)
				if path.Status == Enum.PathStatus.Success then
					local wps = path:GetWaypoints()
					if #wps >= 2 then
						local out: { Vector3 } = {}
						for _, wp in wps do
							table.insert(out, sampleGround(wp.Position, char) + Vector3.new(0, 0.6, 0))
						end
						computed = out
					end
				end
			end)
			pathInFlight = false
			if destroyed then
				return
			end
			if activeKey ~= expectedKey or pendingRecompute then
				pendingRecompute = false
				lastPathAt = 0.0
				lastPlayerPathPos = nil
				lastTargetPathPos = nil
				if activeKey ~= "" and latestStartPos and latestTargetGroundPos then
					refreshPathAsync(latestStartPos, latestTargetGroundPos, latestChar, activeKey)
				end
				return
			end
			if ok and computed and #computed >= 2 then
				latestPoints = computed
			else
				latestPoints = buildDirectPoints(startPos, targetGroundPos, char)
			end
			rebuildTrail(latestPoints)
		end)
	end

	local self = {} :: PathTracker

	function self:SetStaticTarget(stepKey: string, nextTargetName: string?, nextFallbackPos: Vector3?, nextLabel: string?)
		local hasAny = (nextTargetName ~= nil and nextTargetName ~= "") or nextFallbackPos ~= nil
		if not hasAny then
			self:Clear()
			return
		end
		if activeKey == stepKey and trackedModel == nil and targetName == nextTargetName and fallbackPos == nextFallbackPos then
			return
		end
		clearVisuals()
		activeKey = stepKey
		targetName = nextTargetName
		fallbackPos = nextFallbackPos
		targetLabel = if nextLabel and nextLabel ~= "" then nextLabel else "Destination"
		trackedModel = nil
		resolvedInst = nil
		resolvedPos = nil
		nextResolveAt = 0.0
		if pathInFlight then
			pendingRecompute = true
		end
	end

	function self:SetModelTarget(stepKey: string, model: Model?, nextLabel: string?)
		if not model or not model.Parent then
			self:Clear()
			return
		end
		if activeKey == stepKey and trackedModel == model then
			return
		end
		clearVisuals()
		activeKey = stepKey
		targetName = nil
		fallbackPos = nil
		targetLabel = if nextLabel and nextLabel ~= "" then nextLabel else "Practice monster"
		trackedModel = model
		resolvedInst = model
		resolvedPos = nil
		nextResolveAt = 0.0
		if pathInFlight then
			pendingRecompute = true
		end
	end

	function self:Update(char: Model?, nowClock: number): number?
		if destroyed or activeKey == "" then
			return nil
		end
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return nil
		end

		local targetPos: Vector3? = nil
		if trackedModel then
			if trackedModel.Parent then
				targetPos = getModelWorldPos(trackedModel)
			else
				clearVisuals()
				return nil
			end
		else
			if resolvedInst and resolvedInst.Parent then
				targetPos = getModelWorldPos(resolvedInst)
			else
				resolvedInst = nil
				if targetName and targetName ~= "" and nowClock >= nextResolveAt then
					nextResolveAt = nowClock + RETRY_RESOLVE_SEC
					if fallbackPos then
						if (hrp.Position - fallbackPos).Magnitude <= SEARCH_PLAYER_RANGE_STUDS then
							local inst, pos = findNearestNamedTarget(targetName, fallbackPos, SEARCH_FALLBACK_RADIUS_STUDS, hrp.Position)
							resolvedInst = inst
							resolvedPos = pos
						end
					else
						local inst, pos = findNearestNamedTarget(targetName, hrp.Position, SEARCH_PLAYER_RANGE_STUDS, hrp.Position)
						resolvedInst = inst
						resolvedPos = pos
					end
				end
				targetPos = resolvedPos or fallbackPos
			end
		end

		if not targetPos then
			return nil
		end

		local groundTarget = sampleGround(targetPos, char)
		local distStuds = (groundTarget - hrp.Position).Magnitude
		local distMetres = math.max(0, math.floor(distStuds / STUDS_PER_METRE + 0.5))

		ensureBeacon(groundTarget, targetLabel, distMetres, nowClock)

		if distStuds <= 8.0 then
			clearTrail()
		else
			local playerMoved = lastPlayerPathPos == nil or (hrp.Position - lastPlayerPathPos).Magnitude >= 5.5
			local targetMoved = lastTargetPathPos == nil or (groundTarget - lastTargetPathPos).Magnitude >= 4.0
			if (playerMoved or targetMoved) and (nowClock - lastPathAt) >= PATH_RECOMPUTE_SEC then
				lastPathAt = nowClock
				lastPlayerPathPos = hrp.Position
				lastTargetPathPos = groundTarget
				refreshPathAsync(hrp.Position, groundTarget, char, activeKey)
			end
		end

		return distMetres
	end

	function self:Clear()
		activeKey = ""
		targetName = nil
		fallbackPos = nil
		trackedModel = nil
		resolvedInst = nil
		resolvedPos = nil
		clearVisuals()
	end

	function self:Destroy()
		destroyed = true
		self:Clear()
		if trackerFolder and trackerFolder.Parent then
			trackerFolder:Destroy()
			trackerFolder = nil
		end
	end

	return self
end

return PathTracker
