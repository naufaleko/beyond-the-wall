--!strict
-- Ground slam: light burst, floor broken into plates, light shafts, dust crown and shock rings.
local Debris = game:GetService('Debris')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local GroundFracture = require(script.Parent:WaitForChild('GroundFracture'))

local GroundSlamFX = {}

export type SlamOptions = {
	radius: number,
	primary: Color3,
	core: Color3,
	plates: boolean?, -- false: only the shock wave, the floor stays whole
	wideRing: boolean?, -- false: no soft ring beyond the crater
	molten: boolean?, -- the cracks keep glowing for a while
	hold: number?,
	debris: number?,
	group: any?, -- see GroundFracture.Options
	groundInst: Instance?,
	groundMat: Enum.Material?,
	groundCol: Color3?,
}

-- Few parts and no second layers, for weak phones. SkillFX reads it too.
GroundSlamFX.LowDetail = false
GroundSlamFX.Shadows = true

local WHITE = Color3.new(1, 1, 1)
local SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local STUDS_AT_SCALE_ONE = 15
local MAX_DIST = 320
local FAR_DIST = 140
local FLASH_FPS = 30

local rng = Random.new()

local function rand(a: number, b: number): number
	return rng:NextNumber(a, b)
end

-- presetId comes from PerformanceConfig: "Lite", "Balanced" or "High".
function GroundSlamFX.setQuality(presetId: string)
	GroundSlamFX.LowDetail = presetId == 'Lite'
	GroundSlamFX.Shadows = presetId == 'High'
end

-- Beam that faces the camera. set(from, to, width0, width1, alpha0, alpha1, footAlpha), all positions local to the holder.
local function newBlade(holder: BasePart, color: Color3, brightness: number, emission: number)
	local a0, a1 = Instance.new('Attachment'), Instance.new('Attachment')
	a0.Parent, a1.Parent = holder, holder
	local beam = Instance.new('Beam')
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Color = ColorSequence.new(color)
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Brightness = brightness
	beam.LightEmission = emission
	beam.LightInfluence = 1 - emission
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = holder
	return function(from: Vector3, to: Vector3, w0: number, w1: number, alpha0: number, alpha1: number, footAlpha: number?)
		a0.Position, a1.Position = from, to
		beam.Width0, beam.Width1 = w0, w1
		alpha0, alpha1 = math.clamp(alpha0, 0, 1), math.clamp(alpha1, 0, 1)
		beam.Transparency = if footAlpha
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, footAlpha), NumberSequenceKeypoint.new(0.4, alpha0), NumberSequenceKeypoint.new(1, alpha1) })
			else NumberSequence.new(alpha0, alpha1)
	end
end

