--!strict

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActiveRagdollController = require(Shared:WaitForChild("ActiveRagdollController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalTypes = require(Shared:WaitForChild("survival"):WaitForChild("SurvivalTypes"))

local LimbHealthService = require(script.Parent:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(script.Parent:WaitForChild("RagdollRigSetup"))

local ATTR = SurvivalTypes.Attributes
local WOUNDED_GROAN_LINES: { string } = table.freeze({ "Ugh...", "Argh...", "Nngh...", "Sakit..." })

export type InitializeNpcCallback = (npcModel: Model) -> ()

type WanderPhase = "IdlePause" | "ComputingPath" | "Walking"

local NPC_WALK_SPEED = 8.5
local WANDER_MIN_RADIUS = 10.0
local WANDER_MAX_RADIUS = 38.0
local IDLE_PAUSE_MIN = 1.2
local IDLE_PAUSE_MAX = 2.8
local WAYPOINT_REACH_DIST = 3.0
local RESPAWN_AFTER_DEATH_DELAY = 4.0

local NpcWanderService = {}

local started = false
local isSpawning = false
local activeNpc: Model? = nil
local cleanupFn: (() -> ())? = nil

local function stripCharacterRuntimeArtifacts(model: Model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("NoCollisionConstraint") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc:SetAttribute("LimbHealth", nil)
			desc:SetAttribute("LimbMaxHealth", nil)
			desc:SetAttribute("LimbStatus", nil)
			desc:SetAttribute("LimbJointName", nil)
			desc.Anchored = false
		elseif desc:IsA("AnimationConstraint") then
			desc.IsKinematic = true
			desc.Transform = CFrame.identity
			desc.Enabled = true
		end
	end

	model:SetAttribute("LimbHealthTracked", nil)
	model:SetAttribute(RagdollConfig.SessionAttributeName, nil)
	model:SetAttribute(RagdollConfig.ModeAttributeName, nil)
	model:SetAttribute(RagdollConfig.SimulatedLimpAttributeName, nil)
	model:SetAttribute(RagdollConfig.PhysicalWeightsAttributeName, nil)
	model:SetAttribute("IsInjuryNPC", nil)
end

local function hasAnimationConstraintRig(model: Model): boolean
	local lowerTorso = model:FindFirstChild("LowerTorso")
	if not lowerTorso then
		return false
	end
	local root = lowerTorso:FindFirstChild("Root")
	return root ~= nil and root:IsA("AnimationConstraint")
end

local function buildR15NpcFromPlayer(player: Player, sourceChar: Model): Model?
	local sourceHumanoid = sourceChar:FindFirstChildOfClass("Humanoid")
	if not sourceHumanoid then
		return nil
	end

	local appliedDesc: HumanoidDescription? = nil
	local okApplied, resApplied = pcall(function()
		return sourceHumanoid:GetAppliedDescription()
	end)
	if okApplied and resApplied then
		appliedDesc = resApplied
	elseif player.UserId > 0 then
		local okUserDesc, resUserDesc = pcall(function()
			return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
		end)
		if okUserDesc and resUserDesc then
			appliedDesc = resUserDesc
		end
	end

	local npcModel: Model? = nil
	local desc = appliedDesc or Instance.new("HumanoidDescription")
	local okBuild, builtModel = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	end)
	if okBuild and builtModel and hasAnimationConstraintRig(builtModel) then
		npcModel = builtModel
	else
		if builtModel then
			builtModel:Destroy()
		end
		-- Fallback when CreateHumanoidModelFromDescriptionAsync omits AvatarJointUpgrade constraints
		if hasAnimationConstraintRig(sourceChar) then
			local prevArchivable = sourceChar.Archivable
			sourceChar.Archivable = true
			local cloned = sourceChar:Clone()
			sourceChar.Archivable = prevArchivable
			if cloned then
				stripCharacterRuntimeArtifacts(cloned)
				npcModel = cloned
			end
		end
	end

	if not npcModel then
		return nil
	end

	stripCharacterRuntimeArtifacts(npcModel)
	npcModel.Name = player.Name .. " (NPC)"
	npcModel:SetAttribute("IsInjuryNPC", true)

	local npcHumanoid = npcModel:FindFirstChildOfClass("Humanoid")
	if npcHumanoid then
		npcHumanoid.MaxHealth = 100
		npcHumanoid.Health = 100
		npcHumanoid.WalkSpeed = NPC_WALK_SPEED
		npcHumanoid.AutoRotate = true
		npcHumanoid.BreakJointsOnDeath = false
		npcHumanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	end

	return npcModel
end

local function computeGroundedSpawnCFrame(sourceChar: Model, npcModel: Model): CFrame
	local sourceRoot = sourceChar:FindFirstChild("HumanoidRootPart")
	local npcHumanoid = npcModel:FindFirstChildOfClass("Humanoid")
	local npcRoot = npcModel:FindFirstChild("HumanoidRootPart")

	local hipHeight = if npcHumanoid then math.max(npcHumanoid.HipHeight, 1.5) else 2.0
	local rootHalfY = if npcRoot and npcRoot:IsA("BasePart") then npcRoot.Size.Y * 0.5 else 1.0
	local standingOffsetY = hipHeight + rootHalfY + 0.15

	if not sourceRoot or not sourceRoot:IsA("BasePart") then
		return CFrame.new(0, 6, 0)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { sourceChar, npcModel }
	rayParams.IgnoreWater = true

	local baseCF = sourceRoot.CFrame
	local candidateOffsets = {
		Vector3.new(9, 0, -4),
		Vector3.new(-9, 0, -4),
		Vector3.new(0, 0, -10),
		Vector3.new(10, 0, 5),
	}

	for _, localOffset in candidateOffsets do
		local worldCandidate = baseCF:PointToWorldSpace(localOffset)
		local hit = Workspace:Raycast(worldCandidate + Vector3.new(0, 12, 0), Vector3.new(0, -36, 0), rayParams)
		if hit then
			local spawnPos = hit.Position + Vector3.new(0, standingOffsetY, 0)
			local lookTarget = Vector3.new(baseCF.Position.X, spawnPos.Y, baseCF.Position.Z)
			if (lookTarget - spawnPos).Magnitude > 0.5 then
				return CFrame.lookAt(spawnPos, lookTarget)
			end
			return CFrame.new(spawnPos)
		end
	end

	return baseCF * CFrame.new(9, 1, -4)
end

local function buildEnvironmentFilter(npcModel: Model): { Instance }
	local exclude: { Instance } = { npcModel }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	return exclude
end

local function attachWanderRuntime(npcModel: Model, onRespawnRequested: () -> ())
	if cleanupFn then
		cleanupFn()
		cleanupFn = nil
	end

	local destroyed = false
	local connections: { RBXScriptConnection } = {}
	local npcHumanoid = npcModel:FindFirstChildOfClass("Humanoid")
	local npcRoot = npcModel:FindFirstChild("HumanoidRootPart")
	if not npcHumanoid or not npcRoot or not npcRoot:IsA("BasePart") then
		return
	end

	-- Keep authoritative physics on server so nearby players never steal ownership
	pcall(function()
		(npcRoot :: BasePart):SetNetworkOwner(nil)
	end)

	local controller = ActiveRagdollController.new(npcModel, "ServerNPC")
	if not controller:Initialize() then
		controller:Destroy()
		return
	end

	controller:SetAutoModeCallback(function(mode: RagdollConfig.RagdollMode)
		if not destroyed and npcModel.Parent then
			RagdollRigSetup.SetCharacterMode(npcModel, mode)
		end
	end)

	table.insert(
		connections,
		npcModel:GetAttributeChangedSignal(RagdollConfig.ModeAttributeName):Connect(function()
			if destroyed then
				return
			end
			local modeAttr = npcModel:GetAttribute(RagdollConfig.ModeAttributeName)
			if RagdollRigSetup.IsValidMode(modeAttr) then
				local typedMode = modeAttr :: RagdollConfig.RagdollMode
				if controller:GetMode() ~= typedMode then
					controller:SetMode(typedMode)
				end
			end
		end)
	)

	local homePos = (npcRoot :: BasePart).Position
	local phase: WanderPhase = "IdlePause"
	local nextDecisionAt = os.clock() + 0.9
	local waypoints: { Vector3 } = {}
	local waypointIndex = 1
	local pathGen = 0
	local goalDeadline = 0.0
	local lastMoveToRefreshAt = 0.0
	local lastProgressCheckAt = os.clock()
	local lastProgressPos = homePos
	local wasPainOrTreatmentPaused = false
	local nextGroanAt = 0.0
	local hideGroanAt = 0.0

	-- Subtle diegetic 3D wounded groan whisper above NPC head when shot/injured
	local groanBb: BillboardGui? = nil
	local groanLabel: TextLabel? = nil
	local headInst = npcModel:FindFirstChild("Head")
	if headInst and headInst:IsA("BasePart") then
		local bb = Instance.new("BillboardGui")
		bb.Name = "NpcWoundedGroan"
		bb.Size = UDim2.fromOffset(110, 26)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 1.45, 0)
		bb.AlwaysOnTop = false
		bb.LightInfluence = 0
		bb.MaxDistance = 32
		bb.Enabled = false
		bb.Adornee = headInst
		bb.Parent = headInst

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Text"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(24, 16, 18)
		lbl.BackgroundTransparency = 0.28
		lbl.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular)
		lbl.TextSize = 12
		lbl.TextColor3 = Color3.fromRGB(255, 206, 198)
		lbl.Text = "Ugh..."
		lbl.Parent = bb
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = lbl
		groanBb = bb
		groanLabel = lbl
	end

	local function showGroan(line: string, durSec: number)
		if groanBb and groanLabel then
			groanLabel.Text = line
			groanBb.Enabled = true
			hideGroanAt = os.clock() + durSec
		end
	end
	local wasCatchStepping = false
	local wasRagdollPaused = false

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true

	local function enterIdlePause(minWait: number?, maxWait: number?)
		phase = "IdlePause"
		table.clear(waypoints)
		waypointIndex = 1
		local lo = minWait or IDLE_PAUSE_MIN
		local hi = maxWait or IDLE_PAUSE_MAX
		nextDecisionAt = os.clock() + lo + math.random() * math.max(0.1, hi - lo)
		if npcHumanoid.Health > 0 and not controller:GetIsCatchStepping() then
			npcHumanoid:Move(Vector3.zero, false)
		end
	end

	local function beginWalkingWaypoints(points: { Vector3 })
		waypoints = points
		waypointIndex = 1
		phase = "Walking"
		local now = os.clock()
		lastProgressCheckAt = now
		lastProgressPos = (npcRoot :: BasePart).Position
		lastMoveToRefreshAt = now
		goalDeadline = now + (if controller:GetIsCrawling() then 34.0 else 22.0)
		if npcHumanoid.Health > 0 then
			npcHumanoid:MoveTo(waypoints[1])
		end
	end

	local function tryPickWanderDestination()
		local currentPos = (npcRoot :: BasePart).Position
		-- Gently re-center wander anchor if NPC drifted very far from origin
		if (currentPos - homePos).Magnitude > WANDER_MAX_RADIUS * 1.45 then
			homePos = currentPos
		end

		rayParams.FilterDescendantsInstances = buildEnvironmentFilter(npcModel)

		for _ = 1, 6 do
			local angle = math.random() * math.pi * 2.0
			local dist = WANDER_MIN_RADIUS + math.random() * (WANDER_MAX_RADIUS - WANDER_MIN_RADIUS)
			local probeXZ = Vector3.new(
				homePos.X + math.cos(angle) * dist,
				currentPos.Y + 14.0,
				homePos.Z + math.sin(angle) * dist
			)

			local groundHit = Workspace:Raycast(probeXZ, Vector3.new(0, -40.0, 0), rayParams)
			if groundHit and math.abs(groundHit.Position.Y - currentPos.Y) <= 10.0 and groundHit.Normal.Y >= 0.72 then
				local targetPos = groundHit.Position
				local waistOrigin = currentPos + Vector3.new(0, 0.5, 0)
				local toTarget = Vector3.new(targetPos.X - currentPos.X, 0, targetPos.Z - currentPos.Z)
				local targetDist = toTarget.Magnitude

				if targetDist >= 6.0 then
					local clearHit = Workspace:Raycast(waistOrigin, toTarget.Unit * math.max(targetDist - 1.5, 1.0), rayParams)
					if not clearHit then
						beginWalkingWaypoints({ targetPos })
						return
					end

					-- Fallback to PathfindingService when direct line of sight hits an obstacle
					phase = "ComputingPath"
					pathGen += 1
					local myGen = pathGen
					local canJump = (not controller:GetIsCrawling()) and (select(1, controller:GetLimpState()) == "None")
					task.spawn(function()
						local path = PathfindingService:CreatePath({
							AgentRadius = 2.2,
							AgentHeight = 5.5,
							AgentCanJump = canJump,
						})
						local okCompute = pcall(function()
							path:ComputeAsync(currentPos, targetPos)
						end)
						if destroyed or myGen ~= pathGen or phase ~= "ComputingPath" then
							return
						end

						if okCompute and path.Status == Enum.PathStatus.Success then
							local rawWaypoints = path:GetWaypoints()
							local filtered: { Vector3 } = {}
							for i = 2, #rawWaypoints do
								table.insert(filtered, rawWaypoints[i].Position)
							end
							if #filtered > 0 then
								beginWalkingWaypoints(filtered)
								return
							end
						end

						enterIdlePause(0.4, 0.9)
					end)
					return
				end
			end
		end

		enterIdlePause(0.6, 1.2)
	end

	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			if destroyed or not npcModel.Parent or npcHumanoid.Health <= 0 then
				return
			end

			local now = os.clock()
			local nowServer = Workspace:GetServerTimeNow()
			local rootPart = npcRoot :: BasePart

			if groanBb and groanBb.Enabled and now >= hideGroanAt then
				groanBb.Enabled = false
			end

			local treatedAttr = npcModel:GetAttribute(ATTR.BeingTreatedBy)
			local beingTreated = typeof(treatedAttr) == "string" and treatedAttr ~= ""
			local painAttr = npcModel:GetAttribute(ATTR.PainStumbleUntil)
			local inPainStumble = typeof(painAttr) == "number" and nowServer < painAttr

			local internalState = controller:GetInternalState()
			local isCrawling = controller:GetIsCrawling()
			local limpSide = select(1, controller:GetLimpState())
			local isAgonyOrDying = npcModel:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				or npcModel:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
			local isHealthyWalk = (internalState == "ActiveWalk") and (not isCrawling) and (limpSide == "None") and (not isAgonyOrDying)

			-- Stay still while being treated or clutching gunshot pain without calling MoveTo(self), which spins on knockback.
			if beingTreated or inPainStumble then
				if beingTreated or not controller:GetIsCatchStepping() then
					npcHumanoid:Move(Vector3.zero, false)
					npcHumanoid.WalkSpeed = 0.0
				end
				if inPainStumble and not wasPainOrTreatmentPaused then
					showGroan("Argh!", 1.05)
				end
				wasPainOrTreatmentPaused = true
				lastProgressCheckAt = now
				lastProgressPos = rootPart.Position
				return
			elseif wasPainOrTreatmentPaused then
				wasPainOrTreatmentPaused = false
				enterIdlePause(0.35, 0.70)
			end

			if
				internalState == "FullRagdoll"
				or internalState == "Recovering"
				or isAgonyOrDying
			then
				wasRagdollPaused = true
				lastProgressCheckAt = now
				lastProgressPos = rootPart.Position
				return
			elseif wasRagdollPaused then
				wasRagdollPaused = false
				-- Brief steady breath on feet after standing up before resuming wander path
				enterIdlePause(0.55, 0.95)
				return
			end

			if isHealthyWalk then
				local vitRatio = math.clamp(LimbHealthService.GetVitality(npcModel) / math.max(LimbConfig.MaxVitality, 1.0), 0.0, 1.0)
				local isWounded = vitRatio < 0.96 or npcModel:GetAttribute(LimbConfig.IsBleedingAttribute) == true
				if isWounded then
					local woundedSpeed = math.clamp(NPC_WALK_SPEED * (0.38 + 0.50 * vitRatio), 3.6, 7.2)
					npcHumanoid.WalkSpeed = woundedSpeed
					if now >= nextGroanAt then
						nextGroanAt = now + 3.2 + math.random() * 2.0
						showGroan(WOUNDED_GROAN_LINES[math.random(1, #WOUNDED_GROAN_LINES)], 1.25)
					end
				elseif math.abs(npcHumanoid.WalkSpeed - NPC_WALK_SPEED) > 0.1 then
					npcHumanoid.WalkSpeed = NPC_WALK_SPEED
				end
			end

			if controller:GetIsCatchStepping() then
				wasCatchStepping = true
				lastProgressCheckAt = now
				return
			elseif wasCatchStepping then
				wasCatchStepping = false
				if phase == "Walking" and waypoints[waypointIndex] then
					npcHumanoid:MoveTo(waypoints[waypointIndex])
				end
			end

			if phase == "IdlePause" then
				if now >= nextDecisionAt then
					tryPickWanderDestination()
				end
			elseif phase == "Walking" then
				local targetPoint = waypoints[waypointIndex]
				if not targetPoint then
					enterIdlePause()
					return
				end

				local posXZ = Vector3.new(rootPart.Position.X, 0, rootPart.Position.Z)
				local goalXZ = Vector3.new(targetPoint.X, 0, targetPoint.Z)
				if (posXZ - goalXZ).Magnitude <= WAYPOINT_REACH_DIST then
					waypointIndex += 1
					if waypointIndex > #waypoints then
						enterIdlePause()
					else
						lastMoveToRefreshAt = now
						npcHumanoid:MoveTo(waypoints[waypointIndex])
					end
					return
				end

				-- Re-issue MoveTo before Roblox's internal 8s MoveTo timeout cancels long slow limp/crawl walks
				if (now - lastMoveToRefreshAt) >= 4.0 then
					lastMoveToRefreshAt = now
					npcHumanoid:MoveTo(targetPoint)
				end

				local progressWindow = if isCrawling then 3.2 else 1.8
				local minStepDist = if isCrawling then 0.35 else 0.9
				if now >= goalDeadline then
					enterIdlePause(0.8, 1.5)
				elseif (now - lastProgressCheckAt) >= progressWindow then
					local moved = (rootPart.Position - lastProgressPos).Magnitude
					lastProgressCheckAt = now
					lastProgressPos = rootPart.Position
					if moved < minStepDist then
						enterIdlePause(0.7, 1.4)
					end
				end
			end
		end)
	)

	local function destroyRuntime(scheduleRespawn: boolean)
		if destroyed then
			return
		end
		destroyed = true
		pathGen += 1

		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)

		controller:Destroy()

		if activeNpc == npcModel then
			activeNpc = nil
		end

		if scheduleRespawn then
			task.delay(RESPAWN_AFTER_DEATH_DELAY, function()
				if npcModel.Parent then
					npcModel:Destroy()
				end
				onRespawnRequested()
			end)
		end
	end

	local deathRespawnQueued = false
	local function scheduleDeadRespawn()
		if destroyed or deathRespawnQueued then
			return
		end
		deathRespawnQueued = true
		-- Keep Physics FullRagdoll alive naturally on the floor until respawn, then clean up
		task.delay(RESPAWN_AFTER_DEATH_DELAY, function()
			destroyRuntime(false)
			if npcModel.Parent then
				npcModel:Destroy()
			end
			onRespawnRequested()
		end)
	end

	table.insert(
		connections,
		npcModel:GetAttributeChangedSignal(LimbConfig.IsDeadAttribute):Connect(function()
			if npcModel:GetAttribute(LimbConfig.IsDeadAttribute) == true then
				scheduleDeadRespawn()
			end
		end)
	)

	table.insert(
		connections,
		npcHumanoid.Died:Connect(function()
			if not deathRespawnQueued then
				destroyRuntime(true)
			end
		end)
	)

	table.insert(
		connections,
		npcModel.Destroying:Connect(function()
			destroyRuntime(false)
		end)
	)

	cleanupFn = function()
		destroyRuntime(false)
	end
end

function NpcWanderService.SpawnForPlayer(player: Player, sourceChar: Model, onInitializeCharacter: InitializeNpcCallback)
	if isSpawning or (activeNpc and activeNpc.Parent) then
		return
	end
	isSpawning = true

	-- Wait briefly for avatar accessories and clothes to finish loading before cloning
	sourceChar:WaitForChild("HumanoidRootPart", 5.0)
	if not player:HasAppearanceLoaded() then
		local deadline = os.clock() + 5.0
		while not player:HasAppearanceLoaded() and os.clock() < deadline and sourceChar.Parent do
			task.wait(0.1)
		end
	end

	if not player.Parent or not sourceChar.Parent then
		isSpawning = false
		return
	end

	local npcModel = buildR15NpcFromPlayer(player, sourceChar)
	if not npcModel then
		isSpawning = false
		warn("[NpcWanderService] Failed to build R15 NPC clone from player " .. player.Name)
		return
	end

	local spawnCF = computeGroundedSpawnCFrame(sourceChar, npcModel)
	npcModel:PivotTo(spawnCF)
	npcModel.Parent = Workspace
	activeNpc = npcModel
	isSpawning = false

	onInitializeCharacter(npcModel)

	attachWanderRuntime(npcModel, function()
		local livePlayer = if player.Parent then player else Players:GetPlayers()[1]
		if livePlayer and livePlayer.Character and livePlayer.Character.Parent then
			NpcWanderService.SpawnForPlayer(livePlayer, livePlayer.Character, onInitializeCharacter)
		end
	end)

	print(string.format("[NpcWanderService] Spawned wandering R15 NPC '%s' at 100%% HP.", npcModel.Name))
end

function NpcWanderService.BindFirstPlayer(onInitializeCharacter: InitializeNpcCallback)
	if started then
		return
	end
	started = true

	local function handlePlayer(player: Player)
		if activeNpc and activeNpc.Parent then
			return
		end

		if player.Character then
			task.spawn(NpcWanderService.SpawnForPlayer, player, player.Character, onInitializeCharacter)
		end

		player.CharacterAdded:Connect(function(char: Model)
			if not activeNpc or not activeNpc.Parent then
				task.spawn(NpcWanderService.SpawnForPlayer, player, char, onInitializeCharacter)
			end
		end)
	end

	for _, player in Players:GetPlayers() do
		handlePlayer(player)
	end
	Players.PlayerAdded:Connect(handlePlayer)
end

return NpcWanderService
