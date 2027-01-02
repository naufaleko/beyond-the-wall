--!strict
-- Signature visuals for each weapon's E skill. All procedural, no extra assets.
local Debris = game:GetService('Debris')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local SlashAndHitFX = require(script.Parent:WaitForChild('SlashAndHitFX'))
local GroundSlamFX = require(script.Parent:WaitForChild('GroundSlamFX'))
local GroundFracture = require(script.Parent:WaitForChild('GroundFracture'))

local SkillFX = {}
local rng = Random.new()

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

-- Flames and smoke that come out of the split floor.
local function trenchFire(at: Vector3, width: number, wCfg)
	local low = GroundSlamFX.LowDetail
	local holder = Primitives.newHolder(CFrame.new(at), 2.6)
	local att = Instance.new('Attachment')
	att.Position = Vector3.new(0, 0.2, 0)
	att.Parent = holder
	local flames = Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor), size = NumberSequence.new(0.07 * width, 0),
		transparency = NumberSequence.new(0.1, 1), lifetime = NumberRange.new(0.3, 0.6), speed = NumberRange.new(3, 8),
		accel = Vector3.new(0, 14, 0), brightness = 5,
	})
	local smoke = Primitives.newEmitter(att, {
		texture = SMOKE, color = ColorSequence.new(Color3.fromRGB(58, 46, 40)), size = NumberSequence.new(1.0, 3.6),
		transparency = NumberSequence.new(0.65, 1), lifetime = NumberRange.new(0.7, 1.3), speed = NumberRange.new(2, 4),
		emission = 0, brightness = 1,
	})
	flames:Emit(if low then 4 else 9)
	smoke:Emit(if low then 1 else 2)
	for i = 1, if low then 2 else 5 do
		task.delay(i * 0.22, function()
			if holder.Parent then flames:Emit(if low then 1 else math.max(1, 5 - i)) end
		end)
	end
end

-- The floor splits to a widening V right behind the wave. Returns the group and the radius of the crater at its end.
local function splitFloor(origin: Vector3, dir: Vector3, range: number, width: number, duration: number, wCfg, power: number): (any, number)
	local group = {}
	local endRadius = width * (0.45 + 0.2 * power)
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - origin).Magnitude > 260 then return group, endRadius end
	local params = GroundFracture.rayParams()
	local function groundAt(d: number): RaycastResult?
		return GroundFracture.castFloor(origin + dir * d, Vector3.yAxis, 1, 13, params)
	end
	local start = groundAt(1.5)
	if not start then return group, endRadius end
	-- A wave that flies off a ledge only splits the floor up to the ledge
	local length = range - endRadius * 0.75
	for _, share in { 1, 0.75, 0.5, 0.3 } do
		local finish = groundAt(length * share)
		if finish and math.abs(finish.Position.Y - start.Position.Y) < length * share * 0.6 then
			local low = GroundSlamFX.LowDetail
			GroundFracture.trail(start.Position, finish.Position, width * (0.75 + 0.25 * power), duration * length * share / range,
				GroundFracture.styleOf(start.Instance, start.Material, nil), params, {
					hot = wCfg.primaryColor,
					core = wCfg.coreColor,
					glowSec = 1.9,
					hold = 2.7,
					debris = if low then 5 else 10 + math.floor(8 * power),
					low = low,
					shadows = GroundSlamFX.Shadows and not low,
					group = group,
				})
			break
		end
	end
	return group, endRadius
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

	local group, endRadius = splitFloor(origin, dir, range, width, duration, wCfg, power)
	local params = GroundFracture.rayParams()
	local nextFire = 2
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

		if travelled >= nextFire then
			nextFire = travelled + (if low then 5 else 3)
			local hit = GroundFracture.castFloor(origin + dir * travelled, Vector3.yAxis, 1, 13, params)
			if hit then trenchFire(hit.Position, width, wCfg) end
		end
	end, function()
		-- the wave bursts where it dies
		local finish = origin + dir * range
		local burst = Primitives.newHolder(CFrame.new(finish), 1.2)
		SlashAndHitFX.elementBurst(burst, wCfg, Vector3.zero, 1.4 + power)
		Primitives.flashLight(burst, wCfg.coreColor, 9, 26, 0.35)
		local hit = GroundFracture.castFloor(finish, Vector3.yAxis, 1, 13, params)
		if hit then
			GroundSlamFX.play(hit.Position, hit.Normal, {
				radius = endRadius,
				primary = wCfg.primaryColor,
				core = wCfg.coreColor,
				molten = true,
				hold = 2.5,
				debris = 12,
				group = group,
			})
		end
	end)
	Primitives.flashLight(holder, wCfg.primaryColor, 8, 26, duration)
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
