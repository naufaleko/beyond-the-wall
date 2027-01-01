--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local SurvivalServer = script.Parent.Parent:WaitForChild("survival")
local CloudModelLoader = require(SurvivalServer:WaitForChild("CloudModelLoader"))

type WeaponStats = WeaponConfig.WeaponStats
local ATTR = SurvivalTypes.Attributes
local DEFAULT_LOADOUT: { string } = table.freeze({ "BlockPistol" })
local PRELOAD_FIREARMS: { string } = table.freeze({ "BlockPistol", "BlockShotgun", "BlockSMG", "FrontierRifle", "HeavySniper" })

local WeaponBuilder = {}

local function readAmmoInMag(tool: Tool, stats: WeaponStats): number
	local raw = tool:GetAttribute(ATTR.AmmoInMag)
	if typeof(raw) == "number" and raw == raw then
		return math.clamp(math.floor(raw), 0, stats.MagazineSize)
	end
	return stats.MagazineSize
end

local function weld(parent: BasePart, child: BasePart): WeldConstraint
	local w = Instance.new("WeldConstraint")
	w.Part0 = parent
	w.Part1 = child
	w.Parent = child
	return w
end

local function makePart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	cf: CFrame
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Anchored = false
	p.Massless = true
	return p
end

type CustomFirearmSpec = {
	TargetLengthStuds: number,
	MeshOffsetFromHandle: Vector3,
	MuzzleFromHandle: Vector3,
}

local CUSTOM_FIREARM_SPECS: { [string]: CustomFirearmSpec } = table.freeze({
	BlockPistol = table.freeze({
		TargetLengthStuds = 1.680,
		MeshOffsetFromHandle = Vector3.new(0.0, 0.0849, -0.48),
		MuzzleFromHandle = Vector3.new(0.0, 0.54, -1.32),
	}),
	BlockShotgun = table.freeze({
		TargetLengthStuds = 3.570,
		MeshOffsetFromHandle = Vector3.new(0.043, 0.22, -1.0275),
		MuzzleFromHandle = Vector3.new(0.0, 0.59, -3.44),
	}),
	BlockSMG = table.freeze({
		TargetLengthStuds = 2.940,
		MeshOffsetFromHandle = Vector3.new(0.0575, 0.0156, -0.56),
		MuzzleFromHandle = Vector3.new(0.0, 0.54, -2.04),
	}),
	FrontierRifle = table.freeze({
		TargetLengthStuds = 3.845,
		MeshOffsetFromHandle = Vector3.new(0.066, 0.165, -0.8375),
		MuzzleFromHandle = Vector3.new(0.0, 0.48, -2.74),
	}),
	HeavySniper = table.freeze({
		TargetLengthStuds = 4.320,
		MeshOffsetFromHandle = Vector3.new(0.1027, 0.335, -1.2225),
		MuzzleFromHandle = Vector3.new(0.0, 0.53, -3.56),
	}),
})

local function tryAttachCustomFirearmMesh(tool: Tool, handle: BasePart, weaponId: string): boolean
	local spec = CUSTOM_FIREARM_SPECS[weaponId]
	if not spec then
		return false
	end

	local template = CloudModelLoader.FindTemplate(weaponId, "WeaponModels")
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

	local flipForward = CFrame.Angles(0, math.pi, 0)

	local uniformScale = 1.0
	if #rawParts == 1 then
		local meshPart = rawParts[1]
		local rawLen = math.max(meshPart.Size.Z, 0.01)
		local scale = if math.abs(rawLen - spec.TargetLengthStuds) > 0.10 then (spec.TargetLengthStuds / rawLen) else 1.0
		uniformScale = scale
		meshPart.Name = weaponId .. "Mesh"
		meshPart.Size = meshPart.Size * scale
		meshPart.CFrame = handle.CFrame * CFrame.new(spec.MeshOffsetFromHandle * scale) * flipForward
		meshPart.CanCollide = false
		meshPart.CanQuery = false
		meshPart.CanTouch = false
		meshPart.Massless = true
		meshPart.CastShadow = true
		meshPart.Anchored = false
		CloudModelLoader.ApplyPbrToPart(meshPart, weaponId, Enum.Material.Metal)
		meshPart.Parent = tool
		weld(handle, meshPart)
	else
		local minV = Vector3.new(math.huge, math.huge, math.huge)
		local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, part in rawParts do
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

		local boundsCenter = (minV + maxV) * 0.5
		local rawLen = math.max(maxV.Z - minV.Z, 0.01)
		local scale = if math.abs(rawLen - spec.TargetLengthStuds) > 0.10 then (spec.TargetLengthStuds / rawLen) else 1.0
		uniformScale = scale

		for idx, part in rawParts do
			local relPos = (part.Position - boundsCenter) * scale
			local rotOnly = part.CFrame.Rotation
			part.Name = string.format("%sPart_%d", weaponId, idx)
			part.Size = part.Size * scale
			part.CFrame = handle.CFrame * CFrame.new(spec.MeshOffsetFromHandle * scale) * flipForward * CFrame.new(relPos) * rotOnly
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.CastShadow = true
			part.Anchored = false
			CloudModelLoader.ApplyPbrToPart(part, weaponId, Enum.Material.Metal)
			part.Parent = tool
			weld(handle, part)
		end
	end

	if cloned ~= rawParts[1] then
		cloned:Destroy()
	end

	handle.Transparency = 1.0
	local muzzleAttachment = Instance.new("Attachment")
	muzzleAttachment.Name = "MuzzlePoint"
	muzzleAttachment.Position = spec.MuzzleFromHandle * uniformScale
	muzzleAttachment.Parent = handle
	return true
