--!strict
--!native
-- Viewer-side drawing of other characters while their limbs run real physics on someone else's machine.
-- Each loose limb is its own assembly and arrives as separate, slow network updates, so it freezes and jumps.
-- The viewer already computes the same pose every frame, so only the root needs to come from the network.

local Types = require(script.Parent.Types)
local Helpers = require(script.Parent.Helpers)

type ActiveRagdollController = Types.ActiveRagdollController
type TrackedJoint = Types.TrackedJoint

-- Parents come first because every limb is placed from the limb above it
local CHAIN = {
	"Waist", "Neck",
	"LeftShoulder", "LeftElbow", "LeftWrist",
	"RightShoulder", "RightElbow", "RightWrist",
	"LeftHip", "LeftKnee", "LeftAnkle",
	"RightHip", "RightKnee", "RightAnkle",
}
local COLLAPSE_BLEND_SEC = 0.2

local isFiniteVector = Helpers.isFiniteVector

return function(ActiveRagdollController: any)
	local function isLoose(joint: TrackedJoint?): boolean
		return joint ~= nil
			and not joint.CurrentIsKinematic
			and joint.Constraint.Parent ~= nil
			and joint.Constraint.Enabled
			and joint.Part.Parent ~= nil
			and joint.Part:GetAttribute("LimbSevered") ~= true
	end

	function ActiveRagdollController:_stepObserverPose(dt: number)
		local state = self.InternalState
		local humanoid = self.Humanoid
		local drawPose = (state == "Stumble" or state == "ActiveWalk")
			and not self.ObserverLodSleeping
			and humanoid ~= nil
			and humanoid.Health > 0
			and not humanoid.Sit
		if drawPose then
			self.ObserverPoseBlend = 1.0
		elseif state == "FullRagdoll" and self.ObserverPoseBlend > 0.0 then
			-- Hand a collapse over to the replicated ragdoll gradually instead of popping into it
			self.ObserverPoseBlend = math.max(0.0, self.ObserverPoseBlend - dt / COLLAPSE_BLEND_SEC)
		else
			self.ObserverPoseBlend = 0.0
		end
		local blend = self.ObserverPoseBlend
		if blend <= 0.0 then
			return
		end

		local shown = self.ObserverShownPose
		local joints = self.JointsByName
		local live: { [string]: CFrame } = {}
		if not drawPose then
			-- Sample before writing: moving a parent below would corrupt the replicated child offsets
			for _, name in CHAIN do
				local joint = joints[name]
				local att0 = if joint then joint.Constraint.Attachment0 else nil
				local att1 = if joint then joint.Constraint.Attachment1 else nil
				if att0 and att1 then
					live[name] = att0.WorldCFrame:ToObjectSpace(att1.WorldCFrame)
				end
			end
		end

		for _, name in CHAIN do
			local joint = joints[name]
			if not isLoose(joint) then
				shown[name] = nil
				continue
			end
			local constraint = joint.Constraint
			local att0 = constraint.Attachment0
			local att1 = constraint.Attachment1
			if not att0 or not att1 then
				continue
			end
			local pose: CFrame? = if drawPose then constraint.Transform else nil
			if not drawPose and shown[name] and live[name] then
				pose = live[name]:Lerp(shown[name], blend)
			end
			if not pose then
				continue
			end
			local target = att0.WorldCFrame * pose * att1.CFrame:Inverse()
			if isFiniteVector(target.Position) then
				joint.Part.CFrame = target
				if drawPose then
					shown[name] = pose
				end
			end
		end
	end
end
