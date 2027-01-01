--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local CloudModelLoader = require(script.Parent.Parent:WaitForChild("CloudModelLoader"))

local ATTR = SurvivalTypes.Attributes
local WeaponBuilder = {}

local function weld(parent: BasePart, child: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = parent
	w.Part1 = child
	w.Parent = child
end

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Anchored = false
	return p
end

local CUSTOM_CLEAVER_TARGET_HEIGHT = 4.60
local CUSTOM_CLEAVER_GRIP_HEIGHT_RATIO = 0.939 / 4.599 -- Exact leather grip center relative to exported Blender mesh height

local CUSTOM_HATCHET_TARGET_HEIGHT = 2.35
local CUSTOM_HATCHET_GRIP_HEIGHT_RATIO = (2.35 * 0.5 - 0.4888) / 2.35 -- Exact grip center from TacticalHatchet_metrics.json
local CUSTOM_HATCHET_GRIP_Z_OFFSET = -0.0848 -- Matches robloxMeshOffsetFromHandle.Z (-0.0848) after single 180-deg glTF Z-mirror flip

local CUSTOM_KNIFE_TARGET_HEIGHT = 1.85
local CUSTOM_KNIFE_GRIP_HEIGHT_RATIO = (1.85 * 0.5 - 0.46) / 1.85 -- Exact grip center from ScrapCombatKnife_metrics.json
local CUSTOM_KNIFE_GRIP_Z_OFFSET = 0.0

local CUSTOM_GREATHAMMER_TARGET_HEIGHT = 4.80
local CUSTOM_GREATHAMMER_GRIP_HEIGHT_RATIO = (4.80 * 0.5 - 1.4087) / 4.80 -- Exact lower grip center from ScrapGreatHammer_metrics.json
local CUSTOM_GREATHAMMER_GRIP_Z_OFFSET = 0.1658 -- Matches robloxMeshOffsetFromHandle.Z after single 180-deg glTF Z-mirror flip

local function ensureAttachment(parent: BasePart, name: string, pos: Vector3)
	if parent:FindFirstChild(name) then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = name
	att.Position = pos
	att.Parent = parent
end

local function tryAttachCustomMeleeMesh(
	tool: Tool,
	handle: BasePart,
	assetKey: string,
	meshPrefix: string,
	targetHeight: number,
	minValidHeight: number,
	maxValidHeight: number,
	gripHeightRatio: number,
	gripZOffset: number,
	flipY180: boolean
): boolean
	local template = CloudModelLoader.FindTemplate(assetKey, "WeaponModels")
	if not template then
		return false
	end

	local cloned = template:Clone()
	local rawParts: { BasePart } = {}
	if cloned:IsA("BasePart") then
		table.insert(rawParts, cloned)
	else
		for _, desc in cloned:GetDescendants() do
			if desc:IsA("BasePart") then
				table.insert(rawParts, desc)
			elseif desc:IsA("JointInstance") or desc:IsA("WeldConstraint") or desc:IsA("BaseScript") then
				desc:Destroy()
			end
		end
	end

	if #rawParts == 0 then
		cloned:Destroy()
		return false
	end

	-- Compute combined axis-aligned bounds in world space so scale and grip alignment work for both single-MeshPart and multi-part imports
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
	local namedHandlePart: BasePart? = nil
	for _, part in rawParts do
		if #rawParts > 1 and part.Name == "Handle" then
			namedHandlePart = part
		end
		local half = part.Size * 0.5
		local cf = part.CFrame
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = cf:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
					minV = Vector3.new(math.min(minV.X, corner.X), math.min(minV.Y, corner.Y), math.min(minV.Z, corner.Z))
					maxV = Vector3.new(math.max(maxV.X, corner.X), math.max(maxV.Y, corner.Y), math.max(maxV.Z, corner.Z))
				end
			end
		end
	end

	local span = maxV - minV
	local spanY = math.max(span.Y, 0.01)
	local scale = if spanY < minValidHeight or spanY > maxValidHeight then (targetHeight / spanY) else 1.0

	-- Align the exact leather grip center onto Handle (0, 0, 0) regardless of Roblox bounding-box centering
	local gripWorld: Vector3
	if namedHandlePart then
		gripWorld = namedHandlePart.Position
	else
		local centerX = (minV.X + maxV.X) * 0.5
		local centerZ = (minV.Z + maxV.Z) * 0.5
		local gripY = minV.Y + spanY * gripHeightRatio
		gripWorld = Vector3.new(centerX, gripY, centerZ + gripZOffset / scale)
	end

	-- Only flip 180 deg around +Y for meshes whose Open Cloud glTF import faces backward (+Z)
	local yawRot = if flipY180 then CFrame.Angles(0, math.pi, 0) else CFrame.identity

	for idx, part in rawParts do
		local relPos = (part.Position - gripWorld) * scale
		local rotOnly = part.CFrame.Rotation
		part.Size = part.Size * scale
		part.CFrame = handle.CFrame * yawRot * CFrame.new(relPos) * rotOnly
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = true
		part.Anchored = false
		if #rawParts == 1 then
			part.Name = meshPrefix
		elseif part.Name == "Handle" or string.sub(part.Name, 1, 7) == "Handle." then
			part.Name = meshPrefix .. "_" .. tostring(idx)
		end
		CloudModelLoader.ApplyPbrToPart(part, assetKey, Enum.Material.Metal)
		part.Parent = tool
		weld(handle, part)
	end

	if cloned ~= rawParts[1] then
		cloned:Destroy()
	end
	handle.Transparency = 1.0
	return true
end

local function tryAttachCustomCleaverMesh(tool: Tool, handle: BasePart): boolean
	return tryAttachCustomMeleeMesh(
		tool,
		handle,
		MeleeConfig.DefaultWeaponId,
		"CleaverMesh",
		CUSTOM_CLEAVER_TARGET_HEIGHT,
		3.6,
		5.6,
		CUSTOM_CLEAVER_GRIP_HEIGHT_RATIO,
		0.06,
		true
	)
end

local function tryAttachCustomHatchetMesh(tool: Tool, handle: BasePart): boolean
	return tryAttachCustomMeleeMesh(
		tool,
		handle,
		"TacticalHatchet",
		"HatchetMesh",
		CUSTOM_HATCHET_TARGET_HEIGHT,
		1.8,
		3.0,
		CUSTOM_HATCHET_GRIP_HEIGHT_RATIO,
		CUSTOM_HATCHET_GRIP_Z_OFFSET,
		true
	)
end

local function tryAttachCustomKnifeMesh(tool: Tool, handle: BasePart): boolean
	return tryAttachCustomMeleeMesh(
		tool,
		handle,
		"TacticalCombatKnife",
		"CombatKnifeMesh",
		CUSTOM_KNIFE_TARGET_HEIGHT,
		1.3,
		2.4,
		CUSTOM_KNIFE_GRIP_HEIGHT_RATIO,
		CUSTOM_KNIFE_GRIP_Z_OFFSET,
		true
	)
end

local function tryAttachCustomGreatHammerMesh(tool: Tool, handle: BasePart): boolean
	return tryAttachCustomMeleeMesh(
		tool,
		handle,
		"ScrapGreatHammer",
		"GreatHammerMesh",
		CUSTOM_GREATHAMMER_TARGET_HEIGHT,
		3.8,
		5.8,
		CUSTOM_GREATHAMMER_GRIP_HEIGHT_RATIO,
		CUSTOM_GREATHAMMER_GRIP_Z_OFFSET,
		true
	)
end

-- Upright Scrap-Modern cleaver: handle runs along Tool +Y with the wide blade rising up and sharp edge facing forward (-Z)
local function buildCleaverTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = MeleeConfig.DefaultWeaponId
	tool.ToolTip = "Scrap Cleaver (Melee)"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	-- Slight forward tilt in the closed fist so the blade angles aggressively forward in combat guard
	tool.Grip = CFrame.new(0, -0.18, 0) * CFrame.Angles(math.rad(-16), 0, 0)

	local handle = makePart("Handle", Vector3.new(0.24, 1.08, 0.28), Color3.fromRGB(78, 56, 40), Enum.Material.Wood, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if tryAttachCustomCleaverMesh(tool, handle) then
		MeleeConfig.ApplyAttributesToTool(tool, MeleeConfig.DefaultWeaponId)
		return tool
	end

	local pommel = makePart("Pommel", Vector3.new(0.32, 0.16, 0.34), Color3.fromRGB(72, 62, 54), Enum.Material.CorrodedMetal, CFrame.new(0, -0.58, 0))
	pommel.Parent = tool
	weld(handle, pommel)

	local wrap = makePart("GripWrap", Vector3.new(0.28, 0.56, 0.32), Color3.fromRGB(46, 42, 38), Enum.Material.Fabric, CFrame.new(0, -0.06, 0))
	wrap.Parent = tool
	weld(handle, wrap)

	local guard = makePart("Guard", Vector3.new(0.36, 0.16, 0.76), Color3.fromRGB(96, 70, 52), Enum.Material.CorrodedMetal, CFrame.new(0, 0.56, -0.04))
	guard.Parent = tool
	weld(handle, guard)

	local blade = makePart("Blade", Vector3.new(0.08, 2.55, 0.62), Color3.fromRGB(122, 118, 114), Enum.Material.CorrodedMetal, CFrame.new(0, 1.88, -0.04))
	blade.Parent = tool
	weld(guard, blade)

	local edge = makePart("BladeEdge", Vector3.new(0.05, 2.48, 0.14), Color3.fromRGB(204, 208, 214), Enum.Material.Metal, CFrame.new(0, 1.88, -0.39))
	edge.Parent = tool
	weld(blade, edge)

	local spine = makePart("BladeSpine", Vector3.new(0.13, 2.42, 0.14), Color3.fromRGB(92, 60, 44), Enum.Material.CorrodedMetal, CFrame.new(0, 1.84, 0.29))
	spine.Parent = tool
	weld(blade, spine)

	local cleaverTip = makePart(
		"CleaverTip",
		Vector3.new(0.08, 0.44, 0.52),
		Color3.fromRGB(134, 130, 126),
		Enum.Material.CorrodedMetal,
		CFrame.new(0, 3.22, -0.10) * CFrame.Angles(math.rad(-22), 0, 0)
	)
	cleaverTip.Parent = tool
	weld(blade, cleaverTip)

	MeleeConfig.ApplyAttributesToTool(tool, MeleeConfig.DefaultWeaponId)
	return tool
end

function WeaponBuilder.buildCleaverTool(): Tool
	return buildCleaverTool()
end

local function buildTacticalHatchetTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "TacticalHatchet"
	tool.ToolTip = "Tactical Breaching Hatchet (Fast Blade)"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.14, 0) * CFrame.Angles(math.rad(-14), 0, 0)

	local handle = makePart("Handle", Vector3.new(0.22, 1.05, 0.28), Color3.fromRGB(42, 46, 54), Enum.Material.Fabric, CFrame.new(0, 0, 0))
	handle.Parent = tool
	ensureAttachment(handle, "BladeBaseAttachment", Vector3.new(0, 1.35, 0))
	ensureAttachment(handle, "BladeTipAttachment", Vector3.new(0, 1.6638, -0.7351))

	if tryAttachCustomHatchetMesh(tool, handle) then
		MeleeConfig.ApplyAttributesToTool(tool, "TacticalHatchet")
		return tool
	end

	-- Fallback procedural silhouette when Open Cloud mesh is unavailable offline
	handle.Size = Vector3.new(0.22, 1.85, 0.28)
	handle.CFrame = CFrame.new(0, 0.35, 0)

	local pommel = makePart("Pommel", Vector3.new(0.28, 0.16, 0.34), Color3.fromRGB(64, 68, 76), Enum.Material.Metal, CFrame.new(0, -0.58, 0))
	pommel.Parent = tool
	weld(handle, pommel)

	local axeHead = makePart("AxeHead", Vector3.new(0.14, 0.72, 0.94), Color3.fromRGB(96, 102, 112), Enum.Material.Metal, CFrame.new(0, 1.12, -0.20))
	axeHead.Parent = tool
	weld(handle, axeHead)

	local beardEdge = makePart("AxeEdge", Vector3.new(0.06, 0.88, 0.24), Color3.fromRGB(214, 220, 228), Enum.Material.Metal, CFrame.new(0, 1.06, -0.68))
	beardEdge.Parent = tool
	weld(axeHead, beardEdge)

	local rearSpike = makePart("RearSpike", Vector3.new(0.10, 0.22, 0.42), Color3.fromRGB(78, 84, 94), Enum.Material.Metal, CFrame.new(0, 1.16, 0.38))
	rearSpike.Parent = tool
	weld(axeHead, rearSpike)

	MeleeConfig.ApplyAttributesToTool(tool, "TacticalHatchet")
	return tool
end

local function buildTacticalCombatKnifeTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "TacticalCombatKnife"
	tool.ToolTip = "Tactical Combat Knife (Ultra-Fast Blade)"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.10, 0) * CFrame.Angles(math.rad(-12), 0, 0)

	local handle = makePart("Handle", Vector3.new(0.18, 0.72, 0.22), Color3.fromRGB(28, 30, 34), Enum.Material.Fabric, CFrame.new(0, 0, 0))
	handle.Parent = tool
	ensureAttachment(handle, "BladeBaseAttachment", Vector3.new(0, 0.3427, 0))
	ensureAttachment(handle, "BladeTipAttachment", Vector3.new(0, 1.385, 0.0398))

	if tryAttachCustomKnifeMesh(tool, handle) then
		MeleeConfig.ApplyAttributesToTool(tool, "TacticalCombatKnife")
		return tool
	end

	-- Fallback procedural silhouette when Open Cloud mesh is unavailable offline
	local pommel = makePart("Pommel", Vector3.new(0.22, 0.14, 0.24), Color3.fromRGB(54, 58, 66), Enum.Material.Metal, CFrame.new(0, -0.40, 0))
	pommel.Parent = tool
	weld(handle, pommel)

	local guard = makePart("Crossguard", Vector3.new(0.24, 0.08, 0.44), Color3.fromRGB(54, 58, 66), Enum.Material.Metal, CFrame.new(0, 0.36, 0))
	guard.Parent = tool
	weld(handle, guard)

	local blade = makePart("Blade", Vector3.new(0.06, 1.02, 0.24), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, CFrame.new(0, 0.90, -0.02))
	blade.Parent = tool
	weld(guard, blade)

	local edge = makePart("BladeEdge", Vector3.new(0.03, 0.96, 0.08), Color3.fromRGB(205, 212, 222), Enum.Material.Metal, CFrame.new(0, 0.88, -0.15))
	edge.Parent = tool
	weld(blade, edge)

	MeleeConfig.ApplyAttributesToTool(tool, "TacticalCombatKnife")
	return tool
