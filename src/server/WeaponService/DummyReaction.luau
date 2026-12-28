--!strict
-- Server-side stagger/ragdoll impulse reactions and soft-limit simulation for combat dummies.
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local RagdollFolder = ReplicatedStorage:WaitForChild('Shared'):WaitForChild('RagdollController')
local RagdollConfig = require(RagdollFolder:WaitForChild('Config'))
local Rig = require(RagdollFolder:WaitForChild('Rig'))
local SoftLimit = require(RagdollFolder:WaitForChild('SoftLimit'))

local DummyArena = require(script.Parent:WaitForChild('DummyArena'))
local dummies = DummyArena.dummies

local DummyReaction = {}

local function exitDummyRagdoll(rec)
	if not rec.ragdolling then return end
	rec.ragdolling = false
	if rec.conn then
		rec.conn:Disconnect()
		rec.conn = nil
	end
	if rec.saved then
		Rig.exit(rec.saved)
		rec.saved = nil
	end
	if rec.rootAc and rec.rootAc.Parent then
		rec.rootAc.Transform = CFrame.identity
	end
	if rec.hum and rec.hum.Parent and rec.hum.Health > 0 then
		rec.hum.PlatformStand = false
		rec.hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		if rec.hrp and rec.hrp.Parent then
			local look = Vector3.new(-22, rec.spec.pos.Y, -10)
			rec.model:PivotTo(CFrame.lookAt(rec.spec.pos, look))
			rec.hrp.AssemblyLinearVelocity = Vector3.zero
			rec.hrp.AssemblyAngularVelocity = Vector3.zero
		end
	end
	rec.model:SetAttribute('RagdollState', nil)
end

local function triggerDummyReaction(model, impulseVec, dur, isFullRagdoll)
	local rec = dummies[model]
	if not rec or not rec.hrp or not rec.hrp.Parent then return end
	if #rec.joints < 10 then
		rec.joints, rec.rootAc = Rig.collect(model)
	end

	-- Apply physical momentum transfer straight to HumanoidRootPart & torso.
	local ut = model:FindFirstChild('UpperTorso')
	rec.recoverAt = math.max(rec.recoverAt, os.clock() + (dur or 2.2))
	if not isFullRagdoll then
		rec.hrp.AssemblyLinearVelocity = rec.hrp.AssemblyLinearVelocity * 0.25 + impulseVec
		if ut and ut:IsA('BasePart') then
			ut.AssemblyLinearVelocity = ut.AssemblyLinearVelocity * 0.2 + impulseVec * 1.15
			ut.AssemblyAngularVelocity += Vector3.new((math.random() - 0.5) * 12, (math.random() - 0.5) * 8, (math.random() - 0.5) * 12)
		end
		model:SetAttribute('RagdollState', 'Stagger')
		if not rec.ragdolling then
			task.delay(dur or 0.9, function()
				if not rec.ragdolling and os.clock() >= rec.recoverAt - 0.05 then
					model:SetAttribute('RagdollState', nil)
				end
			end)
		end
		return
	end

	if rec.ragdolling then
		rec.hrp.AssemblyLinearVelocity = impulseVec
		if ut and ut:IsA('BasePart') then ut.AssemblyLinearVelocity = impulseVec * 1.15 end
		return
	end
	rec.ragdolling = true
	model:SetAttribute('RagdollState', 'Impact')
	rec.hum.PlatformStand = true
	rec.hum:ChangeState(Enum.HumanoidStateType.Physics)
	rec.saved = Rig.enter(model, rec.joints, rec.rootAc)
	rec.hrp.AssemblyLinearVelocity = impulseVec
	if ut and ut:IsA('BasePart') then
		ut.AssemblyLinearVelocity = impulseVec * 1.18
		ut.AssemblyAngularVelocity += Vector3.new((math.random() - 0.5) * 16, (math.random() - 0.5) * 10, (math.random() - 0.5) * 16)
	end
	task.defer(function()
		if rec.hrp and rec.hrp.Parent and rec.ragdolling then
			rec.hrp.AssemblyLinearVelocity = impulseVec
		end
		if ut and ut.Parent and rec.ragdolling then
			ut.AssemblyLinearVelocity = impulseVec * 1.18
		end
	end)
	for _, j in rec.joints do
		j.smoothTorque = RagdollConfig.curve.minTorque
	end

	local c = RagdollConfig.curve
	rec.conn = RunService.PreSimulation:Connect(function(dt)
		if not model.Parent or rec.hum.Health <= 0 then
			if rec.conn then rec.conn:Disconnect(); rec.conn = nil end
			return
		end
		if os.clock() >= rec.recoverAt then
			exitDummyRagdoll(rec)
			return
		end
		local stepDt = math.min(dt, 0.05)
		for _, j in rec.joints do
			if not j.ac.Parent or not j.att0.Parent or not j.att1.Parent then continue end
			j.ac.Transform = j.nbp
			local rel = j.att0.WorldCFrame:ToObjectSpace(j.att1.WorldCFrame)
			local swing, twist = SoftLimit.decompose(rel)
			local x = SoftLimit.deviation(swing, twist, j.limits)
			local soft = SoftLimit.torque(x, c.k * j.scale, c.tauMax * j.scale, c.maxX)
			local target = c.minTorque + soft + (RagdollConfig.muscleStrength[j.baseName] or 20) * 0.25
			local cur = j.smoothTorque or c.minTorque
			local rate = if target > cur then c.attackRate else c.releaseRate
			cur += (target - cur) * (1 - math.exp(-rate * stepDt))
			j.smoothTorque = cur
			j.ac.MaxTorque = cur
		end
	end)
end

DummyReaction.exitDummyRagdoll = exitDummyRagdoll
DummyReaction.triggerDummyReaction = triggerDummyReaction

return DummyReaction
