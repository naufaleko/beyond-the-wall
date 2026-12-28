--!strict
-- Shared VFX folder, camera shake loop, trail toggle, part builder, and ground material cloning helpers.
local Debris = game:GetService('Debris')
local Lighting = game:GetService('Lighting')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')

local Primitives = {}

local vfxFolder = workspace:FindFirstChild('WeaponVFX')
if not vfxFolder then
	vfxFolder = Instance.new('Folder')
	vfxFolder.Name = 'WeaponVFX'
	vfxFolder.Parent = workspace
end
Primitives.vfxFolder = vfxFolder

local shakeAmp = 0
local shakeTime = 0
local shakeBound = false
local kickOffset = Vector3.zero
local fovPunch = 0
local fovApplied = 0
local fovWritten = nil

local function ensureShakeLoop()
	if shakeBound then return end
	shakeBound = true
	RunService:BindToRenderStep('WeaponVFXShake', Enum.RenderPriority.Camera.Value + 1, function(dt)
		local cam = workspace.CurrentCamera
		if not cam then return end

		-- FOV punch is additive, so a camera script that rewrites FOV each frame stays in charge.
		fovPunch *= math.exp(-11 * dt)
		if fovPunch < 0.05 then fovPunch = 0 end
		if fovPunch > 0 or fovApplied ~= 0 then
			local base = cam.FieldOfView
			if fovWritten and math.abs(base - fovWritten) < 1e-3 then
				base -= fovApplied
			end
			cam.FieldOfView = base - fovPunch
			fovWritten = cam.FieldOfView
			fovApplied = -fovPunch
		end

		kickOffset *= math.exp(-14 * dt)
		if shakeAmp <= 0.004 then
			shakeAmp = 0
		end
		if shakeAmp == 0 and kickOffset.Magnitude < 0.005 then
			return
		end
		shakeTime += dt * 30
		shakeAmp *= math.exp(-8 * dt)
		local ox = math.noise(shakeTime, 0.37) * 2.0 * shakeAmp
		local oy = math.noise(shakeTime, 7.91) * 2.0 * shakeAmp
		local rz = math.noise(shakeTime, 13.53) * 0.09 * shakeAmp
		local localKick = cam.CFrame:VectorToObjectSpace(kickOffset)
		cam.CFrame = cam.CFrame * CFrame.new(localKick + Vector3.new(ox, oy, 0)) * CFrame.Angles(0, 0, rz)
	end)
end

function Primitives.addShake(amount)
	shakeAmp = math.min(1.6, shakeAmp + (amount or 0.4))
	ensureShakeLoop()
end

-- Short shove of the camera along the blow plus a quick zoom-in.
function Primitives.addKick(worldDir, strength)
	local s = math.clamp(strength or 0.4, 0, 1.4)
	if worldDir and worldDir.Magnitude > 0.01 then
		kickOffset = worldDir.Unit * (0.55 * s)
	end
	fovPunch = math.max(fovPunch, 7 * s)
	ensureShakeLoop()
end

function Primitives.setTrailsEnabled(tool, enabled)
	if not tool then return end
	for _, desc in tool:GetDescendants() do
		if desc:IsA('Trail') and (desc.Name == 'SwooshOuter' or desc.Name == 'SwooshInner') then
			desc.Enabled = enabled
			if enabled then
				desc.Lifetime = math.max(desc.Lifetime, 0.24)
				desc.LightEmission = 1
				desc.Brightness = math.max(desc.Brightness, 4)
			end
		end
	end
end

local function makeVFXPart(size, cf, color, material, shape, transparency, className)
	local p = Instance.new(className or 'Part')
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Neon
	if shape and p:IsA('Part') then p.Shape = shape end
	p.Transparency = transparency or 0
	p.Parent = vfxFolder
	return p
end

local function orthonormalFrameFromNormal(pos, normal, fwdHint)
	local up = if normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local fwd = fwdHint or Vector3.new(0, 0, -1)
	local right = fwd:Cross(up)
	if right.Magnitude < 0.01 then
		right = Vector3.xAxis:Cross(up)
	end
	right = right.Unit
	local realFwd = up:Cross(right).Unit
	return CFrame.fromMatrix(pos, right, up, -realFwd)
end

-- Clone exact floor surface styling (material, variant, color, and Texture children) onto slabs/rubble.
local function gatherGroundTextures(hitInst)
	local texList = {}
	if hitInst and hitInst:IsA('BasePart') then
		for _, ch in hitInst:GetChildren() do
			if ch:IsA('Texture') then
				table.insert(texList, ch)
			end
		end
	end
	return texList
end

