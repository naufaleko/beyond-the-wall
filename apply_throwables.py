#!/usr/bin/env python3
"""Run from the repo root: python apply_throwables.py
All-or-nothing: if any anchor does not match, no file is written."""
import sys
from pathlib import Path

files, crlf = {}, set()


def load(p):
    if p not in files:
        raw = Path(p).read_bytes().decode("utf-8")
        if "\r\n" in raw:
            crlf.add(p)
        files[p] = raw.replace("\r\n", "\n")
    return files[p]


def rep(p, old, new, count=1):
    src = load(p)
    found = src.count(old)
    if found != count:
        sys.exit(f"STOP {p}: expected {count} match(es), found {found}: {old!r}\nNothing was written.")
    files[p] = src.replace(old, new)


CFG = "src/shared/survival/WorkbenchConfig.luau"
THR = "src/server/survival/ThrowableService.luau"
WBS = "src/server/survival/WorkbenchService.luau"
MCS = "src/server/survival/MonsterComponentService/init.luau"
VFX = "src/server/survival/MonsterAiService/VfxAndProjectiles.luau"
CLI = "src/client/survival/WorkbenchClient.luau"

if "ShockBomb" in load(CFG):
    # Already patched: only repair the line that Luau refuses to parse
    bad = "(st :: any)[kind] = countOf(st, kind) - 1"
    if bad not in load(THR):
        sys.exit("Patch already applied, nothing to repair.")
    rep(THR, bad, "local stock = st :: any\n\tstock[kind] = countOf(st, kind) - 1")
    text = files[THR].replace("\n", "\r\n") if THR in crlf else files[THR]
    Path(THR).write_bytes(text.encode("utf-8"))
    sys.exit("Repaired " + THR)

# ---------------- config ----------------
rep(CFG, 'export type ThrowableKind = "DecoyCan" | "AcidVial"', 'export type ThrowableKind = "DecoyCan" | "AcidVial" | "ShockBomb"')
rep(CFG, "\tAcidVial = 2,\n", "\tAcidVial = 2,\n\tShockBomb = 2,\n")
rep(CFG, "WorkbenchConfig.AcidSoftenTearMult = 1.45\n", """WorkbenchConfig.AcidSoftenTearMult = 1.45

-- Lingering acid pool
WorkbenchConfig.AcidPoolDurationSec = 8.0
WorkbenchConfig.AcidPoolTickSec = 0.75
WorkbenchConfig.AcidTickVitalityDamage = 3.0
WorkbenchConfig.AcidTickLimbDamage = 4.0

-- Stormburst Bomb (electromagnetic blast)
WorkbenchConfig.ShockThrowSpeed = 46.0
WorkbenchConfig.ShockRadiusStuds = 16.0
WorkbenchConfig.ShockDamage = 18.0
WorkbenchConfig.ShockLaunchSpeed = 48.0
WorkbenchConfig.ShockRagdollSec = 3.5
WorkbenchConfig.ShockMonsterStunSec = 3.5
WorkbenchConfig.ShockCountAttribute = "ThrowableShockCount"

-- false = the thrower is immune to their own acid and shock
WorkbenchConfig.ThrowableSelfDamage = true
""")
rep(CFG, '\t"Craft_AcidVial",\n', '\t"Craft_AcidVial",\n\t"Craft_ShockBomb",\n')
rep(CFG, "\tCraft_DecoyCan = table.freeze({\n", """\tCraft_ShockBomb = table.freeze({
		Id = "Craft_ShockBomb",
		DisplayName = "Stormburst Bomb (+1)",
		Category = "gadgets",
		RoleTag = "Throwable [G] EMP Blast (Cap 2)",
		Summary = "Electromagnetic burst that hurls and ragdolls people and staggers monsters.",
		OutputLabel = "+1 Stormburst Bomb",
		OutputKind = "GrantThrowable",
		PermanentHoldForge = false,
		ThrowableKind = "ShockBomb",
		GrantCount = 1,
		ArtisanXp = 32,
		Costs = table.freeze({
			VocalSac_T1 = 1,
			SalvagedPowder_T1 = 2,
		}),
	}) :: WorkbenchRecipeDef,

	Craft_DecoyCan = table.freeze({
""")
rep(CFG, "Shatters on impact to strip 58 ArmorPlate HP and boost melee Tear by +45% for 10 seconds.",
    "Leaves a toxic pool for 8 seconds that burns anyone inside, strips armor and boosts melee Tear.")

