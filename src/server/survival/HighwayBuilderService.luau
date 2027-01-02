--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local HighwaySplineData = require(SurvivalShared:WaitForChild("HighwaySplineData"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))

local HighwayBuilderService = {}

local started = false
local nightLights: { Light } = {}
local vmsLabels: { TextLabel } = {}

local TOLLWAY_KEYS = {
	"TollwayDeck_Straight32",
	"TollwayElevated_PierT",
	"TollwayRetainingWall_32",
	"TollwaySoundBarrier_16",
	"TollwayTwinLamp_PJU",
	"TollwayGuardrail_WBeam16",
	"TollwayTollGate_GTO",
	"TollwayPedestrianJPO_Bridge",
	"TollwayVMS_Gantry",
	"TollwayKM_Post",
	"UnderpassPortal_TwinChevron",
	"TrenchWall_CurvedPrecast32",
	"TunnelBox_Interior32",
	"CiliwungBridge_Parapet32",
	"Overpass_CrossGirder_TPier",
	"TapalKuda_CurvedRamp_Seg",
	"TollwayMedian_DualJersey32",
}

local function syncNightState()
	local isNight = Lighting:GetAttribute(DayNightConfig.Attributes.IsNight) == true
		or Lighting:GetAttribute(DayNightConfig.Attributes.DayPhase) == "Night"
	for _, light in nightLights do
		if light.Parent then
			light.Enabled = isNight
		end
	end
	for _, lbl in vmsLabels do
		if lbl.Parent then
			lbl.TextColor3 = if isNight then Color3.fromRGB(255, 92, 32) else Color3.fromRGB(220, 150, 64)
		end
	end
end

local ASSET_SCALES: { [string]: Vector3 } = {
	TollwayDeck_Straight32 = Vector3.new(1.85, 1.0, 1.0),
	TollwayElevated_PierT = Vector3.new(1.85, 1.0, 1.0),
	TollwayTwinLamp_PJU = Vector3.new(1.55, 1.55, 1.55),
	TollwayVMS_Gantry = Vector3.new(1.85, 1.45, 1.45),
	TollwayTollGate_GTO = Vector3.new(1.45, 1.35, 1.35),
	TollwayGuardrail_WBeam16 = Vector3.new(1.20, 1.20, 1.20),
	TollwaySoundBarrier_16 = Vector3.new(1.20, 1.20, 1.20),
	TollwayPedestrianJPO_Bridge = Vector3.new(6.25, 1.65, 1.45),
	TollwayKM_Post = Vector3.new(1.35, 1.35, 1.35),
}

local function scaleModelParts(parts: { BasePart }, pivotOrigin: Vector3, s: Vector3)
	if (s - Vector3.one).Magnitude < 0.001 then
		return
	end
	for _, p in parts do
		p.Size = Vector3.new(p.Size.X * s.X, p.Size.Y * s.Y, p.Size.Z * s.Z)
		local rel = p.Position - pivotOrigin
		local rotOnly = p.CFrame - p.CFrame.Position
		p.CFrame = CFrame.new(pivotOrigin + Vector3.new(rel.X * s.X, rel.Y * s.Y, rel.Z * s.Z)) * rotOnly
	end
end

local function cloneAndPlaceAsset(
	key: string,
	worldCF: CFrame,
	parentFolder: Instance,
	allowShadow: boolean,
	anchorMode: "Bottom" | "Top",
	customScale: Vector3?,
	bannerText: string?
): Model?
	local tpl = CloudModelLoader.FindTemplate(key)
	if not tpl then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = key

	local cloned = tpl:Clone()
	if cloned:IsA("Model") then
		for _, child in cloned:GetChildren() do
			child.Parent = model
		end
		cloned:Destroy()
	else
		cloned.Parent = model
	end

	local parts: { BasePart } = {}
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CastShadow = allowShadow
			if string.find(desc.Name, "^LampHead") ~= nil then
				desc.Material = Enum.Material.Neon
				desc.Color = Color3.fromRGB(255, 226, 170)
				local sp = Instance.new("SpotLight")
				sp.Face = Enum.NormalId.Bottom
				sp.Range = 64.0
				sp.Angle = 92.0
				sp.Brightness = 1.85
				sp.Color = Color3.fromRGB(255, 224, 164)
				sp.Shadows = false
				sp.Enabled = false
				sp.Parent = desc
				table.insert(nightLights, sp)
			elseif string.find(desc.Name, "^TunnelLight") ~= nil then
				-- Tunnel interior strips stay illuminated 24/7 inside earth-covered underpasses
				desc.Material = Enum.Material.Neon
				desc.Color = Color3.fromRGB(255, 232, 184)
				local pl = Instance.new("PointLight")
				pl.Range = 46.0
				pl.Brightness = 1.35
				pl.Color = Color3.fromRGB(255, 228, 178)
				pl.Shadows = false
				pl.Enabled = true
				pl.Parent = desc
			elseif desc.Name == "PortalBanner" then
				CloudModelLoader.ApplyPbrToPart(desc, key)
				local labelStr = bannerText or "TANJUNG BARAT UNDERPASS - MAX 4.2M"
				for _, faceId in { Enum.NormalId.Back, Enum.NormalId.Front } do
					local sg = Instance.new("SurfaceGui")
					sg.Face = faceId
					sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
					sg.PixelsPerStud = 18
					sg.Parent = desc

					local txt = Instance.new("TextLabel")
					txt.Size = UDim2.fromScale(1, 1)
					txt.BackgroundColor3 = Color3.fromRGB(242, 245, 249)
					txt.BorderSizePixel = 0
					txt.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
					txt.TextScaled = true
					txt.TextColor3 = Color3.fromRGB(20, 56, 118)
					txt.Text = labelStr
					txt.Parent = sg
				end
			elseif desc.Name == "VmsScreen" then
				desc.Material = Enum.Material.Neon
				local sg = Instance.new("SurfaceGui")
				sg.Face = Enum.NormalId.Front
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 24
				sg.Parent = desc

				local txt = Instance.new("TextLabel")
				txt.Size = UDim2.fromScale(1, 1)
				txt.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
				txt.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
				txt.TextScaled = true
				txt.TextColor3 = Color3.fromRGB(255, 112, 36)
				txt.Text = "JORR TOLLWAY - QUARANTINE ZONE AHEAD"
				txt.Parent = sg
				table.insert(vmsLabels, txt)
			else
				CloudModelLoader.ApplyPbrToPart(desc, key)
			end
			table.insert(parts, desc)
		end
	end

	if #parts == 0 then
		model:Destroy()
		return nil
	end

	local boxCF, boxSize = model:GetBoundingBox()
	local baseScale = ASSET_SCALES[key] or Vector3.one
	local scaleFactor = if customScale then Vector3.new(baseScale.X * customScale.X, baseScale.Y * customScale.Y, baseScale.Z * customScale.Z) else baseScale
	scaleModelParts(parts, boxCF.Position, scaleFactor)
	boxCF, boxSize = model:GetBoundingBox()

	-- Ground props strictly by bottom face (minY) or top surface (maxY) so tall gates/lamps never sink into terrain
	local anchorOffsetY = if anchorMode == "Top" then (boxSize.Y * 0.5) else (-boxSize.Y * 0.5)
	local sourceAnchorCF = CFrame.new(boxCF.Position + Vector3.new(0, anchorOffsetY, 0))
	local targetCF = worldCF * CFrame.Angles(0, math.pi, 0)
	local delta = targetCF * sourceAnchorCF:Inverse()
	for _, p in parts do
		p.CFrame = delta * p.CFrame
	end
	model.Parent = parentFolder
	return model
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3,
	canCollide: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = canCollide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Material = material
	p.Color = color
	p.Parent = parent
	return p
