--!strict

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LoadingScreenSlides = require(script.Parent:WaitForChild("LoadingScreenSlides"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))

-- Remove Roblox's default loading screen immediately so our custom screen owns frame 0
ReplicatedFirst:RemoveDefaultLoadingScreen()

local localPlayer = Players.LocalPlayer
if not localPlayer then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	localPlayer = Players.LocalPlayer
end

local ATTR_LOADING_ACTIVE = "SurvivalLoadingActive"
local ATTR_PROFILE_LOADED = "SurvivalProfileLoaded"
local ATTR_RESUME_POS = "SurvivalResumePos"
local RESUME_WAIT_MAX_SEC = 15.0

local COLOR_OBSIDIAN = Color3.fromRGB(6, 9, 14)
local COLOR_TRACK = Color3.fromRGB(26, 35, 48)
local COLOR_ORANGE = Color3.fromRGB(255, 112, 12)
local COLOR_TEXT_PRIMARY = Color3.fromRGB(255, 255, 255)
local COLOR_TEXT_SECONDARY = Color3.fromRGB(228, 236, 248)
local COLOR_TEXT_MUTED = Color3.fromRGB(178, 194, 214)

local MANAGED_AUDIO_BUSES: { [string]: boolean } = {
	SG_Weapons = true,
	SG_MeleeDuel = true,
	SG_Monsters = true,
	SG_Vitals = true,
	SG_UI = true,
	SG_Ambience = true,
}

local function collectLoadingAssetIds(): ({ string }, { string }, number, number)
	local audioIds: { string } = {}
	local skyboxIds: { string } = {}
	local seenAudioIds: { [string]: boolean } = {}
	local seenSkyboxIds: { [string]: boolean } = {}
	local audioCount = 0
	local skyboxCount = 0

	local function appendUnique(id: string, ids: { string }, seenIds: { [string]: boolean }): boolean
		if id ~= "" and not seenIds[id] then
			seenIds[id] = true
			table.insert(ids, id)
			return true
		end
		return false
	end

	for _, id in SoundAssets.Ids do
		audioCount += 1
		appendUnique(id, audioIds, seenAudioIds)
	end

	for _, child in Lighting:GetDescendants() do
		if child:IsA("Sky") then
			local skyIds = {
				child.SkyboxBk,
				child.SkyboxDn,
				child.SkyboxFt,
				child.SkyboxLf,
				child.SkyboxRt,
				child.SkyboxUp,
				child.SunTextureId,
				child.MoonTextureId,
			}
			for _, id in skyIds do
				if appendUnique(id, skyboxIds, seenSkyboxIds) then
					skyboxCount += 1
				end
			end
		end
	end

	return audioIds, skyboxIds, audioCount, skyboxCount
end

local function preloadInstances(instances: { Instance }): (number, number)
	local loadedCount = 0
	local failedCount = 0
	ContentProvider:PreloadAsync(instances, function(_contentId: string, status: Enum.AssetFetchStatus)
		if status == Enum.AssetFetchStatus.Success then
			loadedCount += 1
		else
			failedCount += 1
		end
	end)
	return loadedCount, failedCount
end

-- Total audio mute guard active from frame 0 until final render completes
local isLoadingActive = true
localPlayer:SetAttribute(ATTR_LOADING_ACTIVE, true)

local loadingMuteGroup = Instance.new("SoundGroup")
loadingMuteGroup.Name = "SG_LoadingMute"
loadingMuteGroup.Volume = 0.0
loadingMuteGroup.Parent = SoundService

