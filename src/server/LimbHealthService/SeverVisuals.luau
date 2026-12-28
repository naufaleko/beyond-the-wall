--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local RagdollRigSetup = require(script.Parent.Parent:WaitForChild("RagdollRigSetup"))
local Types = require(script.Parent.Types)

local SURVIVAL_ATTR = SurvivalTypes.Attributes

type LimbName = Types.LimbName
type TraumaState = Types.TraumaState
type SavedDecalState = Types.SavedDecalState
type SavedAccessoryPart = Types.SavedAccessoryPart
type SavedLimbVisual = Types.SavedLimbVisual
type ServiceState = Types.ServiceState

return function(state: ServiceState)
local function findAccessoriesForSeveredLimb(character: Model, targetPart: BasePart): ({ BasePart }, { BasePart })
	local directHandles: { BasePart } = {}
	local layeredHideOnly: { BasePart } = {}
	local targetName = targetPart.Name

	local isLeftLeg = targetName == "LeftUpperLeg" or targetName == "LeftLowerLeg" or targetName == "LeftFoot"
	local isRightLeg = targetName == "RightUpperLeg" or targetName == "RightLowerLeg" or targetName == "RightFoot"
	local isPantsLimb = targetName == "LeftUpperLeg"
		or targetName == "LeftLowerLeg"
		or targetName == "RightUpperLeg"
		or targetName == "RightLowerLeg"
	local isArm = targetName == "LeftUpperArm"
		or targetName == "LeftLowerArm"
		or targetName == "LeftHand"
		or targetName == "RightUpperArm"
		or targetName == "RightLowerArm"
		or targetName == "RightHand"

	for _, child in character:GetChildren() do
		if not child:IsA("Accessory") then
			continue
		end
		local handle = child:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") then
			continue
		end

		local accType = child.AccessoryType
		local hasWrapLayer = handle:FindFirstChildOfClass("WrapLayer") ~= nil

		-- Match side-specific 3D shoes directly to the severed foot/leg
		if (isLeftLeg and accType == Enum.AccessoryType.LeftShoe) or (isRightLeg and accType == Enum.AccessoryType.RightShoe) then
			table.insert(directHandles, handle)
			continue
		end

		-- Hide 3D layered pants/shorts/skirts (and UGC Unknown-type leg wraps) when a leg severs
		local lowerName = string.lower(child.Name)
		local isUgcLegWrap = hasWrapLayer
			and accType == Enum.AccessoryType.Unknown
			and (
				string.find(lowerName, "pant") ~= nil
				or string.find(lowerName, "jean") ~= nil
				or string.find(lowerName, "short") ~= nil
				or string.find(lowerName, "trouser") ~= nil
				or string.find(lowerName, "leg") ~= nil
				or string.find(lowerName, "shoe") ~= nil
				or string.find(lowerName, "boot") ~= nil
			)
		if
			hasWrapLayer
			and isPantsLimb
			and (
				accType == Enum.AccessoryType.Pants
				or accType == Enum.AccessoryType.Shorts
				or accType == Enum.AccessoryType.DressSkirt
				or isUgcLegWrap
			)
		then
			table.insert(layeredHideOnly, handle)
			continue
		end

		-- Hide 3D layered sleeves/jackets when an arm severs so 3D sleeves never float over a missing arm
		if
			hasWrapLayer
			and isArm
			and (
				accType == Enum.AccessoryType.Jacket
				or accType == Enum.AccessoryType.Sweater
				or accType == Enum.AccessoryType.Shirt
				or accType == Enum.AccessoryType.TShirt
			)
		then
			table.insert(layeredHideOnly, handle)
			continue
		end

		local attachedToTarget = false
		for _, desc in handle:GetDescendants() do
			if desc:IsA("JointInstance") then
				if desc.Part0 == targetPart or desc.Part1 == targetPart then
					attachedToTarget = true
					break
				end
			elseif desc:IsA("RigidConstraint") then
				local a0 = desc.Attachment0
				local a1 = desc.Attachment1
				if (a0 and a0.Parent == targetPart) or (a1 and a1.Parent == targetPart) then
					attachedToTarget = true
					break
				end
			end
		end
		if attachedToTarget then
			table.insert(directHandles, handle)
		end
	end

	return directHandles, layeredHideOnly
end

