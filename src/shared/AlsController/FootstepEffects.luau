--!strict
-- Material-aware custom footstep SFX + pooled dust/fleck particle bursts.
-- Driven by actual FK foot touchdowns in ProceduralGait (plus landing & pivot scuffs).

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local TweenService = game:GetService('TweenService')

local Shared = ReplicatedStorage:WaitForChild('Shared')
local SoundAssets = require(Shared:WaitForChild('SoundAssets'))
local SoundVariants = require(Shared:WaitForChild('SoundVariants'))

local STEP_FADE_DELAY = 0.32
local STEP_FADE_DURATION = 0.06
local SILENCED_DEFAULT_SOUNDS = {
	Running = true,
	Jumping = true,
	Landing = true,
	GettingUp = true,
}

local MATERIAL_PROFILES = {
	Concrete = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepConcrete) or {},
		vol = 0.44, pitchMin = 0.92, pitchMax = 1.08,
		dustColor = Color3.fromRGB(190, 188, 182), dustSize = 0.65, dustCount = 4, dustTrans = 0.58,
		fleckColor = Color3.fromRGB(130, 128, 122), fleckCount = 2, fleckSpeed = 5.5,
	},
	Rock = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepGravel) or {},
		vol = 0.50, pitchMin = 0.88, pitchMax = 1.08,
		dustColor = Color3.fromRGB(165, 160, 152), dustSize = 0.80, dustCount = 5, dustTrans = 0.52,
		fleckColor = Color3.fromRGB(108, 102, 95), fleckCount = 4, fleckSpeed = 7.5,
	},
	Grass = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepFoliage) or {},
		vol = 0.42, pitchMin = 0.90, pitchMax = 1.12,
		dustColor = Color3.fromRGB(115, 128, 86), dustSize = 0.72, dustCount = 4, dustTrans = 0.55,
		fleckColor = Color3.fromRGB(92, 138, 62), fleckCount = 3, fleckSpeed = 5.0,
	},
	Ground = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepGravel) or {},
		vol = 0.46, pitchMin = 0.88, pitchMax = 1.08,
		dustColor = Color3.fromRGB(138, 108, 78), dustSize = 0.85, dustCount = 6, dustTrans = 0.48,
		fleckColor = Color3.fromRGB(92, 70, 50), fleckCount = 4, fleckSpeed = 6.5,
	},
	Sand = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepSand) or {},
		vol = 0.46, pitchMin = 0.90, pitchMax = 1.10,
		dustColor = Color3.fromRGB(224, 205, 165), dustSize = 0.95, dustCount = 7, dustTrans = 0.46,
		fleckColor = Color3.fromRGB(210, 190, 145), fleckCount = 3, fleckSpeed = 4.5,
	},
	Snow = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepSand) or {},
		vol = 0.40, pitchMin = 1.06, pitchMax = 1.24,
		dustColor = Color3.fromRGB(240, 246, 255), dustSize = 0.95, dustCount = 6, dustTrans = 0.42,
		fleckColor = Color3.fromRGB(255, 255, 255), fleckCount = 3, fleckSpeed = 4.5,
	},
	Wood = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepWood) or {},
		vol = 0.46, pitchMin = 0.92, pitchMax = 1.10,
		dustColor = Color3.fromRGB(178, 142, 102), dustSize = 0.55, dustCount = 3, dustTrans = 0.65,
		fleckColor = Color3.fromRGB(145, 108, 70), fleckCount = 1, fleckSpeed = 3.5,
	},
	Metal = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepMetal) or {},
		vol = 0.44, pitchMin = 0.94, pitchMax = 1.12,
		dustColor = Color3.fromRGB(185, 190, 198), dustSize = 0.45, dustCount = 2, dustTrans = 0.72,
		fleckColor = Color3.fromRGB(255, 210, 125), fleckCount = 2, fleckSpeed = 9.0, fleckGlow = true,
	},
	Water = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepWater) or {},
		vol = 0.48, pitchMin = 0.85, pitchMax = 1.05,
		dustColor = Color3.fromRGB(210, 232, 248), dustSize = 0.80, dustCount = 6, dustTrans = 0.40,
		fleckColor = Color3.fromRGB(225, 244, 255), fleckCount = 6, fleckSpeed = 8.5,
	},
	Plastic = {
		variants = SoundVariants.ForPrimary(SoundAssets.Ids.StepConcrete) or {},
		vol = 0.28, pitchMin = 1.0, pitchMax = 1.18,
		dustColor = Color3.fromRGB(205, 208, 214), dustSize = 0.48, dustCount = 3, dustTrans = 0.70,
		fleckColor = Color3.fromRGB(180, 185, 195), fleckCount = 1, fleckSpeed = 3.8,
	},
}

