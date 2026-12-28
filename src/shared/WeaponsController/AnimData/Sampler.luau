--!strict
--!nonstrict
-- Easing, variant resolution, 60 FPS frame loader, and R15 CFrame pose sampler for AnimData.
local Sampler = {}

local function ease(name, t)
	if name == "antic" then return t * t * (2.6 * t - 1.6)
	elseif name == "snap" then return 1 - (1 - t) ^ 3.2
	elseif name == "in" then return t ^ 3
	elseif name == "out" then return 1 - (1 - t) ^ 2.6
	elseif name == "smooth" then return t * t * (3 - 2 * t) end
	return t
end

function Sampler.attach(AnimData)
	function AnimData.resolve(weaponId, name)
		local v = AnimData.VARIANTS[weaponId]
		return v and v[name] or name
	end

	function AnimData.addFrames(module)
		for name, frames in module do
			local clip = if frames.base then table.clone(AnimData.CLIPS[frames.base]) else {}
			clip.frames = frames
			if frames.dur then clip.dur = frames.dur end
			if frames.set then
				for key, value in frames.set do clip[key] = value end
			end
			AnimData.CLIPS[name] = clip
		end
	end

	-- p = 0..1 dari durasi clip. Hasil: tabel pose (derajat / stud)
	function AnimData.sample(clipName, p)
		local clip = AnimData.CLIPS[clipName]
		if not clip then return nil end
		local keys = clip.keys
		local t = math.clamp(p, 0, 1) * clip.dur
		local frames = clip.frames
		if frames then
			local nFrames = #frames.v
			if nFrames == 0 then return {} end
			if nFrames == 1 then
				local single = {}
				for n, k in frames.k do single[k] = frames.v[1][n] end
				if clip.gripComp then single._gripComp = clip.gripComp end
				return single
			end
			local j = math.clamp(math.floor(t * 60) + 1, 1, nFrames - 1)
			local t0, t1 = (j - 1) / 60, math.min(j / 60, clip.dur)
			local span = t1 - t0
			local w = if span > 1e-6 then math.clamp((t - t0) / span, 0, 1) else 0
			local out = {}
			for n, k in frames.k do
				local x = frames.v[j][n]
				local d = frames.v[j + 1][n] - x
				if k == "RootYaw" or k == "RootPitch" or k == "RootRoll" then
					d = (d + 180) % 360 - 180
				end
				out[k] = x + d * w
			end
			-- Quaternion slerp for Root avoids Euler gimbal wobble and +-180 deg flip snaps.
			local r0p, r0y, r0r = 0, 0, 0
			local r1p, r1y, r1r = 0, 0, 0
			for n, k in frames.k do
				if k == "RootPitch" then r0p, r1p = frames.v[j][n], frames.v[j + 1][n]
				elseif k == "RootYaw" then r0y, r1y = frames.v[j][n], frames.v[j + 1][n]
				elseif k == "RootRoll" then r0r, r1r = frames.v[j][n], frames.v[j + 1][n] end
			end
			local q0 = CFrame.Angles(math.rad(r0p), math.rad(r0y), math.rad(r0r))
			local q1 = CFrame.Angles(math.rad(r1p), math.rad(r1y), math.rad(r1r))
			out._rootRotCF = q0:Lerp(q1, w)
			if clip.gripComp then out._gripComp = clip.gripComp end
			return out
		end
		local i = 1
		while i < #keys - 1 and t >= keys[i + 1].t do i += 1 end
		local a, b = keys[i], keys[i + 1]
		local span = b.t - a.t
		local u = if span > 1e-6 then ease(AnimData.EASE_ON == "outgoing" and a.ease or b.ease, math.clamp((t - a.t) / span, 0, 1)) else 0
		local pose = {}
		for _, src in { a.pose, b.pose } do
			for k in src do
				local x, y = a.pose[k] or 0, b.pose[k] or 0
				pose[k] = x + (y - x) * u
			end
		end
		for _, k in { "RElbow", "LElbow" } do if pose[k] then pose[k] = math.max(pose[k], 3) end end
		for _, k in { "RKnee", "LKnee" } do if pose[k] then pose[k] = math.min(pose[k], -2) end end
		return pose
	end

	-- Pose -> CFrame untuk AnimationConstraint.Transform (15 joint)
	function AnimData.poseToTransforms(pose, outTable)
		local function g(k) return math.rad(pose[k] or 0) end
		local function xyz(n) return CFrame.Angles(g(n .. "Pitch"), g(n .. "Yaw"), g(n .. "Roll")) end
		local function shoulder(n)
			return CFrame.Angles(0, g(n .. "Yaw"), 0) * CFrame.Angles(0, 0, g(n .. "Roll")) * CFrame.Angles(g(n .. "Pitch"), 0, 0)
		end
		local out = outTable or {}
		local rootRot = pose._rootRotCF or xyz("Root")
		out.Root = CFrame.new(pose.RootX or 0, pose.RootY or 0, pose.RootZ or 0) * rootRot
		out.Waist = xyz("Waist")
		out.Neck = xyz("Neck")
		local gc = pose._gripComp
		for side, s in { Right = "R", Left = "L" } do
			out[side .. "Shoulder"] = shoulder(s .. "Sh")
			out[side .. "Elbow"] = CFrame.Angles(g(s .. "Elbow"), 0, 0)
			local wr = xyz(s .. "Wrist")
			out[side .. "Wrist"] = if gc then wr * gc else wr
			out[side .. "Hip"] = xyz(s .. "Hip")
			out[side .. "Knee"] = CFrame.Angles(g(s .. "Knee"), 0, 0)
			out[side .. "Ankle"] = xyz(s .. "Ankle")
		end
		return out
	end

	function AnimData.sampleClip(clipName, timeSec, outTable, weapon)
		local resolved = if AnimData.CLIPS[clipName] then clipName else AnimData.resolve(weapon, clipName)
		local clip = AnimData.CLIPS[resolved]
		if not clip then return outTable or {} end
		local dur = math.max(clip.dur or 0, 1e-4)
		local p = math.clamp((timeSec or 0) / dur, 0, 1)
		local pose = AnimData.sample(resolved, p)
		if not pose then return outTable or {} end
		return AnimData.poseToTransforms(pose, outTable)
	end
end

return Sampler
