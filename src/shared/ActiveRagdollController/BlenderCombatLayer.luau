--!strict
--!native

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local PerformanceConfig = require(Shared:WaitForChild("PerformanceConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local ProceduralArmIK = require(Shared:WaitForChild("ProceduralArmIK"))
local ProceduralFootIK = require(Shared:WaitForChild("ProceduralFootIK"))
local WeaponAnimations = require(Shared:WaitForChild("WeaponAnimations"))
local TwoHandGripSolver = require(Shared:WaitForChild("TwoHandGripSolver"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local ProceduralActionAnim = require(SurvivalShared:WaitForChild("ProceduralActionAnim"))
local ProceduralMeleeAnim = require(SurvivalShared:WaitForChild("ProceduralMeleeAnim"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local Types = require(script.Parent.Types)
local Helpers = require(script.Parent.Helpers)

type RagdollMode = Types.RagdollMode
type InternalState = Types.InternalState
type JointGroup = Types.JointGroup
type JointGroupTuning = Types.JointGroupTuning
type LimpSide = Types.LimpSide
type ControllerOwnerMode = Types.ControllerOwnerMode
type BetaFeatureSupport = Types.BetaFeatureSupport
type TrackedJoint = Types.TrackedJoint
type ActiveRagdollControllerImpl = Types.ActiveRagdollControllerImpl
type ActiveRagdollController = Types.ActiveRagdollController

local SURVIVAL_ATTR = Helpers.SURVIVAL_ATTR
local WAKEUP_FACE_UP_ATTR = Helpers.WAKEUP_FACE_UP_ATTR
local WAKEUP_ROLL_DIR_ATTR = Helpers.WAKEUP_ROLL_DIR_ATTR
local WAKEUP_DURATION_ATTR = Helpers.WAKEUP_DURATION_ATTR
local WAKEUP_YAW_ATTR = Helpers.WAKEUP_YAW_ATTR
local WAKEUP_SEQ_ATTR = Helpers.WAKEUP_SEQ_ATTR
local LEFT_ARM_PARTS = Helpers.LEFT_ARM_PARTS
local RIGHT_ARM_PARTS = Helpers.RIGHT_ARM_PARTS
local IS_CLIENT = Helpers.IS_CLIENT
local LIMP_CYCLE_ORDER = Helpers.LIMP_CYCLE_ORDER
local ALS_LOOP_CLIP_KEYS = Helpers.ALS_LOOP_CLIP_KEYS
local LOWER_BODY_ACTION_URL_SET = Helpers.LOWER_BODY_ACTION_URL_SET

local getClientPerfSpec = Helpers.getClientPerfSpec
local isClientRobloxShiftLocked = Helpers.isClientRobloxShiftLocked
local isTerminalScanTrack = Helpers.isTerminalScanTrack
local resolveStanceClipKey = Helpers.resolveStanceClipKey
local wrapAngleRad = Helpers.wrapAngleRad
local shortestAngleDelta = Helpers.shortestAngleDelta
local yawFromFlatVector = Helpers.yawFromFlatVector
local resolveJointLegSide = Helpers.resolveJointLegSide
local computeWorstPartHealthRatio = Helpers.computeWorstPartHealthRatio
local hasAnySeveredPart = Helpers.hasAnySeveredPart
local computeLegHealthInjury = Helpers.computeLegHealthInjury
local isPlayerSteering = Helpers.isPlayerSteering
local isFiniteNumber = Helpers.isFiniteNumber
local isFiniteVector = Helpers.isFiniteVector
local isSameCFrame = Helpers.isSameCFrame
local sampleOrganicWave = Helpers.sampleOrganicWave
local resolveJointPart = Helpers.resolveJointPart
local resolveJointGroup = Helpers.resolveJointGroup
local probeProperty = Helpers.probeProperty
local isArmJointOnSide = Helpers.isArmJointOnSide
local isTacticalDownedAction = Helpers.isTacticalDownedAction

return function(ActiveRagdollController: ActiveRagdollControllerImpl)
function ActiveRagdollController:_getAnimator(): Animator?
	local humanoid = self.Humanoid
	if not humanoid or not humanoid.Parent then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		return animator
	end
	if self.IsLocalOwner then
		local created = Instance.new("Animator")
		created.Parent = humanoid
		return created
	end
	return nil
end

function ActiveRagdollController:_getOrCreateBlenderAnimFolder(animator: Animator): Folder
	if self.BlenderAnimFolder and self.BlenderAnimFolder.Parent == animator then
		return self.BlenderAnimFolder
	end
	local existing = animator:FindFirstChild("AJU_BlenderAnims")
	if existing and existing:IsA("Folder") then
		self.BlenderAnimFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "AJU_BlenderAnims"
	folder.Parent = animator
	self.BlenderAnimFolder = folder
	return folder
end

function ActiveRagdollController:_loadBlenderTrack(
	animator: Animator,
	clip: WeaponAnimations.BlenderAnimClipSpec,
	leftHanded: boolean
): AnimationTrack?
	local assetId = WeaponAnimations.ResolveAssetId(clip, leftHanded)
	if assetId <= 0 then
		return nil
	end
	local cached = self.BlenderAnimTracks[assetId]
	if cached then
		return cached
	end

	local folder = self:_getOrCreateBlenderAnimFolder(animator)
	local animName = clip.Key .. (if leftHanded then "_L" else "_R")
	local existingAnim = folder:FindFirstChild(animName)
	local anim: Animation
	if existingAnim and existingAnim:IsA("Animation") then
		anim = existingAnim
	else
		anim = Instance.new("Animation")
		anim.Name = animName
		anim.AnimationId = "rbxassetid://" .. tostring(assetId)
		anim.Parent = folder
	end

	local okLoad, loaded = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if not okLoad or not loaded then
		return nil
	end
	self.BlenderAnimTracks[assetId] = loaded
	self.BlenderOwnedTrackSet[loaded] = true
	return loaded
end

function ActiveRagdollController:_preloadBlenderCombatAnims()
	if not self.IsLocalOwner or not IS_CLIENT then
		return
	end
	task.spawn(function()
		local animator = self:_getAnimator()
		if not animator or self.IsDestroyed then
			return
		end
		local folder = self:_getOrCreateBlenderAnimFolder(animator)
		local toPreload: { Instance } = {}
		for _, clip in WeaponAnimations.Clips do
			local rid = clip.RightAssetId
			if typeof(rid) == "number" and rid > 0 then
				local animName = clip.Key .. "_R"
				if not folder:FindFirstChild(animName) then
					local a = Instance.new("Animation")
					a.Name = animName
					a.AnimationId = "rbxassetid://" .. tostring(rid)
					a.Parent = folder
					table.insert(toPreload, a)
				end
			end
		end
		if #toPreload > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(toPreload)
			end)
		end
	end)
end

function ActiveRagdollController:_restoreRelaxedBallSockets()
	if not self.BlenderRelaxedBallSockets then
		return
	end
	for bs, origEnabled in self.BlenderRelaxedBallSockets do
		if bs.Parent then
			bs.LimitsEnabled = origEnabled
		end
		self.BlenderRelaxedBallSockets[bs] = nil
	end
end

function ActiveRagdollController:_setCombatActivePhysics(active: boolean)
	if self.BlenderCombatPhysicsActive == active then
		return
	end
	if active then
		local cfg = RagdollConfig.CombatActivePhysics
		if not cfg.Enabled or self.InternalState ~= "ActiveWalk" or self.IsCrawling then
			return
		end
		self.BlenderCombatPhysicsActive = true
		for _, joint in self.Joints do
			if joint.Group == "Core" or joint.Group == "UpperLimbs" then
				if joint.Group == "UpperLimbs" and self.HitReaction then
					local wKin = self.HitReaction:GetArmJointOverride(joint.Constraint.Name)
					if wKin ~= nil then
						continue
					end
				end
				-- Temporarily relax AJU ragdoll BallSocket angle clamps on upper body so wide sword windups never stall
				if joint.Part.Parent then
					for _, child in joint.Part:GetChildren() do
						if child:IsA("BallSocketConstraint") then
							if self.BlenderRelaxedBallSockets[child] == nil then
								self.BlenderRelaxedBallSockets[child] = child.LimitsEnabled
							end
							child.LimitsEnabled = false
						end
					end
				end
				local tuning = if joint.Group == "Core" then cfg.Core else cfg.UpperLimbs
				self:_writeConstraintTuning(
					joint,
					tuning.IsKinematic,
					tuning.MaxTorque,
					tuning.MaxForce,
					tuning.AngularStrength,
					tuning.AngularDamping,
					tuning.LinearStrength,
					tuning.LinearDamping
				)
			end
		end
		return
	end

	self.BlenderCombatPhysicsActive = false
	self:_restoreRelaxedBallSockets()
	if self.InternalState == "ActiveWalk" or self.InternalState == "Stumble" then
		for _, joint in self.Joints do
			if joint.Group == "Core" or joint.Group == "UpperLimbs" then
				local isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp =
					self:_resolveJointParams(self.CurrentMode, joint)
				self:_writeConstraintTuning(joint, isKin, maxTorque, maxForce, angStr, angDamp, linStr, linDamp)
			end
		end
	end
end

function ActiveRagdollController:_playBlenderCombatAnim(
	clip: WeaponAnimations.BlenderAnimClipSpec,
	leftHanded: boolean,
	speed: number,
	startTimeSec: number?
): boolean
	local assetId = WeaponAnimations.ResolveAssetId(clip, leftHanded)
	if assetId <= 0 then
		return false
	end
	local animator = self:_getAnimator()
	if not animator then
		return false
	end

	local targetAnimUrl = "rbxassetid://" .. tostring(assetId)
	local safeSpeed = math.clamp(speed, 0.35, 2.5)

	-- Adopt already-replicated track on remote players so we never double-play on the same Animator
	local adoptedTrack: AnimationTrack? = nil
	if not self.IsLocalOwner then
		for _, playing in animator:GetPlayingAnimationTracks() do
			local animObj = playing.Animation
			if animObj and animObj.AnimationId == targetAnimUrl then
				adoptedTrack = playing
				break
			end
		end
	end

	if self.BlenderActiveTrack and self.BlenderActiveTrack ~= adoptedTrack then
		if self.BlenderActiveTrackOwned then
			pcall(function()
				(self.BlenderActiveTrack :: AnimationTrack):Stop(0.06)
			end)
		end
		self.BlenderActiveTrack = nil
		self.BlenderActiveClipKey = nil
		self.BlenderActiveFrozen = false
	end

	if adoptedTrack then
		self.BlenderActiveTrack = adoptedTrack
		self.BlenderActiveClipKey = clip.Key
		self.BlenderActiveSpeed = safeSpeed
		self.BlenderActiveFrozen = false
		self.BlenderActiveTrackOwned = false
		self:_setCombatActivePhysics(true)
		return true
	end

	local track = self:_loadBlenderTrack(animator, clip, leftHanded)
	if not track then
		return false
	end

	local resolvedTrack = track :: AnimationTrack
	resolvedTrack.Priority = clip.Priority
	resolvedTrack.Looped = false
	local okPlay = pcall(function()
		resolvedTrack:Play(clip.FadeInSec, 1.0, safeSpeed)
		if typeof(startTimeSec) == "number" and startTimeSec > 0.005 then
			resolvedTrack.TimePosition = startTimeSec
		end
	end)
	if not okPlay then
		return false
	end

	self.BlenderActiveTrack = resolvedTrack
	self.BlenderActiveClipKey = clip.Key
	self.BlenderActiveSpeed = safeSpeed
	self.BlenderActiveFrozen = false
	self.BlenderActiveTrackOwned = true
	if resolvedTrack.Length > 0.01 then
		self:_setCombatActivePhysics(true)
	end
	return true
end

function ActiveRagdollController:_isBlenderCombatAnimActive(expectedKey: string): boolean
	local track = self.BlenderActiveTrack
	return track ~= nil and self.BlenderActiveClipKey == expectedKey and track.IsPlaying and track.Length > 0.01
end

function ActiveRagdollController:_setBlenderCombatAnimFrozen(frozen: boolean)
	if self.BlenderActiveFrozen == frozen then
		return
	end
	self.BlenderActiveFrozen = frozen
	local track = self.BlenderActiveTrack
	if track and track.IsPlaying and self.BlenderActiveTrackOwned then
		pcall(function()
			track:AdjustSpeed(if frozen then 0.0 else self.BlenderActiveSpeed)
		end)
	end
end

function ActiveRagdollController:_stopBlenderCombatAnim(fadeOutSec: number?)
	local track = self.BlenderActiveTrack
	local owned = self.BlenderActiveTrackOwned
	self.BlenderActiveTrack = nil
	self.BlenderActiveClipKey = nil
	self.BlenderActiveFrozen = false
	self.BlenderActiveTrackOwned = false
	if track and owned then
		local fade = if typeof(fadeOutSec) == "number" then math.max(fadeOutSec, 0.0) else 0.12
		pcall(function()
			track:Stop(fade)
		end)
	end
	if self.BlenderStanceMode ~= "Duel" then
		self:_setCombatActivePhysics(false)
	end
end

function ActiveRagdollController:_tryAdoptReplicatedBlenderAnim(
	clip: WeaponAnimations.BlenderAnimClipSpec,
	leftHanded: boolean?
): boolean
	local assetId = WeaponAnimations.ResolveAssetId(clip, leftHanded == true)
	if assetId <= 0 then
		return false
	end
	local animator = self:_getAnimator()
	if not animator then
		return false
	end
	local targetAnimUrl = "rbxassetid://" .. tostring(assetId)
	for _, playing in animator:GetPlayingAnimationTracks() do
		local animObj = playing.Animation
		if animObj and animObj.AnimationId == targetAnimUrl then
			if self.BlenderActiveTrack and self.BlenderActiveTrack ~= playing and self.BlenderActiveTrackOwned then
				pcall(function()
					(self.BlenderActiveTrack :: AnimationTrack):Stop(0.06)
				end)
			end
			self.BlenderActiveTrack = playing
			self.BlenderActiveClipKey = clip.Key
			self.BlenderActiveSpeed = 1.0
			self.BlenderActiveFrozen = false
			self.BlenderActiveTrackOwned = false
			return true
		end
	end
	return false
end

function ActiveRagdollController:_evalBlenderWorldOverride(lowerBodyOnly: boolean): boolean
	if self.FinisherActive then
		return false
	end
	if self.Character:GetAttribute(SURVIVAL_ATTR.IsCarrying) == true then
		return not self.HealthLeftSevered and not self.HealthRightSevered
	end
	local actorAction = self.Character:GetAttribute(SURVIVAL_ATTR.DownedActorAction)
	if isTacticalDownedAction(actorAction) and actorAction ~= self.LocalCancelledDownedAction then
		local leftArmSevered = hasAnySeveredPart(self.Character, LEFT_ARM_PARTS)
		local rightArmSevered = hasAnySeveredPart(self.Character, RIGHT_ARM_PARTS)
		local bothArmsIntact = not leftArmSevered and not rightArmSevered
		local anyArmIntact = not leftArmSevered or not rightArmSevered
		local bothLegsIntact = not self.HealthLeftSevered and not self.HealthRightSevered
		if (actorAction == "Revive" or actorAction == "Rob") and bothArmsIntact and bothLegsIntact then
			if self:_evalDownedActionApproach(actorAction :: string) then
				return false
			end
			return true
		elseif actorAction == "CarryPickUp" and anyArmIntact and bothLegsIntact then
			return true
		elseif actorAction == "Reattach" and not self.IsCrawling then
			local isSelfReattach = self.Character:GetAttribute("SurvivalReattachIsSelf") == true
			if isSelfReattach then
				return if lowerBodyOnly then false else anyArmIntact
			elseif bothArmsIntact and bothLegsIntact then
				if self:_evalDownedActionApproach("Reattach") then
					return false
				end
				return true
			end
		end
	elseif self.DownedApproachAction ~= "" or self.DownedApproachTarget ~= nil or self.DownedApproachDroveMove then
		self:_resetDownedApproachState()
	end
	if self.CarveMonsterActive or (not self.IsLocalOwner and self.Character:GetAttribute(SURVIVAL_ATTR.CarvingMonster) == true) then
		return true
	end
	local medItem = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionItem)
	local medEndsAt = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionEndsAt)
	local medSeq = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionSeq)
	local medSeqNum = if typeof(medSeq) == "number" then medSeq else 0
	if
		typeof(medItem) == "string"
		and medItem ~= ""
		and typeof(medEndsAt) == "number"
		and Workspace:GetServerTimeNow() < medEndsAt
		and (medSeqNum == 0 or medSeqNum ~= self.LastCancelledMedicalSeq)
	then
		if not lowerBodyOnly then
			return true
		end
		local medClip = WeaponAnimations.GetMedicalClip(medItem)
		return medClip ~= nil and medClip.DrivesLowerBody == true
	end
	return false
end

function ActiveRagdollController:_hasActiveBlenderWorldOverride(): boolean
	return self:_evalBlenderWorldOverride(false)
end

function ActiveRagdollController:_hasLowerBodyWorldOverride(): boolean
	return self:_evalBlenderWorldOverride(true)
end

function ActiveRagdollController:_getAvatarLegScale(): number
	if not self.FootIK and self.RootPart and self.LowerTorso then
		self.FootIK = ProceduralFootIK.new(self.Character, self.RootPart, self.LowerTorso)
	end
	if self.FootIK then
		return math.clamp(self.FootIK:GetLegScale(), 0.50, 2.20)
	end
	local okScale, modelScale = pcall(function()
		return self.Character:GetScale()
	end)
	if okScale and typeof(modelScale) == "number" and modelScale > 0.1 then
		return math.clamp(modelScale, 0.50, 2.20)
	end
	return 1.0
end

function ActiveRagdollController:_ensureBlenderWorldLoopTrack(
	clip: WeaponAnimations.BlenderAnimClipSpec,
	leftHanded: boolean?
): (AnimationTrack?, boolean)
	local useLeft = leftHanded == true
	local assetId = WeaponAnimations.ResolveAssetId(clip, useLeft)
	if assetId <= 0 then
		return nil, false
	end
	local animator = self:_getAnimator()
	if not animator then
		return nil, false
	end

	local targetAnimUrl = "rbxassetid://" .. tostring(assetId)
	if not self.IsLocalOwner then
		for _, playing in animator:GetPlayingAnimationTracks() do
			local animObj = playing.Animation
			if animObj and animObj.AnimationId == targetAnimUrl then
				if self.BlenderWorldLoopTrack and self.BlenderWorldLoopTrack ~= playing and self.BlenderWorldLoopOwned then
					pcall(function()
						(self.BlenderWorldLoopTrack :: AnimationTrack):Stop(0.08)
					end)
				end
				self.BlenderWorldLoopTrack = playing
				self.BlenderWorldLoopKey = clip.Key
				self.BlenderWorldLoopOwned = false
				self.BlenderWorldLoopLeftHanded = useLeft
				return playing, playing.Length > 0.01
			end
		end
		return nil, false
	end

	local cur = self.BlenderWorldLoopTrack
	if cur and self.BlenderWorldLoopKey == clip.Key and self.BlenderWorldLoopLeftHanded == useLeft and cur.IsPlaying then
		return cur, cur.Length > 0.01
	end
	if cur and self.BlenderWorldLoopOwned then
		pcall(function()
			cur:Stop(0.08)
		end)
	end

	local track = self:_loadBlenderTrack(animator, clip, useLeft)
	if not track then
		return nil, false
	end
	local resolved = track :: AnimationTrack
	resolved.Priority = clip.Priority
	resolved.Looped = true
	local okPlay = pcall(function()
		resolved:Play(clip.FadeInSec, 1.0, 1.0)
	end)
	if not okPlay then
		return nil, false
	end
	self.BlenderWorldLoopTrack = resolved
	self.BlenderWorldLoopKey = clip.Key
	self.BlenderWorldLoopOwned = true
	self.BlenderWorldLoopLeftHanded = useLeft
	return resolved, resolved.Length > 0.01
end

function ActiveRagdollController:_stopBlenderWorldLoopTrack(fadeOutSec: number?)
	local track = self.BlenderWorldLoopTrack
	local owned = self.BlenderWorldLoopOwned
	self.BlenderWorldLoopTrack = nil
	self.BlenderWorldLoopKey = nil
	self.BlenderWorldLoopOwned = false
	if track and owned then
		local fade = if typeof(fadeOutSec) == "number" then math.max(fadeOutSec, 0.0) else 0.12
		pcall(function()
			if track.IsPlaying then
				track:Stop(fade)
			end
		end)
	end
end

function ActiveRagdollController:_setEquippedToolHidden(hidden: boolean, allowMeleeBladeVisible: boolean?)
	if not IS_CLIENT then
		return
	end
	local equippedTool = self.Character:FindFirstChildOfClass("Tool")
	local keepBladeVisible = allowMeleeBladeVisible == true
		and equippedTool ~= nil
		and MeleeConfig.IsMeleeBlade(equippedTool)

	if not hidden or equippedTool == nil or keepBladeVisible then
		for part in self.HiddenToolParts do
			if part.Parent then
				part.LocalTransparencyModifier = 0.0
			end
			self.HiddenToolParts[part] = nil
		end
		return
	end

	for part in self.HiddenToolParts do
		if not part.Parent or not part:IsDescendantOf(equippedTool) then
			if part.Parent then
				part.LocalTransparencyModifier = 0.0
			end
			self.HiddenToolParts[part] = nil
		end
	end

	for _, desc in equippedTool:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.LocalTransparencyModifier = 1.0
			self.HiddenToolParts[desc] = true
		end
	end
end

function ActiveRagdollController:_setCarveCleaverPropActive(active: boolean)
	if not IS_CLIENT then
		return
	end
	local equippedTool = self.Character:FindFirstChildOfClass("Tool")
	local holdingBlade = equippedTool ~= nil and MeleeConfig.IsMeleeBlade(equippedTool)
	local rightHandInst = self.Character:FindFirstChild("RightHand")
	local rightHand = if rightHandInst and rightHandInst:IsA("BasePart") and rightHandInst:GetAttribute("LimbSevered") ~= true
		then rightHandInst
		else nil

	if not active or holdingBlade or rightHand == nil then
		if self.CarveCleaverProp then
			self.CarveCleaverProp:Destroy()
			self.CarveCleaverProp = nil
		end
		return
	end

	if self.CarveCleaverProp and self.CarveCleaverProp.Parent == self.Character then
		return
	end
	if self.CarveCleaverProp then
		self.CarveCleaverProp:Destroy()
		self.CarveCleaverProp = nil
	end

	local handPart = rightHand :: BasePart
	local gripAtt = handPart:FindFirstChild("RightGripAttachment")
	local gripWorldCF = if gripAtt and gripAtt:IsA("Attachment")
		then gripAtt.WorldCFrame
		else (handPart.CFrame * CFrame.new(0, -0.5, 0) * CFrame.Angles(-math.pi * 0.5, 0, 0))

	local propModel = Instance.new("Model")
	propModel.Name = "TempCarveCleaverProp"

	local ownerPlayer = Players:GetPlayerFromCharacter(self.Character)
	local backpack = if ownerPlayer then ownerPlayer:FindFirstChildOfClass("Backpack") else nil
	local bpToolInst = if backpack then backpack:FindFirstChild(MeleeConfig.DefaultWeaponId) else nil
	local bpTool = if bpToolInst and bpToolInst:IsA("Tool") then bpToolInst :: Tool else nil
	local bpHandleInst = if bpTool then bpTool:FindFirstChild("Handle") else nil
	local bpHandle = if bpHandleInst and bpHandleInst:IsA("BasePart") then bpHandleInst :: BasePart else nil

	local builtFromBackpack = false
	if bpTool and bpHandle then
		local targetHandleCF = gripWorldCF * bpTool.Grip:Inverse()
		for _, desc in bpTool:GetDescendants() do
			if desc:IsA("BasePart") and desc.Transparency < 0.98 then
				local relCF = bpHandle.CFrame:ToObjectSpace(desc.CFrame)
				local clonePart = desc:Clone()
				for _, child in clonePart:GetChildren() do
					if child:IsA("JointInstance") or child:IsA("WeldConstraint") or child:IsA("BaseScript") then
						child:Destroy()
					end
				end
				clonePart.Anchored = false
				clonePart.CanCollide = false
				clonePart.CanQuery = false
				clonePart.CanTouch = false
				clonePart.Massless = true
				clonePart.LocalTransparencyModifier = 0.0
				clonePart.CFrame = targetHandleCF * relCF
				clonePart.Parent = propModel
				local w = Instance.new("WeldConstraint")
				w.Part0 = handPart
				w.Part1 = clonePart
				w.Parent = clonePart
				builtFromBackpack = true
			end
		end
	end

	if not builtFromBackpack then
		local defaultGrip = CFrame.new(0, -0.18, 0) * CFrame.Angles(math.rad(-16), 0, 0)
		local baseCF = gripWorldCF * defaultGrip:Inverse()
		local function addFallbackPart(name: string, size: Vector3, color: Color3, mat: Enum.Material, rel: CFrame)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Color = color
			p.Material = mat
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
			p.CFrame = baseCF * rel
			p.Parent = propModel
			local w = Instance.new("WeldConstraint")
			w.Part0 = handPart
			w.Part1 = p
			w.Parent = p
		end
		addFallbackPart("GripWrap", Vector3.new(0.24, 0.92, 0.28), Color3.fromRGB(64, 48, 36), Enum.Material.Wood, CFrame.identity)
		addFallbackPart("Guard", Vector3.new(0.32, 0.14, 0.62), Color3.fromRGB(88, 68, 52), Enum.Material.CorrodedMetal, CFrame.new(0, 0.50, -0.04))
		addFallbackPart("Blade", Vector3.new(0.07, 2.05, 0.52), Color3.fromRGB(168, 174, 182), Enum.Material.Metal, CFrame.new(0, 1.58, -0.06))
	end

	propModel.Parent = self.Character
	self.CarveCleaverProp = propModel
end

function ActiveRagdollController:_ensureBlenderStanceTrack(
	clip: WeaponAnimations.BlenderAnimClipSpec,
	leftHanded: boolean
): AnimationTrack?
	local assetId = WeaponAnimations.ResolveAssetId(clip, leftHanded)
	if assetId <= 0 then
		return nil
	end
	local animator = self:_getAnimator()
	if not animator then
		return nil
	end

	local track = self:_loadBlenderTrack(animator, clip, leftHanded)
	if not track then
		return nil
	end

	local resolved = track :: AnimationTrack
	resolved.Priority = clip.Priority
	resolved.Looped = true
	if not resolved.IsPlaying then
		local okPlay = pcall(function()
			resolved:Play(clip.FadeInSec, 0.001, 1.0)
		end)
		if not okPlay then
			return nil
		end
		self.BlenderStanceWeights[clip.Key] = 0.001
	end
	self.BlenderStanceTracks[clip.Key] = resolved
	return resolved
end

function ActiveRagdollController:_stopBlenderStanceLayer(fadeOutSec: number?)
	local fade = if typeof(fadeOutSec) == "number" then math.max(fadeOutSec, 0.0) else 0.14
	if self.BlenderStanceTracks then
		for key, track in self.BlenderStanceTracks do
			pcall(function()
				if track.IsPlaying then
					track:Stop(fade)
				end
			end)
			self.BlenderStanceTracks[key] = nil
			if self.BlenderStanceWeights then
				self.BlenderStanceWeights[key] = nil
			end
		end
	end
	self.BlenderStanceMode = "None"
	if self.BlenderActiveTrack == nil or not self.BlenderActiveTrack.IsPlaying then
		self:_setCombatActivePhysics(false)
	end
end

function ActiveRagdollController:_hasAnyBlenderCombatTrackPlaying(): boolean
	if self.BlenderActiveTrack ~= nil and self.BlenderActiveTrack.IsPlaying then
		return true
	end
	local animator = self:_getAnimator()
	if not animator then
		return false
	end
	for _, playing in animator:GetPlayingAnimationTracks() do
		-- Enum.AnimationPriority.Core has numeric Value 1000 in Roblox, so exclude it explicitly
		if playing.Priority ~= Enum.AnimationPriority.Core and playing.Priority.Value >= Enum.AnimationPriority.Action.Value then
			return true
		end
	end
	return false
end

local function suppressDefaultActionTracks(self: ActiveRagdollController)
	local animator = self:_getAnimator()
	if not animator then
		return
	end
	for _, playing in animator:GetPlayingAnimationTracks() do
		if playing.Priority == Enum.AnimationPriority.Action and not self.BlenderOwnedTrackSet[playing] then
			pcall(function()
				playing:Stop(0.05)
			end)
		end
	end
end

-- Last clip pose per joint, for frames where the Animator did not write and Transform still holds our own result
local lastClipTransform: { [TrackedJoint]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local gripBlend: { [ActiveRagdollController]: { Weight: number, At: number } } = setmetatable({}, { __mode = "k" }) :: any

function ActiveRagdollController:_fitTwoHandGrip(tool: Tool)
	local joints = self.JointsByName
	local function clipTransform(joint: TrackedJoint): CFrame
		local current = joint.Constraint.Transform
		local cached = lastClipTransform[joint]
		if cached and joint.LastWrittenTransform and current:FuzzyEq(joint.LastWrittenTransform, 1e-5) then
			return cached
		end
		lastClipTransform[joint] = current
		return current
	end
	local rs, re, rw = joints.RightShoulder, joints.RightElbow, joints.RightWrist
	local ls, le, lw = joints.LeftShoulder, joints.LeftElbow, joints.LeftWrist
	if not (rs and re and rw and ls and le and lw) then
		return
	end
	local body = TwoHandGripSolver.ReadBody(self.Character, tool)
	if not body then
		return
	end
	local right, left, clipHold = TwoHandGripSolver.Solve(
		body,
		{ Shoulder = clipTransform(rs), Elbow = clipTransform(re), Wrist = clipTransform(rw) },
		{ Shoulder = clipTransform(ls), Elbow = clipTransform(le), Wrist = clipTransform(lw) }
	)
	-- Crossfading two grip clips pulls the raw hands apart, so only a shared clip (dodge, parry) may release the grip
	local activeKey = self.BlenderActiveClipKey
	local sharedClipPlaying = self.BlenderActiveTrack ~= nil
		and self.BlenderActiveTrack.IsPlaying
		and activeKey ~= nil
		and string.find(activeKey, "GS_", 1, true) ~= 1
	local target = if sharedClipPlaying then clipHold else 1.0
	local now = os.clock()
	local state = gripBlend[self]
	if not state or now - state.At > 0.25 then
		state = { Weight = target, At = now }
		gripBlend[self] = state
	end
	state.Weight += math.clamp(target - state.Weight, -(now - state.At) / 0.1, (now - state.At) / 0.1)
	state.At = now
	local weight = state.Weight
	self:_blendOverlayAbsolute(rs, right.Shoulder, weight)
	self:_blendOverlayAbsolute(re, right.Elbow, weight)
	self:_blendOverlayAbsolute(rw, right.Wrist, weight)
	self:_blendOverlayAbsolute(ls, left.Shoulder, weight)
	self:_blendOverlayAbsolute(le, left.Elbow, weight)
	self:_blendOverlayAbsolute(lw, left.Wrist, weight)
end

-- These clips are two-handed with the right hand leading, so a left-hand swap falls back to the shared set.
function ActiveRagdollController:_getOwnDuelClipWeaponId(): string?
	if self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left" then
		return nil
	end
	local tool = self.Character:FindFirstChildOfClass("Tool")
	local weaponId = if tool then tool:GetAttribute("WeaponId") else nil
	if typeof(weaponId) == "string" and WeaponAnimations.HasOwnDuelClips(weaponId) then
		return weaponId
	end
	return nil
end

-- Tells the locomotion layer when a duel clip owns the legs. Walking input would drag the planted feet across the floor
-- mid-swing, so it waits until the swing is over.
function ActiveRagdollController:_syncDuelFootwork()
	if not self.IsLocalPlayer then
		return
	end
	local swinging, standing = false, false
	if self.DuelLocked and self.InternalState == "ActiveWalk" and self:_getOwnDuelClipWeaponId() ~= nil then
		local track = self.BlenderActiveTrack
		local key = self.BlenderActiveClipKey
		local actionPlaying = track ~= nil and track.IsPlaying
		swinging = self.DuelAttackActive
			and actionPlaying
			and key ~= nil
			and string.find(key, "GS_DuelAttack_", 1, true) == 1
		standing = not actionPlaying and self.BlenderStanceMode == "Duel" and self.DuelStanceAlpha > 0.5
	end
	local function set(name: string, value: boolean)
		if (self.Character:GetAttribute(name) == true) ~= value then
			self.Character:SetAttribute(name, value)
		end
	end
	set("DuelActionLocked", swinging)
	set("DuelCombatStance", swinging or standing)
end

function ActiveRagdollController:_stopDuelGuardTracks(fadeOutSec: number, keepKeys: { [string]: boolean }?)
	for key, track in self.BlenderStanceTracks do
		local isDuelTrack = string.find(key, "DuelGuard_", 1, true) or string.find(key, "DuelStance_", 1, true)
		if isDuelTrack and not (keepKeys and keepKeys[key]) then
			pcall(function()
				track:Stop(fadeOutSec)
			end)
			self.BlenderStanceTracks[key] = nil
			self.BlenderStanceWeights[key] = nil
		end
	end
end

function ActiveRagdollController:_stepBlenderMeleeStanceLayer(
	duelLocked: boolean,
	leftHanded: boolean,
	planarSpeed: number
): boolean
	-- Remote players and Client Observers of ServerNPCs receive replicated Animator tracks natively; never double-drive or stop them locally
	if not self.IsLocalOwner then
		return self:_hasAnyBlenderCombatTrackPlaying()
	end

	suppressDefaultActionTracks(self)

	if self.Character:GetAttribute("SurvivalProneToggled") == true then
		if self.BlenderStanceMode ~= "None" then
			self:_stopBlenderStanceLayer(0.10)
		end
		return false
	end

	if self.BlenderStanceMode == "Firearm" or (self.BlenderStanceMode ~= "None" and self.BlenderStanceHandLeft ~= leftHanded) then
		self:_stopBlenderStanceLayer(0.14)
	end
	self.BlenderStanceHandLeft = leftHanded

	local function setWeight(key: string, track: AnimationTrack, targetWeight: number, fadeSec: number)
		local clamped = math.clamp(targetWeight, 0.001, 1.0)
		local prev = self.BlenderStanceWeights[key]
		if prev == nil or math.abs(prev - clamped) > 0.015 then
			self.BlenderStanceWeights[key] = clamped
			pcall(function()
				track:AdjustWeight(clamped, fadeSec)
			end)
		end
	end

	if duelLocked then
		if self.BlenderStanceMode == "FreeFlow" then
			for _, k in { "Melee_IdleGuard", "Melee_RunSprint" } do
				local oldTrack = self.BlenderStanceTracks[k]
				if oldTrack then
					pcall(function()
						oldTrack:Stop(0.12)
					end)
					self.BlenderStanceTracks[k] = nil
					self.BlenderStanceWeights[k] = nil
				end
			end
		end

		local ownWeaponId = self:_getOwnDuelClipWeaponId()
		local cTop = WeaponAnimations.GetDuelGuardClip("Top", ownWeaponId)
		local cLeft = WeaponAnimations.GetDuelGuardClip("Left", ownWeaponId)
		local cRight = WeaponAnimations.GetDuelGuardClip("Right", ownWeaponId)
		if not cTop or not cLeft or not cRight then
			return false
		end
		-- Swapping weapons while locked on would otherwise leave the old guard set blending underneath
		local keep = { [cTop.Key] = true, [cLeft.Key] = true, [cRight.Key] = true }
		local stances = {
			{ Clip = WeaponAnimations.GetDuelStanceClip("Top", ownWeaponId), Weight = self.DuelGuardWeightTop },
			{ Clip = WeaponAnimations.GetDuelStanceClip("Left", ownWeaponId), Weight = self.DuelGuardWeightLeft },
			{ Clip = WeaponAnimations.GetDuelStanceClip("Right", ownWeaponId), Weight = self.DuelGuardWeightRight },
		}
		for _, stance in stances do
			if stance.Clip then
				keep[stance.Clip.Key] = true
			end
		end
		self:_stopDuelGuardTracks(0.14, keep)
		local tTop = self:_ensureBlenderStanceTrack(cTop, leftHanded)
		local tLeft = self:_ensureBlenderStanceTrack(cLeft, leftHanded)
		local tRight = self:_ensureBlenderStanceTrack(cRight, leftHanded)
		if not tTop or not tLeft or not tRight then
			return false
		end

		local wTop = math.max(self.DuelGuardWeightTop, 0.001)
		local wLeft = math.max(self.DuelGuardWeightLeft, 0.001)
		local wRight = math.max(self.DuelGuardWeightRight, 0.001)
		local inv = 1.0 / (wTop + wLeft + wRight)
		setWeight(cTop.Key, tTop, wTop * inv, 0.05)
		setWeight(cLeft.Key, tLeft, wLeft * inv, 0.05)
		setWeight(cRight.Key, tRight, wRight * inv, 0.05)
		-- Walking hands hips and legs back to the gait; standing still settles into the weapon's own stance
		self.DuelStanceAlpha = 1.0 - math.clamp((planarSpeed - 0.8) / 2.2, 0.0, 1.0)
		for _, stance in stances do
			local track = if stance.Clip then self:_ensureBlenderStanceTrack(stance.Clip, leftHanded) else nil
			if stance.Clip and track then
				setWeight(stance.Clip.Key, track, math.max(stance.Weight, 0.001) * inv * self.DuelStanceAlpha, 0.12)
			end
		end
		self.BlenderStanceMode = "Duel"
		return tTop.Length > 0.01 and tLeft.Length > 0.01 and tRight.Length > 0.01
	end

	if self.BlenderStanceMode == "Duel" then
		self:_stopDuelGuardTracks(0.14)
	end

	local cIdle = WeaponAnimations.GetClip("Melee_IdleGuard")
	local cRun = WeaponAnimations.GetClip("Melee_RunSprint")
	if not cIdle or not cRun then
		return false
	end
	local tIdle = self:_ensureBlenderStanceTrack(cIdle, leftHanded)
	local tRun = self:_ensureBlenderStanceTrack(cRun, leftHanded)
	if not tIdle or not tRun then
		return false
	end

	local runW = math.clamp((planarSpeed - 3.0) / 11.0, 0.0, 1.0)
	local idleW = 1.0 - runW
	setWeight(cIdle.Key, tIdle, idleW, 0.08)
	setWeight(cRun.Key, tRun, runW, 0.08)
	if runW > 0.05 then
		local runSpeed = math.clamp(planarSpeed / 16.0, 0.75, 1.35)
		pcall(function()
			tRun:AdjustSpeed(runSpeed)
		end)
	end
	self.BlenderStanceMode = "FreeFlow"
	return tIdle.Length > 0.01 and tRun.Length > 0.01
end

function ActiveRagdollController:_stepBlenderFirearmStanceLayer(weaponId: string, targetWeight: number?): boolean
	if not self.IsLocalOwner then
		return self:_hasAnyBlenderCombatTrackPlaying()
	end

	suppressDefaultActionTracks(self)

	if self.Character:GetAttribute("SurvivalProneToggled") == true then
		if self.BlenderStanceMode ~= "None" then
			self:_stopBlenderStanceLayer(0.10)
		end
		return false
	end

	if self.BlenderStanceMode ~= "Firearm" or self.FirearmEquippedName ~= weaponId then
		if self.BlenderStanceMode ~= "None" then
			self:_stopBlenderStanceLayer(0.12)
		end
		self.FirearmEquippedName = weaponId
	end

	local idleClip = WeaponAnimations.GetFirearmIdleClip(weaponId)
	if not idleClip then
		return false
	end
	local track = self:_ensureBlenderStanceTrack(idleClip, false)
	if not track then
		return false
	end

	local desiredWeight = math.clamp(if typeof(targetWeight) == "number" then targetWeight else 1.0, 0.05, 1.0)
	local prevWeight = self.BlenderStanceWeights[idleClip.Key]
	if prevWeight == nil or math.abs(prevWeight - desiredWeight) > 0.015 then
		self.BlenderStanceWeights[idleClip.Key] = desiredWeight
		pcall(function()
			track:AdjustWeight(desiredWeight, 0.08)
		end)
	end
	self.BlenderStanceMode = "Firearm"
	return track.Length > 0.01
end

function ActiveRagdollController:_syncJumpPermission()
	if not self.IsLocalOwner then
		return
	end
	local humanoid = self.Humanoid
	if not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
		return
	end

	-- Block jumping whenever either crawling or limping so injured characters cannot casually leap away
	local blockJump = self.IsCrawling or (self.EffectiveLimpSide ~= "None")
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not blockJump)
	if blockJump and humanoid.Jump then
		humanoid.Jump = false
	end
end

function ActiveRagdollController:_readJointBaseTransform(joint: TrackedJoint?): CFrame
	if not joint then
		return CFrame.identity
	end
	local constraint = joint.Constraint
	if not constraint.Parent then
		return CFrame.identity
	end
	local currentTransform = constraint.Transform
	-- Strip previous procedural offset if Animator did not overwrite Transform on this frame
	if joint.LastWrittenTransform and isSameCFrame(currentTransform, joint.LastWrittenTransform) then
		return if joint.WasAbsoluteOverride
			then CFrame.identity
			else currentTransform * joint.LastAppliedOffset:Inverse()
	end
	return currentTransform
end

function ActiveRagdollController:_readCurrentFrameTransform(joint: TrackedJoint?): CFrame
	if not joint then
		return CFrame.identity
	end
	if joint.LastStepFrameId == self.StepFrameId and joint.Constraint.Parent then
		return joint.Constraint.Transform
	end
	return self:_readJointBaseTransform(joint)
end

function ActiveRagdollController:_applyTransformOffset(joint: TrackedJoint?, offset: CFrame)
	if not joint then
		return
	end

	local constraint = joint.Constraint
	if not constraint.Parent then
		return
	end

	local baseTransform = self:_readJointBaseTransform(joint)
	local finalTransform = baseTransform * offset
	constraint.Transform = finalTransform
	joint.LastAppliedOffset = offset
	joint.LastWrittenTransform = finalTransform
	joint.WasAbsoluteOverride = false
	joint.LastStepFrameId = self.StepFrameId
end

function ActiveRagdollController:_setAbsoluteTransform(joint: TrackedJoint?, target: CFrame)
	if not joint then
		return
	end

	local constraint = joint.Constraint
	if not constraint.Parent then
		return
	end

	-- Directly replace default Animator Transform in PreSimulation for 100% procedural limb control
	constraint.Transform = target
	joint.LastAppliedOffset = target
	joint.LastWrittenTransform = target
	joint.WasAbsoluteOverride = true
	joint.LastStepFrameId = self.StepFrameId
end

function ActiveRagdollController:_applyOverlayOffset(joint: TrackedJoint?, offset: CFrame)
	if not joint then
		return
	end

	local constraint = joint.Constraint
	if not constraint.Parent then
		return
	end

	local currentTransform = constraint.Transform
	if joint.LastStepFrameId == self.StepFrameId then
		-- Stack cleanly on top of Walk/Limp/Stumble/Crawl written earlier in this same PreSimulation step
		local finalTransform = currentTransform * offset
		constraint.Transform = finalTransform
		joint.LastAppliedOffset = joint.LastAppliedOffset * offset
		joint.LastWrittenTransform = finalTransform
		return
	end

	local baseTransform = self:_readJointBaseTransform(joint)
	local finalTransform = baseTransform * offset
	constraint.Transform = finalTransform
	joint.LastAppliedOffset = offset
	joint.LastWrittenTransform = finalTransform
	joint.WasAbsoluteOverride = false
	joint.LastStepFrameId = self.StepFrameId
	self.BulletTouchedJoints[joint] = true
end

function ActiveRagdollController:_blendOverlayAbsolute(joint: TrackedJoint?, target: CFrame, alpha: number)
	if not joint or alpha <= 0.002 then
		return
	end

	local constraint = joint.Constraint
	if not constraint.Parent then
		return
	end

	local baseTransform = if joint.LastStepFrameId == self.StepFrameId
		then constraint.Transform
		else self:_readJointBaseTransform(joint)

	local finalTransform = baseTransform:Lerp(target, math.clamp(alpha, 0.0, 1.0))
	constraint.Transform = finalTransform
	joint.LastAppliedOffset = finalTransform
	joint.LastWrittenTransform = finalTransform
	joint.WasAbsoluteOverride = true
	joint.LastStepFrameId = self.StepFrameId
	self.BulletTouchedJoints[joint] = true
end

function ActiveRagdollController:_holdCurrentDeadPose(dampingScale: number)
	if self.SoftLimitState ~= nil then
		self:_enterSoftLimitRagdoll("Dead")
		return
	end

	local s = math.clamp(dampingScale, 0.0, 1.0)
	table.clear(self.BulletTouchedJoints)

	for _, joint in self.Joints do
		if joint.Group == "Root" then
			continue
		end
		local constraint = joint.Constraint
		if not constraint.Parent or not constraint.Enabled then
			continue
		end
		if joint.Part.Parent and joint.Part:GetAttribute("LimbSevered") == true then
			continue
		end

		-- Match target Transform to current live relative orientation every step so restoring torque is zero (no straight-arm snap)
		local att0 = constraint.Attachment0
		local att1 = constraint.Attachment1
		if att0 and att1 and isFiniteVector(att0.WorldPosition) and isFiniteVector(att1.WorldPosition) then
			constraint.Transform = att0.WorldCFrame:ToObjectSpace(att1.WorldCFrame).Rotation
		end
		joint.LastAppliedOffset = CFrame.identity
		joint.LastWrittenTransform = nil
		joint.WasAbsoluteOverride = false

		if joint.Group == "Core" then
			self:_writeConstraintTuning(joint, false, 1.6 + 6.4 * s, 10000, 0.6 + 4.4 * s, 3.0 + 4.0 * s, 10000, 350)
		elseif joint.Group == "UpperLimbs" then
			self:_writeConstraintTuning(joint, false, 0.8 + 3.2 * s, 6000, 0.4 + 2.6 * s, 2.0 + 2.5 * s, 6000, 200)
		else
			self:_writeConstraintTuning(joint, false, 1.2 + 4.8 * s, 8000, 0.5 + 3.5 * s, 2.5 + 3.5 * s, 8000, 250)
		end
	end
end

-- Ultra-low-torque limp ragdoll profile while being dragged by a carrier's hand (legs and head trail freely without stiffening)
function ActiveRagdollController:_stepBeingDraggedLimp(): boolean
	local carriedBy = self.Character:GetAttribute(SURVIVAL_ATTR.BeingCarriedBy)
	if typeof(carriedBy) ~= "string" or carriedBy == "" then
		return false
	end

	table.clear(self.BulletTouchedJoints)
	for _, joint in self.Joints do
		if joint.Group == "Root" then
			continue
		end
		local constraint = joint.Constraint
		if not constraint.Parent or not constraint.Enabled then
			continue
		end
		if joint.Part.Parent and joint.Part:GetAttribute("LimbSevered") == true then
			continue
		end

		local att0 = constraint.Attachment0
		local att1 = constraint.Attachment1
		if att0 and att1 and isFiniteVector(att0.WorldPosition) and isFiniteVector(att1.WorldPosition) then
			constraint.Transform = att0.WorldCFrame:ToObjectSpace(att1.WorldCFrame).Rotation
		end
		joint.LastAppliedOffset = CFrame.identity
		joint.LastWrittenTransform = nil
		joint.WasAbsoluteOverride = false

		-- Roblox AnimationConstraint ignores MaxTorque when IsKinematic=true, so keep IsKinematic=false with minimal torque on legs & head
		if constraint.Name == "Neck" then
			self:_writeConstraintTuning(joint, false, 0.9, 6000, 0.35, 2.5, 6000, 200)
		elseif joint.Group == "LowerLimbs" then
			self:_writeConstraintTuning(joint, false, 1.4, 8000, 0.5, 3.0, 8000, 250)
		elseif joint.Group == "UpperLimbs" then
			self:_writeConstraintTuning(joint, false, 1.0, 6000, 0.4, 2.5, 6000, 200)
		else
			self:_writeConstraintTuning(joint, false, 2.2, 10000, 0.8, 3.5, 10000, 350)
		end
	end
	return true
end

function ActiveRagdollController:_releaseBulletOnlyJoints()
	for joint in self.BulletTouchedJoints do
		local constraint = joint.Constraint
		if not constraint.Parent then
			self.BulletTouchedJoints[joint] = nil
		elseif joint.LastStepFrameId < self.StepFrameId then
			if joint.LastWrittenTransform and isSameCFrame(constraint.Transform, joint.LastWrittenTransform) then
				if joint.WasAbsoluteOverride then
					constraint.Transform = CFrame.identity
				else
					constraint.Transform = constraint.Transform * joint.LastAppliedOffset:Inverse()
				end
			end
			joint.LastAppliedOffset = CFrame.identity
			joint.LastWrittenTransform = nil
			joint.WasAbsoluteOverride = false
			self.BulletTouchedJoints[joint] = nil
		end
	end
end

local function quintic01(x: number): number
	local t = math.clamp(x, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
end

function ActiveRagdollController:SetWeaponAimPitch(pitchRad: number?)
	if pitchRad == nil or not isFiniteNumber(pitchRad) then
		local hadPitch = self.WeaponAimPitch ~= nil
		self.WeaponAimPitch = nil
		if hadPitch then
			self.StepFrameId += 1
			self:_releaseBulletOnlyJoints()
		end
		return
	end
	self.WeaponAimPitch = math.clamp(pitchRad, -1.05, 1.05)
end

function ActiveRagdollController:SetWeaponAdsActive(active: boolean)
	if self.IsDestroyed then
		return
	end
	self.WeaponLoco.AdsActive = active == true
end

function ActiveRagdollController:SetWeaponTriggerActive(active: boolean)
	if self.IsDestroyed then
		return
	end
	local isHeld = active == true
	local loco = self.WeaponLoco
	loco.TriggerActive = isHeld
	if isHeld then
		loco.CombatLingerRemaining = math.max(
			loco.CombatLingerRemaining,
			RagdollConfig.WeaponLocomotionBob.CombatLingerSec
		)
	end
end

local isFirearmReloadClipKey = Helpers.isFirearmReloadClipKey
local isAnyFirearmActionClipKey = Helpers.isAnyFirearmActionClipKey

function ActiveRagdollController:TriggerWeaponFireRecoil(strength: number, weaponId: string?)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	if not isFiniteNumber(strength) or strength <= 0.01 then
		return
	end
	local clamped = math.clamp(strength, 0.15, 2.0)
	self.WeaponRecoilElapsed = 0.0
	self.WeaponRecoilDuration = math.clamp(0.14 + clamped * 0.08, 0.14, 0.28)
	self.WeaponRecoilStrength = clamped
	self.WeaponLoco.CombatLingerRemaining = math.max(
		self.WeaponLoco.CombatLingerRemaining,
		RagdollConfig.WeaponLocomotionBob.CombatLingerSec
	)

	local resolvedId = weaponId
	if not resolvedId or resolvedId == "" then
		local eq = self.Character:FindFirstChildOfClass("Tool")
		if eq and WeaponConfig.IsBallisticGun(eq) then
			resolvedId = eq.Name
		end
	end
	if resolvedId == "BlockShotgun" then
		self.FirearmPumpElapsed = 0.0
	end
	if
		self.IsLocalOwner
		and resolvedId
		and self.InternalState == "ActiveWalk"
		and not self.IsCrawling
		and self.Character:GetAttribute("SurvivalProneToggled") ~= true
	then
		local fireClip = WeaponAnimations.GetFirearmFireClip(resolvedId)
		if fireClip then
			self:_playBlenderCombatAnim(fireClip, false, 1.0, 0.0)
		end
	end
end

function ActiveRagdollController:TriggerRemoteWeaponFire(weaponId: string, pitchRad: number?, bodyRecoil: number)
	if self.IsDestroyed or not self.Initialized or self.IsLocalOwner then
		return
	end
	local loco = self.WeaponLoco
	if typeof(pitchRad) == "number" and isFiniteNumber(pitchRad) then
		loco.RemoteAimPitch = math.clamp(pitchRad, -1.05, 1.05)
	end
	-- Remote shooter's Animator replicates fire tracks natively; trigger only procedural recoil & combat-ready snap here
	self:TriggerWeaponFireRecoil(bodyRecoil, weaponId)
end

function ActiveRagdollController:TriggerWeaponEquip(weaponId: string)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	self.FirearmDrawElapsed = 0.0
	self.FirearmPumpElapsed = 99.0
	if self.InternalState ~= "ActiveWalk" or self.IsCrawling or self.Character:GetAttribute("SurvivalProneToggled") == true then
		return
	end
	if self.HitReaction ~= nil and (self.HitReaction:IsArmWounded(-1) or self.HitReaction:IsArmWounded(1)) then
		return
	end
	local curKey = self.BlenderActiveClipKey
	if curKey and string.sub(curKey, 1, 10) == "DodgeRoll_" then
		return
	end
	local drawClip = WeaponAnimations.GetFirearmEquipClip()
	if drawClip then
		self:_playBlenderCombatAnim(drawClip, false, 1.0, 0.0)
	end
end

function ActiveRagdollController:TriggerWeaponReload(weaponId: string, reloadTimeSec: number, elapsedSec: number?)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	self.FirearmPumpElapsed = 99.0
	if typeof(elapsedSec) == "number" and isFiniteNumber(elapsedSec) and elapsedSec > 0.0 then
		self.FirearmReloadElapsed = elapsedSec
	else
		self.FirearmReloadElapsed = 0.0
	end
	if
		self.InternalState == "FullRagdoll"
		or self.InternalState == "Recovering"
		or self.IsCrawling
		or self.Character:GetAttribute("SurvivalProneToggled") == true
	then
		return
	end
	local leftWounded = self.HitReaction ~= nil and self.HitReaction:IsArmWounded(-1)
	if leftWounded then
		return
	end
	local reloadClip = WeaponAnimations.GetFirearmReloadClip(weaponId)
	if reloadClip then
		local safeDur = if isFiniteNumber(reloadTimeSec) then math.max(reloadTimeSec, 0.40) else reloadClip.BaseDurationSec
		local speed = math.clamp(reloadClip.BaseDurationSec / safeDur, 0.45, 2.2)
		local startPos = math.clamp(self.FirearmReloadElapsed * speed, 0.0, reloadClip.BaseDurationSec * 0.94)
		self:_playBlenderCombatAnim(reloadClip, false, speed, startPos)
	end
end

function ActiveRagdollController:CancelWeaponReload()
	if self.IsDestroyed or not self.Initialized then
		return
	end
	if isFirearmReloadClipKey(self.BlenderActiveClipKey) then
		self:_stopBlenderCombatAnim(0.10)
	end
end

local function getFreeFlowTargetRoot(targetModel: Model?): BasePart?
	if not targetModel or not targetModel:IsDescendantOf(Workspace) then
		return nil
	end
	local hum = targetModel:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = targetModel:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	local torso = targetModel:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		return torso
	end
	return nil
end

function ActiveRagdollController:TriggerMeleeSwing(
	comboIndex: number,
	durationSec: number?,
	attackKind: string?,
	swingDirWorld: Vector3?,
	freeFlowTarget: Model?
): number
	if self.IsDestroyed or not self.Initialized then
		return 0.0
	end
	local dur = if typeof(durationSec) == "number" and isFiniteNumber(durationSec)
		then math.clamp(durationSec, 0.28, 0.95)
		else ProceduralMeleeAnim.DefaultSwingDuration
	local resolvedCombo = math.clamp(math.floor(comboIndex), 1, 3)
	local airborneNow = not self:_isCharacterGrounded()
	if attackKind == "HeavyWhirlwind" then
		resolvedCombo = 7
	elseif attackKind == "HeavySlam" then
		resolvedCombo = 6
	elseif attackKind == "Jump" or airborneNow then
		resolvedCombo = 5
	elseif attackKind == "Running" and resolvedCombo == 1 then
		resolvedCombo = 4
	elseif resolvedCombo == 1 and self.RootPart and self.RootPart.Parent then
		local v = self.RootPart.AssemblyLinearVelocity
		local planar = math.sqrt(v.X * v.X + v.Z * v.Z)
		if planar >= ProceduralMeleeAnim.RunningSlashSpeedThreshold then
			resolvedCombo = 4
		end
	end

	-- Compute Free-Flow target direction & gap-closer dash (MoveTowardsTarget + TargetOffset + FaceThis)
	local ffCfg = MeleeConfig.FreeFlow
	local lockedDir = Vector3.zero
	local dashActive = false
	local dashDur = 0.0
	local stopDist = if resolvedCombo >= 6 then ffCfg.HeavyStopDistanceStuds else ffCfg.QuickStopDistanceStuds
	local validDashTarget: Model? = nil

	local targetRoot = getFreeFlowTargetRoot(freeFlowTarget)
	local myRoot = self.RootPart
	if targetRoot and myRoot and myRoot.Parent then
		local toTarget = targetRoot.Position - myRoot.Position
		local flatToTarget = Vector3.new(toTarget.X, 0.0, toTarget.Z)
		local distXZ = flatToTarget.Magnitude
		if distXZ > 0.15 and distXZ <= (ffCfg.DetectionRangeStuds + 2.5) then
			lockedDir = flatToTarget / distXZ
			local gap = distXZ - stopDist
			if
				self.IsLocalOwner
				and self.InternalState == "ActiveWalk"
				and not self.IsCrawling
				and self.EffectiveLimpSide == "None"
				and not airborneNow
				and gap >= ffCfg.MinDashTriggerStuds
			then
				dashActive = true
				dashDur = math.clamp(gap / ffCfg.DashSpeedStuds, ffCfg.MinDashTimeSec, ffCfg.MaxDashTimeSec)
				validDashTarget = freeFlowTarget
			end
		end
	end

	if lockedDir.Magnitude < 0.5 and typeof(swingDirWorld) == "Vector3" then
		local flat = Vector3.new(swingDirWorld.X, 0.0, swingDirWorld.Z)
		if flat.Magnitude > 1e-3 then
			lockedDir = flat.Unit
		end
	end
	if lockedDir.Magnitude < 0.5 and myRoot and myRoot.Parent then
		local look = myRoot.CFrame.LookVector
		local flat = Vector3.new(look.X, 0.0, look.Z)
		if flat.Magnitude > 1e-3 then
			lockedDir = flat.Unit
		end
	end
	if lockedDir.Magnitude < 0.5 then
		lockedDir = Vector3.new(0.0, 0.0, -1.0)
	end

	self.MeleeComboIndex = resolvedCombo
	if resolvedCombo == 7 then
		self.MeleeSwingDuration = math.max(dur, 0.64)
	elseif resolvedCombo == 6 then
		self.MeleeSwingDuration = math.max(dur, 0.58)
	elseif resolvedCombo == 5 then
		self.MeleeSwingDuration = math.max(dur, 0.50)
	else
		self.MeleeSwingDuration = dur
	end
	self.MeleeSwingElapsed = 0.0
	self.MeleeSwingActive = true
	self.MeleeLungeApplied = false
	self.MeleeSwingDir = lockedDir
	self.MeleeHitStopRemaining = 0.0
	self.MeleeHoldComboIndex = 0
	self.MeleeHoldElapsed = 99.0
	self.MeleeDashTarget = validDashTarget
	self.MeleeDashActive = dashActive
	self.MeleeDashElapsed = 0.0
	self.MeleeDashDuration = dashDur
	self.MeleeDashStopDist = stopDist
	if resolvedCombo == 5 then
		self.MeleePlungeLandGraceUntil = os.clock() + 1.15
	end
	self:_stopBlenderCombatAnim(0.06)
	if dashActive then
		self.BlenderPendingFreeFlowCombo = resolvedCombo
	else
		self.BlenderPendingFreeFlowCombo = 0
		local ffClip = WeaponAnimations.GetFreeFlowAttackClip(resolvedCombo)
		if ffClip then
			local leftHanded = self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left"
			local speed = math.clamp(ffClip.BaseDurationSec / math.max(self.MeleeSwingDuration, 0.25), 0.5, 2.2)
			self:_playBlenderCombatAnim(ffClip, leftHanded, speed, 0.0)
		end
	end
	return dashDur
end

function ActiveRagdollController:TriggerMeleeHitStop(durationSec: number?)
	if self.IsDestroyed or not self.Initialized or (not self.MeleeSwingActive and not self.DuelAttackActive) then
		return
	end
	local dur = if typeof(durationSec) == "number" and isFiniteNumber(durationSec)
		then math.clamp(durationSec, 0.02, 0.12)
		else 0.055
	self.MeleeHitStopRemaining = math.max(self.MeleeHitStopRemaining, dur)
end

function ActiveRagdollController:SetDuelState(locked: boolean, guardDir: string?, targetModel: Model?)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	local wasDuelLocked = self.DuelLocked
	self.DuelLocked = locked
	if locked and targetModel ~= nil then
		self.DuelLockTarget = targetModel
	elseif not locked then
		self.DuelLockTarget = nil
	end
	if guardDir == "Left" or guardDir == "Top" or guardDir == "Right" then
		self.DuelGuard = guardDir
	end
	if wasDuelLocked and not locked then
		self.DuelAttackActive = false
		self.DuelAttackRiposte = false
		self.DuelAttackTarget = nil
		self.DuelChainFromDir = nil
		self.DuelChainWeight = 0.0
		self.DuelReactionKind = "None"
		self.DuelReactionElapsed = 99.0
		self.DuelDodgeDir = "None"
		self.DuelDodgeElapsed = 99.0
		local activeKey = self.BlenderActiveClipKey
		if
			activeKey ~= nil
			and (
				string.find(activeKey, "DuelAttack_", 1, true) ~= nil
				or string.sub(activeKey, 1, 12) == "DuelRiposte_"
				or string.sub(activeKey, 1, 10) == "DuelReact_"
			)
		then
			self:_stopBlenderCombatAnim(0.10)
		end
	end
end

function ActiveRagdollController:TriggerDuelAttack(
	dir: string,
	isHeavy: boolean,
	durationSec: number,
	isRiposte: boolean?,
	targetModel: Model?,
	initialElapsedSec: number?,
	comboStep: number?
)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	-- Preserve previous follow-through pose when chaining directly from one Duel hit into the next
	if self.DuelAttackActive then
		local prevDur = math.max(self.DuelAttackDuration, 0.1)
		local prevRatio = self.DuelAttackElapsed / prevDur
		if prevRatio >= 0.72 then
			local prevTailRatio = self.DuelAttackRecoveryTail / prevDur
			local chainRem = 1.0 - math.clamp((prevRatio - 0.95) / math.max(0.05 + prevTailRatio, 0.15), 0.0, 1.0)
			self.DuelChainFromDir = self.DuelAttackDir
			self.DuelChainFromHeavy = self.DuelAttackHeavy
			self.DuelChainFromStep = self.DuelAttackComboStep
			self.DuelChainWeight = math.clamp(chainRem * 0.92, 0.0, 0.92)
		else
			self.DuelChainFromDir = nil
			self.DuelChainWeight = 0.0
		end
	else
		self.DuelChainFromDir = nil
		self.DuelChainWeight = 0.0
	end

	local safeDir = if dir == "Left" or dir == "Top" or dir == "Right" then dir else "Top"
	self.DuelGuard = safeDir
	self.DuelAttackDir = safeDir
	self.DuelAttackHeavy = isHeavy
	self.DuelAttackRiposte = isRiposte == true
	self.DuelAttackComboStep = if typeof(comboStep) == "number" then math.clamp(math.floor(comboStep), 1, 3) else 1
	self.DuelAttackTarget = targetModel
	self.DuelAttackDuration = math.clamp(durationSec, 0.22, 1.4)
	self.DuelAttackRecoveryTail = ProceduralMeleeAnim.GetDuelRecoveryTailSec(isHeavy)
	-- Seed elapsed time from synced server clock so remote enemy swings align with the HUD contracting ring
	self.DuelAttackElapsed = math.clamp(initialElapsedSec or 0.0, 0.0, self.DuelAttackDuration * 0.55)
	self.DuelAttackActive = true
	self.DuelAttackClock = os.clock()
	-- Immediately cancel lingering ParryRiposte / BlockRecoil reaction so Counter-Attack animations play on frame 0
	self.DuelReactionKind = "None"
	self.DuelReactionElapsed = 99.0
	self.MeleeSwingActive = false
	self.MeleeDashActive = false
	self.MeleeHitStopRemaining = 0.0

	self:_stopBlenderCombatAnim(0.06)
	local duelClip = WeaponAnimations.GetDuelAttackClip(
		safeDir,
		isHeavy,
		isRiposte == true,
		self.DuelAttackComboStep,
		self:_getOwnDuelClipWeaponId()
	)
	if duelClip then
		local targetTotalDur = math.max(self.DuelAttackDuration + self.DuelAttackRecoveryTail, 0.28)
		local speed = math.clamp(duelClip.BaseDurationSec / targetTotalDur, 0.5, 2.2)
		local leftHanded = self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left"
		local startPos = math.clamp(self.DuelAttackElapsed * speed, 0.0, duelClip.BaseDurationSec * 0.65)
		self:_playBlenderCombatAnim(duelClip, leftHanded, speed, startPos)
	end
end

function ActiveRagdollController:TriggerDuelReaction(kind: string, durationSec: number)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	if kind == "ParriedStagger" or kind == "BlockRecoil" or kind == "ParryRiposte" or kind == "ShieldBreakStumble" then
		self.DuelAttackActive = false
		self.MeleeSwingActive = false
		self.DuelChainFromDir = nil
		self.DuelChainWeight = 0.0
		self:_stopBlenderCombatAnim(0.06)
	end
	self.DuelReactionKind = kind
	local maxDur = if kind == "ShieldBreakStumble" then 2.65 else 1.1
	self.DuelReactionDuration = math.clamp(durationSec, 0.12, maxDur)
	self.DuelReactionElapsed = 0.0

	local reactClip = WeaponAnimations.GetDuelReactionClip(kind)
	if reactClip then
		local leftHanded = self.Character:GetAttribute(SURVIVAL_ATTR.MeleeHand) == "Left"
		local speed = math.clamp(reactClip.BaseDurationSec / math.max(self.DuelReactionDuration, 0.14), 0.5, 2.2)
		if self.IsLocalOwner or Players:GetPlayerFromCharacter(self.Character) == nil then
			self:_playBlenderCombatAnim(reactClip, leftHanded, speed, 0.0)
		else
			self:_tryAdoptReplicatedBlenderAnim(reactClip, leftHanded)
		end
	end
end

function ActiveRagdollController:TriggerDuelDodge(dodgeDir: string, durationSec: number, stage: number?)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	if dodgeDir ~= "Left" and dodgeDir ~= "Right" and dodgeDir ~= "Back" and dodgeDir ~= "Forward" then
		return
	end
	self:CancelTacticalWorldAction()
	self.DuelAttackActive = false
	self.MeleeSwingActive = false
	self.BlenderPendingFreeFlowCombo = 0
	self:_stopBlenderCombatAnim(0.05)
	self.DuelDodgeDir = dodgeDir
	self.DuelDodgeDuration = math.clamp(durationSec, 0.18, 0.65)
	self.DuelDodgeElapsed = 0.0
	self.DuelDodgeStage = if stage == 2 then 2 else 1
	if self.DuelDodgeStage == 2 then
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
		self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, self.DuelDodgeDuration + 0.25)
	end

	local dodgeClip = if self.DuelDodgeStage == 2
		then WeaponAnimations.GetDodgeRollClip(dodgeDir) or WeaponAnimations.GetDuelDodgeClip(dodgeDir)
		else WeaponAnimations.GetDuelDodgeClip(dodgeDir)
	if dodgeClip then
		local speed = math.clamp(dodgeClip.BaseDurationSec / math.max(self.DuelDodgeDuration, 0.18), 0.5, 2.2)
		self:_playBlenderCombatAnim(dodgeClip, false, speed, 0.0)
	end
end

function ActiveRagdollController:TriggerFinisher(
	style: string,
	targetChar: Model?,
	durationSec: number?,
	impactDelaySec: number?,
	approachSec: number?,
	targetPartName: string?
)
	if self.IsDestroyed or not self.Initialized then
		return
	end
	self.MeleeSwingActive = false
	self.MeleeDashActive = false
	self.DuelAttackActive = false
	self.CarveMonsterActive = false
	self:_resetDownedApproachState()
	self:_stopBlenderWorldLoopTrack(0.06)
	self:_setCarveCleaverPropActive(false)
	self:_setEquippedToolHidden(false)
	self:_stopBlenderCombatAnim(0.06)
	self.BlenderFinisherClipStarted = false
	self.FinisherActive = true
	self.OverLeanElapsed = 0.0
	self.SupportFailureElapsed = 0.0
	self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.65)
	local normalizedStyle = MedicalConfig.NormalizeFinisherStyle(style)
	local spec = MedicalConfig.GetFinisherSpec(normalizedStyle)
	self.FinisherStyle = normalizedStyle
	self.FinisherTarget = targetChar
	self.FinisherElapsed = 0.0
	self.FinisherDuration = math.clamp(durationSec or spec.DurationSec, 0.65, 3.5)
	self.FinisherApproachSec = math.clamp(approachSec or 0.0, 0.0, math.max(self.FinisherDuration - 0.55, 0.0))
	self.FinisherImpactDelay = math.clamp(
		impactDelaySec or (self.FinisherApproachSec + MedicalConfig.GetFinisherLethalDelay(spec)),
		self.FinisherApproachSec + 0.18,
		self.FinisherDuration - 0.10
	)
	self.FinisherTargetPartName = if typeof(targetPartName) == "string" and targetPartName ~= ""
		then targetPartName
		else spec.TargetPartName
	self.FinisherNextHitIdx = 1
	self.FinisherHitStopRemaining = 0.0
end

function ActiveRagdollController:SetMedicalCancelCallback(callback: (() -> ())?)
	self.OnMedicalCancelled = callback
end

function ActiveRagdollController:IsWeaponActionLocked(): boolean
	if self.IsDestroyed or not self.Initialized then
		return false
	end
	if self.CarveMonsterActive or self.Character:GetAttribute(SURVIVAL_ATTR.CarvingMonster) == true then
		return true
	end
	local actorAction = self.Character:GetAttribute(SURVIVAL_ATTR.DownedActorAction)
	if isTacticalDownedAction(actorAction) and actorAction ~= self.LocalCancelledDownedAction then
		return true
	end
	local medEndsAt = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		local medSeq = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionSeq)
		if typeof(medSeq) ~= "number" or medSeq ~= self.LastCancelledMedicalSeq then
			return true
		end
	end
	return false
