--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local DuelConfig = require(SurvivalShared:WaitForChild("DuelConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local PistolService = require(ServerRoot:WaitForChild("PistolService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local DuelCombatService = require(script.Parent.Parent:WaitForChild("DuelCombatService"))
local MonsterComponentService = require(script.Parent.Parent:WaitForChild("MonsterComponentService"))
local MonsterRigBuilder = require(script.Parent.Parent:WaitForChild("MonsterRigBuilder"))
local ZoneService = require(script.Parent.Parent:WaitForChild("ZoneService"))

local Types = require(script.Parent.Types)
local WorldHelpers = require(script.Parent.WorldHelpers)

type BuiltMonsterRig = Types.BuiltMonsterRig
type LimbName = Types.LimbName
type MonsterSlot = Types.MonsterSlot
type GlobClot = Types.GlobClot
type AcidProjectile = Types.AcidProjectile
type BlisterNode = Types.BlisterNode
type ServiceState = Types.ServiceState

local ATTR = WorldHelpers.ATTR
local WENDIGO_POSE_ATTR = WorldHelpers.WENDIGO_POSE_ATTR
local WENDIGO_ENRAGE_ATTR = WorldHelpers.WENDIGO_ENRAGE_ATTR
local MELEE_HIT_LIMBS = WorldHelpers.MELEE_HIT_LIMBS
local SLAM_CHARGE_LIMBS = WorldHelpers.SLAM_CHARGE_LIMBS
local ACID_GRAVITY = WorldHelpers.ACID_GRAVITY
local VISOR_IDLE = WorldHelpers.VISOR_IDLE
local VISOR_GOLIATH_IDLE = WorldHelpers.VISOR_GOLIATH_IDLE
local VISOR_GOLIATH_MAGMA = WorldHelpers.VISOR_GOLIATH_MAGMA
local VISOR_WENDIGO_IDLE = WorldHelpers.VISOR_WENDIGO_IDLE
local VISOR_WENDIGO_OVERDRIVE = WorldHelpers.VISOR_WENDIGO_OVERDRIVE
local VISOR_MELEE = WorldHelpers.VISOR_MELEE
local VISOR_SHRIEK = WorldHelpers.VISOR_SHRIEK
local VISOR_SPIT = WorldHelpers.VISOR_SPIT
local VISOR_DEAD = WorldHelpers.VISOR_DEAD

return function(state: ServiceState, wh: any)
local function makeUnitMeshBlob(
	parent: Instance,
	name: string,
	scale: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	reflectance: number?,
	meshType: Enum.MeshType?
): (Part, SpecialMesh)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.one
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Reflectance = reflectance or 0.0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = meshType or Enum.MeshType.Sphere
	mesh.Scale = scale
	mesh.Parent = p

	p.Parent = parent
	return p, mesh
end

local function setWendigoPose(slot: MonsterSlot, poseName: string)
	local rig = slot.Rig
	if rig and rig.Model.Parent then
		rig.Model:SetAttribute(WENDIGO_POSE_ATTR, poseName)
	end
end

local function setActionPose(slot: MonsterSlot, poseName: string)
	local rig = slot.Rig
	if rig and rig.Model.Parent then
		if rig.Model:GetAttribute("ActionPose") ~= poseName then
			rig.Model:SetAttribute("ActionPose", poseName)
		end
	end
end

local function syncWendigoOverdriveVfx(slot: MonsterSlot, active: boolean)
	local rig = slot.Rig
	if not rig or not rig.Model.Parent then
		return
	end
	if slot.Enraged == active then
		return
	end
	slot.Enraged = active
	rig.Model:SetAttribute(WENDIGO_ENRAGE_ATTR, active)

	local hostPart = rig.CorePart or rig.UpperTorso
	local existing = hostPart:FindFirstChild("OverdriveBreachAtt")
	if not active then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end

	local att = Instance.new("Attachment")
	att.Name = "OverdriveBreachAtt"
	att.Position = Vector3.new(0, 0.35, 0)
	att.Parent = hostPart

	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Color = ColorSequence.new(Color3.fromRGB(255, 82, 32), Color3.fromRGB(24, 26, 24))
	steam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.35),
		NumberSequenceKeypoint.new(1.0, 1.55),
	})
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.45),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	steam.Lifetime = NumberRange.new(0.45, 0.85)
	steam.Rate = 22
	steam.Speed = NumberRange.new(3.5, 7.5)
	steam.SpreadAngle = Vector2.new(32, 32)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.LightEmission = 0.55
	steam.Parent = att
end

local function clearSpitChargeVfx(slot: MonsterSlot)
	local rig = slot.Rig
	if not rig or not rig.HeadPivot.Parent then
		return
	end
	local existing = rig.HeadPivot:FindFirstChild("AcidMouthChargeAtt")
	if existing then
		existing:Destroy()
	end
	if rig.TailPivot and rig.TailPivot.Parent then
		local tailAtt = rig.TailPivot:FindFirstChild("WireShockChargeAtt")
		if tailAtt then
			tailAtt:Destroy()
		end
	end
end

local function startWireTailChargeVfx(slot: MonsterSlot, duration: number)
	local rig = slot.Rig
	if not rig or not rig.TailPivot or not rig.TailPivot.Parent then
		return
	end
	local old = rig.TailPivot:FindFirstChild("WireShockChargeAtt")
	if old then
		old:Destroy()
	end

	local att = Instance.new("Attachment")
	att.Name = "WireShockChargeAtt"
	att.Position = Vector3.new(0, -0.35, 0.65)
	att.Parent = rig.TailPivot

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(215, 255, 140), Color3.fromRGB(64, 255, 48))
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.32),
		NumberSequenceKeypoint.new(1.0, 0.04),
	})
	sparks.Lifetime = NumberRange.new(0.16, 0.30)
	sparks.Rate = 42
	sparks.Speed = NumberRange.new(4.0, 10.0)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.LightEmission = 0.95
	sparks.Parent = att

	Debris:AddItem(att, duration + 0.30)
end