# ---------------- workbench service ----------------
CAP_OLD = 'local cap = if tKind == "AcidVial" then WorkbenchConfig.ThrowableCaps.AcidVial else WorkbenchConfig.ThrowableCaps.DecoyCan'
CAP_NEW = "local cap = (WorkbenchConfig.ThrowableCaps :: { [string]: number })[tKind]"
rep(WBS, CAP_OLD, CAP_NEW)

# ---------------- monster VFX: reusable, longer pool ----------------
rep(VFX, "\tbaseColor: Color3\n)\n", "\tbaseColor: Color3,\n\tholdSec: number?\n)\n")
rep(VFX, "\tlocal rng = Random.new()\n", "\tlocal rng = Random.new()\n\tlocal extra = math.max(0.0, (holdSec or 1.75) - 1.75)\n")
rep(VFX, "task.delay(1.75, function()", "task.delay(1.75 + extra, function()")
rep(VFX, "task.delay(2.35, function()", "task.delay(2.35 + extra, function()")
rep(VFX, "Debris:AddItem(poolModel, 3.05)", "Debris:AddItem(poolModel, 3.05 + extra)")
rep(VFX, "\t\tstepAcidProjectiles = stepAcidProjectiles,\n", """\t\tstepAcidProjectiles = stepAcidProjectiles,
		updateAcidGlobTransform = updateAcidGlobTransform,
		retireAcidProjectile = retireAcidProjectile,
		spawnAcidSplashPool = spawnAcidSplashPool,
""")

# ---------------- monster damage + stun ----------------
rep(MCS, "\tsoftenDurationSec: number\n): number\n", "\tsoftenDurationSec: number,\n\tsilent: boolean?\n): number\n")
rep(MCS, "if affected > 0 and attacker and attacker.Parent then", "if not silent and affected > 0 and attacker and attacker.Parent then")
# Measure to the body edge, not the torso center, so big monsters are not missed
rep(MCS, "local dist = (state.Rig.UpperTorso.Position - splashOrigin).Magnitude",
    "local torso = state.Rig.UpperTorso\n\t\tlocal dist = math.max(0.0, (torso.Position - splashOrigin).Magnitude - torso.Size.Magnitude * 0.5)")
rep(MCS, "-- Awards Scout XP server-side", """function MonsterComponentService.ApplyShock(attacker: Player?, origin: Vector3, radius: number, damage: number, stunSec: number): number
	local affected = 0
	local now = Workspace:GetServerTimeNow()
	for model, state in monsters do
		if not state.Alive or not model:IsDescendantOf(Workspace) then
			continue
		end
		local torso = state.Rig.UpperTorso
		local offset = torso.Position - origin
		if offset.Magnitude - torso.Size.Magnitude * 0.5 > radius then
			continue
		end
		affected += 1
		state.LastAttacker = attacker or state.LastAttacker
		state.StaggeredUntil = math.max(state.StaggeredUntil, now + stunSec)
		state.CollapseUntil = math.max(state.CollapseUntil, now + stunSec)
		state.Health = math.max(0.0, state.Health - damage)
		recomputeSummary(state)
		syncModelAttributes(state)
		local away = Vector3.new(offset.X, 0, offset.Z)
		local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		MonsterRigBuilder.ApplyImpactImpulse(state.Rig, state.Rig.LowerTorso, (dir + Vector3.new(0, 0.6, 0)).Unit, 40.0)
		if state.OnDamaged then
			state.OnDamaged(model, attacker)
		end
		if state.Health <= 0.0 then
			dropsAndCarve.triggerDeath(state, attacker)
		end
	end
	return affected
end

-- Awards Scout XP server-side""")

