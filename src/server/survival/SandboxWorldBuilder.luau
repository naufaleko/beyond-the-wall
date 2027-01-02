--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local CloudModelLoader = require(script.Parent:WaitForChild("CloudModelLoader"))
local HighwayBuilderService = require(script.Parent:WaitForChild("HighwayBuilderService"))
local JakartaCityPopulator = require(script.Parent:WaitForChild("JakartaCityPopulator"))
local JakartaRoadSurfaceBuilder = require(script.Parent:WaitForChild("JakartaRoadSurfaceBuilder"))
local MedicalService = require(script.Parent:WaitForChild("MedicalService"))
local ProceduralForestService = require(script.Parent:WaitForChild("ProceduralForestService"))
local SalvageScoutService = require(script.Parent:WaitForChild("SalvageScoutService"))
local ThrowableService = require(script.Parent:WaitForChild("ThrowableService"))
local WorkbenchService = require(script.Parent:WaitForChild("WorkbenchService"))

local SandboxWorldBuilder = {}

local ATTR = SurvivalTypes.Attributes
local CONVOY_REMOTE_NAME = ZoneConfig.ConvoyDeployRemoteName
local SHOP_ACTION_ATTR = "ShelterShopAction"
local lastConvoyDeployAt: { [Player]: number } = {}
local lastShopActionAt: { [Player]: number } = {}
local lastStipendAt: { [Player]: number } = {}
local convoyWired = false
local shopPromptsWired = false
local medPromptBound = false

local function sampleWorldGroundY(worldX: number, worldZ: number, excludeList: { Instance }): number
	local fallbackY = JakartaTerrainData.SampleHeight(worldX, worldZ)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludeList
	params.IgnoreWater = true

	local hit = Workspace:Raycast(Vector3.new(worldX, math.max(fallbackY + 180.0, 420.0), worldZ), Vector3.new(0, -560.0, 0), params)
	if hit and hit.Instance == Workspace.Terrain then
		return hit.Position.Y
	elseif hit and hit.Instance.CanCollide then
		return hit.Position.Y
	end
	return fallbackY
end

local function sampleSpanGroundRange(
	cx: number,
	cz: number,
	dirX: number,
	dirZ: number,
	halfSpan: number,
	excludeList: { Instance }
): (number, number)
	local minY = math.huge
	local maxY = -math.huge
	for _, frac in { -1.0, -0.5, 0.0, 0.5, 1.0 } do
		local sx = cx + dirX * (halfSpan * frac)
		local sz = cz + dirZ * (halfSpan * frac)
		local gy = sampleWorldGroundY(sx, sz, excludeList)
		if gy < minY then
			minY = gy
		end
		if gy > maxY then
			maxY = gy
		end
	end
	return minY, maxY
end

local function createSign(parentPart: BasePart, titleText: string, subtitleText: string, accentColor: Color3, offsetY: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "ZoneMarkerSign"
	-- Use stud-based Scale so world markers shrink naturally with distance
	gui.Size = UDim2.fromScale(7.2, 1.85)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY or (parentPart.Size.Y * 0.5 + 3.0), 0)
	gui.MaxDistance = 75
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.Parent = parentPart
	CollectionService:AddTag(gui, "ShdWorldBillboard")

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	card.BackgroundTransparency = 0.22
	card.BorderSizePixel = 0
	card.Parent = gui

	local outerStroke = Instance.new("UIStroke")
	outerStroke.Color = Color3.fromRGB(72, 80, 92)
	outerStroke.Thickness = 1
	outerStroke.Transparency = 0.35
	outerStroke.Parent = card

	-- Tactical SHD left beacon bar + top hairline accent
	local leftBar = Instance.new("Frame")
	leftBar.Size = UDim2.fromScale(0.025, 1)
	leftBar.Position = UDim2.fromScale(0, 0)
	leftBar.BackgroundColor3 = accentColor
	leftBar.BorderSizePixel = 0
	leftBar.Parent = card

	local topLine = Instance.new("Frame")
	topLine.Size = UDim2.fromScale(0.975, 0.04)
	topLine.Position = UDim2.fromScale(0.025, 0)
	topLine.BackgroundColor3 = accentColor
	topLine.BackgroundTransparency = 0.35
	topLine.BorderSizePixel = 0
	topLine.Parent = card

	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromScale(0.90, 0.20)
	tag.Position = UDim2.fromScale(0.06, 0.10)
	tag.BackgroundTransparency = 1
	tag.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
	tag.TextScaled = true
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.TextColor3 = accentColor
	tag.Text = "SECTOR NODE"
	tag.Parent = card

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(0.90, 0.34)
	title.Position = UDim2.fromScale(0.06, 0.32)
	title.BackgroundTransparency = 1
	title.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(242, 245, 248)
	title.Text = string.upper(titleText)
	title.Parent = card

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(0.90, 0.24)
	sub.Position = UDim2.fromScale(0.06, 0.68)
	sub.BackgroundTransparency = 1
	sub.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
	sub.TextScaled = true
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = Color3.fromRGB(178, 188, 200)
	sub.Text = subtitleText
	sub.Parent = card
end

local function createZoneVolume(folder: Folder, zoneId: string, center: Vector3, trueSize: Vector3): Part
	local vol = Instance.new("Part")
	vol.Name = "ZoneVolume_" .. zoneId
	vol.Anchored = true
	vol.CanCollide = false
	vol.CanQuery = false
	vol.CanTouch = false
	vol.CastShadow = false
	vol.Transparency = 1.0
	-- Clamp physical Part.Size <= 2048 while storing true 8,192-stud bounds in ZoneBoundsSize attribute
	vol.Size = Vector3.new(math.min(trueSize.X, 2048), math.min(trueSize.Y, 2048), math.min(trueSize.Z, 2048))
	vol.CFrame = CFrame.new(center)
	vol:SetAttribute(ZoneConfig.ZoneIdAttribute, zoneId)
	vol:SetAttribute(ZoneConfig.ZoneBoundsSizeAttribute, trueSize)
	vol.Parent = folder
	CollectionService:AddTag(vol, ZoneConfig.ZoneVolumeTag)
	return vol
end

local function makeColliderBox(
	folder: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.Material = material
	p.Color = color
	local trans = transparency or 0.0
	p.Transparency = trans
	if trans >= 0.95 then
		p.CastShadow = false
	end
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
	return p
end

local function attachConvoySurfaceMap(boardAnchor: BasePart, currentStopId: string)
	local sgui = Instance.new("SurfaceGui")
	sgui.Name = "ConvoyRouteMapSurface"
	sgui.Face = Enum.NormalId.Front
	sgui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sgui.CanvasSize = Vector2.new(520, 310)
	sgui.LightInfluence = 0.25
	sgui.Brightness = 1.15
	sgui.MaxDistance = 90
	sgui.Parent = boardAnchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 22, 27)
	bg.BorderSizePixel = 0
	bg.Parent = sgui

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -24, 0, 36)
	header.Position = UDim2.fromOffset(12, 8)
	header.BackgroundTransparency = 1
	header.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	header.TextSize = 20
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = Color3.fromRGB(230, 155, 46)
	header.Text = "SOUTH JAKARTA CONVOY DISPATCH"
	header.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -24, 0, 20)
	sub.Position = UDim2.fromOffset(12, 42)
	sub.BackgroundTransparency = 1
	sub.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
	sub.TextSize = 14
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextColor3 = Color3.fromRGB(178, 190, 203)
	sub.Text = "Press [E] to select Tactical Convoy drop-off point"
	sub.Parent = bg

	for idx, stop in JakartaTerrainData.ConvoyStops do
		local isHere = stop.Id == currentStopId
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -24, 0, 40)
		row.Position = UDim2.fromOffset(12, 70 + (idx - 1) * 46)
		row.BackgroundColor3 = if isHere then Color3.fromRGB(36, 58, 48) else Color3.fromRGB(28, 34, 41)
		row.BorderSizePixel = 0
		row.Parent = bg

		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 6)
		rc.Parent = row

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -130, 1, 0)
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
		lbl.TextSize = 15
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(240, 243, 246)
		lbl.Text = stop.DisplayName
		lbl.Parent = row

		local tag = Instance.new("TextLabel")
		tag.Size = UDim2.fromOffset(112, 40)
		tag.Position = UDim2.new(1, -120, 0, 0)
		tag.BackgroundTransparency = 1
		tag.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
		tag.TextSize = 14
		tag.TextXAlignment = Enum.TextXAlignment.Right
		tag.TextColor3 = if isHere then Color3.fromRGB(82, 199, 142) else Color3.fromRGB(230, 155, 46)
		tag.Text = if isHere then "CURRENT" else stop.ZoneLabel
		tag.Parent = row
	end
end

local function wireConvoyDeployRemote()
	if convoyWired then
		return
	end
	convoyWired = true

	local survivalRemotes = SurvivalRemotes.EnsureServerRemotes()
	local remotesFolder = ReplicatedStorage:WaitForChild(SurvivalRemotes.FolderName)
	local existing = remotesFolder:FindFirstChild(CONVOY_REMOTE_NAME)
	local deployRemote: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		deployRemote = existing
	else
		deployRemote = Instance.new("RemoteEvent")
		deployRemote.Name = CONVOY_REMOTE_NAME
		deployRemote.Parent = remotesFolder
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		lastConvoyDeployAt[player] = nil
	end)

	deployRemote.OnServerEvent:Connect(function(player: Player, rawStopId: unknown)
		if typeof(rawStopId) ~= "string" then
			return
		end
		local now = os.clock()
		local prevAt = lastConvoyDeployAt[player] or 0.0
		if (now - prevAt) < 1.25 then
			return
		end

		local char = player.Character
		if not char or not char:IsDescendantOf(Workspace) then
			return
		end
		local downedState = char:GetAttribute(ATTR.DownedState)
		if char:GetAttribute(LimbConfig.IsDeadAttribute) == true or (typeof(downedState) == "string" and downedState ~= "" and downedState ~= "None") then
			return
		end
		local ragdollMode = char:GetAttribute(RagdollConfig.ModeAttributeName)
		if typeof(ragdollMode) == "string" and ragdollMode ~= "ActiveWalk" then
			return
		end
		if char:GetAttribute(ATTR.CarvingMonster) == true then
			return
		end
		if char:GetAttribute(ATTR.IsCarrying) == true then
			survivalRemotes.SurvivalToast:FireClient(player, "Danger", "Drop carried body before boarding convoy.")
			return
		end
		local medEnds = char:GetAttribute(ATTR.MedicalActionEndsAt)
		if typeof(medEnds) == "number" and medEnds > Workspace:GetServerTimeNow() then
			return
		end

		local root = char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end

		-- Require physical proximity to an active ConvoyDropOffBoard and prevent redundant same-stop deploys
		local nearestBoard: BasePart? = nil
		local bestDist = 24.0
		for _, board in CollectionService:GetTagged(ZoneConfig.ConvoyBoardTag) do
			if board:IsA("BasePart") and board:IsDescendantOf(Workspace) then
				local d = (board.Position - root.Position).Magnitude
				if d <= bestDist then
					bestDist = d
					nearestBoard = board
				end
			end
		end
		if not nearestBoard then
			survivalRemotes.SurvivalToast:FireClient(player, "Danger", "Move closer to a Convoy Dispatch Board.")
			return
		end
		if nearestBoard:GetAttribute("CurrentStopId") == rawStopId then
			return
		end

		local targetStop = nil
		for _, stop in JakartaTerrainData.ConvoyStops do
			if stop.Id == rawStopId then
				targetStop = stop
				break
			end
		end
		if not targetStop then
			return
		end

		lastConvoyDeployAt[player] = now
		-- Pre-stream distant 2-4 km Voxel chunks before pivoting so players never drop through unloaded crust
		pcall(function()
			player:RequestStreamAroundAsync(targetStop.Position, 3.0)
		end)
		if not char.Parent or not root.Parent then
			return
		end

		local excludes: { Instance } = { char }
		local zFolder = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
		if zFolder then
			table.insert(excludes, zFolder)
		end
		local groundY = sampleWorldGroundY(targetStop.Position.X, targetStop.Position.Z, excludes)
		local destPos = Vector3.new(targetStop.Position.X, groundY + 3.2, targetStop.Position.Z)
		local flatLook = Vector3.new(targetStop.LookAt.X, destPos.Y, targetStop.LookAt.Z)

		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		char:PivotTo(CFrame.lookAt(destPos, flatLook))
		survivalRemotes.SurvivalToast:FireClient(player, "Info", "Convoy drop-off: " .. targetStop.DisplayName)
	end)
end

local function placeVisualMesh(
	templateKey: string,
	name: string,
	parentFolder: Instance,
	groundOriginCF: CFrame,
	centerOffsetFromOrigin: Vector3
): BasePart?
	local tpl = CloudModelLoader.FindTemplate(templateKey)
	if not tpl or not parentFolder.Parent then
		return nil
	end
	local cloned = tpl:Clone()
	if cloned:IsA("Model") then
		local targetCF = groundOriginCF * CFrame.new(centerOffsetFromOrigin) * CFrame.Angles(0, math.pi, 0)
		local bboxCF = cloned:GetBoundingBox()
		cloned:PivotTo(targetCF * bboxCF:Inverse() * cloned:GetPivot())
		cloned.Name = name
		for _, desc in cloned:GetDescendants() do
			if desc:IsA("BasePart") then
				CloudModelLoader.ApplyPbrToPart(desc, templateKey)
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = true
				desc.CanTouch = false
			end
		end
		cloned.Parent = parentFolder
		local meshPart = cloned:FindFirstChildWhichIsA("BasePart", true)
		if meshPart then
			meshPart.Name = name
		end
		return meshPart
	end
	local meshPart: BasePart? = if cloned:IsA("BasePart") then cloned else cloned:FindFirstChildWhichIsA("BasePart", true)
	if meshPart then
		CloudModelLoader.ApplyPbrToPart(meshPart, templateKey)
		meshPart.Name = name
		meshPart.Anchored = true
		meshPart.CanCollide = false
		meshPart.CanQuery = true
		meshPart.CanTouch = false
		-- Compensate Open Cloud glTF Z-mirror with CFrame.Angles(0, math.pi, 0) around ground origin
		meshPart.CFrame = groundOriginCF * CFrame.new(centerOffsetFromOrigin) * CFrame.Angles(0, math.pi, 0)
		meshPart.Parent = parentFolder
	end
	if cloned ~= meshPart then
		cloned:Destroy()
	end
	return meshPart
