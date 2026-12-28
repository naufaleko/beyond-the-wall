--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local ClientRoot = script.Parent.Parent
local PerformanceTierClient = require(ClientRoot:WaitForChild("ui"):WaitForChild("PerformanceTierClient"))

local function spawnTracer(origin: Vector3, hitPoint: Vector3)
	local length = (hitPoint - origin).Magnitude
	if length < 0.1 then
		return
	end
	local mid = (origin + hitPoint) * 0.5
	local cf = CFrame.lookAt(mid, hitPoint) * CFrame.Angles(math.pi * 0.5, 0, 0)

	local tracer = Instance.new("Part")
	tracer.Name = "PistolTracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 232, 118)
	tracer.Size = Vector3.new(0.055, length, 0.055)
	tracer.CFrame = cf
	tracer.Parent = Workspace

	TweenService:Create(tracer, TweenInfo.new(0.085, Enum.EasingStyle.Linear), {
		Transparency = 1,
	}):Play()
	Debris:AddItem(tracer, 0.1)
end

local function spawnHitSparks(hitPoint: Vector3, normal: Vector3, isCharacterHit: boolean)
	local baseCount = if isCharacterHit then 6 else 4
	local sparkScale = PerformanceTierClient.GetSpec().HitSparkScale
	local count = math.max(1, math.floor(baseCount * sparkScale + 0.5))
	local color = if isCharacterHit then Color3.fromRGB(220, 48, 48) else Color3.fromRGB(255, 200, 72)

	for i = 1, count do
		local spark = Instance.new("Part")
		spark.Name = "PistolSpark"
		spark.Anchored = true
		spark.CanCollide = false
		spark.CanQuery = false
		spark.CanTouch = false
		spark.CastShadow = false
		spark.Material = Enum.Material.Neon
		spark.Color = color
		local baseSize = if isCharacterHit then 0.11 else 0.08
		spark.Size = Vector3.new(baseSize, baseSize, baseSize)

		local scatter = Vector3.new(
			math.random() * 0.45 - 0.225,
			math.random() * 0.45 - 0.225,
			math.random() * 0.45 - 0.225
		)
		local startPos = hitPoint + normal * 0.06
		spark.Position = startPos
		spark.Parent = Workspace

		TweenService:Create(spark, TweenInfo.new(0.14 + i * 0.025, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = startPos + normal * 0.35 + scatter * 1.4,
			Transparency = 1,
			Size = Vector3.new(0.01, 0.01, 0.01),
		}):Play()
		Debris:AddItem(spark, 0.32)
	end
end

-- Multi-layer muzzle flash: bright core + crossed star fins + dynamic PointLight + quick expanding gunsmoke puff
local function spawnMuzzleFlash(muzzlePos: Vector3, shotDir: Vector3, scale: number?)
	local s = math.clamp(scale or 1.0, 0.65, 2.0)
	local dir = if shotDir.Magnitude > 1e-4 then shotDir.Unit else Vector3.new(0, 0, -1)
	local roll = math.random() * math.pi * 2.0
	local baseCF = CFrame.lookAt(muzzlePos + dir * (0.14 * s), muzzlePos + dir * (1.2 + 0.14 * s)) * CFrame.Angles(0, 0, roll)

	local core = Instance.new("Part")
	core.Name = "MuzzleFlashCore"
	core.Shape = Enum.PartType.Ball
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Material = Enum.Material.Neon
	core.Color = Color3.fromRGB(255, 246, 178)
	core.Size = Vector3.new(0.42 * s, 0.42 * s, 0.52 * s)
	core.CFrame = baseCF
	core.Parent = Workspace

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 198, 96)
	light.Range = 13.0 * s
	light.Brightness = 3.8 * s
	light.Shadows = false
	light.Parent = core

	TweenService:Create(core, TweenInfo.new(0.065, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.05, 0.05, 0.05),
	}):Play()
	TweenService:Create(light, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()
	Debris:AddItem(core, 0.09)

	-- Crossed orange-yellow star fins aligned along barrel axis
	for finIdx = 0, 1 do
		local fin = Instance.new("Part")
		fin.Name = "MuzzleFlashFin"
		fin.Anchored = true
		fin.CanCollide = false
		fin.CanQuery = false
		fin.CanTouch = false
		fin.CastShadow = false
		fin.Material = Enum.Material.Neon
		fin.Color = Color3.fromRGB(255, 166, 52)
		fin.Size = Vector3.new(0.11 * s, 0.78 * s, 0.72 * s)
		fin.CFrame = baseCF * CFrame.Angles(0, 0, finIdx * math.pi * 0.5) * CFrame.new(0, 0, -0.18 * s)
		fin.Parent = Workspace

		TweenService:Create(fin, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
			Size = Vector3.new(0.02, 1.05 * s, 0.95 * s),
		}):Play()
		Debris:AddItem(fin, 0.08)
	end

	-- Fast fading muzzle smoke puff
	local smoke = Instance.new("Part")
	smoke.Name = "MuzzleSmokePuff"
	smoke.Shape = Enum.PartType.Ball
	smoke.Anchored = true
	smoke.CanCollide = false
	smoke.CanQuery = false
	smoke.CanTouch = false
	smoke.CastShadow = false
	smoke.Material = Enum.Material.SmoothPlastic
	smoke.Color = Color3.fromRGB(210, 214, 220)
	smoke.Transparency = 0.58
	smoke.Size = Vector3.new(0.24 * s, 0.24 * s, 0.24 * s)
	smoke.CFrame = CFrame.new(muzzlePos + dir * (0.24 * s))
	smoke.Parent = Workspace

	TweenService:Create(smoke, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.95 * s, 0.95 * s, 0.95 * s),
		Position = muzzlePos + dir * (1.15 * s) + Vector3.new(0, 0.35, 0),
	}):Play()
	Debris:AddItem(smoke, 0.25)
