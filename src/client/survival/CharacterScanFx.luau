--!strict

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ScanRigFx = require(script.Parent:WaitForChild("ScanRigFx"))
local UiPlatform = require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("UiPlatform"))

export type ScanMode = "Out" | "In"

export type CharacterScan = {
	Update: (self: CharacterScan, progress: number) -> (),
	Destroy: (self: CharacterScan) -> (),
}

type Pixel = {
	Part: Part,
	Offset: CFrame,
	Jitter: number,
	Size: number,
	LastSize: number,
}

type BodyPart = {
	Part: BasePart,
	HalfHeight: number,
	Pixels: { Pixel },
}

type Hideable = { Source: any, Anchor: BasePart }

local CharacterScanFx = {}

local SCAN_COLOR = Color3.fromRGB(86, 212, 255)
local MAX_PIXELS_PC = 520
local MAX_PIXELS_MOBILE = 220
local MIN_CELL = 0.3
-- Height of the band in which pixels grow or shrink behind the scan line
local DISSOLVE_BAND = 1.7
local MARGIN = 0.5
-- Shares of the timeline: the projector opens, the plane sweeps down, then everything closes
local SWEEP_START = 0.16
local SWEEP_END = 0.84
local ARRIVAL_BURST_END = 0.24
local PARKED = CFrame.new(0, -5000, 0)

local rng = Random.new()

-- World-space half height of a rotated box
local function halfHeight(part: BasePart): number
	local cf = part.CFrame
	local size = part.Size
	return (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) * 0.5
end

local function collectShellOffsets(part: BasePart, cell: number): { Vector3 }
	local size = part.Size
	local nx = math.max(1, math.round(size.X / cell))
	local ny = math.max(1, math.round(size.Y / cell))
	local nz = math.max(1, math.round(size.Z / cell))
	local rounded = part.Name == "Head"
	local offsets = {}
	for x = 1, nx do
		for y = 1, ny do
			for z = 1, nz do
				if x ~= 1 and x ~= nx and y ~= 1 and y ~= ny and z ~= 1 and z ~= nz then
					continue
				end
				local unit = Vector3.new((x - 0.5) / nx - 0.5, (y - 0.5) / ny - 0.5, (z - 0.5) / nz - 0.5)
				-- Skips the box corners, which would stick out of a round head
				if rounded and unit.Magnitude > 0.62 then
					continue
				end
				table.insert(offsets, unit * size)
			end
		end
	end
	return offsets
end

local function buildPixels(parts: { BasePart }, folder: Instance): { BodyPart }
	local budget = if UiPlatform.IsMobileLayout() then MAX_PIXELS_MOBILE else MAX_PIXELS_PC
	local cell = MIN_CELL
	local perPart: { { Vector3 } } = {}
	while true do
		local total = 0
		for i, part in parts do
			perPart[i] = collectShellOffsets(part, cell)
			total += #perPart[i]
		end
		if total <= budget or cell > 1.2 then
			break
		end
		cell *= 1.12
	end

	local bodyParts = {}
	for i, part in parts do
		local pixels = {}
		for _, offset in perPart[i] do
			local pixelPart = Instance.new("Part")
			pixelPart.Name = "ScanPixel"
			pixelPart.Anchored = true
			pixelPart.CanCollide = false
			pixelPart.CanQuery = false
			pixelPart.CanTouch = false
			pixelPart.CastShadow = false
			pixelPart.Material = if rng:NextNumber() < 0.22 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			pixelPart.Color = part.Color:Lerp(SCAN_COLOR, rng:NextNumber(0.1, 0.75))
			local size = cell * rng:NextNumber(0.82, 1.04)
			pixelPart.Size = Vector3.one * size
			pixelPart.CFrame = PARKED
			pixelPart.Parent = folder
			table.insert(pixels, {
				Part = pixelPart,
				Offset = CFrame.new(offset),
				Jitter = rng:NextNumber(-0.35, 0.35),
				Size = size,
				LastSize = size,
			})
		end
		table.insert(bodyParts, { Part = part, HalfHeight = halfHeight(part), Pixels = pixels })
	end
	return bodyParts
end

