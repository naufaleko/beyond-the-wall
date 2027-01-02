--!strict

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local PerformanceTierClient = require(UiFolder:WaitForChild("PerformanceTierClient"))
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))

type MonsterHitOutcome = SurvivalTypes.MonsterHitOutcome
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type MonsterFocusClient = {
	TriggerFocusScan: (self: MonsterFocusClient) -> boolean,
	IsScanActive: (self: MonsterFocusClient) -> boolean,
	IsModelHighlighted: (self: MonsterFocusClient, model: Model) -> boolean,
	GetScanTimeLeft: (self: MonsterFocusClient) -> number,
	GetScanCooldownLeft: (self: MonsterFocusClient) -> number,
	GetLastEngagedMonster: (self: MonsterFocusClient) -> (Model?, number),
	Destroy: (self: MonsterFocusClient) -> (),
}

type WaveTierBudget = {
	RingSegments: number,
	SpawnTiles: boolean,
	TileRadiusStep: number,
	TileArcSpacing: number,
	EnableGrading: boolean,
}

local ATTR = SurvivalTypes.Attributes
local ENGINE_HIGHLIGHT_CAP = 26
-- A press this close to the end of the cooldown still counts, it runs when the scan is ready
local SCAN_BUFFER_SEC = 0.6

-- Contour Focus Wave visual tuning (SHD Signal-Orange + Focus Cyan hybrid)
local MAX_RING_SEGMENTS = 56
local WAVE_SPEED_STUDS = 185.0
-- The ring ends where the scan ends, so nothing outside of it is found
local WAVE_MAX_RADIUS = MonsterConfig.FocusScanBaseRangeStuds
local MAX_STEP_GAP = 16.0
local TILE_POOL_SIZE = 120
local TILE_FADE_DURATION = 0.62
-- Ganti asset ID ini jika kamu sudah upload PNG seamless equilateral triangle wireframe sendiri
local TRIANGLE_GRID_TEXTURE = "rbxassetid://6071575925"

local WAVE_CORE_COLOR = ShdUiTheme.Colors.PostureCyan
local WAVE_EDGE_COLOR = ShdUiTheme.Colors.SignalOrange
local GRID_TILE_COLOR = ShdUiTheme.Colors.PostureCyan

local WAVE_BUDGETS: { [string]: WaveTierBudget } = table.freeze({
	Full = table.freeze({
		RingSegments = 56,
		SpawnTiles = true,
		TileRadiusStep = 6.2,
		TileArcSpacing = 7.2,
		EnableGrading = true,
	}),
	Reduced = table.freeze({
		RingSegments = 40,
		SpawnTiles = true,
		TileRadiusStep = 9.5,
		TileArcSpacing = 11.0,
		EnableGrading = true,
	}),
	Minimal = table.freeze({
		RingSegments = 28,
		SpawnTiles = false,
		TileRadiusStep = 999.0,
		TileArcSpacing = 999.0,
		EnableGrading = false,
	}),
})

local PARK_VFX_CF = CFrame.new(0, -10000, 0)
local BURST_POOL_SIZE = 6
local SPARK_POOL_SIZE = 28
local DMG_POP_POOL_SIZE = 10

local OUTCOME_COLORS: { [string]: Color3 } = table.freeze({
	Deflect = Color3.fromRGB(203, 213, 225),
	Body = Color3.fromRGB(248, 250, 252),
	Tear = ShdUiTheme.Colors.SignalOrange,
	Crit = ShdUiTheme.Colors.CriticalRed,
	Detonate = ShdUiTheme.Colors.AcidLime,
	Cripple = ShdUiTheme.Colors.PostureCyan,
})

local OUTCOME_TAGS: { [string]: string } = table.freeze({
	Deflect = "ARMOR",
	Body = "",
	Tear = "TEAR",
	Crit = "CRIT",
	Detonate = "DETONATE",
	Cripple = "CRIPPLE",
})

local MonsterFocusClient = {}
local localPlayer = Players.LocalPlayer

local FocusHelpers = require(script.FocusHelpers)
local ScanMarkers = require(script.ScanMarkers)
local TrackRoutes = require(script.TrackRoutes)
type PooledBurstSlot = FocusHelpers.PooledBurstSlot
type PooledSparkSlot = FocusHelpers.PooledSparkSlot
type PooledDamageSlot = FocusHelpers.PooledDamageSlot