end

local function buildRealisticJpo(worldCF: CFrame, spanWidth: number, parentFolder: Instance): Model
	-- Pedestrian JPO modeled after TB Simatupang / Lenteng Agung 3: concrete girder + parallel folded stairs + billboard
	local model = Instance.new("Model")
	model.Name = "TollwayPedestrianJPO_Bridge"

	local colConcrete = Color3.fromRGB(198, 202, 206)
	local colConcreteDark = Color3.fromRGB(152, 158, 165)
	local colRail = Color3.fromRGB(82, 90, 100)
	local colDeckFloor = Color3.fromRGB(122, 126, 132)
	local deckHeight = 20.5
	local halfSpan = spanWidth * 0.5

	-- Main concrete box girder & walkable deck spanning both carriageways
	makePart(model, "MainGirder", Vector3.new(spanWidth + 10, 3.2, 7.6), worldCF * CFrame.new(0, deckHeight - 1.6, 0), Enum.Material.Concrete, colConcrete, true)
	makePart(model, "WalkDeck", Vector3.new(spanWidth + 10, 0.5, 7.8), worldCF * CFrame.new(0, deckHeight + 0.25, 0), Enum.Material.Concrete, colDeckFloor, true)

	-- Side railings + upper safety mesh posts
	for _, zSide in { -3.65, 3.65 } do
		makePart(model, "RailTop", Vector3.new(spanWidth + 10, 0.25, 0.25), worldCF * CFrame.new(0, deckHeight + 4.4, zSide), Enum.Material.Metal, colRail, true)
		makePart(model, "RailMid", Vector3.new(spanWidth + 10, 0.20, 0.20), worldCF * CFrame.new(0, deckHeight + 2.4, zSide), Enum.Material.Metal, colRail, true)
		makePart(model, "CurbWall", Vector3.new(spanWidth + 10, 0.9, 0.35), worldCF * CFrame.new(0, deckHeight + 0.95, zSide), Enum.Material.Concrete, colConcreteDark, true)
		local postCount = math.floor(spanWidth / 6)
		for i = -postCount, postCount do
			local px = i * (spanWidth / (postCount * 2))
			makePart(model, "RailPost", Vector3.new(0.22, 4.1, 0.22), worldCF * CFrame.new(px, deckHeight + 2.4, zSide), Enum.Material.Metal, colRail, false)
		end
	end

	-- Main outer pillars + pier caps sitting outside highway shoulders
	for _, sideSign in { -1, 1 } do
		local px = sideSign * halfSpan
		makePart(model, "MainPillar", Vector3.new(3.6, deckHeight - 3.2, 4.6), worldCF * CFrame.new(px, (deckHeight - 3.2) * 0.5, 0), Enum.Material.Concrete, colConcrete, true)
		makePart(model, "PierCap", Vector3.new(5.4, 2.0, 6.8), worldCF * CFrame.new(px, deckHeight - 2.8, 0), Enum.Material.Concrete, colConcreteDark, true)

		-- Parallel folded staircase descending along +/-Z beside the outer shoulder (Lenteng Agung 3 style)
		local stairX = px + sideSign * 4.4
		local stairDirZ = sideSign
		makePart(model, "TopLanding", Vector3.new(6.4, 0.8, 7.6), worldCF * CFrame.new(stairX, deckHeight - 0.1, 0), Enum.Material.Concrete, colConcrete, true)

		-- Upper flight: descending from deckHeight to mid-landing (Y = 10.2)
		local midY = 10.2
		local midZ = stairDirZ * 20.0
		local upperLen = math.sqrt(18.0 ^ 2 + (deckHeight - midY) ^ 2)
		local upperPitch = math.atan2(deckHeight - midY, 18.0)
		local upperCF = worldCF
			* CFrame.new(stairX, (deckHeight + midY) * 0.5 - 0.3, stairDirZ * 10.0)
			* CFrame.Angles(stairDirZ * upperPitch, 0, 0)
		makePart(model, "StairUpperFlight", Vector3.new(5.2, 0.8, upperLen), upperCF, Enum.Material.Concrete, colConcrete, true)
		makePart(model, "StairUpperRailL", Vector3.new(0.2, 2.8, upperLen), upperCF * CFrame.new(-2.4, 1.8, 0), Enum.Material.Metal, colRail, false)
		makePart(model, "StairUpperRailR", Vector3.new(0.2, 2.8, upperLen), upperCF * CFrame.new(2.4, 1.8, 0), Enum.Material.Metal, colRail, false)

		-- Mid landing + support column
		makePart(model, "MidLanding", Vector3.new(5.6, 0.9, 6.4), worldCF * CFrame.new(stairX, midY, midZ), Enum.Material.Concrete, colConcreteDark, true)
		makePart(model, "MidPillar", Vector3.new(2.2, midY, 2.2), worldCF * CFrame.new(stairX, midY * 0.5, midZ), Enum.Material.Concrete, colConcrete, true)

		-- Lower flight: descending from mid-landing to sidewalk (Y = 0.2)
		local lowerLen = math.sqrt(18.0 ^ 2 + midY ^ 2)
		local lowerPitch = math.atan2(midY, 18.0)
		local lowerZ = stairDirZ * 31.0
		local lowerCF = worldCF
			* CFrame.new(stairX, midY * 0.5, lowerZ)
			* CFrame.Angles(stairDirZ * lowerPitch, 0, 0)
		makePart(model, "StairLowerFlight", Vector3.new(5.2, 0.8, lowerLen), lowerCF, Enum.Material.Concrete, colConcrete, true)
		makePart(model, "StairLowerRailL", Vector3.new(0.2, 2.8, lowerLen), lowerCF * CFrame.new(-2.4, 1.8, 0), Enum.Material.Metal, colRail, false)
		makePart(model, "StairLowerRailR", Vector3.new(0.2, 2.8, lowerLen), lowerCF * CFrame.new(2.4, 1.8, 0), Enum.Material.Metal, colRail, false)
	end

	-- Wide highway billboard & tollway plaque on front face (matching reference Street View)
	for _, zFace in { -4.1, 4.1 } do
		local faceNormal = if zFace > 0 then Enum.NormalId.Back else Enum.NormalId.Front
		local board = makePart(model, "BillboardPanel", Vector3.new(spanWidth * 0.44, 6.8, 0.4), worldCF * CFrame.new(spanWidth * 0.16, deckHeight + 0.6, zFace), Enum.Material.SmoothPlastic, Color3.fromRGB(238, 241, 246), false)
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceNormal
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 16
		sg.Parent = board

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(238, 242, 248)
		lbl.BorderSizePixel = 0
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(20, 64, 132)
		lbl.Text = "JORR TB SIMATUPANG - SOUTH SECTOR"
		lbl.Parent = sg

		local plaque = makePart(model, "TollPlaque", Vector3.new(18.0, 3.2, 0.35), worldCF * CFrame.new(-spanWidth * 0.24, deckHeight - 0.8, zFace), Enum.Material.SmoothPlastic, Color3.fromRGB(245, 245, 242), false)
		local psg = Instance.new("SurfaceGui")
		psg.Face = faceNormal
		psg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		psg.PixelsPerStud = 20
		psg.Parent = plaque

		local plbl = Instance.new("TextLabel")
		plbl.Size = UDim2.fromScale(1, 1)
		plbl.BackgroundColor3 = Color3.fromRGB(246, 246, 242)
		plbl.BorderSizePixel = 0
		plbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		plbl.TextScaled = true
		plbl.TextColor3 = Color3.fromRGB(28, 32, 38)
		plbl.Text = "LENTENG AGUNG TOLL GATE 3"
		plbl.Parent = psg
	end

	-- Overhead JPO street lamps
	for _, lx in { -halfSpan * 0.55, 0, halfSpan * 0.55 } do
		makePart(model, "JpoLampPole", Vector3.new(0.35, 6.0, 0.35), worldCF * CFrame.new(lx, deckHeight + 7.2, 0), Enum.Material.Metal, colRail, false)
		local head = makePart(model, "LampHead", Vector3.new(1.4, 0.3, 1.0), worldCF * CFrame.new(lx, deckHeight + 10.2, 0), Enum.Material.Neon, Color3.fromRGB(255, 224, 164), false)
		local sp = Instance.new("SpotLight")
		sp.Face = Enum.NormalId.Bottom
		sp.Range = 46.0
		sp.Angle = 100.0
		sp.Brightness = 1.6
		sp.Color = Color3.fromRGB(255, 224, 164)
		sp.Enabled = false
		sp.Parent = head
		table.insert(nightLights, sp)
	end

	model.Parent = parentFolder
	return model
