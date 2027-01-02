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

-- Organs are bright body parts that stay dim until one of their telegraphs comes up.
-- Lit organs glow all the time in their own color. With Signal they take the eye color once the monster is alert.
type LitSpec = { Glow: number, Tint: Color3, Shade: Color3, LightRange: number?, Signal: boolean? }

type OrganSpec = { Part: string, Telegraph: string?, Lit: LitSpec? }

type EyeSpec = { Parts: { string }, Boost: number, AttackGreen: number?, Organs: { OrganSpec }? }

type Organ = {
	Part: Instance,
	Surface: SurfaceAppearance,
	Telegraph: string?,
	Lit: LitSpec?,
	Light: PointLight?,
	LastGlow: number,
	LastTint: Color3?,
}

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
-- The Lurker has no eyes and the Goliath hides them, so the throat sac and lava cracks carry the signal.
-- Boost makes up for green texture under a red tint, which comes out dark.
-- The glow mask is dark on the Lurker sac and tendons, so these strengths are high
local LURKER_SAC: LitSpec = {
	Glow = 45.0,
	Tint = Color3.fromRGB(70, 255, 60),
	Shade = Color3.fromRGB(150, 150, 150),
	LightRange = 6.0,
	Signal = true,
}
local LURKER_TENDON: LitSpec = {
	Glow = 16.0,
	Tint = Color3.fromRGB(60, 235, 255),
	Shade = Color3.new(1, 1, 1),
}

local EYE_SPECS: { [string]: EyeSpec } = {
	StalkerHound = { Parts = { "OpticVisor" }, Boost = 1.0 },
	NocturnalAlphaHound = { Parts = { "OpticVisor" }, Boost = 1.15 },
	RukoLurker = {
		Parts = { "OpticVisor" },
		Boost = 1.0,
		Organs = {
			{ Part = "Comp_VocalSac", Lit = LURKER_SAC },
			{ Part = "Comp_LeftLegTendon", Lit = LURKER_TENDON },
			{ Part = "Comp_RightLegTendon", Lit = LURKER_TENDON },
		},
	},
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
local ORGAN_LIGHT_BRIGHTNESS = 0.3
-- Eye glow runs from 1.4 to 4.6 when alert, which is too wide a range for a big sac
local SIGNAL_GLOW_SCALE = 0.6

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
			local lit = organ.Lit
			local light: PointLight? = nil
			surface.Color = if lit then lit.Shade else ORGAN_SHADE
			if lit then
				surface.EmissiveTint = lit.Tint
				if lit.LightRange then
					local created = Instance.new("PointLight")
					created.Name = "OrganGlow"
					created.Color = lit.Tint
					created.Range = lit.LightRange
					created.Shadows = false
					created.Parent = part
					light = created
				end
			end
			table.insert(organs, {
				Part = part :: Instance,
				Surface = surface,
				Telegraph = organ.Telegraph,
				Lit = lit,
				Light = light,
				LastGlow = -1.0,
				LastTint = nil,
			})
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

-- Returns the glow strength and, for lit organs, the tint
local function resolveOrganLook(
	organ: Organ,
	alive: boolean,
	telegraph: string,
	now: number,
	eyeColor: Color3,
	eyeGlow: number
): (number, Color3?)
	local lit = organ.Lit
	if not lit then
		local active = organ.Telegraph ~= nil and organ.Telegraph == telegraph
		return if active then 1.2 + 0.6 * math.cos(now * math.pi * 2.0 * ATTACK_BLINK_HZ) else ORGAN_DIM_GLOW, nil
	end
	-- A torn sac is hidden but not removed, so its light has to go out here
	if not alive or (lit.LightRange ~= nil and organ.Part:GetAttribute(ATTR.MonsterComponentBroken) == true) then
		return 0.0, lit.Tint
	end
	if lit.Signal and eyeColor ~= COLOR_CALM then
		return lit.Glow * eyeGlow * SIGNAL_GLOW_SCALE, eyeColor
	end
	return lit.Glow, lit.Tint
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
			local alive = model:GetAttribute(ATTR.MonsterAlive) ~= false
			local color, glow = MonsterEyeClient.ResolveLook(
				alive,
				alert,
				telegraph,
				now - rig.SpottedAt,
				now,
				model:GetAttribute("MonsterFrenzied") == true
			)
			if telegraph ~= "None" and telegraph ~= "" and telegraph ~= "Sonar" then
				color = Color3.new(color.R, color.G * rig.AttackGreen, color.B)
			end
			for _, organ in rig.Organs do
				local organGlow, tint = resolveOrganLook(organ, alive, telegraph, now, color, glow)
				local lit = organ.Lit
				if lit and tint and tint ~= organ.LastTint then
					organ.LastTint = tint
					organ.Surface.EmissiveTint = tint
					organ.Surface.Color = if tint == lit.Tint then lit.Shade else tint
					if organ.Light then
						organ.Light.Color = tint
					end
				end
				if organGlow ~= organ.LastGlow then
					organ.LastGlow = organGlow
					organ.Surface.EmissiveStrength = organGlow
					if organ.Light and lit then
						organ.Light.Brightness = ORGAN_LIGHT_BRIGHTNESS * organGlow / lit.Glow
					end
				end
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