# ---------------- throwable service ----------------
rep(THR, 'local LimbConfig = require(Shared:WaitForChild("LimbConfig"))\n', """local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local MonsterConfig = require(Shared:WaitForChild("survival"):WaitForChild("MonsterConfig"))
""")
rep(THR, 'local ZoneService = require(script.Parent:WaitForChild("ZoneService"))\n', """local ZoneService = require(script.Parent:WaitForChild("ZoneService"))
local PartyService = require(script.Parent:WaitForChild("PartyService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local vfxFactory = require(script.Parent:WaitForChild("MonsterAiService"):WaitForChild("VfxAndProjectiles")) :: any
""")
rep(THR, "\tAcidVial: number,\n\tActiveKind", "\tAcidVial: number,\n\tShockBomb: number,\n\tActiveKind")
rep(THR, "\tIgnoreList: { Instance },\n}", "\tIgnoreList: { Instance },\n\tGlob: any,\n}")

# Replace state sync, lookup and grant logic for three kinds
src = load(THR)
a = src.index("local function syncAttributes")
b = src.index("local function isFiniteVector")
files[THR] = src[:a] + """local KINDS: { ThrowableKind } = { "DecoyCan", "AcidVial", "ShockBomb" }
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
	local stock = st :: any
	stock[kind] = nextVal
	if kind ~= "DecoyCan" then
		st.ActiveKind = kind
	end
	syncAttributes(player, st)
	return nextVal - cur
end

""" + src[b:]

# Hazards and impacts
src = load(THR)
a = src.index("local function resolveImpact")
b = src.index("local function handleThrowableAction")
files[THR] = src[:a] + """type AcidPool = { Thrower: Player, Position: Vector3, ExpiresAt: number, NextTick: number }

local acidPools: { AcidPool } = {}
local fxState: any = { RemotesRef = nil, AcidProjectiles = {} }
local ACID_COLOR = Color3.fromRGB(110, 255, 48)
local LIMBS = { "LeftLowerLeg", "RightLowerLeg", "LowerTorso", "UpperTorso" }

local function getFxFolder(): Instance
	return Workspace:FindFirstChild(MonsterConfig.FolderName) or Workspace
end

local acidFx = vfxFactory(fxState, {
	getMonsterFolder = getFxFolder,
	sampleGroundY = function(_pos: Vector3, fallbackY: number): number
		return fallbackY
	end,
})

-- Reuses the monster spit glob so the thrown vial looks identical in flight
local function spawnPlayerGlob(startPos: Vector3, velocity: Vector3): any
	local origin = Instance.new("Part")
	origin.Position = startPos
	acidFx.spawnAcidGlob({
		Rig = { HeadPivot = origin, Model = nil },
		Species = {
			Id = "PlayerVial",
			AcidColor = ACID_COLOR,
			SpitProjectileSpeed = WorkbenchConfig.AcidThrowSpeed,
			SpitDamage = 0,
			SpitLimbDamage = 0,
			SpitBleedRate = 0,
			SpitSplashRadius = WorkbenchConfig.AcidSplashRadiusStuds,
		},
	}, startPos + velocity)
	origin:Destroy()
	local glob = table.remove(fxState.AcidProjectiles)
	if glob then
		glob.Position = startPos
		glob.Velocity = velocity
	end
	return glob
end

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
		if model:GetAttribute(LimbConfig.IsDeadAttribute) == true or ZoneService.IsInSafeShelter(model) then
			continue
		end
		local victim = Players:GetPlayerFromCharacter(model)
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

local function launchRagdoll(char: Model, origin: Vector3)
	local root = char:FindFirstChild("LowerTorso")
	if not root or not root:IsA("BasePart") then
		return
	end
	local offset = root.Position - origin
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local dir = ((if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis) + Vector3.new(0, 0.7, 0)).Unit
	local power = WorkbenchConfig.ShockLaunchSpeed * math.clamp(1.1 - offset.Magnitude / WorkbenchConfig.ShockRadiusStuds * 0.5, 0.5, 1.0)

	local untilTime = Workspace:GetServerTimeNow() + WorkbenchConfig.ShockRagdollSec
	char:SetAttribute("ShockedUntil", untilTime)
	RagdollRigSetup.SetCharacterMode(char, "FullRagdoll")

	-- Short wait so the network owner has released the joints before the impulse
	task.delay(0.12, function()
		for _, part in char:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				part:ApplyImpulse(dir * (part.Mass * power))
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
	if proj.Kind == "ShockBomb" then
		MonsterComponentService.ApplyShock(proj.Thrower, hitPos, WorkbenchConfig.ShockRadiusStuds, WorkbenchConfig.ShockDamage, WorkbenchConfig.ShockMonsterStunSec)
		for _, char in findVictims(proj.Thrower, hitPos, WorkbenchConfig.ShockRadiusStuds) do
			hurt(char, "UpperTorso", WorkbenchConfig.ShockDamage, 8.0, 0.0)
			launchRagdoll(char, hitPos)
		end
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
	local normal = if ground then ground.Normal else (hitNormal or Vector3.yAxis)

	if proj.Glob then
		acidFx.retireAcidProjectile(proj.Glob)
	end
	acidFx.spawnAcidSplashPool(poolPos, normal, proj.Velocity, WorkbenchConfig.AcidSplashRadiusStuds, ACID_COLOR, WorkbenchConfig.AcidPoolDurationSec)
	MonsterComponentService.ApplyAcidSplash(
		proj.Thrower,
		poolPos,
		WorkbenchConfig.AcidSplashRadiusStuds,
		WorkbenchConfig.AcidArmorTearDamage,
		WorkbenchConfig.AcidBodyDamage,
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

""" + src[b:]

