--!strict

-- Watertight 3D-SDF Smooth Voxel Writer for South Jakarta 2.3 km x 2.3 km (2048 x 2048 voxels)
-- Each band payload packs 130 x 2048 uint16 columns (1 north halo row + 128 active rows + 1 south halo row).
-- Uses perpendicular 3D signed-distance occupancy (dy / sqrt(1 + |grad h|^2)) plus a solid min9NeighborTopVy - 4 core
-- so steep volcanic caldera and river canyon cliffs render smooth and 100% watertight on Roblox's 4-stud voxel grid.
local JakartaStudioVoxelWriter = {}

local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local LUT = table.create(256, 0)
for i = 1, #ALPHA do
	LUT[string.byte(ALPHA, i)] = i - 1
end

local AIR = Enum.Material.Air
local WATER = Enum.Material.Water
-- Voxel Y = -7 spans world Y = [-28.0, -24.0], placing sunken Ciliwung river surface at Y = -24.0 studs
local WATER_VY = -7
local PACKED_ROWS = 130
local ROW_COLS = 2048

local MATS: { [number]: Enum.Material } = {
	[1] = Enum.Material.Grass,
	[2] = Enum.Material.LeafyGrass,
	[3] = Enum.Material.Ground,
	[4] = Enum.Material.Mud,
	[5] = Enum.Material.Asphalt,
	[6] = Enum.Material.Cobblestone,
	[7] = Enum.Material.Rock,
	[8] = Enum.Material.Basalt,
	[9] = Enum.Material.CrackedLava,
}

local function decodeBandToBuffer(b64: string): buffer
	local nChars = #b64
	local outBytes = PACKED_ROWS * ROW_COLS * 2
	local buf = buffer.create(outBytes)
	local outIdx = 0
	local i = 1
	while i <= nChars - 4 do
		local c0 = LUT[string.byte(b64, i)]
		local c1 = LUT[string.byte(b64, i + 1)]
		local c2 = LUT[string.byte(b64, i + 2)]
		local c3 = LUT[string.byte(b64, i + 3)]
		local n = c0 * 262144 + c1 * 4096 + c2 * 64 + c3
		buffer.writeu8(buf, outIdx, bit32.rshift(n, 16))
		buffer.writeu8(buf, outIdx + 1, bit32.band(bit32.rshift(n, 8), 0xFF))
		buffer.writeu8(buf, outIdx + 2, bit32.band(n, 0xFF))
		outIdx += 3
		i += 4
	end
	if i <= nChars then
		local c0 = LUT[string.byte(b64, i)]
		local c1 = LUT[string.byte(b64, i + 1)]
		local b2Byte = string.byte(b64, i + 2)
		local b3Byte = string.byte(b64, i + 3)
		local c2 = if b2Byte == 61 then 0 else LUT[b2Byte]
		local c3 = if b3Byte == 61 then 0 else LUT[b3Byte]
		local n = c0 * 262144 + c1 * 4096 + c2 * 64 + c3
		if outIdx < outBytes then
			buffer.writeu8(buf, outIdx, bit32.rshift(n, 16))
		end
		if b2Byte ~= 61 and outIdx + 1 < outBytes then
			buffer.writeu8(buf, outIdx + 1, bit32.band(bit32.rshift(n, 8), 0xFF))
		end
		if b3Byte ~= 61 and outIdx + 2 < outBytes then
			buffer.writeu8(buf, outIdx + 2, bit32.band(n, 0xFF))
		end
	end
	return buf
end

function JakartaStudioVoxelWriter.ConfigureStreamingAndWater()
	local terrain = workspace.Terrain
	terrain.WaterColor = Color3.fromRGB(48, 86, 74)
	terrain.WaterTransparency = 0.26
	terrain.WaterReflectance = 0.65
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 10
	pcall(function()
		workspace.StreamingEnabled = true
		workspace.StreamingMinRadius = 896
		workspace.StreamingTargetRadius = 2560
	end)
end