local function startSpitChargeVfx(slot: MonsterSlot, duration: number)
	clearSpitChargeVfx(slot)
	local rig = slot.Rig
	if not rig or not rig.HeadPivot.Parent then
		return
	end

	local baseColor = slot.Species.AcidColor
	local hotColor = baseColor:Lerp(Color3.fromRGB(242, 255, 130), 0.55)
	local darkSlime = baseColor:Lerp(Color3.fromRGB(16, 46, 18), 0.65)

	local att = Instance.new("Attachment")
	att.Name = "AcidMouthChargeAtt"
	att.Position = Vector3.new(0, -0.15, -0.55)
	att.Parent = rig.HeadPivot

	local light = Instance.new("PointLight")
	light.Color = hotColor
	light.Brightness = 0.2
	light.Range = 7.5
	light.Parent = att
	TweenService:Create(light, TweenInfo.new(math.max(0.15, duration * 0.85), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Brightness = 2.4,
		Range = 11.0,
	}):Play()

	local chargeSwirl = Instance.new("ParticleEmitter")
	chargeSwirl.Texture = "rbxasset://textures/particles/fire_main.dds"
	chargeSwirl.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, hotColor),
		ColorSequenceKeypoint.new(0.6, baseColor),
		ColorSequenceKeypoint.new(1.0, darkSlime),
	})
	chargeSwirl.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.22),
		NumberSequenceKeypoint.new(0.6, 0.68),
		NumberSequenceKeypoint.new(1.0, 0.12),
	})
	chargeSwirl.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	chargeSwirl.Lifetime = NumberRange.new(0.22, 0.42)
	chargeSwirl.Rate = 28
	chargeSwirl.Speed = NumberRange.new(0.6, 1.8)
	chargeSwirl.SpreadAngle = Vector2.new(180, 180)
	chargeSwirl.RotSpeed = NumberRange.new(-160, 160)
	chargeSwirl.LightEmission = 0.75
	chargeSwirl.Parent = att

	local drool = Instance.new("ParticleEmitter")
	drool.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	drool.Color = ColorSequence.new(hotColor, baseColor)
	drool.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.24),
		NumberSequenceKeypoint.new(0.7, 0.18),
		NumberSequenceKeypoint.new(1.0, 0.05),
	})
	drool.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.0),
		NumberSequenceKeypoint.new(1.0, 0.45),
	})
	drool.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.08),
		NumberSequenceKeypoint.new(0.85, 0.25),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	drool.Lifetime = NumberRange.new(0.30, 0.55)
	drool.Rate = 18
	drool.Speed = NumberRange.new(0.8, 2.4)
	drool.SpreadAngle = Vector2.new(38, 38)
	drool.EmissionDirection = Enum.NormalId.Bottom
	drool.Acceleration = Vector3.new(0, -36, 0)
	drool.LightEmission = 0.8
	drool.Parent = att

	Debris:AddItem(att, duration + 0.35)
end

local function setTelegraphAttribute(slot: MonsterSlot, telegraphName: string)
	local rig = slot.Rig
	if rig and rig.Model.Parent then
		rig.Model:SetAttribute(ATTR.MonsterTelegraphState, telegraphName)
	end
end

local function snapSlotToGround(slot: MonsterSlot)
	local rig = slot.Rig
	if not rig then
		return
	end
	local gy = wh.sampleGroundY(slot.Position, slot.Position.Y - rig.HipHeight)
	slot.Position = Vector3.new(slot.Position.X, gy + rig.HipHeight, slot.Position.Z)
end

local function broadcastTelegraphCancel(slot: MonsterSlot)
	clearSpitChargeVfx(slot)
	setWendigoPose(slot, "None")
	setActionPose(slot, "None")
	setTelegraphAttribute(slot, "None")
	snapSlotToGround(slot)
	local bundle = state.RemotesRef
	local rig = slot.Rig
	if bundle and rig and rig.Model.Parent then
		bundle.MonsterEvent:FireAllClients("TelegraphCancel", rig.Model)
	end
end

