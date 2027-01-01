--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local LimbConfig = require(script.Parent:WaitForChild("LimbConfig"))
local LimbTypes = require(script.Parent:WaitForChild("LimbTypes"))
local RagdollConfig = require(script.Parent:WaitForChild("RagdollConfig"))
local PartyConfig = require(script.Parent:WaitForChild("survival"):WaitForChild("PartyConfig"))

local PARTY_ID_ATTR = PartyConfig.PartyIdAttribute
local LEGACY_PARTY_ID_ATTR = "SurvivalPartyId"

local RigUtils = {}

function RigUtils.GetCharacterPartyId(character: Model?): string?
	if not character then
		return nil
	end
	local plr = Players:GetPlayerFromCharacter(character)
	local raw = if plr then plr:GetAttribute(PARTY_ID_ATTR) else nil
	if typeof(raw) ~= "string" or raw == "" then
		raw = character:GetAttribute(PARTY_ID_ATTR)
	end
	if typeof(raw) ~= "string" or raw == "" then
		raw = if plr then plr:GetAttribute(LEGACY_PARTY_ID_ATTR) else nil
	end
	if typeof(raw) ~= "string" or raw == "" then
		raw = character:GetAttribute(LEGACY_PARTY_ID_ATTR)
	end
	if typeof(raw) == "string" and raw ~= "" then
		return raw
	end
	return nil
end

function RigUtils.AreInSameParty(charA: Model?, charB: Model?): boolean
	if not charA or not charB or charA == charB then
		return false
	end
	local partyA = RigUtils.GetCharacterPartyId(charA)
	if not partyA then
		return false
	end
	return RigUtils.GetCharacterPartyId(charB) == partyA
end

function RigUtils.AreInSameDuelRing(charA: Model?, charB: Model?): boolean
	if not charA or not charB or charA == charB then
		return false
	end
	local ringA = charA:GetAttribute("InDuelRingId")
	local ringB = charB:GetAttribute("InDuelRingId")
	return typeof(ringA) == "string" and ringA ~= "" and ringA == ringB
end

-- Appends same-party teammate rigs so firearm hitscan & sniper rangefinder pierce cleanly past squadmates
function RigUtils.AppendPartyCharactersToIgnore(shooterChar: Model?, ignoreList: { Instance })
	local myParty = RigUtils.GetCharacterPartyId(shooterChar)
	if not myParty then
		return
	end
	for _, plr in Players:GetPlayers() do
		local c = plr.Character
		if c and c ~= shooterChar and RigUtils.GetCharacterPartyId(c) == myParty and not RigUtils.AreInSameDuelRing(shooterChar, c) then
			if not table.find(ignoreList, c) then
				table.insert(ignoreList, c)
			end
		end
	end
	for _, tagged in CollectionService:GetTagged("ShdSyntheticPartyRig") do
		if tagged:IsA("Model") and tagged ~= shooterChar and tagged:GetAttribute(PARTY_ID_ATTR) == myParty then
			if not table.find(ignoreList, tagged) then
				table.insert(ignoreList, tagged)
			end
		end
	end
end

function RigUtils.WaitForWorkspaceParent(character: Model, timeout: number): boolean
	if character:IsDescendantOf(Workspace) then
		return true
	end

	local deadline = os.clock() + timeout
	while character.Parent ~= nil and not character:IsDescendantOf(Workspace) do
		if os.clock() >= deadline then
			return false
		end
		character.AncestryChanged:Wait()
	end

	return character:IsDescendantOf(Workspace)
end

function RigUtils.HasNoCollisionPair(container: Instance, partA: BasePart, partB: BasePart): boolean
	for _, descendant in container:GetDescendants() do
		if descendant:IsA("NoCollisionConstraint") then
			local p0 = descendant.Part0
			local p1 = descendant.Part1
			if (p0 == partA and p1 == partB) or (p0 == partB and p1 == partA) then
				return true
			end
		end
	end
	return false
