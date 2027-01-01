--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MissionConfig = require(SurvivalShared:WaitForChild("MissionConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type MissionDef = MissionConfig.MissionDef
type MissionStepDef = MissionConfig.MissionStepDef
type MissionSyncSnapshot = MissionConfig.MissionSyncSnapshot

type PlayerMissionState = {
	UnlockedRings: number,
	ActiveMissionId: string,
	StepIndex: number,
	StepProgress: number,
	CompletedMissions: { [string]: boolean },
	TutorialCompleted: boolean,
	EndingCompleted: boolean,
	LastLockedWarnAt: number,
	LastActionCreditAt: number,
}

local ATTR = SurvivalTypes.Attributes
local MissionService = {}

local started = false
local stateByPlayer: { [Player]: PlayerMissionState } = {}
local playerConnsByPlayer: { [Player]: { RBXScriptConnection } } = {}
local charZoneConnByPlayer: { [Player]: RBXScriptConnection } = {}
local syncRemote: RemoteEvent? = nil
local actionRemote: RemoteEvent? = nil
local toastRemote: RemoteEvent? = nil
local xpRewardFn: ((player: Player, xp: number) -> ())? = nil
local materialRewardFn: ((player: Player, materialId: string, count: number) -> ())? = nil
local onChangedCallbacks: { (player: Player) -> () } = {}

local function createDefaultState(): PlayerMissionState
	local first = MissionConfig.Missions[1]
	return {
		UnlockedRings = 0,
		ActiveMissionId = if first then first.Id else "",
		StepIndex = 1,
		StepProgress = 0,
		CompletedMissions = {},
		TutorialCompleted = false,
		EndingCompleted = false,
		LastLockedWarnAt = -10.0,
		LastActionCreditAt = -10.0,
	}
end

local function getState(player: Player): PlayerMissionState
	local st = stateByPlayer[player]
	if not st then
		st = createDefaultState()
		stateByPlayer[player] = st
	end
	return st
end

local function sendToast(player: Player, category: string, message: string)
	if toastRemote and player.Parent then
		toastRemote:FireClient(player, category, message)
	end
end

local function notifyChanged(player: Player)
	for _, fn in onChangedCallbacks do
		task.spawn(fn, player)
	end
end

local function stampAttributes(player: Player, st: PlayerMissionState)
	if not player.Parent then
		return
	end
	player:SetAttribute(MissionConfig.UnlockedRingsAttribute, st.UnlockedRings)
	player:SetAttribute(MissionConfig.TutorialCompletedAttribute, st.TutorialCompleted)
	player:SetAttribute(MissionConfig.EndingCompletedAttribute, st.EndingCompleted)
end

local function getCurrentStep(st: PlayerMissionState): (MissionDef?, MissionStepDef?)
	local mDef = MissionConfig.ById[st.ActiveMissionId]
	if not mDef or #mDef.Steps == 0 then
		return mDef, nil
	end
	local idx = math.clamp(st.StepIndex, 1, #mDef.Steps)
	return mDef, mDef.Steps[idx]
end

local function buildSnapshot(st: PlayerMissionState, justUnlockedRing: number?): MissionSyncSnapshot
	local mDef, stepDef = getCurrentStep(st)
	local completedCopy: { [string]: boolean } = {}
	for id, done in st.CompletedMissions do
		if done then
			completedCopy[id] = true
		end
	end
	local totalSteps = if mDef then #mDef.Steps else 0
	return {
		UnlockedRings = st.UnlockedRings,
		ActiveMissionId = st.ActiveMissionId,
		StepIndex = if mDef then math.clamp(st.StepIndex, 1, math.max(1, totalSteps)) else 0,
		TotalSteps = totalSteps,
		StepProgress = st.StepProgress,
		StepGoal = if stepDef then stepDef.Goal else 0,
		Progress = if mDef then math.max(0, st.StepIndex - 1) else 0,
		GoalCount = totalSteps,
		VisitedTargetRing = st.StepIndex > 1,
		CompletedMissions = completedCopy,
		TutorialCompleted = st.TutorialCompleted,
		EndingCompleted = st.EndingCompleted,
		JustUnlockedRing = justUnlockedRing,
	}
end

local function syncToClient(player: Player, justUnlockedRing: number?)
	if not player.Parent then
		return
	end
	local st = getState(player)
	stampAttributes(player, st)
	if syncRemote then
		syncRemote:FireClient(player, buildSnapshot(st, justUnlockedRing))
	end
end

local function getPlayerDangerRing(player: Player): number
	local char = player.Character
	if char then
		local ringAttr = char:GetAttribute(ATTR.DangerRing)
		if typeof(ringAttr) == "number" then
			return ringAttr
		end
		local zChar = char:GetAttribute(ATTR.CurrentZone)
		if typeof(zChar) == "string" then
			local zDef = (ZoneConfig.Zones :: any)[zChar]
			if zDef and typeof(zDef.DangerRing) == "number" then
				return zDef.DangerRing
			end
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return ZoneService.GetZoneAt(hrp.Position).DangerRing
		end
	end
	local zRaw = player:GetAttribute(ATTR.CurrentZone)
	if typeof(zRaw) == "string" then
		local zDef = (ZoneConfig.Zones :: any)[zRaw]
		return if zDef and typeof(zDef.DangerRing) == "number" then zDef.DangerRing else 0
	end
	return 0
end

local function completeActiveMission(player: Player, st: PlayerMissionState, mDef: MissionDef)
	st.CompletedMissions[mDef.Id] = true
	local unlocked = math.max(st.UnlockedRings, mDef.UnlocksRing)
	local newlyUnlocked: number? = if unlocked > st.UnlockedRings then unlocked else nil
	st.UnlockedRings = unlocked

	local nextDef = MissionConfig.GetNextMission(st.CompletedMissions)
	st.ActiveMissionId = if nextDef then nextDef.Id else ""
	st.StepIndex = 1
	st.StepProgress = 0

	if xpRewardFn and mDef.XpReward > 0 then
		xpRewardFn(player, mDef.XpReward)
	end
	if materialRewardFn and mDef.MaterialRewards then
		for _, item in mDef.MaterialRewards do
			materialRewardFn(player, item.MaterialId, item.Count)
		end
	end

	sendToast(
		player,
		"Mastery",
		string.format("MISSION COMPLETE: %s | %s | Rewards: %s", mDef.Title, mDef.UnlockLabel, mDef.RewardSummary)
	)
	syncToClient(player, newlyUnlocked)
	notifyChanged(player)
end

local function advanceCurrentStep(player: Player, st: PlayerMissionState, mDef: MissionDef, stepDef: MissionStepDef, delta: number)
	st.StepProgress = math.min(stepDef.Goal, st.StepProgress + delta)
	if st.StepProgress >= stepDef.Goal then
		if st.StepIndex < #mDef.Steps then
			st.StepIndex += 1
			st.StepProgress = 0
			local nextStep = mDef.Steps[st.StepIndex]
			sendToast(player, "Info", string.format("Step complete! Next: %s", nextStep.Title))
			syncToClient(player, nil)
			notifyChanged(player)
		else
			completeActiveMission(player, st, mDef)
		end
	else
		sendToast(player, "Info", string.format("%s (%d/%d)", stepDef.Title, st.StepProgress, stepDef.Goal))
		syncToClient(player, nil)
		notifyChanged(player)
	end
end

local function evaluateZoneEntry(player: Player)
	if not player.Parent then
		return
	end
	local st = getState(player)
	local ring = getPlayerDangerRing(player)
	local now = os.clock()

	-- Visual-only map lock: players may still enter uncharted Rings physically, with a clear frontier warning.
	if ring > 0 and ring > st.UnlockedRings and (now - st.LastLockedWarnAt) >= 12.0 then
		st.LastLockedWarnAt = now
		sendToast(
			player,
			"Danger",
			string.format("Warning: you are entering Ring %d. It is not on your map yet. Finish its mission to reveal it.", ring)
		)
	end

	local mDef, stepDef = getCurrentStep(st)
	if mDef and stepDef and stepDef.EventKind == "EnterRing" and ring >= stepDef.MinRing then
		advanceCurrentStep(player, st, mDef, stepDef, 1)
	end
end

-- Central progressive mechanic event router (FocusScan, Combat, Craft, Throwable, Medic, Mastery).
function MissionService.RecordMechanicEvent(
	player: Player,
	eventTag: "FocusScan" | "Combat" | "Craft" | "Throwable" | "Medic" | "Mastery",
	amount: number?
)
	if not player.Parent then
		return
	end
	local st = getState(player)
	local mDef, stepDef = getCurrentStep(st)
	if not mDef or not stepDef then
		return
	end

	local ring = getPlayerDangerRing(player)
	if ring < stepDef.MinRing then
		return
	end

	local kind = stepDef.EventKind
	local matches = (kind == "FocusScan" and eventTag == "FocusScan")
		or (kind == "CombatOrSalvage" and eventTag == "Combat")
		or (kind == "CraftOrCalibrate" and eventTag == "Craft")
		or (kind == "ThrowableOrCombat" and (eventTag == "Throwable" or eventTag == "Combat"))
		or (kind == "MedicOrMastery" and (eventTag == "Medic" or eventTag == "Mastery"))

	if not matches then
		return
	end

	local now = os.clock()
	if (now - st.LastActionCreditAt) < 1.2 then
		return
	end
	st.LastActionCreditAt = now

	advanceCurrentStep(player, st, mDef, stepDef, math.max(1, math.floor(amount or 1)))
end

function MissionService.RecordFieldAction(player: Player, amount: number?)
	MissionService.RecordMechanicEvent(player, "Combat", amount)
end

function MissionService.SetTutorialCompleted(player: Player, completed: boolean)
	local st = getState(player)
	if st.TutorialCompleted == completed then
		return
	end
	st.TutorialCompleted = completed
	syncToClient(player, nil)
	notifyChanged(player)
end

function MissionService.SetEndingCompleted(player: Player, completed: boolean)
	local st = getState(player)
	if st.EndingCompleted == completed then
		return
	end
	st.EndingCompleted = completed
	syncToClient(player, nil)
	notifyChanged(player)
end

function MissionService.GetUnlockedRings(player: Player): number
	return getState(player).UnlockedRings
end

function MissionService.DevSetUnlockedRing(player: Player, targetRing: number)
	if not player.Parent then
		return
	end
	local st = getState(player)
	local clamped = math.clamp(math.floor(targetRing), 0, 3)
	local prev = st.UnlockedRings
	st.UnlockedRings = clamped
	table.clear(st.CompletedMissions)
	for _, mDef in MissionConfig.Missions do
		if mDef.UnlocksRing <= clamped then
			st.CompletedMissions[mDef.Id] = true
		end
	end
	local nextDef = MissionConfig.GetNextMission(st.CompletedMissions)
	st.ActiveMissionId = if nextDef then nextDef.Id else ""
	st.StepIndex = 1
	st.StepProgress = 0

	syncToClient(player, if clamped > prev then clamped else nil)
	notifyChanged(player)
end

function MissionService.SetXpRewarder(fn: (player: Player, xp: number) -> ())
	xpRewardFn = fn
end

function MissionService.SetMaterialRewarder(fn: (player: Player, materialId: string, count: number) -> ())
	materialRewardFn = fn
end

function MissionService.OnProfileChanged(fn: (player: Player) -> ())
	table.insert(onChangedCallbacks, fn)
end

function MissionService.ExportProfileData(player: Player): { [string]: any }
	local st = getState(player)
	local completedCopy: { [string]: boolean } = {}
	for id, done in st.CompletedMissions do
		if done then
			completedCopy[id] = true
		end
	end
	return {
		UnlockedRings = st.UnlockedRings,
		ActiveMissionId = st.ActiveMissionId,
		StepIndex = st.StepIndex,
		StepProgress = st.StepProgress,
		CompletedMissions = completedCopy,
		TutorialCompleted = st.TutorialCompleted,
		EndingCompleted = st.EndingCompleted,
	}
end

function MissionService.ApplyProfileData(player: Player, raw: { [string]: any }?)
	local st = createDefaultState()
	if type(raw) == "table" then
		if type(raw.UnlockedRings) == "number" then
			st.UnlockedRings = math.clamp(math.floor(raw.UnlockedRings), 0, 3)
		end
		if type(raw.CompletedMissions) == "table" then
			for id, done in raw.CompletedMissions do
				if type(id) == "string" and done == true and MissionConfig.ById[id] then
					st.CompletedMissions[id] = true
				end
			end
		end
		for id in st.CompletedMissions do
			local mDef = MissionConfig.ById[id]
			if mDef and mDef.UnlocksRing > st.UnlockedRings then
				st.UnlockedRings = mDef.UnlocksRing
			end
		end
		local nextDef = MissionConfig.GetNextMission(st.CompletedMissions)
		st.ActiveMissionId = if nextDef then nextDef.Id else ""
		if nextDef and type(raw.ActiveMissionId) == "string" and raw.ActiveMissionId == nextDef.Id then
			if type(raw.StepIndex) == "number" then
				st.StepIndex = math.clamp(math.floor(raw.StepIndex), 1, #nextDef.Steps)
			end
			local curStep = nextDef.Steps[st.StepIndex]
			if curStep and type(raw.StepProgress) == "number" then
				st.StepProgress = math.clamp(math.floor(raw.StepProgress), 0, math.max(0, curStep.Goal - 1))
			end
		end
		st.TutorialCompleted = raw.TutorialCompleted == true
		st.EndingCompleted = raw.EndingCompleted == true
	end
	stateByPlayer[player] = st
	syncToClient(player, nil)
end

function MissionService.CleanupPlayer(player: Player)
	local charConn = charZoneConnByPlayer[player]
	if charConn then
		charConn:Disconnect()
		charZoneConnByPlayer[player] = nil
	end
	local conns = playerConnsByPlayer[player]
	if conns then
		for _, c in conns do
			c:Disconnect()
		end
		playerConnsByPlayer[player] = nil
	end
	stateByPlayer[player] = nil
end

local function watchCharacterZone(player: Player, char: Model)
	local old = charZoneConnByPlayer[player]
	if old then
		old:Disconnect()
		charZoneConnByPlayer[player] = nil
	end
	charZoneConnByPlayer[player] = char:GetAttributeChangedSignal(ATTR.CurrentZone):Connect(function()
		evaluateZoneEntry(player)
	end)
	task.defer(function()
		if player.Parent and char.Parent then
			evaluateZoneEntry(player)
		end
	end)
end

local function bindPlayer(player: Player)
	getState(player)
	local oldConns = playerConnsByPlayer[player]
	if oldConns then
		for _, c in oldConns do
			c:Disconnect()
		end
	end
	local conns: { RBXScriptConnection } = {}
	playerConnsByPlayer[player] = conns

	table.insert(conns, player:GetAttributeChangedSignal(ATTR.CurrentZone):Connect(function()
		evaluateZoneEntry(player)
	end))
	table.insert(conns, player.CharacterAdded:Connect(function(char: Model)
		watchCharacterZone(player, char)
	end))
	if player.Character then
		watchCharacterZone(player, player.Character)
	end
	syncToClient(player, nil)
end

function MissionService.Start()
	if started then
		return
	end
	started = true

	local survRemotes = SurvivalRemotes.EnsureServerRemotes()
	toastRemote = survRemotes.SurvivalToast
	local syn, act = MissionConfig.EnsureRemotes(survRemotes.Folder)
	syncRemote = syn
	actionRemote = act

	-- Listen to Focus Scan [C] and Throwable [G] directly on existing authoritative server remotes.
	if survRemotes.MonsterScan then
		survRemotes.MonsterScan.OnServerEvent:Connect(function(player: Player)
			MissionService.RecordMechanicEvent(player, "FocusScan", 1)
		end)
	end
	local throwRem = survRemotes.Folder:FindFirstChild(WorkbenchConfig.Remotes.ThrowableAction)
	if throwRem and throwRem:IsA("RemoteEvent") then
		throwRem.OnServerEvent:Connect(function(player: Player, cmd: unknown)
			if cmd == "Throw" then
				MissionService.RecordMechanicEvent(player, "Throwable", 1)
			end
		end)
	end

	for _, plr in Players:GetPlayers() do
		bindPlayer(plr)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(plr: Player)
		MissionService.CleanupPlayer(plr)
	end)

	act.OnServerEvent:Connect(function(player: Player, cmd: unknown)
		if cmd == "RequestSync" then
			syncToClient(player, nil)
		end
	end)
end

return MissionService