-- Three frames of hard light: a falling bolt, then wide blades thrown out at random.
local function impactFlash(base: CFrame, sc: number, reach: number, o: SlamOptions)
	local holder = Primitives.newHolder(base, 0.5)
	local low = GroundSlamFX.LowDetail
	local rim, heart = o.primary, o.core:Lerp(WHITE, 0.6)
	local bolt, boltHeart = newBlade(holder, rim, 4, 1), newBlade(holder, heart, 8, 1)
	local blades = {}
	for i = 1, if low then 4 else 6 do
		blades[i] = { glow = newBlade(holder, rim, 4, 1), body = newBlade(holder, heart, 8, 1) }
	end
	local lines = {}
	for i = 1, if low then 6 else 13 do
		local a = rand(0, math.pi * 2)
		lines[i] = {
			foot = Vector3.new(math.cos(a), 0, math.sin(a)) * reach * rand(0.06, 0.34),
			top = rand(9, 19) * sc,
			width = rand(0.12, 0.5) * sc,
			draw = newBlade(holder, if i % 2 == 0 then heart else rim, 7, 1),
		}
	end

	local drawn = -1
	Primitives.animate(0.2, function(u: number)
		local t = u * 0.2
		local frame = math.floor(t * FLASH_FPS)
		if frame ~= drawn then
			drawn = frame
			local boltAlpha = if frame == 0 then 0.1 else 1
			bolt(Vector3.zero, Vector3.new(0, 15 * sc, 0), 0.6 * sc, 3.6 * sc, boltAlpha, boltAlpha)
			boltHeart(Vector3.zero, Vector3.new(0, 15 * sc, 0), 0.4 * sc, 2.8 * sc, boltAlpha, boltAlpha)
			for _, b in blades do
				local shown = frame >= 1 and frame <= 3 and rng:NextNumber() < 0.8
				local a, lift = rand(0, math.pi * 2), rand(0.05, 1.15)
				local dir = Vector3.new(math.cos(a) * math.cos(lift), math.sin(lift), math.sin(a) * math.cos(lift))
				-- On the last frame the blades have left the middle
				local from = dir * (if frame == 3 then reach * 0.38 else 0.3)
				local len = reach * rand(0.45, 0.8)
				local w0 = if frame == 3 then reach * 0.1 else 0.1
				local w1 = reach * rand(0.14, 0.36) * (if frame == 3 then 0.6 else 1)
				local alpha = if shown then 0 else 1
				b.glow(from, from + dir * len * 1.05, w0 * 1.5, w1 * 1.25, alpha + 0.45, alpha + 0.55)
				b.body(from, from + dir * len, w0, w1, alpha, alpha + 0.05)
			end
		end
		for _, l in lines do
			local v = math.clamp((t - 0.03) / 0.15, 0, 1)
			local foot = l.foot + Vector3.new(0, l.top * v * v * 0.7, 0)
			local alpha = if v <= 0 then 1 else v ^ 3
			l.draw(foot, l.foot + Vector3.new(0, l.top, 0), l.width * (1 - v), l.width * 0.5, alpha, alpha + 0.3)
		end
	end)
end

-- Light that leaks out of the broken rim: bright foot, long fading tail, leaning away from the middle.
local function lightShafts(base: CFrame, sc: number, radius: number, o: SlamOptions)
	local holder = Primitives.newHolder(base, 1.6)
	local low = GroundSlamFX.LowDetail
	local shafts = {}
	for i = 1, if low then 10 else 32 do
		local a = rand(0, math.pi * 2)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local mix = rand(0, 0.6)
		shafts[i] = {
			foot = out * radius * rand(0.42, 1.04),
			dir = (Vector3.yAxis + out * rand(0.12, 0.4)).Unit,
			len = rand(5, 15) * sc,
			rise = rand(0.5, 3.4) * sc,
			width = rand(0.14, 0.34) * sc,
			lag = rand(0.04, 0.23),
			life = rand(0.4, 0.8),
			hot = newBlade(holder, o.core:Lerp(WHITE, mix), 6, 1),
			veil = newBlade(holder, o.primary:Lerp(WHITE, 0.2), 1.6, 1),
		}
	end
	Primitives.animate(1.1, function(u: number)
		local t = u * 1.1
		for _, s in shafts do
			local v = math.clamp((t - s.lag) / s.life, 0, 1)
			local alpha = if v <= 0 then 1 else v ^ 1.4
			local foot = s.foot + s.dir * s.rise * Primitives.easeOut(v, 2)
			local grow = Primitives.easeOut(math.min(1, v * 4), 2)
			s.hot(foot, foot + s.dir * s.len * 0.38 * grow, s.width * (1 - v * 0.6), 0.02, alpha, 1)
			s.veil(foot, foot + s.dir * s.len * grow, s.width * 1.6, s.width * 3.2, 0.45 + 0.55 * alpha, 1)
		end
	end)

	-- Motes that drift on after the shafts are gone
	local field = Primitives.makeVFXPart(Vector3.new(radius * 1.5, 0.1, radius * 1.5), base, WHITE, Enum.Material.SmoothPlastic, nil, 1)
	Debris:AddItem(field, 2.2)
	local motes = Primitives.newEmitter(field, {
		color = ColorSequence.new(o.core:Lerp(WHITE, 0.5), o.primary),
		size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.15, 0.3 * sc), NumberSequenceKeypoint.new(1, 0) }),
		transparency = NumberSequence.new(0, 0.3),
		lifetime = NumberRange.new(0.6, 1.5),
		speed = NumberRange.new(10 * sc, 30 * sc),
		spread = Vector2.new(16, 16),
		drag = 2.2,
		brightness = 6,
	})
	motes.EmissionDirection = Enum.NormalId.Top
	motes:Emit(if low then 12 else 34)
