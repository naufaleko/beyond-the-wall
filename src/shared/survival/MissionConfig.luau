--!strict

export type MaterialRewardItem = {
	MaterialId: string,
	Count: number,
	Label: string,
}

export type MissionStepEventKind = "EnterRing" | "FocusScan" | "CombatOrSalvage" | "CraftOrCalibrate" | "ThrowableOrCombat" | "MedicOrMastery"

export type MissionStepDef = {
	Id: string,
	Title: string,
	Instruction: string,
	TouchInstruction: string?,
	Hint: string,
	EventKind: MissionStepEventKind,
	MinRing: number,
	Goal: number,
	WaypointXZ: Vector2?,
}

export type MissionDef = {
	Id: string,
	Order: number,
	Title: string,
	ObjectiveText: string,
	TargetMinRing: number,
	UnlocksRing: number,
	UnlockLabel: string,
	GoalCount: number,
	XpReward: number,
	WaypointXZ: Vector2,
	Steps: { MissionStepDef },
	MaterialRewards: { MaterialRewardItem },
	RewardSummary: string,
}

export type MissionSyncSnapshot = {
	UnlockedRings: number,
	ActiveMissionId: string,
	StepIndex: number,
	TotalSteps: number,
	StepProgress: number,
	StepGoal: number,
	Progress: number,
	GoalCount: number,
	VisitedTargetRing: boolean,
	CompletedMissions: { [string]: boolean },
	TutorialCompleted: boolean,
	EndingCompleted: boolean,
	JustUnlockedRing: number?,
}

local MissionConfig = {}

MissionConfig.UnlockedRingsAttribute = "SurvivalUnlockedRings"
MissionConfig.TutorialCompletedAttribute = "SurvivalTutorialCompleted"
MissionConfig.EndingCompletedAttribute = "SurvivalEndingCompleted"
MissionConfig.MissionSyncRemoteName = "MissionSync"
MissionConfig.MissionActionRemoteName = "MissionAction"
MissionConfig.BossWaypointXZ = Vector2.new(-220, -2430)

