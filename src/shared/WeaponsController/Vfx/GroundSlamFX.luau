--!strict
-- Scripted ground-textured seismic ripple crater VFX (slab rings, fissures, shockwaves, rubble, dust).
local Debris = game:GetService('Debris')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')

local Primitives = require(script.Parent:WaitForChild('Primitives'))
local vfxFolder = Primitives.vfxFolder
local makeVFXPart = Primitives.makeVFXPart
local orthonormalFrameFromNormal = Primitives.orthonormalFrameFromNormal
local gatherGroundTextures = Primitives.gatherGroundTextures
local applyGroundStyle = Primitives.applyGroundStyle

local GroundSlamFX = {}

-- Set true buat HP kentang: batu lebih sederhana, part jauh lebih sedikit.
GroundSlamFX.LowDetail = false

local WHITE_FACES = { Enum.NormalId.Right, Enum.NormalId.Left }

-- Warna & material bagian dalam batu yang kelihatan setelah tanah pecah.
local function innerLayer(mat, col)
	if mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass or mat == Enum.Material.Ground or mat == Enum.Material.Mud then
		return Enum.Material.Ground, Color3.fromRGB(92, 66, 46)
	elseif mat == Enum.Material.Sand or mat == Enum.Material.Sandstone then
		return Enum.Material.Sandstone, col:Lerp(Color3.fromRGB(112, 82, 52), 0.45)
	elseif mat == Enum.Material.Snow or mat == Enum.Material.Ice or mat == Enum.Material.Glacier then
		return Enum.Material.Glacier, col:Lerp(Color3.fromRGB(96, 132, 166), 0.45)
	end
	return Enum.Material.Slate, col:Lerp(Color3.fromRGB(30, 28, 30), 0.45)
end

local function newRock()
	return { parts = {}, offsets = {}, textures = {} }
end

local function addPiece(rock, style, size, offset, isTop, shade, className)
	local mat = if isTop then style.mat else style.inMat
	local col = if isTop then style.col else style.inCol
	col = col:Lerp(Color3.new(0, 0, 0), shade)
	local part = makeVFXPart(size, offset, col, mat, nil, 0, className)
	if isTop then
		if style.variant ~= '' then part.MaterialVariant = style.variant end
		part.Reflectance = style.reflectance
	end
	part.Parent = style.parent
	table.insert(rock.parts, part)
	table.insert(rock.offsets, offset)
	return part
end

local function addTexture(rock, style, part, face)
	for _, src in style.texList do
		local t = Instance.new('Texture')
		t.Texture = src.Texture
		t.Color3 = src.Color3
		t.StudsPerTileU = src.StudsPerTileU
		t.StudsPerTileV = src.StudsPerTileV
		t.Transparency = src.Transparency
		t.OffsetStudsU = math.random() * 8
		t.OffsetStudsV = math.random() * 8
		t.Face = face
		t.Parent = part
		table.insert(rock.textures, t)
	end
end

-- Satu permukaan segitiga = dua WedgePart. `center` dipakai buat menentukan sisi luar.
local function addTriangle(rock, style, a, b, c, center, isTop, shade)
	local outward = (b - a):Cross(c - a)
	if outward.Magnitude < 1e-4 then return end
	outward = outward.Unit
	if outward:Dot((a + b + c) / 3 - center) < 0 then outward = -outward end

	-- pastikan bc adalah sisi terpanjang
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b

	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local thick = style.thick
	local inset = outward * (-thick * 0.5)

	local halves = {
		{ Vector3.new(thick, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2 + inset, right, up, back) },
		{ Vector3.new(thick, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2 + inset, -right, up, -back) },
	}
	for _, half in halves do
		local cf = half[2]
		local part = addPiece(rock, style, half[1], cf, isTop, shade, 'WedgePart')
		if isTop then
			addTexture(rock, style, part, WHITE_FACES[if cf.RightVector:Dot(outward) >= 0 then 1 else 2])
		end
	end
end

local function rand(a, b)
	return a + (b - a) * math.random()
end

