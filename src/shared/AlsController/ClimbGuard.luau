--!strict
-- The Humanoid treats low bodies as ladders: it climbs other characters and hangs there once the keys are released.
local ClimbGuard = {}

local PROBE_DISTANCE = 2.6
local BLOCK_TIME = 0.5
local HANG_TIME = 0.15
-- Real ladders go higher than this, so letting go of them halfway up stays possible only near the ground
local LOW_HANG_STUDS = 3.0

local function makeParams(character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	return params
end

local function isCharacterAhead(self, params)
	local look = self.root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return false
	end
	local half = self.root.Size.Y * 0.5
	for _, offset in { -half - self.humanoid.HipHeight * 0.5, -half, 0 } do
		local hit = workspace:Spherecast(self.root.Position + Vector3.new(0, offset, 0), 0.4, flat.Unit * PROBE_DISTANCE, params)
		local model = hit and hit.Instance:FindFirstAncestorOfClass('Model')
		if model and model:FindFirstChildOfClass('Humanoid') then
			return true
		end
	end
	return false
end

local function letGo(self)
	self.humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	self.climbBlockedUntil = os.clock() + BLOCK_TIME
	self.climbHangTime = 0
	self.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
end

function ClimbGuard.step(self, dt)
	local humanoid = self.humanoid
	if self.climbBlockedUntil then
		if os.clock() >= self.climbBlockedUntil then
			if isCharacterAhead(self, makeParams(self.character)) then
				self.climbBlockedUntil = os.clock() + BLOCK_TIME
			else
				ClimbGuard.release(self)
			end
		end
		return
	end
	if humanoid:GetState() ~= Enum.HumanoidStateType.Climbing then
		self.climbHangTime = 0
		return
	end
	local params = makeParams(self.character)
	if isCharacterAhead(self, params) then
		letGo(self)
		return
	end
	self.climbHangTime = if humanoid.MoveDirection.Magnitude < 0.1 then (self.climbHangTime or 0) + dt else 0
	if self.climbHangTime >= HANG_TIME then
		local standing = humanoid.HipHeight + self.root.Size.Y * 0.5
		if workspace:Raycast(self.root.Position, Vector3.new(0, -(standing + LOW_HANG_STUDS), 0), params) then
			letGo(self)
		end
	end
end

function ClimbGuard.release(self)
	if self.climbBlockedUntil then
		self.climbBlockedUntil = nil
		self.humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
	end
end

return ClimbGuard