# Cycle, consume and throw
src = load(THR)
a = src.index('\tif rawAction == "CycleKind" then')
b = src.index('\tif rawAction ~= "Throw" then')
files[THR] = src[:a] + """\tif rawAction == "CycleKind" then
		st.ActiveKind = nextStocked(st, st.ActiveKind)
		player:SetAttribute(ATTR.ActiveThrowableKind, st.ActiveKind)
		toast(player, "Info", "Selected throwable [G]: " .. LABELS[st.ActiveKind])
		return
	end

""" + src[b:]

src = load(THR)
a = src.index("\tlocal kind = st.ActiveKind\n")
b = src.index("\tlocal startPos = root.Position")
files[THR] = src[:a] + """\tlocal kind: ThrowableKind = st.ActiveKind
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

""" + src[b:]

rep(THR, 'local speed = if kind == "AcidVial" then WorkbenchConfig.AcidThrowSpeed else WorkbenchConfig.DecoyThrowSpeed',
    'local speed = if kind == "AcidVial" then WorkbenchConfig.AcidThrowSpeed elseif kind == "ShockBomb" then WorkbenchConfig.ShockThrowSpeed else WorkbenchConfig.DecoyThrowSpeed')
rep(THR, "\t\tIgnoreList = ignores,\n\t})", '\t\tIgnoreList = ignores,\n\t\tGlob = if kind == "AcidVial" then spawnPlayerGlob(startPos, launchVel) else nil,\n\t})')

# Profile save / load
rep(THR, "\t\t\tAcidVial = 0,\n\t\t\tActiveKind", "\t\t\tAcidVial = 0,\n\t\t\tShockBomb = 0,\n\t\t\tActiveKind")
rep(THR, "\t\tAcidVial = st.AcidVial,\n", "\t\tAcidVial = st.AcidVial,\n\t\tShockBomb = st.ShockBomb,\n")
rep(THR, "\tst.AcidVial = 0\n", "\tst.AcidVial = 0\n\tst.ShockBomb = 0\n")
rep(THR, 'if data.ActiveKind == "AcidVial" or data.ActiveKind == "DecoyCan" then', """if type(data.ShockBomb) == "number" and data.ShockBomb == data.ShockBomb then
			st.ShockBomb = math.clamp(math.floor(data.ShockBomb), 0, WorkbenchConfig.ThrowableCaps.ShockBomb)
		end
		if table.find(KINDS, data.ActiveKind) then""")

# Heartbeat
rep(THR, "\t\tif #activeProjectiles == 0 then\n\t\t\treturn\n\t\tend\n", "\t\tstepAcidPools(os.clock())\n")
rep(THR, "resolveImpact(proj, hit.Position)\n", "resolveImpact(proj, hit.Position, hit.Normal)\n")
rep(THR, "\t\t\t\t\tproj.Velocity = nextVel\n", """\t\t\t\t\tproj.Velocity = nextVel
					if proj.Glob then
						proj.Glob.Position = proj.Position
						proj.Glob.Velocity = nextVel
						acidFx.updateAcidGlobTransform(proj.Glob, os.clock())
					end
""")

