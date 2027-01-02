--!strict
-- R15 AJU CombatTestArena pad and dummy spawner/respawner.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Rig = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('RagdollController'):WaitForChild('Rig'))

local DummyArena = {}

DummyArena.ARENA_SPECS = {
	{ name = 'CombatDummy_1', label = 'STRIKER', pos = Vector3.new(-5.5, 3.0, -14.5), color = Color3.fromRGB(255, 174, 42) },
	{ name = 'CombatDummy_2', label = 'VANGUARD', pos = Vector3.new(-1.5, 3.0, -9.5), color = Color3.fromRGB(40, 232, 255) },
	{ name = 'CombatDummy_3', label = 'GUARD', pos = Vector3.new(-5.5, 3.0, -4.5), color = Color3.fromRGB(184, 76, 255) },
}

local arenaFolder = workspace:FindFirstChild('CombatTestArena')
if not arenaFolder then
	arenaFolder = Instance.new('Folder')
	arenaFolder.Name = 'CombatTestArena'
	arenaFolder.Parent = workspace
end

DummyArena.folder = arenaFolder
DummyArena.dummies = {} -- [Model] = { spec, joints, rootAc, saved, conn, ragdolling, recoverAt, hpFill, hpText, lastHitAt }

local dummies = DummyArena.dummies

local function makeMarkerPad(spec)
	local existing = arenaFolder:FindFirstChild('Pad_' .. spec.name)
	if existing then existing:Destroy() end
	local pad = Instance.new('Part')
	pad.Name = 'Pad_' .. spec.name
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.Size = Vector3.new(0.08, 4.4, 4.4)
	pad.Shape = Enum.PartType.Cylinder
	pad.CFrame = CFrame.new(spec.pos.X, 0.04, spec.pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	pad.Color = Color3.fromRGB(34, 38, 46)
	pad.Material = Enum.Material.SmoothPlastic
	pad.Transparency = 0.25
	pad.Parent = arenaFolder

	local ring = Instance.new('Part')
	ring.Name = 'Ring_' .. spec.name
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Size = Vector3.new(0.06, 4.8, 4.8)
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame = CFrame.new(spec.pos.X, 0.02, spec.pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = spec.color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.35
	ring.Parent = arenaFolder
end

local function createDummyModel(spec)
	local desc = Instance.new('HumanoidDescription')
	desc.HeadColor = Color3.fromRGB(224, 228, 234)
	desc.TorsoColor = Color3.fromRGB(48, 54, 64)
	desc.LeftArmColor = Color3.fromRGB(210, 214, 220)
	desc.RightArmColor = Color3.fromRGB(210, 214, 220)
	desc.LeftLegColor = Color3.fromRGB(38, 42, 50)
	desc.RightLegColor = Color3.fromRGB(38, 42, 50)

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn('Failed to create R15 dummy:', model)
		return nil
	end
	model.Name = spec.name
	model:SetAttribute('IsCombatDummy', true)

	local hum = model:FindFirstChildOfClass('Humanoid')
	hum.MaxHealth = 250
	hum.Health = 250
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false

	-- Accent Horizon shoulder stripe on UpperTorso
	local ut = model:FindFirstChild('UpperTorso')
	if ut then
		local core = Instance.new('Part')
		core.Name = 'ChassisCore'
		core.Size = Vector3.new(0.65, 0.65, 0.22)
		core.Color = spec.color
		core.Material = Enum.Material.Neon
		core.CanCollide = false
		core.CanQuery = false
		core.Massless = true
		core.CFrame = ut.CFrame * CFrame.new(0, 0.1, -ut.Size.Z * 0.5)
		core.Parent = model
		local w = Instance.new('WeldConstraint')
		w.Part0 = ut; w.Part1 = core; w.Parent = core
	end

	-- Crisp HP & name billboard
	local head = model:FindFirstChild('Head')
	local hpFill, hpText
	if head then
		local bb = Instance.new('BillboardGui')
		bb.Name = 'DummyHUD'
		bb.Size = UDim2.new(0, 120, 0, 38)
		bb.StudsOffset = Vector3.new(0, 2.5, 0)
		bb.AlwaysOnTop = false
		bb.MaxDistance = 85
		bb.Parent = head

		local lbl = Instance.new('TextLabel')
		lbl.Size = UDim2.new(1, 0, 0, 18)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		lbl.TextSize = 13
		lbl.TextColor3 = Color3.fromRGB(244, 246, 250)
		lbl.TextStrokeTransparency = 0.5
		lbl.Text = spec.label
		lbl.Parent = bb

		local bg = Instance.new('Frame')
		bg.Size = UDim2.new(1, -12, 0, 8)
		bg.Position = UDim2.new(0, 6, 0, 22)
		bg.BackgroundColor3 = Color3.fromRGB(22, 26, 32)
		bg.BorderSizePixel = 0
		bg.Parent = bb

		local cr = Instance.new('UICorner')
		cr.CornerRadius = UDim.new(0, 4)
		cr.Parent = bg

		hpFill = Instance.new('Frame')
		hpFill.Size = UDim2.new(1, 0, 1, 0)
		hpFill.BackgroundColor3 = spec.color
		hpFill.BorderSizePixel = 0
		hpFill.Parent = bg

		local cr2 = Instance.new('UICorner')
		cr2.CornerRadius = UDim.new(0, 4)
		cr2.Parent = hpFill
		hpText = lbl
	end

	local hrp = model:FindFirstChild('HumanoidRootPart')
	if hrp then
		-- Face SpawnLocation (-22, -10)
		local look = Vector3.new(-22, spec.pos.Y, -10)
		model:PivotTo(CFrame.lookAt(spec.pos, look))
		pcall(function() hrp:SetNetworkOwner(nil) end)
	end
	model.Parent = arenaFolder

	local joints, rootAc = Rig.collect(model)
	local rec = {
		spec = spec,
		model = model,
		hum = hum,
		hrp = hrp,
		joints = joints,
		rootAc = rootAc,
		saved = nil,
		conn = nil,
		ragdolling = false,
		recoverAt = 0,
		hpFill = hpFill,
		hpText = hpText,
		lastHitAt = 0,
	}
	dummies[model] = rec

	hum.HealthChanged:Connect(function(hp)
		if rec.hpFill then
			rec.hpFill.Size = UDim2.new(math.clamp(hp / hum.MaxHealth, 0, 1), 0, 1, 0)
		end
	end)
	hum.Died:Connect(function()
		task.delay(3.0, function()
			if rec.conn then rec.conn:Disconnect() end
			dummies[model] = nil
			if model.Parent then model:Destroy() end
			createDummyModel(spec)
		end)
	end)

	return rec
end

function DummyArena.makeMarkerPad(spec)
	return makeMarkerPad(spec)
end

function DummyArena.createDummyModel(spec)
	return createDummyModel(spec)
end

function DummyArena.boot()
	for _, ch in arenaFolder:GetChildren() do ch:Destroy() end
	for _, spec in DummyArena.ARENA_SPECS do
		makeMarkerPad(spec)
		createDummyModel(spec)
	end
end

return DummyArena