end

function ActiveRagdollController:SetMonsterCarving(active: boolean)
	if self.IsDestroyed then
		return
	end
	if self.CarveMonsterActive == active then
		return
	end
	self.CarveMonsterActive = active
	if self.IsLocalOwner and IS_CLIENT then
		self.Character:SetAttribute("LocalCarvingMonster", active)
	end
	if active then
		self.MeleeSwingActive = false
		self.MeleeDashActive = false
		self.DuelAttackActive = false
		self.OverLeanElapsed = 0.0
		self.SupportFailureElapsed = 0.0
	else
		self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.45)
		if self.BlenderWorldLoopKey == "Hunt_CarveMonster" then
			self:_stopBlenderWorldLoopTrack(0.12)
		end
		self:_setCarveCleaverPropActive(false)
		if not self:IsWeaponActionLocked() then
			self:_setEquippedToolHidden(false)
			if
				self.WasWorldSpeedModified
				and self.IsLocalOwner
				and self.Humanoid
				and self.Humanoid.Health > 0
				and self.InternalState == "ActiveWalk"
				and not self.IsCrawling
				and self.EffectiveLimpSide == "None"
			then
				self.WasWorldSpeedModified = false
				self.Humanoid.WalkSpeed = self.OriginalWalkSpeed
			end
		end
	end
