--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PerformanceConfig = require(Shared:WaitForChild("PerformanceConfig"))
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))

export type PerformancePresetId = PerformanceConfig.PerformancePresetId
export type PerformancePresetSpec = PerformanceConfig.PerformancePresetSpec
export type PresetChangedListener = (presetId: PerformancePresetId, spec: PerformancePresetSpec) -> ()
export type SettingsChangedListener = () -> ()

local ATTR = PerformanceConfig.Attributes
local DEFAULTS = PerformanceConfig.Defaults

local COMBAT_BUSES: { string } = table.freeze({ "SG_Weapons", "SG_MeleeDuel", "SG_UI" })
local AMBIENCE_BUSES: { string } = table.freeze({ "SG_Monsters", "SG_Ambience", "SG_Vitals" })

local PerformanceTierClient = {}

local localPlayer = Players.LocalPlayer
local initialized = false
local currentPresetId: PerformancePresetId = "Balanced"
local lookSensitivityPct: number = DEFAULTS.LookSensitivityPct
local combatSfxPct: number = DEFAULTS.CombatSfxPct
local ambienceSfxPct: number = DEFAULTS.AmbienceSfxPct
local smoothedFps: number = 60.0

local presetListeners: { PresetChangedListener } = {}
local settingsListeners: { SettingsChangedListener } = {}
local settingsSyncRemote: RemoteEvent? = nil
local suppressServerPush = false
local pushQueued = false

local function scheduleServerSettingsPush()
	if suppressServerPush or pushQueued or not RunService:IsClient() then
		return
	end
	pushQueued = true
	task.delay(0.45, function()
		pushQueued = false
		if suppressServerPush then
			return
		end
		local rem = settingsSyncRemote
		if rem then
			rem:FireServer({
				PerfPreset = currentPresetId,
				Sensitivity = lookSensitivityPct,
				CombatSfx = combatSfxPct,
				AmbienceSfx = ambienceSfxPct,
			})
		end
	end)
end

local function detectInitialPreset(): PerformancePresetId
	if localPlayer then
		local savedAttr = localPlayer:GetAttribute(ATTR.PresetId)
		if PerformanceConfig.IsValidPreset(savedAttr) then
			return savedAttr :: PerformancePresetId
		end
	end

	-- Smart one-time boot default without automatic mid-game quality downgrades
	if UserInputService.TouchEnabled then
		return "Balanced"
	end
	local okQ, qualityVal = pcall(function(): number
		local ugs = UserSettings():GetService("UserGameSettings")
		return ugs.SavedQualityLevel.Value
	end)
	if okQ and typeof(qualityVal) == "number" and qualityVal > 0 and qualityVal <= 5 then
		return "Balanced"
	end
	return "High"
end

local function applySoundBusVolumes()
	local defaultVols = SoundAssets.BusDefaultVolumes :: { [string]: number }
	local isLoadingMuted = localPlayer ~= nil and localPlayer:GetAttribute("SurvivalLoadingActive") == true
	local combatScale = if isLoadingMuted then 0.0 else math.clamp(combatSfxPct / 100.0, 0.0, 1.5)
	local ambScale = if isLoadingMuted then 0.0 else math.clamp(ambienceSfxPct / 100.0, 0.0, 1.5)

	for _, busName in COMBAT_BUSES do
		local group = SoundService:FindFirstChild(busName)
		if group and group:IsA("SoundGroup") then
			group.Volume = (defaultVols[busName] or 1.0) * combatScale
		end
	end
	for _, busName in AMBIENCE_BUSES do
		local group = SoundService:FindFirstChild(busName)
		if group and group:IsA("SoundGroup") then
			group.Volume = (defaultVols[busName] or 1.0) * ambScale
		end
	end
end

local function fireSettingsListeners()
	for _, fn in settingsListeners do
		task.spawn(fn)
	end
end

