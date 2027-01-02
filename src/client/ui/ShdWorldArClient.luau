--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local PerformanceTierClient = require(script.Parent:WaitForChild("PerformanceTierClient"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))

export type ShdStageAtmosphere = {
	SetActive: (self: ShdStageAtmosphere, active: boolean, subject: Model?) -> (),
	SetBlend: (self: ShdStageAtmosphere, blend: number) -> (),
	Step: (self: ShdStageAtmosphere, dt: number, subject: Model?) -> (),
	GetStagePivot: (self: ShdStageAtmosphere) -> CFrame?,
	GetStageMannequin: (self: ShdStageAtmosphere) -> Model?,
	Destroy: (self: ShdStageAtmosphere) -> (),
}

local ShdStageAtmosphere = {}
local localPlayer = Players.LocalPlayer

local STAGE_FOLDER_NAME = "ShdClientHoloStage"
local WIREFRAME_PULSE_DURATION = 0.42
local LEGACY_CC_NAME = "ShdStageColorCorrection"
local DOF_NAME = "ShdStageDepthOfField"
local BACKDROP_OBSIDIAN = Color3.fromRGB(8, 9, 11)
local BACKDROP_TARGET_ALPHA = 0.14

local R15_LIMB_NAMES: { string } = {
	"Head",
	"UpperTorso",
	"LowerTorso",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

local function getStageFolder(): Folder
	local existing = Workspace:FindFirstChild(STAGE_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = STAGE_FOLDER_NAME
	f.Parent = Workspace
	return f
end

local function makeWorldRaycastParams(subject: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludes: { Instance } = { subject }
	local stageF = Workspace:FindFirstChild(STAGE_FOLDER_NAME)
	if stageF then
		table.insert(excludes, stageF)
	end
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	return params
end

local function sampleGroundBelow(subject: Model, originPos: Vector3): number
	local params = makeWorldRaycastParams(subject)
	local hit = Workspace:Raycast(originPos + Vector3.new(0, 1.5, 0), Vector3.new(0, -14.0, 0), params)
	if hit then
		return hit.Position.Y + 0.04
	end
	return originPos.Y - 2.95
end

function ShdStageAtmosphere.new(): ShdStageAtmosphere
	local isActive = false
	local destroyed = false
	local spinAngleDeg = 0.0
	local currentBlend = 0.0

	local dofEffect: DepthOfFieldEffect? = nil
	local stagePropsFolder: Folder? = nil
	local rearBackdropPart: Part? = nil
	local groundMaskPart: Part? = nil
	local floorPart: Part? = nil
	local floorGui: SurfaceGui? = nil
	local floorRotatingRing: Frame? = nil
	local dustPart: Part? = nil
	local dustEmitter: ParticleEmitter? = nil
	local echoModel: Model? = nil
	local echoParts: { [string]: BasePart } = {}
	local echoSubject: Model? = nil
	local suppressedBillboards: { [BillboardGui]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local suppressedHumanoids: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = setmetatable({}, { __mode = "k" }) :: any
	local fadedWorldParts: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
	local seenCorridorParts: { [BasePart]: boolean } = {}
	local holdsPromptLock = false
	local npcSuppressAccum = 0.0
	local corridorFadeAccum = 0.0
	local disconnectPerfListener: (() -> ())? = nil

	local function resolveVoidStagePivot(): CFrame?
		if stagePropsFolder then
			local pv = stagePropsFolder:GetAttribute("VoidStagePivot")
			if typeof(pv) == "CFrame" then
				return pv
			end
		end
		local rootF = Workspace:FindFirstChild(STAGE_FOLDER_NAME)
		if rootF then
			local pv = rootF:GetAttribute("VoidStagePivot")
			if typeof(pv) == "CFrame" then
				return pv
			end
		end
		return nil
	end

	local function resolveStageMannequin(): Model?
		if stagePropsFolder then
			local m = stagePropsFolder:FindFirstChild("ShdMenuMannequin")
			if m and m:IsA("Model") then
				return m
			end
		end
		local rootF = Workspace:FindFirstChild(STAGE_FOLDER_NAME)
		if rootF then
			local m = rootF:FindFirstChild("ShdMenuMannequin")
			if m and m:IsA("Model") then
				return m
			end
		end
		return nil
	end

	local function acquirePromptLock()
		if holdsPromptLock then
			return
		end
		holdsPromptLock = true
		local countAttr = localPlayer:GetAttribute("ShdPromptLockCount")
		local nextCount = (if typeof(countAttr) == "number" then countAttr else 0) + 1
		localPlayer:SetAttribute("ShdPromptLockCount", nextCount)
		ProximityPromptService.Enabled = false
	end

	local function releasePromptLock()
		if not holdsPromptLock then
			return
		end
		holdsPromptLock = false
		local countAttr = localPlayer:GetAttribute("ShdPromptLockCount")
		local nextCount = math.max(0, (if typeof(countAttr) == "number" then countAttr else 1) - 1)
		localPlayer:SetAttribute("ShdPromptLockCount", nextCount)
		if nextCount <= 0 then
			ProximityPromptService.Enabled = true
		end
	end

	local function restoreSuppressedHumanoids()
		for hum, prevDistType in suppressedHumanoids do
			if hum.Parent then
				hum.DisplayDistanceType = prevDistType
			end
		end
		table.clear(suppressedHumanoids)
	end

	local function suppressHumanoidModel(model: Instance, subject: Model?)
		if not model:IsA("Model") or model == subject then
			return
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum then
			return
		end
		if suppressedHumanoids[hum] == nil and hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			suppressedHumanoids[hum] = hum.DisplayDistanceType
		end
		if hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end

	-- O(K) over Players and top-level Workspace Models instead of scanning 7,000+ city descendants
	local function suppressOtherHumanoids(subject: Model?)
		for _, plr in Players:GetPlayers() do
			if plr.Character then
				suppressHumanoidModel(plr.Character, subject)
			end
		end
		for _, child in Workspace:GetChildren() do
			if child:IsA("Model") then
				suppressHumanoidModel(child, subject)
			end
		end
	end

	local function restoreFadedWorldParts()
		for part, origModifier in fadedWorldParts do
			if part.Parent then
				part.LocalTransparencyModifier = origModifier
			end
		end
		table.clear(fadedWorldParts)
		table.clear(seenCorridorParts)
	end

	-- Auto-fades workbenches (e.g. PerkBench), crates, and props inside the camera-to-avatar corridor
	local function updateCorridorObstructionFade(subject: Model, camPos: Vector3, centerPos: Vector3, groundY: number)
		table.clear(seenCorridorParts)
		local toSubject = centerPos - camPos
		local dist = toSubject.Magnitude
		if dist > 0.25 then
			local dir = toSubject / dist
			local stageF = Workspace:FindFirstChild(STAGE_FOLDER_NAME)
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Exclude
			local excludes: { Instance } = { subject }
			if stageF then
				table.insert(excludes, stageF)
			end
			overlap.FilterDescendantsInstances = excludes

			local corridorLen = dist + 1.15
			local midPos = camPos + dir * (corridorLen * 0.5 - 0.15)
			local corridorCF = CFrame.lookAt(midPos, midPos + dir, Vector3.yAxis)
			local hits = Workspace:GetPartBoundsInBox(corridorCF, Vector3.new(5.2, 6.6, corridorLen), overlap)
			local fadeAlpha = math.clamp(currentBlend * 0.96, 0.0, 0.96)

			for _, part in hits do
				local isFloorSlab = (part.Position.Y + part.Size.Y * 0.5 <= groundY + 0.35)
					and (part.Size.X >= 14.0 or part.Size.Z >= 14.0)
				if not isFloorSlab and part.Transparency < 0.98 then
					seenCorridorParts[part] = true
					if fadedWorldParts[part] == nil then
						fadedWorldParts[part] = part.LocalTransparencyModifier
					end
					part.LocalTransparencyModifier = math.max(fadedWorldParts[part], fadeAlpha)
				end
			end
		end

		for part, origModifier in fadedWorldParts do
			if not seenCorridorParts[part] then
				if part.Parent then
					part.LocalTransparencyModifier = origModifier
				end
				fadedWorldParts[part] = nil
			end
		end
	end

	local function restoreSuppressedBillboards()
		for bg in suppressedBillboards do
			if bg.Parent then
				bg.Enabled = true
			end
		end
		table.clear(suppressedBillboards)
	end

	-- Strictly suppress persistent tagged world markers so transient combat reticles in PlayerGui are never resurrected on close
	local function suppressWorldBillboards()
		local stageF = Workspace:FindFirstChild(STAGE_FOLDER_NAME)
		for _, inst in CollectionService:GetTagged("ShdWorldBillboard") do
			if inst:IsA("BillboardGui") and inst.Enabled then
				if not (stageF and inst:IsDescendantOf(stageF)) then
					suppressedBillboards[inst] = true
					inst.Enabled = false
				end
			end
		end
	end

	local function applyBlendVisuals(b: number)
		local clamped = math.clamp(b, 0.0, 1.0)
		currentBlend = clamped
		local stageTier = PerformanceTierClient.GetSpec().StageEffects

		local backdropTrans = 1.0 - (1.0 - BACKDROP_TARGET_ALPHA) * clamped
		if rearBackdropPart then
			rearBackdropPart.Transparency = backdropTrans
		end
		if groundMaskPart then
			groundMaskPart.Transparency = backdropTrans
		end
		if dofEffect then
			dofEffect.FarIntensity = if stageTier == "Full" then (0.88 * clamped) else 0.0
			dofEffect.Enabled = (stageTier == "Full") and (clamped > 0.04)
		end
		if floorGui then
			floorGui.Enabled = (stageTier ~= "Minimal") and (clamped > 0.14)
		end
		if dustEmitter then
			dustEmitter.Enabled = (stageTier == "Full") and (clamped > 0.42)
		end

		local viewMode = localPlayer:GetAttribute("ShdStageViewMode")
		local hideEcho = (stageTier ~= "Full")
			or UserInputService.TouchEnabled
			or viewMode == "Backpack"
			or viewMode == "MobileLeft"
			or viewMode == "AR"
		local echoFade = if hideEcho then 0.0 else math.clamp((clamped - 0.36) / 0.64, 0.0, 1.0)
		local echoTrans = 1.0 - 0.74 * echoFade
		for _, echoLimb in echoParts do
			echoLimb.Transparency = echoTrans
		end
	end

	local function cleanupProps()
		table.clear(echoParts)
		echoSubject = nil
		if echoModel then
			echoModel:Destroy()
			echoModel = nil
		end
		if floorGui then
			floorGui:Destroy()
			floorGui = nil
		end
		rearBackdropPart = nil
		groundMaskPart = nil
		floorRotatingRing = nil
		floorPart = nil
		dustPart = nil
		dustEmitter = nil
		if stagePropsFolder then
			stagePropsFolder:Destroy()
			stagePropsFolder = nil
		end
	end

	local function cleanupLightingImmediate()
		for _, child in Lighting:GetChildren() do
			if child.Name == LEGACY_CC_NAME or child.Name == DOF_NAME then
				child:Destroy()
			end
		end
		dofEffect = nil
	end

	local function buildHoloEcho(parentFolder: Folder, subject: Model)
		table.clear(echoParts)
		if echoModel then
			echoModel:Destroy()
			echoModel = nil
		end
		echoSubject = subject
		local newEchoModel = Instance.new("Model")
		newEchoModel.Name = "ShdOrangeHoloEcho"
		newEchoModel.Parent = parentFolder
		echoModel = newEchoModel

		for _, limbName in R15_LIMB_NAMES do
			local src = subject:FindFirstChild(limbName)
			if src and src:IsA("BasePart") then
				local ok, cloned = pcall(function()
					return src:Clone()
				end)
				if ok and cloned and cloned:IsA("BasePart") then
					for _, desc in cloned:GetDescendants() do
						if not desc:IsA("SpecialMesh") then
							desc:Destroy()
						end
					end
					cloned.Name = "Echo_" .. limbName
					cloned.Anchored = true
					cloned.CanCollide = false
					cloned.CanTouch = false
					cloned.CanQuery = false
					cloned.CastShadow = false
					cloned.Massless = true
					cloned.Material = Enum.Material.ForceField
					cloned.Color = ShdUiTheme.Colors.SignalOrange
					cloned.Transparency = 1.0
					if cloned:IsA("MeshPart") then
						cloned.TextureID = ""
					end
					cloned.Parent = newEchoModel
					echoParts[limbName] = cloned
				end
			end
		end
	end

	local function buildStageProps(subject: Model)
		cleanupProps()
		local rootFolder = getStageFolder()
		local props = Instance.new("Folder")
		props.Name = "AgentStageProps"
		props.Parent = rootFolder
		stagePropsFolder = props

		local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")

		-- 1A. Hardware Z-Buffered Unlit 3D Rear Obsidian Backdrop: zero spawned lights so character keeps 100% natural lighting
		local rbp = Instance.new("Part")
		rbp.Name = "ShdRearBackdropPart"
		rbp.Size = Vector3.new(64, 40, 0.04)
		rbp.Material = Enum.Material.Neon
		rbp.Color = BACKDROP_OBSIDIAN
		rbp.Transparency = 1.0
		rbp.Anchored = true
		rbp.CanCollide = false
		rbp.CanTouch = false
		rbp.CanQuery = false
		rbp.CastShadow = false
		rbp.Parent = props
		rearBackdropPart = rbp

		-- 1B. Matching Unlit Horizontal Ground Cyclorama Mask (identical color & alpha = zero ground seam)
		local gmp = Instance.new("Part")
		gmp.Name = "ShdGroundCycloramaPart"
		gmp.Size = Vector3.new(64, 0.02, 12)
		gmp.Material = Enum.Material.Neon
		gmp.Color = BACKDROP_OBSIDIAN
		gmp.Transparency = 1.0
		gmp.Anchored = true
		gmp.CanCollide = false
		gmp.CanTouch = false
		gmp.CanQuery = false
		gmp.CastShadow = false
		gmp.Parent = props
		groundMaskPart = gmp

		-- 2. Projected 3D SHD Circular Floor Ring beneath the character's boots
		local fp = Instance.new("Part")
		fp.Name = "ShdFloorProjectionPart"
		fp.Size = Vector3.new(6.8, 0.02, 6.8)
		fp.Transparency = 1
		fp.Anchored = true
		fp.CanCollide = false
		fp.CanTouch = false
		fp.CanQuery = false
		fp.CastShadow = false
		fp.Parent = props
		floorPart = fp

		local fg = Instance.new("SurfaceGui")
		fg.Name = "ShdFloorRingSurface"
		fg.Adornee = fp
		fg.Face = Enum.NormalId.Top
		fg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		fg.CanvasSize = Vector2.new(520, 520)
		fg.AlwaysOnTop = false
		fg.LightInfluence = 0
		fg.Brightness = 1.85
		fg.Active = false
		fg.Enabled = false
		fg.ResetOnSpawn = false
		fg.Parent = playerGui or fp
		floorGui = fg

		local outerRing = Instance.new("Frame")
		outerRing.AnchorPoint = Vector2.new(0.5, 0.5)
		outerRing.Position = UDim2.fromScale(0.5, 0.5)
		outerRing.Size = UDim2.fromOffset(486, 486)
		outerRing.BackgroundColor3 = Color3.fromRGB(28, 40, 58)
		outerRing.BackgroundTransparency = 0.88
		outerRing.BorderSizePixel = 0
		outerRing.Parent = fg
		local c1 = Instance.new("UICorner")
		c1.CornerRadius = UDim.new(1, 0)
		c1.Parent = outerRing
		ShdUiTheme.AddStroke(outerRing, ShdUiTheme.Colors.SignalOrange, 2.2, 0.14)

		local midRing = Instance.new("Frame")
		midRing.AnchorPoint = Vector2.new(0.5, 0.5)
		midRing.Position = UDim2.fromScale(0.5, 0.5)
		midRing.Size = UDim2.fromOffset(382, 382)
		midRing.BackgroundTransparency = 1
		midRing.BorderSizePixel = 0
		midRing.Parent = fg
		local c2 = Instance.new("UICorner")
		c2.CornerRadius = UDim.new(1, 0)
		c2.Parent = midRing
		ShdUiTheme.AddStroke(midRing, ShdUiTheme.Colors.TextPrimary, 1, 0.52)
		floorRotatingRing = midRing

		for i = 0, 7 do
			local ang = math.rad(i * 45)
			local r = 186
			local tx = 191 + math.cos(ang) * r
			local ty = 191 + math.sin(ang) * r
			local tick = Instance.new("Frame")
			tick.AnchorPoint = Vector2.new(0.5, 0.5)
			tick.Position = UDim2.fromOffset(tx, ty)
			tick.Size = if i % 2 == 0 then UDim2.fromOffset(14, 3) else UDim2.fromOffset(8, 2)
			tick.Rotation = i * 45
			tick.BackgroundColor3 = if i % 2 == 0 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextPrimary
			tick.BackgroundTransparency = 0.16
			tick.BorderSizePixel = 0
			tick.Parent = midRing
		end

		local innerRing = Instance.new("Frame")
		innerRing.AnchorPoint = Vector2.new(0.5, 0.5)
		innerRing.Position = UDim2.fromScale(0.5, 0.5)
		innerRing.Size = UDim2.fromOffset(236, 236)
		innerRing.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		innerRing.BackgroundTransparency = 0.92
		innerRing.BorderSizePixel = 0
		innerRing.Parent = fg
		local c3 = Instance.new("UICorner")
		c3.CornerRadius = UDim.new(1, 0)
		c3.Parent = innerRing
		ShdUiTheme.AddStroke(innerRing, ShdUiTheme.Colors.SignalOrange, 1.5, 0.30)

		local crossH = Instance.new("Frame")
		crossH.AnchorPoint = Vector2.new(0.5, 0.5)
		crossH.Position = UDim2.fromScale(0.5, 0.5)
		crossH.Size = UDim2.fromOffset(480, 1)
		crossH.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		crossH.BackgroundTransparency = 0.72
		crossH.BorderSizePixel = 0
		crossH.Parent = fg

		local crossV = Instance.new("Frame")
		crossV.AnchorPoint = Vector2.new(0.5, 0.5)
		crossV.Position = UDim2.fromScale(0.5, 0.5)
		crossV.Size = UDim2.fromOffset(1, 480)
		crossV.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		crossV.BackgroundTransparency = 0.72
		crossV.BorderSizePixel = 0
		crossV.Parent = fg

		-- 3. Subtle SHD Holographic Dust Motes (character uses 100% natural world lighting)
		local dp = Instance.new("Part")
		dp.Name = "ShdHoloDustVolume"
		dp.Size = Vector3.new(10, 7, 5)
		dp.Transparency = 1
		dp.Anchored = true
		dp.CanCollide = false
		dp.CanTouch = false
		dp.CanQuery = false
		dp.CastShadow = false
		dp.Parent = props
		dustPart = dp

		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "HoloSnowMotes"
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Enabled = false
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 174, 96)),
			ColorSequenceKeypoint.new(1, ShdUiTheme.Colors.SignalOrange),
		})
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.02),
			NumberSequenceKeypoint.new(0.4, 0.048),
			NumberSequenceKeypoint.new(1, 0.015),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.2, 0.30),
			NumberSequenceKeypoint.new(0.8, 0.40),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		emitter.Lifetime = NumberRange.new(2.2, 3.8)
		emitter.Rate = 22
		emitter.Speed = NumberRange.new(0.22, 0.65)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Parent = dp
		dustEmitter = emitter

		-- 4. Right-Side Orange ForceField Hologram Echo Silhouette (only allocated when Full stage FX is selected)
		if PerformanceTierClient.GetSpec().StageEffects == "Full" and not UserInputService.TouchEnabled then
			buildHoloEcho(props, subject)
		end

		applyBlendVisuals(currentBlend)
	end

	local function syncDofForTier()
		if not isActive then
			return
		end
		local wantDof = PerformanceTierClient.GetSpec().StageEffects == "Full"
		if wantDof and not dofEffect then
			local dof = Instance.new("DepthOfFieldEffect")
			dof.Name = DOF_NAME
			dof.FocusDistance = 6.2
			dof.InFocusRadius = 7.2
			dof.FarIntensity = 0
			dof.NearIntensity = 0
			dof.Parent = Lighting
			dofEffect = dof
		elseif not wantDof and dofEffect then
			cleanupLightingImmediate()
		end
	end

	disconnectPerfListener = PerformanceTierClient.OnChanged(function(_presetId, spec)
		if destroyed or not isActive then
			return
		end
		syncDofForTier()
		if spec.StageEffects == "Full" and not UserInputService.TouchEnabled then
			local char = localPlayer.Character
			if stagePropsFolder and char and next(echoParts) == nil then
				buildHoloEcho(stagePropsFolder, char)
			end
		elseif echoModel then
			table.clear(echoParts)
			echoSubject = nil
			echoModel:Destroy()
			echoModel = nil
		end
		applyBlendVisuals(currentBlend)
	end)

	local self: ShdStageAtmosphere = {
		SetActive = function(_self: ShdStageAtmosphere, active: boolean, subject: Model?)
			if destroyed then
				return
			end
			if isActive == active then
				if active then
					acquirePromptLock()
					suppressWorldBillboards()
					local char = subject or localPlayer.Character
					if char then
						suppressOtherHumanoids(char)
					end
					applyBlendVisuals(currentBlend)
				end
				return
			end
			isActive = active

			if active then
				cleanupLightingImmediate()
				syncDofForTier()

				acquirePromptLock()
				suppressWorldBillboards()
				local char = subject or localPlayer.Character
				if char then
					suppressOtherHumanoids(char)
					buildStageProps(char)
					corridorFadeAccum = 1.0
				end
			else
				currentBlend = 0.0
				releasePromptLock()
				restoreFadedWorldParts()
				restoreSuppressedHumanoids()
				restoreSuppressedBillboards()
				cleanupProps()
				cleanupLightingImmediate()
			end
		end,
		SetBlend = function(_self: ShdStageAtmosphere, blend: number)
			if destroyed or not isActive then
				return
			end
			applyBlendVisuals(blend)
		end,
		Step = function(_self: ShdStageAtmosphere, dt: number, subject: Model?)
			if destroyed or not isActive then
				return
			end
			local char = subject or localPlayer.Character
			local cam = Workspace.CurrentCamera
			if not char or not cam then
				return
			end

			if not stagePropsFolder then
				buildStageProps(char)
			elseif PerformanceTierClient.GetSpec().StageEffects == "Full" and not UserInputService.TouchEnabled and echoSubject ~= char then
				buildHoloEcho(stagePropsFolder, char)
				applyBlendVisuals(currentBlend)
			end

			local hrp = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso")
			if not hrp or not hrp:IsA("BasePart") then
				return
			end

			local centerPos = hrp.Position
			local camCF = cam.CFrame
			local camPos = camCF.Position

			if dofEffect then
				dofEffect.FocusDistance = math.clamp((camPos - centerPos).Magnitude * 0.68, 3.0, 18.0)
			end

			local groundY = sampleGroundBelow(char, centerPos)
			spinAngleDeg = (spinAngleDeg + dt * 9.0) % 360.0
			if ProximityPromptService.Enabled then
				ProximityPromptService.Enabled = false
			end
			npcSuppressAccum += dt
			if npcSuppressAccum >= 0.25 then
				npcSuppressAccum = 0.0
				suppressOtherHumanoids(char)
			end
			corridorFadeAccum += dt
			if corridorFadeAccum >= 0.083 then
				corridorFadeAccum = 0.0
				updateCorridorObstructionFade(char, camPos, centerPos, groundY)
			end
			applyBlendVisuals(currentBlend)

			local flatDelta = Vector3.new(centerPos.X - camPos.X, 0, centerPos.Z - camPos.Z)
			local horizCharDist = flatDelta.Magnitude
			local lookFlat = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
			local flatForward = if horizCharDist > 0.05
				then (flatDelta / horizCharDist)
				elseif lookFlat.Magnitude > 0.001 then (lookFlat / lookFlat.Magnitude)
				else Vector3.new(0, 0, -1)

			local rearClearance = 3.65
			local rearHit = Workspace:Raycast(
				centerPos + Vector3.new(0, 1.0, 0),
				flatForward * 3.85,
				makeWorldRaycastParams(char)
			)
			if rearHit then
				rearClearance = math.clamp(rearHit.Distance - 0.12, 1.35, 3.65)
			end

			local backdropHorizDist = math.max(horizCharDist + rearClearance, 4.5)

			if rearBackdropPart then
				local rearAnchor = Vector3.new(camPos.X, centerPos.Y + 2.0, camPos.Z) + flatForward * backdropHorizDist
				rearBackdropPart.CFrame = CFrame.lookAt(rearAnchor, rearAnchor - flatForward, Vector3.new(0, 1, 0))
			end

			if groundMaskPart then
				local startDist = 0.8
				local groundDepth = math.max(2.0, backdropHorizDist - startDist)
				local midDist = (startDist + backdropHorizDist) * 0.5
				local groundMid = Vector3.new(camPos.X, groundY, camPos.Z) + flatForward * midDist
				groundMaskPart.Size = Vector3.new(64, 0.02, groundDepth)
				groundMaskPart.CFrame = CFrame.lookAt(groundMid, groundMid + flatForward, Vector3.new(0, 1, 0))
			end

			local voidPivot = resolveVoidStagePivot()
			if voidPivot then
				if floorPart then
					floorPart.CFrame = CFrame.new(voidPivot.Position.X, voidPivot.Position.Y - 3.35, voidPivot.Position.Z)
				end
				if dustPart then
					dustPart.CFrame = CFrame.lookAt(
						voidPivot.Position + Vector3.new(0, 0.8, 0) - flatForward * 0.4,
						voidPivot.Position + Vector3.new(0, 0.8, 0) - flatForward * 1.4,
						Vector3.new(0, 1, 0)
					)
				end
				local mannequin = resolveStageMannequin()
				if mannequin then
					for _, limbName in R15_LIMB_NAMES do
						local liveLimb = char:FindFirstChild(limbName)
						local cloneLimb = mannequin:FindFirstChild(limbName)
						if liveLimb and liveLimb:IsA("BasePart") and cloneLimb and cloneLimb:IsA("BasePart") then
							cloneLimb.CFrame = voidPivot * hrp.CFrame:ToObjectSpace(liveLimb.CFrame)
						end
					end
				end
			else
				if floorPart then
					floorPart.CFrame = CFrame.new(centerPos.X, groundY + 0.06, centerPos.Z)
				end
				if dustPart then
					dustPart.CFrame = CFrame.lookAt(
						centerPos + Vector3.new(0, 0.8, 0) - flatForward * 0.4,
						centerPos + Vector3.new(0, 0.8, 0) - flatForward * 1.4,
						Vector3.new(0, 1, 0)
					)
				end
			end
			if floorRotatingRing then
				floorRotatingRing.Rotation = spinAngleDeg
			end

			local echoBackDepth = math.min(1.35, math.max(0.45, rearClearance - 0.55))
			local echoOffset = camCF.RightVector * 5.25 + flatForward * echoBackDepth + Vector3.new(0, 0.12, 0)
			local echoYawTurn = CFrame.Angles(0, math.rad(-18), 0)
			for limbName, echoLimb in echoParts do
				local liveLimb = char:FindFirstChild(limbName)
				if liveLimb and liveLimb:IsA("BasePart") then
					local relCF = hrp.CFrame:ToObjectSpace(liveLimb.CFrame)
					local baseEchoRoot = CFrame.new(hrp.Position + echoOffset) * hrp.CFrame.Rotation * echoYawTurn
					echoLimb.CFrame = baseEchoRoot * relCF
				end
			end
		end,
		GetStagePivot = function(_self: ShdStageAtmosphere): CFrame?
			if not isActive then
				return nil
			end
			return resolveVoidStagePivot()
		end,
		GetStageMannequin = function(_self: ShdStageAtmosphere): Model?
			if not isActive then
				return nil
			end
			return resolveStageMannequin()
		end,
		Destroy = function(_self: ShdStageAtmosphere)
			if destroyed then
				return
			end
			destroyed = true
			isActive = false
			currentBlend = 0.0
			if disconnectPerfListener then
				disconnectPerfListener()
				disconnectPerfListener = nil
			end
			releasePromptLock()
			restoreFadedWorldParts()
			restoreSuppressedHumanoids()
			restoreSuppressedBillboards()
			cleanupProps()
			cleanupLightingImmediate()
		end,
	}

	return self
end

return ShdStageAtmosphere