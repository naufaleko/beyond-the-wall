--!strict
-- Client side of the E skills for Greatsword, Halberd and Twin Katanas.
-- The Warhammer keeps the Ground Slam in AttackRunner. Damage for these three is decided by the server.
local WeaponsFolder = script.Parent
local AnimData = require(WeaponsFolder:WaitForChild('AnimData'))
local VFX = require(WeaponsFolder:WaitForChild('Vfx'))
local Audio = require(WeaponsFolder:WaitForChild('Audio'))
local Feel = require(WeaponsFolder:WaitForChild('Feel'))
local SkillMath = require(WeaponsFolder:WaitForChild('SkillMath'))

local OffhandManager = require(script.Parent:WaitForChild('OffhandManager'))
local PoseDriver = require(script.Parent:WaitForChild('PoseDriver'))

local WeaponSkills = {}

local CLIP = { solarWave = 'GS_3', stormCharge = 'HB_1', phaseStep = 'TK_2' }

local function approach(value, target, rate, dt)
	return value + (target - value) * (1 - math.exp(-rate * dt))
end

local function send(self, action, origin, dir, amount)
	if self.skillRemote then
		self.skillRemote:FireServer(action, self.weaponId, origin, dir, amount)
	end
end

local function sk_cooldown(self)
	return self.weaponCfg.slamCooldown
end

local function enter(self, state, phase)
	state.phase = phase
	state.t = 0
end

function WeaponSkills.start(self, dir)
	local sk = self.weaponCfg.skill
	local name = AnimData.resolve(self.weaponId, CLIP[sk.kind])
	local clip = AnimData.CLIPS[name]
	if not clip then return false end

	self.attacking = true
	self.bufferedCombo = false
	self.attackKind = 'wskill'
	self.attackSpec = sk
	self.animClipName = name
	self.animTime = 0
	self.animDur = clip.dur
	self.lungeSpeed = 0
	self.wskill = { sk = sk, clip = clip, phase = 'windup', t = 0, dir = dir }
	PoseDriver.beginBlendIn(self, 0.12, true)
	OffhandManager.setTrails(self, true)
	self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 3.5)
	self.character:SetAttribute('WeaponAttacking', true)
	self.character:SetAttribute('LastAttackType', sk.name)
	Audio.playWindup(self.hrp.Position, self.weaponCfg.mass)
	if self.actionRemote then
		self.actionRemote:FireServer('skillStart', self.weaponId, 0)
	end

	if sk.kind == 'solarWave' then
		self.wskill.phase = 'charge'
		self.wskill.setAura, self.wskill.stopAura = VFX.chargeAura(self.hrp, self.weaponCfg)
		self.wskill.setHum, self.wskill.stopHum = Audio.chargeLoop(self.hrp)
		send(self, 'begin', self.hrp.Position, dir, 0)
	end
	return true
end

-- Only the charged skill cares about the key being let go.
function WeaponSkills.release(self)
	if self.attackKind == 'wskill' and self.wskill and self.wskill.phase == 'charge' then
		self.wskill.released = true
	end
end

function WeaponSkills.cleanup(self)
	local s = self.wskill
	if not s then return end
	if s.stopAura then s.stopAura() end
	if s.stopHum then s.stopHum() end
	if s.phase == 'dash' then
		self.hrp.AssemblyLinearVelocity = Vector3.zero
	end
	self.wskill = nil
	self.character:SetAttribute('WeaponSlamGraceUntil', os.clock() + 0.5)
end

local function stepSolar(self, s, dt)
	local sk, clip = s.sk, s.clip
	local coil = math.max(0, clip.activeStart - 0.05) * clip.dur
	if s.phase == 'charge' then
		self.animTime = approach(self.animTime, coil, 7, dt)
		local charge = math.clamp(s.t / sk.chargeTime, 0, 1)
		s.setAura(charge)
		s.setHum(charge)
		s.dir = self:faceCamera()
		if (s.released and s.t >= sk.minCharge) or s.t >= sk.chargeTime + 0.8 then
			s.charge = charge
			s.stopAura()
			s.stopAura = nil
			s.stopHum()
			s.stopHum = nil
			send(self, 'cast', self.hrp.Position, s.dir, charge)
			if self.actionRemote then
				self.actionRemote:FireServer('skillCast', self.weaponId, 0)
			end
			-- Cooldown counts from the release, matching the server.
			self.slamCooldownEnd = os.clock() + sk_cooldown(self)
			self.skillReady[self.weaponId] = self.slamCooldownEnd
			self.character:SetAttribute('WeaponSlamReadyAt', self.slamCooldownEnd)
			Audio.playSwing(self.hrp.Position, 'energy', self.weaponCfg.mass)
			enter(self, s, 'release')
		end
	else
		self.animTime += dt * 1.25
		if not s.fired and self.animTime >= clip.waveAt * clip.dur then
			s.fired = true
			local w = SkillMath.solarWave(sk, s.charge)
			local origin = self.hrp.Position
			local range = SkillMath.clearRange(origin, s.dir, w.range)
			VFX.solarWave(origin, s.dir, range, w.width, range / sk.speed, self.weaponCfg, s.charge)
			Feel.impact(s.dir, 0.5 + 0.6 * s.charge)
			Audio.playSlam(origin, 0.6 + 0.6 * s.charge)
		end
		if self.animTime >= clip.dur then return true end
	end
	return false
