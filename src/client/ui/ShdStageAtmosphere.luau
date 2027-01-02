--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Workspace = game:GetService("Workspace")

local PerformanceTierClient = require(script.Parent:WaitForChild("PerformanceTierClient"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local TerminalScanObserverClient = require(script.Parent:WaitForChild("TerminalScanObserverClient"))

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
local DOF_NAME = "ShdArmoryDepthOfField"
local STAGE_ELEVATION_Y = 320.0
local ARMORY_ROOM_COLOR = Color3.fromRGB(17, 18, 20)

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

function ShdStageAtmosphere.new(): ShdStageAtmosphere
	local isActive = false
	local destroyed = false
	local spinAngleDeg = 0.0
	local currentBlend = 0.0

	local dofEffect: DepthOfFieldEffect? = nil
	local stagePropsFolder: Folder? = nil
	local floorPart: Part? = nil
	local floorGui: SurfaceGui? = nil
	local floorRotatingRing: Frame? = nil
	local dustPart: Part? = nil
	local dustEmitter: ParticleEmitter? = nil
	local holdBaseOrigin = Vector3.new(0, STAGE_ELEVATION_Y, 0)
	local stageOrigin = holdBaseOrigin
	local stageRootCFrame = CFrame.new(stageOrigin + Vector3.new(0, 3.0, 0))
	local armoryAvatar: Model? = nil
	local armoryAvatarRoot: BasePart? = nil
	local armorySource: Model? = nil
	local avatarPartPairs: { { Source: BasePart, View: BasePart, Idle: CFrame } } = {}
	local scanHud: BillboardGui? = nil
	local holdsPromptLock = false
	local disconnectPerfListener: (() -> ())? = nil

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

	local function applyBlendVisuals(b: number)
		local clamped = math.clamp(b, 0.0, 1.0)
		currentBlend = clamped
		local stageTier = PerformanceTierClient.GetSpec().StageEffects

		if dofEffect then
			dofEffect.FarIntensity = if stageTier == "Full" then (0.88 * clamped) else 0.0
			dofEffect.Enabled = (stageTier == "Full") and (clamped > 0.04)
		end
		if scanHud then
			scanHud.Enabled = clamped > 0.14
		end
		if floorGui then
			floorGui.Enabled = (stageTier ~= "Minimal") and (clamped > 0.14)
		end
		if dustEmitter then
			dustEmitter.Enabled = (stageTier == "Full") and (clamped > 0.42)
		end
	end

	local function cleanupProps()
		table.clear(avatarPartPairs)
		armoryAvatar = nil
		armoryAvatarRoot = nil
		armorySource = nil
		if scanHud then
			scanHud:Destroy()
			scanHud = nil
		end
		if floorGui then
			floorGui:Destroy()
			floorGui = nil
		end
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
		if dofEffect then
			dofEffect:Destroy()
			dofEffect = nil
		end
	end

	local function findCloneDescendant(sourceRoot: Model, cloneRoot: Model, sourceInst: Instance): Instance?
		local names: { string } = {}
		local current: Instance? = sourceInst
		while current and current ~= sourceRoot do
			table.insert(names, 1, current.Name)
			current = current.Parent
		end
		if current ~= sourceRoot then
			return nil
		end

		local cloneInst: Instance = cloneRoot
		for _, name in names do
			local child = cloneInst:FindFirstChild(name)
			if not child then
				return nil
			end
			cloneInst = child
		end
		return cloneInst
	end

	-- Neutral standing pose from the rig attachments, ignoring whatever animation is playing
	local function computeIdlePose(subject: Model, root: BasePart): { [BasePart]: CFrame }
		local pose: { [BasePart]: CFrame } = { [root] = CFrame.identity }
		local changed = true
		while changed do
			changed = false
			for _, joint in subject:GetDescendants() do
				if not (joint:IsA("Motor6D") or joint:IsA("Weld") or joint:IsA("WeldConstraint")) then
					continue
				end
				local j = joint :: any
				local a: BasePart?, b: BasePart? = j.Part0, j.Part1
				if not a or not b then
					continue
				end
				if pose[a] and not pose[b] then
					local pa = a:FindFirstChild(joint.Name .. "RigAttachment")
					local ca = b:FindFirstChild(joint.Name .. "RigAttachment")
					if joint:IsA("Motor6D") and pa and ca and pa:IsA("Attachment") and ca:IsA("Attachment") then
						pose[b] = pose[a] * pa.CFrame * ca.CFrame:Inverse()
					else
						pose[b] = pose[a] * a.CFrame:ToObjectSpace(b.CFrame)
					end
					changed = true
				elseif pose[b] and not pose[a] then
					pose[a] = pose[b] * b.CFrame:ToObjectSpace(a.CFrame)
					changed = true
				end
			end
		end
		return pose
	end

	local function buildArmoryAvatar(parentFolder: Folder, subject: Model)
		armorySource = subject
		local srcRoot = subject:FindFirstChild("HumanoidRootPart")
		if srcRoot and srcRoot:IsA("BasePart") then
			stageOrigin = Vector3.new(srcRoot.Position.X, srcRoot.Position.Y + STAGE_ELEVATION_Y, srcRoot.Position.Z)
			-- A fixed height sinks tall avatars, so measure root-to-sole per character
			local standHeight = 3.0
			local humanoid = subject:FindFirstChildOfClass("Humanoid")
			if humanoid then
				standHeight = humanoid.HipHeight + srcRoot.Size.Y * 0.5
			end
			for _, footName in { "LeftFoot", "RightFoot" } do
				local foot = subject:FindFirstChild(footName)
				if foot and foot:IsA("BasePart") then
					local cf, size = foot.CFrame, foot.Size
					local halfY = (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) * 0.5
					standHeight = math.max(standHeight, srcRoot.Position.Y - (cf.Position.Y - halfY))
				end
			end
			stageRootCFrame = CFrame.new(stageOrigin + Vector3.new(0, standHeight, 0))
		end
		local wasArchivable = subject.Archivable
		subject.Archivable = true
		local ok, cloneResult = pcall(function()
			return subject:Clone()
		end)
		subject.Archivable = wasArchivable
		if not ok or not cloneResult or not cloneResult:IsA("Model") then
			warn("[ShdStageAtmosphere] Failed to clone the local avatar for the Armory view.")
			return
		end

		local clone = cloneResult
		clone.Name = "ShdArmoryAvatar"
		local idlePose: { [BasePart]: CFrame } = {}
		if srcRoot and srcRoot:IsA("BasePart") then
			idlePose = computeIdlePose(subject, srcRoot)
		end
		for _, sourcePart in subject:GetDescendants() do
			if sourcePart:IsA("BasePart") then
				local viewPart = findCloneDescendant(subject, clone, sourcePart)
				if viewPart and viewPart:IsA("BasePart") then
					local idle = idlePose[sourcePart]
						or (if srcRoot and srcRoot:IsA("BasePart") then srcRoot.CFrame:ToObjectSpace(sourcePart.CFrame) else CFrame.identity)
					table.insert(avatarPartPairs, { Source = sourcePart, View = viewPart, Idle = idle })
				end
			end
		end

		for _, descendant in clone:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.CanQuery = false
				descendant.Massless = true
			elseif descendant:IsA("Humanoid") then
				descendant.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				descendant.EvaluateStateMachine = false
				descendant.PlatformStand = true
			elseif
				descendant:IsA("Script")
				or descendant:IsA("LocalScript")
				or descendant:IsA("ModuleScript")
				or descendant:IsA("Animator")
				or descendant:IsA("AnimationController")
				or descendant:IsA("JointInstance")
				or descendant:IsA("Constraint")
				or descendant:IsA("IKControl")
				or descendant:IsA("BillboardGui")
				or descendant:IsA("ProximityPrompt")
			then
				descendant:Destroy()
			end
		end

		clone.Parent = parentFolder
		clone:PivotTo(stageRootCFrame)
		local root = clone:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			clone:Destroy()
			table.clear(avatarPartPairs)
			warn("[ShdStageAtmosphere] Armory avatar clone has no HumanoidRootPart.")
			return
		end

		armoryAvatar = clone
		armoryAvatarRoot = root
		armorySource = subject
	end

	local function createRoomPart(
		parentFolder: Folder,
		name: string,
		size: Vector3,
		localCFrame: CFrame,
		color: Color3,
		material: Enum.Material
	): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(stageOrigin) * localCFrame
		part.Color = color
		part.Material = material
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = parentFolder
		return part
	end

	local function buildArmoryRoom(parentFolder: Folder)
		local roomMetal = Enum.Material.Metal
		local darkMetal = Enum.Material.DiamondPlate
		createRoomPart(parentFolder, "ArmorySideWallL", Vector3.new(0.5, 14, 32), CFrame.new(-14.25, 7, 0), ARMORY_ROOM_COLOR, darkMetal)
		createRoomPart(parentFolder, "ArmorySideWallR", Vector3.new(0.5, 14, 32), CFrame.new(14.25, 7, 0), ARMORY_ROOM_COLOR, darkMetal)
		createRoomPart(parentFolder, "ArmoryFrontWall", Vector3.new(29, 14, 0.5), CFrame.new(0, 7, -15.75), ARMORY_ROOM_COLOR, darkMetal)
		createRoomPart(parentFolder, "ArmoryCeiling", Vector3.new(29, 0.5, 32), CFrame.new(0, 14.25, 0), ARMORY_ROOM_COLOR, roomMetal)

		createRoomPart(
			parentFolder,
			"ArmoryFloor",
			Vector3.new(29, 0.5, 32),
			CFrame.new(0, -0.25, 0),
			Color3.fromRGB(26, 27, 29),
			roomMetal
		)
		createRoomPart(
			parentFolder,
			"ArmoryBackWall",
			Vector3.new(29, 14, 0.5),
			CFrame.new(0, 7, 15.75),
			ARMORY_ROOM_COLOR,
			darkMetal
		)

		for _, side in { -1, 1 } do
			local x = side * 11.6
			createRoomPart(
				parentFolder,
				"ArmoryRackFrame_" .. tostring(side),
				Vector3.new(0.35, 6.4, 8.0),
				CFrame.new(x, 3.4, 1.0),
				Color3.fromRGB(38, 53, 70),
				roomMetal
			)
			for shelf = 1, 3 do
				createRoomPart(
					parentFolder,
					"ArmoryRackShelf_" .. tostring(side) .. "_" .. tostring(shelf),
					Vector3.new(2.2, 0.16, 7.6),
					CFrame.new(x - side * 1.0, 1.0 + shelf * 1.55, 1.0),
					Color3.fromRGB(33, 34, 36),
					darkMetal
				)
			end
			createRoomPart(
				parentFolder,
				"ArmoryRackLight_" .. tostring(side),
				Vector3.new(0.08, 0.12, 7.6),
				CFrame.new(x - side * 1.0, 6.0, 1.0),
				-- Steel, because a glowing strip here shows through the menu panel
				Color3.fromRGB(58, 60, 64),
				darkMetal
			)
		end

		createRoomPart(
			parentFolder,
			"ArmoryBackAccent",
			-- Ends behind the character, so the glow never runs through the menu text
			Vector3.new(9, 0.12, 0.12),
			CFrame.new(4.5, 11.4, 15.35),
			ShdUiTheme.Colors.SignalOrange,
			Enum.Material.Neon
		)

		local ceilingPanel = createRoomPart(
			parentFolder,
			"ArmoryCeilingPanel",
			Vector3.new(6, 0.08, 2),
			CFrame.new(0, 13.95, 0),
			Color3.fromRGB(155, 204, 222),
			Enum.Material.Neon
		)
		local roomLight = Instance.new("PointLight")
		roomLight.Color = Color3.fromRGB(174, 209, 230)
		roomLight.Brightness = 1.2
		roomLight.Range = 26
		roomLight.Shadows = false
		roomLight.Parent = ceilingPanel
	end

	local function buildStageProps(subject: Model)
		cleanupProps()
		local rootFolder = getStageFolder()
		local props = Instance.new("Folder")
		props.Name = "ShdArmoryStageProps"
		props.Parent = rootFolder
		stagePropsFolder = props

		local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		buildArmoryAvatar(props, subject)
		buildArmoryRoom(props)

		-- The SHD floor ring centers the local avatar within the Armory presentation space.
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

		-- Low-rate motes add room depth without obscuring the avatar silhouette.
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

	disconnectPerfListener = PerformanceTierClient.OnChanged(function(_presetId, _spec)
		if destroyed or not isActive then
			return
		end
		syncDofForTier()
		applyBlendVisuals(currentBlend)
	end)

	local self: ShdStageAtmosphere = {
		SetActive = function(_self: ShdStageAtmosphere, active: boolean, _subject: Model?)
			if destroyed or isActive == active then
				return
			end
			isActive = active

			if active then
				cleanupLightingImmediate()
				syncDofForTier()

				acquirePromptLock()
				local char = localPlayer.Character
				if char then
					buildStageProps(char)
				end
			else
				currentBlend = 0.0
				releasePromptLock()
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
		Step = function(_self: ShdStageAtmosphere, dt: number, _subject: Model?)
			if destroyed or not isActive then
				return
			end
			local char = localPlayer.Character
			local cam = Workspace.CurrentCamera
			if not char or not cam then
				return
			end

			if not stagePropsFolder or armorySource ~= char then
				buildStageProps(char)
			end

			local sourceRoot = char:FindFirstChild("HumanoidRootPart")
			if not sourceRoot or not sourceRoot:IsA("BasePart") or not armoryAvatarRoot then
				return
			end

			for _, pair in avatarPartPairs do
				if pair.Source.Parent and pair.View.Parent then
					pair.View.CFrame = stageRootCFrame * pair.Idle
					pair.View.Transparency = pair.Source.Transparency
					pair.View.LocalTransparencyModifier = pair.Source.LocalTransparencyModifier
				end
			end

			local centerPos = armoryAvatarRoot.Position
			local camCF = cam.CFrame
			local camPos = camCF.Position

			if dofEffect then
				dofEffect.FocusDistance = math.clamp((camPos - centerPos).Magnitude * 0.68, 3.0, 18.0)
			end

			spinAngleDeg = (spinAngleDeg + dt * 9.0) % 360.0
			if ProximityPromptService.Enabled then
				ProximityPromptService.Enabled = false
			end
			applyBlendVisuals(currentBlend)

			if floorPart then
				floorPart.CFrame = CFrame.new(stageOrigin.X, stageOrigin.Y + 0.012, stageOrigin.Z)
			end
			if dustPart then
				dustPart.CFrame = CFrame.new(centerPos + Vector3.new(0, 0.8, 0))
			end
			if floorRotatingRing then
				floorRotatingRing.Rotation = spinAngleDeg
			end

		end,
		GetStagePivot = function(_self: ShdStageAtmosphere): CFrame?
			return if isActive and armoryAvatarRoot then stageRootCFrame else nil
		end,
		GetStageMannequin = function(_self: ShdStageAtmosphere): Model?
			return if isActive then armoryAvatar else nil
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
			cleanupProps()
			cleanupLightingImmediate()
		end,
	}

	return self
end

return ShdStageAtmosphere