local savedGroupVolumes: { [SoundGroup]: number } = {}
local mutedUngroupedSounds: { [Sound]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local muteConns: { RBXScriptConnection } = {}

local function muteSoundGroup(group: SoundGroup)
	if not isLoadingActive or group == loadingMuteGroup then
		return
	end
	if savedGroupVolumes[group] == nil then
		savedGroupVolumes[group] = group.Volume
	end
	group.Volume = 0.0
end

local function muteUngroupedSound(inst: Instance)
	if not isLoadingActive or not inst:IsA("Sound") then
		return
	end
	-- Reroute sounds without a SoundGroup (including RbxCharacterSounds) to SG_LoadingMute so Volume edits never leak audio
	if inst.SoundGroup == nil then
		inst.SoundGroup = loadingMuteGroup
		mutedUngroupedSounds[inst] = true
	end
end

for _, child in SoundService:GetChildren() do
	if child:IsA("SoundGroup") then
		muteSoundGroup(child)
	end
end
for _, desc in SoundService:GetDescendants() do
	muteUngroupedSound(desc)
end
for _, desc in Workspace:GetDescendants() do
	muteUngroupedSound(desc)
end

table.insert(
	muteConns,
	SoundService.ChildAdded:Connect(function(child: Instance)
		if child:IsA("SoundGroup") then
			muteSoundGroup(child)
		end
	end)
)
table.insert(
	muteConns,
	SoundService.DescendantAdded:Connect(function(desc: Instance)
		muteUngroupedSound(desc)
	end)
)
table.insert(
	muteConns,
	Workspace.DescendantAdded:Connect(function(desc: Instance)
		muteUngroupedSound(desc)
	end)
)

local function releaseAudioMute()
	if not isLoadingActive then
		return
	end
	isLoadingActive = false

	for _, conn in muteConns do
		conn:Disconnect()
	end
	table.clear(muteConns)

	-- Restore ungrouped sounds first before destroying SG_LoadingMute
	for sound in mutedUngroupedSounds do
		if sound.Parent and sound.SoundGroup == loadingMuteGroup then
			sound.SoundGroup = nil
		end
	end
	table.clear(mutedUngroupedSounds)

	-- Signal PerformanceTierClient to restore user's saved CombatSfx/AmbienceSfx volumes
	localPlayer:SetAttribute(ATTR_LOADING_ACTIVE, false)

	-- Restore any non-managed SoundGroups (and managed buses only if PerformanceTierClient has not initialized yet)
	local perfInitialized = localPlayer:GetAttribute("ShdCombatSfxPct") ~= nil
	local defaultBusVolumes = SoundAssets.BusDefaultVolumes :: { [string]: number }
	local fadeInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for group, originalVol in savedGroupVolumes do
		if group.Parent == SoundService then
			local isManaged = MANAGED_AUDIO_BUSES[group.Name] == true
			if not isManaged then
				TweenService:Create(group, fadeInfo, { Volume = originalVol }):Play()
			elseif not perfInitialized then
				local targetVol = if originalVol > 0.0 then originalVol else (defaultBusVolumes[group.Name] or 1.0)
				TweenService:Create(group, fadeInfo, { Volume = targetVol }):Play()
			end
		end
	end
	table.clear(savedGroupVolumes)

	loadingMuteGroup:Destroy()
end

-- Cinematic Lower-Third UI + map photo slideshow
local playerGui = localPlayer:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BeyondTheWallLoadingGui"
screenGui.DisplayOrder = 10000
screenGui.IgnoreGuiInset = true
screenGui.ScreenInsets = Enum.ScreenInsets.None
screenGui.ClipToDeviceSafeArea = false
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local rootCanvas = Instance.new("CanvasGroup")
rootCanvas.Name = "LoadingCanvas"
rootCanvas.Size = UDim2.fromScale(1, 1)
rootCanvas.Position = UDim2.fromScale(0, 0)
rootCanvas.BackgroundColor3 = COLOR_OBSIDIAN
rootCanvas.BackgroundTransparency = 0
rootCanvas.BorderSizePixel = 0
rootCanvas.GroupTransparency = 0
rootCanvas.Parent = screenGui

-- Fallback zone gradient layer (visible whenever a slide has no uploaded ImageId yet)
local fallbackBackdrop = Instance.new("Frame")
fallbackBackdrop.Name = "FallbackBackdrop"
fallbackBackdrop.Size = UDim2.fromScale(1, 1)
fallbackBackdrop.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
fallbackBackdrop.BorderSizePixel = 0
fallbackBackdrop.ZIndex = 1
fallbackBackdrop.Parent = rootCanvas

local fallbackGradient = Instance.new("UIGradient")
fallbackGradient.Rotation = 90
fallbackGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 22, 30)),
	ColorSequenceKeypoint.new(0.65, Color3.fromRGB(8, 12, 18)),
	ColorSequenceKeypoint.new(1, COLOR_OBSIDIAN),
})
fallbackGradient.Parent = fallbackBackdrop

-- Slideshow container (dual-buffered ImageLabels for smooth crossfade + Ken Burns drift)
local slideViewport = Instance.new("Frame")
slideViewport.Name = "SlideViewport"
slideViewport.Size = UDim2.fromScale(1, 1)
slideViewport.BackgroundTransparency = 1
slideViewport.ClipsDescendants = true
slideViewport.ZIndex = 2
slideViewport.Parent = rootCanvas

local function createSlideImage(name: string, zIndex: number): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(1.06, 1.06)
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.ScaleType = Enum.ScaleType.Crop
	img.ImageTransparency = 1
	img.ZIndex = zIndex
	img.Parent = slideViewport
	return img
end

local slideImageA = createSlideImage("SlideImageA", 2)
local slideImageB = createSlideImage("SlideImageB", 3)

-- Dark cinematic vignette + lower-third readability scrim
local scrim = Instance.new("Frame")
scrim.Name = "CinematicScrim"
scrim.Size = UDim2.fromScale(1, 1)
scrim.BackgroundColor3 = COLOR_OBSIDIAN
scrim.BackgroundTransparency = 0
scrim.BorderSizePixel = 0
scrim.ZIndex = 4
scrim.Parent = rootCanvas

local scrimGrad = Instance.new("UIGradient")
scrimGrad.Rotation = 90
scrimGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0.0, 0.36),
	NumberSequenceKeypoint.new(0.45, 0.44),
	NumberSequenceKeypoint.new(0.75, 0.14),
	NumberSequenceKeypoint.new(1.0, 0.02),
})
scrimGrad.Parent = scrim

-- Subtle warm horizon accent along the bottom edge
local horizonGlow = Instance.new("Frame")
horizonGlow.Name = "HorizonGlow"
horizonGlow.AnchorPoint = Vector2.new(0.5, 1)
horizonGlow.Position = UDim2.fromScale(0.5, 1)
horizonGlow.Size = UDim2.new(1, 0, 0.34, 0)
horizonGlow.BackgroundColor3 = COLOR_ORANGE
horizonGlow.BackgroundTransparency = 0.88
horizonGlow.BorderSizePixel = 0
horizonGlow.ZIndex = 5
horizonGlow.Parent = rootCanvas

local glowGrad = Instance.new("UIGradient")
glowGrad.Rotation = 270
glowGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.0),
	NumberSequenceKeypoint.new(0.55, 0.72),
	NumberSequenceKeypoint.new(1, 1.0),
})
glowGrad.Parent = horizonGlow

-- Top-left sector caption (respects Roblox topbar inset)
local function getSafeTopY(): number
	local insetY = GuiService:GetGuiInset().Y
	local ok, rect = pcall(function()
		return GuiService.TopbarInset
	end)
	local topbarY = if ok and typeof(rect) == "Rect" then rect.Max.Y else 0
	return math.max(52, insetY + 14, topbarY + 14)
end

-- Existing orange/obsidian identity becomes a tactical frame, with no external GUI assets.
local topBar = Instance.new("Frame")
topBar.Name = "SystemTopBar"
topBar.Size = UDim2.new(1, 0, 0, 44)
topBar.BackgroundColor3 = COLOR_OBSIDIAN
topBar.BackgroundTransparency = 0.38
topBar.BorderSizePixel = 0
topBar.ZIndex = 8
topBar.Parent = rootCanvas

