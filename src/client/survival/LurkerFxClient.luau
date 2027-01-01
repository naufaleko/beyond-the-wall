--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

export type LurkerFxClient = {
	Destroy: (self: LurkerFxClient) -> (),
}

type Wave = {
	Origin: Vector3,
	Dir: Vector3,
	HalfAngle: number,
	Range: number,
	Duration: number,
	StartAt: number,
	Hug: boolean,
	Segments: { Part },
	GroundY: { number },
	NextSampleAt: number,
}

local KIT = MonsterConfig.LurkerKit
local RING_SEGMENTS = 40
local CONE_SEGMENTS = 9
local CONE_WAVES = 4
local GROUND_SAMPLE_SEC = 0.08
local COLOR_SONAR = Color3.fromRGB(255, 205, 90)
local COLOR_SCREAM = Color3.fromRGB(214, 226, 206)

local LurkerFxClient = {}

function LurkerFxClient.new(remotes: SurvivalTypes.SurvivalRemoteBundle): LurkerFxClient
	local folder = Instance.new("Folder")
	folder.Name = "LurkerWaveFx"
	folder.Parent = Workspace
	local waves: { Wave } = {}

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true

	local function refreshFilter()
		local excludes: { Instance } = { folder }
		for _, name in { MonsterConfig.FolderName, MonsterConfig.DropFolderName, "MonsterTelegraphFx" } do
			local found = Workspace:FindFirstChild(name)
			if found then
				table.insert(excludes, found)
			end
		end
		params.FilterDescendantsInstances = excludes
	end

	local function addWave(origin: Vector3, dir: Vector3, halfAngle: number, range: number, duration: number, delaySec: number, hug: boolean, color: Color3)
		local count = if hug then RING_SEGMENTS else CONE_SEGMENTS
		local segments: { Part } = table.create(count)
		for _ = 1, count do
			local part = Instance.new("Part")
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = Enum.Material.Neon
			part.Color = color
			part.Transparency = 1.0
			part.Size = Vector3.new(0.1, 0.05, 0.1)
			part.Parent = folder
			table.insert(segments, part)
		end
		table.insert(waves, {
			Origin = origin,
			Dir = dir,
			HalfAngle = halfAngle,
			Range = range,
			Duration = duration,
			StartAt = os.clock() + delaySec,
			Hug = hug,
			Segments = segments,
			GroundY = table.create(count, origin.Y),
			NextSampleAt = 0.0,
		})
	end

	local function stepWave(wave: Wave, now: number): boolean
		local frac = (now - wave.StartAt) / wave.Duration
		if frac < 0.0 then
			return true
		elseif frac >= 1.0 then
			return false
		end
		local count = #wave.Segments
		local radius = math.max(0.6, wave.Range * frac)
		local step = wave.HalfAngle * 2.0 / count
		local base = math.atan2(-wave.Dir.X, -wave.Dir.Z)
		local sample = wave.Hug and now >= wave.NextSampleAt
		if sample then
			wave.NextSampleAt = now + GROUND_SAMPLE_SEC
		end
		local fade = 1.0 - math.sin(math.pi * math.clamp(frac * 0.9 + 0.1, 0.0, 1.0))
		for i, part in wave.Segments do
			local yaw = base - wave.HalfAngle + step * (i - 0.5)
			local out = Vector3.new(-math.sin(yaw), 0.0, -math.cos(yaw))
			local pos = wave.Origin + out * radius
			if wave.Hug then
				if sample then
					local hit = Workspace:Raycast(pos + Vector3.new(0, 7, 0), Vector3.new(0, -18, 0), params)
					wave.GroundY[i] = if hit then hit.Position.Y else wave.Origin.Y
				end
				pos = Vector3.new(pos.X, wave.GroundY[i] + 0.12, pos.Z)
			end
			local length = 2.0 * radius * math.tan(step * 0.5)
			part.Size = if wave.Hug then Vector3.new(length, 0.05, 0.14) else Vector3.new(length, 0.06 + 0.5 * frac, 0.05)
			part.CFrame = CFrame.lookAt(pos, pos + out)
			part.Transparency = math.clamp((if wave.Hug then 0.45 else 0.72) + 0.55 * fade, 0.0, 1.0)
		end
		return true
	end

	local eventConn = remotes.MonsterEvent.OnClientEvent:Connect(function(kind: unknown, a1: unknown, a2: unknown, a3: unknown)
		if typeof(kind) ~= "string" or typeof(a2) ~= "Vector3" or typeof(a1) ~= "Instance" or not a1:IsA("Model") then
			return
		end
		local head = a1:FindFirstChild("Head")
		local anchor = if head and head:IsA("BasePart") then head else nil
		local species = if typeof(a3) == "string" then a3 else "RukoLurker"
		if kind == "LurkerSonarWindup" then
			SwordAudioClient.PlayMonsterSonar(a2, species, anchor)
		elseif kind == "LurkerSonarPulse" then
			refreshFilter()
			addWave(a2, Vector3.new(0, 0, -1), math.pi, KIT.Sonar.RangeStuds, KIT.Sonar.RangeStuds / KIT.Sonar.WaveSpeed, 0.0, true, COLOR_SONAR)
		elseif kind == "LurkerScream" then
			local from = if anchor then anchor.Position else a2
			local root = a1.PrimaryPart
			local look = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
			local flat = Vector3.new(look.X, 0, look.Z)
			local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
			for i = 1, CONE_WAVES do
				addWave(from, dir, math.acos(KIT.Scream.ConeDot), KIT.Scream.RangeStuds, 0.42, (i - 1) * KIT.Scream.VoiceSec / CONE_WAVES, false, COLOR_SCREAM)
			end
		end
	end)

	local renderConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for i = #waves, 1, -1 do
			if not stepWave(waves[i], now) then
				for _, part in waves[i].Segments do
					part:Destroy()
				end
				table.remove(waves, i)
			end
		end
	end)

	return {
		Destroy = function(_self: LurkerFxClient)
			eventConn:Disconnect()
			renderConn:Disconnect()
			table.clear(waves)
			folder:Destroy()
		end,
	}
end

return LurkerFxClient
