--!strict

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MonsterRigBuilder = require(script.Parent:WaitForChild("MonsterRigBuilder"))
local PartyService = require(script.Parent:WaitForChild("PartyService"))

type BuiltMonsterRig = MonsterRigBuilder.BuiltMonsterRig
type MonsterComponentDef = MonsterConfig.MonsterComponentDef
type MonsterSpeciesDef = MonsterConfig.MonsterSpeciesDef
type MonsterHitOutcome = SurvivalTypes.MonsterHitOutcome
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type MonsterComponentServiceState = {
	RemotesRef: SurvivalRemoteBundle?,
	DropsFolder: Folder?,
	LootGrantCallback: ((player: Player, materialId: string, count: number) -> ())?,
}

export type MonsterDamageResult = {
	Outcome: MonsterHitOutcome,
	DamageDealt: number,
	ComponentId: string?,
	ComponentBroken: boolean,
	Killed: boolean,
}

export type MonsterComponentState = {
	Def: MonsterComponentDef,
	Part: BasePart?,
	Weld: WeldConstraint?,
	Hp: number,
	Broken: boolean,
}

export type MonsterRuntime = {
	Model: Model,
	Rig: BuiltMonsterRig,
	Species: MonsterSpeciesDef,
	SpawnId: string,
	Health: number,
	MaxHealth: number,
	Alive: boolean,
	Components: { [string]: MonsterComponentState },
	ArmorIntact: number,
	ArmorTotal: number,
	CoreExposed: boolean,
	SacDestroyed: boolean,
	TendonsIntact: number,
	TendonsTotal: number,
	Crippled: boolean,
	StaggeredUntil: number,
	CollapseUntil: number,
	LastCoreStaggerAt: number,
	CarvesRemaining: number,
	LastAttacker: Player?,
	ScannedBy: { [Player]: number },
	OnDied: ((model: Model, killer: Player?) -> ())?,
	OnDamaged: ((model: Model, attacker: Player?) -> ())?,
}

local MonsterComponentService = {}

local ATTR = SurvivalTypes.Attributes
local LOOT_SCAN_BASE_XP = 12
local LOOT_SCAN_COMBO_BONUS_XP = 6
local LOOT_RESCAN_COOLDOWN_SEC = 75.0

local monsters: { [Model]: MonsterRuntime } = {}
local lastScanXpAt: { [Player]: number } = {}
local scannedLootCooldowns: { [Player]: { [Instance]: number } } = {}
local serviceState: MonsterComponentServiceState = {
	RemotesRef = nil,
	DropsFolder = nil,
	LootGrantCallback = nil,
}
local started = false

local function getPlayerLootScanMap(player: Player): { [Instance]: number }
	local existing = scannedLootCooldowns[player]
	if existing then
		return existing
	end
	local created: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	scannedLootCooldowns[player] = created
	return created
end

function MonsterComponentService.SetLootGrantCallback(cb: (player: Player, materialId: string, count: number) -> ())
	serviceState.LootGrantCallback = cb
end

local function getDropsFolder(): Folder
	local existing = serviceState.DropsFolder
	if existing and existing.Parent == Workspace then
		return existing
	end
	local found = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
	if found and found:IsA("Folder") then
		serviceState.DropsFolder = found
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = MonsterConfig.DropFolderName
	folder.Parent = Workspace
	serviceState.DropsFolder = folder
	return folder
end

local function toast(player: Player?, category: string, message: string)
	local bundle = serviceState.RemotesRef
	if bundle and player and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function fireMonsterEvent(kind: SurvivalTypes.MonsterEventKind, ...: any)
	local bundle = serviceState.RemotesRef
	if bundle then
		bundle.MonsterEvent:FireAllClients(kind, ...)
	end
end

local function normalizeArmorPierce(rawPierce: number): number
	if rawPierce <= 0.0 then
		return 0.0
	end
	-- WeaponConfig stores ArmorPierce on 0..100 scale (e.g. 10, 15); also supports direct 0..1 ratios
	if rawPierce > 1.0 then
		return math.clamp(rawPierce / 100.0, 0.0, 1.0)
	end
	return math.clamp(rawPierce, 0.0, 1.0)
