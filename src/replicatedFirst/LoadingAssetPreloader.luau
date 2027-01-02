--!strict

-- Download queue for the loading screen. Every unique asset is one job, so progress and retries are per asset.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

type Job = {
	Key: string,
	Target: Instance,
}

local LoadingAssetPreloader = {}

local FULL_WORKERS = 32
-- After a skip the rest keeps downloading slowly, so it does not fight gameplay for bandwidth
local BACKGROUND_WORKERS = 4
local MAX_ATTEMPTS = 3
local SCAN_YIELD_EVERY = 2500

-- Ids that only exist as constants inside client modules
local EXTRA_SOUND_IDS = table.freeze({
	"rbxassetid://124606198655162",
	"rbxassetid://92557993470325",
})
local EXTRA_IMAGE_IDS = table.freeze({
	"rbxassetid://6071575925",
	"rbxassetid://135056531096825",
	"rbxassetid://86826102049394",
	"rbxassetid://81087755471612",
})

local queue: { Job } = {}
local queueHead = 1
local seenKeys: { [string]: boolean } = {}
local failedKeys: { string } = {}
local activeWorkers = 0
local workerLimit = FULL_WORKERS
local totalJobs = 0
local doneJobs = 0

local function tryPreload(target: Instance): boolean
	local allLoaded = true
	local ok = pcall(function()
		ContentProvider:PreloadAsync({ target }, function(_contentId: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				allLoaded = false
			end
		end)
	end)
	return ok and allLoaded
end

local function runWorker()
	while activeWorkers <= workerLimit do
		local job = queue[queueHead]
		if not job then
			break
		end
		queueHead += 1

		local loaded = false
		for attempt = 1, MAX_ATTEMPTS do
			loaded = tryPreload(job.Target)
			if loaded then
				break
			end
			if attempt < MAX_ATTEMPTS then
				task.wait(0.6 * attempt)
			end
		end
		if not loaded then
			table.insert(failedKeys, job.Key)
		end
		doneJobs += 1
	end
	activeWorkers -= 1
end

local function pump()
	local waiting = #queue - queueHead + 1
	while waiting > 0 and activeWorkers < workerLimit do
		activeWorkers += 1
		waiting -= 1
		task.spawn(runWorker)
	end
end

local function claimKey(key: string): boolean
	if seenKeys[key] then
		return false
	end
	seenKeys[key] = true
	return true
end

local function pushJob(key: string, target: Instance)
	totalJobs += 1
	table.insert(queue, { Key = key, Target = target })
end

-- rbxasset:// files ship with the Roblox client and need no download
local function isRemoteId(id: unknown): boolean
	return typeof(id) == "string" and id ~= "" and string.sub(id :: string, 1, 11) ~= "rbxasset://"
end

local function addSound(id: string)
	if isRemoteId(id) and claimKey("Sound " .. id) then
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.Volume = 0.0
		pushJob("Sound " .. id, sound)
	end
end

local function addImage(id: string)
	if isRemoteId(id) and claimKey("Image " .. id) then
		local image = Instance.new("ImageLabel")
		image.Image = id
		pushJob("Image " .. id, image)
	end
end

local function addAnimation(id: string)
	if isRemoteId(id) and claimKey("Animation " .. id) then
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		pushJob("Animation " .. id, animation)
	end
end

local function addAnimationNumber(assetId: number)
	if assetId > 0 then
		addAnimation("rbxassetid://" .. tostring(assetId))
	end
end

local function addSoundsInTable(value: unknown)
	if typeof(value) == "string" then
		if string.sub(value, 1, 13) == "rbxassetid://" then
			addSound(value)
		end
	elseif typeof(value) == "table" then
		for _, child in value :: { [any]: unknown } do
			addSoundsInTable(child)
		end
	end
end

local function addFromInstance(inst: Instance)
	if inst:IsA("MeshPart") then
		local key = "Mesh " .. inst.MeshId .. " " .. inst.TextureID
		if isRemoteId(inst.MeshId) and claimKey(key) then
			pushJob(key, inst)
		end
	elseif inst:IsA("SpecialMesh") then
		local key = "Mesh " .. inst.MeshId .. " " .. inst.TextureId
		if isRemoteId(inst.MeshId) and claimKey(key) then
			pushJob(key, inst)
		end
	elseif inst:IsA("Decal") then
		addImage(inst.Texture)
	elseif inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
		addImage(inst.Texture)
	elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		addImage(inst.Image)
	elseif inst:IsA("Sound") then
		addSound(inst.SoundId)
	elseif inst:IsA("Animation") then
		addAnimation(inst.AnimationId)
	elseif inst:IsA("Sky") then
		for _, id in {
			inst.SkyboxBk,
			inst.SkyboxDn,
			inst.SkyboxFt,
			inst.SkyboxLf,
			inst.SkyboxRt,
			inst.SkyboxUp,
			inst.SunTextureId,
			inst.MoonTextureId,
		} do
			addImage(id)
		end
	elseif inst:IsA("MaterialVariant") then
		for _, property in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
			local ok, id = pcall(function()
				return (inst :: any)[property]
			end)
			if ok and typeof(id) == "string" then
				addImage(id)
			end
		end
	end
end

-- Everything listed in the shared registries: all sounds with variants, all clips, all PBR texture sets
function LoadingAssetPreloader.QueueRegistries(shared: Instance)
	local survival = shared:WaitForChild("survival")
	local SoundAssets = require(shared:WaitForChild("SoundAssets")) :: any
	local SoundVariants = require(shared:WaitForChild("SoundVariants")) :: any
	local WeaponAnimations = require(shared:WaitForChild("WeaponAnimations")) :: any
	local MonsterAnimations = require(survival:WaitForChild("MonsterAnimations")) :: any
	local AlsClips = require(shared:WaitForChild("AlsController"):WaitForChild("Clips")) :: any
	local GauntletConfig = require(shared:WaitForChild("WeaponsController"):WaitForChild("Config")) :: any

	for _, surface in shared:WaitForChild("PbrSurfaceAppearances"):GetChildren() do
		local key = "Texture set " .. surface.Name
		if claimKey(key) then
			pushJob(key, surface)
		end
	end
	for _, id in EXTRA_IMAGE_IDS do
		addImage(id)
	end

	for _, clip in AlsClips do
		addAnimationNumber(clip.id)
	end
	for _, clip in WeaponAnimations.Clips do
		addAnimationNumber(clip.RightAssetId)
		addAnimationNumber(clip.LeftAssetId)
	end
	for _, clip in MonsterAnimations.Clips do
		addAnimationNumber(clip.AssetId)
	end

	for _, id in SoundAssets.Ids do
		addSound(id)
	end
	for _, variants in SoundVariants.ByKey do
		for _, variant in variants do
			addSound(variant.Id)
		end
	end
	addSoundsInTable(GauntletConfig)
	for _, id in EXTRA_SOUND_IDS do
		addSound(id)
	end
	pump()
end

-- Scans what has replicated so far and returns how many new assets were found
function LoadingAssetPreloader.QueueWorld(character: Model?, playerGui: Instance, ignoredGui: Instance): number
	local before = totalJobs
	if character and claimKey("Character") then
		pushJob("Character", character)
	end

	-- The server resolves the tactical map tiles and publishes them as attributes
	for name, value in ReplicatedStorage:GetAttributes() do
		if string.sub(name, 1, 12) == "JakselMap4K_" and typeof(value) == "string" then
			addImage(value)
		end
	end

	local scanned = 0
	for _, root in { Workspace, ReplicatedStorage, MaterialService, Lighting, SoundService, playerGui } :: { Instance } do
		for _, inst in root:GetDescendants() do
			if inst ~= ignoredGui and not inst:IsDescendantOf(ignoredGui) then
				addFromInstance(inst)
			end
			scanned += 1
			if scanned % SCAN_YIELD_EVERY == 0 then
				pump()
				task.wait()
			end
		end
	end
	pump()
	return totalJobs - before
end

function LoadingAssetPreloader.GetCounts(): (number, number, number)
	return doneJobs, totalJobs, #failedKeys
end

function LoadingAssetPreloader.IsIdle(): boolean
	return doneJobs >= totalJobs
end

function LoadingAssetPreloader.GetFailedKeys(): { string }
	return table.clone(failedKeys)
end

function LoadingAssetPreloader.EnterBackgroundMode()
	workerLimit = BACKGROUND_WORKERS
end

return table.freeze(LoadingAssetPreloader)