local topBarAccent = Instance.new("Frame")
topBarAccent.Name = "AccentLine"
topBarAccent.AnchorPoint = Vector2.new(0, 1)
topBarAccent.Position = UDim2.new(0, 0, 1, 0)
topBarAccent.Size = UDim2.new(1, 0, 0, 2)
topBarAccent.BackgroundColor3 = COLOR_ORANGE
topBarAccent.BackgroundTransparency = 0.18
topBarAccent.BorderSizePixel = 0
topBarAccent.ZIndex = 9
topBarAccent.Parent = topBar

local topBarLabel = Instance.new("TextLabel")
topBarLabel.Name = "SystemLabel"
topBarLabel.Position = UDim2.fromOffset(36, 0)
topBarLabel.Size = UDim2.new(0.55, -36, 1, 0)
topBarLabel.BackgroundTransparency = 1
topBarLabel.Font = Enum.Font.RobotoMono
topBarLabel.TextSize = 12
topBarLabel.TextColor3 = COLOR_TEXT_MUTED
topBarLabel.TextXAlignment = Enum.TextXAlignment.Left
topBarLabel.Text = "INITIALIZING WORLD"
topBarLabel.ZIndex = 9
topBarLabel.Parent = topBar

local topStatusLabel = Instance.new("TextLabel")
topStatusLabel.Name = "StreamStatus"
topStatusLabel.AnchorPoint = Vector2.new(1, 0)
topStatusLabel.Position = UDim2.new(1, -36, 0, 0)
topStatusLabel.Size = UDim2.new(0.45, -36, 1, 0)
topStatusLabel.BackgroundTransparency = 1
topStatusLabel.Font = Enum.Font.RobotoMono
topStatusLabel.TextSize = 12
topStatusLabel.TextColor3 = COLOR_ORANGE
topStatusLabel.TextXAlignment = Enum.TextXAlignment.Right
topStatusLabel.Text = "LOADING"
topStatusLabel.ZIndex = 9
topStatusLabel.Parent = topBar

local function createCornerBracket(
	name: string,
	anchorX: number,
	anchorY: number,
	offsetX: number,
	offsetY: number,
	accent: boolean
)
	local bracket = Instance.new("Frame")
	bracket.Name = name
	bracket.AnchorPoint = Vector2.new(anchorX, anchorY)
	bracket.Position = UDim2.new(anchorX, offsetX, anchorY, offsetY)
	bracket.Size = UDim2.fromOffset(42, 42)
	bracket.BackgroundTransparency = 1
	bracket.ZIndex = 12
	bracket.Parent = rootCanvas

	local lineColor = if accent then COLOR_ORANGE else COLOR_TEXT_MUTED
	local horizontal = Instance.new("Frame")
	horizontal.Name = "Horizontal"
	horizontal.AnchorPoint = Vector2.new(if anchorX == 1 then 1 else 0, 0)
	horizontal.Position = UDim2.new(if anchorX == 1 then 1 else 0, 0, 0, 0)
	horizontal.Size = UDim2.fromOffset(42, 2)
	horizontal.BackgroundColor3 = lineColor
	horizontal.BackgroundTransparency = 0.22
	horizontal.BorderSizePixel = 0
	horizontal.ZIndex = 12
	horizontal.Parent = bracket

	local vertical = Instance.new("Frame")
	vertical.Name = "Vertical"
	vertical.AnchorPoint = Vector2.new(0, if anchorY == 1 then 1 else 0)
	vertical.Position = UDim2.new(0, 0, if anchorY == 1 then 1 else 0, 0)
	vertical.Size = UDim2.fromOffset(2, 42)
	vertical.BackgroundColor3 = lineColor
	vertical.BackgroundTransparency = 0.22
	vertical.BorderSizePixel = 0
	vertical.ZIndex = 12
	vertical.Parent = bracket
end

createCornerBracket("HudCornerTopLeft", 0, 0, 32, getSafeTopY() + 72, true)
createCornerBracket("HudCornerTopRight", 1, 0, -32, getSafeTopY() + 72, false)
createCornerBracket("HudCornerBottomLeft", 0, 1, 32, -32, false)
createCornerBracket("HudCornerBottomRight", 1, 1, -32, -32, true)

local crtOverlay = Instance.new("CanvasGroup")
crtOverlay.Name = "CrtOverlay"
crtOverlay.Size = UDim2.fromScale(1, 1)
crtOverlay.BackgroundTransparency = 1
crtOverlay.GroupTransparency = 0.68
crtOverlay.ZIndex = 90
crtOverlay.Parent = rootCanvas

local scanlineOverlay = Instance.new("Frame")
scanlineOverlay.Name = "Scanlines"
scanlineOverlay.Size = UDim2.fromScale(1, 1)
scanlineOverlay.BackgroundTransparency = 1
scanlineOverlay.ZIndex = 90
scanlineOverlay.Parent = crtOverlay

for lineIndex = 0, 64 do
	local line = Instance.new("Frame")
	line.Name = "Scanline_" .. tostring(lineIndex)
	line.Position = UDim2.fromScale(0, lineIndex / 64)
	line.Size = UDim2.new(1, 0, 0, 1)
	line.BackgroundColor3 = COLOR_OBSIDIAN
	line.BackgroundTransparency = 0.72
	line.BorderSizePixel = 0
	line.ZIndex = 90
	line.Parent = scanlineOverlay
end

local scanSweep = Instance.new("Frame")
scanSweep.Name = "ScanSweep"
scanSweep.Size = UDim2.new(1, 0, 0, 2)
scanSweep.BackgroundColor3 = COLOR_ORANGE
scanSweep.BackgroundTransparency = 0.76
scanSweep.BorderSizePixel = 0
scanSweep.ZIndex = 91
scanSweep.Parent = crtOverlay

local noiseOverlay = Instance.new("CanvasGroup")
noiseOverlay.Name = "Noise"
noiseOverlay.Size = UDim2.fromScale(1, 1)
noiseOverlay.BackgroundTransparency = 1
noiseOverlay.GroupTransparency = 0.72
noiseOverlay.ZIndex = 92
noiseOverlay.Parent = crtOverlay

