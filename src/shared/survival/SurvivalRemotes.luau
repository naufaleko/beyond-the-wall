--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SurvivalTypes = require(script.Parent:WaitForChild("SurvivalTypes"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

local SurvivalRemotes = {}

SurvivalRemotes.FolderName = "SurvivalSystemRemotes"
SurvivalRemotes.Names = table.freeze({
	ZoneChanged = "ZoneChanged",
	MasterySync = "MasterySync",
	EquipPerksRequest = "EquipPerksRequest",
	MedicalUse = "MedicalUse",
	ReloadRequest = "ReloadRequest",
	MeleeSwing = "MeleeSwing",
	MeleeVisual = "MeleeVisual",
	DuelAction = "DuelAction",
	DuelEvent = "DuelEvent",
	DownedInteract = "DownedInteract",
	LimbReattach = "LimbReattach",
	WitnessAlert = "WitnessAlert",
	ReportBandit = "ReportBandit",
	BountySync = "BountySync",
	SurvivalToast = "SurvivalToast",
	MonsterScan = "MonsterScan",
	MonsterEvent = "MonsterEvent",
	StatAdjustRequest = "StatAdjustRequest",
	BackpackAction = "BackpackAction",
	BackpackSync = "BackpackSync",
	PartyAction = "PartyAction",
	PartySync = "PartySync",
	TerminalState = "TerminalState",
	DevToolsAction = "DevToolsAction",
	ProfileSettingsSync = "ProfileSettingsSync",
})

local function getOrCreateEvent(folder: Folder, name: string): RemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

function SurvivalRemotes.EnsureServerRemotes(): SurvivalRemoteBundle
	local existingFolder = ReplicatedStorage:FindFirstChild(SurvivalRemotes.FolderName)
	local folder: Folder
	if existingFolder and existingFolder:IsA("Folder") then
		folder = existingFolder
	else
		local newFolder = Instance.new("Folder")
		newFolder.Name = SurvivalRemotes.FolderName
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end

	getOrCreateEvent(folder, SurvivalRemotes.Names.PartyAction)
	getOrCreateEvent(folder, SurvivalRemotes.Names.PartySync)

	return {
		Folder = folder,
		ZoneChanged = getOrCreateEvent(folder, SurvivalRemotes.Names.ZoneChanged),
		MasterySync = getOrCreateEvent(folder, SurvivalRemotes.Names.MasterySync),
		EquipPerksRequest = getOrCreateEvent(folder, SurvivalRemotes.Names.EquipPerksRequest),
		MedicalUse = getOrCreateEvent(folder, SurvivalRemotes.Names.MedicalUse),
		ReloadRequest = getOrCreateEvent(folder, SurvivalRemotes.Names.ReloadRequest),
		MeleeSwing = getOrCreateEvent(folder, SurvivalRemotes.Names.MeleeSwing),
		MeleeVisual = getOrCreateEvent(folder, SurvivalRemotes.Names.MeleeVisual),
		DuelAction = getOrCreateEvent(folder, SurvivalRemotes.Names.DuelAction),
		DuelEvent = getOrCreateEvent(folder, SurvivalRemotes.Names.DuelEvent),
		DownedInteract = getOrCreateEvent(folder, SurvivalRemotes.Names.DownedInteract),
		LimbReattach = getOrCreateEvent(folder, SurvivalRemotes.Names.LimbReattach),
		WitnessAlert = getOrCreateEvent(folder, SurvivalRemotes.Names.WitnessAlert),
		ReportBandit = getOrCreateEvent(folder, SurvivalRemotes.Names.ReportBandit),
		BountySync = getOrCreateEvent(folder, SurvivalRemotes.Names.BountySync),
		SurvivalToast = getOrCreateEvent(folder, SurvivalRemotes.Names.SurvivalToast),
		MonsterScan = getOrCreateEvent(folder, SurvivalRemotes.Names.MonsterScan),
		MonsterEvent = getOrCreateEvent(folder, SurvivalRemotes.Names.MonsterEvent),
		StatAdjustRequest = getOrCreateEvent(folder, SurvivalRemotes.Names.StatAdjustRequest),
		BackpackAction = getOrCreateEvent(folder, SurvivalRemotes.Names.BackpackAction),
		BackpackSync = getOrCreateEvent(folder, SurvivalRemotes.Names.BackpackSync),
		TerminalState = getOrCreateEvent(folder, SurvivalRemotes.Names.TerminalState),
		DevToolsAction = getOrCreateEvent(folder, SurvivalRemotes.Names.DevToolsAction),
		ProfileSettingsSync = getOrCreateEvent(folder, SurvivalRemotes.Names.ProfileSettingsSync),
	}
end

function SurvivalRemotes.WaitForClientRemotes(timeoutSeconds: number?): SurvivalRemoteBundle?
	local timeout = timeoutSeconds or 12.0
	local folderInst = ReplicatedStorage:WaitForChild(SurvivalRemotes.FolderName, timeout)
	if not folderInst or not folderInst:IsA("Folder") then
		return nil
	end

	local names = SurvivalRemotes.Names
	local zoneChanged = folderInst:WaitForChild(names.ZoneChanged, timeout)
	local masterySync = folderInst:WaitForChild(names.MasterySync, timeout)
	local equipPerks = folderInst:WaitForChild(names.EquipPerksRequest, timeout)
	local medicalUse = folderInst:WaitForChild(names.MedicalUse, timeout)
	local reloadReq = folderInst:WaitForChild(names.ReloadRequest, timeout)
	local meleeSwing = folderInst:WaitForChild(names.MeleeSwing, timeout)
	local meleeVisual = folderInst:WaitForChild(names.MeleeVisual, timeout)
	local duelAction = folderInst:WaitForChild(names.DuelAction, timeout)
	local duelEvent = folderInst:WaitForChild(names.DuelEvent, timeout)
	local downedInteract = folderInst:WaitForChild(names.DownedInteract, timeout)
	local limbReattach = folderInst:WaitForChild(names.LimbReattach, timeout)
	local witnessAlert = folderInst:WaitForChild(names.WitnessAlert, timeout)
	local reportBandit = folderInst:WaitForChild(names.ReportBandit, timeout)
	local bountySync = folderInst:WaitForChild(names.BountySync, timeout)
	local survivalToast = folderInst:WaitForChild(names.SurvivalToast, timeout)
	local monsterScan = folderInst:WaitForChild(names.MonsterScan, timeout)
	local monsterEvent = folderInst:WaitForChild(names.MonsterEvent, timeout)
	local statAdjust = folderInst:WaitForChild(names.StatAdjustRequest, timeout)
	local backpackAction = folderInst:WaitForChild(names.BackpackAction, timeout)
	local backpackSync = folderInst:WaitForChild(names.BackpackSync, timeout)
	local terminalState = folderInst:WaitForChild(names.TerminalState, timeout)
	local devToolsAction = folderInst:WaitForChild(names.DevToolsAction, timeout)
	local profileSettingsSync = folderInst:WaitForChild(names.ProfileSettingsSync, timeout)

	if
		not zoneChanged
		or not zoneChanged:IsA("RemoteEvent")
		or not masterySync
		or not masterySync:IsA("RemoteEvent")
		or not equipPerks
		or not equipPerks:IsA("RemoteEvent")
		or not medicalUse
		or not medicalUse:IsA("RemoteEvent")
		or not reloadReq
		or not reloadReq:IsA("RemoteEvent")
		or not meleeSwing
		or not meleeSwing:IsA("RemoteEvent")
		or not meleeVisual
		or not meleeVisual:IsA("RemoteEvent")
		or not duelAction
		or not duelAction:IsA("RemoteEvent")
		or not duelEvent
		or not duelEvent:IsA("RemoteEvent")
		or not downedInteract
		or not downedInteract:IsA("RemoteEvent")
		or not limbReattach
		or not limbReattach:IsA("RemoteEvent")
		or not witnessAlert
		or not witnessAlert:IsA("RemoteEvent")
		or not reportBandit
		or not reportBandit:IsA("RemoteEvent")
		or not bountySync
		or not bountySync:IsA("RemoteEvent")
		or not survivalToast
		or not survivalToast:IsA("RemoteEvent")
		or not monsterScan
		or not monsterScan:IsA("RemoteEvent")
		or not monsterEvent
		or not monsterEvent:IsA("RemoteEvent")
		or not statAdjust
		or not statAdjust:IsA("RemoteEvent")
		or not backpackAction
		or not backpackAction:IsA("RemoteEvent")
		or not backpackSync
		or not backpackSync:IsA("RemoteEvent")
		or not terminalState
		or not terminalState:IsA("RemoteEvent")
		or not devToolsAction
		or not devToolsAction:IsA("RemoteEvent")
		or not profileSettingsSync
		or not profileSettingsSync:IsA("RemoteEvent")
	then
		return nil
	end

	return {
		Folder = folderInst,
		ZoneChanged = zoneChanged,
		MasterySync = masterySync,
		EquipPerksRequest = equipPerks,
		MedicalUse = medicalUse,
		ReloadRequest = reloadReq,
		MeleeSwing = meleeSwing,
		MeleeVisual = meleeVisual,
		DuelAction = duelAction,
		DuelEvent = duelEvent,
		DownedInteract = downedInteract,
		LimbReattach = limbReattach,
		WitnessAlert = witnessAlert,
		ReportBandit = reportBandit,
		BountySync = bountySync,
		SurvivalToast = survivalToast,
		MonsterScan = monsterScan,
		MonsterEvent = monsterEvent,
		StatAdjustRequest = statAdjust,
		BackpackAction = backpackAction,
		BackpackSync = backpackSync,
		TerminalState = terminalState,
		DevToolsAction = devToolsAction,
		ProfileSettingsSync = profileSettingsSync,
	}
end

return table.freeze(SurvivalRemotes)
