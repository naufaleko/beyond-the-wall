--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))

type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
type CharacterLoopAudioKind = SurvivalTypes.CharacterLoopAudioKind

export type SurvivalAudioWatcherClient = {
	MarkVictimRevivePlayed: (self: SurvivalAudioWatcherClient, victim: Model) -> (),
	Destroy: (self: SurvivalAudioWatcherClient) -> (),
}

type WatchedCharRecord = {
	Connections: { RBXScriptConnection },
	BoundParts: { [BasePart]: boolean },
	LastMedSeq: number,
	MedExpectedEndClock: number,
	MedActive: boolean,
	PrevDownedState: string,
	PrevCarryLimb: string,
	LastFractureAt: number,
	LastDismemberAt: number,
	DeathFlatlinePlayed: boolean,
	BrokenByLimb: { [string]: boolean },
	HasSyncedLimbs: boolean,
}

local ATTR = SurvivalTypes.Attributes
local localPlayer = Players.LocalPlayer

local WATCHED_LIMB_NAMES: { string } = table.freeze({
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
})

local SurvivalAudioWatcherClient = {}

local function isCharAlive(character: Model): boolean
	if not character.Parent or not character:IsDescendantOf(Workspace) then
		return false
	end
	if character:GetAttribute(LimbConfig.IsDeadAttribute) == true then
		return false
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

