--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PerformanceTierClient = require(script.Parent:WaitForChild("ui"):WaitForChild("PerformanceTierClient"))

local BloodCubeFx = {}

type BloodCubeMode = "Sever" | "Wound" | "Debris"

type ActiveEmitter = {
	Attachment: Attachment,
	Mode: BloodCubeMode,
	Elapsed: number,
	SpawnAccum: number,
	FloorY: number,
	FloorCheckTimer: number,
}

type CubeEntry = {
	Part: Part,
	Pos: Vector3,
	Vel: Vector3,
	RotX: number,
	RotY: number,
	RotZ: number,
	AngVelX: number,
	AngVelY: number,
	AngVelZ: number,
	FloorY: number,
	HalfSize: number,
	Settled: boolean,
	Age: number,
	Lifetime: number,
	BaseSize: Vector3,
}

local MAX_ACTIVE_CUBES = 75
local MAX_VIEW_DISTANCE = 115.0
local GRAVITY = 44.0
local PARK_CF = CFrame.new(0, -10000, 0)
local BLOOD_PALETTE: { Color3 } = {
	Color3.fromRGB(152, 12, 16),
	Color3.fromRGB(122, 8, 12),
	Color3.fromRGB(176, 18, 22),
	Color3.fromRGB(98, 6, 10),
}

local started = false
local fxFolder: Folder? = nil
local emitters: { [Attachment]: ActiveEmitter } = {}
local activeCubes: { CubeEntry } = {}
local freePool: { Part } = {}
local totalAllocated = 0

-- Reusable arrays for zero-allocation Workspace:BulkMoveTo per frame
local batchParts: { BasePart } = {}
local batchCFrames: { CFrame } = {}

local floorRayParams = RaycastParams.new()
floorRayParams.FilterType = Enum.RaycastFilterType.Exclude
floorRayParams.IgnoreWater = true

local function getOrCreateFxFolder(): Folder
	if fxFolder and fxFolder.Parent then
		return fxFolder
	end
	local existing = Workspace:FindFirstChild("ClientBloodCubes")
	if existing and existing:IsA("Folder") then
		fxFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientBloodCubes"
	folder.Parent = Workspace
	fxFolder = folder
	return folder
end

local function isNearCamera(worldPos: Vector3): boolean
	local cam = Workspace.CurrentCamera
	if not cam then
		return true
	end
	return (cam.CFrame.Position - worldPos).Magnitude <= MAX_VIEW_DISTANCE
end

local function sampleFloorY(origin: Vector3, characterModel: Model?): number
	local folder = getOrCreateFxFolder()
	local filter: { Instance } = { folder }
	if characterModel then
		table.insert(filter, characterModel)
	end
	local debris = Workspace:FindFirstChild("SeveredLimbDebris")
	if debris then
		table.insert(filter, debris)
	end
	floorRayParams.FilterDescendantsInstances = filter

	local hit = Workspace:Raycast(origin + Vector3.new(0, 1.5, 0), Vector3.new(0, -24.0, 0), floorRayParams)
	if hit then
		return hit.Position.Y
	end
	return origin.Y - 4.0
end

local function acquirePooledPart(): Part
	local reused = table.remove(freePool)
	if reused and reused.Parent then
		reused.Transparency = 0
		return reused
	end

	-- Anchored + CanCollide=false avoids allocating dynamic physics rigidbodies in Roblox's solver
	totalAllocated += 1
	local cube = Instance.new("Part")
	cube.Name = "BloodCube"
	cube.Material = Enum.Material.SmoothPlastic
	cube.CastShadow = false
	cube.Anchored = true
	cube.CanCollide = false
	cube.CanQuery = false
	cube.CanTouch = false
	cube.TopSurface = Enum.SurfaceType.Smooth
	cube.BottomSurface = Enum.SurfaceType.Smooth
	cube.CFrame = PARK_CF
	cube.Parent = getOrCreateFxFolder()
	return cube
end

local function releaseCubeEntry(entry: CubeEntry, inHeartbeatBatch: boolean?)
	local part = entry.Part
	if part.Parent then
		part.Transparency = 1.0
		if inHeartbeatBatch then
			table.insert(batchParts, part)
			table.insert(batchCFrames, PARK_CF)
		else
			part.CFrame = PARK_CF
		end
		table.insert(freePool, part)
	end
end

