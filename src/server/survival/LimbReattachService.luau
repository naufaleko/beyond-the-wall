--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))

type LimbRegion = LimbTypes.LimbRegion
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type HeldLimbSoftJoint = {
	Constraint: AnimationConstraint,
	Socket: BallSocketConstraint,
	Attachment0: Attachment,
	Attachment1: Attachment,
	Ramp: number,
	BetaAngularStrength: boolean,
	BetaAngularDamping: boolean,
}

type HeldLimbSession = {
	Carrier: Player,
	CarrierChar: Model,
	Piece: Model,
	OwnerChar: Model,
	Region: LimbRegion,
	RootLimb: string,
	Weld: WeldConstraint,
	SavedCollide: { [BasePart]: boolean },
	SavedMassless: { [BasePart]: boolean },
	SoftLimitJoints: { HeldLimbSoftJoint },
	ExpiresAt: number,
}

type AttachHoldSession = {
	ActorChar: Model,
	Piece: Model,
	TargetChar: Model,
	Region: LimbRegion,
	RootLimb: string,
	StartedAt: number,
	IsMobile: boolean,
	IsSelf: boolean,
}

local ATTR = SurvivalTypes.Attributes
local REATTACH = MedicalConfig.LimbReattach
local TICK_SEC = 0.25

local REGION_DISPLAY_NAME: { [string]: string } = table.freeze({
	LeftLeg = "Left Leg",
	RightLeg = "Right Leg",
	LeftArm = "Left Arm",
	RightArm = "Right Arm",
})

local VALID_PERIPHERAL_REGIONS: { [string]: boolean } = table.freeze({
	LeftLeg = true,
	RightLeg = true,
	LeftArm = true,
	RightArm = true,
})

local LimbReattachService = {}

local heldByPlayer: { [Player]: HeldLimbSession } = {}
local heldByPiece: { [Model]: HeldLimbSession } = {}
local attachHolds: { [Player]: AttachHoldSession } = {}
local remotes: SurvivalRemoteBundle? = nil
local started = false

local function probeProperty(instance: Instance, propertyName: string): boolean
	local ok = pcall(function()
		local _ = (instance :: any)[propertyName]
	end)
	return ok
end

local function computeLimitRamp(currentDeg: number, limitDeg: number, startZoneFraction: number): number
	if limitDeg <= 0.0 or startZoneFraction <= 0.0 then
		return 0.0
	end
	local startDeg = limitDeg * (1.0 - math.clamp(startZoneFraction, 0.01, 0.95))
	local rampRange = math.max(limitDeg - startDeg, 0.001)
	return math.clamp((currentDeg - startDeg) / rampRange, 0.0, 1.0)
end

local function resolveHeldLimbSoftRamp(joint: HeldLimbSoftJoint): number
	local socket = joint.Socket
	if not socket.LimitsEnabled then
		return 0.0
	end

	local relative = joint.Attachment0.WorldCFrame:ToObjectSpace(joint.Attachment1.WorldCFrame)
	local _, totalAngle = relative:ToAxisAngle()
	local cfg = RagdollConfig.HeldLimbSoftLimit
	local coneRamp = computeLimitRamp(
		math.deg(totalAngle),
		socket.UpperAngle,
		cfg.StartZoneFraction
	)

	if not socket.TwistLimitsEnabled then
		return coneRamp
	end

	local _, _, twistAngle = relative:ToEulerAnglesYXZ()
	local twistDeg = math.deg(math.abs(twistAngle))
	local twistLimit = math.max(socket.TwistUpperAngle, -socket.TwistLowerAngle)
	local twistRamp = computeLimitRamp(
		twistDeg,
		twistLimit,
		cfg.StartZoneFraction
	)
	return math.max(coneRamp, twistRamp)
end