local noiseSpecks: { Frame } = {}
for noiseIndex = 1, 36 do
	local speck = Instance.new("Frame")
	speck.Name = "Noise_" .. tostring(noiseIndex)
	speck.Size = UDim2.fromOffset(math.random(1, 3), math.random(1, 2))
	speck.Position = UDim2.fromScale(math.random(), math.random())
	speck.BackgroundColor3 = COLOR_TEXT_SECONDARY
	speck.BackgroundTransparency = math.random(35, 70) / 100
	speck.BorderSizePixel = 0
	speck.ZIndex = 92
	speck.Parent = noiseOverlay
	table.insert(noiseSpecks, speck)
end

task.spawn(function()
	while screenGui.Parent do
		scanSweep.Position = UDim2.fromScale(0, (os.clock() * 0.12) % 1)
		crtOverlay.GroupTransparency = 0.66 + math.sin(os.clock() * 7.0) * 0.025
		for _, speck in noiseSpecks do
			speck.Position = UDim2.fromScale(math.random(), math.random())
			speck.BackgroundTransparency = math.random(35, 72) / 100
		end
		noiseOverlay.GroupTransparency = 0.70 + math.random() * 0.12
		task.wait(0.08)
	end
end)

local sectorHeader = Instance.new("Frame")
sectorHeader.Name = "SectorHeader"
sectorHeader.Position = UDim2.new(0, 36, 0, getSafeTopY())
sectorHeader.Size = UDim2.new(0.65, 0, 0, 64)
sectorHeader.BackgroundTransparency = 1
sectorHeader.ZIndex = 10
sectorHeader.Parent = rootCanvas

local sectorTagRow = Instance.new("Frame")
sectorTagRow.Name = "TagRow"
sectorTagRow.Size = UDim2.new(1, 0, 0, 18)
sectorTagRow.BackgroundTransparency = 1
sectorTagRow.Parent = sectorHeader

local sectorDot = Instance.new("Frame")
sectorDot.Name = "Dot"
sectorDot.AnchorPoint = Vector2.new(0, 0.5)
sectorDot.Position = UDim2.new(0, 0, 0.5, 0)
sectorDot.Size = UDim2.fromOffset(7, 7)
sectorDot.BackgroundColor3 = COLOR_ORANGE
sectorDot.BorderSizePixel = 0
sectorDot.Parent = sectorTagRow

local sectorTagLabel = Instance.new("TextLabel")
sectorTagLabel.Name = "SectorTag"
sectorTagLabel.Position = UDim2.fromOffset(14, 0)
sectorTagLabel.Size = UDim2.new(1, -14, 1, 0)
sectorTagLabel.BackgroundTransparency = 1
sectorTagLabel.Font = Enum.Font.RobotoMono
sectorTagLabel.TextSize = 13
sectorTagLabel.TextColor3 = COLOR_TEXT_MUTED
sectorTagLabel.TextXAlignment = Enum.TextXAlignment.Left
sectorTagLabel.Text = "RING 0 - SAFE SHELTER"
sectorTagLabel.Parent = sectorTagRow

local sectorTitleLabel = Instance.new("TextLabel")
sectorTitleLabel.Name = "SectorTitle"
sectorTitleLabel.Position = UDim2.fromOffset(0, 20)
sectorTitleLabel.Size = UDim2.new(1, 0, 0, 26)
sectorTitleLabel.BackgroundTransparency = 1
sectorTitleLabel.Font = Enum.Font.BuilderSansBold
sectorTitleLabel.TextSize = 20
sectorTitleLabel.TextColor3 = COLOR_TEXT_PRIMARY
sectorTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
sectorTitleLabel.Text = "SAFE SHELTER CITADEL"
sectorTitleLabel.Parent = sectorHeader

-- Slide progress pips beneath the sector title
local pipsRow = Instance.new("Frame")
pipsRow.Name = "SlidePips"
pipsRow.Position = UDim2.fromOffset(0, 50)
pipsRow.Size = UDim2.new(0, 220, 0, 4)
pipsRow.BackgroundTransparency = 1
pipsRow.Parent = sectorHeader

local pipsLayout = Instance.new("UIListLayout")
pipsLayout.FillDirection = Enum.FillDirection.Horizontal
pipsLayout.Padding = UDim.new(0, 6)
pipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
pipsLayout.Parent = pipsRow

local slides = LoadingScreenSlides.Slides
local pipFrames: { Frame } = {}
for idx = 1, #slides do
	local pip = Instance.new("Frame")
	pip.Name = "Pip_" .. tostring(idx)
	pip.LayoutOrder = idx
	pip.Size = UDim2.fromOffset(22, 3)
	pip.BackgroundColor3 = COLOR_TRACK
	pip.BorderSizePixel = 0
	pip.Parent = pipsRow
	table.insert(pipFrames, pip)
end

-- Lower-Third Container (Option C)
local lowerThird = Instance.new("Frame")
lowerThird.Name = "LowerThird"
lowerThird.AnchorPoint = Vector2.new(0.5, 1)
lowerThird.Position = UDim2.new(0.5, 0, 1, -34)
lowerThird.Size = UDim2.new(1, -72, 0, 128)
lowerThird.BackgroundTransparency = 1
lowerThird.ZIndex = 10
lowerThird.Parent = rootCanvas

local lowerTopRow = Instance.new("Frame")
lowerTopRow.Name = "TopRow"
lowerTopRow.Size = UDim2.new(1, 0, 0, 68)
lowerTopRow.BackgroundTransparency = 1
lowerTopRow.Parent = lowerThird

