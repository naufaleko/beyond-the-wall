--!strict
-- Thin orchestrator for modular Horizon weapon combat (ControllerModules.*).
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')

local WeaponsFolder = script
local Config = require(WeaponsFolder.Config)
local Audio = require(WeaponsFolder.Audio)
local AnimBridge = require(WeaponsFolder.AnimBridge)

local OffhandManager = require(script:WaitForChild('OffhandManager'))
local PoseDriver = require(script:WaitForChild('PoseDriver'))
local AttackRunner = require(script:WaitForChild('AttackRunner'))
local WeaponSkills = require(script:WaitForChild('WeaponSkills'))

local WeaponController = {}
WeaponController.__index = WeaponController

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

local function getRemotes()
	local f = ReplicatedStorage:WaitForChild('WeaponRemotes', 10)
	if not f then return nil, nil, nil end
	return f:WaitForChild('WeaponHit', 5), f:WaitForChild('WeaponSlam', 5), f:WaitForChild('WeaponVFXBroadcast', 5)
end

function WeaponController.new(character)
	local self = setmetatable({}, WeaponController)
	self.character = character
	self.humanoid = character:WaitForChild('Humanoid')
	self.hrp = character:WaitForChild('HumanoidRootPart')
	self.player = Players.LocalPlayer

	self.conns = {}
	self.toolConns = {}
	self.equippedTool = nil
	self.weaponId = nil
	self.weaponCfg = nil
	self.offhandModel = nil

	self.comboStep = 0
	self.comboResetAt = 0
	self.bufferedCombo = false
	self.attacking = false
	self.attackKind = nil -- 'combo' | 'slam' | 'dive'
	self.attackSpec = nil
	self.animClipName = nil
	self.animTime = 0
	self.animDur = 0
	self.attackWindupFired = false
	self.attackSwingSfxFired = false
	self.attackWaveFired = false
	self.attackJumpFired = false
	self.attackImpactFired = false
	self.diveLanded = false
	self.diveStartY = 0
	self.divePeakY = 0
	self.hitTargets = {}
	self.hitstopUntil = 0
	self.slamCooldownEnd = 0
	self.equipGraceUntil = 0
	self.prevBlade = nil
	self.prevOffBlade = nil
	self.destroyed = false

	-- Animation blending state (smooth pose-to-pose transitions with zero snapping).
	self.joints = {}
	self.lastPose = {}
	self.blendFromPose = {}
	self.sampleBuf = {}
	self.holdBuf = {}
	self.holdWalkBuf = {}
	self.holdWalkMask = nil
	self.holdWalkAlpha = 0
	self.carryIdleClip = nil
	self.carryWalkClip = nil
	self.carryTime = 0
	self.carryWalkTime = 0
	self.blendInElapsed = 0
	self.blendInDur = 0.10
	self.blendOutActive = false
	self.blendOutElapsed = 0
	self.blendOutDur = 0.22
	self.blendOutFromPose = {}
	self.overrideWeight = 0
	self.holdWeight = 0
	self.curFullBody = false
	self.lastAttackFullBody = false
	self.lowerBodyBlend = 0
	self.lastAttackLowerBlend = 0
	self.turnTargetDir = nil
	self.turnBlendActive = false

	PoseDriver.collectJoints(self)

	-- Short damped impulse actuator for authentic attack lunge & air-dive plunge.
	local rootAtt = self.hrp:FindFirstChild('RootRigAttachment')
	self.lungeLV = nil
	if rootAtt then
		local lv = Instance.new('LinearVelocity')
		lv.Name = 'WeaponLungeVelocity'
		lv.Attachment0 = rootAtt
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.xAxis
		lv.SecondaryTangentAxis = Vector3.zAxis
		lv.MaxForce = 60000
		lv.PlaneVelocity = Vector2.zero
		lv.Enabled = false
		lv.Parent = self.hrp
		self.lungeLV = lv
	end
	self.lungeDir = Vector3.zero
	self.lungeSpeed = 0

	self.hitRemote, self.slamRemote, self.vfxRemote = getRemotes()
	local remoteFolder = ReplicatedStorage:WaitForChild('WeaponRemotes', 10)
	self.skillRemote = remoteFolder and remoteFolder:WaitForChild('WeaponSkill', 5)
	self.actionRemote = remoteFolder and remoteFolder:WaitForChild('WeaponAction', 5)
	self.inputCtx = nil
	local inputs = ReplicatedStorage:FindFirstChild('Inputs')
	if inputs then
		self.inputCtx = inputs:FindFirstChild('WeaponContext')
	end

	self.bridgeFn = function(dt)
		PoseDriver.applyAnimPose(self, dt)
	end
	AnimBridge.register(character, self.bridgeFn)
	character:SetAttribute('WeaponOverrideWeight', 0)

	self:bindEvents()
	return self
end

function WeaponController:onToolEquipped(tool)
	local wId = tool:GetAttribute('WeaponId')
	local cfg = wId and Config.weapons[wId]
	if not cfg then return end
	if self.equippedTool == tool then return end

	AttackRunner.cancelAttack(self)
	self.equippedTool = tool
	self.weaponId = wId
	self.weaponCfg = cfg
	self.comboStep = 0
	self.comboResetAt = 0
	self.equipGraceUntil = os.clock() + 0.08

	PoseDriver.setupToolPoses(self, wId)

	if cfg.isDualWield then
		OffhandManager.attachOffhand(self, tool)
	else
		OffhandManager.clearOffhand(self)
	end

	if self.inputCtx then self.inputCtx.Enabled = true end
	self.character:SetAttribute('EquippedWeapon', wId)
	self.character:SetAttribute('WeaponComboStep', 0)
	-- Each weapon keeps its own E cooldown, so swapping does not reset it.
	self.slamCooldownEnd = (self.skillReady and self.skillReady[wId]) or 0
	self.character:SetAttribute('WeaponSlamReadyAt', self.slamCooldownEnd)
	Audio.playEquip(self.hrp.Position)
