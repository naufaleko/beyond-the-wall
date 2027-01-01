--!strict
-- Edit-mode test: runs the real ClipMixer and RetargetSolver at a fixed 60 Hz on a spawned R15 rig and
-- measures how far grounded feet travel during a stop. Paste into the command bar or execute_luau.
-- Needs workspace._ALS_STOP_TEST.StopRig with its HumanoidRootPart anchored on a floor at Y = 2000.
-- Set its Humanoid.HipHeight to the value seen in Play: a rig made in Edit has about 0, which breaks every number.
local DT = 1 / 60
local CASES = _G.ALS_STOP_CASES or {
	{ name = 'sprint', speed = 22, clip = 'Sprint_Fwd', decel = 5.6 },
	{ name = 'run', speed = 15.5, clip = 'Run_Fwd', decel = 5.6 },
	{ name = 'walk', speed = 9.5, clip = 'Walk_Fwd', decel = 18 },
}
local PHASES = 6
local CONTACT = 0.10

local folder = workspace:WaitForChild('_ALS_STOP_TEST')
local rig = folder:WaitForChild('StopRig')
local hrp = rig.HumanoidRootPart
local hum = rig.Humanoid
local animator = hum:FindFirstChildOfClass('Animator')

local mods = Instance.new('Folder')
mods.Name = 'Mods'
mods.Parent = folder
local shared = game.ReplicatedStorage.Shared
local als = shared.AlsController:Clone()
als.Parent = mods
for _, name in { 'ProceduralFootIK', 'RagdollConfig', 'WeaponAnimations' } do
	local m = shared:FindFirstChild(name)
	if m then m:Clone().Parent = mods end
end
local Config = require(als.Config)
local AnimationRig = require(als.AnimationRig)
local ClipMixer = require(als.ClipMixer)
local MotionMatcher = require(als.MotionMatcher)
local ProceduralGait = require(als.ProceduralGait)

local function step(cf, ac)
	return cf * ac.Attachment0.CFrame * ac.Transform * ac.Attachment1.CFrame:Inverse()
end
local function feet()
	local lt = step(hrp.CFrame, rig.LowerTorso.Root)
	local out = {}
	for _, s in { 'Left', 'Right' } do
		local ul = step(lt, rig[s .. 'UpperLeg'][s .. 'Hip'])
		local ll = step(ul, rig[s .. 'LowerLeg'][s .. 'Knee'])
		out[s] = step(ll, rig[s .. 'Foot'][s .. 'Ankle'])
	end
	return out, lt
end