end

local function recomputeSummary(state: MonsterRuntime)
	local armorIntact = 0
	local armorTotal = 0
	local tendonsIntact = 0
	local tendonsTotal = 0
	local sacDestroyed = true

	for _, comp in state.Components do
		if comp.Def.Kind == "ArmorPlate" then
			armorTotal += 1
			if not comp.Broken then
				armorIntact += 1
			end
		elseif comp.Def.Kind == "LegTendon" then
			tendonsTotal += 1
			if not comp.Broken then
				tendonsIntact += 1
			end
		elseif comp.Def.Kind == "ElementalSac" then
			if not comp.Broken then
				sacDestroyed = false
			end
		end
	end

	local guardBrokenCount = 0
	for _, plateId in state.Species.CoreGuardingPlates do
		local plate = state.Components[plateId]
		if not plate or plate.Broken then
			guardBrokenCount += 1
		end
	end

	state.ArmorIntact = armorIntact
	state.ArmorTotal = armorTotal
	state.TendonsIntact = tendonsIntact
	state.TendonsTotal = tendonsTotal
	state.SacDestroyed = sacDestroyed
	state.CoreExposed = guardBrokenCount >= state.Species.MinPlatesBrokenToExpose
	state.Crippled = tendonsTotal > 0 and tendonsIntact < tendonsTotal

	if state.Rig.CoreLight and state.Rig.CoreLight.Parent then
		state.Rig.CoreLight.Brightness = if state.Alive
			then (if state.CoreExposed then 2.6 else 0.7)
			else 0.0
	end
end

local function syncModelAttributes(state: MonsterRuntime)
	local model = state.Model
	model:SetAttribute(ATTR.IsMonster, true)
	model:SetAttribute(ATTR.MonsterId, state.SpawnId)
	model:SetAttribute(ATTR.MonsterSpecies, state.Species.Id)
	model:SetAttribute("Archetype", state.Species.Id)
	model:SetAttribute(ATTR.MonsterDisplayName, state.Species.DisplayName)
	model:SetAttribute(ATTR.MonsterDangerRing, state.Species.DangerRing)
	model:SetAttribute(ATTR.MonsterZoneLabel, state.Species.ZoneLabel)
	model:SetAttribute(ATTR.MonsterHealth, math.max(0, math.floor(state.Health + 0.5)))
	model:SetAttribute(ATTR.MonsterMaxHealth, state.MaxHealth)
	model:SetAttribute(ATTR.MonsterAlive, state.Alive)
	model:SetAttribute(ATTR.MonsterArmorIntact, state.ArmorIntact)
	model:SetAttribute(ATTR.MonsterArmorTotal, state.ArmorTotal)
	model:SetAttribute("BrokenShoulderCount", math.max(0, state.ArmorTotal - state.ArmorIntact))
	model:SetAttribute(ATTR.MonsterCoreExposed, state.CoreExposed)
	model:SetAttribute(ATTR.MonsterSacDestroyed, state.SacDestroyed)
	model:SetAttribute(ATTR.MonsterTendonsIntact, state.TendonsIntact)
	model:SetAttribute(ATTR.MonsterTendonsTotal, state.TendonsTotal)
	model:SetAttribute(ATTR.MonsterCrippled, state.Crippled)
	model:SetAttribute(ATTR.MonsterStaggeredUntil, state.StaggeredUntil)

	local hum = state.Rig.Humanoid
	if hum and hum.Parent then
		hum.BreakJointsOnDeath = false
		hum.MaxHealth = state.MaxHealth
		hum.Health = if state.Alive then math.max(0.5, state.Health) else 0.0
	end
end

-- Detaches a torn component into a physical tumbling loot part tagged for Phase 3 Expedition Satchel pickup

local dropsAndCarve = require(script.DropsAndCarve)(serviceState, {
	getDropsFolder = getDropsFolder,
	getPlayerLootScanMap = getPlayerLootScanMap,
	toast = toast,
	fireMonsterEvent = fireMonsterEvent,
	recomputeSummary = recomputeSummary,
	syncModelAttributes = syncModelAttributes,
	applyAcidSplash = function(centerPos: Vector3, radius: number, damage: number, limbDamage: number, bleedRate: number, attacker: Player?)
		MonsterComponentService.ApplyAcidSplash(centerPos, radius, damage, limbDamage, bleedRate, attacker)
	end,
})
local damageListeners: { (model: Model, attacker: Player?) -> () } = {}

