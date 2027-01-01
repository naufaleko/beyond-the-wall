--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

export type CrawlerFxClient = {
	Destroy: (self: CrawlerFxClient) -> (),
}

local KIT = MonsterConfig.CrawlerKit
local DIRT_LIFETIME_SEC = 0.9

local CrawlerFxClient = {}

local function dirtEmitter(groundColor: Color3, rate: number, speed: number): ParticleEmitter
	local dirt = Instance.new("ParticleEmitter")
	dirt.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dirt.Color = ColorSequence.new(groundColor:Lerp(Color3.new(0, 0, 0), 0.25))
	dirt.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0.0, 0.5), NumberSequenceKeypoint.new(1.0, 2.2) })
	dirt.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0.0, 0.55), NumberSequenceKeypoint.new(1.0, 1.0) })
	dirt.Lifetime = NumberRange.new(0.4, DIRT_LIFETIME_SEC)
	dirt.Rate = rate
	dirt.Speed = NumberRange.new(speed * 0.4, speed)
	dirt.SpreadAngle = Vector2.new(70, 70)
	dirt.Acceleration = Vector3.new(0, -6, 0)
	dirt.Drag = 2.5
	dirt.Rotation = NumberRange.new(0, 360)
	dirt.LightInfluence = 1.0
	return dirt
end

local function groundColorAt(position: Vector3, model: Model): Color3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local hit = Workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -10, 0), params)
	if hit and hit.Instance == Workspace.Terrain then
		return Workspace.Terrain:GetMaterialColor(hit.Material)
	elseif hit and hit.Instance:IsA("BasePart") then
		return hit.Instance.Color
	end
	return Color3.fromRGB(96, 84, 68)
end

local function findPart(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function sweep(model: Model, alive: () -> boolean)
	local tail = findPart(model, "Tail")
	if not tail then
		return
	end
	task.wait(KIT.Sweep.FromSec)
	if not alive() or not tail:IsDescendantOf(Workspace) or model:GetAttribute("MonsterTelegraphState") ~= "Sweep" then
		return
	end
	local back = tail.Size.Z * 0.5
	local tip = Instance.new("Attachment")
	tip.Name = "CrawlerTailTip"
	tip.Position = Vector3.new(0, 0, back)
	tip.Parent = tail
	local middle = Instance.new("Attachment")
	middle.Name = "CrawlerTailMiddle"
	middle.Position = Vector3.new(0, 0, back * 0.1)
	middle.Parent = tail

	local streak = Instance.new("Trail")
	streak.Attachment0 = middle
	streak.Attachment1 = tip
	streak.Lifetime = 0.16
	streak.Color = ColorSequence.new(Color3.fromRGB(206, 204, 190))
	streak.Transparency = NumberSequence.new(0.78, 1.0)
	streak.LightInfluence = 1.0
	streak.Parent = tail
	local dirt = dirtEmitter(groundColorAt(tail.Position, model), 90, 9)
	dirt.Parent = tip

	task.wait(KIT.Sweep.ToSec - KIT.Sweep.FromSec)
	streak.Enabled = false
	dirt.Enabled = false
	Debris:AddItem(streak, 0.3)
	Debris:AddItem(middle, 0.3)
	Debris:AddItem(tip, DIRT_LIFETIME_SEC)
end

local function roll(model: Model, position: Vector3, species: string, alive: () -> boolean)
	local body = findPart(model, "LowerTorso")
	local root = model.PrimaryPart
	if not body or not root then
		return
	end
	SwordAudioClient.PlayMonsterRoll(position, species, body)
	local ground = Instance.new("Attachment")
	ground.Name = "CrawlerRollDirt"
	ground.Position = Vector3.new(0, -1.6, 0)
	ground.Parent = root
	local dirt = dirtEmitter(groundColorAt(root.Position, model), 46, 12)
	dirt.Parent = ground
	local stopAt = os.clock() + KIT.Roll.MaxSec
	while alive() and os.clock() < stopAt and model:GetAttribute("MonsterTelegraphState") == "Pinning" do
		task.wait(0.1)
	end
	dirt.Enabled = false
	Debris:AddItem(ground, DIRT_LIFETIME_SEC)
end

function CrawlerFxClient.new(remotes: SurvivalTypes.SurvivalRemoteBundle): CrawlerFxClient
	local destroyed = false
	local function alive(): boolean
		return not destroyed
	end

	local eventConn = remotes.MonsterEvent.OnClientEvent:Connect(function(kind: unknown, a1: unknown, a2: unknown, a3: unknown)
		if typeof(a1) ~= "Instance" or not a1:IsA("Model") or typeof(a2) ~= "Vector3" then
			return
		end
		if kind == "CrawlerSweep" then
			sweep(a1, alive)
		elseif kind == "CrawlerRoll" then
			-- The telegraph attribute may arrive after the event
			task.wait(0.1)
			roll(a1, a2, if typeof(a3) == "string" then a3 else "CiliwungCrawler", alive)
		end
	end)

	return {
		Destroy = function(_self: CrawlerFxClient)
			destroyed = true
			eventConn:Disconnect()
		end,
	}
end

return CrawlerFxClient
