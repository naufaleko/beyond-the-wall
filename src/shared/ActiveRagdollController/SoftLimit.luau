--!strict
--!native

local SoftLimitConfig = require(script.Parent.SoftLimitConfig)

export type SoftLimitLimits = SoftLimitConfig.SoftLimitLimits

local SoftLimit = {}

-- Decomposes att1 relative to att0 into swing (angle between X axes) and twist (rotation about X) in radians.
function SoftLimit.decompose(rel: CFrame): (number, number)
	local v = rel.RightVector
	local swing = math.acos(math.clamp(v.X, -1, 1))
	local swingCF = CFrame.identity
	local axis = Vector3.xAxis:Cross(v)
	if axis.Magnitude > 1e-6 then
		swingCF = CFrame.fromAxisAngle(axis.Unit, swing)
	end
	local t = swingCF:Inverse() * rel
	local twist = math.atan2(t.UpVector.Z, t.UpVector.Y)
	return swing, twist
end

-- Returns 0 at NBP (neutral twist / zero swing) and 1 at the soft limit boundary (hardLimit * softMargin).
function SoftLimit.deviation(swing: number, twist: number, limits: SoftLimitLimits): number
	local softMargin = limits.softMargin or 1
	local xs = 0
	if limits.swing > 1e-4 then
		local effSwing = limits.swing * softMargin
		local minSoft = limits.minSoftSwing
		if minSoft and effSwing < minSoft then
			effSwing = minSoft
		end
		xs = swing / effSwing
	end

	local nbp = limits.nbpTwist
	if nbp == nil then
		nbp = (limits.twistMin + limits.twistMax) * 0.5
	end

	local xt = 0
	if twist >= nbp then
		local span = (limits.twistMax - nbp) * softMargin
		if span > 1e-4 then
			xt = (twist - nbp) / span
		end
	else
		local span = (nbp - limits.twistMin) * softMargin
		if span > 1e-4 then
			xt = (nbp - twist) / span
		end
	end
	return math.max(xs, xt)
end

-- tan() stays near-linear around NBP and ramps sharply near x = 1; tauMax caps solver torque.
function SoftLimit.torque(x: number, k: number, tauMax: number, maxX: number): number
	local c = math.clamp(x, 0, maxX)
	return math.min(tauMax, k * (2 / math.pi) * math.tan(c * math.pi / 2))
end

return SoftLimit