function MonsterComponentService.AddDamageListener(listener: (model: Model, attacker: Player?) -> ())
	table.insert(damageListeners, listener)
end

function MonsterComponentService.RegisterMonster(
	rig: BuiltMonsterRig,
	species: MonsterSpeciesDef,
	spawnId: string,
	onDied: ((model: Model, killer: Player?) -> ())?,
	onDamaged: ((model: Model, attacker: Player?) -> ())?
): MonsterRuntime
	local compMap: { [string]: MonsterComponentState } = {}
	for compId, compDef in species.Components do
		compMap[compId] = {
			Def = compDef,
			Part = rig.ComponentParts[compId],
			Weld = rig.ComponentWelds[compId],
			Hp = compDef.MaxHp,
			Broken = false,
		}
	end

	local state: MonsterRuntime = {
		Model = rig.Model,
		Rig = rig,
		Species = species,
		SpawnId = spawnId,
		Health = species.MaxHealth,
		MaxHealth = species.MaxHealth,
		Alive = true,
		Components = compMap,
		ArmorIntact = 0,
		ArmorTotal = 0,
		CoreExposed = false,
		SacDestroyed = false,
		TendonsIntact = 0,
		TendonsTotal = 0,
		Crippled = false,
		StaggeredUntil = 0.0,
		CollapseUntil = 0.0,
		LastCoreStaggerAt = -10.0,
		CarvesRemaining = 0,
		LastAttacker = nil,
		ScannedBy = {},
		OnDied = onDied,
		OnDamaged = function(model: Model, attacker: Player?)
			if onDamaged then
				onDamaged(model, attacker)
			end
			for _, listener in damageListeners do
				listener(model, attacker)
			end
		end,
	}

	monsters[rig.Model] = state
	recomputeSummary(state)
	syncModelAttributes(state)
	return state
end

function MonsterComponentService.UnregisterMonster(model: Model)
	monsters[model] = nil
end

function MonsterComponentService.GetRuntime(model: Model): MonsterRuntime?
	return monsters[model]
end

