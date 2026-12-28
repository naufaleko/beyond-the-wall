--!strict
--!native

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = script.Parent.Parent
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local PerformanceConfig = require(Shared:WaitForChild("PerformanceConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local WeaponAnimations = require(Shared:WaitForChild("WeaponAnimations"))
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local Types = require(script.Parent.Types)

type RagdollMode = Types.RagdollMode
type InternalState = Types.InternalState
type JointGroup = Types.JointGroup
type JointGroupTuning = Types.JointGroupTuning
type LimpSide = Types.LimpSide
type ActiveRagdollControllerImpl = Types.ActiveRagdollControllerImpl

local Helpers = {}

local SURVIVAL_ATTR = SurvivalTypes.Attributes
local terminalScanClip = WeaponAnimations.GetClip("Hunt_FocusScanPulse")
local terminalScanAssetId = if terminalScanClip
	then WeaponAnimations.ResolveAssetId(terminalScanClip, false)
	else 0
local WAKEUP_FACE_UP_ATTR = "ActiveWakeupFaceUp"
local WAKEUP_ROLL_DIR_ATTR = "ActiveWakeupRollDir"
local WAKEUP_DURATION_ATTR = "ActiveWakeupDuration"
local WAKEUP_YAW_ATTR = "ActiveWakeupYaw"
local WAKEUP_SEQ_ATTR = "ActiveWakeupSeq"
local LEFT_ARM_PARTS = table.freeze({ "LeftUpperArm", "LeftLowerArm", "LeftHand" })
local RIGHT_ARM_PARTS = table.freeze({ "RightUpperArm", "RightLowerArm", "RightHand" })

local IS_CLIENT = RunService:IsClient()
local nextObserverLodBucket = 0
local observerLodFrameCounter = 0
if IS_CLIENT then
	RunService.PreSimulation:Connect(function()
		observerLodFrameCounter = (observerLodFrameCounter + 1) % 100000
	end)
end

local CLIENT_GAME_SETTINGS: UserGameSettings? = nil
if IS_CLIENT then
	local okGs, gs = pcall(function()
		return UserSettings():GetService("UserGameSettings")
	end)
	if okGs and gs then
		CLIENT_GAME_SETTINGS = gs
	end
end

local function getClientPerfSpec(): PerformanceConfig.PerformancePresetSpec
	if not IS_CLIENT then
		return PerformanceConfig.Presets.High
	end
	local lp = Players.LocalPlayer
	local raw = if lp then lp:GetAttribute(PerformanceConfig.Attributes.PresetId) else nil
	local presetId: PerformanceConfig.PerformancePresetId = if PerformanceConfig.IsValidPreset(raw)
		then raw :: PerformanceConfig.PerformancePresetId
		else "Balanced"
	return PerformanceConfig.GetSpec(presetId)
end

local CLIENT_GAME_SETTINGS: UserGameSettings? = nil
if IS_CLIENT then
	local okGs, gs = pcall(function()
		return UserSettings():GetService("UserGameSettings")
	end)
	if okGs and gs then
		CLIENT_GAME_SETTINGS = gs
	end
end

local function isClientRobloxShiftLocked(sprintOverrideActive: boolean?): boolean
	if not IS_CLIENT or CLIENT_GAME_SETTINGS == nil then
		return false
	end
	if Players.LocalPlayer ~= nil and Players.LocalPlayer:GetAttribute("ShdTerminalOpen") == true then
		return false
	end
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		return false
	end
	return sprintOverrideActive == true
		or (CLIENT_GAME_SETTINGS :: UserGameSettings).RotationType == Enum.RotationType.CameraRelative
end

local function isTerminalScanTrack(track: AnimationTrack): boolean
	if terminalScanAssetId <= 0 then
		return false
	end
	local animation = track.Animation
	return animation ~= nil and tonumber(string.match(animation.AnimationId, "%d+")) == terminalScanAssetId
end

local LIMP_CYCLE_ORDER: { LimpSide } = table.freeze({ "None", "Left", "Right", "Both" })

local ALS_LOOP_CLIP_KEYS: { string } = table.freeze({
	"ALS_Idle",
	"ALS_Walk_Fwd",
	"ALS_Run_Fwd",
	"ALS_Run_Bwd",
	"ALS_Strafe_L",
	"ALS_Strafe_R",
	"ALS_Sprint_Fwd",
	"ALS_FallLoop",
	"ALS_Crouch_Idle",
	"ALS_Crouch_Walk_F",
	"ALS_Crouch_Walk_B",
	"ALS_Crouch_Walk_L",
	"ALS_Crouch_Walk_R",
	"ALS_Prone_Idle",
	"ALS_Prone_Crawl_F",
	"ALS_Prone_Crawl_B",
	"Prone_Rifle_IdleAim",
	"Prone_Rifle_Crawl",
})

local function resolveStanceClipKey(
	rootCF: CFrame,
	worldMoveDir: Vector3,
	planarSpeed: number,
	isProne: boolean,
	holdingLongGun: boolean?
): (string, number)
	if planarSpeed < 0.15 or worldMoveDir.Magnitude < 0.08 then
		if isProne and holdingLongGun then
			return "Prone_Rifle_IdleAim", 1.0
		end
		return (if isProne then "ALS_Prone_Idle" else "ALS_Crouch_Idle"), 1.0
	end

	local flatDir = Vector3.new(worldMoveDir.X, 0, worldMoveDir.Z)
	local unitDir = if flatDir.Magnitude > 1e-3 then flatDir.Unit else -rootCF.LookVector
	local localDir = rootCF:VectorToObjectSpace(unitDir)
	local fwd = -localDir.Z
	local right = localDir.X

	if isProne then
		if holdingLongGun then
			local rate = math.clamp(planarSpeed / 4.5, 0.65, 1.35)
			return "Prone_Rifle_Crawl", rate
		end
		local clip = if fwd >= -0.15 then "ALS_Prone_Crawl_F" else "ALS_Prone_Crawl_B"
		local rate = math.clamp(planarSpeed / 4.5, 0.65, 1.35)
		return clip, rate
	end

	-- 4-way crouch with slight F/B bias to prevent diagonal flicker
	local clip: string
	if math.abs(fwd) >= math.abs(right) * 0.92 then
		clip = if fwd >= 0 then "ALS_Crouch_Walk_F" else "ALS_Crouch_Walk_B"
	else
		clip = if right >= 0 then "ALS_Crouch_Walk_R" else "ALS_Crouch_Walk_L"
	end
	local rate = math.clamp(planarSpeed / 8.5, 0.70, 1.35)
	return clip, rate
end

local LOWER_BODY_ACTION_URL_SET: { [string]: boolean } = (function()
	local set: { [string]: boolean } = {}
	for _, clip in WeaponAnimations.Clips do
		if
			clip.DrivesLowerBody
			and clip.Priority ~= Enum.AnimationPriority.Core
			and clip.Priority.Value >= Enum.AnimationPriority.Action.Value
		then
			if clip.RightAssetId > 0 then
				set["rbxassetid://" .. tostring(clip.RightAssetId)] = true
			end
			if clip.LeftAssetId > 0 then
				set["rbxassetid://" .. tostring(clip.LeftAssetId)] = true
			end
		end
	end
	return table.freeze(set)
end)()

local function wrapAngleRad(angle: number): number
	return math.atan2(math.sin(angle), math.cos(angle))
end

local function shortestAngleDelta(fromYaw: number, toYaw: number): number
	return math.atan2(math.sin(toYaw - fromYaw), math.cos(toYaw - fromYaw))
end

local function yawFromFlatVector(v: Vector3, fallbackYaw: number): number
	local mag = math.sqrt(v.X * v.X + v.Z * v.Z)
	if mag < 1e-3 then
		return fallbackYaw
	end
	return math.atan2(-v.X / mag, -v.Z / mag)
end

local function resolveJointLegSide(constraint: AnimationConstraint, part: BasePart): number
	local cname = constraint.Name
	local pname = part.Name
	if
		cname == "LeftHip"
		or cname == "LeftKnee"
		or cname == "LeftAnkle"
		or pname == "LeftUpperLeg"
		or pname == "LeftLowerLeg"
		or pname == "LeftFoot"
	then
		return -1
	elseif
		cname == "RightHip"
		or cname == "RightKnee"
		or cname == "RightAnkle"
		or pname == "RightUpperLeg"
		or pname == "RightLowerLeg"
		or pname == "RightFoot"
	then
		return 1
	end
	return 0
end

local function computeWorstPartHealthRatio(character: Model, partNames: { string }): number
	local worstRatio = 1.0
	for _, partName in partNames do
		local part = character:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			local hp = part:GetAttribute("LimbHealth")
			local maxHp = part:GetAttribute("LimbMaxHealth")
			if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0.0 then
				local ratio = math.clamp(hp / maxHp, 0.0, 1.0)
				if ratio < worstRatio then
					worstRatio = ratio
				end
			end
		end
	end
	return worstRatio
end

local function hasAnySeveredPart(character: Model, partNames: { string }): boolean
	for _, partName in partNames do
		local part = character:FindFirstChild(partName)
		if part and part:IsA("BasePart") and part:GetAttribute("LimbSevered") == true then
			return true
		end
	end
	return false
end

local function computeLegHealthInjury(
	character: Model,
	partNames: { string },
	thresholdRatio: number,
	minSeverity: number
): (number, number)
	local worstRatio = computeWorstPartHealthRatio(character, partNames)
	if worstRatio <= thresholdRatio then
		local t = math.clamp((thresholdRatio - worstRatio) / math.max(thresholdRatio, 0.01), 0.0, 1.0)
		return minSeverity + (1.0 - minSeverity) * t, worstRatio
	end

	return 0.0, worstRatio
end

local function isPlayerSteering(): boolean
	if not IS_CLIENT or UserInputService:GetFocusedTextBox() ~= nil then
		return false
	end
	return UserInputService:IsKeyDown(Enum.KeyCode.W)
		or UserInputService:IsKeyDown(Enum.KeyCode.A)
		or UserInputService:IsKeyDown(Enum.KeyCode.S)
		or UserInputService:IsKeyDown(Enum.KeyCode.D)
		or UserInputService:IsKeyDown(Enum.KeyCode.Up)
		or UserInputService:IsKeyDown(Enum.KeyCode.Down)
		or UserInputService:IsKeyDown(Enum.KeyCode.Left)
		or UserInputService:IsKeyDown(Enum.KeyCode.Right)
end

local function isFiniteNumber(n: number): boolean
	return n == n and n < math.huge and n > -math.huge
end

local function isFiniteVector(v: Vector3): boolean
	return isFiniteNumber(v.X) and isFiniteNumber(v.Y) and isFiniteNumber(v.Z)
end

local function isSameCFrame(a: CFrame, b: CFrame): boolean
	if (a.Position - b.Position).Magnitude > 1e-3 then
		return false
	end
	return a.LookVector:Dot(b.LookVector) > 0.9999 and a.UpVector:Dot(b.UpVector) > 0.9999
end

local function sampleOrganicWave(t: number, seed: number, primaryFreq: number, detailFreq: number): number
	-- 2-octave Perlin noise produces non-repeating drunken drift with organic pauses and surges
	local primary = math.noise(t * primaryFreq, seed, 0.37) * 1.55
	local detail = math.noise(t * detailFreq, seed + 17.3, 1.91) * 0.65
	return math.clamp(primary + detail, -1.0, 1.0)
end

local function resolveJointPart(constraint: AnimationConstraint): BasePart?
	local attachment1 = constraint.Attachment1
	if attachment1 and attachment1.Parent and attachment1.Parent:IsA("BasePart") then
		return attachment1.Parent
	end

	local parent = constraint.Parent
	if parent and parent:IsA("BasePart") then
		return parent
	end

	return nil
end

local function resolveJointGroup(constraint: AnimationConstraint, part: BasePart): JointGroup
	local byConstraint = RagdollConfig.JointGroupByConstraintName[constraint.Name]
	if byConstraint then
		return byConstraint
	end

	local attachment0 = constraint.Attachment0
	if attachment0 and attachment0.Parent and attachment0.Parent.Name == "HumanoidRootPart" then
		return "Root"
	end

	local byPart = RagdollConfig.JointGroupByPartName[part.Name]
	if byPart then
		return byPart
	end

	-- Fallback cleanly for custom R15 extensions so unknown joints stay softly damped
	return "UpperLimbs"
end

local function probeProperty(instance: Instance, propertyName: string): boolean
	local ok = pcall(function()
		local _ = (instance :: any)[propertyName]
	end)
	return ok
end


local function isArmJointOnSide(constraintName: string, sideSign: number): boolean
	if sideSign == -1 then
		return constraintName == "LeftShoulder" or constraintName == "LeftElbow" or constraintName == "LeftWrist"
	elseif sideSign == 1 then
		return constraintName == "RightShoulder" or constraintName == "RightElbow" or constraintName == "RightWrist"
	end
	return false
end

local function isTacticalDownedAction(action: unknown): boolean
	return action == "Revive" or action == "Rob" or action == "Reattach" or action == "CarryPickUp"
end


Helpers.SURVIVAL_ATTR = SURVIVAL_ATTR
Helpers.WAKEUP_FACE_UP_ATTR = WAKEUP_FACE_UP_ATTR
Helpers.WAKEUP_ROLL_DIR_ATTR = WAKEUP_ROLL_DIR_ATTR
Helpers.WAKEUP_DURATION_ATTR = WAKEUP_DURATION_ATTR
Helpers.WAKEUP_YAW_ATTR = WAKEUP_YAW_ATTR
Helpers.WAKEUP_SEQ_ATTR = WAKEUP_SEQ_ATTR
Helpers.LEFT_ARM_PARTS = LEFT_ARM_PARTS
Helpers.RIGHT_ARM_PARTS = RIGHT_ARM_PARTS
Helpers.IS_CLIENT = IS_CLIENT
Helpers.CLIENT_GAME_SETTINGS = CLIENT_GAME_SETTINGS
Helpers.LIMP_CYCLE_ORDER = LIMP_CYCLE_ORDER
Helpers.ALS_LOOP_CLIP_KEYS = ALS_LOOP_CLIP_KEYS
Helpers.LOWER_BODY_ACTION_URL_SET = LOWER_BODY_ACTION_URL_SET

Helpers.getClientPerfSpec = getClientPerfSpec
Helpers.isClientRobloxShiftLocked = isClientRobloxShiftLocked
Helpers.isTerminalScanTrack = isTerminalScanTrack
Helpers.resolveStanceClipKey = resolveStanceClipKey
Helpers.wrapAngleRad = wrapAngleRad
Helpers.shortestAngleDelta = shortestAngleDelta
Helpers.yawFromFlatVector = yawFromFlatVector
Helpers.resolveJointLegSide = resolveJointLegSide
Helpers.computeWorstPartHealthRatio = computeWorstPartHealthRatio
Helpers.hasAnySeveredPart = hasAnySeveredPart
Helpers.computeLegHealthInjury = computeLegHealthInjury
Helpers.isPlayerSteering = isPlayerSteering
Helpers.isFiniteNumber = isFiniteNumber
Helpers.isFiniteVector = isFiniteVector
Helpers.isSameCFrame = isSameCFrame
Helpers.sampleOrganicWave = sampleOrganicWave
Helpers.resolveJointPart = resolveJointPart
Helpers.resolveJointGroup = resolveJointGroup
Helpers.probeProperty = probeProperty
Helpers.isArmJointOnSide = isArmJointOnSide
Helpers.isTacticalDownedAction = isTacticalDownedAction

function Helpers.quintic01(x: number): number
	local t = math.clamp(x, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
end

function Helpers.getFreeFlowTargetRoot(targetModel: Model?): BasePart?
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

function Helpers.isFirearmReloadClipKey(clipKey: string?): boolean
	return clipKey == "Pistol_Reload" or clipKey == "Shotgun_Reload" or clipKey == "SMG_Reload"
end

function Helpers.isAnyFirearmActionClipKey(clipKey: string?): boolean
	return Helpers.isFirearmReloadClipKey(clipKey)
		or clipKey == "Gun_EquipDraw"
		or clipKey == "Pistol_FireRecoil"
		or clipKey == "Shotgun_FirePump"
		or clipKey == "SMG_FireRecoil"
end

function Helpers.allocObserverLodBucket(): number
	nextObserverLodBucket = (nextObserverLodBucket + 1) % 2
	return nextObserverLodBucket
end

function Helpers.getObserverLodFrameCounter(): number
	return observerLodFrameCounter
end

return Helpers