end

local function clearTerrainAboveDeck(segCF: CFrame, segLength: number)
	-- Carve down to -2.4 below deck top and 56 studs wide so road & median stay clear while keeping trench walls crisp
	Workspace.Terrain:FillBlock(
		segCF * CFrame.new(0, 9.6, 0),
		Vector3.new(56.0, 24.0, segLength + 6.0),
		Enum.Material.Air
	)
end

local function carveTunnelBore(segCF: CFrame, segLength: number)
	-- Carve only the bounded 3D interior bore (-2.4..+15.6) so >=10 studs of solid earth & U-turn road remain intact on top
	Workspace.Terrain:FillBlock(
		segCF * CFrame.new(0, 6.6, 0),
		Vector3.new(56.0, 18.0, segLength + 6.0),
		Enum.Material.Air
	)
end

local function findOppositeDeckSegment(
	segIdx: number,
	seg: HighwaySplineData.TollwaySegment,
	segments: { HighwaySplineData.TollwaySegment }
): (number?, HighwaySplineData.TollwaySegment?)
	local dirA = Vector3.new(-math.sin(seg.YawRad), 0, -math.cos(seg.YawRad))
	local bestIdx: number? = nil
	local bestSeg: HighwaySplineData.TollwaySegment? = nil
	local bestDist = 85.0
	for j, other in segments do
		if j ~= segIdx and not other.IsLink and ((other.Layer <= 0 and seg.Layer <= 0) or other.Layer == seg.Layer) then
			local delta = Vector3.new(other.Pos.X - seg.Pos.X, 0, other.Pos.Z - seg.Pos.Z)
			local d = delta.Magnitude
			if d < bestDist then
				local dirB = Vector3.new(-math.sin(other.YawRad), 0, -math.cos(other.YawRad))
				if dirA:Dot(dirB) < -0.5 then
					bestDist = d
					bestIdx = j
					bestSeg = other
				end
			end
		end
	end
	return bestIdx, bestSeg