end

-- Jagged wall of dust thrown up around the impact, one spike next to the other.
local function dustCrown(base: CFrame, sc: number, r0: number, r1: number, height: number, duration: number, color: Color3)
	local holder = Primitives.newHolder(base, duration + 0.3)
	local count = if GroundSlamFX.LowDetail then 12 else 26
	local spikes = {}
	for i = 1, count do
		local a = (i + rand(-0.25, 0.25)) / count * math.pi * 2
		spikes[i] = {
			out = Vector3.new(math.cos(a), 0, math.sin(a)),
			tall = height * rand(0.45, 1.25),
			lean = rand(0.1, 0.45),
			wide = rand(0.6, 1.25),
			draw = newBlade(holder, color:Lerp(WHITE, rand(0.1, 0.45)), 1, 0.25),
		}
	end
	Primitives.animate(duration, function(u: number)
		local r = r0 + (r1 - r0) * Primitives.easeOut(u, 3)
		local up = Primitives.easeOut(math.min(1, u * 2.4), 3)
		local wide = math.pi * 2 * r / count
		local alpha = 0.35 + 0.65 * u
		for _, s in spikes do
			local foot = s.out * r
			local tip = foot + (Vector3.yAxis + s.out * s.lean) * s.tall * up
			s.draw(foot, tip, wide * s.wide * (1 - 0.65 * u), 0.03, alpha, alpha + 0.2, 1)
		end
	end)
end

-- True when the ground around the impact leaves the plane of the effect.
local function isHilly(base: CFrame, radius: number, params: RaycastParams): boolean
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local at = base * (Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 1.4)
		local hit = workspace:Raycast(at + Vector3.new(0, radius, 0), Vector3.new(0, -radius * 2, 0), params)
		if hit and hit.Instance:IsA('Terrain') and math.abs((hit.Position - at):Dot(base.UpVector)) > 0.7 then return true end
	end
	return false
end

-- Ring that runs up and down with the ground. A flat one would fly off a slope.
local function hillRing(base: CFrame, r0: number, r1: number, w0: number, w1: number, color: Color3, alpha: number, duration: number, brightness: number, soft: boolean?, params: RaycastParams)
	local count = if GroundSlamFX.LowDetail then 12 else 22
	local shares = if soft and not GroundSlamFX.LowDetail then { 1, 0.66, 0.33 } else { 1 }
	local holder = Primitives.newHolder(CFrame.new(base.Position), duration + 0.1)
	local atts: { Attachment } = {}
	for i = 1, count do
		local att = Instance.new('Attachment')
		att.Parent = holder
		atts[i] = att
	end
	local beams: { { beam: Beam, share: number, i: number } } = {}
	for i = 1, count do
		for _, share in shares do
			local beam = Instance.new('Beam')
			beam.Attachment0, beam.Attachment1 = atts[i], atts[i % count + 1]
			beam.FaceCamera = false
			beam.Segments = 3
			beam.Color = ColorSequence.new(color)
			beam.Brightness = brightness
			beam.LightEmission = 0.6
			beam.LightInfluence = 0
			beam.Parent = holder
			table.insert(beams, { beam = beam, share = share, i = i })
		end
	end
	local curve = 4 / 3 * math.tan(math.pi * 0.5 / count)
	local found: { boolean } = {}
	Primitives.animate(duration, function(u: number)
		if not holder.Parent then return end
		local r = r0 + (r1 - r0) * Primitives.easeOut(u, 3)
		local width = w0 + (w1 - w0) * u
		for i, att in atts do
			local a = i / count * math.pi * 2
			local out = base:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)))
			local at = base.Position + out * (r - width * 0.5)
			local hit = workspace:Raycast(at + Vector3.new(0, r1 * 0.7, 0), Vector3.new(0, -r1 * 1.4, 0), params)
			found[i] = hit ~= nil
			if hit then
				local n = hit.Normal
				local along = base:VectorToWorldSpace(Vector3.new(-math.sin(a), 0, math.cos(a)))
				along = (along - n * along:Dot(n)).Unit
				att.WorldCFrame = CFrame.fromMatrix(hit.Position + n * 0.3, along, n:Cross(along))
			end
		end
		local fade = NumberSequence.new(math.clamp(alpha + (1 - alpha) * u ^ 1.6, 0, 1))
		for _, b in beams do
			b.beam.Enabled = found[b.i] and found[b.i % count + 1]
			b.beam.Width0, b.beam.Width1 = width * b.share, width * b.share
			b.beam.CurveSize0, b.beam.CurveSize1 = curve * r, curve * r
			b.beam.Transparency = fade
		end
	end)