local MATERIAL_MAP = {
	[Enum.Material.Concrete] = 'Concrete',
	[Enum.Material.Pavement] = 'Concrete',
	[Enum.Material.Brick] = 'Concrete',
	[Enum.Material.Cobblestone] = 'Concrete',
	[Enum.Material.Granite] = 'Concrete',
	[Enum.Material.Marble] = 'Concrete',
	[Enum.Material.Asphalt] = 'Concrete',
	[Enum.Material.Slate] = 'Rock',
	[Enum.Material.Basalt] = 'Rock',
	[Enum.Material.Rock] = 'Rock',
	[Enum.Material.Limestone] = 'Rock',
	[Enum.Material.Sandstone] = 'Rock',
	[Enum.Material.CrackedLava] = 'Rock',
	[Enum.Material.Grass] = 'Grass',
	[Enum.Material.LeafyGrass] = 'Grass',
	[Enum.Material.Ground] = 'Ground',
	[Enum.Material.Mud] = 'Ground',
	[Enum.Material.Sand] = 'Sand',
	[Enum.Material.Salt] = 'Sand',
	[Enum.Material.Snow] = 'Snow',
	[Enum.Material.Glacier] = 'Snow',
	[Enum.Material.Ice] = 'Snow',
	[Enum.Material.Wood] = 'Wood',
	[Enum.Material.WoodPlanks] = 'Wood',
	[Enum.Material.Metal] = 'Metal',
	[Enum.Material.DiamondPlate] = 'Metal',
	[Enum.Material.CorrodedMetal] = 'Metal',
	[Enum.Material.Foil] = 'Metal',
	[Enum.Material.Water] = 'Water',
	[Enum.Material.Plastic] = 'Plastic',
	[Enum.Material.SmoothPlastic] = 'Plastic',
}

local function makeDustEmitter(parent)
	local pe = Instance.new('ParticleEmitter')
	pe.Name = 'StepDust'
	pe.Enabled = false
	pe.Rate = 0
	pe.Texture = 'rbxasset://textures/particles/smoke_main.dds'
	pe.Lifetime = NumberRange.new(0.26, 0.48)
	pe.Speed = NumberRange.new(1.2, 3.2)
	pe.SpreadAngle = Vector2.new(65, 65)
	pe.Drag = 4.5
	pe.Acceleration = Vector3.new(0, 1.4, 0)
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-60, 60)
	pe.Parent = parent
	return pe
end

local function makeFleckEmitter(parent)
	local pe = Instance.new('ParticleEmitter')
	pe.Name = 'StepFleck'
	pe.Enabled = false
	pe.Rate = 0
	pe.Lifetime = NumberRange.new(0.18, 0.38)
	pe.Speed = NumberRange.new(3.5, 6.5)
	pe.SpreadAngle = Vector2.new(55, 55)
	pe.Acceleration = Vector3.new(0, -24, 0)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(1, 0.02),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	pe.Parent = parent
	return pe
end

local FootstepEffects = {}
FootstepEffects.__index = FootstepEffects

function FootstepEffects.getProfileKey(material)
	return MATERIAL_MAP[material] or 'Plastic'
end