end

	local function placeScaledVisualMesh(
		templateKey: string,
		name: string,
		parentFolder: Instance,
		groundOriginCF: CFrame,
		centerOffsetFromOrigin: Vector3,
		targetSize: Vector3?
	): BasePart?
		local part = placeVisualMesh(templateKey, name, parentFolder, groundOriginCF, centerOffsetFromOrigin)
		if part and targetSize then
			part.Size = targetSize
			part.CFrame = groundOriginCF * CFrame.new(centerOffsetFromOrigin) * CFrame.Angles(0, math.pi, 0)
		end
		return part
	end

	local function suppressShopIndoorGrass(groundCF: CFrame)
		local c = groundCF.Position
		local reg = Region3.new(
			c - Vector3.new(8.0, 6.0, 8.0),
			c + Vector3.new(8.0, 4.0, 8.0)
		):ExpandToGrid(4)
		Workspace.Terrain:ReplaceMaterial(reg, 4, Enum.Material.Grass, Enum.Material.Ground)
	end

	local function wireShelterShopPrompts()
		if shopPromptsWired then
			return
		end
		shopPromptsWired = true
		local survivalRemotes = SurvivalRemotes.EnsureServerRemotes()

		Players.PlayerRemoving:Connect(function(player: Player)
			lastShopActionAt[player] = nil
			lastStipendAt[player] = nil
		end)

		local function shopToast(player: Player, kind: string, msg: string)
			if player.Parent then
				survivalRemotes.SurvivalToast:FireClient(player, kind, msg)
			end
		end

		local function trySpendGold(player: Player, cost: number): boolean
			local cur = BountyCrimeService.GetGold(player)
			if cur < cost then
				shopToast(player, "Danger", string.format("Not enough Gold (%d / %d Gold required).", cur, cost))
				return false
			end
			BountyCrimeService.AddGold(player, -cost)
			return true
		end

		ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
			local action = prompt:GetAttribute(SHOP_ACTION_ATTR)
			if typeof(action) ~= "string" or action == "" then
				return
			end
			local now = os.clock()
			if (now - (lastShopActionAt[player] or 0.0)) < 0.35 then
				return
			end
			lastShopActionAt[player] = now

			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if not char or not hum or hum.Health <= 0 then
				return
			end

			if action == "MedRestock" then
				MedicalService.RestockAtStation(player)
			elseif action == "TraumaSurgery" then
				local needsVitality = hum.Health < hum.MaxHealth
				local isBleeding = char:GetAttribute(LimbConfig.IsBleedingAttribute) == true
				if not needsVitality and not isBleeding then
					local healedProbe = LimbHealthService.HealLimbRegion(char, nil, 0)
					local _ = healedProbe
				end
				if not trySpendGold(player, 50) then
					return
				end
				LimbHealthService.StopBleeding(char)
				LimbHealthService.HealLimbRegion(char, nil, 999.0)
				LimbHealthService.HealVitality(char, 999.0, true)
				hum.Health = hum.MaxHealth
				shopToast(player, "Info", "Field Surgeon restored all intact limbs & vitality (-50 Gold).")
			elseif action == "BuyLightAmmo" then
				local cap = BackpackConfig.GetAmmoCap("Light")
				if BackpackService.GetReserveAmmo(player, "Light") >= cap then
					shopToast(player, "Info", string.format("Light ammo pouch is already full (%d/%d).", cap, cap))
					return
				end
				if not trySpendGold(player, 35) then
					return
				end
				local added = BackpackService.AddReserveAmmo(player, "Light", 24)
				shopToast(player, "Info", string.format("Purchased +%d Light Rounds (-35 Gold).", added))
			elseif action == "BuyShellAmmo" then
				local cap = BackpackConfig.GetAmmoCap("Shell")
				if BackpackService.GetReserveAmmo(player, "Shell") >= cap then
					shopToast(player, "Info", string.format("12ga Shell pouch is already full (%d/%d).", cap, cap))
					return
				end
				if not trySpendGold(player, 45) then
					return
				end
				local added = BackpackService.AddReserveAmmo(player, "Shell", 10)
				shopToast(player, "Info", string.format("Purchased +%d 12ga Buckshot Shells (-45 Gold).", added))
			elseif action == "BuyHeavyAmmo" then
				local capH = BackpackConfig.GetAmmoCap("Heavy")
				local capA = BackpackConfig.GetAmmoCap("AntiMateriel")
				if BackpackService.GetReserveAmmo(player, "Heavy") >= capH and BackpackService.GetReserveAmmo(player, "AntiMateriel") >= capA then
					shopToast(player, "Info", "Heavy .308 & .50 Anti-Materiel pouches are already full.")
					return
				end
				if not trySpendGold(player, 75) then
					return
				end
				local addH = BackpackService.AddReserveAmmo(player, "Heavy", 10)
				local addA = BackpackService.AddReserveAmmo(player, "AntiMateriel", 4)
				shopToast(player, "Info", string.format("Purchased +%d Heavy .308 & +%d .50 BMG (-75 Gold).", addH, addA))
			elseif action == "BuyDecoyPack" then
				if ThrowableService.GetCount(player, "DecoyCan") >= WorkbenchConfig.ThrowableCaps.DecoyCan then
					shopToast(player, "Info", "Decoy Can pouch is already full.")
					return
				end
				if not ThrowableService.HasBagRoomFor(player, { "DecoyCan" }) then
					shopToast(player, "Danger", "Your bag is full. Drop something or store materials in the shelter.")
					return
				end
				if not trySpendGold(player, 30) then
					return
				end
				local added = ThrowableService.AddThrowable(player, "DecoyCan", 2)
				shopToast(player, "Info", string.format("Purchased +%d Acoustic Decoy Cans (-30 Gold).", added))
			elseif action == "BuyAcidVial" then
				if ThrowableService.GetCount(player, "AcidVial") >= WorkbenchConfig.ThrowableCaps.AcidVial then
					shopToast(player, "Info", "Volatile Acid Vial pouch is already full.")
					return
				end
				if not ThrowableService.HasBagRoomFor(player, { "AcidVial" }) then
					shopToast(player, "Danger", "Your bag is full. Drop something or store materials in the shelter.")
					return
				end
				if not trySpendGold(player, 45) then
					return
				end
				local added = ThrowableService.AddThrowable(player, "AcidVial", 1)
				shopToast(player, "Info", string.format("Purchased +%d Volatile Acid Vial (-45 Gold).", added))
			elseif action == "BankSalvage" then
				local banked = BackpackService.BankUnsecuredSalvage(player, false)
				if banked <= 0 then
					shopToast(player, "Info", "No unsecured expedition loot in satchel to deposit.")
				end
			elseif action == "SellMonsterTrophy" then
				BackpackService.BankUnsecuredSalvage(player, true)
				local snap = BackpackService.GetSnapshot(player)
				local chosenMat: string? = nil
				for matId, qty in snap.MonsterLoot do
					if qty > 0 then
						chosenMat = matId
						break
					end
				end
				if not chosenMat then
					shopToast(player, "Info", "No monster materials in stash to sell. Hunt outside the Iron Wall first!")
					return
				end
				local pay = if string.find(chosenMat, "_T3", 1, true)
					then 175
					elseif string.find(chosenMat, "_T2", 1, true) then 90 else 45
				if BackpackService.ConsumeMaterials(player, { [chosenMat] = 1 }) then
					BountyCrimeService.AddGold(player, pay)
					shopToast(player, "Info", string.format("Sold 1x %s to Frontier Broker (+%d Gold).", chosenMat, pay))
				end
			elseif action == "EmergencyAmmoRation" then
				local granted = BackpackService.TryShelterEmergencyAmmoTopUp(player)
				if granted > 0 then
					shopToast(player, "Info", string.format("Armory issued +%d emergency reserve rounds.", granted))
				else
					shopToast(player, "Info", "You still carry sufficient reserve ammo (emergency issue is for low reserves).")
				end
			elseif action == "WardenStipend" then
				local curGold = BountyCrimeService.GetGold(player)
				local crime = BountyCrimeService.GetCrimeState(player)
				if curGold < 30 and (now - (lastStipendAt[player] or -999.0)) >= 120.0 then
					lastStipendAt[player] = now
					BountyCrimeService.AddGold(player, 60)
					shopToast(player, "Info", "Wall Warden issued +60 Gold Frontier Patrol Stipend.")
				else
					shopToast(
						player,
						"Info",
						string.format("Warden Ledger | Balance: %d Gold | Wanted Stars: %d | Bounty: %d Gold", curGold, crime.WantedLevel, crime.BountyGold)
					)
				end
			end
		end)
	end
	-- Calibrates PBR Image-Based Lighting (IBL) so MetalnessMap and RoughnessMap contrast sharply without washing out normal relief
function SandboxWorldBuilder.ConfigurePbrLighting()
	Lighting.EnvironmentDiffuseScale = 1.0
	Lighting.EnvironmentSpecularScale = 1.0
	Lighting.GlobalShadows = true
	Lighting.Brightness = 3.0
	Lighting.Ambient = Color3.fromRGB(36, 40, 46)
	Lighting.OutdoorAmbient = Color3.fromRGB(54, 60, 68)
	Lighting.ShadowSoftness = 0.22

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(196, 204, 214)
	atmosphere.Decay = Color3.fromRGB(112, 120, 132)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 1.2
end

