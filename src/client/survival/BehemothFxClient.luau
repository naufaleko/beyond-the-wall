--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WeaponsVFX = require(Shared:WaitForChild("WeaponsController"):WaitForChild("Vfx"))

local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

export type BehemothFxClient = {
	Destroy: (self: BehemothFxClient) -> (),
}

type Tremor = (dirWorld: Vector3, intensity: number) -> ()

type Rock = {
	Part: Part,
	Cap: Part, -- top layer that still looks like the floor
	StartAt: number,
	Ground: CFrame,
	Size: Vector3,
	Life: number,
}

type Wave = {
	Origin: Vector3,
	StartAt: number,
	NextRing: number,
	Turn: number,
}

local KIT = MonsterConfig.BehemothKit
local DUST_LIFETIME_SEC = 1.1
-- A hoof rakes the ground at these times of the paw clip
local PAW_AT = { 0.26, 0.62 }
local RING_GAP_STUDS = 3.0
local FIRST_RING_STUDS = 4.5
local ROCK_GAP_STUDS = 5.0
local WAVE_PLATE_SEC = 0.42
local MAX_ROCKS_PER_RING = 18
local MAX_ROCKS = 90
local ROCK_RISE_SEC = 0.07
local FX_MAX_DIST = 170.0
local TREMOR_DIST = 70.0
local DEFAULT_GROUND = Color3.fromRGB(96, 84, 68)
local STOMP_COLOR = Color3.fromRGB(226, 196, 150)
-- What breaks out of a meadow is the soil below it, green dust looks like gas
local SOIL = Color3.fromRGB(78, 70, 60)
local GRASSES = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }

local BehemothFxClient = {}

local function dustEmitter(color: Color3, speed: number, size: number): ParticleEmitter
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(color:Lerp(Color3.new(0, 0, 0), 0.2))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0.0, size * 0.3), NumberSequenceKeypoint.new(1.0, size) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0.0, 0.3), NumberSequenceKeypoint.new(1.0, 1.0) })
	dust.Lifetime = NumberRange.new(0.5, DUST_LIFETIME_SEC)
	dust.Rate = 0
	dust.Speed = NumberRange.new(speed * 0.35, speed)
	dust.SpreadAngle = Vector2.new(75, 75)
	dust.Acceleration = Vector3.new(0, -5, 0)
	dust.Drag = 2.6
	dust.Rotation = NumberRange.new(0, 360)
	dust.LightInfluence = 1.0
	return dust
end

