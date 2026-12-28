--!strict
-- Signature visuals for each weapon's E skill. All procedural, no extra assets.
local Debris = game:GetService('Debris')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local SlashAndHitFX = require(script.Parent:WaitForChild('SlashAndHitFX'))
local GroundSlamFX = require(script.Parent:WaitForChild('GroundSlamFX'))

local SkillFX = {}
local rng = Random.new()

local function groundAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl = { Primitives.vfxFolder }
	local arena = workspace:FindFirstChild('CombatTestArena')
	if arena then table.insert(excl, arena) end
	for _, plr in game:GetService('Players'):GetPlayers() do
		if plr.Character then table.insert(excl, plr.Character) end
	end
	params.FilterDescendantsInstances = excl
	return workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -14, 0), params)
end

-- Flat glowing strip on the floor that cools to black, then fades.
local function groundStrip(from, to, width, color, hold)
	local delta = to - from
	if delta.Magnitude < 0.05 then return end
	local part = Primitives.makeVFXPart(Vector3.new(width, 0.08, delta.Magnitude), CFrame.lookAt((from + to) / 2, to), color, Enum.Material.Neon, nil, 0.05)
	TweenService:Create(part, TweenInfo.new(hold, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = Color3.fromRGB(24, 18, 16) }):Play()
	TweenService:Create(part, TweenInfo.new(0.7, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, hold), { Transparency = 1 }):Play()
	Debris:AddItem(part, hold + 0.75)
end

local SMOKE = 'rbxasset://textures/particles/smoke_main.dds'

-- Greatsword charge: embers drawn in, a turning sun ring underfoot, rising heat, a flare at full power.
function SkillFX.chargeAura(hrp, wCfg)
	local holder = Primitives.newHolder(hrp.CFrame, 8)
	local feet = Primitives.newHolder(hrp.CFrame, 8)
	local light = Instance.new('PointLight')
	light.Color = wCfg.primaryColor
	light.Range = 10
	light.Brightness = 1
	light.Parent = holder
	local att = Instance.new('Attachment')
	att.Position = Vector3.new(0, -3, 0)
	att.Parent = holder
	local rising = Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.28, 0),
		lifetime = NumberRange.new(0.4, 0.8), speed = NumberRange.new(5, 11), accel = Vector3.new(0, 12, 0), brightness = 7,
	})
	local rings = {
		{ draw = Primitives.newRibbon(feet, 14, wCfg.primaryColor, 6), r = 4.2, w = 0.22, speed = 2.2 },
		{ draw = Primitives.newRibbon(feet, 14, wCfg.coreColor, 8), r = 2.9, w = 0.12, speed = -3.4 },
	}
	local level, clock, spin, full, alive = 0, 0, 0, false, true
	local conn
	local function stop()
		if not alive then return end
		alive = false
		conn:Disconnect()
		holder:Destroy()
		feet:Destroy()
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		if not hrp.Parent or not holder.Parent or not feet.Parent then stop() return end
		holder.CFrame = hrp.CFrame * CFrame.new(0.6, 1.4, 0.4)
		feet.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 2.85, 0))
		light.Brightness = 1 + 6 * level
		light.Range = 10 + 12 * level
		spin += dt * (0.6 + 1.8 * level)
		for _, ring in rings do
			-- three broken arcs per ring so the rotation is visible
			local frame = CFrame.Angles(0, spin * ring.speed, 0)
			ring.draw(frame, ring.r * (0.6 + 0.4 * level), 0, math.pi * (0.7 + 1.25 * level), function(x)
				return ring.w * (0.4 + level) * math.sin(math.pi * x)
			end, function()
				return 0.55 - 0.5 * level
			end)
		end
		clock -= dt
		if clock <= 0 then
			clock = 0.07 - 0.045 * level
			rising:Emit(1 + math.floor(level * 3))
			local dir = rng:NextUnitVector()
			local far = dir * (3 + 3.5 * level)
			local draw = Primitives.newStreak(holder, if rng:NextNumber() > 0.5 then wCfg.coreColor else wCfg.primaryColor, 7)
			Primitives.animate(0.2, function(u)
				draw(far * (1 - u), far * math.max(0, 1 - u * 1.6), 0.05, 0.12 + 0.2 * level, 1 - u)
			end)
		end
		if level >= 1 and not full then
			full = true
			Primitives.shockRing(feet.CFrame, 1, 8, 0.8, wCfg.coreColor, 0.35, 8)
			Primitives.flashLight(holder, wCfg.coreColor, 10, 22, 0.3)
		end
	end)
	return function(x) level = math.clamp(x, 0, 1) end, stop
