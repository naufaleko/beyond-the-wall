--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))

export type IsacBeaconOptions = {
	IsFocusScanActive: (() -> boolean)?,
	GetFocusScanCooldown: (() -> number)?,
}

export type IsacShoulderBeaconClient = {
	Destroy: (self: IsacShoulderBeaconClient) -> (),
}

local IsacShoulderBeaconClient = {}
local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes

local function hasAnyBrokenLimb(char: Model): boolean
	for _, def in LimbConfig.LimbList do
		local part = char:FindFirstChild(def.Name)
		local hp = if part then part:GetAttribute("LimbHealth") else nil
		if typeof(hp) == "number" and hp <= 0 then
			return true
		end
	end
	return false
end

function IsacShoulderBeaconClient.new(options: IsacBeaconOptions?): IsacShoulderBeaconClient
	local opts: IsacBeaconOptions = options or {}
	local connections: { RBXScriptConnection } = {}
	local destroyed = false

	local beaconModel: Model? = nil
	local outerRing: Part? = nil
	local pointLight: PointLight? = nil
	local boundChar: Model? = nil
	local attachToken = 0

	local function destroyBeacon()
		attachToken += 1
		if beaconModel then
			beaconModel:Destroy()
			beaconModel = nil
		end
		outerRing = nil
		pointLight = nil
		boundChar = nil
	end

	local function attachToCharacter(char: Model?)
		destroyBeacon()
		if not char or destroyed then
			return
		end
		-- Claim boundChar before yielding on UpperTorso so RenderStepped never spawns duplicate beacon threads
		boundChar = char
		local myToken = attachToken
		local upperTorso = char:WaitForChild("UpperTorso", 5.0)
		if
			myToken ~= attachToken
			or not upperTorso
			or not upperTorso:IsA("BasePart")
			or destroyed
			or localPlayer.Character ~= char
		then
			if myToken == attachToken then
				boundChar = nil
			end
			return
		end

		-- Purely cosmetic zero-mass welded ISAC ring so AssemblyRootPart & AJU joints stay 100% untouched
		local model = Instance.new("Model")
		model.Name = "ShdIsacShoulderBeacon"

		local baseMount = Instance.new("Part")
		baseMount.Name = "IsacHousing"
		baseMount.Shape = Enum.PartType.Cylinder
		baseMount.Size = Vector3.new(0.08, 0.36, 0.36)
		baseMount.Material = Enum.Material.Metal
		baseMount.Color = Color3.fromRGB(22, 26, 32)
		baseMount.Massless = true
		baseMount.CanCollide = false
		baseMount.CanQuery = false
		baseMount.CanTouch = false
		baseMount.CastShadow = false
		baseMount.RootPriority = -127
		-- Cylinder length is along local +X; rotate Y by 90 deg so the circular face points straight back (+Z)
		baseMount.CFrame = upperTorso.CFrame * CFrame.new(0.54, 0.36, 0.54) * CFrame.Angles(0, math.rad(90), 0)
		baseMount.Parent = model

		local ring = Instance.new("Part")
		ring.Name = "IsacGlowRing"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.085, 0.30, 0.30)
		ring.Material = Enum.Material.Neon
		ring.Color = ShdUiTheme.Colors.SignalOrange
		ring.Massless = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.RootPriority = -127
		ring.CFrame = baseMount.CFrame * CFrame.new(0.008, 0, 0)
		ring.Parent = model

		local innerCap = Instance.new("Part")
		innerCap.Name = "IsacInnerCore"
		innerCap.Shape = Enum.PartType.Cylinder
		innerCap.Size = Vector3.new(0.095, 0.17, 0.17)
		innerCap.Material = Enum.Material.Metal
		innerCap.Reflectance = 0
		innerCap.Color = Color3.fromRGB(12, 15, 20)
		innerCap.Massless = true
		innerCap.CanCollide = false
		innerCap.CanQuery = false
		innerCap.CanTouch = false
		innerCap.CastShadow = false
		innerCap.RootPriority = -127
		innerCap.CFrame = baseMount.CFrame * CFrame.new(0.012, 0, 0)
		innerCap.Parent = model

		local light = Instance.new("PointLight")
		light.Name = "IsacSubtleGlow"
		light.Color = ShdUiTheme.Colors.SignalOrange
		light.Brightness = 0.75
		light.Range = 3.2
		light.Shadows = false
		light.Parent = ring

		local weldTorso = Instance.new("WeldConstraint")
		weldTorso.Part0 = upperTorso
		weldTorso.Part1 = baseMount
		weldTorso.Parent = baseMount

		local weldRing = Instance.new("WeldConstraint")
		weldRing.Part0 = baseMount
		weldRing.Part1 = ring
		weldRing.Parent = ring

		local weldCap = Instance.new("WeldConstraint")
		weldCap.Part0 = baseMount
		weldCap.Part1 = innerCap
		weldCap.Parent = innerCap

		model.Parent = char
		beaconModel = model
		outerRing = ring
		pointLight = light
		boundChar = char
	end

	local accum = 0.0
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			if destroyed then
				return
			end
			accum += dt
			if accum < 0.05 then
				return
			end
			accum = 0.0

			local char = localPlayer.Character
			if char ~= boundChar then
				if char then
					task.spawn(attachToCharacter, char)
				else
					destroyBeacon()
				end
				return
			end

			local ring = outerRing
			local light = pointLight
			if not char or not ring or not ring.Parent then
				return
			end

			local isBleeding = char:GetAttribute(LimbConfig.IsBleedingAttribute) == true
			local vit = char:GetAttribute(LimbConfig.VitalityRatioAttribute)
			local lowVitality = typeof(vit) == "number" and vit < 0.35
			local downed = char:GetAttribute(ATTR.DownedState)
			local isDowned = typeof(downed) == "string" and downed ~= "None"
			local wanted = localPlayer:GetAttribute(ATTR.WantedLevel)
			local isWanted = typeof(wanted) == "number" and wanted > 0
			local scanActive = if opts.IsFocusScanActive then opts.IsFocusScanActive() else false
			local scanCd = if opts.GetFocusScanCooldown then opts.GetFocusScanCooldown() else 0.0
			local zone = char:GetAttribute(ATTR.CurrentZone)

			local targetColor = ShdUiTheme.Colors.SignalOrange
			local pulseAlpha = 0.0

			if isBleeding or lowVitality or isDowned or isWanted or hasAnyBrokenLimb(char) then
				targetColor = ShdUiTheme.Colors.CriticalRed
				pulseAlpha = 0.5 * (1 + math.sin(os.clock() * 8.5))
			elseif zone == "SafeShelter" then
				targetColor = ShdUiTheme.Colors.SafeEmerald
			elseif scanActive then
				targetColor = ShdUiTheme.Colors.SignalOrange
				pulseAlpha = 0.35 * (1 + math.sin(os.clock() * 6.5))
			elseif scanCd > 0.05 then
				targetColor = ShdUiTheme.Colors.OrangeDim
				pulseAlpha = 0.45
			end

			ring.Color = targetColor
			ring.Transparency = 0.04 + pulseAlpha * 0.32
			if light then
				light.Color = targetColor
				light.Brightness = 0.55 + (1.0 - pulseAlpha) * 0.45
			end
		end)
	)

	if localPlayer.Character then
		task.spawn(attachToCharacter, localPlayer.Character)
	end
	table.insert(
		connections,
		localPlayer.CharacterAdded:Connect(function(char: Model)
			task.spawn(attachToCharacter, char)
		end)
	)
	table.insert(
		connections,
		localPlayer.CharacterRemoving:Connect(function()
			destroyBeacon()
		end)
	)

	local self: IsacShoulderBeaconClient = {
		Destroy = function(_self: IsacShoulderBeaconClient)
			if destroyed then
				return
			end
			destroyed = true
			for _, conn in connections do
				conn:Disconnect()
			end
			table.clear(connections)
			destroyBeacon()
		end,
	}
	return self
end

return IsacShoulderBeaconClient