local function applyGroundStyle(part, groundMat, groundCol, matVariant, reflectance, texList, darken, includeSides)
	local mat = groundMat or Enum.Material.Slate
	local col = groundCol or Color3.fromRGB(110, 110, 114)
	if darken and darken > 0 then
		col = col:Lerp(Color3.fromRGB(22, 24, 28), darken)
	end
	part.Material = mat
	part.Color = col
	if matVariant and matVariant ~= '' then
		part.MaterialVariant = matVariant
	end
	part.Reflectance = reflectance or 0
	if texList and #texList > 0 then
		local faces = if includeSides then { Enum.NormalId.Top, Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } else { Enum.NormalId.Top }
		local uOff = math.random() * 8
		local vOff = math.random() * 8
		for _, src in texList do
			for _, face in faces do
				local t = Instance.new('Texture')
				t.Texture = src.Texture
				t.Color3 = src.Color3
				t.StudsPerTileU = src.StudsPerTileU
				t.StudsPerTileV = src.StudsPerTileV
				t.Transparency = if face == Enum.NormalId.Top then src.Transparency else math.min(0.92, src.Transparency + 0.08)
				t.OffsetStudsU = uOff
				t.OffsetStudsV = vOff
				t.Face = face
				t.Parent = part
			end
		end
	end
end

-- ===== Toolkit animasi =====

-- Panggil fn(u, dt) tiap frame dengan u dari 0 sampai 1, lalu onDone.
function Primitives.animate(duration, fn, onDone)
	local elapsed = 0
	local conn
	fn(0, 0)
	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		local u = math.min(1, elapsed / duration)
		fn(u, dt)
		if u >= 1 then
			conn:Disconnect()
			if onDone then onDone() end
		end
	end)
end

function Primitives.easeOut(u, power)
	return 1 - (1 - u) ^ (power or 3)
end

-- Part tak terlihat sebagai induk attachment/beam. Semua posisi anak bersifat lokal.
function Primitives.newHolder(cf, lifetime)
	local holder = makeVFXPart(Vector3.new(0.05, 0.05, 0.05), cf, Color3.new(), Enum.Material.SmoothPlastic, nil, 1)
	holder.Name = 'VFXHolder'
	Debris:AddItem(holder, lifetime)
	return holder
end

local function newBeam(holder, a0, a1, color, brightness)
	local beam = Instance.new('Beam')
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(color)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = brightness or 3
	beam.Segments = 10
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = holder
	return beam
end

local function newAttachment(holder, pos)
	local att = Instance.new('Attachment')
	att.Position = pos or Vector3.zero
	att.Parent = holder
	return att
end

-- Garis cahaya lurus yang selalu menghadap kamera. set(dari, ke, lebarAwal, lebarAkhir, transparansi)
function Primitives.newStreak(holder, color, brightness)
	local a0, a1 = newAttachment(holder), newAttachment(holder)
	local beam = newBeam(holder, a0, a1, color, brightness)
	beam.FaceCamera = true
	return function(from, to, w0, w1, alpha)
		a0.Position, a1.Position = from, to
		beam.Width0, beam.Width1 = w0, w1
		beam.Transparency = NumberSequence.new(math.clamp(alpha, 0, 1))
	end
end

-- Busur/cincin mulus dari Beam bezier.
-- draw(frame, radius, sudutAwal, sweep, widthFn(x), alphaFn(x)) dengan x = 0..1 sepanjang busur.
function Primitives.newRibbon(holder, segments, color, brightness)
	local atts, beams = {}, {}
	for i = 1, segments + 1 do
		atts[i] = newAttachment(holder)
	end
	for i = 1, segments do
		beams[i] = newBeam(holder, atts[i], atts[i + 1], color, brightness)
		beams[i].FaceCamera = false
	end
	return function(frame, radius, startAngle, sweep, widthFn, alphaFn)
		local sign = if sweep < 0 then -1 else 1
		local handle = 4 / 3 * math.tan(math.abs(sweep) / segments / 4)
		local radii, widths = {}, {}
		for i = 1, segments + 1 do
			local x = (i - 1) / segments
			local a = startAngle + sweep * x
			widths[i] = math.max(0, widthFn(x))
			radii[i] = math.max(0.05, radius - widths[i] * 0.5) -- tepi luar tetap bulat
			local radial = frame:VectorToWorldSpace(Vector3.new(-math.sin(a), 0, -math.cos(a)))
			local tangent = frame:VectorToWorldSpace(Vector3.new(-math.cos(a), 0, math.sin(a))) * sign
			atts[i].CFrame = CFrame.fromMatrix(frame.Position + radial * radii[i], tangent, radial)
		end
		for i = 1, segments do
			local beam = beams[i]
			beam.Width0, beam.Width1 = widths[i], widths[i + 1]
			beam.CurveSize0, beam.CurveSize1 = handle * radii[i], handle * radii[i + 1]
			beam.Transparency = NumberSequence.new(
				math.clamp(alphaFn((i - 1) / segments), 0, 1),
				math.clamp(alphaFn(i / segments), 0, 1)
			)
		end
	end
end