end

-- Short-lived solid prop that fades out.
local function prop(size, cf, color, material, life, fade)
	local part = Primitives.makeVFXPart(size, cf, color, material, nil, 0)
	TweenService:Create(part, TweenInfo.new(fade, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, life), { Transparency = 1 }):Play()
	Debris:AddItem(part, life + fade + 0.05)
	return part
end

-- One stretch of burnt floor: charred slabs, a glowing fissure with branches, rubble, flames and smoke.
local function scorch(from, to, width, wCfg, floorColor, floorMaterial)
	local low = GroundSlamFX.LowDetail
	local delta = to - from
	if delta.Magnitude < 0.2 then return end
	local dir = delta.Unit
	local side = dir:Cross(Vector3.yAxis).Unit
	local mid = (from + to) / 2
	local look = CFrame.lookAt(mid, mid + dir)

	for i = 1, if low then 1 else 3 do
		local offset = side * rng:NextNumber(-0.3, 0.3) * width + dir * rng:NextNumber(-1, 1)
		prop(Vector3.new(width * rng:NextNumber(0.22, 0.45), 0.05 + i * 0.004, delta.Magnitude * rng:NextNumber(0.6, 1.1)),
			(look + offset) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0),
			Color3.fromRGB(26, 20, 17):Lerp(floorColor, 0.12), Enum.Material.Slate, 3.2, 1.0)
	end

	local lift = Vector3.new(0, 0.07, 0)
	local prev = from + lift
	local steps = if low then 2 else 3
	for i = 1, steps do
		local point = from + delta * (i / steps) + lift
		if i < steps then point += side * rng:NextNumber(-0.6, 0.6) end
		groundStrip(prev, point, width * rng:NextNumber(0.06, 0.11), wCfg.coreColor:Lerp(wCfg.primaryColor, 0.5), 1.9)
		if not low or i == 1 then
			local branch = point + side * (if rng:NextNumber() > 0.5 then 1 else -1) * width * rng:NextNumber(0.22, 0.45) + dir * rng:NextNumber(0.4, 1.6)
			groundStrip(point, branch, 0.16, wCfg.primaryColor, 1.4)
		end
		prev = point
	end

	-- broken lips of floor shoved up along both edges, plus loose chips that hop and land
	for _, sgn in { -1, 1 } do
		local s = rng:NextNumber(0.35, 0.8)
		local rest = mid + side * sgn * width * rng:NextNumber(0.18, 0.3) + Vector3.new(0, s * 0.18, 0)
		local rock = prop(Vector3.new(s, s * 0.55, s * 1.4),
			CFrame.lookAt(rest, rest + dir) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.6, 0.6), sgn * rng:NextNumber(0.3, 0.9)),
			floorColor:Lerp(Color3.new(0, 0, 0), 0.35), floorMaterial, 2.4, 0.8)
		if not low then
			local c = rng:NextNumber(0.18, 0.34)
			local start = mid + Vector3.new(0, 0.2, 0)
			local chip = prop(Vector3.new(c, c, c), CFrame.new(start), rock.Color, floorMaterial, 1.4, 0.5)
			local land = start + side * sgn * rng:NextNumber(2, 5) + dir * rng:NextNumber(-1, 2.5)
			local height = rng:NextNumber(1.5, 3.8)
			Primitives.animate(0.5, function(u)
				if chip.Parent then
					chip.CFrame = CFrame.new(start:Lerp(land, u) + Vector3.new(0, 4 * height * u * (1 - u), 0)) * CFrame.Angles(u * 9, u * 7, 0)
				end
			end)
		end
	end

	local holder = Primitives.newHolder(CFrame.new(mid), 2.6)
	local att = Instance.new('Attachment')
	att.Position = Vector3.new(0, 0.2, 0)
	att.Parent = holder
	local flames = Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.9, 0),
		transparency = NumberSequence.new(0.1, 1), lifetime = NumberRange.new(0.3, 0.6), speed = NumberRange.new(3, 8),
		accel = Vector3.new(0, 14, 0), brightness = 5,
	})
	local smoke = Primitives.newEmitter(att, {
		texture = SMOKE, color = ColorSequence.new(Color3.fromRGB(58, 46, 40)), size = NumberSequence.new(1.0, 3.6),
		transparency = NumberSequence.new(0.55, 1), lifetime = NumberRange.new(0.7, 1.3), speed = NumberRange.new(2, 4),
		emission = 0, brightness = 1,
	})
	flames:Emit(if low then 4 else 9)
	smoke:Emit(if low then 1 else 3)
	for i = 1, if low then 2 else 5 do
		task.delay(i * 0.22, function()
			if holder.Parent then flames:Emit(if low then 1 else math.max(1, 5 - i)) end
		end)
	end