local function stripCloneRigComponents(clone: BasePart)
	for _, desc in clone:GetDescendants() do
		if
			desc:IsA("JointInstance")
			or desc:IsA("Constraint")
			or desc:IsA("Attachment")
			or desc:IsA("NoCollisionConstraint")
			or desc:IsA("BaseScript")
			or desc:IsA("Sound")
		then
			desc:Destroy()
		end
	end
end

type SeveredCloneEntry = Types.SeveredCloneEntry

local function buildOrientedAttachmentCFrame(localPos: Vector3, localOutward: Vector3): CFrame
	local dir = if localOutward.Magnitude > 1e-3 then localOutward.Unit else Vector3.new(0, -1, 0)
	local upRef = if math.abs(dir.Y) > 0.96 then Vector3.new(1, 0, 0) else Vector3.yAxis
	return CFrame.lookAt(localPos, localPos + dir, upRef)
end

local function addRedSmokeEmitter(host: Instance, smokeRate: number, smokeBurst: number): ParticleEmitter
	local redSmoke = Instance.new("ParticleEmitter")
	redSmoke.Name = "SeverRedSmoke"
	redSmoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	redSmoke.EmissionDirection = Enum.NormalId.Front
	redSmoke.Color = ColorSequence.new(Color3.fromRGB(142, 14, 18), Color3.fromRGB(62, 6, 10))
	redSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.5, 0.72),
		NumberSequenceKeypoint.new(1, 1.18),
	})
	redSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.48),
		NumberSequenceKeypoint.new(0.65, 0.72),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	redSmoke.Lifetime = NumberRange.new(0.42, 0.88)
	redSmoke.Speed = NumberRange.new(1.0, 3.6)
	redSmoke.Drag = 4.5
	redSmoke.SpreadAngle = Vector2.new(58, 58)
	redSmoke.Rotation = NumberRange.new(0, 360)
	redSmoke.RotSpeed = NumberRange.new(-55, 55)
	redSmoke.Acceleration = Vector3.new(0, 1.2, 0)
	redSmoke.LightEmission = 0
	redSmoke.LightInfluence = 0.75
	redSmoke.Rate = smokeRate
	redSmoke.Parent = host
	if smokeBurst > 0 then
		redSmoke:Emit(smokeBurst)
	end
	return redSmoke
end

local function stopWoundEffectRates(character: Model)
	local list = state.WoundEffectsByCharacter[character]
	if not list then
		return
	end
	for _, att in list do
		if att.Parent then
			att:SetAttribute("BloodCubeActive", false)
			for _, child in att:GetChildren() do
				if child:IsA("ParticleEmitter") then
					child.Rate = 0
				end
			end
		end
	end
end

-- Bandaging also has to quiet sever-socket sprays, not just bullet wounds, or a clotted stump keeps pouring cubes
local function stopStumpEffectRates(character: Model)
	local list = state.StumpsByCharacter[character]
	if not list then
		return
	end
	for _, inst in list do
		if inst.Parent and inst:IsA("Attachment") then
			inst:SetAttribute("BloodCubeActive", false)
			for _, child in inst:GetChildren() do
				if child:IsA("ParticleEmitter") then
					child.Rate = 0
				end
			end
		end
	end
end

local function clearWoundEffects(character: Model)
	local list = state.WoundEffectsByCharacter[character]
	if not list then
		return
	end
	for _, att in list do
		if att.Parent then
			att:Destroy()
		end
	end
	state.WoundEffectsByCharacter[character] = nil
end