-- Progressive 3-step Ring-unlock missions that teach core gameplay mechanics in order.
MissionConfig.Missions = table.freeze({
	table.freeze({
		Id = "M1_Ring1Recon",
		Order = 1,
		Title = "PERIMETER RECON",
		ObjectiveText = "Scout Ring 1, Focus Scan threats, and score your first frontier kill or salvage.",
		TargetMinRing = 1,
		UnlocksRing = 1,
		UnlockLabel = "RING 1 IS NOW ON YOUR MAP",
		GoalCount = 3,
		XpReward = 120,
		WaypointXZ = Vector2.new(0, 1850),
		Steps = table.freeze({
			table.freeze({
				Id = "M1_S1_EnterRing1",
				Title = "STEP 1/3 - ENTER RING 1",
				Instruction = "Exit Safe Shelter and cross into Ring 1 Perimeter.",
				Hint = "Follow the orange waypoint outside the Safe Shelter wall",
				EventKind = "EnterRing",
				MinRing = 1,
				Goal = 1,
				WaypointXZ = Vector2.new(0, 1850),
			}) :: MissionStepDef,
			table.freeze({
				Id = "M1_S2_FocusScan",
				Title = "STEP 2/3 - FOCUS SCAN",
				Instruction = "Press [C] in the frontier to Focus Scan monster weakpoints and threats.",
				TouchInstruction = "Tap SCAN in the frontier to see monster weakpoints and threats.",
				Hint = "[C] Focus Scan reveals glowing armor weakpoints",
				EventKind = "FocusScan",
				MinRing = 1,
				Goal = 1,
				WaypointXZ = Vector2.new(0, 1850),
			}) :: MissionStepDef,
			table.freeze({
				Id = "M1_S3_FirstBlood",
				Title = "STEP 3/3 - FIRST ENGAGEMENT",
				Instruction = "Defeat a hostile (monster or scavenger), tear a monster part, or collect salvage in Ring 1.",
				Hint = "Aim at glowing weakpoints or salvage field drops",
				EventKind = "CombatOrSalvage",
				MinRing = 1,
				Goal = 1,
				WaypointXZ = Vector2.new(0, 1650),
			}) :: MissionStepDef,
		}),
		MaterialRewards = table.freeze({
			table.freeze({ MaterialId = "TemperedSpring_T1", Count = 2, Label = "2x Tempered Spring" }),
			table.freeze({ MaterialId = "SalvagedPowder_T1", Count = 2, Label = "2x Salvaged Powder" }),
			table.freeze({ MaterialId = "MoldedWeaponBlank_R2", Count = 1, Label = "1x Alloy Weapon Blank" }),
		}),
		RewardSummary = "+1 Alloy Weapon Blank, +2 Spring, +2 Powder",
	}) :: MissionDef,

	table.freeze({
		Id = "M2_Ring2Frontier",
		Order = 2,
		Title = "LAWLESS FRONTIER",
		ObjectiveText = "Craft/calibrate gear at Workbench, enter Ring 2, and use tactical gadgets or hunt monsters.",
		TargetMinRing = 2,
		UnlocksRing = 2,
		UnlockLabel = "RING 2 IS NOW ON YOUR MAP",
		GoalCount = 3,
		XpReward = 220,
		WaypointXZ = Vector2.new(0, -350),
		Steps = table.freeze({
			table.freeze({
				Id = "M2_S1_Workbench",
				Title = "STEP 1/3 - FIELD CRAFTING",
				Instruction = "Use a Workbench [E] in Safe Shelter to smelt, craft, or calibrate a weapon/item.",
				TouchInstruction = "Use a Workbench in Safe Shelter to smelt, craft, or calibrate a weapon or item.",
				Hint = "[E] Workbench in Safe Shelter -> Craft or Smelt any recipe",
				EventKind = "CraftOrCalibrate",
				MinRing = 0,
				Goal = 1,
				WaypointXZ = Vector2.new(0, 2790),
			}) :: MissionStepDef,
			table.freeze({
				Id = "M2_S2_EnterRing2",
				Title = "STEP 2/3 - ENTER RING 2",
				Instruction = "Push north into Ring 2 Villages or the Outlaw Smuggler Camp.",
				Hint = "Follow the orange waypoint across the Ring 2 city border",
				EventKind = "EnterRing",
				MinRing = 2,
				Goal = 1,
				WaypointXZ = Vector2.new(0, -350),
			}) :: MissionStepDef,
			table.freeze({
				Id = "M2_S3_GadgetOrHunt",
				Title = "STEP 3/3 - TACTICAL HUNT",
				Instruction = "Throw a tactical gadget [G] or score 2 combat/part-tear actions in Ring 2.",
				TouchInstruction = "Throw a gadget, or win 2 fights or tear off 2 parts in Ring 2.",
				Hint = "[G] Arm & throw Decoy/Acid/Shock or tear monster parts",
				EventKind = "ThrowableOrCombat",
				MinRing = 2,
				Goal = 2,
				WaypointXZ = Vector2.new(0, -550),
			}) :: MissionStepDef,
		}),
		MaterialRewards = table.freeze({
			table.freeze({ MaterialId = "MoldedWeaponBlank_R2", Count = 2, Label = "2x Alloy Weapon Blank" }),
			table.freeze({ MaterialId = "RefinedBioPolymer_R2", Count = 2, Label = "2x Bio-Polymer Mold" }),
			table.freeze({ MaterialId = "MoltenScrapAlloy_R2", Count = 2, Label = "2x Smelted Alloy" }),
		}),
		RewardSummary = "+2 Weapon Blank, +2 Bio-Polymer, +2 Alloy",
	}) :: MissionDef,

	table.freeze({
		Id = "M3_Ring3GroundZero",
		Order = 3,
		Title = "GROUND ZERO CLEARANCE",
		ObjectiveText = "Upgrade Agent Stats or treat wounds, enter Ring 3 Ground Zero, and survive Apex combat.",
		TargetMinRing = 3,
		UnlocksRing = 3,
		UnlockLabel = "RING 3 IS NOW ON YOUR MAP",
		GoalCount = 3,
		XpReward = 350,
		WaypointXZ = Vector2.new(0, -1750),
		Steps = table.freeze({
			table.freeze({
				Id = "M3_S1_PrepSurvival",
				Title = "STEP 1/3 - COMBAT READINESS",
				Instruction = "Spend a stat or mastery point in the Character Menu [Tab], or use a medical item [H/T/J].",
				TouchInstruction = "Tap BAG and spend a stat or mastery point, or use a medical item.",
				Hint = "[Tab] Stats/Mastery or [H] Bandage / [T] Splint / [J] Medkit",
				EventKind = "MedicOrMastery",
				MinRing = 0,
				Goal = 1,
				WaypointXZ = nil,
			}) :: MissionStepDef,
			table.freeze({
				Id = "M3_S2_EnterRing3",
				Title = "STEP 2/3 - ENTER GROUND ZERO",
				Instruction = "Cross the Ring 3 crimson border into the volcanic Ground Zero sector.",
				Hint = "High threat zone. Follow the waypoint north into Ring 3",
				EventKind = "EnterRing",
				MinRing = 3,
				Goal = 1,
				WaypointXZ = Vector2.new(0, -1750),
			}) :: MissionStepDef,
			table.freeze({
				Id = "M3_S3_ApexHunt",
				Title = "STEP 3/3 - APEX CLEARANCE",
				Instruction = "Score 2 combat/part-tear/harvest actions against threats in Ring 3 Ground Zero.",
				Hint = "Break monster armor or defeat Ring 3 threats",
				EventKind = "CombatOrSalvage",
				MinRing = 3,
				Goal = 2,
				WaypointXZ = Vector2.new(0, -1950),
			}) :: MissionStepDef,
		}),
		MaterialRewards = table.freeze({
			table.freeze({ MaterialId = "VolcanicAlloyIngot_R3", Count = 2, Label = "2x Apex Slag Mold" }),
			table.freeze({ MaterialId = "MoldedWeaponBlank_R2", Count = 2, Label = "2x Alloy Weapon Blank" }),
			table.freeze({ MaterialId = "RefinedBioPolymer_R2", Count = 2, Label = "2x Bio-Polymer Mold" }),
		}),
		RewardSummary = "+2 Apex Slag Mold, +2 Weapon Blank, +2 Bio-Polymer",
	}) :: MissionDef,
})

