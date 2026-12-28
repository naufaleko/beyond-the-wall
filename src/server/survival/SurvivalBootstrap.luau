--!strict

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

Players.CharacterAutoLoads = false

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local WeaponAnimations = require(Shared:WaitForChild("WeaponAnimations"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local PistolService = require(ServerRoot:WaitForChild("PistolService"))

local BountyCrimeService = require(script.Parent:WaitForChild("BountyCrimeService"))
local BackpackService = require(script.Parent:WaitForChild("BackpackService"))
local DayNightService = require(script.Parent:WaitForChild("DayNightService"))
local DownedInteractionService = require(script.Parent:WaitForChild("DownedInteractionService"))
local DuelCombatService = require(script.Parent:WaitForChild("DuelCombatService"))
local EncounterSpawnerService = require(script.Parent:WaitForChild("EncounterSpawnerService"))
local LimbReattachService = require(script.Parent:WaitForChild("LimbReattachService"))
local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MedicalService = require(script.Parent:WaitForChild("MedicalService"))
local MeleeService = require(script.Parent:WaitForChild("MeleeService"))
local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))
local NpcDuelistService = require(script.Parent:WaitForChild("NpcDuelistService"))
local PlayerProfileService = require(script.Parent:WaitForChild("PlayerProfileService"))
local SalvageScoutService = require(script.Parent:WaitForChild("SalvageScoutService"))
local SandboxWorldBuilder = require(script.Parent:WaitForChild("SandboxWorldBuilder"))
local ThrowableService = require(script.Parent:WaitForChild("ThrowableService"))
local WorkbenchService = require(script.Parent:WaitForChild("WorkbenchService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type CharacterRemoteBundle = CharacterRemotes.RemoteBundle
type CombatHooks = SurvivalTypes.CombatHooks
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type TerminalScanState = {
	Track: AnimationTrack,
	Animation: Animation,
}

local SurvivalBootstrap = {}
local started = false

local function isCharacterIncapacitated(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return true
	end
	local activeMode = char:GetAttribute("ActiveRagdollMode")
	local ragdollState = char:GetAttribute("RagdollState")
	if activeMode == "FullRagdoll" or ragdollState == "FullRagdoll" then
		return true
	end
	local downedState = char:GetAttribute(SurvivalTypes.Attributes.DownedState)
	if typeof(downedState) == "string" and downedState ~= "" and downedState ~= "None" then
		return true
	end
	return false
end

-- Starts all Phase 1 survival services and wires decoupled CombatHooks into firearms and melee
function SurvivalBootstrap.Start(charRemotes: CharacterRemoteBundle): SurvivalRemoteBundle
	local survivalRemotes = SurvivalRemotes.EnsureServerRemotes()
	if started then
		return survivalRemotes
	end
	started = true

	-- Pre-create Batch 2 crafting & throwable remotes before terrain generation so clients never hit a 5s WaitForChild warning
	for _, remoteName in {
		WorkbenchConfig.Remotes.WorkbenchAction,
		WorkbenchConfig.Remotes.WorkbenchSync,
		WorkbenchConfig.Remotes.ThrowableAction,
		WorkbenchConfig.Remotes.ThrowableEvent,
	} do
		if not survivalRemotes.Folder:FindFirstChild(remoteName) then
			local rem = Instance.new("RemoteEvent")
			rem.Name = remoteName
			rem.Parent = survivalRemotes.Folder
		end
	end

	-- Wire Menu [M] open-state replication early so early-spawning clients never lose packets during world bootstrap
	local terminalLastOpenClock: { [Player]: number } = {}
	local terminalCharConns: { [Player]: { RBXScriptConnection } } = {}
	local terminalScanStates: { [Model]: TerminalScanState } = {}

	local function stopTerminalScan(char: Model)
		local state = terminalScanStates[char]
		if not state then
			return
		end
		terminalScanStates[char] = nil
		if state.Track.IsPlaying then
			state.Track:Stop(0.08)
		end
		state.Track:Destroy()
		state.Animation:Destroy()
	end

	local function startTerminalScan(char: Model)
		if terminalScanStates[char] then
			return
		end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			warn("[Survival] Cannot play terminal scan: character has no Humanoid.")
			return
		end
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = humanoid
		end
		local clip = WeaponAnimations.GetClip("Hunt_FocusScanPulse")
		if not clip then
			warn("[Survival] Cannot play terminal scan: Hunt_FocusScanPulse clip is missing.")
			return
		end
		local assetId = WeaponAnimations.ResolveAssetId(clip, false)
		if assetId <= 0 then
			warn("[Survival] Cannot play terminal scan: clip has no valid animation asset.")
			return
		end

		local animation = Instance.new("Animation")
		animation.Name = "TerminalScanAnimation"
		animation.AnimationId = "rbxassetid://" .. tostring(assetId)
		animation.Parent = humanoid

		local loadedTrack = animator:LoadAnimation(animation)
		loadedTrack.Priority = clip.Priority
		loadedTrack.Looped = false
		local state: TerminalScanState = {
			Track = loadedTrack,
			Animation = animation,
		}
		terminalScanStates[char] = state

		task.spawn(function()
			local deadline = os.clock() + 4.0
			while
				terminalScanStates[char] == state
				and char.Parent ~= nil
				and loadedTrack.Length <= 0
				and os.clock() < deadline
			do
				task.wait(0.05)
			end
			if terminalScanStates[char] ~= state or char.Parent == nil then
				return
			end
			if loadedTrack.Length <= 0 then
				warn("[Survival] Terminal scan animation did not finish loading.")
				stopTerminalScan(char)
				return
			end

			loadedTrack:Play(clip.FadeInSec, 1.0, 1.0)
			task.delay(math.max(0.01, loadedTrack.Length - 0.035), function()
				if terminalScanStates[char] ~= state or not loadedTrack.IsPlaying then
					return
				end
				loadedTrack.TimePosition = math.max(0, loadedTrack.Length - 0.02)
				loadedTrack:AdjustSpeed(0)
			end)
		end)
	end

	local function clearTerminalCharConns(player: Player)
		local conns = terminalCharConns[player]
		if conns then
			for _, conn in conns do
				conn:Disconnect()
			end
			terminalCharConns[player] = nil
		end
	end

	local function watchCharacterTerminalState(player: Player, char: Model)
		clearTerminalCharConns(player)
		stopTerminalScan(char)
		char:SetAttribute(SurvivalTypes.Attributes.InMenuTerminal, false)

		local conns: { RBXScriptConnection } = {}
		local function enforceClosedIfIncapacitated()
			if char:GetAttribute(SurvivalTypes.Attributes.InMenuTerminal) == true and isCharacterIncapacitated(char) then
				char:SetAttribute(SurvivalTypes.Attributes.InMenuTerminal, false)
			end
		end

		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			table.insert(
				conns,
				hum.Died:Connect(function()
					char:SetAttribute(SurvivalTypes.Attributes.InMenuTerminal, false)
				end)
			)
		end
		table.insert(conns, char:GetAttributeChangedSignal("ActiveRagdollMode"):Connect(enforceClosedIfIncapacitated))
		table.insert(conns, char:GetAttributeChangedSignal("RagdollState"):Connect(enforceClosedIfIncapacitated))
		table.insert(
			conns,
			char:GetAttributeChangedSignal(SurvivalTypes.Attributes.InMenuTerminal):Connect(function()
				if char:GetAttribute(SurvivalTypes.Attributes.InMenuTerminal) == true then
					startTerminalScan(char)
				else
					stopTerminalScan(char)
				end
			end)
		)
		table.insert(
			conns,
			char:GetAttributeChangedSignal(SurvivalTypes.Attributes.DownedState):Connect(enforceClosedIfIncapacitated)
		)
		terminalCharConns[player] = conns
	end

	local function bindPlayerTerminalLifecycle(player: Player)
		player.CharacterAdded:Connect(function(char: Model)
			watchCharacterTerminalState(player, char)
		end)
		player.CharacterRemoving:Connect(function(char: Model)
			stopTerminalScan(char)
			clearTerminalCharConns(player)
		end)
		if player.Character then
			watchCharacterTerminalState(player, player.Character)
		end
	end

	for _, existingPlayer in Players:GetPlayers() do
		bindPlayerTerminalLifecycle(existingPlayer)
	end
	Players.PlayerAdded:Connect(bindPlayerTerminalLifecycle)

	survivalRemotes.TerminalState.OnServerEvent:Connect(function(player: Player, rawIsOpen: unknown)
		if typeof(rawIsOpen) ~= "boolean" then
			return
		end

		local char = player.Character
		if not char then
			return
		end

		-- Never throttle close signals so rapid hit/ragdoll/toggle-close never leaves InMenuTerminal stuck true
		if not rawIsOpen then
			char:SetAttribute(SurvivalTypes.Attributes.InMenuTerminal, false)
			return
		end

		local now = os.clock()
		local lastOpen = terminalLastOpenClock[player]
		if lastOpen and (now - lastOpen) < 0.08 then
			return
		end
		terminalLastOpenClock[player] = now

		if isCharacterIncapacitated(char) then
			char:SetAttribute(SurvivalTypes.Attributes.InMenuTerminal, false)
			return
		end
		char:SetAttribute(SurvivalTypes.Attributes.InMenuTerminal, true)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		terminalLastOpenClock[player] = nil
		if player.Character then
			stopTerminalScan(player.Character)
		end
		clearTerminalCharConns(player)
	end)

	SandboxWorldBuilder.EnsureFallbackZones()

	ZoneService.Start(survivalRemotes)
	MasteryService.Start(survivalRemotes)
	MedicalService.Start(survivalRemotes)
	BountyCrimeService.Start(survivalRemotes)
	LimbReattachService.Start(survivalRemotes)
	DownedInteractionService.Start(survivalRemotes, charRemotes)
	MeleeService.Start(survivalRemotes, charRemotes)
	DuelCombatService.Start(survivalRemotes, charRemotes)
	MonsterComponentService.Start(survivalRemotes)
	BackpackService.Start(survivalRemotes)
	MedicalService.SetShelterRationCallback(BackpackService.TryShelterEmergencyAmmoTopUp)
	MonsterComponentService.SetLootGrantCallback(BackpackService.AddMaterial)
	MonsterAiService.Start(survivalRemotes)
	EncounterSpawnerService.Start()
	ThrowableService.Start(survivalRemotes)
	WorkbenchService.Start(survivalRemotes)
	SalvageScoutService.Start(survivalRemotes)
	PlayerProfileService.Start(survivalRemotes)

	local combatHooks: CombatHooks = {
		IsPvpAllowed = ZoneService.IsPvpAllowed,
		OnAttackLanded = BountyCrimeService.OnAttackLanded,
		GetReloadSpeedMult = MasteryService.GetReloadSpeedMult,
		GetReserveAmmo = BackpackService.GetReserveAmmo,
		ConsumeReserveAmmo = BackpackService.ConsumeReserveAmmo,
		OnGunshotNoise = function(shooter: Player, origin: Vector3, radiusStuds: number, weaponId: string)
			local effectiveRadius = WorkbenchService.ResolveGunshotNoise(shooter, radiusStuds, weaponId)
			BountyCrimeService.NotifyGunshotFired(shooter, origin, weaponId, effectiveRadius)
			MonsterAiService.NotifyGunshotNoise(shooter, origin, effectiveRadius, weaponId)
		end,
		OnCloseMeleeHitShooter = PistolService.InterruptShooterOnCloseMelee,
		TryGrazeBulletOnGuard = DuelCombatService.TryGrazeBulletOnGuard,
	}

	PistolService.SetCombatHooks(combatHooks)
	PistolService.BindSurvivalRemotes(survivalRemotes)
	MeleeService.SetCombatHooks(combatHooks)
	DuelCombatService.SetCombatHooks(combatHooks)

	local devRateLimit: { [Player]: number } = {}
	if survivalRemotes.DevToolsAction then
		survivalRemotes.DevToolsAction.OnServerEvent:Connect(function(player: Player, payload: unknown)
			if not player.Parent or not DevAccessConfig.IsAuthorizedUserId(player.UserId) then
				return
			end
			local now = os.clock()
			if devRateLimit[player] and (now - devRateLimit[player]) < 0.08 then
				return
			end
			devRateLimit[player] = now
			if type(payload) ~= "table" then
				return
			end
			local req = payload :: { [string]: unknown }
			local cmd = req.Command
			local char = player.Character

			if cmd == "ToggleInfiniteAmmo" then
				local nextEnabled = if type(req.Enabled) == "boolean"
					then req.Enabled
					else (player:GetAttribute("DevInfiniteAmmo") ~= true)
				player:SetAttribute("DevInfiniteAmmo", nextEnabled)
				if nextEnabled and char then
					local eqTool = char:FindFirstChildOfClass("Tool")
					if eqTool and eqTool:GetAttribute("IsBallisticGun") == true then
						local magSize = eqTool:GetAttribute("MagSize")
						if typeof(magSize) == "number" and magSize > 0 then
							eqTool:SetAttribute(SurvivalTypes.Attributes.AmmoInMag, math.floor(magSize))
							eqTool:SetAttribute(SurvivalTypes.Attributes.IsReloading, false)
						end
					end
				end
				survivalRemotes.SurvivalToast:FireClient(
					player,
					if nextEnabled then "Safe" else "Info",
					if nextEnabled then "[DEV] Infinite Ammo: ON" else "[DEV] Infinite Ammo: OFF"
				)
			elseif cmd == "GiveWeapon" then
				local weaponId = req.WeaponId
				if weaponId == "ALL" then
					for _, w in BackpackConfig.Weapons do
						BackpackService.UnlockWeapon(player, w.WeaponId)
					end
					survivalRemotes.SurvivalToast:FireClient(player, "Info", "[DEV] Unlocked all weapons")
				elseif type(weaponId) == "string" then
					local ok = BackpackService.UnlockWeapon(player, weaponId)
					if ok then
						survivalRemotes.SurvivalToast:FireClient(player, "Info", "[DEV] Unlocked " .. weaponId)
					end
				end
			elseif cmd == "GiveItem" then
				local kind = req.ItemKind
				local itemId = req.ItemId
				local rawAmt = req.Amount
				local amount = if type(rawAmt) == "number" then math.clamp(math.floor(rawAmt), 1, 9999) else 1
				if kind == "Med" and (itemId == "Bandage" or itemId == "Splint" or itemId == "FieldMedkit") then
					MedicalService.AddItem(player, itemId :: any, amount)
					survivalRemotes.SurvivalToast:FireClient(player, "Info", string.format("[DEV] +%d %s", amount, itemId))
				elseif kind == "Gadget" then
					if itemId == "DecoyCan" or itemId == "AcidVial" or itemId == "ShockBomb" then
						ThrowableService.AddThrowable(player, itemId :: any, amount)
						survivalRemotes.SurvivalToast:FireClient(player, "Info", string.format("[DEV] +%d %s", amount, itemId))
					elseif itemId == "ImprovisedSuppressor" then
						WorkbenchService.SetSuppressorShots(player, 12)
						survivalRemotes.SurvivalToast:FireClient(player, "Info", "[DEV] Equipped ImprovisedSuppressor (12 shots)")
					end
				elseif kind == "Ammo" and type(itemId) == "string" then
					BackpackService.AddReserveAmmo(player, itemId, amount, true)
					survivalRemotes.SurvivalToast:FireClient(player, "Info", string.format("[DEV] +%d %s Ammo", amount, itemId))
				elseif kind == "Material" and type(itemId) == "string" then
					BackpackService.AddSecuredMaterial(player, itemId, amount)
					survivalRemotes.SurvivalToast:FireClient(player, "Info", string.format("[DEV] +%d %s", amount, itemId))
				elseif kind == "Credits" then
					BountyCrimeService.AddGold(player, amount)
					survivalRemotes.SurvivalToast:FireClient(player, "Info", string.format("[DEV] +%d G Credits", amount))
				end
			elseif cmd == "SpawnMonster" then
				local lastSpawnAt = player:GetAttribute("DevLastMonsterSpawnAt")
				if typeof(lastSpawnAt) == "number" and (now - lastSpawnAt) < 0.75 then
					return
				end
				player:SetAttribute("DevLastMonsterSpawnAt", now)
				local speciesId = if type(req.SpeciesId) == "string" then req.SpeciesId else "StalkerHound"
				local aiMode = if type(req.AiMode) == "string" then req.AiMode else "Hostile"
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") then
					local fwd = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
					if fwd.Magnitude < 0.05 then
						fwd = Vector3.new(0, 0, -1)
					else
						fwd = fwd.Unit
					end
					local dist = if speciesId == "CinderGoliath"
						then 24.0
						elseif speciesId == "ArmoredBehemoth" or speciesId == "WendigoWalker"
						then 18.0
						else 14.0
					local spawnPos = hrp.Position + fwd * dist
					local yaw = math.atan2(fwd.X, fwd.Z)
					MonsterAiService.SpawnDevMonster(speciesId, spawnPos, yaw, aiMode)
					survivalRemotes.SurvivalToast:FireClient(player, "Info", string.format("[DEV] Spawned %s (%s)", speciesId, aiMode))
				end
			elseif cmd == "ClearDevMonsters" then
				local count = MonsterAiService.ClearDevMonsters()
				survivalRemotes.SurvivalToast:FireClient(player, "Info", string.format("[DEV] Cleared %d dev monsters", count))
			elseif cmd == "PlayerAction" then
				local action = req.Action
				if action == "ForceSaveProfile" then
					local ok, msg = PlayerProfileService.ForceSaveProfile(player)
					survivalRemotes.SurvivalToast:FireClient(player, if ok then "Safe" else "Danger", "[DEV] " .. msg)
				elseif action == "WipeProfile" then
					local ok, msg = PlayerProfileService.WipeAndResetProfile(player)
					survivalRemotes.SurvivalToast:FireClient(player, if ok then "Danger" else "Info", "[DEV] " .. msg)
				elseif action == "LevelUp" then
					MasteryService.AddXp(player, "Breaker", 250)
					MasteryService.AddXp(player, "Scout", 250)
					survivalRemotes.SurvivalToast:FireClient(player, "Mastery", "[DEV] +250 Breaker & Scout XP")
				elseif char then
					if action == "FullHeal" then
						LimbHealthService.ResetCharacterHealth(char)
						LimbHealthService.ClearPlayerCombatTag(player)
						char:SetAttribute(SurvivalTypes.Attributes.DuelStamina, 100)
						survivalRemotes.SurvivalToast:FireClient(player, "Safe", "[DEV] Full Heal & 15 Limbs Restored")
					elseif action == "Recover" then
						char:SetAttribute("RagdollState", "ActiveWalk")
						char:SetAttribute(SurvivalTypes.Attributes.DownedState, "None")
						LimbHealthService.HealVitality(char, 35, true)
						survivalRemotes.SurvivalToast:FireClient(player, "Safe", "[DEV] Recovered from Ragdoll/Downed")
					elseif action == "TestArmInjury" then
						LimbHealthService.ApplyLimbDamage(char, "RightLowerArm", 35)
						survivalRemotes.SurvivalToast:FireClient(player, "Danger", "[DEV] Applied -35 HP to RightLowerArm")
					end
				end
			elseif cmd == "SetWorldTime" then
				local phase = req.Phase
				if phase == "Day" or phase == "Dusk" or phase == "Night" then
					DayNightService.SetPhase(phase :: any)
					survivalRemotes.SurvivalToast:FireClient(player, "Info", "[DEV] World Time -> " .. phase)
				end
			elseif cmd == "SetTimeFrozen" then
				local frozen = req.Frozen == true
				DayNightService.SetTimeFrozen(frozen)
				survivalRemotes.SurvivalToast:FireClient(player, "Info", if frozen then "[DEV] Time Frozen" else "[DEV] Time Resumed")
			end
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		devRateLimit[player] = nil
	end)

	-- Resolve 4x4 (16x 1024px = native 4096x4096) semi-3D geologic map Decals in parallel for clients
	local mapDecals4K: { [string]: number } = {
		r0c0 = 126466368336640,
		r0c1 = 128633633373167,
		r0c2 = 123746334977884,
		r0c3 = 119015436220079,
		r1c0 = 95298869372839,
		r1c1 = 86419861804396,
		r1c2 = 105347966843015,
		r1c3 = 113023627019539,
		r2c0 = 140263892372831,
		r2c1 = 88495677455448,
		r2c2 = 70747544955846,
		r2c3 = 133656064008089,
		r3c0 = 75734882423312,
		r3c1 = 84828288028457,
		r3c2 = 86957394841247,
		r3c3 = 108116880972692,
	}
	for tileKey, decalId in mapDecals4K do
		task.spawn(function()
			local ok, model = pcall(function()
				return InsertService:LoadAsset(decalId)
			end)
			if ok and model then
				local decal = model:FindFirstChildWhichIsA("Decal", true)
				if decal and decal.Texture ~= "" then
					ReplicatedStorage:SetAttribute("JakselMap4K_" .. tileKey, decal.Texture)
				end
				model:Destroy()
			end
		end)
	end

	print("[Survival] Server services, For Honor Duel core, Monster HZD system, and combat hooks wired.")
	return survivalRemotes
end

function SurvivalBootstrap.BindDuelistNpcs(onInit: (npcModel: Model) -> ())
	NpcDuelistService.BindFirstPlayer(onInit)
end

return SurvivalBootstrap