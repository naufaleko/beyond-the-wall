--!strict
-- Client-side observer that renders dual-wield offhand models (TwinKatanas) and
-- replicates special weapon hold poses, combat clips, trails, slash waves, and swing SFX for other players.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local WeaponsFolder = script.Parent
local Config = require(WeaponsFolder:WaitForChild('Config'))
local VFX = require(WeaponsFolder:WaitForChild('Vfx'))
local Audio = require(WeaponsFolder:WaitForChild('Audio'))
local AnimData = require(WeaponsFolder:WaitForChild('AnimData'))
local Feel = require(WeaponsFolder:WaitForChild('Feel'))
local OffhandManager = require(WeaponsFolder:WaitForChild('OffhandManager'))
local PoseDriver = require(WeaponsFolder:WaitForChild('PoseDriver'))
local SolarSwing = require(WeaponsFolder:WaitForChild('SolarSwing'))

local RemoteObserver = {}

local SKILL_CLIP: { [string]: string } = {
	solarWave = 'GS_3',
	stormCharge = 'HB_1',
	phaseStep = 'TK_2',
}

local localPlayer = Players.LocalPlayer
local started = false
local recordsByChar: { [Model]: any } = {}
local playerConns: { [Player]: { RBXScriptConnection } } = {}
local globalConns: { RBXScriptConnection } = {}

local function stopRemoteAttack(rec: any, softBlendOut: boolean)
	if softBlendOut and rec.attacking then
		local vel = rec.hrp and rec.hrp.AssemblyLinearVelocity or Vector3.zero
		local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		PoseDriver.beginBlendOut(rec, if flatSpeed > 1.8 then 0.28 else 0.26)
	else
		rec.blendOutActive = false
		rec.overrideWeight = 0
		rec.lowerBodyBlend = 0
		rec.lastAttackLowerBlend = 0
		if rec.character and rec.character.Parent then
			rec.character:SetAttribute('WeaponOverrideWeight', 0)
		end
	end
	rec.attacking = false
	rec.attackKind = nil
	rec.attackSpec = nil
	rec.animClipName = nil
	rec.skillChargeHold = false
	OffhandManager.setTrails(rec, false)
end

local function clearEquipped(rec: any)
	stopRemoteAttack(rec, false)
	OffhandManager.clearOffhand(rec)
	rec.equippedTool = nil
	rec.weaponId = nil
	rec.weaponCfg = nil
	PoseDriver.clearToolPoses(rec)
end

local function applyEquippedTool(rec: any, tool: Tool)
	local wId = tool:GetAttribute('WeaponId')
	if typeof(wId) ~= 'string' or tool:GetAttribute('IsBallisticGun') == true then
		return
	end
	local cfg = Config.weapons[wId]
	if not cfg then
		return
	end
	if rec.equippedTool == tool and rec.weaponId == wId then
		if cfg.isDualWield and not rec.offhandModel then
			OffhandManager.attachOffhand(rec, tool)
		end
		return
	end

	stopRemoteAttack(rec, false)
	rec.equippedTool = tool
	rec.weaponId = wId
	rec.weaponCfg = cfg
	PoseDriver.setupToolPoses(rec, wId)

	if cfg.isDualWield then
		OffhandManager.attachOffhand(rec, tool)
	else
		OffhandManager.clearOffhand(rec)
	end
end

local function scanEquippedTool(rec: any)
	for _, child in rec.character:GetChildren() do
		if child:IsA('Tool') then
			local wId = child:GetAttribute('WeaponId')
			if typeof(wId) == 'string' and Config.weapons[wId] and child:GetAttribute('IsBallisticGun') ~= true then
				applyEquippedTool(rec, child)
				return
			end
		end
	end
	if rec.equippedTool then
		clearEquipped(rec)
	end
end

local function detachCharacter(character: Model)
	local rec = recordsByChar[character]
	if not rec then
		return
	end
	recordsByChar[character] = nil
	rec.destroyed = true
	clearEquipped(rec)
	for _, c in rec.conns do
		c:Disconnect()
	end
	table.clear(rec.conns)
end

