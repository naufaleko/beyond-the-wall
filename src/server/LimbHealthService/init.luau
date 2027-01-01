--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local RagdollRigSetup = require(script.Parent:WaitForChild("RagdollRigSetup"))

local SURVIVAL_ATTR = SurvivalTypes.Attributes
local ARM_SWAP_THRESHOLD = MedicalConfig.ArmCombat.SwapThresholdRatio
local ARM_RESTORE_THRESHOLD = MedicalConfig.ArmCombat.RestoreThresholdRatio
local FINISHER_DR_MULT = MedicalConfig.Finisher.DamageReductionMult

type LimbName = LimbTypes.LimbName
type LimbRegion = LimbTypes.LimbRegion
type CharacterLimbState = LimbTypes.CharacterLimbState

export type DeathObserver = (victimChar: Model, lastAttacker: Player?, lastAttackAt: number) -> ()

type AttackerRecord = {
	Player: Player,
	At: number,
}

type TraumaState = {
	Vitality: number,
	VitalityFloor: number,
	BleedRate: number,
	IsBleeding: boolean,
	IsAgonyCurl: boolean,
	IsMortallyDying: boolean,
	IsDead: boolean,
	MortalTimer: number,
	ActiveWoundLimb: LimbName?,
	ActiveWoundOffset: Vector3,
	ActiveWoundNormal: Vector3,
}

type SavedDecalState = {
	Decal: Decal,
	Transparency: number,
}

type SavedAccessoryPart = {
	Part: BasePart,
	Transparency: number,
	CanQuery: boolean,
	CanTouch: boolean,
	WrapLayer: WrapLayer?,
	WrapLayerEnabled: boolean,
	DetachedAccessory: Accessory?,
}

type SavedLimbVisual = {
	Part: BasePart,
	Transparency: number,
	CanQuery: boolean,
	CanTouch: boolean,
	Massless: boolean,
	Decals: { SavedDecalState },
	Accessories: { SavedAccessoryPart },
}

local LimbHealthService = {}

local characterStates: { [Model]: CharacterLimbState } = {}
local traumaStates: { [Model]: TraumaState } = {}
local severedByCharacter: { [Model]: { [string]: SavedLimbVisual } } = {}
local severedDebrisByCharacter: { [Model]: { Model } } = {}
local severedPieceSeq = 0
local stumpsByCharacter: { [Model]: { Instance } } = {}
local woundEffectsByCharacter: { [Model]: { Attachment } } = {}
local cleanupConnections: { [Model]: RBXScriptConnection } = {}
local stateSyncEvent: RemoteEvent? = nil
local bleedLoopStarted = false
local bleedAccumulator = 0.0
local lastAttackers: { [Model]: AttackerRecord } = {}
local deathNotified: { [Model]: boolean } = {}
local deathObservers: { DeathObserver } = {}
local combatTagEndsAtByPlayer: { [Player]: number } = {}

local BLEED_TICK_INTERVAL = 0.20
local AGONY_BLEED_TEMPO = 0.42
local COMBAT_TAG_DURATION_SEC = 15.0

-- Server-derived downed state so clients and survival services share one source instead of re-deriving leg/trauma rules
LimbHealthService.DownedStateAttribute = "SurvivalDownedState"

-- Anatomical downstream chain: each segment detaches itself + any downstream parts (thigh -> full leg, calf -> calf+foot, foot -> foot only)
local SEVER_CHAIN_BY_LIMB: { [string]: { LimbName } } = table.freeze({
	Head = { "Head" },
	LeftUpperArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	LeftLowerArm = { "LeftLowerArm", "LeftHand" },
	LeftHand = { "LeftHand" },
	RightUpperArm = { "RightUpperArm", "RightLowerArm", "RightHand" },
	RightLowerArm = { "RightLowerArm", "RightHand" },
	RightHand = { "RightHand" },
	LeftUpperLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	LeftLowerLeg = { "LeftLowerLeg", "LeftFoot" },
	LeftFoot = { "LeftFoot" },
	RightUpperLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
	RightLowerLeg = { "RightLowerLeg", "RightFoot" },
	RightFoot = { "RightFoot" },
})

local function getOrCreateDebrisFolder(): Folder
	local existing = Workspace:FindFirstChild("SeveredLimbDebris")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "SeveredLimbDebris"
	folder.Parent = Workspace
	return folder
end

