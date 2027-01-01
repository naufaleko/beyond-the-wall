--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))
local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local PartyService = require(script.Parent:WaitForChild("PartyService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type TrackState = {
	Target: Player,
	NextRefreshAt: number,
}

local ATTR = SurvivalTypes.Attributes
local BOARD_USE_RANGE_STUDS = 26.0

local OutlawService = {}

local started = false
local remotesRef: SurvivalRemoteBundle? = nil
local trackRemote: RemoteEvent? = nil
local tracks: { [Player]: TrackState } = {}
local boardPosByPlayer: { [Player]: Vector3 } = {}
local lastRequestAt: { [Player]: number } = {}
local lastShelterAlertAt: { [Player]: number } = {}
local lastTrackNoticeAt: { [Player]: number } = {}

local function toast(player: Player, category: string, message: string)
	if remotesRef and player.Parent then
		remotesRef.SurvivalToast:FireClient(player, category, message)
	end
end

local function getRootPosition(player: Player): Vector3?
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return if hrp and hrp:IsA("BasePart") then hrp.Position else nil
end

local function getBounty(player: Player): number
	local raw = player:GetAttribute(ATTR.BountyGold)
	return if typeof(raw) == "number" then math.floor(raw) else 0
end

local function sendTrack(player: Player, ...: any)
	if trackRemote and player.Parent then
		trackRemote:FireClient(player, ...)
	end
end

local function stopTracking(hunter: Player, message: string?)
	if not tracks[hunter] then
		return
	end
	tracks[hunter] = nil
	sendTrack(hunter, "Clear")
	if message then
		toast(hunter, "Info", message)
	end
end

local function sendArea(hunter: Player, state: TrackState)
	local pos = getRootPosition(state.Target)
	if not pos then
		return
	end
	-- The true position is always inside the circle but never reliably at its centre
	local radius = CrimeConfig.OutlawTrackAreaRadiusStuds
	local angle = math.random() * math.pi * 2.0
	local offset = math.sqrt(math.random()) * radius * 0.85
	state.NextRefreshAt = os.clock() + CrimeConfig.OutlawTrackRefreshSec
	sendTrack(hunter, "Area", {
		UserId = state.Target.UserId,
		PlayerName = state.Target.DisplayName,
		X = pos.X + math.cos(angle) * offset,
		Z = pos.Z + math.sin(angle) * offset,
		Radius = radius,
	})
end

local function startTracking(hunter: Player, target: Player)
	if ZoneService.IsOutlaw(hunter) then
		toast(hunter, "Info", "Outlaws cannot track bounties.")
		return
	end
	if target == hunter or not ZoneService.IsOutlaw(target) or PartyService.ArePlayersInSameParty(hunter, target) then
		toast(hunter, "Info", "You cannot track that player.")
		return
	end
	local current = tracks[hunter]
	if current and current.Target == target then
		return
	end

	local state: TrackState = { Target = target, NextRefreshAt = 0.0 }
	tracks[hunter] = state
	sendArea(hunter, state)
	toast(
		hunter,
		"Info",
		string.format(
			"Tracking %s. The map area updates every %d seconds.",
			target.DisplayName,
			CrimeConfig.OutlawTrackRefreshSec
		)
	)

	local now = os.clock()
	if now - (lastTrackNoticeAt[target] or -math.huge) >= CrimeConfig.OutlawTrackNoticeCooldownSec then
		lastTrackNoticeAt[target] = now
		toast(target, "Danger", "A bounty hunter is tracking you and can see your approximate area.")
	end
end

function OutlawService.OpenBoard(player: Player, boardPos: Vector3)
	if ZoneService.IsOutlaw(player) then
		toast(player, "Danger", string.format("You are an Outlaw. The bounty on you is %d Gold.", getBounty(player)))
		return
	end
	local entries = {}
	for _, bounty in BountyCrimeService.GetActiveBounties() do
		local target = Players:GetPlayerByUserId(bounty.UserId)
		if target and target ~= player and not PartyService.ArePlayersInSameParty(player, target) then
			table.insert(entries, bounty)
		end
	end
	if #entries == 0 then
		toast(player, "Info", "There are no Outlaws to track right now.")
		return
	end
	boardPosByPlayer[player] = boardPos
	local current = tracks[player]
	sendTrack(player, "Board", entries, if current then current.Target.UserId else 0, boardPos)
end

local function handleRequest(player: Player, rawCommand: unknown, rawUserId: unknown)
	local now = os.clock()
	if now - (lastRequestAt[player] or 0.0) < 0.25 then
		return
	end
	lastRequestAt[player] = now

	if rawCommand == "Stop" then
		stopTracking(player, "Tracking stopped.")
		return
	end
	if rawCommand ~= "Track" or typeof(rawUserId) ~= "number" then
		return
	end
	local boardPos = boardPosByPlayer[player]
	local pos = getRootPosition(player)
	if not boardPos or not pos or (pos - boardPos).Magnitude > BOARD_USE_RANGE_STUDS then
		toast(player, "Info", "Move closer to the bounty board.")
		return
	end
	local target = Players:GetPlayerByUserId(rawUserId)
	if target then
		startTracking(player, target)
	end
end

local function stepTracks()
	local now = os.clock()
	for hunter, state in tracks do
		if not state.Target.Parent then
			stopTracking(hunter, "Your target left the game. Tracking stopped.")
		elseif not ZoneService.IsOutlaw(state.Target) then
			stopTracking(hunter, string.format("%s is no longer an Outlaw. Tracking stopped.", state.Target.DisplayName))
		elseif ZoneService.IsOutlaw(hunter) then
			stopTracking(hunter, "You are now an Outlaw. Tracking stopped.")
		elseif now >= state.NextRefreshAt then
			sendArea(hunter, state)
		end
	end
end

local function alertShelter(outlaw: Player)
	local now = os.clock()
	if now - (lastShelterAlertAt[outlaw] or -math.huge) < CrimeConfig.OutlawShelterAlertCooldownSec then
		return
	end
	lastShelterAlertAt[outlaw] = now
	toast(outlaw, "Danger", "You are an Outlaw. Players can attack you in Safe Shelter.")
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if player ~= outlaw and char and ZoneService.IsInSafeShelter(char) then
			toast(
				player,
				"Danger",
				string.format("Outlaw %s entered Safe Shelter. Bounty: %d Gold.", outlaw.DisplayName, getBounty(outlaw))
			)
		end
	end
end

local function getCampCFrame(): CFrame
	local base = CrimeConfig.OutlawRespawnPosition
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(base + Vector3.new(0, 60.0, 0), Vector3.new(0, -200.0, 0), params)
	return CFrame.new(base.X, (if hit then hit.Position.Y else base.Y) + 3.4, base.Z)
end

-- A camp SpawnLocation is not an option: disabled ones are ignored and enabled ones also catch lawful players
local function moveToCamp(player: Player, character: Model)
	lastShelterAlertAt[player] = os.clock()
	local campCF = getCampCFrame()
	local deadline = os.clock() + 5.0
	local settledAt: number? = nil
	while character.Parent and player.Character == character and os.clock() < deadline do
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and character:IsDescendantOf(Workspace) then
			-- The engine can still place the character at the default spawn a few frames after CharacterAdded
			if (root.Position - campCF.Position).Magnitude > 40.0 then
				character:PivotTo(campCF)
				root.AssemblyLinearVelocity = Vector3.zero
				settledAt = os.clock()
			elseif not settledAt then
				settledAt = os.clock()
			elseif os.clock() - settledAt > 0.5 then
				return
			end
		end
		RunService.Heartbeat:Wait()
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		if ZoneService.IsOutlaw(player) then
			moveToCamp(player, character)
		end
	end)
end

function OutlawService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes

	local remote = Instance.new("RemoteEvent")
	remote.Name = CrimeConfig.OutlawTrackRemoteName
	remote.Parent = survivalRemotes.Folder
	remote.OnServerEvent:Connect(handleRequest)
	trackRemote = remote

	ZoneService.OnZoneChanged(function(character: Model, newZoneId: string)
		local player = Players:GetPlayerFromCharacter(character)
		if player and newZoneId == "SafeShelter" and ZoneService.IsOutlaw(player) then
			alertShelter(player)
		end
	end)

	-- The camp is far from most fights, so load it during the death delay instead of after the respawn
	LimbHealthService.RegisterDeathObserver(function(character: Model)
		local player = Players:GetPlayerFromCharacter(character)
		if player and ZoneService.IsOutlaw(player) then
			task.spawn(function()
				pcall(function()
					player:RequestStreamAroundAsync(CrimeConfig.OutlawRespawnPosition, 4)
				end)
			end)
		end
	end)

	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(watchPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		tracks[player] = nil
		boardPosByPlayer[player] = nil
		lastRequestAt[player] = nil
		lastShelterAlertAt[player] = nil
		lastTrackNoticeAt[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(1.0)
			stepTracks()
		end
	end)
end

return OutlawService