end

local function isNearAnyGto(pos: Vector3, radius: number): boolean
	for _, gto in HighwaySplineData.GtoLocations do
		if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(gto.Pos.X, 0, gto.Pos.Z)).Magnitude <= radius then
			return true
		end
	end
	return false
end

local function bindPrebuiltTollwayFolder(rootFolder: Folder)
	table.clear(nightLights)
	table.clear(vmsLabels)
	local count = 0
	for _, desc in rootFolder:GetDescendants() do
		count += 1
		if count % 450 == 0 then
			task.wait()
		end
		if desc:IsA("Light") and desc.Name == "NightHighwaySpot" then
			table.insert(nightLights, desc)
		elseif desc:IsA("TextLabel") and desc.Name == "VmsMessage" then
			table.insert(vmsLabels, desc)
		end
	end
end

local function findGroundBelowPier(pos: Vector3, rootFolder: Instance): number
	local rcParams = RaycastParams.new()
	rcParams.FilterType = Enum.RaycastFilterType.Exclude
	rcParams.FilterDescendantsInstances = { rootFolder }

	-- Probe center and small offsets so piers over steep valley rims still find solid terrain below
	local offsets = {
		Vector3.new(0, 0, 0),
		Vector3.new(8, 0, 0),
		Vector3.new(-8, 0, 0),
		Vector3.new(0, 0, 8),
		Vector3.new(0, 0, -8),
	}
	local lowestHitY: number? = nil
	for _, off in offsets do
		local origin = Vector3.new(pos.X + off.X, pos.Y + 6.0, pos.Z + off.Z)
		local hit = Workspace:Raycast(origin, Vector3.new(0, -600.0, 0), rcParams)
		if hit then
			if lowestHitY == nil or hit.Position.Y < lowestHitY then
				lowestHitY = hit.Position.Y
			end
		end
	end
	if lowestHitY ~= nil then
		return lowestHitY
	end
	return pos.Y - 96.0
end

local function groundPierModelToTerrain(pierModel: Model?, yawRad: number, rootFolder: Instance, colWidthX: number, colDepthZ: number)
	if not pierModel then
		return
	end
	local boxCF, boxSize = pierModel:GetBoundingBox()
	local pierBottomY = boxCF.Position.Y - boxSize.Y * 0.5
	local groundY = findGroundBelowPier(Vector3.new(boxCF.Position.X, pierBottomY + 4.0, boxCF.Position.Z), rootFolder)
	local targetFootY = groundY - 10.0
	if pierBottomY <= targetFootY + 2.0 then
		return
	end

	-- Extend a matching concrete pier shaft from inside the pier base down into the ground so no flyover support floats
	local topJoinY = pierBottomY + 2.5
	local extHeight = math.max(4.0, topJoinY - targetFootY)
	local extCF = CFrame.new(boxCF.Position.X, targetFootY + extHeight * 0.5, boxCF.Position.Z) * CFrame.Angles(0, yawRad, 0)
	local shaft = makePart(
		pierModel,
		"PierColumnExtension",
		Vector3.new(colWidthX, extHeight, colDepthZ),
		extCF,
		Enum.Material.Concrete,
		Color3.fromRGB(162, 166, 170),
		true
	)
	shaft.CastShadow = true

	-- Concrete footing plinth seated at terrain level
	local plinthCF = CFrame.new(boxCF.Position.X, groundY - 3.0, boxCF.Position.Z) * CFrame.Angles(0, yawRad, 0)
	local plinth = makePart(
		pierModel,
		"PierFootingPlinth",
		Vector3.new(colWidthX + 3.2, 8.0, colDepthZ + 3.2),
		plinthCF,
		Enum.Material.Concrete,
		Color3.fromRGB(134, 138, 144),
		true
	)
	plinth.CastShadow = true
end

