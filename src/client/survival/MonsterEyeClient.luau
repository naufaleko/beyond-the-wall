--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ATTR = SurvivalTypes.Attributes

export type MonsterEyeClient = {
	Destroy: (self: MonsterEyeClient) -> (),
}

-- Organs are bright body parts that stay dim until their telegraph comes up
type OrganSpec = { Part: string, Telegraph: string? }

type EyeSpec = { Parts: { string }, Boost: number, AttackGreen: number?, Organs: { OrganSpec }? }

type Organ = { Surface: SurfaceAppearance, Telegraph: string?, LastGlow: number }

type EyeRig = {
	Model: Model,
	Anchor: BasePart,
	Surfaces: { SurfaceAppearance },
	Organs: { Organ },
	Boost: number,
	AttackGreen: number,
	LastAlert: string,
	SpottedAt: number,
	LastColor: Color3?,
	LastGlow: number,
}

-- The eyes are painted in the emissive mask of the visor mesh.
-- The Lurker has no eyes and the Goliath hides them, so their throat sac and lava cracks carry the signal.
-- Boost makes up for green texture under a red tint, which comes out dark.
local EYE_SPECS: { [string]: EyeSpec } = {
	StalkerHound = { Parts = { "OpticVisor" }, Boost = 1.0 },
	NocturnalAlphaHound = { Parts = { "OpticVisor" }, Boost = 1.15 },
	RukoLurker = { Parts = { "OpticVisor", "Comp_VocalSac" }, Boost = 0.6 },
	CiliwungCrawler = {
		Parts = { "OpticVisor" },
		Boost = 0.7,
		-- Its visor is painted yellow, which turns the orange end of the attack blink yellow
		AttackGreen = 0.25,
		Organs = { { Part = "Comp_BileSac", Telegraph = "Spit" }, { Part = "Comp_GillThermalCore" } },
	},
	ArmoredBehemoth = {
		Parts = { "OpticVisor" },
		Boost = 1.1,
		AttackGreen = 0.25,
		Organs = { { Part = "Comp_ReactorCore" }, { Part = "Comp_AcidSac" }, { Part = "Comp_LeftLegTendon" }, { Part = "Comp_RightLegTendon" } },
	},
	WendigoWalker = { Parts = { "OpticVisor" }, Boost = 2.4 },
	CinderGoliath = { Parts = { "OpticVisor", "Head" }, Boost = 1.3 },
}

local WHITE = Color3.new(1, 1, 1)
local COLOR_CALM = Color3.fromRGB(150, 196, 214)
local COLOR_SEARCH = Color3.fromRGB(255, 196, 0)
local COLOR_HOSTILE = Color3.fromRGB(255, 24, 16)
local COLOR_STRIKE = Color3.fromRGB(255, 120, 60)
local COLOR_OFF = Color3.fromRGB(22, 20, 20)

-- The light yellow textures burn out in the sun and read as a lamp
local ORGAN_SHADE = Color3.fromRGB(112, 112, 112)
local ORGAN_DIM_GLOW = 0.3

local SPOT_BLINK_SEC = 0.9
local SPOT_BLINK_COUNT = 3
local ATTACK_BLINK_HZ = 5.0
local SONAR_BLINK_HZ = 9.0
local MAX_DISTANCE = 220.0
local SCAN_INTERVAL_SEC = 0.4

local MonsterEyeClient = {}

local function buildEyeRig(model: Model): EyeRig?
	local anchor = model:FindFirstChild("Head")
	local speciesId = model:GetAttribute(ATTR.MonsterSpecies)
	local spec = if typeof(speciesId) == "string" then EYE_SPECS[speciesId] else nil
	if not spec or not anchor or not anchor:IsA("BasePart") then
		return nil
	end
	local surfaces: { SurfaceAppearance } = {}
	for _, partName in spec.Parts do
		local part = model:FindFirstChild(partName)
		local surface = if part then part:FindFirstChildOfClass("SurfaceAppearance") else nil
		if surface then
			table.insert(surfaces, surface)
		end
	end
	if #surfaces == 0 then
		return nil
	end
	local organs: { Organ } = {}
	for _, organ in spec.Organs or {} do
		local part = model:FindFirstChild(organ.Part, true)
		local surface = if part then part:FindFirstChildOfClass("SurfaceAppearance") else nil
		if surface then
			surface.Color = ORGAN_SHADE
			table.insert(organs, { Surface = surface, Telegraph = organ.Telegraph, LastGlow = -1.0 })
		end
	end
	return {
		Model = model,
		Anchor = anchor,
		Surfaces = surfaces,
		Organs = organs,
		Boost = spec.Boost,
		AttackGreen = spec.AttackGreen or 1.0,
		LastAlert = "None",
		SpottedAt = -10.0,
		LastColor = nil,
		LastGlow = -1.0,
	}
end

