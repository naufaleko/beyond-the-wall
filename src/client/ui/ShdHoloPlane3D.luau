--!strict

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PerformanceTierClient = require(script.Parent:WaitForChild("PerformanceTierClient"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))

export type HoloPlaneConfig = {
	Name: string,
	CanvasSize: Vector2,
	BaseSizeStuds: Vector2,
	ParallaxDepthStuds: number?,
	AccentColor: Color3?,
	EnableBackPlane: boolean?,
	EnableTether: boolean?,
	Interactive: boolean?,
}

export type HoloPlane3D = {
	Root: Frame,
	BackRoot: Frame?,
	FrontGui: SurfaceGui,
	BackGui: SurfaceGui?,
	FrontPart: Part,
	BackPart: Part?,
	SetVisible: (self: HoloPlane3D, visible: boolean) -> (),
	SetLiteMode: (self: HoloPlane3D, lite: boolean, showTether: boolean?) -> (),
	SetInteractive: (self: HoloPlane3D, interactive: boolean) -> (),
	SetCanvasAndStuds: (self: HoloPlane3D, canvasSize: Vector2, sizeStuds: Vector2) -> (),
	SetTransform: (self: HoloPlane3D, frontCFrame: CFrame, sizeStuds: Vector2?) -> (),
	UpdateTether: (self: HoloPlane3D, worldOrigin: Vector3?, planeLocalAttach: Vector3?, color: Color3?) -> (),
	SetAccentColor: (self: HoloPlane3D, color: Color3) -> (),
	Destroy: (self: HoloPlane3D) -> (),
}

local ShdHoloPlane3D = {}
local localPlayer = Players.LocalPlayer

local STAGE_FOLDER_NAME = "ShdClientHoloStage"

