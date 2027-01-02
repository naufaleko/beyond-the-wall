--!strict

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local BountyCrimeService = require(script.Parent.Parent:WaitForChild("BountyCrimeService"))
local CloudModelLoader = require(script.Parent.Parent:WaitForChild("CloudModelLoader"))
local MasteryService = require(script.Parent.Parent:WaitForChild("MasteryService"))
local MonsterRigBuilder = require(script.Parent.Parent:WaitForChild("MonsterRigBuilder"))
local PartyService = require(script.Parent.Parent:WaitForChild("PartyService"))

type MonsterSpeciesDef = MonsterConfig.MonsterSpeciesDef
type MonsterComponentState = any
type MonsterRuntime = any

local ATTR = SurvivalTypes.Attributes
local DROP_LAUNCH_SPIN = 6.0
local DROP_MAX_SPIN = 25.0
local DROP_MAX_SPEED = 45.0
local BAG_FULL_MESSAGE = "Your bag is full. Return to Safe Shelter to store your loot, then come back."

-- Required on use because BackpackService may still be loading when this module is first required
local function getBagRoom(player: Player, materialId: string): number
	local BackpackService = require(script.Parent.Parent:WaitForChild("BackpackService"))
	return BackpackService.GetMaterialRoom(player, materialId)
end

local function snapPhysicalLootToGround(part: BasePart, originCF: CFrame, excludedModel: Instance?)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true
	local excludes: { Instance } = { part }
	if excludedModel then
		table.insert(excludes, excludedModel)
	end
	rayParams.FilterDescendantsInstances = excludes

	local origin = originCF.Position
	local castTop = math.max(origin.Y + 64.0, 512.0)
	local hit = Workspace:Raycast(
		Vector3.new(origin.X, castTop, origin.Z),
		Vector3.new(0, -(castTop + 512.0), 0),
		rayParams
	)
	if
		not hit
		or not (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide)
		or hit.Normal.Y < 0.45
	then
		return nil
	end

	local size = part.Size
	local rotation = originCF.Rotation
	local halfHeight = 0.5
		* (
			math.abs(rotation.RightVector.Y) * size.X
			+ math.abs(rotation.UpVector.Y) * size.Y
			+ math.abs(rotation.LookVector.Y) * size.Z
		)
	part.CFrame = CFrame.new(
		Vector3.new(origin.X, hit.Position.Y + halfHeight + 0.08, origin.Z)
	) * originCF.Rotation
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	return part.CFrame
end

local function maintainPhysicalLoot(part: BasePart, safeCF: CFrame?, excludedModel: Instance?)
	local fallbackCF = safeCF or part.CFrame
	task.spawn(function()
		for _ = 1, 120 do
			task.wait(0.1)
			if not part or not part.Parent then
				break
			end
			-- A light part can pick up extreme spin from a contact and shoot away
			local spin = part.AssemblyAngularVelocity
			if spin.Magnitude > DROP_MAX_SPIN then
				part.AssemblyAngularVelocity = spin.Unit * DROP_MAX_SPIN
			end
			local velocity = part.AssemblyLinearVelocity
			if velocity.Magnitude > DROP_MAX_SPEED then
				part.AssemblyLinearVelocity = velocity.Unit * DROP_MAX_SPEED
			end

			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.IgnoreWater = true
			local excludes: { Instance } = { part }
			if excludedModel then
				table.insert(excludes, excludedModel)
			end
			rayParams.FilterDescendantsInstances = excludes

			local position = part.Position
			local castTop = math.max(position.Y + 64.0, 512.0)
			local hit = Workspace:Raycast(
				Vector3.new(position.X, castTop, position.Z),
				Vector3.new(0, -(castTop + 512.0), 0),
				rayParams
			)

			if hit
				and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide)
				and hit.Normal.Y >= 0.45
			then
				fallbackCF = CFrame.new(position.X, hit.Position.Y + 1.0, position.Z) * fallbackCF.Rotation
				local size = part.Size
				local rotation = fallbackCF.Rotation
				local halfHeight = 0.5
					* (
						math.abs(rotation.RightVector.Y) * size.X
						+ math.abs(rotation.UpVector.Y) * size.Y
						+ math.abs(rotation.LookVector.Y) * size.Z
					)
				if position.Y < hit.Position.Y - halfHeight or position.Y < -80.0 then
					part.CFrame = CFrame.new(
						Vector3.new(position.X, hit.Position.Y + halfHeight + 0.08, position.Z)
					) * fallbackCF.Rotation
					part.AssemblyLinearVelocity = Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end
			elseif position.Y < fallbackCF.Position.Y - 30.0 or position.Y < -80.0 then
				part.CFrame = fallbackCF
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end)
end