end

function ActiveRagdollController:CancelTacticalWorldAction(): boolean
	if self.IsDestroyed or not self.Initialized then
		return false
	end
	local cancelledAny = false
	local medEndsAt = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionEndsAt)
	local medSeq = self.Character:GetAttribute(SURVIVAL_ATTR.MedicalActionSeq)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		local seqNum = if typeof(medSeq) == "number" then medSeq else -1
		if seqNum ~= self.LastCancelledMedicalSeq then
			self.LastCancelledMedicalSeq = seqNum
			cancelledAny = true
			if self.IsLocalOwner and IS_CLIENT then
				self.Character:SetAttribute("LocalMedicalCancelledSeq", seqNum)
			end
			if self.BlenderActiveClipKey and string.sub(self.BlenderActiveClipKey, 1, 4) == "Med_" then
				self:_stopBlenderCombatAnim(0.05)
			end
			if self.OnMedicalCancelled then
				self.OnMedicalCancelled()
			end
		end
	end

	if self.CarveMonsterActive then
		self:SetMonsterCarving(false)
		cancelledAny = true
	end

	local actorAction = self.Character:GetAttribute(SURVIVAL_ATTR.DownedActorAction)
	if typeof(actorAction) == "string" and isTacticalDownedAction(actorAction) and actorAction ~= self.LocalCancelledDownedAction then
		self.LocalCancelledDownedAction = actorAction
		self.WasReattachActionActive = false
		self.WasCarryPickUpHold = false
		self.CarryPickUpRemaining = 0.0
		self:_resetDownedApproachState()
		cancelledAny = true
		if
			self.BlenderActiveClipKey == "Limb_ReattachSelf"
			or self.BlenderActiveClipKey == "Limb_ReattachAlly"
			or self.BlenderActiveClipKey == "Carry_PickUp"
		then
			self:_stopBlenderCombatAnim(0.05)
		end
		if self.IsLocalOwner and IS_CLIENT then
			local remFolder = ReplicatedStorage:FindFirstChild("SurvivalSystemRemotes")
			if remFolder then
				local targetRemoteName = if actorAction == "Reattach" then "LimbReattach" else "DownedInteract"
				local rem = remFolder:FindFirstChild(targetRemoteName)
				if rem and rem:IsA("RemoteEvent") then
					rem:FireServer("HoldCancel")
				end
			end
		end
	end

	if cancelledAny then
		self:_stopBlenderWorldLoopTrack(0.05)
		self:_setCarveCleaverPropActive(false)
		self:_setEquippedToolHidden(false)
		if
			self.WasWorldSpeedModified
			and self.IsLocalOwner
			and self.Humanoid
			and self.Humanoid.Health > 0
			and self.InternalState == "ActiveWalk"
			and not self.IsCrawling
			and self.EffectiveLimpSide == "None"
		then
			self.WasWorldSpeedModified = false
			self.Humanoid.WalkSpeed = self.OriginalWalkSpeed
		end
	end
	return cancelledAny