local function applyHeldLimbSoftRamp(joint: HeldLimbSoftJoint)
	local cfg = RagdollConfig.HeldLimbSoftLimit
	local ramp = joint.Ramp
	local torque = cfg.BaseTorque * (1.0 + ramp * (cfg.TorqueMultiplier - 1.0))
	local strength = cfg.BaseAngularStrength * (1.0 + ramp * (cfg.StrengthMultiplier - 1.0))
	local damping = cfg.BaseAngularDamping * (1.0 + ramp * (cfg.DampingMultiplier - 1.0))

	joint.Constraint.MaxTorque = torque
	joint.Constraint.MaxForce = 0
	local dynamicConstraint = joint.Constraint :: any
	if joint.BetaAngularStrength then
		dynamicConstraint.AngularStrength = strength
	end
	if joint.BetaAngularDamping then
		dynamicConstraint.AngularDamping = damping
	end
end

local function createHeldLimbSoftLimits(piece: Model): { HeldLimbSoftJoint }
	local cfg = RagdollConfig.HeldLimbSoftLimit
	local joints: { HeldLimbSoftJoint } = {}
	if not cfg.Enabled then
		return joints
	end

	for _, desc in piece:GetDescendants() do
		if not desc:IsA("BallSocketConstraint") or desc.Name ~= "DebrisRagdollJoint" then
			continue
		end
		local att0 = desc.Attachment0
		local att1 = desc.Attachment1
		if not att0 or not att1 or not desc.Parent then
			continue
		end

		local constraint = Instance.new("AnimationConstraint")
		constraint.Name = "HeldLimbSoftLimit"
		constraint.Attachment0 = att0
		constraint.Attachment1 = att1
		constraint.Transform = att0.WorldCFrame:ToObjectSpace(att1.WorldCFrame).Rotation
		constraint.IsKinematic = false
		constraint.Enabled = true
		constraint.MaxTorque = cfg.BaseTorque
		constraint.MaxForce = 0
		constraint.Parent = desc.Parent

		local betaStrength = probeProperty(constraint, "AngularStrength")
		local betaDamping = probeProperty(constraint, "AngularDamping")
		local dynamicConstraint = constraint :: any
		if betaStrength then
			dynamicConstraint.AngularStrength = cfg.BaseAngularStrength
		end
		if betaDamping then
			dynamicConstraint.AngularDamping = cfg.BaseAngularDamping
		end

		local joint: HeldLimbSoftJoint = {
			Constraint = constraint,
			Socket = desc,
			Attachment0 = att0,
			Attachment1 = att1,
			Ramp = 0.0,
			BetaAngularStrength = betaStrength,
			BetaAngularDamping = betaDamping,
		}
		table.insert(joints, joint)
		applyHeldLimbSoftRamp(joint)
	end
	return joints
end

local function updateHeldLimbSoftLimits(session: HeldLimbSession, dt: number)
	if not RagdollConfig.HeldLimbSoftLimit.Enabled then
		return
	end
	local smoothingAlpha = 1.0
		- math.exp(-RagdollConfig.HeldLimbSoftLimit.SmoothingRate * math.max(dt, 0.0))

	for _, joint in session.SoftLimitJoints do
		local targetRamp = resolveHeldLimbSoftRamp(joint)
		joint.Ramp += (targetRamp - joint.Ramp) * smoothingAlpha
		if math.abs(targetRamp - joint.Ramp) < 0.001 then
			joint.Ramp = targetRamp
		end
		applyHeldLimbSoftRamp(joint)
	end
end

local function toast(player: Player?, category: string, message: string)
	local bundle = remotes
	if bundle and player and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function displayName(character: Model): string
	local player = Players:GetPlayerFromCharacter(character)
	return if player then player.DisplayName else character.Name
end

local function regionLabel(region: string): string
	return REGION_DISPLAY_NAME[region] or region
end

local function isAlive(character: Model?): boolean
	if not character or not character:IsDescendantOf(Workspace) then
		return false
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil
		and hum.Health > 0
		and character:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
		and character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) ~= true
end

local function getTorso(character: Model): BasePart?
	local p = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

local function horizontalDistance(a: Vector3, b: Vector3): (number, number)
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz), math.abs(a.Y - b.Y)
end

local function getPiecePrimary(piece: Model): BasePart?
	local primary = piece.PrimaryPart
	if primary and primary.Parent then
		return primary
	end
	local fallback = piece:FindFirstChildWhichIsA("BasePart")
	return fallback
