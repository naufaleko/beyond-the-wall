--!strict
-- Scripted crescent slash waves, thrust shock cones, and target hit sparks/rings.
local Debris = game:GetService('Debris')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local makeVFXPart = Primitives.makeVFXPart
local easeOut = Primitives.easeOut
local orthonormalFrameFromNormal = Primitives.orthonormalFrameFromNormal

local SlashAndHitFX = {}

local SMOKE = 'rbxasset://textures/particles/smoke_main.dds'
local rng = Random.new()

-- Jagged lightning polyline between two local points.
local function bolt(holder, color, from, to, jitter, width, duration)
	local pts = { from }
	for i = 1, 3 do
		pts[#pts + 1] = from:Lerp(to, i / 4) + rng:NextUnitVector() * jitter
	end
	pts[#pts + 1] = to
	for i = 1, #pts - 1 do
		local draw = Primitives.newStreak(holder, color, 8)
		Primitives.animate(duration, function(u)
			draw(pts[i], pts[i + 1], width * (1 - u), width * 0.6 * (1 - u), u * u)
		end)
	end
end

-- Element signature: what makes each weapon's effects recognisable.
local function elementBurst(holder, wCfg, pos, power)
	local att = Instance.new('Attachment')
	att.Position = pos or Vector3.zero
	att.Parent = holder
	local element = wCfg.element
	local function emit(count, props)
		Primitives.newEmitter(att, props):Emit(math.max(1, math.floor(count * power)))
	end
	if element == 'Solar Plasma' then
		emit(16, { color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.34, 0),
			lifetime = NumberRange.new(0.35, 0.8), speed = NumberRange.new(4, 14), accel = Vector3.new(0, 16, 0), brightness = 7 })
	elseif element == 'Molten Blaze' then
		emit(20, { color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.3, 0.06),
			lifetime = NumberRange.new(0.4, 0.75), speed = NumberRange.new(12, 30), accel = Vector3.new(0, -70, 0), drag = 1, streak = true, brightness = 8 })
		emit(5, { texture = SMOKE, color = ColorSequence.new(Color3.fromRGB(70, 48, 40)), size = NumberSequence.new(1.2, 3.4),
			transparency = NumberSequence.new(0.45, 1), lifetime = NumberRange.new(0.4, 0.8), speed = NumberRange.new(2, 6), emission = 0, brightness = 1 })
	elseif element == 'Arc Shock' then
		for _ = 1, math.max(2, math.floor(4 * power)) do
			local p = att.Position
			bolt(holder, wCfg.coreColor, p, p + rng:NextUnitVector() * (2.2 + 2.0 * power), 0.7, 0.16, 0.14)
		end
	else -- Astral Override
		emit(14, { color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.5, 0),
			lifetime = NumberRange.new(0.25, 0.55), speed = NumberRange.new(8, 22), drag = 7, brightness = 7 })
	end
end
SlashAndHitFX.elementBurst = elementBurst

-- Thin speed lines that trail the blade path.
local function speedLines(originCF, wCfg, rot, radius, span, sweepDir, sc)
	local holder = Primitives.newHolder(originCF * CFrame.new(0, 0.5, -0.75), 0.6)
	for i = 1, 5 do
		local draw = Primitives.newRibbon(holder, 6, if i % 2 == 0 then wCfg.coreColor else wCfg.primaryColor, 6)
		local r = radius * (0.68 + rng:NextNumber() * 0.55)
		local lag = 0.04 + rng:NextNumber() * 0.16
		local lift = CFrame.new(0, (rng:NextNumber() - 0.5) * 0.9 * sc, 0)
		Primitives.animate(0.3, function(u)
			local v = math.clamp((u - lag) / (1 - lag), 0, 1)
			local head = Primitives.easeOut(math.min(1, v / 0.5), 3)
			local tail = math.clamp((v - 0.1) / 0.9, 0, 1) ^ 1.3
			local start = -sweepDir * span * 0.5 + sweepDir * span * tail
			draw(rot * lift, r, start, sweepDir * span * math.max(0.001, head - tail), function(x)
				return 0.11 * sc * math.sin(math.pi * x)
			end, function()
				return if v <= 0 then 1 else v * v
			end)
		end)
	end
end