local function getOrCreateStageFolder(): Folder
	local existing = Workspace:FindFirstChild(STAGE_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = STAGE_FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

local function createInvisiblePlanePart(parent: Instance, name: string, size2D: Vector2): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(math.max(0.1, size2D.X), math.max(0.1, size2D.Y), 0.02)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function createRegistrationCross(parent: Instance, name: string, pos: UDim2, anchor: Vector2, color: Color3): { Frame }
	local h = Instance.new("Frame")
	h.Name = name .. "_H"
	h.AnchorPoint = anchor
	h.Position = pos
	h.Size = UDim2.fromOffset(9, 1)
	h.BackgroundColor3 = color
	h.BackgroundTransparency = 0.34
	h.BorderSizePixel = 0
	h.Parent = parent

	local v = Instance.new("Frame")
	v.Name = name .. "_V"
	v.AnchorPoint = anchor
	v.Position = pos
	v.Size = UDim2.fromOffset(1, 9)
	v.BackgroundColor3 = color
	v.BackgroundTransparency = 0.34
	v.BorderSizePixel = 0
	v.Parent = parent

	return { h, v }
end

function ShdHoloPlane3D.new(cfg: HoloPlaneConfig): HoloPlane3D
	local stageFolder = getOrCreateStageFolder()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local accent = cfg.AccentColor or ShdUiTheme.Colors.SignalOrange
	local depth = cfg.ParallaxDepthStuds or 0.11
	local useBack = if cfg.EnableBackPlane == nil then true else cfg.EnableBackPlane
	local useTether = if cfg.EnableTether == nil then true else cfg.EnableTether
	local isInteractive = if cfg.Interactive == nil then true else cfg.Interactive

	local currentSizeStuds = cfg.BaseSizeStuds

	-- Back parallax registration plane sits physically behind FrontPart in 3D space
	local backPart: Part? = nil
	local backGui: SurfaceGui? = nil
	local backRoot: Frame? = nil
	local backStroke: UIStroke? = nil
	local backTicks: { Frame } = {}

	if useBack then
		local bp = createInvisiblePlanePart(stageFolder, cfg.Name .. "_BackPlane", currentSizeStuds)
		local bg = Instance.new("SurfaceGui")
		bg.Name = cfg.Name .. "_BackSurface"
		bg.Adornee = bp
		bg.Face = Enum.NormalId.Front
		bg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		bg.CanvasSize = cfg.CanvasSize
		-- AlwaysOnTop=false renders in Roblox's true 3D perspective pass without DepthOfField culling
		bg.AlwaysOnTop = false
		bg.LightInfluence = 0
		bg.Brightness = 1.55
		bg.Active = false
		bg.Enabled = false
		bg.ResetOnSpawn = false
		bg.MaxDistance = 250
		bg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		bg.Parent = playerGui

		local br = Instance.new("Frame")
		br.Name = "ParallaxGhostFrame"
		br.Size = UDim2.fromScale(1, 1)
		br.BackgroundColor3 = accent
		br.BackgroundTransparency = 0.96
		br.BorderSizePixel = 0
		br.Active = false
		br.Parent = bg

		local bs = ShdUiTheme.AddStroke(br, accent, 1, 0.56)
		for _, f in createRegistrationCross(br, "RegTL", UDim2.fromOffset(4, 4), Vector2.new(0, 0), accent) do
			table.insert(backTicks, f)
		end
		for _, f in createRegistrationCross(br, "RegBR", UDim2.new(1, -4, 1, -4), Vector2.new(1, 1), accent) do
			table.insert(backTicks, f)
		end

		local scanLine = Instance.new("Frame")
		scanLine.Name = "GridDivider"
		scanLine.Position = UDim2.fromScale(0, 0.34)
		scanLine.Size = UDim2.new(1, 0, 0, 1)
		scanLine.BackgroundColor3 = accent
		scanLine.BackgroundTransparency = 0.85
		scanLine.BorderSizePixel = 0
		scanLine.Parent = br
		table.insert(backTicks, scanLine)

		backPart = bp
		backGui = bg
		backRoot = br
		backStroke = bs
	end

	local frontPart = createInvisiblePlanePart(stageFolder, cfg.Name .. "_FrontPlane", currentSizeStuds)
	local frontGui = Instance.new("SurfaceGui")
	frontGui.Name = cfg.Name .. "_Surface"
	frontGui.Adornee = frontPart
	frontGui.Face = Enum.NormalId.Front
	frontGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	frontGui.CanvasSize = cfg.CanvasSize
	frontGui.AlwaysOnTop = false
	frontGui.LightInfluence = 0
	frontGui.Brightness = 1.45
	frontGui.Active = true
	frontGui.Enabled = false
	frontGui.ResetOnSpawn = false
	frontGui.MaxDistance = 250
	frontGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	frontGui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "HoloCanvasRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = frontGui

	-- Optional world-space 3D tether beam + glowing contact node (zero welds on character physics rig)
	local anchorPart: Part? = nil
	local anchorAtt: Attachment? = nil
	local planeAtt: Attachment? = nil
	local tetherBeam: Beam? = nil
	local nodeGui: BillboardGui? = nil
	local nodeDiamond: Frame? = nil

	if useTether then
		local ap = Instance.new("Part")
		ap.Name = cfg.Name .. "_TetherOrigin"
		ap.Size = Vector3.new(0.05, 0.05, 0.05)
		ap.Transparency = 1
		ap.Anchored = true
		ap.CanCollide = false
		ap.CanTouch = false
		ap.CanQuery = false
		ap.CastShadow = false
		ap.Massless = true
		ap.Parent = stageFolder

		local a0 = Instance.new("Attachment")
		a0.Name = "OriginAtt"
		a0.Parent = ap

		local a1 = Instance.new("Attachment")
		a1.Name = "PlaneEdgeAtt"
		a1.Parent = frontPart

		local beam = Instance.new("Beam")
		beam.Name = "ShdHoloTetherBeam"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Width0 = 0.022
		beam.Width1 = 0.018
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(accent)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.75, 0.28),
			NumberSequenceKeypoint.new(1, 0.45),
		})
		beam.Enabled = false
		beam.Parent = ap

		local ng = Instance.new("BillboardGui")
		ng.Name = cfg.Name .. "_NodePin"
		ng.Adornee = ap
		ng.Size = UDim2.fromOffset(9, 9)
		ng.AlwaysOnTop = true
		ng.LightInfluence = 0
		ng.Enabled = false
		ng.ResetOnSpawn = false
		ng.Parent = playerGui

		local nd = Instance.new("Frame")
		nd.AnchorPoint = Vector2.new(0.5, 0.5)
		nd.Position = UDim2.fromScale(0.5, 0.5)
		nd.Size = UDim2.fromOffset(6, 6)
		nd.Rotation = 45
		nd.BackgroundColor3 = accent
		nd.BorderSizePixel = 0
		nd.Parent = ng

		anchorPart = ap
		anchorAtt = a0
		planeAtt = a1
		tetherBeam = beam
		nodeGui = ng
		nodeDiamond = nd
	end

	local isVisible = false
	local destroyed = false
	local initSpec = PerformanceTierClient.GetSpec()
	local isLiteMode = not initSpec.EnableHoloBackPlane
	local allowTether = useTether and initSpec.EnableHoloTether
	local lastFrontCF: CFrame? = nil
	local disconnectPerf: (() -> ())? = nil

	local self: HoloPlane3D = {
		Root = root,
		BackRoot = backRoot,
		FrontGui = frontGui,
		BackGui = backGui,
		FrontPart = frontPart,
		BackPart = backPart,
		SetVisible = function(_self: HoloPlane3D, visible: boolean)
			if destroyed or isVisible == visible then
				return
			end
			isVisible = visible
			frontGui.Enabled = visible
			frontPart.CanQuery = visible and isInteractive
			if backGui then
				backGui.Enabled = visible and not isLiteMode
			end
			if not visible then
				if tetherBeam then
					tetherBeam.Enabled = false
				end
				if nodeGui then
					nodeGui.Enabled = false
				end
			end
		end,
		SetLiteMode = function(_self: HoloPlane3D, lite: boolean, showTether: boolean?)
			if destroyed then
				return
			end
			isLiteMode = lite
			allowTether = if showTether ~= nil then (useTether and showTether) else (useTether and not lite)
			if not isLiteMode and backPart then
				local refCF = lastFrontCF or frontPart.CFrame
				backPart.CFrame = refCF * CFrame.new(0, 0, depth)
			end
			lastFrontCF = nil
			if backGui then
				backGui.Enabled = isVisible and not isLiteMode
			end
			if not allowTether then
				if tetherBeam then
					tetherBeam.Enabled = false
				end
				if nodeGui then
					nodeGui.Enabled = false
				end
			end
		end,
		SetInteractive = function(_self: HoloPlane3D, interactive: boolean)
			if destroyed or isInteractive == interactive then
				return
			end
			isInteractive = interactive
			frontPart.CanQuery = isVisible and isInteractive
		end,
		SetCanvasAndStuds = function(_self: HoloPlane3D, canvasSize: Vector2, sizeStuds: Vector2)
			if destroyed then
				return
			end
			currentSizeStuds = sizeStuds
			lastFrontCF = nil
			frontGui.CanvasSize = canvasSize
			frontPart.Size = Vector3.new(math.max(0.1, sizeStuds.X), math.max(0.1, sizeStuds.Y), 0.02)
			if backGui and backPart then
				backGui.CanvasSize = canvasSize
				backPart.Size = Vector3.new(math.max(0.1, sizeStuds.X), math.max(0.1, sizeStuds.Y), 0.02)
			end
		end,
		SetTransform = function(_self: HoloPlane3D, frontCFrame: CFrame, sizeStuds: Vector2?)
			if destroyed then
				return
			end
			local sizeChanged = false
			if sizeStuds and (math.abs(sizeStuds.X - currentSizeStuds.X) > 0.002 or math.abs(sizeStuds.Y - currentSizeStuds.Y) > 0.002) then
				currentSizeStuds = sizeStuds
				sizeChanged = true
				frontPart.Size = Vector3.new(math.max(0.1, sizeStuds.X), math.max(0.1, sizeStuds.Y), 0.02)
				if backPart then
					backPart.Size = Vector3.new(math.max(0.1, sizeStuds.X), math.max(0.1, sizeStuds.Y), 0.02)
				end
			end
			local prev = lastFrontCF
			if
				not sizeChanged
				and prev
				and (prev.Position - frontCFrame.Position).Magnitude < 0.0008
				and prev.LookVector:Dot(frontCFrame.LookVector) > 0.99998
				and prev.UpVector:Dot(frontCFrame.UpVector) > 0.99998
			then
				return
			end
			lastFrontCF = frontCFrame
			frontPart.CFrame = frontCFrame
			if backPart and not isLiteMode then
				-- +Z in local Part space is behind Enum.NormalId.Front (-Z normal)
				backPart.CFrame = frontCFrame * CFrame.new(0, 0, depth)
			end
		end,
		UpdateTether = function(_self: HoloPlane3D, worldOrigin: Vector3?, planeLocalAttach: Vector3?, color: Color3?)
			if destroyed or not tetherBeam or not anchorPart or not planeAtt or not nodeGui then
				return
			end
			if not isVisible or not allowTether or not worldOrigin then
				tetherBeam.Enabled = false
				nodeGui.Enabled = false
				return
			end
			anchorPart.Position = worldOrigin
			planeAtt.Position = planeLocalAttach or Vector3.new(currentSizeStuds.X * 0.5, 0, 0)
			if color then
				tetherBeam.Color = ColorSequence.new(color)
				if nodeDiamond then
					nodeDiamond.BackgroundColor3 = color
				end
			end
			tetherBeam.Enabled = true
			nodeGui.Enabled = true
		end,
		SetAccentColor = function(_self: HoloPlane3D, color: Color3)
			if destroyed then
				return
			end
			if backRoot then
				backRoot.BackgroundColor3 = color
			end
			if backStroke then
				backStroke.Color = color
			end
			for _, f in backTicks do
				f.BackgroundColor3 = color
			end
			if tetherBeam then
				tetherBeam.Color = ColorSequence.new(color)
			end
			if nodeDiamond then
				nodeDiamond.BackgroundColor3 = color
			end
		end,
		Destroy = function(_self: HoloPlane3D)
			if destroyed then
				return
			end
			destroyed = true
			if disconnectPerf then
				disconnectPerf()
				disconnectPerf = nil
			end
			frontGui:Destroy()
			frontPart:Destroy()
			if backGui then
				backGui:Destroy()
			end
			if backPart then
				backPart:Destroy()
			end
			if nodeGui then
				nodeGui:Destroy()
			end
			if anchorPart then
				anchorPart:Destroy()
			end
		end,
	}

	disconnectPerf = PerformanceTierClient.OnChanged(function(_presetId, spec)
		if not destroyed then
			self:SetLiteMode(not spec.EnableHoloBackPlane, spec.EnableHoloTether)
		end
	end)

	return self
end

return ShdHoloPlane3D