local frontierLabel = Instance.new("TextLabel")
frontierLabel.Name = "FrontierLabel"
frontierLabel.Size = UDim2.new(0.75, 0, 0, 18)
frontierLabel.Position = UDim2.fromOffset(0, 4)
frontierLabel.BackgroundTransparency = 1
frontierLabel.Font = Enum.Font.RobotoMono
frontierLabel.TextSize = 13
frontierLabel.TextColor3 = COLOR_TEXT_MUTED
frontierLabel.TextXAlignment = Enum.TextXAlignment.Left
frontierLabel.Text = "SOUTH JAKARTA FRONTIER"
frontierLabel.Parent = lowerTopRow

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "GameTitle"
titleLabel.Size = UDim2.new(0.75, 0, 0, 44)
titleLabel.Position = UDim2.fromOffset(0, 22)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.Oswald
titleLabel.TextSize = 40
titleLabel.TextColor3 = COLOR_TEXT_PRIMARY
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "BEYOND THE WALL"
titleLabel.Parent = lowerTopRow

local pctLabel = Instance.new("TextLabel")
pctLabel.Name = "PercentLabel"
pctLabel.AnchorPoint = Vector2.new(1, 1)
pctLabel.Position = UDim2.new(1, 0, 1, -2)
pctLabel.Size = UDim2.fromOffset(130, 46)
pctLabel.BackgroundTransparency = 1
pctLabel.Font = Enum.Font.RobotoMono
pctLabel.TextSize = 36
pctLabel.TextColor3 = COLOR_ORANGE
pctLabel.TextXAlignment = Enum.TextXAlignment.Right
pctLabel.TextYAlignment = Enum.TextYAlignment.Bottom
pctLabel.Text = "0%"
pctLabel.Parent = lowerTopRow

local SEGMENT_COUNT = 32
local barTrack = Instance.new("Frame")
barTrack.Name = "ProgressTrack"
barTrack.Position = UDim2.fromOffset(0, 78)
barTrack.Size = UDim2.new(1, 0, 0, 12)
barTrack.BackgroundTransparency = 1
barTrack.BorderSizePixel = 0
barTrack.ClipsDescendants = true
barTrack.Parent = lowerThird

local progressLayout = Instance.new("UIListLayout")
progressLayout.FillDirection = Enum.FillDirection.Horizontal
progressLayout.Padding = UDim.new(0, 4)
progressLayout.SortOrder = Enum.SortOrder.LayoutOrder
progressLayout.Parent = barTrack

local progressBlocks: { Frame } = {}
for segmentIndex = 1, SEGMENT_COUNT do
	local block = Instance.new("Frame")
	block.Name = "ProgressSegment_" .. tostring(segmentIndex)
	block.LayoutOrder = segmentIndex
	block.Size = UDim2.new(1 / SEGMENT_COUNT, -4, 1, 0)
	block.BackgroundColor3 = COLOR_TRACK
	block.BorderSizePixel = 0
	block.Parent = barTrack
	table.insert(progressBlocks, block)
end

local lowerBottomRow = Instance.new("Frame")
lowerBottomRow.Name = "BottomRow"
lowerBottomRow.Position = UDim2.fromOffset(0, 92)
lowerBottomRow.Size = UDim2.new(1, 0, 0, 28)
lowerBottomRow.BackgroundTransparency = 1
lowerBottomRow.Parent = lowerThird

local stageLabel = Instance.new("TextLabel")
stageLabel.Name = "StageLabel"
stageLabel.Size = UDim2.new(0.48, 0, 1, 0)
stageLabel.BackgroundTransparency = 1
stageLabel.Font = Enum.Font.RobotoMono
stageLabel.TextSize = 14
stageLabel.TextColor3 = COLOR_TEXT_SECONDARY
stageLabel.TextXAlignment = Enum.TextXAlignment.Left
stageLabel.Text = "Connecting to server..."
stageLabel.Parent = lowerBottomRow

local subtitleLabel = Instance.new("TextLabel")
subtitleLabel.Name = "SlideSubtitle"
subtitleLabel.AnchorPoint = Vector2.new(1, 0)
subtitleLabel.Position = UDim2.fromScale(1, 0)
subtitleLabel.Size = UDim2.new(0.50, 0, 1, 0)
subtitleLabel.BackgroundTransparency = 1
subtitleLabel.Font = Enum.Font.BuilderSansMedium
subtitleLabel.TextSize = 14
subtitleLabel.TextColor3 = COLOR_TEXT_MUTED
subtitleLabel.TextXAlignment = Enum.TextXAlignment.Right
subtitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
subtitleLabel.Text = slides[1].Subtitle
subtitleLabel.Parent = lowerBottomRow

local cmdOverlay = Instance.new("Frame")
cmdOverlay.Name = "BootLogOverlay"
cmdOverlay.AnchorPoint = Vector2.new(1, 0)
cmdOverlay.Position = UDim2.new(1, -36, 0, getSafeTopY())
cmdOverlay.Size = UDim2.new(0.38, 0, 0, 210)
cmdOverlay.BackgroundColor3 = Color3.fromRGB(4, 7, 11)
cmdOverlay.BackgroundTransparency = 0.22
cmdOverlay.BorderSizePixel = 0
cmdOverlay.ClipsDescendants = true
cmdOverlay.ZIndex = 20
cmdOverlay.Parent = rootCanvas

local cmdStroke = Instance.new("UIStroke")
cmdStroke.Color = COLOR_TEXT_MUTED
cmdStroke.Transparency = 0.62
cmdStroke.Thickness = 1
cmdStroke.Parent = cmdOverlay

local cmdSizeConstraint = Instance.new("UISizeConstraint")
cmdSizeConstraint.MinSize = Vector2.new(280, 160)
cmdSizeConstraint.MaxSize = Vector2.new(520, 230)
cmdSizeConstraint.Parent = cmdOverlay

local cmdTopLine = Instance.new("Frame")
cmdTopLine.Name = "TopLine"
cmdTopLine.Size = UDim2.new(1, 0, 0, 2)
cmdTopLine.BackgroundColor3 = COLOR_ORANGE
cmdTopLine.BackgroundTransparency = 0.12
cmdTopLine.BorderSizePixel = 0
cmdTopLine.ZIndex = 21
cmdTopLine.Parent = cmdOverlay

