--!strict
-- Full 3D Armory Room Workbench Stage (Mode [M] style):
-- - Isolated SHD dark studio room in Workspace
-- - Free 360 drag-to-rotate & scroll zoom (zero wobble)
-- - Geometry-accurate Muzzle/Optic/Core/Frame anchors with 2D AR leader lines
-- - Smooth side-view camera transition + Laser Scan Sweep + Multi-layer Animated Hologram & Elemental Core FX

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPack = game:GetService("StarterPack")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local UiFolder = script.Parent.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))

type WeaponModDef = WorkbenchConfig.WeaponModDef
type WeaponModSlot = SurvivalTypes.WeaponModSlot
type WeaponModLoadout = SurvivalTypes.WeaponModLoadout

export type WeaponAnchors = {
	Muzzle: Vector3,
	MuzzleDir: Vector3,
	Optic: Vector3,
	Core: Vector3,
	Frame: Vector3,
	Mag: Vector3,
	EdgeY: number,
	GripDiameter: number,
	HeadDepth: number,
	Height: number,
	HalfLenX: number,
}

type AuthoredAnchorSpec = {
	Tip: number,
	EdgeY: number,
	Muzzle: Vector2,
	Optic: Vector2,
	Core: Vector2,
	Frame: Vector2,
	Mag: Vector2?,
	GripDiameter: number?,
	HeadDepth: number?,
}

-- Normalized (u, v) in [-0.5, 0.5] inside the final rolled world AABB for models whose mesh parts cannot be inferred reliably.
-- GripDiameter and HeadDepth are studs at the 4.8 stud preview length, so parts wrap the mesh instead of sinking into it.
local AUTHORED_WEAPON_ANCHORS: { [string]: AuthoredAnchorSpec } = table.freeze({
	ScrapCleaverBlade = table.freeze({
		Tip = 1,
		EdgeY = -1,
		Muzzle = Vector2.new(0.20, -0.33),
		Optic = Vector2.new(-0.28, 0.08),
		Core = Vector2.new(0.05, 0.00),
		Frame = Vector2.new(-0.155, 0.00),
		GripDiameter = 0.38,
	}),
	TacticalCombatKnife = table.freeze({
		Tip = 1,
		EdgeY = -1,
		Muzzle = Vector2.new(0.20, -0.31),
		Optic = Vector2.new(-0.25, 0.00),
		Core = Vector2.new(0.10, -0.08),
		Frame = Vector2.new(-0.08, 0.00),
		GripDiameter = 0.50,
	}),
	TacticalHatchet = table.freeze({
		Tip = 1,
		EdgeY = -1,
		Muzzle = Vector2.new(0.37, -0.45),
		Optic = Vector2.new(-0.22, 0.06),
		Core = Vector2.new(0.36, 0.05),
		Frame = Vector2.new(0.10, 0.02),
		GripDiameter = 0.50,
	}),
	ScrapGreatHammer = table.freeze({
		Tip = 1,
		EdgeY = -1,
		Muzzle = Vector2.new(0.36, -0.46),
		Optic = Vector2.new(-0.28, -0.07),
		Core = Vector2.new(0.36, -0.15),
		Frame = Vector2.new(0.12, -0.06),
		GripDiameter = 0.36,
		HeadDepth = 1.40,
	}),
	TwinKatanas = table.freeze({
		Tip = 1,
		EdgeY = 1,
		Muzzle = Vector2.new(0.15, 0.25),
		Optic = Vector2.new(-0.32, 0.00),
		Core = Vector2.new(0.07, -0.06),
		Frame = Vector2.new(-0.21, 0.00),
		GripDiameter = 0.24,
	}),
	Halberd = table.freeze({
		Tip = 1,
		EdgeY = 1,
		Muzzle = Vector2.new(0.28, 0.41),
		Optic = Vector2.new(-0.23, 0.04),
		Core = Vector2.new(0.19, 0.03),
		Frame = Vector2.new(-0.01, 0.04),
		GripDiameter = 0.16,
	}),
	Greatsword = table.freeze({
		Tip = 1,
		EdgeY = 1,
		Muzzle = Vector2.new(0.22, 0.19),
		Optic = Vector2.new(-0.32, 0.00),
		Core = Vector2.new(-0.09, 0.00),
		Frame = Vector2.new(-0.16, -0.25),
		GripDiameter = 0.25,
	}),
	Warhammer = table.freeze({
		Tip = 1,
		EdgeY = 1,
		Muzzle = Vector2.new(0.40, 0.45),
		Optic = Vector2.new(-0.22, 0.00),
		Core = Vector2.new(0.38, -0.01),
		Frame = Vector2.new(0.14, -0.01),
		GripDiameter = 0.34,
		HeadDepth = 1.22,
	}),
	BlockPistol = table.freeze({
		Tip = 1,
		EdgeY = 1,
		Muzzle = Vector2.new(0.495, 0.375),
		Optic = Vector2.new(-0.18, 0.47),
		Core = Vector2.new(0.00, 0.27),
		Frame = Vector2.new(-0.33, -0.22),
		Mag = Vector2.new(-0.38, -0.48),
	}),
	HeavySniper = table.freeze({
		Tip = -1,
		EdgeY = 1,
		Muzzle = Vector2.new(-0.50, 0.17),
		Optic = Vector2.new(0.08, 0.31),
		Core = Vector2.new(0.05, 0.17),
		Frame = Vector2.new(0.25, -0.22),
		Mag = Vector2.new(0.10, -0.25),
	}),
})

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

local ROOM_ORIGIN = Vector3.new(0, 5200, 0)
local CENTER_WORLD = ROOM_ORIGIN + Vector3.new(0, 6.2, 0)
local STAGE_FOV_DEG = 38
local ROOM_COLOR = Color3.fromRGB(17, 18, 20)
local HOLO_CYAN = Color3.fromRGB(48, 218, 255)
local HOLO_OUTLINE = Color3.fromRGB(150, 244, 255)

local ShdWeapon3dStage = {}

local roomFolder: Folder? = nil
local displayKey: string = ""
local solidModel: Model? = nil
local holoModel: Model? = nil
local holoHighlight: Highlight? = nil
local scanPlaneRef: BasePart? = nil
local modFolder: Folder? = nil
local coreFxFolder: Folder? = nil
local coreOrbRef: BasePart? = nil
local coreRing1Ref: Model? = nil
local coreRing2Ref: Model? = nil
local coreOrbDiameter = 0.5
local currentAnchors: WeaponAnchors? = nil
local currentModelBounds = Vector3.new(4.8, 1.8, 0.6)
local currentWeaponMin = CENTER_WORLD - Vector3.new(2.4, 0.9, 0.3)
local currentWeaponMax = CENTER_WORLD + Vector3.new(2.4, 0.9, 0.3)
local stageOverlayHost: GuiObject? = nil
local stageReserveForPins = false
local userManualZoom = false
local lastFitDist = 7.5
local lastFramedVp = Vector2.zero

-- Smooth hologram cross-fade & laser scan sweep state
local holoTarget: number = 0
local holoBlend: number = 0
local scanSweepT: number = 1.0 -- 0..1 sweep animation across weapon length
local solidBaseTrans: { [BasePart]: number } = {}
local holoParts: { BasePart } = {}

local renderConn: RBXScriptConnection? = nil
local inputBeganConn: RBXScriptConnection? = nil
local inputChangedConn: RBXScriptConnection? = nil
local inputEndedConn: RBXScriptConnection? = nil

local savedCamType: Enum.CameraType? = nil
local savedCamFov: number? = nil

-- Free orbit state (zero wobble)
local orbitYaw = 0.0
local orbitPitch = 0.10
local orbitDist = 5.4
local targetOrbitYaw = 0.0
local targetOrbitPitch = 0.10
local targetOrbitDist = 5.4
local focusOffset = Vector3.zero
local targetFocusOffset = Vector3.zero
local isDragging = false
local lastDragPos = Vector2.zero

local selectedWeaponId: string = "BlockPistol"
local openSlot: string? = "Muzzle"
local previewModId: string? = nil
local previewCalId: string? = nil

type StagePinEntry = {
	Key: string,
	Row: "Top" | "Bottom",
	Btn: TextButton,
	Line: Frame,
	Dot: Frame,
	LocalAnchor: Vector3,
	ScreenOffset: Vector2,
}

local activePins: { StagePinEntry } = {}

-- Resolves the visible open viewport rectangle between the workbench header, side panels, and bottom bar.
local function computeFreeStageRect(vp: Vector2): (number, number, number, number)
	local isCompact = vp.X < 840 or vp.Y < 560
	local railW = if isCompact then 206 else 258
	local rightW = if isCompact then 252 else 318
	local headerTop = if isCompact then ShdUiTheme.GetSafeTopInsetY(4) else 10
	local freeLeft = 14 + railW
	local freeRight = vp.X - 14 - rightW
	local freeTop = headerTop + 50
	local freeBottom = vp.Y - 58

	local host = stageOverlayHost
	if not host or not host.Parent then
		local lp = Players.LocalPlayer
		local pg = if lp then lp:FindFirstChildOfClass("PlayerGui") else nil
		local gui = if pg then pg:FindFirstChild("ShdArtisanWorkbenchGui") else nil
		local panel = if gui then gui:FindFirstChild("ForgeSchematicPanel") else nil
		if panel and panel:IsA("GuiObject") then
			host = panel
			stageOverlayHost = panel
		end
	end

	if host and host.Parent then
		local hostOrigin = host.AbsolutePosition
		local leftInst = host:FindFirstChild("WbLeftRail")
		if leftInst and leftInst:IsA("GuiObject") and leftInst.AbsoluteSize.X > 20 then
			freeLeft = (leftInst.AbsolutePosition.X - hostOrigin.X) + leftInst.AbsoluteSize.X
		end
		local rightInst = host:FindFirstChild("WbRightCard")
		if rightInst and rightInst:IsA("GuiObject") and rightInst.AbsoluteSize.X > 20 then
			freeRight = rightInst.AbsolutePosition.X - hostOrigin.X
		end
		local headerInst = host:FindFirstChild("HeaderBar")
		if headerInst and headerInst:IsA("GuiObject") and headerInst.AbsoluteSize.Y > 10 then
			freeTop = (headerInst.AbsolutePosition.Y - hostOrigin.Y) + headerInst.AbsoluteSize.Y
		end
		local bottomInst = host:FindFirstChild("ArFloatStats") or host:FindFirstChild("WbCenterHint")
		if bottomInst and bottomInst:IsA("GuiObject") and bottomInst.AbsoluteSize.Y > 10 then
			freeBottom = math.min(freeBottom, bottomInst.AbsolutePosition.Y - hostOrigin.Y - 4)
		end
	end

	freeLeft = math.clamp(freeLeft, 0, vp.X * 0.45)
	freeRight = math.clamp(freeRight, freeLeft + 80, vp.X)
	freeTop = math.clamp(freeTop, 0, vp.Y * 0.45)
	freeBottom = math.clamp(freeBottom, freeTop + 80, vp.Y)
	return freeLeft, freeRight, freeTop, freeBottom