function MonsterComponentService.ApplyHit(
	attacker: Player?,
	monsterModel: Model,
	hitPart: BasePart?,
	rawDamage: number,
	tearPower: number,
	armorPierce: number,
	weakpointMult: number,
	hitPoint: Vector3,
	hitNormal: Vector3,
	weaponId: string?
): MonsterDamageResult?
	local state = monsters[monsterModel]
	if not state or not state.Alive then
		return nil
	end

	local now = Workspace:GetServerTimeNow()
	local perfectDodgeMult = 1.0
	if attacker and attacker.Character then
		local pdAttr = attacker.Character:GetAttribute(ATTR.PerfectDodgeUntil)
		if typeof(pdAttr) == "number" and now < pdAttr then
			perfectDodgeMult = MonsterConfig.PerfectDodgeBonusMult
		end
	end

	local safeRaw = math.max(1.0, rawDamage) * perfectDodgeMult
	local tearBonusMult = if attacker then MasteryService.GetBonuses(attacker).TearPowerMult else 1.0
	local acidUntil = monsterModel:GetAttribute(ATTR.MonsterAcidSoftenedUntil)
	local acidTearMult = if typeof(acidUntil) == "number" and now < acidUntil then WorkbenchConfig.AcidSoftenTearMult else 1.0
	local effectiveTear = (math.max(0.0, tearPower) * perfectDodgeMult + safeRaw * MonsterConfig.TearFromRawDamageRatio)
		* tearBonusMult
		* acidTearMult
	local pierceRatio = normalizeArmorPierce(armorPierce)

	local compId: string? = nil
	if hitPart then
		local rawId = hitPart:GetAttribute(ATTR.MonsterComponentId)
		if typeof(rawId) == "string" and state.Components[rawId] then
			compId = rawId
		end
	end

	local comp = if compId then state.Components[compId] else nil
	local outcome: MonsterHitOutcome = "Body"
	local finalDamage = safeRaw
	local componentBrokenNow = false

	if comp and not comp.Broken then
		local kind = comp.Def.Kind
		if kind == "ArmorPlate" then
			local passThrough = (1.0 - MonsterConfig.ArmorMitigation) + MonsterConfig.ArmorMitigation * pierceRatio
			finalDamage = math.max(1.0, safeRaw * passThrough)
			comp.Hp = math.max(0.0, comp.Hp - effectiveTear)
			if comp.Part and comp.Part.Parent then
				comp.Part:SetAttribute(ATTR.MonsterComponentHp, math.floor(comp.Hp + 0.5))
			end

			if comp.Hp <= 0.0 then
				comp.Broken = true
				componentBrokenNow = true
				outcome = "Tear"
				if comp.Def.Id == "AcousticCrest" then
					state.Model:SetAttribute("Deafened", true)
				end
				dropsAndCarve.spawnPhysicalComponentDrop(state, comp, hitNormal)
				state.StaggeredUntil = math.max(state.StaggeredUntil, now + 0.95)
				if attacker and attacker.Parent then
					MasteryService.AddXp(attacker, "Breaker", math.floor(comp.Def.TearXpAmount * 0.5))
					toast(attacker, "Hunt", string.format("Tore off %s! Pick up the plate.", comp.Def.DisplayName))
				end
				fireMonsterEvent("PartTorn", monsterModel, hitPoint, attacker, comp.Def.DisplayName, comp.Def.Id)
			else
				outcome = if pierceRatio < MonsterConfig.ArmorDeflectPierceThreshold then "Deflect" else "Body"
			end
		elseif kind == "WeakpointCore" then
			if state.CoreExposed then
				local atkBonuses = if attacker then MasteryService.GetBonuses(attacker) else nil
				local bonusCritScale = if atkBonuses
					then (atkBonuses.CoreCritBonusMult + math.max(0.0, atkBonuses.WeakpointDamageMult - 1.0))
					else 1.0
				local staggerScale = if atkBonuses then atkBonuses.CoreStaggerMult else 1.0
				local weaponWeakScale = 1.0 + math.max(0.0, (weakpointMult or 1.0) - 1.0) * 0.25
				finalDamage = safeRaw * state.Species.CoreCritMult * weaponWeakScale * bonusCritScale
				outcome = "Crit"
				if (now - state.LastCoreStaggerAt) >= state.Species.CoreStaggerCooldownSec then
					state.LastCoreStaggerAt = now
					state.StaggeredUntil = math.max(state.StaggeredUntil, now + state.Species.CoreStaggerSec * staggerScale)
				end
				-- Breakable Apex Reactor Core (e.g. CinderGoliath Comp_SpineCore 680 HP -> ejects ApexFurnaceCore_T3 while staying exposed for crits)
				if comp.Def.MaxHp < 5000 and comp.Hp > 0.0 then
					comp.Hp = math.max(0.0, comp.Hp - math.max(effectiveTear, safeRaw * 1.25))
					if comp.Part and comp.Part.Parent then
						comp.Part:SetAttribute(ATTR.MonsterComponentHp, math.floor(comp.Hp + 0.5))
					end
					if comp.Hp <= 0.0 then
						componentBrokenNow = true
						-- Cores without a reward stay on the body, so breaking one adds no extra reactor loot
						if comp.Def.TearXpAmount > 0 then
							dropsAndCarve.spawnPhysicalComponentDrop(state, comp, hitNormal)
						elseif attacker and attacker.Parent and state.Species.Id == "WendigoWalker" then
							toast(attacker, "Hunt", string.format("Shattered %s! Shriek and Overdrive disabled.", comp.Def.DisplayName))
						end
						state.StaggeredUntil = math.max(state.StaggeredUntil, now + state.Species.CoreStaggerSec * 1.25)
						if attacker and attacker.Parent and comp.Def.TearXpAmount > 0 then
							MasteryService.AddXp(attacker, "Breaker", comp.Def.TearXpAmount)
							toast(attacker, "Hunt", string.format("Shattered %s! Pick up %s.", comp.Def.DisplayName, comp.Def.DropDisplayName))
						end
						fireMonsterEvent("PartTorn", monsterModel, hitPoint, attacker, comp.Def.DisplayName, comp.Def.Id)
					end
				end
			else
				-- Guarding armor still shields the core: reduced damage until player tears a plate off
				finalDamage = math.max(1.0, safeRaw * MonsterConfig.GuardedCoreMultiplier)
				outcome = "Deflect"
			end
		elseif kind == "ElementalSac" then
			finalDamage = safeRaw * 1.25
			comp.Hp = math.max(0.0, comp.Hp - math.max(effectiveTear, safeRaw))
			if comp.Part and comp.Part.Parent then
				comp.Part:SetAttribute(ATTR.MonsterComponentHp, math.floor(comp.Hp + 0.5))
			end
			if comp.Hp <= 0.0 then
				comp.Broken = true
				componentBrokenNow = true
				local isBallisticShot = typeof(weaponId) == "string"
					and (WeaponConfig.Presets :: { [string]: any })[weaponId] ~= nil
				local ruinedByGunfire = MonsterConfig.FirearmRuinsElementalSac and isBallisticShot
				local scaledTear = tearPower * perfectDodgeMult
				-- Melee blades cleanly detach the intact Acid Gland; gunfire ruptures & detonates it (destroying the loot drop)
				if (not ruinedByGunfire) and scaledTear >= safeRaw * MonsterConfig.CleanTearThresholdRatio and scaledTear >= 14.0 then
					outcome = "Tear"
					dropsAndCarve.spawnPhysicalComponentDrop(state, comp, hitNormal)
					state.StaggeredUntil = math.max(state.StaggeredUntil, now + 1.2)
					if attacker and attacker.Parent then
						toast(attacker, "Hunt", string.format("Clean Tear: %s salvaged intact! Pick up the gland.", comp.Def.DisplayName))
					end
					fireMonsterEvent("PartTorn", monsterModel, hitPoint, attacker, comp.Def.DisplayName, comp.Def.Id)
				else
					outcome = "Detonate"
					dropsAndCarve.triggerAcidDetonation(state, comp, attacker)
				end
			else
				outcome = "Body"
			end
		elseif kind == "LegTendon" then
			finalDamage = safeRaw * 1.15
			comp.Hp = math.max(0.0, comp.Hp - math.max(effectiveTear, safeRaw * 0.9))
			if comp.Part and comp.Part.Parent then
				comp.Part:SetAttribute(ATTR.MonsterComponentHp, math.floor(comp.Hp + 0.5))
			end
			if comp.Hp <= 0.0 then
				comp.Broken = true
				componentBrokenNow = true
				outcome = "Cripple"
				dropsAndCarve.spawnPhysicalComponentDrop(state, comp, hitNormal)
				state.CollapseUntil = math.max(state.CollapseUntil, now + state.Species.LegCollapseSec)
				state.StaggeredUntil = math.max(state.StaggeredUntil, now + state.Species.LegCollapseSec)
				if attacker and attacker.Parent then
					MasteryService.AddXp(attacker, "Breaker", comp.Def.TearXpAmount)
					toast(attacker, "Hunt", string.format("Snapped %s! %s crippled (-45%% speed).", comp.Def.DisplayName, state.Species.DisplayName))
				end
				fireMonsterEvent("LegCripple", monsterModel, hitPoint, attacker, comp.Def.DisplayName)
			else
				outcome = "Body"
			end
		end
	end

	state.LastAttacker = attacker or state.LastAttacker
	if componentBrokenNow and attacker and attacker.Parent then
		local atkBonuses = MasteryService.GetBonuses(attacker)
		if atkBonuses.ShockwaveSmash then
			finalDamage += 18.0
			state.StaggeredUntil = math.max(state.StaggeredUntil, now + 0.85)
		end
	end
	state.Health = math.max(0.0, state.Health - finalDamage)

	-- Heavy non-component hits also trigger brief physical Stumble so shotgun/heavy-cleave blows visibly rock the beast
	if state.Health > 0.0 and finalDamage >= 26.0 and now >= state.StaggeredUntil then
		state.StaggeredUntil = now + 0.48
	end

	recomputeSummary(state)
	syncModelAttributes(state)

	-- Apply physical part.Mass knockback/stumble impulse onto the struck anatomical segment
	local pushDir = if hitNormal.Magnitude > 0.1
		then (-hitNormal + Vector3.new(0, 0.28, 0)).Unit
		else Vector3.new(0, 0.35, 1).Unit
	if state.Health <= 0.0 then
		MonsterRigBuilder.ApplyImpactImpulse(state.Rig, hitPart, pushDir, 20.0)
	elseif outcome == "Cripple" then
		MonsterRigBuilder.ApplyImpactImpulse(state.Rig, state.Rig.LowerTorso, (pushDir + Vector3.new(0.35, -0.25, 0)).Unit, 16.0)
	elseif outcome == "Crit" or outcome == "Tear" or outcome == "Detonate" then
		MonsterRigBuilder.ApplyImpactImpulse(state.Rig, hitPart, pushDir, 14.0)
	elseif finalDamage >= 18.0 then
		MonsterRigBuilder.ApplyImpactImpulse(state.Rig, hitPart, pushDir, 7.5)
	end

	if state.OnDamaged then
		state.OnDamaged(monsterModel, attacker)
	end

	local killed = false
	if state.Health <= 0.0 then
		killed = true
		dropsAndCarve.triggerDeath(state, attacker)
	end

	-- Fire crisp hit feedback event so attacker sees Deflect / Tear / Crit / Detonate / Cripple hitmarkers & SFX
	fireMonsterEvent(
		"HitFeedback",
		monsterModel,
		hitPoint,
		attacker,
		outcome,
		math.floor(finalDamage + 0.5),
		if comp then comp.Def.DisplayName else "Hide",
		weaponId
	)

	return {
		Outcome = outcome,
		DamageDealt = finalDamage,
		ComponentId = compId,
		ComponentBroken = componentBrokenNow,
		Killed = killed,
	}
