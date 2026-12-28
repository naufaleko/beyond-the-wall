--!strict
-- Shared math, ray/blockcast ground probing, and non-accumulating joint delta helpers for ProceduralGait.
local GaitMath = {}

GaitMath.UP = Vector3.new(0, 1, 0)

local function wrapRad(a)
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function lerp(a, b, alpha)
	return a + (b - a) * alpha
end

local function lerpAngle(a, b, alpha)
	return a + wrapRad(b - a) * alpha
end

local function smoothstep(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function makeRayParams(character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	return params
end

local function groundCast(origin, distance, sensorSize, params)
	local curOrigin = origin
	local curDist = distance
	for _ = 1, 4 do
		local hit
		if sensorSize then
			hit = workspace:Blockcast(CFrame.new(curOrigin), sensorSize, Vector3.new(0, -curDist, 0), params)
		else
			hit = workspace:Raycast(curOrigin, Vector3.new(0, -curDist, 0), params)
		end
		if not hit then return nil end
		local inst = hit.Instance
		if inst.CanCollide and inst.Transparency < 0.85 then
			return hit
		end
		local covered = curOrigin.Y - hit.Position.Y
		curDist -= (covered + 0.05)
		if curDist <= 0.1 then return nil end
		curOrigin = Vector3.new(curOrigin.X, hit.Position.Y - 0.05, curOrigin.Z)
	end
	return nil
end

GaitMath.wrapRad = wrapRad
GaitMath.lerp = lerp
GaitMath.lerpAngle = lerpAngle
GaitMath.smoothstep = smoothstep
GaitMath.makeRayParams = makeRayParams
GaitMath.groundCast = groundCast

function GaitMath.applyJointDelta(self, key, joint, offset, preOffset)
	if not joint or not joint.IsKinematic then return end
	local base = joint.Transform
	local prevWritten = self.lastWritten[key]
	local prevOffset = self.lastOffsets[key]
	local prevPre = self.lastPreOffsets and self.lastPreOffsets[key]
	if prevWritten and (base.Position - prevWritten.Position).Magnitude < 1e-4 then
		local dot = math.clamp(base.LookVector:Dot(prevWritten.LookVector), -1, 1)
		if dot > 0.9999 then
			if prevOffset then
				base = base * prevOffset:Inverse()
			end
			if prevPre then
				base = prevPre:Inverse() * base
			end
		end
	end
	local finalCF = (if preOffset then preOffset * base else base) * offset
	joint.Transform = finalCF
	self.lastOffsets[key] = offset
	if not self.lastPreOffsets then
		self.lastPreOffsets = {}
	end
	self.lastPreOffsets[key] = preOffset
	self.lastWritten[key] = finalCF
end

return GaitMath