function JakartaStudioVoxelWriter.WriteBand(bandIdx: number, b64: string): number
	local terrain = workspace.Terrain
	local buf = decodeBandToBuffer(b64)
	local bandZ0 = bandIdx * 128
	local chunksWritten = 0

	local totalCells = PACKED_ROWS * ROW_COLS
	local hStudsFlat = table.create(totalCells, 0.0)
	local topVyFlat = table.create(totalCells, 0)
	for haloRow = 0, PACKED_ROWS - 1 do
		local baseIdx = haloRow * ROW_COLS
		for lx = 0, ROW_COLS - 1 do
			local u16 = buffer.readu16(buf, (baseIdx + lx) * 2)
			local quantizedHeight = bit32.band(u16, 0x7FF)
			local h = quantizedHeight * 0.25 - 80.0
			hStudsFlat[baseIdx + lx + 1] = h
			topVyFlat[baseIdx + lx + 1] = math.floor(h * 0.25)
		end
	end

	-- Precompute 3x3 minimum neighbor topVy and 3D surface normal factor sqrt(1 + |grad h|^2) per active column
	local activeCount = 128 * ROW_COLS
	local bottomVyActive = table.create(activeCount, 0)
	local hiSolidVyActive = table.create(activeCount, 0)
	local normFactorActive = table.create(activeCount, 1.0)

	for lz = 0, 127 do
		local rPrev = lz * ROW_COLS
		local rCurr = (lz + 1) * ROW_COLS
		local rNext = (lz + 2) * ROW_COLS
		local outRow = lz * ROW_COLS
		for lx = 0, ROW_COLS - 1 do
			local xL = if lx > 0 then lx else 1
			local xC = lx + 1
			local xR = if lx < ROW_COLS - 1 then lx + 2 else ROW_COLS

			local minVy9 = topVyFlat[rCurr + xC]
			for _, v in {
				topVyFlat[rCurr + xL],
				topVyFlat[rCurr + xR],
				topVyFlat[rPrev + xL],
				topVyFlat[rPrev + xC],
				topVyFlat[rPrev + xR],
				topVyFlat[rNext + xL],
				topVyFlat[rNext + xC],
				topVyFlat[rNext + xR],
			} do
				if v < minVy9 then
					minVy9 = v
				end
			end

			local u16 = buffer.readu16(buf, (rCurr + lx) * 2)
			local hasWater = bit32.rshift(u16, 15) == 1
			local dhDx = (hStudsFlat[rCurr + xR] - hStudsFlat[rCurr + xL]) * 0.125
			local dhDz = (hStudsFlat[rNext + xC] - hStudsFlat[rPrev + xC]) * 0.125
			local nf = if hasWater then 1.0 else math.min(math.sqrt(1.0 + dhDx * dhDx + dhDz * dhDz), 4.2)

			local topVy = topVyFlat[rCurr + xC]
			local extraTop = if nf > 1.35 then 1 else 0
			local botVy = minVy9 - 4
			local wxCol = lx * 4 - 4096
			local wzCol = (bandZ0 + lz) * 4 - 4096
			-- Extend solid voxel core beneath Site 1 & Site 6 underpass hills so 3D tunnel bores never expose hollow under-shell voids
			if wxCol >= 100 and wxCol <= 890 and wzCol >= 2370 and wzCol <= 2630 then
				botVy = math.min(botVy, 4)
			elseif wxCol >= -2470 and wxCol <= -2220 and wzCol >= -4096 and wzCol <= -3560 then
				botVy = math.min(botVy, 0)
			end
			normFactorActive[outRow + xC] = nf
			bottomVyActive[outRow + xC] = botVy
			hiSolidVyActive[outRow + xC] = topVy + extraTop
		end
	end

	for subZ = 0, 64, 64 do
		local pz0 = bandZ0 + subZ
		for px0 = 0, 1984, 64 do
			local minVy = 9999
			local maxVy = -9999
			for lz = subZ, subZ + 63 do
				local bufRowOff = (lz + 1) * ROW_COLS
				local activeRowOff = lz * ROW_COLS
				for lx = px0, px0 + 63 do
					local u16 = buffer.readu16(buf, (bufRowOff + lx) * 2)
					local hasWater = bit32.rshift(u16, 15) == 1
					local botVy = bottomVyActive[activeRowOff + lx + 1]
					local hiSolid = hiSolidVyActive[activeRowOff + lx + 1]
					if botVy < minVy then
						minVy = botVy
					end
					local hi = if hasWater and WATER_VY > hiSolid then WATER_VY else hiSolid
					if hi > maxVy then
						maxVy = hi
					end
				end
			end

			local ny = maxVy - minVy + 1
			local mat3D = table.create(64)
			local occ3D = table.create(64)
			for ix = 1, 64 do
				local lx = px0 + ix - 1
				local matY = table.create(ny)
				local occY = table.create(ny)
				for iy = 1, ny do
					matY[iy] = table.create(64, AIR)
					occY[iy] = table.create(64, 0.0)
				end
				for iz = 1, 64 do
					local lz = subZ + iz - 1
					local bufIdx = (lz + 1) * ROW_COLS + lx
					local activeIdx = lz * ROW_COLS + lx + 1
					local u16 = buffer.readu16(buf, bufIdx * 2)
					local mCode = bit32.band(bit32.rshift(u16, 11), 0xF)
					local hasWater = bit32.rshift(u16, 15) == 1
					local colMat = MATS[mCode] or Enum.Material.LeafyGrass
					local hStuds = hStudsFlat[bufIdx + 1]
					local topVy = topVyFlat[bufIdx + 1]
					local botVy = bottomVyActive[activeIdx]
					local hiSolid = hiSolidVyActive[activeIdx]
					local invFourNf = 0.25 / normFactorActive[activeIdx]

					local iyStart = math.max(1, botVy - minVy + 1)
					local iyCoreEnd = math.min(ny, (botVy + 2) - minVy + 1)
					local iySolidEnd = math.min(ny, hiSolid - minVy + 1)

					for iy = iyStart, iyCoreEnd do
						matY[iy][iz] = colMat
						occY[iy][iz] = 1.0
					end
					for iy = iyCoreEnd + 1, iySolidEnd do
						local vy = minVy + iy - 1
						local cellCenterY = vy * 4.0 + 2.0
						local sdfOcc = math.clamp(0.5 + (hStuds - cellCenterY) * invFourNf, 0.0, 1.0)
						if vy < topVy then
							sdfOcc = math.max(sdfOcc, 0.52)
						elseif vy == topVy and normFactorActive[activeIdx] <= 1.05 then
							sdfOcc = math.clamp((hStuds - topVy * 4.0) * 0.25, 0.08, 1.0)
						end
						if sdfOcc > 0.03 then
							matY[iy][iz] = colMat
							occY[iy][iz] = sdfOcc
						end
					end

					if hasWater and topVy < WATER_VY then
						local wStart = math.max(1, (topVy + 1) - minVy + 1)
						local wEnd = math.min(ny, WATER_VY - minVy + 1)
						for iy = wStart, wEnd do
							matY[iy][iz] = WATER
							occY[iy][iz] = if iy == wEnd then 0.85 else 1.0
						end
					end
				end
				mat3D[ix] = matY
				occ3D[ix] = occY
			end

			local region = Region3.new(
				Vector3.new(px0 * 4 - 4096, minVy * 4, pz0 * 4 - 4096),
				Vector3.new((px0 + 64) * 4 - 4096, (maxVy + 1) * 4, (pz0 + 64) * 4 - 4096)
			):ExpandToGrid(4)
			terrain:WriteVoxels(region, 4, mat3D, occ3D)
			chunksWritten += 1
			if chunksWritten % 4 == 0 then
				task.wait()
			end
		end
	end
	return chunksWritten
end

return JakartaStudioVoxelWriter
