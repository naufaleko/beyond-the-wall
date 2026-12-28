--!strict
-- Standalone Duel clash sparks, flesh hit flashes, riposte lances, and directional slash arcs.
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function getVfxFolder(): Instance
	local f = Workspace:FindFirstChild("WeaponVFX")
	if not f then
		local folder = Instance.new("Folder")
		folder.Name = "WeaponVFX"
		folder.Parent = Workspace
		return folder
	end
	return f
end

local function animate(duration: number, fn: (number) -> ())
	local elapsed = 0
	local conn: RBXScriptConnection
	fn(0)
	conn = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local u = math.min(1, elapsed / duration)
		fn(u)
		if u >= 1 then
			conn:Disconnect()
		end
	end)
end

local function easeOut(u: number, power: number): number
	return 1 - (1 - u) ^ power
end

local function newHolder(name: string, cf: CFrame, lifetime: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.05, 0.05, 0.05)
	p.CFrame = cf
	p.Parent = getVfxFolder()
	Debris:AddItem(p, lifetime)
	return p
end

local function newAttachment(parent: Instance): Attachment
	local a = Instance.new("Attachment")
	a.Parent = parent
	return a
end

local function newBeam(parent: Instance, a0: Attachment, a1: Attachment, color: Color3, brightness: number): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(color)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Brightness = brightness
	b.Transparency = NumberSequence.new(1)
	b.Parent = parent
	return b
end

local function newStreak(holder: Part, color: Color3, brightness: number)
	local a0, a1 = newAttachment(holder), newAttachment(holder)
	local beam = newBeam(holder, a0, a1, color, brightness)
	beam.FaceCamera = true
	return function(from: Vector3, to: Vector3, w0: number, w1: number, alpha: number)
		a0.Position = from
		a1.Position = to
		beam.Width0 = w0
		beam.Width1 = w1
		beam.Transparency = NumberSequence.new(math.clamp(alpha, 0, 1))
	end
end

-- Busur mulus di bidang XZ lokal `frame`, tersusun dari Beam bezier.
local function newRibbon(holder: Part, segments: number, color: Color3, brightness: number)
	local atts: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 1, segments + 1 do
		atts[i] = newAttachment(holder)
	end
	for i = 1, segments do
		beams[i] = newBeam(holder, atts[i], atts[i + 1], color, brightness)
	end
	return function(frame: CFrame, radius: number, startAngle: number, sweep: number, width: (number) -> number, alpha: (number) -> number)
		local sign = if sweep < 0 then -1 else 1
		local handle = 4 / 3 * math.tan(math.abs(sweep) / segments / 4)
		local radii: { number } = {}
		local widths: { number } = {}
		for i = 1, segments + 1 do
			local x = (i - 1) / segments
			local a = startAngle + sweep * x
			widths[i] = math.max(0, width(x))
			radii[i] = math.max(0.05, radius - widths[i] * 0.5)
			local radial = frame:VectorToWorldSpace(Vector3.new(-math.sin(a), 0, -math.cos(a)))
			local tangent = frame:VectorToWorldSpace(Vector3.new(-math.cos(a), 0, math.sin(a))) * sign
			atts[i].CFrame = CFrame.fromMatrix(frame.Position + radial * radii[i], tangent, radial)
		end
		for i, beam in beams do
			beam.Width0 = widths[i]
			beam.Width1 = widths[i + 1]
			beam.CurveSize0 = handle * radii[i]
			beam.CurveSize1 = handle * radii[i + 1]
			beam.Transparency = NumberSequence.new(
				math.clamp(alpha((i - 1) / segments), 0, 1),
				math.clamp(alpha(i / segments), 0, 1)
			)
		end
	end
end

local function shockRing(cf: CFrame, r1: number, width: number, color: Color3, duration: number)
	local holder = newHolder("DuelShockRing", cf, duration + 0.1)
	local draw = newRibbon(holder, 10, color, 5)
	animate(duration, function(u)
		local w = width * (1 - u) + 0.03
		draw(CFrame.identity, 0.2 + r1 * easeOut(u, 4), 0, math.pi * 2, function()
			return w
		end, function()
			return u * u
		end)
	end)
end