end

-- Extends authoritative monster stagger window so external heavy weapon hits are never overwritten on next sync
function MonsterComponentService.ApplyStagger(monsterModel: Model, durationSec: number): boolean
	local state = monsters[monsterModel]
	if not state or not state.Alive or durationSec <= 0 then
		return false
	end
	local now = Workspace:GetServerTimeNow()
	state.StaggeredUntil = math.max(state.StaggeredUntil, now + durationSec)
	syncModelAttributes(state)
	return true
end

-- Corrosive Acid Vial splash: corrodes intact ArmorPlate HP and applies +45% melee Tear softening window
function MonsterComponentService.ApplyAcidSplash(
	attacker: Player?,
	splashOrigin: Vector3,
	radiusStuds: number,
	armorTear: number,
	bodyDamage: number,
	softenDurationSec: number,
	silent: boolean?
): number
	local affected = 0
	local now = Workspace:GetServerTimeNow()
	for model, state in monsters do
		if not state.Alive or not model:IsDescendantOf(Workspace) then
			continue
		end
		local torso = state.Rig.UpperTorso
		local dist = math.max(0.0, (torso.Position - splashOrigin).Magnitude - torso.Size.Magnitude * 0.5)
		if dist > radiusStuds then
			continue
		end
		affected += 1
		model:SetAttribute(ATTR.MonsterAcidSoftenedUntil, now + math.max(1.0, softenDurationSec))
		state.LastAttacker = attacker or state.LastAttacker

		local falloff = math.clamp(1.15 - (dist / math.max(1.0, radiusStuds)) * 0.45, 0.55, 1.0)
		local plateTear = math.max(8.0, armorTear * falloff)
		for _, comp in state.Components do
			if not comp.Broken and comp.Def.Kind == "ArmorPlate" then
				comp.Hp = math.max(0.0, comp.Hp - plateTear)
				if comp.Part and comp.Part.Parent then
					comp.Part:SetAttribute(ATTR.MonsterComponentHp, math.floor(comp.Hp + 0.5))
				end
				if comp.Hp <= 0.0 then
					comp.Broken = true
					local hitPos = if comp.Part then comp.Part.Position else state.Rig.UpperTorso.Position
					local away = (hitPos - splashOrigin)
					local norm = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 1, 0)
					dropsAndCarve.spawnPhysicalComponentDrop(state, comp, norm)
					state.StaggeredUntil = math.max(state.StaggeredUntil, now + 1.0)
					fireMonsterEvent("PartTorn", model, hitPos, attacker, comp.Def.DisplayName, comp.Def.Id)
				end
			end
		end

		state.Health = math.max(0.0, state.Health - math.max(4.0, bodyDamage * falloff))
		recomputeSummary(state)
		syncModelAttributes(state)
		if state.OnDamaged then
			state.OnDamaged(model, attacker)
		end
		if state.Health <= 0.0 then
			dropsAndCarve.triggerDeath(state, attacker)
		end
	end
	if not silent and affected > 0 and attacker and attacker.Parent then
		toast(attacker, "Hunt", string.format("Acid Vial corroded %d target%s (+45%% Tear for %ds)!", affected, if affected == 1 then "" else "s", math.floor(softenDurationSec)))
	end
	return affected