local function createPolygonZoneVolumes(parent: Instance, zoneId: string, poly: { Vector2 }, centerY: number, heightY: number)
	local group = Instance.new("Model")
	group.Name = "ZoneVolume_" .. zoneId
	group.Parent = parent

	local function triArea2(a: Vector2, b: Vector2, c: Vector2): number
		return (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
	end

	local function pointInTri(p: Vector2, a: Vector2, b: Vector2, c: Vector2): boolean
		local d1 = triArea2(a, b, p)
		local d2 = triArea2(b, c, p)
		local d3 = triArea2(c, a, p)
		return d1 >= -1e-4 and d2 >= -1e-4 and d3 >= -1e-4
	end

	-- Ensure CCW winding in (X, Z) so ear-clipping works cleanly
	local signedArea = 0.0
	for i = 1, #poly do
		local p1 = poly[i]
		local p2 = poly[(i % #poly) + 1]
		signedArea += p1.X * p2.Y - p2.X * p1.Y
	end
	local verts: { Vector2 } = {}
	if signedArea >= 0 then
		for i = 1, #poly do
			table.insert(verts, poly[i])
		end
	else
		for i = #poly, 1, -1 do
			table.insert(verts, poly[i])
		end
	end

	local tris: { { Vector2 } } = {}
	local guard = 0
	while #verts > 3 and guard < 200 do
		guard += 1
		local clipped = false
		local n = #verts
		for i = 1, n do
			local a = verts[((i - 2) % n) + 1]
			local b = verts[i]
			local c = verts[(i % n) + 1]
			if triArea2(a, b, c) > 1e-3 then
				local hasInside = false
				for j = 1, n do
					if j ~= i and j ~= (((i - 2) % n) + 1) and j ~= ((i % n) + 1) then
						if pointInTri(verts[j], a, b, c) then
							hasInside = true
							break
						end
					end
				end
				if not hasInside then
					table.insert(tris, { a, b, c })
					table.remove(verts, i)
					clipped = true
					break
				end
			end
		end
		if not clipped then
			break
		end
	end
	if #verts == 3 then
		table.insert(tris, { verts[1], verts[2], verts[3] })
	end

	local wedgeIdx = 0
	local function addRightWedge(r2: Vector2, p1: Vector2, p2: Vector2)
		local u2 = p1 - r2
		local v2 = p2 - r2
		local l1 = u2.Magnitude
		local l2 = v2.Magnitude
		if l1 < 0.5 or l2 < 0.5 then
			return
		end
		local u = Vector3.new(u2.X / l1, 0, u2.Y / l1)
		local v = Vector3.new(v2.X / l2, 0, v2.Y / l2)
		local xAxis = v:Cross(-u)
		if xAxis.Magnitude < 0.5 then
			return
		end
		wedgeIdx += 1
		local w = Instance.new("WedgePart")
		w.Name = string.format("ZoneWedge_%s_%02d", zoneId, wedgeIdx)
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.CastShadow = false
		w.Transparency = 1.0
		w.Color = ZoneConfig.Zones.SafeShelter.BadgeColor
		w.Size = Vector3.new(heightY, l2, l1)
		local centerPos = Vector3.new(r2.X, centerY, r2.Y) + v * (l2 * 0.5) + u * (l1 * 0.5)
		w.CFrame = CFrame.fromMatrix(centerPos, xAxis.Unit, v, -u)
		w:SetAttribute(ZoneConfig.ZoneIdAttribute, zoneId)
		w:SetAttribute("PolygonWedge", true)
		w.Parent = group
		CollectionService:AddTag(w, ZoneConfig.ZoneVolumeTag)
	end

	for _, t in tris do
		local a, b, c = t[1], t[2], t[3]
		local ab = (b - a).Magnitude
		local bc = (c - b).Magnitude
		local ca = (a - c).Magnitude
		-- Drop altitude from the vertex opposite the longest edge so foot H always lies strictly inside the opposite segment
		local apex, e0, e1 = a, b, c
		if ca >= ab and ca >= bc then
			apex, e0, e1 = b, c, a
		elseif ab >= bc and ab >= ca then
			apex, e0, e1 = c, a, b
		end
		local baseVec = e1 - e0
		local baseLenSq = baseVec.X * baseVec.X + baseVec.Y * baseVec.Y
		if baseLenSq > 1e-4 then
			local proj = math.clamp(((apex.X - e0.X) * baseVec.X + (apex.Y - e0.Y) * baseVec.Y) / baseLenSq, 0.0, 1.0)
			local foot = e0 + baseVec * proj
			addRightWedge(foot, apex, e0)
			addRightWedge(foot, apex, e1)
		end
	end
end

local function ensureZoneVolumesFolder(): Folder
	local layout = ZoneConfig.FallbackLayout
	local existing = Workspace:FindFirstChild(layout.FolderName)
	if existing and existing:IsA("Folder") and #CollectionService:GetTagged(ZoneConfig.ZoneVolumeTag) >= 5 then
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local zoneFolder = Instance.new("Folder")
	zoneFolder.Name = layout.FolderName
	zoneFolder.Parent = Workspace

	local hasJakartaTerrain = Workspace.Terrain:CountCells() > 1000
	local ssAnchor = JakartaTerrainData.Anchors.SafeShelter
	local ssY = if hasJakartaTerrain then sampleWorldGroundY(ssAnchor.X, ssAnchor.Z, { zoneFolder }) else 0.0
	local shelterCenter = if hasJakartaTerrain then Vector3.new(ssAnchor.X, ssY, ssAnchor.Z) else Vector3.new(0.0, 0.0, 0.0)

	-- True 8,192-stud South Jakarta & Ciliwung ZoneVolumes (SafeShelter matches the exact 21-vertex Iron Wall polygon)
	if hasJakartaTerrain then
		createPolygonZoneVolumes(zoneFolder, "SafeShelter", ZoneConfig.SafeShelterPolygon, layout.ShelterVolumeCenter.Y, layout.ShelterVolumeSize.Y)
	else
		createZoneVolume(zoneFolder, "SafeShelter", shelterCenter + Vector3.new(0, 36, 0), layout.ShelterSize)
	end
	createZoneVolume(zoneFolder, "Ring1Perimeter", layout.Ring1Center, layout.Ring1Size)
	createZoneVolume(zoneFolder, "Ring2Villages", layout.Ring2Center, layout.Ring2Size)
	createZoneVolume(zoneFolder, "SmugglerCamp", layout.SmugglerCenter + Vector3.new(0, 30, 0), layout.SmugglerSize)
	createZoneVolume(zoneFolder, "Ring3GroundZero", layout.Ring3Center, layout.Ring3Size)
	return zoneFolder
end

local function bindPrebuiltShelterMedPrompt(worldAreasRoot: Folder)
	if medPromptBound then
		return
	end
	local shelterArea = worldAreasRoot:FindFirstChild(ZoneConfig.AreaFolders.SafeShelter)
	if not shelterArea then
		return
	end
	-- Saved Studio place signs can carry the old Splint [G] label; normalize to [T] at start.
	local medModel = shelterArea:FindFirstChild("Station_ShelterMedical", true)
	if medModel then
		for _, desc in medModel:GetDescendants() do
			if desc:IsA("TextLabel") and string.find(desc.Text, "Splint [G]", 1, true) ~= nil then
				desc.Text = string.gsub(desc.Text, "Splint %[G%]", "Splint [T]")
			end
		end
	end
	-- Ensure the prebuilt prompt uses the central SHOP_ACTION_ATTR handler once (never double-bound).
	local prompt = shelterArea:FindFirstChild("ShelterMedRestockPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		medPromptBound = true
		if prompt:GetAttribute(SHOP_ACTION_ATTR) ~= "MedRestock" then
			prompt:SetAttribute(SHOP_ACTION_ATTR, "MedRestock")
		end
	end
end

local function buildWorldStructuresIntoAreas(
	worldAreasRoot: Folder,
	zoneFolder: Folder,
	syncBlocking: boolean,
	connectRuntime: boolean
)
	local legacyWorld = Workspace:FindFirstChild("FrontierWorld")
	if legacyWorld and legacyWorld ~= worldAreasRoot then
		legacyWorld:Destroy()
	end

	local areaSafe = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SafeShelter)
	local areaRing1 = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.Ring1Perimeter)
	local areaRing2 = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.Ring2Villages)
	local areaSmuggler = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.SmugglerCamp)
	local areaRing3 = ZoneConfig.EnsureAreaFolder(Workspace, ZoneConfig.AreaFolders.Ring3GroundZero)

	local excludes: { Instance } = { zoneFolder, worldAreasRoot }
	local function groundAt(x: number, z: number): number
		if Workspace.Terrain:CountCells() > 1000 then
			return sampleWorldGroundY(x, z, excludes)
		end
		return 0.0
	end

	local layout = ZoneConfig.FallbackLayout
	local hasJakartaTerrain = Workspace.Terrain:CountCells() > 1000
	local ssAnchor = JakartaTerrainData.Anchors.SafeShelter
	local ssY = groundAt(ssAnchor.X, ssAnchor.Z)
	local shelterCenter = if hasJakartaTerrain then Vector3.new(ssAnchor.X, ssY, ssAnchor.Z) else Vector3.new(0.0, 0.0, 0.0)
	local gateX = shelterCenter.X + layout.GateOffset.X
	local gateZ = shelterCenter.Z + layout.GateOffset.Z
	local gateY = groundAt(gateX, gateZ)
	local gatePos = Vector3.new(gateX, gateY, gateZ)

	-- Ensure SpawnLocation sits cleanly ON TOP of the DEMNAS SafeShelter courtyard facing North (-Z)
	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc and hasJakartaTerrain then
		local spZ = shelterCenter.Z + 56.0
		local spY = groundAt(shelterCenter.X, spZ)
		spawnLoc.Anchored = true
		spawnLoc.CFrame = CFrame.new(shelterCenter.X, spY + 0.35, spZ)
	end

	local zones = ZoneConfig.Zones
	local wallColor = Color3.fromRGB(64, 70, 78)
	local plinthColor = Color3.fromRGB(82, 86, 90)
	local rustAccent = Color3.fromRGB(132, 84, 52)
	local woodColor = Color3.fromRGB(78, 56, 38)
	local fallbackBoxes: { BasePart } = {}

	local compoundModel = Instance.new("Model")
	compoundModel.Name = "SafeShelter_FortressCompound"
	compoundModel.Parent = areaSafe

	local WALL_HEIGHT = 38.0
	local BASTION_HEIGHT = 44.0
	local GATE_HEIGHT = 38.4
	local TOWER_HEIGHT = 42.0

	type WallEdgePlan = {
		A: Vector2,
		B: Vector2,
		GateT: number?,
		GateTitle: string?,
		GateSubtitle: string?,
	}
	type GateRenderSpec = {
		Id: string,
		CF: CFrame,
		Title: string,
		Subtitle: string,
		TowerPos: Vector3,
		TowerYawDeg: number,
		TowerBox: Part,
		TowerModel: Model,
	}
	type SegRenderSpec = {
		Name: string,
		CX: number,
		CZ: number,
		Len: number,
		CF: CFrame,
		DirX: number,
		DirZ: number,
	}

	local polyPts: { Vector2 } = if hasJakartaTerrain
		then ZoneConfig.SafeShelterPolygon
		else {
			Vector2.new(130.0, gateZ),
			Vector2.new(-130.0, gateZ),
			Vector2.new(-130.0, gateZ + 260.0),
			Vector2.new(130.0, gateZ + 260.0),
		}

	local gateByEdgeIdx: { [number]: { Frac: number, Id: string, Title: string, Subtitle: string } } = if hasJakartaTerrain
		then {
			[1] = { Frac = 0.50, Id = "NorthMain", Title = "IRON WALL NORTH GATE", Subtitle = "South: Safe Shelter City | North: TB Simatupang & Ring 1" },
			[5] = { Frac = 0.50, Id = "WestTwinRoad", Title = "IRON WALL WEST AVENUE GATE", Subtitle = "South: West Market & Clinic | North: Western Ring 1" },
			[8] = { Frac = 0.885, Id = "SouthWest", Title = "IRON WALL SOUTHWEST GATE", Subtitle = "East: Safe Shelter Residential | West: Outer Frontier" },
			[19] = { Frac = 0.50, Id = "EastAvenue", Title = "IRON WALL EAST AVENUE GATE", Subtitle = "West: Wall Warden HQ & Town | East: Ciliwung Valley" },
		}
		else {
			[1] = { Frac = 0.50, Id = "NorthMain", Title = "IRON WALL NORTH GATE", Subtitle = "South: Safe Shelter | North: Frontier" },
		}

	local segSpecs: { SegRenderSpec } = {}
	local gateSpecs: { GateRenderSpec } = {}
	local cornerSpecs: { { Pos: Vector3, Yaw: number } } = {}

	local function pushWallSpan(edgeIdx: number, pStart: Vector2, pEnd: Vector2, tx: number, tz: number, outX: number, outZ: number)
		local spanLen = (pEnd - pStart).Magnitude
		if spanLen < 4.0 then
			return
		end
		local nSeg = math.max(1, math.ceil(spanLen / 32.0))
		local segLen = spanLen / nSeg
		for k = 1, nSeg do
			local midD = (k - 0.5) * segLen
			local cx = pStart.X + tx * midD
			local cz = pStart.Y + tz * midD
			local _, maxGY = sampleSpanGroundRange(cx, cz, tx, tz, segLen * 0.5, excludes)
			local lookOrigin = Vector3.new(cx, maxGY, cz)
			local segCF = CFrame.lookAt(lookOrigin, lookOrigin + Vector3.new(outX, 0, outZ))
			local col = makeColliderBox(
				compoundModel,
				string.format("Collider_Wall_%02d_%02d", edgeIdx, k),
				Vector3.new(segLen + 0.6, WALL_HEIGHT + 18.0, 7.6),
				segCF * CFrame.new(0, (WALL_HEIGHT - 18.0) * 0.5, 0),
				wallColor,
				Enum.Material.Metal
			)
			table.insert(fallbackBoxes, col)
			table.insert(segSpecs, {
				Name = string.format("IronWallSeg_%02d_%02d_Visual3D", edgeIdx, k),
				CX = cx,
				CZ = cz,
				Len = segLen,
				CF = segCF,
				DirX = tx,
				DirZ = tz,
			})
		end
	end

	local nPoly = #polyPts
	for i = 1, nPoly do
		local pA = polyPts[i]
		local pB = polyPts[(i % nPoly) + 1]
		local delta = pB - pA
		local edgeLen = delta.Magnitude
		if edgeLen >= 1.0 then
			local tx = delta.X / edgeLen
			local tz = delta.Y / edgeLen
			local outX = -tz
			local outZ = tx

			local cY = groundAt(pA.X, pA.Y)
			local cornerYaw = math.deg(math.atan2(-outX, -outZ)) + 45.0
			table.insert(cornerSpecs, { Pos = Vector3.new(pA.X, cY, pA.Y), Yaw = cornerYaw })
			local cBox = makeColliderBox(
				compoundModel,
				"Collider_CornerBastion_" .. tostring(i),
				Vector3.new(14.8, BASTION_HEIGHT + 18.0, 14.8),
				CFrame.new(pA.X, cY + (BASTION_HEIGHT - 18.0) * 0.5, pA.Y),
				wallColor,
				Enum.Material.Concrete
			)
			table.insert(fallbackBoxes, cBox)

			local gInfo = gateByEdgeIdx[i]
			if gInfo and edgeLen >= 68.0 then
				local gDist = math.clamp(edgeLen * gInfo.Frac, 34.0, edgeLen - 34.0)
				local gx = pA.X + tx * gDist
				local gz = pA.Y + tz * gDist
				local gy = groundAt(gx, gz)
				local gOrigin = Vector3.new(gx, gy, gz)
				local gCF = CFrame.lookAt(gOrigin, gOrigin + Vector3.new(outX, 0, outZ))

				pushWallSpan(i, pA, Vector2.new(pA.X + tx * (gDist - 32.0), pA.Y + tz * (gDist - 32.0)), tx, tz, outX, outZ)
				pushWallSpan(i, Vector2.new(pA.X + tx * (gDist + 32.0), pA.Y + tz * (gDist + 32.0)), pB, tx, tz, outX, outZ)

				-- Gate side-pillar colliders + raised 30-stud arch lintel keep a 24-stud wide central thoroughfare open
				local gLeft = makeColliderBox(compoundModel, "GatePillarL_" .. gInfo.Id, Vector3.new(20.5, GATE_HEIGHT + 16.0, 11.2), gCF * CFrame.new(-22.8, (GATE_HEIGHT - 16.0) * 0.5, 0), wallColor, Enum.Material.Metal)
				local gRight = makeColliderBox(compoundModel, "GatePillarR_" .. gInfo.Id, Vector3.new(20.5, GATE_HEIGHT + 16.0, 11.2), gCF * CFrame.new(22.8, (GATE_HEIGHT - 16.0) * 0.5, 0), wallColor, Enum.Material.Metal)
				local gArch = makeColliderBox(compoundModel, "IronGateArch_" .. gInfo.Id, Vector3.new(25.6, 7.6, 11.4), gCF * CFrame.new(0, GATE_HEIGHT - 4.0, 0), rustAccent, Enum.Material.CorrodedMetal)
				createSign(gArch, gInfo.Title, gInfo.Subtitle, zones.SafeShelter.BadgeColor)
				table.insert(fallbackBoxes, gLeft)
				table.insert(fallbackBoxes, gRight)
				table.insert(fallbackBoxes, gArch)

				local twX = gx + outX * 38.0 - tx * 28.0
				local twZ = gz + outZ * 38.0 - tz * 28.0
				local twPos = Vector3.new(twX, groundAt(twX, twZ), twZ)
				local towerModel = Instance.new("Model")
				towerModel.Name = "Watchtower_" .. gInfo.Id
				towerModel.Parent = areaRing1
				local towerBox = makeColliderBox(towerModel, "WatchtowerPost_Gate", Vector3.new(10.8, TOWER_HEIGHT, 10.8), CFrame.new(twPos + Vector3.new(0, TOWER_HEIGHT * 0.5, 0)), wallColor, Enum.Material.Metal)
				CollectionService:AddTag(towerBox, ZoneConfig.WatchtowerTag)
				createSign(towerBox, "WATCHTOWER SENTRY", "Ring 1 Witness Radius: 45 st", zones.Ring1Perimeter.BadgeColor, TOWER_HEIGHT * 0.5 + 3.5)

				table.insert(gateSpecs, {
					Id = gInfo.Id,
					CF = gCF,
					Title = gInfo.Title,
					Subtitle = gInfo.Subtitle,
					TowerPos = twPos,
					TowerYawDeg = math.deg(math.atan2(-outX, -outZ)),
					TowerBox = towerBox,
					TowerModel = towerModel,
				})
			else
				pushWallSpan(i, pA, pB, tx, tz, outX, outZ)
			end
		end
	end

	-- Safe Shelter Medical Station -> Area_SafeShelter
	local medZ = shelterCenter.Z + 8.0
	local medStationPos = Vector3.new(-22.0, groundAt(-22.0, medZ), medZ)
	local medStationCF = CFrame.new(medStationPos) * CFrame.Angles(0, math.rad(-90), 0)
	local medModel = Instance.new("Model")
	medModel.Name = "Station_ShelterMedical"
	medModel.Parent = areaSafe
	local medCollider = makeColliderBox(medModel, "ShelterMedicalStation", Vector3.new(8.0, 2.8, 3.4), medStationCF * CFrame.new(0, 1.4, 0), woodColor, Enum.Material.WoodPlanks)
	createSign(medCollider, "SHELTER MEDICAL STATION", "Restock Bandage [H], Splint [T], Medkit [J]", zones.SafeShelter.BadgeColor, 6.8)

	local medLight = Instance.new("PointLight")
	medLight.Color = Color3.fromRGB(255, 236, 200)
	medLight.Brightness = 1.6
	medLight.Range = 22
	medLight.Parent = medCollider

	local medPrompt = Instance.new("ProximityPrompt")
	medPrompt.Name = "ShelterMedRestockPrompt"
	medPrompt.ObjectText = "Shelter Triage Station"
	medPrompt.ActionText = "Restock Medical Supplies"
	medPrompt.KeyboardKeyCode = Enum.KeyCode.E
	medPrompt.HoldDuration = 0.0
	medPrompt.MaxActivationDistance = 11.0
	medPrompt.RequiresLineOfSight = false
	medPrompt:SetAttribute(SHOP_ACTION_ATTR, "MedRestock")
	medPrompt.Parent = medCollider

	-- Safe Shelter PerkBench -> Area_SafeShelter
	local perkZ = shelterCenter.Z + 8.0
	local perkBenchPos = Vector3.new(22.0, groundAt(22.0, perkZ), perkZ)
	local perkBenchCF = CFrame.new(perkBenchPos) * CFrame.Angles(0, math.rad(90), 0)
	local perkModel = Instance.new("Model")
	perkModel.Name = "Station_PerkBench"
	perkModel.Parent = areaSafe
	local perkCollider = makeColliderBox(perkModel, "PerkBench", Vector3.new(7.6, 2.85, 3.2), perkBenchCF * CFrame.new(0, 1.425, 0), rustAccent, Enum.Material.WoodPlanks)
	createSign(perkCollider, "MASTERY & PERK BENCH", "Press [E] to change perks", Color3.fromRGB(230, 155, 46), 6.6)

	local perkLight = Instance.new("PointLight")
	perkLight.Color = Color3.fromRGB(255, 214, 158)
	perkLight.Brightness = 1.6
	perkLight.Range = 22
	perkLight.Parent = perkCollider

	local perkPrompt = Instance.new("ProximityPrompt")
	perkPrompt.Name = "PerkBenchPrompt"
	perkPrompt.ObjectText = "Weaponsmith & Perk Bench"
	perkPrompt.ActionText = "Configure Mastery Perks"
	perkPrompt.KeyboardKeyCode = Enum.KeyCode.E
	perkPrompt.HoldDuration = 0.0
	perkPrompt.MaxActivationDistance = 11.0
	perkPrompt.RequiresLineOfSight = false
	perkPrompt.Parent = perkCollider

	-- Tactical Convoy Drop-Off Dispatch Boards routed to each stop's Area folder
	local anchors = JakartaTerrainData.Anchors
	local r1Anchor = anchors.Ring1Checkpoint
	local r2Anchor = anchors.Ring2KampungWest
	local scAnchor = anchors.SmugglerCamp
	local r3Rim = anchors.Ring3CraterRim
	local r3Center = anchors.Ring3CraterCenter
	local convoySpecs: { { StopId: string, ModelSuffix: string?, Pos: Vector3, YawDeg: number, AreaFolder: Folder } } = if hasJakartaTerrain
		then {
			{ StopId = "SafeShelterGate", Pos = Vector3.new(16.5, groundAt(16.5, gateZ - 18.0), gateZ - 18.0), YawDeg = 155, AreaFolder = areaSafe },
			{ StopId = "SafeShelterGate", ModelSuffix = "SafeShelterWestGate", Pos = Vector3.new(-1252.0, groundAt(-1252.0, 2796.0), 2796.0), YawDeg = 180, AreaFolder = areaSafe },
			{ StopId = "Ring1Checkpoint", Pos = Vector3.new(r1Anchor.X + 15.0, groundAt(r1Anchor.X + 15.0, r1Anchor.Z), r1Anchor.Z), YawDeg = 90, AreaFolder = areaRing1 },
			{ StopId = "Ring2KampungWest", Pos = Vector3.new(r2Anchor.X + 16.0, groundAt(r2Anchor.X + 16.0, r2Anchor.Z), r2Anchor.Z), YawDeg = 90, AreaFolder = areaRing2 },
			{ StopId = "SmugglerCamp", Pos = Vector3.new(scAnchor.X + 14.0, groundAt(scAnchor.X + 14.0, scAnchor.Z), scAnchor.Z), YawDeg = -90, AreaFolder = areaSmuggler },
			{ StopId = "Ring3CraterRim", Pos = Vector3.new(r3Rim.X + 16.0, groundAt(r3Rim.X + 16.0, r3Rim.Z), r3Rim.Z), YawDeg = 90, AreaFolder = areaRing3 },
		}
		else {
			{ StopId = "SafeShelterGate", Pos = gatePos + Vector3.new(14.0, 0.0, -12.0), YawDeg = 155, AreaFolder = areaSafe },
		}

	local convoyBoardEntries: { { Box: Part, GroundCF: CFrame, HostModel: Model } } = {}
	for idx, spec in convoySpecs do
		local boardModel = Instance.new("Model")
		boardModel.Name = "ConvoyStation_" .. (spec.ModelSuffix or spec.StopId)
		boardModel.Parent = spec.AreaFolder

		local groundCF = CFrame.new(spec.Pos) * CFrame.Angles(0, math.rad(spec.YawDeg), 0)
		local boardBox = makeColliderBox(
			boardModel,
			"ConvoyDropOffBoard_" .. spec.StopId,
			Vector3.new(5.8, 6.2, 1.6),
			groundCF * CFrame.new(0, 3.1, 0),
			wallColor,
			Enum.Material.Metal
		)
		boardBox:SetAttribute("CurrentStopId", spec.StopId)
		CollectionService:AddTag(boardBox, ZoneConfig.ConvoyBoardTag)
		createSign(boardBox, "CONVOY DISPATCH", "Press [E] to Deploy Across South Jakarta", Color3.fromRGB(230, 155, 46), 5.6)

		local screenPane = makeColliderBox(
			boardModel,
			"ConvoyScreen_" .. tostring(idx),
			Vector3.new(5.1, 2.95, 0.08),
			groundCF * CFrame.new(0, 4.4, 0.34) * CFrame.Angles(0, math.pi, 0),
			Color3.fromRGB(20, 24, 29),
			Enum.Material.Metal
		)
		screenPane.CanCollide = false
		attachConvoySurfaceMap(screenPane, spec.StopId)

		local cPrompt = Instance.new("ProximityPrompt")
		cPrompt.Name = "ConvoyDropOffPrompt"
		cPrompt.ObjectText = "South Jakarta Convoy Dispatch"
		cPrompt.ActionText = "Select Drop-Off Destination"
		cPrompt.KeyboardKeyCode = Enum.KeyCode.E
		cPrompt.HoldDuration = 0.0
		cPrompt.MaxActivationDistance = 12.0
		cPrompt.RequiresLineOfSight = false
		cPrompt.Parent = boardBox

		table.insert(convoyBoardEntries, { Box = boardBox, GroundCF = groundCF, HostModel = boardModel })
	end

	-- Functional Enterable Town Shop & Civic Houses lining the brown-road avenues inside Safe Shelter
	type ShopPromptSpec = {
		Action: string?,
		PromptName: string?,
		ObjectText: string,
		ActionText: string,
		Key: Enum.KeyCode,
		LocalOffset: Vector3,
		PropKey: string?,
		PropOffset: Vector3?,
	}
	type TownShopSpec = {
		Id: string,
		Title: string,
		Subtitle: string,
		X: number,
		Z: number,
		YawDeg: number,
		Accent: Color3,
		Prompts: { ShopPromptSpec },
	}
	local townShopRenderQueue: { { Model: Model, GroundCF: CFrame, ShellBoxes: { Part }, CounterProps: { { Box: Part, PropKey: string, PropOffset: Vector3, CF: CFrame } } } } = {}

	if hasJakartaTerrain then
		local colPlaster = Color3.fromRGB(148, 144, 130)
		local colBrick = Color3.fromRGB(132, 68, 50)
		local townShops: { TownShopSpec } = {
			{
				Id = "Shop_MunitionsQuartermaster",
				Title = "IRON WALL MUNITIONS SHOP",
				Subtitle = "Buy Light (35g), 12ga Shells (45g), Heavy .308 & .50 BMG (75g)",
				X = -390.0,
				Z = 2920.0,
				YawDeg = -180.0,
				Accent = Color3.fromRGB(238, 162, 48),
				Prompts = {
					{ Action = "BuyLightAmmo", ObjectText = "9mm / .45 Light Crate", ActionText = "Buy +24 Light Ammo (35 Gold)", Key = Enum.KeyCode.E, LocalOffset = Vector3.new(-4.4, 0, -2.2), PropKey = "ContrabandCrateStack", PropOffset = Vector3.new(0, 1.95, 0) },
					{ Action = "BuyShellAmmo", ObjectText = "12-Gauge Buckshot Case", ActionText = "Buy +10 Shotgun Shells (45 Gold)", Key = Enum.KeyCode.F, LocalOffset = Vector3.new(0.0, 0, 1.5), PropKey = "SalvageCrate", PropOffset = Vector3.new(0, 1.55, 0) },
					{ Action = "BuyHeavyAmmo", ObjectText = ".308 & .50 BMG Locker", ActionText = "Buy +10 Heavy & +4 .50 BMG (75 Gold)", Key = Enum.KeyCode.R, LocalOffset = Vector3.new(4.4, 0, -2.2), PropKey = "SalvageCrate", PropOffset = Vector3.new(0, 1.55, 0) },
				},
			},
			{
				Id = "Shop_TacticalOrdnance",
				Title = "TACTICAL ORDNANCE & GRENADIER",
				Subtitle = "Buy Acoustic Decoy Cans (30g) & Volatile Acid Vials (45g)",
				X = -620.0,
				Z = 3090.0,
				YawDeg = -90.0,
				Accent = Color3.fromRGB(255, 118, 46),
				Prompts = {
					{ Action = "BuyDecoyPack", ObjectText = "Acoustic Decoy Rack", ActionText = "Buy +2 Decoy Cans (30 Gold)", Key = Enum.KeyCode.E, LocalOffset = Vector3.new(-3.6, 0, -1.5), PropKey = "SalvageCrate", PropOffset = Vector3.new(0, 1.55, 0) },
					{ Action = "BuyAcidVial", ObjectText = "Bio-Acid Containment Case", ActionText = "Buy +1 Acid Vial (45 Gold)", Key = Enum.KeyCode.F, LocalOffset = Vector3.new(3.6, 0, -1.5), PropKey = "ContrabandCrateStack", PropOffset = Vector3.new(0, 1.95, 0) },
				},
			},
			{
				Id = "Shop_SalvageTrophyExchange",
				Title = "SALVAGE & TROPHY EXCHANGE",
				Subtitle = "Deposit Unsecured Loot & Sell Monster Parts for Gold",
				X = -970.0,
				Z = 2970.0,
				YawDeg = -90.0,
				Accent = Color3.fromRGB(82, 199, 142),
				Prompts = {
					{ Action = "BankSalvage", ObjectText = "Shelter Stash Depository", ActionText = "Deposit Unsecured Loot (Free)", Key = Enum.KeyCode.E, LocalOffset = Vector3.new(-3.8, 0, -1.5), PropKey = "SalvageCrate", PropOffset = Vector3.new(0, 1.55, 0) },
					{ Action = "SellMonsterTrophy", ObjectText = "Frontier Trophy Broker", ActionText = "Sell 1x Monster Part (+45..175 Gold)", Key = Enum.KeyCode.F, LocalOffset = Vector3.new(3.8, 0, -1.5), PropKey = "ContrabandCrateStack", PropOffset = Vector3.new(0, 1.95, 0) },
				},
			},
			{
				Id = "Shop_WestTriageClinic",
				Title = "WEST AVENUE TRIAGE CLINIC",
				Subtitle = "Free Medical Restock [E] & Full Limb Trauma Surgery (50g)",
				X = -1280.0,
				Z = 2910.0,
				YawDeg = 90.0,
				Accent = Color3.fromRGB(67, 176, 122),
				Prompts = {
					{ Action = "MedRestock", ObjectText = "West Clinic Supply Counter", ActionText = "Restock Medical Rations (Free)", Key = Enum.KeyCode.E, LocalOffset = Vector3.new(-3.4, 0, -1.2), PropKey = "ShelterMedicalStation", PropOffset = Vector3.new(0, 3.78, 0) },
					{ Action = "TraumaSurgery", ObjectText = "Trauma Operating Table", ActionText = "Full Limb & Bleed Surgery (50 Gold)", Key = Enum.KeyCode.F, LocalOffset = Vector3.new(3.8, 0, 1.6), PropKey = "FieldMedkit", PropOffset = Vector3.new(0, 2.1, 0) },
				},
			},
			{
				Id = "Shop_SouthApothecary",
				Title = "SOUTH BAZAAR APOTHECARY",
				Subtitle = "Free Medical Restock [E] & Full Limb Trauma Surgery (50g)",
				X = -600.0,
				Z = 3710.0,
				YawDeg = -90.0,
				Accent = Color3.fromRGB(67, 176, 122),
				Prompts = {
					{ Action = "MedRestock", ObjectText = "Apothecary Triage Desk", ActionText = "Restock Medical Rations (Free)", Key = Enum.KeyCode.E, LocalOffset = Vector3.new(-3.4, 0, -1.2), PropKey = "ShelterMedicalStation", PropOffset = Vector3.new(0, 3.78, 0) },
					{ Action = "TraumaSurgery", ObjectText = "Field Surgeon Cot", ActionText = "Full Limb & Bleed Surgery (50 Gold)", Key = Enum.KeyCode.F, LocalOffset = Vector3.new(3.8, 0, 1.6), PropKey = "FieldMedkit", PropOffset = Vector3.new(0, 2.1, 0) },
				},
			},
			{
				Id = "Shop_WestWeaponsmith",
				Title = "WEST DISTRICT WEAPONSMITH",
				Subtitle = "Artisan Forge Inside: Craft & Upgrade Weapons [E]",
				X = -1410.0,
				Z = 3180.0,
				YawDeg = -180.0,
				Accent = Color3.fromRGB(255, 134, 28),
				Prompts = {},
			},
			{
				Id = "Shop_CentralMarketForge",
				Title = "CENTRAL MARKET FORGE",
				Subtitle = "Artisan Forge Inside: Craft Weapons, Tools & Ammo [E]",
				X = -840.0,
				Z = 3380.0,
				YawDeg = 0.0,
				Accent = Color3.fromRGB(255, 134, 28),
				Prompts = {},
			},
			{
				Id = "Shop_ShdTacticalArmory",
				Title = "TACTICAL ARMORY",
				Subtitle = "Configure Mastery Perks [E] & Emergency Ammo Ration",
				X = -310.0,
				Z = 3440.0,
				YawDeg = 0.0,
				Accent = Color3.fromRGB(90, 165, 219),
				Prompts = {
					{ PromptName = "PerkBenchPrompt", ObjectText = "Armory Loadout Terminal", ActionText = "Configure Mastery Perks", Key = Enum.KeyCode.E, LocalOffset = Vector3.new(-3.2, 0, -0.8), PropKey = "PerkBench", PropOffset = Vector3.new(0, 3.57, -0.323) },
					{ Action = "EmergencyAmmoRation", ObjectText = "Armory Reserve Locker", ActionText = "Request Emergency Ammo Ration", Key = Enum.KeyCode.F, LocalOffset = Vector3.new(3.8, 0, 1.2), PropKey = "SalvageCrate", PropOffset = Vector3.new(0, 1.55, 0) },
				},
			},
			{
				Id = "Shop_WallWardenHQ",
				Title = "WALL WARDEN GARRISON HQ",
				Subtitle = "Check Frontier Ledger & Claim Patrol Stipend (+60g when <30g)",
				X = -190.0,
				Z = 3100.0,
				YawDeg = 0.0,
				Accent = Color3.fromRGB(90, 165, 219),
				Prompts = {
					{ Action = "WardenStipend", ObjectText = "Wall Warden Paymaster Desk", ActionText = "Inspect Ledger / Claim Patrol Stipend", Key = Enum.KeyCode.E, LocalOffset = Vector3.new(-3.2, 0, 4.5), PropKey = "OutlawBountyBoard", PropOffset = Vector3.new(0, 4.275, 0) },
				},
			},
		}

		for _, shop in townShops do
			local _, maxSY = sampleSpanGroundRange(shop.X, shop.Z, 1.0, 0.0, 11.0, excludes)
			local _, maxSZ = sampleSpanGroundRange(shop.X, shop.Z, 0.0, 1.0, 11.0, excludes)
			local baseY = math.max(maxSY, maxSZ) - 0.2
			local groundCF = CFrame.new(shop.X, baseY, shop.Z) * CFrame.Angles(0, math.rad(shop.YawDeg), 0)
			suppressShopIndoorGrass(groundCF)

			local shopModel = Instance.new("Model")
			shopModel.Name = shop.Id
			shopModel.Parent = areaSafe

			local shellBoxes: { Part } = {}
			table.insert(shellBoxes, makeColliderBox(shopModel, "FloorPlinth", Vector3.new(20.0, 6.85, 22.0), groundCF * CFrame.new(0, -3.075, 0), colPlaster, Enum.Material.Concrete))
			for _, sx in { -9.2, 9.2 } do
				table.insert(shellBoxes, makeColliderBox(shopModel, "SideWall", Vector3.new(1.6, 13.9, 22.0), groundCF * CFrame.new(sx, 7.30, 0), colPlaster, Enum.Material.Concrete))
			end
			for _, sx in { -7.1, 7.1 } do
				table.insert(shellBoxes, makeColliderBox(shopModel, "FrontJamb", Vector3.new(2.6, 13.9, 1.6), groundCF * CFrame.new(sx, 7.30, -10.2), colPlaster, Enum.Material.Concrete))
			end
			local frontHeader = makeColliderBox(shopModel, "FrontHeader", Vector3.new(11.8, 2.1, 1.6), groundCF * CFrame.new(0, 13.20, -10.2), wallColor, Enum.Material.Metal)
			table.insert(shellBoxes, frontHeader)
			createSign(frontHeader, shop.Title, shop.Subtitle, shop.Accent, 4.2)

			for _, sx in { -6.4, 6.4 } do
				table.insert(shellBoxes, makeColliderBox(shopModel, "RearJamb", Vector3.new(4.0, 13.9, 1.6), groundCF * CFrame.new(sx, 7.30, 10.2), colBrick, Enum.Material.Brick))
			end
			table.insert(shellBoxes, makeColliderBox(shopModel, "RearLintel", Vector3.new(9.0, 2.7, 1.6), groundCF * CFrame.new(0, 12.90, 10.2), colPlaster, Enum.Material.Concrete))
			table.insert(shellBoxes, makeColliderBox(shopModel, "UpperStory", Vector3.new(20.2, 15.5, 22.0), groundCF * CFrame.new(0, 22.0, 0), colPlaster, Enum.Material.Concrete))

			local ceilingAnchor = makeColliderBox(shopModel, "ShopCeilingLamp", Vector3.new(1.2, 0.4, 1.2), groundCF * CFrame.new(0, 12.4, 0), wallColor, Enum.Material.Metal, 1.0)
			ceilingAnchor.CanCollide = false
			local shopLight = Instance.new("PointLight")
			shopLight.Color = Color3.fromRGB(255, 224, 176)
			shopLight.Brightness = 2.2
			shopLight.Range = 28.0
			shopLight.Parent = ceilingAnchor

			local counterProps: { { Box: Part, PropKey: string, PropOffset: Vector3, CF: CFrame } } = {}
			for pIdx, pSpec in shop.Prompts do
				local counterCF = groundCF * CFrame.new(pSpec.LocalOffset)
				local counterBox = makeColliderBox(
					shopModel,
					"ShopStation_" .. tostring(pIdx),
					Vector3.new(4.2, 2.8, 2.8),
					counterCF * CFrame.new(0, 1.4, 0),
					woodColor,
					Enum.Material.WoodPlanks
				)
				local pr = Instance.new("ProximityPrompt")
				pr.Name = pSpec.PromptName or ("ShopPrompt_" .. tostring(pIdx))
				pr.ObjectText = pSpec.ObjectText
				pr.ActionText = pSpec.ActionText
				pr.KeyboardKeyCode = pSpec.Key
				pr.HoldDuration = 0.0
				pr.MaxActivationDistance = 10.5
				pr.RequiresLineOfSight = false
				if pSpec.Action then
					pr:SetAttribute(SHOP_ACTION_ATTR, pSpec.Action)
				end
				pr.Parent = counterBox
				if pSpec.PropKey and pSpec.PropOffset then
					table.insert(counterProps, {
						Box = counterBox,
						PropKey = pSpec.PropKey,
						PropOffset = pSpec.PropOffset,
						CF = counterCF,
					})
				end
			end

			table.insert(townShopRenderQueue, {
				Model = shopModel,
				GroundCF = groundCF,
				ShellBoxes = shellBoxes,
				CounterProps = counterProps,
			})
		end
	end

	-- Populate 1:1 DEMNAS-aligned South Jakarta city structures directly into the 6 Area folders
	if hasJakartaTerrain then
		JakartaCityPopulator.Populate(worldAreasRoot, syncBlocking)
	end

	local function mountCompoundAndRockVisuals()
		if not worldAreasRoot.Parent then
			return
		end

		CloudModelLoader.PreloadKeys({
			"IronWallGate",
			"IronWall_Segment",
			"IronWall_CornerBastion",
			"WatchtowerPost_Gate",
			"ShelterMedicalStation",
			"PerkBench",
			"ConvoyDropOffBoard",
			"FieldMedkit",
			"Splint",
			"Bandage",
			"RukoRollingDoor_Enterable",
			"SalvageCrate",
			"ContrabandCrateStack",
			"OutlawBountyBoard",
			"SmugglerTarpCanopy",
			"BurningOilDrum",
			"JakartaJerseyBarrier",
			"WreckedTacticalPickup",
			"ScrapCleaverBlade",
			"BlockPistol",
			"BlockShotgun",
			"BlockSMG",
			"HeavySniper",
			"TropicalRockOutcrop",
			"CiliwungCliffWall",
			"CraterBasaltSpire",
		})

		local wallVisualCount = 0
		for _, seg in segSpecs do
			local minGY, maxGY = sampleSpanGroundRange(seg.CX, seg.CZ, seg.DirX, seg.DirZ, seg.Len * 0.5, excludes)
			local baseY = maxGY - 0.45
			local groundedCF = CFrame.fromMatrix(Vector3.new(seg.CX, baseY, seg.CZ), seg.CF.XVector, seg.CF.YVector, seg.CF.ZVector)
			local placed = placeScaledVisualMesh(
				"IronWall_Segment",
				seg.Name,
				compoundModel,
				groundedCF,
				Vector3.new(0.0, WALL_HEIGHT * 0.5, 0.0),
				Vector3.new(seg.Len + 0.8, WALL_HEIGHT, 9.2)
			)
			if placed then
				wallVisualCount += 1
				if (baseY - minGY) > 0.1 then
					local skirtH = (baseY - minGY) + 20.0
					local skirt = makeColliderBox(
						compoundModel,
						seg.Name .. "_FoundationPlinth",
						Vector3.new(seg.Len + 0.8, skirtH, 8.8),
						groundedCF * CFrame.new(0, -skirtH * 0.5 + 0.45, 0),
						plinthColor,
						Enum.Material.Concrete
					)
					skirt.CastShadow = false
				end
			end
		end

		local gateVisualCount = 0
		for _, gSpec in gateSpecs do
			local gVis = placeScaledVisualMesh(
				"IronWallGate",
				"IronWallGate_" .. gSpec.Id .. "_Visual3D",
				compoundModel,
				gSpec.CF,
				Vector3.new(0.0, GATE_HEIGHT * 0.5, -1.564),
				Vector3.new(66.8, GATE_HEIGHT, 15.0)
			)
			if gVis then
				gateVisualCount += 1
				local gateBaseY = gVis.Position.Y - gVis.Size.Y * 0.5
				for _, side in { { Suffix = "L", OffsetX = -22.8 }, { Suffix = "R", OffsetX = 22.8 } } do
					local wingWorld = gSpec.CF * Vector3.new(side.OffsetX, 0, 0)
					local dir = gSpec.CF.RightVector
					local minWingGY = sampleSpanGroundRange(wingWorld.X, wingWorld.Z, dir.X, dir.Z, 10.25, excludes)
					if (gateBaseY - minWingGY) > 0.1 then
						local skirtH = (gateBaseY - minWingGY) + 20.0
						local topY = gateBaseY + 0.45
						local skirt = makeColliderBox(
							compoundModel,
							"IronWallGate_" .. gSpec.Id .. "_Plinth" .. side.Suffix,
							Vector3.new(20.8, skirtH, 11.4),
							gSpec.CF * CFrame.new(side.OffsetX, (topY - skirtH * 0.5) - gSpec.CF.Position.Y, 0),
							plinthColor,
							Enum.Material.Concrete
						)
						skirt.CastShadow = false
					end
				end
			end
			local twCF = CFrame.new(gSpec.TowerPos) * CFrame.Angles(0, math.rad(gSpec.TowerYawDeg), 0)
			if placeScaledVisualMesh(
				"WatchtowerPost_Gate",
				"WatchtowerPost_" .. gSpec.Id .. "_Visual3D",
				gSpec.TowerModel,
				twCF,
				Vector3.new(0.0, TOWER_HEIGHT * 0.5, -0.261),
				Vector3.new(12.4, TOWER_HEIGHT, 13.4)
			) then
				gSpec.TowerBox.Transparency = 1.0
			end
		end

		for idx, cSpec in cornerSpecs do
			local minCY, maxCY = sampleSpanGroundRange(cSpec.Pos.X, cSpec.Pos.Z, 1.0, 1.0, 7.5, excludes)
			local cBaseY = maxCY - 0.45
			placeScaledVisualMesh(
				"IronWall_CornerBastion",
				"CornerBastion_" .. tostring(idx) .. "_Visual3D",
				compoundModel,
				CFrame.new(cSpec.Pos.X, cBaseY, cSpec.Pos.Z) * CFrame.Angles(0, math.rad(cSpec.Yaw), 0),
				Vector3.new(0.0, BASTION_HEIGHT * 0.5, 0.0),
				Vector3.new(15.6, BASTION_HEIGHT, 15.6)
			)
			if (cBaseY - minCY) > 0.1 then
				local skirtH = (cBaseY - minCY) + 20.0
				local skirt = makeColliderBox(
					compoundModel,
					"CornerBastion_" .. tostring(idx) .. "_Plinth",
					Vector3.new(15.4, skirtH, 15.4),
					CFrame.new(cSpec.Pos.X, cBaseY - skirtH * 0.5 + 0.45, cSpec.Pos.Z),
					plinthColor,
					Enum.Material.Concrete
				)
				skirt.CastShadow = false
			end
		end

		if gateVisualCount > 0 and wallVisualCount > 0 then
			for _, b in fallbackBoxes do
				b.Transparency = 1.0
				b.CastShadow = false
			end
		end

		for _, shopEntry in townShopRenderQueue do
			if placeVisualMesh("RukoRollingDoor_Enterable", shopEntry.Model.Name .. "_Visual3D", shopEntry.Model, shopEntry.GroundCF, Vector3.new(0.0, 11.85, 0.0)) then
				for _, sb in shopEntry.ShellBoxes do
					sb.Transparency = 1.0
					sb.CastShadow = false
				end
			end
			for pIdx, cp in shopEntry.CounterProps do
				if placeVisualMesh(cp.PropKey, "ShopProp_" .. tostring(pIdx) .. "_Visual3D", shopEntry.Model, cp.CF, cp.PropOffset) then
					cp.Box.Transparency = 1.0
					cp.Box.CastShadow = false
				end
			end
		end

		if placeVisualMesh("ShelterMedicalStation", "ShelterMedicalStation_Visual3D", medModel, medStationCF, Vector3.new(0.0, 3.78, 0.0)) then
			medCollider.Transparency = 1.0
		end
		for _, spec in {
			{ Key = "FieldMedkit", Offset = Vector3.new(-2.0, 3.04, 0.15), YawDeg = 188 },
			{ Key = "Splint", Offset = Vector3.new(0.15, 2.92, 0.05), YawDeg = 174 },
			{ Key = "Bandage", Offset = Vector3.new(2.05, 3.08, 0.20), YawDeg = 205 },
		} do
			local tpl = CloudModelLoader.FindTemplate(spec.Key)
			if tpl and medModel.Parent then
				local cloned = tpl:Clone()
				local propMesh: BasePart? = if cloned:IsA("BasePart") then cloned else cloned:FindFirstChildWhichIsA("BasePart", true)
				if propMesh then
					CloudModelLoader.ApplyPbrToPart(propMesh, spec.Key)
					propMesh.Name = "ShelterDisplay_" .. spec.Key
					propMesh.Anchored = true
					propMesh.CanCollide = false
					propMesh.CanQuery = false
					propMesh.CanTouch = false
					propMesh.CFrame = medStationCF * CFrame.new(spec.Offset) * CFrame.Angles(0, math.rad(spec.YawDeg), 0)
					propMesh.Parent = medModel
				end
				if cloned ~= propMesh then
					cloned:Destroy()
				end
			end
		end

		if placeVisualMesh("PerkBench", "PerkBench_Visual3D", perkModel, perkBenchCF, Vector3.new(0.0, 3.57, -0.323)) then
			perkCollider.Transparency = 1.0
		end

		for idx, entry in convoyBoardEntries do
			if placeVisualMesh("ConvoyDropOffBoard", "ConvoyBoard_" .. tostring(idx) .. "_Visual3D", entry.HostModel, entry.GroundCF, Vector3.new(0.0, 4.93, -0.179)) then
				entry.Box.Transparency = 1.0
			end
		end

		if hasJakartaTerrain then
			-- Citadel War Staging & Armory Courtyard (tents, war carts, weapon racks, crates, braziers & barriers)
			local courtyardModel = Instance.new("Model")
			courtyardModel.Name = "SafeShelter_CitadelWarStaging"
			courtyardModel.Parent = areaSafe

			local function spawnCourtyardProp(key: string, name: string, wx: number, wz: number, yawDeg: number, offsetY: number, canCollide: boolean?, addFireLight: boolean?)
				local gy = groundAt(wx, wz)
				local cf = CFrame.new(wx, gy, wz) * CFrame.Angles(0, math.rad(yawDeg), 0)
				local part = placeVisualMesh(key, name, courtyardModel, cf, Vector3.new(0, offsetY, 0))
				if part then
					part.CanCollide = if canCollide == nil then true else canCollide
					if addFireLight then
						local fl = Instance.new("PointLight")
						fl.Name = "WarBrazierLight"
						fl.Color = Color3.fromRGB(255, 138, 46)
						fl.Brightness = 2.6
						fl.Range = 30.0
						fl.Shadows = false
						fl.Parent = part
					end
				end
			end

			local function spawnArmoryWeaponRack(name: string, wx: number, wz: number, yawDeg: number)
				local gy = groundAt(wx, wz)
				local cf = CFrame.new(wx, gy, wz) * CFrame.Angles(0, math.rad(yawDeg), 0)
				local rack = Instance.new("Model")
				rack.Name = name
				rack.Parent = courtyardModel
				for _, sx in { -3.4, 3.4 } do
					makeColliderBox(rack, "RackPost", Vector3.new(0.45, 5.2, 1.8), cf * CFrame.new(sx, 2.6, 0), woodColor, Enum.Material.WoodPlanks)
				end
				makeColliderBox(rack, "RackBase", Vector3.new(7.4, 0.5, 2.0), cf * CFrame.new(0, 0.25, 0), wallColor, Enum.Material.Metal)
				makeColliderBox(rack, "RackUpperBar", Vector3.new(7.2, 0.35, 0.45), cf * CFrame.new(0, 4.1, 0), wallColor, Enum.Material.Metal)
				makeColliderBox(rack, "RackLowerBar", Vector3.new(7.2, 0.35, 0.45), cf * CFrame.new(0, 2.2, 0), wallColor, Enum.Material.Metal)
				for idx, slot in {
					{ Key = "ScrapCleaverBlade", Off = Vector3.new(-2.2, 2.6, 0.15), Rot = CFrame.Angles(0, 0, math.rad(165)) },
					{ Key = "ScrapCleaverBlade", Off = Vector3.new(-1.1, 2.6, -0.15), Rot = CFrame.Angles(0, math.pi, math.rad(165)) },
					{ Key = "BlockShotgun", Off = Vector3.new(0.3, 3.3, 0.25), Rot = CFrame.Angles(0, math.rad(90), math.rad(14)) },
					{ Key = "BlockSMG", Off = Vector3.new(1.7, 3.2, 0.25), Rot = CFrame.Angles(0, math.rad(90), math.rad(-12)) },
					{ Key = "HeavySniper", Off = Vector3.new(0.4, 1.5, 0.3), Rot = CFrame.Angles(0, math.rad(90), 0) },
				} do
					local tpl = CloudModelLoader.FindTemplate(slot.Key)
					if tpl then
						local cl = tpl:Clone()
						local mp: BasePart? = if cl:IsA("BasePart") then cl else cl:FindFirstChildWhichIsA("BasePart", true)
						if mp then
							CloudModelLoader.ApplyPbrToPart(mp, slot.Key)
							mp.Name = slot.Key .. "_" .. tostring(idx)
							mp.Anchored = true
							mp.CanCollide = false
							mp.CanQuery = false
							mp.CFrame = cf * CFrame.new(slot.Off) * slot.Rot
							mp.Parent = rack
						end
						if cl ~= mp then
							cl:Destroy()
						end
					end
				end
			end

			local function spawnWarSupplyCart(name: string, wx: number, wz: number, yawDeg: number)
				local gy = groundAt(wx, wz)
				local cf = CFrame.new(wx, gy, wz) * CFrame.Angles(0, math.rad(yawDeg), 0)
				local cart = Instance.new("Model")
				cart.Name = name
				cart.Parent = courtyardModel
				makeColliderBox(cart, "CartBed", Vector3.new(6.2, 0.65, 10.4), cf * CFrame.new(0, 2.1, 0), woodColor, Enum.Material.WoodPlanks)
				for _, sx in { -3.0, 3.0 } do
					makeColliderBox(cart, "CartSideRail", Vector3.new(0.35, 1.6, 10.4), cf * CFrame.new(sx, 3.1, 0), woodColor, Enum.Material.WoodPlanks)
					makeColliderBox(cart, "CartHandle", Vector3.new(0.35, 0.35, 3.6), cf * CFrame.new(sx * 0.65, 2.1, -6.8) * CFrame.Angles(math.rad(-8), 0, 0), wallColor, Enum.Material.Metal)
					for _, sz in { -3.2, 3.2 } do
						local wheel = makeColliderBox(cart, "CartWheel", Vector3.new(0.55, 3.0, 3.0), cf * CFrame.new(sx * 1.12, 1.5, sz), rustAccent, Enum.Material.Wood)
						wheel.Shape = Enum.PartType.Cylinder
						wheel.CFrame = cf * CFrame.new(sx * 1.12, 1.5, sz) * CFrame.Angles(0, 0, math.rad(90))
					end
				end
				makeColliderBox(cart, "CartTailgate", Vector3.new(6.2, 1.6, 0.35), cf * CFrame.new(0, 3.1, 5.05), woodColor, Enum.Material.WoodPlanks)
				placeVisualMesh("ContrabandCrateStack", name .. "_Cargo", cart, cf * CFrame.new(0, 2.4, 1.2), Vector3.new(0, 1.95, 0))
				placeVisualMesh("ScrapCleaverBlade", name .. "_BladeCargo", cart, cf * CFrame.new(-1.2, 2.75, -2.5) * CFrame.Angles(math.rad(90), math.rad(25), 0), Vector3.zero)
			end

			-- 1. North Gate Defense Funnel & Wall Garrison Checkpoints (Z: 2666..2706)
			for idx, br in {
				{ X = -17.0, Z = 2672.0, Yaw = 25.0 },
				{ X = 17.0, Z = 2672.0, Yaw = -25.0 },
				{ X = -28.0, Z = 2682.0, Yaw = 0.0 },
				{ X = 28.0, Z = 2682.0, Yaw = 0.0 },
				{ X = -44.0, Z = 2688.0, Yaw = 75.0 },
				{ X = 44.0, Z = 2688.0, Yaw = -75.0 },
				{ X = -62.0, Z = 2842.0, Yaw = 90.0 },
				{ X = 62.0, Z = 2842.0, Yaw = -90.0 },
			} do
				spawnCourtyardProp("JakartaJerseyBarrier", "GateDefenseBarrier_" .. tostring(idx), br.X, br.Z, br.Yaw, 1.997, true, false)
			end

			for idx, dr in {
				{ X = -11.0, Z = 2666.0, Yaw = 0.0 },
				{ X = 11.0, Z = 2666.0, Yaw = 18.0 },
				{ X = -54.0, Z = 2704.0, Yaw = 35.0 },
				{ X = 54.0, Z = 2704.0, Yaw = -35.0 },
				{ X = -36.0, Z = 2728.0, Yaw = 12.0 },
				{ X = -36.0, Z = 2804.0, Yaw = -14.0 },
				{ X = -66.0, Z = 2766.0, Yaw = 25.0 },
				{ X = 36.0, Z = 2728.0, Yaw = -12.0 },
				{ X = 36.0, Z = 2804.0, Yaw = 14.0 },
				{ X = 66.0, Z = 2747.0, Yaw = -25.0 },
				{ X = -22.0, Z = 2862.0, Yaw = 15.0 },
				{ X = 22.0, Z = 2862.0, Yaw = -15.0 },
			} do
				spawnCourtyardProp("BurningOilDrum", "CampBrazier_" .. tostring(idx), dr.X, dr.Z, dr.Yaw, 1.921, true, true)
			end

			-- North Wall Garrison Tents (each houses a guard weapon rack & ammo crate stack)
			for idx, wt in {
				{ X = -62.0, Z = 2694.0, Yaw = 0.0, RackZ = 2690.0, CrateZ = 2698.0, CrateYaw = 97.0 },
				{ X = 62.0, Z = 2694.0, Yaw = 0.0, RackZ = 2690.0, CrateZ = 2698.0, CrateYaw = -82.0 },
			} do
				spawnCourtyardProp("SmugglerTarpCanopy", "WallGarrisonTent_" .. tostring(idx), wt.X, wt.Z, wt.Yaw, 5.835, true, false)
				spawnArmoryWeaponRack("WallGarrisonRack_" .. tostring(idx), wt.X, wt.RackZ, wt.Yaw)
				spawnCourtyardProp("ContrabandCrateStack", "WallGarrisonAmmo_" .. tostring(idx), wt.X, wt.CrateZ, wt.CrateYaw, 1.948, true, false)
			end

			-- 2. West Wing: Armory Bays & Field Command (tents directly shelter racks, footlockers & briefing board)
			for idx, bay in {
				{ TentX = -48.0, TentZ = 2736.0, RackX = -51.0, CaseX = -44.0, CaseKey = "SalvageCrate", CaseOff = 1.55, YawA = 82.0, YawB = 101.0 },
				{ TentX = -48.0, TentZ = 2796.0, RackX = -51.0, CaseX = -44.0, CaseKey = "ContrabandCrateStack", CaseOff = 1.948, YawA = 98.0, YawB = 79.0 },
			} do
				spawnCourtyardProp("SmugglerTarpCanopy", "WestArmoryTent_" .. tostring(idx), bay.TentX, bay.TentZ, 90.0, 5.835, true, false)
				spawnArmoryWeaponRack("WestArmoryRack_" .. tostring(idx) .. "A", bay.RackX, bay.TentZ - 4.0, 90.0)
				spawnArmoryWeaponRack("WestArmoryRack_" .. tostring(idx) .. "B", bay.RackX, bay.TentZ + 4.0, 90.0)
				spawnCourtyardProp(bay.CaseKey, "WestArmoryCase_" .. tostring(idx) .. "A", bay.CaseX, bay.TentZ - 4.0, bay.YawA, bay.CaseOff, true, false)
				spawnCourtyardProp(bay.CaseKey, "WestArmoryCase_" .. tostring(idx) .. "B", bay.CaseX, bay.TentZ + 4.0, bay.YawB, bay.CaseOff, true, false)
			end

			spawnCourtyardProp("SmugglerTarpCanopy", "WestCommandTent", -78.0, 2766.0, 90.0, 5.835, true, false)
			spawnCourtyardProp("OutlawBountyBoard", "WestCommandMapBoard", -82.0, 2766.0, 90.0, 4.275, true, false)
			spawnCourtyardProp("SalvageCrate", "WestCommandIntelCrate", -74.0, 2761.0, -12.0, 1.55, true, false)
			spawnCourtyardProp("ContrabandCrateStack", "WestCommandSupplyCrate", -74.0, 2771.0, 11.0, 1.948, true, false)

			-- West Supply Wagons (aligned North toward gate with slight natural parking angle & angled loading pallets)
			for idx, wc in {
				{ Z = 2734.0, CartYaw = 6.0, CrateYaw = 78.0 },
				{ Z = 2798.0, CartYaw = -8.0, CrateYaw = 104.0 },
			} do
				spawnWarSupplyCart("WestConvoyCart_" .. tostring(idx), -82.0, wc.Z, wc.CartYaw)
				spawnCourtyardProp("ContrabandCrateStack", "WestConvoyLoad_" .. tostring(idx), -72.0, wc.Z, wc.CrateYaw, 1.948, true, false)
			end

			-- 3. East Wing: Munitions Depot & Supply Convoy Loading Dock
			spawnCourtyardProp("SmugglerTarpCanopy", "EastMunitionsTent", 48.0, 2736.0, -90.0, 5.835, true, false)
			spawnCourtyardProp("ContrabandCrateStack", "EastMunitionsPallet_1", 51.0, 2732.0, -81.0, 1.948, true, false)
			spawnCourtyardProp("ContrabandCrateStack", "EastMunitionsPallet_2", 51.0, 2740.0, -102.0, 1.948, true, false)
			spawnCourtyardProp("SalvageCrate", "EastMunitionsCase_1", 44.0, 2732.0, -98.0, 1.55, true, false)
			spawnCourtyardProp("SalvageCrate", "EastMunitionsCase_2", 44.0, 2740.0, -79.0, 1.55, true, false)

			spawnCourtyardProp("SmugglerTarpCanopy", "EastQuartermasterTent", 48.0, 2796.0, -90.0, 5.835, true, false)
			spawnArmoryWeaponRack("EastQuartermasterRack_1", 51.0, 2792.0, -90.0)
			spawnArmoryWeaponRack("EastQuartermasterRack_2", 51.0, 2800.0, -90.0)
			spawnCourtyardProp("SalvageCrate", "EastQuartermasterCase_1", 44.0, 2792.0, -83.0, 1.55, true, false)
			spawnCourtyardProp("SalvageCrate", "EastQuartermasterCase_2", 44.0, 2800.0, -104.0, 1.55, true, false)

			-- East Supply Cart Loading Column (3 carts aligned North with slight natural yaw, paired with angled loading pallets)
			for idx, ec in {
				{ Z = 2728.0, CartYaw = -7.0, CrateYaw = 81.0 },
				{ Z = 2766.0, CartYaw = 5.0, CrateYaw = 103.0 },
				{ Z = 2804.0, CartYaw = -9.0, CrateYaw = 76.0 },
			} do
				spawnWarSupplyCart("EastConvoyCart_" .. tostring(idx), 78.0, ec.Z, ec.CartYaw)
				spawnCourtyardProp("ContrabandCrateStack", "EastConvoyLoad_" .. tostring(idx), 68.0, ec.Z, ec.CrateYaw, 1.948, true, false)
			end

			-- 4. South Rear: Deployable Convoy Motor Pool & Spawn Hunt Briefing
			spawnCourtyardProp("OutlawBountyBoard", "SpawnHuntBoard_W", -14.0, 2830.0, 145.0, 4.275, true, false)
			spawnCourtyardProp("OutlawBountyBoard", "SpawnHuntBoard_E", 14.0, 2830.0, -145.0, 4.275, true, false)

			for idx, mp in {
				{ X = -72.0, Z = 2854.0, Yaw = 8.0, CargoZ = 2869.0, CargoYaw = 19.0 },
				{ X = -52.0, Z = 2868.0, Yaw = 4.0, CargoZ = 2882.0, CargoYaw = -8.0 },
				{ X = 72.0, Z = 2854.0, Yaw = -8.0, CargoZ = 2869.0, CargoYaw = -21.0 },
				{ X = 52.0, Z = 2868.0, Yaw = -4.0, CargoZ = 2882.0, CargoYaw = 9.0 },
			} do
				spawnCourtyardProp("WreckedTacticalPickup", "MotorPoolTruck_" .. tostring(idx), mp.X, mp.Z, mp.Yaw, 3.326, true, false)
				spawnCourtyardProp("ContrabandCrateStack", "MotorPoolCargo_" .. tostring(idx), mp.X, mp.CargoZ, mp.CargoYaw, 1.948, true, false)
			end

			spawnWarSupplyCart("RearConvoyCart_W", -32.0, 2858.0, 7.0)
			spawnWarSupplyCart("RearConvoyCart_E", 32.0, 2858.0, -9.0)

			-- Lively Safe Shelter Town Props across all 9 Shops, 3 Outer Gates & Neighborhood Lots
			local townPropsModel = Instance.new("Model")
			townPropsModel.Name = "SafeShelter_TownLifeProps"
			townPropsModel.Parent = areaSafe

			local townRayParams = RaycastParams.new()
			townRayParams.FilterType = Enum.RaycastFilterType.Include
			townRayParams.FilterDescendantsInstances = { Workspace.Terrain }

			local townOverlapParams = OverlapParams.new()
			townOverlapParams.FilterType = Enum.RaycastFilterType.Exclude
			townOverlapParams.FilterDescendantsInstances = { Workspace.Terrain, townPropsModel }

			local function isSafeTownLot(wx: number, wz: number, clearRadius: number, requireGrass: boolean): (boolean, number)
				if not ZoneConfig.IsInsideSafeShelterPolygon(wx, wz) then
					return false, 0.0
				end
				-- Keep clear of the Citadel gravel courtyard (already populated by SafeShelter_CitadelWarStaging)
				if wx >= -130.0 and wx <= 130.0 and wz >= 2645.0 and wz <= 2912.0 then
					return false, 0.0
				end
				-- Keep clear of Iron Wall perimeter edges
				local poly = ZoneConfig.SafeShelterPolygon
				if poly then
					local n = #poly
					for i = 1, n do
						local a = poly[i]
						local b = poly[(i % n) + 1]
						local dx, dz = b.X - a.X, b.Y - a.Y
						local lsq = dx * dx + dz * dz
						local t = if lsq < 1e-6 then 0.0 else math.clamp(((wx - a.X) * dx + (wz - a.Y) * dz) / lsq, 0.0, 1.0)
						local rx, rz = wx - (a.X + t * dx), wz - (a.Y + t * dz)
						if (rx * rx + rz * rz) < (24.0 * 24.0) then
							return false, 0.0
						end
					end
				end
				local hit = Workspace:Raycast(Vector3.new(wx, 450.0, wz), Vector3.new(0, -700.0, 0), townRayParams)
				if not hit then
					return false, 0.0
				end
				if hit.Material == Enum.Material.Ground or hit.Material == Enum.Material.Water or hit.Material == Enum.Material.Cobblestone then
					return false, 0.0
				end
				if requireGrass and hit.Material ~= Enum.Material.LeafyGrass and hit.Material ~= Enum.Material.Grass then
					return false, 0.0
				end
				local boxCF = CFrame.new(wx, hit.Position.Y + 4.5, wz)
				local hits = Workspace:GetPartBoundsInBox(boxCF, Vector3.new(clearRadius * 2.0, 7.0, clearRadius * 2.0), townOverlapParams)
				if #hits > 0 then
					return false, 0.0
				end
				return true, hit.Position.Y
			end

			local function spawnTownPropAt(key: string, name: string, wx: number, wz: number, yawDeg: number, offsetY: number, addFireLight: boolean?)
				local gy = groundAt(wx, wz)
				local cf = CFrame.new(wx, gy, wz) * CFrame.Angles(0, math.rad(yawDeg), 0)
				local part = placeVisualMesh(key, name, townPropsModel, cf, Vector3.new(0, offsetY, 0))
				if part then
					part.CanCollide = true
					if addFireLight then
						local fl = Instance.new("PointLight")
						fl.Name = "TownBrazierLight"
						fl.Color = Color3.fromRGB(255, 142, 54)
						fl.Brightness = 2.2
						fl.Range = 26.0
						fl.Shadows = false
						fl.Parent = part
					end
				end
			end

			-- A. Storefront life around all 9 Functional Town Shops
			local shopStorefrontAnchors: { { Id: string, X: number, Z: number, YawDeg: number } } = {
				{ Id = "Shop_MunitionsQuartermaster", X = -390.0, Z = 2920.0, YawDeg = -180.0 },
				{ Id = "Shop_TacticalOrdnance", X = -620.0, Z = 3090.0, YawDeg = -90.0 },
				{ Id = "Shop_SalvageTrophyExchange", X = -970.0, Z = 2970.0, YawDeg = -90.0 },
				{ Id = "Shop_WestTriageClinic", X = -1280.0, Z = 2910.0, YawDeg = 90.0 },
				{ Id = "Shop_SouthApothecary", X = -600.0, Z = 3710.0, YawDeg = -90.0 },
				{ Id = "Shop_WestWeaponsmith", X = -1410.0, Z = 3180.0, YawDeg = -180.0 },
				{ Id = "Shop_CentralMarketForge", X = -840.0, Z = 3380.0, YawDeg = 0.0 },
				{ Id = "Shop_ShdTacticalArmory", X = -310.0, Z = 3440.0, YawDeg = 0.0 },
				{ Id = "Shop_WallWardenHQ", X = -190.0, Z = 3100.0, YawDeg = 0.0 },
			}
			for sIdx, sSpec in shopStorefrontAnchors do
				local shopCF = CFrame.new(sSpec.X, 0.0, sSpec.Z) * CFrame.Angles(0, math.rad(sSpec.YawDeg), 0)
				local leftPos = (shopCF * CFrame.new(-15.5, 0, -9.5)).Position
				local okL, _ = isSafeTownLot(leftPos.X, leftPos.Z, 2.8, false)
				if okL then
					spawnTownPropAt("BurningOilDrum", sSpec.Id .. "_LanternL", leftPos.X, leftPos.Z, (sIdx * 29) % 180, 1.921, true)
				end
				local cratePos = (shopCF * CFrame.new(-17.5, 0, -3.5)).Position
				local okC, _ = isSafeTownLot(cratePos.X, cratePos.Z, 3.6, false)
				if okC then
					spawnTownPropAt("ContrabandCrateStack", sSpec.Id .. "_StockCrates", cratePos.X, cratePos.Z, sSpec.YawDeg + 14.0, 1.948, false)
				end
				local rightPos = (shopCF * CFrame.new(17.5, 0, -6.0)).Position
				local okR, _ = isSafeTownLot(rightPos.X, rightPos.Z, 4.5, false)
				if okR then
					if sIdx == 6 or sIdx == 8 or sIdx == 9 then
						spawnArmoryWeaponRack(sSpec.Id .. "_DisplayRack", rightPos.X, rightPos.Z, sSpec.YawDeg - 18.0)
					elseif sIdx % 2 == 1 then
						spawnWarSupplyCart(sSpec.Id .. "_DeliveryCart", rightPos.X, rightPos.Z, sSpec.YawDeg + 12.0)
					else
						spawnTownPropAt("SalvageCrate", sSpec.Id .. "_SideSupply", rightPos.X, rightPos.Z, sSpec.YawDeg - 15.0, 1.55, false)
					end
				end
			end

			-- B. Inner Gate Checkpoints at WestTwinRoad, EastAvenue & SouthWest Gates
			for gIdx, gCheck in {
				{ Name = "WestGate", X = -1240.0, Z = 2816.0, Yaw = 168.0, SideX = -18.0, SideZ = 0.0 },
				{ Name = "EastGate", X = 42.0, Z = 3148.0, Yaw = -90.0, SideX = 0.0, SideZ = 18.0 },
				{ Name = "SouthWestGate", X = -1696.0, Z = 3512.0, Yaw = 54.0, SideX = 14.0, SideZ = -14.0 },
			} do
				local okG, _ = isSafeTownLot(gCheck.X, gCheck.Z, 6.0, false)
				if okG then
					spawnTownPropAt("SmugglerTarpCanopy", gCheck.Name .. "_PostTent", gCheck.X, gCheck.Z, gCheck.Yaw, 5.835, false)
					spawnTownPropAt("BurningOilDrum", gCheck.Name .. "_PostBrazier", gCheck.X + 7.5, gCheck.Z + 6.5, gIdx * 25.0, 1.921, true)
					spawnTownPropAt("JakartaJerseyBarrier", gCheck.Name .. "_PostBarrier", gCheck.X + gCheck.SideX, gCheck.Z + gCheck.SideZ, gCheck.Yaw + 75.0, 1.997, false)
				end
			end

			-- C. Neighborhood Vignettes across the entire Area_SafeShelter
			local vignetteCount = 0
			for gx = -1940, 110, 105 do
				for gz = 2715, 4015, 105 do
					local h = math.abs((gx * 73856093 + gz * 19349663) % 997)
					local jx = ((h % 37) - 18) * 1.4
					local jz = (((math.floor(h / 7)) % 37) - 18) * 1.4
					local wx, wz = gx + jx, gz + jz
					local clear, _ = isSafeTownLot(wx, wz, 10.5, true)
					if clear then
						vignetteCount += 1
						local slot = vignetteCount % 5
						local baseYaw = (h % 360)
						if slot == 0 then
							-- Street Market Stall
							spawnTownPropAt("SmugglerTarpCanopy", "TownMarketTent_" .. tostring(vignetteCount), wx, wz, baseYaw, 5.835, false)
							spawnTownPropAt("ContrabandCrateStack", "TownMarketGoods_" .. tostring(vignetteCount), wx + 3.2, wz - 2.4, baseYaw + 18.0, 1.948, false)
							spawnTownPropAt("BurningOilDrum", "TownMarketFire_" .. tostring(vignetteCount), wx - 6.8, wz + 5.2, baseYaw, 1.921, true)
						elseif slot == 1 then
							-- Supply Wagon Stop
							spawnWarSupplyCart("TownSupplyCart_" .. tostring(vignetteCount), wx, wz, baseYaw)
							spawnTownPropAt("SalvageCrate", "TownCartCargo_" .. tostring(vignetteCount), wx + 5.2, wz + 2.5, baseYaw - 22.0, 1.55, false)
							spawnTownPropAt("BurningOilDrum", "TownCartLamp_" .. tostring(vignetteCount), wx - 5.0, wz - 3.5, baseYaw, 1.921, true)
						elseif slot == 2 then
							-- Neighborhood Watch Barricade
							spawnTownPropAt("JakartaJerseyBarrier", "TownWatchBarrier_" .. tostring(vignetteCount), wx, wz, baseYaw, 1.997, false)
							spawnTownPropAt("ContrabandCrateStack", "TownWatchCrate_" .. tostring(vignetteCount), wx + 4.0, wz + 3.5, baseYaw + 12.0, 1.948, false)
							spawnTownPropAt("BurningOilDrum", "TownWatchFire_" .. tostring(vignetteCount), wx - 4.2, wz - 2.8, baseYaw, 1.921, true)
						elseif slot == 3 then
							-- Parked Town Vehicle & Salvage
							local vehKey = if (vignetteCount % 2 == 0) then "WreckedJakartaMinibus" else "WreckedTacticalPickup"
							local vehOff = if vehKey == "WreckedJakartaMinibus" then 3.499 else 3.326
							spawnTownPropAt(vehKey, "TownVehicle_" .. tostring(vignetteCount), wx, wz, baseYaw, vehOff, false)
							spawnTownPropAt("SalvageCrate", "TownVehicleLoot_" .. tostring(vignetteCount), wx + 6.0, wz + 4.5, baseYaw + 27.0, 1.55, false)
						else
							-- Town Notice Board & Campfire
							spawnTownPropAt("OutlawBountyBoard", "TownNoticeBoard_" .. tostring(vignetteCount), wx, wz, baseYaw, 4.275, false)
							spawnTownPropAt("BurningOilDrum", "TownNoticeFire_" .. tostring(vignetteCount), wx + 4.5, wz + 3.2, baseYaw, 1.921, true)
							spawnTownPropAt("SalvageCrate", "TownNoticeCrate_" .. tostring(vignetteCount), wx - 4.2, wz + 2.6, baseYaw - 16.0, 1.55, false)
						end
					end
				end
			end

			-- P1 Jalur Konvoi Pasokan: physical convoy checkpoints & Tactical Trucks from Safe Shelter -> Ring 1 -> Ring 2
			local convoyRouteModel = Instance.new("Model")
			convoyRouteModel.Name = "SupplyConvoyRoute_ShelterToRing2"
			convoyRouteModel.Parent = areaRing1

			local convoyOverlapParams = OverlapParams.new()
			convoyOverlapParams.FilterType = Enum.RaycastFilterType.Exclude
			convoyOverlapParams.FilterDescendantsInstances = { Workspace.Terrain, convoyRouteModel }

			local convoyNodes = {
				{ A = Vector2.new(0.0, gateZ - 42.0), B = Vector2.new(r1Anchor.X, r1Anchor.Z), Frac = 0.05 },
				{ A = Vector2.new(0.0, gateZ - 42.0), B = Vector2.new(r1Anchor.X, r1Anchor.Z), Frac = 0.35 },
				{ A = Vector2.new(0.0, gateZ - 42.0), B = Vector2.new(r1Anchor.X, r1Anchor.Z), Frac = 0.68 },
				{ A = Vector2.new(0.0, gateZ - 42.0), B = Vector2.new(r1Anchor.X, r1Anchor.Z), Frac = 0.96 },
				{ A = Vector2.new(r1Anchor.X, r1Anchor.Z), B = Vector2.new(r2Anchor.X, r2Anchor.Z), Frac = 0.28 },
				{ A = Vector2.new(r1Anchor.X, r1Anchor.Z), B = Vector2.new(r2Anchor.X, r2Anchor.Z), Frac = 0.56 },
				{ A = Vector2.new(r1Anchor.X, r1Anchor.Z), B = Vector2.new(r2Anchor.X, r2Anchor.Z), Frac = 0.88 },
				{ A = Vector2.new(-1262.0, 2740.0), B = Vector2.new(r2Anchor.X, r2Anchor.Z), Frac = 0.35 },
			}
			for cIdx, seg in convoyNodes do
				local dir2 = seg.B - seg.A
				local len = math.max(1.0, dir2.Magnitude)
				local fwd = dir2 / len
				local perp = Vector2.new(-fwd.Y, fwd.X)
				local yawDeg = math.deg(math.atan2(-fwd.X, -fwd.Y))
				local baseP = seg.A + dir2 * seg.Frac

				for _, lat in { 18.0, -18.0, 30.0, -30.0, 42.0, -42.0 } do
					local cx, cz = baseP.X + perp.X * lat, baseP.Y + perp.Y * lat
					local hit = Workspace:Raycast(Vector3.new(cx, 450.0, cz), Vector3.new(0, -700.0, 0), townRayParams)
					if hit and hit.Material ~= Enum.Material.Ground and hit.Material ~= Enum.Material.Water then
						local clearHits = Workspace:GetPartBoundsInBox(
							CFrame.new(cx, hit.Position.Y + 4.5, cz),
							Vector3.new(18.0, 7.0, 18.0),
							convoyOverlapParams
						)
						if #clearHits == 0 then
							local nodeCF = CFrame.new(cx, hit.Position.Y, cz) * CFrame.Angles(0, math.rad(yawDeg), 0)
							local truck = placeVisualMesh("WreckedTacticalPickup", "ConvoyTruck_" .. tostring(cIdx), convoyRouteModel, nodeCF, Vector3.new(0, 3.326, 0))
							if truck then
								truck.CanCollide = true
							end
							local crate = placeVisualMesh("ContrabandCrateStack", "ConvoySupplies_" .. tostring(cIdx), convoyRouteModel, nodeCF * CFrame.new(5.8, 0, 1.5) * CFrame.Angles(0, math.rad(14.0), 0), Vector3.new(0, 1.948, 0))
							if crate then
								crate.CanCollide = true
							end
							local barrier = placeVisualMesh("JakartaJerseyBarrier", "ConvoyEscortBarrier_" .. tostring(cIdx), convoyRouteModel, nodeCF * CFrame.new(-5.5, 0, -4.5) * CFrame.Angles(0, math.rad(12.0), 0), Vector3.new(0, 1.997, 0))
							if barrier then
								barrier.CanCollide = true
							end
							local drum = placeVisualMesh("BurningOilDrum", "ConvoyBeacon_" .. tostring(cIdx), convoyRouteModel, nodeCF * CFrame.new(-4.8, 0, 3.2), Vector3.new(0, 1.921, 0))
							if drum then
								drum.CanCollide = true
								local fl = Instance.new("PointLight")
								fl.Name = "ConvoyBeaconLight"
								fl.Color = Color3.fromRGB(255, 145, 50)
								fl.Brightness = 2.6
								fl.Range = 32.0
								fl.Shadows = false
								fl.Parent = drum
							end
							break
						end
					end
				end
			end

			local rockPlacements: { { Key: string, X: number, Z: number, Yaw: number, SinkY: number, Offset: Vector3, Area: Folder } } = {
				{ Key = "TropicalRockOutcrop", X = -54.0, Z = gateZ - 76.0, Yaw = 24, SinkY = -0.8, Offset = Vector3.new(-0.145, 4.052, -0.609), Area = areaRing1 },
				{ Key = "TropicalRockOutcrop", X = 58.0, Z = gateZ - 88.0, Yaw = -42, SinkY = -0.8, Offset = Vector3.new(-0.145, 4.052, -0.609), Area = areaRing1 },
				{ Key = "TropicalRockOutcrop", X = -38.0, Z = 1848.0, Yaw = 65, SinkY = -0.8, Offset = Vector3.new(-0.145, 4.052, -0.609), Area = areaRing1 },
				{ Key = "TropicalRockOutcrop", X = 44.0, Z = 1790.0, Yaw = -110, SinkY = -0.8, Offset = Vector3.new(-0.145, 4.052, -0.609), Area = areaRing1 },
				{ Key = "CiliwungCliffWall", X = scAnchor.X + 50.0, Z = scAnchor.Z - 30.0, Yaw = 98, SinkY = -2.2, Offset = Vector3.new(-0.166, 13.726, -0.167), Area = areaSmuggler },
				{ Key = "CiliwungCliffWall", X = scAnchor.X + 44.0, Z = scAnchor.Z + 32.0, Yaw = 82, SinkY = -2.2, Offset = Vector3.new(-0.166, 13.726, -0.167), Area = areaSmuggler },
				{ Key = "CraterBasaltSpire", X = r3Rim.X - 32.0, Z = r3Rim.Z - 30.0, Yaw = 18, SinkY = -1.6, Offset = Vector3.new(0.177, 10.009, -0.194), Area = areaRing3 },
				{ Key = "CraterBasaltSpire", X = r3Rim.X + 32.0, Z = r3Rim.Z - 36.0, Yaw = -34, SinkY = -1.6, Offset = Vector3.new(0.177, 10.009, -0.194), Area = areaRing3 },
				{ Key = "CraterBasaltSpire", X = r3Center.X, Z = r3Center.Z, Yaw = 0, SinkY = -2.0, Offset = Vector3.new(0.177, 10.009, -0.194), Area = areaRing3 },
			}
			for idx, rp in rockPlacements do
				local gy = groundAt(rp.X, rp.Z)
				local rockCF = CFrame.new(rp.X, gy + rp.SinkY, rp.Z) * CFrame.Angles(0, math.rad(rp.Yaw), 0)
				local rockPart = placeVisualMesh(rp.Key, rp.Key .. "_" .. tostring(idx), rp.Area, rockCF, rp.Offset)
				if rockPart then
					rockPart.CanCollide = true
				end
			end
		end
	end

	if syncBlocking then
		mountCompoundAndRockVisuals()
	else
		task.spawn(mountCompoundAndRockVisuals)
	end