-- Returns the emissive tint and strength
function MonsterEyeClient.ResolveLook(
	alive: boolean,
	alert: string,
	telegraph: string,
	sinceSpotted: number,
	now: number,
	frenzied: boolean?
): (Color3, number)
	if not alive then
		return COLOR_OFF, 0.0
	end
	if telegraph == "Sonar" then
		-- Yellow, because it is still looking. Flutters like the clicks
		local pulse = 0.5 + 0.5 * math.cos(now * math.pi * 2.0 * SONAR_BLINK_HZ)
		return COLOR_SEARCH, 1.4 + 2.2 * pulse
	end
	if telegraph ~= "None" and telegraph ~= "" and telegraph ~= "Recovering" and telegraph ~= "Stunned" then
		local pulse = 0.5 + 0.5 * math.cos(now * math.pi * 2.0 * ATTACK_BLINK_HZ)
		return COLOR_HOSTILE:Lerp(COLOR_STRIKE, pulse), 2.2 + 2.0 * pulse
	end
	if frenzied then
		-- Slower than the attack blink, so a coming bite still stands out
		local pulse = 0.5 + 0.5 * math.sin(now * math.pi * 4.0)
		return COLOR_HOSTILE, 2.6 + 2.0 * pulse
	end
	if alert == "Spotted" then
		if sinceSpotted < SPOT_BLINK_SEC then
			local cycle = (sinceSpotted / SPOT_BLINK_SEC * SPOT_BLINK_COUNT) % 1.0
			if cycle < 0.4 then
				return COLOR_OFF, 0.0
			end
			return COLOR_HOSTILE, 4.2
		end
		return COLOR_HOSTILE, 2.8
	end
	if alert == "Searching" then
		local pulse = 0.5 + 0.5 * math.sin(now * math.pi * 1.3)
		return COLOR_SEARCH, 1.6 + 1.0 * pulse
	end
	return COLOR_CALM, 1.0
end

local function readString(model: Model, attr: string): string
	local value = model:GetAttribute(attr)
	return if typeof(value) == "string" then value else "None"
end

function MonsterEyeClient.new(): MonsterEyeClient
	local rigs: { [Model]: EyeRig } = {}
	local scanAccum = SCAN_INTERVAL_SEC

	local function scan()
		local folder = Workspace:FindFirstChild(MonsterConfig.FolderName)
		if not folder then
			return
		end
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and not rigs[child] then
				local rig = buildEyeRig(child)
				if rig then
					rigs[child] = rig
				end
			end
		end
	end

	local conn = RunService.RenderStepped:Connect(function(dt: number)
		scanAccum += dt
		if scanAccum >= SCAN_INTERVAL_SEC then
			scanAccum = 0.0
			scan()
		end
		local now = os.clock()
		local camera = Workspace.CurrentCamera
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		for model, rig in rigs do
			if not model.Parent or not rig.Anchor.Parent then
				rigs[model] = nil
				continue
			end
			local alert = readString(model, "MonsterAlertState")
			if alert ~= rig.LastAlert then
				rig.LastAlert = alert
				if alert == "Spotted" then
					rig.SpottedAt = now
				end
			end
			if (rig.Anchor.Position - camPos).Magnitude > MAX_DISTANCE then
				continue
			end
			local telegraph = readString(model, ATTR.MonsterTelegraphState)
			for _, organ in rig.Organs do
				local active = organ.Telegraph ~= nil and organ.Telegraph == telegraph
				local organGlow = if active then 1.2 + 0.6 * math.cos(now * math.pi * 2.0 * ATTACK_BLINK_HZ) else ORGAN_DIM_GLOW
				if organGlow ~= organ.LastGlow then
					organ.LastGlow = organGlow
					organ.Surface.EmissiveStrength = organGlow
				end
			end
			local color, glow = MonsterEyeClient.ResolveLook(
				model:GetAttribute(ATTR.MonsterAlive) ~= false,
				alert,
				telegraph,
				now - rig.SpottedAt,
				now,
				model:GetAttribute("MonsterFrenzied") == true
			)
			if telegraph ~= "None" and telegraph ~= "" and telegraph ~= "Sonar" then
				color = Color3.new(color.R, color.G * rig.AttackGreen, color.B)
			end
			if color ~= rig.LastColor or glow ~= rig.LastGlow then
				rig.LastColor = color
				rig.LastGlow = glow
				for _, surface in rig.Surfaces do
					surface.EmissiveTint = color
					-- Daylight adds white on top of the glow, so the texture takes the color too.
					-- The Goliath's head is a whole face, so it only leans toward it.
					surface.Color = if surface.Parent == rig.Anchor then WHITE:Lerp(color, 0.7) else color
					surface.EmissiveStrength = glow * rig.Boost
				end
			end
		end
	end)

	return {
		Destroy = function(_self: MonsterEyeClient)
			conn:Disconnect()
			table.clear(rigs)
		end,
	}
end

return MonsterEyeClient