end

-- soft: layers of shrinking width, so the edges of the band melt into the floor.
local function shockRing(base: CFrame, r0: number, r1: number, w0: number, w1: number, color: Color3, alpha: number, duration: number, brightness: number, soft: boolean?)
	local holder = Primitives.newHolder(base, duration + 0.1)
	local layers = {}
	for i, share in if soft and not GroundSlamFX.LowDetail then { 1, 0.84, 0.68, 0.52, 0.36, 0.2 } else { 1 } do
		layers[i] = { share = share, draw = Primitives.newRibbon(holder, 14, color, brightness) }
	end
	Primitives.animate(duration, function(u: number)
		local r = r0 + (r1 - r0) * Primitives.easeOut(u, 3)
		local width = w0 + (w1 - w0) * u
		for _, l in layers do
			-- The ribbon measures from its outer edge, this keeps the layers centered
			l.draw(CFrame.identity, r - width * (1 - l.share) * 0.5, 0, math.pi * 2, function()
				return width * l.share
			end, function()
				return alpha + (1 - alpha) * u ^ 1.6
			end)
		end
	end)
end

local function dustWave(base: CFrame, sc: number, radius: number, color: Color3)
	local count = if GroundSlamFX.LowDetail then 6 else 10
	for i = 1, count do
		local a = i / count * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local lift = Vector3.new(0, 0.5, 0)
		local holder = Primitives.newHolder(base * CFrame.lookAt(out * radius * 0.3 + lift, out * radius + lift), 1.8)
		Primitives.newEmitter(holder, {
			texture = SMOKE,
			color = ColorSequence.new(color),
			size = NumberSequence.new(1.4 * sc, 5.4 * sc),
			transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.78), NumberSequenceKeypoint.new(1, 1) }),
			lifetime = NumberRange.new(0.6, 1.3),
			speed = NumberRange.new(radius * 1.4, radius * 2.7),
			spread = Vector2.new(16, 9),
			drag = 4.2,
			emission = 0,
			influence = 1,
			brightness = 1,
		}):Emit(if GroundSlamFX.LowDetail then 2 else 4)
	end
end

