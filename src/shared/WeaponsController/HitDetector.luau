--!strict
-- Swept oriented blade box, 3-edge raycast, and front-hemisphere hit detection for WeaponController.
local VFX = require(script.Parent:WaitForChild('Vfx'))
local Audio = require(script.Parent:WaitForChild('Audio'))

local Feel = require(script.Parent:WaitForChild('Feel'))
local SolarSwing = require(script.Parent:WaitForChild('SolarSwing'))

local HitDetector = {}

local function resolveTargetModel(part: Instance?, selfChar: Model): Model?
	local cur: Instance? = part
	while cur and cur ~= workspace do
		if cur:IsA('Model') and cur ~= selfChar then
			if cur:FindFirstChildOfClass('Humanoid') ~= nil
				or cur:GetAttribute('IsMonster') == true
				or cur:GetAttribute('LimbHealthTracked') == true
			then
				return cur
			end
		end
		cur = cur.Parent
	end
	return nil
end

local function closestPointOnSegment(pt, a, b)
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 1e-6 then return a end
	local t = math.clamp((pt - a):Dot(ab) / lenSq, 0, 1)
	return a + ab * t
end

function HitDetector.sweepBlade(self, container, handleName, prevState)
	if not container then return nil end
	local handle = container:FindFirstChild(handleName)
	if not handle then return nil end
	local bb = self.weaponCfg and self.weaponCfg.bladeBox
	local bAtt = handle:FindFirstChild('HitboxBase')
	local tAtt = handle:FindFirstChild('HitboxTip')

	local baseLocal, tipLocal, width, thickness, samples
	if bb then
		baseLocal = bb.base
		tipLocal = bb.tip
		width = bb.width or 1.2
		thickness = bb.thickness or 0.5
		samples = bb.substeps or 5
	elseif bAtt and tAtt then
		baseLocal = bAtt.Position
		tipLocal = tAtt.Position
		width = 1.0
		thickness = 0.5
		samples = 5
	else
		return nil
	end

	local hCF = handle.CFrame
	local curBase = hCF:PointToWorldSpace(baseLocal)
	local curTip = hCF:PointToWorldSpace(tipLocal)
	local midLocal = (baseLocal + tipLocal) * 0.5
	local bladeLen = math.max(0.5, (tipLocal - baseLocal).Magnitude)
	local curBoxCF = hCF * CFrame.new(midLocal)
	local boxSize = Vector3.new(width, bladeLen, thickness)

	local excl = { self.character }
	local vfx = workspace:FindFirstChild('WeaponVFX')
	if vfx then table.insert(excl, vfx) end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excl
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = excl

	local spec = self.attackSpec
	local edgeOffset = width * 0.42
	local edgeOffsets = { 0, -edgeOffset, edgeOffset }
	local shapeTag = string.format('%.2fx%.2fx%.2f', boxSize.X, boxSize.Y, boxSize.Z)

	local function tryConfirmHit(model, part, hitPos, hitNormal)
		if not model or model == self.character or self.hitTargets[model] then return end
		if model:FindFirstChildOfClass('Humanoid') == nil
			and model:GetAttribute('IsMonster') ~= true
			and model:GetAttribute('LimbHealthTracked') ~= true
		then
			return
		end
		if part and part:IsA('BasePart') and not part.CanQuery then return end
		self.hitTargets[model] = true
		local tHrp = model:FindFirstChild('HumanoidRootPart')
		local dist = if tHrp then (tHrp.Position - self.hrp.Position).Magnitude else (hitPos - self.hrp.Position).Magnitude
		self.character:SetAttribute('LastHitPart', part and part.Name or 'unknown')
		self.character:SetAttribute('LastHitDist', math.floor(dist * 100 + 0.5) / 100)
		self.character:SetAttribute('LastHitShape', shapeTag)
		self.character:SetAttribute('LastHitBladeP', math.floor((self.animTime / math.max(0.05, self.animDur)) * 1000 + 0.5) / 1000)
		HitDetector.registerTargetHit(self, model, hitPos, hitNormal, spec)
	end

	local curHand = hCF.Position

	-- Pass 1: oriented box sweeps matching the physical blade/head geometry.
	for i = 0, samples do
		local f = i / samples
		local stepBoxCF = if prevState then prevState.boxCF:Lerp(curBoxCF, f) else curBoxCF
		local pHand = if prevState and prevState.hand then prevState.hand:Lerp(curHand, f) else curHand
		local p0 = if prevState then prevState.base:Lerp(curBase, f) else curBase
		local p1 = if prevState then prevState.tip:Lerp(curTip, f) else curTip

		local parts = workspace:GetPartBoundsInBox(stepBoxCF, boxSize, overlap)
		for _, p in parts do
			if p.CanQuery and not p:FindFirstAncestorOfClass('Accessory') then
				local model = resolveTargetModel(p, self.character)
				if model and not self.hitTargets[model] then
					local bladePt = closestPointOnSegment(p.Position, p0, p1)
					local normalVec = bladePt - p.Position
					local hitNormal = if normalVec.Magnitude > 1e-3 then normalVec.Unit else (p.Position - self.hrp.Position).Unit
					local hitPos = p.Position:Lerp(bladePt, 0.5)
					tryConfirmHit(model, p, hitPos, hitNormal)
				end
			end
		end

		-- Pass 2: 3-edge raycasts from handle origin to tip prevent tunneling & inner-grip misses.
		local seg = p1 - pHand
		if seg.Magnitude > 0.1 then
			local rightVec = stepBoxCF.RightVector
			for _, ox in edgeOffsets do
				local shift = rightVec * ox
				local hit = workspace:Raycast(pHand + shift, seg, rayParams)
				if hit and hit.Instance and not hit.Instance:FindFirstAncestorOfClass('Accessory') then
					local model = resolveTargetModel(hit.Instance, self.character)
					tryConfirmHit(model, hit.Instance, hit.Position, hit.Normal)
				end
			end
		end
	end

	-- Pass 3: Front-hemisphere point-blank + wide forward cleave check.
	-- Ensures enemies pressed against the player or standing inside the broad front swing arc always register,
	-- while rejecting enemies behind or far out to the side.
	local wCfg = self.weaponCfg
	local closeRange = (wCfg and wCfg.closeRange) or 4.5
	local frontRadius = (wCfg and wCfg.frontRadius) or ((wCfg and wCfg.reach or 6.5) + 1.0)
	local halfAngleDeg = if spec and spec.isThrust then 28 else ((wCfg and wCfg.frontHalfAngleDeg) or 74)
	local minDot = math.cos(math.rad(halfAngleDeg))
	local hrpPos = self.hrp.Position
	local fwdLook = self.hrp.CFrame.LookVector
	local fwdFlat = Vector3.new(fwdLook.X, 0, fwdLook.Z)
	fwdFlat = if fwdFlat.Magnitude > 1e-3 then fwdFlat.Unit else Vector3.new(0, 0, -1)

	local state = { hand = curHand, base = curBase, tip = curTip, boxCF = curBoxCF }
	if not SolarSwing.hasArrived(self, spec) then
		return state
	end
	local arcCenter = hrpPos + fwdFlat * (frontRadius * 0.42)
	local arcParts = workspace:GetPartBoundsInRadius(arcCenter, frontRadius * 0.78, overlap)
	for _, p in arcParts do
		if p.CanQuery and not p:FindFirstAncestorOfClass('Accessory') then
			local model = resolveTargetModel(p, self.character)
			if model and not self.hitTargets[model] then
				local tHum = model:FindFirstChildOfClass('Humanoid')
				local tHrp = model:FindFirstChild('HumanoidRootPart') or model.PrimaryPart
				local isAlive = (tHum ~= nil and tHum.Health > 0) or model:GetAttribute('MonsterAlive') == true
				if isAlive and tHrp then
					local delta = tHrp.Position - hrpPos
					local dy = math.abs(delta.Y)
					local flat = Vector3.new(delta.X, 0, delta.Z)
					local flatDist = flat.Magnitude
					if dy <= 4.4 then
						local dot = if flatDist > 0.05 then flat.Unit:Dot(fwdFlat) else 1.0
						local isPointBlank = (flatDist <= closeRange and dot >= -0.10)
						local isFrontArc = (flatDist <= frontRadius and dot >= minDot)
						if isPointBlank or isFrontArc then
							local bladePt = closestPointOnSegment(tHrp.Position, curBase, curTip)
							local hitPos = tHrp.Position:Lerp(bladePt, 0.35)
							local hitNormal = if flatDist > 0.05 then -flat.Unit else -fwdFlat
							tryConfirmHit(model, p, hitPos, hitNormal)
						end
					end
				end
			end
		end
	end

	return state