function BehemothFxClient.new(remotes: SurvivalTypes.SurvivalRemoteBundle, onTremor: Tremor?): BehemothFxClient
	local destroyed = false
	local folder = Instance.new("Folder")
	folder.Name = "BehemothFx"
	folder.Parent = Workspace
	local rocks: { Rock } = {}
	local spare: { { Part: Part, Cap: Part } } = {}
	local waves: { Wave } = {}
	local random = Random.new()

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

	local function near(position: Vector3): boolean
		local cam = Workspace.CurrentCamera
		return cam ~= nil and (cam.CFrame.Position - position).Magnitude < FX_MAX_DIST
	end

	local function shake(position: Vector3, strength: number)
		local cam = Workspace.CurrentCamera
		if not onTremor or not cam then
			return
		end
		local left = 1.0 - (cam.CFrame.Position - position).Magnitude / TREMOR_DIST
		if left > 0.05 then
			onTremor(Vector3.new(0, -1, 0), strength * left)
		end
	end

	local function groundAt(position: Vector3): (RaycastResult?, Color3)
		local hit = WeaponsVFX.castFloor(position, Vector3.yAxis, 4, 8, params)
		if hit and hit.Instance == Workspace.Terrain then
			return hit, if GRASSES[hit.Material] then SOIL else Workspace.Terrain:GetMaterialColor(hit.Material)
		elseif hit and hit.Instance:IsA("BasePart") then
			-- The color of a textured road mesh is plain white, its look comes from the shared list
			return hit, WeaponsVFX.groundStyleOf(hit.Instance, hit.Material).col
		end
		return hit, DEFAULT_GROUND
	end

	local function puff(position: Vector3, color: Color3, count: number, speed: number, size: number)
		local holder = Instance.new("Part")
		holder.Name = "BehemothDust"
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Transparency = 1
		holder.Size = Vector3.new(1.5, 0.1, 1.5)
		holder.CFrame = CFrame.new(position)
		local dust = dustEmitter(color, speed, size)
		dust.Parent = holder
		holder.Parent = folder
		dust:Emit(count)
		Debris:AddItem(holder, DUST_LIFETIME_SEC)
	end

	local function newRockPart(): Part
		local part = Instance.new("Part")
		part.Name = "BehemothRock"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = folder
		return part
	end

	local function raiseRock(hit: RaycastResult, color: Color3, outward: Vector3, full: Vector3, tilt: CFrame, life: number)
		if #rocks >= MAX_ROCKS then
			return
		end
		local pair = table.remove(spare) or { Part = newRockPart(), Cap = newRockPart() }
		local part, cap = pair.Part, pair.Cap
		part.Material = if GRASSES[hit.Material] then Enum.Material.Ground else hit.Material
		part.Color = color:Lerp(Color3.new(0, 0, 0), random:NextNumber(0.55, 0.7))
		part.Transparency = 0
		part.Size = full
		WeaponsVFX.dressGroundTop(cap, WeaponsVFX.groundStyleOf(hit.Instance, hit.Material))
		cap.Transparency = 0
		cap.Size = Vector3.new(full.X, 0.16, full.Z)
		-- Stands on the slope of the ground, so a ring on a hill stays closed
		local look = outward - hit.Normal * outward:Dot(hit.Normal)
		table.insert(rocks, {
			Part = part,
			Cap = cap,
			StartAt = os.clock(),
			Ground = CFrame.lookAlong(hit.Position, look, hit.Normal) * tilt,
			Size = full,
			Life = life,
		})
	end

	local function raiseRing(wave: Wave, radius: number)
		local count = math.clamp(math.floor(radius * math.pi * 2.0 / ROCK_GAP_STUDS), 6, MAX_ROCKS_PER_RING)
		local strength = 1.0 - 0.45 * radius / KIT.Stomp.WaveRangeStuds
		for i = 1, count do
			local angle = wave.Turn + (i + random:NextNumber(-0.05, 0.05)) / count * math.pi * 2.0
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local hit, color = groundAt(wave.Origin + out * (radius + random:NextNumber(-0.2, 0.2)))
			if hit then
				-- The plates of a ring touch, so the floor itself seems to roll outward
				local plate = Vector3.new(radius * math.pi * 2.0 / count * random:NextNumber(0.9, 0.99), 1.5 * strength * random:NextNumber(0.85, 1.1), RING_GAP_STUDS * random:NextNumber(0.92, 1.02))
				local tilt = CFrame.Angles(math.rad(random:NextNumber(5, 12)), 0, math.rad(random:NextNumber(-2.5, 2.5)))
				raiseRock(hit, color, out, plate, tilt, WAVE_PLATE_SEC)
				if i % 3 == 0 then
					puff(hit.Position + Vector3.new(0, 1, 0), color, 4, 11, 4.0 * strength)
				end
			end
		end
		wave.Turn += 0.7
	end

	local function stomp(position: Vector3, big: boolean)
		refreshFilter()
		local _, color = groundAt(position)
		puff(position, color, if big then 34 else 20, if big then 26 else 17, if big then 6.5 else 4.5)
		shake(position, if big then 0.75 else 0.4)
		-- No wide ring here: the wave hurts where its plates are, a second front would lie about that
		WeaponsVFX.playGroundSlam(position, Vector3.yAxis, {
			radius = KIT.Stomp.RadiusStuds * (if big then 1.15 else 0.9),
			primary = STOMP_COLOR,
			core = Color3.fromRGB(255, 246, 228),
			wideRing = false,
		})
		if big then
			table.insert(waves, { Origin = position, StartAt = os.clock(), NextRing = FIRST_RING_STUDS, Turn = random:NextNumber(0, 6) })
		end
	end

	local function pawGround(model: Model)
		for index, at in PAW_AT do
			task.wait(if index == 1 then at else at - PAW_AT[index - 1])
			local hoof = model:FindFirstChild("FR_Foot", true)
			if destroyed or not hoof or not hoof:IsA("BasePart") or model:GetAttribute("MonsterTelegraphState") ~= "Charge" then
				return
			end
			local hit, color = groundAt(hoof.Position)
			if hit then
				puff(hit.Position, color, 14, 15, 3.6)
				shake(hit.Position, 0.14)
			end
		end
	end

	local function chargeTrail(model: Model)
		-- The telegraph attribute may arrive after the event
		task.wait(0.1)
		local root = model.PrimaryPart
		if not root then
			return
		end
		local _, color = groundAt(root.Position)
		local feet = Instance.new("Attachment")
		feet.Name = "BehemothChargeDust"
		feet.Position = Vector3.new(0, -3.9, 2.5)
		feet.Parent = root
		local dust = dustEmitter(color, 12, 5.5)
		dust.Rate = 48
		dust.Parent = feet
		local stopAt = os.clock() + KIT.Charge.MaxStuds / KIT.Charge.Speed + KIT.Skid.SlideSec + 0.3
		local function running(): boolean
			local state = model:GetAttribute("MonsterTelegraphState")
			return state == "Charging" or state == "Skidding"
		end
		while not destroyed and os.clock() < stopAt and running() do
			shake(root.Position, 0.12)
			task.wait(0.15)
		end
		dust.Enabled = false
		Debris:AddItem(feet, DUST_LIFETIME_SEC)
	end

	local function crash(model: Model, position: Vector3, species: string)
		refreshFilter()
		local body = model:FindFirstChild("LowerTorso")
		SwordAudioClient.PlayMonsterCrash(position, species, if body and body:IsA("BasePart") then body else nil)
		shake(position, 1.0)
		local root = model.PrimaryPart
		local toward = if root then position - root.Position else Vector3.zAxis
		local flat = Vector3.new(toward.X, 0, toward.Z)
		local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local wall = Workspace:Raycast(position - dir * 2.0, dir * 4.0, params)
		local wallColor = if wall and wall.Instance:IsA("BasePart") and wall.Instance ~= Workspace.Terrain then wall.Instance.Color else DEFAULT_GROUND
		puff(position + Vector3.new(0, 1.5, 0) - dir, wallColor, 40, 24, 7.5)
		for _ = 1, 9 do
			local side = Vector3.new(random:NextNumber(-3.5, 3.5), 0, random:NextNumber(-3.5, 3.5)) - dir * 1.5
			local hit = groundAt(position + side)
			if hit then
				local size = random:NextNumber(1.1, 2.1)
				local full = Vector3.new(size * random:NextNumber(1.1, 1.7), size * random:NextNumber(0.9, 1.3), size * random:NextNumber(0.6, 0.9))
				local tilt = CFrame.Angles(-math.rad(random:NextNumber(22, 48)), 0, math.rad(random:NextNumber(-16, 16)))
				raiseRock(hit, wallColor, -dir, full, tilt, 1.8)
			end
		end
	end

	local eventConn = remotes.MonsterEvent.OnClientEvent:Connect(function(kind: unknown, a1: unknown, a2: unknown, a3: unknown)
		if typeof(a1) ~= "Instance" or not a1:IsA("Model") or typeof(a2) ~= "Vector3" then
			return
		end
		if typeof(kind) ~= "string" or string.sub(kind, 1, 8) ~= "Behemoth" or not near(a2) then
			return
		end
		if kind == "BehemothStomp" then
			stomp(a2, false)
		elseif kind == "BehemothWave" then
			stomp(a2, true)
		elseif kind == "BehemothPaw" then
			refreshFilter()
			pawGround(a1)
		elseif kind == "BehemothCharge" then
			refreshFilter()
			chargeTrail(a1)
		elseif kind == "BehemothCrash" then
			crash(a1, a2, if typeof(a3) == "string" then a3 else "ArmoredBehemoth")
		end
	end)

	local renderConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for index = #waves, 1, -1 do
			local wave = waves[index]
			local radius = math.min((now - wave.StartAt) * KIT.Stomp.WaveSpeed, KIT.Stomp.WaveRangeStuds)
			-- One ring a frame at most, a slow frame must not pay for all of them
			if radius >= wave.NextRing then
				raiseRing(wave, wave.NextRing)
				wave.NextRing += RING_GAP_STUDS
			elseif wave.NextRing > KIT.Stomp.WaveRangeStuds then
				table.remove(waves, index)
			end
		end
		for index = #rocks, 1, -1 do
			local rock = rocks[index]
			local age = now - rock.StartAt
			if age >= rock.Life then
				rock.Part.Transparency = 1
				rock.Cap.Transparency = 1
				-- Pictures stay visible on a transparent part
				rock.Cap:ClearAllChildren()
				table.insert(spare, { Part = rock.Part, Cap = rock.Cap })
				rocks[index] = rocks[#rocks]
				rocks[#rocks] = nil
				continue
			end
			local sink = math.clamp((age / rock.Life - 0.4) / 0.6, 0.0, 1.0)
			local up = math.min(1.0, age / ROCK_RISE_SEC) * (1.0 - sink * sink)
			local cf = rock.Ground + Vector3.new(0, rock.Size.Y * (up - 0.62), 0)
			rock.Part.CFrame = cf
			rock.Cap.CFrame = cf * CFrame.new(0, rock.Size.Y * 0.5 + 0.06, 0)
		end
	end)

	return {
		Destroy = function(_self: BehemothFxClient)
			destroyed = true
			eventConn:Disconnect()
			renderConn:Disconnect()
			table.clear(waves)
			table.clear(rocks)
			folder:Destroy()
		end,
	}
end

return BehemothFxClient