return function(svcState: any, helpers: any)
local function spawnPhysicalComponentDrop(
	state: MonsterRuntime,
	comp: MonsterComponentState,
	hitNormal: Vector3,
	atFeet: boolean?
)
	local part = comp.Part
	if not part or not part.Parent then
		return
	end
	if comp.Weld and comp.Weld.Parent then
		comp.Weld:Destroy()
	end
	comp.Weld = nil

	local def = comp.Def
	local originCF = part.CFrame
	local dropPart: BasePart = part

	-- Swap in dedicated 3D MonsterCarveDrops trophy mesh when registered in CloudModelLoader
	local trophyTemplate = CloudModelLoader.FindTemplate(def.DropMaterialId)
	if trophyTemplate then
		local cloned = trophyTemplate:Clone()
		local meshPart: BasePart? = if cloned:IsA("BasePart")
			then cloned
			else cloned:FindFirstChildWhichIsA("BasePart", true)
		if meshPart then
			CloudModelLoader.ApplyPbrToPart(meshPart, def.DropMaterialId, Enum.Material.Slate)
			meshPart.CFrame = originCF
			if cloned ~= meshPart then
				meshPart.Parent = Workspace
				cloned:Destroy()
			end
			part:SetAttribute(ATTR.MonsterComponentBroken, true)
			part.Transparency = 1.0
			part.CanCollide = false
			part.CanQuery = false
			for _, child in part:GetChildren() do
				if child:IsA("PointLight") then
					child:Destroy()
				end
			end
			dropPart = meshPart
		else
			cloned:Destroy()
		end
	end

	dropPart.Name = "Drop_" .. def.DropMaterialId
	dropPart:SetAttribute(ATTR.MonsterComponentBroken, true)
	dropPart:SetAttribute(ATTR.MonsterDropMaterialId, def.DropMaterialId)
	dropPart:SetAttribute(ATTR.MonsterDropTier, def.DropTier)
	dropPart:SetAttribute(MonsterConfig.DropGoldAttribute, def.DropGold)
	dropPart:SetAttribute(MonsterConfig.DropXpTrackAttribute, def.TearXpTrack)
	dropPart:SetAttribute(MonsterConfig.DropXpAmountAttribute, def.TearXpAmount)
	dropPart:SetAttribute(MonsterConfig.DropDisplayNameAttribute, def.DropDisplayName)

	dropPart.Anchored = false
	dropPart.CanCollide = true
	dropPart.CanQuery = false
	dropPart.CanTouch = false
	dropPart.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.85, 0.05, 1.0, 1.0)
	pcall(function()
		dropPart:SetNetworkOwner(nil)
	end)
	dropPart.Parent = helpers.getDropsFolder()
	if atFeet then
		-- Lay it on the floor under the monster and pin it there so blasts and ragdolls cannot move it.
		-- The ray starts at body height, so a roof overhead is never picked as the floor.
		local stand = state.Rig.LowerTorso.Position
		local at = stand + Vector3.new(math.random(-20, 20) / 10, 0, math.random(-20, 20) / 10)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { state.Model, helpers.getDropsFolder() }
		params.RespectCanCollide = true
		params.IgnoreWater = true
		local hit = Workspace:Raycast(at, Vector3.new(0, -60, 0), params)
		local groundY = if hit then hit.Position.Y else stand.Y - state.Rig.HipHeight
		local size = dropPart.Size
		local rot = originCF.Rotation
		local halfHeight = 0.5 * (math.abs(rot.RightVector.Y) * size.X + math.abs(rot.UpVector.Y) * size.Y + math.abs(rot.LookVector.Y) * size.Z)
		dropPart.Anchored = true
		dropPart.CanCollide = false
		dropPart.CFrame = CFrame.new(at.X, groundY + halfHeight + 0.05, at.Z) * rot
	else
		local safeCF = snapPhysicalLootToGround(dropPart, originCF, state.Model)
		maintainPhysicalLoot(dropPart, safeCF, state.Model)
	end

	-- Controlled physical launch strictly scaled by part.Mass (never AssemblyMass)
	local away = if hitNormal.Magnitude > 0.1
		then hitNormal.Unit
		else (originCF.Position - state.Rig.UpperTorso.Position).Unit
	if away.Magnitude < 0.1 then
		away = Vector3.new(0, 1, 0)
	end
	local launchDir = (away + Vector3.new(0, 0.95, 0)).Unit
	-- No minimum mass: a light tendon would leave at 160 studs per second and the loot is lost
	local dropMass = dropPart.Mass
	if not atFeet then
		dropPart:ApplyImpulse(launchDir * (dropMass * 18.0))
		-- Set directly: an impulse spins a thin tendon at hundreds of radians per second
		dropPart.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			* 2.0
			* DROP_LAUNCH_SPIN
	end

	-- Soft pickup prompt awarding Gold + Mastery XP now (swappable to Expedition Satchel in Phase 3)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MonsterDropPickup"
	prompt.ActionText = "Pick Up"
	prompt.ObjectText = string.format("%s (T%d)", def.DropDisplayName, def.DropTier)
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10.5
	prompt.RequiresLineOfSight = false
	prompt.Parent = dropPart

	local claimed = false
	prompt.Triggered:Connect(function(player: Player)
		if claimed or not dropPart.Parent then
			return
		end
		if getBagRoom(player, def.DropMaterialId) <= 0 then
			helpers.toast(player, "Danger", BAG_FULL_MESSAGE)
			return
		end
		claimed = true
		local bonuses = MasteryService.GetBonuses(player)
		local goldAward = math.max(1, math.floor(def.DropGold * bonuses.BountyGoldMult + 0.5))
		BountyCrimeService.AddGold(player, goldAward)
		if svcState.LootGrantCallback then
			svcState.LootGrantCallback(player, def.DropMaterialId, 1)
		end
		if def.TearXpAmount > 0 then
			MasteryService.AddXp(player, def.TearXpTrack, def.TearXpAmount)
		end
		helpers.toast(
			player,
			"Loot",
			string.format("Collected %s -> Backpack (+%d Gold, +%d %s XP).", def.DropDisplayName, goldAward, def.TearXpAmount, def.TearXpTrack)
		)
		helpers.fireMonsterEvent("DropPicked", state.Model, dropPart.Position, player, def.DropDisplayName)
		dropPart:Destroy()
	end)

	Debris:AddItem(dropPart, MonsterConfig.ComponentDropLifetimeSec)