end

local function readPieceMeta(piece: Model): (Model?, LimbRegion?, string?, number)
	local folder = Workspace:FindFirstChild("SeveredLimbDebris")
	if not folder or piece.Parent ~= folder then
		return nil, nil, nil, 0.0
	end
	local ownerRef = piece:FindFirstChild("SeveredOwnerModel")
	if not ownerRef or not ownerRef:IsA("ObjectValue") or typeof(ownerRef.Value) ~= "Instance" or not ownerRef.Value:IsA("Model") then
		return nil, nil, nil, 0.0
	end
	local rawRegion = piece:GetAttribute(ATTR.SeveredPieceRegion)
	local rawRoot = piece:GetAttribute(ATTR.SeveredPieceRootLimb)
	local rawExp = piece:GetAttribute(ATTR.SeveredPieceExpiresAt)
	if typeof(rawRegion) ~= "string" or not VALID_PERIPHERAL_REGIONS[rawRegion] then
		return nil, nil, nil, 0.0
	end
	local rootLimb = if typeof(rawRoot) == "string" and rawRoot ~= "" then rawRoot else rawRegion
	local expiresAt = if typeof(rawExp) == "number" then rawExp else (Workspace:GetServerTimeNow() + 10.0)
	return ownerRef.Value :: Model, rawRegion :: LimbRegion, rootLimb, expiresAt
end

local function setDownedActionTarget(char: Model, target: Model?)
	for _, child in char:GetChildren() do
		if child.Name == "DownedActionTarget" and child:IsA("ObjectValue") then
			child:Destroy()
		end
	end
	if target then
		local val = Instance.new("ObjectValue")
		val.Name = "DownedActionTarget"
		val.Value = target
		val.Parent = char
	end
end

local function clearAttachHold(player: Player)
	local prev = attachHolds[player]
	attachHolds[player] = nil
	local uid = tostring(player.UserId)
	if prev and prev.TargetChar.Parent and prev.TargetChar:GetAttribute(ATTR.BeingTreatedBy) == uid then
		prev.TargetChar:SetAttribute(ATTR.BeingTreatedBy, "")
	end
	local charsToClean: { Model } = {}
	if prev and prev.ActorChar.Parent then
		table.insert(charsToClean, prev.ActorChar)
	end
	local curChar = player.Character
	if curChar and curChar.Parent and (not prev or curChar ~= prev.ActorChar) then
		table.insert(charsToClean, curChar)
	end
	for _, char in charsToClean do
		local cur = char:GetAttribute(ATTR.DownedActorAction)
		if cur == "Reattach" then
			char:SetAttribute(ATTR.DownedActorAction, "")
			char:SetAttribute("SurvivalReattachIsSelf", false)
			char:SetAttribute("SurvivalReattachIsMobile", false)
			setDownedActionTarget(char, nil)
		elseif cur ~= "Revive" and cur ~= "Rob" then
			setDownedActionTarget(char, nil)
		end
	end
end

local function clearCarryAttributes(char: Model)
	if not char.Parent then
		return
	end
	char:SetAttribute(ATTR.CarryingLimbRegion, "")
	char:SetAttribute(ATTR.CarryingLimbOwnerName, "")
	char:SetAttribute(ATTR.CarryingLimbRootPart, "")
	char:SetAttribute(ATTR.CarryingLimbExpiresAt, 0)
end

