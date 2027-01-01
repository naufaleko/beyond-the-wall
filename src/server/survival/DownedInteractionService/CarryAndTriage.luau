--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local BackpackService = require(script.Parent.Parent:WaitForChild("BackpackService"))
local BountyCrimeService = require(script.Parent.Parent:WaitForChild("BountyCrimeService"))
local LimbReattachService = require(script.Parent.Parent:WaitForChild("LimbReattachService"))
local MasteryService = require(script.Parent.Parent:WaitForChild("MasteryService"))
local ZoneService = require(script.Parent.Parent:WaitForChild("ZoneService"))
local Types = require(script.Parent.Types)

type CarrySession = Types.CarrySession
type DownedSession = Types.DownedSession
type ServiceState = Types.ServiceState

local ATTR = SurvivalTypes.Attributes
local DOWNED = MedicalConfig.DownedActions
local CARRIER_GROUP = "SurvivalCarrier"
local CARRIED_GROUP = "SurvivalCarried"
local DRAG_VICTIM_PHYS = PhysicalProperties.new(0.70, 0.55, 0.0, 1.0, 1.0)
local REVIVE_LEG_BRACE_MIN_RATIO = LimbConfig.InjuredThresholdRatio + 0.05

return function(state: ServiceState, helpers: any)
local function ensureCollisionGroups()
	for _, name in { CARRIER_GROUP, CARRIED_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	-- Rescuer and victim never collide with each other (no fling), while both still collide with the world
	PhysicsService:CollisionGroupSetCollidable(CARRIER_GROUP, CARRIED_GROUP, false)
end

local function assignGroup(character: Model, group: string, saved: { [BasePart]: string })
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			if saved[desc] == nil then
				saved[desc] = desc.CollisionGroup
			end
			desc.CollisionGroup = group
		end
	end
end

local function setDownedActionTarget(char: Model, victim: Model?)
	for _, child in char:GetChildren() do
		if child.Name == "DownedActionTarget" and child:IsA("ObjectValue") then
			child:Destroy()
		end
	end
	if victim then
		local val = Instance.new("ObjectValue")
		val.Name = "DownedActionTarget"
		val.Value = victim
		val.Parent = char
	end
end

local function clearActorHold(player: Player)
	local prev = state.ActiveHolds[player]
	state.ActiveHolds[player] = nil
	local uid = tostring(player.UserId)
	if prev and prev.Victim.Parent and prev.Victim:GetAttribute(ATTR.BeingTreatedBy) == uid then
		prev.Victim:SetAttribute(ATTR.BeingTreatedBy, "")
	end
	local char = player.Character
	if char and char.Parent then
		local cur = char:GetAttribute(ATTR.DownedActorAction)
		if cur == "Revive" or cur == "Rob" then
			char:SetAttribute(ATTR.DownedActorAction, "")
			setDownedActionTarget(char, nil)
		elseif cur ~= "Reattach" then
			setDownedActionTarget(char, nil)
		end
	end
end

local function setVictimNetworkOwner(victim: Model, owner: Player?)
	for _, desc in victim:GetDescendants() do
		if desc:IsA("BasePart") and not desc.Anchored then
			pcall(function()
				desc:SetNetworkOwner(owner)
			end)
		end
	end
end

-- While a client simulates the drag, the server copy of LowerTorso stays where the drag began.
-- Rebuild it from the root before the server takes over, or the wakeup snaps the body back there.
local function resyncLowerTorso(victim: Model)
	local root = helpers.getRootPart(victim)
	local lowerTorso = victim:FindFirstChild("LowerTorso")
	if not root or not lowerTorso or not lowerTorso:IsA("BasePart") then
		return
	end
	local rootJoint = lowerTorso:FindFirstChild("Root")
	local att0 = if rootJoint and rootJoint:IsA("AnimationConstraint") then rootJoint.Attachment0 else nil
	local att1 = if rootJoint and rootJoint:IsA("AnimationConstraint") then rootJoint.Attachment1 else nil
	lowerTorso.CFrame = if att0 and att1 and att0.Parent == root and att1.Parent == lowerTorso
		then root.CFrame * att0.CFrame * att1.CFrame:Inverse()
		else root.CFrame
	lowerTorso.AssemblyLinearVelocity = root.AssemblyLinearVelocity
end

local function endCarry(session: CarrySession, reason: string?)
	if state.CarriesByRescuer[session.Rescuer] ~= session then
		return
	end
	state.CarriesByRescuer[session.Rescuer] = nil
	state.CarriedVictims[session.Victim] = nil

	for _, inst in session.Instances do
		if inst.Parent then
			inst:Destroy()
		end
	end
	for part, group in session.SavedGroups do
		if part.Parent then
			part.CollisionGroup = group
		end
	end
	for part, phys in session.SavedPhysProps do
		if part.Parent then
			part.CustomPhysicalProperties = phys
		end
	end

	local rescuerChar = session.RescuerChar
	if rescuerChar.Parent then
		rescuerChar:SetAttribute(ATTR.IsCarrying, false)
		rescuerChar:SetAttribute(ATTR.CarryingTargetName, "")
		rescuerChar:SetAttribute(ATTR.CarryArmSide, "")
		local humanoid = rescuerChar:FindFirstChildOfClass("Humanoid")
		-- Compare with tolerance because Roblox stores Humanoid.WalkSpeed as float32
		if humanoid and math.abs(humanoid.WalkSpeed - session.AppliedWalkSpeed) <= 0.25 then
			humanoid.WalkSpeed = session.PrevWalkSpeed
		end
	end

	local victim = session.Victim
	if victim.Parent then
		victim:SetAttribute(ATTR.BeingCarriedBy, "")
		victim:SetAttribute(ATTR.DownedLockOwner, "")
		-- Restore original physics ownership (Victim player or Server for NPCs)
		local victimPlayer = Players:GetPlayerFromCharacter(victim)
		resyncLowerTorso(victim)
		setVictimNetworkOwner(victim, victimPlayer)
		if victim:IsDescendantOf(Workspace) and helpers.isAlive(victim) then
			local stillCritical = victim:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				or victim:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
			if not stillCritical and not LimbHealthService.IsDowned(victim) then
				RagdollRigSetup.SetCharacterMode(victim, "ActiveWalk")
			elseif not stillCritical then
				RagdollRigSetup.SetCharacterMode(victim, "Stumble")
			end
		end
	end

	if reason then
		helpers.toast(session.Rescuer, "Info", reason)
	end
end

local function startCarry(rescuer: Player, rescuerChar: Model, victim: Model)
	if state.CarriesByRescuer[rescuer] then
		helpers.toast(rescuer, "Info", "You are already dragging someone. Press B to drop them.")
		return
	end
	if state.CarriedVictims[victim] or state.FinisherVictims[victim] then
		return
	end
	local rescuerTorso = helpers.getTorso(rescuerChar)
	local rescuerRoot = helpers.getRootPart(rescuerChar)
	local victimTorso = helpers.getTorso(victim)
	local humanoid = rescuerChar:FindFirstChildOfClass("Humanoid")
	if not rescuerTorso or not rescuerRoot or not victimTorso or not humanoid then
		return
	end
	humanoid:UnequipTools()
	LimbReattachService.DropCarriedLimb(rescuer, nil)

	-- Pick rescuer's intact hand (RightHand primary, fallback LeftHand -> UpperTorso) for direct hand-to-collar attachment
	local grabHandInst = rescuerChar:FindFirstChild("RightHand")
	if not grabHandInst or not grabHandInst:IsA("BasePart") or grabHandInst:GetAttribute("LimbSevered") == true then
		grabHandInst = rescuerChar:FindFirstChild("LeftHand")
	end
	local grabHand: BasePart = if grabHandInst and grabHandInst:IsA("BasePart") and grabHandInst:GetAttribute("LimbSevered") ~= true
		then grabHandInst
		else rescuerTorso

	local saved: { [BasePart]: string } = {}
	assignGroup(rescuerChar, CARRIER_GROUP, saved)
	assignGroup(victim, CARRIED_GROUP, saved)

	-- Apply full normal human body weight & grounded drag friction on victim limbs (restored on drop)
	local savedPhys: { [BasePart]: PhysicalProperties? } = {}
	for _, desc in victim:GetDescendants() do
		if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
			savedPhys[desc] = desc.CustomPhysicalProperties
			desc.CustomPhysicalProperties = DRAG_VICTIM_PHYS
		end
	end

	-- Put victim in FullRagdoll and orient supine facing backward (head/collar at carrier's hand, face/chest looking backward & up, legs trailing behind)
	RagdollRigSetup.SetCharacterMode(victim, "FullRagdoll")
	local vRight = Vector3.new(-1.0, 0.0, 0.0)
	local vUp = Vector3.new(0.0, 0.55, -0.835).Unit
	local vBack = vRight:Cross(vUp).Unit
	local dragOrientLocal = CFrame.fromMatrix(Vector3.zero, vRight, vUp, vBack)
	local dragOrientWorld = rescuerRoot.CFrame.Rotation * dragOrientLocal

	local handAnchorPos = grabHand.Position
	local collarOffsetWorld = dragOrientWorld:VectorToWorldSpace(Vector3.new(0, victimTorso.Size.Y * 0.46, 0))
	local targetTorsoPos = handAnchorPos - collarOffsetWorld
	victim:PivotTo(CFrame.new(targetTorsoPos) * dragOrientWorld)
	for _, desc in victim:GetDescendants() do
		if desc:IsA("BasePart") and not desc.Anchored then
			desc.AssemblyLinearVelocity = Vector3.zero
			desc.AssemblyAngularVelocity = Vector3.zero
		end
	end

	local handAtt = Instance.new("Attachment")
	handAtt.Name = "SurvivalCarryHandPoint"
	-- Lives on the root, not the hand: arm swing would jerk the whole body. The carrier's client eases it after the hand.
	handAtt.Position = rescuerRoot.CFrame:PointToObjectSpace(
		grabHand.CFrame:PointToWorldSpace(Vector3.new(0, -grabHand.Size.Y * 0.40, 0))
	)
	handAtt.Parent = rescuerRoot

	local collarAtt = Instance.new("Attachment")
	collarAtt.Name = "SurvivalCarryCollarPoint"
	collarAtt.Position = Vector3.new(0, victimTorso.Size.Y * 0.46, 0)
	collarAtt.Parent = victimTorso

	local orientRefAtt = Instance.new("Attachment")
	orientRefAtt.Name = "SurvivalCarryOrientRef"
	orientRefAtt.CFrame = dragOrientLocal
	orientRefAtt.Parent = rescuerRoot

	-- One-way hand-to-collar AlignPosition hauls the full-weight body behind grabHand with ReactionForceEnabled=false (zero carrier spin)
	local handAlign = Instance.new("AlignPosition")
	handAlign.Name = "SurvivalCarryHandSocket"
	handAlign.Mode = Enum.PositionAlignmentMode.TwoAttachment
	handAlign.Attachment0 = collarAtt
	handAlign.Attachment1 = handAtt
	handAlign.ReactionForceEnabled = false
	handAlign.ApplyAtCenterOfMass = false
	handAlign.RigidityEnabled = false
	handAlign.MaxForce = 14000
	handAlign.MaxVelocity = 110.0
	handAlign.Responsiveness = DOWNED.CarryGripResponsiveness
	handAlign.Parent = victimTorso

	-- Gentle one-way AlignOrientation keeps full-weight dragged torso facing backward without transmitting yaw torque into carrier
	local handOrient = Instance.new("AlignOrientation")
	handOrient.Name = "SurvivalCarryOrient"
	handOrient.Mode = Enum.OrientationAlignmentMode.TwoAttachment
	handOrient.Attachment0 = collarAtt
	handOrient.Attachment1 = orientRefAtt
	handOrient.ReactionTorqueEnabled = false
	handOrient.RigidityEnabled = false
	handOrient.MaxTorque = 95.0
	handOrient.MaxAngularVelocity = 14.0
	handOrient.Responsiveness = 7.5
	handOrient.Parent = victimTorso

	-- Track active dragging arm side so ActiveRagdollController applies 80% MaxTorque while keeping the arm extended backward
	local carryArmSide = if grabHand.Name == "LeftHand"
		then "Left"
		elseif grabHand.Name == "RightHand" then "Right"
		else ""
	local instances: { Instance } = { handAtt, collarAtt, orientRefAtt, handAlign, handOrient }

	-- Hand physics ownership temporarily to the carrier so the hand tether simulates at 60 FPS with zero lag
	setVictimNetworkOwner(victim, rescuer)

	local prevSpeed = if humanoid.WalkSpeed >= 4.0 then humanoid.WalkSpeed else 16.0
	humanoid.WalkSpeed = DOWNED.CarryWalkSpeed
	local appliedCarrySpeed = humanoid.WalkSpeed

	local session: CarrySession = {
		Rescuer = rescuer,
		RescuerChar = rescuerChar,
		Victim = victim,
		Instances = instances,
		SavedGroups = saved,
		SavedPhysProps = savedPhys,
		PrevWalkSpeed = prevSpeed,
		AppliedWalkSpeed = appliedCarrySpeed,
	}
	state.CarriesByRescuer[rescuer] = session
	state.CarriedVictims[victim] = session

	rescuerChar:SetAttribute(ATTR.IsCarrying, true)
	rescuerChar:SetAttribute(ATTR.CarryingTargetName, helpers.displayName(victim))
	rescuerChar:SetAttribute(ATTR.CarryArmSide, carryArmSide)
	victim:SetAttribute(ATTR.BeingCarriedBy, rescuer.Name)
	victim:SetAttribute(ATTR.DownedLockOwner, tostring(rescuer.UserId))

	helpers.toast(rescuer, "Info", string.format("Dragging %s by hand. Press B to drop.", helpers.displayName(victim)))
	helpers.toast(Players:GetPlayerFromCharacter(victim), "Info", string.format("%s is dragging you.", rescuer.DisplayName))
end

local function braceLegRegionForWalk(victim: Model, partNames: { string }, region: "LeftLeg" | "RightLeg")
	local maxNeeded = 0.0
	for _, partName in partNames do
		local part = victim:FindFirstChild(partName)
		if part and part:IsA("BasePart") and part:GetAttribute("LimbSevered") ~= true then
			local hp = part:GetAttribute("LimbHealth")
			local maxHp = part:GetAttribute("LimbMaxHealth")
			if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0.0 then
				local targetHp = maxHp * REVIVE_LEG_BRACE_MIN_RATIO
				if hp < targetHp then
					maxNeeded = math.max(maxNeeded, targetHp - hp)
				end
			end
		end
	end
	if maxNeeded > 0.01 then
		LimbHealthService.HealLimbRegion(victim, region, maxNeeded)
	end
end

local function doRevive(actor: Player, victim: Model)
	-- Hybrid Auto-Stitch: if any of victim's severed limbs lie within <= 8 studs on the floor, reattach them during Revive
	local stitched = LimbReattachService.AutoStitchNearbyLimbs(actor, victim)

	LimbHealthService.StopBleeding(victim)
	local target = LimbConfig.MaxVitality * DOWNED.ReviveVitalityRatio
	local missing = math.max(target - LimbHealthService.GetVitality(victim), 1.0)
	LimbHealthService.HealVitality(victim, missing, true)
	braceLegRegionForWalk(victim, LimbConfig.LeftLegNames, "LeftLeg")
	braceLegRegionForWalk(victim, LimbConfig.RightLegNames, "RightLeg")
	if victim:GetAttribute("ActiveRagdollMode") ~= "ActiveWalk" then
		RagdollRigSetup.SetCharacterMode(victim, "ActiveWalk")
	end
	MasteryService.AddXp(actor, "Medic", DOWNED.ReviveMedicXp)
	actor:SetAttribute(ATTR.LastReviveGivenAt, Workspace:GetServerTimeNow())
	local medBonuses = MasteryService.GetBonuses(actor)
	if medBonuses.AdrenalineTriage then
		if actor.Character then
			local curS = actor.Character:GetAttribute(ATTR.DuelStamina)
			if typeof(curS) == "number" then
				actor.Character:SetAttribute(ATTR.DuelStamina, math.min(120, curS + 35))
			end
		end
		local vS = victim:GetAttribute(ATTR.DuelStamina)
		if typeof(vS) == "number" then
			victim:SetAttribute(ATTR.DuelStamina, math.min(120, vS + 35))
		end
	end
	if state.Remotes then
		state.Remotes.DownedInteract:FireAllClients("Revived", victim, actor.Character)
	end
	if #stitched > 0 then
		local listText = table.concat(stitched, ", ")
		helpers.toast(actor, "Medical", string.format("Revived %s and reattached %s (35%% HP).", helpers.displayName(victim), listText))
		helpers.toast(
			Players:GetPlayerFromCharacter(victim),
			"Medical",
			string.format("%s revived you and reattached your %s.", actor.DisplayName, listText)
		)
	else
		helpers.toast(actor, "Medical", string.format("You revived %s.", helpers.displayName(victim)))
		helpers.toast(Players:GetPlayerFromCharacter(victim), "Medical", string.format("%s revived you.", actor.DisplayName))
	end
end

local function doRob(actor: Player, actorChar: Model, victim: Model, session: DownedSession)
	if helpers.isShelterProtected(actor, actorChar, victim) then
		helpers.toast(actor, "Info", "In Safe Shelter you can only rob an Outlaw.")
		return
	end
	if session.Robbed then
		helpers.toast(actor, "Info", "This target was already robbed.")
		return
	end
	session.Robbed = true
	victim:SetAttribute(ATTR.DownedRobbed, true)

	local victimPlayer = Players:GetPlayerFromCharacter(victim)
	local stolen: number
	local stolenAmmo = 0
	local stolenAmmoLabel = ""
	if victimPlayer then
		stolen = BountyCrimeService.StealGold(actor, victimPlayer)
		local amt, aType = BackpackService.StealReserveAmmoFraction(actor, victimPlayer, CrimeConfig.RobberyStealFraction)
		stolenAmmo = amt
		stolenAmmoLabel = aType
	else
		stolen = CrimeConfig.RobberyMinGold
		BountyCrimeService.AddGold(actor, stolen)
		local giveShell = math.random() < 0.25
		local aType = if giveShell then "Shell" else "Light"
		local rawGive = if giveShell then 2 else math.random(4, 7)
		stolenAmmo = BackpackService.AddReserveAmmo(actor, aType, rawGive)
		stolenAmmoLabel = aType
		if victim:GetAttribute("BanditScavenger") == true then
			BackpackService.AddMaterial(actor, "ScrapReceiver_T1", 1)
		end
	end
	BountyCrimeService.RecordCrimeAction(actor, victim, "Robbery")
	if state.Remotes then
		state.Remotes.DownedInteract:FireAllClients("Robbed", victim, actor.Character)
	end
	local ammoSuffix = if stolenAmmo > 0 then string.format(" | +%d %s Ammo", stolenAmmo, stolenAmmoLabel) else ""
	local salvageSuffix = if not victimPlayer and victim:GetAttribute("BanditScavenger") == true
		then " | +1 Scrap Receiver"
		else ""
	helpers.toast(actor, "Crime", string.format("You robbed %s: +%d Gold%s%s.", helpers.displayName(victim), stolen, ammoSuffix, salvageSuffix))
	if victimPlayer then
		local victimAmmoSuffix = if stolenAmmo > 0 then string.format(" | -%d %s Ammo", stolenAmmo, stolenAmmoLabel) else ""
		helpers.toast(victimPlayer, "Danger", string.format("%s robbed you: -%d Gold%s.", actor.DisplayName, stolen, victimAmmoSuffix))
	end
end


	return {
		ensureCollisionGroups = ensureCollisionGroups,
		setDownedActionTarget = setDownedActionTarget,
		clearActorHold = clearActorHold,
		endCarry = endCarry,
		startCarry = startCarry,
		doRevive = doRevive,
		doRob = doRob,
	}
end
