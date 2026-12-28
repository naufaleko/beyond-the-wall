--!strict
-- Rules shared by the client prediction and the server, so both agree on reach.
local SkillMath = {}

function SkillMath.solarWave(sk, charge)
	local c = math.clamp(charge or 0, 0, 1)
	return {
		range = sk.minRange + (sk.range - sk.minRange) * c,
		width = sk.minWidth + (sk.width - sk.minWidth) * c,
		damage = sk.minDamage + (sk.damage - sk.minDamage) * c,
		knockback = 30 + 35 * c,
	}
end

-- Distance along dir until solid scenery. Characters are ignored.
function SkillMath.clearRange(origin, dir, maxRange)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local excluded = {}
	local vfx = workspace:FindFirstChild('WeaponVFX')
	if vfx then table.insert(excluded, vfx) end
	for _ = 1, 12 do
		params.FilterDescendantsInstances = excluded
		local hit = workspace:Raycast(origin, dir * maxRange, params)
		if not hit then return maxRange end
		local model = hit.Instance:FindFirstAncestorOfClass('Model')
		if model and model:FindFirstChildOfClass('Humanoid') then
			table.insert(excluded, model)
		else
			return math.max(0, (hit.Position - origin).Magnitude - 2)
		end
	end
	return maxRange
end

return SkillMath