-- Crescent slash wave (atau twin crossed arcs / tusukan dengan cincin sonik).
function SlashAndHitFX.spawnSlashWave(originCF, wCfg, comboSpec, scale)
	local sc = scale or 1.0
	local radius = (comboSpec.waveRadius or 6.0) * sc
	local primary = wCfg.primaryColor
	local core = wCfg.coreColor

	if comboSpec.isThrust then
		local base = originCF * CFrame.new(0.15, 0.45, -3.2)
		local holder = Primitives.newHolder(base, 0.5)
		local reach = radius * 2.2
		local lance = Primitives.newStreak(holder, primary, 3)
		local hot = Primitives.newStreak(holder, core, 8)
		local strands = {}
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2 + math.random()
			strands[i] = {
				offset = Vector3.new(math.cos(a), math.sin(a), 0) * (0.5 + math.random() * 0.9) * sc,
				lag = math.random() * 0.25,
				draw = Primitives.newStreak(holder, if i % 2 == 0 then core else primary, 4),
			}
		end
		Primitives.animate(0.3, function(u)
			local tip = Vector3.new(0, 0, -reach * easeOut(math.min(1, u / 0.4), 4))
			local tail = Vector3.new(0, 0, -reach * u * u)
			local thin = 1 - u
			lance(tail, tip, 0.1, 1.3 * sc * thin, 0.3 + 0.7 * u)
			hot(tail, tip, 0.05, 0.42 * sc * thin, u * u)
			for _, st in strands do
				local v = math.clamp((u - st.lag) / (1 - st.lag), 0, 1)
				local z = -reach * easeOut(v, 2)
				st.draw(st.offset + Vector3.new(0, 0, z + 2.4 * sc), st.offset * (1 + v * 0.5) + Vector3.new(0, 0, z), 0, 0.14 * sc, if v <= 0 then 1 else v)
			end
		end)
		for i = 1, 3 do
			task.delay((i - 1) * 0.04, function()
				local cf = base * CFrame.new(0, 0, -i * 2.1 * sc) * CFrame.Angles(math.pi / 2, 0, 0)
				Primitives.shockRing(cf, 0.3 * sc, (3.4 - i * 0.6) * sc, 0.55 * sc, if i == 1 then core else primary, 0.24)
			end)
		end
		Primitives.flashLight(holder, primary, 3, 14, 0.25)
		return
	end

	local roll = math.rad(comboSpec.waveRoll or -24)
	local pitch = math.rad(comboSpec.wavePitch or -12)
	local span = math.rad(comboSpec.waveArcDeg or 154)
	local dir = if roll < 0 then 1 else -1

	local function spawnArc(rot, sizeMul, sweepDir)
		Primitives.slashArc(originCF * CFrame.new(0, 0.5, -0.75), {
			frame = rot,
			radius = radius * 0.95 * sizeMul,
			span = span,
			dir = sweepDir,
			width = 2.6 * sc * sizeMul,
			color = primary,
			core = core,
			duration = 0.3,
			travel = Vector3.new(0, 0, -4.5 * sc),
		})
		-- Delayed, wider, darker echo gives the swing a visible wake.
		task.delay(0.045, Primitives.slashArc, originCF * CFrame.new(0, 0.5, -0.75), {
			frame = rot,
			radius = radius * 1.14 * sizeMul,
			span = span * 0.9,
			dir = sweepDir,
			width = 1.5 * sc * sizeMul,
			color = wCfg.secondaryColor,
			core = primary,
			duration = 0.42,
			travel = Vector3.new(0, 0, -6.0 * sc),
		})
		speedLines(originCF, wCfg, rot, radius * sizeMul, span, sweepDir, sc)
	end

	spawnArc(CFrame.Angles(pitch, 0, roll), 1.0, dir)
	if comboSpec.dualWave then
		task.delay(0.05, spawnArc, CFrame.Angles(-pitch, 0, -roll), 0.92, -dir)
	end

	local tipHolder = Primitives.newHolder(originCF * CFrame.new(0, 0.5, -radius * 0.9), 0.9)
	elementBurst(tipHolder, wCfg, Vector3.zero, 0.6)
	Primitives.flashLight(tipHolder, primary, 2.5, 13, 0.22)

	if comboSpec.groundSlamScale then -- finisher: full circular shockwave at the feet
		Primitives.shockRing(originCF * CFrame.new(0, -2.4, -1.5), 1.0, radius * 1.5, 1.1 * sc, primary, 0.35, 5)
	end