function MonsterFocusClient.new(
	remotes: SurvivalRemoteBundle,
	onLocalScan: (() -> ())?
): MonsterFocusClient
	local connections: { RBXScriptConnection } = {}
	local scanActiveUntil = 0.0
	local scanCooldownUntil = 0.0
	local lastEngagedMonster: Model? = nil
	local lastEngagedAt = 0.0
	local destroyed = false

	-- Pre-allocated zero-churn pools for impact bursts, sparks, floating damage, and Focus surface grid tiles
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "MonsterFocusHitPool"
	vfxFolder.Parent = Workspace

	local lastPingSfxAt = 0.0
	local function playScanDetectPing(isThreat: boolean)
		local nowClock = os.clock()
		if (nowClock - lastPingSfxAt) < 0.14 then
			return
		end
		lastPingSfxAt = nowClock
		SwordAudioClient.PlayFocusDetectPing(isThreat)
	end

	local markers = ScanMarkers.new(vfxFolder, playScanDetectPing)
	local routes = TrackRoutes.new(vfxFolder)

	-- ========================================================================
	-- A. FOCUS VISION COLOR CORRECTION (Disabled when idle -> 0 GPU cost)
	-- ========================================================================
	local existingCC = Lighting:FindFirstChild("FocusScanColorCorrection")
	local focusColorCorrection: ColorCorrectionEffect
	if existingCC and existingCC:IsA("ColorCorrectionEffect") then
		focusColorCorrection = existingCC
	else
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "FocusScanColorCorrection"
		cc.Enabled = false
		cc.Parent = Lighting
		focusColorCorrection = cc
	end
	local gradingActive = false
	local gradingTween: Tween? = nil

	local function getWaveBudget(): WaveTierBudget
		local tier = PerformanceTierClient.GetSpec().StageEffects
		return WAVE_BUDGETS[tier] or WAVE_BUDGETS.Reduced
	end

	local function setFocusGrading(active: boolean, instant: boolean?)
		local budget = getWaveBudget()
		local wantActive = active and budget.EnableGrading and localPlayer:GetAttribute("ShdTerminalOpen") ~= true
		if gradingActive == wantActive and not instant then
			return
		end
		gradingActive = wantActive

		if gradingTween then
			gradingTween:Cancel()
			gradingTween = nil
		end

		if instant then
			focusColorCorrection.Saturation = if wantActive then -0.34 else 0.0
			focusColorCorrection.Contrast = if wantActive then 0.12 else 0.0
			focusColorCorrection.TintColor = if wantActive
				then Color3.fromRGB(205, 234, 255)
				else Color3.fromRGB(255, 255, 255)
			focusColorCorrection.Enabled = wantActive
			return
		end

		if wantActive then
			focusColorCorrection.Enabled = true
		end
		local tw = TweenService:Create(
			focusColorCorrection,
			TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Saturation = if wantActive then -0.34 else 0.0,
				Contrast = if wantActive then 0.12 else 0.0,
				TintColor = if wantActive then Color3.fromRGB(205, 234, 255) else Color3.fromRGB(255, 255, 255),
			}
		)
		gradingTween = tw
		if not wantActive then
			tw.Completed:Connect(function(playbackState: Enum.PlaybackState)
				if playbackState == Enum.PlaybackState.Completed and not gradingActive and not destroyed then
					focusColorCorrection.Enabled = false
				end
			end)
		end
		tw:Play()
	end

	-- ========================================================================
	-- B. TERRAIN-HUGGING CONTOUR LASER & SURFACE TRIANGLE GRID POOL
	-- ========================================================================
	local terrain = Workspace.Terrain
	local waveAttachments: { Attachment } = table.create(MAX_RING_SEGMENTS)
	local waveBeams: { Beam } = table.create(MAX_RING_SEGMENTS)

	for i = 1, MAX_RING_SEGMENTS do
		local att = Instance.new("Attachment")
		att.Name = "FocusWaveAtt_" .. tostring(i)
		att.Parent = terrain
		waveAttachments[i] = att
	end

	for i = 1, MAX_RING_SEGMENTS do
		local beam = Instance.new("Beam")
		beam.Name = "FocusWaveBeam_" .. tostring(i)
		beam.Attachment0 = waveAttachments[i]
		beam.Attachment1 = waveAttachments[(i % MAX_RING_SEGMENTS) + 1]
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WAVE_EDGE_COLOR),
			ColorSequenceKeypoint.new(0.5, WAVE_CORE_COLOR),
			ColorSequenceKeypoint.new(1, WAVE_EDGE_COLOR),
		})
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 3.0
		beam.Width0 = 0.85
		beam.Width1 = 0.85
		beam.FaceCamera = true
		beam.Enabled = false
		beam.Parent = terrain
		waveBeams[i] = beam
	end

	local gridPoolFolder = Instance.new("Folder")
	gridPoolFolder.Name = "FocusSurfaceGridPool"
	gridPoolFolder.Parent = vfxFolder

	local tileParts: { Part } = table.create(TILE_POOL_SIZE)
	local tileTextures: { Texture } = table.create(TILE_POOL_SIZE)
	local tileSpawnClock: { number } = table.create(TILE_POOL_SIZE, -100.0)
	local tilePoolCursor = 1
	local anyTileVisible = false

	for i = 1, TILE_POOL_SIZE do
		local part = Instance.new("Part")
		part.Name = "FocusGridTile_" .. tostring(i)
		part.Size = Vector3.new(7.5, 0.05, 7.5)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1.0
		part.CFrame = PARK_VFX_CF
		part.Parent = gridPoolFolder

		local tex = Instance.new("Texture")
		tex.Name = "GridTex"
		tex.Face = Enum.NormalId.Top
		tex.Texture = TRIANGLE_GRID_TEXTURE
		tex.Color3 = GRID_TILE_COLOR
		tex.StudsPerTileU = 3.5
		tex.StudsPerTileV = 3.5
		tex.Transparency = 1.0
		tex.Parent = part

		tileParts[i] = part
		tileTextures[i] = tex
	end

	-- Wave runtime state (0 raycasts/frame while waveActive == false)
	local waveActive = false
	local waveOrigin = Vector3.zero
	local waveRadius = 0.0
	local waveMaxRadius = WAVE_MAX_RADIUS
	local waveSpeed = WAVE_SPEED_STUDS
	local waveLastTileRadius = -10.0
	local waveSegCount = MAX_RING_SEGMENTS
	local waveCastUpOffset = 55.0
	local waveCastDownDist = 130.0
	local waveBudget: WaveTierBudget = getWaveBudget()
	local waveRayParams = RaycastParams.new()

	local waveHitValid: { boolean } = table.create(MAX_RING_SEGMENTS, false)
	local waveHitPos: { Vector3 } = table.create(MAX_RING_SEGMENTS, Vector3.zero)

	local function hideAllGridTiles()
		if not anyTileVisible then
			return
		end
		anyTileVisible = false
		for i = 1, TILE_POOL_SIZE do
			tileSpawnClock[i] = -100.0
			tileTextures[i].Transparency = 1.0
			tileParts[i].CFrame = PARK_VFX_CF
		end
	end

	local function stopContourWave(clearTiles: boolean?)
		waveActive = false
		for i = 1, MAX_RING_SEGMENTS do
			waveBeams[i].Enabled = false
		end
		if clearTiles then
			hideAllGridTiles()
		end
	end

	local function spawnGridTile(pos: Vector3, normal: Vector3, nowClock: number)
		if not waveBudget.SpawnTiles then
			return
		end
		local idx = tilePoolCursor
		tilePoolCursor = (idx % TILE_POOL_SIZE) + 1
		tileParts[idx].CFrame = FocusHelpers.alignToSurface(pos, normal)
		tileTextures[idx].Transparency = 0.16
		tileSpawnClock[idx] = nowClock
		anyTileVisible = true
	end

	local function getFocusRangeMult(): number
		local raw = localPlayer:GetAttribute("SurvivalFocusRangeMult")
		return if typeof(raw) == "number" and raw >= 1.0 then raw else 1.0
	end

	local function startContourWave(origin: Vector3)
		local rangeMult = getFocusRangeMult()
		waveMaxRadius = WAVE_MAX_RADIUS * rangeMult
		waveSpeed = WAVE_SPEED_STUDS * rangeMult
		waveBudget = getWaveBudget()
		waveSegCount = math.clamp(waveBudget.RingSegments, 16, MAX_RING_SEGMENTS)
		for i = 1, MAX_RING_SEGMENTS do
			if i <= waveSegCount then
				local nextIdx = (i % waveSegCount) + 1
				waveBeams[i].Attachment0 = waveAttachments[i]
				waveBeams[i].Attachment1 = waveAttachments[nextIdx]
			else
				waveBeams[i].Enabled = false
			end
		end

		FocusHelpers.setGroundFilter(waveRayParams, vfxFolder)

		-- Ceiling check so scanning inside a Ruko or under Ciliwung bridges hugs the floor instead of snapping to the roof
		local ceilingHit = Workspace:Raycast(origin, Vector3.new(0, 55.0, 0), waveRayParams)
		waveCastUpOffset = if ceilingHit then math.max(3.5, ceilingHit.Distance - 1.0) else 55.0
		waveCastDownDist = waveCastUpOffset + 75.0

		waveOrigin = origin
		waveRadius = 1.6
		waveLastTileRadius = -waveBudget.TileRadiusStep
		waveActive = true
	end

	local function stepContourWaveAndTiles(dt: number)
		local nowClock = os.clock()
		local safeDt = math.min(dt, 0.05)

		if waveActive then
			if localPlayer:GetAttribute("ShdTerminalOpen") == true or nowClock >= scanActiveUntil then
				stopContourWave(true)
			else
				waveRadius += waveSpeed * safeDt
				local shouldSpawnRing = waveBudget.SpawnTiles
					and ((waveRadius - waveLastTileRadius) >= waveBudget.TileRadiusStep)
				local segStep = 2
				if shouldSpawnRing then
					waveLastTileRadius = waveRadius
					local circumference = 2.0 * math.pi * waveRadius
					local desiredTiles = math.clamp(math.floor(circumference / waveBudget.TileArcSpacing), 4, 28)
					segStep = math.max(2, math.floor(waveSegCount / desiredTiles))
				end

				for i = 1, waveSegCount do
					local angle = ((i - 1) / waveSegCount) * math.pi * 2.0
					local warp = math.sin(angle * 5.0) * 0.55
					local r = waveRadius + warp
					local sampleX = waveOrigin.X + math.cos(angle) * r
					local sampleZ = waveOrigin.Z + math.sin(angle) * r

					local rayOrigin = Vector3.new(sampleX, waveOrigin.Y + waveCastUpOffset, sampleZ)
					local result = Workspace:Raycast(rayOrigin, Vector3.new(0, -waveCastDownDist, 0), waveRayParams)
					if result then
						waveHitValid[i] = true
						waveHitPos[i] = result.Position + result.Normal * 0.12
						waveAttachments[i].WorldPosition = waveHitPos[i]

						if shouldSpawnRing and ((i - 1) % segStep == 0) then
							spawnGridTile(result.Position, result.Normal, nowClock)
						end
					else
						waveHitValid[i] = false
					end
				end

				local fadeAlpha = math.clamp((waveRadius - waveMaxRadius * 0.78) / (waveMaxRadius * 0.22), 0.0, 1.0)
				local fadeSeq = NumberSequence.new(fadeAlpha)
				local maxAllowedGap = ((2.0 * math.pi * waveRadius) / waveSegCount) * 2.2 + MAX_STEP_GAP

				for i = 1, waveSegCount do
					local nextIdx = (i % waveSegCount) + 1
					local beam = waveBeams[i]
					if waveHitValid[i] and waveHitValid[nextIdx] then
						local gap = (waveHitPos[i] - waveHitPos[nextIdx]).Magnitude
						beam.Enabled = gap <= maxAllowedGap
						beam.Transparency = fadeSeq
					else
						beam.Enabled = false
					end
				end

				if waveRadius >= waveMaxRadius then
					stopContourWave(false)
				end
			end
		end

		if anyTileVisible then
			local stillVisible = false
			for i = 1, TILE_POOL_SIZE do
				local age = nowClock - tileSpawnClock[i]
				if age < TILE_FADE_DURATION then
					stillVisible = true
					local alpha = age / TILE_FADE_DURATION
					tileTextures[i].Transparency = 0.16 + (0.84 * alpha * alpha)
				elseif tileTextures[i].Transparency < 1.0 then
					tileTextures[i].Transparency = 1.0
					tileParts[i].CFrame = PARK_VFX_CF
				end
			end
			anyTileVisible = stillVisible
		end
	end

	-- ========================================================================
	-- C. PRE-ALLOCATED HIT VFX POOLS (BURST, SPARKS, FLOATING DAMAGE)
	-- ========================================================================
	local burstPool: { PooledBurstSlot } = {}
	local burstCursor = 1
	for i = 1, BURST_POOL_SIZE do
		local p = Instance.new("Part")
		p.Name = "MonsterHitBurst_" .. tostring(i)
		p.Shape = Enum.PartType.Ball
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Transparency = 1.0
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.CFrame = PARK_VFX_CF
		p.Parent = vfxFolder
		table.insert(burstPool, {
			Part = p,
			Active = false,
			Origin = Vector3.zero,
			Elapsed = 0.0,
			Duration = 0.16,
			StartDia = 0.4,
			EndDia = 1.4,
		})
	end

	local sparkPool: { PooledSparkSlot } = {}
	local sparkCursor = 1
	for i = 1, SPARK_POOL_SIZE do
		local p = Instance.new("Part")
		p.Name = "MonsterHitSpark_" .. tostring(i)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Transparency = 1.0
		p.Size = Vector3.new(0.12, 0.12, 0.12)
		p.CFrame = PARK_VFX_CF
		p.Parent = vfxFolder
		table.insert(sparkPool, {
			Part = p,
			Active = false,
			Origin = Vector3.zero,
			TargetOffset = Vector3.zero,
			Elapsed = 0.0,
			Duration = 0.22,
		})
	end

	local dmgPool: { PooledDamageSlot } = {}
	local dmgCursor = 1
	for i = 1, DMG_POP_POOL_SIZE do
		local anchor = Instance.new("Part")
		anchor.Name = "MonsterDmgPop_" .. tostring(i)
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Transparency = 1.0
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.CastShadow = false
		anchor.CFrame = PARK_VFX_CF
		anchor.Parent = vfxFolder

		local bill = Instance.new("BillboardGui")
		bill.Size = UDim2.fromOffset(136, 36)
		bill.AlwaysOnTop = true
		bill.LightInfluence = 0
		bill.MaxDistance = 125
		bill.Enabled = false
		bill.Parent = anchor

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.FontFace = ShdUiTheme.Fonts.Mono
		label.TextStrokeColor3 = ShdUiTheme.Colors.Obsidian
		label.TextStrokeTransparency = 0.20
		label.Text = ""
		label.Parent = bill

		table.insert(dmgPool, {
			Anchor = anchor,
			Bill = bill,
			Label = label,
			Active = false,
			StartPos = Vector3.zero,
			Elapsed = 0.0,
			Duration = 0.55,
		})
	end

	local bulkParts: { BasePart } = {}
	local bulkCFrames: { CFrame } = {}

	local function spawnImpactBurst(pos: Vector3, outcome: string)
		local spec = PerformanceTierClient.GetSpec()
		local color = OUTCOME_COLORS[outcome] or OUTCOME_COLORS.Body
		local isBig = outcome == "Tear" or outcome == "Detonate" or outcome == "Crit" or outcome == "Cripple"

		local bSlot = burstPool[burstCursor]
		burstCursor = (burstCursor % BURST_POOL_SIZE) + 1
		bSlot.Active = true
		bSlot.Origin = pos
		bSlot.Elapsed = 0.0
		bSlot.Duration = if outcome == "Detonate" then 0.34 else 0.16
		bSlot.StartDia = if outcome == "Detonate" then 2.2 elseif isBig then 0.75 else 0.40
		bSlot.EndDia = if outcome == "Detonate" then 18.0 elseif isBig then 3.4 else 1.4
		bSlot.Part.Color = color
		bSlot.Part.Transparency = 0.24
		bSlot.Part.Size = Vector3.new(bSlot.StartDia, bSlot.StartDia, bSlot.StartDia)
		bSlot.Part.CFrame = CFrame.new(pos)

		local baseSparks = if outcome == "Detonate" then 10 elseif isBig then 7 else 4
		local sparkCount = math.max(1, math.floor(baseSparks * spec.HitSparkScale + 0.5))
		local spread = if outcome == "Detonate" then 7.0 elseif isBig then 3.2 else 1.8
		for i = 1, sparkCount do
			local sSlot = sparkPool[sparkCursor]
			sparkCursor = (sparkCursor % SPARK_POOL_SIZE) + 1
			sSlot.Active = true
			sSlot.Origin = pos
			sSlot.TargetOffset = Vector3.new(
				(math.random() * 2 - 1) * spread,
				0.35 + math.random() * spread * 0.75,
				(math.random() * 2 - 1) * spread
			)
			sSlot.Elapsed = 0.0
			sSlot.Duration = 0.18 + i * 0.015
			sSlot.Part.Color = color
			sSlot.Part.Size = Vector3.new(0.12, 0.12, 0.12)
			sSlot.Part.Transparency = 0.08
			sSlot.Part.CFrame = CFrame.new(pos)
		end
	end

	local function spawnFloatingDamage(pos: Vector3, damage: number, outcome: string)
		local dSlot = dmgPool[dmgCursor]
		dmgCursor = (dmgCursor % DMG_POP_POOL_SIZE) + 1
		local startPos = pos + Vector3.new((math.random() - 0.5) * 1.0, 0.9, (math.random() - 0.5) * 1.0)
		dSlot.Active = true
		dSlot.StartPos = startPos
		dSlot.Elapsed = 0.0
		dSlot.Duration = 0.55
		dSlot.Anchor.CFrame = CFrame.new(startPos)
		local isHighlight = outcome == "Crit" or outcome == "Tear" or outcome == "Detonate" or outcome == "Cripple"
		dSlot.Label.TextSize = if isHighlight then 18 else 15
		dSlot.Label.TextColor3 = OUTCOME_COLORS[outcome] or OUTCOME_COLORS.Body
		dSlot.Label.TextTransparency = 0.0
		dSlot.Label.TextStrokeTransparency = 0.20
		local tag = OUTCOME_TAGS[outcome] or ""
		dSlot.Label.Text = if tag ~= "" then string.format("%d %s", damage, tag) else tostring(damage)
		dSlot.Bill.Enabled = true
	end

	local function stepPooledHitVfx(dt: number)
		local stepDt = math.min(dt, 0.05)
		table.clear(bulkParts)
		table.clear(bulkCFrames)

		for _, bSlot in burstPool do
			if bSlot.Active then
				bSlot.Elapsed += stepDt
				local a = bSlot.Elapsed / math.max(0.05, bSlot.Duration)
				if a >= 1.0 then
					bSlot.Active = false
					bSlot.Part.Transparency = 1.0
					table.insert(bulkParts, bSlot.Part)
					table.insert(bulkCFrames, PARK_VFX_CF)
				else
					local ease = 1.0 - (1.0 - a) * (1.0 - a)
					local dia = bSlot.StartDia + (bSlot.EndDia - bSlot.StartDia) * ease
					bSlot.Part.Size = Vector3.new(dia, dia, dia)
					bSlot.Part.Transparency = 0.24 + 0.76 * ease
				end
			end
		end

		for _, sSlot in sparkPool do
			if sSlot.Active then
				sSlot.Elapsed += stepDt
				local a = sSlot.Elapsed / math.max(0.05, sSlot.Duration)
				if a >= 1.0 then
					sSlot.Active = false
					sSlot.Part.Transparency = 1.0
					table.insert(bulkParts, sSlot.Part)
					table.insert(bulkCFrames, PARK_VFX_CF)
				else
					local ease = 1.0 - (1.0 - a) * (1.0 - a)
					local sz = 0.12 - 0.09 * ease
					sSlot.Part.Size = Vector3.new(sz, sz, sz)
					sSlot.Part.Transparency = ease
					table.insert(bulkParts, sSlot.Part)
					table.insert(bulkCFrames, CFrame.new(sSlot.Origin + sSlot.TargetOffset * ease))
				end
			end
		end

		local hideForTerminal = localPlayer:GetAttribute("ShdTerminalOpen") == true
		for _, dSlot in dmgPool do
			if dSlot.Active then
				dSlot.Elapsed += stepDt
				local a = dSlot.Elapsed / dSlot.Duration
				if a >= 1.0 or hideForTerminal then
					dSlot.Active = false
					dSlot.Bill.Enabled = false
					table.insert(bulkParts, dSlot.Anchor)
					table.insert(bulkCFrames, PARK_VFX_CF)
				else
					local easeOut = 1.0 - (1.0 - a) * (1.0 - a)
					local fadeIn = a * a
					dSlot.Label.TextTransparency = fadeIn
					dSlot.Label.TextStrokeTransparency = 0.20 + 0.80 * fadeIn
					table.insert(bulkParts, dSlot.Anchor)
					table.insert(bulkCFrames, CFrame.new(dSlot.StartPos + Vector3.new(0, 2.5 * easeOut, 0)))
				end
			end
		end

		if #bulkParts > 0 then
			Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	-- ========================================================================
	-- D. SHD DIAGONAL X HITMARKER + PULSE VISOR SWEEP OVERLAY
	-- ========================================================================
	local markerGui = Instance.new("ScreenGui")
	markerGui.Name = "MonsterHitmarkerGui"
	markerGui.ResetOnSpawn = false
	markerGui.IgnoreGuiInset = true
	markerGui.DisplayOrder = 16
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		markerGui.Parent = playerGui
	end

	local pulseSweepBar = Instance.new("Frame")
	pulseSweepBar.Name = "ShdPulseVisorSweep"
	pulseSweepBar.Size = UDim2.new(1, 0, 0, 2)
	pulseSweepBar.Position = UDim2.fromScale(0, 1)
	pulseSweepBar.BackgroundColor3 = WAVE_CORE_COLOR
	pulseSweepBar.BackgroundTransparency = 1
	pulseSweepBar.BorderSizePixel = 0
	pulseSweepBar.Parent = markerGui

	local hitTicks: { Frame } = {}
	local angles = { 45, 135, 225, 315 }
	for i, ang in angles do
		local rad = math.rad(ang)
		local ht = Instance.new("Frame")
		ht.Name = "MonsterHitTick_" .. tostring(i)
		ht.AnchorPoint = Vector2.new(0.5, 0.5)
		ht.Position = UDim2.new(0.5, math.floor(math.cos(rad) * 11 + 0.5), 0.5, math.floor(math.sin(rad) * 11 + 0.5))
		ht.Size = UDim2.fromOffset(8, 2)
		ht.Rotation = ang
		ht.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		ht.BackgroundTransparency = 1
		ht.BorderSizePixel = 0
		ht.Parent = markerGui
		table.insert(hitTicks, ht)
	end

	local markerFadeSeq = 0
	local function flashHitmarker(outcome: string)
		if not markerGui.Parent then
			local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
			if pg then
				markerGui.Parent = pg
			end
		end
		markerFadeSeq += 1
		local seq = markerFadeSeq
		local col = OUTCOME_COLORS[outcome] or OUTCOME_COLORS.Body
		local len = if outcome == "Crit" or outcome == "Tear" or outcome == "Detonate" then 11 else 8
		for _, ht in hitTicks do
			ht.BackgroundColor3 = col
			ht.Size = UDim2.fromOffset(len, 2)
			ht.BackgroundTransparency = 0.05
		end
		task.delay(0.14, function()
			if markerFadeSeq ~= seq or destroyed then
				return
			end
			for _, ht in hitTicks do
				TweenService:Create(ht, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 1,
				}):Play()
			end
		end)
	end

	local function flashPulseVisorSweep()
		pulseSweepBar.Position = UDim2.fromScale(0, 0.96)
		pulseSweepBar.BackgroundTransparency = 0.25
		TweenService:Create(pulseSweepBar, TweenInfo.new(0.55, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0, 0.06),
			BackgroundTransparency = 1.0,
		}):Play()
	end

	-- ========================================================================
	-- E. WHAT THE SCAN FINDS (MONSTERS + DROPS + SALVAGE CACHES)
	-- ========================================================================
	local function findTargets(viewerPos: Vector3)
		local range = WAVE_MAX_RADIUS * getFocusRangeMult()
		-- The player can walk on during the scan, both circles count
		local function isFound(pos: Vector3): boolean
			local fromStart = (pos - waveOrigin).Magnitude
			if waveActive and fromStart > waveRadius + 3.0 then
				return false
			end
			return fromStart <= range or (pos - viewerPos).Magnitude <= range
		end

		local monsterFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
		if monsterFolder then
			for _, child in monsterFolder:GetChildren() do
				if
					child:IsA("Model")
					and child:GetAttribute(ATTR.IsMonster) == true
					and child:GetAttribute(ATTR.MonsterAlive) == true
					and isFound(child:GetPivot().Position)
				then
					markers:MarkMonster(child, scanActiveUntil)
				end
			end
		end

		local dropFolder = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
		if dropFolder then
			for _, item in dropFolder:GetChildren() do
				if item:IsA("BasePart") and item:FindFirstChild("MonsterDropPickup") and isFound(item.Position) then
					markers:MarkLoot(item, "Drop", scanActiveUntil)
				end
			end
		end

		local nowServer = Workspace:GetServerTimeNow()
		for _, tagged in CollectionService:GetTagged(WorkbenchConfig.SalvageCacheTag) do
			if not tagged:IsA("BasePart") or not tagged:IsDescendantOf(Workspace) or not isFound(tagged.Position) then
				continue
			end
			local depletedUntil = tagged:GetAttribute(ATTR.SalvageCacheDepletedUntil)
			if typeof(depletedUntil) ~= "number" or nowServer >= depletedUntil then
				local isSatchel = tagged:GetAttribute("IsDroppedSatchel") == true
				markers:MarkLoot(tagged, if isSatchel then "Satchel" else "Cache", scanActiveUntil)
			end
		end
	end

	local function isHudHidden(char: Model?): boolean
		return localPlayer:GetAttribute("ShdTerminalOpen") == true
			or char == nil
			or char:GetAttribute(ATTR.InMenuTerminal) == true
	end

	local function refreshFocusHighlights()
		local now = os.clock()
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local isScanning = now < scanActiveUntil and not FocusHelpers.isCharacterBlockedFromFocus(char)

		if not isScanning then
			if waveActive then
				stopContourWave(true)
			end
			if gradingActive then
				setFocusGrading(false, localPlayer:GetAttribute("ShdTerminalOpen") == true)
			end
		end
		if isScanning and hrp and hrp:IsA("BasePart") then
			findTargets(hrp.Position)
		end
		if markers:HasAny() then
			markers:Refresh(
				now,
				if hrp and hrp:IsA("BasePart") then hrp.Position else nil,
				isHudHidden(char),
				math.min(ENGINE_HIGHLIGHT_CAP, PerformanceTierClient.GetSpec().MaxFocusHighlights)
			)
		end
	end

	local isScanQueued = false
	local function triggerScanInternal(): boolean
		local now = os.clock()
		if now < scanCooldownUntil then
			local wait = scanCooldownUntil - now
			if wait <= SCAN_BUFFER_SEC and not isScanQueued then
				isScanQueued = true
				task.delay(wait + 0.02, function()
					isScanQueued = false
					if not destroyed then
						triggerScanInternal()
					end
				end)
			end
			return false
		end
		local char = localPlayer.Character
		if FocusHelpers.isCharacterBlockedFromFocus(char) or not char then
			return false
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not hrp or not hrp:IsA("BasePart") then
			return false
		end

		scanActiveUntil = now + MonsterConfig.FocusScanDurationSec
		scanCooldownUntil = scanActiveUntil + MonsterConfig.FocusScanCooldownSec

		if onLocalScan then
			onLocalScan()
		end
		localPlayer:SetAttribute("ShdLastFocusScanAt", now)
		localPlayer:SetAttribute("ShdFocusScanActiveUntil", scanActiveUntil)
		localPlayer:SetAttribute("ShdFocusScanCooldownUntil", scanCooldownUntil)
		SwordAudioClient.PlayMonsterFocusScan()
		startContourWave(hrp.Position)
		setFocusGrading(true, false)
		flashPulseVisorSweep()
		remotes.MonsterScan:FireServer()
		refreshFocusHighlights()
		return true
	end

	-- Instant cleanup when Menu [M] opens so ShdStageAtmosphere lighting & backdrop stay 100% pure
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("ShdTerminalOpen"):Connect(function()
			if localPlayer:GetAttribute("ShdTerminalOpen") == true then
				stopContourWave(true)
				setFocusGrading(false, true)
				routes:Hide()
			end
			refreshFocusHighlights()
		end)
	)

	-- The SCAN button of the mobile weapon strip only leaves this timestamp
	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("ShdMobileFocusScanRequestedAt"):Connect(function()
			if localPlayer:GetAttribute("ShdTerminalOpen") ~= true then
				triggerScanInternal()
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if localPlayer:GetAttribute("ShdTerminalOpen") == true then
				return
			end
			if input.KeyCode == Enum.KeyCode.C then
				triggerScanInternal()
			end
		end)
	)

	local hitAudioGate: { [Instance]: { At: number, Prio: number } } = setmetatable({}, { __mode = "k" }) :: any

	table.insert(
		connections,
		remotes.MonsterEvent.OnClientEvent:Connect(function(
			kind: unknown,
			a1: unknown,
			a2: unknown,
			a3: unknown,
			a4: unknown,
			a5: unknown,
			_a6: unknown,
			a7: unknown
		)
			if typeof(kind) ~= "string" then
				return
			end
			local model = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
			local pos = if typeof(a2) == "Vector3" then a2 :: Vector3 else nil
			local rawSpecies = if model then model:GetAttribute(ATTR.MonsterSpecies) else nil
			local speciesId = if typeof(rawSpecies) == "string" then rawSpecies :: string else nil

			if kind == "HitFeedback" then
				local attacker = if typeof(a3) == "Instance" and a3:IsA("Player") then a3 :: Player else nil
				local outcome = if typeof(a4) == "string" then a4 :: string else "Body"
				local damage = if typeof(a5) == "number" then a5 :: number else 0
				local hitWeaponId = if typeof(a7) == "string" then a7 :: string else nil
				if model then
					markers:NoteHit(model)
				end
				if attacker == localPlayer then
					if model then
						lastEngagedMonster = model
						lastEngagedAt = os.clock()
					end
					flashHitmarker(outcome)
				end
				if pos then
					spawnImpactBurst(pos, outcome)
					if damage > 0 and attacker == localPlayer then
						spawnFloatingDamage(pos, damage, outcome)
					end
					local gateOwner: Instance = attacker or model or Workspace
					local nowHit = os.clock()
					local prio = if outcome == "Crit" then 3 elseif outcome == "Deflect" then 2 else 1
					local prev = hitAudioGate[gateOwner]
					if not prev or (nowHit - prev.At) > 0.035 or prio > prev.Prio then
						hitAudioGate[gateOwner] = { At = nowHit, Prio = prio }
						if outcome == "Deflect" then
							SwordAudioClient.PlayMonsterDeflect(pos, hitWeaponId)
						elseif outcome == "Crit" then
							SwordAudioClient.PlayMonsterWeakpointCrit(pos, speciesId)
						elseif outcome == "Body" then
							SwordAudioClient.PlayMonsterBodyHit(pos, hitWeaponId, speciesId)
						end
					end
				end
			elseif kind == "PartTorn" and pos then
				SwordAudioClient.PlayMonsterPartTear(pos)
				spawnImpactBurst(pos, "Tear")
			elseif kind == "SacDetonate" and pos then
				SwordAudioClient.PlayMonsterAcidDetonate(pos)
				spawnImpactBurst(pos, "Detonate")
			elseif kind == "LegCripple" and pos then
				SwordAudioClient.PlayMonsterLegCripple(pos)
				spawnImpactBurst(pos, "Cripple")
			elseif kind == "Telegraph" and pos then
				local meta = if typeof(a5) == "table" then a5 :: { [string]: any } else nil
				if meta and meta.UpdateOnly == true then
					return
				end
				local atkKind = if typeof(a3) == "string" then a3 :: string else "Melee"
				SwordAudioClient.PlayMonsterTelegraph(pos, atkKind, speciesId)
			elseif kind == "Aggro" and pos then
				local explicitSpecies = if typeof(a3) == "string" then a3 :: string else speciesId
				SwordAudioClient.PlayMonsterAggro(pos, explicitSpecies, model)
			elseif kind == "AttackImpact" and pos then
				local impactKind = if typeof(a3) == "string" then a3 :: string else "BiteSnap"
				SwordAudioClient.PlayMonsterAttackImpact(pos, impactKind, speciesId)
			elseif kind == "AcidSpit" and pos then
				SwordAudioClient.PlayMonsterAcidSpit(pos)
			elseif kind == "AcidSplash" and pos then
				SwordAudioClient.PlayMonsterAcidSplash(pos)
			elseif kind == "MonsterDeath" and pos then
				local deathSpecies = if typeof(a4) == "string"
					then a4 :: string
					elseif typeof(a3) == "string" then a3 :: string
					else speciesId
				SwordAudioClient.PlayMonsterDeath(pos, deathSpecies)
			elseif kind == "Carved" and pos then
				SwordAudioClient.PlayMonsterCarve(pos)
			elseif kind == "DropPicked" and pos then
				local picker = if typeof(a3) == "Instance" and a3:IsA("Player") then a3 :: Player else nil
				if picker ~= localPlayer then
					SwordAudioClient.PlayMonsterDropPickUp(pos, 0.0)
				end
			elseif kind == "PartyScanShare" and model then
				local dur = if typeof(a3) == "number" then a3 else MonsterConfig.FocusScanDurationSec
				markers:MarkMonster(model, os.clock() + dur)
				refreshFocusHighlights()
			end
		end)
	)

	local disconnectPerf = PerformanceTierClient.OnChanged(function()
		if destroyed then
			return
		end
		waveBudget = getWaveBudget()
		if not waveBudget.SpawnTiles then
			hideAllGridTiles()
		end
		if not waveBudget.EnableGrading then
			setFocusGrading(false, true)
		end
		refreshFocusHighlights()
	end)

	-- RenderStepped handles the contour laser sweep, tile fade, marker blink and the monster routes
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			if waveActive or anyTileVisible then
				stepContourWaveAndTiles(dt)
			end
			local now = os.clock()
			markers:Step(now)
			local tracked = markers:GetTrackedMonsters()
			if
				#tracked > 0
				and localPlayer:GetAttribute("SurvivalTrackScanner") == true
				and not isHudHidden(localPlayer.Character)
			then
				routes:Step(now, tracked)
			else
				routes:Hide()
			end
		end)
	)

	local scanRefreshAccum = 0.0
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			stepPooledHitVfx(dt)
			local refreshInterval = if waveActive then 0.05 else 0.15
			scanRefreshAccum += dt
			if scanRefreshAccum < refreshInterval then
				return
			end
			scanRefreshAccum = 0.0
			refreshFocusHighlights()
		end)
	)

	local self = {} :: MonsterFocusClient

	function self:TriggerFocusScan(): boolean
		return triggerScanInternal()
	end

	function self:IsScanActive(): boolean
		return os.clock() < scanActiveUntil
	end

	function self:IsModelHighlighted(model: Model): boolean
		return markers:IsFullScan(model)
	end

	function self:GetScanTimeLeft(): number
		return math.max(0.0, scanActiveUntil - os.clock())
	end

	function self:GetScanCooldownLeft(): number
		return math.max(0.0, scanCooldownUntil - os.clock())
	end

	function self:GetLastEngagedMonster(): (Model?, number)
		return lastEngagedMonster, lastEngagedAt
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		disconnectPerf()
		stopContourWave(true)
		setFocusGrading(false, true)
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		markers:Destroy()
		routes:Destroy()
		for i = 1, MAX_RING_SEGMENTS do
			if waveBeams[i].Parent then
				waveBeams[i]:Destroy()
			end
			if waveAttachments[i].Parent then
				waveAttachments[i]:Destroy()
			end
		end
		if focusColorCorrection.Parent then
			focusColorCorrection:Destroy()
		end
		if vfxFolder.Parent then
			vfxFolder:Destroy()
		end
		markerGui:Destroy()
	end

	return self
end

return MonsterFocusClient