end

-- Builds & persists ALL generated world structures into Workspace.WorldAreas (1 clean Folder per Area) directly in Studio Edit mode
function SandboxWorldBuilder.BuildAllInEditor(): Folder
	SandboxWorldBuilder.ConfigurePbrLighting()

	for _, legacyName in { "FrontierWorld", "JakartaTollwayCorridor", "SurvivalCraftingWorld", "SurvivalSalvageCaches", ZoneConfig.WorldAreasFolderName, ZoneConfig.FallbackLayout.FolderName } do
		local old = Workspace:FindFirstChild(legacyName)
		if old then
			old:Destroy()
		end
	end
	medPromptBound = false

	local zoneFolder = ensureZoneVolumesFolder()
	local worldAreasRoot = ZoneConfig.EnsureWorldAreasRoot(Workspace)

	buildWorldStructuresIntoAreas(worldAreasRoot, zoneFolder, true, false)
	HighwayBuilderService.BuildInEditor()
	JakartaRoadSurfaceBuilder.BuildInEditor(worldAreasRoot)
	ProceduralForestService.BuildInEditor(worldAreasRoot)
	WorkbenchService.BuildInEditor()
	SalvageScoutService.BuildInEditor()

	worldAreasRoot:SetAttribute("PrebuiltInEditor", true)
	print("[Survival] Pre-built all 6 South Jakarta Area folders into Studio Editor Workspace.WorldAreas.")
	return worldAreasRoot
