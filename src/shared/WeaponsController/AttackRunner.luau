--!strict
-- Combo progression, Ground Slam, Air Dive, lunge decay, and active attack step logic.
local WeaponsFolder = script.Parent
local Config = require(WeaponsFolder:WaitForChild('Config'))
local VFX = require(WeaponsFolder:WaitForChild('Vfx'))
local Audio = require(WeaponsFolder:WaitForChild('Audio'))
local AnimData = require(WeaponsFolder:WaitForChild('AnimData'))

local OffhandManager = require(script.Parent:WaitForChild('OffhandManager'))
local HitDetector = require(script.Parent:WaitForChild('HitDetector'))
local PoseDriver = require(script.Parent:WaitForChild('PoseDriver'))

local Feel = require(WeaponsFolder:WaitForChild('Feel'))

local WeaponSkills = require(script.Parent:WaitForChild('WeaponSkills'))
local SolarSwing = require(script.Parent:WaitForChild('SolarSwing'))


local AttackRunner = {}

function AttackRunner.finishAttack(self, softBlendOut)
	WeaponSkills.cleanup(self)
	if softBlendOut and self.attacking then
		local isMoving = self.humanoid.MoveDirection.Magnitude > 0.12
		PoseDriver.beginBlendOut(self, if isMoving then 0.28 else 0.26)
	else
		self.blendOutActive = false
		self.overrideWeight = 0
		self.lowerBodyBlend = 0
		self.lastAttackLowerBlend = 0
		self.character:SetAttribute('WeaponOverrideWeight', 0)
	end
	if self.attackKind == 'combo' and self.attackSpec and self.attackSpec.finisherCooldown and self.attackSpec.finisherCooldown > 0 then
		self.comboCooldownUntil = os.clock() + self.attackSpec.finisherCooldown
	end
	self.attacking = false
	self.bufferedCombo = false
	self.attackKind = nil
	self.attackSpec = nil
	self.animClipName = nil
	self.turnTargetDir = nil
	self.turnBlendActive = false
	self.prevBlade = nil
	self.prevOffBlade = nil
	self.lungeSpeed = 0
	self.hitstopUntil = 0
	if self.lungeLV then self.lungeLV.Enabled = false end
	OffhandManager.setTrails(self, false)
	self.character:SetAttribute('WeaponAttacking', false)
end

function AttackRunner.cancelAttack(self)
	if self.attacking and self.actionRemote and self.weaponId then
		self.actionRemote:FireServer('cancel', self.weaponId, 0)
	end
	AttackRunner.finishAttack(self, false)
end

function AttackRunner.isAirborne(self)
	local st = self.humanoid:GetState()
	return (self.humanoid.FloorMaterial == Enum.Material.Air)
		or (st == Enum.HumanoidStateType.Jumping)
		or (st == Enum.HumanoidStateType.Freefall)
end

function AttackRunner.raycastFloor(self, origin, dist)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excl = { self.character }
	local vfx = workspace:FindFirstChild('WeaponVFX')
	if vfx then table.insert(excl, vfx) end
	local arena = workspace:FindFirstChild('CombatTestArena')
	if arena then table.insert(excl, arena) end
	params.FilterDescendantsInstances = excl
	return workspace:Raycast(origin, Vector3.new(0, -(dist or 14), 0), params)
end

function AttackRunner.fireGroundSlam(self, scale, hitOverride)
	local wCfg = self.weaponCfg
	if not wCfg then return end
	local hit = hitOverride or AttackRunner.raycastFloor(self, self.hrp.Position + self.hrp.CFrame.LookVector * 2.8 + Vector3.new(0, 2, 0), 16)
	local pos, norm, mat, col, inst
	if hit then
		pos = hit.Position
		norm = hit.Normal
		mat = hit.Material
		inst = hit.Instance
		col = if hit.Instance:IsA('BasePart') then hit.Instance.Color else Color3.fromRGB(130, 130, 128)
	else
		pos = self.hrp.Position + self.hrp.CFrame.LookVector * 2.6 - Vector3.new(0, 2.8, 0)
		norm = Vector3.yAxis
		mat = Enum.Material.Concrete
		col = Color3.fromRGB(140, 140, 140)
	end

	VFX.spawnGroundSlam(pos, norm, mat, col, wCfg, scale, inst)
	if self.weaponId == 'Warhammer' then
		VFX.lavaCracks(pos, norm, (wCfg.slamRadius or 19) * scale * 0.8, wCfg)
	end
	VFX.addShake(0.85 * math.clamp(scale, 0.7, 1.8))
	VFX.addKick(Vector3.new(0, -1, 0), 0.8 * math.clamp(scale, 0.7, 1.6))
	VFX.spawnElementBurst(pos + Vector3.new(0, 0.6, 0), wCfg, 1.8 * math.clamp(scale, 0.6, 1.6))
	Audio.playSlam(pos, scale)

	if self.attacking and (self.attackKind == 'dive' or self.attackKind == 'slam') then
		self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 0.9)
	end

	self.character:SetAttribute('WeaponRecoilVy', -math.clamp(28 * scale, 18, 52))
	self.character:SetAttribute('WeaponRecoilTick', (self.character:GetAttribute('WeaponRecoilTick') or 0) + 1)

	if self.slamRemote then
		self.slamRemote:FireServer(self.weaponId, pos, norm, mat.Name, scale)
	end