local function applyPlayerTrauma(
	victimChar: Model,
	sourcePos: Vector3,
	limbPool: { LimbName },
	vitalityDamage: number,
	limbDamage: number,
	bleedRate: number,
	knockbackMassMult: number,
	causeStumble: boolean,
	attackKind: string?,
	evadeSet: { [Player]: boolean }?
)
	if ZoneService.IsInSafeShelter(victimChar) then
		return
	end

	local extraGrace = math.max(0.0, MonsterConfig.QuickDodgeIFrameSec - DuelConfig.Timing.DodgeIFrameDurationSec)
	if DuelCombatService.IsDodgeIFrameActive(victimChar, extraGrace) then
		local victimPlayer = Players:GetPlayerFromCharacter(victimChar)
		if victimPlayer and victimPlayer.Parent then
			if not evadeSet or not evadeSet[victimPlayer] then
				if evadeSet then
					evadeSet[victimPlayer] = true
				end
				local buffDur = MonsterConfig.PerfectDodgeBuffDurationSec
				victimChar:SetAttribute(ATTR.PerfectDodgeUntil, Workspace:GetServerTimeNow() + buffDur)
				local restoredRounds = PistolService.TacticalTopUpMagazine(victimChar, 0.40)
				local bundle = state.RemotesRef
				if bundle then
					bundle.MonsterEvent:FireClient(
						victimPlayer,
						"PerfectDodge",
						victimChar,
						sourcePos,
						attackKind or "Attack",
						buffDur,
						restoredRounds
					)
					if restoredRounds > 0 then
						bundle.SurvivalToast:FireClient(
							victimPlayer,
							"Combat",
							string.format("Perfect Dodge! +%d rounds tactical reload & +25%% DMG/Tear.", restoredRounds)
						)
					end
				end
			end
		end
		return
	end

	local limbName = limbPool[math.random(1, #limbPool)]
	local limbPart = victimChar:FindFirstChild(limbName)
	local hitPart = if limbPart and limbPart:IsA("BasePart")
		then limbPart
		else victimChar:FindFirstChild("UpperTorso")
	if not hitPart or not hitPart:IsA("BasePart") then
		return
	end

	LimbHealthService.ApplyLimbDamage(victimChar, limbName, limbDamage)
	LimbHealthService.ApplyBulletWound(
		victimChar,
		limbName,
		Vector3.zero,
		Vector3.new(0, 0, -1),
		vitalityDamage,
		bleedRate,
		true
	)

	local pushVec = hitPart.Position - sourcePos
	local flatPush = Vector3.new(pushVec.X, 0.0, pushVec.Z)
	local pushDir = if flatPush.Magnitude > 0.05 then flatPush.Unit else Vector3.new(0, 0, 1)
	local impulseDir = (pushDir + Vector3.new(0, 0.34, 0)).Unit
	hitPart:ApplyImpulse(impulseDir * (hitPart.Mass * knockbackMassMult))

	HitReactionController.TriggerForCharacter(victimChar, limbName, pushDir, hitPart.Position, sourcePos, {
		ImpactScale = 7.5,
		RagdollImpactScale = 14.0,
		StepSpeed = 5.5,
		StepDuration = 0.24,
		HeadshotThrowPower = 0.0,
		HeadshotInstantRagdoll = false,
		DistanceMultiplier = 1.0,
		PreserveActiveWalk = not causeStumble,
	})

	if victimChar:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		RagdollRigSetup.SetCharacterMode(victimChar, "FullRagdoll")
	elseif causeStumble and victimChar:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll" then
		local dur = 0.90
		victimChar:SetAttribute(ATTR.PainStumbleUntil, Workspace:GetServerTimeNow() + dur)
		RagdollRigSetup.SetCharacterMode(victimChar, "Stumble")
		task.delay(dur, function()
			if not victimChar:IsDescendantOf(Workspace) then
				return
			end
			if victimChar:GetAttribute("ActiveRagdollMode") ~= "Stumble" then
				return
			end
			if
				victimChar:GetAttribute(LimbConfig.IsDeadAttribute) == true
				or victimChar:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
				or LimbHealthService.IsDowned(victimChar)
			then
				return
			end
			RagdollRigSetup.SetCharacterMode(victimChar, "ActiveWalk")
		end)
	end
end

local function spawnGroundSlamVfx(pos: Vector3, radius: number, customColor: Color3?)
	local ring = Instance.new("Part")
	ring.Name = "MonsterSlamShockwave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.24, radius * 1.9, radius * 1.9)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = customColor or Color3.fromRGB(245, 158, 11)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.42
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.Parent = wh.getMonsterFolder()
	TweenService:Create(ring, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, radius * 2.45, radius * 2.45),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(ring, 0.32)
end

-- 3 Parallel Razor Talon Slash Streaks for Wendigo's 7-Stud Alternating Scythe-Rake Combo
local function spawnWendigoClawArcVfx(originPos: Vector3, yaw: number, isLeftHand: boolean, enraged: boolean)
	local folder = wh.getMonsterFolder()
	local tiltRoll = math.rad(if isLeftHand then -16 else 16)
	local baseCF = CFrame.new(originPos + Vector3.new(0, -0.45, 0))
		* CFrame.Angles(0, yaw, 0)
		* CFrame.new(0, 0, -4.1)
		* CFrame.Angles(0, 0, tiltRoll)

	local streakCol = if enraged then Color3.fromRGB(115, 255, 68) else Color3.fromRGB(255, 58, 44)
	for i = -1, 1 do
		local yOff = i * 0.34
		local startCF = baseCF * CFrame.new(if isLeftHand then -1.4 else 1.4, yOff, 0.35)
		local endCF = baseCF * CFrame.new(if isLeftHand then 1.8 else -1.8, yOff - 0.18, -0.85)
		local p, m = makeUnitMeshBlob(
			folder,
			"WendigoTalonArc",
			Vector3.new(5.6, 0.08, 0.65),
			startCF,
			if i == 0 then Color3.fromRGB(255, 232, 210) else streakCol,
			Enum.Material.Neon,
			0.12
		)
		local info = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(p, info, { CFrame = endCF, Transparency = 1.0 }):Play()
		TweenService:Create(m, info, { Scale = Vector3.new(7.4, 0.03, 0.22) }):Play()
		Debris:AddItem(p, 0.24)
	end
end

-- "It's Hungry" Shriek & Twin-Chimney Exhaust Blackout Smoke Cloud (5.5s Vision-Obscuring Arena Cloud)
local function spawnExhaustBlackoutCloud(rig: BuiltMonsterRig, groundCenter: Vector3, radius: number)
	local folder = wh.getMonsterFolder()

	-- Belch concentrated black smoke plumes directly out of Comp_SpineCore dorsal chimneys
	local chimneyHost = rig.CorePart or rig.UpperTorso
	if chimneyHost and chimneyHost.Parent then
		local chAtt = Instance.new("Attachment")
		chAtt.Name = "ChimneyBlackoutJet"
		chAtt.Position = Vector3.new(0, 0.55, 0.15)
		chAtt.Parent = chimneyHost

		local jet = Instance.new("ParticleEmitter")
		jet.Texture = "rbxasset://textures/particles/smoke_main.dds"
		jet.Color = ColorSequence.new(Color3.fromRGB(18, 20, 18), Color3.fromRGB(8, 9, 8))
		jet.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.85),
			NumberSequenceKeypoint.new(1.0, 4.60),
		})
		jet.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.18),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		jet.Lifetime = NumberRange.new(0.85, 1.45)
		jet.Rate = 65
		jet.Speed = NumberRange.new(11.0, 20.0)
		jet.SpreadAngle = Vector2.new(42, 42)
		jet.EmissionDirection = Enum.NormalId.Top
		jet.Parent = chAtt

		task.delay(1.35, function()
			if jet.Parent then
				jet.Enabled = false
			end
		end)
		Debris:AddItem(chAtt, 3.0)
	end

	-- Ground-level rolling 17.5-stud Blackout Fog Hub + Toxic Green Bio-Spores
	local hub = Instance.new("Part")
	hub.Name = "WendigoExhaustBlackoutCloud"
	hub.Size = Vector3.new(radius * 1.45, 2.2, radius * 1.45)
	hub.CFrame = CFrame.new(groundCenter + Vector3.new(0, 2.4, 0))
	hub.Transparency = 1.0
	hub.Anchored = true
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.CastShadow = false
	hub.Parent = folder

	local soot = Instance.new("ParticleEmitter")
	soot.Texture = "rbxasset://textures/particles/smoke_main.dds"
	soot.Color = ColorSequence.new(Color3.fromRGB(14, 16, 15), Color3.fromRGB(6, 8, 7))
	soot.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 4.8),
		NumberSequenceKeypoint.new(0.5, 9.2),
		NumberSequenceKeypoint.new(1.0, 11.5),
	})
	soot.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.22),
		NumberSequenceKeypoint.new(0.65, 0.28),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	soot.Lifetime = NumberRange.new(1.6, 2.5)
	soot.Rate = 56
	soot.Speed = NumberRange.new(1.5, 4.8)
	soot.SpreadAngle = Vector2.new(180, 35)
	soot.RotSpeed = NumberRange.new(-38, 38)
	soot.Parent = hub

	local spores = Instance.new("ParticleEmitter")
	spores.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spores.Color = ColorSequence.new(Color3.fromRGB(165, 255, 88), Color3.fromRGB(44, 195, 38))
	spores.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.26),
		NumberSequenceKeypoint.new(1.0, 0.05),
	})
	spores.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.15),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	spores.Lifetime = NumberRange.new(1.1, 1.9)
	spores.Rate = 28
	spores.Speed = NumberRange.new(0.8, 2.8)
	spores.SpreadAngle = Vector2.new(180, 180)
	spores.LightEmission = 0.9
	spores.Parent = hub

	soot:Emit(38)
	spores:Emit(22)
	spawnGroundSlamVfx(groundCenter, 10.5, Color3.fromRGB(255, 82, 32))

	task.delay(4.4, function()
		if hub.Parent then
			soot.Enabled = false
			spores.Enabled = false
		end
	end)
	Debris:AddItem(hub, 6.8)
end

-- 180-Degree Bio-Electric Wire-Spline Tail Lash Arc VFX
local function spawnWireLashShockVfx(centerPos: Vector3, radius: number)
	spawnGroundSlamVfx(centerPos - Vector3.new(0, 1.2, 0), radius, Color3.fromRGB(92, 255, 64))
end

local function computeProjectileCFrame(pos: Vector3, vel: Vector3): CFrame
	local dir = if vel.Magnitude > 0.05 then vel.Unit else Vector3.new(0, 0, -1)
	local safeUp = if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt(pos, pos + dir, safeUp)
end