end

-- Greatsword: a huge upright crescent with flame tongues and a spinning core, tearing up the floor.
function SkillFX.solarWave(origin, dir, range, width, duration, wCfg, charge)
	local power = math.clamp(charge or 0, 0, 1)
	local low = GroundSlamFX.LowDetail
	local frame = CFrame.lookAt(origin, origin + dir)
	local holder = Primitives.newHolder(frame, duration + 0.6)
	local upright = CFrame.Angles(0, 0, math.rad(78))
	local radius = width * 0.6
	local span = math.rad(170)

	-- back-to-front: soft heat, red rim, gold body, white edge, inner echo crescent
	local layers = {
		{ draw = Primitives.newRibbon(holder, 14, wCfg.secondaryColor, 2), r = 1.22, w = 0.75, a = 0.7, z = 0.9 },
		{ draw = Primitives.newRibbon(holder, 14, wCfg.secondaryColor, 4), r = 1.1, w = 0.48, a = 0.3, z = 0.4 },
		{ draw = Primitives.newRibbon(holder, 14, wCfg.primaryColor, 6), r = 1.0, w = 0.32, a = 0.05, z = 0 },
		{ draw = Primitives.newRibbon(holder, 14, wCfg.coreColor, 10), r = 0.98, w = 0.11, a = 0, z = -0.1 },
		{ draw = Primitives.newRibbon(holder, 12, wCfg.primaryColor, 5), r = 0.66, w = 0.1, a = 0.3, z = 1.4 },
	}
	local tongues = {}
	for i = 1, if low then 4 else 9 do
		tongues[i] = { draw = Primitives.newStreak(holder, if i % 2 == 0 then wCfg.primaryColor else wCfg.secondaryColor, 6),
			at = (i - 0.5) / (if low then 4 else 9), len = rng:NextNumber(0.5, 1.2), phase = rng:NextNumber(0, 6) }
	end

	local embers = Instance.new('Attachment')
	embers.Parent = holder
	local sparks = Primitives.newEmitter(embers, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.42, 0),
		lifetime = NumberRange.new(0.25, 0.6), speed = NumberRange.new(6, 18), drag = 3, brightness = 8,
	})

	local lastGround = nil
	local nextScorch = 0
	local clock = 0
	Primitives.animate(duration, function(u)
		if not holder.Parent then return end
		local travelled = range * u
		holder.CFrame = frame + dir * travelled
		local fade = math.clamp((u - 0.7) / 0.3, 0, 1)
		clock += 1
		for _, l in layers do
			l.draw(upright + Vector3.new(0, 0, l.z), radius * l.r, -span / 2, span, function(x)
				local flicker = 1 + 0.14 * math.sin(x * 17 + clock * 0.9)
				return radius * l.w * math.sin(math.pi * x) * flicker * (1 - fade * 0.5)
			end, function()
				return l.a + (1 - l.a) * fade
			end)
		end
		for _, t in tongues do
			local ang = -span / 2 + span * t.at
			local rim = upright:VectorToWorldSpace(Vector3.new(math.sin(ang), 0, -math.cos(ang))) * radius
			local wave = math.sin(clock * 0.8 + t.phase)
			local tail = rim * (1.08 + 0.08 * wave) + Vector3.new(0, 0, radius * t.len * (0.6 + 0.3 * wave))
			t.draw(rim, tail, 0.6 * (0.5 + power) * (1 - fade), 0.02, 0.15 + 0.85 * fade)
		end
		embers.Position = upright:VectorToWorldSpace(Vector3.new(rng:NextNumber(-1, 1) * radius, 0, -radius * 0.55))
		sparks:Emit(if low then 1 else 2 + math.floor(power * 3))

		if travelled >= nextScorch or u >= 1 then
			nextScorch = travelled + (if low then 4.5 else 2.6)
			local hit = groundAt(origin + dir * travelled)
			if hit then
				local p = hit.Position + Vector3.new(0, 0.04, 0)
				local color = if hit.Instance:IsA('Terrain') then Color3.fromRGB(96, 86, 70) else hit.Instance.Color
				if lastGround and math.abs(p.Y - lastGround.Y) < 3 then
					scorch(lastGround, p, width * (0.75 + 0.25 * power), wCfg, color, hit.Material)
				end
				lastGround = p
			else
				lastGround = nil
			end
		end
	end, function()
		-- the wave bursts where it dies
		local finish = origin + dir * range
		local burst = Primitives.newHolder(CFrame.new(finish), 1.2)
		SlashAndHitFX.elementBurst(burst, wCfg, Vector3.zero, 1.4 + power)
		Primitives.flashLight(burst, wCfg.coreColor, 9, 26, 0.35)
		local hit = groundAt(finish)
		if hit then
			Primitives.shockRing(CFrame.new(hit.Position + Vector3.new(0, 0.2, 0)), 1, width * (0.8 + 0.4 * power), 1.1, wCfg.primaryColor, 0.35, 6)
			if power >= 0.6 then SkillFX.lavaCracks(hit.Position, hit.Normal, width * 0.75, wCfg) end
		end
	end)
	Primitives.flashLight(holder, wCfg.primaryColor, 8, 26, duration)
