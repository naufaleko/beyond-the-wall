--!strict

local TutorialConfig = {}

TutorialConfig.AutoShowWelcomeForNewPlayers = true
TutorialConfig.InTutorialAttribute = "SurvivalInTutorial"
TutorialConfig.PauseShelterHealAttribute = "SurvivalTutorialPauseShelterHeal"
TutorialConfig.RestockStepAttribute = "SurvivalTutorialRestockStep"
TutorialConfig.OnboardingSeenAttribute = "SurvivalOnboardingSeen"
TutorialConfig.PracticeMonsterValueName = "TutorialPracticeMonster"
TutorialConfig.SyncRemoteName = "TutorialSync"
TutorialConfig.ActionRemoteName = "TutorialAction"

function TutorialConfig.EnsureRemotes(folder: Folder): (RemoteEvent, RemoteEvent)
	local syn = folder:FindFirstChild(TutorialConfig.SyncRemoteName)
	local syncRem: RemoteEvent
	if syn and syn:IsA("RemoteEvent") then
		syncRem = syn
	else
		syncRem = Instance.new("RemoteEvent")
		syncRem.Name = TutorialConfig.SyncRemoteName
		syncRem.Parent = folder
	end

	local act = folder:FindFirstChild(TutorialConfig.ActionRemoteName)
	local actRem: RemoteEvent
	if act and act:IsA("RemoteEvent") then
		actRem = act
	else
		actRem = Instance.new("RemoteEvent")
		actRem.Name = TutorialConfig.ActionRemoteName
		actRem.Parent = folder
	end

	return syncRem, actRem
end

function TutorialConfig.WaitForRemotes(folder: Instance, timeoutSec: number?): (RemoteEvent?, RemoteEvent?)
	local t = timeoutSec or 10.0
	local syn = folder:WaitForChild(TutorialConfig.SyncRemoteName, t)
	local act = folder:WaitForChild(TutorialConfig.ActionRemoteName, t)
	if syn and syn:IsA("RemoteEvent") and act and act:IsA("RemoteEvent") then
		return syn, act
	end
	return nil, nil
end

return table.freeze(TutorialConfig)