local function sparkBurst(parent: Instance, color: ColorSequence, count: number, speed: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = color
	e.Size = NumberSequence.new(size, 0)
	e.Transparency = NumberSequence.new(0, 1)
	e.Lifetime = NumberRange.new(0.12, 0.34)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 6
	e.Acceleration = Vector3.new(0, -34, 0)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 6
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Squash = NumberSequence.new(1.8, 0.4)
	e.Rate = 0
	e.Parent = parent
	e:Emit(count)
end

local function flashLight(parent: Instance, color: Color3, brightness: number, range: number, duration: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Parent = parent
	TweenService:Create(l, TweenInfo.new(duration), { Brightness = 0 }):Play()
end

local function starBurst(holder: Part, color: Color3, count: number, length: number, width: number, duration: number)
	for i = 1, count do
		local dir = Random.new():NextUnitVector()
		local len = length * (0.55 + math.random() * 0.75)
		local draw = newStreak(holder, color, 7)
		animate(duration, function(u)
			draw(dir * len * u * u, dir * len * easeOut(u, 4), width * (1 - u), 0, u * u)
		end)
	end
end

local function spawnClashSparks(pos: Vector3, isParry: boolean, hotColor: Color3?, warmColor: Color3?)
	local hot = hotColor or (if isParry then Color3.fromRGB(255, 244, 204) else Color3.fromRGB(245, 186, 84))
	local warm = warmColor or (if isParry then Color3.fromRGB(255, 196, 72) else Color3.fromRGB(230, 126, 40))
	local holder = newHolder(if isParry then "DuelParryBurst" else "DuelBlockClash", CFrame.new(pos), 0.7)

	sparkBurst(newAttachment(holder), ColorSequence.new(hot, warm), if isParry then 34 else 18, if isParry then 55 else 36, if isParry then 0.55 else 0.4)
	starBurst(holder, hot, if isParry then 8 else 4, if isParry then 3.8 else 2.0, if isParry then 0.34 else 0.22, 0.16)
	flashLight(holder, warm, if isParry then 8 else 4, if isParry then 18 else 10, 0.22)

	local camera = Workspace.CurrentCamera
	local facing = if camera then CFrame.lookAt(pos, camera.CFrame.Position) else CFrame.new(pos)
	facing *= CFrame.Angles(math.pi / 2, 0, 0)
	shockRing(facing, if isParry then 3.2 else 1.6, if isParry then 0.6 else 0.3, hot, 0.2)

	if isParry then
		-- garis anamorfik + cincin kedua supaya parry terasa beda dari block
		local flare = newStreak(holder, hot, 8)
		local right = if camera then holder.CFrame:VectorToObjectSpace(camera.CFrame.RightVector) else Vector3.xAxis
		animate(0.22, function(u)
			local half = right * (1.5 + 4 * easeOut(u, 4))
			flare(-half, half, 0.02, 0.02 + 0.3 * (1 - u), u)
		end)
		task.delay(0.05, function()
			shockRing(facing, 4.8, 0.25, warm, 0.26)
		end)
	end
end

local function spawnFleshImpactVfx(pos: Vector3, isHeavy: boolean, isStrong: boolean)
	local bright = if isStrong then Color3.fromRGB(238, 62, 54) else Color3.fromRGB(186, 26, 30)
	local dark = Color3.fromRGB(110, 6, 10)
	local power = if isStrong then 1.45 elseif isHeavy then 1.2 else 1
	local holder = newHolder("DuelFleshCutFlash", CFrame.new(pos), 0.8)

	-- garis sayatan dua lapis
	local yaw = math.random() * math.pi
	local tilt = math.rad(if isHeavy then 38 else -28)
	local axis = (CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, tilt)).RightVector
	local outer = newStreak(holder, bright, 3)
	local inner = newStreak(holder, Color3.fromRGB(255, 196, 180), 5)
	animate(0.16, function(u)
		local half = axis * (0.5 + 1.3 * easeOut(u, 4)) * power
		local thin = 1 - u
		outer(-half, Vector3.zero, 0, 0.45 * power * thin, u)
		inner(half, Vector3.zero, 0, 0.45 * power * thin, u)
	end)

	local att = newAttachment(holder)
	local mist = Instance.new("ParticleEmitter")
	mist.Texture = SMOKE
	mist.Color = ColorSequence.new(bright, dark)
	mist.Size = NumberSequence.new(0.5 * power, 2.0 * power)
	mist.Transparency = NumberSequence.new(0.35, 1)
	mist.Lifetime = NumberRange.new(0.18, 0.36)
	mist.Speed = NumberRange.new(2, 7)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Rotation = NumberRange.new(0, 360)
	mist.Drag = 5
	mist.Rate = 0
	mist.Parent = att
	mist:Emit(math.floor(6 * power))

	local drops = Instance.new("ParticleEmitter")
	drops.Texture = SMOKE
	drops.Color = ColorSequence.new(dark)
	drops.Size = NumberSequence.new(0.24 * power, 0.05)
	drops.Transparency = NumberSequence.new(0, 0.6)
	drops.Lifetime = NumberRange.new(0.25, 0.5)
	drops.Speed = NumberRange.new(10 * power, 24 * power)
	drops.SpreadAngle = Vector2.new(180, 180)
	drops.Acceleration = Vector3.new(0, -60, 0)
	drops.Drag = 2
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Squash = NumberSequence.new(1.5, 0.5)
	drops.Rate = 0
	drops.Parent = att
	drops:Emit(math.floor(14 * power))
end

local function sweepArc(cf: CFrame, frame: CFrame, radius: number, span: number, dir: number, width: number, color: Color3, duration: number)
	local holder = newHolder("DuelBladeSlashVfx", cf, duration + 0.1)
	local core = color:Lerp(Color3.new(1, 1, 1), 0.7)
	local layers = {
		{ draw = newRibbon(holder, 8, color, 2), r = 1.08, w = 2.0, base = 0.72 },
		{ draw = newRibbon(holder, 8, color, 4), r = 1.0, w = 1.0, base = 0.15 },
		{ draw = newRibbon(holder, 8, core, 7), r = 1.015, w = 0.25, base = 0.0 },
	}
	animate(duration, function(u)
		local head = easeOut(math.min(1, u / 0.45), 3)
		local tail = math.clamp((u - 0.15) / 0.85, 0, 1) ^ 1.6
		local start = -dir * span * 0.5 + dir * span * tail
		local sweep = dir * span * math.max(0.001, head - tail)
		local fade = math.clamp((u - 0.55) / 0.45, 0, 1)
		for _, layer in layers do
			layer.draw(frame, radius * layer.r, start, sweep, function(x)
				return width * layer.w * math.sin(math.pi * x ^ 1.7) * (1 - fade * 0.6)
			end, function(x)
				local a = layer.base + (1 - layer.base) * (1 - x) ^ 2
				return a + (1 - a) * fade
			end)
		end
	end)
end

local function spawnRiposteSlashFlash(rootPart: BasePart, dir: string, isHeavy: boolean)
	local gold = Color3.fromRGB(255, 196, 72)
	local hot = Color3.fromRGB(255, 244, 204)

	if isHeavy then
		local rollDeg = if dir == "Left" then 28 elseif dir == "Right" then -28 else 88
		local sweepDir = if dir == "Left" then -1 else 1
		sweepArc(rootPart.CFrame * CFrame.new(0, 0.5, -0.5), CFrame.Angles(0, 0, math.rad(rollDeg)), 5.4, math.rad(150), sweepDir, 2.0, gold, 0.28)
		shockRing(rootPart.CFrame * CFrame.new(0, 0.5, -3.4) * CFrame.Angles(math.pi / 2, 0, 0), 3.0, 0.45, hot, 0.22)
		return
	end

	local holder = newHolder("DuelRiposteArc", rootPart.CFrame * CFrame.new(0.2, 0.55, -1.4), 0.5)
	local lance = newStreak(holder, gold, 4)
	local core = newStreak(holder, hot, 8)
	animate(0.24, function(u)
		local tip = Vector3.new(0, 0, -5.8 * easeOut(math.min(1, u / 0.4), 4))
		local tail = Vector3.new(0, 0, -5.8 * u * u)
		lance(tail, tip, 0.05, 0.9 * (1 - u), 0.25 + 0.75 * u)
		core(tail, tip, 0.02, 0.3 * (1 - u), u * u)
	end)
	for i = 1, 2 do
		shockRing(rootPart.CFrame * CFrame.new(0.2, 0.55, -1.8 - i * 1.5) * CFrame.Angles(math.pi / 2, 0, 0), 1.9 - i * 0.4, 0.3, if i == 1 then hot else gold, 0.2)
	end
	flashLight(holder, gold, 4, 12, 0.2)
end

local function spawnDuelSlashArc(rootPart: BasePart, dir: string, isHeavy: boolean, comboStep: number?)
	local look = rootPart.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 1e-4 then flat.Unit else Vector3.new(0, 0, -1)
	local origin = rootPart.Position + Vector3.new(0, 0.55, 0)
	local cf = CFrame.lookAt(origin, origin + forward)

	local frame: CFrame
	local sweepDir = 1
	local span = math.rad(if isHeavy then 160 else 135)
	if dir == "Top" then
		frame = CFrame.Angles(0, 0, math.rad(if comboStep == 2 then 76 else 88))
	elseif dir == "Left" then
		frame = CFrame.Angles(0, 0, math.rad(-21))
		sweepDir = -1
	else
		frame = CFrame.Angles(0, 0, math.rad(23))
	end

	local strong = isHeavy or (comboStep or 1) >= 3
	local color = if strong then Color3.fromRGB(242, 168, 56) else Color3.fromRGB(190, 214, 245)
	sweepArc(cf, frame, if strong then 6.0 else 5.0, span, sweepDir, if strong then 1.9 else 1.35, color, if strong then 0.28 else 0.22)
end

return {
	spawnClashSparks = spawnClashSparks,
	spawnFleshImpactVfx = spawnFleshImpactVfx,
	spawnRiposteSlashFlash = spawnRiposteSlashFlash,
	spawnDuelSlashArc = spawnDuelSlashArc,
}