end

function RigUtils.EnsureNoCollisionPair(
	container: Instance,
	partA: BasePart,
	partB: BasePart,
	constraintName: string,
	createdOut: { NoCollisionConstraint }?
): NoCollisionConstraint?
	if partA == partB or RigUtils.HasNoCollisionPair(container, partA, partB) then
		return nil
	end

	local noCollide = Instance.new("NoCollisionConstraint")
	noCollide.Name = constraintName
	noCollide.Part0 = partA
	noCollide.Part1 = partB
	noCollide.Enabled = true
	noCollide.Parent = partB

	if createdOut then
		table.insert(createdOut, noCollide)
	end
	return noCollide
end

function RigUtils.EnsureCharacterNoCollisions(
	character: Model,
	hrp: BasePart,
	lowerTorso: BasePart,
	nameSuffix: string,
	createdOut: { NoCollisionConstraint }?
)
	RigUtils.EnsureNoCollisionPair(character, hrp, lowerTorso, RagdollConfig.NoCollideName .. nameSuffix, createdOut)

	-- Exclude HRP against every dynamic body part so limbs never rocket against HRP physics collider
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and child ~= hrp and child ~= lowerTorso then
			RigUtils.EnsureNoCollisionPair(
				character,
				hrp,
				child,
				"AJU_HRP_" .. child.Name .. "_NoCollide" .. nameSuffix,
				createdOut
			)
		end
	end

	local upperTorso = character:FindFirstChild("UpperTorso")
	local hasUpperTorso = upperTorso ~= nil and upperTorso:IsA("BasePart")

	for _, legNames in { LimbConfig.LeftLegNames, LimbConfig.RightLegNames } do
		for _, legName in legNames do
			local legPart = character:FindFirstChild(legName)
			if legPart and legPart:IsA("BasePart") then
				RigUtils.EnsureNoCollisionPair(
					character,
					lowerTorso,
					legPart,
					"AJU_Pelvis_" .. legName .. "_NoCollide" .. nameSuffix,
					createdOut
				)
				if hasUpperTorso then
					RigUtils.EnsureNoCollisionPair(
						character,
						upperTorso :: BasePart,
						legPart,
						"AJU_Chest_" .. legName .. "_NoCollide" .. nameSuffix,
						createdOut
					)
				end
			end
		end
	end

	for idx = 1, #LimbConfig.LeftLegNames do
		local leftPart = character:FindFirstChild(LimbConfig.LeftLegNames[idx])
		local rightPart = character:FindFirstChild(LimbConfig.RightLegNames[idx])
		if leftPart and leftPart:IsA("BasePart") and rightPart and rightPart:IsA("BasePart") then
			RigUtils.EnsureNoCollisionPair(
				character,
				leftPart,
				rightPart,
				"AJU_LegsPair_" .. tostring(idx) .. "_NoCollide" .. nameSuffix,
				createdOut
			)
		end
	end
end