function SurvivalAudioWatcherClient.new(charRemotes: CharacterRemoteBundle): SurvivalAudioWatcherClient
	local globalConns: { RBXScriptConnection } = {}
	local playerConns: { [Player]: { RBXScriptConnection } } = {}
	local watchedChars: { [Model]: WatchedCharRecord } = {}
	local trackedDrops: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local dropFolderConn: RBXScriptConnection? = nil
	local lastReviveSfxByModel: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	local lastLightBulletAtByModel: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	local dropRayParams = RaycastParams.new()
	dropRayParams.FilterType = Enum.RaycastFilterType.Exclude
	dropRayParams.IgnoreWater = true
	local destroyed = false

	local function playVictimReviveOnce(victim: Model)
		local now = os.clock()
		local prev = lastReviveSfxByModel[victim] or -10.0
		if (now - prev) < 0.45 then
			return
		end
		lastReviveSfxByModel[victim] = now
		local pos = SwordAudioClient.GetCharacterAudioPosition(victim)
		if pos then
			SwordAudioClient.PlayReviveSuccessGasp(pos)
		end
	end

	local function detachCharacter(character: Model)
		local rec = watchedChars[character]
		if not rec then
			return
		end
		watchedChars[character] = nil
		SwordAudioClient.StopCharacterActionAudio(character)
		for _, conn in rec.Connections do
			conn:Disconnect()
		end
		table.clear(rec.Connections)
		table.clear(rec.BoundParts)
	end

	-- Local hold attributes cut in 0ms on key release without waiting for server attribute RTT
	local function resolveLoopKind(character: Model): CharacterLoopAudioKind
		if character:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
			return "None"
		end
		if character == localPlayer.Character then
			if character:GetAttribute("LocalCarvingMonster") == true then
				return "CarveMonster"
			end
			local localHold = character:GetAttribute("LocalHoldLoopAction")
			if localHold == "Revive" or localHold == "Rob" or localHold == "Reattach" then
				return localHold
			end
			return "None"
		end
		if character:GetAttribute(ATTR.CarvingMonster) == true then
			return "CarveMonster"
		end
		local actorAction = character:GetAttribute(ATTR.DownedActorAction)
		if actorAction == "Revive" or actorAction == "Rob" or actorAction == "Reattach" then
			return actorAction
		end
		local ownerPlayer = Players:GetPlayerFromCharacter(character)
		if ownerPlayer and character:GetAttribute(ATTR.BeingTreatedBy) == tostring(ownerPlayer.UserId) then
			return "Reattach"
		end
		return "None"
	end

	local function refreshCharacterLoop(character: Model)
		SwordAudioClient.SetCharacterLoopAction(character, resolveLoopKind(character))
	end

	local function refreshCharacterMedical(character: Model, rec: WatchedCharRecord)
		local rawItem = character:GetAttribute(ATTR.MedicalActionItem)
		local medItem = if typeof(rawItem) == "string" then rawItem else ""
		local rawEnds = character:GetAttribute(ATTR.MedicalActionEndsAt)
		local remSec = if typeof(rawEnds) == "number" then (rawEnds - Workspace:GetServerTimeNow()) else 0.0
		local rawSeq = character:GetAttribute(ATTR.MedicalActionSeq)
		local seqNum = if typeof(rawSeq) == "number" then rawSeq else 0

		if medItem ~= "" and remSec > 0.05 then
			if seqNum ~= rec.LastMedSeq then
				rec.LastMedSeq = seqNum
				local canonicalDur = (MedicalConfig.ActionAnim.Durations :: { [string]: number })[medItem] or remSec
				local effectiveDur = math.clamp(remSec, 0.35, canonicalDur + 0.25)
				rec.MedActive = true
				rec.MedExpectedEndClock = os.clock() + effectiveDur
				SwordAudioClient.StartCharacterMedicalAudio(
					character,
					medItem,
					canonicalDur,
					character == localPlayer.Character
				)
			end
		elseif rec.MedActive then
			local endedEarly = os.clock() < (rec.MedExpectedEndClock - 0.14)
			rec.MedActive = false
			if endedEarly then
				SwordAudioClient.StopCharacterActionAudio(character)
			end
		end
	end

	local function bindSeverListener(character: Model, rec: WatchedCharRecord, part: BasePart)
		rec.BrokenByLimb[part.Name] = (part:GetAttribute("LimbStatus") == "Broken")
		if rec.BoundParts[part] then
			return
		end
		rec.BoundParts[part] = true
		table.insert(
			rec.Connections,
			part:GetAttributeChangedSignal("LimbSevered"):Connect(function()
				if part:GetAttribute("LimbSevered") ~= true then
					return
				end
				if not character.Parent or character:GetAttribute(LimbConfig.IsDeadAttribute) == true then
					return
				end
				-- Skip duplicate rip during Finishers (LockOwner set without BeingCarriedBy), while still playing on dragged victims
				local lockOwner = character:GetAttribute(ATTR.DownedLockOwner)
				local carriedBy = character:GetAttribute(ATTR.BeingCarriedBy)
				if
					typeof(lockOwner) == "string"
					and lockOwner ~= ""
					and (typeof(carriedBy) ~= "string" or carriedBy == "")
				then
					return
				end
				local now = os.clock()
				if (now - rec.LastDismemberAt) < 0.14 then
					return
				end
				rec.LastDismemberAt = now
				SwordAudioClient.PlayLiveDismemberRip(part.Position)
			end)
		)
	end

	local function attachCharacter(character: Model)
		if destroyed or watchedChars[character] or not character.Parent then
			return
		end
		if character:GetAttribute(ATTR.IsMonster) == true then
			return
		end
		local hum = character:FindFirstChildOfClass("Humanoid")
		if not hum then
			return
		end

		local initDowned = character:GetAttribute(ATTR.DownedState)
		local initCarryLimb = character:GetAttribute(ATTR.CarryingLimbRegion)
		local rec: WatchedCharRecord = {
			Connections = {},
			BoundParts = setmetatable({}, { __mode = "k" }) :: any,
			LastMedSeq = if typeof(character:GetAttribute(ATTR.MedicalActionSeq)) == "number"
				then (character:GetAttribute(ATTR.MedicalActionSeq) :: number)
				else 0,
			MedExpectedEndClock = 0.0,
			MedActive = false,
			PrevDownedState = if typeof(initDowned) == "string" then initDowned else "None",
			PrevCarryLimb = if typeof(initCarryLimb) == "string" then initCarryLimb else "",
			LastFractureAt = -10.0,
			LastDismemberAt = -10.0,
			DeathFlatlinePlayed = character:GetAttribute(LimbConfig.IsDeadAttribute) == true,
			BrokenByLimb = {},
			HasSyncedLimbs = false,
		}
		watchedChars[character] = rec

		for _, limbName in WATCHED_LIMB_NAMES do
			local inst = character:FindFirstChild(limbName)
			if inst and inst:IsA("BasePart") then
				bindSeverListener(character, rec, inst)
			end
		end
		table.insert(
			rec.Connections,
			character.ChildAdded:Connect(function(child: Instance)
				if child:IsA("BasePart") and table.find(WATCHED_LIMB_NAMES, child.Name) ~= nil then
					bindSeverListener(character, rec, child)
				end
			end)
		)

		table.insert(
			rec.Connections,
			character:GetAttributeChangedSignal(ATTR.MedicalActionSeq):Connect(function()
				refreshCharacterMedical(character, rec)
			end)
		)
		table.insert(
			rec.Connections,
			character:GetAttributeChangedSignal(ATTR.MedicalActionItem):Connect(function()
				refreshCharacterMedical(character, rec)
			end)
		)
		for _, loopAttr in {
			ATTR.DownedActorAction,
			ATTR.CarvingMonster,
			ATTR.BeingTreatedBy,
			"LocalCarvingMonster",
			"LocalHoldLoopAction",
		} do
			table.insert(
				rec.Connections,
				character:GetAttributeChangedSignal(loopAttr):Connect(function()
					refreshCharacterLoop(character)
				end)
			)
		end
		table.insert(
			rec.Connections,
			character:GetAttributeChangedSignal("ActiveRagdollMode"):Connect(function()
				if character:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
					rec.MedActive = false
					SwordAudioClient.StopCharacterActionAudio(character)
				else
					refreshCharacterLoop(character)
				end
			end)
		)

		table.insert(
			rec.Connections,
			character:GetAttributeChangedSignal(ATTR.DownedState):Connect(function()
				local raw = character:GetAttribute(ATTR.DownedState)
				local cur = if typeof(raw) == "string" then raw else "None"
				local prev = rec.PrevDownedState
				rec.PrevDownedState = cur
				if cur == prev or not isCharAlive(character) then
					return
				end
				if (prev == "Crawl" or prev == "AgonyCurl") and cur == "None" then
					if character:GetAttribute(LimbConfig.IsMortallyDyingAttribute) ~= true then
						playVictimReviveOnce(character)
					end
				end
			end)
		)

		table.insert(
			rec.Connections,
			character:GetAttributeChangedSignal(LimbConfig.IsDeadAttribute):Connect(function()
				if rec.DeathFlatlinePlayed or character:GetAttribute(LimbConfig.IsDeadAttribute) ~= true then
					return
				end
				rec.DeathFlatlinePlayed = true
				local pos = SwordAudioClient.GetCharacterAudioPosition(character)
				if pos then
					SwordAudioClient.PlayDeathFlatline(pos, character == localPlayer.Character)
				end
			end)
		)

		table.insert(
			rec.Connections,
			character:GetAttributeChangedSignal(ATTR.CarryingLimbRegion):Connect(function()
				local raw = character:GetAttribute(ATTR.CarryingLimbRegion)
				local cur = if typeof(raw) == "string" then raw else ""
				local prev = rec.PrevCarryLimb
				rec.PrevCarryLimb = cur
				if prev == "" and cur ~= "" then
					local pos = SwordAudioClient.GetCharacterAudioPosition(character)
					if pos then
						SwordAudioClient.PlaySeveredLimbPickup(pos)
					end
				end
			end)
		)

		table.insert(
			rec.Connections,
			hum.Died:Connect(function()
				detachCharacter(character)
			end)
		)
		table.insert(
			rec.Connections,
			character.AncestryChanged:Connect(function(_, newParent: Instance?)
				if newParent == nil then
					detachCharacter(character)
				end
			end)
		)
		table.insert(
			rec.Connections,
			character.Destroying:Connect(function()
				detachCharacter(character)
			end)
		)

		refreshCharacterLoop(character)
	end

	local function unbindPlayer(plr: Player)
		local conns = playerConns[plr]
		if not conns then
			return
		end
		playerConns[plr] = nil
		for _, conn in conns do
			conn:Disconnect()
		end
		table.clear(conns)
	end

	local function bindPlayer(plr: Player)
		unbindPlayer(plr)
		if plr.Character then
			attachCharacter(plr.Character)
		end
		playerConns[plr] = {
			plr.CharacterAdded:Connect(attachCharacter),
			plr.CharacterRemoving:Connect(detachCharacter),
		}
	end

	for _, plr in Players:GetPlayers() do
		bindPlayer(plr)
	end
	table.insert(globalConns, Players.PlayerAdded:Connect(bindPlayer))
	table.insert(globalConns, Players.PlayerRemoving:Connect(unbindPlayer))

	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") then
			attachCharacter(child)
		end
	end
	table.insert(
		globalConns,
		Workspace.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Model") then
				task.defer(function()
					if not destroyed and child.Parent then
						attachCharacter(child)
					end
				end)
			end
		end)
	)

	-- Record SMG/Pistol hits so same-frame LimbStateSync breaks do not blast heavy melee/shotgun bone-fracture SFX
	table.insert(
		globalConns,
		charRemotes.BulletHit.OnClientEvent:Connect(
			function(
				rawChar: unknown,
				_limbName: unknown,
				_bulletDir: unknown,
				_hitPos: unknown,
				_shooterPos: unknown,
				_rawImpact: unknown,
				rawWeaponId: unknown
			)
				if typeof(rawChar) == "Instance" and rawChar:IsA("Model") then
					if rawWeaponId == "BlockSMG" or rawWeaponId == "BlockPistol" then
						lastLightBulletAtByModel[rawChar :: Model] = os.clock()
					end
				end
			end
		)
	)

	-- Gate fracture crack on live non-broken -> Broken transitions so initial sync or multi-pellet hits never spam
	table.insert(
		globalConns,
		charRemotes.LimbStateSync.OnClientEvent:Connect(
			function(rawChar: unknown, rawState: unknown, rawHitLimb: unknown)
				if typeof(rawChar) ~= "Instance" or not rawChar:IsA("Model") or typeof(rawState) ~= "table" then
					return
				end
				local character = rawChar :: Model
				if not watchedChars[character] then
					attachCharacter(character)
				end
				local rec = watchedChars[character]
				if not rec then
					return
				end

				local stateTbl = rawState :: { [string]: { Status: string?, Health: number? } }
				local newlyBrokenLimb: string? = nil
				local isHitEvent = typeof(rawHitLimb) == "string" and rawHitLimb ~= ""
				for limbName, entry in stateTbl do
					if typeof(entry) == "table" then
						local isBrokenNow = entry.Status == "Broken"
						local wasBroken = rec.BrokenByLimb[limbName] == true
						rec.BrokenByLimb[limbName] = isBrokenNow
						local canTrigger = rec.HasSyncedLimbs or (isHitEvent and limbName == rawHitLimb)
						if canTrigger and isBrokenNow and not wasBroken and newlyBrokenLimb == nil then
							local part = character:FindFirstChild(limbName)
							if not (part and part:IsA("BasePart") and part:GetAttribute("LimbSevered") == true) then
								newlyBrokenLimb = limbName
							end
						end
					end
				end

				rec.HasSyncedLimbs = true
				if newlyBrokenLimb and isCharAlive(character) then
					local brokenLimbName = newlyBrokenLimb
					-- Defer 35ms because LimbStateSync fires inside ApplyLimbDamage before PistolService emits BulletHit
					task.delay(0.035, function()
						if destroyed or not isCharAlive(character) then
							return
						end
						local now = os.clock()
						local lightHitAt = lastLightBulletAtByModel[character] or -10.0
						if (now - lightHitAt) < 0.16 then
							return
						end
						if (now - rec.LastFractureAt) >= 0.12 then
							rec.LastFractureAt = now
							local part = character:FindFirstChild(brokenLimbName)
							local pos = if part and part:IsA("BasePart")
								then part.Position
								else SwordAudioClient.GetCharacterAudioPosition(character)
							if pos then
								SwordAudioClient.PlayLimbFracture(pos)
							end
						end
					end)
				end
			end
		)
	)

	-- Sample ground contact on detached monster plates (CanTouch is false on drops to avoid server physics overhead)
	local function watchDropPart(inst: Instance)
		if not inst:IsA("BasePart") or trackedDrops[inst] then
			return
		end
		local part = inst :: BasePart
		if string.sub(part.Name, 1, 7) == "Carved_" or part:GetAttribute(ATTR.MonsterDropTier) == nil then
			return
		end
		trackedDrops[part] = true
		task.spawn(function()
			task.wait(0.10)
			local startPoll = os.clock()
			local halfSpan = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5 + 0.35
			while not destroyed and trackedDrops[part] and part.Parent do
				local excludes: { Instance } = { part }
				local dropsFolder = part.Parent
				if dropsFolder then
					table.insert(excludes, dropsFolder)
				end
				local monstersFolder = Workspace:FindFirstChild("SurvivalMonsters")
				if monstersFolder then
					table.insert(excludes, monstersFolder)
				end
				local zonesFolder = Workspace:FindFirstChild("SurvivalSandboxZones")
				if zonesFolder then
					table.insert(excludes, zonesFolder)
				end
				dropRayParams.FilterDescendantsInstances = excludes
				local hit = Workspace:Raycast(part.Position, Vector3.new(0, -halfSpan, 0), dropRayParams)
				local elapsed = os.clock() - startPoll
				if hit or elapsed >= 0.85 then
					trackedDrops[part] = nil
					SwordAudioClient.PlayMonsterArmorDropLand(if hit then hit.Position else part.Position)
					return
				end
				task.wait(0.04)
			end
			trackedDrops[part] = nil
		end)
	end

	local function bindDropsFolder(folder: Folder)
		if dropFolderConn then
			dropFolderConn:Disconnect()
			dropFolderConn = nil
		end
		dropFolderConn = folder.ChildAdded:Connect(watchDropPart)
	end

	local existingDrops = Workspace:FindFirstChild(MonsterConfig.DropFolderName)
	if existingDrops and existingDrops:IsA("Folder") then
		bindDropsFolder(existingDrops)
	end
	table.insert(
		globalConns,
		Workspace.ChildAdded:Connect(function(child: Instance)
			if child.Name == MonsterConfig.DropFolderName and child:IsA("Folder") then
				bindDropsFolder(child)
			end
		end)
	)

	local self = {} :: SurvivalAudioWatcherClient

	function self:MarkVictimRevivePlayed(victim: Model)
		playVictimReviveOnce(victim)
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		if dropFolderConn then
			dropFolderConn:Disconnect()
			dropFolderConn = nil
		end
		table.clear(trackedDrops)
		for char in watchedChars do
			detachCharacter(char)
		end
		for plr in playerConns do
			unbindPlayer(plr)
		end
		for _, conn in globalConns do
			conn:Disconnect()
		end
		table.clear(globalConns)
	end

	return self
end

return table.freeze(SurvivalAudioWatcherClient)