local baseY = 2000 + hum.HipHeight + hrp.Size.Y / 2
local results = {}
for _, case in CASES do
	local sumSlide, worstSlide, worstJump, worstEnd, maxSteps = 0, 0, 0, 0, 0
	local worstLean = 0
	local detail = {}
	for phase = 0, PHASES - 1 do
		for _, t in animator:GetPlayingAnimationTracks() do t:Stop(0) end
		local pos = Vector3.new(0, baseY, 60)
		hrp.CFrame = CFrame.new(pos)
		local self = {
			character = rig, humanoid = hum, root = hrp, animator = animator,
			tracks = {}, weights = {}, joints = {}, lastOffsets = {}, lastWritten = {}, avatarIds = {},
			smoothedAccel = Vector3.zero, smoothedYawRate = 0, leanPitch = 0, bankRoll = 0, slopePitch = 0, slopeGrade = 0,
			warpYaw = 0, aimYaw = 0, aimPitch = 0, pelvisDrop = 0, curWalkSpeed = case.speed,
			sprinting = case.speed > 12, crouching = false, prone = false, turnActive = false,
			useMotionMatching = true, useProceduralGait = true, fullRetarget = true, useCameraLock = false,
			braking = false, brakeDecelRate = case.decel, brakeForceStopPlant = false,
			mmTargetClip = 'Idle', mmFadeRate = 12,
		}
		AnimationRig.collectJoints(self)
		AnimationRig.loadTracks(self)
		local t0 = os.clock()
		while os.clock() - t0 < 8 do
			local ready = true
			for _, t in self.tracks do if t.Length == 0 then ready = false end end
			if ready then break end
			task.wait(0.1)
		end
		self.mm = MotionMatcher.new(rig, Config.motionMatching)
		self.gait = ProceduralGait.new(rig, Config.proceduralGait)

		local dir = Vector3.new(0, 0, -1)
		local speed = case.speed
		local prev, prevDelta
		local slide, jump, steps = 0, 0, 0
		local wasDown = { Left = true, Right = true }
		local clock = os.clock()
		local runFrames = 50 + phase * 5
		local trace = {}
		local brakePos
		for i = 1, runFrames + 90 do
			while os.clock() < clock + DT do end
			clock = os.clock()
			local running = i <= runFrames
			if i == runFrames + 1 then
				self.braking = true
				self.brakeForceStopPlant = case.speed >= 12
				self.sprinting = false
				brakePos = pos
				self.mm.lastSearch = -10
			end
			if self.braking then
				speed *= math.exp(-case.decel * DT)
				if speed <= 0.7 then speed = 0 self.braking = false self.brakeForceStopPlant = false end
			end
			pos += dir * speed * DT
			hrp.CFrame = CFrame.new(pos)
			animator:StepAnimations(DT)
			local vel = dir * speed
			ClipMixer.updateAndApply(self, DT, false, running, speed, vel, vel, if running then dir else Vector3.zero, 1 - math.exp(-10 * DT), 0, false)
			local f = feet()
			if prev and not running then
				for s, cf in f do
					local d = cf.Position - prev[s].Position
					local flat = Vector3.new(d.X, 0, d.Z).Magnitude
					local lift = cf.Position.Y - rig[s .. 'Foot'].Size.Y / 2 - 2000
					local down = lift < CONTACT
					if down and wasDown[s] then slide += flat end
					if down and not wasDown[s] then steps += 1 end
					wasDown[s] = down
					local change = (d - prevDelta[s]).Magnitude
					if change > jump then jump = change end
				end
			end
			if phase == 0 and not running and (i - runFrames) % 3 == 1 and i - runFrames < 60 then
				table.insert(trace, string.format('%d %s b%.2f L%.2f/%.2f R%.2f/%.2f', i - runFrames, self.mmTargetClip, brakePos.Z - pos.Z,
					brakePos.Z - f.Left.Position.Z, f.Left.Position.Y - 2000, brakePos.Z - f.Right.Position.Z, f.Right.Position.Y - 2000))
			end
			prevDelta = { Left = Vector3.zero, Right = Vector3.zero }
			if prev then
				for s, cf in f do prevDelta[s] = cf.Position - prev[s].Position end
			end
			prev = f
			wasDown.Left = f.Left.Position.Y - rig.LeftFoot.Size.Y / 2 - 2000 < CONTACT
			wasDown.Right = f.Right.Position.Y - rig.RightFoot.Size.Y / 2 - 2000 < CONTACT
		end
		local stagger = math.abs(prev.Left.Position.Z - prev.Right.Position.Z)
		-- Both feet ahead of or behind the pelvis means the legs slant the same way at rest
		local _, pelvis = feet()
		worstLean = math.max(worstLean, math.abs((prev.Left.Position.Z + prev.Right.Position.Z) / 2 - pelvis.Position.Z))
		sumSlide += slide
		worstSlide = math.max(worstSlide, slide)
		worstJump = math.max(worstJump, jump)
		worstEnd = math.max(worstEnd, stagger)
		maxSteps = math.max(maxSteps, steps)
		table.insert(detail, string.format('%.2f(%d)', slide, steps))
		if phase == 0 then results[case.name .. '_trace'] = trace end
		self.gait:destroy()
		for _, t in self.tracks do t:Stop(0) t:Destroy() end
		task.wait()
	end
	results[case.name] = string.format('avg slide %.2f, worst %.2f, worst velocity jump/frame %.2f, end stagger %.2f, end lean %.2f, per phase slide(steps): %s',
		sumSlide / PHASES, worstSlide, worstJump, worstEnd, worstLean, table.concat(detail, ' '))
end
mods:Destroy()
return results