function RigUtils.RaycastLimbTarget(
	origin: Vector3,
	direction: Vector3,
	ignoreInstances: { Instance }
): (RaycastResult?, Model?, LimbTypes.LimbName?)
	local totalLen = direction.Magnitude
	if totalLen < 1e-4 then
		return nil, nil, nil
	end

	local dirUnit = direction / totalLen
	local endPoint = origin + direction
	local excludes = table.clone(ignoreInstances)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excludes
	rayParams.IgnoreWater = true

	local currentOrigin = origin
	for _ = 1, 12 do
		local remainingVec = endPoint - currentOrigin
		if remainingVec.Magnitude <= 0.02 then
			break
		end

		local result = Workspace:Raycast(currentOrigin, remainingVec, rayParams)
		if not result then
			return nil, nil, nil
		end

		local hitInst = result.Instance
		local accessory = hitInst:FindFirstAncestorWhichIsA("Accessory")
		local tool = hitInst:FindFirstAncestorWhichIsA("Tool")
		if hitInst.Name == "AJU_SmoothCameraAnchor" or hitInst.Name == "HumanoidRootPart" or accessory or tool then
			-- Pierce cleanly past HRP capsules, hair/cosmetic accessories, and held tools to hit real R15 limbs
			table.insert(excludes, accessory or tool or hitInst)
			rayParams.FilterDescendantsInstances = excludes
			currentOrigin = result.Position + dirUnit * 0.02
			continue
		end

		local model = hitInst:FindFirstAncestorWhichIsA("Model")
		local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
		if model and humanoid then
			if LimbConfig.IsValidLimbName(hitInst.Name) then
				return result, model, hitInst.Name :: LimbTypes.LimbName
			end
			if not hitInst.CanCollide then
				table.insert(excludes, hitInst)
				rayParams.FilterDescendantsInstances = excludes
				currentOrigin = result.Position + dirUnit * 0.02
				continue
			end
		end

		return result, nil, nil
	end

	return nil, nil, nil
end

export type CombatTargetKind = "Humanoid" | "Monster"

-- Unified combat raycast returning Humanoid R15 limbs OR Monster component/body parts without breaking RaycastLimbTarget callers
function RigUtils.RaycastCombatTarget(
	origin: Vector3,
	direction: Vector3,
	ignoreInstances: { Instance }
): (RaycastResult?, CombatTargetKind?, Model?, BasePart?, LimbTypes.LimbName?)
	local totalLen = direction.Magnitude
	if totalLen < 1e-4 then
		return nil, nil, nil, nil, nil
	end

	local dirUnit = direction / totalLen
	local endPoint = origin + direction
	local excludes = table.clone(ignoreInstances)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excludes
	rayParams.IgnoreWater = true

	local currentOrigin = origin
	for _ = 1, 14 do
		local remainingVec = endPoint - currentOrigin
		if remainingVec.Magnitude <= 0.02 then
			break
		end

		local result = Workspace:Raycast(currentOrigin, remainingVec, rayParams)
		if not result then
			return nil, nil, nil, nil, nil
		end

		local hitInst = result.Instance
		local accessory = hitInst:FindFirstAncestorWhichIsA("Accessory")
		local tool = hitInst:FindFirstAncestorWhichIsA("Tool")
		if hitInst.Name == "AJU_SmoothCameraAnchor" or hitInst.Name == "HumanoidRootPart" or accessory or tool then
			table.insert(excludes, accessory or tool or hitInst)
			rayParams.FilterDescendantsInstances = excludes
			currentOrigin = result.Position + dirUnit * 0.02
			continue
		end

		local model = hitInst:FindFirstAncestorWhichIsA("Model")
		if model and model:GetAttribute("IsMonster") == true then
			if hitInst:IsA("BasePart") then
				local isBroken = hitInst:GetAttribute("MonsterComponentBroken") == true
				if isBroken or hitInst.Transparency >= 0.95 then
					table.insert(excludes, hitInst)
					rayParams.FilterDescendantsInstances = excludes
					currentOrigin = result.Position + dirUnit * 0.02
					continue
				end
				return result, "Monster", model, hitInst, nil
			end
		end

		local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
		if model and humanoid then
			if LimbConfig.IsValidLimbName(hitInst.Name) and hitInst:IsA("BasePart") then
				return result, "Humanoid", model, hitInst, hitInst.Name :: LimbTypes.LimbName
			end
			if hitInst:IsA("BasePart") and not hitInst.CanCollide then
				table.insert(excludes, hitInst)
				rayParams.FilterDescendantsInstances = excludes
				currentOrigin = result.Position + dirUnit * 0.02
				continue
			end
		end

		local hitPart = if hitInst:IsA("BasePart") then hitInst else nil
		return result, nil, nil, hitPart, nil
	end

	return nil, nil, nil, nil, nil
end

return table.freeze(RigUtils)