end

function AttackRunner.getFaceDirection(self)
	local cam = workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else self.hrp.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(self.hrp.CFrame.LookVector.X, 0, self.hrp.CFrame.LookVector.Z)
	end
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

function AttackRunner.alignFacingToDir(self, dir)
	local yaw = math.atan2(-dir.X, -dir.Z)
	self.hrp.CFrame = CFrame.new(self.hrp.Position) * CFrame.Angles(0, yaw, 0)
end

function AttackRunner.startComboStep(self)
	local now = os.clock()
	if now > self.comboResetAt then
		self.comboStep = 0
	end
	self.comboStep = (self.comboStep % #self.weaponCfg.combos) + 1
	local spec = self.weaponCfg.combos[self.comboStep]
	local resolvedKey = AnimData.resolve(self.weaponId, spec.animKey)
	local clip = AnimData.CLIPS[resolvedKey]
	if not clip then return end

	local dir = AttackRunner.getFaceDirection(self)
	local moving = self.humanoid.MoveDirection.Magnitude > 0.15
	-- Smoothly rotate facing during windup instead of snapping HRP yaw in 1 frame.
	self.turnTargetDir = dir
	self.turnBlendActive = true

	local isChained = self.attacking
	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'combo'
	self.attackSpec = spec
	self.animClipName = resolvedKey
	self.animTime = 0
	self.animDur = spec.dur or clip.dur or clip.duration
	self.comboResetAt = now + self.animDur + Config.comboResetSec
	self.attackWindupFired = false
	self.attackSwingSfxFired = false
	self.attackWaveFired = false
	self.attackImpactFired = false
	self.prevBlade = nil
	self.prevOffBlade = nil
	table.clear(self.hitTargets)

	self.lungeDir = dir
	-- Movement is locked during attacks, so apply full per-attack lunge even when WASD is held.
	local lungeMul = 1.0
	-- Damp lunge when an enemy is already pressed right in front so we don't overshoot past them.
	local nearOverlap = OverlapParams.new()
	nearOverlap.FilterType = Enum.RaycastFilterType.Exclude
	nearOverlap.FilterDescendantsInstances = { self.character }
	local closeCheck = workspace:GetPartBoundsInRadius(self.hrp.Position + dir * 1.8, 2.4, nearOverlap)
	for _, p in closeCheck do
		local m = p:FindFirstAncestorOfClass('Model')
		if m and m ~= self.character and m:FindFirstChildOfClass('Humanoid') then
			lungeMul *= 0.22
			break
		end
	end
	self.lungeSpeed = (spec.lungeVel or 16) * lungeMul

	local useFull = true
	local bIn = if isChained then math.min(0.095, self.animDur * 0.16) else math.min(0.11, self.animDur * 0.18)
	PoseDriver.beginBlendIn(self, bIn, useFull)
	SolarSwing.start(self)

	if self.weaponId == 'Warhammer' then -- passive: cannot be knocked over mid-swing
		self.character:SetAttribute('WeaponSlamGraceUntil', now + self.animDur)
	end

	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('WeaponComboStep', self.comboStep)
	self.character:SetAttribute('LastAttackType', spec.name)
	self.character:SetAttribute('LastSwingSfxP', -1)
	self.character:SetAttribute('LastSwingSfxT', -1)
	if self.actionRemote then
		self.actionRemote:FireServer('combo', self.weaponId, self.comboStep)
	end
end

local function isRagdollBlocked(character)
	local activeMode = character:GetAttribute('ActiveRagdollMode')
	if activeMode ~= nil and activeMode ~= 'ActiveWalk' then
		return true
	end
	local ragState = character:GetAttribute('RagdollState')
	if ragState ~= nil and ragState ~= 'ActiveWalk' then
		return true
	end
	if character:GetAttribute('RagdollStaggering') == true then
		return true
	end
	local downed = character:GetAttribute('SurvivalDownedState')
	if type(downed) == 'string' and downed ~= '' and downed ~= 'None' then
		return true
	end
	return false
end

function AttackRunner.tryPrimaryAttack(self)
	if not self.weaponCfg or self.destroyed then return end
	if self.character:GetAttribute('DuelLockedOn') == true or self.character:GetAttribute('SurvivalDuelLockedOn') == true then return end
	if self.character:GetAttribute('SurvivalProneToggled') == true then return end
	if os.clock() < self.equipGraceUntil then return end
	if self.comboCooldownUntil and os.clock() < self.comboCooldownUntil then return end
	if not self.equippedTool or self.equippedTool.Parent ~= self.character then return end
	if isRagdollBlocked(self.character) then return end

	if self.attacking then
		if self.attackKind == 'combo' then
			local p = self.animTime / math.max(0.05, self.animDur)
			local cancelAt = (self.attackSpec and self.attackSpec.comboCancelAt) or Config.comboCancelAt or 0.68
			if self.attackSpec and self.attackSpec.finisherCooldown and self.attackSpec.finisherCooldown > 0 then
				-- Do not allow cancelling out of a finisher into a fresh combo loop
				return
			end
			if p >= cancelAt then
				AttackRunner.startComboStep(self)
			elseif p >= 0.45 then
				self.bufferedCombo = true
			end
		end
		return
	end

	if PoseDriver.isAirborne(self.humanoid) then
		AttackRunner.startAirDive(self)
		return
	end
	AttackRunner.startComboStep(self)
end

function AttackRunner.tryGroundSlam(self)
	if not self.weaponCfg or self.destroyed then return end
	if self.character:GetAttribute('DuelLockedOn') == true or self.character:GetAttribute('SurvivalDuelLockedOn') == true then return end
	if self.character:GetAttribute('SurvivalProneToggled') == true then return end
	if isRagdollBlocked(self.character) then return end
	if self.attacking then return end

	if PoseDriver.isAirborne(self.humanoid) then
		AttackRunner.startAirDive(self)
		return
	end

	local now = os.clock()
	self.skillReady = self.skillReady or {}
	if now < (self.skillReady[self.weaponId] or 0) then return end
	self.slamCooldownEnd = now + self.weaponCfg.slamCooldown
	self.skillReady[self.weaponId] = self.slamCooldownEnd
	self.character:SetAttribute('WeaponSlamReadyAt', self.slamCooldownEnd)

	if self.weaponCfg.skill and self.weaponCfg.skill.kind ~= 'groundSlam' then
		if not self.equippedTool or self.equippedTool.Parent ~= self.character then return end
		local aim = AttackRunner.getFaceDirection(self)
		AttackRunner.alignFacingToDir(self, aim)
		WeaponSkills.start(self, aim)
		return
	end

	local sa = Config.sharedAnims.GroundSlam
	local dir = AttackRunner.getFaceDirection(self)
	AttackRunner.alignFacingToDir(self, dir)

	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'slam'
	self.attackSpec = sa
	self.animClipName = AnimData.resolve(self.weaponId, sa.animKey)
	local slamClip = self.animClipName and AnimData.CLIPS[self.animClipName]
	self.animTime = 0
	self.animDur = (slamClip and slamClip.dur) or sa.dur
	self.attackWindupFired = false
	self.attackSwingSfxFired = false
	self.attackJumpFired = false
	self.attackImpactFired = false
	self.prevBlade = nil
	table.clear(self.hitTargets)
	self.character:SetAttribute('WeaponSlamGraceUntil', now + 1.4)

	self.lungeDir = dir
	self.lungeSpeed = 14.0
	PoseDriver.beginBlendIn(self, 0.11, true)

	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('LastAttackType', 'GroundSlam')
	Audio.playWindup(self.hrp.Position, self.weaponCfg.mass)
	if self.actionRemote then
		self.actionRemote:FireServer('slamStart', self.weaponId, 0)
	end
end

function AttackRunner.startAirDive(self)
	if not self.weaponCfg or self.attacking then return end
	local now = os.clock()
	local da = Config.sharedAnims.AirDive
	local dir = AttackRunner.getFaceDirection(self)
	AttackRunner.alignFacingToDir(self, dir)

	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'dive'
	self.attackSpec = da
	self.animClipName = AnimData.resolve(self.weaponId, da.animKey)
	local diveClip = self.animClipName and AnimData.CLIPS[self.animClipName]
	self.animTime = 0
	self.animDur = (diveClip and diveClip.dur) or da.dur
	self.diveLanded = false
	self.attackImpactFired = false
	self.diveStartY = self.hrp.Position.Y
	self.divePeakY = self.diveStartY
	self.character:SetAttribute('WeaponSlamGraceUntil', now + 2.8)
	self.lungeDir = dir
	self.lungeSpeed = 12.0
	PoseDriver.beginBlendIn(self, 0.10, true)
	OffhandManager.setTrails(self, true)

	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('LastAttackType', 'AirDiveSlam')
	Audio.playSwing(self.hrp.Position, 'energy', self.weaponCfg.mass)
	if self.actionRemote then
		self.actionRemote:FireServer('diveStart', self.weaponId, 0)
	end
end

function AttackRunner.step(self, stepDt)
	local inHitstop = (self.hitstopUntil > 0 and os.clock() < self.hitstopUntil)
	if self.hitstopUntil > 0 and not inHitstop then
		self.hitstopUntil = 0
	end

	-- Decay damped lunge velocity smoothly.
	if self.lungeSpeed > 0.5 and self.attacking then
		if not inHitstop then
			self.lungeSpeed *= math.exp(-7.5 * stepDt)
		end
		if self.lungeLV then
			-- The body stops with the blade during hitstop.
			local v = if inHitstop then 0 else self.lungeSpeed
			self.lungeLV.PlaneVelocity = Vector2.new(self.lungeDir.X * v, self.lungeDir.Z * v)
			self.lungeLV.Enabled = true
		end
	elseif self.lungeLV and self.lungeLV.Enabled then
		self.lungeSpeed = 0
		self.lungeLV.Enabled = false
	end

	if self.attacking and self.attackSpec then
		local advDt = if inHitstop then stepDt * Feel.hitstopAnimRate else stepDt

		if self.attackKind == 'combo' then
			local now_p = self.animTime / math.max(0.05, self.animDur)
			self.animTime += advDt * Feel.swingSpeed(self.attackSpec, now_p, self.weaponCfg.mass)
			local p = math.clamp(self.animTime / math.max(0.05, self.animDur), 0, 1)
			local spec = self.attackSpec

			-- Smoothly turn HRP toward attack direction during windup instead of 1-frame snap.
			if self.turnBlendActive and self.turnTargetDir and p < 0.55 then
				local targetYaw = math.atan2(-self.turnTargetDir.X, -self.turnTargetDir.Z)
				local targetCF = CFrame.new(self.hrp.Position) * CFrame.Angles(0, targetYaw, 0)
				local turnRate = if self.humanoid.MoveDirection.Magnitude > 0.12 then 14.0 else 20.0
				local alpha = 1 - math.exp(-turnRate * advDt)
				self.hrp.CFrame = self.hrp.CFrame:Lerp(targetCF, alpha)
				local dot = self.hrp.CFrame.LookVector:Dot(self.turnTargetDir)
				if dot > 0.996 then
					self.turnBlendActive = false
				end
			end

			if spec.windupAt and not self.attackWindupFired and p >= spec.windupAt then
				self.attackWindupFired = true
				Audio.playWindup(self.hrp.Position, self.weaponCfg.mass)
			end
			local swingAt = spec.swingAt or math.max(0.02, (spec.activeStart or 0.25) - 0.04)
			if not self.attackSwingSfxFired and p >= swingAt then
				self.attackSwingSfxFired = true
				Audio.playSwing(self.hrp.Position, spec.swingBank, self.weaponCfg.mass)
				self.character:SetAttribute('LastSwingSfxP', math.floor(p * 1000 + 0.5) / 1000)
				self.character:SetAttribute('LastSwingSfxT', math.floor(self.animTime * 1000 + 0.5) / 1000)
			end

			local inActive = p >= spec.activeStart and p <= spec.activeEnd
			OffhandManager.setTrails(self, inActive and not self.solarActive)
			if not self.attackWaveFired and p >= (spec.waveAt or spec.activeStart) then
				self.attackWaveFired = true
				if not self.solarActive then
					VFX.spawnSlashWave(self.hrp.CFrame, self.weaponCfg, spec, 1.0)
				end
				if spec.groundSlamScale then
					AttackRunner.fireGroundSlam(self, spec.groundSlamScale)
				end
			end
			if inActive and not inHitstop then
				self.prevBlade = HitDetector.sweepBlade(self, self.equippedTool, 'Handle', self.prevBlade)
				if self.offhandModel then
					self.prevOffBlade = HitDetector.sweepBlade(self, self.offhandModel, 'OffhandHandle', self.prevOffBlade)
				end
			else
				self.prevBlade = nil
				self.prevOffBlade = nil
			end

			local cancelAt = spec.comboCancelAt or Config.comboCancelAt or 0.68
			local walkExitAt = spec.walkExitAt or math.max((spec.activeEnd or 0.6) + 0.06, 0.82)
			local holdingMove = self.humanoid.MoveDirection.Magnitude > 0.15
			if self.bufferedCombo and p >= cancelAt then
				AttackRunner.startComboStep(self)
			elseif not self.bufferedCombo and holdingMove and p >= walkExitAt then
				AttackRunner.finishAttack(self, true)
			elseif self.animTime >= self.animDur then
				AttackRunner.finishAttack(self, true)
			end

		elseif self.attackKind == 'slam' then
			self.animTime += advDt
			local p = math.clamp(self.animTime / math.max(0.05, self.animDur), 0, 1)
			local sa = self.attackSpec
			local slamClip = self.animClipName and AnimData.CLIPS[self.animClipName]
			local activeStart = (slamClip and slamClip.activeStart) or sa.activeStart
			local swingAt = math.max(0.02, activeStart - 0.04)
			local impactAt = math.max(sa.impactAt, activeStart + 0.10)
			if not self.attackSwingSfxFired and p >= swingAt then
				self.attackSwingSfxFired = true
				Audio.playSwing(self.hrp.Position, 'energy', self.weaponCfg.mass)
			end
			OffhandManager.setTrails(self, p >= 0.18 and p <= sa.activeEnd + 0.08)
			if not self.attackJumpFired and p >= sa.jumpAt then
				self.attackJumpFired = true
				local v = self.hrp.AssemblyLinearVelocity
				self.hrp.AssemblyLinearVelocity = Vector3.new(v.X, self.weaponCfg.slamLiftVel or 24, v.Z)
			end
			if p >= activeStart and not self.attackImpactFired then
				local v = self.hrp.AssemblyLinearVelocity
				if v.Y > -42 then
					self.hrp.AssemblyLinearVelocity = Vector3.new(v.X, -48, v.Z)
				end
			end
			if not self.attackImpactFired and p >= impactAt then
				self.attackImpactFired = true
				AttackRunner.fireGroundSlam(self, 1.0)
			end
			if self.animTime >= self.animDur then
				AttackRunner.finishAttack(self, true)
			end

		elseif self.attackKind == 'dive' then
			local da = self.attackSpec
			if not self.diveLanded then
				-- Hold mid-air plunge pose cleanly while rocketing downward!
				self.animTime = math.min(da.holdAt or 0.24, self.animTime + advDt)
				self.divePeakY = math.max(self.divePeakY, self.hrp.Position.Y)
				local v = self.hrp.AssemblyLinearVelocity
				self.hrp.AssemblyLinearVelocity = Vector3.new(v.X * 0.9, -Config.airDiveSpeed, v.Z * 0.9)
				local hit = AttackRunner.raycastFloor(self, self.hrp.Position, 4.2)
				if (hit or not PoseDriver.isAirborne(self.humanoid)) and self.animTime >= 0.10 then
					self.diveLanded = true
					self.animTime = da.landStart or 0.29
					local dropH = math.max(0, self.divePeakY - self.hrp.Position.Y)
					local diveScale = math.clamp(0.95 + dropH / 20.0, 0.95, 2.15)
					if self.weaponId ~= 'Warhammer' then diveScale *= 0.6 end -- big craters are the hammer's identity
					self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 0.9)
					self.attackImpactFired = true
					AttackRunner.fireGroundSlam(self, diveScale, hit)
					OffhandManager.setTrails(self, false)
					if self.actionRemote then
						self.actionRemote:FireServer('diveLand', self.weaponId, 0)
					end
				end
			else
				self.animTime += advDt
				if self.animTime >= self.animDur then
					AttackRunner.finishAttack(self, true)
				end
			end

		elseif self.attackKind == 'wskill' then
			if WeaponSkills.step(self, if inHitstop then stepDt * Feel.hitstopAnimRate else stepDt) then
				AttackRunner.finishAttack(self, true)
			end

		end
	end
end

return AttackRunner