local function attachBulletWoundBleed(
	character: Model,
	limbName: LimbName,
	localOffset: Vector3,
	localNormal: Vector3,
	keepPouring: boolean
)
	local hitInst = character:FindFirstChild(limbName)
	if not hitInst or not hitInst:IsA("BasePart") or hitInst:GetAttribute("LimbSevered") == true then
		return
	end
	local hitPart = hitInst :: BasePart

	local list = state.WoundEffectsByCharacter[character]
	if not list then
		list = {}
		state.WoundEffectsByCharacter[character] = list
	end

	-- Cap active bullet-wound attachments per character so rapid SMG sprays stay lightweight
	while #list >= 5 do
		local oldest = table.remove(list, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end

	local clampedOffset = Vector3.new(
		math.clamp(localOffset.X, -hitPart.Size.X * 0.52, hitPart.Size.X * 0.52),
		math.clamp(localOffset.Y, -hitPart.Size.Y * 0.52, hitPart.Size.Y * 0.52),
		math.clamp(localOffset.Z, -hitPart.Size.Z * 0.52, hitPart.Size.Z * 0.52)
	)
	local outDir = if localNormal.Magnitude > 0.05 then localNormal.Unit else Vector3.new(0, 0, -1)

	local woundAtt = Instance.new("Attachment")
	woundAtt.Name = "WoundBloodEffect_" .. limbName
	woundAtt.CFrame = buildOrientedAttachmentCFrame(clampedOffset, outDir)
	-- Attributes drive local client tiny-cube spray (BloodCubeFx) with zero per-cube server replication cost
	woundAtt:SetAttribute("BloodCubeBurst", 8)
	woundAtt:SetAttribute("BloodCubeActive", keepPouring)
	woundAtt:SetAttribute("BloodCubeMode", "Wound")
	woundAtt.Parent = hitPart

	local redSmoke = addRedSmokeEmitter(woundAtt, if keepPouring then 2 else 0, 5)
	if keepPouring then
		task.delay(4.0, function()
			if woundAtt.Parent then
				redSmoke.Rate = 0
			end
		end)
	end

	table.insert(list, woundAtt)
end

local function attachSeverStump(character: Model, severedRootPart: BasePart)
	-- Locate the AnimationConstraint connecting severedRootPart to its intact parent part (e.g. UpperTorso / LowerTorso)
	local parentPart: BasePart? = nil
	local socketCF: CFrame? = nil
	for _, child in severedRootPart:GetChildren() do
		if child:IsA("AnimationConstraint") and child.Attachment0 and child.Attachment0.Parent and child.Attachment0.Parent:IsA("BasePart") then
			parentPart = child.Attachment0.Parent :: BasePart
			socketCF = child.Attachment0.WorldCFrame
			break
		end
	end
	if not parentPart or not socketCF or parentPart:GetAttribute("LimbSevered") == true then
		return
	end

	local stumpList = state.StumpsByCharacter[character]
	if not stumpList then
		stumpList = {}
		state.StumpsByCharacter[character] = stumpList
	end

	-- Orient Front outward from the joint socket toward where the severed limb was so red smoke + blood cubes spray OUT
	local worldOutward = severedRootPart.Position - socketCF.Position
	local localPos = parentPart.CFrame:PointToObjectSpace(socketCF.Position)
	local localOutward = if worldOutward.Magnitude > 0.05
		then parentPart.CFrame:VectorToObjectSpace(worldOutward.Unit)
		else Vector3.new(0, -1, 0)

	local socketAtt = Instance.new("Attachment")
	socketAtt.Name = "SeverEffectSocket_" .. severedRootPart.Name
	socketAtt.CFrame = buildOrientedAttachmentCFrame(localPos, localOutward)
	socketAtt:SetAttribute("BloodCubeBurst", 22)
	socketAtt:SetAttribute("BloodCubeActive", true)
	socketAtt:SetAttribute("BloodCubeMode", "Sever")
	socketAtt.Parent = parentPart

	local redSmoke = addRedSmokeEmitter(socketAtt, 6, 14)
	task.delay(10.0, function()
		if socketAtt.Parent and socketAtt:GetAttribute("BloodCubeActive") ~= false then
			redSmoke.Rate = 1
		end
	end)

	table.insert(stumpList, socketAtt)
end

local DAMAGED_BLOOD_TINT = Color3.fromRGB(112, 18, 22)

local function tintDamagedColor(base: Color3, alpha: number): Color3
	return base:Lerp(DAMAGED_BLOOD_TINT, alpha)
end

local function attachFlushDamagedFleshFinish(limbPart: BasePart, capOutY: number)
	local sx, sy, sz = limbPart.Size.X, limbPart.Size.Y, limbPart.Size.Z
	local cutY = capOutY * (sy * 0.5 - 0.015)

	-- Paper-thin flush raw-flesh slice matching the exact limb cross-section (no protruding ball/bone)
	local outerSlice = Instance.new("Part")
	outerSlice.Name = "SeverFleshSlice"
	outerSlice.Size = Vector3.new(sx * 0.94, 0.04, sz * 0.94)
	outerSlice.Color = Color3.fromRGB(98, 10, 14)
	outerSlice.Material = Enum.Material.Pebble
	outerSlice.Anchored = false
	outerSlice.CanCollide = false
	outerSlice.CanQuery = false
	outerSlice.CanTouch = false
	outerSlice.Massless = true
	outerSlice.CastShadow = false
	outerSlice.CFrame = limbPart.CFrame * CFrame.new(0, cutY, 0)
	outerSlice.Parent = limbPart

	local wOuter = Instance.new("WeldConstraint")
	wOuter.Part0 = limbPart
	wOuter.Part1 = outerSlice
	wOuter.Parent = outerSlice

	local innerTissue = Instance.new("Part")
	innerTissue.Name = "SeverInnerTissue"
	innerTissue.Size = Vector3.new(sx * 0.58, 0.045, sz * 0.58)
	innerTissue.Color = Color3.fromRGB(142, 22, 26)
	innerTissue.Material = Enum.Material.Granite
	innerTissue.Anchored = false
	innerTissue.CanCollide = false
	innerTissue.CanQuery = false
	innerTissue.CanTouch = false
	innerTissue.Massless = true
	innerTissue.CastShadow = false
	innerTissue.CFrame = limbPart.CFrame * CFrame.new(0, cutY + capOutY * 0.006, 0)
	innerTissue.Parent = limbPart

	local wInner = Instance.new("WeldConstraint")
	wInner.Part0 = limbPart
	wInner.Part1 = innerTissue
	wInner.Parent = innerTissue

	-- Flush wet crimson blood-stain patches wrapping the torn sides near the severed end
	local bandY = capOutY * (sy * 0.30)
	local sideSpecs: { { Offset: Vector3, Size: Vector3 } } = {
		{
			Offset = Vector3.new(0, bandY, -sz * 0.502),
			Size = Vector3.new(sx * 0.78, sy * 0.34, 0.02),
		},
		{
			Offset = Vector3.new(0, bandY * 0.88, sz * 0.502),
			Size = Vector3.new(sx * 0.70, sy * 0.30, 0.02),
		},
		{
			Offset = Vector3.new(sx * 0.502, bandY * 0.92, 0),
			Size = Vector3.new(0.02, sy * 0.32, sz * 0.72),
		},
		{
			Offset = Vector3.new(-sx * 0.502, bandY * 0.82, 0),
			Size = Vector3.new(0.02, sy * 0.28, sz * 0.68),
		},
	}

	for idx, spec in sideSpecs do
		local stain = Instance.new("Part")
		stain.Name = "SeverBloodStain_" .. tostring(idx)
		stain.Size = spec.Size
		stain.Color = if idx % 2 == 0 then Color3.fromRGB(108, 8, 12) else Color3.fromRGB(134, 14, 18)
		stain.Material = Enum.Material.Granite
		stain.Reflectance = 0
		stain.Transparency = 0.14
		stain.Anchored = false
		stain.CanCollide = false
		stain.CanQuery = false
		stain.CanTouch = false
		stain.Massless = true
		stain.CastShadow = false
		stain.CFrame = limbPart.CFrame * CFrame.new(spec.Offset)
		stain.Parent = limbPart

		local wStain = Instance.new("WeldConstraint")
		wStain.Part0 = limbPart
		wStain.Part1 = stain
		wStain.Parent = stain
	end
end

-- Spawn one cohesive articulated limb assembly with blood-stained damaged finish + character appearance
local function spawnWeldedSeveredChain(
	character: Model,
	entries: { SeveredCloneEntry },
	launchDir: Vector3,
	throwSpeed: number
)
	if #entries == 0 then
		return
	end
	local folder = state.GetOrCreateDebrisFolder()
	local assemblyModel = Instance.new("Model")
	assemblyModel.Name = "SeveredChain_" .. entries[1].SourcePart.Name

	-- Clone character appearance objects + bruise/blood-tint BodyColors so severed skin visibly looks damaged
	for _, child in character:GetChildren() do
		if child:IsA("BodyColors") or child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") then
			local prevA = child.Archivable
			child.Archivable = true
			local copy = child:Clone()
			child.Archivable = prevA
			if copy then
				if copy:IsA("BodyColors") then
					copy.HeadColor3 = tintDamagedColor(copy.HeadColor3, 0.36)
					copy.LeftArmColor3 = tintDamagedColor(copy.LeftArmColor3, 0.36)
					copy.RightArmColor3 = tintDamagedColor(copy.RightArmColor3, 0.36)
					copy.LeftLegColor3 = tintDamagedColor(copy.LeftLegColor3, 0.36)
					copy.RightLegColor3 = tintDamagedColor(copy.RightLegColor3, 0.36)
				end
				copy.Parent = assemblyModel
			end
		end
	end

	local displayHum = Instance.new("Humanoid")
	displayHum.Name = "DebrisAppearanceHumanoid"
	displayHum.EvaluateStateMachine = false
	displayHum.BreakJointsOnDeath = false
	displayHum.RequiresNeck = false
	displayHum.AutoRotate = false
	displayHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	displayHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	displayHum.Parent = assemblyModel

	local rootClone: BasePart? = nil
	local prevClone: BasePart? = nil
	local clones: { BasePart } = {}

	for _, item in entries do
		local sourcePart = item.SourcePart
		local prevArch = sourcePart.Archivable
		sourcePart.Archivable = true
		local cloneInst = sourcePart:Clone()
		sourcePart.Archivable = prevArch
		if not cloneInst or not cloneInst:IsA("BasePart") then
			continue
		end

		-- Sample exact anatomical joint pivot before stripping constraints from the clone
		local jointWorldCF: CFrame? = nil
		for _, child in sourcePart:GetChildren() do
			if child:IsA("AnimationConstraint") and child.Attachment0 then
				jointWorldCF = child.Attachment0.WorldCFrame
				break
			end
		end

		local clone = cloneInst :: BasePart
		stripCloneRigComponents(clone)
		-- Preserve exact R15 part name while giving the severed limb a bruised, blood-stained Granite damaged finish
		clone.Name = sourcePart.Name
		clone.Color = tintDamagedColor(sourcePart.Color, 0.36)
		clone.Material = Enum.Material.Granite
		clone.Anchored = false
		clone.CanCollide = true
		clone.CanQuery = false
		clone.CanTouch = false
		clone.Massless = false
		clone.CFrame = sourcePart.CFrame
		clone.Parent = assemblyModel
		table.insert(clones, clone)

		if not rootClone then
			rootClone = clone
			-- Emit trailing red smoke + tiny blood cubes + flush raw-flesh cut face on the proximal end
			local capOutY = if sourcePart.Name == "Head" then -1 else 1
			attachFlushDamagedFleshFinish(clone, capOutY)
			local capOffsetY = capOutY * clone.Size.Y * 0.45
			local debrisAtt = Instance.new("Attachment")
			debrisAtt.Name = "SeverDebrisEffect"
			debrisAtt.CFrame = buildOrientedAttachmentCFrame(Vector3.new(0, capOffsetY, 0), Vector3.new(0, capOutY, 0))
			debrisAtt:SetAttribute("BloodCubeBurst", 12)
			debrisAtt:SetAttribute("BloodCubeActive", true)
			debrisAtt:SetAttribute("BloodCubeMode", "Debris")
			debrisAtt.Parent = clone

			local debrisSmoke = addRedSmokeEmitter(debrisAtt, 4, 10)
			task.delay(2.4, function()
				if debrisAtt.Parent then
					debrisSmoke.Rate = 0
					debrisAtt:SetAttribute("BloodCubeActive", false)
				end
			end)
		elseif prevClone then
			-- Connect adjacent severed segments with an articulated BallSocketConstraint so knees/ankles/elbows bend naturally
			local pivotCF = jointWorldCF or CFrame.new((prevClone.Position + clone.Position) * 0.5)
			local att0 = Instance.new("Attachment")
			att0.Name = "DebrisJoint0"
			att0.CFrame = prevClone.CFrame:ToObjectSpace(pivotCF)
			att0.Parent = prevClone

			local att1 = Instance.new("Attachment")
			att1.Name = "DebrisJoint1"
			att1.CFrame = clone.CFrame:ToObjectSpace(pivotCF)
			att1.Parent = clone

			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "DebrisRagdollJoint"
			socket.Attachment0 = att0
			socket.Attachment1 = att1
			socket.LimitsEnabled = true
			socket.UpperAngle = 60
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -20
			socket.TwistUpperAngle = 20
			socket.MaxFrictionTorque = 2.0
			socket.Parent = clone

			local noCol = Instance.new("NoCollisionConstraint")
			noCol.Part0 = prevClone
			noCol.Part1 = clone
			noCol.Parent = clone
		end

		prevClone = clone

		for _, accHandle in item.AttachedAccessories do
			local accArch = accHandle.Archivable
			accHandle.Archivable = true
			local accCloneInst = accHandle:Clone()
			accHandle.Archivable = accArch
			if accCloneInst and accCloneInst:IsA("BasePart") then
				local accClone = accCloneInst :: BasePart
				stripCloneRigComponents(accClone)
				accClone.Anchored = false
				accClone.CanCollide = false
				accClone.CanQuery = false
				accClone.CanTouch = false
				accClone.Massless = true
				accClone.CFrame = accHandle.CFrame
				accClone.Parent = clone

				local w = Instance.new("WeldConstraint")
				w.Part0 = clone
				w.Part1 = accClone
				w.Parent = accClone
			end
		end
	end

	if not rootClone then
		assemblyModel:Destroy()
		return
	end

	assemblyModel.PrimaryPart = rootClone
	assemblyModel.Parent = folder

	local scatter = Vector3.new(
		(math.random() * 2.0 - 1.0) * 5.0,
		4.5 + math.random() * 6.5,
		(math.random() * 2.0 - 1.0) * 5.0
	)
	local baseLinVel = launchDir * throwSpeed + scatter
	local baseAngVel = Vector3.new(
		(math.random() * 2.0 - 1.0) * 14.0,
		(math.random() * 2.0 - 1.0) * 14.0,
		(math.random() * 2.0 - 1.0) * 14.0
	)
	for _, seg in clones do
		seg.AssemblyLinearVelocity = baseLinVel
		seg.AssemblyAngularVelocity = baseAngVel
	end

	local rootSourceName = entries[1].SourcePart.Name
	local rootDef = LimbConfig.GetDefinition(rootSourceName)
	if rootSourceName ~= "Head" and rootDef then
		-- Tag peripheral severed limbs for Hybrid Auto-Stitch & manual retrieval/reattachment (55s lifetime while owner lives)
		local lifetime = MedicalConfig.LimbReattach.DebrisLifetimeSec
		state.SeveredPieceSeq += 1
		local ownerPlayer = Players:GetPlayerFromCharacter(character)
		local ownerName = if ownerPlayer then ownerPlayer.DisplayName else character.Name
		assemblyModel:SetAttribute(SURVIVAL_ATTR.SeveredPieceId, "LimbPiece_" .. tostring(state.SeveredPieceSeq))
		assemblyModel:SetAttribute(SURVIVAL_ATTR.SeveredPieceRegion, rootDef.Region)
		assemblyModel:SetAttribute(SURVIVAL_ATTR.SeveredPieceRootLimb, rootSourceName)
		assemblyModel:SetAttribute(SURVIVAL_ATTR.SeveredPieceOwnerName, ownerName)
		assemblyModel:SetAttribute(SURVIVAL_ATTR.SeveredPieceExpiresAt, Workspace:GetServerTimeNow() + lifetime)
		assemblyModel:SetAttribute(SURVIVAL_ATTR.SeveredPieceHeldBy, "")

		local ownerRef = Instance.new("ObjectValue")
		ownerRef.Name = "SeveredOwnerModel"
		ownerRef.Value = character
		ownerRef.Parent = assemblyModel

		local list = state.SeveredDebrisByCharacter[character]
		if not list then
			list = {}
			state.SeveredDebrisByCharacter[character] = list
		end
		table.insert(list, assemblyModel)
		Debris:AddItem(assemblyModel, lifetime)
	else
		Debris:AddItem(assemblyModel, 14.0)
	end
end

local function clearSeveredDebrisForCharacter(character: Model)
	local list = state.SeveredDebrisByCharacter[character]
	if not list then
		return
	end
	state.SeveredDebrisByCharacter[character] = nil
	for _, piece in list do
		if piece.Parent then
			piece:Destroy()
		end
	end
end

local function finalizeSeveredCorpse(character: Model)
	-- Once dead, permanently destroy severed limb parts & detached 3D layered clothing so Dead-state re-skinning can never bring them back
	local savedMap = state.SeveredByCharacter[character]
	if not savedMap then
		return
	end
	for _, saved in savedMap do
		for _, accEntry in saved.Accessories do
			if accEntry.DetachedAccessory then
				pcall(function()
					accEntry.DetachedAccessory:Destroy()
				end)
				accEntry.DetachedAccessory = nil
			elseif accEntry.Part.Parent then
				local parentAcc = accEntry.Part.Parent
				if parentAcc and parentAcc:IsA("Accessory") then
					pcall(function()
						parentAcc:Destroy()
					end)
				else
					pcall(function()
						accEntry.Part:Destroy()
					end)
				end
			end
		end
		if saved.Part.Parent then
			pcall(function()
				saved.Part:Destroy()
			end)
		end
	end
end

-- Finalize death while keeping Humanoid in Physics FullRagdoll (Health=1) so corpses never stiffen or clip before respawn
local function finalizeCharacterDeath(character: Model)
	if state.DeathNotified[character] then
		return
	end
	state.DeathNotified[character] = true

	local trauma = state.TraumaStates[character]
	if trauma then
		trauma.Vitality = 0.0
		trauma.BleedRate = 0.0
		trauma.IsBleeding = false
		trauma.IsAgonyCurl = false
		trauma.IsMortallyDying = true
		trauma.IsDead = true
		state.SyncTraumaAttributes(character, trauma)
	else
		character:SetAttribute(LimbConfig.IsDeadAttribute, true)
		character:SetAttribute(LimbConfig.IsMortallyDyingAttribute, true)
	end

	finalizeSeveredCorpse(character)
	clearSeveredDebrisForCharacter(character)
	character:SetAttribute(state.DownedStateAttribute, "None")

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		pcall(function()
			humanoid:UnequipTools()
		end)
	end

	if character.Parent then
		RagdollRigSetup.SetCharacterMode(character, "FullRagdoll")
	end

	local record = state.LastAttackers[character]
	local attacker = if record then record.Player else nil
	local attackAt = if record then record.At else 0.0
	for _, observer in state.DeathObservers do
		task.spawn(observer, character, attacker, attackAt)
	end

	-- Respawn Players via LoadCharacter after RespawnTime while their Physics ragdoll rests naturally on the ground
	local ownerPlayer = Players:GetPlayerFromCharacter(character)
	if ownerPlayer and humanoid and humanoid.Health > 0 then
		local respawnDelay = math.max(Players.RespawnTime, 3.5)
		task.delay(respawnDelay, function()
			if ownerPlayer.Parent and ownerPlayer.Character == character then
				ownerPlayer:LoadCharacter()
			end
		end)
	end
end

local function restoreSeveredLimbs(character: Model)
	local stumpList = state.StumpsByCharacter[character]
	if stumpList then
		for _, stump in stumpList do
			if stump.Parent then
				stump:Destroy()
			end
		end
		state.StumpsByCharacter[character] = nil
	end

	local savedMap = state.SeveredByCharacter[character]
	if not savedMap then
		return
	end

	for limbName, saved in savedMap do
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
	end
	state.SeveredByCharacter[character] = nil
end

	return {
		findAccessoriesForSeveredLimb = findAccessoriesForSeveredLimb,
		stripCloneRigComponents = stripCloneRigComponents,
		buildOrientedAttachmentCFrame = buildOrientedAttachmentCFrame,
		addRedSmokeEmitter = addRedSmokeEmitter,
		stopWoundEffectRates = stopWoundEffectRates,
		stopStumpEffectRates = stopStumpEffectRates,
		clearWoundEffects = clearWoundEffects,
		attachBulletWoundBleed = attachBulletWoundBleed,
		attachSeverStump = attachSeverStump,
		tintDamagedColor = tintDamagedColor,
		attachFlushDamagedFleshFinish = attachFlushDamagedFleshFinish,
		spawnWeldedSeveredChain = spawnWeldedSeveredChain,
		clearSeveredDebrisForCharacter = clearSeveredDebrisForCharacter,
		finalizeSeveredCorpse = finalizeSeveredCorpse,
		finalizeCharacterDeath = finalizeCharacterDeath,
		restoreSeveredLimbs = restoreSeveredLimbs,
	}
end
