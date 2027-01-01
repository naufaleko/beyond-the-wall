--!strict
--!native

local TraumaHelpers = {}

function TraumaHelpers.quintic01(x: number): number
	local t = math.clamp(x, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
end

function TraumaHelpers.isFiniteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < math.huge
		and math.abs(v.Y) < math.huge
		and math.abs(v.Z) < math.huge
end

function TraumaHelpers.isBeingCarriedOrTreated(character: Model): boolean
	local carriedBy = character:GetAttribute("SurvivalBeingCarriedBy")
	local treatedBy = character:GetAttribute("SurvivalBeingTreatedBy")
	return (typeof(carriedBy) == "string" and carriedBy ~= "")
		or (typeof(treatedBy) == "string" and treatedBy ~= "")
end

function TraumaHelpers.resolveArmJointSide(constraintName: string): number
	if constraintName == "LeftShoulder" or constraintName == "LeftElbow" or constraintName == "LeftWrist" then
		return -1
	elseif constraintName == "RightShoulder" or constraintName == "RightElbow" or constraintName == "RightWrist" then
		return 1
	end
	return 0
end

function TraumaHelpers.getLegWoundSide(limbName: string?): number
	if limbName == "LeftUpperLeg" or limbName == "LeftLowerLeg" or limbName == "LeftFoot" then
		return -1
	elseif limbName == "RightUpperLeg" or limbName == "RightLowerLeg" or limbName == "RightFoot" then
		return 1
	end
	return 0
end

function TraumaHelpers.getArmWoundSide(limbName: string?): number
	if limbName == "LeftUpperArm" or limbName == "LeftLowerArm" or limbName == "LeftHand" then
		return -1
	elseif limbName == "RightUpperArm" or limbName == "RightLowerArm" or limbName == "RightHand" then
		return 1
	end
	return 0
end

-- Avoid circular require on MeleeConfig by checking the canonical melee blade attribute directly
function TraumaHelpers.isHoldingMeleeTool(character: Model): boolean
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then
		return false
	end
	return tool:GetAttribute("IsMeleeBlade") == true
		or tool.Name == "ScrapCleaverBlade"
		or tool.Name == "TacticalHatchet"
		or tool.Name == "TacticalCombatKnife"
		or tool.Name == "ScrapGreatHammer"
end

function TraumaHelpers.computeWorstArmRatio(character: Model, partNames: { string }): number
	local worst = 1.0
	for _, name in partNames do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local hp = part:GetAttribute("LimbHealth")
			local maxHp = part:GetAttribute("LimbMaxHealth")
			if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0 then
				local ratio = math.clamp(hp / maxHp, 0.0, 1.0)
				if ratio < worst then
					worst = ratio
				end
			end
		end
	end
	return worst
end

-- Damped limp spring for wounded arms (MaxTorque stays >= 14, never 0, so arm hangs naturally under gravity)
function TraumaHelpers.computeArmWoundTuning(armStrength: number): (boolean, number, number, number, number, number, number)
	local s = math.clamp(armStrength, 0.0, 1.0)
	local maxTorque = 14.0 + s * 10.0
	local angStrength = 10.0 + s * 8.0
	local angDamping = 5.0 + s * 3.0
	return false, maxTorque, 6000.0, angStrength, angDamping, 6000.0, 220.0
end

-- Clamp wound reach offsets to front/outer reachable surfaces so cross-body arms never clip through torso or limbs
function TraumaHelpers.resolveReachableWoundOffset(
	limbName: string,
	rawOffset: Vector3,
	rawNormal: Vector3,
	armSide: number
): (Vector3, Vector3)
	if limbName == "Head" then
		local x = math.clamp(rawOffset.X, -0.32, 0.32)
		if math.abs(x) < 0.14 then
			x = armSide * 0.24
		end
		local y = math.clamp(rawOffset.Y, -0.18, 0.26)
		local z = math.min(rawOffset.Z, -0.22)
		return Vector3.new(x, y, z), Vector3.new(armSide * 0.35, 0.1, -0.92).Unit
	end

	if limbName == "UpperTorso" or limbName == "LowerTorso" then
		if rawOffset.Z > 0.08 then
			local ribX = armSide * 0.72
			local ribY = math.clamp(rawOffset.Y, -0.35, 0.25)
			return Vector3.new(ribX, ribY, -0.18), Vector3.new(armSide * 0.78, 0.0, -0.62).Unit
		end
		local x = math.clamp(rawOffset.X, -0.62, 0.62)
		local y = math.clamp(rawOffset.Y, -0.45, 0.45)
		local z = math.min(rawOffset.Z, -0.28)
		local n = if rawNormal.Magnitude > 0.05 then rawNormal.Unit else Vector3.new(0.0, 0.0, -1.0)
		if n.Z > -0.25 then
			n = Vector3.new(n.X * 0.5, n.Y * 0.3, -0.85).Unit
		end
		return Vector3.new(x, y, z), n
	end

	local hitArmSide = TraumaHelpers.getArmWoundSide(limbName)
	if hitArmSide ~= 0 then
		local x = math.clamp(rawOffset.X, -0.25, 0.25)
		local y = math.clamp(rawOffset.Y, -0.35, 0.35)
		return Vector3.new(x, y, -0.22), Vector3.new(0.0, 0.0, -1.0)
	end

	local hitLegSide = TraumaHelpers.getLegWoundSide(limbName)
	if hitLegSide ~= 0 then
		local x = math.clamp(rawOffset.X, -0.28, 0.28)
		local y = math.clamp(rawOffset.Y, -0.40, 0.40)
		return Vector3.new(x, y, -0.24), Vector3.new(hitLegSide * 0.25, 0.15, -0.95).Unit
	end

	return rawOffset, if rawNormal.Magnitude > 0.05 then rawNormal.Unit else Vector3.new(0.0, 0.0, -1.0)
end

return TraumaHelpers
