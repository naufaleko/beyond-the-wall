--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local DayNightConfig = require(SurvivalShared:WaitForChild("DayNightConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

export type HubAmbientAudioClient = {
	Destroy: (self: HubAmbientAudioClient) -> (),
}

local HubAmbientAudioClient = {}

local CAMPFIRE_TAG = "HubCampfire"
-- Made with ElevenLabs; written by assets/audio/elevenlabs/sync_ids.py
local CAMPFIRE_SOUND_ID = "rbxassetid://124606198655162"
local HUB_WIND_SOUND_ID = "rbxassetid://92557993470325"
-- This clip is recorded louder than the mix needs
local HUB_WIND_LEVEL = 0.3

function HubAmbientAudioClient.new(): HubAmbientAudioClient
	local localPlayer = Players.LocalPlayer
	local connections: { RBXScriptConnection } = {}
	local campfireLights: { { Part: BasePart, Light: PointLight, Phase: number } } = {}
	local attachedSounds: { Sound } = {}

	local hubLoop = Instance.new("Sound")
	hubLoop.Name = "HubAmbientBed"
	hubLoop.SoundId = HUB_WIND_SOUND_ID
	hubLoop.Looped = true
	hubLoop.Volume = 0.0
	hubLoop.PlaybackSpeed = 0.92
	hubLoop.Parent = SoundService
	hubLoop:Play()

	local function bindCampfire(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		local light = inst:FindFirstChild("CampfireLight")
		if light and light:IsA("PointLight") then
			table.insert(campfireLights, {
				Part = inst,
				Light = light,
				Phase = (inst.Position.X + inst.Position.Z) * 0.13,
			})
		end
		if not inst:FindFirstChild("CampfireCrackleLoop") then
			local snd = Instance.new("Sound")
			snd.Name = "CampfireCrackleLoop"
			snd.SoundId = CAMPFIRE_SOUND_ID
			snd.Looped = true
			snd.Volume = 0.28
			snd.RollOffMode = Enum.RollOffMode.InverseTapered
			snd.RollOffMinDistance = 6
			snd.RollOffMaxDistance = 38
			snd.Parent = inst
			snd:Play()
			table.insert(attachedSounds, snd)
		end
	end

	for _, tagged in CollectionService:GetTagged(CAMPFIRE_TAG) do
		bindCampfire(tagged)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(CAMPFIRE_TAG):Connect(bindCampfire))

	local accum = 0.0
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			local playerPos = if hrp and hrp:IsA("BasePart") then hrp.Position else nil

			-- Smooth organic flicker on nearby campfires only
			if playerPos then
				local t = os.clock()
				for _, entry in campfireLights do
					if entry.Part.Parent and entry.Light.Parent then
						if (entry.Part.Position - playerPos).Magnitude <= 140.0 then
							local wave = math.sin(t * 9.5 + entry.Phase) * 0.18 + math.sin(t * 17.3 + entry.Phase * 1.7) * 0.10
							entry.Light.Brightness = 2.15 + wave
						end
					end
				end
			end

			-- Update subtle hub ambient bed volume at 4 Hz
			accum += dt
			if accum < 0.25 then
				return
			end
			accum = 0.0

			local targetVol = 0.0
			local targetPitch = 0.92
			if playerPos then
				local isNight = Lighting:GetAttribute(DayNightConfig.Attributes.IsNight) == true
				if ZoneConfig.IsInsideSafeShelterPolygon(playerPos.X, playerPos.Z) then
					targetVol = if isNight then 0.09 else 0.06
					targetPitch = if isNight then 0.85 else 0.96
				else
					local sc = ZoneConfig.FallbackLayout.SmugglerCenter
					if (Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(sc.X, 0, sc.Z)).Magnitude <= 190.0 then
						targetVol = if isNight then 0.12 else 0.08
						targetPitch = 0.78
					end
				end
			end
			hubLoop.Volume += (targetVol * HUB_WIND_LEVEL - hubLoop.Volume) * 0.25
			hubLoop.PlaybackSpeed = targetPitch
		end)
	)

	return {
		Destroy = function()
			for _, c in connections do
				c:Disconnect()
			end
			table.clear(connections)
			hubLoop:Destroy()
			for _, s in attachedSounds do
				if s.Parent then
					s:Destroy()
				end
			end
			table.clear(attachedSounds)
		end,
	}
end

return HubAmbientAudioClient
