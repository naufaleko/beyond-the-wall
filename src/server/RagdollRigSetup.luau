--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))

type RagdollMode = RagdollConfig.RagdollMode
type LimpSide = RagdollConfig.LimpSide

local RagdollRigSetup = {}

local VALID_MODES: { [string]: boolean } = table.freeze({
	ActiveWalk = true,
	Stumble = true,
	FullRagdoll = true,
})

local VALID_LIMP_SIDES: { [string]: boolean } = table.freeze({
	None = true,
	Left = true,
	Right = true,
	Both = true,
})

local sessionCounter = 0

function RagdollRigSetup.IsValidMode(mode: unknown): boolean
	return typeof(mode) == "string" and VALID_MODES[mode] == true
end

function RagdollRigSetup.IsValidLimpSide(side: unknown): boolean
	return typeof(side) == "string" and VALID_LIMP_SIDES[side] == true
end

function RagdollRigSetup.InitializeCharacter(character: Model): boolean
	if not RigUtils.WaitForWorkspaceParent(character, RagdollConfig.SpawnWaitTimeout) then
		return false
	end

	local lowerTorso = character:WaitForChild("LowerTorso", RagdollConfig.SpawnWaitTimeout)
	local hrp = character:WaitForChild("HumanoidRootPart", RagdollConfig.SpawnWaitTimeout)
	if not lowerTorso or not lowerTorso:IsA("BasePart") or not hrp or not hrp:IsA("BasePart") then
		return false
	end

	local rootJoint = lowerTorso:WaitForChild("Root", RagdollConfig.SpawnWaitTimeout)
	if not rootJoint or not rootJoint:IsA("AnimationConstraint") then
		warn(
			"[RagdollRigSetup] Missing AnimationConstraint 'LowerTorso.Root' on "
				.. character.Name
				.. ". Verify StarterPlayer.AvatarJointUpgrade is Enabled."
		)
		return false
	end

	RigUtils.EnsureCharacterNoCollisions(character, hrp, lowerTorso, "")
	if RagdollConfig.ApplyBodyWeights(character) then
		character:SetAttribute(RagdollConfig.PhysicalWeightsAttributeName, true)
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Keep joints intact on death so fading-strength mortal collapse stays in natural ragdoll
		humanoid.BreakJointsOnDeath = false
	end

	-- Stamp a unique session token so clients drop stale replication packets across respawns
	sessionCounter += 1
	character:SetAttribute(RagdollConfig.SessionAttributeName, sessionCounter)
	character:SetAttribute(RagdollConfig.ModeAttributeName, "ActiveWalk")
	character:SetAttribute(RagdollConfig.SimulatedLimpAttributeName, "None")
	return true
end

function RagdollRigSetup.SetCharacterMode(character: Model, mode: RagdollMode)
	if not character.Parent or not VALID_MODES[mode] then
		return
	end

	-- Replicate intent via Attribute only; the Client network owner executes all Humanoid and joint mutations
	character:SetAttribute(RagdollConfig.ModeAttributeName, mode)
end

function RagdollRigSetup.SetCharacterSimulatedLimp(character: Model, side: LimpSide)
	if not character.Parent or not VALID_LIMP_SIDES[side] then
		return
	end

	character:SetAttribute(RagdollConfig.SimulatedLimpAttributeName, side)
end

-- Fallback for external Health=0 kills: disable non-Root AnimationConstraints and keep AJU's native BallSocket limits untouched
function RagdollRigSetup.ApplyDeadCorpseRagdoll(character: Model)
	if not character.Parent then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.BreakJointsOnDeath = false
		humanoid.AutoRotate = false
		humanoid.PlatformStand = true
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0.0)
			end
			if humanoid.Health <= 0 then
				animator:Destroy()
			end
		end
	end

	local function applyNativeBallSocketRagdoll()
		if not character.Parent then
			return
		end
		local hrp = character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp.Anchored = false
			hrp.CanCollide = false
			hrp.Massless = true
		end

		for _, child in character:GetChildren() do
			if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
				child.Anchored = false
				child.CanCollide = child:GetAttribute("LimbSevered") ~= true
			end
		end

		for _, desc in character:GetDescendants() do
			if desc:IsA("AnimationConstraint") then
				local parentPart = desc.Parent
				local isRootJoint = desc.Name == "Root" and parentPart ~= nil and parentPart.Name == "LowerTorso"
				if isRootJoint then
					desc.Enabled = true
					desc.IsKinematic = true
					desc.MaxTorque = 100000
					desc.MaxForce = 100000
				else
					desc.IsKinematic = false
					desc.Enabled = false
				end
			elseif desc:IsA("BallSocketConstraint") then
				desc.Enabled = true
			end
		end
	end

	applyNativeBallSocketRagdoll()
	task.defer(applyNativeBallSocketRagdoll)
	task.delay(0.06, applyNativeBallSocketRagdoll)
end

return RagdollRigSetup