local function releaseHeldLimb(session: HeldLimbSession, destroyPiece: boolean, reason: string?)
	if heldByPlayer[session.Carrier] ~= session then
		return
	end
	clearAttachHold(session.Carrier)
	heldByPlayer[session.Carrier] = nil
	if heldByPiece[session.Piece] == session then
		heldByPiece[session.Piece] = nil
	end

	if session.Weld.Parent then
		session.Weld:Destroy()
	end
	for _, joint in session.SoftLimitJoints do
		if joint.Constraint.Parent then
			joint.Constraint:Destroy()
		end
	end
	table.clear(session.SoftLimitJoints)
	clearCarryAttributes(session.CarrierChar)

	if destroyPiece then
		if session.Piece.Parent then
			session.Piece:Destroy()
		end
	elseif session.Piece.Parent then
		session.Piece:SetAttribute(ATTR.SeveredPieceHeldBy, "")
		for part, prevCol in session.SavedCollide do
			if part.Parent then
				part.CanCollide = prevCol
			end
		end
		for part, prevMassless in session.SavedMassless do
			if part.Parent then
				part.Massless = prevMassless
			end
		end

		local carrierTorso = getTorso(session.CarrierChar)
		local primary = getPiecePrimary(session.Piece)
		if carrierTorso and primary then
			local dropPos = carrierTorso.Position + carrierTorso.CFrame.LookVector * 1.8 - Vector3.new(0, 1.2, 0)
			session.Piece:PivotTo(CFrame.new(dropPos))
			for _, desc in session.Piece:GetDescendants() do
				if desc:IsA("BasePart") and not desc.Anchored then
					desc.AssemblyLinearVelocity = Vector3.zero
					desc.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end
	end

	if reason then
		toast(session.Carrier, "Info", reason)
	end
end

function LimbReattachService.DropCarriedLimb(player: Player, reason: string?)
	local session = heldByPlayer[player]
	if session then
		releaseHeldLimb(session, false, reason)
	end
end

function LimbReattachService.IsCarryingLimb(player: Player): boolean
	return heldByPlayer[player] ~= nil
end

local function pickUpLimb(player: Player, piece: Model)
	if heldByPlayer[player] then
		toast(player, "Info", "Drop the limb you are carrying first (B).")
		return
	end
	local actorChar = player.Character
	if not actorChar or not isAlive(actorChar) then
		return
	end
	if
		actorChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
		or actorChar:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or actorChar:GetAttribute(ATTR.IsCarrying) == true
		or actorChar:GetAttribute(ATTR.FinisherActive) == true
	then
		toast(player, "Info", "You cannot pick up a limb right now.")
		return
	end

	local ownerChar, region, rootLimb, expiresAt = readPieceMeta(piece)
	if not ownerChar or not region or not rootLimb then
		return
	end
	if Workspace:GetServerTimeNow() >= expiresAt then
		toast(player, "Info", "That severed limb is no longer usable.")
		return
	end
	if not isAlive(ownerChar) or not LimbHealthService.HasSeveredLimb(ownerChar, region) then
		toast(player, "Info", "That limb no longer needs reattachment.")
		return
	end
	local alreadyHeld = piece:GetAttribute(ATTR.SeveredPieceHeldBy)
	if typeof(alreadyHeld) == "string" and alreadyHeld ~= "" then
		return
	end

	local actorTorso = getTorso(actorChar)
	local primary = getPiecePrimary(piece)
	if not actorTorso or not primary then
		return
	end
	local horiz, vert = horizontalDistance(primary.Position, actorTorso.Position)
	if horiz > REATTACH.PickupRangeStuds + 3.0 or vert > 7.5 then
		toast(player, "Info", "Move closer to pick up the severed limb.")
		return
	end

	local hum = actorChar:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:UnequipTools()
	end

	local handInst = actorChar:FindFirstChild("RightHand")
	if not handInst or not handInst:IsA("BasePart") or handInst:GetAttribute("LimbSevered") == true then
		handInst = actorChar:FindFirstChild("LeftHand")
	end
	local holdPart: BasePart = if handInst and handInst:IsA("BasePart") and handInst:GetAttribute("LimbSevered") ~= true
		then handInst
		else actorTorso

	local savedCollide: { [BasePart]: boolean } = {}
	local savedMassless: { [BasePart]: boolean } = {}
	for _, desc in piece:GetDescendants() do
		if desc:IsA("BasePart") then
			savedCollide[desc] = desc.CanCollide
			savedMassless[desc] = desc.Massless
			desc.CanCollide = false
			desc.Massless = true
			desc.AssemblyLinearVelocity = Vector3.zero
			desc.AssemblyAngularVelocity = Vector3.zero
		end
	end

	local gripOffset = CFrame.new(0, -holdPart.Size.Y * 0.45, -0.25) * CFrame.Angles(math.rad(82), 0, math.rad(14))
	piece:PivotTo(holdPart.CFrame * gripOffset)
	local softLimitJoints = createHeldLimbSoftLimits(piece)

	local weld = Instance.new("WeldConstraint")
	weld.Name = "SurvivalHeldLimbWeld"
	weld.Part0 = holdPart
	weld.Part1 = primary
	weld.Parent = primary

	local session: HeldLimbSession = {
		Carrier = player,
		CarrierChar = actorChar,
		Piece = piece,
		OwnerChar = ownerChar,
		Region = region,
		RootLimb = rootLimb,
		Weld = weld,
		SavedCollide = savedCollide,
		SavedMassless = savedMassless,
		SoftLimitJoints = softLimitJoints,
		ExpiresAt = expiresAt,
	}
	heldByPlayer[player] = session
	heldByPiece[piece] = session

	piece:SetAttribute(ATTR.SeveredPieceHeldBy, tostring(player.UserId))
	actorChar:SetAttribute(ATTR.CarryingLimbRegion, region)
	actorChar:SetAttribute(ATTR.CarryingLimbOwnerName, displayName(ownerChar))
	actorChar:SetAttribute(ATTR.CarryingLimbRootPart, rootLimb)
	actorChar:SetAttribute(ATTR.CarryingLimbExpiresAt, expiresAt)

	if ownerChar == actorChar then
		toast(player, "Medical", string.format("Picked up your %s. Hold E to reattach.", regionLabel(region)))
	else
		toast(player, "Medical", string.format("Carrying %s's %s. Bring it to them and hold E.", displayName(ownerChar), regionLabel(region)))
	end