local cmdAccent = Instance.new("Frame")
cmdAccent.Name = "Accent"
cmdAccent.Size = UDim2.new(0, 3, 1, 0)
cmdAccent.BackgroundColor3 = COLOR_ORANGE
cmdAccent.BorderSizePixel = 0
cmdAccent.ZIndex = 21
cmdAccent.Parent = cmdOverlay

local cmdStatusSquare = Instance.new("Frame")
cmdStatusSquare.Name = "StatusSquare"
cmdStatusSquare.Position = UDim2.fromOffset(16, 14)
cmdStatusSquare.Size = UDim2.fromOffset(7, 7)
cmdStatusSquare.BackgroundColor3 = COLOR_ORANGE
cmdStatusSquare.BorderSizePixel = 0
cmdStatusSquare.ZIndex = 21
cmdStatusSquare.Parent = cmdOverlay

local cmdHeader = Instance.new("TextLabel")
cmdHeader.Name = "Header"
cmdHeader.Position = UDim2.fromOffset(30, 10)
cmdHeader.Size = UDim2.new(1, -32, 0, 18)
cmdHeader.BackgroundTransparency = 1
cmdHeader.Font = Enum.Font.RobotoMono
cmdHeader.TextSize = 12
cmdHeader.TextColor3 = COLOR_TEXT_MUTED
cmdHeader.TextXAlignment = Enum.TextXAlignment.Left
cmdHeader.Text = "LOADING LOG"
cmdHeader.ZIndex = 21
cmdHeader.Parent = cmdOverlay

local cmdLogLabel = Instance.new("TextLabel")
cmdLogLabel.Name = "Log"
cmdLogLabel.Position = UDim2.fromOffset(16, 36)
cmdLogLabel.Size = UDim2.new(1, -32, 1, -48)
cmdLogLabel.BackgroundTransparency = 1
cmdLogLabel.Font = Enum.Font.RobotoMono
cmdLogLabel.TextSize = 12
cmdLogLabel.TextColor3 = COLOR_TEXT_SECONDARY
cmdLogLabel.TextXAlignment = Enum.TextXAlignment.Left
cmdLogLabel.TextYAlignment = Enum.TextYAlignment.Top
cmdLogLabel.TextWrapped = true
cmdLogLabel.TextTruncate = Enum.TextTruncate.AtEnd
cmdLogLabel.Text = ""
cmdLogLabel.ZIndex = 21
cmdLogLabel.Parent = cmdOverlay

local cmdCursor = Instance.new("Frame")
cmdCursor.Name = "TypingCursor"
cmdCursor.AnchorPoint = Vector2.new(1, 1)
cmdCursor.Position = UDim2.new(1, -16, 1, -12)
cmdCursor.Size = UDim2.fromOffset(8, 2)
cmdCursor.BackgroundColor3 = COLOR_ORANGE
cmdCursor.BorderSizePixel = 0
cmdCursor.ZIndex = 22
cmdCursor.Parent = cmdOverlay

task.spawn(function()
	while screenGui.Parent do
		cmdCursor.BackgroundTransparency = 0.08
		task.wait(0.45)
		cmdCursor.BackgroundTransparency = 1
		task.wait(0.45)
	end
end)

local loadingLogLines: { string } = {}
local pendingLogLines: { string } = {}
local isTypingLog = false

local function renderLoadingLog()
	cmdLogLabel.Text = table.concat(loadingLogLines, "\n")
end

local function appendLoadingLog(message: string)
	table.insert(pendingLogLines, "> " .. message)
	if isTypingLog then
		return
	end
	isTypingLog = true
	task.spawn(function()
		while screenGui.Parent and #pendingLogLines > 0 do
			local line = table.remove(pendingLogLines, 1)
			if line == nil then
				break
			end

			table.insert(loadingLogLines, "")
			if #loadingLogLines > 9 then
				table.remove(loadingLogLines, 1)
			end
			local lineIndex = #loadingLogLines
			local lineLen = #line
			local charIndex = 0
			while charIndex < lineLen and screenGui.Parent do
				-- Scale chars-per-frame up when multiple lines are queued so terminal stays in sync with loading phases.
				local queued = #pendingLogLines
				local step = if queued >= 3 then 18 elseif queued >= 1 then 10 else 5
				charIndex = math.min(lineLen, charIndex + step)
				loadingLogLines[lineIndex] = string.sub(line, 1, charIndex)
				renderLoadingLog()
				RunService.RenderStepped:Wait()
			end
			if #pendingLogLines == 0 then
				task.wait(0.012)
			end
		end
		isTypingLog = false
	end)
end