end

local function buildPistolTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "BlockPistol"
	tool.ToolTip = "Scrap Tactical Pistol (Balanced)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.36, 1.05, 0.34), Color3.fromRGB(48, 52, 60), Enum.Material.Fabric, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "BlockPistol") then
		local frame = makePart("Frame", Vector3.new(0.38, 0.38, 1.48), Color3.fromRGB(72, 78, 88), Enum.Material.Metal, CFrame.new(0, 0.56, -0.44))
		frame.Parent = tool
		weld(handle, frame)

		local barrelTip = makePart("BarrelTip", Vector3.new(0.24, 0.24, 0.24), Color3.fromRGB(36, 40, 46), Enum.Material.Metal, CFrame.new(0, 0.56, -1.24))
		barrelTip.Parent = tool
		weld(frame, barrelTip)

		local rearSight = makePart("RearSight", Vector3.new(0.22, 0.10, 0.16), Color3.fromRGB(38, 42, 48), Enum.Material.Metal, CFrame.new(0, 0.78, 0.16))
		rearSight.Parent = tool
		weld(frame, rearSight)

		local guard = makePart("TriggerGuard", Vector3.new(0.12, 0.24, 0.32), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, CFrame.new(0, 0.22, -0.32))
		guard.Parent = tool
		weld(handle, guard)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.14)
		muzzleAttachment.Parent = barrelTip
	end

	WeaponConfig.ApplyAttributesToTool(tool, "BlockPistol")
	return tool
end

local function buildShotgunTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "BlockShotgun"
	tool.ToolTip = "Scrap Breacher Shotgun (High Tear & Point-Blank Dismember)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.38, 1.00, 0.42), Color3.fromRGB(108, 66, 42), Enum.Material.Wood, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "BlockShotgun") then
		local stock = makePart("Stock", Vector3.new(0.38, 0.52, 1.15), Color3.fromRGB(108, 66, 42), Enum.Material.Wood, CFrame.new(0, 0.26, 0.76))
		stock.Parent = tool
		weld(handle, stock)

		local frame = makePart("Frame", Vector3.new(0.42, 0.46, 1.40), Color3.fromRGB(46, 50, 56), Enum.Material.Metal, CFrame.new(0, 0.52, -0.45))
		frame.Parent = tool
		weld(handle, frame)

		local barrel = makePart("Barrel", Vector3.new(0.28, 0.32, 2.05), Color3.fromRGB(34, 38, 44), Enum.Material.Metal, CFrame.new(0, 0.58, -2.10))
		barrel.Parent = tool
		weld(frame, barrel)

		local pump = makePart("PumpForend", Vector3.new(0.42, 0.34, 0.96), Color3.fromRGB(118, 72, 46), Enum.Material.Wood, CFrame.new(0, 0.44, -1.78))
		pump.Parent = tool
		weld(barrel, pump)

		local barrelTip = makePart("BarrelTip", Vector3.new(0.30, 0.30, 0.20), Color3.fromRGB(28, 30, 36), Enum.Material.Metal, CFrame.new(0, 0.58, -3.18))
		barrelTip.Parent = tool
		weld(barrel, barrelTip)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.14)
		muzzleAttachment.Parent = barrelTip
	end

	WeaponConfig.ApplyAttributesToTool(tool, "BlockShotgun")
	return tool
end

local function buildSmgTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "BlockSMG"
	tool.ToolTip = "Scrap Compact SMG (Full-Auto Limb Shred)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.36, 1.00, 0.36), Color3.fromRGB(38, 42, 48), Enum.Material.Fabric, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "BlockSMG") then
		local frame = makePart("Frame", Vector3.new(0.42, 0.50, 1.75), Color3.fromRGB(54, 60, 68), Enum.Material.Metal, CFrame.new(0, 0.56, -0.58))
		frame.Parent = tool
		weld(handle, frame)

		local mag = makePart("Magazine", Vector3.new(0.24, 1.15, 0.32), Color3.fromRGB(30, 34, 40), Enum.Material.Metal, CFrame.new(0, -0.16, -0.82))
		mag.Parent = tool
		weld(frame, mag)

		local foregrip = makePart("Foregrip", Vector3.new(0.26, 0.65, 0.26), Color3.fromRGB(40, 44, 52), Enum.Material.Fabric, CFrame.new(0, 0.10, -1.26))
		foregrip.Parent = tool
		weld(frame, foregrip)

		local barrelTip = makePart("BarrelTip", Vector3.new(0.24, 0.24, 0.55), Color3.fromRGB(28, 32, 38), Enum.Material.Metal, CFrame.new(0, 0.56, -1.68))
		barrelTip.Parent = tool
		weld(frame, barrelTip)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.30)
		muzzleAttachment.Parent = barrelTip
	end

	WeaponConfig.ApplyAttributesToTool(tool, "BlockSMG")
	return tool