end

local function buildScrapGreatHammerTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "ScrapGreatHammer"
	tool.ToolTip = "Scrap Great Hammer (Heavy Armor Breaker)"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.175, 0) * CFrame.Angles(math.rad(-14), 0, 0)

	local handle = makePart("Handle", Vector3.new(0.24, 1.35, 0.24), Color3.fromRGB(48, 44, 40), Enum.Material.Fabric, CFrame.new(0, 0, 0))
	handle.Parent = tool
	ensureAttachment(handle, "LeftGripAttachment", Vector3.new(0, 1.15, 0))
	ensureAttachment(handle, "ImpactHeadAttachment", Vector3.new(0, 3.1441, -1.0917))
	ensureAttachment(handle, "BladeBaseAttachment", Vector3.new(0, 1.15, 0))
	ensureAttachment(handle, "BladeTipAttachment", Vector3.new(0, 3.1441, -1.0917))

	if tryAttachCustomGreatHammerMesh(tool, handle) then
		MeleeConfig.ApplyAttributesToTool(tool, "ScrapGreatHammer")
		return tool
	end

	-- Fallback procedural silhouette when Open Cloud mesh is unavailable offline
	local shaft = makePart("MainShaft", Vector3.new(0.22, 4.35, 0.22), Color3.fromRGB(76, 78, 82), Enum.Material.CorrodedMetal, CFrame.new(0, 1.35, 0))
	shaft.Parent = tool
	weld(handle, shaft)

	local pommel = makePart("Pommel", Vector3.new(0.38, 0.42, 0.38), Color3.fromRGB(64, 62, 60), Enum.Material.Metal, CFrame.new(0, -0.85, 0))
	pommel.Parent = tool
	weld(shaft, pommel)

	local headCore = makePart("HammerHead", Vector3.new(1.15, 1.10, 2.25), Color3.fromRGB(92, 86, 82), Enum.Material.CorrodedMetal, CFrame.new(0, 3.15, -0.15))
	headCore.Parent = tool
	weld(shaft, headCore)

	local impactFace = makePart("ImpactFace", Vector3.new(1.22, 1.18, 0.28), Color3.fromRGB(162, 166, 174), Enum.Material.Metal, CFrame.new(0, 3.15, -1.24))
	impactFace.Parent = tool
	weld(headCore, impactFace)

	MeleeConfig.ApplyAttributesToTool(tool, "ScrapGreatHammer")
	return tool