end

function SandboxWorldBuilder.RebuildZoneVolumesInEditor(): Folder
	local oldZones = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if oldZones then
		oldZones:Destroy()
	end
	return ensureZoneVolumesFolder()
end

-- Rebuilds SafeShelter walls, shops, zone volumes, and city populator in Studio Edit mode WITHOUT touching any Tollway or Road folders
function SandboxWorldBuilder.RebuildBuildingsAndWallInEditor(): Folder
	SandboxWorldBuilder.ConfigurePbrLighting()
	local oldZones = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if oldZones then
		oldZones:Destroy()
	end
	local worldAreasRoot = ZoneConfig.EnsureWorldAreasRoot(Workspace)
	worldAreasRoot:SetAttribute("CityPopulated", nil)

	-- Clear non-road area folders (preserve Area_JakartaTollway and any *RoadSurfaceKit* folders!)
	for _, folderName in {
		ZoneConfig.AreaFolders.SafeShelter,
		ZoneConfig.AreaFolders.Ring1Perimeter,
		ZoneConfig.AreaFolders.Ring2Villages,
		ZoneConfig.AreaFolders.SmugglerCamp,
		ZoneConfig.AreaFolders.Ring3GroundZero,
	} do
		local f = ZoneConfig.EnsureAreaFolder(Workspace, folderName)
		for _, ch in f:GetChildren() do
			if not string.find(ch.Name, "RoadSurfaceKit", 1, true) then
				ch:Destroy()
			end
		end
	end

	local zoneFolder = ensureZoneVolumesFolder()
	buildWorldStructuresIntoAreas(worldAreasRoot, zoneFolder, true, false)
	JakartaCityPopulator.RebuildBridgesInEditor("CondetSuspensionFootbridge")
	ProceduralForestService.BuildInEditor(worldAreasRoot)
	WorkbenchService.BuildInEditor()
	SalvageScoutService.BuildInEditor()
	worldAreasRoot:SetAttribute("PrebuiltInEditor", true)
	print("[Survival] Rebuilt Tall Iron Wall, 4 Gates, Functional Town Shops & 3,236 City Structures without touching any roads.")
	return worldAreasRoot
