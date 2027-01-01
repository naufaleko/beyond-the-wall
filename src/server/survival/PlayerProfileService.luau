--!strict

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local PerformanceConfig = require(Shared:WaitForChild("PerformanceConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local OnboardingConfig = require(SurvivalShared:WaitForChild("OnboardingConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MedicalService = require(script.Parent:WaitForChild("MedicalService"))
local MissionService = require(script.Parent:WaitForChild("MissionService"))
local ThrowableService = require(script.Parent:WaitForChild("ThrowableService"))
local WorkbenchService = require(script.Parent:WaitForChild("WorkbenchService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type SavedSettingsData = SurvivalTypes.SavedSettingsData
type SavedWorldResume = SurvivalTypes.SavedWorldResume
type SavedBodyData = SurvivalTypes.SavedBodyData

type ProfileMeta = {
	LockJobId: string,
	LockAt: number,
	UpdatedAt: number,
	SaveCount: number,
}

type ProfileDocument = {
	SchemaVersion: number,
	Meta: ProfileMeta,
	Mastery: { [string]: any }?,
	Missions: { [string]: any }?,
	Backpack: { [string]: any }?,
	Crime: { [string]: any }?,
	Medical: { [string]: any }?,
	Throwables: { [string]: any }?,
	Onboarding: { [string]: any }?,
	SuppressorShots: number?,
	Settings: SavedSettingsData?,
	WorldResume: SavedWorldResume?,
	Body: SavedBodyData?,
	WasCombatLogged: boolean?,
}

type CachedTransform = {
	Pos: Vector3,
	Yaw: number,
	InShelter: boolean,
}

type PlayerSession = {
	UserId: number,
	Key: string,
	Loaded: boolean,
	Saving: boolean,
	Exited: boolean,
	InitialSpawnHandled: boolean,
	LastSavedClock: number,
	Settings: SavedSettingsData,
	LastTransform: CachedTransform?,
}

local SCHEMA_VERSION = 3
local STORE_NAME = "BeyondTheWall_Profiles"
local STUDIO_SCOPE = "Studio_v4"
local LIVE_SCOPE = "Live_v4"
local MOCK_SCOPE = "Mock_v4"
local LOCK_LEASE_SEC = 180
local LOAD_LOCK_RETRIES = 5
local LOAD_RETRY_WAIT_SEC = 1.25
local AUTOSAVE_INTERVAL_SEC = 90.0
local AUTOSAVE_CHECK_STEP_SEC = 5.0
local TRANSFORM_SAMPLE_STEP_SEC = 0.50

local ATTR = SurvivalTypes.Attributes
local PERF_ATTR = PerformanceConfig.Attributes
local PERF_DEFAULTS = PerformanceConfig.Defaults
local SERVER_SESSION_ID = if game.JobId ~= "" then game.JobId else ("Studio_" .. HttpService:GenerateGUID(false))

local PlayerProfileService = {}

local sessions: { [Player]: PlayerSession } = {}
local settingsRateLimit: { [Player]: number } = {}
local mockRecords: { [string]: ProfileDocument } = {}
local activeDataStore: DataStore? = nil
local useMockStore = false
local mockWarnedOnce = false
local activeScopeLabel = if RunService:IsStudio() then STUDIO_SCOPE else LIVE_SCOPE
local isServerShuttingDown = false
local remotesRef: SurvivalRemoteBundle? = nil
local started = false
local resumeSpawnLocations: { [Player]: SpawnLocation } = {}

local function createDefaultSettings(): SavedSettingsData
	return {
		PerfPreset = "",
		Sensitivity = PERF_DEFAULTS.LookSensitivityPct,
		CombatSfx = PERF_DEFAULTS.CombatSfxPct,
		AmbienceSfx = PERF_DEFAULTS.AmbienceSfxPct,
	}
end

local function sanitizeSettings(raw: unknown): SavedSettingsData
	local out = createDefaultSettings()
	if type(raw) ~= "table" then
		return out
	end
	local data = raw :: { [string]: any }
	if PerformanceConfig.IsValidPreset(data.PerfPreset) then
		out.PerfPreset = data.PerfPreset :: string
	end
	if type(data.Sensitivity) == "number" and data.Sensitivity == data.Sensitivity then
		out.Sensitivity = math.clamp(
			math.floor(data.Sensitivity + 0.5),
			PERF_DEFAULTS.MinSensitivityPct,
			PERF_DEFAULTS.MaxSensitivityPct
		)
	end
	if type(data.CombatSfx) == "number" and data.CombatSfx == data.CombatSfx then
		out.CombatSfx = math.clamp(
			math.floor(data.CombatSfx + 0.5),
			PERF_DEFAULTS.MinAudioPct,
			PERF_DEFAULTS.MaxAudioPct
		)
	end
	if type(data.AmbienceSfx) == "number" and data.AmbienceSfx == data.AmbienceSfx then
		out.AmbienceSfx = math.clamp(
			math.floor(data.AmbienceSfx + 0.5),
			PERF_DEFAULTS.MinAudioPct,
			PERF_DEFAULTS.MaxAudioPct
		)
	end
	return out
end

local function sanitizeWorldResume(raw: unknown): SavedWorldResume?
	if type(raw) ~= "table" then
		return nil
	end
	local data = raw :: { [string]: any }
	local x = data.X
	local y = data.Y
	local z = data.Z
	local yaw = if type(data.Yaw) == "number" and data.Yaw == data.Yaw then data.Yaw else 0.0
	if
		type(x) ~= "number"
		or x ~= x
		or type(y) ~= "number"
		or y ~= y
		or type(z) ~= "number"
		or z ~= z
		or math.abs(x) > 6000
		or math.abs(z) > 6000
		or y < -150
		or y > 800
	then
		return nil
	end
	return {
		X = x,
		Y = y,
		Z = z,
		Yaw = yaw,
	}
end

local function toast(player: Player, category: string, message: string)
	local bundle = remotesRef
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function switchToMockFallback(reason: string)
	useMockStore = true
	activeScopeLabel = MOCK_SCOPE
	if not mockWarnedOnce then
		mockWarnedOnce = true
		warn("[PlayerProfileService] Studio DataStore unavailable (" .. reason .. "); using in-memory " .. MOCK_SCOPE .. " store.")
	end
	for plr in sessions do
		if plr.Parent then
			plr:SetAttribute(ATTR.ProfileStoreScope, activeScopeLabel)
		end
	end
end

local function initDataStore()
	if RunService:IsStudio() and game.GameId == 0 then
		switchToMockFallback("Unpublished local place GameId == 0")
		return
	end
	local scope = if RunService:IsStudio() then STUDIO_SCOPE else LIVE_SCOPE
	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME, scope)
	end)
	if ok and storeOrErr then
		activeDataStore = storeOrErr
		activeScopeLabel = scope
	else
		switchToMockFallback(tostring(storeOrErr))
	end
end

local function runStoreUpdate(key: string, transformFn: (oldDoc: any) -> any): (boolean, any)
	if not useMockStore and activeDataStore ~= nil then
		local store = activeDataStore :: DataStore
		local ok, resOrErr = pcall(function()
			return store:UpdateAsync(key, transformFn)
		end)
		if ok then
			return true, resOrErr
		end
		if RunService:IsStudio() then
			switchToMockFallback(tostring(resOrErr))
		else
			warn("[PlayerProfileService] DataStore UpdateAsync failed for " .. key .. ": " .. tostring(resOrErr))
			return false, resOrErr
		end
	end

	-- In-memory fallback store used in offline/unpublished Studio sessions
	local currentCopy = if mockRecords[key] then HttpService:JSONDecode(HttpService:JSONEncode(mockRecords[key])) else nil
	local nextDoc = transformFn(currentCopy)
	if nextDoc ~= nil then
		mockRecords[key] = HttpService:JSONDecode(HttpService:JSONEncode(nextDoc))
	end
	return true, mockRecords[key]
end

local function sampleGroundY(pos: Vector3, ignoreChar: Model?): number
	local excludes: { Instance } = {}
	local zf = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zf then
		table.insert(excludes, zf)
	end
	if ignoreChar then
		table.insert(excludes, ignoreChar)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(excludes, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	local hit = Workspace:Raycast(
		Vector3.new(pos.X, math.max(pos.Y + 90.0, 360.0), pos.Z),
		Vector3.new(0, -480.0, 0),
		params
	)
	if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide) then
		return hit.Position.Y
	end
	if Workspace.Terrain:CountCells() > 1000 then
		return JakartaTerrainData.SampleHeight(pos.X, pos.Z)
	end
	return pos.Y - 3.0
end

-- Spawns a physical lootable satchel at a combat-logger's exit spot without modifying SalvageScoutService
local function spawnCombatLogSatchel(
	dropPos: Vector3,
	ownerName: string,
	lootMap: { [string]: number },
	totalItems: number
)
	if totalItems <= 0 then
		return
	end
	local folderInst = Workspace:FindFirstChild(WorkbenchConfig.DroppedSatchelFolderName)
	local folder: Folder
	if folderInst and folderInst:IsA("Folder") then
		folder = folderInst
	else
		local created = Instance.new("Folder")
		created.Name = WorkbenchConfig.DroppedSatchelFolderName
		created.Parent = Workspace
		folder = created
	end

	local gy = sampleGroundY(dropPos, nil)
	local groundCF = CFrame.new(dropPos.X, gy, dropPos.Z) * CFrame.Angles(0, math.random() * math.pi * 2.0, 0)
	local scale = 0.76
	local size = WorkbenchConfig.CrateColliderSize * scale

	local box = Instance.new("Part")
	box.Name = "DroppedSalvage_" .. ownerName
	box.Size = size
	box.CFrame = groundCF * CFrame.new(0, size.Y * 0.5, 0)
	box.Color = Color3.fromRGB(214, 124, 28)
	box.Material = Enum.Material.Metal
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = true
	box.CanTouch = false
	box:SetAttribute(ATTR.IsSalvageCache, true)
	box:SetAttribute("IsDroppedSatchel", true)
	box:SetAttribute("DroppedItemCount", totalItems)
	box.Parent = folder
	CollectionService:AddTag(box, WorkbenchConfig.SalvageCacheTag)

	local visual: BasePart? = nil
	local tpl = CloudModelLoader.FindTemplate("SalvageCrate")
	if tpl then
		local cloned = tpl:Clone()
		local meshPart: BasePart? = if cloned:IsA("BasePart")
			then cloned
			else cloned:FindFirstChildWhichIsA("BasePart", true)
		if meshPart then
			CloudModelLoader.ApplyPbrToPart(meshPart, "SalvageCrate", Enum.Material.Metal)
			meshPart.Name = box.Name .. "_Visual3D"
			meshPart.Anchored = true
			meshPart.CanCollide = false
			meshPart.CanQuery = false
			meshPart.CanTouch = false
			meshPart.Size = meshPart.Size * scale
			meshPart.CFrame = groundCF * CFrame.new(WorkbenchConfig.CrateVisualOffset * scale)
			meshPart.Parent = folder
			visual = meshPart
			if cloned ~= meshPart then
				cloned:Destroy()
			end
		else
			cloned:Destroy()
		end
	end

	local beacon = Instance.new("PointLight")
	beacon.Color = Color3.fromRGB(255, 146, 36)
	beacon.Brightness = 1.8
	beacon.Range = 14.0
	beacon.Parent = box

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DroppedSalvagePrompt"
	prompt.ObjectText = string.format("%s's Combat-Log Salvage (%d items)", ownerName, totalItems)
	prompt.ActionText = "Recover / Loot Salvage"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.55
	prompt.MaxActivationDistance = 10.0
	prompt.RequiresLineOfSight = false
	prompt.Parent = box

	local claimed = false
	local function cleanupSatchel()
		if visual and visual.Parent then
			visual:Destroy()
		end
		if box.Parent then
			box:Destroy()
		end
	end

	prompt.Triggered:Connect(function(looter: Player)
		if claimed or not looter.Parent then
			return
		end
		local char = looter.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if
			not char
			or not hum
			or hum.Health <= 0
			or char:GetAttribute(LimbConfig.IsDeadAttribute) == true
			or LimbHealthService.IsDowned(char)
			or not hrp
			or not hrp:IsA("BasePart")
			or (hrp.Position - box.Position).Magnitude > 13.0
		then
			return
		end
		local takenTotal = 0
		for matId, qty in lootMap do
			if qty > 0 then
				local added = BackpackService.AddMaterial or nil
				local gained = 0
				if ZoneService.IsInSafeShelter(char) then
					gained = BackpackService.AddSecuredMaterial(looter, matId, qty)
				else
					gained = BackpackService.AddUnsecuredMaterial(looter, matId, qty)
				end
				local _ = added
				if gained > 0 then
					lootMap[matId] = qty - gained
					takenTotal += gained
				end
			end
		end
		if takenTotal <= 0 then
			return
		end
		local remaining = 0
		for _, qty in lootMap do
			if qty > 0 then
				remaining += qty
			end
		end
		toast(
			looter,
			"Loot",
			string.format("Recovered %d combat-log salvage item%s!", takenTotal, if takenTotal == 1 then "" else "s")
		)
		if remaining <= 0 then
			claimed = true
			cleanupSatchel()
		else
			box:SetAttribute("DroppedItemCount", remaining)
			prompt.ObjectText = string.format("%s's Combat-Log Salvage (%d items)", ownerName, remaining)
		end
	end)

	Debris:AddItem(box, WorkbenchConfig.DroppedSatchelLifetimeSec)
	if visual then
		Debris:AddItem(visual, WorkbenchConfig.DroppedSatchelLifetimeSec)
	end
end

local function captureCharacterTransform(char: Model): CachedTransform?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return nil
	end
	if char:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return nil
	end
	local look = hrp.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	return {
		Pos = hrp.Position,
		Yaw = yaw,
		InShelter = ZoneService.IsInSafeShelter(char),
	}
end

local function syncSettingsToClient(player: Player, settings: SavedSettingsData)
	if not player.Parent then
		return
	end
	if PerformanceConfig.IsValidPreset(settings.PerfPreset) then
		player:SetAttribute(PERF_ATTR.PresetId, settings.PerfPreset)
	end
	player:SetAttribute(PERF_ATTR.LookSensitivityPct, settings.Sensitivity)
	player:SetAttribute(PERF_ATTR.CombatSfxPct, settings.CombatSfx)
	player:SetAttribute(PERF_ATTR.AmbienceSfxPct, settings.AmbienceSfx)

	local bundle = remotesRef
	if bundle and bundle.ProfileSettingsSync then
		bundle.ProfileSettingsSync:FireClient(player, settings)
	end
end

local ONBOARDING_SEEN_ATTR = "SurvivalOnboardingSeen"

local function exportOnboardingData(player: Player): { Seen: { string } }
	local seen: { string } = {}
	local unique: { [string]: boolean } = {}
	local raw = player:GetAttribute(ONBOARDING_SEEN_ATTR)
	if typeof(raw) == "string" and raw ~= "" then
		for id in string.gmatch(raw, "[^,]+") do
			if OnboardingConfig.IsValidSeenId(id) and not unique[id] then
				unique[id] = true
				table.insert(seen, id)
			end
		end
	end
	return { Seen = seen }
end

local function applyOnboardingData(player: Player, rawData: unknown)
	local valid: { string } = {}
	local unique: { [string]: boolean } = {}
	if type(rawData) == "table" then
		local rawSeen = (rawData :: { [string]: any }).Seen
		if type(rawSeen) == "table" then
			for _, id in rawSeen :: { any } do
				if type(id) == "string" and OnboardingConfig.IsValidSeenId(id) and not unique[id] then
					unique[id] = true
					table.insert(valid, id)
				end
			end
		end
	end
	player:SetAttribute(ONBOARDING_SEEN_ATTR, table.concat(valid, ","))
end

local function buildLiveSnapshotDocument(
	player: Player,
	session: PlayerSession,
	isExitSave: boolean
): ProfileDocument
	local char = player.Character
	local latestTf = if char then captureCharacterTransform(char) else nil
	if latestTf then
		session.LastTransform = latestTf
	end
	local tf = session.LastTransform

	local isUnsafe, _unsafeReason = LimbHealthService.IsPlayerUnsafeToLogout(player)
	local isCombatLogExit = isExitSave and (not isServerShuttingDown) and isUnsafe

	local worldResume: SavedWorldResume? = nil
	local bodyData: SavedBodyData? = nil
	local wasCombatLogged = false

	if isCombatLogExit then
		wasCombatLogged = true
		if tf and not tf.InShelter then
			local droppedMap, droppedTotal = BackpackService.ExtractAllUnsecuredForDrop(player)
			if droppedTotal > 0 then
				spawnCombatLogSatchel(tf.Pos, player.DisplayName, droppedMap, droppedTotal)
			end
		end
		if char then
			local lastAttacker, lastAttackAt = LimbHealthService.GetLastAttacker(char)
			BountyCrimeService.ResolveCombatLogBounty(player, lastAttacker, lastAttackAt)
		end
	else
		if tf and tf.InShelter then
			if BackpackService.GetUnsecuredCount(player) > 0 then
				BackpackService.BankUnsecuredSalvage(player, true)
			end
		elseif tf and not tf.InShelter then
			local downed = if char then LimbHealthService.IsDowned(char) else false
			if not downed then
				worldResume = {
					X = math.floor(tf.Pos.X * 100 + 0.5) / 100,
					Y = math.floor(tf.Pos.Y * 100 + 0.5) / 100,
					Z = math.floor(tf.Pos.Z * 100 + 0.5) / 100,
					Yaw = math.floor(tf.Yaw * 1000 + 0.5) / 1000,
				}
				if char then
					bodyData = LimbHealthService.ExportCharacterBodyData(char)
				end
			end
		end
	end

	local nowUnix = os.time()
	return {
		SchemaVersion = SCHEMA_VERSION,
		Meta = {
			LockJobId = if isExitSave then "" else SERVER_SESSION_ID,
			LockAt = if isExitSave then 0 else nowUnix,
			UpdatedAt = nowUnix,
			SaveCount = 1,
		},
		Mastery = MasteryService.ExportProfileData(player),
		Missions = MissionService.ExportProfileData(player),
		Backpack = BackpackService.ExportProfileData(player),
		Crime = BountyCrimeService.ExportProfileData(player),
		Medical = MedicalService.ExportProfileData(player),
		Throwables = ThrowableService.ExportProfileData(player),
		Onboarding = exportOnboardingData(player),
		SuppressorShots = WorkbenchService.GetSuppressorShots(player),
		Settings = sanitizeSettings(session.Settings),
		WorldResume = worldResume,
		Body = bodyData,
		WasCombatLogged = wasCombatLogged,
	}
end

local function writeSnapshotToStore(session: PlayerSession, snapshot: ProfileDocument, releaseLock: boolean): boolean
	local ok = runStoreUpdate(session.Key, function(oldRaw: any): any
		local prevSaveCount = 0
		if type(oldRaw) == "table" and type(oldRaw.Meta) == "table" then
			local oldLock = oldRaw.Meta.LockJobId
			local oldLockAt = if type(oldRaw.Meta.LockAt) == "number" then oldRaw.Meta.LockAt else 0
			if
				type(oldLock) == "string"
				and oldLock ~= ""
				and oldLock ~= SERVER_SESSION_ID
				and (os.time() - oldLockAt) < LOCK_LEASE_SEC
			then
				-- Another live server legitimately took ownership; abort stale write
				return nil
			end
			if type(oldRaw.Meta.SaveCount) == "number" then
				prevSaveCount = oldRaw.Meta.SaveCount
			end
		end
		snapshot.Meta.SaveCount = prevSaveCount + 1
		snapshot.Meta.UpdatedAt = os.time()
		snapshot.Meta.LockJobId = if releaseLock then "" else SERVER_SESSION_ID
		snapshot.Meta.LockAt = if releaseLock then 0 else os.time()
		return snapshot
	end)
	if ok then
		session.LastSavedClock = os.clock()
	end
	return ok
end

local function clearResumeSpawnLocation(player: Player)
	local spawn = resumeSpawnLocations[player]
	if spawn then
		if player.RespawnLocation == spawn then
			player.RespawnLocation = nil
		end
		spawn:Destroy()
		resumeSpawnLocations[player] = nil
	end
end

local function positionCharacterForWorldResume(player: Player, resume: SavedWorldResume): Model?
	local targetVec = Vector3.new(resume.X, resume.Y, resume.Z)
	pcall(function()
		player:RequestStreamAroundAsync(targetVec, 4)
	end)
	if not player.Parent then
		return nil
	end

	local groundY = sampleGroundY(targetVec, nil)
	local safeY = if resume.Y < (groundY + 2.4) then (groundY + 3.15) else resume.Y
	local targetCF = CFrame.new(resume.X, safeY, resume.Z) * CFrame.Angles(0, resume.Yaw, 0)

	local oldSpawn = resumeSpawnLocations[player]
	if oldSpawn then
		oldSpawn:Destroy()
	end

	local resumeSpawn = Instance.new("SpawnLocation")
	resumeSpawn.Name = "ResumeSpawn_" .. tostring(player.UserId)
	resumeSpawn.Size = Vector3.new(4, 1, 4)
	resumeSpawn.CFrame = targetCF
	resumeSpawn.Transparency = 1
	resumeSpawn.Anchored = true
	resumeSpawn.CanCollide = false
	resumeSpawn.CanQuery = false
	resumeSpawn.CanTouch = false
	resumeSpawn.Neutral = true
	resumeSpawn.Enabled = true
	resumeSpawn.Duration = 0
	resumeSpawn.Parent = Workspace
	resumeSpawnLocations[player] = resumeSpawn
	player.RespawnLocation = resumeSpawn

	if player.Character then
		player.Character:Destroy()
	end
	player:LoadCharacter()

	local deadline = os.clock() + 6.0
	while player.Parent and os.clock() < deadline do
		local char = player.Character
		if char and char.Parent then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
				char:PivotTo(targetCF)
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
				player:SetAttribute(ATTR.ResumePos, targetCF.Position)
				clearResumeSpawnLocation(player)
				return char
			end
		end
		task.wait(0.05)
	end

	return nil
end

local function applyDocumentToRuntime(player: Player, session: PlayerSession, doc: ProfileDocument?)
	session.Settings = sanitizeSettings(if doc then doc.Settings else nil)
	syncSettingsToClient(player, session.Settings)

	local resume = if doc and not doc.WasCombatLogged then sanitizeWorldResume(doc.WorldResume) else nil
	local resumedChar: Model? = nil

	local savedWanted = if doc and type(doc.Crime) == "table" then doc.Crime.WantedLevel else nil
	local isSavedOutlaw = type(savedWanted) == "number" and savedWanted > 0
	if isSavedOutlaw and (not resume or ZoneConfig.IsInsideSafeShelterPolygon(resume.X, resume.Z)) then
		local camp = CrimeConfig.OutlawRespawnPosition
		resume = { X = camp.X, Y = camp.Y, Z = camp.Z, Yaw = 0.0 }
	end

	-- Reposition outside SafeShelter BEFORE hydrating UnsecuredLoot and wounds so Shelter auto-bank/auto-heal never fires
	if resume and not session.InitialSpawnHandled then
		session.InitialSpawnHandled = true
		resumedChar = positionCharacterForWorldResume(player, resume)
	else
		session.InitialSpawnHandled = true
	end

	if not player.Parent then
		return
	end

	-- Mastery must hydrate first so MedCapacityBonus and ArmorEfficiencyMult are active for downstream caps
	MasteryService.ApplyProfileData(player, if doc then doc.Mastery else nil)
	MissionService.ApplyProfileData(player, if doc then doc.Missions else nil)
	BountyCrimeService.ApplyProfileData(player, if doc then doc.Crime else nil)
	BackpackService.ApplyProfileData(player, if doc then doc.Backpack else nil)
	if not resume then
		BackpackService.TryShelterEmergencyAmmoTopUp(player)
	end
	MedicalService.ApplyProfileData(player, if doc then doc.Medical else nil)
	ThrowableService.ApplyProfileData(player, if doc then doc.Throwables else nil)
	applyOnboardingData(player, if doc then doc.Onboarding else nil)
	WorkbenchService.SetSuppressorShots(player, if doc then doc.SuppressorShots else 0)

	if resumedChar and resumedChar.Parent and doc and doc.Body then
		LimbHealthService.ApplyCharacterBodyData(resumedChar, doc.Body)
	end

	if doc and doc.WasCombatLogged then
		task.delay(1.2, function()
			if player.Parent then
				toast(
					player,
					"Danger",
					string.format(
						"You left during combat. Your unsecured loot was dropped and you returned to %s.",
						if isSavedOutlaw then "Smuggler Camp" else "Safe Shelter"
					)
				)
			end
		end)
	end
end

local function loadProfileForPlayer(player: Player)
	local userId = player.UserId
	local key = "u_" .. tostring(userId)
	local session: PlayerSession = {
		UserId = userId,
		Key = key,
		Loaded = false,
		Saving = false,
		Exited = false,
		InitialSpawnHandled = false,
		LastSavedClock = os.clock(),
		Settings = createDefaultSettings(),
		LastTransform = nil,
	}
	sessions[player] = session
	player:SetAttribute(ATTR.ProfileLoaded, false)
	player:SetAttribute(ATTR.ResumePos, nil)
	player:SetAttribute(ATTR.ProfileStoreScope, activeScopeLabel)

	local loadedDoc: ProfileDocument? = nil
	local lockAcquired = false

	for attempt = 1, LOAD_LOCK_RETRIES do
		if not player.Parent or session.Exited then
			return
		end
		local blockedByOtherServer = false
		local forceSteal = (attempt == LOAD_LOCK_RETRIES)

		local ok, resultDoc = runStoreUpdate(key, function(oldRaw: any): any
			local nowUnix = os.time()
			if type(oldRaw) == "table" then
				local meta = if type(oldRaw.Meta) == "table" then oldRaw.Meta else {}
				local oldLock = if type(meta.LockJobId) == "string" then meta.LockJobId else ""
				local oldLockAt = if type(meta.LockAt) == "number" then meta.LockAt else 0
				if
					not forceSteal
					and oldLock ~= ""
					and oldLock ~= SERVER_SESSION_ID
					and (nowUnix - oldLockAt) < LOCK_LEASE_SEC
				then
					blockedByOtherServer = true
					return nil
				end
				oldRaw.SchemaVersion = SCHEMA_VERSION
				oldRaw.Meta = {
					LockJobId = SERVER_SESSION_ID,
					LockAt = nowUnix,
					UpdatedAt = if type(meta.UpdatedAt) == "number" then meta.UpdatedAt else nowUnix,
					SaveCount = if type(meta.SaveCount) == "number" then meta.SaveCount else 0,
				}
				return oldRaw
			end

			return {
				SchemaVersion = SCHEMA_VERSION,
				Meta = {
					LockJobId = SERVER_SESSION_ID,
					LockAt = nowUnix,
					UpdatedAt = nowUnix,
					SaveCount = 0,
				},
			}
		end)

		if ok and not blockedByOtherServer then
			lockAcquired = true
			if type(resultDoc) == "table" and (resultDoc.Mastery ~= nil or resultDoc.Backpack ~= nil or resultDoc.Crime ~= nil) then
				loadedDoc = resultDoc :: ProfileDocument
			end
			break
		end

		if attempt < LOAD_LOCK_RETRIES then
			task.wait(LOAD_RETRY_WAIT_SEC)
		end
	end

	if not player.Parent or session.Exited then
		if lockAcquired then
			runStoreUpdate(key, function(oldRaw: any): any
				if type(oldRaw) == "table" and type(oldRaw.Meta) == "table" and oldRaw.Meta.LockJobId == SERVER_SESSION_ID then
					oldRaw.Meta.LockJobId = ""
					oldRaw.Meta.LockAt = 0
					return oldRaw
				end
				return nil
			end)
		end
		return
	end

	if not lockAcquired then
		-- Session stays Loaded = false, so nothing is ever saved; PlayerRemoving cleans it up
		player:Kick("Failed to load player data. Please rejoin.")
		return
	end

	-- Without this an error here would leave ProfileLoaded false and the client waiting forever
	local applied, applyErr = xpcall(applyDocumentToRuntime, debug.traceback, player, session, loadedDoc)
	if not applied then
		warn("[PlayerProfileService] Applying the profile failed: " .. tostring(applyErr))
		player:Kick("Failed to load player data. Please rejoin.")
		return
	end
	if player.Parent and not player.Character then
		player:LoadCharacter()
	end
	session.Loaded = true
	session.LastSavedClock = os.clock()
	if player.Parent then
		-- True strictly when this player has never saved a profile in this map scope before
		player:SetAttribute("SurvivalIsFirstJoin", loadedDoc == nil)
		player:SetAttribute(ATTR.ProfileLoaded, true)
		player:SetAttribute(ATTR.ProfileStoreScope, activeScopeLabel)
	end
end

local function cleanupAllRuntimeServices(player: Player)
	MasteryService.CleanupPlayer(player)
	MissionService.CleanupPlayer(player)
	BackpackService.CleanupPlayer(player)
	BountyCrimeService.CleanupPlayer(player)
	MedicalService.CleanupPlayer(player)
	ThrowableService.CleanupPlayer(player)
	WorkbenchService.CleanupPlayer(player)
	LimbHealthService.CleanupPlayer(player)
	clearResumeSpawnLocation(player)
	settingsRateLimit[player] = nil
end

local function saveAndReleasePlayer(player: Player): boolean
	local session = sessions[player]
	if not session or session.Exited then
		return false
	end
	session.Exited = true
	sessions[player] = nil

	if not session.Loaded then
		cleanupAllRuntimeServices(player)
		return false
	end

	local snapshot = buildLiveSnapshotDocument(player, session, true)
	cleanupAllRuntimeServices(player)
	return writeSnapshotToStore(session, snapshot, true)
end

function PlayerProfileService.GetActiveScopeLabel(): string
	return activeScopeLabel
end

function PlayerProfileService.IsProfileLoaded(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.Loaded
end

function PlayerProfileService.ForceSaveProfile(player: Player): (boolean, string)
	local session = sessions[player]
	if not session or not session.Loaded then
		return false, "Profile is still loading."
	end
	if session.Saving then
		return false, "Save already in progress."
	end
	session.Saving = true
	local snapshot = buildLiveSnapshotDocument(player, session, false)
	local ok = writeSnapshotToStore(session, snapshot, false)
	session.Saving = false
	if ok then
		return true, string.format("Profile saved (%s).", activeScopeLabel)
	end
	return false, "DataStore write failed; check Studio Output."
end

function PlayerProfileService.WipeAndResetProfile(player: Player): (boolean, string)
	local session = sessions[player]
	if not session or not session.Loaded then
		return false, "Profile is still loading."
	end
	if session.Saving then
		return false, "Save currently in progress; retry in a moment."
	end
	session.Saving = true
	session.Settings = createDefaultSettings()
	session.LastTransform = nil
	clearResumeSpawnLocation(player)
	LimbHealthService.ClearPlayerCombatTag(player)

	MasteryService.ApplyProfileData(player, nil)
	MissionService.ApplyProfileData(player, nil)
	BountyCrimeService.ApplyProfileData(player, nil)
	BackpackService.ApplyProfileData(player, nil)
	MedicalService.ApplyProfileData(player, nil)
	ThrowableService.ApplyProfileData(player, nil)
	player:SetAttribute(ONBOARDING_SEEN_ATTR, "")
	WorkbenchService.SetSuppressorShots(player, 0)
	syncSettingsToClient(player, session.Settings)

	local nowUnix = os.time()
	local freshDoc: ProfileDocument = {
		SchemaVersion = SCHEMA_VERSION,
		Meta = {
			LockJobId = SERVER_SESSION_ID,
			LockAt = nowUnix,
			UpdatedAt = nowUnix,
			SaveCount = 1,
		},
		Mastery = MasteryService.ExportProfileData(player),
		Missions = MissionService.ExportProfileData(player),
		Backpack = BackpackService.ExportProfileData(player),
		Crime = BountyCrimeService.ExportProfileData(player),
		Medical = MedicalService.ExportProfileData(player),
		Throwables = ThrowableService.ExportProfileData(player),
		Onboarding = { Seen = {} },
		SuppressorShots = 0,
		Settings = sanitizeSettings(session.Settings),
		WorldResume = nil,
		Body = nil,
		WasCombatLogged = false,
	}
	local ok = writeSnapshotToStore(session, freshDoc, false)
	session.Saving = false

	if player.Parent then
		task.spawn(function()
			if player.Parent then
				player:LoadCharacter()
			end
		end)
	end

	if ok then
		return true, string.format("Profile wiped to starter defaults (%s).", activeScopeLabel)
	end
	return false, "Runtime reset complete, but DataStore write failed."
end

function PlayerProfileService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	Players.CharacterAutoLoads = false
	remotesRef = survivalRemotes
	CloudModelLoader.PreloadKeys({ "SalvageCrate" }, "FrontierFort_AlbedoDecal")
	initDataStore()

	if survivalRemotes.ProfileSettingsSync then
		survivalRemotes.ProfileSettingsSync.OnServerEvent:Connect(function(player: Player, rawPayload: unknown)
			local session = sessions[player]
			if not session or not session.Loaded then
				return
			end
			local now = os.clock()
			if settingsRateLimit[player] and (now - settingsRateLimit[player]) < 0.25 then
				return
			end
			settingsRateLimit[player] = now
			session.Settings = sanitizeSettings(rawPayload)
		end)
	end

	for _, player in Players:GetPlayers() do
		task.spawn(loadProfileForPlayer, player)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(loadProfileForPlayer, player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		saveAndReleasePlayer(player)
	end)

	game:BindToClose(function()
		isServerShuttingDown = true
		local pending = 0
		for player, session in sessions do
			if session.Loaded and not session.Exited then
				pending += 1
				task.spawn(function()
					saveAndReleasePlayer(player)
					pending -= 1
				end)
			end
		end
		local deadline = os.clock() + 24.0
		while pending > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
	end)

	local transformAccum = 0.0
	local autosaveAccum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		transformAccum += dt
		if transformAccum >= TRANSFORM_SAMPLE_STEP_SEC then
			transformAccum = 0.0
			for player, session in sessions do
				if session.Loaded and not session.Exited and player.Character then
					local tf = captureCharacterTransform(player.Character)
					if tf then
						session.LastTransform = tf
					end
				end
			end
		end

		autosaveAccum += dt
		if autosaveAccum >= AUTOSAVE_CHECK_STEP_SEC then
			autosaveAccum = 0.0
			local nowClock = os.clock()
			local dispatched = 0
			for player, session in sessions do
				if
					dispatched < 2
					and session.Loaded
					and not session.Exited
					and not session.Saving
					and (nowClock - session.LastSavedClock) >= AUTOSAVE_INTERVAL_SEC
				then
					dispatched += 1
					session.Saving = true
					local snapshot = buildLiveSnapshotDocument(player, session, false)
					task.spawn(function()
						writeSnapshotToStore(session, snapshot, false)
						session.Saving = false
					end)
				end
			end
		end
	end)
end

return PlayerProfileService