function FootstepEffects.new(character, config)
	local self = setmetatable({}, FootstepEffects)
	self.character = character
	self.cfg = config or {}
	self.hrp = character:WaitForChild('HumanoidRootPart')
	self.stepCount = 0
	self.lastKey = 'none'
	self.lastTime = 0
	self.sounds = {}
	self.lastVariantIdx = {}
	self.rng = Random.new()

	-- Pool a single Attachment + 2 ParticleEmitters on Terrain to avoid per-step Instance churn.
	local att = Instance.new('Attachment')
	att.Name = character.Name .. '_FootstepFX'
	att.Parent = workspace.Terrain
	self.fxAtt = att
	self.dust = makeDustEmitter(att)
	self.flecks = makeFleckEmitter(att)

	-- Silence Roblox's built-in locomotion sounds even if RbxCharacterSounds spawns or updates them later.
	self.destroyed = false
	self.silencedConns = {}
	self.silencedSounds = {}
	local function silenceDefaultSound(snd)
		if self.destroyed or not snd or not snd:IsA('Sound') or not SILENCED_DEFAULT_SOUNDS[snd.Name] then
			return
		end
		local name = snd.Name
		local existing = self.silencedSounds[name]
		if existing and existing.sound == snd then return end
		if existing and existing.volConn then
			existing.volConn:Disconnect()
		end
		local origVol = if snd.Volume > 0
			then snd.Volume
			elseif existing and existing.origVol ~= nil then existing.origVol
			else 0.65
		snd.Volume = 0
		if snd.IsPlaying then snd:Stop() end
		local entry: { sound: Sound, origVol: number, volConn: RBXScriptConnection? } = {
			sound = snd,
			origVol = origVol,
			volConn = nil,
		}
		entry.volConn = snd:GetPropertyChangedSignal('Volume'):Connect(function()
			if not self.destroyed and snd.Volume ~= 0 then
				entry.origVol = snd.Volume
				snd.Volume = 0
			end
		end)
		self.silencedSounds[name] = entry
	end
	for name in SILENCED_DEFAULT_SOUNDS do
		silenceDefaultSound(self.hrp:FindFirstChild(name))
	end
	table.insert(self.silencedConns, self.hrp.ChildAdded:Connect(silenceDefaultSound))

	-- Pre-create reusable Sound pools per material variation (eliminates robotic single-sample repetition).
	for key, prof in MATERIAL_PROFILES do
		local pool = {}
		for i, variant in prof.variants do
			local s = Instance.new('Sound')
			s.Name = 'Step_' .. key .. '_' .. i
			s.SoundId = variant.Id
			s.Volume = prof.vol * variant.Gain
			s.RollOffMaxDistance = 65
			s.RollOffMinDistance = 6
			s.Parent = att
			local slot: { sound: Sound, variant: SoundVariants.SoundVariant, token: number, fadeTween: Tween? } = {
				sound = s,
				variant = variant,
				token = 0,
				fadeTween = nil,
			}
			table.insert(pool, slot)
		end
		self.sounds[key] = pool
		self.lastVariantIdx[key] = 0
	end

	return self
end

