--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local MasteryService = require(script.Parent:WaitForChild("MasteryService"))
local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))
local PartyService = require(script.Parent:WaitForChild("PartyService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type ThrowableKind = WorkbenchConfig.ThrowableKind

type PlayerThrowableState = {
	DecoyCan: number,
	AcidVial: number,
	ShockBomb: number,
	ActiveKind: ThrowableKind,
	LastThrowAt: number,
}

type SimProjectile = {
	Thrower: Player,
	Kind: ThrowableKind,
	Position: Vector3,
	Velocity: Vector3,
	ExpiresAt: number,
	IgnoreList: { Instance },
}

local ATTR = SurvivalTypes.Attributes
local GRAVITY_Y = -64.0

local ThrowableService = {}

local states: { [Player]: PlayerThrowableState } = {}
local activeProjectiles: { SimProjectile } = {}
local remotesRef: SurvivalRemoteBundle? = nil
local actionRemote: RemoteEvent? = nil
local eventRemote: RemoteEvent? = nil
local started = false

local function ensureRemote(folder: Folder, name: string): RemoteEvent
	local found = folder:FindFirstChild(name)
	if found and found:IsA("RemoteEvent") then
		return found
	end
	local created = Instance.new("RemoteEvent")
	created.Name = name
	created.Parent = folder
	return created
end

local function toast(player: Player, category: string, message: string)
	local bundle = remotesRef
	if bundle and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local KINDS: { ThrowableKind } = { "DecoyCan", "AcidVial", "ShockBomb" }
local LABELS: { [string]: string } = { DecoyCan = "Acoustic Decoy Can", AcidVial = "Acid Vial Bomb", ShockBomb = "Stormburst Bomb" }

local function countOf(st: PlayerThrowableState, kind: ThrowableKind): number
	return (st :: any)[kind]
end

local function nextStocked(st: PlayerThrowableState, from: ThrowableKind): ThrowableKind
	local start = table.find(KINDS, from) or 1
	for step = 1, #KINDS do
		local kind = KINDS[(start - 1 + step) % #KINDS + 1]
		if countOf(st, kind) > 0 then
			return kind
		end
	end
	return from
end

local function syncAttributes(player: Player, st: PlayerThrowableState)
	if not player.Parent then
		return
	end
	if countOf(st, st.ActiveKind) <= 0 then
		st.ActiveKind = nextStocked(st, st.ActiveKind)
	end
	player:SetAttribute(ATTR.ThrowableDecoyCount, st.DecoyCan)
	player:SetAttribute(ATTR.ThrowableAcidCount, st.AcidVial)
	player:SetAttribute(WorkbenchConfig.ShockCountAttribute, st.ShockBomb)
	player:SetAttribute(ATTR.ActiveThrowableKind, st.ActiveKind)
end

local function getState(player: Player): PlayerThrowableState
	local existing = states[player]
	if existing then
		return existing
	end
	local fresh: PlayerThrowableState = {
		DecoyCan = 1,
		AcidVial = 0,
		ShockBomb = 0,
		ActiveKind = "DecoyCan",
		LastThrowAt = -10.0,
	}
	states[player] = fresh
	syncAttributes(player, fresh)
	return fresh
end

function ThrowableService.GetCount(player: Player, kind: ThrowableKind): number
	if not player.Parent then
		return 0
	end
	return countOf(getState(player), kind)
end

-- Checks free bag slots via player attributes to avoid circular require with BackpackService.
function ThrowableService.HasBagRoomFor(player: Player, kinds: { ThrowableKind }): boolean
	if not player.Parent then
		return false
	end
	local st = getState(player)
	local counted: { [string]: boolean } = {}
	local neededSlots = 0
	for _, kind in kinds do
		if not counted[kind] and (WorkbenchConfig.ThrowableCaps :: { [string]: number })[kind] ~= nil then
			counted[kind] = true
			if countOf(st, kind) <= 0 then
				neededSlots += 1
			end
		end
	end
	if neededSlots <= 0 then
		return true
	end
	local used = player:GetAttribute(BackpackConfig.BagUsedAttribute)
	local cap = player:GetAttribute(BackpackConfig.BagCapacityAttribute)
	if typeof(used) ~= "number" or typeof(cap) ~= "number" or cap <= 0 then
		return true
	end
	return (cap - used) >= neededSlots
end

function ThrowableService.AddThrowable(player: Player, kind: ThrowableKind, amount: number): number
	if not player.Parent or amount <= 0 then
		return 0
	end
	local st = getState(player)
	local cap = (WorkbenchConfig.ThrowableCaps :: { [string]: number })[kind]
	local cur = countOf(st, kind)
	local nextVal = math.clamp(cur + math.floor(amount), 0, cap)
	if nextVal <= cur then
		return 0
	end
	(st :: any)[kind] = nextVal
	if kind ~= "DecoyCan" then
		st.ActiveKind = kind
	end
	syncAttributes(player, st)
	return nextVal - cur
end

local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e5 and math.abs(v.Y) < 1e5 and math.abs(v.Z) < 1e5
end

local function isCanThrow(char: Model?): (boolean, BasePart?)
	if not char or not char.Parent then
		return false, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false, nil
	end
	if char:GetAttribute(LimbConfig.IsDeadAttribute) == true or LimbHealthService.IsDowned(char) then
		return false, nil
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" or char:GetAttribute(ATTR.FinisherActive) == true then
		return false, nil
	end
	local root = char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, nil
	end
	return true, root
end

type AcidPool = { Thrower: Player, Position: Vector3, ExpiresAt: number, NextTick: number }

local acidPools: { AcidPool } = {}
local LIMBS = { "LeftLowerLeg", "RightLowerLeg", "LowerTorso", "UpperTorso" }

-- Living players and NPCs (not monsters) inside the radius
local function findVictims(thrower: Player, origin: Vector3, radius: number): { Model }
	local seen: { [Model]: boolean } = {}
	local out: { Model } = {}
	for _, part in Workspace:GetPartBoundsInRadius(origin, radius) do
		local model = part:FindFirstAncestorOfClass("Model")
		if not model or seen[model] then
			continue
		end
		seen[model] = true
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 or model:GetAttribute(ATTR.IsMonster) == true then
			continue
		end
		if model:GetAttribute(LimbConfig.IsDeadAttribute) == true then
			continue
		end
		local victim = Players:GetPlayerFromCharacter(model)
		if
			ZoneService.IsInSafeShelter(model)
			and not (victim and (ZoneService.IsOutlaw(victim) or ZoneService.IsOutlaw(thrower)))
		then
			continue
		end
		if victim == thrower and not WorkbenchConfig.ThrowableSelfDamage then
			continue
		end
		if victim and victim ~= thrower and PartyService.ArePlayersInSameParty(thrower, victim) then
			continue
		end
		table.insert(out, model)
	end
	return out
end

local function hurt(char: Model, limbName: string, vitality: number, limbDamage: number, bleed: number)
	if char:GetAttribute("InvulnerableNpc") == true or char:GetAttribute("ShelterNpcShopId") ~= nil then
		return
	end
	if char:GetAttribute("LimbHealthTracked") == nil then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:TakeDamage(vitality)
		end
		return
	end
	LimbHealthService.ApplyLimbDamage(char, limbName :: any, limbDamage)
	LimbHealthService.ApplyBulletWound(char, limbName :: any, Vector3.zero, Vector3.new(0, 0, -1), vitality, bleed, true)
end

local function shockVelocity(position: Vector3, origin: Vector3): Vector3
	local offset = position - origin
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local dir = ((if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis) + Vector3.new(0, 0.7, 0)).Unit
	local power = WorkbenchConfig.ShockLaunchSpeed * math.clamp(1.1 - offset.Magnitude / WorkbenchConfig.ShockRadiusStuds * 0.5, 0.5, 1.0)
	return dir * power
end

local function setServerVelocity(part: BasePart, velocity: Vector3)
	if part.Anchored then
		return
	end
	pcall(function()
		part:SetNetworkOwner(nil)
	end)
	part.AssemblyLinearVelocity = velocity
end

local function launchRagdoll(char: Model, origin: Vector3)
	local root = char:FindFirstChild("LowerTorso")
	if not root or not root:IsA("BasePart") then
		return
	end
	local velocity = shockVelocity(root.Position, origin)

	local untilTime = Workspace:GetServerTimeNow() + WorkbenchConfig.ShockRagdollSec
	char:SetAttribute("ShockedUntil", untilTime)
	RagdollRigSetup.SetCharacterMode(char, "FullRagdoll")

	-- Short wait so the network owner has released the joints before the launch
	task.delay(0.12, function()
		local victim = Players:GetPlayerFromCharacter(char)
		if victim then
			if eventRemote then
				eventRemote:FireClient(victim, "ShockLaunch", velocity)
			end
			return
		end
		for _, part in char:GetChildren() do
			if part:IsA("BasePart") then
				setServerVelocity(part, velocity)
			end
		end
	end)

	task.delay(WorkbenchConfig.ShockRagdollSec, function()
		-- A newer shock owns the recovery
		if not char.Parent or char:GetAttribute("ShockedUntil") ~= untilTime then
			return
		end
		if
			char:GetAttribute(LimbConfig.IsDeadAttribute) == true
			or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
			or LimbHealthService.IsDowned(char)
		then
			return
		end
		RagdollRigSetup.SetCharacterMode(char, "ActiveWalk")
	end)
end

-- Unanchored debris (severed limbs, torn parts, corpses); living characters are handled above
local function flingLooseParts(origin: Vector3)
	local seen: { [BasePart]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInRadius(origin, WorkbenchConfig.ShockRadiusStuds) do
		local root = part.AssemblyRootPart
		-- Loot drops stay put so they are not scattered out of reach
		if part.Anchored or not root or root.Anchored or seen[root] or part:GetAttribute(ATTR.MonsterDropMaterialId) ~= nil then
			continue
		end
		local protected = false
		local node: Instance? = part.Parent
		while node and node ~= Workspace do
			local hum = node:FindFirstChildOfClass("Humanoid")
			if node:IsA("Tool") or node:GetAttribute(ATTR.IsMonster) == true or (hum and hum.Health > 0) then
				protected = true
				break
			end
			node = node.Parent
		end
		if not protected then
			seen[root] = true
			setServerVelocity(root, shockVelocity(root.Position, origin))
		end
	end
end

local function stepAcidPools(now: number)
	for i = #acidPools, 1, -1 do
		local pool = acidPools[i]
		if now >= pool.ExpiresAt or not pool.Thrower.Parent then
			table.remove(acidPools, i)
			continue
		end
		if now < pool.NextTick then
			continue
		end
		pool.NextTick = now + WorkbenchConfig.AcidPoolTickSec
		local radius = WorkbenchConfig.AcidSplashRadiusStuds
		MonsterComponentService.ApplyAcidSplash(pool.Thrower, pool.Position, radius, 8.0, 4.0, WorkbenchConfig.AcidSoftenDurationSec, true)
		for _, char in findVictims(pool.Thrower, pool.Position, radius) do
			local root = char:FindFirstChild("LowerTorso")
			if root and root:IsA("BasePart") and math.abs(root.Position.Y - pool.Position.Y) <= 7.0 then
				hurt(char, LIMBS[math.random(1, #LIMBS)], WorkbenchConfig.AcidTickVitalityDamage, WorkbenchConfig.AcidTickLimbDamage, 0.4)
			end
		end
	end
end

local function resolveImpact(proj: SimProjectile, hitPos: Vector3, hitNormal: Vector3?)
	local ev = eventRemote
	if proj.Kind == "DecoyCan" then
		local lured = MonsterAiService.NotifyDecoyLure(hitPos, WorkbenchConfig.DecoyLureRadiusStuds)
		if ev then
			ev:FireAllClients("DecoyImpact", hitPos, lured)
		end
		if lured > 0 and proj.Thrower.Parent then
			toast(proj.Thrower, "Info", string.format("Decoy Can lured %d nearby threat%s.", lured, if lured == 1 then "" else "s"))
		end
		return
	end

	LimbHealthService.MarkPlayerCombatTagged(proj.Thrower)
	local throwMult = if proj.Thrower.Parent then MasteryService.GetBonuses(proj.Thrower).ThrowablePowerMult else 1.0
	if proj.Kind == "ShockBomb" then
		local shockRadius = WorkbenchConfig.ShockRadiusStuds * throwMult
		local shockDmg = WorkbenchConfig.ShockDamage * throwMult
		MonsterComponentService.ApplyShock(proj.Thrower, hitPos, shockRadius, shockDmg, WorkbenchConfig.ShockMonsterStunSec, WorkbenchConfig.ShockPartTearChance)
		for _, char in findVictims(proj.Thrower, hitPos, shockRadius) do
			hurt(char, "UpperTorso", shockDmg, 8.0 * throwMult, 0.0)
			launchRagdoll(char, hitPos)
		end
		MonsterAiService.LaunchRadial(hitPos, shockRadius, WorkbenchConfig.ShockMonsterStunSec, function(position: Vector3): Vector3
			return shockVelocity(position, hitPos)
		end)
		flingLooseParts(hitPos)
		if ev then
			ev:FireAllClients("ShockImpact", hitPos)
		end
		return
	end

	-- Acid: snap the pool to the ground, then keep it damaging
	local ignore = RaycastParams.new()
	ignore.FilterType = Enum.RaycastFilterType.Exclude
	ignore.FilterDescendantsInstances = proj.IgnoreList
	local ground = Workspace:Raycast(hitPos + Vector3.new(0, 1.0, 0), Vector3.new(0, -30, 0), ignore)
	local poolPos = if ground then ground.Position else hitPos

	MonsterComponentService.ApplyAcidSplash(
		proj.Thrower,
		poolPos,
		WorkbenchConfig.AcidSplashRadiusStuds * throwMult,
		WorkbenchConfig.AcidArmorTearDamage * throwMult,
		WorkbenchConfig.AcidBodyDamage * throwMult,
		WorkbenchConfig.AcidSoftenDurationSec
	)
	local now = os.clock()
	table.insert(acidPools, { Thrower = proj.Thrower, Position = poolPos, ExpiresAt = now + WorkbenchConfig.AcidPoolDurationSec, NextTick = now })
	local bundle = remotesRef
	if bundle then
		bundle.MonsterEvent:FireAllClients("AcidSplash", nil, poolPos)
	end
	if ev then
		ev:FireAllClients("AcidImpact", poolPos)
	end
end

local function handleThrowableAction(player: Player, rawAction: unknown, rawTargetPos: unknown, rawCharge: unknown)
	if typeof(rawAction) ~= "string" then
		return
	end
	local st = getState(player)
	if rawAction == "CycleKind" then
		st.ActiveKind = nextStocked(st, st.ActiveKind)
		player:SetAttribute(ATTR.ActiveThrowableKind, st.ActiveKind)
		toast(player, "Info", "Selected throwable [G]: " .. LABELS[st.ActiveKind])
		return
	end

	if rawAction ~= "Throw" then
		return
	end
	local now = os.clock()
	if (now - st.LastThrowAt) < WorkbenchConfig.ThrowCooldownSec then
		return
	end
	local ok, root = isCanThrow(player.Character)
	if not ok or not root or not player.Character then
		return
	end
	if player.Character:GetAttribute("IsDrivingVehicle") == true or player:GetAttribute("IsDrivingVehicle") == true then
		return
	end
	local pHum = player.Character:FindFirstChildOfClass("Humanoid")
	if pHum and pHum.SeatPart and pHum.SeatPart:IsA("VehicleSeat") then
		return
	end
	if ZoneService.IsInSafeShelter(player.Character) then
		toast(player, "Info", "Step outside Safe Shelter to throw tactical gadgets.")
		return
	end

	local kind: ThrowableKind = st.ActiveKind
	if countOf(st, kind) <= 0 then
		kind = nextStocked(st, kind)
		st.ActiveKind = kind
	end
	if countOf(st, kind) <= 0 then
		toast(player, "Info", "No throwables left. Craft some at the Artisan Workbench.")
		return
	end

	st.LastThrowAt = now
	local stock = st :: any
	stock[kind] = countOf(st, kind) - 1
	syncAttributes(player, st)

	local startPos = root.Position + Vector3.new(0, 1.35, 0) + root.CFrame.LookVector * 1.2
	local aimDir = root.CFrame.LookVector
	if typeof(rawTargetPos) == "Vector3" and isFiniteVector(rawTargetPos :: Vector3) then
		local delta = (rawTargetPos :: Vector3) - startPos
		if delta.Magnitude > 0.5 then
			aimDir = delta.Unit
		end
	end

	local speed = if kind == "AcidVial" then WorkbenchConfig.AcidThrowSpeed elseif kind == "ShockBomb" then WorkbenchConfig.ShockThrowSpeed else WorkbenchConfig.DecoyThrowSpeed
	local charge = if typeof(rawCharge) == "number" and rawCharge == rawCharge then math.clamp(rawCharge, 0.0, 1.0) else 0.75
	local chargeMult = 0.42 + 0.78 * charge
	local lobUpY = 12.0 + 12.0 * charge
	local launchVel = aimDir * (speed * chargeMult) + Vector3.new(0, lobUpY, 0)

	local ignores: { Instance } = { player.Character }
	local zf = Workspace:FindFirstChild(ZoneConfig.FallbackLayout.FolderName)
	if zf then
		table.insert(ignores, zf)
	end
	local debris = Workspace:FindFirstChild("SeveredLimbDebris")
	if debris then
		table.insert(ignores, debris)
	end

	table.insert(activeProjectiles, {
		Thrower = player,
		Kind = kind,
		Position = startPos,
		Velocity = launchVel,
		ExpiresAt = now + 4.0,
		IgnoreList = ignores,
	})

	if eventRemote then
		eventRemote:FireAllClients("ThrowArc", startPos, launchVel, kind, player)
	end
end

function ThrowableService.ExportProfileData(player: Player): { [string]: any }
	local st = states[player]
	if not st then
		return {
			DecoyCan = 1,
			AcidVial = 0,
			ShockBomb = 0,
			ActiveKind = "DecoyCan",
		}
	end
	return {
		DecoyCan = st.DecoyCan,
		AcidVial = st.AcidVial,
		ShockBomb = st.ShockBomb,
		ActiveKind = st.ActiveKind,
	}
end

function ThrowableService.ApplyProfileData(player: Player, rawData: unknown)
	local st = getState(player)
	st.DecoyCan = 1
	st.AcidVial = 0
	st.ShockBomb = 0
	st.ActiveKind = "DecoyCan"
	if type(rawData) == "table" then
		local data = rawData :: { [string]: any }
		if type(data.DecoyCan) == "number" and data.DecoyCan == data.DecoyCan then
			st.DecoyCan = math.clamp(math.floor(data.DecoyCan), 0, WorkbenchConfig.ThrowableCaps.DecoyCan)
		end
		if type(data.AcidVial) == "number" and data.AcidVial == data.AcidVial then
			st.AcidVial = math.clamp(math.floor(data.AcidVial), 0, WorkbenchConfig.ThrowableCaps.AcidVial)
		end
		if type(data.ShockBomb) == "number" and data.ShockBomb == data.ShockBomb then
			st.ShockBomb = math.clamp(math.floor(data.ShockBomb), 0, WorkbenchConfig.ThrowableCaps.ShockBomb)
		end
		if table.find(KINDS, data.ActiveKind) then
			st.ActiveKind = data.ActiveKind
		end
	end
	syncAttributes(player, st)
end

function ThrowableService.CleanupPlayer(player: Player)
	states[player] = nil
end

function ThrowableService.Start(survivalRemotes: SurvivalRemoteBundle)
	if started then
		return
	end
	started = true
	remotesRef = survivalRemotes

	local actRem = ensureRemote(survivalRemotes.Folder, WorkbenchConfig.Remotes.ThrowableAction)
	local evRem = ensureRemote(survivalRemotes.Folder, WorkbenchConfig.Remotes.ThrowableEvent)
	actionRemote = actRem
	eventRemote = evRem

	actRem.OnServerEvent:Connect(handleThrowableAction)

	for _, p in Players:GetPlayers() do
		getState(p)
	end
	Players.PlayerAdded:Connect(function(p: Player)
		getState(p)
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		task.delay(20.0, function()
			if not p.Parent then
				ThrowableService.CleanupPlayer(p)
			end
		end)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		stepAcidPools(os.clock())
		local clampedDt = math.min(dt, 0.06)
		local now = os.clock()
		local idx = #activeProjectiles
		while idx >= 1 do
			local proj = activeProjectiles[idx]
			if now >= proj.ExpiresAt then
				resolveImpact(proj, proj.Position)
				table.remove(activeProjectiles, idx)
			else
				local nextVel = proj.Velocity + Vector3.new(0, GRAVITY_Y * clampedDt, 0)
				local stepVec = (proj.Velocity + nextVel) * (0.5 * clampedDt)
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = proj.IgnoreList
				params.IgnoreWater = false

				local hit = Workspace:Raycast(proj.Position, stepVec, params)
				if hit and (hit.Instance == Workspace.Terrain or hit.Instance.CanCollide or hit.Instance:GetAttribute(ATTR.MonsterComponentId) ~= nil) then
					resolveImpact(proj, hit.Position, hit.Normal)
					table.remove(activeProjectiles, idx)
				else
					proj.Position += stepVec
					proj.Velocity = nextVel
				end
			end
			idx -= 1
		end
	end)
end

return ThrowableService