end

local function buildFrontierRifleTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "FrontierRifle"
	tool.ToolTip = "Frontier Marksman Rifle (.308)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.20, -0.24)

	local handle = makePart("Handle", Vector3.new(0.34, 1.02, 0.36), Color3.fromRGB(64, 48, 36), Enum.Material.Wood, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "FrontierRifle") then
		local receiver = makePart("Frame", Vector3.new(0.38, 0.44, 2.35), Color3.fromRGB(48, 54, 62), Enum.Material.Metal, CFrame.new(0, 0.56, -0.82))
		receiver.Parent = tool
		weld(handle, receiver)

		local stock = makePart("Stock", Vector3.new(0.34, 0.52, 1.05), Color3.fromRGB(78, 54, 38), Enum.Material.Wood, CFrame.new(0, 0.44, 0.72))
		stock.Parent = tool
		weld(receiver, stock)

		local barrel = makePart("BarrelTip", Vector3.new(0.18, 0.18, 1.65), Color3.fromRGB(32, 36, 42), Enum.Material.Metal, CFrame.new(0, 0.58, -2.68))
		barrel.Parent = tool
		weld(receiver, barrel)

		local scope = makePart("OpticScope", Vector3.new(0.22, 0.22, 0.96), Color3.fromRGB(26, 30, 36), Enum.Material.Metal, CFrame.new(0, 0.90, -0.58))
		scope.Parent = tool
		weld(receiver, scope)

		local mag = makePart("Magazine", Vector3.new(0.24, 0.62, 0.42), Color3.fromRGB(36, 40, 46), Enum.Material.Metal, CFrame.new(0, 0.14, -0.68))
		mag.Parent = tool
		weld(receiver, mag)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.84)
		muzzleAttachment.Parent = barrel
	end

	WeaponConfig.ApplyAttributesToTool(tool, "FrontierRifle")
	return tool
end

local function buildHeavySniperTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "HeavySniper"
	tool.ToolTip = "Apex .50 BMG Anti-Materiel Sniper (6x Scope & High Tear)"
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.22, -0.18)

	local handle = makePart("Handle", Vector3.new(0.36, 1.02, 0.38), Color3.fromRGB(36, 40, 46), Enum.Material.Metal, CFrame.new(0, 0, 0))
	handle.Parent = tool

	if not tryAttachCustomFirearmMesh(tool, handle, "HeavySniper") then
		local receiver = makePart("Frame", Vector3.new(0.42, 0.46, 2.55), Color3.fromRGB(40, 44, 52), Enum.Material.Metal, CFrame.new(0, 0.52, -0.92))
		receiver.Parent = tool
		weld(handle, receiver)

		local stock = makePart("Stock", Vector3.new(0.34, 0.54, 1.05), Color3.fromRGB(30, 34, 40), Enum.Material.Metal, CFrame.new(0, 0.36, 0.72))
		stock.Parent = tool
		weld(receiver, stock)

		local barrel = makePart("BarrelTip", Vector3.new(0.20, 0.20, 1.85), Color3.fromRGB(64, 70, 78), Enum.Material.Metal, CFrame.new(0, 0.53, -2.85))
		barrel.Parent = tool
		weld(receiver, barrel)

		local scope = makePart("OpticScope", Vector3.new(0.24, 0.24, 1.35), Color3.fromRGB(24, 28, 34), Enum.Material.Metal, CFrame.new(0, 0.92, -0.60))
		scope.Parent = tool
		weld(receiver, scope)

		local mag = makePart("Magazine", Vector3.new(0.26, 0.60, 0.54), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, CFrame.new(0, 0.08, -0.74))
		mag.Parent = tool
		weld(receiver, mag)

		local muzzleAttachment = Instance.new("Attachment")
		muzzleAttachment.Name = "MuzzlePoint"
		muzzleAttachment.Position = Vector3.new(0, 0, -0.94)
		muzzleAttachment.Parent = barrel
	end

	WeaponConfig.ApplyAttributesToTool(tool, "HeavySniper")
	return tool
end

local function buildWeaponById(weaponId: string): Tool
	if weaponId == "BlockShotgun" then
		return buildShotgunTool()
	elseif weaponId == "BlockSMG" then
		return buildSmgTool()
	elseif weaponId == "FrontierRifle" then
		return buildFrontierRifleTool()
	elseif weaponId == "HeavySniper" then
		return buildHeavySniperTool()
	end
	return buildPistolTool()
end

function WeaponBuilder.buildWeaponTool(weaponId: string): Tool
	return buildWeaponById(weaponId)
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

	for _, weaponId in DEFAULT_LOADOUT do
		if backpack:FindFirstChild(weaponId) or (char and char:FindFirstChild(weaponId)) then
			continue
		end
		local tool = buildWeaponById(weaponId)
		tool.Parent = backpack
	end
end


return WeaponBuilder