end

-- Computes the exact camera distance so the model bounds fit inside the free stage window with ~10% margin on each side.
local function computeFitOrbitDist(
	bounds: Vector3,
	yaw: number,
	pitch: number,
	fovDeg: number,
	vp: Vector2,
	reserveForPins: boolean
): number
	local freeLeft, freeRight, freeTop, freeBottom = computeFreeStageRect(vp)
	local freeW = math.max(80, freeRight - freeLeft)
	local freeH = math.max(80, freeBottom - freeTop)
	local pinReserveY = if reserveForPins then 104 else 0
	local usableW = freeW * 0.80
	local usableH = math.max(72, freeH - pinReserveY) * 0.80

	local tanHalfV = math.tan(math.rad(fovDeg) * 0.5)
	local aspect = vp.X / math.max(vp.Y, 1)
	local tanHalfH = tanHalfV * aspect
	local fracW = math.max(0.08, usableW / math.max(vp.X, 1))
	local fracH = math.max(0.08, usableH / math.max(vp.Y, 1))

	local cosY = math.abs(math.cos(yaw))
	local sinY = math.abs(math.sin(yaw))
	local cosP = math.abs(math.cos(pitch))
	local sinP = math.abs(math.sin(pitch))

	local projHalfW = (bounds.X * cosY + bounds.Z * sinY) * 0.5
	local projHalfH = (bounds.Y * cosP + bounds.Z * sinP + bounds.X * sinY * sinP) * 0.5
	local halfDepth = (bounds.X * sinY + bounds.Z * cosY) * 0.5

	local distX = projHalfW / (tanHalfH * fracW) + halfDepth
	local distY = projHalfH / (tanHalfV * fracH) + halfDepth
	return math.clamp(math.max(distX, distY, 2.8), 2.8, 22.0)
end

-- Projects a rotated part's local dimensions onto world axes to obtain its true world half-extents.
local function getPartWorldHalfExtents(part: BasePart): Vector3
	local cf = part.CFrame
	local rv = cf.RightVector
	local uv = cf.UpVector
	local lv = cf.LookVector
	local hx, hy, hz = part.Size.X * 0.5, part.Size.Y * 0.5, part.Size.Z * 0.5
	return Vector3.new(
		math.abs(rv.X) * hx + math.abs(uv.X) * hy + math.abs(lv.X) * hz,
		math.abs(rv.Y) * hx + math.abs(uv.Y) * hy + math.abs(lv.Y) * hz,
		math.abs(rv.Z) * hx + math.abs(uv.Z) * hy + math.abs(lv.Z) * hz
	)
end

local function computeWorldAABB(roots: { Instance? }): (Vector3, Vector3, boolean)
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
	local found = false
	for _, root in roots do
		if root then
			for _, desc in root:GetDescendants() do
				if desc:IsA("BasePart") then
					local p = desc.Position
					local half = getPartWorldHalfExtents(desc)
					minV = Vector3.new(math.min(minV.X, p.X - half.X), math.min(minV.Y, p.Y - half.Y), math.min(minV.Z, p.Z - half.Z))
					maxV = Vector3.new(math.max(maxV.X, p.X + half.X), math.max(maxV.Y, p.Y + half.Y), math.max(maxV.Z, p.Z + half.Z))
					found = true
				end
			end
		end
	end
	return minV, maxV, found
end

-- Computes combined model + active attachment true world extents and midpoint offset from CENTER_WORLD.
local function computeCombinedBounds(): (Vector3, Vector3)
	local minV, maxV, found = computeWorldAABB({ solidModel, modFolder })
	if not found then
		return Vector3.new(4.8, 1.8, 0.6), Vector3.zero
	end
	local span = maxV - minV
	local midOffset = ((minV + maxV) * 0.5) - CENTER_WORLD
	return Vector3.new(math.max(span.X, 0.5), math.max(span.Y, 0.4), math.max(span.Z, 0.3)), midOffset
end

-- Shared uppercase slot labels for both the 3D callout pins and the right inspector header.
local function getSlotDisplayName(slotKey: string, isMelee: boolean): string
	if slotKey == "Muzzle" then
		return if isMelee then "EDGE SLOT" else "MUZZLE SLOT"
	elseif slotKey == "Optic" then
		return if isMelee then "HILT GRIP" else "RAIL OR OPTIC"
	elseif slotKey == "Core" then
		return "CENTER CORE"
	end
	return "FRAME TIER"
end

local function make(className: string, parent: Instance, props: { [string]: any }): any
	local inst = Instance.new(className) :: any
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function findAssetTemplate(assetKey: string): Instance?
	local lp = Players.LocalPlayer
	if lp then
		for _, container in { lp.Character, lp:FindFirstChildOfClass("Backpack") } do
			if container then
				for _, child in container:GetChildren() do
					if child:IsA("Tool") and (child:GetAttribute("WeaponId") == assetKey or child.Name == assetKey) then
						return child
					end
				end
			end
		end
	end
	for _, container in { ReplicatedStorage:FindFirstChild("WeaponTemplates"), StarterPack } do
		if container then
			for _, child in container:GetChildren() do
				if child:GetAttribute("WeaponId") == assetKey or child.Name == assetKey then
					return child
				end
			end
		end
	end
	for _, root in { Shared, ReplicatedStorage } do
		local wf = root:FindFirstChild("WeaponModels")
		if wf then
			local found = wf:FindFirstChild(assetKey)
			if found then
				return found
			end
		end
		local direct = root:FindFirstChild(assetKey)
		if direct then
			return direct
		end
	end
	return nil
end

local function clearDisplayModel()
	displayKey = ""
	currentAnchors = nil
	table.clear(solidBaseTrans)
	table.clear(holoParts)
	if solidModel then
		solidModel:Destroy()
		solidModel = nil
	end
	if holoModel then
		holoModel:Destroy()
		holoModel = nil
	end
	holoHighlight = nil
	if scanPlaneRef then
		scanPlaneRef:Destroy()
		scanPlaneRef = nil
	end
	if modFolder then
		modFolder:Destroy()
		modFolder = nil
	end
	if coreFxFolder then
		coreFxFolder:Destroy()
		coreFxFolder = nil
	end
	coreOrbRef = nil
	coreRing1Ref = nil
	coreRing2Ref = nil
end

