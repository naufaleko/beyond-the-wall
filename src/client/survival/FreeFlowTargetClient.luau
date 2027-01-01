--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local SurvivalShared = Shared:WaitForChild("survival")
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))

export type FreeFlowTargetClient = {
	GetCurrentTarget: (self: FreeFlowTargetClient) -> Model?,
	GetTargetPosition: (self: FreeFlowTargetClient) -> Vector3?,
	SetCanChangeTarget: (self: FreeFlowTargetClient, enabled: boolean) -> (),
	Destroy: (self: FreeFlowTargetClient) -> (),
}

local FreeFlowTargetClient = {}

local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes
local SCAN_INTERVAL_SEC = 0.08
local DETECTION_RANGE = MeleeConfig.FreeFlow.DetectionRangeStuds
local INPUT_DOT_THRESHOLD = MeleeConfig.FreeFlow.InputDotThreshold
local CAMERA_DOT_THRESHOLD = MeleeConfig.FreeFlow.CameraDotThreshold
local CLOSE_RANGE_HINT = 7.8

local function getTargetRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	local torso = model:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		return torso
	end
	local bodyCore = model:FindFirstChild("BodyCore")
	if bodyCore and bodyCore:IsA("BasePart") then
		return bodyCore
	end
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	return nil
end

local function isSameParty(localChar: Model, candidate: Model): boolean
	if RigUtils.AreInSameDuelRing(localChar, candidate) then
		return false
	end
	return RigUtils.AreInSameParty(localChar, candidate)
end

local function isValidEnemyCandidate(localChar: Model, candidate: Model): boolean
	if candidate == localChar or not candidate:IsDescendantOf(Workspace) then
		return false
	end
	if candidate:GetAttribute(ATTR.IsMonster) == true then
		if candidate:GetAttribute(ATTR.MonsterAlive) ~= true then
			return false
		end
		return getTargetRoot(candidate) ~= nil
	end
	local humanoid = candidate:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	if candidate:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return false
	end
	if isSameParty(localChar, candidate) then
		return false
	end
	local isTracked = candidate:GetAttribute("LimbHealthTracked") == true
		or Players:GetPlayerFromCharacter(candidate) ~= nil
	if not isTracked then
		return false
	end
	return getTargetRoot(candidate) ~= nil
end

local function createReticleGui(): (BillboardGui, Frame, UIStroke)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "FreeFlowTargetReticle"
	billboard.Size = UDim2.fromOffset(30, 30)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 0.35, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = DETECTION_RANGE + 14
	billboard.ResetOnSpawn = false
	CollectionService:AddTag(billboard, "ShdWorldBillboard")

	local diamond = Instance.new("Frame")
	diamond.Name = "Diamond"
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Size = UDim2.fromOffset(16, 16)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	diamond.BackgroundTransparency = 0.72
	diamond.BorderSizePixel = 0
	diamond.Parent = billboard

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.0
	stroke.Color = ShdUiTheme.Colors.SignalOrange
	stroke.Transparency = 0.04
	stroke.Parent = diamond

	local dot = Instance.new("Frame")
	dot.Name = "CenterDot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(4, 4)
	dot.Rotation = 45
	dot.BackgroundColor3 = ShdUiTheme.Colors.TextPrimary
	dot.BorderSizePixel = 0
	dot.Parent = billboard

	return billboard, diamond, stroke
end