local function isR15Character(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end

	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		return true
	end

	-- Support custom R15 Avatar Joint Upgrade rigs even before RigType is explicitly set
	return model:FindFirstChild("UpperTorso") ~= nil and model:FindFirstChild("LowerTorso") ~= nil
end

local function syncPartAttributes(character: Model, limbName: LimbName, health: number, maxHealth: number, jointName: string)
	local part = character:FindFirstChild(limbName)
	if not part or not part:IsA("BasePart") then
		return
	end

	local status = LimbConfig.ComputeStatus(health, maxHealth)
	part:SetAttribute("LimbHealth", health)
	part:SetAttribute("LimbMaxHealth", maxHealth)
	part:SetAttribute("LimbStatus", status)
	part:SetAttribute("LimbJointName", jointName)
end

local function createFreshTrauma(): TraumaState
	return {
		Vitality = LimbConfig.MaxVitality,
		VitalityFloor = LimbConfig.MaxVitality,
		BleedRate = 0.0,
		IsBleeding = false,
		IsAgonyCurl = false,
		IsMortallyDying = false,
		IsDead = false,
		MortalTimer = 0.0,
		ActiveWoundLimb = nil,
		ActiveWoundOffset = Vector3.zero,
		ActiveWoundNormal = Vector3.new(0.0, 0.0, -1.0),
	}
end

-- Mirrors ActiveRagdollController:_requiresCrawl (both legs at 0 HP or any leg segment severed) plus AgonyCurl
local function computeDownedState(character: Model): string
	local trauma = traumaStates[character]
	local state = characterStates[character]
	if not trauma or not state or trauma.IsMortallyDying or trauma.IsDead then
		return "None"
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return "None"
	end
	if trauma.IsAgonyCurl then
		return "AgonyCurl"
	end

	local savedMap = severedByCharacter[character]
	local function legStatus(names: { string }): (boolean, boolean)
		local severed = false
		local broken = false
		for _, name in names do
			if savedMap and savedMap[name] then
				severed = true
			end
			local entry = state[name :: LimbName]
			if entry and entry.Health <= 0 then
				broken = true
			end
		end
		return severed, broken
	end

	local leftSevered, leftBroken = legStatus(LimbConfig.LeftLegNames)
	local rightSevered, rightBroken = legStatus(LimbConfig.RightLegNames)
	if leftSevered or rightSevered or (leftBroken and rightBroken) then
		return "Crawl"
	end
	return "None"
end

local function computeArmWorstRatio(character: Model, names: { string }): (number, boolean)
	local state = characterStates[character]
	local savedMap = severedByCharacter[character]
	local worst = 1.0
	local severed = false
	for _, name in names do
		if savedMap and savedMap[name] then
			severed = true
			worst = 0.0
		elseif state then
			local entry = state[name :: LimbName]
			if entry and entry.MaxHealth > 0 then
				local r = math.clamp(entry.Health / entry.MaxHealth, 0.0, 1.0)
				if r < worst then
					worst = r
				end
			end
		end
	end
	return worst, severed
end

-- Server-authoritative off-hand blade swap (Right <= 15% -> Left) and Guard Broken state (both arms <= 15% / severed)
local function refreshArmCombatState(character: Model)
	if not character.Parent then
		return
	end
	local rightRatio, rightSevered = computeArmWorstRatio(character, LimbConfig.RightArmNames)
	local leftRatio, leftSevered = computeArmWorstRatio(character, LimbConfig.LeftArmNames)
	local rightBroken = rightSevered or rightRatio <= ARM_SWAP_THRESHOLD
	local leftBroken = leftSevered or leftRatio <= ARM_SWAP_THRESHOLD

	local prevHand = character:GetAttribute(SURVIVAL_ATTR.MeleeHand)
	local nextHand = if prevHand == "Left" then "Left" else "Right"
	if rightBroken and not leftBroken then
		nextHand = "Left"
	elseif not rightSevered and rightRatio >= ARM_RESTORE_THRESHOLD then
		nextHand = "Right"
	elseif leftBroken and not rightBroken then
		nextHand = "Right"
	end

	local guardBroken = rightBroken and leftBroken
	if character:GetAttribute(SURVIVAL_ATTR.MeleeHand) ~= nextHand then
		character:SetAttribute(SURVIVAL_ATTR.MeleeHand, nextHand)
	end
	if character:GetAttribute(SURVIVAL_ATTR.GuardBroken) ~= guardBroken then
		character:SetAttribute(SURVIVAL_ATTR.GuardBroken, guardBroken)
	end
	if character:GetAttribute(SURVIVAL_ATTR.LeftArmHealthRatio) ~= leftRatio then
		character:SetAttribute(SURVIVAL_ATTR.LeftArmHealthRatio, leftRatio)
	end
	if character:GetAttribute(SURVIVAL_ATTR.RightArmHealthRatio) ~= rightRatio then
		character:SetAttribute(SURVIVAL_ATTR.RightArmHealthRatio, rightRatio)
	end
end

local function refreshDownedAttribute(character: Model)
	local downed = computeDownedState(character)
	if character:GetAttribute(LimbHealthService.DownedStateAttribute) ~= downed then
		character:SetAttribute(LimbHealthService.DownedStateAttribute, downed)
	end
	refreshArmCombatState(character)
end

local function syncTraumaAttributes(character: Model, trauma: TraumaState)
	local ratio = math.clamp(trauma.Vitality / math.max(LimbConfig.MaxVitality, 1.0), 0.0, 1.0)
	character:SetAttribute(LimbConfig.VitalityRatioAttribute, ratio)
	character:SetAttribute(LimbConfig.IsBleedingAttribute, trauma.IsBleeding)
	character:SetAttribute(LimbConfig.IsAgonyCurlAttribute, trauma.IsAgonyCurl)
	-- Stamp IsDead before IsMortallyDying so listeners reacting to mortal death never observe a 1-frame live-curl spike
	character:SetAttribute(LimbConfig.IsDeadAttribute, trauma.IsDead)
	character:SetAttribute(LimbConfig.IsMortallyDyingAttribute, trauma.IsMortallyDying)
	character:SetAttribute(LimbConfig.WoundLimbAttribute, trauma.ActiveWoundLimb or "")
	character:SetAttribute(LimbConfig.WoundOffsetAttribute, trauma.ActiveWoundOffset)
	character:SetAttribute(LimbConfig.WoundNormalAttribute, trauma.ActiveWoundNormal)
	refreshDownedAttribute(character)
end

-- Whole seconds until a Downed character dies; 0 means Downed but not bleeding, nil means not Downed
local function syncBleedOutTimer(character: Model, trauma: TraumaState)
	local remaining: number? = nil
	if trauma.IsAgonyCurl and not trauma.IsMortallyDying then
		local drain = if trauma.IsBleeding then trauma.BleedRate * AGONY_BLEED_TEMPO else 0.0
		remaining = if drain > 0.0 and trauma.VitalityFloor <= 0.0 then math.max(1, math.ceil(trauma.Vitality / drain)) else 0
	end
	if character:GetAttribute(SURVIVAL_ATTR.BleedOutSec) ~= remaining then
		character:SetAttribute(SURVIVAL_ATTR.BleedOutSec, remaining)
	end
end

local function setDefaultHealthRegenEnabled(character: Model, enabled: boolean)
	-- Pause Roblox's default Health regen script while wounded so Humanoid.Health accurately reflects trauma & bleeding
	local regenScript = character:FindFirstChild("Health")
	if regenScript and regenScript:IsA("BaseScript") then
		regenScript.Enabled = enabled
	end
end

local function syncHumanoidHealthToVitality(character: Model, ratio: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	humanoid.BreakJointsOnDeath = false
	local targetHumHp = math.clamp(humanoid.MaxHealth * ratio, 2.0, humanoid.MaxHealth)
	if math.abs(humanoid.Health - targetHumHp) > 0.25 then
		humanoid.Health = targetHumHp
	end
end

local function syncLowHpLimp(character: Model, ratio: number)
	local currentSide = character:GetAttribute(RagdollConfig.SimulatedLimpAttributeName)
	local lowHp = ratio <= LimbConfig.LowHpStumbleThresholdRatio
		and ratio > LimbConfig.CriticalCurlThresholdRatio

	if lowHp then
		if currentSide ~= "Left" and currentSide ~= "Right" then
			local side = if math.random(2) == 1 then "Left" else "Right"
			RagdollRigSetup.SetCharacterSimulatedLimp(character, side)
		end
		-- Trigger low-HP stumble mode if still upright so wounded NPCs/players visibly stagger
		if character:GetAttribute("ActiveRagdollMode") == "ActiveWalk" then
			RagdollRigSetup.SetCharacterMode(character, "Stumble")
		end
	elseif currentSide == "Left" or currentSide == "Right" then
		RagdollRigSetup.SetCharacterSimulatedLimp(character, "None")
	end
end

local function triggerMortalCollapse(character: Model, trauma: TraumaState, durationOverride: number?)
	if trauma.IsMortallyDying then
		return
	end
	setDefaultHealthRegenEnabled(character, false)
	trauma.Vitality = 0.0
	trauma.IsAgonyCurl = false
	trauma.IsMortallyDying = true
	trauma.MortalTimer = durationOverride or LimbConfig.MortalCollapseDuration

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.BreakJointsOnDeath = false
		humanoid.Health = math.min(humanoid.Health, 1.0)
	end

	syncTraumaAttributes(character, trauma)
	RagdollRigSetup.SetCharacterMode(character, "FullRagdoll")
end

-- Returns: (directAccessoriesToCloneWithLimb, layeredClothingPartsToHideOnly)

local Types = require(script.Types)
type SeveredCloneEntry = Types.SeveredCloneEntry
local serviceState: Types.ServiceState = {
	DownedStateAttribute = LimbHealthService.DownedStateAttribute,
	CharacterStates = characterStates,
	TraumaStates = traumaStates,
	SeveredByCharacter = severedByCharacter,
	SeveredDebrisByCharacter = severedDebrisByCharacter,
	SeveredPieceSeq = 0,
	StumpsByCharacter = stumpsByCharacter,
	WoundEffectsByCharacter = woundEffectsByCharacter,
	LastAttackers = lastAttackers,
	DeathNotified = deathNotified,
	DeathObservers = deathObservers,
	SyncTraumaAttributes = syncTraumaAttributes,
	GetOrCreateDebrisFolder = getOrCreateDebrisFolder,
	KillCharacterNaturally = function(character: Model): boolean
		return LimbHealthService.KillCharacterNaturally(character)
	end,
}
local severVisuals = require(script.SeverVisuals)(serviceState)
local function ensureBleedLoopStarted()
	if bleedLoopStarted then
		return
	end
	bleedLoopStarted = true

	RunService.Heartbeat:Connect(function(dt: number)
		bleedAccumulator += dt
		if bleedAccumulator < BLEED_TICK_INTERVAL then
			return
		end
		local stepDt = bleedAccumulator
		bleedAccumulator = 0.0

		for character, trauma in traumaStates do
			if not character.Parent then
				continue
			end

			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if not humanoid or humanoid.Health <= 0 then
				continue
			end

			if trauma.IsDead then
				continue
			end

			if trauma.IsMortallyDying then
				trauma.MortalTimer -= stepDt
				if trauma.MortalTimer <= 0.0 then
					severVisuals.finalizeCharacterDeath(character)
				end
				continue
			end

			if trauma.IsAgonyCurl then
				-- Whoever downed the victim keeps credit until the death, even past the attribution timeout
				local record = lastAttackers[character]
				if record and (os.clock() - record.At) <= CrimeConfig.AttackerAttributionTimeoutSec then
					record.At = os.clock()
				end
			end
			syncBleedOutTimer(character, trauma)

			if not trauma.IsBleeding or trauma.BleedRate <= 0.0 or LimbHealthService.IsCreative(character) then
				continue
			end

			-- Finisher Adrenaline Surge temporarily suppresses active bleed drain without curing the underlying wound
			local adrenUntil = character:GetAttribute(SURVIVAL_ATTR.AdrenalineSuppressUntil)
			if typeof(adrenUntil) == "number" and Workspace:GetServerTimeNow() < adrenUntil then
				continue
			end

			-- Pause bleedout HP drain completely while being dragged/carried or actively revived
			local beingCarried = character:GetAttribute(SURVIVAL_ATTR.BeingCarriedBy)
			local isDragged = typeof(beingCarried) == "string" and beingCarried ~= ""
			local beingTreated = character:GetAttribute(SURVIVAL_ATTR.BeingTreatedBy)
			local isBeingRevived = typeof(beingTreated) == "string" and beingTreated ~= ""
			if isDragged or isBeingRevived then
				continue
			end
			local bleedTempo = if trauma.IsAgonyCurl then AGONY_BLEED_TEMPO else 1.0
			local drain = trauma.BleedRate * bleedTempo * stepDt
			local floor = math.clamp(trauma.VitalityFloor, 0.0, LimbConfig.MaxVitality)
			trauma.Vitality = math.max(floor, trauma.Vitality - drain)

			local ratio = math.clamp(trauma.Vitality / math.max(LimbConfig.MaxVitality, 1.0), 0.0, 1.0)
			if ratio <= 0.0 then
				triggerMortalCollapse(character, trauma, nil)
				continue
			end

			-- Non-fatal wounds clot automatically once vitality reaches the limb's safety floor
			if floor > 0.0 and trauma.Vitality <= floor + 0.001 then
				trauma.Vitality = floor
				trauma.BleedRate = 0.0
				trauma.IsBleeding = false
				severVisuals.stopWoundEffectRates(character)
				syncHumanoidHealthToVitality(character, ratio)
				syncTraumaAttributes(character, trauma)
				continue
			end

			-- Gently drain wounded limb HP and Humanoid HP (never killing prematurely above 0% vitality)
			local state = characterStates[character]
			local woundLimb = trauma.ActiveWoundLimb
			if state and woundLimb then
				local entry = state[woundLimb]
				local def = LimbConfig.GetDefinition(woundLimb)
				if entry and def and entry.Health > 0 then
					entry.Health = math.max(0.0, entry.Health - drain * 0.45)
					entry.Status = LimbConfig.ComputeStatus(entry.Health, entry.MaxHealth)
					syncPartAttributes(character, woundLimb, entry.Health, entry.MaxHealth, def.JointName)
					if stateSyncEvent then
						stateSyncEvent:FireAllClients(character, state, woundLimb)
					end
				end
			end

			syncHumanoidHealthToVitality(character, ratio)

			syncLowHpLimp(character, ratio)

			-- Enter AgonyCurl at <= 5% vitality, or a low-HP stumble/limp at <= 10% vitality while bleeding out
			if not trauma.IsAgonyCurl and ratio <= LimbConfig.CriticalCurlThresholdRatio then
				trauma.IsAgonyCurl = true
				syncTraumaAttributes(character, trauma)
				RagdollRigSetup.SetCharacterMode(character, "FullRagdoll")
			else
				syncTraumaAttributes(character, trauma)
			end
		end
	end)
end

function LimbHealthService.SetSyncEvent(event: RemoteEvent)
	stateSyncEvent = event
end

function LimbHealthService.RegisterCharacter(character: Model): CharacterLimbState?
	if characterStates[character] then
		return characterStates[character]
	end

	if not isR15Character(character) then
		return nil
	end

	ensureBleedLoopStarted()

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
		humanoid.Died:Connect(function()
			-- Fallback path if character was killed externally (e.g. Esc -> Reset Character)
			severVisuals.finalizeCharacterDeath(character)
			RagdollRigSetup.ApplyDeadCorpseRagdoll(character)
		end)
	end

	local state: CharacterLimbState = {}
	for _, def in LimbConfig.LimbList do
		local entry = {
			Health = def.MaxHealth,
			MaxHealth = def.MaxHealth,
			Status = LimbConfig.ComputeStatus(def.MaxHealth, def.MaxHealth),
		}
		state[def.Name] = entry
		syncPartAttributes(character, def.Name, entry.Health, entry.MaxHealth, def.JointName)
	end

	local trauma = createFreshTrauma()
	characterStates[character] = state
	traumaStates[character] = trauma
	character:SetAttribute("LimbHealthTracked", true)
	syncTraumaAttributes(character, trauma)

	cleanupConnections[character] = character.AncestryChanged:Connect(function(_, newParent: Instance?)
		if newParent == nil then
			local savedMap = severedByCharacter[character]
			if savedMap then
				for _, saved in savedMap do
					for _, accEntry in saved.Accessories do
						if accEntry.DetachedAccessory and accEntry.DetachedAccessory.Parent == nil then
							accEntry.DetachedAccessory:Destroy()
						end
					end
				end
			end
			severVisuals.clearSeveredDebrisForCharacter(character)
			characterStates[character] = nil
			traumaStates[character] = nil
			severedByCharacter[character] = nil
			stumpsByCharacter[character] = nil
			woundEffectsByCharacter[character] = nil
			lastAttackers[character] = nil
			deathNotified[character] = nil
			local conn = cleanupConnections[character]
			if conn then
				conn:Disconnect()
				cleanupConnections[character] = nil
			end
		end
	end)

	if stateSyncEvent then
		stateSyncEvent:FireAllClients(character, state, nil)
	end
	return state
end

function LimbHealthService.GetLimbHealth(character: Model, limbName: LimbName): number
	local state = characterStates[character]
	if not state then
		return 100
	end
	local entry = state[limbName]
	return if entry then entry.Health else 100
end

local function isLimblessFatal(state: CharacterLimbState, savedMap: { [string]: SavedLimbVisual }?): boolean
	if not savedMap then
		return false
	end
	local leftArmGone = savedMap["LeftUpperArm"] ~= nil or savedMap["LeftLowerArm"] ~= nil or savedMap["LeftHand"] ~= nil
	local rightArmGone = savedMap["RightUpperArm"] ~= nil or savedMap["RightLowerArm"] ~= nil or savedMap["RightHand"] ~= nil
	if not (leftArmGone and rightArmGone) then
		return false
	end
	local leftLegGone = savedMap["LeftUpperLeg"] ~= nil or savedMap["LeftLowerLeg"] ~= nil or savedMap["LeftFoot"] ~= nil
	local rightLegGone = savedMap["RightUpperLeg"] ~= nil or savedMap["RightLowerLeg"] ~= nil or savedMap["RightFoot"] ~= nil
	if leftLegGone or rightLegGone then
		return true
	end
	local leftLegBroken = (state["LeftUpperLeg"] and state["LeftUpperLeg"].Health <= 0)
		or (state["LeftLowerLeg"] and state["LeftLowerLeg"].Health <= 0)
		or (state["LeftFoot"] and state["LeftFoot"].Health <= 0)
	local rightLegBroken = (state["RightUpperLeg"] and state["RightUpperLeg"].Health <= 0)
		or (state["RightLowerLeg"] and state["RightLowerLeg"].Health <= 0)
		or (state["RightFoot"] and state["RightFoot"].Health <= 0)
	return leftLegBroken and rightLegBroken
end

local function getCharacterMaxVitality(character: Model): number
	local raw = character:GetAttribute(SURVIVAL_ATTR.MaxVitality)
	if typeof(raw) == "number" and raw == raw and raw >= LimbConfig.MaxVitality then
		return math.clamp(raw, LimbConfig.MaxVitality, 400.0)
	end
	return LimbConfig.MaxVitality
end

local function getRegionalArmorAndStatScale(character: Model, region: LimbRegion): number
	local mitAttrName = if region == "Head"
		then SURVIVAL_ATTR.ArmorMitigationHead
		elseif region == "Torso" then SURVIVAL_ATTR.ArmorMitigationChest
		elseif region == "LeftArm" or region == "RightArm" then SURVIVAL_ATTR.ArmorMitigationArms
		else SURVIVAL_ATTR.ArmorMitigationLegs

	local rawMit = character:GetAttribute(mitAttrName)
	local mitPct = if typeof(rawMit) == "number" and rawMit == rawMit then math.clamp(rawMit, 0.0, 65.0) else 0.0
	local scale = 1.0 - (mitPct * 0.01)

	if region == "LeftLeg" or region == "RightLeg" then
		local fracMult = character:GetAttribute("SurvivalFractureResistMult")
		if typeof(fracMult) == "number" and fracMult == fracMult then
			scale *= math.clamp(fracMult, 0.45, 1.0)
		end
	end

	local lastRec = lastAttackers[character]
	if lastRec and (os.clock() - lastRec.At) <= 2.0 then
		local atkWanted = lastRec.Player:GetAttribute(SURVIVAL_ATTR.WantedLevel)
		if typeof(atkWanted) == "number" and atkWanted > 0 then
			local banditDr = character:GetAttribute("SurvivalBanditDamageReduction")
			if typeof(banditDr) == "number" and banditDr > 0 then
				scale *= math.clamp(1.0 - banditDr, 0.45, 1.0)
			end
		end
	end

	return math.clamp(scale, 0.25, 1.0)
end

function LimbHealthService.IsCreative(character: Model): boolean
	local player = Players:GetPlayerFromCharacter(character)
	return player ~= nil and player:GetAttribute(DevAccessConfig.CreativeModeAttribute) == true
end

function LimbHealthService.ApplyLimbDamage(character: Model, limbName: LimbName, amount: number): boolean
	if LimbHealthService.IsCreative(character) then
		return false
	end
	if character:GetAttribute("InvulnerableNpc") == true or character:GetAttribute("ShelterNpcShopId") ~= nil then
		return false
	end
	local state = characterStates[character] or LimbHealthService.RegisterCharacter(character)
	if not state then
		return false
	end

	local def = LimbConfig.GetDefinition(limbName)
	local entry = state[limbName]
	if not def or not entry then
		return false
	end

	local drMult = if character:GetAttribute(SURVIVAL_ATTR.FinisherActive) == true then FINISHER_DR_MULT else 1.0
	local armorScale = getRegionalArmorAndStatScale(character, def.Region)
	local clampedDamage = math.max(amount, 0) * drMult * armorScale
	if clampedDamage > 0 then
		local victimPlayer = Players:GetPlayerFromCharacter(character)
		if victimPlayer then
			LimbHealthService.MarkPlayerCombatTagged(victimPlayer)
		end
	end
	local newHealth = math.clamp(entry.Health - clampedDamage, 0, entry.MaxHealth)
	entry.Health = newHealth
	entry.Status = LimbConfig.ComputeStatus(newHealth, entry.MaxHealth)

	syncPartAttributes(character, limbName, entry.Health, entry.MaxHealth, def.JointName)
	if stateSyncEvent then
		stateSyncEvent:FireAllClients(character, state, limbName)
	end

	-- Trigger instant death if breaking the last usable leg leaves a character with no arms unable to walk or crawl
	local trauma = traumaStates[character]
	if trauma and not trauma.IsMortallyDying and isLimblessFatal(state, severedByCharacter[character]) then
		trauma.VitalityFloor = 0
		triggerMortalCollapse(character, trauma, 0.35)
	end
	refreshDownedAttribute(character)
	return true
end

function LimbHealthService.ApplyBulletWound(
	character: Model,
	limbName: LimbName,
	localOffset: Vector3,
	localNormal: Vector3,
	vitalityDamageOverride: number?,
	bleedRateOverride: number?,
	ignoreRegionFloor: boolean?
): boolean
	if LimbHealthService.IsCreative(character) then
		return false
	end
	local state = characterStates[character] or LimbHealthService.RegisterCharacter(character)
	if not state then
		return false
	end
	local trauma = traumaStates[character]
	if not trauma or trauma.IsMortallyDying then
		return false
	end

	local def = LimbConfig.GetDefinition(limbName)
	if not def then
		return false
	end

	-- Melee/Duel cleaver slashes bypass non-fatal bullet arm/leg floors (65/45 HP) so side strikes never freeze enemy HP
	local regionFloor = if ignoreRegionFloor then 0 else LimbConfig.VitalityFloorByRegion[def.Region]
	if regionFloor == nil then
		regionFloor = 0
	end
	trauma.VitalityFloor = math.min(trauma.VitalityFloor, regionFloor)

	local drMult = if character:GetAttribute(SURVIVAL_ATTR.FinisherActive) == true then FINISHER_DR_MULT else 1.0
	local armorScale = getRegionalArmorAndStatScale(character, def.Region)
	local maxVitScale = LimbConfig.MaxVitality / getCharacterMaxVitality(character)
	local rawBleedMult = character:GetAttribute("SurvivalBleedResistMult")
	local bleedResistMult = if typeof(rawBleedMult) == "number" and rawBleedMult == rawBleedMult
		then math.clamp(rawBleedMult, 0.40, 1.0)
		else 1.0

	local vitDmg = (if typeof(vitalityDamageOverride) == "number"
		then math.max(0.0, vitalityDamageOverride)
		else (LimbConfig.BulletVitalityDamageByRegion[def.Region] or 12)) * drMult * armorScale * maxVitScale
	local bleedAdd = (if typeof(bleedRateOverride) == "number"
		then math.max(0.0, bleedRateOverride)
		else (LimbConfig.BulletBleedRateByRegion[def.Region] or 2.5)) * drMult * bleedResistMult * maxVitScale

	local floor = math.clamp(trauma.VitalityFloor, 0.0, LimbConfig.MaxVitality)
	local wasAgony = trauma.IsAgonyCurl
	trauma.Vitality = math.max(floor, trauma.Vitality - vitDmg)

	-- VIT 20 Undying: survive lethal blow at 15% Vitality once every 90s
	local nowSec = os.clock()
	if not wasAgony and trauma.Vitality <= 0.0 and character:GetAttribute("BpVitUndying") == true then
		local nextReady = character:GetAttribute("VitUndyingReadyAt")
		if typeof(nextReady) ~= "number" or nowSec >= nextReady then
			character:SetAttribute("VitUndyingReadyAt", nowSec + 90.0)
			trauma.Vitality = LimbConfig.MaxVitality * 0.15
			trauma.BleedRate = 0.0
			trauma.IsBleeding = false
		end
	end

	-- Downed death-gate: non-headshot overkill blows drop standing foes into AgonyCurl (14% HP), and Player victims in PvP/world also get Downed Gate on intact-head shots
	local isPlayerVictim = Players:GetPlayerFromCharacter(character) ~= nil
	local victimPlr = Players:GetPlayerFromCharacter(character)
	if victimPlr then
		LimbHealthService.MarkPlayerCombatTagged(victimPlr)
	end
	local headIntact = not (severedByCharacter[character] and severedByCharacter[character]["Head"])
	if (limbName ~= "Head" or (isPlayerVictim and headIntact)) and not wasAgony and trauma.Vitality <= 0.0 then
		trauma.Vitality = LimbConfig.MaxVitality * 0.14
		trauma.IsAgonyCurl = true
	end
	if floor <= 0.0 or trauma.Vitality > floor + 0.001 then
		-- VIT 10 Last Stand: at critical vitality (<25%), pause arterial bleed buildup for 3s (45s CD)
		local skipBleed = false
		if character:GetAttribute("BpVitLastStand") == true and trauma.Vitality <= LimbConfig.MaxVitality * 0.25 then
			local lsUntil = character:GetAttribute("VitLastStandUntil")
			local lsReady = character:GetAttribute("VitLastStandReadyAt")
			if typeof(lsUntil) == "number" and nowSec < lsUntil then
				skipBleed = true
			elseif typeof(lsReady) ~= "number" or nowSec >= lsReady then
				character:SetAttribute("VitLastStandUntil", nowSec + 3.0)
				character:SetAttribute("VitLastStandReadyAt", nowSec + 45.0)
				trauma.BleedRate = 0.0
				trauma.IsBleeding = false
				skipBleed = true
			end
		end
		if not skipBleed then
			trauma.BleedRate = math.min(LimbConfig.MaxBleedRate, trauma.BleedRate + bleedAdd)
			trauma.IsBleeding = true
		end
	else
		trauma.BleedRate = 0.0
		trauma.IsBleeding = false
	end
	trauma.ActiveWoundLimb = limbName
	trauma.ActiveWoundOffset = localOffset
	trauma.ActiveWoundNormal = if localNormal.Magnitude > 0.05 then localNormal.Unit else Vector3.new(0.0, 0.0, -1.0)
	severVisuals.attachBulletWoundBleed(character, limbName, localOffset, trauma.ActiveWoundNormal, trauma.IsBleeding)

	local ratio = math.clamp(trauma.Vitality / math.max(LimbConfig.MaxVitality, 1.0), 0.0, 1.0)
	setDefaultHealthRegenEnabled(character, false)
	syncHumanoidHealthToVitality(character, ratio)
	syncLowHpLimp(character, ratio)

	if ratio <= 0.0 then
		triggerMortalCollapse(character, trauma, nil)
		return true
	end

	if trauma.IsAgonyCurl or ratio <= LimbConfig.CriticalCurlThresholdRatio then
		trauma.IsAgonyCurl = true
		syncTraumaAttributes(character, trauma)
		RagdollRigSetup.SetCharacterMode(character, "FullRagdoll")
		return true
	end

	syncTraumaAttributes(character, trauma)
	return true
end

-- Detach a peripheral limb (+ downstream chain) into flying physical debris while keeping the AJU rig intact for Reset
function LimbHealthService.SeverLimb(
	character: Model,
	limbName: LimbName,
	bulletDir: Vector3,
	throwSpeed: number?,
	silentRestore: boolean?
): boolean
	-- A silent restore rebuilds wounds from the saved profile, so it still has to run
	if silentRestore ~= true and LimbHealthService.IsCreative(character) then
		return false
	end
	local chain = SEVER_CHAIN_BY_LIMB[limbName]
	if not chain then
		return false
	end

	local state = characterStates[character] or LimbHealthService.RegisterCharacter(character)
	if not state then
		return false
	end

	local savedMap = severedByCharacter[character]
	if not savedMap then
		savedMap = {}
		severedByCharacter[character] = savedMap
	end

	local launchDir = if bulletDir.Magnitude > 1e-4 then bulletDir.Unit else Vector3.new(0.0, 0.4, 1.0)
	local speed = throwSpeed or 28.0
	local severedEntries: { SeveredCloneEntry } = {}
	local rootSeveredPart: BasePart? = nil
	local seenAccessories: { [BasePart]: boolean } = {}

	for _, targetName in chain do
		if savedMap[targetName] then
			continue
		end

		local partInst = character:FindFirstChild(targetName)
		if not partInst or not partInst:IsA("BasePart") then
			continue
		end
		local part = partInst :: BasePart

		local decals: { SavedDecalState } = {}
		for _, child in part:GetChildren() do
			if child:IsA("Decal") then
				table.insert(decals, {
					Decal = child,
					Transparency = child.Transparency,
				})
			end
		end

		-- Collect direct accessories (hats/shoes/pads) and 3D layered clothing overlays once per sever chain
		local rawDirectAccs, rawLayeredAccs = severVisuals.findAccessoriesForSeveredLimb(character, part)
		local directAccParts: { BasePart } = {}
		local savedAccs: { SavedAccessoryPart } = {}
		for _, accPart in rawDirectAccs do
			if not seenAccessories[accPart] then
				seenAccessories[accPart] = true
				table.insert(directAccParts, accPart)
				local wl = accPart:FindFirstChildOfClass("WrapLayer")
				local accParent = if wl and accPart.Parent and accPart.Parent:IsA("Accessory")
					then accPart.Parent :: Accessory
					else nil
				table.insert(savedAccs, {
					Part = accPart,
					Transparency = accPart.Transparency,
					CanQuery = accPart.CanQuery,
					CanTouch = accPart.CanTouch,
					WrapLayer = wl,
					WrapLayerEnabled = if wl then wl.Enabled else false,
					DetachedAccessory = accParent,
				})
			end
		end
		for _, accPart in rawLayeredAccs do
			if not seenAccessories[accPart] then
				seenAccessories[accPart] = true
				local wl = accPart:FindFirstChildOfClass("WrapLayer")
				local accParent = if accPart.Parent and accPart.Parent:IsA("Accessory")
					then accPart.Parent :: Accessory
					else nil
				table.insert(savedAccs, {
					Part = accPart,
					Transparency = accPart.Transparency,
					CanQuery = accPart.CanQuery,
					CanTouch = accPart.CanTouch,
					WrapLayer = wl,
					WrapLayerEnabled = if wl then wl.Enabled else false,
					DetachedAccessory = accParent,
				})
			end
		end

		savedMap[targetName] = {
			Part = part,
			Transparency = part.Transparency,
			CanQuery = part.CanQuery,
			CanTouch = part.CanTouch,
			Massless = part.Massless,
			Decals = decals,
			Accessories = savedAccs,
		}

		if not rootSeveredPart then
			rootSeveredPart = part
		end
		table.insert(severedEntries, {
			SourcePart = part,
			AttachedAccessories = directAccParts,
		})
	end

	if #severedEntries == 0 then
		return false
	end

	-- Spawn cohesive welded flying limb chain BEFORE hiding original parts so clones keep full visibility & colors
	if not silentRestore then
		local victimPlr = Players:GetPlayerFromCharacter(character)
		if victimPlr then
			LimbHealthService.MarkPlayerCombatTagged(victimPlr)
		end
		severVisuals.spawnWeldedSeveredChain(character, severedEntries, launchDir, speed)
	end

	-- Hide and neutralize physics on the ENTIRE severed chain first before firing LimbSevered listeners
	for _, item in severedEntries do
		local part = item.SourcePart
		local saved = savedMap[part.Name]
		part.Transparency = 1.0
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		-- Remove any wound/sever bleed emitters sitting on this now-invisible severed limb (supports progressive severing)
		for _, child in part:GetChildren() do
			if
				child:IsA("Attachment")
				and (
					string.sub(child.Name, 1, 17) == "WoundBloodEffect_"
					or string.sub(child.Name, 1, 18) == "SeverEffectSocket_"
				)
			then
				child:Destroy()
			end
		end
		if saved then
			for _, decalEntry in saved.Decals do
				decalEntry.Decal.Transparency = 1.0
			end
			for _, accEntry in saved.Accessories do
				accEntry.Part.Transparency = 1.0
				accEntry.Part.CanQuery = false
				accEntry.Part.CanTouch = false
				-- Disable WrapLayer and temporarily detach layered accessories so Roblox HSR immediately stops clipping the intact leg/arm
				if accEntry.WrapLayer and accEntry.WrapLayer.Parent then
					pcall(function()
						(accEntry.WrapLayer :: WrapLayer).Enabled = false
					end)
				end
				if accEntry.DetachedAccessory and accEntry.DetachedAccessory.Parent == character then
					accEntry.DetachedAccessory.Parent = nil
				end
			end
		end
	end

	for _, item in severedEntries do
		local part = item.SourcePart
		local targetName = part.Name :: LimbName
		part:SetAttribute("LimbSevered", true)

		local entry = state[targetName]
		local def = LimbConfig.GetDefinition(targetName)
		if entry and def then
			entry.Health = 0
			entry.Status = LimbConfig.ComputeStatus(0, entry.MaxHealth)
			syncPartAttributes(character, targetName, 0, entry.MaxHealth, def.JointName)
		end
	end

	if rootSeveredPart and not silentRestore then
		severVisuals.attachSeverStump(character, rootSeveredPart)
	end

	-- If already dead (post-death dismemberment), permanently destroy the severed parts & detached clothing right away
	local postHum = character:FindFirstChildOfClass("Humanoid")
	if postHum and postHum.Health <= 0 then
		severVisuals.finalizeSeveredCorpse(character)
		return true
	end

	-- Keep melee blade equipped for automatic LeftHand off-hand swap if the left arm is still healthy; unequip guns or if both arms are gone
	if limbName == "RightUpperArm" or limbName == "RightLowerArm" or limbName == "RightHand" then
		local equippedTool = character:FindFirstChildOfClass("Tool")
		local isBlade = equippedTool ~= nil
			and (
				equippedTool:GetAttribute("IsMeleeBlade") == true
				or equippedTool.Name == "ScrapCleaverBlade"
				or equippedTool.Name == "TacticalHatchet"
				or equippedTool.Name == "TacticalCombatKnife"
				or equippedTool.Name == "ScrapGreatHammer"
			)
		local leftRatio, leftSevered = computeArmWorstRatio(character, LimbConfig.LeftArmNames)
		local canSwapLeft = isBlade and not leftSevered and leftRatio > ARM_SWAP_THRESHOLD
		if not canSwapLeft then
			local hum = character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:UnequipTools()
			end
		end
	end

	if stateSyncEvent then
		stateSyncEvent:FireAllClients(character, state, limbName)
	end

	local trauma = traumaStates[character]
	if trauma and not silentRestore then
		-- Instant death on decapitation OR whenever character loses both arms while unable to stand (cannot walk or crawl)
		if limbName == "Head" or isLimblessFatal(state, savedMap) then
			trauma.VitalityFloor = 0
			triggerMortalCollapse(character, trauma, 0.35)
		else
			local def = LimbConfig.GetDefinition(limbName)
			local region = if def then def.Region else "LeftLeg"
			local severFloor = LimbConfig.SeveredVitalityFloorByRegion[region]
			if severFloor == nil then
				severFloor = 0
			end
			local vitNorm = LimbConfig.MaxVitality / math.max(LimbConfig.MaxVitality, getCharacterMaxVitality(character))
			local severLoss = (LimbConfig.SeveredVitalityLossByRegion[region] or 14) * vitNorm
			local severBleed = LimbConfig.SeveredBleedRateByRegion[region] or 1.8
			trauma.VitalityFloor = math.min(trauma.VitalityFloor, severFloor)
			trauma.Vitality = math.max(trauma.VitalityFloor, trauma.Vitality - severLoss)

			local ratio = math.clamp(trauma.Vitality / math.max(LimbConfig.MaxVitality, 1.0), 0.0, 1.0)
			setDefaultHealthRegenEnabled(character, false)
			syncHumanoidHealthToVitality(character, ratio)

			local isLeg = LimbConfig.LegNameSet[limbName] == true
			if ratio <= 0.0 then
				triggerMortalCollapse(character, trauma, 0.35)
			else
				if trauma.VitalityFloor <= 0.0 or trauma.Vitality > trauma.VitalityFloor + 0.001 then
					trauma.BleedRate = math.min(LimbConfig.MaxBleedRate, trauma.BleedRate + severBleed)
					trauma.IsBleeding = true
				end
				if ratio <= LimbConfig.CriticalCurlThresholdRatio then
					trauma.IsAgonyCurl = true
				end
				syncTraumaAttributes(character, trauma)
				if isLeg or trauma.IsAgonyCurl then
					-- Switch Humanoid directly into Physics state + sync FullRagdoll mode so it collapses immediately
					local hum = character:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 then
						hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
						hum:SetStateEnabled(Enum.HumanoidStateType.Running, false)
						hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
						hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
						hum:ChangeState(Enum.HumanoidStateType.Physics)
					end
					RagdollRigSetup.SetCharacterMode(character, "FullRagdoll")
				end
			end
		end
	end

	refreshDownedAttribute(character)
	return true
end

function LimbHealthService.ResetCharacterHealth(character: Model): boolean
	-- Never restore limbs or layered clothing onto a dead corpse
	local humCheck = character:FindFirstChildOfClass("Humanoid")
	local existingTrauma = traumaStates[character]
	if not humCheck or humCheck.Health <= 0 or (existingTrauma and existingTrauma.IsDead) then
		return false
	end

	local state = characterStates[character] or LimbHealthService.RegisterCharacter(character)
	if not state then
		return false
	end

	severVisuals.restoreSeveredLimbs(character)
	severVisuals.clearSeveredDebrisForCharacter(character)
	severVisuals.clearWoundEffects(character)

	for _, def in LimbConfig.LimbList do
		local entry = state[def.Name]
		if entry then
			entry.Health = def.MaxHealth
			entry.MaxHealth = def.MaxHealth
			entry.Status = LimbConfig.ComputeStatus(def.MaxHealth, def.MaxHealth)
			syncPartAttributes(character, def.Name, entry.Health, entry.MaxHealth, def.JointName)
		end
	end

	local freshTrauma = createFreshTrauma()
	traumaStates[character] = freshTrauma
	syncTraumaAttributes(character, freshTrauma)
	setDefaultHealthRegenEnabled(character, true)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = humanoid.MaxHealth
	end

	if stateSyncEvent then
		stateSyncEvent:FireAllClients(character, state, nil)
	end
	return true
end

function LimbHealthService.SyncAllToPlayer(player: Player)
	if not stateSyncEvent then
		return
	end

	for trackedCharacter, state in characterStates do
		if trackedCharacter.Parent then
			stateSyncEvent:FireClient(player, trackedCharacter, state, nil)
		end
	end
end

local function isAliveTracked(character: Model): boolean
	if not characterStates[character] then
		return false
	end
	local trauma = traumaStates[character]
	if trauma and trauma.IsDead then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function LimbHealthService.IsTracked(character: Model): boolean
	return characterStates[character] ~= nil
end

function LimbHealthService.GetVitality(character: Model): number
	local trauma = traumaStates[character]
	return if trauma then trauma.Vitality else 0.0
end

function LimbHealthService.StopBleeding(character: Model): boolean
	local trauma = traumaStates[character]
	if not trauma or trauma.IsMortallyDying or not isAliveTracked(character) then
		return false
	end
	if not trauma.IsBleeding and trauma.BleedRate <= 0.0 then
		return false
	end
	trauma.BleedRate = 0.0
	trauma.IsBleeding = false
	-- Treated wounds stop dictating the floor; using current vitality (not max) avoids a later graze bumping vitality up
	trauma.VitalityFloor = trauma.Vitality
	severVisuals.stopWoundEffectRates(character)
	severVisuals.stopStumpEffectRates(character)
	syncTraumaAttributes(character, trauma)
	return true
end

-- region = nil heals every region; severed segments are skipped because only a full reset re-attaches them
function LimbHealthService.HealLimbRegion(character: Model, region: LimbRegion?, amount: number): boolean
	local state = characterStates[character]
	if not state or amount <= 0.0 or not isAliveTracked(character) then
		return false
	end
	local trauma = traumaStates[character]
	if trauma and trauma.IsMortallyDying then
		return false
	end

	local savedMap = severedByCharacter[character]
	local changed = false
	for _, def in LimbConfig.LimbList do
		if region ~= nil and def.Region ~= region then
			continue
		end
		if savedMap and savedMap[def.Name] then
			continue
		end
		local entry = state[def.Name]
		if entry and entry.Health < entry.MaxHealth then
			entry.Health = math.min(entry.MaxHealth, entry.Health + amount)
			entry.Status = LimbConfig.ComputeStatus(entry.Health, entry.MaxHealth)
			syncPartAttributes(character, def.Name, entry.Health, entry.MaxHealth, def.JointName)
			changed = true
		end
	end

	if changed then
		if stateSyncEvent then
			stateSyncEvent:FireAllClients(character, state, nil)
		end
		refreshDownedAttribute(character)
	end
	return changed
end

-- Heal the single most-damaged intact (non-severed) limb, used by Finisher rewards
function LimbHealthService.HealWorstIntactLimb(character: Model, amount: number): (string?, number)
	local state = characterStates[character]
	if not state or amount <= 0.0 or not isAliveTracked(character) then
		return nil, 0.0
	end
	local trauma = traumaStates[character]
	if trauma and trauma.IsMortallyDying then
		return nil, 0.0
	end

	local savedMap = severedByCharacter[character]
	local worstDef: LimbTypes.LimbDefinition? = nil
	local worstRatio = 1.0
	for _, def in LimbConfig.LimbList do
		if savedMap and savedMap[def.Name] then
			continue
		end
		local entry = state[def.Name]
		if entry and entry.MaxHealth > 0 and entry.Health < entry.MaxHealth then
			local r = entry.Health / entry.MaxHealth
			if r < worstRatio then
				worstRatio = r
				worstDef = def
			end
		end
	end

	if not worstDef then
		return nil, 0.0
	end
	local targetEntry = state[worstDef.Name]
	if not targetEntry then
		return nil, 0.0
	end
	local before = targetEntry.Health
	targetEntry.Health = math.min(targetEntry.MaxHealth, targetEntry.Health + amount)
	local gained = targetEntry.Health - before
	targetEntry.Status = LimbConfig.ComputeStatus(targetEntry.Health, targetEntry.MaxHealth)
	syncPartAttributes(character, worstDef.Name, targetEntry.Health, targetEntry.MaxHealth, worstDef.JointName)

	if stateSyncEvent then
		stateSyncEvent:FireAllClients(character, state, nil)
	end
	refreshDownedAttribute(character)
	return worstDef.DisplayName, gained
end

function LimbHealthService.HealVitality(character: Model, amount: number, clearAgony: boolean?): boolean
	local trauma = traumaStates[character]
	if not trauma or trauma.IsMortallyDying or amount <= 0.0 or not isAliveTracked(character) then
		return false
	end
	-- Shelter regen calls this every second; skip attribute churn once already full
	if trauma.Vitality >= LimbConfig.MaxVitality and not trauma.IsAgonyCurl then
		return false
	end

	local before = trauma.Vitality
	local vitNorm = LimbConfig.MaxVitality / math.max(LimbConfig.MaxVitality, getCharacterMaxVitality(character))
	local scaledHeal = amount * vitNorm
	trauma.Vitality = math.min(LimbConfig.MaxVitality, trauma.Vitality + scaledHeal)
	local ratio = math.clamp(trauma.Vitality / math.max(LimbConfig.MaxVitality, 1.0), 0.0, 1.0)

	local leftAgony = false
	if clearAgony == true and trauma.IsAgonyCurl and ratio > LimbConfig.CriticalCurlThresholdRatio then
		trauma.IsAgonyCurl = false
		leftAgony = true
	end

	syncHumanoidHealthToVitality(character, ratio)
	syncTraumaAttributes(character, trauma)
	syncLowHpLimp(character, ratio)

	if leftAgony then
		-- AgonyCurl pinned the rig in FullRagdoll; return to ActiveWalk with a low-HP limp when appropriate
		RagdollRigSetup.SetCharacterMode(character, "ActiveWalk")
	elseif ratio > LimbConfig.LowHpStumbleThresholdRatio and character:GetAttribute("ActiveRagdollMode") == "Stumble" then
		-- Auto-recover from intentional stumble back to ActiveWalk once healed above the low-HP threshold
		RagdollRigSetup.SetCharacterMode(character, "ActiveWalk")
	end
	return trauma.Vitality > before or leftAgony
end

-- Used by Execute; reuses the same collapse path as headshots so death replication and corpse cleanup stay identical
function LimbHealthService.ForceMortalCollapse(character: Model, durationSec: number?): boolean
	if LimbHealthService.IsCreative(character) then
		return false
	end
	local trauma = traumaStates[character]
	if not trauma or trauma.IsMortallyDying or not isAliveTracked(character) then
		return false
	end
	trauma.VitalityFloor = 0
	triggerMortalCollapse(character, trauma, durationSec)
	return true
end

-- Used by Esc -> Reset Character so dying stays in natural Physics FullRagdoll without snapping limbs straight
function LimbHealthService.KillCharacterNaturally(character: Model): boolean
	if not character.Parent or deathNotified[character] then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	setDefaultHealthRegenEnabled(character, false)
	humanoid.BreakJointsOnDeath = false
	humanoid.Health = math.min(humanoid.Health, 1.0)
	severVisuals.finalizeCharacterDeath(character)
	return true
end

function LimbHealthService.RecordAttacker(character: Model, attacker: Player)
	if attacker.Character == character then
		return
	end
	lastAttackers[character] = {
		Player = attacker,
		At = os.clock(),
	}
	LimbHealthService.MarkPlayerCombatTagged(attacker)
	local victimPlr = Players:GetPlayerFromCharacter(character)
	if victimPlr then
		LimbHealthService.MarkPlayerCombatTagged(victimPlr)
	end
end

function LimbHealthService.MarkPlayerCombatTagged(player: Player, durationOverride: number?)
	if not player.Parent then
		return
	end
	local dur = if type(durationOverride) == "number" and durationOverride > 0
		then durationOverride
		else COMBAT_TAG_DURATION_SEC
	local nextEndsAt = Workspace:GetServerTimeNow() + dur
	local prev = combatTagEndsAtByPlayer[player] or 0.0
	if nextEndsAt > prev then
		combatTagEndsAtByPlayer[player] = nextEndsAt
		player:SetAttribute(SURVIVAL_ATTR.CombatTagEndsAt, nextEndsAt)
	end
end

function LimbHealthService.ClearPlayerCombatTag(player: Player)
	combatTagEndsAtByPlayer[player] = nil
	if player.Parent then
		player:SetAttribute(SURVIVAL_ATTR.CombatTagEndsAt, 0.0)
	end
end

-- Evaluates 15s Combat-Tag, Downed/FullRagdoll state, and active Bleeding for anti-combat-log enforcement
function LimbHealthService.IsPlayerUnsafeToLogout(player: Player): (boolean, string)
	local char = player.Character
	if char then
		local trauma = traumaStates[char]
		local hum = char:FindFirstChildOfClass("Humanoid")
		if
			(hum and hum.Health <= 0)
			or (trauma and (trauma.IsDead or trauma.IsMortallyDying or trauma.IsAgonyCurl))
			or char:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
			or char:GetAttribute("RagdollState") == "FullRagdoll"
		then
			return true, "Downed"
		end
		local isDowned = LimbHealthService.IsDowned(char)
		if isDowned then
			return true, "Downed"
		end
		if (trauma and (trauma.IsBleeding or trauma.BleedRate > 0.001)) or char:GetAttribute(LimbConfig.IsBleedingAttribute) == true then
			return true, "Bleeding"
		end
	end
	local endsAt = combatTagEndsAtByPlayer[player] or 0.0
	if Workspace:GetServerTimeNow() < endsAt then
		return true, "CombatTag"
	end
	return false, "Safe"
end

function LimbHealthService.ExportCharacterBodyData(character: Model): SurvivalTypes.SavedBodyData?
	local state = characterStates[character]
	local trauma = traumaStates[character]
	if not state or not trauma then
		return nil
	end
	local limbMap: { [string]: number } = {}
	for _, def in LimbConfig.LimbList do
		local entry = state[def.Name]
		if entry then
			limbMap[def.Name] = math.floor(entry.Health * 10 + 0.5) / 10
		end
	end
	local severedArms: { string } = {}
	local savedMap = severedByCharacter[character]
	if savedMap then
		local armOrder = {
			"LeftUpperArm",
			"LeftLowerArm",
			"LeftHand",
			"RightUpperArm",
			"RightLowerArm",
			"RightHand",
		}
		for _, armName in armOrder do
			if savedMap[armName] then
				table.insert(severedArms, armName)
			end
		end
	end
	return {
		Vitality = math.floor(trauma.Vitality * 10 + 0.5) / 10,
		VitalityFloor = math.floor(trauma.VitalityFloor * 10 + 0.5) / 10,
		LimbHealth = limbMap,
		SeveredLimbs = severedArms,
	}
end

function LimbHealthService.ApplyCharacterBodyData(character: Model, rawData: unknown): boolean
	if type(rawData) ~= "table" then
		return false
	end
	local state = characterStates[character] or LimbHealthService.RegisterCharacter(character)
	local trauma = traumaStates[character]
	if not state or not trauma or trauma.IsDead or trauma.IsMortallyDying then
		return false
	end
	local data = rawData :: { [string]: any }

	if type(data.LimbHealth) == "table" then
		local rawLimbs = data.LimbHealth :: { [string]: any }
		for _, def in LimbConfig.LimbList do
			local entry = state[def.Name]
			local rawVal = rawLimbs[def.Name]
			if entry and type(rawVal) == "number" and rawVal == rawVal then
				local minHp = if def.Name == "Head" or def.Region == "Torso" then 1.0 else 0.0
				entry.Health = math.clamp(rawVal, minHp, entry.MaxHealth)
				entry.Status = LimbConfig.ComputeStatus(entry.Health, entry.MaxHealth)
				syncPartAttributes(character, def.Name, entry.Health, entry.MaxHealth, def.JointName)
			end
		end
		-- Guarantee at least one standing leg on safe resume so corrupted data never traps a survivor in Crawl
		local leftZero = false
		for _, n in LimbConfig.LeftLegNames do
			local e = state[n :: LimbName]
			if e and e.Health <= 0 then
				leftZero = true
			end
		end
		local rightZero = false
		for _, n in LimbConfig.RightLegNames do
			local e = state[n :: LimbName]
			if e and e.Health <= 0 then
				rightZero = true
			end
		end
		if leftZero and rightZero then
			for _, n in LimbConfig.RightLegNames do
				local e = state[n :: LimbName]
				local d = LimbConfig.GetDefinition(n)
				if e and d and e.Health <= 0 then
					e.Health = 5.0
					e.Status = LimbConfig.ComputeStatus(e.Health, e.MaxHealth)
					syncPartAttributes(character, n :: LimbName, e.Health, e.MaxHealth, d.JointName)
				end
			end
		end
	end

	if type(data.SeveredLimbs) == "table" then
		local allowedArmSet: { [string]: boolean } = {
			LeftUpperArm = true,
			LeftLowerArm = true,
			LeftHand = true,
			RightUpperArm = true,
			RightLowerArm = true,
			RightHand = true,
		}
		for _, rawName in data.SeveredLimbs :: { any } do
			if type(rawName) == "string" and allowedArmSet[rawName] then
				LimbHealthService.SeverLimb(character, rawName :: LimbName, Vector3.new(0, 0, 1), 0, true)
			end
		end
	end

	local minSafeVitality = math.max(LimbConfig.MaxVitality * (LimbConfig.CriticalCurlThresholdRatio + 0.04), 18.0)
	if type(data.Vitality) == "number" and data.Vitality == data.Vitality then
		trauma.Vitality = math.clamp(data.Vitality, minSafeVitality, LimbConfig.MaxVitality)
	end
	if type(data.VitalityFloor) == "number" and data.VitalityFloor == data.VitalityFloor then
		trauma.VitalityFloor = math.clamp(data.VitalityFloor, 0.0, LimbConfig.MaxVitality)
	else
		trauma.VitalityFloor = trauma.Vitality
	end
	trauma.IsBleeding = false
	trauma.BleedRate = 0.0
	trauma.IsAgonyCurl = false

	local ratio = math.clamp(trauma.Vitality / math.max(LimbConfig.MaxVitality, 1.0), 0.0, 1.0)
	setDefaultHealthRegenEnabled(character, ratio >= 0.995)
	syncHumanoidHealthToVitality(character, ratio)
	syncTraumaAttributes(character, trauma)
	if stateSyncEvent then
		stateSyncEvent:FireAllClients(character, state, nil)
	end
	return true
end

function LimbHealthService.CleanupPlayer(player: Player)
	combatTagEndsAtByPlayer[player] = nil
end

-- Returns (attacker, os.clock() timestamp); callers decide how old an attribution may be
function LimbHealthService.GetLastAttacker(character: Model): (Player?, number)
	local record = lastAttackers[character]
	if not record then
		return nil, 0.0
	end
	return record.Player, record.At
end

-- Returns (isDowned, "None" | "Crawl" | "AgonyCurl")
function LimbHealthService.IsDowned(character: Model): (boolean, string)
	local downed = computeDownedState(character)
	return downed ~= "None", downed
end

-- Find living unheld severed debris pieces belonging to ownerChar within maxRadiusStuds XZ (used by Hybrid Auto-Stitch)
function LimbHealthService.FindNearbySeveredPieces(ownerChar: Model, maxRadiusStuds: number?): { Model }
	local results: { Model } = {}
	local folder = Workspace:FindFirstChild("SeveredLimbDebris")
	if not folder then
		return results
	end
	local ownerTorso = ownerChar:FindFirstChild("UpperTorso") or ownerChar:FindFirstChild("HumanoidRootPart")
	if not ownerTorso or not ownerTorso:IsA("BasePart") then
		return results
	end
	local nowServer = Workspace:GetServerTimeNow()
	local radius = maxRadiusStuds or MedicalConfig.LimbReattach.AutoStitchRadiusStuds

	for _, child in folder:GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		local ownerRef = child:FindFirstChild("SeveredOwnerModel")
		if not ownerRef or not ownerRef:IsA("ObjectValue") or ownerRef.Value ~= ownerChar then
			continue
		end
		local heldBy = child:GetAttribute(SURVIVAL_ATTR.SeveredPieceHeldBy)
		if typeof(heldBy) == "string" and heldBy ~= "" then
			continue
		end
		local exp = child:GetAttribute(SURVIVAL_ATTR.SeveredPieceExpiresAt)
		if typeof(exp) == "number" and exp <= nowServer then
			continue
		end
		local primary = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
		if not primary then
			continue
		end
		local dx = primary.Position.X - ownerTorso.Position.X
		local dz = primary.Position.Z - ownerTorso.Position.Z
		local horiz = math.sqrt(dx * dx + dz * dz)
		local vert = math.abs(primary.Position.Y - ownerTorso.Position.Y)
		if horiz <= radius and vert <= 7.0 then
			table.insert(results, child)
		end
	end
	return results
end

-- Reattach all severed segments of one peripheral region (LeftLeg/RightLeg/LeftArm/RightArm) at partial healthRatio (default 35%)
function LimbHealthService.ReattachSeveredRegion(
	character: Model,
	region: LimbRegion,
	healthRatio: number?
): (boolean, { string })
	local restoredNames: { string } = {}
	if region == "Head" or region == "Torso" then
		return false, restoredNames
	end
	local state = characterStates[character]
	local savedMap = severedByCharacter[character]
	if not state or not savedMap or not isAliveTracked(character) then
		return false, restoredNames
	end
	local trauma = traumaStates[character]
	if trauma and trauma.IsMortallyDying then
		return false, restoredNames
	end

	local ratio = math.clamp(healthRatio or MedicalConfig.LimbReattach.ReattachHealthRatio, 0.1, 1.0)
	local restoredSet: { [string]: boolean } = {}

	for limbName, saved in savedMap do
		local def = LimbConfig.GetDefinition(limbName)
		if not def or def.Region ~= region then
			continue
		end
		local part = saved.Part
		if part.Parent then
			part.Transparency = saved.Transparency
			part.CanQuery = saved.CanQuery
			part.CanTouch = saved.CanTouch
			part.Massless = saved.Massless
			part:SetAttribute("LimbSevered", false)
			for _, decalEntry in saved.Decals do
				if decalEntry.Decal.Parent then
					decalEntry.Decal.Transparency = decalEntry.Transparency
				end
			end
			for _, accEntry in saved.Accessories do
				if accEntry.DetachedAccessory and character.Parent then
					accEntry.DetachedAccessory.Parent = character
				end
				if accEntry.WrapLayer and accEntry.WrapLayer.Parent then
					pcall(function()
						(accEntry.WrapLayer :: WrapLayer).Enabled = accEntry.WrapLayerEnabled
					end)
				end
				if accEntry.Part.Parent then
					accEntry.Part.Transparency = accEntry.Transparency
					accEntry.Part.CanQuery = accEntry.CanQuery
					accEntry.Part.CanTouch = accEntry.CanTouch
				end
			end
		end
		savedMap[limbName] = nil
		restoredSet[limbName] = true
		table.insert(restoredNames, limbName)

		local entry = state[limbName :: LimbName]
		if entry then
			entry.Health = math.max(1.0, math.floor(entry.MaxHealth * ratio + 0.5))
			entry.Status = LimbConfig.ComputeStatus(entry.Health, entry.MaxHealth)
			syncPartAttributes(character, limbName :: LimbName, entry.Health, entry.MaxHealth, def.JointName)
		end
	end

	if #restoredNames == 0 then
		return false, restoredNames
	end

	if next(savedMap) == nil then
		severedByCharacter[character] = nil
	end

	-- Remove only the sever bleed stump attachment(s) belonging to the restored region
	local stumpList = stumpsByCharacter[character]
	if stumpList then
		local remainingStumps: { Instance } = {}
		for _, stump in stumpList do
			local matched = false
			for limbName in restoredSet do
				if stump.Name == ("SeverEffectSocket_" .. limbName) then
					matched = true
					break
				end
			end
			if matched then
				if stump.Parent then
					stump:Destroy()
				end
			elseif stump.Parent then
				table.insert(remainingStumps, stump)
			end
		end
		stumpsByCharacter[character] = if #remainingStumps > 0 then remainingStumps else nil
	end

	-- Calm arterial bleeding when reattaching the last severed limb
	if trauma and not LimbHealthService.HasSeveredLimb(character, nil) then
		if trauma.IsBleeding and trauma.ActiveWoundLimb ~= nil and restoredSet[trauma.ActiveWoundLimb] then
			trauma.BleedRate = 0.0
			trauma.IsBleeding = false
			trauma.VitalityFloor = trauma.Vitality
			severVisuals.stopWoundEffectRates(character)
			syncTraumaAttributes(character, trauma)
		end
	end

	if stateSyncEvent then
		stateSyncEvent:FireAllClients(character, state, nil)
	end
	refreshDownedAttribute(character)
	return true, restoredNames
end

function LimbHealthService.HasSeveredLimb(character: Model, region: LimbRegion?): boolean
	local savedMap = severedByCharacter[character]
	if not savedMap then
		return false
	end
	for limbName in savedMap do
		if region == nil then
			return true
		end
		local def = LimbConfig.GetDefinition(limbName)
		if def and def.Region == region then
			return true
		end
	end
	return false
end

-- Idempotent so SurvivalBootstrap and a service's own Start() can both register without double-firing
function LimbHealthService.RegisterDeathObserver(callback: DeathObserver)
	if table.find(deathObservers, callback) then
		return
	end
	table.insert(deathObservers, callback)
end

return LimbHealthService