function GroundSlamFX.play(pos: Vector3, normal: Vector3, o: SlamOptions)
	local cam = workspace.CurrentCamera
	local dist = if cam then (cam.CFrame.Position - pos).Magnitude else 0
	if dist > MAX_DIST then return end
	local far = dist > FAR_DIST
	local low = GroundSlamFX.LowDetail or far

	-- A sideways normal comes from a seam in the collider of the floor, never from the floor itself
	local up = if normal.Magnitude > 0.01 and normal.Unit.Y > 0.3 then normal.Unit else Vector3.yAxis
	local params = GroundFracture.rayParams()
	local hit = GroundFracture.castFloor(pos, up, 2.5, 4.5, params)
	if hit then
		pos = hit.Position
		if hit.Normal.Y > 0.3 then up = hit.Normal end
		if hit.Instance:IsA('Terrain') then up = GroundFracture.slopeAt(pos, up, o.radius, params) end
	end
	local style = if hit
		then GroundFracture.styleOf(hit.Instance, hit.Material, nil)
		else GroundFracture.styleOf(o.groundInst, o.groundMat, o.groundCol)

	local radius = o.radius
	local sc = math.clamp(radius / STUDS_AT_SCALE_ONE, 0.45, 2.2)
	local base = Primitives.orthonormalFrameFromNormal(pos, up, Vector3.new(0, 0, -1)) * CFrame.Angles(0, rand(0, math.pi * 2), 0)
	local dust = style.col:Lerp(Color3.fromRGB(205, 200, 190), 0.5)

	if o.plates ~= false then
		GroundFracture.spawn(base, radius, sc, style, params, {
			hot = o.primary,
			core = o.core,
			glowSec = if o.molten then 1.7 else 0.3,
			hold = o.hold or 2.6,
			debris = if low then 7 else math.clamp(math.floor((o.debris or 16) * math.clamp(sc, 0.7, 1.3)), 8, 26),
			low = low,
			shadows = GroundSlamFX.Shadows and not low,
			group = o.group,
		})
	end

	local hilly = hit ~= nil and hit.Instance:IsA('Terrain') and isHilly(base, radius, params)
	local function ring(lift: number, r0: number, r1: number, w0: number, w1: number, color: Color3, alpha: number, duration: number, brightness: number, soft: boolean?)
		if hilly then
			hillRing(base, r0, r1, w0, w1, color, alpha, duration, brightness, soft, params)
		else
			shockRing(base * CFrame.new(0, lift, 0), r0, r1, w0, w1, color, alpha, duration, brightness, soft)
		end
	end
	ring(0.35, radius * 0.1, radius * 1.25, 1.1 * sc, 0.1, o.core:Lerp(WHITE, 0.6), 0, 0.28, 8)
	if o.wideRing ~= false then
		ring(0.3, radius * 0.3, radius * 2.1, 1.6 * sc, 6.5 * sc, o.primary:Lerp(WHITE, 0.7), 0.9, 0.55, 1, true)
	end
	if far then return end

	impactFlash(base, sc, radius, o)
	task.delay(0.03, lightShafts, base, sc, radius, o)
	task.delay(0.045, dustCrown, base, sc, radius * 0.2, radius * 0.52, 8 * sc, 0.4, dust)
	task.delay(0.09, dustCrown, base, sc, radius * 0.5, radius * 1.02, 5.5 * sc, 0.42, dust)
	task.delay(0.06, dustWave, base, sc, radius, dust)

	local holder = Primitives.newHolder(base * CFrame.new(0, 2, 0), 1)
	Primitives.flashLight(holder, o.primary, 7, math.min(50, radius * 2), 0.5)
	Primitives.screenFlash(pos, o.primary, math.min(1, sc), radius * 4)
end

-- Slam of a player weapon, wCfg is its entry in Config.weapons.
function GroundSlamFX.spawnGroundSlam(hitPos, groundNormal, groundMat, groundCol, wCfg, scale, groundInst)
	local sc = math.clamp(scale or 1, 0.55, 2.2)
	GroundSlamFX.play(hitPos, groundNormal, {
		radius = (wCfg.slamRadius or 15) * sc,
		primary = wCfg.primaryColor,
		core = wCfg.coreColor,
		molten = wCfg.skill ~= nil and wCfg.skill.kind == 'groundSlam',
		debris = wCfg.slamDebrisCount,
		groundInst = groundInst,
		groundMat = groundMat,
		groundCol = groundCol,
	})
end

return GroundSlamFX