end

local function removeCarveableCorpseComponent(state: MonsterRuntime): boolean
	for _, compId in state.Species.ComponentOrder do
		local comp = state.Components[compId]
		if
			comp
			and not comp.Broken
			and (comp.Def.Kind == "ArmorPlate" or comp.Def.Kind == "ElementalSac")
			and comp.Part
			and comp.Part.Parent
		then
			comp.Broken = true
			if comp.Weld and comp.Weld.Parent then
				comp.Weld:Destroy()
			end
			comp.Weld = nil
			comp.Part:SetAttribute(ATTR.MonsterComponentBroken, true)
			comp.Part:Destroy()
			comp.Part = nil
			helpers.recomputeSummary(state)
			helpers.syncModelAttributes(state)
			return true
		end
	end
	return false
end

local function attachCorpseCarvePrompt(state: MonsterRuntime)
	local torso = state.Rig.UpperTorso
	if not torso or not torso.Parent then
		return
	end
	state.CarvesRemaining = state.Species.MaxCarves

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MonsterCarvePrompt"
	prompt.ActionText = "Carve"
	prompt.ObjectText = string.format("%s (%d/%d)", state.Species.CarveMaterialDisplayName, state.CarvesRemaining, state.Species.MaxCarves)
	prompt.HoldDuration = state.Species.CarveHoldSec
	prompt.MaxActivationDistance = 11.5
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso

	local activeCarvers: { [Player]: boolean } = {}
	local function clearCarver(player: Player)
		activeCarvers[player] = nil
		if player.Character then
			player.Character:SetAttribute(ATTR.CarvingMonster, false)
		end
	end

	prompt.PromptButtonHoldBegan:Connect(function(player: Player)
		if state.Alive or state.CarvesRemaining <= 0 or not torso.Parent then
			return
		end
		local char = player.Character
		if char and char:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll" then
			activeCarvers[player] = true
			char:SetAttribute(ATTR.CarvingMonster, true)
		end
	end)

	prompt.PromptButtonHoldEnded:Connect(function(player: Player)
		clearCarver(player)
	end)

	prompt.Destroying:Connect(function()
		for player in activeCarvers do
			clearCarver(player)
		end
	end)

	prompt.Triggered:Connect(function(player: Player)
		clearCarver(player)
		if state.Alive or state.CarvesRemaining <= 0 or not torso.Parent then
			return
		end
		local char = player.Character
		if char then
			local cancelledAt = char:GetAttribute("SurvivalCarveCancelledAt")
			if typeof(cancelledAt) == "number" and (Workspace:GetServerTimeNow() - cancelledAt) < (state.Species.CarveHoldSec + 0.25) then
				return
			end
		end
		local bagRoom = getBagRoom(player, state.Species.CarveMaterialId)
		if bagRoom <= 0 then
			helpers.toast(player, "Danger", BAG_FULL_MESSAGE)
			return
		end
		state.CarvesRemaining -= 1
		local bonuses = MasteryService.GetBonuses(player)
		local bonusHit = bagRoom >= 2 and bonuses.CarveBonusChance > 0 and math.random() < bonuses.CarveBonusChance
		local mult = if bonusHit then 2 else 1
		local gold = state.Species.CarveGold * mult
		local xp = state.Species.CarveArtisanXp * mult

		BountyCrimeService.AddGold(player, gold)
		if svcState.LootGrantCallback then
			svcState.LootGrantCallback(player, state.Species.CarveMaterialId, mult)
		end
		MasteryService.AddXp(player, "Artisan", xp)
		MasteryService.ReportActivity(player, "Harvest")
		removeCarveableCorpseComponent(state)
		helpers.toast(
			player,
			"Loot",
			string.format(
				"Carved %s%s -> Backpack (+%d Gold, +%d Artisan XP).",
				state.Species.CarveMaterialDisplayName,
				if bonusHit then " x2 (Artisan Bonus)" else "",
				gold,
				xp
			)
		)
		helpers.fireMonsterEvent("Carved", state.Model, torso.Position, player, state.Species.CarveMaterialDisplayName)

		if state.CarvesRemaining <= 0 then
			prompt:Destroy()
		else
			prompt.ObjectText = string.format("%s (%d/%d)", state.Species.CarveMaterialDisplayName, state.CarvesRemaining, state.Species.MaxCarves)
		end
	end)