local function buildTollwayIntoAreaFolder(rootFolder: Folder)
	table.clear(nightLights)
	table.clear(vmsLabels)
	CloudModelLoader.PreloadKeys(TOLLWAY_KEYS, "JakartaTollway_AlbedoDecal")

	local legacyRoot = Workspace:FindFirstChild("JakartaTollwayCorridor")
	if legacyRoot and legacyRoot ~= rootFolder then
		legacyRoot:Destroy()
	end

		local segments = HighwaySplineData.Segments
		local LEVEL_DECK_LIFT = 1.6
		local placedPjuPositions: { Vector3 } = {}
		local placedMedianPositions: { Vector3 } = {}

		local function isInsideSite1Trench(p: Vector3): boolean
			return p.X >= 130.0 and p.X <= 860.0 and p.Z >= 2380.0 and p.Z <= 2620.0
		end

		for idx, seg in segments do
			if idx % 20 == 0 then
				task.wait()
			end
			local liftY = if seg.Layer <= 0 then LEVEL_DECK_LIFT else 0.0
			local segCF = CFrame.new(seg.Pos + Vector3.new(0, liftY, 0))
				* CFrame.Angles(0, seg.YawRad, 0)
				* CFrame.Angles(seg.PitchRad, 0, 0)

			if seg.Layer <= -1 then
				carveTunnelBore(segCF, seg.Length)
			else
				clearTerrainAboveDeck(segCF, seg.Length)
			end

			-- Compensate 2D spline length for slope pitch (+0.65 stud overlap) so steep flyovers never split apart
			local slopeLen3D = seg.Length / math.max(0.5, math.cos(seg.PitchRad))
			local deckScale = Vector3.new(1, 1, (slopeLen3D + 0.65) / 32.0)
			local antiZFightY = if idx % 2 == 0 then 0.005 else 0.0
			cloneAndPlaceAsset("TollwayDeck_Straight32", segCF * CFrame.new(0, antiZFightY, 0), rootFolder :: Instance, false, "Top", deckScale)

			if seg.Layer >= 1 or seg.IsBridge then
				if idx % 2 == 0 then
					local pierModel = cloneAndPlaceAsset("TollwayElevated_PierT", segCF * CFrame.new(0, -1.6, 0), rootFolder :: Instance, true, "Top")
					groundPierModelToTerrain(pierModel, seg.YawRad, rootFolder, 9.6, 5.4)
				end
			end

			if not seg.IsLink and seg.Layer >= 0 then
				local nearGtoPlaza = isNearAnyGto(seg.Pos, 110.0)
				local inSite1Trench = isInsideSite1Trench(seg.Pos)
				local _, oppSeg = findOppositeDeckSegment(idx, seg, segments)

				if not nearGtoPlaza then
					if oppSeg then
						local oppLiftY = if oppSeg.Layer <= 0 then LEVEL_DECK_LIFT else 0.0
						local medianPos = Vector3.new(
							(seg.Pos.X + oppSeg.Pos.X) * 0.5,
							math.max(seg.Pos.Y + liftY, oppSeg.Pos.Y + oppLiftY),
							(seg.Pos.Z + oppSeg.Pos.Z) * 0.5
						)

						-- Continuous Dual New Jersey Median Barrier (Module 7) along opposing JORR carriageways
						local medTooClose = false
						for _, prevMed in placedMedianPositions do
							if (Vector3.new(medianPos.X, 0, medianPos.Z) - Vector3.new(prevMed.X, 0, prevMed.Z)).Magnitude < 27.5 then
								medTooClose = true
								break
							end
						end
						if not medTooClose then
							table.insert(placedMedianPositions, medianPos)
							local medCF = CFrame.new(medianPos) * CFrame.Angles(0, seg.YawRad, 0) * CFrame.Angles(seg.PitchRad, 0, 0)
							local medScale = Vector3.new(1, 1, (seg.Length + 0.4) / 32.0)
							cloneAndPlaceAsset("TollwayMedian_DualJersey32", medCF, rootFolder :: Instance, false, "Bottom", medScale)
						end

						if idx % 4 == 0 then
							local tooClose = false
							for _, prevPos in placedPjuPositions do
								if (Vector3.new(medianPos.X, 0, medianPos.Z) - Vector3.new(prevPos.X, 0, prevPos.Z)).Magnitude < 80.0 then
									tooClose = true
									break
								end
							end
							if not tooClose then
								table.insert(placedPjuPositions, medianPos)
								local pjuCF = CFrame.new(medianPos) * CFrame.Angles(0, seg.YawRad, 0)
								cloneAndPlaceAsset("TollwayTwinLamp_PJU", pjuCF, rootFolder :: Instance, false, "Bottom")
							end
						end
					end

					-- Determine which local +/-X side is the OUTER highway shoulder so barriers never spawn inside the center median
					local outerXSign = 1.0
					if oppSeg then
						local pPos = (segCF * CFrame.new(25.0, 0, 0)).Position
						local pNeg = (segCF * CFrame.new(-25.0, 0, 0)).Position
						local dPos = (Vector3.new(pPos.X, 0, pPos.Z) - Vector3.new(oppSeg.Pos.X, 0, oppSeg.Pos.Z)).Magnitude
						local dNeg = (Vector3.new(pNeg.X, 0, pNeg.Z) - Vector3.new(oppSeg.Pos.X, 0, oppSeg.Pos.Z)).Magnitude
						outerXSign = if dPos >= dNeg then 1.0 else -1.0
					end

					if not inSite1Trench then
						if idx % 2 == 1 then
							cloneAndPlaceAsset("TollwayGuardrail_WBeam16", segCF * CFrame.new(outerXSign * 24.6, 0, 0), rootFolder :: Instance, false, "Bottom")
						end
						if seg.Layer <= 0 and idx % 4 == 1 then
							cloneAndPlaceAsset("TollwaySoundBarrier_16", segCF * CFrame.new(outerXSign * 26.0, 0, 0), rootFolder :: Instance, false, "Bottom")
						end
					end
				end
				if idx % 8 == 0 and not inSite1Trench then
					local kmSign = if oppSeg then -1.0 else 1.0
					if oppSeg then
						local pPos = (segCF * CFrame.new(25.0, 0, 0)).Position
						local pNeg = (segCF * CFrame.new(-25.0, 0, 0)).Position
						local dPos = (Vector3.new(pPos.X, 0, pPos.Z) - Vector3.new(oppSeg.Pos.X, 0, oppSeg.Pos.Z)).Magnitude
						local dNeg = (Vector3.new(pNeg.X, 0, pNeg.Z) - Vector3.new(oppSeg.Pos.X, 0, oppSeg.Pos.Z)).Magnitude
						kmSign = if dPos < dNeg then 1.0 else -1.0
					end
					cloneAndPlaceAsset("TollwayKM_Post", segCF * CFrame.new(kmSign * 24.2, 0, 0), rootFolder :: Instance, false, "Bottom")
				end
				if idx % 20 == 0 and not isNearAnyGto(seg.Pos, 140.0) and not inSite1Trench then
					cloneAndPlaceAsset("TollwayVMS_Gantry", segCF, rootFolder :: Instance, true, "Bottom")
				end
			end
		end

		for _, gto in HighwaySplineData.GtoLocations do
			local cf = CFrame.new(gto.Pos + Vector3.new(0, LEVEL_DECK_LIFT, 0)) * CFrame.Angles(0, gto.YawRad, 0)
			cloneAndPlaceAsset("TollwayTollGate_GTO", cf, rootFolder :: Instance, true, "Bottom")
		end

		for _, jpo in HighwaySplineData.JpoLocations do
			local jpoPos = jpo.Pos + Vector3.new(0, LEVEL_DECK_LIFT, 0)
			local spanWidth = 122.0
			-- Center pedestrian JPO across both opposing carriageways so pillars land right at outer highway edges
			local bestSegIdx: number? = nil
			local bestSegDist = 40.0
			for sIdx, seg in segments do
				if not seg.IsLink and seg.Layer >= 0 then
					local d = (Vector3.new(seg.Pos.X, 0, seg.Pos.Z) - Vector3.new(jpo.Pos.X, 0, jpo.Pos.Z)).Magnitude
					if d < bestSegDist then
						bestSegDist = d
						bestSegIdx = sIdx
					end
				end
			end
			if bestSegIdx then
				local baseSeg = segments[bestSegIdx]
				local _, oppSeg = findOppositeDeckSegment(bestSegIdx, baseSeg, segments)
				if oppSeg then
					local baseLift = if baseSeg.Layer <= 0 then LEVEL_DECK_LIFT else 0.0
					local oppLift = if oppSeg.Layer <= 0 then LEVEL_DECK_LIFT else 0.0
					jpoPos = Vector3.new(
						(baseSeg.Pos.X + oppSeg.Pos.X) * 0.5,
						math.max(baseSeg.Pos.Y + baseLift, oppSeg.Pos.Y + oppLift),
						(baseSeg.Pos.Z + oppSeg.Pos.Z) * 0.5
					)
					local pairDist = (Vector3.new(baseSeg.Pos.X, 0, baseSeg.Pos.Z) - Vector3.new(oppSeg.Pos.X, 0, oppSeg.Pos.Z)).Magnitude
					spanWidth = math.max(116.0, pairDist + 62.0)
				end
			end
			-- Rotate +90 deg around Y relative to highway YawRad so girder spans across both carriageways
			local cf = CFrame.new(jpoPos) * CFrame.Angles(0, jpo.YawRad, 0)
			buildRealisticJpo(cf, spanWidth, rootFolder :: Instance)
		end

		-- Mount all 6 Street View & DEMNAS 8m corridor sites (Site 1..Site 6)
		do
			local s1A = Vector3.new(319.2, 0.0, 2492.2)
			local s1B = Vector3.new(678.0, 0.0, 2508.5)
			local s1Delta = s1B - s1A
			local s1Len = s1Delta.Magnitude
			local s1U = s1Delta / s1Len
			local yawEast = math.atan2(-s1U.X, -s1U.Z)
			local yawWest = math.atan2(s1U.X, s1U.Z)

			local function s1FloorY(uVal: number): number
				if uVal < 0.0 then
					local tw = math.clamp((uVal + 210.0) / 210.0, 0.0, 1.0)
					local sw = tw * tw * (3.0 - 2.0 * tw)
					return (51.0 * (1.0 - sw) + 25.5 * sw) + 0.6 + LEVEL_DECK_LIFT
				elseif uVal > s1Len then
					local te = math.clamp(1.0 - (uVal - s1Len) / 170.0, 0.0, 1.0)
					local se = te * te * (3.0 - 2.0 * te)
					return (23.0 * se + 24.5 * (1.0 - se)) + 0.6 + LEVEL_DECK_LIFT
				else
					local t = math.clamp(uVal / s1Len, 0.0, 1.0)
					return (25.5 * (1.0 - t) + 23.0 * t) + 0.6 + LEVEL_DECK_LIFT
				end
			end

			-- West & East Twin Chevron Portals facing approaching traffic
			local westPortalPos = s1A + Vector3.new(0, s1FloorY(0.0) - 0.15, 0)
			local eastPortalPos = s1B + Vector3.new(0, s1FloorY(s1Len) - 0.15, 0)
			cloneAndPlaceAsset(
				"UnderpassPortal_TwinChevron",
				CFrame.new(westPortalPos) * CFrame.Angles(0, yawWest, 0),
				rootFolder :: Instance,
				true,
				"Bottom",
				nil,
				"TANJUNG BARAT UNDERPASS - MAX 4.2M"
			)
			cloneAndPlaceAsset(
				"UnderpassPortal_TwinChevron",
				CFrame.new(eastPortalPos) * CFrame.Angles(0, yawEast, 0),
				rootFolder :: Instance,
				true,
				"Bottom",
				nil,
				"TANJUNG BARAT UNDERPASS - MAX 4.2M"
			)

			-- 11 seamless 32.65-stud TunnelBox_Interior32 segments beneath the solid earth cap & U-turn cross-roads
			local nBoxes = 11
			local boxStep = s1Len / nBoxes
			local boxScale = Vector3.new(1.0, 1.0, (boxStep + 0.35) / 32.0)
			for k = 0, nBoxes - 1 do
				local uMid = (k + 0.5) * boxStep
				local ya = s1FloorY(k * boxStep)
				local yb = s1FloorY((k + 1) * boxStep)
				local pitch = math.atan2(yb - ya, boxStep)
				local pMid = s1A + s1U * uMid + Vector3.new(0, (ya + yb) * 0.5 - 0.15, 0)
				local boxCF = CFrame.new(pMid) * CFrame.Angles(0, yawEast, 0) * CFrame.Angles(pitch, 0, 0)
				cloneAndPlaceAsset("TunnelBox_Interior32", boxCF, rootFolder :: Instance, false, "Bottom", boxScale)
			end

			-- Sunken approach TrenchWall_CurvedPrecast32 on North (v = -53.8) & South (v = +53.8) walls
			local trenchSteps = { -176.0, -144.0, -112.0, -80.0, -48.0, -16.0, s1Len + 16.0, s1Len + 48.0, s1Len + 80.0, s1Len + 112.0, s1Len + 144.0 }
			for _, uMid in trenchSteps do
				local yBase = s1FloorY(uMid) - 0.25
				local centerPos = s1A + s1U * uMid + Vector3.new(0, yBase, 0)
				local baseCF = CFrame.new(centerPos) * CFrame.Angles(0, yawEast, 0)
				-- South wall (+53.8 along RightVector): road-facing +X points North (-RightVector)
				cloneAndPlaceAsset("TrenchWall_CurvedPrecast32", baseCF * CFrame.new(53.8, 0, 0), rootFolder :: Instance, true, "Bottom")
				-- North wall (-53.8 along RightVector, rotated pi): road-facing +X points South (+RightVector)
				cloneAndPlaceAsset("TrenchWall_CurvedPrecast32", baseCF * CFrame.new(-53.8, 0, 0) * CFrame.Angles(0, math.pi, 0), rootFolder :: Instance, true, "Bottom")
			end
		end

		-- Site 2: Jembatan Ciliwung TB Simatupang (Yellow-Black Jersey Parapets + Double Galvanized Pipe + Curved Streetlamps)
		do
			local bridgeYaw = math.rad(-87.8)
			local northBridgeCF = CFrame.new(1930.7, 35.9, 1802.3) * CFrame.Angles(0, bridgeYaw, 0)
			local southBridgeCF = CFrame.new(1930.4, 35.9, 1838.3) * CFrame.Angles(0, bridgeYaw, 0)
			for k = 0, 7 do
				local zOff = -112.0 + k * 32.0
				-- Outer North parapet on Lane 1 (+X road-facing side rotated inward toward bridge asphalt)
				cloneAndPlaceAsset(
					"CiliwungBridge_Parapet32",
					northBridgeCF * CFrame.new(-14.2, 0.35, zOff) * CFrame.Angles(0, math.pi, 0),
					rootFolder :: Instance,
					false,
					"Bottom"
				)
				-- Outer South parapet on Lane 2 (+X road-facing side facing North toward bridge asphalt)
				cloneAndPlaceAsset(
					"CiliwungBridge_Parapet32",
					southBridgeCF * CFrame.new(14.2, 0.35, zOff),
					rootFolder :: Instance,
					false,
					"Bottom"
				)
			end
		end

		-- Site 3: Flyover Timur Jl. Kesehatan / Gedong (Perpendicular 2-Span Concrete Girder Overpass + Central T-Pier + Anti-Throw Mesh)
		do
			local overpassCF = CFrame.new(3631.85, 64.0, 2995.9) * CFrame.Angles(0, -1.5144, 0)
			local overpassModel = cloneAndPlaceAsset("Overpass_CrossGirder_TPier", overpassCF, rootFolder :: Instance, true, "Bottom")
			groundPierModelToTerrain(overpassModel, -1.5144, rootFolder, 12.0, 10.0)
		end

		-- Site 4: Tapal Kuda U-turn loops removed per user request (disconnected from ground roads)

		-- Site 6: Underpass Pasar Minggu Raya (Pre-carved twin cross-street bores + Portals + Box Culverts + Precast Retaining Walls)
		Workspace.Terrain:FillBlock(CFrame.new(-2345.0, 18.2, -3981.5), Vector3.new(38.0, 17.6, 74.0), Enum.Material.Air)
		Workspace.Terrain:FillBlock(CFrame.new(-2345.0, 18.2, -3830.0), Vector3.new(38.0, 17.6, 158.0), Enum.Material.Air)
		do
			local pmX = -2345.0
			local pmFloorY = 11.6
			local pmBoxScale = Vector3.new(0.36, 0.92, 1.05)
			local pmPortalScale = Vector3.new(0.36, 0.92, 1.0)
			local pmDeckScale = Vector3.new(0.68, 1.0, 1.03)

			-- North Cross-Bridge Tunnel (-4015..-3948) & South Cross-Bridge Tunnel (-3905..-3755)
			for _, zBox in { -3998.0, -3965.0, -3889.0, -3859.0, -3829.0, -3799.0, -3769.0 } do
				local bCF = CFrame.new(pmX, pmFloorY - 0.15, zBox)
				cloneAndPlaceAsset("TunnelBox_Interior32", bCF, rootFolder :: Instance, false, "Bottom", pmBoxScale)
			end
			for _, portalSpec in {
				{ Z = -4015.0, Yaw = 0.0 },
				{ Z = -3948.0, Yaw = math.pi },
				{ Z = -3905.0, Yaw = 0.0 },
				{ Z = -3755.0, Yaw = math.pi },
			} do
				cloneAndPlaceAsset(
					"UnderpassPortal_TwinChevron",
					CFrame.new(pmX, pmFloorY - 0.15, portalSpec.Z) * CFrame.Angles(0, portalSpec.Yaw, 0),
					rootFolder :: Instance,
					true,
					"Bottom",
					pmPortalScale,
					"PASAR MINGGU UNDERPASS - MAX 4.2M"
				)
			end

			-- Sunken concrete road deck & open precast retaining walls in mid-plaza (-3926.5) and South exit ramp (-3738..-3610)
			for _, zDeck in { -4031.0, -3999.0, -3967.0, -3935.0, -3903.0, -3871.0, -3839.0, -3807.0, -3775.0 } do
				cloneAndPlaceAsset("TollwayDeck_Straight32", CFrame.new(pmX, pmFloorY, zDeck), rootFolder :: Instance, false, "Top", pmDeckScale)
			end
			for _, zOpen in { -3926.5 } do
				local openCF = CFrame.new(pmX, pmFloorY - 0.25, zOpen)
				cloneAndPlaceAsset("TrenchWall_CurvedPrecast32", openCF * CFrame.new(20.5, 0, 0), rootFolder :: Instance, true, "Bottom", Vector3.new(1, 1, 1.35))
				cloneAndPlaceAsset("TrenchWall_CurvedPrecast32", openCF * CFrame.new(-20.5, 0, 0) * CFrame.Angles(0, math.pi, 0), rootFolder :: Instance, true, "Bottom", Vector3.new(1, 1, 1.35))
			end
			for rIdx = 0, 4 do
				local zRamp = -3739.0 + rIdx * 32.0
				local tA = math.clamp((zRamp - 16.0 - (-3755.0)) / 180.0, 0.0, 1.0)
				local tB = math.clamp((zRamp + 16.0 - (-3755.0)) / 180.0, 0.0, 1.0)
				local sA = tA * tA * (3.0 - 2.0 * tA)
				local sB = tB * tB * (3.0 - 2.0 * tB)
				local yA = pmFloorY * (1.0 - sA) + 37.6 * sA
				local yB = pmFloorY * (1.0 - sB) + 37.6 * sB
				local yMid = (yA + yB) * 0.5
				local pitch = math.atan2(yB - yA, 32.0)
				local rampCF = CFrame.new(pmX, yMid, zRamp) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(pitch, 0, 0)
				Workspace.Terrain:FillBlock(rampCF * CFrame.new(0, 8.0, 0), Vector3.new(38.0, 20.0, 36.0), Enum.Material.Air)
				cloneAndPlaceAsset("TollwayDeck_Straight32", rampCF, rootFolder :: Instance, false, "Top", pmDeckScale)
				local wallCF = CFrame.new(pmX, math.min(yA, yB) - 0.3, zRamp)
				cloneAndPlaceAsset("TrenchWall_CurvedPrecast32", wallCF * CFrame.new(20.5, 0, 0), rootFolder :: Instance, true, "Bottom")
				cloneAndPlaceAsset("TrenchWall_CurvedPrecast32", wallCF * CFrame.new(-20.5, 0, 0) * CFrame.Angles(0, math.pi, 0), rootFolder :: Instance, true, "Bottom")
			end
		end

		rootFolder:SetAttribute("TollwayPopulated", true)