end

local function executeReattach(actor: Player, piece: Model, targetChar: Model, region: LimbRegion, rootLimb: string)
	local held = heldByPiece[piece]
	if held then
		releaseHeldLimb(held, true, nil)
	elseif piece.Parent then
		piece:Destroy()
	end

	local ok = LimbHealthService.ReattachSeveredRegion(targetChar, region, REATTACH.ReattachHealthRatio)
	if not ok then
		return
	end

	MasteryService.AddXp(actor, "Medic", REATTACH.ReattachMedicXp)
	local bundle = remotes
	if bundle then
		bundle.LimbReattach:FireAllClients("Reattached", targetChar, region, rootLimb, actor.Character)
	end

	local pct = math.floor(REATTACH.ReattachHealthRatio * 100 + 0.5)
	if targetChar == actor.Character then
		toast(actor, "Medical", string.format("Reattached your %s (%d%% HP). Treat it to heal fully.", regionLabel(region), pct))
	else
		toast(actor, "Medical", string.format("Reattached %s's %s (%d%% HP).", displayName(targetChar), regionLabel(region), pct))
		toast(
			Players:GetPlayerFromCharacter(targetChar),
			"Medical",
			string.format("%s reattached your %s (%d%% HP).", actor.DisplayName, regionLabel(region), pct)
		)
	end
end

-- Hybrid Auto-Stitch helper called from DownedInteractionService.doRevive when severed pieces lie <= 8 studs away
function LimbReattachService.AutoStitchNearbyLimbs(actor: Player, victim: Model): { string }
	local stitchedLabels: { string } = {}
	if not isAlive(victim) then
		return stitchedLabels
	end
	local nearbyPieces = LimbHealthService.FindNearbySeveredPieces(victim, REATTACH.AutoStitchRadiusStuds)
	local seenRegion: { [string]: boolean } = {}
	for _, piece in nearbyPieces do
		local ownerChar, region, rootLimb = readPieceMeta(piece)
		if ownerChar == victim and region and rootLimb and not seenRegion[region] then
			if LimbHealthService.HasSeveredLimb(victim, region) then
				seenRegion[region] = true
				piece:Destroy()
				local ok = LimbHealthService.ReattachSeveredRegion(victim, region, REATTACH.ReattachHealthRatio)
				if ok then
					table.insert(stitchedLabels, regionLabel(region))
					local bundle = remotes
					if bundle then
						bundle.LimbReattach:FireAllClients("Reattached", victim, region, rootLimb, actor.Character)
					end
				end
			end
		end
	end
	return stitchedLabels
