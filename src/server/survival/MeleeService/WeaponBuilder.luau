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

local function tryAttachCustomCleaverMesh(tool: Tool, handle: BasePart): boolean
	local template = CloudModelLoader.FindTemplate(MeleeConfig.DefaultWeaponId, "WeaponModels")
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
	local scale = if spanY < 3.6 or spanY > 5.6 then (CUSTOM_CLEAVER_TARGET_HEIGHT / spanY) else 1.0

	-- Align the exact leather grip center onto Handle (0, 0, 0) regardless of Roblox bounding-box centering
	local gripWorld: Vector3
	if namedHandlePart then
		gripWorld = namedHandlePart.Position
	else
		local centerX = (minV.X + maxV.X) * 0.5
		local centerZ = (minV.Z + maxV.Z) * 0.5
		local gripY = minV.Y + spanY * CUSTOM_CLEAVER_GRIP_HEIGHT_RATIO
		gripWorld = Vector3.new(centerX, gripY, centerZ + 0.06 / scale)
	end

	-- Roblox Open Cloud glTF importer flips Z so rotate 180 deg around +Y to face the sharp edge forward (-Z)
	local flipEdgeForward = CFrame.Angles(0, math.pi, 0)

	for idx, part in rawParts do
		local relPos = (part.Position - gripWorld) * scale
		local rotOnly = part.CFrame.Rotation
		part.Size = part.Size * scale
		part.CFrame = handle.CFrame * flipEdgeForward * CFrame.new(relPos) * rotOnly
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = true
		part.Anchored = false
		if #rawParts == 1 then
			part.Name = "CleaverMesh"
		elseif part.Name == "Handle" or string.sub(part.Name, 1, 7) == "Handle." then
			part.Name = "CleaverMesh_" .. tostring(idx)
		end
		CloudModelLoader.ApplyPbrToPart(part, MeleeConfig.DefaultWeaponId, Enum.Material.Metal)
		part.Parent = tool
		weld(handle, part)
	end

	if cloned ~= rawParts[1] then
		cloned:Destroy()
	end
	handle.Transparency = 1.0
	return true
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

	local handle = makePart("Handle", Vector3.new(0.22, 1.85, 0.28), Color3.fromRGB(42, 46, 54), Enum.Material.Fabric, CFrame.new(0, 0.35, 0))
	handle.Parent = tool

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

function WeaponBuilder.buildMeleeTool(weaponId: string): Tool
	if weaponId == "TacticalHatchet" then
		return buildTacticalHatchetTool()
	end
	return buildCleaverTool()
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