MissionConfig.ById = {} :: { [string]: MissionDef }
for _, m in MissionConfig.Missions do
	MissionConfig.ById[m.Id] = m
end

function MissionConfig.GetNextMission(completed: { [string]: boolean }): MissionDef?
	for _, m in MissionConfig.Missions do
		if not completed[m.Id] then
			return m
		end
	end
	return nil
end

function MissionConfig.EnsureRemotes(folder: Folder): (RemoteEvent, RemoteEvent)
	local syn = folder:FindFirstChild(MissionConfig.MissionSyncRemoteName)
	local syncRem: RemoteEvent
	if syn and syn:IsA("RemoteEvent") then
		syncRem = syn
	else
		syncRem = Instance.new("RemoteEvent")
		syncRem.Name = MissionConfig.MissionSyncRemoteName
		syncRem.Parent = folder
	end

	local act = folder:FindFirstChild(MissionConfig.MissionActionRemoteName)
	local actRem: RemoteEvent
	if act and act:IsA("RemoteEvent") then
		actRem = act
	else
		actRem = Instance.new("RemoteEvent")
		actRem.Name = MissionConfig.MissionActionRemoteName
		actRem.Parent = folder
	end

	return syncRem, actRem
end

function MissionConfig.WaitForRemotes(folder: Instance, timeoutSec: number?): (RemoteEvent?, RemoteEvent?)
	local t = timeoutSec or 10.0
	local syn = folder:WaitForChild(MissionConfig.MissionSyncRemoteName, t)
	local act = folder:WaitForChild(MissionConfig.MissionActionRemoteName, t)
	if syn and syn:IsA("RemoteEvent") and act and act:IsA("RemoteEvent") then
		return syn, act
	end
	return nil, nil
end

return table.freeze(MissionConfig)