end

-- Warhammer: branching lava cracks that cool down.
function SkillFX.lavaCracks(pos, normal, radius, wCfg)
	local low = GroundSlamFX.LowDetail
	local up = if normal and normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	local base = Primitives.orthonormalFrameFromNormal(pos + up * 0.12, up, Vector3.zAxis)
	local arms = if low then 5 else 9
	local segs = if low then 3 else 5
	for i = 1, arms do
		local ang = i / arms * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local from = base.Position
		local len = radius * rng:NextNumber(0.55, 1.0) / segs
		for s = 1, segs do
			ang += rng:NextNumber(-0.55, 0.55)
			local to = from + base:VectorToWorldSpace(Vector3.new(math.cos(ang), 0, math.sin(ang))) * len
			local width = 0.75 * (1 - (s - 1) / segs) + 0.12
			local a, b = from, to
			task.delay((s - 1) * 0.025, groundStrip, a, b, width, if s <= 2 then wCfg.coreColor:Lerp(wCfg.primaryColor, 0.6) else wCfg.primaryColor, 2.2)
			from = to
		end
	end
	local holder = Primitives.newHolder(CFrame.new(pos + up), 2.4)
	Primitives.flashLight(holder, wCfg.primaryColor, 7, radius * 1.6, 2.2)
end