-- Bongkahan bersegi: alas lebar, puncak patah miring, sisi tidak rata.
-- sides = jumlah sudut (3..6), peak = tinggi ujung runcing relatif terhadap h.
local function buildRock(style, w, h, d, sides, peak, darken)
	local rock = newRock()
	local bottom, top = {}, {}
	local slope = rand(0.1, 0.35) * h
	for i = 1, sides do
		local ang = (i + rand(-0.28, 0.28)) / sides * math.pi * 2 + math.pi / sides
		local x, z = math.cos(ang), math.sin(ang)
		local kb, kt = rand(0.56, 0.72), rand(0.42, 0.68)
		bottom[i] = Vector3.new(x * w * kb, -h * 0.5, z * d * kb)
		top[i] = Vector3.new(x * w * kt, h * 0.5 + rand(-0.22, 0.18) * h - z * slope, z * d * kt)
	end
	local apex = Vector3.new(rand(-0.18, 0.18) * w, h * (0.5 + peak), rand(-0.22, 0.12) * d)
	local center = Vector3.zero
	local waist = nil
	if sides >= 5 then
		waist = {}
		for i = 1, sides do
			local mid = top[i] + (bottom[i] - top[i]) * rand(0.2, 0.42)
			local bulge = rand(0.85, 1.45)
			waist[i] = Vector3.new(mid.X * bulge, mid.Y, mid.Z * bulge)
		end
	end

	for i = 1, sides do
		local j = i % sides + 1
		addTriangle(rock, style, top[i], top[j], apex, center, true, darken + rand(0, 0.14))
		local shade = rand(0, 0.28) -- tiap sisi beda terang biar faset-nya kebaca
		if waist then
			-- kerak tipis warna tanah asli di atas, lapisan dalam bergerigi di bawahnya
			addTriangle(rock, style, waist[i], waist[j], top[j], center, true, darken + 0.3)
			addTriangle(rock, style, waist[i], top[j], top[i], center, true, darken + 0.38)
			addTriangle(rock, style, bottom[i], bottom[j], waist[j], center, false, shade)
			addTriangle(rock, style, bottom[i], waist[j], waist[i], center, false, shade + 0.1)
		else
			addTriangle(rock, style, bottom[i], bottom[j], top[j], center, false, shade)
			addTriangle(rock, style, bottom[i], top[j], top[i], center, false, shade + 0.05)
		end
	end
	-- isi tengah supaya tidak tembus pandang di sambungan
	addPiece(rock, style, Vector3.new(w, h * 1.5, d) * (if sides >= 5 then 0.55 else 0.32), CFrame.new(0, -h * 0.12, 0), false, 0.3)
	return rock
end

-- Serpihan runcing empat sisi (cuma 8 wedge), buat puing & cincin luar.
local function buildShard(style, w, h, d, darken, topChance)
	local rock = newRock()
	local v = {
		Vector3.new(rand(-0.15, 0.15) * w, h * 0.62, rand(-0.15, 0.15) * d),
		Vector3.new(-w * rand(0.45, 0.65), -h * 0.35, d * rand(0.3, 0.55)),
		Vector3.new(w * rand(0.45, 0.65), -h * rand(0.25, 0.45), d * rand(0.25, 0.5)),
		Vector3.new(rand(-0.2, 0.2) * w, -h * rand(0.3, 0.5), -d * rand(0.45, 0.65)),
	}
	local center = (v[1] + v[2] + v[3] + v[4]) / 4
	for i, face in { { 1, 2, 3 }, { 1, 3, 4 }, { 1, 4, 2 }, { 2, 4, 3 } } do
		addTriangle(rock, style, v[face[1]], v[face[2]], v[face[3]], center, i == 1 or math.random() < topChance, darken + rand(0, 0.22))
	end
	addPiece(rock, style, Vector3.new(w * 0.3, h * 0.3, d * 0.3), CFrame.new(center), false, 0.3)
	return rock
end