end

-- EMP tear: every intact part except the spine core rolls once to snap off as a normal drop
local function shockTearComponents(model: Model, state: any, attacker: Player?, origin: Vector3, chance: number)
	for _, compId in state.Species.ComponentOrder do
		local comp = state.Components[compId]
		if not comp or comp.Broken or comp.Def.Kind == "WeakpointCore" or not comp.Part or not comp.Part.Parent then
			continue
		end
		if math.random() >= chance then
			continue
		end
		local position = comp.Part.Position
		comp.Broken = true
		if comp.Def.Id == "AcousticCrest" then
			model:SetAttribute("Deafened", true)
		end
		dropsAndCarve.spawnPhysicalComponentDrop(state, comp, position - origin, true)
		fireMonsterEvent(if comp.Def.Kind == "LegTendon" then "LegCripple" else "PartTorn", model, position, attacker, comp.Def.DisplayName, comp.Def.Id)
	end
end

function MonsterComponentService.ApplyShock(attacker: Player?, origin: Vector3, radius: number, damage: number, stunSec: number, tearChance: number?): number
	local affected = 0
	local now = Workspace:GetServerTimeNow()
	for model, state in monsters do
		if not state.Alive or not model:IsDescendantOf(Workspace) then
			continue
		end
		local torso = state.Rig.UpperTorso
		local offset = torso.Position - origin
		if offset.Magnitude - torso.Size.Magnitude * 0.5 > radius then
			continue
		end
		affected += 1
		state.LastAttacker = attacker or state.LastAttacker
		state.StaggeredUntil = math.max(state.StaggeredUntil, now + stunSec)
		state.CollapseUntil = math.max(state.CollapseUntil, now + stunSec)
		state.Health = math.max(0.0, state.Health - damage)
		if tearChance then
			shockTearComponents(model, state, attacker, origin, tearChance)
		end
		recomputeSummary(state)
		syncModelAttributes(state)
		local away = Vector3.new(offset.X, 0, offset.Z)
		local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		MonsterRigBuilder.ApplyImpactImpulse(state.Rig, state.Rig.LowerTorso, (dir + Vector3.new(0, 0.6, 0)).Unit, 40.0)
		if state.OnDamaged then
			state.OnDamaged(model, attacker)
		end
		if state.Health <= 0.0 then
			dropsAndCarve.triggerDeath(state, attacker)
		end
	end
	return affected