function FreeFlowTargetClient.new(): FreeFlowTargetClient
	local connections: { RBXScriptConnection } = {}
	local pendingAttrConns: { [Model]: RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}
	local trackedModels: { [Model]: boolean } = {}
	local equippedBlade: Tool? = nil
	local currentTarget: Model? = nil
	local canChangeTarget = true
	local scanAccum = 0.0
	local pulseClock = 0.0
	local destroyed = false

	local reticleGui, reticleDiamond, reticleStroke = createReticleGui()
	reticleGui.Enabled = false

	local function registerCandidate(inst: Instance)
		if not inst:IsA("Model") then
			return
		end
		if
			inst:GetAttribute(ATTR.IsMonster) == true
			or inst:GetAttribute("LimbHealthTracked") == true
			or Players:GetPlayerFromCharacter(inst) ~= nil
		then
			trackedModels[inst] = true
			return
		end
		if inst:FindFirstChildOfClass("Humanoid") and not pendingAttrConns[inst] then
			pendingAttrConns[inst] = inst:GetAttributeChangedSignal("LimbHealthTracked"):Connect(function()
				if destroyed then
					local c = pendingAttrConns[inst]
					if c then
						c:Disconnect()
						pendingAttrConns[inst] = nil
					end
					return
				end
				if inst:GetAttribute("LimbHealthTracked") == true then
					trackedModels[inst] = true
					local c = pendingAttrConns[inst]
					if c then
						c:Disconnect()
						pendingAttrConns[inst] = nil
					end
				end
			end)
		end
	end

	local function watchMonsterFolder(folder: Instance)
		for _, child in folder:GetChildren() do
			registerCandidate(child)
		end
		table.insert(
			connections,
			folder.ChildAdded:Connect(function(child: Instance)
				task.defer(registerCandidate, child)
			end)
		)
		table.insert(
			connections,
			folder.ChildRemoved:Connect(function(child: Instance)
				if child:IsA("Model") then
					trackedModels[child] = nil
					if currentTarget == child then
						currentTarget = nil
						reticleGui.Enabled = false
						reticleGui.Adornee = nil
					end
				end
			end)
		)
	end

	local existingMonsterFolder = Workspace:FindFirstChild(MonsterConfig.FolderName)
	if existingMonsterFolder then
		watchMonsterFolder(existingMonsterFolder)
	end

	for _, child in Workspace:GetChildren() do
		registerCandidate(child)
	end
	table.insert(
		connections,
		Workspace.ChildAdded:Connect(function(child: Instance)
			if child.Name == MonsterConfig.FolderName then
				watchMonsterFolder(child)
			else
				task.defer(registerCandidate, child)
			end
		end)
	)
	table.insert(
		connections,
		Workspace.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Model") then
				local pc = pendingAttrConns[child]
				if pc then
					pc:Disconnect()
					pendingAttrConns[child] = nil
				end
				trackedModels[child] = nil
				if currentTarget == child then
					currentTarget = nil
					reticleGui.Enabled = false
					reticleGui.Adornee = nil
				end
			end
		end)
	)

	local function setTarget(nextTarget: Model?)
		if currentTarget == nextTarget then
			return
		end
		currentTarget = nextTarget
		if not nextTarget then
			reticleGui.Enabled = false
			reticleGui.Adornee = nil
			return
		end
		local attachPart = nextTarget:FindFirstChild("UpperTorso") or getTargetRoot(nextTarget)
		if attachPart and attachPart:IsA("BasePart") then
			reticleGui.Adornee = attachPart
			reticleGui.Parent = localPlayer:FindFirstChildOfClass("PlayerGui") or Workspace
			reticleGui.Enabled = true
		else
			reticleGui.Enabled = false
			reticleGui.Adornee = nil
		end
	end

	local function clearCharConnections()
		for _, conn in charConnections do
			conn:Disconnect()
		end
		table.clear(charConnections)
	end

	local function watchCharacter(character: Model?)
		clearCharConnections()
		equippedBlade = nil
		setTarget(nil)
		if not character then
			return
		end

		local function onChildAdded(child: Instance)
			if MeleeConfig.IsMeleeBlade(child) then
				equippedBlade = child :: Tool
			end
		end

		local function onChildRemoved(child: Instance)
			if child == equippedBlade then
				equippedBlade = nil
				setTarget(nil)
			end
		end

		for _, child in character:GetChildren() do
			onChildAdded(child)
		end
		table.insert(charConnections, character.ChildAdded:Connect(onChildAdded))
		table.insert(charConnections, character.ChildRemoved:Connect(onChildRemoved))
	end

	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(watchCharacter))
	table.insert(
		connections,
		localPlayer.CharacterRemoving:Connect(function()
			clearCharConnections()
			equippedBlade = nil
			setTarget(nil)
		end)
	)

	local function hasLineOfSight(localChar: Model, fromPos: Vector3, candidate: Model, toPos: Vector3): boolean
		local excludes: { Instance } = { localChar }
		RigUtils.AppendPartyCharactersToIgnore(localChar, excludes)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = excludes
		params.IgnoreWater = true
		local res = Workspace:Raycast(fromPos, toPos - fromPos, params)
		if not res then
			return true
		end
		if res.Instance:IsDescendantOf(candidate) then
			return true
		end
		return not res.Instance.CanCollide
	end

	local function selectBestTarget(localChar: Model)
		local myRoot = getTargetRoot(localChar)
		local humanoid = localChar:FindFirstChildOfClass("Humanoid")
		if not myRoot or not humanoid or humanoid.Health <= 0 then
			setTarget(nil)
			return
		end

		-- Drop current target immediately if it died, vanished, or moved out of detection range
		if currentTarget then
			if not isValidEnemyCandidate(localChar, currentTarget) then
				setTarget(nil)
			else
				local curRoot = getTargetRoot(currentTarget)
				if not curRoot or (curRoot.Position - myRoot.Position).Magnitude > (DETECTION_RANGE + 2.0) then
					setTarget(nil)
				end
			end
		end

		if not canChangeTarget then
			return
		end

		-- Prefer camera-relative WASD stick direction (Arkham/Free-Flow switching); fall back to camera forward when idle
		local searchDir = Vector3.zero
		local dotThreshold = INPUT_DOT_THRESHOLD
		local moveFlat = Vector3.new(humanoid.MoveDirection.X, 0.0, humanoid.MoveDirection.Z)
		if moveFlat.Magnitude > 0.12 then
			searchDir = moveFlat.Unit
		else
			local camera = Workspace.CurrentCamera
			local look = if camera then camera.CFrame.LookVector else myRoot.CFrame.LookVector
			local lookFlat = Vector3.new(look.X, 0.0, look.Z)
			if lookFlat.Magnitude > 1e-3 then
				searchDir = lookFlat.Unit
				dotThreshold = CAMERA_DOT_THRESHOLD
			end
		end
		if searchDir.Magnitude < 0.5 then
			return
		end

		local origin = myRoot.Position + Vector3.new(0, 1.0, 0)
		local bestModel: Model? = nil
		local bestScore = -math.huge

		-- Include live remote players even if spawned after startup
		for _, otherPlayer in Players:GetPlayers() do
			if otherPlayer ~= localPlayer and otherPlayer.Character then
				trackedModels[otherPlayer.Character] = true
			end
		end

		for model in trackedModels do
			if not isValidEnemyCandidate(localChar, model) then
				if not model:IsDescendantOf(Workspace) then
					trackedModels[model] = nil
				end
				continue
			end
			local targetRoot = getTargetRoot(model)
			if not targetRoot then
				continue
			end
			local delta = targetRoot.Position - myRoot.Position
			local flatDelta = Vector3.new(delta.X, 0.0, delta.Z)
			local dist = flatDelta.Magnitude
			if dist < 0.2 or dist > DETECTION_RANGE then
				continue
			end
			if math.abs(delta.Y) > 10.0 then
				continue
			end
			local dot = searchDir:Dot(flatDelta / dist)
			if dot < dotThreshold then
				continue
			end
			if not hasLineOfSight(localChar, origin, model, targetRoot.Position + Vector3.new(0, 0.8, 0)) then
				continue
			end

			-- Weight directional alignment strongly while mildly preferring closer threats
			local score = dot * 1.45 - (dist / DETECTION_RANGE) * 0.55
			if model == currentTarget then
				score += 0.12 -- Subtle hysteresis prevents reticle flicker between two equidistant enemies
			end
			if score > bestScore then
				bestScore = score
				bestModel = model
			end
		end

		if bestModel then
			setTarget(bestModel)
		elseif currentTarget then
			-- Keep existing target if still close in front of player; otherwise clear
			local curRoot = getTargetRoot(currentTarget)
			if not curRoot or (curRoot.Position - myRoot.Position).Magnitude > DETECTION_RANGE then
				setTarget(nil)
			end
		end
	end

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			local char = localPlayer.Character
			if not char or not equippedBlade or equippedBlade.Parent ~= char then
				if currentTarget ~= nil then
					setTarget(nil)
				end
				return
			end

			scanAccum += dt
			if scanAccum >= SCAN_INTERVAL_SEC then
				scanAccum = 0.0
				selectBestTarget(char)
			end

			if currentTarget and reticleGui.Enabled then
				pulseClock += dt
				local myRoot = getTargetRoot(char)
				local tRoot = getTargetRoot(currentTarget)
				local dist = if myRoot and tRoot then (tRoot.Position - myRoot.Position).Magnitude else 12.0
				local inCloseRange = dist <= CLOSE_RANGE_HINT
				local pulse = 1.0 + math.sin(pulseClock * 7.5) * 0.10
				local basePx = if inCloseRange then 15 else 18
				local px = math.floor(basePx * pulse + 0.5)
				reticleDiamond.Size = UDim2.fromOffset(px, px)
				if inCloseRange then
					reticleStroke.Color = Color3.fromRGB(255, 224, 124)
					reticleDiamond.BackgroundColor3 = Color3.fromRGB(255, 190, 68)
				else
					reticleStroke.Color = Color3.fromRGB(238, 152, 46)
					reticleDiamond.BackgroundColor3 = Color3.fromRGB(220, 128, 36)
				end
			end
		end)
	)

	local self = {} :: FreeFlowTargetClient

	function self:GetCurrentTarget(): Model?
		local char = localPlayer.Character
		if not char or not currentTarget or not isValidEnemyCandidate(char, currentTarget) then
			return nil
		end
		return currentTarget
	end

	function self:GetTargetPosition(): Vector3?
		local target = self:GetCurrentTarget()
		if not target then
			return nil
		end
		local root = getTargetRoot(target)
		return if root then root.Position else nil
	end

	function self:SetCanChangeTarget(enabled: boolean)
		canChangeTarget = enabled
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		clearCharConnections()
		for _, conn in pendingAttrConns do
			conn:Disconnect()
		end
		table.clear(pendingAttrConns)
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		table.clear(trackedModels)
		currentTarget = nil
		equippedBlade = nil
		reticleGui:Destroy()
	end

	return self
end

return FreeFlowTargetClient