-- Gabungkan `child` ke `rock` dengan posisi lokal `at`.
local function attachRock(rock, child, at)
	for i, part in child.parts do
		table.insert(rock.parts, part)
		table.insert(rock.offsets, at * child.offsets[i])
	end
	table.move(child.textures, 1, #child.textures, #rock.textures + 1, rock.textures)
end

local function moveRock(rock, cf)
	local cfs = table.create(#rock.parts)
	for i, offset in rock.offsets do
		cfs[i] = cf * offset
	end
	workspace:BulkMoveTo(rock.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function fadeRock(rock, alpha)
	for _, part in rock.parts do
		part.Transparency = alpha
	end
	for _, t in rock.textures do
		t.Transparency = math.max(t.Transparency, alpha)
	end
end

-- Tata letak retakan di bidang tanah (x, z). Tiap node: posisi, jarak tempuh d, dan setengah lebar w.
local function buildCrackPaths(radius, angles, sc, low)
	local paths, mains = {}, {}
	local function node(x, z, d, w)
		return { x = x, z = z, d = d, w = w }
	end

	-- ranting: jalan zig-zag dari satu node ke arah tertentu
	local function branch(from, heading, length, width, steps, kind)
		local nodes = { node(from.x, from.z, from.d, width) }
		local x, z, d = from.x, from.z, from.d
		for k = 1, steps do
			local step = length / steps * rand(0.7, 1.3)
			local h = heading + (if k % 2 == 0 then -1 else 1) * rand(0.2, 0.65)
			x += math.cos(h) * step
			z += math.sin(h) * step
			d += step
			nodes[k + 1] = node(x, z, d, width * (1 - k / steps))
		end
		table.insert(paths, { nodes = nodes, kind = kind })
		return nodes
	end

	local steps = if low then 5 else 8
	for i, ang in angles do
		local length = radius * rand(0.85, 1.22)
		local nodes = { node(0, 0, 0, 0.34 * sc) }
		local side = if math.random() < 0.5 then 1 else -1
		for k = 1, steps do
			local f = k / steps
			local r = length * f * (if k < steps then rand(0.93, 1.07) else 1)
			side = -side
			local a = ang + side * rand(0.25, 1) * math.min(0.22, 0.95 * sc / r)
			local x, z = math.cos(a) * r, math.sin(a) * r
			local prev = nodes[k]
			local d = prev.d + math.sqrt((x - prev.x) ^ 2 + (z - prev.z) ^ 2)
			nodes[k + 1] = node(x, z, d, 0.34 * sc * (1 - f) ^ 0.7)
		end
		mains[i] = nodes
		table.insert(paths, { nodes = nodes, kind = 'main' })

		for b = 1, if low then 1 else 3 do
			local k = math.min(steps, 1 + b * 2 - math.random(0, 1))
			local from, prev = nodes[k], nodes[k - 1] or nodes[k]
			local heading = math.atan2(from.z - prev.z, from.x - prev.x)
			if k == 1 then heading = ang end
			local turn = (if b % 2 == 0 then -1 else 1) * rand(0.6, 1.15)
			local twig = branch(from, heading + turn, radius * rand(0.16, 0.34), from.w * 0.65, 4, 'branch')
			if not low and math.random() < 0.6 then
				branch(twig[3], heading + turn * rand(1.5, 2.1), radius * rand(0.07, 0.14), twig[3].w * 0.7, 2, 'twig')
			end
		end
	end

	-- retakan melingkar putus-putus yang menyambung antar retakan utama
	for _, frac in if low then { 0.55 } else { 0.34, 0.66 } do
		local k = math.clamp(math.floor(frac * steps) + 1, 2, steps)
		for i, nodes in mains do
			if math.random() < 0.3 then continue end
			local a, b = nodes[k], mains[i % #mains + 1][k]
			local link = { node(a.x, a.z, a.d, a.w * 0.45) }
			for s = 1, 3 do
				local t = s / 4
				local x, z = a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t
				local len = math.max(0.1, math.sqrt(x * x + z * z))
				local push = 1 + (math.sin(t * math.pi) * 0.12) + rand(-0.07, 0.07)
				local target = math.sqrt(a.x * a.x + a.z * a.z) * push
				link[s + 1] = node(x / len * target, z / len * target, a.d + (b.d - a.d) * t + math.sin(t * math.pi) * 2, a.w * 0.3)
			end
			link[5] = node(b.x, b.z, b.d, b.w * 0.45)
			table.insert(paths, { nodes = link, kind = 'link' })
		end
	end
	return paths
end

-- Lapisan retakan, dari bawah ke atas: bibir gelap, pendar, lava, inti putih panas.
local CRACK_LAYERS = {
	{ name = 'lip', width = 4.2, height = 0.07, alpha = 0.15, bright = 1, emit = 0 },
	{ name = 'halo', width = 7.0, height = 0.085, alpha = 0.82, bright = 3, emit = 1 },
	{ name = 'lava', width = 2.0, height = 0.10, alpha = 0.05, bright = 3.5, emit = 1 },
	{ name = 'core', width = 0.7, height = 0.115, alpha = 0.0, bright = 8, emit = 1 },
}

GroundSlamFX._buildCrackPaths = buildCrackPaths
GroundSlamFX._buildRock = buildRock
GroundSlamFX._buildShard = buildShard

-- Spawns purely scripted Roblox Ground-Textured Seismic Ripple Crater:
-- concentric staggered ground-textured slab waves erupting outward, recessed dark basin,
-- organic zig-zag glowing fissure veins, flat multi-segment shockwave ring, angular
-- ground-textured rubble wedges, dust wave ring, and bounce lighting.
function GroundSlamFX.spawnGroundSlam(hitPos, groundNormal, groundMat, groundCol, wCfg, scale, groundInst)
	local sc = math.clamp(scale or 1.0, 0.55, 2.2)
	local radius = (wCfg.slamRadius or 15.0) * sc
	local randYaw = math.random() * math.pi * 2
	local baseCF = orthonormalFrameFromNormal(hitPos, groundNormal, Vector3.new(0, 0, -1)) * CFrame.Angles(0, randYaw, 0)
	local texList = gatherGroundTextures(groundInst)
	local matVariant = if groundInst and groundInst:IsA('BasePart') then groundInst.MaterialVariant else ''
	local reflectance = if groundInst and groundInst:IsA('BasePart') then groundInst.Reflectance else 0
	local effMat = if groundInst and groundInst:IsA('BasePart') then groundInst.Material else (groundMat or Enum.Material.Slate)
	local effCol = if groundInst and groundInst:IsA('BasePart') then groundInst.Color else (groundCol or Color3.fromRGB(110, 110, 114))
	local isMetal = (effMat == Enum.Material.Metal or effMat == Enum.Material.DiamondPlate or effMat == Enum.Material.CorrodedMetal)

	local crater = Instance.new('Model')
	crater.Name = 'GroundSlamRipple'
	crater.Parent = vfxFolder

	-- 1. Sunken inner impact basin disc matching exact ground texture (darkened slightly for depth)
	local basinSz = Vector3.new(0.06, radius * 0.72, radius * 0.72)
	local basin = makeVFXPart(
		basinSz, baseCF * CFrame.new(0, 0.025, 0) * CFrame.Angles(0, 0, math.pi / 2),
		effCol, effMat, Enum.PartType.Cylinder, 0.06
	)
	applyGroundStyle(basin, effMat, effCol, matVariant, reflectance, texList, 0.50, false)
	basin.Parent = crater
	task.delay(2.2, function()
		if basin.Parent then
			TweenService:Create(basin, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
			for _, t in basin:GetChildren() do
				if t:IsA('Texture') then
					TweenService:Create(t, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
				end
			end
		end
	end)

	-- 2. Cincin bongkahan: pahlawan di dalam, bongkahan sedang, lalu serpihan luar
	local inMat, inCol = innerLayer(effMat, effCol)
	local style = {
		mat = effMat, col = effCol, inMat = inMat, inCol = inCol,
		variant = matVariant, reflectance = reflectance, texList = texList,
		thick = 0.06 * sc, parent = crater,
	}
	local low = GroundSlamFX.LowDetail

	local ripples = {}
	local function addRing(kind, count, rFrac, widthMul, depthMul, thickness, liftMax, tiltDeg, delayBase, holdSec, darken)
		local r = radius * rFrac
		local arcW = (2 * math.pi * r / count)
		for i = 1, count do
			local a = ((i - 1) / count) * math.pi * 2 + (math.random() - 0.5) * (0.34 / count)
			local big = rand(0.8, 1.25) -- ukuran tidak seragam
			local w = arcW * widthMul * big
			local d = depthMul * sc * big
			local h = thickness * sc * rand(0.8, 1.3)

			local rock
			if kind == 'hero' then
				rock = buildRock(style, w, h, d, if low then 3 else 5, rand(0.15, 0.55), darken)
				-- taring batu yang nongol dari belakang bongkahan
				local fang = buildShard(style, w * 0.42, h * rand(1.2, 1.9), d * 0.35, darken + 0.08, 0.15)
				attachRock(rock, fang, CFrame.new(rand(-0.4, 0.4) * w, h * 0.3, d * rand(0.25, 0.45)) * CFrame.Angles(rand(0.1, 0.45), rand(-1, 1), rand(-0.35, 0.35)))
			elseif kind == 'mid' then
				rock = if low then buildShard(style, w, h * 1.5, d, darken, 0.3) else buildRock(style, w, h, d, 3, rand(0.1, 0.45), darken)
			else
				rock = buildShard(style, w, h * rand(1.3, 2.0), d * 0.75, darken, 0.35)
			end
			if kind ~= 'outer' and not low then
				for _ = 1, 2 do -- kerikil nempel di kaki bongkahan
					local s = rand(0.18, 0.42) * sc
					addPiece(rock, style, Vector3.new(s, s * 0.7, s * 1.2),
						CFrame.new(rand(-0.6, 0.6) * w, -h * 0.1, (if math.random() < 0.5 then -1 else 1) * d * rand(0.5, 0.72))
							* CFrame.Angles(rand(0, 6), rand(0, 6), rand(0, 6)),
						math.random() < 0.4, rand(0, 0.25))
				end
			end

			local radial = Vector3.new(math.cos(a), 0, math.sin(a))
			local yaw = math.atan2(radial.X, radial.Z)
			local slotCF = baseCF * CFrame.new(radial * (r + rand(-0.35, 0.35) * sc)) * CFrame.Angles(0, yaw, 0)
			local yawJitter = (math.random() - 0.5) * math.rad(26)
			local rollJitter = (math.random() - 0.5) * math.rad(20)
			local startY = -h * 1.8
			moveRock(rock, slotCF * CFrame.new(0, startY, 0))

			table.insert(ripples, {
				rock = rock,
				slotCF = slotCF,
				startY = startY,
				peakLift = liftMax * sc * rand(0.8, 1.2),
				peakTilt = math.rad(tiltDeg * rand(0.75, 1.3)),
				yawJitter = yawJitter,
				rollJitter = rollJitter,
				start = os.clock() + math.random() * 0.035,
				riseDur = 0.17 + rFrac * 0.06,
				holdDur = holdSec,
				sinkDur = if holdSec > 0.5 then 0.95 else 0.5,
				settleAsRim = (holdSec > 0.5),
			})
		end
	end

	-- cincin luar dibuat belakangan supaya beban spawn tidak numpuk di satu frame
	local innerCount = math.clamp(math.floor(wCfg.slamCraterWedges or 10), 8, 11)
	addRing('hero', innerCount, 0.40, 1.02, 2.6, 1.6, 1.25, -34, 0.00, 1.95, 0.08)
	task.delay(0.07, function()
		if crater.Parent then addRing('mid', innerCount + 3, 0.69, 1.0, 2.0, 1.0, 0.75, -24, 0.07, 0.3, 0.04) end
	end)
	task.delay(0.15, function()
		if crater.Parent then addRing('outer', innerCount + 6, 1.00, 0.85, 1.8, 0.75, 0.42, -18, 0.15, 0.16, 0) end
	end)

	-- Lantai retak: lempengan segitiga miring di dalam kawah
	local crackCount = if low then 6 else 9
	local crackAngles = {}
	for i = 1, crackCount do
		crackAngles[i] = (i + rand(-0.18, 0.18)) / crackCount * math.pi * 2
	end

	local plateRock = newRock()
	for i = 1, crackCount do
		local margin = math.pi * 2 / crackCount * 0.17
		local a0 = crackAngles[i] + margin
		local a1 = crackAngles[i % crackCount + 1] + (if i == crackCount then math.pi * 2 else 0) - margin
		local r0, r1 = radius * rand(0.05, 0.12), radius * rand(0.24, 0.33)
		local p0 = Vector3.new(math.cos((a0 + a1) / 2) * r0, 0.06, math.sin((a0 + a1) / 2) * r0)
		local p1 = Vector3.new(math.cos(a0) * r1, rand(0.15, 0.7) * sc, math.sin(a0) * r1)
		local p2 = Vector3.new(math.cos(a1) * r1, rand(0.15, 0.7) * sc, math.sin(a1) * r1)
		addTriangle(plateRock, style, p0, p1, p2, (p0 + p1 + p2) / 3 - Vector3.yAxis, true, rand(0.15, 0.4))
	end
	moveRock(plateRock, baseCF)
	task.delay(2.3, function()
		Primitives.animate(1.0, function(u)
			if not crater.Parent then return end
			moveRock(plateRock, baseCF * CFrame.new(0, -1.1 * sc * u * u, 0))
			fadeRock(plateRock, u)
		end)
	end)

	-- 3. Retakan magma: merambat dari pusat, berdenyut, lalu mendingin
	local crackHolder = Primitives.newHolder(baseCF, 3.8)
	local lipColor = effCol:Lerp(Color3.new(0, 0, 0), 0.82)
	local layerColor = { lip = lipColor, halo = wCfg.primaryColor, lava = wCfg.primaryColor, core = wCfg.coreColor }
	local strips, emberNodes = {}, {}

	for _, path in buildCrackPaths(radius, crackAngles, sc, low) do
		local nodes = path.nodes
		for _, layer in CRACK_LAYERS do
			-- ranting kecil cukup dua lapis biar hemat
			if path.kind ~= 'main' and (layer.name == 'halo' or layer.name == 'lip') and (low or path.kind ~= 'branch') then
				continue
			end
			local atts = {}
			for i, n in nodes do
				local prev, nxt = nodes[i - 1] or n, nodes[i + 1] or n
				local tangent = Vector3.new(nxt.x - prev.x, 0, nxt.z - prev.z).Unit
				local att = Instance.new('Attachment')
				att.CFrame = CFrame.fromMatrix(Vector3.new(n.x, layer.height, n.z), tangent, Vector3.yAxis:Cross(tangent))
				att.Parent = crackHolder
				atts[i] = att
			end
			for i = 1, #nodes - 1 do
				local beam = Instance.new('Beam')
				beam.Attachment0, beam.Attachment1 = atts[i], atts[i + 1]
				beam.FaceCamera = false
				beam.Segments = 1
				beam.Color = ColorSequence.new(layerColor[layer.name])
				beam.LightEmission = layer.emit
				beam.LightInfluence = 1 - layer.emit
				beam.Brightness = layer.bright
				beam.Width0, beam.Width1 = 0, 0
				beam.Transparency = NumberSequence.new(layer.alpha)
				beam.Parent = crackHolder
				table.insert(strips, { beam = beam, layer = layer, a = nodes[i], b = nodes[i + 1] })
			end
		end
		if path.kind == 'main' then
			table.insert(emberNodes, nodes[3])
			table.insert(emberNodes, nodes[5])
		end
	end

	local emitters = {}
	for _, n in emberNodes do
		local att = Instance.new('Attachment')
		att.Position = Vector3.new(n.x, 0.2, n.z)
		att.Parent = crackHolder
		local e = Primitives.newEmitter(att, {
			color = ColorSequence.new(wCfg.coreColor, wCfg.primaryColor),
			size = NumberSequence.new(0.2 * sc, 0),
			lifetime = NumberRange.new(0.4, 1.0),
			speed = NumberRange.new(1.5, 5),
			spread = Vector2.new(35, 35),
			accel = Vector3.new(0, 5, 0),
			drag = 1.5,
		})
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = if low then 3 else 6
		table.insert(emitters, e)
	end

	-- genangan magma di titik tumbukan
	local pool = makeVFXPart(
		Vector3.new(0.05, 1, 1), baseCF * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2),
		wCfg.coreColor, Enum.Material.Neon, Enum.PartType.Cylinder, 0.1
	)
	pool.Parent = crackHolder
	local glow = Instance.new('PointLight')
	glow.Color = wCfg.primaryColor
	glow.Range = math.min(30, radius)
	glow.Parent = pool

	local LIFE, COOL_AT = 3.3, 1.7
	local reach = radius * 1.7
	Primitives.animate(LIFE, function(u)
		local t = u * LIFE
		local front = reach * Primitives.easeOut(math.min(1, t / 0.32), 2)
		local cool = math.clamp((t - COOL_AT) / (LIFE - COOL_AT), 0, 1)

		-- lebar: ujung rambatan lancip, plus gelombang panas yang mengalir ke luar
		local function widthAt(n, layer)
			local grow = math.clamp((front - n.d) / 2.5, 0, 1)
			local wave = 0
			if layer.name ~= 'lip' then
				wave = math.max(0, math.sin(n.d * 0.75 - t * 11)) ^ 4 * 0.8 + math.noise(n.d * 1.7, t * 7) * 0.45
				wave -= cool * 0.5
			end
			return n.w * layer.width * grow * math.max(0, 1 + wave)
		end

		local fade = {}
		for _, layer in CRACK_LAYERS do
			local f = if layer.name == 'lip' then math.clamp((cool - 0.6) / 0.4, 0, 1) else cool * cool
			fade[layer.name] = NumberSequence.new(layer.alpha + (1 - layer.alpha) * f)
		end
		local hot = math.min(1, cool * 1.6)
		local color = {
			core = ColorSequence.new(wCfg.coreColor:Lerp(wCfg.primaryColor, hot)),
			lava = ColorSequence.new(wCfg.primaryColor:Lerp(wCfg.secondaryColor, hot)),
			halo = ColorSequence.new(wCfg.primaryColor:Lerp(wCfg.secondaryColor, hot)),
		}

		for _, s in strips do
			local name = s.layer.name
			s.beam.Width0 = widthAt(s.a, s.layer)
			s.beam.Width1 = widthAt(s.b, s.layer)
			if cool > 0 then -- warna & transparansi baru berubah saat mendingin
				s.beam.Transparency = fade[name]
				if color[name] then s.beam.Color = color[name] end
			end
		end

		if t > COOL_AT then
			for _, e in emitters do
				e.Rate = 0
			end
		end

		local flicker = 1 + math.noise(t * 9, 3.3) * 0.5
		local size = radius * 0.2 * Primitives.easeOut(math.min(1, t / 0.2)) * (1 - cool) * flicker
		pool.Size = Vector3.new(0.05, size, size)
		pool.Transparency = 0.1 + 0.9 * cool
		glow.Brightness = 3 * flicker * (1 - cool)
	end)

	-- 4. Shockwave berlapis: cincin mulus, kilat inti, pilar cahaya, garis energi naik
	local up = baseCF.UpVector
	Primitives.shockRing(baseCF * CFrame.new(0, 0.3, 0), 1.5 * sc, radius * 1.2, 3.2 * sc, wCfg.primaryColor, 0.45, 4)
	Primitives.shockRing(baseCF * CFrame.new(0, 0.4, 0), 1.0 * sc, radius * 1.05, 0.7 * sc, wCfg.coreColor, 0.34, 8)
	task.delay(0.09, function()
		Primitives.shockRing(baseCF * CFrame.new(0, 0.9, 0), 1.2 * sc, radius * 1.55, 1.1 * sc, wCfg.coreColor, 0.55, 3)
	end)

	local burstHolder = Primitives.newHolder(baseCF, 1.2)
	local flash = makeVFXPart(Vector3.one * sc, baseCF, wCfg.coreColor, Enum.Material.Neon, Enum.PartType.Ball, 0)
	flash.Parent = crater
	Primitives.animate(0.18, function(u)
		flash.Size = Vector3.one * (2 + radius * 0.6 * Primitives.easeOut(u)) * sc
		flash.Transparency = 0.1 + 0.9 * u
	end, function()
		flash:Destroy()
	end)

	local pillar = Primitives.newStreak(burstHolder, wCfg.primaryColor, 3)
	local pillarCore = Primitives.newStreak(burstHolder, wCfg.coreColor, 7)
	Primitives.animate(0.5, function(u)
		local top = Vector3.new(0, radius * 1.15 * Primitives.easeOut(u, 4), 0)
		local thin = (1 - u) ^ 2
		pillar(Vector3.zero, top, 5.5 * sc * thin, 1.0 * sc * thin, 0.35 + 0.65 * u)
		pillarCore(Vector3.zero, top, 1.8 * sc * thin, 0.1, u)
	end)

	local lines = {}
	for i = 1, 14 do
		local a = math.random() * math.pi * 2
		local dist = radius * (0.2 + math.random() * 0.65)
		lines[i] = {
			base = Vector3.new(math.cos(a) * dist, 0, math.sin(a) * dist),
			height = (3 + math.random() * 6) * sc,
			lag = math.random() * 0.3,
			draw = Primitives.newStreak(burstHolder, if i % 3 == 0 then wCfg.coreColor else wCfg.primaryColor, 5),
		}
	end
	Primitives.animate(0.65, function(u)
		for _, l in lines do
			local v = math.clamp((u - l.lag) / (1 - l.lag), 0, 1)
			local y1 = l.height * Primitives.easeOut(v)
			local y0 = l.height * v * v
			l.draw(l.base + Vector3.new(0, y0, 0), l.base + Vector3.new(0, y1, 0), 0, 0.22 * sc * (1 - v), if v <= 0 then 1 else v * v)
		end
	end)

	Primitives.screenFlash(hitPos, wCfg.primaryColor, math.min(1.2, sc), radius * 5)

	-- 5. Puing: serpihan batu beneran, beberapa bongkah besar dengan jejak debu
	local debrisCount = math.clamp(math.floor((wCfg.slamDebrisCount or 14) * math.min(1.4, sc)), 10, 22)
	if low then debrisCount = 10 end
	local chunks = {}
	for i = 1, debrisCount do
		local big = i <= 4
		local s = (if big then rand(1.1, 1.7) else rand(0.45, 0.95)) * sc
		local rock = if big and not low
			then buildRock(style, s, s * 0.7, s * 1.1, 4, rand(0.15, 0.4), rand(0.05, 0.2))
			else buildShard(style, s, s * rand(0.8, 1.3), s, rand(0.05, 0.25), 0.3)

		local ang = math.random() * math.pi * 2
		local radial = baseCF.RightVector * math.cos(ang) + baseCF.LookVector * math.sin(ang)
		local startPos = hitPos + groundNormal * (0.4 + math.random() * 0.6) + radial * (1.1 + math.random() * 1.8)
		moveRock(rock, CFrame.new(startPos))

		if big or i % 4 == 0 then
			local host = rock.parts[#rock.parts]
			local a0 = Instance.new('Attachment'); a0.Position = Vector3.new(0, s * 0.3, 0); a0.Parent = host
			local a1 = Instance.new('Attachment'); a1.Position = Vector3.new(0, -s * 0.3, 0); a1.Parent = host
			local trail = Instance.new('Trail')
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(effCol:Lerp(Color3.new(1, 1, 1), 0.3))
			trail.Transparency = NumberSequence.new(0.45, 1)
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Lifetime = 0.22
			trail.Parent = host
		end

		local heft = if big then 0.72 else 1
		table.insert(chunks, {
			rock = rock, pos = startPos,
			vel = (radial * rand(10, 25) + groundNormal * rand(18, 34)) * math.sqrt(sc) * heft,
			rot = Vector3.new(rand(-10, 10), rand(-10, 10), rand(-10, 10)) * heft,
			ang = Vector3.new(rand(0, 6), rand(0, 6), rand(0, 6)),
			rest = s * 0.3,
			life = rand(1.3, 2.1),
		})
	end

	-- Satu loop Heartbeat menggerakkan semua bongkahan & puing
	local t0 = os.clock()
	local animConn
	animConn = RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local elapsed = now - t0

		for _, r in ripples do
			local localT = now - r.start
			if r.done or localT < 0 then continue end
			local y, tilt, fade = r.peakLift, r.peakTilt, 0
			if localT < r.riseDur then
				-- nyembul cepat dengan sedikit overshoot
				local u = localT / r.riseDur - 1
				local e = 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2
				y = r.startY + (r.peakLift - r.startY) * e
				tilt = r.peakTilt * e
			elseif localT < r.riseDur + r.holdDur then
				if r.settled then continue end
				if r.settleAsRim then
					local after = localT - r.riseDur
					tilt = r.peakTilt + math.sin(after * 38) * math.exp(-after * 9) * 0.07
					r.settled = after > 0.6
				end
			elseif localT < r.riseDur + r.holdDur + r.sinkDur then
				local u = (localT - r.riseDur - r.holdDur) / r.sinkDur
				local e = u * u * (3 - 2 * u)
				y = r.peakLift + (r.startY - r.peakLift) * e
				tilt = r.peakTilt * (1 - e * 0.7)
				fade = math.clamp((u - 0.45) / 0.55, 0, 1)
			else
				r.done = true
				fadeRock(r.rock, 1)
				continue
			end
			moveRock(r.rock, r.slotCF * CFrame.new(0, y, 0) * CFrame.Angles(tilt, r.yawJitter, r.rollJitter))
			if fade > 0 then fadeRock(r.rock, fade) end
		end

		for _, ch in chunks do
			if ch.done then continue end
			if elapsed >= ch.life then
				ch.done = true
				for _, part in ch.rock.parts do
					part:Destroy()
				end
				continue
			end
			ch.vel += Vector3.new(0, -68 * dt, 0)
			ch.pos += ch.vel * dt
			local height = (ch.pos - hitPos):Dot(up)
			if height < ch.rest then
				ch.pos += up * (ch.rest - height)
				local vn = ch.vel:Dot(up)
				ch.vel = (ch.vel - up * vn) * 0.52 + up * math.abs(vn) * 0.34
				ch.rot *= 0.6
			end
			ch.ang += ch.rot * dt
			moveRock(ch.rock, CFrame.new(ch.pos) * CFrame.Angles(ch.ang.X, ch.ang.Y, ch.ang.Z))
			if elapsed > ch.life * 0.65 then
				fadeRock(ch.rock, math.clamp((elapsed - ch.life * 0.65) / (ch.life * 0.35), 0, 1))
			end
		end

		if elapsed > 4.2 then
			animConn:Disconnect()
		end
	end)

	-- 6. Ground-tinted dust wave + ember sparks + warm bounce light
	local att = Instance.new('Attachment')
	att.WorldPosition = hitPos + groundNormal * 0.35
	att.Parent = workspace.Terrain

	local dust = Instance.new('ParticleEmitter')
	dust.Texture = 'rbxasset://textures/particles/smoke_main.dds'
	dust.Color = ColorSequence.new(effCol:Lerp(Color3.new(0.86, 0.86, 0.86), 0.35), wCfg.primaryColor)
	dust.LightEmission = 0.20
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8 * sc), NumberSequenceKeypoint.new(0.45, 5.2 * sc), NumberSequenceKeypoint.new(1, 7.6 * sc) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(0.55, 0.64), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.6, 1.15)
	dust.Speed = NumberRange.new(14 * sc, 30 * sc)
	dust.SpreadAngle = Vector2.new(84, 84)
	dust.Drag = 4.2; dust.Acceleration = Vector3.new(0, 4.5, 0)
	dust.Rotation = NumberRange.new(0, 360); dust.RotSpeed = NumberRange.new(-90, 90); dust.Rate = 0
	dust.Parent = att
	dust:Emit(math.floor(20 * math.min(1.6, sc)))

	local sparks = Instance.new('ParticleEmitter')
	sparks.Texture = 'rbxasset://textures/particles/sparkles_main.dds'
	sparks.Color = ColorSequence.new(wCfg.coreColor, wCfg.primaryColor)
	sparks.LightEmission = 1; sparks.LightInfluence = 0; sparks.Brightness = 4.0
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.44 * sc), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	sparks.Lifetime = NumberRange.new(0.35, 0.85)
	sparks.Speed = NumberRange.new(20 * sc, 44 * sc)
	sparks.SpreadAngle = Vector2.new(72, 72)
	sparks.Drag = 2.8; sparks.Acceleration = Vector3.new(0, -34, 0); sparks.Rate = 0
	sparks.Parent = att
	sparks:Emit(math.floor(28 * math.min(1.6, sc)))

	Primitives.flashLight(att, wCfg.primaryColor, 7.0 * sc, math.min(48, radius * 2), 0.7)

	-- Gelombang debu yang benar-benar menyebar keluar dari pusat
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		local radial = Vector3.new(math.cos(a), 0, math.sin(a))
		local puffHolder = Primitives.newHolder(baseCF * CFrame.lookAt(radial * radius * 0.3 + Vector3.new(0, 0.6, 0), radial * radius + Vector3.new(0, 0.6, 0)), 1.6)
		Primitives.newEmitter(puffHolder, {
			texture = 'rbxasset://textures/particles/smoke_main.dds',
			color = ColorSequence.new(effCol:Lerp(Color3.new(0.86, 0.86, 0.86), 0.35)),
			size = NumberSequence.new(1.6 * sc, 5.5 * sc),
			transparency = NumberSequence.new(0.4, 1),
			lifetime = NumberRange.new(0.55, 1.0),
			speed = NumberRange.new(radius * 1.6, radius * 2.6),
			spread = Vector2.new(14, 8),
			drag = 4.5,
			emission = 0,
			influence = 1,
			brightness = 1,
		}):Emit(3)
	end

	local embers = Primitives.newEmitter(att, {
		color = ColorSequence.new(wCfg.coreColor, wCfg.secondaryColor),
		size = NumberSequence.new(0.3 * sc, 0),
		lifetime = NumberRange.new(0.8, 1.5),
		speed = NumberRange.new(3, 11 * sc),
		spread = Vector2.new(180, 180),
		accel = Vector3.new(0, 7, 0),
		drag = 2,
	})
	embers:Emit(math.floor(24 * math.min(1.6, sc)))

	Debris:AddItem(att, 1.9)
	Debris:AddItem(crater, 4.4)
end

return GroundSlamFX