# ---------------- client ----------------
rep(CLI, "local GRAVITY_Y = -64.0\n", """local GRAVITY_Y = -64.0
local SHOCK_COLOR = Color3.fromRGB(80, 190, 255)

local function toKind(raw: unknown): ThrowableKind
	return if raw == "AcidVial" then "AcidVial" elseif raw == "ShockBomb" then "ShockBomb" else "DecoyCan"
end
""")
rep(CLI, "local function computeCrosshairAimPoint", """local function spawnShockBlast(pos: Vector3)
	local function fx(shape: Enum.PartType, size: Vector3, cf: CFrame, transparency: number): Part
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = cf
		p.Color = SHOCK_COLOR
		p.Material = Enum.Material.Neon
		p.Transparency = transparency
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = Workspace
		return p
	end

	local radius = WorkbenchConfig.ShockRadiusStuds
	local dome = fx(Enum.PartType.Ball, Vector3.one * 2, CFrame.new(pos), 0.2)
	local light = Instance.new("PointLight")
	light.Color = SHOCK_COLOR
	light.Brightness = 8
	light.Range = radius * 2
	light.Parent = dome
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(dome, info, { Size = Vector3.one * radius * 2, Transparency = 1 }):Play()
	TweenService:Create(light, info, { Brightness = 0 }):Play()
	Debris:AddItem(dome, 0.5)
	spawnImpactRing(pos, SHOCK_COLOR, radius, 0.6)

	-- Jagged lightning arcs, re-rolled a few times so they crackle
	task.spawn(function()
		local rng = Random.new()
		for _ = 1, 5 do
			for _ = 1, 9 do
				local from = pos + Vector3.new(0, 1, 0)
				local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.1, 0.8), rng:NextNumber(-1, 1)).Unit
				for _ = 1, 4 do
					local to = from + dir * radius * 0.22 + rng:NextUnitVector() * 1.4
					local seg = fx(Enum.PartType.Block, Vector3.new(0.14, 0.14, (to - from).Magnitude), CFrame.lookAt((from + to) * 0.5, to), 0.05)
					Debris:AddItem(seg, 0.09)
					from = to
				end
			end
			task.wait(0.09)
		end
	end)

	playWorldImpactSfx(pos, "rbxasset://sounds/impact_explosion_03.mp3", 1.5, 0.8)
	playWorldImpactSfx(pos, "rbxasset://sounds/electronicpingshort.wav", 0.4, 0.9)
end

local function computeCrosshairAimPoint""")

# Flight prop (acid is drawn by the server glob)
rep(CLI, '\tlocal prop = Instance.new("Part")\n\tprop.Name = "VisualThrowable_"',
    '\tif kind == "AcidVial" then\n\t\treturn\n\tend\n\tlocal prop = Instance.new("Part")\n\tprop.Name = "VisualThrowable_"')
rep(CLI, 'if kind == "AcidVial" then\n\t\t-- Simple round glass orb for Acid Vial', 'if kind == "ShockBomb" then\n\t\t-- Charged orb for Stormburst Bomb')
rep(CLI, "\t\tprop.Color = COLORS.AcidLime\n", "\t\tprop.Color = SHOCK_COLOR\n")

# Held prop, arming, aim preview
rep(CLI, '\t\tif kind == "AcidVial" then\n\t\t\tbody.Shape', '\t\tif kind ~= "DecoyCan" then\n\t\t\tbody.Shape')
rep(CLI, "body.Color = COLORS.AcidLime", 'body.Color = if kind == "ShockBomb" then SHOCK_COLOR else COLORS.AcidLime')
rep(CLI, "if (decoyCnt + acidCnt) <= 0 then", "if (decoyCnt + acidCnt + getIntAttr(localPlayer, WorkbenchConfig.ShockCountAttribute, 0)) <= 0 then")
rep(CLI, 'ensureHeldProp(if rawKind == "AcidVial" then "AcidVial" else "DecoyCan")', "ensureHeldProp(toKind(rawKind))")
rep(CLI, 'local kind: ThrowableKind = if rawKind == "AcidVial" then "AcidVial" else "DecoyCan"', "local kind: ThrowableKind = toKind(rawKind)", 2)
rep(CLI, 'local col = if kind == "AcidVial" then COLORS.AcidLime else COLORS.SignalOrange',
    'local col = if kind == "AcidVial" then COLORS.AcidLime elseif kind == "ShockBomb" then SHOCK_COLOR else COLORS.SignalOrange')
