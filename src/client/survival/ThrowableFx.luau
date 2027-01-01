--!strict
-- Client-only visuals for throwables: detailed props, EMP shockwave, acid shatter and decoy beacon.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))
local SoundVariants = require(Shared:WaitForChild("SoundVariants"))
local AcidPoolFx = require(script.Parent.AcidPoolFx)
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

local ThrowableFx = {}

local SHOCK = Color3.fromRGB(80, 190, 255)
local SHOCK_HOT = Color3.fromRGB(215, 242, 255)
local ACID = Color3.fromRGB(110, 255, 48)
local AMBER = Color3.fromRGB(255, 178, 44)
local DARK = Color3.fromRGB(34, 36, 40)
local STEEL = Color3.fromRGB(150, 158, 170)

local rng = Random.new()

local function part(
	parent: Instance,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

-- Cylinder parts run along X, so this stands them upright
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function disc(parent: Instance, name: string, y: number, height: number, diameter: number, color: Color3, material: Enum.Material, transparency: number?): Part
	return part(parent, name, Enum.PartType.Cylinder, Vector3.new(height, diameter, diameter), CFrame.new(0, y, 0) * UPRIGHT, color, material, transparency)
end

local function light(parent: Instance, color: Color3, brightness: number, range: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Parent = parent
	return l
end

-- Built around the origin; "Body" is the PrimaryPart. All parts start anchored.
function ThrowableFx.buildProp(kind: string): Model
	local m = Instance.new("Model")
	m.Name = "ShdThrowableProp_" .. kind
	local body: Part
	if kind == "AcidVial" then
		body = part(m, "Body", Enum.PartType.Ball, Vector3.one * 0.56, CFrame.identity, Color3.fromRGB(205, 255, 215), Enum.Material.Glass, 0.55)
		part(m, "Liquid", Enum.PartType.Ball, Vector3.one * 0.44, CFrame.new(0, -0.03, 0), ACID, Enum.Material.Neon, 0.1)
		disc(m, "Shoulder", 0.27, 0.08, 0.24, Color3.fromRGB(205, 255, 215), Enum.Material.Glass, 0.45)
		disc(m, "Neck", 0.36, 0.14, 0.15, Color3.fromRGB(205, 255, 215), Enum.Material.Glass, 0.4)
		disc(m, "Rim", 0.44, 0.04, 0.21, STEEL, Enum.Material.Metal)
		disc(m, "Cork", 0.51, 0.11, 0.15, Color3.fromRGB(124, 88, 54), Enum.Material.Wood)
		disc(m, "StrapMid", 0.0, 0.07, 0.585, DARK, Enum.Material.Fabric)
		disc(m, "StrapLow", -0.2, 0.04, 0.44, DARK, Enum.Material.Fabric)
		part(m, "Label", Enum.PartType.Block, Vector3.new(0.2, 0.16, 0.03), CFrame.new(0, 0.1, -0.275), Color3.fromRGB(240, 205, 40), Enum.Material.SmoothPlastic)
		part(m, "LabelMark", Enum.PartType.Block, Vector3.new(0.09, 0.09, 0.035), CFrame.new(0, 0.1, -0.278) * CFrame.Angles(0, 0, math.rad(45)), DARK, Enum.Material.SmoothPlastic)
		for i, offset in { Vector3.new(0.08, 0.06, -0.16), Vector3.new(-0.11, -0.08, -0.14), Vector3.new(0.02, -0.13, 0.15) } do
			part(m, "Bubble" .. i, Enum.PartType.Ball, Vector3.one * (0.05 + i * 0.015), CFrame.new(offset), Color3.fromRGB(235, 255, 190), Enum.Material.Neon, 0.2)
		end
		light(body, ACID, 1.4, 5)
	elseif kind == "ShockBomb" then
		body = part(m, "Body", Enum.PartType.Ball, Vector3.one * 0.4, CFrame.identity, SHOCK, Enum.Material.Neon)
		part(m, "Field", Enum.PartType.Ball, Vector3.one * 0.68, CFrame.identity, SHOCK, Enum.Material.ForceField)
		disc(m, "CapTop", 0.24, 0.1, 0.34, DARK, Enum.Material.DiamondPlate)
		disc(m, "CapBottom", -0.24, 0.1, 0.34, DARK, Enum.Material.DiamondPlate)
		disc(m, "Coil", 0.0, 0.05, 0.47, Color3.fromRGB(190, 112, 56), Enum.Material.Metal)
		for i = 1, 4 do
			local rot = CFrame.Angles(0, i * math.pi / 2, 0)
			part(m, "Strut" .. i, Enum.PartType.Block, Vector3.new(0.05, 0.56, 0.05), rot * CFrame.new(0, 0, 0.24), STEEL, Enum.Material.Metal)
		end
		disc(m, "Electrode", 0.35, 0.12, 0.07, SHOCK_HOT, Enum.Material.Neon)
		light(body, SHOCK, 2, 7)
	else
		body = disc(m, "Body", 0, 0.64, 0.38, Color3.fromRGB(76, 84, 96), Enum.Material.Metal)
		disc(m, "RimTop", 0.34, 0.05, 0.41, STEEL, Enum.Material.Metal)
		disc(m, "RimBottom", -0.34, 0.05, 0.41, STEEL, Enum.Material.Metal)
		disc(m, "Band", 0.06, 0.14, 0.4, AMBER, Enum.Material.SmoothPlastic)
		for i = 0, 2 do
			disc(m, "Grille" .. i, -0.11 - i * 0.07, 0.025, 0.395, DARK, Enum.Material.SmoothPlastic)
		end
		part(m, "Antenna", Enum.PartType.Block, Vector3.new(0.03, 0.3, 0.03), CFrame.new(0.1, 0.5, 0), DARK, Enum.Material.Metal)
		part(m, "AntennaTip", Enum.PartType.Ball, Vector3.one * 0.08, CFrame.new(0.1, 0.67, 0), Color3.fromRGB(255, 60, 40), Enum.Material.Neon)
		part(m, "Led", Enum.PartType.Ball, Vector3.one * 0.07, CFrame.new(0, 0.21, -0.19), Color3.fromRGB(255, 60, 40), Enum.Material.Neon)
		part(m, "PullTab", Enum.PartType.Block, Vector3.new(0.16, 0.025, 0.08), CFrame.new(-0.07, 0.385, 0), STEEL, Enum.Material.Metal)
	end
	m.PrimaryPart = body
	return m
end

function ThrowableFx.attachToHand(model: Model, hand: BasePart)
	local body = model.PrimaryPart
	if not body then
		return
	end
	model:PivotTo(hand.CFrame * CFrame.new(0, -0.22, -0.14) * body.CFrame.Rotation)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= body then
			local w = Instance.new("WeldConstraint")
			w.Part0 = body
			w.Part1 = child
			w.Parent = child
		end
	end
	local handWeld = Instance.new("WeldConstraint")
	handWeld.Part0 = hand
	handWeld.Part1 = body
	handWeld.Parent = body
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = false
		end
	end
end

local function fxFolder(lifetime: number): Folder
	local f = Instance.new("Folder")
	f.Name = "ShdThrowableFx"
	f.Parent = Workspace
	Debris:AddItem(f, lifetime)
	return f
end

local function tween(inst: Instance, sec: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(inst, TweenInfo.new(sec, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), goal):Play()
end

-- Jagged lightning between two points
local function bolt(parent: Instance, from: Vector3, to: Vector3, jitter: number, thickness: number, life: number)
	local steps = 6
	local prev = from
	for i = 1, steps do
		local nextPos = from:Lerp(to, i / steps)
		if i < steps then
			nextPos += rng:NextUnitVector() * jitter
		end
		local len = (nextPos - prev).Magnitude
		if len > 0.02 then
			local color = if rng:NextNumber() < 0.3 then SHOCK_HOT else SHOCK
			local seg = part(parent, "Arc", Enum.PartType.Block, Vector3.new(thickness, thickness, len), CFrame.lookAt((prev + nextPos) * 0.5, nextPos), color, Enum.Material.Neon, 0.05)
			Debris:AddItem(seg, life)
		end
		prev = nextPos
	end
end

-- Ring of segments that expands outward; jitter makes it crackle
local function pulseRing(parent: Instance, center: Vector3, endRadius: number, sec: number, color: Color3, jitter: number, thickness: number)
	local count = 40
	local segs: { Part } = {}
	for i = 1, count do
		segs[i] = part(parent, "Wave", Enum.PartType.Block, Vector3.new(thickness, thickness, 0.1), CFrame.new(center), color, Enum.Material.Neon, 0.1)
	end
	local elapsed = 0.0
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		local t = math.clamp(elapsed / sec, 0, 1)
		if t >= 1 or not parent.Parent then
			if conn then
				conn:Disconnect()
			end
			for _, s in segs do
				s:Destroy()
			end
			return
		end
		local r = math.max(0.3, endRadius * (1 - (1 - t) ^ 3))
		local points: { Vector3 } = {}
		for i = 1, count do
			local a = i / count * math.pi * 2
			local rr = r + rng:NextNumber(-jitter, jitter)
			points[i] = center + Vector3.new(math.cos(a) * rr, rng:NextNumber(0, jitter), math.sin(a) * rr)
		end
		for i, s in segs do
			local a, b = points[i], points[i % count + 1]
			s.Size = Vector3.new(thickness, thickness, math.max(0.05, (b - a).Magnitude))
			s.CFrame = CFrame.lookAt((a + b) * 0.5, b)
			s.Transparency = 0.1 + 0.9 * t * t
		end
	end)
end

local function burst(parent: Instance, pos: Vector3, texture: string, color: Color3, count: number, speed: number, size: number, life: number, emit: number)
	local anchor = part(parent, "Burst", Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(pos), color, Enum.Material.Neon, 1)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.LightEmission = emit
	e.Size = NumberSequence.new(size, 0)
	e.Transparency = NumberSequence.new(0.15, 1)
	e.Lifetime = NumberRange.new(life * 0.5, life)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Rate = 0
	e.Parent = anchor
	e:Emit(count)
end

local function humanoidTorsos(pos: Vector3, radius: number): { BasePart }
	local seen: { [Instance]: boolean } = {}
	local out: { BasePart } = {}
	for _, p in Workspace:GetPartBoundsInRadius(pos, radius) do
		local model = p:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and model:FindFirstChildOfClass("Humanoid") then
			seen[model] = true
			local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
			if torso and torso:IsA("BasePart") then
				table.insert(out, torso)
			end
		end
	end
	return out
end

function ThrowableFx.shockBlast(pos: Vector3, radius: number)
	SwordAudioClient.PlayShockBlast(pos)
	local f = fxFolder(4)
	local center = pos + Vector3.new(0, 1, 0)

	local core = part(f, "Core", Enum.PartType.Ball, Vector3.one, CFrame.new(center), SHOCK_HOT, Enum.Material.Neon)
	tween(core, 0.25, { Size = Vector3.one * 7, Transparency = 1 })
	local flash = light(core, SHOCK, 12, math.min(60, radius * 3))
	tween(flash, 0.7, { Brightness = 0 })

	for i, spec in { { 2.0, 0.45 }, { 1.5, 0.65 } } do
		local dome = part(f, "Field" .. i, Enum.PartType.Ball, Vector3.one * 2, CFrame.new(center), SHOCK, Enum.Material.ForceField)
		tween(dome, spec[2], { Size = Vector3.one * radius * spec[1], Transparency = 1 })
	end

	local ground = pos + Vector3.new(0, 0.35, 0)
	pulseRing(f, ground, radius, 0.5, SHOCK_HOT, 0.7, 0.34)
	task.delay(0.12, pulseRing, f, ground, radius * 0.85, 0.55, SHOCK, 1.0, 0.2)
	task.delay(0.26, pulseRing, f, ground + Vector3.new(0, 1.2, 0), radius * 0.65, 0.5, SHOCK, 0.8, 0.14)

	burst(f, center, "rbxasset://textures/particles/sparkles_main.dds", SHOCK_HOT, 90, 48, 0.55, 0.9, 1)

	if ((Workspace.CurrentCamera :: Camera).CFrame.Position - pos).Magnitude < radius * 2.5 then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Brightness = 0.3
		cc.Saturation = -0.5
		cc.TintColor = Color3.fromRGB(190, 225, 255)
		cc.Parent = Lighting
		tween(cc, 0.45, { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
		Debris:AddItem(cc, 0.5)
	end

	task.spawn(function()
		-- Discharge arcs radiating from the core
		for wave = 1, 5 do
			for i = 1, 9 do
				local a = i / 9 * math.pi * 2 + rng:NextNumber(-0.35, 0.35)
				local reach = radius * math.min(1, 0.3 + wave * 0.16)
				local tip = pos + Vector3.new(math.cos(a) * reach, rng:NextNumber(0.2, 1.4), math.sin(a) * reach)
				bolt(f, center, tip, 1.3, 0.16, 0.09)
			end
			task.wait(0.07)
		end
		-- Residual charge crawling over the ground and anyone caught in the field
		local targets = humanoidTorsos(pos, radius)
		for step = 1, 16 do
			local fade = 1 - step / 20
			for _ = 1, 4 do
				local a = rng:NextNumber(0, math.pi * 2)
				local from = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(1, radius * 0.9)
				bolt(f, from, from + Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(0, 0.8), rng:NextNumber(-3, 3)), 0.5, 0.1 * fade, 0.08)
			end
			for _, torso in targets do
				if torso.Parent then
					local reach = torso.Size.Magnitude * 0.6
					bolt(f, torso.Position + rng:NextUnitVector() * reach, torso.Position + rng:NextUnitVector() * reach, 0.45, 0.09, 0.08)
				end
			end
			task.wait(0.1)
		end
	end)
end

local function groundBelow(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -20, 0), params)
	return if hit then hit.Position else pos
end

function ThrowableFx.acidImpact(pos: Vector3, poolRadius: number, poolSec: number)
	SwordAudioClient.PlayAcidShatter(pos)
	local f = fxFolder(poolSec + 2)

	-- Flying glass shards and droplets
	local bits: { { Part: Part, Vel: Vector3 } } = {}
	for i = 1, 26 do
		local glass = i <= 10
		local size = if glass then Vector3.new(0.22, 0.04, 0.14) else Vector3.one * rng:NextNumber(0.12, 0.28)
		local p = part(f, if glass then "Shard" else "Droplet", if glass then Enum.PartType.Block else Enum.PartType.Ball, size, CFrame.new(pos + Vector3.new(0, 0.4, 0)), if glass then Color3.fromRGB(205, 255, 215) else ACID, if glass then Enum.Material.Glass else Enum.Material.Neon, if glass then 0.3 else 0.1)
		local a = rng:NextNumber(0, math.pi * 2)
		local out = rng:NextNumber(6, 20)
		table.insert(bits, { Part = p, Vel = Vector3.new(math.cos(a) * out, rng:NextNumber(10, 26), math.sin(a) * out) })
	end
	local elapsed = 0.0
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		if elapsed > 0.8 or not f.Parent then
			if conn then
				conn:Disconnect()
			end
			for _, b in bits do
				b.Part:Destroy()
			end
			return
		end
		for _, b in bits do
			b.Vel += Vector3.new(0, -64 * dt, 0)
			local nextPos = b.Part.Position + b.Vel * dt
			if nextPos.Y < pos.Y + 0.05 then
				nextPos = Vector3.new(nextPos.X, pos.Y + 0.05, nextPos.Z)
				b.Vel = Vector3.zero
			end
			b.Part.CFrame = CFrame.new(nextPos) * CFrame.Angles(elapsed * 14, elapsed * 9, 0)
		end
	end)

	local flash = part(f, "Flash", Enum.PartType.Ball, Vector3.one, CFrame.new(pos), Color3.fromRGB(235, 255, 160), Enum.Material.Neon, 0.1)
	tween(flash, 0.3, { Size = Vector3.one * 5, Transparency = 1 })
	burst(f, pos + Vector3.new(0, 0.6, 0), "rbxasset://textures/particles/smoke_main.dds", Color3.fromRGB(150, 220, 90), 30, 14, 3.2, 1.8, 0.35)

	local surfacePoint = AcidPoolFx.spawn(f, pos, poolRadius, poolSec)
	local glow = part(f, "Glow", Enum.PartType.Ball, Vector3.one * 0.2, CFrame.new(pos + Vector3.new(0, 1.5, 0)), ACID, Enum.Material.Neon, 1)
	tween(light(glow, ACID, 1.4, poolRadius * 1.8), poolSec, { Brightness = 0 }, Enum.EasingStyle.Linear)

	local sizzleVar = SoundVariants.Pick(SoundAssets.Ids.AcidSizzle)
	local sizzle = Instance.new("Sound")
	sizzle.Name = "AcidPoolSizzle"
	sizzle.SoundId = if sizzleVar then sizzleVar.Id else SoundAssets.Ids.AcidSizzle
	sizzle.Volume = 0.35 * (if sizzleVar then sizzleVar.Gain else 1.0)
	sizzle.Looped = true
	sizzle.RollOffMode = Enum.RollOffMode.InverseTapered
	sizzle.RollOffMinDistance = 6
	sizzle.RollOffMaxDistance = 45
	sizzle.SoundGroup = SwordAudioClient.GetBus("SG_Weapons")
	sizzle.Parent = glow
	local sizzleSeek = if sizzleVar then sizzleVar.Seek else 0.0
	if sizzleSeek > 0.0 and not sizzle.IsLoaded then
		sizzle.TimePosition = 0.0
		sizzle.Loaded:Once(function()
			if sizzle.Parent then
				sizzle.TimePosition = sizzleSeek
			end
		end)
	else
		sizzle.TimePosition = sizzleSeek
	end
	sizzle:Play()
	local fadeStart = math.max(0.0, poolSec - 1.0)
	local fadeDur = math.min(1.0, math.max(0.05, poolSec))
	task.delay(fadeStart, function()
		if sizzle.Parent then
			local tw = TweenService:Create(sizzle, TweenInfo.new(fadeDur, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), { Volume = 0 })
			tw.Completed:Connect(function()
				if sizzle.Parent and sizzle.IsPlaying then
					sizzle:Stop()
				end
			end)
			tw:Play()
		end
	end)

	-- Bubbles that swell on the liquid and pop, plus rising fumes
	task.spawn(function()
		local stopAt = os.clock() + poolSec - 1.2
		local tick = 0
		while f.Parent and os.clock() < stopAt do
			local bubble = part(f, "Bubble", Enum.PartType.Ball, Vector3.one * 0.1, CFrame.new(surfacePoint()), Color3.fromRGB(150, 240, 60), Enum.Material.SmoothPlastic, 0.15)
			bubble.Reflectance = 0.25
			local sec = rng:NextNumber(0.35, 0.8)
			tween(bubble, sec, { Size = Vector3.one * rng:NextNumber(0.3, 0.95) }, Enum.EasingStyle.Sine)
			Debris:AddItem(bubble, sec)
			tick += 1
			if tick % 4 == 0 then
				burst(f, surfacePoint(), "rbxasset://textures/particles/smoke_main.dds", Color3.fromRGB(128, 190, 80), 1, 2, 1.8, 1.6, 0.2)
			end
			task.wait(0.07)
		end
	end)
end

function ThrowableFx.decoyBeacon(pos: Vector3)
	local durationSec = 6.0
	local f = fxFolder(durationSec + 1)
	local ground = groundBelow(pos)
	local can = ThrowableFx.buildProp("DecoyCan")
	can:PivotTo(CFrame.new(ground + Vector3.new(0, 0.37, 0)) * (can.PrimaryPart :: BasePart).CFrame.Rotation)
	can.Parent = f
	local led = can:FindFirstChild("Led") :: BasePart
	local tip = can:FindFirstChild("AntennaTip") :: BasePart
	local glow = light(tip, AMBER, 0, 14)

	task.spawn(function()
		local pulse = 0
		local stopAt = os.clock() + durationSec
		while f.Parent and os.clock() < stopAt do
			pulse += 1
			SwordAudioClient.PlayDecoyPing(tip.Position, (pulse % 2) == 1)
			led.Color = AMBER
			tip.Color = AMBER
			glow.Brightness = 4
			tween(glow, 0.5, { Brightness = 0 })
			-- Sound waves: ground ring plus a smaller one at antenna height
			pulseRing(f, ground + Vector3.new(0, 0.15, 0), 14, 0.7, AMBER, 0.12, 0.14)
			task.delay(0.1, pulseRing, f, tip.Position, 3.5, 0.45, AMBER, 0.2, 0.07)
			burst(f, tip.Position, "rbxasset://textures/particles/sparkles_main.dds", AMBER, 6, 8, 0.25, 0.5, 1)
			task.wait(0.35)
			led.Color = Color3.fromRGB(255, 60, 40)
			tip.Color = Color3.fromRGB(255, 60, 40)
			task.wait(0.4)
		end
		f:Destroy()
	end)
end

return ThrowableFx