end

-- Percikan garis, kilat inti, bintang impact, dan cincin ganda saat kena target.
function SlashAndHitFX.spawnHitFX(hitPos, normal, wCfg, heavy)
	local sc = if heavy then 1.45 else 1.0
	local n = if normal and normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local holder = Primitives.newHolder(CFrame.new(hitPos), 1.2)

	-- Long white-hot cut line through the contact point, readable even at a distance.
	local cam = workspace.CurrentCamera
	local right = if cam then cam.CFrame.RightVector else Vector3.xAxis
	local up = if cam then cam.CFrame.UpVector else Vector3.yAxis
	local ang = math.rad(rng:NextNumber(-55, 55))
	local axis = right * math.cos(ang) + up * math.sin(ang)
	local cutGlow = Primitives.newStreak(holder, wCfg.primaryColor, 5)
	local cutCore = Primitives.newStreak(holder, Color3.new(1, 1, 1), 10)
	Primitives.animate(0.2, function(u)
		local half = axis * (1.2 + 3.6 * easeOut(u, 4)) * sc
		local thin = (1 - u) ^ 1.5
		cutGlow(-half, half, 0, 0.85 * sc * thin, u)
		cutCore(-half * 0.8, half * 0.8, 0.02, 0.28 * sc * thin, u * u)
	end)
	elementBurst(holder, wCfg, Vector3.zero, if heavy then 1.3 else 0.8)

	-- Dust puff pushed along the surface normal.
	local puff = Instance.new('Attachment')
	puff.Parent = holder
	Primitives.newEmitter(puff, {
		texture = SMOKE,
		color = ColorSequence.new(Color3.fromRGB(196, 188, 176)),
		size = NumberSequence.new(0.6 * sc, 2.6 * sc),
		transparency = NumberSequence.new(0.55, 1),
		lifetime = NumberRange.new(0.2, 0.42),
		speed = NumberRange.new(5, 13),
		emission = 0.2,
		brightness = 1,
	}):Emit(if heavy then 9 else 5)

	local att = Instance.new('Attachment')
	att.Parent = holder
	Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.primaryColor),
		size = NumberSequence.new(0.55 * sc, 0),
		lifetime = NumberRange.new(0.14, 0.38),
		speed = NumberRange.new(26 * sc, 58 * sc),
		drag = 6,
		accel = Vector3.new(0, -30, 0),
		brightness = 6,
		streak = true,
	}):Emit(if heavy then 30 else 18)

	local core = makeVFXPart(Vector3.one * 0.6 * sc, CFrame.new(hitPos), wCfg.coreColor, Enum.Material.Neon, Enum.PartType.Ball, 0)
	core.Parent = holder
	Primitives.animate(0.12, function(u)
		core.Size = Vector3.one * (0.6 + 2.0 * easeOut(u)) * sc
		core.Transparency = u
	end)

	local spikes = {}
	local count = if heavy then 11 else 7
	for i = 1, count do
		spikes[i] = {
			dir = (rng:NextUnitVector() + n * 0.6).Unit,
			len = (2.6 + math.random() * 3.0) * sc,
			draw = Primitives.newStreak(holder, if i % 2 == 0 then wCfg.primaryColor else wCfg.coreColor, 7),
		}
	end
	Primitives.animate(0.17, function(u)
		for _, s in spikes do
			s.draw(s.dir * s.len * u * u, s.dir * s.len * easeOut(u, 4), 0.34 * sc * (1 - u), 0, u * u)
		end
	end)

	local ringCF = orthonormalFrameFromNormal(hitPos, n, Vector3.zAxis)
	Primitives.shockRing(ringCF, 0.3 * sc, 3.2 * sc, 0.7 * sc, wCfg.coreColor, 0.22, 6)
	task.delay(0.05, function()
		Primitives.shockRing(ringCF, 0.3 * sc, 4.6 * sc, 0.3 * sc, wCfg.primaryColor, 0.28)
	end)

	Primitives.flashLight(holder, wCfg.primaryColor, 5 * sc, 12 * sc, 0.2)
	if heavy then
		Primitives.screenFlash(hitPos, wCfg.primaryColor, 0.7)
	end
end

return SlashAndHitFX

