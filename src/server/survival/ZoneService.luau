--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local TutorialConfig = require(SurvivalShared:WaitForChild("TutorialConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local LimbHealthService = require(script.Parent.Parent:WaitForChild("LimbHealthService"))

type ZoneId = SurvivalTypes.ZoneId
type ZoneDefinition = SurvivalTypes.ZoneDefinition
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

type ZoneInfoPayload = {
	Id: ZoneId,
	DisplayName: string,
	ShortLabel: string,
	DangerRing: number,
	PvpEnabled: boolean,
	BadgeColor: Color3,
}

export type ZoneChangedListener = (character: Model, newZoneId: ZoneId, previousZoneId: ZoneId?) -> ()

local ATTR = SurvivalTypes.Attributes
local SHELTER_HEAL_TICK_SEC = 1.0
local SHELTER_HEAL_COMBAT_PAUSE_SEC = 10.0
local NPC_RESCAN_SEC = 2.0

export type DuelRingVolume = {
	Id: string,
	CFrame: CFrame,
	HalfSize: Vector3,
}

local ZoneService = {}

local zoneVolumes: { BasePart } = {}
local duelRingVolumes: { [string]: DuelRingVolume } = {}
local characterZones: { [Model]: ZoneId } = {}
local trackedNpcs: { [Model]: boolean } = {}
local listeners: { ZoneChangedListener } = {}
local remotes: SurvivalRemoteBundle? = nil
local started = false

local function rebuildVolumeList()
	table.clear(zoneVolumes)
	for _, inst in CollectionService:GetTagged(ZoneConfig.ZoneVolumeTag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
			table.insert(zoneVolumes, inst)
		end
	end
end

-- Box test in the volume's local space; reads ZoneBoundsSize attribute to exceed Roblox's 2,048-stud Part.Size cap
local function isPointInside(part: BasePart, point: Vector3): boolean
	local zoneId = part:GetAttribute(ZoneConfig.ZoneIdAttribute)
	if zoneId == "SafeShelter" and ZoneConfig.SafeShelterPolygon and part:GetAttribute("PolygonWedge") == true then
		local halfY = (part.Size.X * 0.5)
		return math.abs(point.Y - part.Position.Y) <= halfY and ZoneConfig.IsInsideSafeShelterPolygon(point.X, point.Z)
	end
	local localPos = part.CFrame:PointToObjectSpace(point)
	local attrSize = part:GetAttribute(ZoneConfig.ZoneBoundsSizeAttribute)
	local boundsSize = if typeof(attrSize) == "Vector3" then attrSize else part.Size
	local half = boundsSize * 0.5
	if math.abs(localPos.X) > half.X or math.abs(localPos.Y) > half.Y or math.abs(localPos.Z) > half.Z then
		return false
	end
	if zoneId == "SafeShelter" and boundsSize.X > 500.0 then
		return ZoneConfig.IsInsideSafeShelterPolygon(point.X, point.Z)
	elseif zoneId == "Ring1Perimeter" and ZoneConfig.IsInsideSafeShelterPolygon(point.X, point.Z) then
		return false
	end
	return true
end

local function getCharacterPosition(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	local torso = character:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		return torso.Position
	end
	return nil
end

local function isNpcCandidate(inst: Instance): boolean
	return inst:IsA("Model") and inst:GetAttribute("IsInjuryNPC") == true and inst:FindFirstChildOfClass("Humanoid") ~= nil
end

local function rescanNpcs()
	for npc in trackedNpcs do
		if not npc:IsDescendantOf(Workspace) then
			trackedNpcs[npc] = nil
			characterZones[npc] = nil
		end
	end
	for _, child in Workspace:GetChildren() do
		if isNpcCandidate(child) then
			trackedNpcs[child :: Model] = true
		end
	end
end

-- Highest Priority wins where volumes overlap (Shelter > Smuggler Camp > Ring 1 > Ring 2 > Ring 3)
function ZoneService.GetZoneAt(position: Vector3): ZoneDefinition
	if #zoneVolumes == 0 then
		rebuildVolumeList()
	end
	local best: ZoneDefinition? = nil
	for _, part in zoneVolumes do
		if not part.Parent then
			continue
		end
		local rawId = part:GetAttribute(ZoneConfig.ZoneIdAttribute)
		if not ZoneConfig.IsValidZoneId(rawId) then
			continue
		end
		if isPointInside(part, position) then
			local def = ZoneConfig.GetZone(rawId :: string)
			if best == nil or def.Priority > best.Priority then
				best = def
			end
		end
	end
	return best or ZoneConfig.GetZone(ZoneConfig.DefaultZoneId)
end

function ZoneService.GetCharacterZone(character: Model): ZoneDefinition
	local pos = getCharacterPosition(character)
	if not pos then
		return ZoneConfig.GetZone(ZoneConfig.DefaultZoneId)
	end
	return ZoneService.GetZoneAt(pos)
end

function ZoneService.GetCharacterZoneId(character: Model): ZoneId
	return ZoneService.GetCharacterZone(character).Id
end

function ZoneService.RegisterDuelRing(def: DuelRingVolume)
	duelRingVolumes[def.Id] = def
end

function ZoneService.GetDuelRingAt(position: Vector3): string?
	for id, ring in duelRingVolumes do
		local lp = ring.CFrame:PointToObjectSpace(position)
		if math.abs(lp.X) <= ring.HalfSize.X and math.abs(lp.Y) <= ring.HalfSize.Y and math.abs(lp.Z) <= ring.HalfSize.Z then
			return id
		end
	end
	return nil
end

function ZoneService.GetCharacterDuelRingId(character: Model): string?
	local pos = getCharacterPosition(character)
	if not pos then
		return nil
	end
	return ZoneService.GetDuelRingAt(pos)
end

function ZoneService.AreInSameDuelRing(charA: Model, charB: Model): boolean
	if charA == charB then
		return false
	end
	local ringA = ZoneService.GetCharacterDuelRingId(charA)
	if not ringA then
		return false
	end
	return ZoneService.GetCharacterDuelRingId(charB) == ringA
end

function ZoneService.IsInSafeShelter(character: Model): boolean
	return ZoneService.GetCharacterZone(character).Id == "SafeShelter"
end

-- Reads the replicated attribute because BountyCrimeService already depends on this module
function ZoneService.IsOutlaw(player: Player): boolean
	local wanted = player:GetAttribute(ATTR.WantedLevel)
	return typeof(wanted) == "number" and wanted > 0
end

-- Matches SurvivalTypes.CombatHooks.IsPvpAllowed; duel rings allow PvP even inside SafeShelter or same party
function ZoneService.IsPvpAllowed(attackerChar: Model, victimChar: Model): boolean
	if not attackerChar or not victimChar then
		return false
	end
	if attackerChar == victimChar then
		return true
	end
	if victimChar:GetAttribute("InvulnerableNpc") == true or victimChar:GetAttribute("ShelterNpcShopId") ~= nil then
		return false
	end
	if ZoneService.AreInSameDuelRing(attackerChar, victimChar) then
		return true
	end
	if RigUtils.AreInSameParty(attackerChar, victimChar) then
		return false
	end
	local victimPlayer = Players:GetPlayerFromCharacter(victimChar)
	if not victimPlayer then
		return true
	end
	local attackerZone = ZoneService.GetCharacterZone(attackerChar)
	local victimZone = ZoneService.GetCharacterZone(victimChar)
	if attackerZone.PvpEnabled and victimZone.PvpEnabled then
		return true
	end
	-- The Shelter protects lawful players from each other, but never an Outlaw or an Outlaw's targets
	local attackerPlayer = Players:GetPlayerFromCharacter(attackerChar)
	return attackerPlayer ~= nil and (ZoneService.IsOutlaw(attackerPlayer) or ZoneService.IsOutlaw(victimPlayer))
end

-- Players' characters plus tracked IsInjuryNPC models; other survival services use this as their character registry
function ZoneService.GetTrackedCharacters(): { Model }
	local list: { Model } = {}
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if char and char:IsDescendantOf(Workspace) then
			table.insert(list, char)
		end
	end
	for npc in trackedNpcs do
		if npc:IsDescendantOf(Workspace) then
			table.insert(list, npc)
		end
	end
	return list
end

function ZoneService.GetTrackedNpcs(): { Model }
	local list: { Model } = {}
	for npc in trackedNpcs do
		if npc:IsDescendantOf(Workspace) then
			table.insert(list, npc)
		end
	end
	return list
end

-- Returns a disconnect function
function ZoneService.OnZoneChanged(listener: ZoneChangedListener): () -> ()
	table.insert(listeners, listener)
	return function()
		local idx = table.find(listeners, listener)
		if idx then
			table.remove(listeners, idx)
		end
	end
end

local function buildZoneInfo(zone: ZoneDefinition): ZoneInfoPayload
	return {
		Id = zone.Id,
		DisplayName = zone.DisplayName,
		ShortLabel = zone.ShortLabel,
		DangerRing = zone.DangerRing,
		PvpEnabled = zone.PvpEnabled,
		BadgeColor = zone.BadgeColor,
	}
end

local function updateCharacterZone(character: Model, player: Player?)
	local pos = getCharacterPosition(character)
	if not pos then
		return
	end
	local zone = ZoneService.GetZoneAt(pos)
	local previous = characterZones[character]
	if previous == zone.Id then
		return
	end
	characterZones[character] = zone.Id
	character:SetAttribute(ATTR.CurrentZone, zone.Id)
	character:SetAttribute(ATTR.DangerRing, zone.DangerRing)

	local bundle = remotes
	if player and bundle then
		bundle.ZoneChanged:FireClient(player, zone.Id, buildZoneInfo(zone))
	end
	for _, listener in listeners do
		task.spawn(listener, character, zone.Id, previous)
	end
end

-- Players only: NPC dummies spawn beside the player inside the Shelter and must keep bleeding for trauma tests
local function stepShelterHealing(elapsed: number)
	for character, zoneId in characterZones do
		local player = Players:GetPlayerFromCharacter(character)
		if not character.Parent or player == nil then
			continue
		end
		-- Passive healing would undo every hit and every Downed state in a Shelter fight
		if ZoneService.IsOutlaw(player) then
			continue
		end
		local lastAttacker, lastAttackAt = LimbHealthService.GetLastAttacker(character)
		if lastAttacker and ZoneService.IsOutlaw(lastAttacker) and (os.clock() - lastAttackAt) <= SHELTER_HEAL_COMBAT_PAUSE_SEC then
			continue
		end
		local zone = ZoneConfig.GetZone(zoneId)
		if zone.PassiveHealRate <= 0.0 or not LimbHealthService.IsTracked(character) then
			continue
		end
		-- Pause Safe Shelter regen during Heal tutorial steps so practice wounds stay treatable
		if player:GetAttribute(TutorialConfig.PauseShelterHealAttribute) == true then
			LimbHealthService.StopBleeding(character)
			continue
		end
		-- Pause Safe Shelter regen inside sparring pits so duels can resolve cleanly
		if ZoneService.GetCharacterDuelRingId(character) ~= nil then
			continue
		end
		local amount = zone.PassiveHealRate * elapsed
		LimbHealthService.StopBleeding(character)
		LimbHealthService.HealVitality(character, amount, true)
		LimbHealthService.HealLimbRegion(character, nil, amount)
	end
end

function ZoneService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotes = survivalRemotes

	rebuildVolumeList()
	CollectionService:GetInstanceAddedSignal(ZoneConfig.ZoneVolumeTag):Connect(rebuildVolumeList)
	CollectionService:GetInstanceRemovedSignal(ZoneConfig.ZoneVolumeTag):Connect(rebuildVolumeList)
	rescanNpcs()

	Players.PlayerRemoving:Connect(function(player: Player)
		local char = player.Character
		if char then
			characterZones[char] = nil
		end
	end)

	local zoneAccum = 0.0
	local healAccum = 0.0
	local npcAccum = 0.0
	RunService.Heartbeat:Connect(function(dt: number)
		zoneAccum += dt
		healAccum += dt
		npcAccum += dt

		if npcAccum >= NPC_RESCAN_SEC then
			npcAccum = 0.0
			rescanNpcs()
		end

		if zoneAccum >= ZoneConfig.UpdateIntervalSec then
			zoneAccum = 0.0
			for character in characterZones do
				if not character:IsDescendantOf(Workspace) then
					characterZones[character] = nil
				end
			end
			for _, player in Players:GetPlayers() do
				local char = player.Character
				if char and char:IsDescendantOf(Workspace) then
					updateCharacterZone(char, player)
				end
			end
			for npc in trackedNpcs do
				updateCharacterZone(npc, nil)
			end
		end

		if healAccum >= SHELTER_HEAL_TICK_SEC then
			local elapsed = healAccum
			healAccum = 0.0
			stepShelterHealing(elapsed)
		end
	end)
end

return ZoneService
