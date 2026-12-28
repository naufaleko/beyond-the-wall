--!strict
-- Terrain drop, slope pitch, and grade sampling for ALSController.
local Config = require(script.Parent:WaitForChild('Config'))

local TerrainSensor = {}

function TerrainSensor.sampleTerrain(self, dt)
	local tc = Config.terrain
	local lc = Config.lean
	if not tc.enabled then
		self.pelvisDrop = 0
		self.slopePitch = 0
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.character }

	local lf = self.character:FindFirstChild('LeftFoot')
	local rf = self.character:FindFirstChild('RightFoot')
	local dropTarget = 0
	if lf and rf then
		local hL = workspace:Raycast(lf.Position + Vector3.new(0, 1.5, 0), Vector3.new(0, -tc.rayLen, 0), params)
		local hR = workspace:Raycast(rf.Position + Vector3.new(0, 1.5, 0), Vector3.new(0, -tc.rayLen, 0), params)
		if hL and hR then
			local diff = math.abs(hL.Position.Y - hR.Position.Y)
			dropTarget = math.clamp(diff * 0.9, 0, tc.maxPelvisDrop)
		end
	end

	local gHit = workspace:Raycast(self.root.Position, Vector3.new(0, -5.5, 0), params)
	self.lastGroundHit = gHit
	local slopeTarget = 0
	local gradeTarget = 0
	if gHit then
		local n = gHit.Normal
		local moveDir = self.humanoid.MoveDirection
		local travelDir
		if moveDir.Magnitude > 0.1 then
			travelDir = Vector3.new(moveDir.X, 0, moveDir.Z)
		else
			local look = self.root.CFrame.LookVector
			travelDir = Vector3.new(look.X, 0, look.Z)
		end
		if travelDir.Magnitude > 1e-3 then
			travelDir = travelDir.Unit
			-- Normal tilts opposite to travel direction when climbing uphill.
			gradeTarget = math.clamp(-n:Dot(travelDir), -0.85, 0.85)
		end
		local localN = self.root.CFrame:VectorToObjectSpace(n)
		local gain = if localN.Z >= 0 then lc.slopePitchGain else (lc.downhillPitchGain or lc.slopePitchGain)
		slopeTarget = math.clamp(-localN.Z * gain, -0.24, 0.20)
	end

	local a = 1 - math.exp(-tc.smoothRate * dt)
	local gradeRate = if Config.slope and Config.slope.smoothRate then Config.slope.smoothRate else tc.smoothRate
	local ga = 1 - math.exp(-gradeRate * dt)
	self.pelvisDrop += (dropTarget - self.pelvisDrop) * a
	self.slopePitch += (slopeTarget - self.slopePitch) * a
	self.slopeGrade += (gradeTarget - self.slopeGrade) * ga
	self.character:SetAttribute('ALSSlopeGrade', self.slopeGrade)
end

return TerrainSensor