end

function WeaponBuilder.buildMeleeTool(weaponId: string): Tool
	if weaponId == "TacticalHatchet" then
		return buildTacticalHatchetTool()
	elseif weaponId == "TacticalCombatKnife" then
		return buildTacticalCombatKnifeTool()
	elseif weaponId == "ScrapGreatHammer" then
		return buildScrapGreatHammerTool()
	end
	return buildCleaverTool()
end

-- Publish a clean anchored visual Model into ReplicatedStorage.WeaponTemplates (not WeaponModels, so CloudModelLoader never re-reads and double-flips it)
function WeaponBuilder.publishPreviewTemplate(weaponId: string)
	local folderInst = ReplicatedStorage:FindFirstChild("WeaponTemplates")
	local folder: Folder
	if folderInst and folderInst:IsA("Folder") then
		folder = folderInst
	else
		local created = Instance.new("Folder")
		created.Name = "WeaponTemplates"
		created.Parent = ReplicatedStorage
		folder = created
	end
	if folder:FindFirstChild(weaponId) then
		return
	end

	local builtTool = WeaponBuilder.buildMeleeTool(weaponId)
	local previewModel = Instance.new("Model")
	previewModel.Name = weaponId
	local copiedParts = 0
	for _, desc in builtTool:GetDescendants() do
		if desc:IsA("BasePart") and desc.Transparency < 0.96 then
			local clonePart = desc:Clone()
			for _, child in clonePart:GetChildren() do
				if child:IsA("JointInstance") or child:IsA("Constraint") or child:IsA("BaseScript") then
					child:Destroy()
				end
			end
			clonePart.Anchored = true
			clonePart.CanCollide = false
			clonePart.CanQuery = false
			clonePart.CanTouch = false
			clonePart.Parent = previewModel
			copiedParts += 1
		end
	end
	builtTool:Destroy()

	if copiedParts > 0 and not folder:FindFirstChild(weaponId) then
		previewModel.Parent = folder
	else
		previewModel:Destroy()
	end
end

function WeaponBuilder.giveToPlayer(player: Player)
	if not player.Parent or player:GetAttribute("BackpackManagedLoadout") == true then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local char = player.Character
	local id = MeleeConfig.DefaultWeaponId
	if backpack:FindFirstChild(id) or (char and char:FindFirstChild(id)) then
		return
	end
	buildCleaverTool().Parent = backpack
end


return WeaponBuilder