-- Sabetan bulan sabit 3 lapis (glow, badan, tepi panas) yang menyapu lalu ekornya menyusul.
-- opts: frame, radius, span (radian), dir (1/-1), width, color, core, duration, travel (Vector3 lokal holder)
function Primitives.slashArc(holderCF, opts)
	local duration = opts.duration or 0.3
	local holder = Primitives.newHolder(holderCF, duration + 0.6)
	local frame = opts.frame or CFrame.identity
	local radius, width = opts.radius, opts.width
	local dir = opts.dir or 1
	local span = opts.span

	local glow = Primitives.newRibbon(holder, 9, opts.color, 2)
	local body = Primitives.newRibbon(holder, 9, opts.color, 4)
	local edge = Primitives.newRibbon(holder, 9, opts.core, 7)

	local tipAtt = newAttachment(holder)
	local embers = Primitives.newEmitter(tipAtt, {
		color = ColorSequence.new(opts.core, opts.color),
		size = NumberSequence.new(0.28, 0),
		lifetime = NumberRange.new(0.15, 0.35),
		speed = NumberRange.new(2, 9),
		spread = Vector2.new(180, 180),
		drag = 5,
	})
	embers.Rate = 90

	Primitives.animate(duration, function(u)
		local head = Primitives.easeOut(math.min(1, u / 0.45), 3)
		local tail = math.clamp((u - 0.15) / 0.85, 0, 1) ^ 1.6
		local visible = math.max(0.001, head - tail)
		local a0 = -dir * span * 0.5 + dir * span * tail
		local sweep = dir * span * visible
		local fade = math.clamp((u - 0.55) / 0.45, 0, 1)
		local travel = (opts.travel or Vector3.zero) * Primitives.easeOut(u, 2)
		local f = CFrame.new(travel) * frame

		local function profile(x) -- paling tebal dekat ujung depan
			return math.sin(math.pi * x ^ 1.7)
		end
		local function layer(draw, r, w, base)
			draw(f, r, a0, sweep, function(x)
				return w * profile(x) * (1 - fade * 0.6)
			end, function(x)
				local alpha = base + (1 - base) * (1 - x) ^ 2
				return alpha + (1 - alpha) * fade
			end)
		end
		layer(glow, radius * 1.1, width * 2.1, 0.72)
		layer(body, radius, width, 0.12)
		layer(edge, radius * 1.015, width * 0.28, 0)

		local a = a0 + sweep
		tipAtt.Position = f * Vector3.new(-math.sin(a) * radius, 0, -math.cos(a) * radius)
		if u > 0.5 then embers.Rate = 0 end
	end)
end

-- Cincin kejut yang mengembang. Sumbu Y lokal frame = normal cincin.
function Primitives.shockRing(cf, r0, r1, width, color, duration, brightness)
	local holder = Primitives.newHolder(cf, duration + 0.1)
	local draw = Primitives.newRibbon(holder, 12, color, brightness or 4)
	Primitives.animate(duration, function(u)
		local e = Primitives.easeOut(u, 4)
		local w = width * (1 - u) + 0.05
		draw(CFrame.identity, r0 + (r1 - r0) * e, 0, math.pi * 2, function()
			return w
		end, function()
			return u * u
		end)
	end)
end

-- ParticleEmitter dengan default yang masuk akal. streak = true bikin percikan memanjang searah gerak.
function Primitives.newEmitter(parent, o)
	local e = Instance.new('ParticleEmitter')
	e.Texture = o.texture or 'rbxasset://textures/particles/sparkles_main.dds'
	e.Color = o.color
	e.Size = o.size
	e.Transparency = o.transparency or NumberSequence.new(0, 1)
	e.Lifetime = o.lifetime
	e.Speed = o.speed
	e.SpreadAngle = o.spread or Vector2.new(180, 180)
	e.Drag = o.drag or 3
	e.Acceleration = o.accel or Vector3.zero
	e.LightEmission = o.emission or 1
	e.LightInfluence = o.influence or 0
	e.Brightness = o.brightness or 4
	e.Rotation = NumberRange.new(0, 360)
	if o.streak then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rotation = NumberRange.new(0)
		e.Squash = NumberSequence.new(1.8, 0.4)
	end
	e.Rate = 0
	e.Parent = parent
	return e
end

function Primitives.flashLight(parent, color, brightness, range, duration)
	local light = Instance.new('PointLight')
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Parent = parent
	TweenService:Create(light, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	Debris:AddItem(light, duration)
end

-- Kilatan layar singkat, melemah sesuai jarak kamera. Hanya berefek di client.
function Primitives.screenFlash(pos, color, strength, maxDist)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local falloff = 1 - math.clamp((cam.CFrame.Position - pos).Magnitude / (maxDist or 60), 0, 1)
	if falloff <= 0 then return end
	local cc = Instance.new('ColorCorrectionEffect')
	cc.Brightness = 0.22 * strength * falloff
	cc.Contrast = 0.25 * strength * falloff
	cc.TintColor = Color3.new(1, 1, 1):Lerp(color, 0.25 * falloff)
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.18), { Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	Debris:AddItem(cc, 0.2)
end

Primitives.makeVFXPart = makeVFXPart
Primitives.orthonormalFrameFromNormal = orthonormalFrameFromNormal
Primitives.gatherGroundTextures = gatherGroundTextures
Primitives.applyGroundStyle = applyGroundStyle

return Primitives