function FootstepEffects:emit(pos, normal, material, intensity, isScuff, side)
	if self.cfg.enabled == false then return end
	local now = os.clock()
	if not isScuff and now - self.lastTime < 0.14 then
		return
	end
	self.lastTime = now

	local key = FootstepEffects.getProfileKey(material)
	local prof = MATERIAL_PROFILES[key] or MATERIAL_PROFILES.Plastic
	local power = math.clamp(intensity or 0.85, 0.30, 1.8)
	local fxPos = pos + (normal or Vector3.yAxis) * 0.06
	self.fxAtt.WorldPosition = fxPos
	self.fxAtt.WorldAxis = normal or Vector3.yAxis

	-- Emit dust burst.
	local dSize = prof.dustSize * math.clamp(power, 0.45, 1.6)
	self.dust.Color = ColorSequence.new(prof.dustColor)
	self.dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, dSize * 0.45),
		NumberSequenceKeypoint.new(1, dSize * 1.45),
	})
	self.dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, math.clamp(prof.dustTrans / math.max(0.7, power), 0.25, 0.90)),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	local dCount = math.max(1, math.floor(prof.dustCount * power * (if isScuff then 1.6 else 1.0)))
	self.dust:Emit(dCount)

	-- Emit surface flecks; guard min <= max so low crouch intensity never triggers NumberRange invalid range.
	if prof.fleckCount and prof.fleckCount > 0 then
		self.flecks.Color = ColorSequence.new(prof.fleckColor)
		local sMin = math.max(0.2, prof.fleckSpeed * 0.45 * power)
		local sMax = math.max(sMin + 0.2, prof.fleckSpeed * 1.05 * power)
		self.flecks.Speed = NumberRange.new(sMin, sMax)
		self.flecks.LightEmission = if prof.fleckGlow then 0.9 else 0
		local fCount = math.max(0, math.floor(prof.fleckCount * power * (if isScuff then 1.5 else 1.0)))
		if fCount > 0 then
			self.flecks:Emit(fCount)
		end
	end

	-- Pick a non-repeating sound variation with subtle L/R warmth difference.
	local pool = self.sounds[key]
	if pool and #pool > 0 then
		local idx = 1
		if #pool > 1 then
			local prev = self.lastVariantIdx[key] or 0
			idx = self.rng:NextInteger(1, #pool - 1)
			if idx >= prev then idx += 1 end
		end
		self.lastVariantIdx[key] = idx
		local slot = pool[idx]
		local snd = slot.sound
		local variant = slot.variant
		slot.token += 1
		local myToken = slot.token
		if slot.fadeTween then
			slot.fadeTween:Cancel()
			slot.fadeTween = nil
		end
		if snd.IsPlaying then
			snd:Stop()
		end
		local baseVol = math.clamp(prof.vol * power * (self.cfg.volumeScale or 1.0), 0.08, 1.0)
		snd.Volume = baseVol * variant.Gain
		local pitch = self.rng:NextNumber(prof.pitchMin, prof.pitchMax)
		if side == 'Left' then
			pitch *= 0.97
		elseif side == 'Right' then
			pitch *= 1.03
		end
		if isScuff then pitch *= 0.88 end
		snd.PlaybackSpeed = math.clamp(pitch, SoundVariants.PITCH_MIN, SoundVariants.PITCH_MAX)
		local seekSec = variant.Seek or 0
		if seekSec > 0 and not snd.IsLoaded then
			snd.TimePosition = 0
			snd.Loaded:Once(function()
				if slot.token == myToken and snd.Parent then
					snd.TimePosition = seekSec
				end
			end)
		else
			snd.TimePosition = seekSec
		end
		snd:Play()
		-- Clips can hold a second step; fade out after one stride beat.
		task.delay(STEP_FADE_DELAY, function()
			if slot.token ~= myToken or not snd.Parent or not snd.IsPlaying then
				return
			end
			local tw = TweenService:Create(
				snd,
				TweenInfo.new(STEP_FADE_DURATION, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
				{ Volume = 0 }
			)
			slot.fadeTween = tw
			tw.Completed:Connect(function(state)
				if slot.fadeTween == tw then
					slot.fadeTween = nil
				end
				if state == Enum.PlaybackState.Completed and slot.token == myToken and snd.Parent and snd.IsPlaying then
					snd:Stop()
				end
			end)
			tw:Play()
		end)
	end

	self.stepCount += 1
	self.lastKey = key
	self.character:SetAttribute('ALSStepMat', key)
	self.character:SetAttribute('ALSStepCount', self.stepCount)
end

function FootstepEffects:playStep(pos, normal, material, intensity, side)
	self:emit(pos, normal, material, intensity, false, side)
end

function FootstepEffects:playScuff(pos, normal, material, intensity)
	self:emit(pos, normal, material, math.max(0.95, intensity or 1.0), true, nil)
end

function FootstepEffects:playLand(pos, normal, material, fallSpeed)
	local power = math.clamp(math.abs(fallSpeed or 15) / 28, 0.75, 1.75)
	self:emit(pos, normal, material, power, true, nil)
end

function FootstepEffects:destroy()
	self.destroyed = true
	if self.silencedConns then
		for _, c in self.silencedConns do
			c:Disconnect()
		end
		table.clear(self.silencedConns)
	end
	if self.silencedSounds then
		for name, entry in self.silencedSounds do
			if entry.volConn then
				entry.volConn:Disconnect()
				entry.volConn = nil
			end
			local snd = entry.sound or (self.hrp and self.hrp.Parent and self.hrp:FindFirstChild(name))
			if snd and snd.Parent and snd:IsA('Sound') and entry.origVol ~= nil then
				snd.Volume = entry.origVol
			end
		end
		table.clear(self.silencedSounds)
	end
	if self.sounds then
		for _, pool in self.sounds do
			for _, slot in pool do
				slot.token += 1
				if slot.fadeTween then
					slot.fadeTween:Cancel()
					slot.fadeTween = nil
				end
			end
		end
	end
	if self.fxAtt then
		self.fxAtt:Destroy()
		self.fxAtt = nil
	end
end

return FootstepEffects