end

-- Eject a small spinning brass/red shell casing from the right side of the receiver ejection port
local function spawnShellCasing(tool: Tool, weaponId: string)
	local framePart = tool:FindFirstChild("Frame")
	local handlePart = tool:FindFirstChild("Handle")
	local receiver = framePart or handlePart
	if not receiver or not receiver:IsA("BasePart") then
		return
	end
	local isShotgun = weaponId == "BlockShotgun"
	local isHeavySniper = weaponId == "HeavySniper"
	local shell = Instance.new("Part")
	shell.Name = "EjectedShell"
	shell.Shape = Enum.PartType.Cylinder
	shell.Size = if isHeavySniper
		then Vector3.new(0.36, 0.095, 0.095)
		elseif isShotgun then Vector3.new(0.28, 0.11, 0.11)
		else Vector3.new(0.18, 0.07, 0.07)
	shell.Color = if isShotgun then Color3.fromRGB(186, 36, 36) else Color3.fromRGB(222, 184, 78)
	shell.Material = Enum.Material.Metal
	shell.Anchored = false
	shell.CanCollide = true
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	local portOffset = if framePart ~= nil
		then CFrame.new(0.24, 0.12, 0.05)
		elseif isHeavySniper then CFrame.new(0.22, 0.50, -0.46)
		elseif isShotgun then CFrame.new(0.17, 0.40, -0.38)
		elseif weaponId == "BlockSMG" then CFrame.new(0.22, 0.56, -0.62)
		else CFrame.new(0.18, 0.60, -0.36)
	shell.CFrame = receiver.CFrame * portOffset
	shell.Parent = Workspace

	local ejectDir = receiver.CFrame.RightVector * (5.5 + math.random() * 2.5)
		+ Vector3.new(0, 4.2 + math.random() * 1.8, 0)
		- receiver.CFrame.LookVector * (1.2 + math.random() * 1.0)
	shell.AssemblyLinearVelocity = ejectDir
	shell.AssemblyAngularVelocity = Vector3.new(
		(math.random() * 2 - 1) * 28,
		(math.random() * 2 - 1) * 28,
		(math.random() * 2 - 1) * 28
	)
	Debris:AddItem(shell, 2.2)
end

-- Physical falling empty magazine prop ejected from grip/magwell on MagOut
local function spawnDroppedMagazine(tool: Tool, weaponId: string)
	local handlePart = tool:FindFirstChild("Handle")
	if not handlePart or not handlePart:IsA("BasePart") then
		return
	end
	local isSmgOrRifle = weaponId == "BlockSMG" or weaponId == "FrontierRifle" or weaponId == "HeavySniper"
	local mag = Instance.new("Part")
	mag.Name = "DroppedMagazine"
	mag.Size = if weaponId == "HeavySniper"
		then Vector3.new(0.28, 0.62, 0.56)
		elseif weaponId == "FrontierRifle" then Vector3.new(0.24, 0.88, 0.42)
		elseif isSmgOrRifle then Vector3.new(0.22, 1.02, 0.28)
		else Vector3.new(0.20, 0.70, 0.25)
	mag.Color = Color3.fromRGB(36, 40, 48)
	mag.Material = Enum.Material.Metal
	mag.Anchored = false
	mag.CanCollide = true
	mag.CanQuery = false
	mag.CanTouch = false
	mag.CastShadow = false
	mag.Massless = false
	local dropOffset = if isSmgOrRifle
		then CFrame.new(0.0, -0.24, -0.82) * CFrame.Angles(math.rad(16.0), 0.0, 0.0)
		else CFrame.new(0.0, -0.34, 0.06)
	mag.CFrame = handlePart.CFrame * dropOffset
	mag.Parent = Workspace

	local floorPlate = Instance.new("Part")
	floorPlate.Name = "MagBasePlate"
	floorPlate.Size = Vector3.new(mag.Size.X + 0.03, 0.08, mag.Size.Z + 0.03)
	floorPlate.Color = Color3.fromRGB(194, 152, 62)
	floorPlate.Material = Enum.Material.Metal
	floorPlate.Anchored = false
	floorPlate.CanCollide = false
	floorPlate.CanQuery = false
	floorPlate.CanTouch = false
	floorPlate.CastShadow = false
	floorPlate.Massless = true
	floorPlate.CFrame = mag.CFrame * CFrame.new(0.0, -mag.Size.Y * 0.5, 0.0)
	floorPlate.Parent = mag
	local plateWeld = Instance.new("WeldConstraint")
	plateWeld.Part0 = mag
	plateWeld.Part1 = floorPlate
	plateWeld.Parent = floorPlate

	local hCF = handlePart.CFrame
	local baseVel = handlePart.AssemblyLinearVelocity * 0.55
	mag.AssemblyLinearVelocity = baseVel
		- hCF.UpVector * (4.2 + math.random() * 1.4)
		- hCF.RightVector * (1.4 + math.random() * 1.0)
		+ hCF.LookVector * (0.6 + math.random() * 0.8)
	mag.AssemblyAngularVelocity = Vector3.new(
		(math.random() * 2.0 - 1.0) * 9.0,
		(math.random() * 2.0 - 1.0) * 7.0,
		(math.random() * 2.0 - 1.0) * 9.0
	)
	Debris:AddItem(mag, 4.0)
end


return {
	spawnTracer = spawnTracer,
	spawnHitSparks = spawnHitSparks,
	spawnMuzzleFlash = spawnMuzzleFlash,
	spawnShellCasing = spawnShellCasing,
	spawnDroppedMagazine = spawnDroppedMagazine,
}