end

function HighwayBuilderService.BuildInEditor(): Folder
	local areaFolder = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.JakartaTollway)
	for _, child in areaFolder:GetChildren() do
		if child.Name ~= "Bridge_Simatupang_TanjungBarat_Lane1"
			and child.Name ~= "Bridge_Simatupang_TanjungBarat_Lane2"
			and child.Name ~= "Bridge_LentengAgung_Lane3"
			and child.Name ~= "Bridge_LentengAgung_Lane4"
		then
			child:Destroy()
		end
	end
	buildTollwayIntoAreaFolder(areaFolder)
	syncNightState()
	return areaFolder
end

function HighwayBuilderService.Start()
	if started then
		return
	end
	started = true

	task.spawn(function()
		local areaFolder = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.JakartaTollway)
		if areaFolder:GetAttribute("TollwayPopulated") == true and #areaFolder:GetChildren() > 0 then
			bindPrebuiltTollwayFolder(areaFolder)
		else
			buildTollwayIntoAreaFolder(areaFolder)
		end
		syncNightState()
		Lighting:GetAttributeChangedSignal(DayNightConfig.Attributes.IsNight):Connect(syncNightState)
		Lighting:GetAttributeChangedSignal(DayNightConfig.Attributes.DayPhase):Connect(syncNightState)
	end)
end

return HighwayBuilderService
