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
	HalfLenX: number,
}

local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

local ROOM_ORIGIN = Vector3.new(0, 5200, 0)
local CENTER_WORLD = ROOM_ORIGIN + Vector3.new(0, 3.3, 0)
local ROOM_COLOR = Color3.fromRGB(10, 18, 30)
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
local coreRing1Ref: BasePart? = nil
local coreRing2Ref: BasePart? = nil
local currentAnchors: WeaponAnchors? = nil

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

local activePins: { { Btn: TextButton, Line: Frame, Dot: Frame, LocalAnchor: Vector3, ScreenOffset: Vector2 } } = {}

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

-- Procedural multi-part 3D blocking silhouettes for Ammo, Gadgets, and Refined/Molded items
local function buildBlockingItemSilhouette(parent: Model, assetKey: string)
	local dark = Color3.fromRGB(36, 42, 50)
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
local function buildBlockingAttachment(parent: Instance, slot: string, modId: string, isMelee: boolean, anchorWorld: Vector3, muzzleDir: Vector3, isHolo: boolean)
	local baseCol = if isHolo then HOLO_CYAN else Color3.fromRGB(34, 40, 50)
	local accentCol = if isHolo then HOLO_OUTLINE else Color3.fromRGB(74, 82, 94)
	local mat = if isHolo then Enum.Material.ForceField else Enum.Material.Metal
	local alpha = if isHolo then 0.28 else 0
	local dirX = if muzzleDir.X < 0 then -1 else 1

	if slot == "Muzzle" then
		if isMelee then
			if modId == "WeightedPommel" then
				local base = anchorWorld + Vector3.new(dirX * 0.35, 0, 0)
				addPart(parent, Vector3.new(0.62, 0.36, 0.26), CFrame.new(base), baseCol, mat, nil, alpha)
				addPart(parent, Vector3.new(0.14, 0.42, 0.30), CFrame.new(base + Vector3.new(dirX * 0.24, 0, 0)), if isHolo then HOLO_OUTLINE else C.SignalOrange, if isHolo then Enum.Material.ForceField else Enum.Material.Neon, nil, alpha)
			else
				-- Serrated Edge teeth along blade tip
				local base = anchorWorld + Vector3.new(-dirX * 0.45, 0.10, 0)
				addPart(parent, Vector3.new(1.25, 0.08, 0.08), CFrame.new(base), baseCol, mat, nil, alpha)
				for i = -2, 2 do
					addPart(parent, Vector3.new(0.16, 0.14, 0.07), CFrame.new(base + Vector3.new(i * 0.24, 0.09, 0)) * CFrame.Angles(0, 0, math.rad(45)), accentCol, mat, nil, alpha)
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
				addPart(parent, Vector3.new(0.06, 0.16, 0.16), CFrame.new(anchorWorld + Vector3.new(dirX * (len + 0.02), 0, 0)), Color3.fromRGB(12, 14, 18), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, alpha)
			end
		end
	elseif slot == "Optic" then
		if isMelee then
			-- Kinetic / Servo Grip wrap + side piston
			addPart(parent, Vector3.new(0.85, 0.22, 0.22), CFrame.new(anchorWorld), baseCol, mat, Enum.PartType.Cylinder, alpha)
			addPart(parent, Vector3.new(0.65, 0.09, 0.09), CFrame.new(anchorWorld + Vector3.new(0, 0.16, 0.10)), if isHolo then HOLO_OUTLINE else C.SignalOrange, mat, Enum.PartType.Cylinder, alpha)
		elseif modId == "ExtendedMag" then
			-- Dual drum magazine hanging below receiver
			local magPos = anchorWorld + Vector3.new(0, -1.05, 0)
			addPart(parent, Vector3.new(0.28, 0.55, 0.18), CFrame.new(magPos + Vector3.new(0, 0.32, 0)), baseCol, mat, nil, alpha)
			addPart(parent, Vector3.new(0.24, 0.52, 0.52), CFrame.new(magPos + Vector3.new(0, 0, 0.26)) * CFrame.Angles(0, math.rad(90), 0), accentCol, mat, Enum.PartType.Cylinder, alpha)
			addPart(parent, Vector3.new(0.24, 0.52, 0.52), CFrame.new(magPos + Vector3.new(0, 0, -0.26)) * CFrame.Angles(0, math.rad(90), 0), accentCol, mat, Enum.PartType.Cylinder, alpha)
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
			body.Color = Color3.fromRGB(46, 54, 66)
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

	-- Compute exact geometry-snapped barrel muzzle, rail optic, core, and frame anchors
	local finalCf, finalSize = sModel:GetBoundingBox()
	local minX, maxX = finalCf.Position.X - finalSize.X * 0.5, finalCf.Position.X + finalSize.X * 0.5
	local minY, maxY = finalCf.Position.Y - finalSize.Y * 0.5, finalCf.Position.Y + finalSize.Y * 0.5
	local halfLenX = math.max(0.5, finalSize.X * 0.5)

	-- Compare left-half vs right-half vertical thickness (barrel end is always thinner vertically than grip/stock end!)
	local leftMinY, leftMaxY = math.huge, -math.huge
	local rightMinY, rightMaxY = math.huge, -math.huge
	local leftMidY, rightMidY = finalCf.Position.Y, finalCf.Position.Y
	local leftCount, rightCount = 0, 0
	local leftTipY, rightTipY = finalCf.Position.Y, finalCf.Position.Y
	local bestLeftX, bestRightX = math.huge, -math.huge

	for _, desc in sModel:GetDescendants() do
		if desc:IsA("BasePart") then
			local p = desc.Position
			local pMinX = p.X - desc.Size.X * 0.5
			local pMaxX = p.X + desc.Size.X * 0.5
			local pMinY = p.Y - desc.Size.Y * 0.5
			local pMaxY = p.Y + desc.Size.Y * 0.5
			if pMinX < bestLeftX then
				bestLeftX = pMinX
				leftTipY = p.Y
			end
			if pMaxX > bestRightX then
				bestRightX = pMaxX
				rightTipY = p.Y
			end
			if p.X < finalCf.Position.X then
				leftMinY = math.min(leftMinY, pMinY)
				leftMaxY = math.max(leftMaxY, pMaxY)
				leftMidY += p.Y
				leftCount += 1
			else
				rightMinY = math.min(rightMinY, pMinY)
				rightMaxY = math.max(rightMaxY, pMaxY)
				rightMidY += p.Y
				rightCount += 1
			end
		end
	end

	local leftSpanY = if leftCount > 0 then (leftMaxY - leftMinY) else finalSize.Y
	local rightSpanY = if rightCount > 0 then (rightMaxY - rightMinY) else finalSize.Y
	-- The barrel/blade tip side is the thinner vertical half (opposite the handle/grip/stock)
	local frontSign = if leftSpanY <= rightSpanY then -1 else 1
	local barrelTipX = if frontSign < 0 then minX else maxX
	local barrelTipY = if frontSign < 0 then leftTipY else rightTipY

	-- Use exact WeaponBuilder MuzzlePoint transformed into display space when available!
	local muzzleWorld = Vector3.new(barrelTipX, barrelTipY, CENTER_WORLD.Z)
	if rawMuzzleWorld then
		local relMuzzle = cf:PointToObjectSpace(rawMuzzleWorld)
		muzzleWorld = (CFrame.new(CENTER_WORLD) * orientRot):PointToWorldSpace(relMuzzle * scale)
		frontSign = if muzzleWorld.X < CENTER_WORLD.X then -1 else 1
	end

	local muzzleLocal = muzzleWorld - CENTER_WORLD
	local muzzleDir = Vector3.new(frontSign, 0, 0)
	local opticLocal = Vector3.new(if isMelee then -frontSign * halfLenX * 0.45 else -frontSign * halfLenX * 0.05, (maxY - CENTER_WORLD.Y) + 0.04, 0)
	local coreLocal = Vector3.new(0, muzzleLocal.Y - (if isMelee then 0 else 0.06), 0)
	local frameLocal = Vector3.new(-frontSign * halfLenX * 0.42, (minY - CENTER_WORLD.Y) + finalSize.Y * 0.28, 0)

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

	local anchors: WeaponAnchors = {
		Muzzle = muzzleLocal,
		MuzzleDir = muzzleDir,
		Optic = opticLocal,
		Core = coreLocal,
		Frame = frameLocal,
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

	wall("Floor", Vector3.new(32, 0.5, 32), Vector3.new(0, -0.25, 0), Enum.Material.SmoothPlastic, Color3.fromRGB(12, 18, 28))
	wall("Ceiling", Vector3.new(32, 0.5, 32), Vector3.new(0, 14.25, 0), Enum.Material.Metal, ROOM_COLOR)
	wall("BackWall", Vector3.new(32, 14, 0.5), Vector3.new(0, 7, -15.5), Enum.Material.Metal, ROOM_COLOR)
	wall("FrontWall", Vector3.new(32, 14, 0.5), Vector3.new(0, 7, 15.5), Enum.Material.Metal, ROOM_COLOR)
	wall("LeftWall", Vector3.new(0.5, 14, 32), Vector3.new(-15.5, 7, 0), Enum.Material.Metal, ROOM_COLOR)
	wall("RightWall", Vector3.new(0.5, 14, 32), Vector3.new(15.5, 7, 0), Enum.Material.Metal, ROOM_COLOR)

	local ring = Instance.new("Part")
	ring.Name = "FloorHoloRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.06, 5.4, 5.4)
	ring.CFrame = CFrame.new(ROOM_ORIGIN + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Material = Enum.Material.Neon
	ring.Color = C.SignalOrange
	ring.Transparency = 0.62
	ring.Parent = folder

	local keyAnchor = wall("KeyLight", Vector3.new(0.2, 0.2, 0.2), Vector3.new(5, 8.5, 6), Enum.Material.SmoothPlastic, ROOM_COLOR)
	keyAnchor.Transparency = 1
	local keyLight = Instance.new("PointLight")
	keyLight.Color = Color3.fromRGB(255, 224, 190)
	keyLight.Brightness = 2.4
	keyLight.Range = 36
	keyLight.Parent = keyAnchor

	local rimAnchor = wall("RimLight", Vector3.new(0.2, 0.2, 0.2), Vector3.new(-6, 6.5, -5), Enum.Material.SmoothPlastic, ROOM_COLOR)
	rimAnchor.Transparency = 1
	local rimLight = Instance.new("PointLight")
	rimLight.Color = Color3.fromRGB(92, 200, 255)
	rimLight.Brightness = 1.9
	rimLight.Range = 36
	rimLight.Parent = rimAnchor
end

function ShdWeapon3dStage.EnterRoom()
	ensureArmoryRoom()
	local cam = Workspace.CurrentCamera
	if cam and savedCamType == nil then
		savedCamType = cam.CameraType
		savedCamFov = cam.FieldOfView
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 38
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
				targetOrbitDist = math.clamp(targetOrbitDist - input.Position.Z * 0.45, 2.4, 8.5)
				return
			end
			if isDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local cur = Vector2.new(input.Position.X, input.Position.Y)
				local delta = cur - lastDragPos
				lastDragPos = cur
				targetOrbitYaw -= delta.X * 0.0085
				targetOrbitPitch = math.clamp(targetOrbitPitch + delta.Y * 0.0065, -0.85, 0.95)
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
			local camAlpha = math.clamp(dt * 8.5, 0, 1)
			orbitYaw += (targetOrbitYaw - orbitYaw) * camAlpha
			orbitPitch += (targetOrbitPitch - orbitPitch) * camAlpha
			orbitDist += (targetOrbitDist - orbitDist) * camAlpha
			focusOffset = focusOffset:Lerp(targetFocusOffset, camAlpha)

			local center = CENTER_WORLD + focusOffset
			local eyeOffset = CFrame.Angles(0, orbitYaw, 0) * CFrame.Angles(-orbitPitch, 0, 0) * Vector3.new(0, 0, orbitDist)
			curCam.CameraType = Enum.CameraType.Scriptable
			curCam.CFrame = CFrame.lookAt(center + eyeOffset, center)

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
				local p = 0.50 + math.sin(elapsed * 5.2) * 0.07
				coreOrbRef.Size = Vector3.new(p, p, p)
				local pos = coreOrbRef.Position
				if coreRing1Ref and coreRing1Ref.Parent then
					coreRing1Ref.CFrame = CFrame.new(pos) * CFrame.Angles(elapsed * 1.9, elapsed * 2.5, 0)
				end
				if coreRing2Ref and coreRing2Ref.Parent then
					coreRing2Ref.CFrame = CFrame.new(pos) * CFrame.Angles(-elapsed * 2.2, elapsed * 1.4, math.rad(60))
				end
			end

			-- Project 3D AR pins + crisp leader lines directly to the weapon's real 3D anchor points
			local vpSize = curCam.ViewportSize
			for _, pin in activePins do
				if pin.Btn.Parent then
					local worldPos = CENTER_WORLD + pin.LocalAnchor
					local screenPos, onScreen = curCam:WorldToViewportPoint(worldPos)
					local visible = onScreen and screenPos.Z > 0
					pin.Btn.Visible = visible
					pin.Line.Visible = visible
					pin.Dot.Visible = visible
					if visible then
						local sx, sy = screenPos.X, screenPos.Y
						local px = math.clamp(sx + pin.ScreenOffset.X, 290, vpSize.X - 360)
						local py = math.clamp(sy + pin.ScreenOffset.Y, 96, vpSize.Y - 96)
						pin.Btn.Position = UDim2.fromOffset(px, py)
						pin.Dot.Position = UDim2.fromOffset(sx, sy)

						local dx = px - sx
						local dy = py - sy
						local dist = math.sqrt(dx * dx + dy * dy)
						pin.Line.Position = UDim2.fromOffset((sx + px) * 0.5, (sy + py) * 0.5)
						pin.Line.Size = UDim2.fromOffset(dist, 2)
						pin.Line.Rotation = math.deg(math.atan2(dy, dx))
					end
				end
			end
		end)
	end
end

function ShdWeapon3dStage.ExitRoom()
	isDragging = false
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

function ShdWeapon3dStage.ShowCraftPreview(assetKey: string, isMelee: boolean, isMaterial: boolean, isBlueprintHolo: boolean)
	ShdWeapon3dStage.EnterRoom()
	table.clear(activePins)
	if displayKey ~= assetKey or not solidModel or not solidModel.Parent then
		buildWeaponDualLayers(assetKey, isMelee, isMaterial)
		setHoloTarget(if isBlueprintHolo then 1 else 0, true)
	else
		setHoloTarget(if isBlueprintHolo then 1 else 0, false)
	end
	targetFocusOffset = Vector3.zero
	targetOrbitDist = if isMaterial then 4.2 else 5.5
end

function ShdWeapon3dStage.GetSelectedWeaponId(): string
	return selectedWeaponId
end

function ShdWeapon3dStage.SetSelectedWeaponId(wId: string)
	selectedWeaponId = wId
	previewModId = nil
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
	onRefresh: () -> ()
)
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
		buildBlockingAttachment(modFolder, "Muzzle", activeMuzzle, isMelee, CENTER_WORLD + anchors.Muzzle, anchors.MuzzleDir, isHolo)
	end

	local activeOptic = if openSlot == "Optic" and previewModId then previewModId else wMods.Optic
	if activeOptic and activeOptic ~= "" and modFolder then
		local isHolo = openSlot == "Optic" and previewModId ~= nil and not ownedMods[activeOptic]
		buildBlockingAttachment(modFolder, "Optic", activeOptic, isMelee, CENTER_WORLD + anchors.Optic, anchors.MuzzleDir, isHolo)
	end

	-- Elemental Core Chamber FX (Glowing Orb + Dual Gyro Rings + Elemental Sparks!)
	local activeCore = if openSlot == "Core" and previewModId then previewModId else wMods.Core
	if activeCore and activeCore ~= "" and coreFxFolder then
		local cDef = WorkbenchConfig.GetWeaponMod(activeCore)
		local isHolo = openSlot == "Core" and previewModId ~= nil and not ownedMods[activeCore]
		local elemCol = if isHolo then HOLO_CYAN elseif cDef and cDef.ElementColor then cDef.ElementColor else C.SignalOrange
		local coreWorld = CENTER_WORLD + anchors.Core

		local orb = Instance.new("Part")
		orb.Name = "SkillCoreOrb"
		orb.Anchored = true
		orb.CanCollide = false
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.new(0.50, 0.50, 0.50)
		orb.Color = elemCol
		orb.Material = Enum.Material.Neon
		orb.Transparency = if isHolo then 0.35 else 0.02
		orb.CFrame = CFrame.new(coreWorld)
		orb.Parent = coreFxFolder
		coreOrbRef = orb

		local ring1 = Instance.new("Part")
		ring1.Name = "SkillCoreRing1"
		ring1.Anchored = true
		ring1.CanCollide = false
		ring1.Shape = Enum.PartType.Cylinder
		ring1.Size = Vector3.new(0.05, 1.15, 1.15)
		ring1.Color = elemCol
		ring1.Material = Enum.Material.Neon
		ring1.Transparency = if isHolo then 0.50 else 0.18
		ring1.CFrame = CFrame.new(coreWorld)
		ring1.Parent = coreFxFolder
		coreRing1Ref = ring1

		local ring2 = Instance.new("Part")
		ring2.Name = "SkillCoreRing2"
		ring2.Anchored = true
		ring2.CanCollide = false
		ring2.Shape = Enum.PartType.Cylinder
		ring2.Size = Vector3.new(0.04, 1.55, 1.55)
		ring2.Color = HOLO_OUTLINE
		ring2.Material = Enum.Material.Neon
		ring2.Transparency = if isHolo then 0.62 else 0.35
		ring2.CFrame = CFrame.new(coreWorld)
		ring2.Parent = coreFxFolder
		coreRing2Ref = ring2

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

	-- Smooth camera transition per slot: Core swings smoothly to a clean full side profile!
	if openSlot == "Muzzle" then
		targetFocusOffset = anchors.Muzzle
		targetOrbitYaw = anchors.MuzzleDir.X * 0.35
		targetOrbitPitch = 0.08
		targetOrbitDist = 3.4
	elseif openSlot == "Optic" then
		targetFocusOffset = anchors.Optic
		targetOrbitYaw = 0.18
		targetOrbitPitch = 0.22
		targetOrbitDist = 3.8
	elseif openSlot == "Core" then
		targetFocusOffset = anchors.Core
		targetOrbitYaw = 0.0
		targetOrbitPitch = 0.05
		targetOrbitDist = 4.9
	else
		targetFocusOffset = Vector3.zero
		targetOrbitYaw = 0.0
		targetOrbitPitch = 0.10
		targetOrbitDist = 5.4
	end

	-- 4 Projected AR Slot Pins with crisp leader lines pointing directly to the real 3D barrel/rail/core!
	local pinDefs = {
		{ Key = "Muzzle", Label = if isMelee then "EDGE SLOT" else "MUZZLE SLOT", Val = wMods.Muzzle or "[ EMPTY SLOT ]", Anchor = anchors.Muzzle, Off = Vector2.new(anchors.MuzzleDir.X * 66, -78) },
		{ Key = "Optic", Label = if isMelee then "HILT GRIP" else "RAIL / OPTIC", Val = wMods.Optic or "[ EMPTY SLOT ]", Anchor = anchors.Optic, Off = Vector2.new(0, -82) },
		{ Key = "Core", Label = "CENTER CORE [V]", Val = wMods.Core or "[ EMPTY CORE ]", Anchor = anchors.Core, Off = Vector2.new(0, 96) },
		{ Key = "Frame", Label = "FRAME TIER", Val = string.format("TIER %d / %d", curTier, WorkbenchConfig.MaxWeaponUpgradeTier), Anchor = anchors.Frame, Off = Vector2.new(-anchors.MuzzleDir.X * 72, 76) },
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
		local dot: Frame = make("Frame", overlayHost, {
			Name = "ArAnchorDot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = accent,
			ZIndex = 5,
		})
		ShdUiTheme.AddCorner(dot, 999)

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
			Position = UDim2.fromOffset(8, 3),
			Size = UDim2.new(1, -14, 0, 14),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = accent,
			Text = p.Label,
		})
		make("TextLabel", pinBtn, {
			Position = UDim2.fromOffset(8, 19),
			Size = UDim2.new(1, -14, 0, 20),
			BackgroundTransparency = 1,
			Font = F.Bold,
			TextSize = 12,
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
		table.insert(activePins, { Btn = pinBtn, Line = line, Dot = dot, LocalAnchor = p.Anchor, ScreenOffset = p.Off })
	end

	-- Floating AR Stats Badge
	local baseDmg = if wEntry then wEntry.DamageLabel else 20
	local baseTear = if wEntry then wEntry.TearLabel else 15
	local upgDef = if curTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(curTier) else nil
	local dmgMult = if upgDef then upgDef.DamageMult else 1.0
	local tearMult = if upgDef then upgDef.TearMult else 1.0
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
		Position = UDim2.new(0.5, 0, 1, -22),
		Size = UDim2.fromOffset(330, 34),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.14,
		Font = F.Mono,
		TextSize = 13,
		TextColor3 = C.SafeEmerald,
		Text = string.format(
			"DMG %d  |  TEAR %d  |  DRAG TO ROTATE 360%s",
			math.floor((baseDmg + addDmg) * dmgMult + 0.5),
			math.floor((baseTear + addTear) * tearMult + 0.5),
			if previewModId then " (HOLO)" else ""
		),
		ZIndex = 6,
	})
	ShdUiTheme.AddCorner(statsBadge, 4)
	ShdUiTheme.AddStroke(statsBadge, C.Hairline, 1, 0.3)

	-- Right Floating AR Slot Card
	local slotTitle = openSlot or "Muzzle"
	make("TextLabel", rightCardHost, {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		Font = F.Bold,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.SignalOrange,
		Text = string.format("%s AR SLOT", string.upper(slotTitle)),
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
			Font = F.Body,
			TextSize = 13,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextSecondary,
			Text = if nextDef then nextDef.Summary else "Maximum Frame Tier III reached.",
		})
		make("TextLabel", rightCardHost, {
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundTransparency = 1,
			Font = F.Mono,
			TextSize = 11,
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
			Font = F.Bold,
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
		return
	end

	local currentInstalled: string? = (wMods :: any)[slotTitle]
	if currentInstalled and currentInstalled ~= "" then
		local remBtn: TextButton = make("TextButton", rightCardHost, {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundColor3 = C.SurfaceAlt,
			TextColor3 = C.TextPrimary,
			Font = F.Bold,
			TextSize = 12,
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
			Size = UDim2.new(1, 0, 0, if not isOwned and isPreview then 124 else 82),
			BackgroundColor3 = if isInstalled then C.SafeBg elseif isPreview then C.CyanBg else C.Surface,
			Text = "",
			AutoButtonColor = false,
		})
		ShdUiTheme.AddCorner(row, 4)
		ShdUiTheme.AddStroke(row, if isInstalled then C.SafeEmerald elseif isPreview then C.PostureCyan else C.Hairline, 1.2, 0.2)

		make("TextLabel", row, {
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.new(1, -20, 0, 18),
			BackgroundTransparency = 1,
			Font = F.Bold,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextPrimary,
			Text = string.format("%s [%s]", def.DisplayName, if isInstalled then "INSTALLED" elseif isOwned then "OWNED" else "HOLO"),
		})
		make("TextLabel", row, {
			Position = UDim2.fromOffset(10, 26),
			Size = UDim2.new(1, -20, 0, 28),
			BackgroundTransparency = 1,
			Font = F.Body,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.TextSecondary,
			Text = def.Summary,
		})
		if not isOwned then
			make("TextLabel", row, {
				Position = UDim2.fromOffset(10, 56),
				Size = UDim2.new(1, -20, 0, 18),
				BackgroundTransparency = 1,
				Font = F.Mono,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.AmberWarning,
				Text = "Needs: " .. table.concat(costStrs, " | "),
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
		end
		if not isOwned and isPreview then
			local craftBtn: TextButton = make("TextButton", row, {
				Position = UDim2.fromOffset(10, 80),
				Size = UDim2.new(1, -20, 0, 36),
				BackgroundColor3 = if canCraft then C.SignalOrange else C.SurfaceAlt,
				TextColor3 = if canCraft then C.OrangeInk else C.TextMuted,
				Font = F.Bold,
				TextSize = 13,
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