end

local function validateReattachRequest(player: Player, rawPiece: unknown, rawTarget: unknown): (Model?, Model?, LimbRegion?, string?, boolean)
	local actorChar = player.Character
	if not actorChar or not isAlive(actorChar) then
		return nil, nil, nil, nil, false
	end
	if
		actorChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
		or actorChar:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or actorChar:GetAttribute(ATTR.IsCarrying) == true
		or actorChar:GetAttribute(ATTR.FinisherActive) == true
	then
		return nil, nil, nil, nil, false
	end

	local piece: Model? = nil
	local held = heldByPlayer[player]
	if typeof(rawPiece) == "Instance" and rawPiece:IsA("Model") then
		piece = rawPiece :: Model
	elseif held then
		piece = held.Piece
	end
	if not piece then
		return nil, nil, nil, nil, false
	end

	local ownerChar, region, rootLimb, expiresAt = readPieceMeta(piece)
	if not ownerChar or not region or not rootLimb then
		return nil, nil, nil, nil, false
	end
	if Workspace:GetServerTimeNow() >= expiresAt then
		return nil, nil, nil, nil, false
	end
	if typeof(rawTarget) == "Instance" and rawTarget:IsA("Model") and rawTarget ~= ownerChar then
		return nil, nil, nil, nil, false
	end
	if not isAlive(ownerChar) or not LimbHealthService.HasSeveredLimb(ownerChar, region) then
		return nil, nil, nil, nil, false
	end

	local heldByAttr = piece:GetAttribute(ATTR.SeveredPieceHeldBy)
	local heldByMe = held ~= nil and held.Piece == piece
	if typeof(heldByAttr) == "string" and heldByAttr ~= "" and not heldByMe then
		return nil, nil, nil, nil, false
	end

	local actorTorso = getTorso(actorChar)
	local ownerTorso = getTorso(ownerChar)
	if not actorTorso or not ownerTorso then
		return nil, nil, nil, nil, false
	end

	local isSelf = ownerChar == actorChar
	if not heldByMe then
		-- Direct floor reattach is allowed for self-reattach (e.g. crawling right beside your own severed leg)
		if not isSelf then
			return nil, nil, nil, nil, false
		end
		local primary = getPiecePrimary(piece)
		if not primary then
			return nil, nil, nil, nil, false
		end
		local ph, pv = horizontalDistance(primary.Position, actorTorso.Position)
		if ph > REATTACH.PickupRangeStuds + 3.0 or pv > 7.5 then
			return nil, nil, nil, nil, false
		end
	elseif not isSelf then
		local oh, ov = horizontalDistance(ownerTorso.Position, actorTorso.Position)
		if oh > REATTACH.AttachRangeStuds + 3.0 or ov > 7.5 then
			return nil, nil, nil, nil, false
		end
	end

	return piece, ownerChar, region, rootLimb, isSelf
end

local function stepHeldLimbs(dt: number)
	local nowServer = Workspace:GetServerTimeNow()
	for player, session in heldByPlayer do
		local char = session.CarrierChar
		if not player.Parent or not isAlive(char) then
			releaseHeldLimb(session, false, nil)
		elseif not session.Piece.Parent or nowServer >= session.ExpiresAt then
			releaseHeldLimb(session, true, "The severed limb decayed.")
		elseif not isAlive(session.OwnerChar) or not LimbHealthService.HasSeveredLimb(session.OwnerChar, session.Region) then
			releaseHeldLimb(session, false, nil)
		elseif
			char:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
			or char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
			or char:GetAttribute(ATTR.IsCarrying) == true
			or char:GetAttribute(ATTR.FinisherActive) == true
			or char:FindFirstChildOfClass("Tool") ~= nil
		then
			releaseHeldLimb(session, false, nil)
		else
			updateHeldLimbSoftLimits(session, dt)
		end
	end

	for player, hold in attachHolds do
		local actorChar = hold.ActorChar
		if
			not player.Parent
			or player.Character ~= actorChar
			or not isAlive(actorChar)
			or not isAlive(hold.TargetChar)
			or not hold.Piece.Parent
			or actorChar:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
			or actorChar:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
			or actorChar:GetAttribute(ATTR.IsCarrying) == true
			or actorChar:GetAttribute(ATTR.FinisherActive) == true
			or not LimbHealthService.HasSeveredLimb(hold.TargetChar, hold.Region)
		then
			clearAttachHold(player)
		end
	end