end

function HitDetector.registerTargetHit(self, targetModel, hitPos, hitNormal, spec)
	local heavy = (spec.ragdollKind == 'ragdoll') or (self.weaponCfg.mass >= 22)
	VFX.spawnHitFX(hitPos, hitNormal, self.weaponCfg, heavy)
	if self.solarBurst and self.attackKind == 'combo' then
		self.solarBurst(hitPos)
	end
	Audio.playHit(hitPos, self.weaponCfg.element, heavy)

	local stop = Feel.hitstop(spec.hitstop, heavy)
	if stop > 0 then
		self.hitstopUntil = math.max(self.hitstopUntil, os.clock() + stop)
	end
	Feel.flashTarget(targetModel, self.weaponCfg.primaryColor, stop + 0.16)
	Feel.impact(targetModel:GetPivot().Position - self.hrp.Position, (spec.shake or 0.4) * (if heavy then 1.25 else 1.0))

	local dir = (targetModel:GetPivot().Position - self.hrp.Position)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	flatDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else self.hrp.CFrame.LookVector

	self.character:SetAttribute('LastHitTarget', targetModel.Name)
	if self.hitRemote then
		self.hitRemote:FireServer(
			self.weaponId,
			targetModel,
			hitPos,
			flatDir,
			spec.damage or 20,
			spec.knockback or 28,
			spec.upLift or 8,
			spec.ragdollKind or 'stagger'
		)
	end
end

return HitDetector