local function attachCharacter(player: Player, character: Model): any?
	if player == localPlayer then
		return nil
	end
	local existing = recordsByChar[character]
	if existing then
		return existing
	end

	local hum = character:FindFirstChildOfClass('Humanoid') or character:WaitForChild('Humanoid', 5)
	local hrp = character:FindFirstChild('HumanoidRootPart') or character:WaitForChild('HumanoidRootPart', 5)
	if not hum or not hrp or not character.Parent or not hum:IsA('Humanoid') or not hrp:IsA('BasePart') then
		return nil
	end
	if recordsByChar[character] then
		return recordsByChar[character]
	end

	local rec: any = {
		character = character,
		humanoid = hum,
		hrp = hrp,
		player = player,
		conns = {},
		destroyed = false,

		equippedTool = nil,
		weaponId = nil,
		weaponCfg = nil,
		offhandModel = nil,
		offhandRetryAt = 0,

		attacking = false,
		attackKind = nil,
		attackSpec = nil,
		animClipName = nil,
		animTime = 0,
		animDur = 0,
		attackWindupFired = false,
		attackSwingSfxFired = false,
		attackWaveFired = false,
		diveLanded = false,
		skillChargeHold = false,
		skillStartedAt = 0,

		joints = {},
		lastPose = {},
		blendFromPose = {},
		sampleBuf = {},
		holdBuf = {},
		holdWalkBuf = {},
		holdWalkMask = nil,
		holdWalkAlpha = 0,
		carryIdleClip = nil,
		carryWalkClip = nil,
		carryTime = 0,
		carryWalkTime = 0,
		blendInElapsed = 0,
		blendInDur = 0.10,
		blendOutActive = false,
		blendOutElapsed = 0,
		blendOutDur = 0.22,
		blendOutFromPose = {},
		overrideWeight = 0,
		holdWeight = 0,
		curFullBody = false,
		lastAttackFullBody = false,
		lowerBodyBlend = 0,
		lastAttackLowerBlend = 0,
	}

	recordsByChar[character] = rec
	PoseDriver.collectJoints(rec)

	local function watchTool(child: Instance)
		if not child:IsA('Tool') then
			return
		end
		if child:GetAttribute('WeaponId') ~= nil then
			applyEquippedTool(rec, child)
		else
			local attrConn: RBXScriptConnection? = nil
			attrConn = child:GetAttributeChangedSignal('WeaponId'):Connect(function()
				if attrConn then
					attrConn:Disconnect()
					attrConn = nil
				end
				if not rec.destroyed and child.Parent == character then
					applyEquippedTool(rec, child)
				end
			end)
			table.insert(rec.conns, attrConn)
		end
	end

	table.insert(rec.conns, character.ChildAdded:Connect(watchTool))
	table.insert(rec.conns, character.ChildRemoved:Connect(function(child)
		if child == rec.equippedTool then
			clearEquipped(rec)
			scanEquippedTool(rec)
		end
	end))
	table.insert(rec.conns, character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			detachCharacter(character)
		end
	end))
	table.insert(rec.conns, hum.Died:Connect(function()
		stopRemoteAttack(rec, false)
	end))

	scanEquippedTool(rec)
	return rec
end

local function watchPlayer(player: Player)
	if player == localPlayer or playerConns[player] then
		return
	end
	local conns: { RBXScriptConnection } = {}
	playerConns[player] = conns

	table.insert(conns, player.CharacterAdded:Connect(function(ch)
		task.spawn(attachCharacter, player, ch)
	end))
	table.insert(conns, player.CharacterRemoving:Connect(function(ch)
		detachCharacter(ch)
	end))

	if player.Character then
		task.spawn(attachCharacter, player, player.Character)
	end
end

local function unwatchPlayer(player: Player)
	local conns = playerConns[player]
	if conns then
		for _, c in conns do
			c:Disconnect()
		end
		playerConns[player] = nil
	end
	if player.Character then
		detachCharacter(player.Character)
	end
end