end

function LimbReattachService.Start(survivalRemotes: SurvivalRemoteBundle)
	remotes = survivalRemotes
	if started then
		return
	end
	started = true

	survivalRemotes.LimbReattach.OnServerEvent:Connect(
		function(player: Player, rawCommand: unknown, rawPiece: unknown, rawTarget: unknown, rawIsMobile: unknown)
			if rawCommand == "PickUp" then
				if typeof(rawPiece) == "Instance" and rawPiece:IsA("Model") then
					pickUpLimb(player, rawPiece :: Model)
				end
				return
			elseif rawCommand == "Drop" then
				clearAttachHold(player)
				LimbReattachService.DropCarriedLimb(player, "Dropped severed limb.")
				return
			elseif rawCommand == "HoldCancel" then
				clearAttachHold(player)
				return
			elseif rawCommand ~= "HoldStart" and rawCommand ~= "Confirm" then
				return
			end

			local isMobile = rawIsMobile == true
			local piece, ownerChar, region, rootLimb, isSelf = validateReattachRequest(player, rawPiece, rawTarget)
			if not piece or not ownerChar or not region or not rootLimb then
				clearAttachHold(player)
				return
			end

			if rawCommand == "HoldStart" then
				local actorChar = player.Character
				if not actorChar or not actorChar.Parent then
					return
				end
				local prevHold = attachHolds[player]
				if
					prevHold
					and prevHold.TargetChar ~= ownerChar
					and prevHold.TargetChar.Parent
					and prevHold.TargetChar:GetAttribute(ATTR.BeingTreatedBy) == tostring(player.UserId)
				then
					prevHold.TargetChar:SetAttribute(ATTR.BeingTreatedBy, "")
				end
				attachHolds[player] = {
					ActorChar = actorChar,
					Piece = piece,
					TargetChar = ownerChar,
					Region = region,
					RootLimb = rootLimb,
					StartedAt = os.clock(),
					IsMobile = isMobile,
					IsSelf = isSelf,
				}
				-- Hold patient completely still while their severed limb is being reattached
				ownerChar:SetAttribute(ATTR.BeingTreatedBy, tostring(player.UserId))
				-- Set ally target before action attribute so clients and observers resolve approach on frame 1
				setDownedActionTarget(actorChar, if isSelf then nil else ownerChar)
				-- Stamp "Reattach" even during Crawl so Audio Batch 2 plays stapler SFX while ActiveRagdollController guards Crawl motion
				actorChar:SetAttribute("SurvivalReattachIsSelf", isSelf)
				actorChar:SetAttribute("SurvivalReattachIsMobile", isMobile)
				actorChar:SetAttribute(ATTR.DownedActorAction, "Reattach")
				return
			end

			local hold = attachHolds[player]
			clearAttachHold(player)
			local reqSec = if isMobile
				then REATTACH.MobileHoldSec
				elseif isSelf then REATTACH.SelfAttachHoldSec
				else REATTACH.AttachHoldSec
			if hold and hold.Piece == piece and hold.TargetChar == ownerChar then
				local elapsed = os.clock() - hold.StartedAt
				if elapsed < reqSec * 0.65 then
					return
				end
			elseif not isMobile then
				return
			end

			executeReattach(player, piece, ownerChar, region, rootLimb)
		end
	)

	Players.PlayerRemoving:Connect(function(player: Player)
		clearAttachHold(player)
		LimbReattachService.DropCarriedLimb(player, nil)
	end)

	local accum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < TICK_SEC then
			return
		end
		accum = 0.0
		stepHeldLimbs(accum)
	end)
end

return LimbReattachService