end

local function triggerDeath(state: MonsterRuntime, killer: Player?)
	if not state.Alive then
		return
	end
	state.Alive = false
	state.Health = 0.0
	state.Model:SetAttribute(ATTR.MonsterTelegraphState, "None")
	helpers.recomputeSummary(state)
	helpers.syncModelAttributes(state)

	local leftBroken = state.Components.LeftLegTendon ~= nil and state.Components.LeftLegTendon.Broken
	local rightBroken = state.Components.RightLegTendon ~= nil and state.Components.RightLegTendon.Broken
	MonsterRigBuilder.SetPhysicsMode(state.Rig, "FullRagdoll", leftBroken, rightBroken)

	if killer and killer.Parent then
		local bonuses = MasteryService.GetBonuses(killer)
		local isNightPhase = Lighting:GetAttribute("SurvivalDayPhase") == "Night"
		local nightGoldMult = if isNightPhase then DayNightConfig.NightBonusGoldMult else 1.0
		local killGold = math.max(1, math.floor(state.Species.KillGold * bonuses.BountyGoldMult * nightGoldMult + 0.5))
		BountyCrimeService.AddGold(killer, killGold)
		MasteryService.AddXp(killer, "Breaker", state.Species.KillBreakerXp)
		local nightBonusText = ""
		if isNightPhase and math.random() < DayNightConfig.NightBonusDropChance then
			local BackpackService = require(script.Parent.Parent:WaitForChild("BackpackService"))
			if BackpackService.AddUnsecuredMaterial(killer, state.Species.CarveMaterialId, 1) > 0 then
				nightBonusText = string.format(" [Night Bonus: +1 %s]", state.Species.CarveMaterialDisplayName)
			end
		end
		helpers.toast(
			killer,
			"Hunt",
			string.format("Slain %s (+%d Gold, +%d Breaker XP)%s. Hold E on corpse to carve.", state.Species.DisplayName, killGold, state.Species.KillBreakerXp, nightBonusText)
		)

		-- Award Scout Assist XP to any party member who scanned this monster recently
		local nowClock = os.clock()
		local assistXp = math.max(12, math.floor(state.Species.KillBreakerXp * 0.45 + 0.5))
		for scanner, scannedAt in state.ScannedBy do
			if scanner ~= killer and scanner.Parent and (nowClock - scannedAt) <= 35.0 then
				if PartyService.ArePlayersInSameParty(scanner, killer) then
					MasteryService.AddXp(scanner, "Scout", assistXp)
					helpers.toast(scanner, "Hunt", string.format("Scan Assist! Party slain %s (+%d Scout XP).", state.Species.DisplayName, assistXp))
				end
			end
		end
	end

	attachCorpseCarvePrompt(state)
	helpers.fireMonsterEvent("MonsterDeath", state.Model, state.Rig.UpperTorso.Position, killer, state.Species.Id)

	if state.OnDied then
		state.OnDied(state.Model, killer)
	end
