--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RagdollConfig = require(Shared:WaitForChild("RagdollConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local CraterTravelConfig = require(SurvivalShared:WaitForChild("CraterTravelConfig"))
local JakartaTerrainData = require(SurvivalShared:WaitForChild("JakartaTerrainData"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type WaitState = { Character: Model, Anchor: Vector3, StartedAt: number }

local ATTR = SurvivalTypes.Attributes
local STATE_ATTR = CraterTravelConfig.StateAttribute
local AT_ATTR = CraterTravelConfig.StartedAtAttribute
local PORTAL_COLOR = Color3.fromRGB(64, 214, 255)
local TICK_SEC = 0.1

local CraterPortalService = {}

local started = false
local portalPos = Vector3.zero
local waiting: { [Player]: WaitState } = {}
local travelling: { [Player]: boolean } = {}
local carryWarnedAt: { [Player]: number } = {}

local function groundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 600.0, z), Vector3.new(0, -1200.0, 0), params)
	return if hit then hit.Position.Y else 0.0
end

local function setState(character: Model, state: string?, startedAt: number?)
	character:SetAttribute(AT_ATTR, startedAt)
	character:SetAttribute(STATE_ATTR, state)
end

local function canTravel(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return false
	end
	local downed = character:GetAttribute(ATTR.DownedState)
	if typeof(downed) == "string" and downed ~= "" and downed ~= "None" then
		return false
	end
	local mode = character:GetAttribute(RagdollConfig.ModeAttributeName)
	return typeof(mode) ~= "string" or mode == "ActiveWalk"
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function isInPortal(position: Vector3): boolean
	local offset = position - portalPos
	return Vector2.new(offset.X, offset.Z).Magnitude <= CraterTravelConfig.PortalRadius and math.abs(offset.Y) <= 8.0
end

local function findDestination(): (Vector3, Vector3)
	for _, stop in JakartaTerrainData.ConvoyStops do
		if stop.Id == CraterTravelConfig.DestinationStopId then
			return stop.Position, stop.LookAt
		end
	end
	error("[CraterPortalService] Unknown destination stop " .. CraterTravelConfig.DestinationStopId)
end

local function travel(player: Player, character: Model)
	travelling[player] = true
	local stopPos, lookAt = findDestination()
	setState(character, "Out", Workspace:GetServerTimeNow())

	-- The scan hides the streaming wait, so the player never drops through terrain that has not loaded
	local streamed = false
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(stopPos, 4.0)
		end)
		streamed = true
	end)
	local minEnd = os.clock() + CraterTravelConfig.ScanOutSec + 0.15
	local maxEnd = minEnd + 4.0
	while os.clock() < minEnd or (not streamed and os.clock() < maxEnd) do
		task.wait()
		if not character.Parent or not canTravel(character) then
			break
		end
	end

	local root = rootOf(character)
	if root and character.Parent and player.Character == character and canTravel(character) then
		local dest = Vector3.new(stopPos.X, groundY(stopPos.X, stopPos.Z) + 3.2, stopPos.Z)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		character:PivotTo(CFrame.lookAt(dest, Vector3.new(lookAt.X, dest.Y, lookAt.Z)))
		setState(character, "In", Workspace:GetServerTimeNow())
		task.wait(CraterTravelConfig.ScanInSec + 0.1)
	end
	if character.Parent then
		setState(character, nil, nil)
	end
	travelling[player] = nil
end

local function stopWaiting(player: Player)
	local entry = waiting[player]
	if entry then
		waiting[player] = nil
		if entry.Character.Parent then
			setState(entry.Character, nil, nil)
		end
	end
end

local function step(player: Player, remotes: SurvivalRemoteBundle)
	if travelling[player] then
		return
	end
	local character = player.Character
	local root = if character then rootOf(character) else nil
	if not character or not root or not isInPortal(root.Position) or not canTravel(character) then
		stopWaiting(player)
		return
	end
	if character:GetAttribute(ATTR.IsCarrying) == true then
		stopWaiting(player)
		if os.clock() - (carryWarnedAt[player] or -math.huge) > 6.0 then
			carryWarnedAt[player] = os.clock()
			remotes.SurvivalToast:FireClient(player, "Danger", "Drop the body you carry to use the portal.")
		end
		return
	end

	local now = Workspace:GetServerTimeNow()
	local entry = waiting[player]
	if not entry or entry.Character ~= character or (root.Position - entry.Anchor).Magnitude > CraterTravelConfig.StillToleranceStuds then
		waiting[player] = { Character = character, Anchor = root.Position, StartedAt = now }
		setState(character, "Waiting", now)
		return
	end
	if now - entry.StartedAt >= CraterTravelConfig.HoldSec then
		waiting[player] = nil
		task.spawn(travel, player, character)
	end
end

local function buildPortal()
	local xz = CraterTravelConfig.PortalXZ
	local radius = CraterTravelConfig.PortalRadius
	portalPos = Vector3.new(xz.X, groundY(xz.X, xz.Y), xz.Y)

	local model = Instance.new("Model")
	model.Name = "CraterPortal"

	local disc = Instance.new("Part")
	disc.Name = "PortalDisc"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.12, radius * 2, radius * 2)
	disc.CFrame = CFrame.new(portalPos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
	disc.Color = PORTAL_COLOR
	disc.Material = Enum.Material.Neon
	disc.Transparency = 0.82
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Parent = model
	model.PrimaryPart = disc

	local anchor = Instance.new("Part")
	anchor.Name = "PortalAnchor"
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(portalPos)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = model

	-- Vertical beams fade upward along their length, which a plain cylinder part cannot do
	local segments = 32
	local width = 2 * radius * math.tan(math.pi / segments) * 1.02
	local function addWall(height: number, transparency: number)
		for i = 1, segments do
			local spin = CFrame.Angles(0, (i / segments) * math.pi * 2, 0) * CFrame.new(0, 0.1, radius)
			-- X points up the beam. A beam spreads its width along Y, so Y has to follow the circle edge
			local up = spin * CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis, -Vector3.zAxis)
			local a0 = Instance.new("Attachment")
			a0.CFrame = up
			a0.Parent = anchor
			local a1 = Instance.new("Attachment")
			a1.CFrame = up + Vector3.new(0, height, 0)
			a1.Parent = anchor
			local beam = Instance.new("Beam")
			beam.Attachment0 = a0
			beam.Attachment1 = a1
			beam.FaceCamera = false
			beam.Segments = 1
			beam.Width0 = width
			beam.Width1 = width
			beam.Color = ColorSequence.new(PORTAL_COLOR)
			beam.LightEmission = 0.8
			beam.LightInfluence = 0
			beam.Transparency = NumberSequence.new(transparency, 1)
			beam.Parent = anchor
		end
	end
	addWall(3.6, 0.35)
	addWall(0.5, 0.0)

	local light = Instance.new("PointLight")
	light.Color = PORTAL_COLOR
	light.Range = 16
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = anchor

	local sign = Instance.new("BillboardGui")
	sign.Name = "PortalLabel"
	sign.Size = UDim2.fromOffset(200, 28)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 6.5, 0)
	sign.MaxDistance = 140
	sign.LightInfluence = 0
	sign.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold)
	label.TextSize = 18
	label.TextColor3 = Color3.fromRGB(240, 248, 252)
	label.TextStrokeTransparency = 0.4
	label.Text = "Leave the crater"
	label.Parent = sign

	model.Parent = Workspace
end

-- Call after the crater trail is carved, because that step also levels the portal pad
function CraterPortalService.Start(remotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	buildPortal()
	Players.PlayerRemoving:Connect(function(player: Player)
		waiting[player] = nil
		travelling[player] = nil
		carryWarnedAt[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK_SEC)
			for _, player in Players:GetPlayers() do
				step(player, remotes)
			end
		end
	end)
end

return CraterPortalService