function CharacterScanFx.new(character: Model, mode: ScanMode): CharacterScan
	local reducedMotion = GuiService.ReducedMotionEnabled
	local folder = Instance.new("Folder")
	folder.Name = "CharacterScanFx"
	folder.Parent = Workspace

	local limbs: { BasePart } = {}
	local hideables: { Hideable } = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			table.insert(hideables, { Source = desc, Anchor = desc })
			local parent = desc.Parent
			local isBody = parent == character and desc.Name ~= "HumanoidRootPart"
			-- Hair, hats, and layered clothing break into pixels together with the body
			local isWorn = parent ~= nil and parent:IsA("Accessory")
			if (isBody or isWorn) and desc.Transparency < 0.95 then
				table.insert(limbs, desc)
			end
		elseif desc:IsA("Decal") then
			local parentPart = desc.Parent
			if parentPart and parentPart:IsA("BasePart") then
				table.insert(hideables, { Source = desc, Anchor = parentPart })
			end
		end
	end

	local limbSet: { [BasePart]: BodyPart } = {}
	local bodyParts = if reducedMotion then {} else buildPixels(limbs, folder)
	for _, body in bodyParts do
		limbSet[body.Part] = body
	end
	local rig = if reducedMotion then nil else ScanRigFx.new(character, folder, UiPlatform.IsMobileLayout())
	local startedAt = os.clock()

	local progress = 0.0
	local destroyed = false

	local function bounds(): (number, number)
		local top, bottom = -math.huge, math.huge
		for _, part in limbs do
			-- Worn items have oversized boxes that reach below the ground
			if part.Parent ~= character then
				continue
			end
			local half = halfHeight(part)
			top = math.max(top, part.Position.Y + half)
			bottom = math.min(bottom, part.Position.Y - half)
		end
		if top == -math.huge then
			local pivot = character:GetPivot().Position
			return pivot.Y + 3.0, pivot.Y - 3.0
		end
		-- Hair and hats rise above the head
		return top + 0.8, bottom
	end

	local function render()
		if destroyed or not character.Parent then
			return
		end
		if reducedMotion then
			local alpha = if mode == "Out" then progress else 1.0 - progress
			for _, item in hideables do
				item.Source.LocalTransparencyModifier = alpha
			end
			return
		end

		local top, bottom = bounds()
		local startY = top + MARGIN
		local endY = bottom - DISSOLVE_BAND - MARGIN
		local sweep = math.clamp((progress - SWEEP_START) / (SWEEP_END - SWEEP_START), 0.0, 1.0)
		local scanY = startY + (endY - startY) * sweep
		local running = sweep > 0.0 and sweep < 1.0
		local pivot = character:GetPivot().Position

		local function isRealVisible(part: BasePart): boolean
			local body = limbSet[part]
			-- A limb is swapped for pixels while the scan line crosses it. Anything else flips at its center
			local half = if body then body.HalfHeight + 0.35 else 0.0
			if mode == "Out" then
				return scanY > part.Position.Y + half
			end
			return scanY < part.Position.Y - half - (if body then DISSOLVE_BAND else 0.0)
		end

		for _, item in hideables do
			item.Source.LocalTransparencyModifier = if isRealVisible(item.Anchor) then 0.0 else 1.0
		end

		for _, body in bodyParts do
			local part = body.Part
			local showPixels = running and part.Parent ~= nil and not isRealVisible(part)
			local partCF = part.CFrame
			for _, pixel in body.Pixels do
				local size = 0.0
				local stretch = 1.0
				local cf = PARKED
				if showPixels then
					cf = partCF * pixel.Offset
					-- 0 while the scan line is still above this pixel, 1 once it is a full band below it
					local passed = math.clamp((cf.Position.Y + pixel.Jitter - scanY) / DISSOLVE_BAND, 0.0, 1.0)
					local loose = if mode == "Out" then passed else 1.0 - passed
					size = pixel.Size * (1.0 - loose)
					stretch = 1.0 + loose * 2.6
					if loose > 0.0 then
						-- Loose pixels spiral up toward the projector
						local ease = loose * loose
						local spin = CFrame.Angles(0, ease * (2.2 + pixel.Jitter * 2.0), 0)
						local offset = spin * ((cf.Position - pivot) * Vector3.new(1, 0, 1)) * (1.0 + math.sin(loose * math.pi) * 0.55)
						local position = Vector3.new(pivot.X, cf.Position.Y + ease * 2.6, pivot.Z) + offset
						cf = CFrame.new(position) * cf.Rotation:Lerp(CFrame.identity, loose)
					end
				end
				if size < 0.03 then
					cf = PARKED
				elseif math.abs(size - pixel.LastSize) > 0.02 then
					pixel.LastSize = size
					pixel.Part.Size = Vector3.new(size, size * stretch, size)
				end
				if pixel.Part.CFrame ~= cf then
					pixel.Part.CFrame = cf
				end
			end
		end

		if rig then
			local burst: number? = nil
			if mode == "Out" and progress > SWEEP_END - 0.04 and progress < 1.0 then
				burst = (progress - SWEEP_END + 0.04) / (1.04 - SWEEP_END)
			elseif mode == "In" and progress < ARRIVAL_BURST_END then
				burst = progress / ARRIVAL_BURST_END
			end
			rig:Render({
				Center = pivot,
				Top = top,
				Bottom = bottom,
				ScanY = scanY,
				Power = math.min(progress / SWEEP_START, (1.0 - progress) / (1.0 - SWEEP_END)),
				Burst = burst,
				Time = os.clock() - startedAt,
			})
		end
	end

	-- After the camera step, which also writes LocalTransparencyModifier on the local character
	local bindName = "CharacterScanFx_" .. tostring(rng:NextInteger(1, 1e9))
	RunService:BindToRenderStep(bindName, Enum.RenderPriority.Last.Value + 1, render)

	local self = {} :: CharacterScan
	function self:Update(nextProgress: number)
		progress = math.clamp(nextProgress, 0.0, 1.0)
	end
	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		RunService:UnbindFromRenderStep(bindName)
		for _, item in hideables do
			item.Source.LocalTransparencyModifier = 0.0
		end
		if rig then
			rig:Destroy()
		end
		folder:Destroy()
	end
	return self
end

return CharacterScanFx