-- Halberd: piercing cone, a zig-zag bolt along the whole path, then a late crackle.
function SkillFX.stormCharge(from, to, duration, wCfg)
	local delta = to - from
	if delta.Magnitude < 0.5 then return end
	local dir = delta.Unit
	local holder = Primitives.newHolder(CFrame.new(from), duration + 1.4)
	local lance = Primitives.newStreak(holder, wCfg.primaryColor, 6)
	local core = Primitives.newStreak(holder, wCfg.coreColor, 10)
	Primitives.animate(duration + 0.2, function(u)
		local t = math.min(1, u * (duration + 0.2) / duration)
		local tip = delta * t + dir * 5
		local tail = delta * math.max(0, t - 0.55)
		local fade = math.clamp((u - 0.7) / 0.3, 0, 1)
		lance(tail, tip, 2.6 * (1 - fade), 0.1, 0.25 + 0.75 * fade)
		core(tail, tip, 0.7 * (1 - fade), 0.05, fade)
	end)
	for i = 1, 3 do
		task.delay(duration * i / 3, function()
			local at = from + delta * (i / 3)
			Primitives.shockRing(CFrame.lookAt(at, at + dir) * CFrame.Angles(math.pi / 2, 0, 0), 0.5, 5.5 - i, 0.6, wCfg.coreColor, 0.3)
		end)
	end
	local function zigzag(width, life)
		if not holder.Parent then return end
		local side = dir:Cross(Vector3.yAxis)
		local prev = Vector3.zero
		local n = math.max(4, math.floor(delta.Magnitude / 3))
		for i = 1, n do
			local point = delta * (i / n)
			if i < n then
				point += side * rng:NextNumber(-1.5, 1.5) + Vector3.new(0, rng:NextNumber(-1.2, 1.2), 0)
			end
			local draw = Primitives.newStreak(holder, wCfg.coreColor, 9)
			local a = prev
			Primitives.animate(life, function(u)
				local flicker = if u < 1 and rng:NextNumber() < 0.3 then 0.8 else u * u
				draw(a, point, width, width * 0.7, flicker)
			end)
			prev = point
		end
	end
	zigzag(0.3, 0.45)
	task.delay(duration + 0.25, function()
		zigzag(0.45, 0.2)
		for i = 1, 4 do
			SlashAndHitFX.elementBurst(Primitives.newHolder(CFrame.new(from + delta * (i / 4)), 1.0), wCfg, Vector3.zero, 0.8)
		end
	end)
end

-- Frozen translucent copy of the character's body.
local function afterImage(character, color, life)
	for _, part in character:GetChildren() do
		if part:IsA('BasePart') and part.Name ~= 'HumanoidRootPart' and part.Transparency < 1 then
			local ghost = part:Clone()
			if not ghost then continue end
			for _, child in ghost:GetChildren() do
				if not child:IsA('SpecialMesh') then child:Destroy() end
			end
			if ghost:IsA('MeshPart') then ghost.TextureID = '' end
			ghost.Anchored = true
			ghost.CanCollide = false
			ghost.CanQuery = false
			ghost.CanTouch = false
			ghost.CastShadow = false
			ghost.Material = Enum.Material.Neon
			ghost.Color = color
			ghost.Transparency = 0.45
			ghost.CFrame = part.CFrame
			ghost.Parent = Primitives.vfxFolder
			TweenService:Create(ghost, TweenInfo.new(life), { Transparency = 1 }):Play()
			Debris:AddItem(ghost, life + 0.05)
		end
	end
end

-- Katana: after-images during the dash, hanging cut lines, then all of them shatter together.
function SkillFX.phaseStep(character, from, to, dashTime, delayAfter, wCfg)
	if character then
		for i = 0, 3 do
			task.delay(dashTime * i / 4, afterImage, character, if i % 2 == 0 then wCfg.primaryColor else wCfg.secondaryColor, 0.45)
		end
	end
	local delta = to - from
	local holder = Primitives.newHolder(CFrame.new(from), dashTime + delayAfter + 0.8)
	local cuts = {}
	for i = 1, 7 do
		local mid = delta * ((i - 0.5) / 7)
		local axis = rng:NextUnitVector() * 3.2
		local draw = Primitives.newStreak(holder, wCfg.coreColor, 8)
		cuts[i] = { mid = mid, axis = axis }
		task.delay(dashTime * i / 7, draw, mid - axis, mid + axis, 0.02, 0.08, 0.35)
		task.delay(dashTime + delayAfter, function()
			if not holder.Parent then return end
			Primitives.animate(0.22, function(u)
				local k = 1 + 0.8 * Primitives.easeOut(u)
				draw(mid - axis * k, mid + axis * k, 0.05, 0.9 * (1 - u), u * u)
			end)
		end)
	end
	task.delay(dashTime + delayAfter, function()
		for _, c in cuts do
			SlashAndHitFX.elementBurst(Primitives.newHolder(CFrame.new(from + c.mid), 1.0), wCfg, Vector3.zero, 0.6)
		end
		Primitives.screenFlash(to, wCfg.primaryColor, 0.6)
	end)
end

return SkillFX