local function handleRemoteAction(srcPlayer: Player, action: string, weaponId: string, arg: number)
	if srcPlayer == localPlayer then
		return
	end
	local cfg = Config.weapons[weaponId]
	if not cfg then
		return
	end
	local ch = srcPlayer.Character
	if not ch or not ch.Parent then
		return
	end
	local rec = recordsByChar[ch] or attachCharacter(srcPlayer, ch)
	if not rec then
		return
	end

	if rec.weaponId ~= weaponId then
		scanEquippedTool(rec)
		if rec.weaponId ~= weaponId then
			rec.weaponId = weaponId
			rec.weaponCfg = cfg
			PoseDriver.setupToolPoses(rec, weaponId)
		end
	end
	if cfg.isDualWield and not rec.offhandModel and rec.equippedTool then
		OffhandManager.attachOffhand(rec, rec.equippedTool)
	end

	if action == 'cancel' then
		stopRemoteAttack(rec, false)
		return
	end

	if action == 'combo' then
		local stepIdx = math.clamp(math.floor(arg + 0.5), 1, #cfg.combos)
		local spec = cfg.combos[stepIdx]
		if not spec then
			return
		end
		local resolvedKey = AnimData.resolve(weaponId, spec.animKey)
		local clip = AnimData.CLIPS[resolvedKey]
		if not clip then
			return
		end
		local isChained = rec.attacking
		rec.attacking = true
		rec.attackKind = 'combo'
		rec.attackSpec = spec
		rec.animClipName = resolvedKey
		rec.animTime = 0
		rec.animDur = spec.dur or clip.dur or clip.duration
		rec.attackWindupFired = false
		rec.attackSwingSfxFired = false
		rec.attackWaveFired = false
		local bIn = if isChained then math.min(0.095, rec.animDur * 0.16) else math.min(0.11, rec.animDur * 0.18)
		PoseDriver.beginBlendIn(rec, bIn, true)
		SolarSwing.start(rec)
		return
	end

	if action == 'slamStart' then
		local sa = Config.sharedAnims.GroundSlam
		local resolvedKey = AnimData.resolve(weaponId, sa.animKey)
		local slamClip = resolvedKey and AnimData.CLIPS[resolvedKey]
		if not slamClip then
			return
		end
		rec.attacking = true
		rec.attackKind = 'slam'
		rec.attackSpec = sa
		rec.animClipName = resolvedKey
		rec.animTime = 0
		rec.animDur = slamClip.dur or sa.dur
		rec.attackSwingSfxFired = false
		PoseDriver.beginBlendIn(rec, 0.11, true)
		Audio.playWindup(rec.hrp.Position, cfg.mass)
		return
	end

	if action == 'diveStart' then
		local da = Config.sharedAnims.AirDive
		local resolvedKey = AnimData.resolve(weaponId, da.animKey)
		local diveClip = resolvedKey and AnimData.CLIPS[resolvedKey]
		if not diveClip then
			return
		end
		rec.attacking = true
		rec.attackKind = 'dive'
		rec.attackSpec = da
		rec.animClipName = resolvedKey
		rec.animTime = 0
		rec.animDur = diveClip.dur or da.dur
		rec.diveLanded = false
		PoseDriver.beginBlendIn(rec, 0.10, true)
		OffhandManager.setTrails(rec, true)
		Audio.playSwing(rec.hrp.Position, 'energy', cfg.mass)
		return
	end

	if action == 'diveLand' then
		if rec.attacking and rec.attackKind == 'dive' and not rec.diveLanded then
			local da = rec.attackSpec or Config.sharedAnims.AirDive
			rec.diveLanded = true
			rec.animTime = da.landStart or 0.29
			OffhandManager.setTrails(rec, false)
		end
		return
	end

	if action == 'skillStart' then
		local sk = cfg.skill
		if not sk then
			return
		end
		local clipKey = SKILL_CLIP[sk.kind]
		local resolvedKey = clipKey and AnimData.resolve(weaponId, clipKey)
		local clip = resolvedKey and AnimData.CLIPS[resolvedKey]
		if not clip then
			return
		end
		rec.attacking = true
		rec.attackKind = 'wskill'
		rec.attackSpec = sk
		rec.animClipName = resolvedKey
		rec.animTime = 0
		rec.animDur = clip.dur or 0.6
		rec.skillChargeHold = (sk.kind == 'solarWave')
		rec.skillStartedAt = os.clock()
		PoseDriver.beginBlendIn(rec, 0.12, true)
		OffhandManager.setTrails(rec, true)
		Audio.playWindup(rec.hrp.Position, cfg.mass)
		return
	end

	if action == 'skillCast' then
		if rec.attacking and rec.attackKind == 'wskill' then
			rec.skillChargeHold = false
			Audio.playSwing(rec.hrp.Position, 'energy', cfg.mass)
		end
	end
end

local function stepRecord(rec: any, dt: number)
	if rec.destroyed or not rec.character.Parent or not rec.hrp.Parent or rec.humanoid.Health <= 0 then
		return
	end

	local stepDt = math.min(dt, 0.05)

	-- Retry offhand attachment if LeftHand streamed in after Tool equip.
	if rec.equippedTool and rec.weaponCfg and rec.weaponCfg.isDualWield and not rec.offhandModel then
		local now = os.clock()
		if now >= rec.offhandRetryAt then
			rec.offhandRetryAt = now + 0.25
			OffhandManager.attachOffhand(rec, rec.equippedTool)
		end
	end

	if rec.attacking and rec.attackSpec and rec.weaponCfg then
		local cfg = rec.weaponCfg
		if rec.attackKind == 'combo' then
			local spec = rec.attackSpec
			local nowP = rec.animTime / math.max(0.05, rec.animDur)
			rec.animTime += stepDt * Feel.swingSpeed(spec, nowP, cfg.mass)
			local p = math.clamp(rec.animTime / math.max(0.05, rec.animDur), 0, 1)

			if spec.windupAt and not rec.attackWindupFired and p >= spec.windupAt then
				rec.attackWindupFired = true
				Audio.playWindup(rec.hrp.Position, cfg.mass)
			end
			local swingAt = spec.swingAt or math.max(0.02, (spec.activeStart or 0.25) - 0.04)
			if not rec.attackSwingSfxFired and p >= swingAt then
				rec.attackSwingSfxFired = true
				Audio.playSwing(rec.hrp.Position, spec.swingBank, cfg.mass)
			end
			local inActive = p >= spec.activeStart and p <= spec.activeEnd
			OffhandManager.setTrails(rec, inActive and not rec.solarActive)
			if not rec.attackWaveFired and p >= (spec.waveAt or spec.activeStart) then
				rec.attackWaveFired = true
				if not rec.solarActive then
					VFX.spawnSlashWave(rec.hrp.CFrame, cfg, spec, 1.0)
				end
			end
			if rec.animTime >= rec.animDur then
				stopRemoteAttack(rec, true)
			end

		elseif rec.attackKind == 'slam' then
			rec.animTime += stepDt
			local p = math.clamp(rec.animTime / math.max(0.05, rec.animDur), 0, 1)
			local sa = rec.attackSpec
			local slamClip = rec.animClipName and AnimData.CLIPS[rec.animClipName]
			local activeStart = (slamClip and slamClip.activeStart) or sa.activeStart
			local swingAt = math.max(0.02, activeStart - 0.04)
			if not rec.attackSwingSfxFired and p >= swingAt then
				rec.attackSwingSfxFired = true
				Audio.playSwing(rec.hrp.Position, 'energy', cfg.mass)
			end
			OffhandManager.setTrails(rec, p >= 0.18 and p <= sa.activeEnd + 0.08)
			if rec.animTime >= rec.animDur then
				stopRemoteAttack(rec, true)
			end

		elseif rec.attackKind == 'dive' then
			local da = rec.attackSpec
			if not rec.diveLanded then
				rec.animTime = math.min(da.holdAt or 0.24, rec.animTime + stepDt)
				if not PoseDriver.isAirborne(rec.humanoid) and rec.animTime >= 0.12 then
					rec.diveLanded = true
					rec.animTime = da.landStart or 0.29
					OffhandManager.setTrails(rec, false)
				end
			else
				rec.animTime += stepDt
				if rec.animTime >= rec.animDur then
					stopRemoteAttack(rec, true)
				end
			end

		elseif rec.attackKind == 'wskill' then
			local sk = rec.attackSpec
			local clip = rec.animClipName and AnimData.CLIPS[rec.animClipName]
			if rec.skillChargeHold and clip then
				local coil = math.max(0, (clip.activeStart or 0.35) - 0.05) * rec.animDur
				rec.animTime += (coil - rec.animTime) * (1 - math.exp(-7 * stepDt))
				if os.clock() - rec.skillStartedAt > (sk.chargeTime or 1.1) + 1.2 then
					stopRemoteAttack(rec, true)
				end
			else
				local rate = if sk.kind == 'solarWave' then 1.25 else 1.0
				rec.animTime += stepDt * rate
				if rec.animTime >= rec.animDur then
					stopRemoteAttack(rec, true)
				end
			end
		end
	end

	-- Apply hold pose, active clip, or blend-out onto AnimationConstraint.Transform.
	if rec.equippedTool or rec.attacking or rec.blendOutActive or rec.holdWeight > 0.01 then
		PoseDriver.applyAnimPose(rec, stepDt)
	end
end

function RemoteObserver.start()
	if started then
		return
	end
	started = true

	-- Connect PreSimulation once at startup so it executes after per-character ActiveRagdollController observers.
	table.insert(globalConns, RunService.PreSimulation:Connect(function(dt)
		for _, rec in recordsByChar do
			stepRecord(rec, dt)
		end
	end))

	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	table.insert(globalConns, Players.PlayerAdded:Connect(watchPlayer))
	table.insert(globalConns, Players.PlayerRemoving:Connect(unwatchPlayer))

	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild('WeaponRemotes', 15)
		if not remotes then
			return
		end
		local actionEv = remotes:WaitForChild('WeaponAction', 10)
		if actionEv and actionEv:IsA('RemoteEvent') then
			table.insert(globalConns, actionEv.OnClientEvent:Connect(handleRemoteAction))
		end
	end)
end

return RemoteObserver