end

local function stepStorm(self, s, dt)
	local sk, clip = s.sk, s.clip
	if s.phase == 'windup' then
		self.animTime = approach(self.animTime, clip.activeStart * clip.dur, 14, dt)
		if s.t >= sk.windup then
			s.origin = self.hrp.Position
			s.distance = SkillMath.clearRange(s.origin, s.dir, sk.range)
			send(self, 'cast', s.origin, s.dir, s.distance)
			VFX.stormCharge(s.origin, s.origin + s.dir * s.distance, sk.dashTime, self.weaponCfg)
			Audio.playSwing(s.origin, 'energy', self.weaponCfg.mass)
			Feel.impact(s.dir, 0.6)
			enter(self, s, 'dash')
		end
	elseif s.phase == 'dash' then
		self.animTime = approach(self.animTime, clip.waveAt * clip.dur, 25, dt)
		local speed = s.distance / sk.dashTime
		if self.lungeLV then
			self.lungeLV.PlaneVelocity = Vector2.new(s.dir.X * speed, s.dir.Z * speed)
			self.lungeLV.Enabled = true
		end
		if s.t >= sk.dashTime then
			if self.lungeLV then self.lungeLV.Enabled = false end
			self.hrp.AssemblyLinearVelocity = Vector3.new(0, self.hrp.AssemblyLinearVelocity.Y, 0)
			enter(self, s, 'recover')
		end
	else
		self.animTime += dt * 0.85
		if s.t >= sk.recover then return true end
	end
	return false
end

local function stepPhase(self, s, dt)
	local sk, clip = s.sk, s.clip
	if s.phase == 'windup' then
		self.animTime = approach(self.animTime, clip.activeStart * clip.dur, 22, dt)
		if s.t >= sk.windup then
			s.origin = self.hrp.Position
			s.rotation = self.hrp.CFrame.Rotation
			s.distance = SkillMath.clearRange(s.origin, s.dir, sk.range)
			send(self, 'cast', s.origin, s.dir, s.distance)
			VFX.phaseStep(self.character, s.origin, s.origin + s.dir * s.distance, sk.dashTime, sk.detonate, self.weaponCfg)
			Audio.playSwing(s.origin, 'light', self.weaponCfg.mass)
			Feel.impact(s.dir, 0.3)
			task.delay(sk.dashTime + sk.detonate, function()
				if not self.destroyed then
					Audio.playSlam(s.origin + s.dir * s.distance * 0.5, 0.6)
					VFX.addShake(0.8)
				end
			end)
			enter(self, s, 'dash')
		end
	elseif s.phase == 'dash' then
		self.animTime = approach(self.animTime, clip.activeEnd * clip.dur, 25, dt)
		local u = math.clamp(s.t / sk.dashTime, 0, 1)
		-- Moved by CFrame so the step passes through enemies; walls were already ruled out by clearRange.
		self.hrp.CFrame = CFrame.new(s.origin + s.dir * s.distance * u) * s.rotation
		self.hrp.AssemblyLinearVelocity = Vector3.zero
		if u >= 1 then enter(self, s, 'recover') end
	else
		self.animTime += dt
		if s.t >= sk.recover then return true end
	end
	return false
end

local STEPS = { solarWave = stepSolar, stormCharge = stepStorm, phaseStep = stepPhase }

-- Returns true when the skill is over.
function WeaponSkills.step(self, dt)
	local s = self.wskill
	if not s then return true end
	s.t += dt
	local done = STEPS[s.sk.kind](self, s, dt)
	self.animTime = math.min(self.animTime, self.animDur)
	return done
end

return WeaponSkills
