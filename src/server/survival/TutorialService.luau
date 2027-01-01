--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MissionConfig = require(SurvivalShared:WaitForChild("MissionConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local OnboardingConfig = require(SurvivalShared:WaitForChild("OnboardingConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local TutorialConfig = require(SurvivalShared:WaitForChild("TutorialConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local MedicalService = require(script.Parent:WaitForChild("MedicalService"))
local MissionService = require(script.Parent:WaitForChild("MissionService"))
local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type OnboardingLesson = OnboardingConfig.OnboardingLesson
type OnboardingStep = OnboardingConfig.OnboardingStep
type OnboardingSync = OnboardingConfig.OnboardingSync

type PlayerSession = {
	Active: boolean,
	WelcomePending: boolean,
	JustCompleted: boolean,
	LessonIndex: number,
	StepIndex: number,
	FinishedLessons: { [number]: boolean },
	SeenSet: { [string]: boolean },
	WritingSeenAttr: boolean,
	CreativeMedBypassItem: string?,
	PracticeMonsterSlotId: string?,
	PracticeMonsterModel: Model?,
	PracticeMonsterValue: ObjectValue?,
	CharConns: { RBXScriptConnection },
	LastMedicalSeq: number,
	LastActionAt: number,
}

local ATTR = SurvivalTypes.Attributes
local LESSONS = OnboardingConfig.Lessons
local SEEN_ATTR = TutorialConfig.OnboardingSeenAttribute
local PRACTICE_MONSTER_DIST = 20.0
local PRACTICE_SPECIES = if MonsterConfig.GetSpecies("ScrapStalker") ~= nil then "ScrapStalker" else "StalkerHound"

local TutorialService = {}

local sessions: { [Player]: PlayerSession } = {}
local syncRemote: RemoteEvent? = nil
local actionRemote: RemoteEvent? = nil
local started = false

local function getCurrentLessonAndStep(session: PlayerSession): (OnboardingLesson?, OnboardingStep?)
	local lesson = LESSONS[session.LessonIndex]
	if not lesson then
		return nil, nil
	end
	local step = lesson.Steps[session.StepIndex]
	return lesson, step
end

local function isInSafeShelter(player: Player): boolean
	local char = player.Character
	if not char or not char.Parent then
		return false
	end
	return ZoneService.IsInSafeShelter(char)
end

local function seenSetToList(seenSet: { [string]: boolean }): { string }
	local list: { string } = {}
	for id, flag in seenSet do
		if flag then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

local function readSeenFromAttribute(player: Player, targetSet: { [string]: boolean })
	table.clear(targetSet)
	local raw = player:GetAttribute(SEEN_ATTR)
	if typeof(raw) ~= "string" or raw == "" then
		return
	end
	for id in string.gmatch(raw, "[^,]+") do
		if OnboardingConfig.IsValidSeenId(id) then
			targetSet[id] = true
		end
	end
end

local function writeSeenToAttribute(player: Player, session: PlayerSession)
	session.WritingSeenAttr = true
	player:SetAttribute(SEEN_ATTR, table.concat(seenSetToList(session.SeenSet), ","))
	session.WritingSeenAttr = false
end

local function ensurePracticeMonsterValue(player: Player, session: PlayerSession): ObjectValue
	local existing = session.PracticeMonsterValue
	if existing and existing.Parent == player then
		return existing
	end
	local found = player:FindFirstChild(TutorialConfig.PracticeMonsterValueName)
	if found and found:IsA("ObjectValue") then
		session.PracticeMonsterValue = found
		return found
	end
	local ov = Instance.new("ObjectValue")
	ov.Name = TutorialConfig.PracticeMonsterValueName
	ov.Parent = player
	session.PracticeMonsterValue = ov
	return ov
end

local function removePracticeMonster(player: Player, session: PlayerSession)
	local slotId = session.PracticeMonsterSlotId
	local model = session.PracticeMonsterModel
	session.PracticeMonsterSlotId = nil
	session.PracticeMonsterModel = nil

	if session.PracticeMonsterValue and session.PracticeMonsterValue.Parent then
		session.PracticeMonsterValue.Value = nil
	end

	-- Remove only this player's practice slot so other players' dev/practice monsters stay untouched.
	if slotId and slotId ~= "" then
		local removed = MonsterAiService.DespawnEncounterMonster(slotId)
		if removed then
			return
		end
	end
	if model and model.Parent then
		MonsterComponentService.UnregisterMonster(model)
		model:Destroy()
	end
end

local function isTutorialCompleted(player: Player): boolean
	return player:GetAttribute(MissionConfig.TutorialCompletedAttribute) == true
end

local function finishedLessonsToList(finishedSet: { [number]: boolean }): { number }
	local list: { number } = {}
	for idx, done in finishedSet do
		if done then
			table.insert(list, idx)
		end
	end
	table.sort(list)
	return list
end

local function isPracticeMonsterAlive(model: Model?): boolean
	if not model or not model.Parent then
		return false
	end
	if model:GetAttribute(ATTR.MonsterAlive) == false then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	return hum == nil or hum.Health > 0
end

local function hasPracticeMonsterForCarve(model: Model?): boolean
	if not model or not model.Parent then
		return false
	end
	if isPracticeMonsterAlive(model) then
		return true
	end
	return model:FindFirstChild("MonsterCarvePrompt", true) ~= nil
end

local function sampleGroundY(pos: Vector3, exclude: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(pos.X, pos.Y + 24.0, pos.Z), Vector3.new(0, -64.0, 0), params)
	if hit then
		return hit.Position.Y
	end
	return pos.Y
end

local function ensurePracticeMonsterForPlayer(player: Player, session: PlayerSession)
	local char = player.Character
	if not char or not char.Parent then
		return
	end
	if ZoneService.IsInSafeShelter(char) then
		return
	end
	if isPracticeMonsterAlive(session.PracticeMonsterModel) then
		ensurePracticeMonsterValue(player, session).Value = session.PracticeMonsterModel
		return
	end
	if session.PracticeMonsterSlotId or session.PracticeMonsterModel then
		removePracticeMonster(player, session)
	end

	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return
	end

	local look = hrp.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.05 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	local candidate = hrp.Position + flatLook * PRACTICE_MONSTER_DIST
	if ZoneService.GetZoneAt(candidate).Id == "SafeShelter" then
		-- Try behind the player if facing toward the shelter wall.
		local alt = hrp.Position - flatLook * PRACTICE_MONSTER_DIST
		if ZoneService.GetZoneAt(alt).Id ~= "SafeShelter" then
			candidate = alt
		else
			return
		end
	end

	local groundY = sampleGroundY(candidate, { char })
	local spawnPos = Vector3.new(candidate.X, groundY, candidate.Z)
	local toPlayer = hrp.Position - spawnPos
	local yaw = math.atan2(-toPlayer.X, -toPlayer.Z)

	local model = MonsterAiService.SpawnDevMonster(PRACTICE_SPECIES, spawnPos, yaw, "FreezeStill")
	if not model then
		return
	end

	local rawSlotId = model:GetAttribute(ATTR.MonsterId)
	session.PracticeMonsterModel = model
	session.PracticeMonsterSlotId = if typeof(rawSlotId) == "string" then rawSlotId else nil
	ensurePracticeMonsterValue(player, session).Value = model
end

local function syncPlayer(player: Player)
	local session = sessions[player]
	if not session or not player.Parent then
		return
	end
	local completed = isTutorialCompleted(player)
	player:SetAttribute(TutorialConfig.InTutorialAttribute, session.Active)

	local payload: OnboardingSync = {
		Active = session.Active,
		WelcomePending = session.WelcomePending,
		LessonIndex = session.LessonIndex,
		StepIndex = session.StepIndex,
		Completed = completed,
		Seen = seenSetToList(session.SeenSet),
		FinishedLessons = finishedLessonsToList(session.FinishedLessons),
	}
	local rem = syncRemote
	if rem then
		rem:FireClient(player, payload)
	end
end

local function readLimbHealth(char: Model, limbName: string, defaultMax: number): (number, number)
	local part = char:FindFirstChild(limbName)
	if not part or not part:IsA("BasePart") then
		return defaultMax, defaultMax
	end
	local rawMax = part:GetAttribute("LimbMaxHealth")
	local maxHp = if typeof(rawMax) == "number" and rawMax > 0 then rawMax else defaultMax
	local rawHp = part:GetAttribute("LimbHealth")
	local curHp = if typeof(rawHp) == "number" then rawHp else maxHp
	return curHp, maxHp
end

local function clearTutorialStepFlags(player: Player)
	player:SetAttribute(TutorialConfig.PauseShelterHealAttribute, false)
	player:SetAttribute(TutorialConfig.RestockStepAttribute, false)
end

local function prepareCurrentStep(player: Player, session: PlayerSession)
	session.CreativeMedBypassItem = nil
	if not session.Active then
		clearTutorialStepFlags(player)
		removePracticeMonster(player, session)
		return
	end

	local lesson, step = getCurrentLessonAndStep(session)
	if not lesson or not step then
		clearTutorialStepFlags(player)
		return
	end

	-- Pause passive shelter regen only during the Bandage and Splint steps so wounds stay treatable.
	local isPracticeHealStep = (step.Id == "Bandage" or step.Id == "Splint")
	player:SetAttribute(TutorialConfig.PauseShelterHealAttribute, isPracticeHealStep)
	player:SetAttribute(TutorialConfig.RestockStepAttribute, step.Id == "Restock")

	if lesson.Id ~= "Hunt" and (session.PracticeMonsterModel ~= nil or session.PracticeMonsterSlotId ~= nil) then
		removePracticeMonster(player, session)
	end

	-- Ensure spare pistol ammo exists for the Guns lesson so Reload cannot deadlock.
	if lesson.Id == "Guns" then
		local magSize = WeaponConfig.Presets.BlockPistol.MagSize
		local reserve = BackpackService.GetReserveAmmo(player, "Light")
		if reserve < magSize then
			BackpackService.AddReserveAmmo(player, "Light", magSize - reserve)
		end
	end

	local char = player.Character
	if not char or not char.Parent then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end

	if step.Id == "Bandage" then
		LimbHealthService.StopBleeding(char)
		local counts = MedicalService.GetCounts(player)
		if counts.Bandage < 1 then
			MedicalService.AddItem(player, "Bandage", MedicalConfig.ShelterRestockCaps.Bandage)
		end
		local curHp, maxHp = readLimbHealth(char, "LeftLowerArm", 60)
		if curHp >= maxHp - 1.0 then
			local applied = LimbHealthService.ApplyLimbDamage(char, "LeftLowerArm", 30)
			LimbHealthService.ClearPlayerCombatTag(player)
			if applied then
				char:SetAttribute(LimbConfig.WoundLimbAttribute, "LeftLowerArm")
			else
				session.CreativeMedBypassItem = "Bandage"
			end
		else
			if char:GetAttribute(LimbConfig.WoundLimbAttribute) == "" or char:GetAttribute(LimbConfig.WoundLimbAttribute) == nil then
				char:SetAttribute(LimbConfig.WoundLimbAttribute, "LeftLowerArm")
			end
			LimbHealthService.ClearPlayerCombatTag(player)
		end
	elseif step.Id == "Splint" then
		LimbHealthService.StopBleeding(char)
		local counts = MedicalService.GetCounts(player)
		if counts.Splint < 1 then
			MedicalService.AddItem(player, "Splint", MedicalConfig.ShelterRestockCaps.Splint)
		end
		local curHp, maxHp = readLimbHealth(char, "LeftLowerLeg", 70)
		if curHp > maxHp * LimbConfig.CriticalThresholdRatio then
			-- 220 raw breaks LeftLowerLeg even at max armor mitigation without ever being fatal.
			local applied = LimbHealthService.ApplyLimbDamage(char, "LeftLowerLeg", 220)
			LimbHealthService.ClearPlayerCombatTag(player)
			if not applied then
				session.CreativeMedBypassItem = "Splint"
			end
		else
			LimbHealthService.ClearPlayerCombatTag(player)
		end
	elseif lesson.Id == "Hunt" and step.Id == "Scan" then
		ensurePracticeMonsterForPlayer(player, session)
	elseif lesson.Id == "Hunt" and step.Id == "HitPart" then
		if not isPracticeMonsterAlive(session.PracticeMonsterModel) then
			ensurePracticeMonsterForPlayer(player, session)
		end
	elseif lesson.Id == "Hunt" and step.Id == "Carve" then
		if not hasPracticeMonsterForCarve(session.PracticeMonsterModel) then
			ensurePracticeMonsterForPlayer(player, session)
		end
	end
end

local function advanceStep(player: Player, session: PlayerSession)
	if not session.Active then
		return
	end
	local lesson = LESSONS[session.LessonIndex]
	if not lesson then
		session.Active = false
		clearTutorialStepFlags(player)
		removePracticeMonster(player, session)
		syncPlayer(player)
		return
	end

	session.CreativeMedBypassItem = nil
	clearTutorialStepFlags(player)

	if session.StepIndex < #lesson.Steps then
		session.StepIndex += 1
	else
		session.FinishedLessons[session.LessonIndex] = true
		if lesson.Id == "Hunt" then
			removePracticeMonster(player, session)
		end
		if session.LessonIndex < #LESSONS then
			session.LessonIndex += 1
			session.StepIndex = 1
		else
			session.Active = false
			session.JustCompleted = true
			clearTutorialStepFlags(player)
			removePracticeMonster(player, session)
			MissionService.SetTutorialCompleted(player, true)
			syncPlayer(player)
			return
		end
	end

	prepareCurrentStep(player, session)
	syncPlayer(player)
end

local function triggerServerSignal(player: Player, signalId: string)
	local session = sessions[player]
	if not session or not session.Active then
		return
	end
	local _, step = getCurrentLessonAndStep(session)
	if not step or step.Signal ~= signalId then
		return
	end
	advanceStep(player, session)
end

local function disconnectCharConns(session: PlayerSession)
	for _, conn in session.CharConns do
		conn:Disconnect()
	end
	table.clear(session.CharConns)
end

local function bindCharacter(player: Player, session: PlayerSession, char: Model)
	disconnectCharConns(session)
	clearTutorialStepFlags(player)

	local rawSeq = char:GetAttribute(ATTR.MedicalActionSeq)
	session.LastMedicalSeq = if typeof(rawSeq) == "number" then rawSeq else 0

	table.insert(
		session.CharConns,
		char:GetAttributeChangedSignal(ATTR.MedicalActionSeq):Connect(function()
			local seq = char:GetAttribute(ATTR.MedicalActionSeq)
			if typeof(seq) ~= "number" or seq <= session.LastMedicalSeq then
				return
			end
			session.LastMedicalSeq = seq
			local item = char:GetAttribute(ATTR.MedicalActionItem)
			if item == "Bandage" then
				triggerServerSignal(player, "Use:Bandage")
			elseif item == "Splint" then
				triggerServerSignal(player, "Use:Splint")
			end
		end)
	)

	-- Spawn the Hunt practice monster as soon as the player steps outside the shelter.
	table.insert(
		session.CharConns,
		char:GetAttributeChangedSignal(ATTR.CurrentZone):Connect(function()
			if not session.Active then
				return
			end
			local lesson, step = getCurrentLessonAndStep(session)
			if not lesson or lesson.Id ~= "Hunt" or not step then
				return
			end
			if step.Id == "Scan" then
				ensurePracticeMonsterForPlayer(player, session)
			elseif step.Id == "HitPart" and not isPracticeMonsterAlive(session.PracticeMonsterModel) then
				ensurePracticeMonsterForPlayer(player, session)
			elseif step.Id == "Carve" and not hasPracticeMonsterForCarve(session.PracticeMonsterModel) then
				ensurePracticeMonsterForPlayer(player, session)
			end
		end)
	)

	-- Re-prepare the active step after a respawn once LimbHealthService finishes registering limbs.
	if session.Active then
		task.delay(0.6, function()
			if player.Parent and player.Character == char and sessions[player] == session and session.Active then
				prepareCurrentStep(player, session)
			end
		end)
	end
end

local function getOrCreateSession(player: Player): PlayerSession
	local existing = sessions[player]
	if existing then
		return existing
	end
	local fresh: PlayerSession = {
		Active = false,
		WelcomePending = false,
		JustCompleted = false,
		LessonIndex = 1,
		StepIndex = 1,
		FinishedLessons = {},
		SeenSet = {},
		WritingSeenAttr = false,
		CreativeMedBypassItem = nil,
		PracticeMonsterSlotId = nil,
		PracticeMonsterModel = nil,
		PracticeMonsterValue = nil,
		CharConns = {},
		LastMedicalSeq = 0,
		LastActionAt = 0.0,
	}
	readSeenFromAttribute(player, fresh.SeenSet)
	sessions[player] = fresh
	return fresh
end

local function handleTutorialAction(player: Player, rawAction: unknown, arg1: unknown, arg2: unknown)
	if typeof(rawAction) ~= "string" then
		return
	end
	local session = getOrCreateSession(player)
	local now = os.clock()
	if rawAction ~= "RequestSync" and rawAction ~= "MarkSeen" and rawAction ~= "Signal" and (now - session.LastActionAt) < 0.12 then
		return
	end
	session.LastActionAt = now

	if rawAction == "RequestSync" then
		syncPlayer(player)
		return
	elseif rawAction == "Start" then
		if not (isInSafeShelter(player) or session.WelcomePending or session.JustCompleted) then
			return
		end
		removePracticeMonster(player, session)
		table.clear(session.FinishedLessons)
		session.Active = true
		session.WelcomePending = false
		session.JustCompleted = false
		session.LessonIndex = 1
		session.StepIndex = 1
		prepareCurrentStep(player, session)
		syncPlayer(player)
		return
	elseif rawAction == "StartLesson" then
		if typeof(arg1) ~= "number" or arg1 ~= arg1 then
			return
		end
		local idx = math.floor(arg1)
		if idx < 1 or idx > #LESSONS then
			return
		end
		if not (session.Active or isInSafeShelter(player) or session.WelcomePending) then
			return
		end
		local prevLesson = LESSONS[session.LessonIndex]
		local nextLesson = LESSONS[idx]
		if prevLesson and nextLesson and prevLesson.Id ~= nextLesson.Id then
			removePracticeMonster(player, session)
		end
		session.Active = true
		session.WelcomePending = false
		session.JustCompleted = false
		session.LessonIndex = idx
		session.StepIndex = 1
		prepareCurrentStep(player, session)
		syncPlayer(player)
		return
	elseif rawAction == "DismissWelcome" then
		session.WelcomePending = false
		session.Active = false
		clearTutorialStepFlags(player)
		removePracticeMonster(player, session)
		MissionService.SetTutorialCompleted(player, true)
		syncPlayer(player)
		return
	elseif rawAction == "SkipLesson" then
		if not session.Active then
			return
		end
		clearTutorialStepFlags(player)
		local curLesson = LESSONS[session.LessonIndex]
		if curLesson and curLesson.Id == "Hunt" then
			removePracticeMonster(player, session)
		end
		if session.LessonIndex < #LESSONS then
			session.LessonIndex += 1
			session.StepIndex = 1
			prepareCurrentStep(player, session)
		else
			session.Active = false
			session.JustCompleted = true
			clearTutorialStepFlags(player)
			removePracticeMonster(player, session)
			MissionService.SetTutorialCompleted(player, true)
		end
		syncPlayer(player)
		return
	elseif rawAction == "Exit" then
		session.Active = false
		session.WelcomePending = false
		session.JustCompleted = false
		session.CreativeMedBypassItem = nil
		table.clear(session.FinishedLessons)
		clearTutorialStepFlags(player)
		removePracticeMonster(player, session)
		syncPlayer(player)
		return
	elseif rawAction == "Signal" then
		if not session.Active or typeof(arg1) ~= "string" or typeof(arg2) ~= "string" then
			return
		end
		local _, curStep = getCurrentLessonAndStep(session)
		if not curStep or arg2 ~= curStep.Id or arg1 ~= curStep.Signal then
			return
		end
		local isAllowed = OnboardingConfig.ClientSignals[arg1] == true or string.sub(arg1, 1, 6) == "Guide:"
		if not isAllowed then
			return
		end
		advanceStep(player, session)
		return
	elseif rawAction == "MarkSeen" then
		if typeof(arg1) ~= "string" or not OnboardingConfig.IsValidSeenId(arg1) then
			return
		end
		if not session.SeenSet[arg1] then
			session.SeenSet[arg1] = true
			writeSeenToAttribute(player, session)
			syncPlayer(player)
		end
		return
	end
end

function TutorialService.NotifyGameplayEvent(player: Player, kind: "Combat" | "Monster" | "Craft")
	if kind == "Monster" then
		triggerServerSignal(player, "MonsterHit")
	end
end

function TutorialService.Start()
	if started then
		return
	end
	started = true

	local survivalRemotes = SurvivalRemotes.EnsureServerRemotes()
	local syn, act = TutorialConfig.EnsureRemotes(survivalRemotes.Folder)
	syncRemote = syn
	actionRemote = act

	act.OnServerEvent:Connect(handleTutorialAction)

	survivalRemotes.DuelAction.OnServerEvent:Connect(function(player: Player, rawAction: unknown, arg1: unknown, arg2: unknown)
		if typeof(rawAction) ~= "string" then
			return
		end
		if rawAction == "QuickDodge" or rawAction == "Dodge" then
			triggerServerSignal(player, "Dodge")
		elseif rawAction == "Attack" then
			if arg2 == true then
				triggerServerSignal(player, "HeavyAttack")
			else
				triggerServerSignal(player, "LightAttack")
			end
		elseif rawAction == "Parry" then
			local session = sessions[player]
			if session and session.Active then
				local _, step = getCurrentLessonAndStep(session)
				if step and (step.Signal == "Parry" or step.Signal == "HeavyAttack") then
					advanceStep(player, session)
				end
			end
		elseif rawAction == "LockOn" and typeof(arg1) == "Instance" and arg1:IsA("Model") then
			triggerServerSignal(player, "LockOn")
		elseif rawAction == "Guard" and arg1 == "Left" then
			triggerServerSignal(player, "GuardLeft")
		end
	end)

	survivalRemotes.MeleeSwing.OnServerEvent:Connect(function(
		player: Player,
		_origin: unknown,
		_dir: unknown,
		_combo: unknown,
		attackMode: unknown
	)
		if attackMode == "Quick" or attackMode == nil then
			triggerServerSignal(player, "LightAttack")
		elseif attackMode == "HeavySlam" or attackMode == "HeavyWhirlwind" then
			triggerServerSignal(player, "HeavyAttack")
		end
	end)

	-- Fallback when Creative Mode prevents practice damage on Bandage or Splint steps.
	survivalRemotes.MedicalUse.OnServerEvent:Connect(function(player: Player, rawItemId: unknown)
		if typeof(rawItemId) ~= "string" then
			return
		end
		local session = sessions[player]
		if session and session.Active and session.CreativeMedBypassItem == rawItemId then
			triggerServerSignal(player, "Use:" .. rawItemId)
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		triggerServerSignal(player, "Prompt:" .. prompt.Name)
	end)

	-- Normal monster hits do not award Breaker XP, so watch component damage directly.
	MonsterComponentService.AddDamageListener(function(_model: Model, attacker: Player?)
		if not attacker or not attacker.Parent then
			return
		end
		triggerServerSignal(attacker, "MonsterHit")
	end)

	local function bindPlayer(player: Player)
		local session = getOrCreateSession(player)

		player:GetAttributeChangedSignal(SEEN_ATTR):Connect(function()
			if session.WritingSeenAttr then
				return
			end
			readSeenFromAttribute(player, session.SeenSet)
			syncPlayer(player)
		end)

		player.CharacterAdded:Connect(function(char: Model)
			bindCharacter(player, session, char)
		end)
		if player.Character then
			bindCharacter(player, session, player.Character)
		end

		local profileSynced = false
		local function syncAfterProfileLoaded()
			if profileSynced or not player.Parent then
				return
			end
			if player:GetAttribute(ATTR.ProfileLoaded) ~= true then
				return
			end
			profileSynced = true
			readSeenFromAttribute(player, session.SeenSet)
			local isFirstJoin = player:GetAttribute("SurvivalIsFirstJoin") == true
			local completed = isTutorialCompleted(player)
			if TutorialConfig.AutoShowWelcomeForNewPlayers and isFirstJoin and not completed then
				session.WelcomePending = true
			end
			syncPlayer(player)
		end

		player:GetAttributeChangedSignal(ATTR.ProfileLoaded):Connect(syncAfterProfileLoaded)
		if player:GetAttribute(ATTR.ProfileLoaded) == true then
			syncAfterProfileLoaded()
		else
			task.spawn(function()
				local deadline = os.clock() + 12.0
				while player.Parent and not profileSynced and os.clock() < deadline do
					if player:GetAttribute(ATTR.ProfileLoaded) == true then
						syncAfterProfileLoaded()
						return
					end
					task.wait(0.15)
				end
				if player.Parent and not profileSynced then
					readSeenFromAttribute(player, session.SeenSet)
					syncPlayer(player)
				end
			end)
		end
	end

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		clearTutorialStepFlags(player)
		local session = sessions[player]
		if session then
			disconnectCharConns(session)
			removePracticeMonster(player, session)
			sessions[player] = nil
		end
	end)
end

return TutorialService