end

-- Awards Scout XP server-side when a player runs a [C] Focus Scan over live monsters, active salvage caches, dropped satchels, or torn monster parts
local function handleMonsterScan(player: Player)
	local char = player.Character
	if not char or not char:IsDescendantOf(Workspace) then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	if LimbHealthService.IsDowned(char) or char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return
	end
	local now = os.clock()
	if (now - (lastScanXpAt[player] or -99.0)) < MonsterConfig.FocusScanXpCooldownSec then
		return
	end

	local bonuses = MasteryService.GetBonuses(player)
	local range = MonsterConfig.FocusScanBaseRangeStuds * bonuses.FocusRangeMult
	local origin = hrp.Position

	local scannedMonsters = 0
	local scannedModels: { Model } = {}
	for model, state in monsters do
		if state.Alive and model:IsDescendantOf(Workspace) then
			local dist = (state.Rig.UpperTorso.Position - origin).Magnitude
			if dist <= range then
				scannedMonsters += 1
				state.ScannedBy[player] = now
				table.insert(scannedModels, model)
			end
		end
	end

	-- Share monster glow & weakpoints with party members when scanner has TrackScanner (or Scout Focus)
	if #scannedModels > 0 and serviceState.RemotesRef then
		local shareGlow = bonuses.TrackScanner or bonuses.FocusRangeMult > 1.0
		if shareGlow then
			for _, other in Players:GetPlayers() do
				if other ~= player and other.Parent and PartyService.ArePlayersInSameParty(player, other) then
					for _, m in scannedModels do
						serviceState.RemotesRef.MonsterEvent:FireClient(
							other,
							"PartyScanShare",
							m,
							m:GetPivot().Position,
							MonsterConfig.FocusScanDurationSec,
							player
						)
					end
				end
			end
		end
	end

	local freshLootTargets: { Instance } = {}
	local lootCooldownMap = getPlayerLootScanMap(player)
	local nowServer = Workspace:GetServerTimeNow()

	for _, cacheInst in CollectionService:GetTagged(WorkbenchConfig.SalvageCacheTag) do
		if not cacheInst:IsA("BasePart") or not cacheInst:IsDescendantOf(Workspace) then
			continue
		end
		local depletedUntil = cacheInst:GetAttribute(ATTR.SalvageCacheDepletedUntil)
		if typeof(depletedUntil) == "number" and nowServer < depletedUntil then
			continue
		end
		if (cacheInst.Position - origin).Magnitude <= range then
			local nextAllowedAt = lootCooldownMap[cacheInst]
			if not nextAllowedAt or now >= nextAllowedAt then
				table.insert(freshLootTargets, cacheInst)
			end
		end
	end

	local activeDropsFolder = getDropsFolder()
	for _, dropInst in activeDropsFolder:GetChildren() do
		if dropInst:IsA("BasePart") and dropInst:FindFirstChild("MonsterDropPickup") then
			if (dropInst.Position - origin).Magnitude <= range then
				local nextAllowedAt = lootCooldownMap[dropInst]
				if not nextAllowedAt or now >= nextAllowedAt then
					table.insert(freshLootTargets, dropInst)
				end
			end
		end
	end

	local freshLootCount = #freshLootTargets
	if scannedMonsters <= 0 and freshLootCount <= 0 then
		return
	end

	lastScanXpAt[player] = now
	for _, inst in freshLootTargets do
		lootCooldownMap[inst] = now + LOOT_RESCAN_COOLDOWN_SEC
	end

	local xpAward = 0
	if scannedMonsters > 0 then
		xpAward = MonsterConfig.FocusScanScoutXp
		if freshLootCount > 0 then
			xpAward += math.min(LOOT_SCAN_BASE_XP, freshLootCount * LOOT_SCAN_COMBO_BONUS_XP)
		end
	else
		xpAward = LOOT_SCAN_BASE_XP + math.min(LOOT_SCAN_COMBO_BONUS_XP, math.max(0, freshLootCount - 1) * 3)
	end

	MasteryService.AddXp(player, "Scout", xpAward)
end

function MonsterComponentService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	serviceState.RemotesRef = survivalRemotes
	getDropsFolder()
	CloudModelLoader.PreloadKeys({
		"StalkerHound",
		"RukoLurker",
		"CiliwungCrawler",
		"WendigoWalker",
		"ArmoredBehemoth",
		"CinderGoliath",
		"VocalSac_T1",
		"CrawlerBileGland_T2",
		"StalkerSinew_T1",
		"BehemothCoreShard_T2",
		"ApexFurnaceCore_T3",
		"VolcanicSlagBarrel_T3",
	})

	survivalRemotes.MonsterScan.OnServerEvent:Connect(handleMonsterScan)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastScanXpAt[player] = nil
		scannedLootCooldowns[player] = nil
	end)
end

return MonsterComponentService