local function updateAcidGlobTransform(proj: AcidProjectile, nowClock: number)
	local age = nowClock - proj.SpawnedAt
	local globCF = computeProjectileCFrame(proj.Position, proj.Velocity)
	local d = proj.BaseDiameter
	local pulse = 1.0 + math.sin(age * 24.0) * 0.10
	local stretch = math.clamp(proj.Velocity.Magnitude / 38.0, 0.95, 1.55)

	proj.Part.CFrame = globCF
	proj.CoreMesh.Scale = Vector3.new(d * 0.56 * pulse, d * 0.56 * pulse, d * 0.88 * stretch)

	proj.Membrane.CFrame = globCF * CFrame.new(0, 0, d * 0.12)
	proj.MembraneMesh.Scale = Vector3.new(d * 0.96 / math.sqrt(pulse), d * 0.96 / math.sqrt(pulse), d * 1.62 * stretch)

	for _, clot in proj.Clots do
		if clot.Part.Parent then
			local ang = clot.Phase + age * clot.SpinSpeed
			local ox = math.cos(ang) * clot.OrbitRadius
			local oy = math.sin(ang) * clot.OrbitRadius
			clot.Part.CFrame = globCF
				* CFrame.new(ox, oy, clot.AxialZ)
				* CFrame.Angles(ang * 0.7, ang, 0)
		end
	end
end

local function retireAcidProjectile(proj: AcidProjectile)
	proj.Part.Transparency = 1.0
	proj.Light.Enabled = false
	proj.Trail.Enabled = false
	for _, em in proj.Emitters do
		em.Enabled = false
	end
	if proj.Membrane.Parent then
		proj.Membrane:Destroy()
	end
	for _, clot in proj.Clots do
		if clot.Part.Parent then
			clot.Part:Destroy()
		end
	end
	Debris:AddItem(proj.Model, 0.85)
end

local function spawnAcidGlob(slot: MonsterSlot, targetPos: Vector3, damageScale: number?)
	clearSpitChargeVfx(slot)
	local rig = slot.Rig
	if not rig then
		return
	end
	local dmgMult = damageScale or 1.0
	local origin = rig.HeadPivot.Position + Vector3.new(0, 0.35, 0)
	local toTarget = targetPos - origin
	local dist = math.max(1.5, toTarget.Magnitude)
	local flightTime = math.clamp(dist / slot.Species.SpitProjectileSpeed, 0.25, 1.8)
	local launchVel = Vector3.new(
		toTarget.X / flightTime,
		(toTarget.Y + 0.5 * ACID_GRAVITY * flightTime * flightTime) / flightTime,
		toTarget.Z / flightTime
	)

	local baseColor = slot.Species.AcidColor
	local hotCoreColor = baseColor:Lerp(Color3.fromRGB(246, 255, 150), 0.58)
	local darkSlimeColor = baseColor:Lerp(Color3.fromRGB(16, 48, 18), 0.68)
	local diameter = if slot.Species.Id == "ArmoredBehemoth" then 1.55 else 1.05
	local initCF = computeProjectileCFrame(origin, launchVel)

	local globModel = Instance.new("Model")
	globModel.Name = "MonsterAcidGlob"

	local corePart, coreMesh = makeUnitMeshBlob(
		globModel,
		"VolatileNucleus",
		Vector3.new(diameter * 0.56, diameter * 0.56, diameter * 0.92),
		initCF,
		hotCoreColor,
		Enum.Material.Neon,
		0.04
	)

	local membranePart, membraneMesh = makeUnitMeshBlob(
		globModel,
		"ViscousMembrane",
		Vector3.new(diameter * 0.96, diameter * 0.96, diameter * 1.65),
		initCF * CFrame.new(0, 0, diameter * 0.12),
		baseColor,
		Enum.Material.Glass,
		0.34,
		0.28
	)

	local clots: { GlobClot } = {}
	for i = 1, 3 do
		local isTail = i == 3
		local clotScale = if isTail
			then Vector3.new(diameter * 0.36, diameter * 0.36, diameter * 0.68)
			else Vector3.new(diameter * 0.32, diameter * 0.24, diameter * 0.44)
		local clotMat = if isTail then Enum.Material.Neon else Enum.Material.Foil
		local clotCol = if isTail then baseColor else darkSlimeColor
		local cPart, cMesh = makeUnitMeshBlob(
			globModel,
			"AcidClot_" .. tostring(i),
			clotScale,
			initCF,
			clotCol,
			clotMat,
			if isTail then 0.15 else 0.06,
			0.20
		)
		table.insert(clots, {
			Part = cPart,
			Mesh = cMesh,
			BaseScale = clotScale,
			OrbitRadius = if isTail then diameter * 0.08 else diameter * 0.26,
			AxialZ = if isTail then diameter * 0.92 else diameter * (0.10 * (i - 1.5)),
			SpinSpeed = if i % 2 == 0 then 11.0 else -13.5,
			Phase = (i / 3) * math.pi * 2,
		})
	end

	local attLeft = Instance.new("Attachment")
	attLeft.Position = Vector3.new(-diameter * 0.38, 0, 0)
	attLeft.Parent = corePart

	local attRight = Instance.new("Attachment")
	attRight.Position = Vector3.new(diameter * 0.38, 0, 0)
	attRight.Parent = corePart

	local trail = Instance.new("Trail")
	trail.Attachment0 = attLeft
	trail.Attachment1 = attRight
	trail.FaceCamera = true
	trail.Lifetime = 0.34
	trail.LightEmission = 0.72
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, hotCoreColor),
		ColorSequenceKeypoint.new(0.45, baseColor),
		ColorSequenceKeypoint.new(1.0, darkSlimeColor),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.18),
		NumberSequenceKeypoint.new(0.55, 0.52),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.5, 0.42),
		NumberSequenceKeypoint.new(1.0, 0.04),
	})
	trail.Parent = corePart

	local dripEmitter = Instance.new("ParticleEmitter")
	dripEmitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dripEmitter.Color = ColorSequence.new(hotCoreColor, baseColor)
	dripEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, diameter * 0.26),
		NumberSequenceKeypoint.new(0.7, diameter * 0.16),
		NumberSequenceKeypoint.new(1.0, 0.04),
	})
	dripEmitter.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.0),
		NumberSequenceKeypoint.new(1.0, 0.55),
	})
	dripEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(0.8, 0.25),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	dripEmitter.Lifetime = NumberRange.new(0.32, 0.60)
	dripEmitter.Rate = 34
	dripEmitter.Speed = NumberRange.new(1.2, 4.2)
	dripEmitter.SpreadAngle = Vector2.new(75, 75)
	dripEmitter.Acceleration = Vector3.new(0, -44, 0)
	dripEmitter.LightEmission = 0.85
	dripEmitter.Parent = corePart

	local mistEmitter = Instance.new("ParticleEmitter")
	mistEmitter.Texture = "rbxasset://textures/particles/fire_main.dds"
	mistEmitter.Color = ColorSequence.new(baseColor, darkSlimeColor)
	mistEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, diameter * 0.42),
		NumberSequenceKeypoint.new(1.0, diameter * 1.15),
	})
	mistEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.55),
		NumberSequenceKeypoint.new(0.6, 0.76),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	mistEmitter.Lifetime = NumberRange.new(0.25, 0.48)
	mistEmitter.Rate = 26
	mistEmitter.Speed = NumberRange.new(0.5, 2.0)
	mistEmitter.SpreadAngle = Vector2.new(50, 50)
	mistEmitter.RotSpeed = NumberRange.new(-140, 140)
	mistEmitter.LightEmission = 0.55
	mistEmitter.Parent = corePart

	local light = Instance.new("PointLight")
	light.Color = baseColor
	light.Brightness = 1.85
	light.Range = 10.5
	light.Parent = corePart

	globModel.Parent = wh.getMonsterFolder()

	local nowClock = os.clock()
	local proj: AcidProjectile = {
		Model = globModel,
		Part = corePart,
		CoreMesh = coreMesh,
		Membrane = membranePart,
		MembraneMesh = membraneMesh,
		Light = light,
		Trail = trail,
		Emitters = { dripEmitter, mistEmitter },
		Clots = clots,
		BaseDiameter = diameter,
		BaseColor = baseColor,
		SpawnedAt = nowClock,
		Position = origin,
		Velocity = launchVel,
		Damage = slot.Species.SpitDamage * dmgMult,
		LimbDamage = slot.Species.SpitLimbDamage * dmgMult,
		BleedRate = slot.Species.SpitBleedRate,
		SplashRadius = slot.Species.SpitSplashRadius,
		ExpiresAt = nowClock + 3.0,
	}
	updateAcidGlobTransform(proj, nowClock)
	table.insert(state.AcidProjectiles, proj)

	local bundle = state.RemotesRef
	if bundle then
		bundle.MonsterEvent:FireAllClients("AcidSpit", rig.Model, origin, targetPos)
	end