end

function SandboxWorldBuilder.RebuildForestInEditor(): Folder
	local worldAreasRoot = ZoneConfig.EnsureWorldAreasRoot(Workspace)
	return ProceduralForestService.BuildInEditor(worldAreasRoot)
end

function SandboxWorldBuilder.EnsureFallbackZones(): Folder?
	SandboxWorldBuilder.ConfigurePbrLighting()
	wireConvoyDeployRemote()
	wireShelterShopPrompts()

	local zoneFolder = ensureZoneVolumesFolder()
	local existingAreas = Workspace:FindFirstChild(ZoneConfig.WorldAreasFolderName)
	if existingAreas and existingAreas:IsA("Folder") and existingAreas:GetAttribute("PrebuiltInEditor") == true then
		task.spawn(function()
			JakartaRoadSurfaceBuilder.EnsureBuilt(existingAreas)
			ProceduralForestService.EnsureBuilt(existingAreas)
		end)
		bindPrebuiltShelterMedPrompt(existingAreas)
		return zoneFolder
	end

	local worldAreasRoot = ZoneConfig.EnsureWorldAreasRoot(Workspace)
	buildWorldStructuresIntoAreas(worldAreasRoot, zoneFolder, false, true)
	task.spawn(function()
		JakartaRoadSurfaceBuilder.EnsureBuilt(worldAreasRoot)
		ProceduralForestService.EnsureBuilt(worldAreasRoot)
	end)
	print("[Survival] Built 1:1 South Jakarta & Ciliwung world zones & 6 Area folders.")
	return zoneFolder
end

return SandboxWorldBuilder