local function spawnBloodCube(
	origin: Vector3,
	outDir: Vector3,
	baseVel: Vector3,
	floorY: number,
	speedMin: number,
	speedMax: number,
	spread: number,
	sizeMin: number,
	sizeMax: number
)
	if not isNearCamera(origin) then
		return
	end
	local maxCubes = math.clamp(PerformanceTierClient.GetSpec().MaxBloodCubes, 8, MAX_ACTIVE_CUBES)
	while #activeCubes >= maxCubes do
		local oldest = table.remove(activeCubes, 1)
		if oldest then
			releaseCubeEntry(oldest, false)
		end
	end

	local dir = if outDir.Magnitude > 1e-3 then outDir.Unit else Vector3.new(0, -1, 0)
	local scatter = Vector3.new(
		(math.random() * 2.0 - 1.0) * spread,
		(math.random() * 2.0 - 1.0) * spread,
		(math.random() * 2.0 - 1.0) * spread
	)
	local launchDir = dir + scatter
	if launchDir.Magnitude < 1e-3 then
		launchDir = dir
	else
		launchDir = launchDir.Unit
	end

	local s = sizeMin + math.random() * (sizeMax - sizeMin)
	local sizeVec = Vector3.new(
		s * (0.86 + math.random() * 0.28),
		s * (0.86 + math.random() * 0.28),
		s * (0.86 + math.random() * 0.28)
	)

	local cube = acquirePooledPart()
	cube.Size = sizeVec
	cube.Color = BLOOD_PALETTE[math.random(1, #BLOOD_PALETTE)]

	local startPos = origin + Vector3.new(
		(math.random() * 2.0 - 1.0) * 0.08,
		(math.random() * 2.0 - 1.0) * 0.08,
		(math.random() * 2.0 - 1.0) * 0.08
	)
	local speed = speedMin + math.random() * (speedMax - speedMin)
	local vel = baseVel * 0.30 + launchDir * speed + Vector3.new(0, 0.7 + math.random() * 1.4, 0)

	table.insert(activeCubes, {
		Part = cube,
		Pos = startPos,
		Vel = vel,
		RotX = math.random() * 6.28,
		RotY = math.random() * 6.28,
		RotZ = math.random() * 6.28,
		AngVelX = (math.random() * 2.0 - 1.0) * 11.0,
		AngVelY = (math.random() * 2.0 - 1.0) * 11.0,
		AngVelZ = (math.random() * 2.0 - 1.0) * 11.0,
		FloorY = floorY,
		HalfSize = s * 0.5,
		Settled = false,
		Age = 0.0,
		Lifetime = 1.25 + math.random() * 0.95,
		BaseSize = sizeVec,
	})
end

local function getBaseVelocity(att: Attachment): Vector3
	local parent = att.Parent
	if parent and parent:IsA("BasePart") then
		return parent.AssemblyLinearVelocity
	end
	return Vector3.zero
end

local function emitBurst(att: Attachment, mode: BloodCubeMode, burstCount: number, floorY: number)
	if burstCount <= 0 then
		return
	end
	local worldCF = att.WorldCFrame
	local origin = worldCF.Position
	local outDir = worldCF.LookVector
	local baseVel = getBaseVelocity(att)

	local speedMin, speedMax, spread, sizeMin, sizeMax
	if mode == "Sever" then
		speedMin, speedMax, spread, sizeMin, sizeMax = 5.2, 12.5, 0.40, 0.09, 0.16
	elseif mode == "Debris" then
		speedMin, speedMax, spread, sizeMin, sizeMax = 2.8, 7.8, 0.45, 0.08, 0.13
	else
		speedMin, speedMax, spread, sizeMin, sizeMax = 3.2, 8.4, 0.32, 0.07, 0.12
	end

	for _ = 1, burstCount do
		spawnBloodCube(origin, outDir, baseVel, floorY, speedMin, speedMax, spread, sizeMin, sizeMax)
	end
end

local function registerAttachment(inst: Instance)
	if not inst:IsA("Attachment") then
		return
	end
	local modeAttr = inst:GetAttribute("BloodCubeMode")
	if modeAttr ~= "Sever" and modeAttr ~= "Wound" and modeAttr ~= "Debris" then
		return
	end
	if emitters[inst] then
		return
	end

	local mode = modeAttr :: BloodCubeMode
	local charModel = inst:FindFirstAncestorOfClass("Model")
	local initialFloorY = sampleFloorY(inst.WorldCFrame.Position, charModel)
	emitters[inst] = {
		Attachment = inst,
		Mode = mode,
		Elapsed = 0.0,
		SpawnAccum = 0.0,
		FloorY = initialFloorY,
		FloorCheckTimer = 0.25,
	}

	local burstAttr = inst:GetAttribute("BloodCubeBurst")
	local burstCount = if typeof(burstAttr) == "number" then math.clamp(math.floor(burstAttr), 0, 20) else 8
	emitBurst(inst, mode, burstCount, initialFloorY)
end

function BloodCubeFx.Start()
	if started then
		return
	end
	started = true

	for _, desc in Workspace:GetDescendants() do
		if desc:IsA("Attachment") and desc:GetAttribute("BloodCubeMode") ~= nil then
			registerAttachment(desc)
		end
	end

	Workspace.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("Attachment") then
			if desc:GetAttribute("BloodCubeMode") ~= nil then
				registerAttachment(desc)
			else
				desc:GetAttributeChangedSignal("BloodCubeMode"):Connect(function()
					registerAttachment(desc)
				end)
			end
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local stepDt = math.min(dt, 0.05)
		table.clear(batchParts)
		table.clear(batchCFrames)

		local maxCubesNow = math.clamp(PerformanceTierClient.GetSpec().MaxBloodCubes, 8, MAX_ACTIVE_CUBES)
		while #activeCubes > maxCubesNow do
			local oldest = table.remove(activeCubes, 1)
			if oldest then
				releaseCubeEntry(oldest, true)
			end
		end

		for att, rec in emitters do
			if not att.Parent or not att:IsDescendantOf(Workspace) then
				emitters[att] = nil
				continue
			end

			rec.Elapsed += stepDt
			if att:GetAttribute("BloodCubeActive") ~= true then
				continue
			end

			local interval: number
			local speedMin: number
			local speedMax: number
			local spread: number
			local sizeMin: number
			local sizeMax: number

			if rec.Mode == "Sever" then
				local intense = rec.Elapsed < 7.5
				interval = if intense then 0.055 else 0.16
				speedMin = if intense then 3.0 else 1.1
				speedMax = if intense then 7.8 else 3.2
				spread = 0.28
				sizeMin, sizeMax = 0.08, 0.14
			elseif rec.Mode == "Debris" then
				if rec.Elapsed > 2.0 then
					continue
				end
				interval = 0.09
				speedMin, speedMax, spread = 1.6, 4.8, 0.36
				sizeMin, sizeMax = 0.07, 0.11
			else
				local intense = rec.Elapsed < 3.2
				interval = if intense then 0.10 else 0.22
				speedMin = if intense then 2.0 else 0.7
				speedMax = if intense then 5.4 else 2.4
				spread = 0.24
				sizeMin, sizeMax = 0.06, 0.10
			end

			-- Refresh floor elevation at 4Hz per active emitter instead of per-cube raycasting
			rec.FloorCheckTimer -= stepDt
			if rec.FloorCheckTimer <= 0.0 then
				rec.FloorCheckTimer = 0.25
				rec.FloorY = sampleFloorY(att.WorldCFrame.Position, att:FindFirstAncestorOfClass("Model"))
			end

			rec.SpawnAccum += stepDt
			if rec.SpawnAccum >= interval then
				rec.SpawnAccum -= interval
				local worldCF = att.WorldCFrame
				spawnBloodCube(
					worldCF.Position,
					worldCF.LookVector,
					getBaseVelocity(att),
					rec.FloorY,
					speedMin,
					speedMax,
					spread,
					sizeMin,
					sizeMax
				)
			end
		end

		local i = 1
		while i <= #activeCubes do
			local entry = activeCubes[i]
			entry.Age += stepDt
			if entry.Age >= entry.Lifetime or not entry.Part.Parent then
				releaseCubeEntry(entry, true)
				table.remove(activeCubes, i)
				continue
			end

			if not entry.Settled then
				local vel = entry.Vel
				vel = Vector3.new(vel.X, vel.Y - GRAVITY * stepDt, vel.Z)
				local nextPos = entry.Pos + vel * stepDt
				local minY = entry.FloorY + entry.HalfSize

				if nextPos.Y <= minY then
					nextPos = Vector3.new(nextPos.X, minY, nextPos.Z)
					if math.abs(vel.Y) > 2.4 then
						vel = Vector3.new(vel.X * 0.45, -vel.Y * 0.22, vel.Z * 0.45)
						entry.AngVelX *= 0.4
						entry.AngVelY *= 0.4
						entry.AngVelZ *= 0.4
					else
						vel = Vector3.zero
						entry.Settled = true
					end
				end

				entry.Pos = nextPos
				entry.Vel = vel
				entry.RotX += entry.AngVelX * stepDt
				entry.RotY += entry.AngVelY * stepDt
				entry.RotZ += entry.AngVelZ * stepDt

				table.insert(batchParts, entry.Part)
				table.insert(batchCFrames, CFrame.new(nextPos) * CFrame.Angles(entry.RotX, entry.RotY, entry.RotZ))
			end

			local remain = entry.Lifetime - entry.Age
			if remain < 0.35 then
				local scale = math.clamp(remain / 0.35, 0.06, 1.0)
				entry.Part.Size = entry.BaseSize * scale
				entry.Part.Transparency = 1.0 - scale
			end

			i += 1
		end

		if #batchParts > 0 then
			Workspace:BulkMoveTo(batchParts, batchCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return BloodCubeFx