local function ensureInitialized()
	if initialized then
		return
	end
	initialized = true

	currentPresetId = detectInitialPreset()
	if localPlayer then
		local rawSens = localPlayer:GetAttribute(ATTR.LookSensitivityPct)
		if typeof(rawSens) == "number" and rawSens == rawSens then
			lookSensitivityPct = math.clamp(math.floor(rawSens + 0.5), DEFAULTS.MinSensitivityPct, DEFAULTS.MaxSensitivityPct)
		end
		local rawCombat = localPlayer:GetAttribute(ATTR.CombatSfxPct)
		if typeof(rawCombat) == "number" and rawCombat == rawCombat then
			combatSfxPct = math.clamp(math.floor(rawCombat + 0.5), DEFAULTS.MinAudioPct, DEFAULTS.MaxAudioPct)
		end
		local rawAmb = localPlayer:GetAttribute(ATTR.AmbienceSfxPct)
		if typeof(rawAmb) == "number" and rawAmb == rawAmb then
			ambienceSfxPct = math.clamp(math.floor(rawAmb + 0.5), DEFAULTS.MinAudioPct, DEFAULTS.MaxAudioPct)
		end

		localPlayer:SetAttribute(ATTR.PresetId, currentPresetId)
		localPlayer:SetAttribute(ATTR.LookSensitivityPct, lookSensitivityPct)
		localPlayer:SetAttribute(ATTR.CombatSfxPct, combatSfxPct)
		localPlayer:SetAttribute(ATTR.AmbienceSfxPct, ambienceSfxPct)
	end

	applySoundBusVolumes()
	SoundService.ChildAdded:Connect(function(child: Instance)
		if child:IsA("SoundGroup") then
			applySoundBusVolumes()
		end
	end)
	if localPlayer then
		localPlayer:GetAttributeChangedSignal("SurvivalLoadingActive"):Connect(function()
			applySoundBusVolumes()
		end)
	end

	if RunService:IsClient() then
		RunService.RenderStepped:Connect(function(dt: number)
			if dt > 0.0005 and dt < 0.5 then
				local instFps = math.clamp(1.0 / dt, 5.0, 240.0)
				local alpha = math.clamp(dt * 4.5, 0.02, 0.35)
				smoothedFps += (instFps - smoothedFps) * alpha
			end
		end)

		task.spawn(function()
			local folder = ReplicatedStorage:WaitForChild("SurvivalSystemRemotes", 15)
			local rem = if folder then folder:WaitForChild("ProfileSettingsSync", 15) else nil
			if rem and rem:IsA("RemoteEvent") then
				settingsSyncRemote = rem
				rem.OnClientEvent:Connect(function(rawPayload: unknown)
					if type(rawPayload) ~= "table" then
						return
					end
					local data = rawPayload :: { [string]: any }
					suppressServerPush = true
					if PerformanceConfig.IsValidPreset(data.PerfPreset) then
						PerformanceTierClient.SetPresetId(data.PerfPreset :: PerformancePresetId)
					end
					if type(data.Sensitivity) == "number" and data.Sensitivity == data.Sensitivity then
						PerformanceTierClient.SetLookSensitivityPct(data.Sensitivity)
					end
					if type(data.CombatSfx) == "number" and data.CombatSfx == data.CombatSfx then
						local nextCombat = math.clamp(
							math.floor(data.CombatSfx + 0.5),
							DEFAULTS.MinAudioPct,
							DEFAULTS.MaxAudioPct
						)
						if nextCombat ~= combatSfxPct then
							combatSfxPct = nextCombat
							if localPlayer then
								localPlayer:SetAttribute(ATTR.CombatSfxPct, combatSfxPct)
							end
						end
					end
					if type(data.AmbienceSfx) == "number" and data.AmbienceSfx == data.AmbienceSfx then
						local nextAmb = math.clamp(
							math.floor(data.AmbienceSfx + 0.5),
							DEFAULTS.MinAudioPct,
							DEFAULTS.MaxAudioPct
						)
						if nextAmb ~= ambienceSfxPct then
							ambienceSfxPct = nextAmb
							if localPlayer then
								localPlayer:SetAttribute(ATTR.AmbienceSfxPct, ambienceSfxPct)
							end
						end
					end
					applySoundBusVolumes()
					fireSettingsListeners()
					suppressServerPush = false
				end)
			end
		end)
	end
end

function PerformanceTierClient.GetPresetId(): PerformancePresetId
	ensureInitialized()
	return currentPresetId
end

function PerformanceTierClient.GetSpec(): PerformancePresetSpec
	ensureInitialized()
	return PerformanceConfig.GetSpec(currentPresetId)
end

-- Manual user selection only (never invoked automatically on FPS dips)
function PerformanceTierClient.SetPresetId(nextPreset: PerformancePresetId)
	ensureInitialized()
	if not PerformanceConfig.IsValidPreset(nextPreset) or nextPreset == currentPresetId then
		return
	end
	currentPresetId = nextPreset
	if localPlayer then
		localPlayer:SetAttribute(ATTR.PresetId, currentPresetId)
	end
	local spec = PerformanceConfig.GetSpec(currentPresetId)
	for _, fn in presetListeners do
		task.spawn(fn, currentPresetId, spec)
	end
	fireSettingsListeners()
	scheduleServerSettingsPush()