end

function ActiveRagdollController:TriggerSurvivalWorldAction(actionKey: string): boolean
	if self.IsDestroyed or not self.Initialized then
		return false
	end
	if self.InternalState ~= "ActiveWalk" or self.IsCrawling or self:IsWeaponActionLocked() then
		return false
	end
	if hasAnySeveredPart(self.Character, LEFT_ARM_PARTS) then
		return false
	end
	local equippedTool = self.Character:FindFirstChildOfClass("Tool")
	if equippedTool and equippedTool:GetAttribute(SURVIVAL_ATTR.IsReloading) == true then
		return false
	end
	if self.BlenderActiveClipKey and string.find(self.BlenderActiveClipKey, "_Reload", 1, true) ~= nil then
		return false
	end
	local clip = WeaponAnimations.GetSurvivalWorldClip(actionKey)
	if not clip then
		return false
	end
	local animator = self:_getAnimator()
	if not animator then
		return false
	end
	local track = self:_loadBlenderTrack(animator, clip, false)
	if not track then
		return false
	end

	if self.BlenderOverlayTrack and self.BlenderOverlayTrack.IsPlaying and self.BlenderOverlayTrack ~= track then
		pcall(function()
			(self.BlenderOverlayTrack :: AnimationTrack):Stop(0.04)
		end)
	end

	local resolved = track :: AnimationTrack
	resolved.Priority = clip.Priority
	resolved.Looped = false
	local okPlay = pcall(function()
		resolved:Play(clip.FadeInSec, 1.0, 1.0)
	end)
	if not okPlay then
		return false
	end

	self.BlenderOverlayTrack = resolved
	self.WorldLeftArmYieldRemaining = clip.BaseDurationSec
	self.WorldOverlayActionKey = actionKey
	if actionKey == "PickUpDrop" then
		self.PostRecoveryGraceTimer = math.max(self.PostRecoveryGraceTimer, 0.45)
	end
	return true
end

end
