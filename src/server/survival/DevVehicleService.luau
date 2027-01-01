--!strict

local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SoundAssets = require(Shared:WaitForChild("SoundAssets"))
local SoundVariants = require(Shared:WaitForChild("SoundVariants"))
local SurvivalShared = Shared:WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local VehicleConfig = require(SurvivalShared:WaitForChild("VehicleConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))

local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))
local PartyService = require(script.Parent:WaitForChild("PartyService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type WheelMountDef = VehicleConfig.WheelMountDef

type ActiveVehicleEntry = {
	Owner: Player,
	RootModel: Model,
	PickupModel: Model,
	TrailerModel: Model?,
	PickupChassis: BasePart,
	TrailerChassis: BasePart?,
	HitchJoint: BallSocketConstraint?,
	HitchPrompt: ProximityPrompt?,
	IsTrailerAttached: boolean,
	Seat: VehicleSeat,
	Seats: { Seat | VehicleSeat },
	SeatPrompts: { ProximityPrompt },
	AccessMode: VehicleConfig.VehicleAccessMode,
	FriendCache: { [number]: boolean },
	TrailerId: string?,
	CargoMaterials: { [string]: number },
	CargoProps: { BasePart },
	Headlights: { SpotLight },
	HeadlightParts: { BasePart },
	BrakeLightParts: { BasePart },
	Connections: { RBXScriptConnection },
}

local DevVehicleService = {}

local ATTR = VehicleConfig.Attributes
local started = false
local remotesRef: SurvivalRemoteBundle? = nil
local cargoActionRemote: RemoteEvent? = nil
local cargoSyncRemote: RemoteEvent? = nil
local lightToggleRemote: RemoteEvent? = nil
local seatActionRemote: RemoteEvent? = nil
local impactLaunchRemote: RemoteEvent? = nil
local impactReportRemote: RemoteEvent? = nil
local activeByUserId: { [number]: ActiveVehicleEntry } = {}
local activeByPickupModel: { [Model]: ActiveVehicleEntry } = {}
local activeByTrailerId: { [string]: ActiveVehicleEntry } = {}
local impactCooldowns: { [Model]: number } = {}
local runOverCooldowns: { [Model]: number } = {}

local VALID_LIMB_MULT: { [string]: number } = table.freeze({
	Head = 1.45,
	UpperTorso = 1.0,
	LowerTorso = 1.0,
	LeftUpperLeg = 1.18,
	RightUpperLeg = 1.18,
	LeftLowerLeg = 1.18,
	RightLowerLeg = 1.18,
	LeftFoot = 1.18,
	RightFoot = 1.18,
	LeftUpperArm = 0.90,
	RightUpperArm = 0.90,
	LeftLowerArm = 0.90,
	RightLowerArm = 0.90,
	LeftHand = 0.90,
	RightHand = 0.90,
})

local function playVehicleBodyThud(worldPos: Vector3, speed: number, isRunOver: boolean)
	local anchor = Instance.new("Attachment")
	anchor.Name = "VehImpactSfxAtt"
	anchor.WorldPosition = worldPos
	anchor.Parent = Workspace.Terrain

	local function emit(assetId: string?, volume: number, playbackSpeed: number)
		if typeof(assetId) ~= "string" or assetId == "" then
			return
		end
		local variant = SoundVariants.Pick(assetId)
		local s = Instance.new("Sound")
		if variant then
			s.SoundId = variant.Id
			s.Volume = volume * variant.Gain
			s.PlaybackSpeed = math.clamp(playbackSpeed, SoundVariants.PITCH_MIN, SoundVariants.PITCH_MAX)
		else
			s.SoundId = assetId
			s.Volume = volume
			s.PlaybackSpeed = math.clamp(playbackSpeed, SoundVariants.PITCH_MIN, SoundVariants.PITCH_MAX)
		end
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = 95
		s.Parent = anchor
		if variant and variant.Seek > 0.0 then
			s.TimePosition = variant.Seek
		end
		s:Play()
	end

	if isRunOver then
		emit(SoundAssets.Ids.BodyThudCrack, 0.88, 0.74 + math.random() * 0.10)
		emit(SoundAssets.Ids.BodyThudHeavy, 0.82, 0.76 + math.random() * 0.08)
	elseif speed >= 24.0 then
		emit(SoundAssets.Ids.BodyThudHeavy, 1.25, 0.84 + math.random() * 0.10)
		emit(SoundAssets.Ids.BodyThudCrack, 0.75, 0.90 + math.random() * 0.12)
		if speed >= 28.0 then
			emit(SoundAssets.Ids.MetalImpact, 0.35, 0.82 + math.random() * 0.08)
		end
	elseif speed >= 12.0 then
		emit(SoundAssets.Ids.BodyThudHeavy, 0.90, 0.92 + math.random() * 0.10)
		emit(SoundAssets.Ids.BodyImpact, 0.65, 0.96 + math.random() * 0.08)
	else
		emit(SoundAssets.Ids.BodyImpact, 0.55, 0.95 + math.random() * 0.10)
	end

	Debris:AddItem(anchor, 2.2)
end

local function resolveHitLimb(targetModel: Model, refPos: Vector3, preferredName: string?): string
	if preferredName and VALID_LIMB_MULT[preferredName] ~= nil then
		return preferredName
	end
	local bestName = "LowerTorso"
	local bestDist = math.huge
	for limbName in VALID_LIMB_MULT do
		local part = targetModel:FindFirstChild(limbName)
		if part and part:IsA("BasePart") then
			local d = (part.Position - refPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestName = limbName
			end
		end
	end
	return bestName
end

local VEHICLE_COLLISION_GROUP = "DevVehicleBody"
local DRIVER_COLLISION_GROUP = "DevVehicleDriver"

local function ensureVehicleCollisionGroups()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(VEHICLE_COLLISION_GROUP)
	end)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(DRIVER_COLLISION_GROUP)
	end)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(VEHICLE_COLLISION_GROUP, DRIVER_COLLISION_GROUP, false)
		-- Prevent 4 seated/exiting occupants from colliding with each other inside the cab or doorways
		PhysicsService:CollisionGroupSetCollidable(DRIVER_COLLISION_GROUP, DRIVER_COLLISION_GROUP, false)
	end)
end

local function setModelCollisionGroup(model: Instance, groupName: string)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CollisionGroup = groupName
		end
	end
end

local savedDriverMassless: { [Model]: { [BasePart]: boolean } } = {}
local switchingChars: { [Model]: boolean } = {}
local switchGraceUntil: { [Model]: number } = {}

local function setCharacterMasslessForSeat(char: Model, enabled: boolean)
	if enabled then
		local existing = savedDriverMassless[char]
		if existing then
			return
		end
		local saved: { [BasePart]: boolean } = {}
		for _, desc in char:GetDescendants() do
			if desc:IsA("BasePart") then
				saved[desc] = desc.Massless
				desc.Massless = true
			end
		end
		savedDriverMassless[char] = saved
	else
		local saved = savedDriverMassless[char]
		if not saved then
			return
		end
		savedDriverMassless[char] = nil
		for part, origMassless in saved do
			if part.Parent then
				part.Massless = origMassless
			end
		end
	end
end

local function isDevAllowed(player: Player): boolean
	return RunService:IsStudio() or DevAccessConfig.IsAuthorizedUserId(player.UserId)
end

local function sendToast(player: Player, category: string, message: string)
	if remotesRef and player.Parent then
		remotesRef.SurvivalToast:FireClient(player, category, message)
	end
end

local function makeBodyPart(
	parent: Model,
	name: string,
	size: Vector3,
	localCF: CFrame,
	mat: Enum.Material,
	col: Color3,
	canCollide: boolean,
	transparency: number?
): Part
	local chassis = parent.PrimaryPart :: BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = chassis.CFrame * localCF
	p.Material = mat
	p.Color = col
	p.Transparency = transparency or 0
	p.CanCollide = canCollide
	p.Massless = true
	p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent

	local wc = Instance.new("WeldConstraint")
	wc.Part0 = chassis
	wc.Part1 = p
	wc.Parent = p
	return p
end

local function buildWheelVisual(
	parent: Instance,
	chassis: BasePart,
	wheelDef: WheelMountDef,
	radius: number,
	width: number,
	cloudWheelKey: string?
): BasePart
	local mountAtt = Instance.new("Attachment")
	mountAtt.Name = "WheelMountAtt_" .. wheelDef.Id
	mountAtt.Position = wheelDef.LocalPos
	mountAtt.Parent = chassis

	local hub = Instance.new("Part")
	hub.Name = "WheelHub_" .. wheelDef.Id
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(width, radius * 2.0, radius * 2.0)
	hub.CFrame = chassis.CFrame * CFrame.new(wheelDef.LocalPos)
	hub.Material = Enum.Material.Rubber
	hub.Color = Color3.fromRGB(26, 28, 30)
	hub.CanCollide = false
	hub.Massless = true
	hub.Anchored = false
	hub.TopSurface = Enum.SurfaceType.Smooth
	hub.BottomSurface = Enum.SurfaceType.Smooth
	hub.Parent = parent

	local attachedCloudWheel = false
	if cloudWheelKey and cloudWheelKey ~= "" then
		local wheelTpl = CloudModelLoader.FindTemplate(cloudWheelKey)
		if wheelTpl then
			local cloned = wheelTpl:Clone()
			-- Mirror right-side wheel 180 deg around Y so outer beadlock/alloy face always points outward
			local sideRot = if wheelDef.IsLeft then CFrame.identity else CFrame.Angles(0, math.pi, 0)
			local meshParts: { BasePart } = {}
			if cloned:IsA("BasePart") then
				table.insert(meshParts, cloned)
			else
				for _, desc in cloned:GetDescendants() do
					if desc:IsA("BasePart") then
						table.insert(meshParts, desc)
					end
				end
			end
			if #meshParts > 0 then
				hub.Transparency = 1
				for _, mp in meshParts do
					mp.Anchored = false
					mp.CanCollide = false
					mp.Massless = true
					mp.CFrame = hub.CFrame * sideRot * mp.CFrame
					CloudModelLoader.ApplyPbrToPart(mp, cloudWheelKey)
					mp.Parent = parent
					local wc = Instance.new("WeldConstraint")
					wc.Part0 = hub
					wc.Part1 = mp
					wc.Parent = mp
				end
				attachedCloudWheel = true
			end
			if not cloned:IsA("BasePart") then
				cloned:Destroy()
			elseif not attachedCloudWheel then
				cloned:Destroy()
			end
		end
	end

	if not attachedCloudWheel then
		-- Fallback offroad alloy rim + spoke stripe welded to wheel hub
		local rim = Instance.new("Part")
		rim.Name = "Rim_" .. wheelDef.Id
		rim.Shape = Enum.PartType.Cylinder
		rim.Size = Vector3.new(width + 0.08, radius * 1.16, radius * 1.16)
		rim.CFrame = hub.CFrame
		rim.Material = Enum.Material.Metal
		rim.Color = Color3.fromRGB(72, 76, 82)
		rim.CanCollide = false
		rim.Massless = true
		rim.Anchored = false
		rim.Parent = parent
		local rimWeld = Instance.new("WeldConstraint")
		rimWeld.Part0 = hub
		rimWeld.Part1 = rim
		rimWeld.Parent = rim

		local spoke = Instance.new("Part")
		spoke.Name = "Spoke_" .. wheelDef.Id
		spoke.Size = Vector3.new(width + 0.14, radius * 1.05, 0.24)
		spoke.CFrame = hub.CFrame
		spoke.Material = Enum.Material.Metal
		spoke.Color = Color3.fromRGB(168, 128, 56)
		spoke.CanCollide = false
		spoke.Massless = true
		spoke.Anchored = false
		spoke.Parent = parent
		local spokeWeld = Instance.new("WeldConstraint")
		spokeWeld.Part0 = hub
		spokeWeld.Part1 = spoke
		spokeWeld.Parent = spoke
	end

	local hubAtt = Instance.new("Attachment")
	hubAtt.Name = "HubAtt"
	hubAtt.Parent = hub

	-- RigidConstraint lets client PreSimulation animate suspension travel, Ackermann steer, and roll cleanly
	local rc = Instance.new("RigidConstraint")
	rc.Name = "WheelRigid_" .. wheelDef.Id
	rc.Attachment0 = mountAtt
	rc.Attachment1 = hubAtt
	rc.Parent = hub

	return hub