end

local function triggerAcidDetonation(state: MonsterRuntime, comp: MonsterComponentState, attacker: Player?)
	local pos = if comp.Part and comp.Part.Parent then comp.Part.Position else state.Rig.UpperTorso.Position
	if comp.Part and comp.Part.Parent then
		comp.Part:SetAttribute(ATTR.MonsterComponentBroken, true)
		comp.Part.Transparency = 1.0
		comp.Part.CanQuery = false
		for _, child in comp.Part:GetChildren() do
			if child:IsA("PointLight") then
				child:Destroy()
			end
		end
	end

	-- Self blast damage + stagger + permanently disables ranged Acid Spit
	local now = Workspace:GetServerTimeNow()
	state.Health = math.max(0.0, state.Health - state.Species.AcidDetonateSelfDamage)
	state.StaggeredUntil = math.max(state.StaggeredUntil, now + 2.0)

	-- Nearby players within splash radius suffer genuine limb & acid-burn trauma
	local radius = MonsterConfig.AcidDetonateRadiusStuds
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if not char then
			continue
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local torso = char:FindFirstChild("UpperTorso")
		if hrp and hrp:IsA("BasePart") and torso and torso:IsA("BasePart") then
			local delta = hrp.Position - pos
			local dist = delta.Magnitude
			if dist <= radius then
				local falloff = 1.0 - (dist / radius) * 0.55
				LimbHealthService.ApplyLimbDamage(char, "UpperTorso", MonsterConfig.AcidDetonatePlayerLimbDamage * falloff)
				LimbHealthService.ApplyBulletWound(
					char,
					"UpperTorso",
					Vector3.zero,
					Vector3.yAxis,
					MonsterConfig.AcidDetonatePlayerDamage * falloff,
					2.4 * falloff,
					true
				)
				local pushDir = if dist > 0.2 then (Vector3.new(delta.X, 0.28, delta.Z)).Unit else Vector3.new(0, 0.5, 1).Unit
				torso:ApplyImpulse(pushDir * (torso.Mass * 10.0 * falloff))
				HitReactionController.TriggerForCharacter(char, "UpperTorso", pushDir, torso.Position, pos, {
					ImpactScale = 6.0 * falloff,
					RagdollImpactScale = 10.0 * falloff,
					StepSpeed = 4.2,
					StepDuration = 0.22,
					HeadshotThrowPower = 0.0,
					HeadshotInstantRagdoll = false,
					DistanceMultiplier = 1.0,
					PreserveActiveWalk = true,
				})
			end
		end
	end

	if attacker and attacker.Parent then
		MasteryService.AddXp(attacker, "Breaker", comp.Def.TearXpAmount)
		helpers.toast(attacker, "Hunt", string.format("Ruptured %s (organ ruined, Acid Spit disabled)! Use Melee for intact salvage.", comp.Def.DisplayName))
	end
	helpers.fireMonsterEvent("SacDetonate", state.Model, pos, attacker, comp.Def.DisplayName, state.Species.AcidDetonateSelfDamage)
end


	return {
		spawnPhysicalComponentDrop = spawnPhysicalComponentDrop,
		attachCorpseCarvePrompt = attachCorpseCarvePrompt,
		triggerDeath = triggerDeath,
		triggerAcidDetonation = triggerAcidDetonation,
	}
end