local function waitForTerminalCatchUp(maxWaitSec: number)
	local deadline = os.clock() + maxWaitSec
	while screenGui.Parent and (isTypingLog or #pendingLogLines > 0) and os.clock() < deadline do
		RunService.RenderStepped:Wait()
	end
end

appendLoadingLog("loader initialized")

local currentProgress = 0.0
local function setProgress(pct: number, labelText: string)
	local clamped = math.clamp(pct, currentProgress, 100)
	currentProgress = clamped
	pctLabel.Text = string.format("%d%%", math.floor(clamped + 0.5))
	stageLabel.Text = labelText
	local activeSegments = math.ceil(clamped / 100.0 * SEGMENT_COUNT)
	for segmentIndex, block in progressBlocks do
		block.BackgroundColor3 = if segmentIndex <= activeSegments then COLOR_ORANGE else COLOR_TRACK
	end
	appendLoadingLog(string.format("[%03d%%] %s", math.floor(clamped + 0.5), labelText))
end

-- Map photo slideshow controller (crossfade + subtle Ken Burns drift)
local slideshowRunning = true
local useSlotA = true

task.spawn(function()
	-- Preload any configured map screenshot decals asynchronously
	local preloadList: { string } = {}
	for _, slide in slides do
		if slide.ImageId ~= "" then
			table.insert(preloadList, slide.ImageId)
		end
	end
	if #preloadList > 0 then
		pcall(function()
			ContentProvider:PreloadAsync(preloadList)
		end)
	end
end)

local function showSlide(index: number)
	local slide = slides[index]
	if not slide then
		return
	end

	sectorTagLabel.Text = slide.SectorTag
	sectorTitleLabel.Text = slide.Title
	sectorDot.BackgroundColor3 = slide.AccentColor
	subtitleLabel.Text = slide.Subtitle
	horizonGlow.BackgroundColor3 = slide.AccentColor

	fallbackGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, slide.BackdropTop),
		ColorSequenceKeypoint.new(0.65, Color3.fromRGB(8, 12, 18)),
		ColorSequenceKeypoint.new(1, slide.BackdropBottom),
	})

	for idx, pip in pipFrames do
		if idx == index then
			pip.BackgroundColor3 = slide.AccentColor
			pip.Size = UDim2.fromOffset(30, 3)
		else
			pip.BackgroundColor3 = COLOR_TRACK
			pip.Size = UDim2.fromOffset(18, 3)
		end
	end

	local incoming = if useSlotA then slideImageA else slideImageB
	local outgoing = if useSlotA then slideImageB else slideImageA
	useSlotA = not useSlotA

	incoming.ZIndex = 3
	outgoing.ZIndex = 2

	local fadeInfo = TweenInfo.new(LoadingScreenSlides.CrossfadeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if slide.ImageId ~= "" then
		incoming.Image = slide.ImageId
		incoming.ImageTransparency = 1
		incoming.Size = UDim2.fromScale(1.03, 1.03)
		incoming.Position = UDim2.fromScale(if index % 2 == 0 then 0.492 else 0.508, 0.5)

		TweenService:Create(incoming, fadeInfo, { ImageTransparency = 0.14 }):Play()
		TweenService:Create(
			incoming,
			TweenInfo.new(LoadingScreenSlides.SlideDurationSec + LoadingScreenSlides.CrossfadeSec, Enum.EasingStyle.Linear),
			{
				Size = UDim2.fromScale(1.11, 1.11),
				Position = UDim2.fromScale(if index % 2 == 0 then 0.508 else 0.492, 0.5),
			}
		):Play()
	else
		incoming.Image = ""
		incoming.ImageTransparency = 1
	end

	if outgoing.ImageTransparency < 1 then
		TweenService:Create(outgoing, fadeInfo, { ImageTransparency = 1 }):Play()
	end
end

task.spawn(function()
	local idx = 1
	while slideshowRunning and screenGui.Parent do
		showSlide(idx)
		local deadline = os.clock() + LoadingScreenSlides.SlideDurationSec
		while slideshowRunning and os.clock() < deadline do
			task.wait(0.1)
		end
		idx = (idx % #slides) + 1
	end
end)

-- End-to-end load, last-position, and world-render gate
local function waitForCondition(predicate: () -> boolean, timeoutSec: number, stepSec: number?): boolean
	local interval = stepSec or 0.05
	local deadline = os.clock() + timeoutSec
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(interval)
	end
	return predicate()
end

-- Waits until the predicate holds; after noticeSec the status text tells the player it is slow, not frozen
local function waitWithNotice(predicate: () -> boolean, noticeSec: number, noticeText: string)
	if waitForCondition(predicate, noticeSec, 0.08) then
		return
	end
	setProgress(currentProgress, noticeText)
	while not predicate() do
		task.wait(0.1)
	end
end

local function findReadyCharacter(): (Model?, BasePart?)
	local c = localPlayer.Character
	if not c or not c:IsDescendantOf(Workspace) then
		return nil, nil
	end
	local root = c:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and c:FindFirstChild("UpperTorso") and c:FindFirstChildOfClass("Humanoid") then
		return c, root
	end
	return nil, nil
end

-- Stage 1: Game replication & core shared folders
local loadingSequenceOk, loadingSequenceErr = xpcall(function()
setProgress(10, "Connecting to server...")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
setProgress(18, "Syncing core modules...")
ReplicatedStorage:WaitForChild("Shared", 15)
ReplicatedStorage:WaitForChild("SurvivalSystemRemotes", 15)

-- Stage 2: Profile & last-position restore from PlayerProfileService
setProgress(30, "Loading profile & last position...")
-- The server always finishes the profile or kicks, so a slow load must keep waiting instead of giving up
waitWithNotice(function()
	return localPlayer:GetAttribute(ATTR_PROFILE_LOADED) == true
end, 18.0, "Still loading your profile...")

-- Stage 3: Character spawn + verify arrival at last saved coordinates
setProgress(48, "Positioning character at last location...")
waitWithNotice(function()
	return findReadyCharacter() ~= nil
end, 12.0, "Still spawning your character...")

local expectedResumePos = localPlayer:GetAttribute(ATTR_RESUME_POS)
if typeof(expectedResumePos) == "Vector3" then
	local function isAtResumePos(): boolean
		local _, root = findReadyCharacter()
		return root ~= nil and (root.Position - expectedResumePos).Magnitude <= 14.0
	end
	if not isAtResumePos() then
		setProgress(48, "Waiting for saved world position...")
		-- Capped: a player who moved or respawned meanwhile would never match the saved spot
		if not waitForCondition(isAtResumePos, RESUME_WAIT_MAX_SEC, 0.08) then
			appendLoadingLog("[RESUME] Continuing from current position")
		end
	end
end
local character = findReadyCharacter()

-- Stage 4: Stream terrain & structures around final position + preload character assets
setProgress(68, "Preloading audio & skybox...")
local audioIds, skyboxIds, loadingAudioCount, loadingSkyboxCount = collectLoadingAssetIds()
appendLoadingLog("[ASSET] Audio registry: " .. tostring(loadingAudioCount) .. " entries / " .. tostring(#audioIds) .. " unique")
appendLoadingLog("[ASSET] Preloading skybox: " .. tostring(loadingSkyboxCount) .. " textures")

if #audioIds > 0 then
	local audioInstances: { Instance } = {}
	for audioIndex, id in audioIds do
		local sound = Instance.new("Sound")
		sound.Name = "LoadingPreloadAudio_" .. tostring(audioIndex)
		sound.SoundId = id
		sound.Volume = 0.0
		sound.Looped = false
		sound.Parent = SoundService
		table.insert(audioInstances, sound)
	end

	local loadedCount, failedCount = preloadInstances(audioInstances)
	for _, sound in audioInstances do
		sound:Destroy()
	end
	appendLoadingLog("[ASSET] Audio loaded: " .. tostring(loadedCount) .. "/" .. tostring(#audioIds))
	if failedCount > 0 then
		appendLoadingLog("[ASSET] Audio failed: " .. tostring(failedCount))
	end
else
	appendLoadingLog("[ASSET] No audio registry found")
end

if #skyboxIds > 0 then
	local skyboxInstances: { Instance } = {}
	for skyboxIndex, id in skyboxIds do
		local image = Instance.new("ImageLabel")
		image.Name = "LoadingPreloadSkybox_" .. tostring(skyboxIndex)
		image.Image = id
		image.ImageTransparency = 1.0
		image.Size = UDim2.fromOffset(1, 1)
		image.Visible = false
		image.Parent = screenGui
		table.insert(skyboxInstances, image)
	end

	local loadedCount, failedCount = preloadInstances(skyboxInstances)
	for _, image in skyboxInstances do
		image:Destroy()
	end
	appendLoadingLog("[ASSET] Skybox loaded: " .. tostring(loadedCount) .. "/" .. tostring(#skyboxIds))
	if failedCount > 0 then
		appendLoadingLog("[ASSET] Skybox failed: " .. tostring(failedCount))
	end
else
	appendLoadingLog("[ASSET] No active Sky found")
end

setProgress(68, "Streaming terrain around final position...")
if character ~= nil then
	local activeChar = character :: Model
	appendLoadingLog("[STREAM] Server terrain stream complete")

	setProgress(78, "Preloading character & local assets...")
	pcall(function()
		ContentProvider:PreloadAsync({ activeChar })
	end)
end

-- Stage 5: Rendering trees & procedural foliage around final position before 100%
setProgress(84, "Rendering trees...")
do
	local treeDeadline = os.clock() + 10.0
	local lastLoggedChunks = -1
	while os.clock() < treeDeadline do
		local worldAreas = Workspace:FindFirstChild("WorldAreas")
		local serverForestBuilt = (worldAreas == nil) or (worldAreas:GetAttribute("ProceduralForestVersion") ~= nil)
		local cullingReady = localPlayer:GetAttribute("SurvivalForestCullingReady") == true
		local foliageReady = localPlayer:GetAttribute("SurvivalFoliageReady") == true
		local fLoaded = localPlayer:GetAttribute("SurvivalFoliageLoaded")
		local fTotal = localPlayer:GetAttribute("SurvivalFoliageTotal")

		if typeof(fLoaded) == "number" and typeof(fTotal) == "number" and fTotal > 0 then
			local ratio = math.clamp(fLoaded / fTotal, 0, 1)
			local treePct = 84 + math.floor(ratio * 10 + 0.5)
			if treePct > currentProgress then
				currentProgress = treePct
				pctLabel.Text = string.format("%d%%", math.floor(currentProgress + 0.5))
				local activeSegments = math.ceil(currentProgress / 100.0 * SEGMENT_COUNT)
				for segmentIndex, block in progressBlocks do
					block.BackgroundColor3 = if segmentIndex <= activeSegments then COLOR_ORANGE else COLOR_TRACK
				end
			end
			if fLoaded ~= lastLoggedChunks and (fLoaded == fTotal or fLoaded % 6 == 0) then
				lastLoggedChunks = fLoaded
				appendLoadingLog(string.format("[TREES] Foliage chunks: %d/%d", fLoaded, fTotal))
			end
		end

		if serverForestBuilt and cullingReady and foliageReady then
			appendLoadingLog("[TREES] All nearby trees rendered")
			break
		end
		task.wait(0.08)
	end
end

-- Wait for streaming/asset queue to drain or stabilize before revealing the world
setProgress(95, "Finalizing world render...")
do
	local queueDeadline = os.clock() + 4.0
	local stableSince: number? = nil
	local lastQueue = ContentProvider.RequestQueueSize
	while os.clock() < queueDeadline do
		local q = ContentProvider.RequestQueueSize
		if q <= 6 then
			break
		end
		if q == lastQueue then
			if not stableSince then
				stableSince = os.clock()
			elseif (os.clock() - stableSince) >= 0.65 then
				break
			end
		else
			lastQueue = q
			stableSince = nil
		end
		task.wait(0.08)
	end
end

-- Stage 6: Wait for camera + several real GPU frames at final position
setProgress(98, "Rendering scene...")
waitForCondition(function()
	return Workspace.CurrentCamera ~= nil
end, 3.0, 0.05)

for _ = 1, 10 do
	RunService.RenderStepped:Wait()
end
end, function(err)
	return debug.traceback(tostring(err))
end)

if not loadingSequenceOk then
	warn("[LoadingScreen] Loading step failed, opening the world anyway: " .. tostring(loadingSequenceErr))
end

-- Runs even after a failed step, otherwise the player is locked behind this screen
slideshowRunning = false
setProgress(100, "Ready")
waitForTerminalCatchUp(0.35)
task.wait(0.12)

releaseAudioMute()

local fadeOut = TweenService:Create(
	rootCanvas,
	TweenInfo.new(0.50, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	{ GroupTransparency = 1 }
)
fadeOut:Play()
fadeOut.Completed:Wait()
screenGui:Destroy()