end

local function countTotalItems(cargo: { [string]: number }): number
	local total = 0
	for _, qty in cargo do
		if qty > 0 then
			total += qty
		end
	end
	return total
end

local function countStacks(cargo: { [string]: number }): number
	local stacks = 0
	for _, qty in cargo do
		if qty > 0 then
			stacks += 1
		end
	end
	return stacks
end

local function refreshTrailerCargoVisuals(entry: ActiveVehicleEntry)
	if not entry.TrailerModel or not entry.TrailerChassis then
		return
	end
	local total = countTotalItems(entry.CargoMaterials)
	entry.TrailerModel:SetAttribute(ATTR.TrailerItemCount, total)

	-- Progressively reveal 3D crates, bags, and drums on the trailer bed as loot piles up
	local visibleCount = if total <= 0 then 0 else math.clamp(math.ceil(total / 2), 1, #entry.CargoProps)
	for i, prop in entry.CargoProps do
		prop.Transparency = if i <= visibleCount then 0 else 1
		prop.CanCollide = (i <= visibleCount)
	end

	-- Scale trailer bed density slightly with cargo load so a full trailer feels heavier to tow
	local density = math.clamp(0.45 + total * 0.012, 0.45, 0.95)
	entry.TrailerChassis.CustomPhysicalProperties = PhysicalProperties.new(density, 0.35, 0.05, 1.0, 1.0)
end

local function sendCargoSnapshot(player: Player, entry: ActiveVehicleEntry)
	if not cargoSyncRemote or not player.Parent or not entry.TrailerId then
		return
	end
	local snap = BackpackService.GetSnapshot(player)
	cargoSyncRemote:FireClient(player, {
		TrailerId = entry.TrailerId,
		MaxStacks = VehicleConfig.Trailer.MaxCargoStacks,
		TotalItems = countTotalItems(entry.CargoMaterials),
		TrailerMaterials = table.clone(entry.CargoMaterials),
		PlayerUnsecured = table.clone(snap.UnsecuredLoot or {}),
		PlayerSecured = table.clone(snap.MonsterLoot or {}),
	})
end

local function applyHeadlightsState(entry: ActiveVehicleEntry, isOn: boolean)
	entry.PickupModel:SetAttribute(ATTR.HeadlightsOn, isOn)
	for _, sp in entry.Headlights do
		if sp.Parent then
			sp.Enabled = isOn
		end
	end
	for _, lp in entry.HeadlightParts do
		if lp.Parent then
			lp.Color = if isOn then Color3.fromRGB(255, 240, 198) else Color3.fromRGB(88, 92, 96)
		end
	end
end

local function applyBrakeLightsState(entry: ActiveVehicleEntry, isBraking: boolean)
	entry.PickupModel:SetAttribute(ATTR.Braking, isBraking)
	for _, bp in entry.BrakeLightParts do
		if bp.Parent then
			bp.Color = if isBraking then Color3.fromRGB(255, 42, 32) else Color3.fromRGB(116, 28, 24)
		end
	end
end

local function canPlayerAccessVehicle(entry: ActiveVehicleEntry, player: Player): boolean
	if player.UserId == entry.Owner.UserId then
		return true
	end
	if entry.AccessMode == "All" then
		return true
	elseif entry.AccessMode == "Party" then
		return PartyService.ArePlayersInSameParty(entry.Owner, player)
	elseif entry.AccessMode == "Friends" then
		local cached = entry.FriendCache[player.UserId]
		if cached ~= nil then
			return cached
		end
		local ok, isFriend = pcall(function()
			return player:IsFriendsWith(entry.Owner.UserId)
		end)
		local result = ok and isFriend == true
		entry.FriendCache[player.UserId] = result
		return result
	end
	return false
end

local function findSeatIndex(entry: ActiveVehicleEntry, targetSeat: Instance?): number
	for idx, s in entry.Seats do
		if s == targetSeat then
			return idx
		end
	end
	return 0
end

local function findEntryForSeatedPlayer(player: Player): (ActiveVehicleEntry?, number)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum or not hum.SeatPart then
		return nil, 0
	end
	for _, entry in activeByPickupModel do
		local idx = findSeatIndex(entry, hum.SeatPart)
		if idx > 0 then
			return entry, idx
		end
	end
	return nil, 0
end

local function detachSeatWeld(seatObj: Seat | VehicleSeat)
	local sw = seatObj:FindFirstChild("SeatWeld")
	if sw then
		sw:Destroy()
	end
end

local function isCharacterClearOfVehicle(entry: ActiveVehicleEntry, char: Model): boolean
	if not entry.PickupChassis.Parent then
		return true
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return true
	end
	local relPickup = entry.PickupChassis.CFrame:PointToObjectSpace(hrp.Position)
	local pHalf = entry.PickupChassis.Size * 0.5
	if math.abs(relPickup.X) < (pHalf.X + 2.2) and math.abs(relPickup.Z) < (pHalf.Z + 2.2) and math.abs(relPickup.Y) < 6.2 then
		return false
	end
	if entry.TrailerChassis and entry.TrailerChassis.Parent then
		local relTrailer = entry.TrailerChassis.CFrame:PointToObjectSpace(hrp.Position)
		local tHalf = entry.TrailerChassis.Size * 0.5
		if math.abs(relTrailer.X) < (tHalf.X + 2.0) and math.abs(relTrailer.Z) < (tHalf.Z + 2.0) and math.abs(relTrailer.Y) < 5.5 then
			return false
		end
	end
	return true
end

local function restoreExitCollisionWhenClear(entry: ActiveVehicleEntry, exitingChar: Model)
	local startedAt = os.clock()
	local function check()
		if not exitingChar.Parent or switchingChars[exitingChar] then
			return
		end
		local exHum = exitingChar:FindFirstChildOfClass("Humanoid")
		if exHum and exHum.SeatPart ~= nil then
			return
		end
		if isCharacterClearOfVehicle(entry, exitingChar) or (os.clock() - startedAt) >= 1.2 then
			setCharacterMasslessForSeat(exitingChar, false)
			exitingChar:SetAttribute("IsInVehicle", false)
			setModelCollisionGroup(exitingChar, "Default")
		else
			task.delay(0.08, check)
		end
	end
	task.delay(0.18, check)
end

local function placeCharacterAtExitSide(entry: ActiveVehicleEntry, char: Model, hrp: BasePart, seatIdx: number)
	local seatDef = VehicleConfig.SeatDefs[seatIdx]
	local rawSideX = if seatDef then seatDef.ExitLocalX else -6.6
	local sideSign = if rawSideX >= 0 then 1 else -1
	local sideDist = math.max(math.abs(rawSideX), 7.4)
	local zOff = if seatDef then seatDef.LocalPos.Z else -0.5

	local rcExit = RaycastParams.new()
	rcExit.FilterType = Enum.RaycastFilterType.Exclude
	local exitExcludes: { Instance } = { char, entry.RootModel }
	for _, p in Players:GetPlayers() do
		if p.Character and p.Character ~= char then
			table.insert(exitExcludes, p.Character)
		end
	end
	rcExit.FilterDescendantsInstances = exitExcludes
	rcExit.IgnoreWater = true
	rcExit.RespectCanCollide = true

	local originWorld = (entry.PickupChassis.CFrame * CFrame.new(0, 2.5, zOff)).Position
	-- Keep rear fallback clear of the attached trailer so simultaneous exits never spawn inside trailer walls
	local rearZ = if entry.IsTrailerAttached and entry.TrailerChassis then 23.0 else 12.6
	local candidates = {
		Vector3.new(sideSign * sideDist, 2.5, zOff),
		Vector3.new(-sideSign * sideDist, 2.5, zOff),
		Vector3.new(0, 2.5, rearZ),
		Vector3.new(sideSign * 4.2, 8.2, zOff),
	}

	local chosenLocalOff = candidates[1]
	local chosenPos = (entry.PickupChassis.CFrame * CFrame.new(candidates[1])).Position
	for _, localOff in candidates do
		local candWorld = (entry.PickupChassis.CFrame * CFrame.new(localOff)).Position
		local wallHit = Workspace:Raycast(originWorld, candWorld - originWorld, rcExit)
		if not wallHit or not wallHit.Instance.CanCollide then
			chosenPos = candWorld
			chosenLocalOff = localOff
			break
		end
	end

	local downHit = Workspace:Raycast(chosenPos + Vector3.new(0, 4.0, 0), Vector3.new(0, -18.0, 0), rcExit)
	local safeY = if downHit then (downHit.Position.Y + 3.2) else (chosenPos.Y + 1.0)
	local finalPos = Vector3.new(chosenPos.X, safeY, chosenPos.Z)
	local lookVec = entry.PickupChassis.CFrame.LookVector
	local flatLook = Vector3.new(lookVec.X, 0, lookVec.Z)
	local exitCF = if flatLook.Magnitude > 0.05
		then CFrame.lookAt(finalPos, finalPos + flatLook.Unit)
		else CFrame.new(finalPos)

	local chassisVel = entry.PickupChassis.AssemblyLinearVelocity
	local flatVel = Vector3.new(chassisVel.X, 0, chassisVel.Z)
	local flatSpeed = flatVel.Magnitude
	local shouldBailRoll = flatSpeed >= 22.0

	for _, pName in { "HumanoidRootPart", "UpperTorso", "LowerTorso" } do
		local part = char:FindFirstChild(pName)
		if part and part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	char:PivotTo(exitCF)
	char:SetAttribute("DriveByAimDir", nil)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	hum.Sit = false

	if shouldBailRoll then
		-- GTA-style bail-out roll: inherit momentum + slight outward door push so character tumbles down the road
		local outLocal = if math.abs(chosenLocalOff.X) > 0.5 then Vector3.new(math.sign(chosenLocalOff.X), 0, 0) else Vector3.new(0, 0, 1)
		local outWorld = entry.PickupChassis.CFrame:VectorToWorldSpace(outLocal)
		local outFlat = Vector3.new(outWorld.X, 0, outWorld.Z)
		local outDir = if outFlat.Magnitude > 0.05 then outFlat.Unit else Vector3.xAxis
		local launchVel = flatVel * 0.62 + outDir * 7.5 + Vector3.new(0, 6.5, 0)
		local ragdollSec = math.clamp(1.0 + flatSpeed * 0.025, 1.1, 2.6)

		RagdollRigSetup.SetCharacterMode(char, "FullRagdoll")
		hum:ChangeState(Enum.HumanoidStateType.Physics)
		for _, pName in { "HumanoidRootPart", "UpperTorso", "LowerTorso" } do
			local part = char:FindFirstChild(pName)
			if part and part:IsA("BasePart") then
				part.AssemblyLinearVelocity = launchVel
			end
		end
		local plr = Players:GetPlayerFromCharacter(char)
		if plr and impactLaunchRemote then
			impactLaunchRemote:FireClient(plr, launchVel)
		end
		task.delay(ragdollSec, function()
			if char.Parent and hum.Parent and hum.Health > 0 then
				local downed = char:GetAttribute(SurvivalTypes.Attributes.DownedState)
				if downed == nil or downed == "" or downed == "None" then
					RagdollRigSetup.SetCharacterMode(char, "ActiveWalk")
				end
			end
		end)
	else
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

function DevVehicleService.DespawnPlayerVehicle(player: Player, silent: boolean?): boolean
	local entry = activeByUserId[player.UserId]
	if not entry then
		return false
	end

	-- Return any remaining loot stored in the trailer back to the player so items are never lost
	local returnedTotal = 0
	for matId, qty in entry.CargoMaterials do
		if qty > 0 then
			BackpackService.AddUnsecuredMaterial(player, matId, qty)
			returnedTotal += qty
		end
	end

	for _, s in entry.Seats do
		if s.Occupant and s.Occupant.Parent and s.Occupant.Parent:IsA("Model") then
			local occChar = s.Occupant.Parent
			occChar:SetAttribute("IsInVehicle", false)
			setCharacterMasslessForSeat(occChar, false)
			setModelCollisionGroup(occChar, "Default")
		end
	end

	for _, c in entry.Connections do
		c:Disconnect()
	end
	table.clear(entry.Connections)
	activeByUserId[player.UserId] = nil
	activeByPickupModel[entry.PickupModel] = nil
	if entry.TrailerId then
		activeByTrailerId[entry.TrailerId] = nil
	end

	if entry.RootModel.Parent then
		entry.RootModel:Destroy()
	end

	if not silent then
		if returnedTotal > 0 then
			sendToast(player, "Info", string.format("[DEV] Despawned Pickup + Trailer. Returned %d cargo item(s) to backpack.", returnedTotal))
		else
			sendToast(player, "Info", "[DEV] Despawned Pickup 4x4 + Trailer.")
		end
	end
	return true
end

function DevVehicleService.SpawnPickupWithTrailer(player: Player, withTrailer: boolean?): boolean
	local includeTrailer = if withTrailer == nil then true else withTrailer
	if not isDevAllowed(player) then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not hrp or not hrp:IsA("BasePart") then
		return false
	end

	DevVehicleService.DespawnPlayerVehicle(player, true)

	local forward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if forward.Magnitude < 0.05 then
		forward = Vector3.new(0, 0, -1)
	else
		forward = forward.Unit
	end

	-- Spawn 32 studs ahead oriented broadside so neither the Pickup nor the trailing Loot Trailer ever lands on the player
	local spawnXZ = hrp.Position + forward * 32.0
	local rcParams = RaycastParams.new()
	rcParams.FilterType = Enum.RaycastFilterType.Exclude
	rcParams.FilterDescendantsInstances = { char }
	local hit = Workspace:Raycast(Vector3.new(spawnXZ.X, hrp.Position.Y + 40.0, spawnXZ.Z), Vector3.new(0, -160.0, 0), rcParams)
	local groundY = if hit then hit.Position.Y else (hrp.Position.Y - 3.0)

	local yaw = math.atan2(-forward.X, -forward.Z) + math.pi * 0.5
	local pickupCF = CFrame.new(spawnXZ.X, groundY + VehicleConfig.Pickup.ChassisRideHeight, spawnXZ.Z) * CFrame.Angles(0, yaw, 0)

	local rootModel = Instance.new("Model")
	rootModel.Name = "DevVehicleRig_" .. player.Name

	-- =========================================================================
	-- 1. POST-APOCALYPTIC PICKUP 4x4 (Hilux / Triton Double-Cab Style)
	-- =========================================================================
	local pickupModel = Instance.new("Model")
	pickupModel.Name = "Pickup4x4_Hilux"
	pickupModel:SetAttribute(ATTR.IsDevPickup, true)
	pickupModel:SetAttribute(ATTR.OwnerUserId, player.UserId)
	pickupModel.Parent = rootModel

	local pCfg = VehicleConfig.Pickup
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = pCfg.ChassisSize
	chassis.CFrame = pickupCF
	chassis.Material = Enum.Material.Metal
	chassis.Color = Color3.fromRGB(42, 46, 44)
	chassis.CanCollide = true
	chassis.Anchored = false
	chassis.TopSurface = Enum.SurfaceType.Smooth
	chassis.BottomSurface = Enum.SurfaceType.Smooth
	-- Heavy zero-bounce chassis density keeps the 4x4 plowing through bumps instead of recoiling off humanoids
	chassis.CustomPhysicalProperties = PhysicalProperties.new(4.5, 0.35, 0.0, 1.0, 1.0)
	chassis.Parent = pickupModel
	pickupModel.PrimaryPart = chassis

	local bodyPaint = Color3.fromRGB(72, 82, 64) -- Dusty military olive drab
	local trimDark = Color3.fromRGB(34, 38, 42)
	local rustMetal = Color3.fromRGB(88, 66, 52)
	local glassCol = Color3.fromRGB(28, 38, 48)

	-- Ensure 3D Pickup4x4_Body & Pickup4x4_Wheel templates are loaded from Open Cloud
	CloudModelLoader.PreloadKeys({ "Pickup4x4_Body", "Pickup4x4_Wheel" }, "Pickup4x4_AlbedoDecal")

	local hitchBall = makeBodyPart(pickupModel, "TowHitchBall", Vector3.new(0.55, 0.55, 0.9), CFrame.new(0, -0.15, 9.6), Enum.Material.Metal, Color3.fromRGB(140, 144, 150), false, 1)

	local bodyTpl = CloudModelLoader.FindTemplate("Pickup4x4_Body")
	local mountedCloudBody = false
	if bodyTpl then
		local clonedBody = bodyTpl:Clone()
		local meshParts: { BasePart } = {}
		for _, desc in clonedBody:GetDescendants() do
			if desc:IsA("BasePart") then
				table.insert(meshParts, desc)
			end
		end
		if #meshParts > 0 then
			chassis.Transparency = 1
			-- Compensate Open Cloud glTF Z-mirror with 180 deg Y rotation around chassis origin (front -> -Z, hitch -> +Z)
			local mirrorFix = CFrame.Angles(0, math.pi, 0)
			for _, mp in meshParts do
				mp.Anchored = false
				mp.CanCollide = false
				mp.Massless = true
				mp.CFrame = chassis.CFrame * mirrorFix * mp.CFrame
				if string.find(mp.Name, "SteeringWheel") then
					-- Hide static mesh steering wheel; replaced by animated RigidConstraint wheel with hand grip attachments
					mp:Destroy()
					continue
				elseif string.find(mp.Name, "Glass") or string.find(mp.Name, "Windshield") then
					for _, sa in mp:GetChildren() do
						if sa:IsA("SurfaceAppearance") then
							sa:Destroy()
						end
					end
					mp.Material = Enum.Material.Glass
					mp.Color = glassCol
					mp.Transparency = 0.48
				else
					CloudModelLoader.ApplyPbrToPart(mp, "Pickup4x4_Body")
				end
				mp.Parent = pickupModel
				local wc = Instance.new("WeldConstraint")
				wc.Part0 = chassis
				wc.Part1 = mp
				wc.Parent = mp
			end
			-- Clean invisible exterior hood collider; roof stays CanCollide=false so exiting players never pinch inside the cab
			makeBodyPart(pickupModel, "ColHood", Vector3.new(6.8, 2.0, 5.6), CFrame.new(0, 1.5, -6.4), Enum.Material.Metal, trimDark, true, 1)
			makeBodyPart(pickupModel, "ColRoof", Vector3.new(6.4, 0.5, 6.2), CFrame.new(0, 4.9, 0.05), Enum.Material.Metal, trimDark, false, 1)
			mountedCloudBody = true
		end
		clonedBody:Destroy()
	end

	if not mountedCloudBody then
		hitchBall.Transparency = 0
		-- Fallback procedural blockout if Open Cloud template is unavailable
		makeBodyPart(pickupModel, "Hood", Vector3.new(6.6, 1.6, 5.4), CFrame.new(0, 1.45, -6.1), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "FrontGrille", Vector3.new(5.8, 1.35, 0.4), CFrame.new(0, 1.3, -8.85), Enum.Material.DiamondPlate, trimDark, true)
		makeBodyPart(pickupModel, "FrontBumper", Vector3.new(7.4, 1.0, 1.1), CFrame.new(0, 0.45, -9.25), Enum.Material.Metal, trimDark, true)
		makeBodyPart(pickupModel, "CabLowerL", Vector3.new(0.55, 2.0, 6.8), CFrame.new(-3.1, 1.65, -0.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "CabLowerR", Vector3.new(0.55, 2.0, 6.8), CFrame.new(3.1, 1.65, -0.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "CabBackWall", Vector3.new(6.6, 4.1, 0.55), CFrame.new(0, 2.75, 3.05), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "CabRoof", Vector3.new(6.5, 0.4, 6.4), CFrame.new(0, 4.85, 0.05), Enum.Material.Metal, bodyPaint, false)
		makeBodyPart(pickupModel, "BedFloor", Vector3.new(6.5, 0.35, 5.8), CFrame.new(0, 0.85, 6.2), Enum.Material.DiamondPlate, trimDark, true)
		makeBodyPart(pickupModel, "BedWallL", Vector3.new(0.45, 1.9, 6.0), CFrame.new(-3.1, 1.8, 6.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "BedWallR", Vector3.new(0.45, 1.9, 6.0), CFrame.new(3.1, 1.8, 6.2), Enum.Material.Metal, bodyPaint, true)
		makeBodyPart(pickupModel, "BedTailgate", Vector3.new(6.5, 1.85, 0.4), CFrame.new(0, 1.8, 9.0), Enum.Material.Metal, bodyPaint, true)
	end

	-- Headlights, Roof LED Bar & Brake Lights
	local headlights: { SpotLight } = {}
	local headlightParts: { BasePart } = {}
	local brakeLightParts: { BasePart } = {}

	for _, xOff in { -2.35, 2.35 } do
		local hl = makeBodyPart(pickupModel, "Headlight", Vector3.new(1.15, 0.55, 0.25), CFrame.new(xOff, 1.35, -8.92), Enum.Material.Neon, Color3.fromRGB(255, 240, 198), false)
		local sp = Instance.new("SpotLight")
		sp.Face = Enum.NormalId.Front
		sp.Range = 95
		sp.Angle = 62
		sp.Brightness = 2.4
		sp.Color = Color3.fromRGB(255, 242, 206)
		sp.Shadows = false
		sp.Parent = hl
		table.insert(headlights, sp)
		table.insert(headlightParts, hl)

		local bl = makeBodyPart(pickupModel, "BrakeLight", Vector3.new(0.85, 0.75, 0.25), CFrame.new(xOff * 1.15, 1.65, 9.22), Enum.Material.Neon, Color3.fromRGB(116, 28, 24), false)
		table.insert(brakeLightParts, bl)
	end

	local ledBar = makeBodyPart(pickupModel, "RoofLedBar", Vector3.new(4.2, 0.34, 0.32), CFrame.new(0, 5.45, -2.55), Enum.Material.Neon, Color3.fromRGB(255, 244, 212), false)
	local roofSp = Instance.new("SpotLight")
	roofSp.Face = Enum.NormalId.Front
	roofSp.Range = 120
	roofSp.Angle = 72
	roofSp.Brightness = 1.8
	roofSp.Color = Color3.fromRGB(255, 246, 220)
	roofSp.Shadows = false
	roofSp.Parent = ledBar
	table.insert(headlights, roofSp)
	table.insert(headlightParts, ledBar)

	-- Driver VehicleSeat (Disabled = true so entry is strictly via [E] prompt, never accidental collision)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.2, 0.7, 2.2)
	seat.CFrame = chassis.CFrame * CFrame.new(-1.35, 1.02, -0.58)
	seat.Material = Enum.Material.Fabric
	seat.Color = Color3.fromRGB(48, 44, 40)
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.HeadsUpDisplay = false
	seat.Disabled = true
	seat.CanCollide = false
	seat.Massless = true
	seat.Parent = pickupModel
	local seatWeld = Instance.new("WeldConstraint")
	seatWeld.Part0 = chassis
	seatWeld.Part1 = seat
	seatWeld.Parent = seat

	-- Direct per-door prompts are created below for all 4 seats (DRV, FR, RL, RR)

	-- Interactive rotating Steering Wheel mounted at ergonomic dashboard reach with L/R IK hand grips
	local steerAtt = Instance.new("Attachment")
	steerAtt.Name = "SteeringWheelAtt"
	steerAtt.CFrame = CFrame.new(-1.35, 2.25, -2.08) * CFrame.Angles(math.rad(-26), 0, 0)
	steerAtt.Parent = chassis

	local steerHub = Instance.new("Part")
	steerHub.Name = "SteeringWheelHub"
	steerHub.Shape = Enum.PartType.Cylinder
	steerHub.Size = Vector3.new(0.24, 0.36, 0.36)
	steerHub.CFrame = chassis.CFrame * steerAtt.CFrame * CFrame.Angles(0, math.rad(90), 0)
	steerHub.Material = Enum.Material.SmoothPlastic
	steerHub.Color = Color3.fromRGB(32, 36, 40)
	steerHub.CanCollide = false
	steerHub.Massless = true
	steerHub.Anchored = false
	steerHub.Parent = pickupModel

	local steerHubAtt = Instance.new("Attachment")
	steerHubAtt.Name = "SteerHubAtt"
	steerHubAtt.CFrame = CFrame.Angles(0, math.rad(-90), 0)
	steerHubAtt.Parent = steerHub

	local steerRigid = Instance.new("RigidConstraint")
	steerRigid.Name = "SteeringWheelRigid"
	steerRigid.Attachment0 = steerAtt
	steerRigid.Attachment1 = steerHubAtt
	steerRigid.Parent = steerHub

	-- Steering wheel rim (10 smooth segments, radius 0.62 studs) + 3 spokes welded to SteeringWheelHub
	local wheelRimRadius = 0.62
	local rimSegments = 10
	local wheelBaseCF = chassis.CFrame * steerAtt.CFrame
	for i = 0, rimSegments - 1 do
		local a0 = (i / rimSegments) * math.pi * 2
		local a1 = ((i + 1) / rimSegments) * math.pi * 2
		local aMid = (a0 + a1) * 0.5
		local segLen = 2.0 * wheelRimRadius * math.sin(math.pi / rimSegments) + 0.04
		local seg = Instance.new("Part")
		seg.Name = "SteerRim_" .. i
		seg.Size = Vector3.new(segLen, 0.11, 0.11)
		seg.CFrame = wheelBaseCF
			* CFrame.new(math.cos(aMid) * wheelRimRadius, math.sin(aMid) * wheelRimRadius, 0)
			* CFrame.Angles(0, 0, aMid + math.pi * 0.5)
		seg.Material = Enum.Material.SmoothPlastic
		seg.Color = Color3.fromRGB(24, 26, 30)
		seg.CanCollide = false
		seg.Massless = true
		seg.Anchored = false
		seg.Parent = pickupModel
		local sw = Instance.new("WeldConstraint")
		sw.Part0 = steerHub
		sw.Part1 = seg
		sw.Parent = seg
	end

	for _, spokeAngDeg in { 0, 180, -90 } do
		local rad = math.rad(spokeAngDeg)
		local spk = Instance.new("Part")
		spk.Name = "SteerSpoke_" .. spokeAngDeg
		spk.Size = Vector3.new(wheelRimRadius, 0.10, 0.08)
		spk.CFrame = wheelBaseCF
			* CFrame.new(math.cos(rad) * (wheelRimRadius * 0.5), math.sin(rad) * (wheelRimRadius * 0.5), 0)
			* CFrame.Angles(0, 0, rad)
		spk.Material = Enum.Material.Metal
		spk.Color = Color3.fromRGB(68, 72, 78)
		spk.CanCollide = false
		spk.Massless = true
		spk.Anchored = false
		spk.Parent = pickupModel
		local sw = Instance.new("WeldConstraint")
		sw.Part0 = steerHub
		sw.Part1 = spk
		sw.Parent = spk
	end

	-- 9-and-3 o'clock hand grip attachments on the rotating wheel for driver IKControl
	-- Parent BEFORE setting WorldCFrame so Roblox converts to steerHub-local coordinates properly
	local gripL = Instance.new("Attachment")
	gripL.Name = "WheelGripL"
	gripL.Parent = steerHub
	gripL.WorldCFrame = wheelBaseCF * CFrame.new(-wheelRimRadius, 0.08, 0.08)

	local gripR = Instance.new("Attachment")
	gripR.Name = "WheelGripR"
	gripR.Parent = steerHub
	gripR.WorldCFrame = wheelBaseCF * CFrame.new(wheelRimRadius, 0.08, 0.08)

	-- 3 Passenger Seats (FR, RL, RR) disabled by default so walking near the cab never auto-sits players
	local allSeats: { Seat | VehicleSeat } = { seat }
	for _, sDef in VehicleConfig.SeatDefs do
		if not sDef.IsDriver then
			local pSeat = Instance.new("Seat")
			pSeat.Name = sDef.Name
			pSeat.Size = Vector3.new(2.1, 0.7, 2.1)
			pSeat.CFrame = chassis.CFrame * CFrame.new(sDef.LocalPos)
			pSeat.Material = Enum.Material.Fabric
			pSeat.Color = Color3.fromRGB(48, 44, 40)
			pSeat.Disabled = true
			pSeat.CanCollide = false
			pSeat.Massless = true
			pSeat.Parent = pickupModel
			local pw = Instance.new("WeldConstraint")
			pw.Part0 = chassis
			pw.Part1 = pSeat
			pw.Parent = pSeat
			table.insert(allSeats, pSeat)
		end
	end

	-- 4 direct per-door [E] prompts: pressing [E] at a door sits you straight into that exact seat
	local seatPromptNames: { [number]: string } = {
		[1] = "Driver [DRV]",
		[2] = "Front Right [FR]",
		[3] = "Rear Left [RL]",
		[4] = "Rear Right [RR]",
	}
	local seatPrompts: { ProximityPrompt } = {}
	for i, sDef in VehicleConfig.SeatDefs do
		local sideX = if sDef.ExitLocalX < 0 then -3.65 else 3.65
		local att = Instance.new("Attachment")
		att.Name = "SeatPromptAtt_" .. sDef.ShortLabel
		att.Position = Vector3.new(sideX, 0.7, sDef.LocalPos.Z)
		att.Parent = chassis

		local sp = Instance.new("ProximityPrompt")
		sp.Name = "SeatPrompt_" .. sDef.ShortLabel
		sp.ObjectText = "Pickup 4x4"
		sp.ActionText = seatPromptNames[i] or sDef.ShortLabel
		sp.KeyboardKeyCode = Enum.KeyCode.E
		sp.HoldDuration = 0.0
		sp.MaxActivationDistance = 7.5
		sp.RequiresLineOfSight = false
		sp.Parent = att
		seatPrompts[i] = sp
	end

	-- Physics VectorForce & Torque attachments on Pickup Chassis
	local physAtt = Instance.new("Attachment")
	physAtt.Name = "PhysicsCenterAtt"
	physAtt.Position = Vector3.new(0, -0.4, 0)
	physAtt.Parent = chassis

	local driveForce = Instance.new("VectorForce")
	driveForce.Name = "VehicleWorldForce"
	driveForce.Attachment0 = physAtt
	driveForce.RelativeTo = Enum.ActuatorRelativeTo.World
	driveForce.ApplyAtCenterOfMass = true
	driveForce.Force = Vector3.zero
	driveForce.Parent = chassis

	-- No artificial upright lock: Pickup runs 100% real 4-corner suspension physics (can genuinely sway, jump, and roll over on extreme terrain)
	-- Mount per-wheel VectorForces at Y = -0.35 (realistic 4x4 roll center) so cornering & braking naturally lean and squat the body
	for _, w in pCfg.Wheels do
		local wfAtt = Instance.new("Attachment")
		wfAtt.Name = "WheelForceAtt_" .. w.Id
		wfAtt.Position = Vector3.new(w.LocalPos.X, -0.35, w.LocalPos.Z)
		wfAtt.Parent = chassis

		local wf = Instance.new("VectorForce")
		wf.Name = "WheelForce_" .. w.Id
		wf.Attachment0 = wfAtt
		wf.RelativeTo = Enum.ActuatorRelativeTo.World
		wf.ApplyAtCenterOfMass = false
		wf.Force = Vector3.zero
		wf.Parent = chassis

		buildWheelVisual(pickupModel, chassis, w, pCfg.WheelRadius, pCfg.WheelWidth, "Pickup4x4_Wheel")
	end

	-- =========================================================================
	-- 2. OPTIONAL ARTICULATED 2-WHEEL LOOT TRAILER (BallSocketConstraint Hitch)
	-- =========================================================================
	local tCfg = VehicleConfig.Trailer
	local trailerId: string? = nil
	local trailerModel: Model? = nil
	local trailerChassis: BasePart? = nil
	local hitch: BallSocketConstraint? = nil
	local hitchPrompt: ProximityPrompt? = nil
	local cargoPrompt: ProximityPrompt? = nil
	local cargoProps: { BasePart } = {}

	if includeTrailer then
		local tid = HttpService:GenerateGUID(false)
		trailerId = tid
		local tModel = Instance.new("Model")
		tModel.Name = "LootTrailer"
		tModel:SetAttribute(ATTR.IsDevTrailer, true)
		tModel:SetAttribute(ATTR.OwnerUserId, player.UserId)
		tModel:SetAttribute(ATTR.TrailerId, tid)
		tModel:SetAttribute(ATTR.TrailerItemCount, 0)
		tModel:SetAttribute("TrailerAttached", true)
		tModel.Parent = rootModel
		trailerModel = tModel

		-- Place trailer aligned cleanly behind the pickup hitch
		local hitchWorldPos = (chassis.CFrame * CFrame.new(pCfg.HitchLocalPos)).Position
		local trailerCF = CFrame.new(hitchWorldPos) * (chassis.CFrame - chassis.CFrame.Position) * CFrame.new(-tCfg.CouplerLocalPos)

		local tChassis = Instance.new("Part")
		tChassis.Name = "TrailerChassis"
		tChassis.Size = tCfg.ChassisSize
		tChassis.CFrame = trailerCF
		tChassis.Material = Enum.Material.DiamondPlate
		tChassis.Color = Color3.fromRGB(54, 58, 62)
		tChassis.CanCollide = true
		tChassis.Anchored = false
		tChassis.TopSurface = Enum.SurfaceType.Smooth
		tChassis.BottomSurface = Enum.SurfaceType.Smooth
		tChassis.CustomPhysicalProperties = PhysicalProperties.new(0.45, 0.35, 0.05, 1.0, 1.0)
		tChassis.Parent = tModel
		tModel.PrimaryPart = tChassis
		trailerChassis = tChassis

		-- Ensure 3D LootTrailer_Body & LootTrailer_Wheel templates are loaded from Open Cloud
		CloudModelLoader.PreloadKeys({ "LootTrailer_Body", "LootTrailer_Wheel" }, "LootTrailer_AlbedoDecal")

		local trailerTpl = CloudModelLoader.FindTemplate("LootTrailer_Body")
		local mountedCloudTrailer = false
		local tailgate: BasePart
		if trailerTpl then
			local clonedTrailer = trailerTpl:Clone()
			local meshParts: { BasePart } = {}
			if clonedTrailer:IsA("BasePart") then
				table.insert(meshParts, clonedTrailer)
			else
				for _, desc in clonedTrailer:GetDescendants() do
					if desc:IsA("BasePart") then
						table.insert(meshParts, desc)
					end
				end
			end
			if #meshParts > 0 then
				tChassis.Transparency = 1
				-- Compensate Open Cloud glTF Z-mirror with 180 deg Y rotation (coupler -> -Z, tailgate -> +Z)
				local mirrorFix = CFrame.Angles(0, math.pi, 0)
				for _, mp in meshParts do
					mp.Anchored = false
					mp.CanCollide = false
					mp.Massless = true
					mp.CFrame = tChassis.CFrame * mirrorFix * mp.CFrame
					CloudModelLoader.ApplyPbrToPart(mp, "LootTrailer_Body")
					mp.Parent = tModel
					local wc = Instance.new("WeldConstraint")
					wc.Part0 = tChassis
					wc.Part1 = mp
					wc.Parent = mp
				end
				-- Clean invisible perimeter colliders matching the open cargo bay
				makeBodyPart(tModel, "ColTrailerWallFront", Vector3.new(5.96, 2.04, 0.34), CFrame.new(0, 1.40, -5.38), Enum.Material.Metal, trimDark, true, 1)
				makeBodyPart(tModel, "ColTrailerWallL", Vector3.new(0.28, 2.04, 10.60), CFrame.new(-2.89, 1.40, 0.08), Enum.Material.Metal, trimDark, true, 1)
				makeBodyPart(tModel, "ColTrailerWallR", Vector3.new(0.28, 2.04, 10.60), CFrame.new(2.89, 1.40, 0.08), Enum.Material.Metal, trimDark, true, 1)
				tailgate = makeBodyPart(tModel, "TrailerTailgate", Vector3.new(5.92, 1.98, 0.28), CFrame.new(0, 1.43, 5.48), Enum.Material.Metal, rustMetal, true, 1)
				mountedCloudTrailer = true
			end
			if not clonedTrailer:IsA("BasePart") then
				clonedTrailer:Destroy()
			elseif not mountedCloudTrailer then
				clonedTrailer:Destroy()
			end
		end

		if not mountedCloudTrailer then
			-- Fallback procedural V-frame drawbar & cargo walls if Open Cloud template is unavailable
			makeBodyPart(tModel, "DrawbarL", Vector3.new(0.32, 0.32, 4.1), CFrame.new(-1.1, -0.15, -6.9) * CFrame.Angles(0, math.rad(-26), 0), Enum.Material.Metal, trimDark, false)
			makeBodyPart(tModel, "DrawbarR", Vector3.new(0.32, 0.32, 4.1), CFrame.new(1.1, -0.15, -6.9) * CFrame.Angles(0, math.rad(26), 0), Enum.Material.Metal, trimDark, false)
			makeBodyPart(tModel, "CouplerHead", Vector3.new(0.75, 0.55, 0.9), CFrame.new(tCfg.CouplerLocalPos), Enum.Material.Metal, rustMetal, false)

			local bedPaint = Color3.fromRGB(82, 76, 62)
			makeBodyPart(tModel, "TrailerWallFront", Vector3.new(6.2, 2.2, 0.38), CFrame.new(0, 1.65, -5.45), Enum.Material.CorrodedMetal, bedPaint, true)
			makeBodyPart(tModel, "TrailerWallL", Vector3.new(0.38, 2.2, 11.2), CFrame.new(-2.95, 1.65, 0), Enum.Material.CorrodedMetal, bedPaint, true)
			makeBodyPart(tModel, "TrailerWallR", Vector3.new(0.38, 2.2, 11.2), CFrame.new(2.95, 1.65, 0), Enum.Material.CorrodedMetal, bedPaint, true)
			tailgate = makeBodyPart(tModel, "TrailerTailgate", Vector3.new(6.2, 2.1, 0.4), CFrame.new(0, 1.6, 5.45), Enum.Material.CorrodedMetal, rustMetal, true)
		end

		local brakeSize = if mountedCloudTrailer then Vector3.new(0.82, 0.24, 0.06) else Vector3.new(0.75, 0.5, 0.22)
		local brakeZ = if mountedCloudTrailer then 5.685 else 5.68
		for _, xOff in { -2.43, 2.43 } do
			local tbl = makeBodyPart(tModel, "TrailerBrakeLight", brakeSize, CFrame.new(xOff, 0.45, brakeZ), Enum.Material.Neon, Color3.fromRGB(116, 28, 24), false)
			table.insert(brakeLightParts, tbl)
		end

		-- 8 Dynamic 3D Cargo Props revealed as player loads loot into the trailer
		local cargoLayout = {
			{ Pos = Vector3.new(-1.5, 1.45, -3.2), Sz = Vector3.new(2.4, 1.8, 2.4), Mat = Enum.Material.WoodPlanks, Col = Color3.fromRGB(132, 98, 64) },
			{ Pos = Vector3.new(1.4, 1.35, -3.0), Sz = Vector3.new(2.1, 1.6, 2.6), Mat = Enum.Material.Metal, Col = Color3.fromRGB(68, 86, 66) },
			{ Pos = Vector3.new(-1.4, 1.40, -0.2), Sz = Vector3.new(2.2, 1.7, 2.4), Mat = Enum.Material.Fabric, Col = Color3.fromRGB(112, 98, 72) },
			{ Pos = Vector3.new(1.4, 1.50, 0.2), Sz = Vector3.new(2.3, 1.9, 2.2), Mat = Enum.Material.WoodPlanks, Col = Color3.fromRGB(118, 84, 54) },
			{ Pos = Vector3.new(-1.4, 1.35, 2.8), Sz = Vector3.new(2.2, 1.6, 2.2), Mat = Enum.Material.Metal, Col = Color3.fromRGB(142, 54, 42) },
			{ Pos = Vector3.new(1.4, 1.40, 2.8), Sz = Vector3.new(2.0, 1.7, 2.4), Mat = Enum.Material.Fabric, Col = Color3.fromRGB(82, 88, 74) },
			{ Pos = Vector3.new(-0.3, 2.85, -1.6), Sz = Vector3.new(2.6, 1.3, 2.4), Mat = Enum.Material.Fabric, Col = Color3.fromRGB(98, 92, 68) },
			{ Pos = Vector3.new(0.2, 2.90, 1.6), Sz = Vector3.new(2.4, 1.4, 2.2), Mat = Enum.Material.WoodPlanks, Col = Color3.fromRGB(124, 92, 58) },
		}
		for i, spec in cargoLayout do
			local cp = makeBodyPart(tModel, "CargoProp_" .. i, spec.Sz, CFrame.new(spec.Pos), spec.Mat, spec.Col, false, 1)
			table.insert(cargoProps, cp)
		end

		-- Trailer Physics Force/Torque + 2 Independent Animated Wheels
		local tPhysAtt = Instance.new("Attachment")
		tPhysAtt.Name = "PhysicsCenterAtt"
		tPhysAtt.Position = tCfg.CouplerLocalPos
		tPhysAtt.Parent = tChassis

		local tForce = Instance.new("VectorForce")
		tForce.Name = "VehicleWorldForce"
		tForce.Attachment0 = tPhysAtt
		tForce.RelativeTo = Enum.ActuatorRelativeTo.World
		tForce.ApplyAtCenterOfMass = false -- jockey stand force at the coupler
		tForce.Force = Vector3.zero
		tForce.Parent = tChassis

		for _, w in tCfg.Wheels do
			local twAtt = Instance.new("Attachment")
			twAtt.Name = "WheelForceAtt_" .. w.Id
			twAtt.Position = Vector3.new(w.LocalPos.X, 0, w.LocalPos.Z)
			twAtt.Parent = tChassis

			local twf = Instance.new("VectorForce")
			twf.Name = "WheelForce_" .. w.Id
			twf.Attachment0 = twAtt
			twf.RelativeTo = Enum.ActuatorRelativeTo.World
			twf.ApplyAtCenterOfMass = false
			twf.Force = Vector3.zero
			twf.Parent = tChassis

			buildWheelVisual(tModel, tChassis, w, tCfg.WheelRadius, tCfg.WheelWidth, "LootTrailer_Wheel")
		end

		-- Articulated BallSocketConstraint Hitch with anti-jackknife angular limits
		local pickupHitchAtt = Instance.new("Attachment")
		pickupHitchAtt.Name = "TowHitchAtt"
		pickupHitchAtt.Position = pCfg.HitchLocalPos
		pickupHitchAtt.Parent = chassis

		local trailerCouplerAtt = Instance.new("Attachment")
		trailerCouplerAtt.Name = "TrailerCouplerAtt"
		trailerCouplerAtt.Position = tCfg.CouplerLocalPos
		trailerCouplerAtt.Parent = tChassis

		local hJoint = Instance.new("BallSocketConstraint")
		hJoint.Name = "TrailerHitchJoint"
		hJoint.Attachment0 = pickupHitchAtt
		hJoint.Attachment1 = trailerCouplerAtt
		hJoint.LimitsEnabled = true
		hJoint.UpperAngle = tCfg.HitchUpperAngleDeg
		hJoint.TwistLimitsEnabled = true
		hJoint.TwistLowerAngle = -tCfg.HitchTwistDeg
		hJoint.TwistUpperAngle = tCfg.HitchTwistDeg
		hJoint.Restitution = 0.0
		hJoint.Parent = tChassis
		hitch = hJoint

		-- [E] Detach / Attach Trailer prompt on the rear tow hitch
		local hp = Instance.new("ProximityPrompt")
		hp.Name = "TrailerHitchPrompt"
		hp.ObjectText = "Tow Hitch"
		hp.ActionText = "Detach Trailer"
		hp.KeyboardKeyCode = Enum.KeyCode.E
		hp.HoldDuration = 0.0
		hp.MaxActivationDistance = 10.0
		hp.RequiresLineOfSight = false
		hp.Parent = hitchBall
		hitchPrompt = hp

		-- Interactive Tailgate Cargo Prompt
		local cp = Instance.new("ProximityPrompt")
		cp.Name = "TrailerCargoPrompt"
		cp.ObjectText = "Loot Trailer Cargo Bed"
		cp.ActionText = "Open Cargo Stash"
		cp.KeyboardKeyCode = Enum.KeyCode.E
		cp.HoldDuration = 0.0
		cp.MaxActivationDistance = 12.0
		cp.RequiresLineOfSight = false
		cp.Parent = tailgate
		cargoPrompt = cp
	end

	ensureVehicleCollisionGroups()
	setModelCollisionGroup(rootModel, VEHICLE_COLLISION_GROUP)
	rootModel.Parent = Workspace

	pickupModel:SetAttribute(ATTR.AccessMode, "All")
	pickupModel:SetAttribute(ATTR.SteerAngleRad, 0.0)

	local entry: ActiveVehicleEntry = {
		Owner = player,
		RootModel = rootModel,
		PickupModel = pickupModel,
		TrailerModel = trailerModel,
		PickupChassis = chassis,
		TrailerChassis = trailerChassis,
		HitchJoint = hitch,
		HitchPrompt = hitchPrompt,
		IsTrailerAttached = includeTrailer,
		Seat = seat,
		Seats = allSeats,
		SeatPrompts = seatPrompts,
		AccessMode = "All",
		FriendCache = {},
		TrailerId = trailerId,
		CargoMaterials = {},
		CargoProps = cargoProps,
		Headlights = headlights,
		HeadlightParts = headlightParts,
		BrakeLightParts = brakeLightParts,
		Connections = {},
	}

	activeByUserId[player.UserId] = entry
	activeByPickupModel[pickupModel] = entry
	if trailerId then
		activeByTrailerId[trailerId] = entry
	end

	local isNight = Lighting:GetAttribute(DayNightConfig.Attributes.IsNight) == true
	applyHeadlightsState(entry, isNight)
	applyBrakeLightsState(entry, false)
	refreshTrailerCargoVisuals(entry)

	-- Grant network ownership of Pickup (and Trailer if present) to the driver so raycast suspension is zero-latency
	pcall(function()
		chassis:SetNetworkOwner(player)
		if trailerChassis then
			trailerChassis:SetNetworkOwner(player)
		end
	end)

	local function refreshSeatPrompts()
		for i, sp in entry.SeatPrompts do
			local targetSeat = entry.Seats[i]
			sp.Enabled = (targetSeat ~= nil and targetSeat.Occupant == nil)
		end
	end

	-- Each door prompt sits the player immediately into that exact seat if unoccupied
	for i, sp in entry.SeatPrompts do
		local targetSeat = entry.Seats[i]
		table.insert(
			entry.Connections,
			sp.Triggered:Connect(function(triggerPlayer: Player)
				if not canPlayerAccessVehicle(entry, triggerPlayer) then
					sendToast(triggerPlayer, "Danger", string.format("Vehicle locked (%s only).", entry.AccessMode))
					return
				end
				local tChar = triggerPlayer.Character
				local tHum = if tChar then tChar:FindFirstChildOfClass("Humanoid") else nil
				if not tChar or not tHum or tHum.Health <= 0 or tHum.SeatPart ~= nil then
					return
				end
				if not targetSeat or targetSeat.Occupant ~= nil then
					sendToast(triggerPlayer, "Info", "That seat is already occupied.")
					refreshSeatPrompts()
					return
				end
				targetSeat.Disabled = false
				sp.Enabled = false
				setModelCollisionGroup(tChar, DRIVER_COLLISION_GROUP)
				setCharacterMasslessForSeat(tChar, true)
				if i == 1 then
					pcall(function()
						chassis:SetNetworkOwner(triggerPlayer)
						if trailerChassis then
							trailerChassis:SetNetworkOwner(triggerPlayer)
						end
					end)
				end
				targetSeat:Sit(tHum)
				tHum.Sit = true
				refreshSeatPrompts()
			end)
		)
	end

	-- Bind Occupant listener for ALL 4 seats (collision group, massless, unauthorized ejection, NetworkOwner)
	for sIdx, sObj in entry.Seats do
		local seatedChar: Model? = nil
		table.insert(
			entry.Connections,
			sObj:GetPropertyChangedSignal("Occupant"):Connect(function()
				local occ = sObj.Occupant
				if occ and occ.Parent and occ.Parent:IsA("Model") then
					local occChar = occ.Parent
					local occPlr = Players:GetPlayerFromCharacter(occChar)
					if occPlr and not canPlayerAccessVehicle(entry, occPlr) then
						detachSeatWeld(sObj)
						occ.Sit = false
						task.defer(function()
							local occHrp = occChar:FindFirstChild("HumanoidRootPart")
							if occHrp and occHrp:IsA("BasePart") and entry.PickupChassis.Parent then
								placeCharacterAtExitSide(entry, occChar, occHrp, sIdx)
							end
						end)
						sendToast(occPlr, "Danger", string.format("Vehicle locked (%s only).", entry.AccessMode))
						return
					end
					if sIdx == 1 and hitchPrompt then
						hitchPrompt.Enabled = false
					end
					seatedChar = occChar
					occChar:SetAttribute("IsInVehicle", true)
					setModelCollisionGroup(occChar, DRIVER_COLLISION_GROUP)
					setCharacterMasslessForSeat(occChar, true)
					if sIdx == 1 and occPlr then
						pcall(function()
							chassis:SetNetworkOwner(occPlr)
							if trailerChassis then
								trailerChassis:SetNetworkOwner(occPlr)
							end
						end)
					end
				else
					local exitingChar = seatedChar
					seatedChar = nil
					if exitingChar and exitingChar.Parent then
						if not switchingChars[exitingChar] then
							-- Keep Massless + non-colliding group until character clears vehicle bounds so 4-player exits never launch the truck
							task.defer(function()
								if exitingChar.Parent and not switchingChars[exitingChar] then
									local exHum = exitingChar:FindFirstChildOfClass("Humanoid")
									local exHrp = exitingChar:FindFirstChild("HumanoidRootPart")
									if exHum and exHum.SeatPart == nil and exHrp and exHrp:IsA("BasePart") and entry.PickupChassis.Parent then
										placeCharacterAtExitSide(entry, exitingChar, exHrp, sIdx)
									end
								end
								restoreExitCollisionWhenClear(entry, exitingChar)
							end)
						end
					end
					sObj.Disabled = true
					if sIdx == 1 then
						if hitchPrompt then
							hitchPrompt.Enabled = true
						end
						applyBrakeLightsState(entry, false)
						-- Return ownership to the vehicle owner so parked physics matches client isOwnerParked
						if entry.Owner.Parent and chassis.Parent then
							pcall(function()
								chassis:SetNetworkOwner(entry.Owner)
								if trailerChassis and trailerChassis.Parent then
									trailerChassis:SetNetworkOwner(entry.Owner)
								end
							end)
						end
					end
				end
				refreshSeatPrompts()
			end)
		)
	end

	if hitchPrompt and hitch and trailerChassis and trailerModel then
		table.insert(
			entry.Connections,
			hitchPrompt.Triggered:Connect(function(triggerPlayer: Player)
				if not isDevAllowed(triggerPlayer) then
					return
				end
				if entry.IsTrailerAttached then
					entry.IsTrailerAttached = false
					hitch.Enabled = false
					trailerModel:SetAttribute("TrailerAttached", false)
					hitchPrompt.ActionText = "Attach Trailer"
					sendToast(triggerPlayer, "Info", "Loot Trailer detached. Back up close to the coupler and press [E] to re-attach.")
				else
					local hitchPos = (chassis.CFrame * CFrame.new(pCfg.HitchLocalPos)).Position
					local couplerPos = (trailerChassis.CFrame * CFrame.new(tCfg.CouplerLocalPos)).Position
					if (hitchPos - couplerPos).Magnitude > 18.0 then
						sendToast(triggerPlayer, "Danger", "Back the Pickup closer to the trailer coupler to attach.")
						return
					end
					-- Snap trailer coupler cleanly onto tow ball before enabling BallSocketConstraint
					local alignTrailerCF = CFrame.new(hitchPos) * (chassis.CFrame - chassis.CFrame.Position) * CFrame.new(-tCfg.CouplerLocalPos)
					trailerChassis.CFrame = alignTrailerCF
					trailerChassis.AssemblyLinearVelocity = Vector3.zero
					trailerChassis.AssemblyAngularVelocity = Vector3.zero
					entry.IsTrailerAttached = true
					hitch.Enabled = true
					trailerModel:SetAttribute("TrailerAttached", true)
					hitchPrompt.ActionText = "Detach Trailer"
					sendToast(triggerPlayer, "Safe", "Loot Trailer attached to Pickup 4x4.")
				end
			end)
		)
	end

	if cargoPrompt then
		table.insert(
			entry.Connections,
			cargoPrompt.Triggered:Connect(function(triggerPlayer: Player)
				if not isDevAllowed(triggerPlayer) then
					sendToast(triggerPlayer, "Danger", "Dev vehicle cargo is restricted to developers.")
					return
				end
				sendCargoSnapshot(triggerPlayer, entry)
			end)
		)
	end

	if includeTrailer then
		sendToast(player, "Safe", "[DEV] Spawned Pickup 4x4 + Trailer. [E] Get In/Out, [E] at Tow Hitch to Detach/Attach, [Space] Handbrake, [L] Lights.")
	else
		sendToast(player, "Safe", "[DEV] Spawned Solo Pickup 4x4. [E] Get In/Out, [Space] Handbrake, [L] Lights.")
	end
	return true
end

function DevVehicleService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes

	-- Preload 3D Pickup4x4 & LootTrailer templates asynchronously so Dev Console spawn is instant
	task.spawn(function()
		CloudModelLoader.PreloadKeys({ "Pickup4x4_Body", "Pickup4x4_Wheel" }, "Pickup4x4_AlbedoDecal")
		CloudModelLoader.PreloadKeys({ "LootTrailer_Body", "LootTrailer_Wheel" }, "LootTrailer_AlbedoDecal")
	end)

	local folder = survivalRemotes.Folder
	local function ensureRemote(name: string): RemoteEvent
		local existing = folder:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local rem = Instance.new("RemoteEvent")
		rem.Name = name
		rem.Parent = folder
		return rem
	end

	cargoActionRemote = ensureRemote(VehicleConfig.Remotes.VehicleCargoAction)
	cargoSyncRemote = ensureRemote(VehicleConfig.Remotes.VehicleCargoSync)
	lightToggleRemote = ensureRemote(VehicleConfig.Remotes.VehicleLightToggle)
	seatActionRemote = ensureRemote(VehicleConfig.Remotes.VehicleSeatAction)
	impactLaunchRemote = ensureRemote(VehicleConfig.Remotes.VehicleImpactLaunch)
	impactReportRemote = ensureRemote(VehicleConfig.Remotes.VehicleImpactReport)

	if seatActionRemote then
		seatActionRemote.OnServerEvent:Connect(function(player: Player, cmd: unknown, arg1: unknown, arg2: unknown)
			if typeof(cmd) ~= "string" then
				return
			end
			if cmd == "SetAccessMode" then
				local entry = activeByUserId[player.UserId]
				if not entry then
					return
				end
				if arg1 == "All" or arg1 == "Party" or arg1 == "Friends" then
					entry.AccessMode = arg1 :: VehicleConfig.VehicleAccessMode
					entry.PickupModel:SetAttribute(ATTR.AccessMode, entry.AccessMode)
					table.clear(entry.FriendCache)
					sendToast(player, "Info", string.format("Vehicle access set to: %s", string.upper(entry.AccessMode)))
				end
				return
			elseif cmd == "EnterSeat" then
				if typeof(arg1) ~= "Instance" or not arg1:IsA("Model") or typeof(arg2) ~= "number" then
					return
				end
				local entry = activeByPickupModel[arg1 :: Model]
				if not entry or not entry.PickupChassis.Parent then
					return
				end
				if not canPlayerAccessVehicle(entry, player) then
					sendToast(player, "Danger", string.format("Vehicle locked (%s only).", entry.AccessMode))
					return
				end
				local seatIdx = math.floor(arg2)
				if seatIdx < 1 or seatIdx > #entry.Seats then
					return
				end
				local char = player.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if not char or not hum or not hrp or not hrp:IsA("BasePart") or hum.Health <= 0 or hum.SeatPart ~= nil then
					return
				end
				if (hrp.Position - entry.PickupChassis.Position).Magnitude > 22.0 then
					sendToast(player, "Info", "Move closer to the vehicle to enter.")
					return
				end
				local targetSeat = entry.Seats[seatIdx]
				if targetSeat.Occupant ~= nil then
					sendToast(player, "Info", "That seat is already occupied.")
					return
				end
				targetSeat.Disabled = false
				setModelCollisionGroup(char, DRIVER_COLLISION_GROUP)
				setCharacterMasslessForSeat(char, true)
				if seatIdx == 1 then
					pcall(function()
						entry.PickupChassis:SetNetworkOwner(player)
						if entry.TrailerChassis then
							entry.TrailerChassis:SetNetworkOwner(player)
						end
					end)
				end
				targetSeat:Sit(hum)
				hum.Sit = true
				return
			end

			local entry, curIdx = findEntryForSeatedPlayer(player)
			-- Fallback lookup if client sent ExitSeat right after hum.SeatPart cleared
			if (not entry or curIdx == 0) and cmd == "ExitSeat" then
				local pChar = player.Character
				local pHum = if pChar then pChar:FindFirstChildOfClass("Humanoid") else nil
				if typeof(arg1) == "Instance" and arg1:IsA("Model") then
					local candEntry = activeByPickupModel[arg1 :: Model]
					if candEntry and pHum then
						for idx, sObj in candEntry.Seats do
							if sObj.Occupant == pHum then
								entry = candEntry
								curIdx = idx
								break
							end
						end
					end
				end
				if (not entry or curIdx == 0) and pHum then
					for _, candEntry in activeByPickupModel do
						for idx, sObj in candEntry.Seats do
							if sObj.Occupant == pHum then
								entry = candEntry
								curIdx = idx
								break
							end
						end
						if entry then
							break
						end
					end
				end
			end
			if not entry or curIdx == 0 then
				return
			end
			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not char or not hum or not hrp or not hrp:IsA("BasePart") then
				return
			end

			if cmd == "SteerSync" and curIdx == 1 and typeof(arg1) == "number" then
				local clamped = math.clamp(arg1, -math.rad(45), math.rad(45))
				entry.PickupModel:SetAttribute(ATTR.SteerAngleRad, clamped)
			elseif cmd == "AimSync" and curIdx >= 2 and typeof(arg1) == "Vector3" then
				local v = arg1 :: Vector3
				if v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude > 0.1 then
					char:SetAttribute("DriveByAimDir", v.Unit)
				end
			elseif cmd == "SwitchSeat" and typeof(arg1) == "number" then
				local targetIdx = math.floor(arg1)
				if targetIdx < 1 or targetIdx > #entry.Seats or targetIdx == curIdx then
					return
				end
				local targetSeat = entry.Seats[targetIdx]
				if targetSeat.Occupant ~= nil then
					sendToast(player, "Info", "That seat is occupied.")
					return
				end
				local oldSeat = entry.Seats[curIdx]
				switchingChars[char] = true
				switchGraceUntil[char] = os.clock() + 0.65
				detachSeatWeld(oldSeat)
				hum.Sit = false
				hum:ChangeState(Enum.HumanoidStateType.GettingUp)
				-- Brief yield lets Roblox cleanly finish Seated(false) before binding the new seat (critical for Passenger -> Driver)
				task.delay(0.06, function()
					if hum.Parent and targetSeat.Parent and targetSeat.Occupant == nil and hum.Health > 0 then
						targetSeat.Disabled = false
						setModelCollisionGroup(char, DRIVER_COLLISION_GROUP)
						setCharacterMasslessForSeat(char, true)
						-- Keep player aligned with moving seat so high-speed lane switches never lag behind the cab
						if entry.PickupChassis.Parent then
							char:PivotTo(targetSeat.CFrame * CFrame.new(0, 1.4, 0))
							local cVel = entry.PickupChassis.AssemblyLinearVelocity
							for _, pName in { "HumanoidRootPart", "UpperTorso", "LowerTorso" } do
								local part = char:FindFirstChild(pName)
								if part and part:IsA("BasePart") then
									part.AssemblyLinearVelocity = cVel
								end
							end
						end
						if targetIdx == 1 then
							pcall(function()
								entry.PickupChassis:SetNetworkOwner(player)
								if entry.TrailerChassis then
									entry.TrailerChassis:SetNetworkOwner(player)
								end
							end)
						end
						targetSeat:Sit(hum)
						hum.Sit = true
						task.delay(0.25, function()
							switchingChars[char] = nil
						end)
					else
						switchingChars[char] = nil
						if hrp.Parent and entry.PickupChassis.Parent then
							placeCharacterAtExitSide(entry, char, hrp, curIdx)
							setModelCollisionGroup(char, "Default")
						end
					end
				end)
			elseif cmd == "ExitSeat" then
				local oldSeat = entry.Seats[curIdx]
				detachSeatWeld(oldSeat)
				hum.Sit = false
			end
		end)
	end

	if lightToggleRemote then
		lightToggleRemote.OnServerEvent:Connect(function(player: Player, kind: unknown, state: unknown)
			local entry, curIdx = findEntryForSeatedPlayer(player)
			if not entry or curIdx ~= 1 then
				return
			end
			if kind == "Headlights" and typeof(state) == "boolean" then
				applyHeadlightsState(entry, state)
			elseif kind == "Brake" and typeof(state) == "boolean" then
				applyBrakeLightsState(entry, state)
			elseif kind == "ExitVehicle" then
				local char = player.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if hum then
					detachSeatWeld(entry.Seat)
					hum.Sit = false
				end
			end
		end)
	end

	if cargoActionRemote then
		cargoActionRemote.OnServerEvent:Connect(function(player: Player, payload: unknown)
			if not isDevAllowed(player) or typeof(payload) ~= "table" then
				return
			end
			local req = payload :: { [string]: unknown }
			local trailerId = req.TrailerId
			if typeof(trailerId) ~= "string" then
				return
			end
			local entry = activeByTrailerId[trailerId]
			if not entry or not entry.TrailerChassis.Parent then
				return
			end
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not hrp or not hrp:IsA("BasePart") or (hrp.Position - entry.TrailerChassis.Position).Magnitude > 22.0 then
				sendToast(player, "Danger", "Move closer to the trailer tailgate to transfer cargo.")
				return
			end

			local action = req.Action
			if action == "DepositAllUnsecured" then
				local extracted, total = BackpackService.ExtractAllUnsecuredForDrop(player)
				if total <= 0 then
					sendToast(player, "Info", "No unsecured loot in your backpack to load.")
					sendCargoSnapshot(player, entry)
					return
				end
				for matId, qty in extracted do
					entry.CargoMaterials[matId] = (entry.CargoMaterials[matId] or 0) + qty
				end
				refreshTrailerCargoVisuals(entry)
				sendToast(player, "Safe", string.format("Loaded %d loot item(s) onto the trailer bed.", total))
				sendCargoSnapshot(player, entry)
			elseif action == "WithdrawAll" then
				local moved = 0
				local nextCargo = table.clone(entry.CargoMaterials)
				for matId, qty in entry.CargoMaterials do
					if qty > 0 then
						local added = BackpackService.AddUnsecuredMaterial(player, matId, qty)
						moved += added
						nextCargo[matId] = if added < qty then qty - added else nil
						-- Stop at the first item that does not fit, or every leftover fires its own bag full toast
						if added < qty then
							break
						end
					end
				end
				table.clear(entry.CargoMaterials)
				for matId, qty in nextCargo do
					entry.CargoMaterials[matId] = qty
				end
				refreshTrailerCargoVisuals(entry)
				if moved > 0 then
					sendToast(player, "Safe", string.format("Took %d loot item(s) from the trailer into backpack.", moved))
				end
				sendCargoSnapshot(player, entry)
			elseif action == "DepositOne" then
				local matId = req.MaterialId
				if typeof(matId) ~= "string" or matId == "" then
					return
				end
				if (entry.CargoMaterials[matId] or 0) == 0 and countStacks(entry.CargoMaterials) >= VehicleConfig.Trailer.MaxCargoStacks then
					sendToast(player, "Danger", "Trailer cargo bed is full.")
					return
				end
				if BackpackService.ConsumeMaterials(player, { [matId] = 1 }) then
					entry.CargoMaterials[matId] = (entry.CargoMaterials[matId] or 0) + 1
					refreshTrailerCargoVisuals(entry)
					sendCargoSnapshot(player, entry)
				end
			elseif action == "WithdrawOne" then
				local matId = req.MaterialId
				if typeof(matId) ~= "string" or (entry.CargoMaterials[matId] or 0) <= 0 then
					return
				end
				if BackpackService.AddUnsecuredMaterial(player, matId, 1) <= 0 then
					return
				end
				entry.CargoMaterials[matId] -= 1
				if entry.CargoMaterials[matId] <= 0 then
					entry.CargoMaterials[matId] = nil
				end
				refreshTrailerCargoVisuals(entry)
				sendCargoSnapshot(player, entry)
			end
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		DevVehicleService.DespawnPlayerVehicle(player, true)
	end)

	-- Speed-scaled vehicle impact knockback, ragdoll, and limb-specific damage for Monsters, NPCs, Bandits, and Players
	local function processVehicleImpact(entry: ActiveVehicleEntry, targetModel: Model, vel: Vector3, preferredPartName: string?)
		local chassis = entry.PickupChassis
		if not chassis.Parent or not targetModel.Parent then
			return
		end
		if targetModel:GetAttribute("InvulnerableNpc") == true or targetModel:GetAttribute("ShelterNpcShopId") ~= nil then
			return
		end
		if targetModel == entry.RootModel or targetModel == entry.PickupModel or targetModel == entry.TrailerModel then
			return
		end
		for _, seat in entry.Seats do
			if seat.Occupant and targetModel == seat.Occupant.Parent then
				return
			end
		end
		-- Prevent a moving vehicle from hitting its own driver/passenger mid seat-switch
		if switchingChars[targetModel] or os.clock() < (switchGraceUntil[targetModel] or 0) or targetModel:GetAttribute("IsInVehicle") == true then
			return
		end

		local now = os.clock()
		local flatVel = Vector3.new(vel.X, 0, vel.Z)
		local speed = flatVel.Magnitude
		if speed < 2.5 then
			return
		end

		local cooldownSec = if speed < 12.0 then 0.45 else 0.95
		local lastHit = impactCooldowns[targetModel]
		if lastHit and (now - lastHit) < cooldownSec then
			return
		end

		local hum = targetModel:FindFirstChildOfClass("Humanoid")
		local hrp = targetModel:FindFirstChild("HumanoidRootPart") or targetModel:FindFirstChild("LowerTorso") or targetModel.PrimaryPart
		if not hum or hum.Health <= 0 or hum.SeatPart ~= nil or not hrp or not hrp:IsA("BasePart") then
			return
		end
		-- Skip stationary pinned hub shopkeepers & guards
		if hrp:FindFirstChild("StationPinAtt") or hrp:FindFirstChild("GuardPinAtt") then
			return
		end

		impactCooldowns[targetModel] = now
		playVehicleBodyThud(hrp.Position, speed, false)

		local velDir = flatVel.Unit
		local awayVec = Vector3.new(hrp.Position.X - chassis.Position.X, 0, hrp.Position.Z - chassis.Position.Z)
		local awayDir = if awayVec.Magnitude > 0.1 then awayVec.Unit else velDir
		local impactDir = (velDir * 0.72 + awayDir * 0.28).Unit

		-- Grounded yet punchy knockback: clears ground friction so hits visibly throw targets without sky-rocketing
		local isSlowBump = speed < 12.0
		local horizLaunch = if isSlowBump then (speed * 1.15 + 7.5) else (speed * 1.25 + 12.0)
		local upLaunch = if isSlowBump then 4.0 else math.clamp(speed * 0.28 + 5.5, 6.5, 22.0)
		local launchVel = impactDir * horizLaunch + Vector3.new(0, upLaunch, 0)
		local ragdollSec = if isSlowBump then 0.6 else math.clamp(1.0 + speed * 0.03, 1.1, 3.2)

		local isMonster = targetModel:GetAttribute("MonsterSpeciesId") ~= nil
			or targetModel:GetAttribute("IsMonster") == true
			or string.find(targetModel.Name, "Monster_") ~= nil

		if isMonster then
			local hitOrigin = hrp.Position
			MonsterAiService.LaunchRadial(hitOrigin, 8.5, ragdollSec, function(_pos: Vector3): Vector3
				return launchVel
			end, true)
			if speed >= 8.0 then
				local driverOcc = entry.Seat.Occupant
				local driverPlr = if driverOcc and driverOcc.Parent and driverOcc.Parent:IsA("Model")
					then Players:GetPlayerFromCharacter(driverOcc.Parent)
					else entry.Owner
				local hitInst = if preferredPartName then targetModel:FindFirstChild(preferredPartName, true) else nil
				local hitPartObj: BasePart = if hitInst and hitInst:IsA("BasePart") then hitInst else hrp
				local dmg = math.clamp((speed - 5.0) * 1.35, 6.0, 95.0)
				local tearPower = math.clamp(speed * 1.25, 10.0, 90.0)
				local hitRes = MonsterComponentService.ApplyHit(
					driverPlr,
					targetModel,
					hitPartObj,
					dmg,
					tearPower,
					0.35,
					1.15,
					hitPartObj.Position,
					-impactDir,
					"Pickup4x4"
				)
				if not hitRes then
					hum:TakeDamage(dmg)
				end
			end
		else
			local targetPlayer = Players:GetPlayerFromCharacter(targetModel)
			local targetMode: "FullRagdoll" | "Stumble" = if speed >= 16.0 then "FullRagdoll" else "Stumble"
			RagdollRigSetup.SetCharacterMode(targetModel, targetMode)

			if targetPlayer and impactLaunchRemote then
				impactLaunchRemote:FireClient(targetPlayer, launchVel)
			else
				-- Release Running ground friction immediately on server-owned NPCs/Bandits so frame-0 knockback launches cleanly
				local function applyNpcLaunch()
					if not targetModel.Parent or hum.Health <= 0 then
						return
					end
					if targetMode == "FullRagdoll" or speed >= 12.0 then
						hum:ChangeState(Enum.HumanoidStateType.Physics)
					end
					for _, pName in { "HumanoidRootPart", "UpperTorso", "LowerTorso" } do
						local limb = targetModel:FindFirstChild(pName)
						if limb and limb:IsA("BasePart") and not limb.Anchored then
							limb.AssemblyLinearVelocity = launchVel
						end
					end
				end
				applyNpcLaunch()
				if targetMode == "FullRagdoll" then
					task.defer(applyNpcLaunch)
				end
			end

			if speed >= 12.0 then
				local allowDamage = true
				if targetPlayer then
					local driverOcc = entry.Seat.Occupant
					local driverInst = if driverOcc then driverOcc.Parent else entry.Owner.Character
					local driverChar: Model? = if driverInst and driverInst:IsA("Model") then driverInst else nil
					-- Fail safe when no attacker model exists so unattributed rolls do not bypass Safe Shelter checks
					allowDamage = if driverChar then ZoneService.IsPvpAllowed(driverChar, targetModel) else false
				end
				if allowDamage then
					local bumperPos = chassis.Position + velDir * 7.5
					local hitLimb = resolveHitLimb(targetModel, bumperPos, preferredPartName)
					local limbMult = VALID_LIMB_MULT[hitLimb] or 1.0
					local baseDmg = if speed >= 24.0
						then math.clamp((speed - 20.0) * 0.75 + 8.0, 12.0, 56.0)
						else math.clamp((speed - 10.0) * 0.75, 4.0, 12.0)
					local finalDmg = baseDmg * limbMult
					if LimbHealthService.IsTracked(targetModel) then
						local driverOcc = entry.Seat.Occupant
						local driverPlr = if driverOcc and driverOcc.Parent and driverOcc.Parent:IsA("Model")
							then Players:GetPlayerFromCharacter(driverOcc.Parent)
							else entry.Owner
						if driverPlr then
							LimbHealthService.RecordAttacker(targetModel, driverPlr)
						end
						-- Apply BOTH limb damage (fracture/status) AND Vitality/HP drain (ApplyBulletWound)
						LimbHealthService.ApplyLimbDamage(targetModel, hitLimb :: any, finalDmg)
						local bleedAdd = if speed >= 24.0 then 3.0 else 0.8
						LimbHealthService.ApplyBulletWound(targetModel, hitLimb :: any, Vector3.zero, Vector3.yAxis, finalDmg, bleedAdd, true)
					else
						hum:TakeDamage(finalDmg)
					end
				end
			end

			-- Recover standing posture after tumbling unless killed or downed
			task.delay(ragdollSec, function()
				if targetModel.Parent and hum.Health > 0 then
					local downed = targetModel:GetAttribute(SurvivalTypes.Attributes.DownedState)
					if downed == nil or downed == "" or downed == "None" then
						RagdollRigSetup.SetCharacterMode(targetModel, "ActiveWalk")
					end
				end
			end)
		end
	end

	-- Accept instant bumper-hit reports from the active driver client after strict distance & occupancy checks
	if impactReportRemote then
		impactReportRemote.OnServerEvent:Connect(function(player: Player, targetInst: unknown, rawVel: unknown, rawPartName: unknown)
			if typeof(targetInst) ~= "Instance" or not targetInst:IsA("Model") or typeof(rawVel) ~= "Vector3" then
				return
			end
			-- Look up the vehicle the reporter is actually driving so non-owner drivers register hits too
			local entry, curIdx = findEntryForSeatedPlayer(player)
			if not entry or curIdx ~= 1 or not entry.PickupChassis.Parent then
				return
			end
			local targetModel = targetInst :: Model
			local hrp = targetModel:FindFirstChild("HumanoidRootPart") or targetModel:FindFirstChild("LowerTorso") or targetModel.PrimaryPart
			if not hrp or not hrp:IsA("BasePart") or not targetModel:IsDescendantOf(Workspace) then
				return
			end
			local maxSpeed = VehicleConfig.Pickup.MaxForwardSpeed * 1.25
			local clientVel = rawVel :: Vector3
			if clientVel.Magnitude ~= clientVel.Magnitude or clientVel.Magnitude > maxSpeed then
				return
			end
			local srvVel = entry.PickupChassis.AssemblyLinearVelocity
			local effVel = if clientVel.Magnitude > srvVel.Magnitude then clientVel else srvVel
			local flatSpeed = Vector3.new(effVel.X, 0, effVel.Z).Magnitude
			if flatSpeed < 2.5 then
				return
			end
			local maxReach = 28.0 + flatSpeed * 0.14
			if (hrp.Position - entry.PickupChassis.Position).Magnitude > maxReach then
				return
			end
			local prefPart = if typeof(rawPartName) == "string" then rawPartName else nil
			processVehicleImpact(entry, targetModel, effVel, prefPart)
		end)
	end

	-- Server Heartbeat: ragdoll/downed auto-eject failsafe (0.15s) + impact sweep fallback
	local ejectAccum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		ejectAccum += dt
		if ejectAccum >= 0.15 then
			ejectAccum = 0.0
			for _, entry in activeByPickupModel do
				if not entry.PickupChassis.Parent then
					continue
				end
				for sIdx, seatObj in entry.Seats do
					local occ = seatObj.Occupant
					local occChar = if occ and occ.Parent and occ.Parent:IsA("Model") then occ.Parent else nil
					if not occ or not occChar or switchingChars[occChar] or os.clock() < (switchGraceUntil[occChar] or 0) then
						continue
					end
					local isRagdolled = occChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
						or occChar:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
						or occChar:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
						or LimbHealthService.IsDowned(occChar)
						or occ.Health <= 0
					if isRagdolled then
						detachSeatWeld(seatObj)
						occ.Sit = false
						local occHrp = occChar:FindFirstChild("HumanoidRootPart")
						if occHrp and occHrp:IsA("BasePart") then
							placeCharacterAtExitSide(entry, occChar, occHrp, sIdx)
						end
					end
				end
			end
		end

		for _, entry in activeByUserId do
			local chassis = entry.PickupChassis
			if not chassis.Parent then
				continue
			end
			local vel = chassis.AssemblyLinearVelocity
			local flatVel = Vector3.new(vel.X, 0, vel.Z)
			local speed = flatVel.Magnitude
			if speed < 2.5 then
				continue
			end

			local excludes: { Instance } = { entry.RootModel }
			for _, seat in entry.Seats do
				if seat.Occupant and seat.Occupant.Parent then
					table.insert(excludes, seat.Occupant.Parent)
				end
			end

			local ovParams = OverlapParams.new()
			ovParams.FilterType = Enum.RaycastFilterType.Exclude
			ovParams.FilterDescendantsInstances = excludes

			local extraAhead = math.clamp(speed * 0.05, 0.0, 4.5)
			local sweepCF = chassis.CFrame * CFrame.new(0, 1.5, -0.5 - extraAhead * 0.5)
			local parts = Workspace:GetPartBoundsInBox(sweepCF, Vector3.new(8.6, 5.2, 20.6 + extraAhead), ovParams)
			local seenModels: { [Model]: boolean } = {}

			for _, hitPart in parts do
				local targetModel = hitPart:FindFirstAncestorOfClass("Model")
				if not targetModel or seenModels[targetModel] then
					continue
				end
				seenModels[targetModel] = true
				processVehicleImpact(entry, targetModel, vel, hitPart.Name)
			end

			-- Per-wheel tire run-over crush check ("kelindes"): deals heavy crush damage to the exact limb under the wheel
			if speed >= 5.0 then
				local nowRun = os.clock()
				local wheelSpecs: { { Base: BasePart, Wheels: { WheelMountDef } } } = {
					{ Base = chassis, Wheels = VehicleConfig.Pickup.Wheels },
				}
				if entry.TrailerChassis and entry.TrailerChassis.Parent and entry.IsTrailerAttached then
					table.insert(wheelSpecs, { Base = entry.TrailerChassis, Wheels = VehicleConfig.Trailer.Wheels })
				end
				for _, ws in wheelSpecs do
					for _, w in ws.Wheels do
						local wCF = ws.Base.CFrame * CFrame.new(w.LocalPos.X, -2.2, w.LocalPos.Z)
						local wParts = Workspace:GetPartBoundsInBox(wCF, Vector3.new(2.0, 2.8, 3.6), ovParams)
						for _, wp in wParts do
							local tModel = wp:FindFirstAncestorOfClass("Model")
							if not tModel or tModel == entry.RootModel or tModel == entry.PickupModel or tModel == entry.TrailerModel then
								continue
							end
							if tModel:GetAttribute("InvulnerableNpc") == true or tModel:GetAttribute("ShelterNpcShopId") ~= nil then
								continue
							end
							if switchingChars[tModel] or nowRun < (switchGraceUntil[tModel] or 0) or tModel:GetAttribute("IsInVehicle") == true then
								continue
							end
							local lastRun = runOverCooldowns[tModel]
							if lastRun and (nowRun - lastRun) < 0.55 then
								continue
							end
							local tHum = tModel:FindFirstChildOfClass("Humanoid")
							local tHrp = tModel:FindFirstChild("HumanoidRootPart") or tModel:FindFirstChild("LowerTorso") or tModel.PrimaryPart
							if not tHum or tHum.Health <= 0 or tHum.SeatPart ~= nil or not tHrp or not tHrp:IsA("BasePart") then
								continue
							end
							if tHrp:FindFirstChild("StationPinAtt") or tHrp:FindFirstChild("GuardPinAtt") then
								continue
							end

							local tPlayer = Players:GetPlayerFromCharacter(tModel)
							if tPlayer then
								local driverOcc = entry.Seat.Occupant
								local driverInst = if driverOcc then driverOcc.Parent else entry.Owner.Character
								local driverChar: Model? = if driverInst and driverInst:IsA("Model") then driverInst else nil
								if not driverChar or not ZoneService.IsPvpAllowed(driverChar, tModel) then
									continue
								end
							end

							runOverCooldowns[tModel] = nowRun
							playVehicleBodyThud(wCF.Position, speed, true)
							local crushLimb = resolveHitLimb(tModel, wCF.Position, wp.Name)
							local crushMult = VALID_LIMB_MULT[crushLimb] or 1.0
							local crushDmg = math.clamp(14.0 + speed * 0.9, 16.0, 75.0) * crushMult

							local isMonster = tModel:GetAttribute("MonsterSpeciesId") ~= nil
								or tModel:GetAttribute("IsMonster") == true
								or string.find(tModel.Name, "Monster_") ~= nil
							if isMonster then
								local driverOcc = entry.Seat.Occupant
								local driverPlr = if driverOcc and driverOcc.Parent and driverOcc.Parent:IsA("Model")
									then Players:GetPlayerFromCharacter(driverOcc.Parent)
									else entry.Owner
								local mHitRes = MonsterComponentService.ApplyHit(
									driverPlr,
									tModel,
									wp,
									crushDmg,
									crushDmg * 1.2,
									0.40,
									1.20,
									wp.Position,
									Vector3.yAxis,
									"Pickup4x4_Tire"
								)
								if not mHitRes then
									tHum:TakeDamage(crushDmg)
								end
							else
								RagdollRigSetup.SetCharacterMode(tModel, "FullRagdoll")
								if LimbHealthService.IsTracked(tModel) then
									local driverOcc = entry.Seat.Occupant
									local driverPlr = if driverOcc and driverOcc.Parent and driverOcc.Parent:IsA("Model")
										then Players:GetPlayerFromCharacter(driverOcc.Parent)
										else entry.Owner
									if driverPlr then
										LimbHealthService.RecordAttacker(tModel, driverPlr)
									end
									LimbHealthService.ApplyLimbDamage(tModel, crushLimb :: any, crushDmg)
									LimbHealthService.ApplyBulletWound(tModel, crushLimb :: any, Vector3.zero, Vector3.yAxis, crushDmg, 4.5, true)
								else
									tHum:TakeDamage(crushDmg)
								end
								if tPlayer then
									sendToast(tPlayer, "Danger", string.format("Run over! Heavy crush damage to %s.", crushLimb))
								end
							end
						end
					end
				end
			end
		end
	end)
end

return DevVehicleService