end

function PerformanceTierClient.OnChanged(listener: PresetChangedListener): () -> ()
	ensureInitialized()
	table.insert(presetListeners, listener)
	return function()
		local idx = table.find(presetListeners, listener)
		if idx then
			table.remove(presetListeners, idx)
		end
	end
end

function PerformanceTierClient.OnSettingsChanged(listener: SettingsChangedListener): () -> ()
	ensureInitialized()
	table.insert(settingsListeners, listener)
	return function()
		local idx = table.find(settingsListeners, listener)
		if idx then
			table.remove(settingsListeners, idx)
		end
	end
end

function PerformanceTierClient.GetSmoothedFps(): number
	ensureInitialized()
	return math.clamp(math.floor(smoothedFps + 0.5), 1, 240)
end

function PerformanceTierClient.GetPingMs(): number
	if not localPlayer then
		return 0
	end
	local ok, sec = pcall(function(): number
		return localPlayer:GetNetworkPing()
	end)
	if ok and typeof(sec) == "number" and sec >= 0 and sec < 10 then
		return math.max(1, math.floor(sec * 1000.0 + 0.5))
	end
	return 0
end

function PerformanceTierClient.GetLookSensitivityPct(): number
	ensureInitialized()
	return lookSensitivityPct
end

function PerformanceTierClient.GetLookSensitivityScale(): number
	ensureInitialized()
	return math.clamp(lookSensitivityPct / 100.0, 0.40, 1.60)
end

function PerformanceTierClient.SetLookSensitivityPct(targetPct: number)
	ensureInitialized()
	if typeof(targetPct) ~= "number" or targetPct ~= targetPct then
		return
	end
	local nextVal = math.clamp(math.floor(targetPct + 0.5), DEFAULTS.MinSensitivityPct, DEFAULTS.MaxSensitivityPct)
	if nextVal == lookSensitivityPct then
		return
	end
	lookSensitivityPct = nextVal
	if localPlayer then
		localPlayer:SetAttribute(ATTR.LookSensitivityPct, lookSensitivityPct)
	end
	fireSettingsListeners()
	scheduleServerSettingsPush()
end

function PerformanceTierClient.AdjustLookSensitivityPct(deltaPct: number)
	ensureInitialized()
	local nextVal = math.clamp(lookSensitivityPct + deltaPct, DEFAULTS.MinSensitivityPct, DEFAULTS.MaxSensitivityPct)
	if nextVal == lookSensitivityPct then
		return
	end
	lookSensitivityPct = nextVal
	if localPlayer then
		localPlayer:SetAttribute(ATTR.LookSensitivityPct, lookSensitivityPct)
	end
	fireSettingsListeners()
	scheduleServerSettingsPush()
end

function PerformanceTierClient.GetCombatSfxPct(): number
	ensureInitialized()
	return combatSfxPct
end

function PerformanceTierClient.AdjustCombatSfxPct(deltaPct: number)
	ensureInitialized()
	local nextVal = math.clamp(combatSfxPct + deltaPct, DEFAULTS.MinAudioPct, DEFAULTS.MaxAudioPct)
	if nextVal == combatSfxPct then
		return
	end
	combatSfxPct = nextVal
	if localPlayer then
		localPlayer:SetAttribute(ATTR.CombatSfxPct, combatSfxPct)
	end
	applySoundBusVolumes()
	fireSettingsListeners()
	scheduleServerSettingsPush()
end

function PerformanceTierClient.GetAmbienceSfxPct(): number
	ensureInitialized()
	return ambienceSfxPct
end

function PerformanceTierClient.AdjustAmbienceSfxPct(deltaPct: number)
	ensureInitialized()
	local nextVal = math.clamp(ambienceSfxPct + deltaPct, DEFAULTS.MinAudioPct, DEFAULTS.MaxAudioPct)
	if nextVal == ambienceSfxPct then
		return
	end
	ambienceSfxPct = nextVal
	if localPlayer then
		localPlayer:SetAttribute(ATTR.AmbienceSfxPct, ambienceSfxPct)
	end
	applySoundBusVolumes()
	fireSettingsListeners()
	scheduleServerSettingsPush()
end

function PerformanceTierClient.ReapplyAudioBuses()
	ensureInitialized()
	applySoundBusVolumes()
end

return table.freeze(PerformanceTierClient)