rep(CLI, 'local speed = if kind == "AcidVial" then WorkbenchConfig.AcidThrowSpeed else WorkbenchConfig.DecoyThrowSpeed',
    'local speed = if kind == "AcidVial" then WorkbenchConfig.AcidThrowSpeed elseif kind == "ShockBomb" then WorkbenchConfig.ShockThrowSpeed else WorkbenchConfig.DecoyThrowSpeed')
rep(CLI, 'local ringDiam = if kind == "AcidVial" then (WorkbenchConfig.AcidSplashRadiusStuds * 0.65) else 5.5',
    'local ringDiam = if kind == "AcidVial" then (WorkbenchConfig.AcidSplashRadiusStuds * 0.65) elseif kind == "ShockBomb" then WorkbenchConfig.ShockRadiusStuds else 5.5')

# HUD
rep(CLI, 'local curCnt = if kind == "AcidVial" then acidCnt else decoyCnt',
    'local shockCnt = getIntAttr(localPlayer, WorkbenchConfig.ShockCountAttribute, 0)\n\t\tlocal curCnt = if kind == "AcidVial" then acidCnt elseif kind == "ShockBomb" then shockCnt else decoyCnt')
rep(CLI, 'local capCnt = if kind == "AcidVial" then WorkbenchConfig.ThrowableCaps.AcidVial else WorkbenchConfig.ThrowableCaps.DecoyCan',
    "local capCnt = (WorkbenchConfig.ThrowableCaps :: { [string]: number })[kind]")
rep(CLI, '\t\tthrowQtyLbl.Text = string.format("%d/%d", curCnt, capCnt)\n', """\t\tif kind == "ShockBomb" then
			throwNameLbl.Text = if throwableArmed then "[ARMED] Stormburst" else "[G] Stormburst"
			throwSubLbl.Text = if throwableArmed then "HOLD TO AIM" else "EMP Blast"
			throwBtnStroke.Color = SHOCK_COLOR
			throwQtyLbl.TextColor3 = SHOCK_COLOR
		end
		throwQtyLbl.Text = string.format("%d/%d", curCnt, capCnt)
""")
rep(CLI, "\t\tATTR.ActiveThrowableKind,\n", "\t\tATTR.ActiveThrowableKind,\n\t\tWorkbenchConfig.ShockCountAttribute,\n")

# Workbench stock
rep(CLI, 'local attr = if tKind == "AcidVial" then ATTR.ThrowableAcidCount else ATTR.ThrowableDecoyCount',
    'local attr = if tKind == "AcidVial" then ATTR.ThrowableAcidCount elseif tKind == "ShockBomb" then WorkbenchConfig.ShockCountAttribute else ATTR.ThrowableDecoyCount')
rep(CLI, CAP_OLD, CAP_NEW)

# Events
rep(CLI, 'local tKind: ThrowableKind = if arg3 == "AcidVial" then "AcidVial" else "DecoyCan"', "local tKind: ThrowableKind = toKind(arg3)")
rep(CLI, "\t\t\tspawnImpactRing(arg1, COLORS.AcidLime, WorkbenchConfig.AcidSplashRadiusStuds, 0.85)\n", "")
rep(CLI, '\t\telseif kind == "AcidImpact"', '\t\telseif kind == "ShockImpact" and typeof(arg1) == "Vector3" then\n\t\t\tspawnShockBlast(arg1)\n\t\telseif kind == "AcidImpact"')

for path, text in files.items():
    if path in crlf:
        text = text.replace("\n", "\r\n")
    Path(path).write_bytes(text.encode("utf-8"))
    print("patched", path)
print("Done.")