local function addPart(parent: Instance, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?, trans: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	if trans then
		p.Transparency = trans
	end
	p.Parent = parent
	return p
end

local CORE_RING_SEGMENTS = 20

-- A cylinder part renders as a filled disc that hides the weapon, so rings are built from thin segments.
local function buildCoreRing(parent: Instance, name: string, diameter: number, center: Vector3, col: Color3, trans: number): Model
	local ring = Instance.new("Model")
	ring.Name = name
	local radius = diameter * 0.5
	local segLen = 2 * radius * math.tan(math.pi / CORE_RING_SEGMENTS) + 0.01
	for i = 1, CORE_RING_SEGMENTS do
		local segCf = CFrame.Angles(0, 0, i * 2 * math.pi / CORE_RING_SEGMENTS) * CFrame.new(radius, 0, 0)
		local seg = addPart(ring, Vector3.new(0.03, segLen, 0.03), segCf, col, Enum.Material.Neon, nil, trans)
		seg.CanTouch = false
		seg.CastShadow = false
	end
	ring.WorldPivot = CFrame.identity
	ring:PivotTo(CFrame.new(center))
	ring.Parent = parent
	return ring
end

-- Procedural multi-part 3D blocking silhouettes for Ammo, Gadgets, and Refined/Molded items
local function buildBlockingItemSilhouette(parent: Model, assetKey: string)
	local dark = Color3.fromRGB(41, 42, 44)
	local steel = Color3.fromRGB(78, 86, 98)
	local brass = Color3.fromRGB(214, 174, 72)
	local olive = Color3.fromRGB(58, 74, 52)
	local keyLow = string.lower(assetKey)

	if string.find(keyLow, "ammo", 1, true) then
		-- Military ammo box + brass cartridges standing next to it
		addPart(parent, Vector3.new(1.5, 0.95, 0.85), CFrame.new(-0.2, 0, 0), olive, Enum.Material.Metal)
		addPart(parent, Vector3.new(1.58, 0.14, 0.92), CFrame.new(-0.2, 0.52, 0), dark, Enum.Material.Metal)
		addPart(parent, Vector3.new(0.45, 0.10, 0.10), CFrame.new(-0.2, 0.65, 0), steel, Enum.Material.Metal)
		addPart(parent, Vector3.new(1.3, 0.18, 0.88), CFrame.new(-0.2, 0.10, 0), C.SignalOrange, Enum.Material.SmoothPlastic)
		for i = 0, 2 do
			local bx = 0.85 + i * 0.24
			addPart(parent, Vector3.new(0.55, 0.16, 0.16), CFrame.new(bx, -0.18, 0.15) * CFrame.Angles(0, 0, math.rad(90)), brass, Enum.Material.Metal, Enum.PartType.Cylinder)
			addPart(parent, Vector3.new(0.22, 0.12, 0.12), CFrame.new(bx, 0.18, 0.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 110, 62), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	elseif string.find(keyLow, "acid", 1, true) then
		-- Corrosive Acid Vial bottle with glowing green fluid
		addPart(parent, Vector3.new(1.15, 0.62, 0.62), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(172, 238, 62), Enum.Material.Neon, Enum.PartType.Cylinder, 0.15)
		addPart(parent, Vector3.new(1.25, 0.70, 0.70), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(180, 230, 240), Enum.Material.Glass, Enum.PartType.Cylinder, 0.55)
		addPart(parent, Vector3.new(0.24, 0.76, 0.76), CFrame.new(0, -0.56, 0) * CFrame.Angles(0, 0, math.rad(90)), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
		addPart(parent, Vector3.new(0.32, 0.42, 0.42), CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.rad(90)), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
	elseif string.find(keyLow, "decoy", 1, true) then
		-- Acoustic Decoy Canister with striker lever
		addPart(parent, Vector3.new(1.3, 0.65, 0.65), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
		addPart(parent, Vector3.new(0.24, 0.68, 0.68), CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), C.SignalOrange, Enum.Material.Neon, Enum.PartType.Cylinder)
		addPart(parent, Vector3.new(0.22, 0.40, 0.18), CFrame.new(0.25, 0.72, 0), dark, Enum.Material.Metal)
	elseif string.find(keyLow, "medkit", 1, true) then
		-- Field Trauma Medkit case with 3D white medical cross
		addPart(parent, Vector3.new(1.5, 1.05, 0.52), CFrame.new(0, 0, 0), Color3.fromRGB(178, 36, 44), Enum.Material.SmoothPlastic)
		addPart(parent, Vector3.new(0.55, 0.14, 0.16), CFrame.new(0, 0.60, 0), dark, Enum.Material.Metal)
		addPart(parent, Vector3.new(0.56, 0.18, 0.56), CFrame.new(0, 0, 0), Color3.fromRGB(242, 245, 248), Enum.Material.SmoothPlastic)
		addPart(parent, Vector3.new(0.18, 0.56, 0.56), CFrame.new(0, 0, 0), Color3.fromRGB(242, 245, 248), Enum.Material.SmoothPlastic)
	elseif string.find(keyLow, "suppressor", 1, true) then
		-- Improvised Suppressor canister
		addPart(parent, Vector3.new(1.85, 0.42, 0.42), CFrame.new(0, 0, 0), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
		for i = -1, 1 do
			addPart(parent, Vector3.new(0.14, 0.48, 0.48), CFrame.new(i * 0.5, 0, 0), steel, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	elseif string.find(keyLow, "resin", 1, true) or string.find(keyLow, "reactor", 1, true) or string.find(keyLow, "polymer", 1, true) then
		-- Distilled / Stabilized bio-core canister
		local glowCol = if string.find(keyLow, "reactor", 1, true) then HOLO_CYAN elseif string.find(keyLow, "resin", 1, true) then Color3.fromRGB(172, 238, 62) else C.SignalOrange
		addPart(parent, Vector3.new(1.25, 0.68, 0.68), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), glowCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.15)
		addPart(parent, Vector3.new(0.24, 0.88, 0.88), CFrame.new(0, 0.68, 0) * CFrame.Angles(0, 0, math.rad(90)), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
		addPart(parent, Vector3.new(0.24, 0.88, 0.88), CFrame.new(0, -0.68, 0) * CFrame.Angles(0, 0, math.rad(90)), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
		for a = 0, 2 do
			local ang = math.rad(a * 120)
			addPart(parent, Vector3.new(0.10, 1.38, 0.10), CFrame.new(math.cos(ang) * 0.42, 0, math.sin(ang) * 0.42), steel, Enum.Material.Metal)
		end
	else
		-- Smelted Alloy Ingot / Molded Weapon Blank bar
		local hotCol = if string.find(keyLow, "volcanic", 1, true) or string.find(keyLow, "alloy", 1, true) then C.SignalOrange else HOLO_CYAN
		addPart(parent, Vector3.new(1.9, 0.42, 0.88), CFrame.new(0, -0.1, 0), dark, Enum.Material.Metal)
		addPart(parent, Vector3.new(1.55, 0.28, 0.66), CFrame.new(0, 0.22, 0), steel, Enum.Material.Metal)
		addPart(parent, Vector3.new(1.25, 0.08, 0.32), CFrame.new(0, 0.38, 0), hotCol, Enum.Material.Neon)
	end
end

-- Procedural multi-part 3D blocking models for Firearm/Melee Attachments (Muzzle, Scope, Mag, Edge, Grip)
local function buildBlockingAttachment(
	parent: Instance,
	slot: string,
	modId: string,
	isMelee: boolean,
	anchorWorld: Vector3,
	muzzleDir: Vector3,
	anchors: WeaponAnchors,
	isHolo: boolean
)
	local baseCol = if isHolo then HOLO_CYAN else Color3.fromRGB(39, 40, 42)
	local accentCol = if isHolo then HOLO_OUTLINE else Color3.fromRGB(74, 82, 94)
	local mat = if isHolo then Enum.Material.ForceField else Enum.Material.Metal
	local alpha = if isHolo then 0.28 else 0
	local dirX = if muzzleDir.X < 0 then -1 else 1
	local edgeSign = if anchors.EdgeY < 0 then -1 else 1
	local isBluntHead = anchors.HeadDepth > 0.5

	if slot == "Muzzle" then
		if isMelee then
			if modId == "WeightedPommel" then
				-- Sits slightly inside a blade edge, but proud of a hammer face or the thick head would hide it.
				local base = anchorWorld + Vector3.new(0, edgeSign * (if isBluntHead then 0.10 else -0.12), 0)
				local headLen = if isBluntHead then 1.15 else 0.62
				local headH = if isBluntHead then 0.30 else 0.36
				addPart(parent, Vector3.new(headLen, headH, anchors.HeadDepth), CFrame.new(base), baseCol, mat, nil, alpha)
				addPart(parent, Vector3.new(headLen + 0.04, 0.10, anchors.HeadDepth + 0.04), CFrame.new(base + Vector3.new(0, edgeSign * (headH * 0.5 - 0.04), 0)), if isHolo then HOLO_OUTLINE else C.SignalOrange, if isHolo then Enum.Material.ForceField else Enum.Material.Neon, nil, alpha)
			else
				-- Center serrated rail on the edge midpoint and point teeth outward along EdgeY.
				local railDepth = if isBluntHead then anchors.HeadDepth else 0.08
				addPart(parent, Vector3.new(1.25, 0.08, railDepth), CFrame.new(anchorWorld), baseCol, mat, nil, alpha)
				for i = -2, 2 do
					addPart(parent, Vector3.new(0.16, 0.14, railDepth - 0.01), CFrame.new(anchorWorld + Vector3.new(i * 0.24, edgeSign * 0.09, 0)) * CFrame.Angles(0, 0, math.rad(45)), accentCol, mat, nil, alpha)
				end
			end
		else
			if modId == "Compensator" then
				-- Angular muzzle brake with side vent ribs
				local base = anchorWorld + Vector3.new(dirX * 0.34, 0, 0)
				addPart(parent, Vector3.new(0.62, 0.26, 0.24), CFrame.new(base), baseCol, mat, nil, alpha)
				addPart(parent, Vector3.new(0.12, 0.29, 0.29), CFrame.new(anchorWorld + Vector3.new(dirX * 0.08, 0, 0)), accentCol, mat, Enum.PartType.Cylinder, alpha)
				for i = 0, 1 do
					addPart(parent, Vector3.new(0.14, 0.12, 0.27), CFrame.new(base + Vector3.new(dirX * (i * 0.22 - 0.08), 0, 0)), if isHolo then HOLO_OUTLINE else C.SignalOrange, Enum.Material.Neon, nil, if isHolo then 0.3 else 0.1)
				end
			else
				-- Multi-baffle Tactical / Apex Silencer with cooling rings
				local len = if modId == "ApexSuppressor" then 1.30 else 1.05
				local base = anchorWorld + Vector3.new(dirX * (len * 0.5), 0, 0)
				addPart(parent, Vector3.new(len, 0.25, 0.25), CFrame.new(base), baseCol, mat, Enum.PartType.Cylinder, alpha)
				addPart(parent, Vector3.new(0.14, 0.29, 0.29), CFrame.new(anchorWorld + Vector3.new(dirX * 0.08, 0, 0)), accentCol, mat, Enum.PartType.Cylinder, alpha)
				for i = -1, 1 do
					addPart(parent, Vector3.new(0.08, 0.28, 0.28), CFrame.new(base + Vector3.new(i * 0.30, 0, 0)), accentCol, mat, Enum.PartType.Cylinder, alpha)
				end
				addPart(parent, Vector3.new(0.06, 0.16, 0.16), CFrame.new(anchorWorld + Vector3.new(dirX * (len + 0.02), 0, 0)), Color3.fromRGB(14, 15, 17), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, alpha)
			end
		end
	elseif slot == "Optic" then
		if isMelee then
			-- Kinetic / Servo Grip wrap + side piston centered on the grip anchor.
			local sleeveD = anchors.GripDiameter + 0.06
			addPart(parent, Vector3.new(0.85, sleeveD, sleeveD), CFrame.new(anchorWorld), baseCol, mat, Enum.PartType.Cylinder, alpha)
			addPart(parent, Vector3.new(0.65, 0.09, 0.09), CFrame.new(anchorWorld + Vector3.new(0, sleeveD * 0.5 + 0.03, 0.10)), if isHolo then HOLO_OUTLINE else C.SignalOrange, mat, Enum.PartType.Cylinder, alpha)
		elseif modId == "ExtendedMag" then
			-- Hang drum magazine directly below the Mag anchor so the feed neck top touches anchorWorld.
			addPart(parent, Vector3.new(0.28, 0.55, 0.18), CFrame.new(anchorWorld + Vector3.new(0, -0.275, 0)), baseCol, mat, nil, alpha)
			addPart(parent, Vector3.new(0.24, 0.52, 0.52), CFrame.new(anchorWorld + Vector3.new(0, -0.58, 0.26)) * CFrame.Angles(0, math.rad(90), 0), accentCol, mat, Enum.PartType.Cylinder, alpha)
			addPart(parent, Vector3.new(0.24, 0.52, 0.52), CFrame.new(anchorWorld + Vector3.new(0, -0.58, -0.26)) * CFrame.Angles(0, math.rad(90), 0), accentCol, mat, Enum.PartType.Cylinder, alpha)
		else
			-- Tactical / Thermal Scope with rail mount, clamp rings, wide front objective lens & top turret
			local scPos = anchorWorld + Vector3.new(0, 0.26, 0)
			addPart(parent, Vector3.new(0.72, 0.10, 0.14), CFrame.new(anchorWorld + Vector3.new(0, 0.06, 0)), accentCol, mat, nil, alpha)
			addPart(parent, Vector3.new(0.10, 0.18, 0.16), CFrame.new(anchorWorld + Vector3.new(-0.22, 0.16, 0)), accentCol, mat, nil, alpha)
			addPart(parent, Vector3.new(0.10, 0.18, 0.16), CFrame.new(anchorWorld + Vector3.new(0.22, 0.16, 0)), accentCol, mat, nil, alpha)
			addPart(parent, Vector3.new(0.95, 0.20, 0.20), CFrame.new(scPos), baseCol, mat, Enum.PartType.Cylinder, alpha)
			addPart(parent, Vector3.new(0.32, 0.30, 0.30), CFrame.new(scPos + Vector3.new(dirX * 0.48, 0, 0)), baseCol, mat, Enum.PartType.Cylinder, alpha)
			local lensCol = if modId == "ThermalOptic" then C.SignalOrange else HOLO_CYAN
			addPart(parent, Vector3.new(0.05, 0.24, 0.24), CFrame.new(scPos + Vector3.new(dirX * 0.64, 0, 0)), lensCol, Enum.Material.Neon, Enum.PartType.Cylinder, if isHolo then 0.3 else 0.1)
			addPart(parent, Vector3.new(0.14, 0.14, 0.14), CFrame.new(scPos + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90)), accentCol, mat, Enum.PartType.Cylinder, alpha)
		end
	end
end

local function buildWeaponDualLayers(assetKey: string, isMelee: boolean, isMaterial: boolean): WeaponAnchors
	clearDisplayModel()
	displayKey = assetKey

	local sModel = Instance.new("Model")
	sModel.Name = "WorkbenchSolid_" .. assetKey

	local tpl = findAssetTemplate(assetKey)
	local clonedAny = false
	local rawMuzzleWorld: Vector3? = nil
	if tpl then
		local srcClone = tpl:Clone()
		-- Capture exact MuzzlePoint attachment BEFORE pruning invisible Handle parts!
		local mp = srcClone:FindFirstChild("MuzzlePoint", true)
		if mp and mp:IsA("Attachment") then
			rawMuzzleWorld = mp.WorldPosition
		end
		for _, desc in srcClone:GetDescendants() do
			if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("ModuleScript") or desc:IsA("JointInstance") or desc:IsA("Constraint") or desc:IsA("Sound") then
				desc:Destroy()
			end
		end
		if srcClone:IsA("BasePart") then
			srcClone.Anchored = true
			srcClone.CanCollide = false
			srcClone.CanQuery = false
			srcClone.Parent = sModel
			clonedAny = true
		else
			for _, desc in srcClone:GetDescendants() do
				if desc:IsA("BasePart") and desc.Transparency < 0.96 then
					desc.Anchored = true
					desc.CanCollide = false
					desc.CanQuery = false
					desc.Parent = sModel
					clonedAny = true
				end
			end
			srcClone:Destroy()
		end
	end

	if not clonedAny then
		if isMaterial then
			buildBlockingItemSilhouette(sModel, assetKey)
		else
			local body = Instance.new("Part")
			body.Name = "FallbackBody"
			body.Anchored = true
			body.CanCollide = false
			body.Color = Color3.fromRGB(53, 54, 56)
			body.Material = Enum.Material.Metal
			body.Size = if isMelee then Vector3.new(3.8, 0.28, 0.14) else Vector3.new(2.8, 0.48, 0.28)
			body.CFrame = CFrame.new(0, 0, 0)
			body.Parent = sModel
		end
	end

	-- Normalize size & center at CENTER_WORLD, oriented horizontally along X
	local cf, size = sModel:GetBoundingBox()
	local maxAxis = math.max(size.X, size.Y, size.Z, 0.1)
	local targetLen = if isMaterial then 2.4 else 4.8
	local scale = targetLen / maxAxis

	local orientRot = CFrame.identity
	if not isMaterial then
		if size.Z > size.X and size.Z >= size.Y then
			orientRot = CFrame.Angles(0, math.rad(90), 0)
		elseif size.Y > size.X and size.Y >= size.Z then
			orientRot = CFrame.Angles(0, 0, math.rad(-90))
		end
	end

	for _, desc in sModel:GetDescendants() do
		if desc:IsA("BasePart") then
			local rel = cf:ToObjectSpace(desc.CFrame)
			local scaledRel = CFrame.new(rel.Position * scale) * (rel - rel.Position)
			desc.Size = desc.Size * scale
			desc.CFrame = CFrame.new(CENTER_WORLD) * orientRot * scaledRel
			-- Scale child Attachments too so MuzzleAttachment stays at true scaled barrel tip
			for _, child in desc:GetChildren() do
				if child:IsA("Attachment") then
					child.Position = child.Position * scale
				end
			end
			solidBaseTrans[desc] = desc.Transparency
		end
	end

	-- Roll edge-on weapons +90 deg around world X so their broad profile faces the camera with cutting edge down.
	local minBeforeRoll, maxBeforeRoll, hasBefore = computeWorldAABB({ sModel })
	if hasBefore and (not isMaterial) then
		local spanBefore = maxBeforeRoll - minBeforeRoll
		if spanBefore.Z > spanBefore.Y * 1.05 then
			local rollRot = CFrame.Angles(math.rad(90), 0, 0)
			orientRot = rollRot * orientRot
			local rollAroundCenter = CFrame.new(CENTER_WORLD) * rollRot * CFrame.new(-CENTER_WORLD)
			for _, desc in sModel:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.CFrame = rollAroundCenter * desc.CFrame
				end
			end
		end
	end

	-- Compute true world AABB and recenter exactly on CENTER_WORLD before cloning hologram shell.
	local minF, maxF, hasFinal = computeWorldAABB({ sModel })
	local recenterDelta = Vector3.zero
	if hasFinal then
		local rawCenter = (minF + maxF) * 0.5
		if (rawCenter - CENTER_WORLD).Magnitude > 1e-4 then
			recenterDelta = CENTER_WORLD - rawCenter
			for _, desc in sModel:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.CFrame = desc.CFrame + recenterDelta
				end
			end
			minF += recenterDelta
			maxF += recenterDelta
		end
	else
		minF = CENTER_WORLD - Vector3.new(1.5, 0.5, 0.3)
		maxF = CENTER_WORLD + Vector3.new(1.5, 0.5, 0.3)
	end

	local aabbCenter = (minF + maxF) * 0.5
	local finalSize = maxF - minF
	local halfLenX = math.max(0.5, finalSize.X * 0.5)
	currentWeaponMin = minF
	currentWeaponMax = maxF

	local muzzleLocal: Vector3
	local muzzleDir: Vector3
	local opticLocal: Vector3
	local coreLocal: Vector3
	local frameLocal: Vector3
	local magLocal: Vector3
	local edgeY = 1

	local authored = AUTHORED_WEAPON_ANCHORS[assetKey]
	if authored then
		local function fromNorm(uv: Vector2): Vector3
			return (aabbCenter - CENTER_WORLD) + Vector3.new(uv.X * finalSize.X, uv.Y * finalSize.Y, 0)
		end
		edgeY = authored.EdgeY
		muzzleDir = Vector3.new(if authored.Tip < 0 then -1 else 1, 0, 0)
		muzzleLocal = fromNorm(authored.Muzzle)
		opticLocal = fromNorm(authored.Optic)
		coreLocal = fromNorm(authored.Core)
		frameLocal = fromNorm(authored.Frame)
		magLocal = if authored.Mag then fromNorm(authored.Mag) else frameLocal
	else
		-- Fallback for unlisted weapons using true world part extents.
		local leftMinY, leftMaxY = math.huge, -math.huge
		local rightMinY, rightMaxY = math.huge, -math.huge
		local leftCount, rightCount = 0, 0
		local leftTipY, rightTipY = aabbCenter.Y, aabbCenter.Y
		local bestLeftX, bestRightX = math.huge, -math.huge

		for _, desc in sModel:GetDescendants() do
			if desc:IsA("BasePart") then
				local p = desc.Position
				local half = getPartWorldHalfExtents(desc)
				local pMinX, pMaxX = p.X - half.X, p.X + half.X
				local pMinY, pMaxY = p.Y - half.Y, p.Y + half.Y
				if pMinX < bestLeftX then
					bestLeftX = pMinX
					leftTipY = p.Y
				end
				if pMaxX > bestRightX then
					bestRightX = pMaxX
					rightTipY = p.Y
				end
				if p.X < aabbCenter.X then
					leftMinY = math.min(leftMinY, pMinY)
					leftMaxY = math.max(leftMaxY, pMaxY)
					leftCount += 1
				else
					rightMinY = math.min(rightMinY, pMinY)
					rightMaxY = math.max(rightMaxY, pMaxY)
					rightCount += 1
				end
			end
		end

		local leftSpanY = if leftCount > 0 then (leftMaxY - leftMinY) else finalSize.Y
		local rightSpanY = if rightCount > 0 then (rightMaxY - rightMinY) else finalSize.Y
		local frontSign = if leftSpanY <= rightSpanY then -1 else 1
		local baseOffset = aabbCenter - CENTER_WORLD

		if isMelee then
			edgeY = 1
			muzzleDir = Vector3.new(frontSign, 0, 0)
			muzzleLocal = baseOffset + Vector3.new(frontSign * 0.25 * finalSize.X, 0.35 * finalSize.Y, 0)
			opticLocal = baseOffset + Vector3.new(-frontSign * 0.32 * finalSize.X, 0, 0)
			coreLocal = baseOffset
			frameLocal = baseOffset + Vector3.new(-frontSign * 0.12 * finalSize.X, 0, 0)
			magLocal = frameLocal
		else
			local muzzleWorld = Vector3.new(
				if frontSign < 0 then minF.X else maxF.X,
				math.clamp(if frontSign < 0 then leftTipY else rightTipY, minF.Y, maxF.Y),
				aabbCenter.Z
			)
			-- Accept MuzzlePoint only when it lies within 12% of an X end and inside Y bounds.
			if rawMuzzleWorld then
				local relMuzzle = cf:PointToObjectSpace(rawMuzzleWorld)
				local candidate = (CFrame.new(CENTER_WORLD) * orientRot):PointToWorldSpace(relMuzzle * scale) + recenterDelta
				local distFromLeft = math.abs(candidate.X - minF.X)
				local distFromRight = math.abs(candidate.X - maxF.X)
				if candidate.Y >= minF.Y and candidate.Y <= maxF.Y and math.min(distFromLeft, distFromRight) <= (finalSize.X * 0.12) then
					muzzleWorld = Vector3.new(
						math.clamp(candidate.X, minF.X, maxF.X),
						math.clamp(candidate.Y, minF.Y, maxF.Y),
						aabbCenter.Z
					)
					frontSign = if distFromLeft <= distFromRight then -1 else 1
				end
			end
			edgeY = 1
			muzzleDir = Vector3.new(frontSign, 0, 0)
			muzzleLocal = muzzleWorld - CENTER_WORLD
			opticLocal = baseOffset + Vector3.new(0, 0.5 * finalSize.Y, 0)
			coreLocal = baseOffset
			frameLocal = baseOffset + Vector3.new(-frontSign * 0.28 * finalSize.X, -0.30 * finalSize.Y, 0)
			magLocal = baseOffset + Vector3.new(-frontSign * 0.08 * finalSize.X, -0.5 * finalSize.Y, 0)
		end
	end

	-- Build matching Multi-Layer Hologram Shell clone (clean sci-fi ForceField + Neon Highlight, stripped of wood/metal textures)
	local hModel = sModel:Clone()
	hModel.Name = "WorkbenchHolo_" .. assetKey
	for _, desc in hModel:GetDescendants() do
		if desc:IsA("SurfaceAppearance") or desc:IsA("Decal") or desc:IsA("Texture") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			if desc:IsA("MeshPart") then
				desc.TextureID = ""
			end
			desc.Material = Enum.Material.ForceField
			desc.Color = HOLO_CYAN
			desc.Transparency = 1.0
			desc.CastShadow = false
			-- Slight 1.008x shell expansion avoids Z-fighting during smooth solid->holo cross-fade
			desc.Size = desc.Size * 1.008
			table.insert(holoParts, desc)
		end
	end

	local hl = Instance.new("Highlight")
	hl.Name = "ShdHoloHighlight"
	hl.Adornee = hModel
	hl.FillColor = Color3.fromRGB(16, 130, 210)
	hl.FillTransparency = 1.0
	hl.OutlineColor = HOLO_OUTLINE
	hl.OutlineTransparency = 1.0
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Enabled = false
	hl.Parent = hModel

	-- Laser Scan Sweep Plane (sweeps across weapon when transitioning to/from Hologram Core mode!)
	local scanPlane = Instance.new("Part")
	scanPlane.Name = "HoloScanSweepPlane"
	scanPlane.Anchored = true
	scanPlane.CanCollide = false
	scanPlane.CanQuery = false
	scanPlane.Material = Enum.Material.Neon
	scanPlane.Color = HOLO_OUTLINE
	scanPlane.Transparency = 1.0
	scanPlane.Size = Vector3.new(0.04, finalSize.Y + 0.9, finalSize.Z + 1.1)
	scanPlane.CFrame = CFrame.new(CENTER_WORLD)
	scanPlane.Parent = roomFolder

	sModel.Parent = roomFolder
	hModel.Parent = roomFolder

	local mf = Instance.new("Folder")
	mf.Name = "WorkbenchModOverlays"
	mf.Parent = roomFolder
	local cfFolder = Instance.new("Folder")
	cfFolder.Name = "WorkbenchCoreFx"
	cfFolder.Parent = roomFolder

	solidModel = sModel
	holoModel = hModel
	holoHighlight = hl
	scanPlaneRef = scanPlane
	modFolder = mf
	coreFxFolder = cfFolder
	currentModelBounds = Vector3.new(math.max(finalSize.X, 0.5), math.max(finalSize.Y, 0.4), math.max(finalSize.Z, 0.3))

	local anchors: WeaponAnchors = {
		Muzzle = muzzleLocal,
		MuzzleDir = muzzleDir,
		Optic = opticLocal,
		Core = coreLocal,
		Frame = frameLocal,
		Mag = magLocal,
		EdgeY = edgeY,
		GripDiameter = if authored and authored.GripDiameter then authored.GripDiameter else math.clamp(finalSize.Y * 0.3, 0.16, 0.5),
		HeadDepth = if authored and authored.HeadDepth then authored.HeadDepth else 0.30,
		Height = finalSize.Y,
		HalfLenX = halfLenX,
	}
	currentAnchors = anchors
	return anchors
end

local function setHoloTarget(targetVal: number, immediate: boolean?)
	if targetVal ~= holoTarget then
		holoTarget = targetVal
		scanSweepT = 0.0
	end
	if immediate then
		holoBlend = targetVal
		scanSweepT = 1.0
	end
end

local function ensureArmoryRoom()
	if roomFolder and roomFolder.Parent then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ShdWorkbenchArmoryRoom"
	folder.Parent = Workspace
	roomFolder = folder

	local function wall(name: string, size: Vector3, offset: Vector3, mat: Enum.Material, col: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Size = size
		p.CFrame = CFrame.new(ROOM_ORIGIN + offset)
		p.Material = mat
		p.Color = col
		p.Parent = folder
		return p
	end

	-- Wide studio room keeps walls well outside zoomed-out mobile camera orbits (up to ~22 studs).
	wall("Floor", Vector3.new(58, 0.5, 58), Vector3.new(0, -0.25, 0), Enum.Material.SmoothPlastic, Color3.fromRGB(17, 18, 20))
	wall("Ceiling", Vector3.new(58, 0.5, 58), Vector3.new(0, 24.25, 0), Enum.Material.Metal, ROOM_COLOR)
	wall("BackWall", Vector3.new(58, 24, 0.5), Vector3.new(0, 12, -28.5), Enum.Material.Metal, ROOM_COLOR)
	wall("FrontWall", Vector3.new(58, 24, 0.5), Vector3.new(0, 12, 28.5), Enum.Material.Metal, ROOM_COLOR)
	wall("LeftWall", Vector3.new(0.5, 24, 58), Vector3.new(-28.5, 12, 0), Enum.Material.Metal, ROOM_COLOR)
	wall("RightWall", Vector3.new(0.5, 24, 58), Vector3.new(28.5, 12, 0), Enum.Material.Metal, ROOM_COLOR)

	local ring = Instance.new("Part")
	ring.Name = "FloorHoloRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.06, 6.4, 6.4)
	ring.CFrame = CFrame.new(ROOM_ORIGIN + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Material = Enum.Material.Neon
	ring.Color = C.SignalOrange
	ring.Transparency = 0.62
	ring.Parent = folder

	local keyAnchor = wall("KeyLight", Vector3.new(0.2, 0.2, 0.2), Vector3.new(6, 13.5, 8), Enum.Material.SmoothPlastic, ROOM_COLOR)
	keyAnchor.Transparency = 1
	local keyLight = Instance.new("PointLight")
	keyLight.Color = Color3.fromRGB(255, 224, 190)
	keyLight.Brightness = 2.6
	keyLight.Range = 58
	keyLight.Parent = keyAnchor

	local rimAnchor = wall("RimLight", Vector3.new(0.2, 0.2, 0.2), Vector3.new(-7, 10.5, -7), Enum.Material.SmoothPlastic, ROOM_COLOR)
	rimAnchor.Transparency = 1
	local rimLight = Instance.new("PointLight")
	rimLight.Color = Color3.fromRGB(92, 200, 255)
	rimLight.Brightness = 2.1
	rimLight.Range = 58
	rimLight.Parent = rimAnchor
end

function ShdWeapon3dStage.EnterRoom()
	ensureArmoryRoom()
	local cam = Workspace.CurrentCamera
	if cam and savedCamType == nil then
		savedCamType = cam.CameraType
		savedCamFov = cam.FieldOfView
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = STAGE_FOV_DEG
	end

	if not inputBeganConn then
		inputBeganConn = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				isDragging = true
				lastDragPos = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
	end
	if not inputChangedConn then
		inputChangedConn = UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
			if input.UserInputType == Enum.UserInputType.MouseWheel and not gameProcessed then
				userManualZoom = true
				local maxZoomOut = math.max(20.0, lastFitDist * 1.45)
				targetOrbitDist = math.clamp(targetOrbitDist - input.Position.Z * 0.65, 2.4, maxZoomOut)
				return
			end
			if isDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local cur = Vector2.new(input.Position.X, input.Position.Y)
				local delta = cur - lastDragPos
				lastDragPos = cur
				targetOrbitYaw -= delta.X * 0.0085
				targetOrbitPitch = math.clamp(targetOrbitPitch + delta.Y * 0.0065, -0.52, 0.88)
			end
		end)
	end
	if not inputEndedConn then
		inputEndedConn = UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				isDragging = false
			end
		end)
	end

	if not renderConn then
		local elapsed = 0
		renderConn = RunService.RenderStepped:Connect(function(dt: number)
			local curCam = Workspace.CurrentCamera
			if not curCam or not roomFolder or not roomFolder.Parent then
				return
			end
			elapsed += dt

			-- Smooth camera orbit + slot focus lerp (never fights user drag)
			local vpSize = curCam.ViewportSize
			if (not userManualZoom) and (vpSize - lastFramedVp).Magnitude > 2.0 then
				lastFramedVp = vpSize
				lastFitDist = computeFitOrbitDist(currentModelBounds, targetOrbitYaw, targetOrbitPitch, STAGE_FOV_DEG, vpSize, stageReserveForPins)
				targetOrbitDist = lastFitDist
			end

			local camAlpha = math.clamp(dt * 8.5, 0, 1)
			orbitYaw += (targetOrbitYaw - orbitYaw) * camAlpha
			orbitPitch += (targetOrbitPitch - orbitPitch) * camAlpha
			orbitDist += (targetOrbitDist - orbitDist) * camAlpha
			focusOffset = focusOffset:Lerp(targetFocusOffset, camAlpha)

			-- Keep camera above the armory floor even when zoomed out on mobile viewports.
			local minSafePitch = -math.asin(math.clamp((CENTER_WORLD.Y - ROOM_ORIGIN.Y - 0.8) / math.max(orbitDist, 1.0), 0.12, 0.72))
			local clampedPitch = math.clamp(orbitPitch, minSafePitch, 0.88)

			-- Shift camera look-at in screen plane so CENTER_WORLD projects directly onto the center of the free area.
			local freeLeft, freeRight, freeTop, freeBottom = computeFreeStageRect(vpSize)
			local freeW = math.max(80, freeRight - freeLeft)
			local freeCenterX = (freeLeft + freeRight) * 0.5
			local freeCenterY = (freeTop + freeBottom) * 0.5
			local tanHalfV = math.tan(math.rad(curCam.FieldOfView) * 0.5)
			local tanHalfH = tanHalfV * (vpSize.X / math.max(vpSize.Y, 1))
			local ndcShiftX = (freeCenterX - vpSize.X * 0.5) / math.max(vpSize.X * 0.5, 1)
			local ndcShiftY = (vpSize.Y * 0.5 - freeCenterY) / math.max(vpSize.Y * 0.5, 1)

			local rotCf = CFrame.Angles(0, orbitYaw, 0) * CFrame.Angles(-clampedPitch, 0, 0)
			local eyeOffset = rotCf * Vector3.new(0, 0, orbitDist)
			local shiftWorld = rotCf.RightVector * (-ndcShiftX * orbitDist * tanHalfH)
				+ rotCf.UpVector * (-ndcShiftY * orbitDist * tanHalfV)
			local lookAt = CENTER_WORLD + focusOffset + shiftWorld
			curCam.CameraType = Enum.CameraType.Scriptable
			curCam.CFrame = CFrame.lookAt(lookAt + eyeOffset, lookAt)

			-- Smooth Hologram Cross-Fade + Laser Scan Sweep Plane
			local blendSpeed = dt * 2.4
			if holoBlend < holoTarget then
				holoBlend = math.min(holoTarget, holoBlend + blendSpeed)
			elseif holoBlend > holoTarget then
				holoBlend = math.max(holoTarget, holoBlend - blendSpeed)
			end

			for part, baseT in solidBaseTrans do
				if part.Parent then
					part.Transparency = baseT + (1.0 - baseT) * holoBlend
				end
			end
			local holoPulse = math.sin(elapsed * 4.5) * 0.04
			for _, hp in holoParts do
				if hp.Parent then
					hp.Transparency = 1.0 - (0.58 + holoPulse) * holoBlend
				end
			end
			if holoHighlight and holoHighlight.Parent then
				holoHighlight.Enabled = holoBlend > 0.02
				holoHighlight.FillTransparency = 1.0 - 0.24 * holoBlend
				holoHighlight.OutlineTransparency = 1.0 - 0.94 * holoBlend
			end
			if scanPlaneRef and scanPlaneRef.Parent and currentAnchors then
				if scanSweepT < 1.0 then
					scanSweepT = math.min(1.0, scanSweepT + dt * 1.85)
					local halfL = currentAnchors.HalfLenX + 0.35
					local xPos = -halfL + (halfL * 2) * scanSweepT
					scanPlaneRef.CFrame = CFrame.new(CENTER_WORLD + Vector3.new(xPos, 0, 0))
					local edgeFade = math.sin(scanSweepT * math.pi)
					scanPlaneRef.Transparency = 1.0 - 0.85 * edgeFade
				else
					scanPlaneRef.Transparency = 1.0
				end
			end

			-- Animate Dual-Gyro Elemental Core FX
			if coreOrbRef and coreOrbRef.Parent then
				local p = coreOrbDiameter * (1 + math.sin(elapsed * 5.2) * 0.14)
				coreOrbRef.Size = Vector3.new(p, p, p)
				local pos = coreOrbRef.Position
				if coreRing1Ref and coreRing1Ref.Parent then
					coreRing1Ref:PivotTo(CFrame.new(pos) * CFrame.Angles(elapsed * 1.9, elapsed * 2.5, 0))
				end
				if coreRing2Ref and coreRing2Ref.Parent then
					coreRing2Ref:PivotTo(CFrame.new(pos) * CFrame.Angles(-elapsed * 2.2, elapsed * 1.4, math.rad(60)))
				end
			end

			-- Project 3D AR pins above/below the weapon AABB (PC) or top/bottom of free area (compact) without overlap or crossing lines.
			local isCompact = vpSize.X < 840 or vpSize.Y < 560
			local pinW = if isCompact then math.clamp(math.floor((freeW - 10) * 0.5), 104, 128) else 146
			local pinH = 44
			local minPx = freeLeft + pinW * 0.5 + 4
			local maxPx = math.max(minPx, freeRight - pinW * 0.5 - 4)
			local minPy = freeTop + pinH * 0.5 + 4
			local maxPy = math.max(minPy, freeBottom - pinH * 0.5 - 4)

			-- Project the 8 corners of the weapon AABB so PC callout rows sit ~40 px clear above and below the model.
			local projWeaponTop = freeBottom
			local projWeaponBot = freeTop
			local hasProjAabb = false
			for _, wx in { currentWeaponMin.X, currentWeaponMax.X } do
				for _, wy in { currentWeaponMin.Y, currentWeaponMax.Y } do
					for _, wz in { currentWeaponMin.Z, currentWeaponMax.Z } do
						local sp, onScr = curCam:WorldToViewportPoint(Vector3.new(wx, wy, wz))
						if onScr and sp.Z > 0 then
							projWeaponTop = math.min(projWeaponTop, sp.Y)
							projWeaponBot = math.max(projWeaponBot, sp.Y)
							hasProjAabb = true
						end
					end
				end
			end
			local pcTopRowY = if hasProjAabb
				then math.clamp(projWeaponTop - 40 - pinH * 0.5, minPy, maxPy)
				else minPy
			local pcBotRowY = if hasProjAabb
				then math.clamp(projWeaponBot + 40 + pinH * 0.5, minPy, maxPy)
				else maxPy

			type SolvedPin = {
				Pin: StagePinEntry,
				Sx: number,
				Sy: number,
				Px: number,
				Py: number,
			}
			local solved: { SolvedPin } = {}
			local topRow: { SolvedPin } = {}
			local botRow: { SolvedPin } = {}

			for _, pin in activePins do
				if pin.Btn.Parent then
					local worldPos = CENTER_WORLD + pin.LocalAnchor
					local screenPos, onScreen = curCam:WorldToViewportPoint(worldPos)
					local visible = onScreen and screenPos.Z > 0
					pin.Btn.Visible = visible
					pin.Line.Visible = visible
					pin.Dot.Visible = visible
					if visible then
						pin.Btn.Size = UDim2.fromOffset(pinW, pinH)
						local sx, sy = screenPos.X, screenPos.Y
						local px = math.clamp(sx, minPx, maxPx)
						local py = if isCompact
							then (if pin.Row == "Top" then minPy else maxPy)
							else (if pin.Row == "Top" then pcTopRowY else pcBotRowY)
						local entry: SolvedPin = { Pin = pin, Sx = sx, Sy = sy, Px = px, Py = py }
						table.insert(solved, entry)
						if pin.Row == "Top" then
							table.insert(topRow, entry)
						else
							table.insert(botRow, entry)
						end
					end
				end
			end

			-- Keep same-row pins cleanly separated left-to-right in projected dot order so leader lines never cross.
			local function separateRow(row: { SolvedPin })
				if #row < 2 then
					return
				end
				table.sort(row, function(a: SolvedPin, b: SolvedPin)
					return a.Sx < b.Sx
				end)
				local minGapX = pinW + 8
				local span = row[2].Px - row[1].Px
				if span < minGapX then
					local mid = (row[1].Px + row[2].Px) * 0.5
					row[1].Px = math.clamp(mid - minGapX * 0.5, minPx, maxPx)
					row[2].Px = math.clamp(row[1].Px + minGapX, minPx, maxPx)
					if row[2].Px - row[1].Px < minGapX then
						row[1].Px = math.clamp(row[2].Px - minGapX, minPx, maxPx)
					end
				end
			end
			separateRow(topRow)
			separateRow(botRow)

			-- General 2D de-overlap pass handles very short viewports where top and bottom rows could meet.
			for _ = 1, 4 do
				for i = 1, #solved do
					for j = i + 1, #solved do
						local a = solved[i]
						local b = solved[j]
						local ox = (pinW + 6) - math.abs(a.Px - b.Px)
						local oy = (pinH + 6) - math.abs(a.Py - b.Py)
						if ox > 0 and oy > 0 then
							if oy <= ox then
								local dir = if a.Py <= b.Py then -1 else 1
								a.Py = math.clamp(a.Py + dir * oy * 0.5, minPy, maxPy)
								b.Py = math.clamp(b.Py - dir * oy * 0.5, minPy, maxPy)
							else
								local dir = if a.Px <= b.Px then -1 else 1
								a.Px = math.clamp(a.Px + dir * ox * 0.5, minPx, maxPx)
								b.Px = math.clamp(b.Px - dir * ox * 0.5, minPx, maxPx)
							end
						end
					end
				end
			end

			for _, item in solved do
				local pin = item.Pin
				local sx, sy, px, py = item.Sx, item.Sy, item.Px, item.Py
				pin.Btn.Position = UDim2.fromOffset(math.round(px), math.round(py))
				pin.Dot.Position = UDim2.fromOffset(math.round(sx), math.round(sy))

				local dx = px - sx
				local dy = py - sy
				local dist = math.sqrt(dx * dx + dy * dy)
				pin.Line.Position = UDim2.fromOffset(math.round((sx + px) * 0.5), math.round((sy + py) * 0.5))
				pin.Line.Size = UDim2.fromOffset(math.round(dist), 2)
				pin.Line.Rotation = math.deg(math.atan2(dy, dx))
			end
		end)
	end
end

function ShdWeapon3dStage.ExitRoom()
	isDragging = false
	stageOverlayHost = nil
	stageReserveForPins = false
	userManualZoom = false
	lastFramedVp = Vector2.zero
	table.clear(activePins)
	clearDisplayModel()
	holoBlend = 0
	holoTarget = 0
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if inputBeganConn then
		inputBeganConn:Disconnect()
		inputBeganConn = nil
	end
	if inputChangedConn then
		inputChangedConn:Disconnect()
		inputChangedConn = nil
	end
	if inputEndedConn then
		inputEndedConn:Disconnect()
		inputEndedConn = nil
	end
	if roomFolder then
		roomFolder:Destroy()
		roomFolder = nil
	end
	local cam = Workspace.CurrentCamera
	if cam and savedCamType ~= nil then
		cam.CameraType = savedCamType
		if savedCamFov then
			cam.FieldOfView = savedCamFov
		end
	end
	savedCamType = nil
	savedCamFov = nil
end

function ShdWeapon3dStage.Cleanup()
	table.clear(activePins)
end

function ShdWeapon3dStage.ShowCraftPreview(
	assetKey: string,
	isMelee: boolean,
	isMaterial: boolean,
	isBlueprintHolo: boolean,
	overlayHost: GuiObject?
)
	if overlayHost then
		stageOverlayHost = overlayHost
	end
	ShdWeapon3dStage.EnterRoom()
	table.clear(activePins)
	stageReserveForPins = false
	userManualZoom = false
	local rebuilt = false
	if displayKey ~= assetKey or not solidModel or not solidModel.Parent then
		buildWeaponDualLayers(assetKey, isMelee, isMaterial)
		setHoloTarget(if isBlueprintHolo then 1 else 0, true)
		rebuilt = true
	else
		setHoloTarget(if isBlueprintHolo then 1 else 0, false)
	end
	local combinedBounds, midOffset = computeCombinedBounds()
	currentModelBounds = combinedBounds
	targetFocusOffset = midOffset
	targetOrbitYaw = 0.0
	targetOrbitPitch = 0.10
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	lastFramedVp = vp
	lastFitDist = computeFitOrbitDist(currentModelBounds, targetOrbitYaw, targetOrbitPitch, STAGE_FOV_DEG, vp, false)
	targetOrbitDist = lastFitDist
	if rebuilt then
		orbitDist = targetOrbitDist
	end
end

function ShdWeapon3dStage.GetSelectedWeaponId(): string
	return selectedWeaponId
end

function ShdWeapon3dStage.GetOpenSlotKey(): string
	return tostring(openSlot)
end

function ShdWeapon3dStage.SetSelectedWeaponId(wId: string)
	selectedWeaponId = wId
	previewModId = nil
	previewCalId = nil
end

function ShdWeapon3dStage.RenderUpgradeOverlay(
	overlayHost: GuiObject,
	rightCardHost: GuiObject,
	ownedWeapons: { [string]: boolean },
	upgrades: { [string]: number },
	ownedMods: { [string]: boolean },
	weaponMods: { [string]: WeaponModLoadout },
	locker: { [string]: number },
	workbenchAction: RemoteEvent,
	onRefresh: () -> (),
	calibrations: { [string]: string }?
)
	stageOverlayHost = overlayHost
	stageReserveForPins = true
	userManualZoom = false
	ShdWeapon3dStage.EnterRoom()
	table.clear(activePins)
	for _, ch in overlayHost:GetChildren() do
		if ch.Name == "ArSlotPin" or ch.Name == "ArLeaderLine" or ch.Name == "ArAnchorDot" or ch.Name == "ArFloatStats" then
			ch:Destroy()
		end
	end
	for _, ch in rightCardHost:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end

	if not ownedWeapons[selectedWeaponId] then
		for wId, owned in ownedWeapons do
			if owned then
				selectedWeaponId = wId
				break
			end
		end
	end

	local wEntry = BackpackConfig.GetWeaponEntry(selectedWeaponId)
	local isMelee = if wEntry then wEntry.IsMelee else false
	local curTier = math.clamp(math.floor(upgrades[selectedWeaponId] or 0), 0, WorkbenchConfig.MaxWeaponUpgradeTier)
	local curCalId = if calibrations and calibrations[selectedWeaponId] then calibrations[selectedWeaponId] else "Standard"
	local wMods = weaponMods[selectedWeaponId] or {}

	-- Reuse existing dual-layer weapon model when switching slots so Hologram transition stays 100% smooth!
	local anchors: WeaponAnchors
	if displayKey ~= selectedWeaponId or not solidModel or not solidModel.Parent or not currentAnchors then
		anchors = buildWeaponDualLayers(selectedWeaponId, isMelee, false)
		setHoloTarget(if openSlot == "Core" then 1 else 0, true)
	else
		anchors = currentAnchors
		setHoloTarget(if openSlot == "Core" then 1 else 0, false)
	end

	-- Clear & rebuild modular 3D attachments snapped flush to barrel muzzle / rail
	if modFolder then
		modFolder:ClearAllChildren()
	end
	if coreFxFolder then
		coreFxFolder:ClearAllChildren()
	end
	coreOrbRef = nil
	coreRing1Ref = nil
	coreRing2Ref = nil

	local activeMuzzle = if openSlot == "Muzzle" and previewModId then previewModId else wMods.Muzzle
	if activeMuzzle and activeMuzzle ~= "" and modFolder then
		local isHolo = openSlot == "Muzzle" and previewModId ~= nil and not ownedMods[activeMuzzle]
		buildBlockingAttachment(modFolder, "Muzzle", activeMuzzle, isMelee, CENTER_WORLD + anchors.Muzzle, anchors.MuzzleDir, anchors, isHolo)
	end

	local activeOptic = if openSlot == "Optic" and previewModId then previewModId else wMods.Optic
	if activeOptic and activeOptic ~= "" and modFolder then
		local isHolo = openSlot == "Optic" and previewModId ~= nil and not ownedMods[activeOptic]
		local opticAnchor = if (not isMelee) and activeOptic == "ExtendedMag" then anchors.Mag else anchors.Optic
		buildBlockingAttachment(modFolder, "Optic", activeOptic, isMelee, CENTER_WORLD + opticAnchor, anchors.MuzzleDir, anchors, isHolo)
	end

	-- A fitted scope replaces the weapon's own; LocalTransparencyModifier survives the solid/holo fade, which rewrites Transparency.
	local replacesScope = (not isMelee) and (activeOptic == "TacticalScope" or activeOptic == "ThermalOptic")
	for _, root in { solidModel, holoModel } :: { Instance? } do
		if not root then
			continue
		end
		for _, desc in root:GetDescendants() do
			if desc:IsA("BasePart") and desc.Name == "OpticScope" then
				desc.LocalTransparencyModifier = if replacesScope then 1 else 0
			end
		end
	end

	-- Callout rows clear mounted attachments too, not just the bare weapon.
	local minAll, maxAll, hasAll = computeWorldAABB({ solidModel, modFolder })
	if hasAll then
		currentWeaponMin = minAll
		currentWeaponMax = maxAll
	end

	-- Elemental Core Chamber FX (Glowing Orb + Dual Gyro Rings + Elemental Sparks!)
	local activeCore = if openSlot == "Core" and previewModId then previewModId else wMods.Core
	if activeCore and activeCore ~= "" and coreFxFolder then
		local cDef = WorkbenchConfig.GetWeaponMod(activeCore)
		local isHolo = openSlot == "Core" and previewModId ~= nil and not ownedMods[activeCore]
		local elemCol = if isHolo then HOLO_CYAN elseif cDef and cDef.ElementColor then cDef.ElementColor else C.SignalOrange
		local coreWorld = CENTER_WORLD + anchors.Core

		coreOrbDiameter = math.clamp(anchors.Height * 0.4, 0.3, 0.5)
		local orb = Instance.new("Part")
		orb.Name = "SkillCoreOrb"
		orb.Anchored = true
		orb.CanCollide = false
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.one * coreOrbDiameter
		orb.Color = elemCol
		orb.Material = Enum.Material.Neon
		orb.Transparency = if isHolo then 0.35 else 0.02
		orb.CFrame = CFrame.new(coreWorld)
		orb.Parent = coreFxFolder
		coreOrbRef = orb

		coreRing1Ref = buildCoreRing(coreFxFolder, "SkillCoreRing1", coreOrbDiameter * 1.7, coreWorld, elemCol, if isHolo then 0.30 else 0.10)
		coreRing2Ref = buildCoreRing(coreFxFolder, "SkillCoreRing2", coreOrbDiameter * 2.2, coreWorld, HOLO_OUTLINE, if isHolo then 0.40 else 0.25)

		local glow = Instance.new("PointLight")
		glow.Color = elemCol
		glow.Brightness = if isHolo then 1.8 else 3.8
		glow.Range = 10
		glow.Parent = orb

		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(elemCol, Color3.fromRGB(255, 255, 255))
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(0.45, 0.95)
		sparks.Rate = if isHolo then 12 else 26
		sparks.Speed = NumberRange.new(0.8, 2.2)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Parent = orb
	end

	-- Compute exact camera fit distance from combined weapon + attachment bounds and free viewport area.
	local combinedBounds, midOffset = computeCombinedBounds()
	currentModelBounds = combinedBounds
	targetFocusOffset = midOffset
	if openSlot == "Muzzle" then
		targetOrbitYaw = anchors.MuzzleDir.X * 0.24
		targetOrbitPitch = 0.08
	elseif openSlot == "Optic" then
		targetOrbitYaw = 0.16
		targetOrbitPitch = 0.16
	elseif openSlot == "Core" then
		targetOrbitYaw = 0.0
		targetOrbitPitch = 0.05
	else
		targetOrbitYaw = 0.0
		targetOrbitPitch = 0.10
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	lastFramedVp = vp
	lastFitDist = computeFitOrbitDist(currentModelBounds, targetOrbitYaw, targetOrbitPitch, STAGE_FOV_DEG, vp, true)
	targetOrbitDist = lastFitDist
	if math.abs(orbitDist - targetOrbitDist) > 4.0 then
		orbitDist = targetOrbitDist
	end

	-- Flip melee callout rows when the cutting edge faces down so Edge and Core stay below the blade.
	local flipMeleeRows = isMelee and anchors.EdgeY < 0
	local muzzleRow: "Top" | "Bottom" = if flipMeleeRows then "Bottom" else "Top"
	local frameRow: "Top" | "Bottom" = if flipMeleeRows then "Top" else "Bottom"
	local pinDefs: { { Key: string, Row: "Top" | "Bottom", Label: string, Val: string, Anchor: Vector3, Off: Vector2 } } = {
		{ Key = "Muzzle", Row = muzzleRow, Label = getSlotDisplayName("Muzzle", isMelee), Val = wMods.Muzzle or "[ EMPTY SLOT ]", Anchor = anchors.Muzzle, Off = Vector2.zero },
		{ Key = "Optic", Row = "Top", Label = getSlotDisplayName("Optic", isMelee), Val = wMods.Optic or "[ EMPTY SLOT ]", Anchor = anchors.Optic, Off = Vector2.zero },
		{ Key = "Core", Row = "Bottom", Label = getSlotDisplayName("Core", isMelee), Val = wMods.Core or "[ EMPTY CORE ]", Anchor = anchors.Core, Off = Vector2.zero },
		{ Key = "Frame", Row = frameRow, Label = getSlotDisplayName("Frame", isMelee), Val = string.format("TIER %d / %d", curTier, WorkbenchConfig.MaxWeaponUpgradeTier), Anchor = anchors.Frame, Off = Vector2.zero },
	}
	for _, p in pinDefs do
		local isAct = openSlot == p.Key
		local accent = if isAct then C.SignalOrange elseif p.Key == "Core" then C.AmberWarning else C.PostureCyan

		local line: Frame = make("Frame", overlayHost, {
			Name = "ArLeaderLine",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = accent,
			BackgroundTransparency = 0.25,
			ZIndex = 4,
		})
		-- Keep anchor dots above both leader lines and callout labels so dots are never hidden.
		local dot: Frame = make("Frame", overlayHost, {
			Name = "ArAnchorDot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = accent,
			ZIndex = 10,
		})
		ShdUiTheme.AddCorner(dot, 999)
		ShdUiTheme.AddStroke(dot, Color3.fromRGB(10, 11, 13), 1.5, 0)

		local pinBtn: TextButton = make("TextButton", overlayHost, {
			Name = "ArSlotPin",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(146, 44),
			BackgroundColor3 = if isAct then C.SurfaceAlt else C.SmokeGlass,
			BackgroundTransparency = 0.12,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 6,
		})
		ShdUiTheme.AddCorner(pinBtn, 4)
		ShdUiTheme.AddStroke(pinBtn, accent, 1.4, 0.12)
		make("TextLabel", pinBtn, {
			Position = UDim2.fromOffset(6, 3),
			Size = UDim2.new(1, -12, 0, 16),
			BackgroundTransparency = 1,
			FontFace = F.Bold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = accent,
			Text = p.Label,
		})
		make("TextLabel", pinBtn, {
			Position = UDim2.fromOffset(6, 20),
			Size = UDim2.new(1, -12, 0, 20),
			BackgroundTransparency = 1,
			FontFace = F.Bold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextPrimary,
			Text = p.Val,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		pinBtn.Activated:Connect(function()
			openSlot = p.Key
			previewModId = nil
			onRefresh()
		end)
		table.insert(activePins, { Key = p.Key, Row = p.Row, Btn = pinBtn, Line = line, Dot = dot, LocalAnchor = p.Anchor, ScreenOffset = p.Off })
	end

	-- Floating AR Stats Badge centered inside the free area, growing upward if it wraps to two lines.
	local freeLeft, freeRight = computeFreeStageRect(vp)
	local freeCenterX = math.round((freeLeft + freeRight) * 0.5)
	local statsW = math.clamp(math.floor(freeRight - freeLeft - 8), 210, 440)
	local baseDmg = if wEntry then wEntry.DamageLabel else 20
	local baseTear = if wEntry then wEntry.TearLabel else 15
	local upgDef = if curTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(curTier) else nil
	local activeCalDef = WorkbenchConfig.GetWeaponCalibration(if openSlot == "Frame" and previewCalId then previewCalId else curCalId)
	local dmgMult = (if upgDef then upgDef.DamageMult else 1.0) * activeCalDef.DamageMult
	local tearMult = (if upgDef then upgDef.TearMult else 1.0) * activeCalDef.TearMult
	local addDmg, addTear = 0, 0
	for _, sKey: WeaponModSlot in { "Muzzle", "Optic", "Core" } do
		local mId = if openSlot == sKey and previewModId then previewModId else (wMods :: any)[sKey]
		if mId then
			local mDef = WorkbenchConfig.GetWeaponMod(mId)
			if mDef then
				addDmg += mDef.DamageAdd
				addTear += mDef.TearAdd
			end
		end
	end
	local statsBadge: TextLabel = make("TextLabel", overlayHost, {
		Name = "ArFloatStats",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0, freeCenterX, 1, -14),
		Size = UDim2.fromOffset(statsW, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.14,
		FontFace = F.Mono,
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = C.SafeEmerald,
		Text = string.format(
			"DMG %d | TEAR %d | %s%s",
			math.floor((baseDmg + addDmg) * dmgMult + 0.5),
			math.floor((baseTear + addTear) * tearMult + 0.5),
			string.upper(activeCalDef.Id),
			if previewModId or previewCalId then " (PREVIEW)" else ""
		),
		ZIndex = 6,
	})
	make("UIPadding", statsBadge, {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	})
	make("UISizeConstraint", statsBadge, {
		MinSize = Vector2.new(statsW, 32),
	})
	ShdUiTheme.AddCorner(statsBadge, 4)
	ShdUiTheme.AddStroke(statsBadge, C.Hairline, 1, 0.3)

	-- Right Floating AR Slot Card
	local slotTitle = openSlot or "Muzzle"
	make("TextLabel", rightCardHost, {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		FontFace = F.Bold,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SignalOrange,
		Text = getSlotDisplayName(slotTitle, isMelee),
	})

	if slotTitle == "Frame" then
		local nextTier = curTier + 1
		local nextDef = if nextTier <= WorkbenchConfig.MaxWeaponUpgradeTier then WorkbenchConfig.GetWeaponUpgradeTier(nextTier) else nil
		local canAfford = nextDef ~= nil
		local costParts: { string } = {}
		if nextDef then
			for matId, need in nextDef.Costs do
				local have = locker[matId] or 0
				if have < need then
					canAfford = false
				end
				local mDef = BackpackConfig.GetMaterialDef(matId)
				table.insert(costParts, string.format("%s %d/%d", if mDef then mDef.DisplayName else matId, have, need))
			end
		end
		make("TextLabel", rightCardHost, {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundTransparency = 1,
			FontFace = F.Body,
			TextSize = 14,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextSecondary,
			Text = if nextDef then nextDef.Summary else "Maximum Frame Tier III reached.",
		})
		make("TextLabel", rightCardHost, {
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundTransparency = 1,
			FontFace = F.Mono,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if canAfford then C.SafeEmerald else C.AmberWarning,
			Text = if #costParts > 0 then ("Cost: " .. table.concat(costParts, " | ")) else "Max Tier",
		})
		local upgBtn: TextButton = make("TextButton", rightCardHost, {
			LayoutOrder = 4,
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundColor3 = if canAfford then C.SignalOrange else C.SurfaceAlt,
			TextColor3 = if canAfford then C.OrangeInk else C.TextMuted,
			FontFace = F.Bold,
			TextSize = 14,
			Text = if not nextDef then "MAX TIER III" elseif canAfford then ("UPGRADE TO TIER " .. tostring(nextTier)) else "MISSING MATERIALS",
			AutoButtonColor = false,
		})
		ShdUiTheme.AddCorner(upgBtn, 4)
		upgBtn.Activated:Connect(function()
			if canAfford then
				workbenchAction:FireServer("UpgradeWeapon", selectedWeaponId)
			end
		end)

		-- Weapon Calibration Profile Selector (5 trade-off profiles)
		make("TextLabel", rightCardHost, {
			LayoutOrder = 10,
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			FontFace = F.Bold,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.PostureCyan,
			Text = "CALIBRATION PROFILE (" .. string.upper(curCalId) .. ")",
		})

		local calOrderIdx = 11
		for _, calId in WorkbenchConfig.WeaponCalibrationsOrder do
			local cDef = WorkbenchConfig.GetWeaponCalibration(calId)
			calOrderIdx += 1
			local isActive = curCalId == cDef.Id
			local isPreview = previewCalId == cDef.Id
			local canAffordCal = true
			local calCostParts: { string } = {}
			if cDef.GoldCost > 0 then
				table.insert(calCostParts, string.format("%dG", cDef.GoldCost))
			end
			for matId, need in cDef.Costs do
				local have = locker[matId] or 0
				if have < need then
					canAffordCal = false
				end
				local mDef = BackpackConfig.GetMaterialDef(matId)
				table.insert(calCostParts, string.format("%s %d/%d", if mDef then mDef.DisplayName else matId, have, need))
			end

			local calRow: TextButton = make("TextButton", rightCardHost, {
				LayoutOrder = calOrderIdx,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = if isActive then C.SafeBg elseif isPreview then C.CyanBg else C.Surface,
				Text = "",
				AutoButtonColor = false,
			})
			ShdUiTheme.AddCorner(calRow, 4)
			ShdUiTheme.AddStroke(calRow, if isActive then C.SafeEmerald elseif isPreview then C.PostureCyan else C.Hairline, 1.2, 0.25)
			make("UIPadding", calRow, {
				PaddingTop = UDim.new(0, 6),
				PaddingBottom = UDim.new(0, 8),
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			})
			make("UIListLayout", calRow, {
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 3),
			})

			make("TextLabel", calRow, {
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				FontFace = F.Bold,
				TextSize = 14,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.TextPrimary,
				Text = string.format("%s [%s]", cDef.DisplayName, if isActive then "ACTIVE" else cDef.RoleTag),
			})
			make("TextLabel", calRow, {
				LayoutOrder = 2,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				FontFace = F.Body,
				TextSize = 13,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.SafeEmerald,
				Text = "+ " .. cDef.ProsLabel,
			})
			make("TextLabel", calRow, {
				LayoutOrder = 3,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				FontFace = F.Body,
				TextSize = 13,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.AmberWarning,
				Text = "- " .. cDef.ConsLabel,
			})
			make("TextLabel", calRow, {
				LayoutOrder = 4,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				FontFace = F.Mono,
				TextSize = 13,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.TextSecondary,
				Text = if #calCostParts > 0 then ("Cost: " .. table.concat(calCostParts, ", ")) else "Cost: FREE",
			})

			if not isActive and isPreview then
				local applyBtn: TextButton = make("TextButton", calRow, {
					LayoutOrder = 5,
					Size = UDim2.new(1, 0, 0, 38),
					BackgroundColor3 = if canAffordCal then C.SignalOrange else C.SurfaceAlt,
					TextColor3 = if canAffordCal then C.OrangeInk else C.TextMuted,
					FontFace = F.Bold,
					TextSize = 13,
					Text = if canAffordCal then "APPLY CALIBRATION" else "MISSING MATERIALS",
					AutoButtonColor = false,
				})
				ShdUiTheme.AddCorner(applyBtn, 4)
				applyBtn.Activated:Connect(function()
					if canAffordCal then
						previewCalId = nil
						workbenchAction:FireServer("CalibrateWeapon", selectedWeaponId, cDef.Id)
					end
				end)
			end

			calRow.Activated:Connect(function()
				if not isActive then
					previewCalId = cDef.Id
					onRefresh()
				end
			end)
		end
		return
	end

	local currentInstalled: string? = (wMods :: any)[slotTitle]
	if currentInstalled and currentInstalled ~= "" then
		local remBtn: TextButton = make("TextButton", rightCardHost, {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundColor3 = C.SurfaceAlt,
			TextColor3 = C.TextPrimary,
			FontFace = F.Bold,
			TextSize = 13,
			Text = "REMOVE CURRENT (LEAVE EMPTY)",
			AutoButtonColor = false,
		})
		ShdUiTheme.AddCorner(remBtn, 4)
		remBtn.Activated:Connect(function()
			previewModId = nil
			workbenchAction:FireServer("InstallWeaponMod", selectedWeaponId, slotTitle, "")
		end)
	end

	local orderIdx = 10
	for _, mId in WorkbenchConfig.WeaponModsOrder do
		local def = WorkbenchConfig.GetWeaponMod(mId)
		if not def or def.Slot ~= slotTitle then
			continue
		end
		if def.AppliesTo ~= "All" and not ((def.AppliesTo == "Melee" and isMelee) or (def.AppliesTo == "Firearm" and not isMelee)) then
			continue
		end
		orderIdx += 1
		local isOwned = ownedMods[def.Id] == true
		local isInstalled = currentInstalled == def.Id
		local isPreview = previewModId == def.Id
		local canCraft = true
		local costStrs: { string } = {}
		for matId, need in def.Costs do
			local have = locker[matId] or 0
			if have < need then
				canCraft = false
			end
			local mDef = BackpackConfig.GetMaterialDef(matId)
			table.insert(costStrs, string.format("%s %d/%d", if mDef then mDef.DisplayName else matId, have, need))
		end

		local row: TextButton = make("TextButton", rightCardHost, {
			LayoutOrder = orderIdx,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = if isInstalled then C.SafeBg elseif isPreview then C.CyanBg else C.Surface,
			Text = "",
			AutoButtonColor = false,
		})
		ShdUiTheme.AddCorner(row, 4)
		ShdUiTheme.AddStroke(row, if isInstalled then C.SafeEmerald elseif isPreview then C.PostureCyan else C.Hairline, 1.2, 0.2)
		make("UIPadding", row, {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		})
		make("UIListLayout", row, {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		})

		make("TextLabel", row, {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = F.Bold,
			TextSize = 14,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextPrimary,
			Text = string.format("%s [%s]", def.DisplayName, if isInstalled then "INSTALLED" elseif isOwned then "OWNED" else "HOLO"),
		})
		make("TextLabel", row, {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = F.Body,
			TextSize = 13,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextSecondary,
			Text = def.Summary,
		})
		if not isOwned then
			make("TextLabel", row, {
				LayoutOrder = 3,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				FontFace = F.Mono,
				TextSize = 13,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.AmberWarning,
				Text = "Needs: " .. table.concat(costStrs, ", "),
			})
		end
		if not isOwned and isPreview then
			local craftBtn: TextButton = make("TextButton", row, {
				LayoutOrder = 4,
				Size = UDim2.new(1, 0, 0, 40),
				BackgroundColor3 = if canCraft then C.SignalOrange else C.SurfaceAlt,
				TextColor3 = if canCraft then C.OrangeInk else C.TextMuted,
				FontFace = F.Bold,
				TextSize = 14,
				Text = if canCraft then "CRAFT & INSTALL NOW" else "SMELT & MOLD MATERIALS FIRST",
				AutoButtonColor = false,
			})
			ShdUiTheme.AddCorner(craftBtn, 4)
			craftBtn.Activated:Connect(function()
				if canCraft then
					previewModId = nil
					workbenchAction:FireServer("CraftWeaponMod", def.Id, selectedWeaponId)
				end
			end)
		end

		row.Activated:Connect(function()
			if isOwned then
				previewModId = nil
				workbenchAction:FireServer("InstallWeaponMod", selectedWeaponId, slotTitle, def.Id)
			else
				previewModId = def.Id
				onRefresh()
			end
		end)
	end
end

return ShdWeapon3dStage
