--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProceduralMeleeAnim = require(Shared:WaitForChild("survival"):WaitForChild("ProceduralMeleeAnim"))

type MeleeAttackKind = ProceduralMeleeAnim.MeleeAttackKind

local function spawnHitSparks(hitPos: Vector3)
	-- Visceral crimson cut flash + dark blood droplets on clean Free-Flow flesh hits (distinct from metallic deflect sparks)
	local slash = Instance.new("Part")
	slash.Name = "MeleeFleshCutFlash"
	slash.Anchored = true
	slash.CanCollide = false
	slash.CanQuery = false
	slash.CanTouch = false
	slash.CastShadow = false
	slash.Material = Enum.Material.Neon
	slash.Color = Color3.fromRGB(196, 28, 32)
	slash.Transparency = 0.24
	slash.Size = Vector3.new(1.75, 0.14, 0.16)
	slash.CFrame = CFrame.new(hitPos) * CFrame.Angles(math.random() * 0.5 - 0.25, math.random() * math.pi, math.rad(26))
	slash.Parent = Workspace
	TweenService:Create(slash, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(2.45, 0.04, 0.06),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(slash, 0.16)

	for i = 1, 6 do
		local drop = Instance.new("Part")
		drop.Name = "MeleeFleshDroplet"
		drop.Anchored = true
		drop.CanCollide = false
		drop.CanQuery = false
		drop.CanTouch = false
		drop.CastShadow = false
		drop.Material = Enum.Material.SmoothPlastic
		drop.Color = if (i % 2) == 0 then Color3.fromRGB(152, 12, 16) else Color3.fromRGB(118, 8, 12)
		drop.Size = Vector3.new(0.15, 0.15, 0.15)
		drop.Position = hitPos
		drop.Parent = Workspace

		local scatter = Vector3.new(
			(math.random() * 2 - 1) * 1.80,
			0.20 + math.random() * 1.05 - 0.30,
			(math.random() * 2 - 1) * 1.80
		)
		TweenService:Create(drop, TweenInfo.new(0.15 + i * 0.018, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = hitPos + scatter,
			Transparency = 1.0,
			Size = Vector3.new(0.03, 0.03, 0.03),
		}):Play()
		Debris:AddItem(drop, 0.30)
	end
end

local function spawnDashBurst(origin: Vector3, dir: Vector3)
	local flat = Vector3.new(dir.X, 0.0, dir.Z)
	local forward = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local streak = Instance.new("Part")
	streak.Name = "FreeFlowDashStreak"
	streak.Anchored = true
	streak.CanCollide = false
	streak.CanQuery = false
	streak.CanTouch = false
	streak.CastShadow = false
	streak.Material = Enum.Material.Neon
	streak.Color = Color3.fromRGB(245, 186, 84)
	streak.Transparency = 0.45
	streak.Size = Vector3.new(0.45, 0.16, 2.8)
	streak.CFrame = CFrame.lookAt(origin + Vector3.new(0, -0.4, 0), origin + forward * 5.0 + Vector3.new(0, -0.4, 0))
	streak.Parent = Workspace
	TweenService:Create(streak, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.10, 0.05, 5.2),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(streak, 0.20)
end

local function spawnWhirlwindVfx(origin: Vector3, hitPos: Vector3?)
	-- Twin spinning 360-degree amber blade arcs + expanding ground shockwave ring
	local ring = Instance.new("Part")
	ring.Name = "ScrapBladeWhirlwindRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(252, 176, 56)
	ring.Transparency = 0.34
	ring.Size = Vector3.new(0.16, 4.2, 4.2)
	ring.CFrame = CFrame.new(origin + Vector3.new(0, -0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, 13.8, 13.8),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(ring, 0.28)

	for _, yawStart in { 0, 180 } do
		local bladeArc = Instance.new("Part")
		bladeArc.Name = "ScrapBladeWhirlwindArc"
		bladeArc.Anchored = true
		bladeArc.CanCollide = false
		bladeArc.CanQuery = false
		bladeArc.CanTouch = false
		bladeArc.CastShadow = false
		bladeArc.Material = Enum.Material.Neon
		bladeArc.Color = Color3.fromRGB(255, 224, 132)
		bladeArc.Transparency = 0.22
		bladeArc.Size = Vector3.new(6.8, 0.16, 1.4)
		bladeArc.CFrame = CFrame.new(origin) * CFrame.Angles(0, math.rad(yawStart), 0) * CFrame.new(0, 0, -3.2)
		bladeArc.Parent = Workspace
		TweenService:Create(bladeArc, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(origin) * CFrame.Angles(0, math.rad(yawStart + 175), 0) * CFrame.new(0, 0, -4.0),
			Transparency = 1.0,
			Size = Vector3.new(8.2, 0.05, 0.45),
		}):Play()
		Debris:AddItem(bladeArc, 0.26)
	end

	if hitPos then
		spawnHitSparks(hitPos)
	end
end

local function spawnSlashVisual(origin: Vector3, dir: Vector3, comboIndex: number, hitPos: Vector3?, attackKind: MeleeAttackKind?)
	local visualCombo = if attackKind == "HeavyWhirlwind" or comboIndex == 7
		then 7
		elseif attackKind == "HeavySlam" or comboIndex == 6 then 6
		elseif attackKind == "Jump" then 5
		elseif attackKind == "Running" and comboIndex == 1 then 4
		else comboIndex

	if visualCombo == 7 then
		spawnWhirlwindVfx(origin, hitPos)
		return
	end

	local forward = if dir.Magnitude > 1e-4 then dir.Unit else Vector3.new(0, 0, -1)
	local startAngle: CFrame
	local endAngle: CFrame
	local arcSize: Vector3
	local arcColor: Color3

	if visualCombo == 6 then
		-- Heavy Overhead Slam: massive heavy golden-amber vertical cleave
		startAngle = CFrame.Angles(math.rad(62), 0, math.rad(90))
		endAngle = CFrame.Angles(math.rad(-64), 0, math.rad(90))
		arcSize = Vector3.new(6.6, 0.28, 2.1)
		arcColor = Color3.fromRGB(255, 174, 48)
	elseif visualCombo == 5 then
		-- Jump Plunging Cleave: dramatic vertical amber crashing arc
		startAngle = CFrame.Angles(math.rad(56), 0, math.rad(90))
		endAngle = CFrame.Angles(math.rad(-58), 0, math.rad(90))
		arcSize = Vector3.new(5.8, 0.22, 1.8)
		arcColor = Color3.fromRGB(245, 168, 52)
	elseif visualCombo == 4 then
		-- Running Dash-Slash: wide low horizontal sweep
		startAngle = CFrame.Angles(0, math.rad(-42), math.rad(14))
		endAngle = CFrame.Angles(0, math.rad(46), math.rad(-10))
		arcSize = Vector3.new(5.2, 0.16, 1.5)
		arcColor = Color3.fromRGB(238, 178, 72)
	elseif visualCombo == 2 then
		-- Hit 2 Backhand: sweeps left-to-right upward
		startAngle = CFrame.Angles(0, math.rad(38), math.rad(-30))
		endAngle = CFrame.Angles(0, math.rad(-40), math.rad(-22))
		arcSize = Vector3.new(4.5, 0.14, 1.35)
		arcColor = Color3.fromRGB(224, 232, 240)
	elseif visualCombo == 3 then
		-- Hit 3 Overhead Finisher: steep vertical crashing arc
		startAngle = CFrame.Angles(math.rad(42), 0, math.rad(88))
		endAngle = CFrame.Angles(math.rad(-46), 0, math.rad(88))
		arcSize = Vector3.new(5.0, 0.18, 1.55)
		arcColor = Color3.fromRGB(230, 155, 46)
	else
		-- Hit 1 Diagonal Cleave: sweeps right-high to left-low
		startAngle = CFrame.Angles(0, math.rad(-36), math.rad(28))
		endAngle = CFrame.Angles(0, math.rad(40), math.rad(22))
		arcSize = Vector3.new(4.4, 0.14, 1.35)
		arcColor = Color3.fromRGB(218, 226, 236)
	end

	local baseCF = CFrame.lookAt(origin + forward * 3.2, origin + forward * 8.0)

	local arc = Instance.new("Part")
	arc.Name = "ScrapBladeSlashVfx"
	arc.Anchored = true
	arc.CanCollide = false
	arc.CanQuery = false
	arc.CanTouch = false
	arc.CastShadow = false
	arc.Material = Enum.Material.Neon
	arc.Color = arcColor
	arc.Transparency = 0.20
	arc.Size = arcSize
	arc.CFrame = baseCF * startAngle
	arc.Parent = Workspace

	TweenService:Create(arc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = baseCF * endAngle,
		Transparency = 1.0,
		Size = Vector3.new(arcSize.X * 1.18, 0.05, arcSize.Z * 0.45),
	}):Play()
	Debris:AddItem(arc, 0.22)

	if hitPos then
		spawnHitSparks(hitPos)
	end
end

return {
	SpawnDashBurst = spawnDashBurst,
	SpawnHitSparks = spawnHitSparks,
	SpawnSlashVisual = spawnSlashVisual,
}