end

local function spawnAcidSplashPool(
	poolPos: Vector3,
	surfaceNormal: Vector3,
	impactVelocity: Vector3,
	radius: number,
	baseColor: Color3,
	holdSec: number?
)
	local rng = Random.new()
	local extra = math.max(0.0, (holdSec or 1.75) - 1.75)
	local poolModel = Instance.new("Model")
	poolModel.Name = "AcidSplashPool"

	local up = if surfaceNormal.Magnitude > 0.01 then surfaceNormal.Unit else Vector3.yAxis
	local projectedVel = impactVelocity - up * impactVelocity:Dot(up)
	local forward: Vector3
	if projectedVel.Magnitude > 0.5 then
		forward = projectedVel.Unit
	else
		local fallbackAxis = if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		forward = (fallbackAxis - up * fallbackAxis:Dot(up)).Unit
	end
	local right = forward:Cross(up).Unit
	local back = right:Cross(up).Unit
	local baseCF = CFrame.fromMatrix(poolPos, right, up, back)

	local charBlack = Color3.fromRGB(20, 22, 18)
	local corrodedCrust = baseColor:Lerp(Color3.fromRGB(38, 44, 24), 0.82)
	local deepSlime = baseColor:Lerp(Color3.fromRGB(12, 44, 16), 0.68)
	local hotPlasma = baseColor:Lerp(Color3.fromRGB(240, 255, 112), 0.56)
	local whiteHot = Color3.fromRGB(248, 255, 200)
	local frothScum = baseColor:Lerp(Color3.fromRGB(214, 228, 164), 0.60)

	local liquidRecords: { { Part: Part, Mesh: SpecialMesh } } = {}
	local burnScarRecords: { { Part: Part, Mesh: SpecialMesh } } = {}

	local function addLiquid(
		name: string,
		scale: Vector3,
		localCF: CFrame,
		col: Color3,
		mat: Enum.Material,
		trans: number,
		refl: number?
	)
		local p, m = makeUnitMeshBlob(poolModel, name, scale, baseCF * localCF, col, mat, trans, refl)
		table.insert(liquidRecords, { Part = p, Mesh = m })
	end

	local function addScar(
		name: string,
		scale: Vector3,
		localCF: CFrame,
		col: Color3,
		mat: Enum.Material,
		trans: number
	)
		local p, m = makeUnitMeshBlob(poolModel, name, scale, baseCF * localCF, col, mat, trans, 0.04)
		table.insert(burnScarRecords, { Part = p, Mesh = m })
	end

	for i = 1, 6 do
		local ang = (i / 6) * math.pi * 2 + rng:NextNumber(-0.35, 0.35)
		local fwdBias = math.max(0.0, math.cos(ang)) * 0.22
		local dist = radius * (rng:NextNumber(0.18, 0.34) + fwdBias * 0.4)
		local sx = radius * rng:NextNumber(1.05, 1.48)
		local sz = radius * (rng:NextNumber(0.95, 1.38) + fwdBias)
		local sy = 0.032 + i * 0.003
		local mat = if i % 2 == 0 then Enum.Material.Slate else Enum.Material.CorrodedMetal
		local col = if i % 2 == 0 then charBlack else corrodedCrust
		local lcf = CFrame.new(math.sin(ang) * dist, sy * 0.45, -math.cos(ang) * dist)
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		addScar("BurnCrater", Vector3.new(sx, sy, sz), lcf, col, mat, 0.10)
	end

	for i = 1, 6 do
		local ang = (i / 6) * math.pi * 2 + rng:NextNumber(-0.32, 0.32)
		local fwdBias = math.max(0.0, math.cos(ang)) * 0.24
		local dist = radius * (rng:NextNumber(0.14, 0.32) + fwdBias * 0.35)
		local sx = radius * rng:NextNumber(0.76, 1.16)
		local sz = radius * (rng:NextNumber(0.68, 1.08) + fwdBias * 0.5)
		local sy = 0.068 + i * 0.005
		local lcf = CFrame.new(math.sin(ang) * dist, 0.030 + i * 0.002, -math.cos(ang) * dist)
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		addLiquid("ViscousSlimeBase", Vector3.new(sx, sy, sz), lcf, deepSlime, Enum.Material.Foil, 0.06, 0.26)
	end

	local tendrilCount = 9
	for i = 1, tendrilCount do
		local ang = (i / tendrilCount) * math.pi * 2 + rng:NextNumber(-0.24, 0.24)
		local fwdBias = math.max(0.0, math.cos(ang)) * 0.38
		local streamLen = radius * (rng:NextNumber(0.46, 0.78) + fwdBias)
		local streamWidth = radius * rng:NextNumber(0.12, 0.22)
		local startRadial = radius * 0.38
		local midRadial = startRadial + streamLen * 0.48
		local tipRadial = startRadial + streamLen * 0.92
		local dirRot = CFrame.Angles(0, -ang, 0)

		addLiquid("TendrilSlime", Vector3.new(streamWidth * 1.35, 0.062, streamLen), dirRot * CFrame.new(0, 0.028, -midRadial), deepSlime, Enum.Material.Foil, 0.08, 0.24)
		addLiquid("TendrilCapillary", Vector3.new(streamWidth * 0.62, 0.078 + (i % 3) * 0.003, streamLen * 0.86), dirRot * CFrame.new(0, 0.042, -midRadial * 0.96), if i % 3 == 0 then hotPlasma else baseColor, Enum.Material.Neon, 0.08)

		local bulbSize = streamWidth * rng:NextNumber(1.35, 1.85)
		addLiquid("TendrilBulbSlime", Vector3.new(bulbSize * 1.22, 0.075, bulbSize * 1.35), dirRot * CFrame.new(0, 0.032, -tipRadial), deepSlime, Enum.Material.Foil, 0.08, 0.24)
		addLiquid("TendrilBulbGlow", Vector3.new(bulbSize * 0.78, 0.096, bulbSize * 0.88), dirRot * CFrame.new(0, 0.048, -tipRadial), baseColor, Enum.Material.Neon, 0.10)

		local dropCount = if fwdBias > 0.15 then 2 else 1
		for dIdx = 1, dropCount do
			local dropDist = tipRadial + radius * rng:NextNumber(0.14, 0.34) * dIdx
			local jitterX = rng:NextNumber(-0.18, 0.18) * radius
			local dSize = rng:NextNumber(0.14, 0.30)
			addLiquid("SpatterBead", Vector3.new(dSize, 0.075, dSize * rng:NextNumber(1.0, 1.55)), dirRot * CFrame.new(jitterX, 0.032, -dropDist), if dIdx == 1 then baseColor else hotPlasma, Enum.Material.Neon, 0.12)
		end
	end

	local coreOffsetZ = -radius * 0.08
	for i = 1, 3 do
		local cAng = (i / 3) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local cDist = radius * rng:NextNumber(0.05, 0.14)
		addLiquid(
			"VolatilePoolCore",
			Vector3.new(radius * rng:NextNumber(0.36, 0.52), 0.105 + i * 0.004, radius * rng:NextNumber(0.30, 0.46)),
			CFrame.new(math.sin(cAng) * cDist, 0.056, coreOffsetZ - math.cos(cAng) * cDist)
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			hotPlasma,
			Enum.Material.Neon,
			0.06
		)
	end
	addLiquid("WhiteHotNucleus", Vector3.new(radius * 0.24, 0.122, radius * 0.20), CFrame.new(0, 0.064, coreOffsetZ) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), whiteHot, Enum.Material.Neon, 0.04)

	for i = 1, 10 do
		local vAng = (i / 10) * math.pi * 2 + rng:NextNumber(-0.22, 0.22)
		local vLen = radius * rng:NextNumber(0.34, 0.62)
		local vWidth = math.max(0.06, radius * rng:NextNumber(0.032, 0.058))
		local vDist = radius * rng:NextNumber(0.18, 0.44)
		local twist = rng:NextNumber(-0.48, 0.48)
		local lcf = CFrame.Angles(0, -vAng, 0)
			* CFrame.new(0, 0.058 + (i % 4) * 0.003, -vDist)
			* CFrame.Angles(0, twist, 0)
		addLiquid("MarbledAcidVein", Vector3.new(vWidth, 0.088, vLen), lcf, if i % 2 == 0 then hotPlasma else baseColor, Enum.Material.Neon, 0.05)
	end

	for i = 1, 8 do
		local fAng = (i / 8) * math.pi * 2 + rng:NextNumber(-0.35, 0.35)
		local fDist = radius * rng:NextNumber(0.36, 0.68)
		local fScale = Vector3.new(radius * rng:NextNumber(0.14, 0.26), 0.072, radius * rng:NextNumber(0.10, 0.20))
		local lcf = CFrame.new(math.sin(fAng) * fDist, 0.048, -math.cos(fAng) * fDist)
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		addLiquid("CorrosionFroth", fScale, lcf, frothScum, Enum.Material.Pebble, 0.14)
	end

	local shockPart, shockMesh = makeUnitMeshBlob(poolModel, "CausticImpactRing", Vector3.new(radius * 0.35, 0.06, radius * 0.35), baseCF * CFrame.new(0, 0.07, 0), hotPlasma, Enum.Material.Neon, 0.15)
	local ringTween = TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(shockMesh, ringTween, { Scale = Vector3.new(radius * 2.15, 0.02, radius * 2.15) }):Play()
	TweenService:Create(shockPart, ringTween, { Transparency = 1.0 }):Play()
	Debris:AddItem(shockPart, 0.28)

	local crownSpikes = 8
	for i = 1, crownSpikes do
		local cAng = (i / crownSpikes) * math.pi * 2 + rng:NextNumber(-0.20, 0.20)
		local fwdBoost = 1.0 + math.max(0.0, math.cos(cAng)) * 0.35
		local tiltOut = math.rad(rng:NextNumber(34, 54))
		local startCF = baseCF * CFrame.Angles(0, -cAng, 0) * CFrame.new(0, 0.14, -radius * 0.18) * CFrame.Angles(tiltOut, 0, 0)
		local endCF = baseCF * CFrame.Angles(0, -cAng, 0) * CFrame.new(0, 0.42 * fwdBoost, -radius * 0.68 * fwdBoost) * CFrame.Angles(tiltOut + math.rad(28), 0, 0)

		local spikePart, spikeMesh = makeUnitMeshBlob(poolModel, "SplashCrownJet", Vector3.new(0.16, 0.55 * fwdBoost, 0.12), startCF, if i % 2 == 0 then whiteHot else hotPlasma, Enum.Material.Neon, 0.06)
		local jetInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(spikePart, jetInfo, { CFrame = endCF, Transparency = 1.0 }):Play()
		TweenService:Create(spikeMesh, jetInfo, { Scale = Vector3.new(0.05, 1.05 * fwdBoost, 0.05) }):Play()
		Debris:AddItem(spikePart, 0.26)
	end

	local emitterHub = Instance.new("Part")
	emitterHub.Name = "AcidFumeHub"
	emitterHub.Size = Vector3.new(radius * 1.35, 0.12, radius * 1.35)
	emitterHub.CFrame = baseCF * CFrame.new(0, 0.08, 0)
	emitterHub.Transparency = 1.0
	emitterHub.Anchored = true
	emitterHub.CanCollide = false
	emitterHub.CanTouch = false
	emitterHub.CanQuery = false
	emitterHub.CastShadow = false
	emitterHub.Parent = poolModel

	local light = Instance.new("PointLight")
	light.Color = baseColor
	light.Brightness = 2.4
	light.Range = radius * 2.6
	light.Parent = emitterHub
	TweenService:Create(light, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 1.55,
		Range = radius * 2.2,
	}):Play()

	local burstCenterAtt = Instance.new("Attachment")
	burstCenterAtt.Parent = emitterHub

	local splashBurstDrops = Instance.new("ParticleEmitter")
	splashBurstDrops.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	splashBurstDrops.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, whiteHot),
		ColorSequenceKeypoint.new(0.4, hotPlasma),
		ColorSequenceKeypoint.new(1.0, baseColor),
	})
	splashBurstDrops.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.34),
		NumberSequenceKeypoint.new(0.7, 0.22),
		NumberSequenceKeypoint.new(1.0, 0.05),
	})
	splashBurstDrops.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.15),
		NumberSequenceKeypoint.new(1.0, 0.65),
	})
	splashBurstDrops.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.0),
		NumberSequenceKeypoint.new(0.82, 0.2),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	splashBurstDrops.Lifetime = NumberRange.new(0.32, 0.62)
	splashBurstDrops.Speed = NumberRange.new(9.0, 22.0)
	splashBurstDrops.SpreadAngle = Vector2.new(68, 68)
	splashBurstDrops.EmissionDirection = Enum.NormalId.Top
	splashBurstDrops.Acceleration = Vector3.new(0, -56, 0)
	splashBurstDrops.Enabled = false
	splashBurstDrops.LightEmission = 0.9
	splashBurstDrops.Parent = burstCenterAtt

	local splashMistBurst = Instance.new("ParticleEmitter")
	splashMistBurst.Texture = "rbxasset://textures/particles/fire_main.dds"
	splashMistBurst.Color = ColorSequence.new(hotPlasma, deepSlime)
	splashMistBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.45),
		NumberSequenceKeypoint.new(1.0, radius * 0.65),
	})
	splashMistBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.68),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	splashMistBurst.Lifetime = NumberRange.new(0.28, 0.52)
	splashMistBurst.Speed = NumberRange.new(5.0, 13.0)
	splashMistBurst.SpreadAngle = Vector2.new(82, 82)
	splashMistBurst.EmissionDirection = Enum.NormalId.Top
	splashMistBurst.Drag = 4.5
	splashMistBurst.RotSpeed = NumberRange.new(-150, 150)
	splashMistBurst.Enabled = false
	splashMistBurst.LightEmission = 0.65
	splashMistBurst.Parent = burstCenterAtt

	local sizzleEmitter = Instance.new("ParticleEmitter")
	sizzleEmitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sizzleEmitter.Color = ColorSequence.new(whiteHot, baseColor)
	sizzleEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.16),
		NumberSequenceKeypoint.new(0.6, 0.11),
		NumberSequenceKeypoint.new(1.0, 0.03),
	})
	sizzleEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(0.75, 0.3),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	sizzleEmitter.Lifetime = NumberRange.new(0.22, 0.45)
	sizzleEmitter.Rate = 28
	sizzleEmitter.Speed = NumberRange.new(2.8, 6.4)
	sizzleEmitter.SpreadAngle = Vector2.new(36, 36)
	sizzleEmitter.EmissionDirection = Enum.NormalId.Top
	sizzleEmitter.Acceleration = Vector3.new(0, -28, 0)
	sizzleEmitter.LightEmission = 0.9
	sizzleEmitter.Parent = emitterHub

	local causticBoil = Instance.new("ParticleEmitter")
	causticBoil.Texture = "rbxasset://textures/particles/fire_main.dds"
	causticBoil.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, hotPlasma),
		ColorSequenceKeypoint.new(0.5, baseColor),
		ColorSequenceKeypoint.new(1.0, deepSlime),
	})
	causticBoil.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.28),
		NumberSequenceKeypoint.new(0.6, 0.75),
		NumberSequenceKeypoint.new(1.0, 1.10),
	})
	causticBoil.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.62),
		NumberSequenceKeypoint.new(0.5, 0.72),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	causticBoil.Lifetime = NumberRange.new(0.35, 0.65)
	causticBoil.Rate = 18
	causticBoil.Speed = NumberRange.new(0.4, 1.2)
	causticBoil.SpreadAngle = Vector2.new(65, 65)
	causticBoil.EmissionDirection = Enum.NormalId.Top
	causticBoil.RotSpeed = NumberRange.new(-90, 90)
	causticBoil.LightEmission = 0.55
	causticBoil.Parent = emitterHub

	local fumes = Instance.new("ParticleEmitter")
	fumes.Texture = "rbxasset://textures/particles/smoke_main.dds"
	fumes.Color = ColorSequence.new(baseColor:Lerp(frothScum, 0.35), charBlack)
	fumes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.35),
		NumberSequenceKeypoint.new(1.0, 1.45),
	})
	fumes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.68),
		NumberSequenceKeypoint.new(0.55, 0.80),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	fumes.Lifetime = NumberRange.new(0.55, 1.05)
	fumes.Rate = 14
	fumes.Speed = NumberRange.new(1.4, 3.0)
	fumes.SpreadAngle = Vector2.new(28, 28)
	fumes.EmissionDirection = Enum.NormalId.Top
	fumes.LightEmission = 0.25
	fumes.Parent = emitterHub

	local blisters: { BlisterNode } = {}
	for i = 1, 6 do
		local shellPart, shellMesh = makeUnitMeshBlob(poolModel, "BlisterShell_" .. tostring(i), Vector3.new(0.08, 0.04, 0.08), baseCF * CFrame.new(0, 0.06, 0), baseColor, Enum.Material.Glass, 0.38, 0.30)
		local corePart, coreMesh = makeUnitMeshBlob(poolModel, "BlisterCore_" .. tostring(i), Vector3.new(0.05, 0.03, 0.05), baseCF * CFrame.new(0, 0.055, 0), hotPlasma, Enum.Material.Neon, 0.12)
		local popAtt = Instance.new("Attachment")
		popAtt.Parent = shellPart

		local popEm = Instance.new("ParticleEmitter")
		popEm.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		popEm.Color = ColorSequence.new(whiteHot, hotPlasma)
		popEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.15),
			NumberSequenceKeypoint.new(1.0, 0.03),
		})
		popEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.0),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		popEm.Lifetime = NumberRange.new(0.14, 0.26)
		popEm.Speed = NumberRange.new(2.5, 5.5)
		popEm.SpreadAngle = Vector2.new(70, 70)
		popEm.EmissionDirection = Enum.NormalId.Top
		popEm.Acceleration = Vector3.new(0, -26, 0)
		popEm.Enabled = false
		popEm.LightEmission = 0.95
		popEm.Parent = popAtt

		table.insert(blisters, {
			Shell = shellPart,
			ShellMesh = shellMesh,
			Core = corePart,
			CoreMesh = coreMesh,
			PopAttachment = popAtt,
			PopEmitter = popEm,
		})
	end

	poolModel.Parent = wh.getMonsterFolder()
	splashBurstDrops:Emit(26)
	splashMistBurst:Emit(14)

	local boilingActive = true
	for idx, node in blisters do
		task.spawn(function()
			task.wait((idx - 1) * 0.09)
			while boilingActive and poolModel.Parent and node.Shell.Parent do
				local bAng = rng:NextNumber(0, math.pi * 2)
				local bDist = radius * rng:NextNumber(0.05, 0.62)
				local targetD = rng:NextNumber(0.24, 0.52)
				local growDur = rng:NextNumber(0.22, 0.40)

				local spotCF = baseCF * CFrame.new(math.sin(bAng) * bDist, 0.06, -math.cos(bAng) * bDist)
				node.Shell.CFrame = spotCF
				node.Core.CFrame = spotCF * CFrame.new(0, -0.008, 0)
				node.Shell.Transparency = 0.34
				node.Core.Transparency = 0.10
				node.Core.Color = hotPlasma
				node.ShellMesh.Scale = Vector3.new(0.08, 0.04, 0.08)
				node.CoreMesh.Scale = Vector3.new(0.05, 0.03, 0.05)

				local swellInfo = TweenInfo.new(growDur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
				TweenService:Create(node.ShellMesh, swellInfo, { Scale = Vector3.new(targetD, targetD * 0.76, targetD) }):Play()
				TweenService:Create(node.CoreMesh, swellInfo, { Scale = Vector3.new(targetD * 0.66, targetD * 0.52, targetD * 0.66) }):Play()

				task.wait(growDur)
				if not boilingActive or not poolModel.Parent or not node.Shell.Parent then
					break
				end

				node.Core.Color = whiteHot
				node.PopEmitter:Emit(3)
				task.wait(0.04)
				if not node.Shell.Parent then
					break
				end
				node.Shell.Transparency = 1.0
				node.Core.Transparency = 1.0
				task.wait(rng:NextNumber(0.05, 0.14))
			end
		end)
	end

	task.delay(1.75 + extra, function()
		boilingActive = false
		if not poolModel.Parent then
			return
		end
		sizzleEmitter.Enabled = false
		causticBoil.Enabled = false
		fumes.Rate = 5

		for _, node in blisters do
			if node.Shell.Parent then
				node.Shell:Destroy()
			end
			if node.Core.Parent then
				node.Core:Destroy()
			end
		end

		local seepInfo = TweenInfo.new(0.65, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		TweenService:Create(light, seepInfo, { Brightness = 0.0 }):Play()
		for _, rec in liquidRecords do
			if rec.Part.Parent and rec.Mesh.Parent then
				local s = rec.Mesh.Scale
				TweenService:Create(rec.Part, seepInfo, { Transparency = 1.0 }):Play()
				TweenService:Create(rec.Mesh, seepInfo, { Scale = Vector3.new(s.X * 0.94, 0.008, s.Z * 0.94) }):Play()
			end
		end
	end)

	task.delay(2.35 + extra, function()
		if not poolModel.Parent then
			return
		end
		fumes.Enabled = false
		local scarFade = TweenInfo.new(0.60, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, rec in burnScarRecords do
			if rec.Part.Parent then
				TweenService:Create(rec.Part, scarFade, { Transparency = 1.0 }):Play()
			end
		end
	end)

	Debris:AddItem(poolModel, 3.05 + extra)
end

local function detonateAcidGlob(
	proj: AcidProjectile,
	impactPos: Vector3,
	hitNormal: Vector3?,
	hitInstance: Instance?
)
	local hitDynamic = false
	if hitInstance ~= nil and hitInstance ~= Workspace.Terrain then
		if hitInstance:IsA("BasePart") then
			hitDynamic = not hitInstance.Anchored
		else
			hitDynamic = true
		end
	end

	local poolPos = impactPos
	local poolNormal = hitNormal or Vector3.yAxis
	if hitDynamic then
		local groundY = wh.sampleGroundY(impactPos, impactPos.Y - 3.0)
		poolPos = Vector3.new(impactPos.X, groundY, impactPos.Z)
		poolNormal = Vector3.yAxis
	end

	spawnAcidSplashPool(poolPos, poolNormal, proj.Velocity, proj.SplashRadius, proj.BaseColor)

	local bundle = state.RemotesRef
	if bundle then
		bundle.MonsterEvent:FireAllClients("AcidSplash", nil, impactPos)
	end

	for _, player in Players:GetPlayers() do
		local ok, hrp = wh.isValidPlayerTarget(player)
		if ok and hrp and player.Character then
			if (hrp.Position - impactPos).Magnitude <= proj.SplashRadius then
				applyPlayerTrauma(
					player.Character,
					impactPos,
					MELEE_HIT_LIMBS,
					proj.Damage,
					proj.LimbDamage,
					proj.BleedRate,
					8.5,
					false,
					"Spit",
					nil
				)
			end
		end
	end
end

local function stepAcidProjectiles(dt: number, nowClock: number)
	if #state.AcidProjectiles == 0 then
		return
	end
	local excludes: { Instance } = {}
	local mFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if mFolder then
		table.insert(excludes, mFolder)
	end
	local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zFolder then
		table.insert(excludes, zFolder)
	end
	local dFolder = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
	if dFolder then
		table.insert(excludes, dFolder)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	for idx = #state.AcidProjectiles, 1, -1 do
		local proj = state.AcidProjectiles[idx]
		if nowClock >= proj.ExpiresAt or not proj.Model.Parent or not proj.Part.Parent then
			retireAcidProjectile(proj)
			table.remove(state.AcidProjectiles, idx)
			continue
		end

		proj.Velocity += Vector3.new(0, -ACID_GRAVITY * dt, 0)
		local nextPos = proj.Position + proj.Velocity * dt
		local seg = nextPos - proj.Position
		local hit = Workspace:Raycast(proj.Position, seg, params)
		if hit then
			proj.Position = hit.Position
			updateAcidGlobTransform(proj, nowClock)
			detonateAcidGlob(proj, hit.Position, hit.Normal, hit.Instance)
			retireAcidProjectile(proj)
			table.remove(state.AcidProjectiles, idx)
		else
			proj.Position = nextPos
			updateAcidGlobTransform(proj, nowClock)
		end
	end
end


	return {
		setWendigoPose = setWendigoPose,
		setActionPose = setActionPose,
		syncWendigoOverdriveVfx = syncWendigoOverdriveVfx,
		clearSpitChargeVfx = clearSpitChargeVfx,
		startWireTailChargeVfx = startWireTailChargeVfx,
		startSpitChargeVfx = startSpitChargeVfx,
		setTelegraphAttribute = setTelegraphAttribute,
		snapSlotToGround = snapSlotToGround,
		broadcastTelegraphCancel = broadcastTelegraphCancel,
		applyPlayerTrauma = applyPlayerTrauma,
		spawnGroundSlamVfx = spawnGroundSlamVfx,
		spawnWendigoClawArcVfx = spawnWendigoClawArcVfx,
		spawnExhaustBlackoutCloud = spawnExhaustBlackoutCloud,
		spawnWireLashShockVfx = spawnWireLashShockVfx,
		spawnAcidGlob = spawnAcidGlob,
		stepAcidProjectiles = stepAcidProjectiles,
		updateAcidGlobTransform = updateAcidGlobTransform,
		retireAcidProjectile = retireAcidProjectile,
		spawnAcidSplashPool = spawnAcidSplashPool,
	}
end
