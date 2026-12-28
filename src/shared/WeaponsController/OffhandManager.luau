--!strict
-- Offhand katana weld/cleanup and weapon trail toggling helpers for WeaponController.
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local VFX = require(script.Parent:WaitForChild('Vfx'))

local OffhandManager = {}

function OffhandManager.clearOffhand(self)
	if self.offhandModel then
		self.offhandModel:Destroy()
		self.offhandModel = nil
	end
end

function OffhandManager.attachOffhand(self, tool)
	OffhandManager.clearOffhand(self)
	-- Read from ReplicatedStorage.WeaponTemplates so the unwelded offhand model never drops from StarterPack into the void.
	local templates = ReplicatedStorage:FindFirstChild('WeaponTemplates')
	local src = tool:FindFirstChild('OffhandKatana') or (templates and templates:FindFirstChild('OffhandKatana'))
	if not src then return end
	local leftHand = self.character:FindFirstChild('LeftHand') or self.character:FindFirstChild('LeftLowerArm')
	if not leftHand then return end

	local clone = src:Clone()
	clone.Name = 'EquippedOffhandKatana'
	local offHandle = clone:FindFirstChild('OffhandHandle')
	if not offHandle then
		clone:Destroy()
		return
	end
	clone.PrimaryPart = offHandle
	-- Exact RightGrip parity on LeftGripAttachment with mirrored X/roll angle.
	local leftGripAtt = leftHand:FindFirstChild('LeftGripAttachment')
	local baseCF = if leftGripAtt then leftGripAtt.WorldCFrame else leftHand.CFrame * CFrame.Angles(math.rad(-90), 0, 0)
	clone:PivotTo(baseCF * tool.Grip:Inverse())
	for _, p in clone:GetDescendants() do
		if p:IsA('BasePart') then
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
		end
	end
	clone.Parent = self.character
	local w = Instance.new('WeldConstraint')
	w.Part0 = leftHand
	w.Part1 = offHandle
	w.Parent = offHandle
	self.offhandModel = clone
end

function OffhandManager.setTrails(self, enabled)
	VFX.setTrailsEnabled(self.equippedTool, enabled)
	if self.offhandModel then
		VFX.setTrailsEnabled(self.offhandModel, enabled)
	end
end

return OffhandManager