end

function WeaponController:onToolUnequipped(tool)
	if self.equippedTool ~= tool then return end
	AttackRunner.cancelAttack(self)
	OffhandManager.clearOffhand(self)
	self.equippedTool = nil
	self.weaponId = nil
	self.weaponCfg = nil
	PoseDriver.clearToolPoses(self)
	if self.inputCtx then self.inputCtx.Enabled = false end
	self.character:SetAttribute('EquippedWeapon', nil)
	self.character:SetAttribute('WeaponComboStep', 0)
end

function WeaponController:tryPrimaryAttack()
	AttackRunner.tryPrimaryAttack(self)
end

function WeaponController:tryGroundSlam()
	AttackRunner.tryGroundSlam(self)
end

function WeaponController:faceCamera()
	local dir = AttackRunner.getFaceDirection(self)
	AttackRunner.alignFacingToDir(self, dir)
	return dir
end


function WeaponController:step(dt)
	if self.destroyed or not self.character.Parent or self.humanoid.Health <= 0 then return end
	local stepDt = math.min(dt, 0.05)
	if isRagdollBlocked(self.character) then
		if self.attacking then AttackRunner.cancelAttack(self) end
		return
	end
	AttackRunner.step(self, stepDt)
end

function WeaponController:hookTool(tool)
	if not tool:IsA('Tool') or self.toolConns[tool] then return end
	if not tool:GetAttribute('WeaponId') or tool:GetAttribute('IsBallisticGun') == true then return end
	local conns = {}
	table.insert(conns, tool.Equipped:Connect(function()
		self:onToolEquipped(tool)
	end))
	table.insert(conns, tool.Unequipped:Connect(function()
		self:onToolUnequipped(tool)
	end))
	self.toolConns[tool] = conns
	if tool.Parent == self.character then
		self:onToolEquipped(tool)
	end
end

function WeaponController:bindEvents()
	table.insert(self.conns, self.character.ChildAdded:Connect(function(ch)
		self:hookTool(ch)
	end))
	local bp = self.player and self.player:FindFirstChildOfClass('Backpack')
	if bp then
		table.insert(self.conns, bp.ChildAdded:Connect(function(ch)
			self:hookTool(ch)
		end))
		for _, ch in bp:GetChildren() do
			self:hookTool(ch)
		end
	end
	for _, ch in self.character:GetChildren() do
		self:hookTool(ch)
	end

	if self.inputCtx then
		local atk = self.inputCtx:FindFirstChild('PrimaryAttack')
		if atk and atk:IsA('InputAction') then
			table.insert(self.conns, atk.Pressed:Connect(function()
				if UserInputService:GetFocusedTextBox() then return end
				self:tryPrimaryAttack()
			end))
		end
		local slm = self.inputCtx:FindFirstChild('GroundSlam')
		if slm and slm:IsA('InputAction') then
			-- Rebind special weapon skill off E so it never collides with E interact/use prompts.
			local hasSkillKey = false
			for _, child in slm:GetChildren() do
				if child:IsA('InputBinding') then
					if child.KeyCode == Enum.KeyCode.E then
						child.KeyCode = Enum.KeyCode.V
						hasSkillKey = true
					elseif child.KeyCode == Enum.KeyCode.V then
						hasSkillKey = true
					end
				end
			end
			if not hasSkillKey then
				local vBind = Instance.new('InputBinding')
				vBind.Name = 'KeyboardSkillV'
				vBind.KeyCode = Enum.KeyCode.V
				vBind.Parent = slm
			end
			table.insert(self.conns, slm.Pressed:Connect(function()
				if UserInputService:GetFocusedTextBox() then return end
				self:tryGroundSlam()
			end))
			table.insert(self.conns, slm.Released:Connect(function()
				WeaponSkills.release(self)
			end))
		end
	end

	-- Bridge mobile touch controls (MobileControlsClient) into special melee attack and skill actions.
	if self.player then
		local existing = self.player:FindFirstChild('ShdSpecialWeaponInput')
		local bridge: BindableEvent
		if existing and existing:IsA('BindableEvent') then
			bridge = existing
		else
			local created = Instance.new('BindableEvent')
			created.Name = 'ShdSpecialWeaponInput'
			created.Parent = self.player
			bridge = created
		end
		table.insert(self.conns, bridge.Event:Connect(function(action: string)
			if self.destroyed or not self.equippedTool then return end
			if action == 'PrimaryAttack' then
				self:tryPrimaryAttack()
			elseif action == 'SkillPress' then
				self:tryGroundSlam()
			elseif action == 'SkillRelease' then
				WeaponSkills.release(self)
			end
		end))
	end

	table.insert(self.conns, RunService.PreSimulation:Connect(function(dt)
		self:step(dt)
	end))
end

function WeaponController:destroy()
	self.destroyed = true
	AnimBridge.unregister(self.character, self.bridgeFn)
	self.character:SetAttribute('WeaponOverrideWeight', 0)
	AttackRunner.cancelAttack(self)
	OffhandManager.clearOffhand(self)
	if self.inputCtx then self.inputCtx.Enabled = false end
	if self.lungeLV then self.lungeLV:Destroy(); self.lungeLV = nil end
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for _, list in self.toolConns do
		for _, c in list do c:Disconnect() end
	end
	table.clear(self.toolConns)
end

return WeaponController

