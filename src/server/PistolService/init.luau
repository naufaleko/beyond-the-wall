--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))

local LimbHealthService = require(script.Parent:WaitForChild("LimbHealthService"))
local RagdollRigSetup = require(script.Parent:WaitForChild("RagdollRigSetup"))
local SurvivalServer = script.Parent:WaitForChild("survival")
local CloudModelLoader = require(SurvivalServer:WaitForChild("CloudModelLoader"))
local MasteryService = require(SurvivalServer:WaitForChild("MasteryService"))
local MonsterComponentService = require(SurvivalServer:WaitForChild("MonsterComponentService"))

type LimbName = LimbTypes.LimbName
type RemoteBundle = CharacterRemotes.RemoteBundle
type BulletImpactPayload = WeaponConfig.BulletImpactPayload
type WeaponStats = WeaponConfig.WeaponStats
type CombatHooks = SurvivalTypes.CombatHooks
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

local ATTR = SurvivalTypes.Attributes

type CharacterHitAggregate = {
	Limb: LimbName,
	Dir: Vector3,
	HitPoint: Vector3,
	Impact: BulletImpactPayload,
	IsHeadshot: boolean,
	IsTorso: boolean,
	Severed: boolean,
	ShotDistance: number,
	GrazedGuard: boolean,
}

type PendingVisualEntry = {
	HitPoint: Vector3,
	HitNormal: Vector3,
	HitCharacter: Model?,
	HitMatName: string,
	IsHeadHit: boolean,
	IsFirstPellet: boolean,
	HitLimb: LimbName?,
	ShotDistance: number,
	AudioPrio: number,
}

local PistolService = {}

local DEFAULT_LOADOUT: { string } = table.freeze({ "BlockPistol" })
local PRELOAD_FIREARMS: { string } = table.freeze({ "BlockPistol", "BlockShotgun", "BlockSMG", "HeavySniper" })
local RIGHT_ARM_NAMES: { string } = table.freeze({ "RightUpperArm", "RightLowerArm", "RightHand" })
local LEFT_ARM_NAMES: { string } = table.freeze({ "LeftUpperArm", "LeftLowerArm", "LeftHand" })
local LEFT_ARM_TRAUMA_RELOAD_SLOW = 1.45
local WALK_SETTLED_SPEED_MAX = 9.6

local lastFireTime: { [Player]: number } = {}
local lastFastMoveAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local painStumbleSeqByChar: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local combatHooks: CombatHooks = {}
local survivalRemotesRef: SurvivalRemoteBundle? = nil
local survivalRemotesBound = false
-- Weak keys so destroyed tools (death/respawn) drop their pending reload tokens automatically
local reloadTokens: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any

function PistolService.SetCombatHooks(hooks: CombatHooks)
	combatHooks = hooks
end

local function isRightArmSevered(char: Model): boolean
	for _, partName in RIGHT_ARM_NAMES do
		local part = char:FindFirstChild(partName)
		if part and part:GetAttribute("LimbSevered") == true then
			return true
		end
	end
	return false
end

local function isLeftArmSevered(char: Model): boolean
	for _, partName in LEFT_ARM_NAMES do
		local part = char:FindFirstChild(partName)
		if part and part:GetAttribute("LimbSevered") == true then
			return true
		end
	end
	return false
end

local function readArmRatio(char: Model, attrName: string, armNames: { string }): number
	local raw = char:GetAttribute(attrName)
	if typeof(raw) == "number" and raw == raw then
		return math.clamp(raw, 0.0, 1.0)
	end
	local worst = 1.0
	for _, pName in armNames do
		local part = char:FindFirstChild(pName)
		if part and part:IsA("BasePart") then
			if part:GetAttribute("LimbSevered") == true then
				return 0.0
			end
			local hp = part:GetAttribute("LimbHealth")
			local maxHp = part:GetAttribute("LimbMaxHealth")
			if typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0 then
				worst = math.min(worst, math.clamp(hp / maxHp, 0.0, 1.0))
			end
		end
	end
	return worst
end

local function toastPlayer(player: Player?, category: string, message: string)
	local bundle = survivalRemotesRef
	if bundle and player and player.Parent then
		bundle.SurvivalToast:FireClient(player, category, message)
	end
end

local function notifyGunshotNoise(shooter: Player, origin: Vector3, radiusStuds: number, weaponId: string)
	local hook = combatHooks.OnGunshotNoise
	if not hook then
		return
	end
	local ok, err = pcall(hook, shooter, origin, radiusStuds, weaponId)
	if not ok then
		warn("[PistolService] OnGunshotNoise hook failed: " .. tostring(err))
	end
end

local function getReserveAmmo(player: Player, ammoType: string, fallbackMax: number): number
	local hook = combatHooks.GetReserveAmmo
	if hook then
		local ok, count = pcall(hook, player, ammoType)
		if ok and typeof(count) == "number" and count == count then
			return math.max(0, math.floor(count))
		end
	end
	if player:GetAttribute("BackpackManagedLoadout") == true then
		return 0
	end
	return fallbackMax
end

local function consumeReserveAmmo(player: Player, ammoType: string, requested: number): number
	if requested <= 0 then
		return 0
	end
	local hook = combatHooks.ConsumeReserveAmmo
	if hook then
		local ok, taken = pcall(hook, player, ammoType, requested)
		if ok and typeof(taken) == "number" and taken == taken then
			return math.max(0, math.floor(taken))
		end
	end
	if player:GetAttribute("BackpackManagedLoadout") == true then
		return 0
	end
	return requested
end

local function isShooterIncapacitated(char: Model): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	if char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return true
	end
	local downed = LimbHealthService.IsDowned(char)
	if downed then
		return true
	end
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		return true
	end
	if char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	return isRightArmSevered(char)
end

-- Studio-placed guns may lack runtime ammo attributes; seed them from live stats on first use
local function readAmmoInMag(tool: Tool, stats: WeaponStats): number
	local raw = tool:GetAttribute(ATTR.AmmoInMag)
	if typeof(raw) == "number" and raw == raw then
		return math.max(0, math.floor(raw))
	end
	tool:SetAttribute(ATTR.AmmoInMag, stats.MagSize)
	tool:SetAttribute(ATTR.IsReloading, false)
	return stats.MagSize
end

local function canDamageCharacter(shooterChar: Model?, victimChar: Model): boolean
	local gate = combatHooks.IsPvpAllowed
	if not gate or not shooterChar then
		return true
	end
	local ok, allowed = pcall(gate, shooterChar, victimChar)
	-- Fail open on hook errors so a broken law module never makes guns silently useless during playtests
	return not ok or allowed == true
end

local function notifyAttackLanded(shooter: Player, victimChar: Model, damage: number, isLethal: boolean)
	local hook = combatHooks.OnAttackLanded
	if not hook then
		return
	end
	local ok, err = pcall(hook, shooter, victimChar, damage, isLethal)
	if not ok then
		warn("[PistolService] OnAttackLanded hook failed: " .. tostring(err))
	end
end

local function isCharacterDying(char: Model): boolean
	if char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return true
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.Health <= 0
end

local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < math.huge
		and math.abs(v.Y) < math.huge
		and math.abs(v.Z) < math.huge
end


local WeaponBuilder = require(script.WeaponBuilder)

function PistolService.BuildWeaponTool(weaponId: string): Tool
	return WeaponBuilder.buildWeaponTool(weaponId)
end

function PistolService.GiveToPlayer(player: Player)
	WeaponBuilder.giveToPlayer(player)
end

local function findEquippedBallisticGun(char: Model): Tool?
	for _, child in char:GetChildren() do
		if WeaponConfig.IsBallisticGun(child) then
			return child :: Tool
		end
	end
	return nil
end

local function resolveServerGunAndMuzzle(shooter: Player): (Tool?, Vector3?, Vector3?)
	local char = shooter.Character
	if not char then
		return nil, nil, nil
	end
	local tool = findEquippedBallisticGun(char)
	if not tool then
		return nil, nil, nil
	end

	local muzzlePos: Vector3? = nil
	local muzzleAtt = tool:FindFirstChild("MuzzlePoint", true)
	if muzzleAtt and muzzleAtt:IsA("Attachment") then
		muzzlePos = muzzleAtt.WorldPosition
	else
		local barrelPart = tool:FindFirstChild("BarrelTip")
			or tool:FindFirstChild("Frame")
			or tool:FindFirstChild("Handle")
		if barrelPart and barrelPart:IsA("BasePart") then
			muzzlePos = barrelPart.Position + barrelPart.CFrame.LookVector * (barrelPart.Size.Z * 0.5)
		end
	end

	if not muzzlePos then
		return nil, nil, nil
	end

	-- Prevent shooting through thin walls when barrel clips into geometry ahead of head/torso
	local head = char:FindFirstChild("Head") or char:FindFirstChild("UpperTorso")
	local rayOrigin = muzzlePos
	if head and head:IsA("BasePart") then
		local toMuzzle = muzzlePos - head.Position
		if toMuzzle.Magnitude > 0.1 then
			local wallIgnore: { Instance } = { char }
			RigUtils.AppendPartyCharactersToIgnore(char, wallIgnore)
			local wallParams = RaycastParams.new()
			wallParams.FilterType = Enum.RaycastFilterType.Exclude
			wallParams.FilterDescendantsInstances = wallIgnore
			wallParams.IgnoreWater = true
			if Workspace:Raycast(head.Position, toMuzzle, wallParams) then
				rayOrigin = head.Position
			end
		end
	end

	return tool, muzzlePos, rayOrigin
end

local function applyConeSpread(baseDir: Vector3, spreadDeg: number): Vector3
	if spreadDeg <= 0.01 then
		return baseDir
	end
	local spreadRad = math.rad(spreadDeg)
	local theta = math.random() * math.pi * 2.0
	local radius = math.sqrt(math.random()) * math.tan(spreadRad)
	local basis = CFrame.lookAt(Vector3.zero, baseDir)
	local offset = basis.RightVector * (math.cos(theta) * radius) + basis.UpVector * (math.sin(theta) * radius)
	return (baseDir + offset).Unit
end

local function resolveReloadSpeedMult(player: Player): number
	local hook = combatHooks.GetReloadSpeedMult
	if not hook then
		return 1.0
	end
	local ok, value = pcall(hook, player)
	if ok and typeof(value) == "number" and value == value and value > 0 then
		return math.clamp(value, 0.25, 4.0)
	end
	return 1.0
end

local function startReload(player: Player)
	local char = player.Character
	if not char or isShooterIncapacitated(char) then
		return
	end
	local tool = findEquippedBallisticGun(char)
	if not tool or tool:GetAttribute(ATTR.IsReloading) == true then
		return
	end

	local stats = WeaponConfig.ReadFromTool(tool)
	if stats.TwoHandedLongGun and isLeftArmSevered(char) then
		toastPlayer(player, "Danger", "Cannot reload a two-handed firearm with a severed support arm.")
		return
	end
	local curInMag = readAmmoInMag(tool, stats)
	if curInMag >= stats.MagSize then
		return
	end
	local infAmmo = player:GetAttribute("DevInfiniteAmmo") == true
	if not infAmmo and getReserveAmmo(player, stats.AmmoType, stats.MagSize) <= 0 then
		toastPlayer(player, "Danger", string.format("No %s reserve ammo left!", stats.AmmoType))
		return
	end

	local token = (reloadTokens[tool] or 0) + 1
	reloadTokens[tool] = token
	local leftArmRatio = readArmRatio(char, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
	local traumaSlow = if leftArmRatio <= 0.35 or isLeftArmSevered(char) then LEFT_ARM_TRAUMA_RELOAD_SLOW else 1.0
	local upgRaw = tool:GetAttribute("WeaponUpgradeTier")
	local upgTier = if typeof(upgRaw) == "number" then math.floor(upgRaw) else 0
	local upgDef = if upgTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTier) else nil
	local upgSpeedMult = if upgDef then upgDef.SpeedMult else 1.0
	local effectiveReloadSec = (stats.ReloadTime * traumaSlow) / (resolveReloadSpeedMult(player) * upgSpeedMult)
	tool:SetAttribute("ActiveReloadDuration", effectiveReloadSec)
	tool:SetAttribute(ATTR.IsReloading, true)

	-- Unequipping mid-reload cancels it (no refill), matching how the HUD reads the IsReloading attribute
	local cancelConn: RBXScriptConnection? = nil
	cancelConn = tool.AncestryChanged:Connect(function()
		if tool.Parent ~= char and reloadTokens[tool] == token then
			reloadTokens[tool] = token + 1
			tool:SetAttribute(ATTR.IsReloading, false)
			if cancelConn then
				cancelConn:Disconnect()
			end
		end
	end)

	task.delay(effectiveReloadSec, function()
		if cancelConn then
			cancelConn:Disconnect()
		end
		if reloadTokens[tool] ~= token or tool.Parent == nil or not player.Parent then
			return
		end
		reloadTokens[tool] = nil
		local liveStats = WeaponConfig.ReadFromTool(tool)
		local liveCur = readAmmoInMag(tool, liveStats)
		local needed = math.max(0, liveStats.MagSize - liveCur)
		local pulled = if player:GetAttribute("DevInfiniteAmmo") == true
			then needed
			else consumeReserveAmmo(player, liveStats.AmmoType, needed)
		tool:SetAttribute(ATTR.AmmoInMag, liveCur + pulled)
		tool:SetAttribute(ATTR.IsReloading, false)
	end)
end

-- Instantly moves a slice of rounds from Reserve into the equipped gun's magazine on Perfect Dodge (zero magic bullets)
function PistolService.TacticalTopUpMagazine(char: Model, fraction: number): number
	local tool = findEquippedBallisticGun(char)
	if not tool then
		return 0
	end
	local player = Players:GetPlayerFromCharacter(char)
	local stats = WeaponConfig.ReadFromTool(tool)
	local current = readAmmoInMag(tool, stats)
	if current >= stats.MagSize and tool:GetAttribute(ATTR.IsReloading) ~= true then
		return 0
	end

	local want = math.min(stats.MagSize - current, math.max(2, math.ceil(stats.MagSize * math.clamp(fraction, 0.1, 1.0))))
	local pulled = if player
		then consumeReserveAmmo(player, stats.AmmoType, want)
		else want

	if pulled <= 0 then
		return 0
	end

	-- Invalidate any pending reload timer cleanly once reserve rounds transfer in
	reloadTokens[tool] = (reloadTokens[tool] or 0) + 1
	local nextAmmo = math.min(stats.MagSize, current + pulled)
	tool:SetAttribute(ATTR.AmmoInMag, nextAmmo)
	tool:SetAttribute(ATTR.IsReloading, false)
	local prevSeq = tool:GetAttribute("LastTacticalTopUpSeq")
	local nextSeq = (if typeof(prevSeq) == "number" then prevSeq else 0) + 1
	tool:SetAttribute("LastTacticalTopUpSeq", nextSeq)
	return nextAmmo - current
end

-- CQB melee stuffing (<= 5.5 studs): cancels active reload and jolts shooter aim via CqbAimPunchSeq
function PistolService.InterruptShooterOnCloseMelee(victimChar: Model, attackerPos: Vector3)
	local root = victimChar:FindFirstChild("HumanoidRootPart") or victimChar:FindFirstChild("UpperTorso")
	if root and root:IsA("BasePart") and (root.Position - attackerPos).Magnitude > 6.2 then
		return
	end
	local tool = findEquippedBallisticGun(victimChar)
	if not tool then
		return
	end
	if tool:GetAttribute(ATTR.IsReloading) == true then
		reloadTokens[tool] = (reloadTokens[tool] or 0) + 1
		tool:SetAttribute(ATTR.IsReloading, false)
	end
	local prevSeq = victimChar:GetAttribute(ATTR.CqbAimPunchSeq)
	local nextSeq = (if typeof(prevSeq) == "number" then prevSeq else 0) + 1
	victimChar:SetAttribute(ATTR.CqbAimPunchSeq, nextSeq)
end

function PistolService.HasLoadedExecutionGun(actorChar: Model): boolean
	local tool = findEquippedBallisticGun(actorChar)
	if not tool or tool:GetAttribute(ATTR.IsReloading) == true then
		return false
	end
	local stats = WeaponConfig.ReadFromTool(tool)
	if stats.TwoHandedLongGun and isLeftArmSevered(actorChar) then
		return false
	end
	return readAmmoInMag(tool, stats) >= 1
end

function PistolService.TryConsumeRoundForExecution(actor: Player, actorChar: Model): (boolean, string, number)
	local tool, muzzlePos = resolveServerGunAndMuzzle(actor)
	if not tool or tool.Parent ~= actorChar or tool:GetAttribute(ATTR.IsReloading) == true then
		return false, "BlockPistol", 0
	end
	local stats = WeaponConfig.ReadFromTool(tool)
	if stats.TwoHandedLongGun and isLeftArmSevered(actorChar) then
		return false, stats.WeaponId, 0
	end
	local cur = readAmmoInMag(tool, stats)
	local infAmmo = actor:GetAttribute("DevInfiniteAmmo") == true
	if cur <= 0 and not infAmmo then
		return false, stats.WeaponId, 0
	end
	if not infAmmo then
		tool:SetAttribute(ATTR.AmmoInMag, cur - 1)
	end
	local noisePos = muzzlePos or (if actorChar.PrimaryPart then actorChar.PrimaryPart.Position else Vector3.zero)
	notifyGunshotNoise(actor, noisePos, stats.NoiseRadiusStuds, stats.WeaponId)
	return true, stats.WeaponId, stats.NoiseRadiusStuds
end

function PistolService.BindSurvivalRemotes(survivalRemotes: SurvivalRemoteBundle)
	survivalRemotesRef = survivalRemotes
	if survivalRemotesBound then
		return
	end
	survivalRemotesBound = true
	survivalRemotes.ReloadRequest.OnServerEvent:Connect(function(player: Player)
		startReload(player)
	end)
end

function PistolService.Start(remotes: RemoteBundle)
	CloudModelLoader.PreloadKeys(PRELOAD_FIREARMS, "Firearms_AlbedoDecal")

	local function bindPlayerTool(player: Player)
		player.CharacterAdded:Connect(function(_char: Model)
			task.delay(0.4, PistolService.GiveToPlayer, player)
		end)
		if player.Character then
			task.delay(0.4, PistolService.GiveToPlayer, player)
		end
	end

	for _, player in Players:GetPlayers() do
		bindPlayerTool(player)
	end
	Players.PlayerAdded:Connect(bindPlayerTool)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastFireTime[player] = nil
	end)

	-- Client sends exact aimed world point + viewport ray; server validates camera proximity and fires dead-on crosshair
	remotes.PistolFire.OnServerEvent:Connect(function(
		shooter: Player,
		rawTargetPoint: unknown,
		rawCamOrigin: unknown,
		rawCamDir: unknown,
		rawHintHitPart: unknown
	)
		if typeof(rawTargetPoint) ~= "Vector3" then
			return
		end
		local targetPoint = rawTargetPoint :: Vector3
		if not isFiniteVector(targetPoint) then
			return
		end

		local gunTool, muzzlePos, muzzleRayOrigin = resolveServerGunAndMuzzle(shooter)
		if not gunTool or not muzzlePos or not muzzleRayOrigin then
			return
		end

		-- Read live Tool attributes per shot so custom weapons & live Studio tweaks apply immediately
		local stats = WeaponConfig.ReadFromTool(gunTool)

		local shooterChar = shooter.Character
		if not shooterChar or isShooterIncapacitated(shooterChar) then
			return
		end
		if stats.TwoHandedLongGun and isLeftArmSevered(shooterChar) then
			return
		end
		local leftArmRatio = readArmRatio(shooterChar, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
		local isPumpOrBolt = stats.WeaponId == "BlockShotgun" or stats.WeaponId == "HeavySniper"
		local pumpSlow = if isPumpOrBolt and leftArmRatio <= 0.35 then LEFT_ARM_TRAUMA_RELOAD_SLOW else 1.0

		local now = os.clock()
		local last = lastFireTime[shooter] or 0
		if (now - last) < (stats.FireRate * pumpSlow * 0.85) then
			return
		end
		lastFireTime[shooter] = now
		-- Server owns the magazine; the client only mirrors these attributes for HUD and local gating
		if gunTool:GetAttribute(ATTR.IsReloading) == true then
			return
		end
		local ammoInMag = readAmmoInMag(gunTool, stats)
		local shooterInfAmmo = shooter:GetAttribute("DevInfiniteAmmo") == true
		if ammoInMag <= 0 and not shooterInfAmmo then
			return
		end

		local ignoreList: { Instance } = { shooterChar }
		RigUtils.AppendPartyCharactersToIgnore(shooterChar, ignoreList)
		local severedDebris = Workspace:FindFirstChild("SeveredLimbDebris")
		if severedDebris then
			table.insert(ignoreList, severedDebris)
		end

		local shooterHead = if shooterChar then shooterChar:FindFirstChild("Head") else nil
		local shooterPos = if shooterHead and shooterHead:IsA("BasePart") then shooterHead.Position else muzzlePos

		-- Cast along the validated crosshair ray so 3rd-person shoulder offset never causes crosshair-to-bullet parallax misses
		local rayOrigin = muzzleRayOrigin
		local baseDir: Vector3
		local hasValidCamOrigin = typeof(rawCamOrigin) == "Vector3"
			and isFiniteVector(rawCamOrigin :: Vector3)
			and ((rawCamOrigin :: Vector3) - shooterPos).Magnitude <= 26.0
		if hasValidCamOrigin and muzzleRayOrigin == muzzlePos then
			local camOrigin = rawCamOrigin :: Vector3
			local camToTarget = targetPoint - camOrigin
			if camToTarget.Magnitude > 0.25 and camToTarget.Magnitude <= stats.MaxRange + 150.0 then
				rayOrigin = camOrigin + camToTarget.Unit * 0.35
				baseDir = camToTarget.Unit
			elseif typeof(rawCamDir) == "Vector3" and isFiniteVector(rawCamDir :: Vector3) and (rawCamDir :: Vector3).Magnitude > 1e-4 then
				local unitDir = (rawCamDir :: Vector3).Unit
				rayOrigin = camOrigin + unitDir * 0.35
				baseDir = unitDir
			else
				return
			end
		else
			local toTarget = targetPoint - muzzleRayOrigin
			if toTarget.Magnitude > 0.25 and toTarget.Magnitude <= stats.MaxRange + 150.0 then
				baseDir = toTarget.Unit
			elseif typeof(rawCamDir) == "Vector3" and isFiniteVector(rawCamDir :: Vector3) and (rawCamDir :: Vector3).Magnitude > 1e-4 then
				baseDir = (rawCamDir :: Vector3).Unit
			else
				return
			end
		end

		-- Consume the round only once the shot is validated so malformed requests never eat ammo
		if shooterInfAmmo then
			if ammoInMag ~= stats.MagSize then
				gunTool:SetAttribute(ATTR.AmmoInMag, stats.MagSize)
			end
		else
			gunTool:SetAttribute(ATTR.AmmoInMag, ammoInMag - 1)
		end
		notifyGunshotNoise(shooter, muzzlePos, stats.NoiseRadiusStuds, stats.WeaponId)

		-- Focus settling, movement bloom, 15-limb arm trauma, and low-stamina (< 30) hand tremor spread
		local shooterRoot = shooterChar:FindFirstChild("HumanoidRootPart")
		local horizSpeed = if shooterRoot and shooterRoot:IsA("BasePart")
			then Vector3.new(shooterRoot.AssemblyLinearVelocity.X, 0.0, shooterRoot.AssemblyLinearVelocity.Z).Magnitude
			else 0.0
		if horizSpeed > WALK_SETTLED_SPEED_MAX then
			lastFastMoveAt[shooter] = now
		end
		local settleSec = math.max(0.08, stats.FocusSettleSec)
		local sinceFast = now - (lastFastMoveAt[shooter] or -10.0)
		local moveRamp = if horizSpeed > WALK_SETTLED_SPEED_MAX
			then math.clamp((horizSpeed - WALK_SETTLED_SPEED_MAX) / 8.5, 0.25, 1.25)
			elseif sinceFast < settleSec then (1.0 - sinceFast / settleSec) * 0.85
			else 0.0
		local rightArmRatio = readArmRatio(shooterChar, ATTR.RightArmHealthRatio, RIGHT_ARM_NAMES)
		local rightTraumaDeg = if rightArmRatio < 0.65 then ((0.65 - rightArmRatio) / 0.65) * 2.2 else 0.0
		local leftTraumaDeg = if stats.TwoHandedLongGun and leftArmRatio < 0.50 then ((0.50 - leftArmRatio) / 0.50) * 1.6 else 0.0
		local rawStam = shooterChar:GetAttribute(ATTR.DuelStamina)
		local stamTremorDeg = if typeof(rawStam) == "number" and rawStam < 30.0
			then ((30.0 - math.max(0.0, rawStam)) / 30.0) * 1.8
			else 0.0
		local dynamicPenaltySpread = stats.MoveSpreadAddDeg * moveRamp + rightTraumaDeg + leftTraumaDeg + stamTremorDeg

		local pelletCount = stats.PelletCount
		local aggregatedHits: { [Model]: CharacterHitAggregate } = {}
		local grazedByCharacter: { [Model]: { Grazed: boolean, Mult: number } } = {}
		local charPelletCounts: { [Model]: number } = {}
		local bestCharIdx: { [Model]: number } = {}
		local bestCharPrio: { [Model]: number } = {}
		local surfacePelletCount = 0
		local bestSurfIdx = 0
		local anyTargetHit = false
		local pendingVisuals: { PendingVisualEntry } = {}
		local severedThisShot: { [Model]: boolean } = {}
		local damageAllowed: { [Model]: boolean } = {}
		local dyingBeforeShot: { [Model]: boolean } = {}
		local damageByCharacter: { [Model]: number } = {}

		for pelletIdx = 1, pelletCount do
			-- Settled & healthy single-shot guns stay dead-on accurate; moving, wounded, or exhausted shots bloom naturally
			local basePelletSpread = if pelletCount == 1 and not stats.IsAutomatic then 0.0 else stats.SpreadDeg
			local spread = basePelletSpread + dynamicPenaltySpread
			local pelletDir = if spread <= 0.04 and pelletIdx == 1
				then baseDir
				else applyConeSpread(baseDir, spread)

			local result, targetKind, hitModel, hitPartInst, hitLimb = RigUtils.RaycastCombatTarget(rayOrigin, pelletDir * stats.MaxRange, ignoreList)
			local hitPoint = if result then result.Position else (rayOrigin + pelletDir * stats.MaxRange)
			local hitNormal = if result then result.Normal else Vector3.new(0, 1, 0)

			-- Lag-compensated moving-target fallback for accurate single-shot rays (anti-wallbang & drift guarded)
			if
				targetKind == nil
				and pelletIdx == 1
				and pelletCount == 1
				and spread <= 1.25
				and typeof(rawHintHitPart) == "Instance"
				and rawHintHitPart:IsA("BasePart")
				and rawHintHitPart:IsDescendantOf(Workspace)
			then
				local hintPart = rawHintHitPart :: BasePart
				local hintModel = hintPart:FindFirstAncestorWhichIsA("Model")
				if
					hintModel
					and hintModel ~= shooterChar
					and hintPart:GetAttribute("MonsterComponentBroken") ~= true
					and hintPart.Transparency < 0.95
				then
					local hintDist = (targetPoint - rayOrigin).Magnitude
					local driftDist = (hintPart.Position - targetPoint).Magnitude
					if hintDist <= (stats.MaxRange + 4.0) and driftDist <= 14.0 then
						local losExcludes = table.clone(ignoreList)
						table.insert(losExcludes, hintModel)
						local losParams = RaycastParams.new()
						losParams.FilterType = Enum.RaycastFilterType.Exclude
						losParams.FilterDescendantsInstances = losExcludes
						losParams.IgnoreWater = true
						local losBlock = Workspace:Raycast(rayOrigin, targetPoint - rayOrigin, losParams)
						local blockedBySolidWall = losBlock ~= nil
							and (losBlock.Instance == Workspace.Terrain or (losBlock.Instance.CanCollide and losBlock.Instance.Transparency < 0.8))

						if not blockedBySolidWall then
							if hintModel:GetAttribute("IsMonster") == true then
								targetKind = "Monster"
								hitModel = hintModel
								hitPartInst = hintPart
								hitPoint = targetPoint
							else
								local hintHum = hintModel:FindFirstChildOfClass("Humanoid")
								if hintHum and hintHum.Health > 0 then
									local mappedLimb: LimbTypes.LimbName? = if LimbConfig.IsValidLimbName(hintPart.Name)
										then (hintPart.Name :: LimbTypes.LimbName)
										elseif hintPart.Name == "HumanoidRootPart" then ("UpperTorso" :: LimbTypes.LimbName)
										else nil
									if mappedLimb then
										targetKind = "Humanoid"
										hitModel = hintModel
										hitPartInst = hintPart
										hitLimb = mappedLimb
										hitPoint = targetPoint
									end
								end
							end
						end
					end
				end
			end

			local shotDistance = (hitPoint - rayOrigin).Magnitude

			if targetKind == "Monster" and hitModel and hitPartInst then
				anyTargetHit = true
				local upgRaw = gunTool:GetAttribute("WeaponUpgradeTier")
				local upgTier = if typeof(upgRaw) == "number" then math.floor(upgRaw) else 0
				local upgDef = if upgTier > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTier) else nil
				local modBon = WorkbenchConfig.EvaluateToolModBonuses(gunTool)
				local calDef = WorkbenchConfig.EvaluateToolCalibration(gunTool)
				local mBon = MasteryService.GetBonuses(shooter)
				local dmgMult = (if upgDef then upgDef.DamageMult else 1.0) * calDef.DamageMult
				local tearMult = (if upgDef then upgDef.TearMult else 1.0) * calDef.TearMult
				local pierceBonus = (if upgDef then upgDef.ArmorPierceBonus else 0) + calDef.ArmorPierceBonus + mBon.ArmorPierceBonus
				local evaluated = WeaponConfig.EvaluateShot(stats, "Torso", shotDistance)
				local perPelletTear = ((stats.TearPower + modBon.TearAdd) * tearMult) / math.max(1, pelletCount)
				local perPelletDmg = (evaluated.LimbDamage + modBon.DamageAdd / math.max(1, pelletCount)) * dmgMult
				LimbHealthService.MarkPlayerCombatTagged(shooter)
				MonsterComponentService.ApplyHit(
					shooter,
					hitModel,
					hitPartInst,
					perPelletDmg,
					perPelletTear,
					stats.ArmorPierce + pierceBonus,
					stats.WeakpointMult * calDef.WeakpointMult,
					hitPoint,
					hitNormal,
					stats.WeaponId
				)
				table.insert(pendingVisuals, {
					HitPoint = hitPoint,
					HitNormal = hitNormal,
					HitCharacter = nil,
					HitMatName = "Monster",
					IsHeadHit = false,
					IsFirstPellet = pelletIdx == 1,
					HitLimb = nil,
					ShotDistance = shotDistance,
					AudioPrio = 0,
				})
				continue
			end

			local hitCharacter = if targetKind == "Humanoid" then hitModel else nil

			-- Zone/party law gate evaluated once per victim per trigger pull (shotgun pellets share the verdict)
			local blocked = false
			if hitCharacter then
				local allowed = damageAllowed[hitCharacter]
				if allowed == nil then
					allowed = canDamageCharacter(shooterChar, hitCharacter)
					damageAllowed[hitCharacter] = allowed
					if allowed then
						dyingBeforeShot[hitCharacter] = isCharacterDying(hitCharacter)
						-- Record before damage so a death observer firing later still sees who caused it
						LimbHealthService.RecordAttacker(hitCharacter, shooter)
					end
				end
				blocked = not allowed
			end

			if hitCharacter and hitLimb and not blocked then
				charPelletCounts[hitCharacter] = (charPelletCounts[hitCharacter] or 0) + 1
				local grazeInfo = grazedByCharacter[hitCharacter]
				if grazeInfo == nil then
					local grazed = false
					local gMult = 1.0
					if stats.AmmoType == "Light" and combatHooks.TryGrazeBulletOnGuard then
						local okG, resG, resM = pcall(combatHooks.TryGrazeBulletOnGuard, hitCharacter, shooterPos, stats.AmmoType)
						if okG and resG == true and typeof(resM) == "number" then
							grazed = true
							gMult = math.clamp(resM, 0.10, 1.0)
						end
					end
					grazeInfo = { Grazed = grazed, Mult = gMult }
					grazedByCharacter[hitCharacter] = grazeInfo
				end

				local limbDef = LimbConfig.GetDefinition(hitLimb)
				local region = if limbDef then limbDef.Region else "Torso"
				local evaluated = WeaponConfig.EvaluateShot(stats, region, shotDistance)
				local weakMult = (if region == "Head" and not grazeInfo.Grazed then MasteryService.GetBonuses(shooter).WeakpointDamageMult else 1.0)
					* grazeInfo.Mult

				LimbHealthService.ApplyLimbDamage(hitCharacter, hitLimb, evaluated.LimbDamage * weakMult)
				damageByCharacter[hitCharacter] = (damageByCharacter[hitCharacter] or 0) + evaluated.LimbDamage * weakMult

				local limbPartInst = hitCharacter:FindFirstChild(hitLimb)
				local hitPart = if limbPartInst and limbPartInst:IsA("BasePart") then limbPartInst else nil
				local localOffset = if hitPart then hitPart.CFrame:PointToObjectSpace(hitPoint) else Vector3.zero
				local localNormal = if hitPart then hitPart.CFrame:VectorToObjectSpace(hitNormal) else Vector3.new(0, 0, -1)

				local upgRawH = gunTool:GetAttribute("WeaponUpgradeTier")
				local upgTierH = if typeof(upgRawH) == "number" then math.floor(upgRawH) else 0
				local upgDefH = if upgTierH > 0 then WorkbenchConfig.GetWeaponUpgradeTier(upgTierH) else nil
				local modBonH = WorkbenchConfig.EvaluateToolModBonuses(gunTool)
				local calDefH = WorkbenchConfig.EvaluateToolCalibration(gunTool)
				local mBonH = MasteryService.GetBonuses(shooter)
				local calWeakH = if region == "Head" and not grazeInfo.Grazed then calDefH.WeakpointMult else 1.0
				local dmgMultH = (if upgDefH then upgDefH.DamageMult else 1.0) * calDefH.DamageMult * calWeakH

				-- PRC 20 Deadeye: 25% chance headshot refunds 1 round into magazine
				if region == "Head" and not grazeInfo.Grazed and pelletIdx == 1 and mBonH.BpPrcDeadeye and math.random() < 0.25 then
					local curMag = gunTool:GetAttribute(SurvivalTypes.Attributes.AmmoInMag)
					if typeof(curMag) == "number" and curMag < stats.MagSize then
						gunTool:SetAttribute(SurvivalTypes.Attributes.AmmoInMag, curMag + 1)
					end
				end

				LimbHealthService.ApplyBulletWound(
					hitCharacter,
					hitLimb,
					localOffset,
					localNormal,
					(evaluated.VitalityDamage + modBonH.DamageAdd / math.max(1, pelletCount)) * weakMult * dmgMultH,
					evaluated.BleedRate * grazeInfo.Mult
				)

				-- Check point-blank dismemberment (cap to 1 severed limb chain per character per shotgun blast so 1 shot never blows off both legs)
				local severedNow = false
				if
					stats.CanDismember
					and not grazeInfo.Grazed
					and not severedThisShot[hitCharacter]
					and shotDistance <= stats.DismemberRangeStuds
					and hitLimb ~= "UpperTorso"
					and hitLimb ~= "LowerTorso"
				then
					local remainingHp = LimbHealthService.GetLimbHealth(hitCharacter, hitLimb)
					local pointBlankOverride = stats.WeaponId == "BlockShotgun" and shotDistance <= 10.5
					if pointBlankOverride or (not stats.DismemberRequiresZeroHp) or remainingHp <= 0 then
						severedNow = LimbHealthService.SeverLimb(hitCharacter, hitLimb, pelletDir, stats.DismemberThrowSpeed)
						if severedNow then
							severedThisShot[hitCharacter] = true
						end
					end
				end

				-- Keep strongest / highest-priority hit per character so multi-pellet blasts trigger 1 crisp physics kick
				local prev = aggregatedHits[hitCharacter]
				local isHead = hitLimb == "Head" and not grazeInfo.Grazed
				local isTorso = hitLimb == "UpperTorso" or hitLimb == "LowerTorso"
				if
					not prev
					or (isHead and not prev.IsHeadshot)
					or (severedNow and not prev.Severed and not prev.IsHeadshot)
					or (isTorso and not prev.IsTorso and not prev.IsHeadshot and not prev.Severed)
				then
					aggregatedHits[hitCharacter] = {
						Limb = hitLimb,
						Dir = pelletDir,
						HitPoint = hitPoint,
						Impact = evaluated.Impact,
						IsHeadshot = isHead,
						IsTorso = isTorso,
						Severed = severedNow,
						ShotDistance = shotDistance,
						GrazedGuard = grazeInfo.Grazed,
					}
				end
			end

			-- Blocked hits still draw a tracer; guard-grazed hits emit a crisp metal blade spark
			local hitMatName = if result then result.Material.Name else "Air"
			local validHitChar = if blocked then nil else hitCharacter
			if validHitChar and grazedByCharacter[validHitChar] and grazedByCharacter[validHitChar].Grazed then
				hitMatName = "Metal"
			end
			local validHitLimb = if validHitChar then hitLimb else nil
			local isHeadHit = (validHitChar ~= nil) and (validHitLimb == "Head")
			if validHitChar == nil and hitMatName ~= "Air" then
				surfacePelletCount += 1
			end

			local audioPrio = 0
			if validHitChar ~= nil then
				if isHeadHit then
					audioPrio = 4
				elseif validHitLimb == "UpperTorso" or validHitLimb == "LowerTorso" then
					audioPrio = 3
				else
					audioPrio = 2
				end
			elseif hitMatName ~= "Air" then
				audioPrio = 1
			end

			table.insert(pendingVisuals, {
				HitPoint = hitPoint,
				HitNormal = hitNormal,
				HitCharacter = validHitChar,
				HitMatName = hitMatName,
				IsHeadHit = isHeadHit,
				IsFirstPellet = pelletIdx == 1,
				HitLimb = validHitLimb,
				ShotDistance = shotDistance,
				AudioPrio = audioPrio,
			})
			local visIdx = #pendingVisuals
			if validHitChar ~= nil then
				anyTargetHit = true
				if audioPrio > (bestCharPrio[validHitChar] or 0) then
					bestCharPrio[validHitChar] = audioPrio
					bestCharIdx[validHitChar] = visIdx
				end
			elseif audioPrio > 0 and bestSurfIdx == 0 then
				bestSurfIdx = visIdx
			end
		end

		for idx, vis in pendingVisuals do
			local pelletHits = if vis.HitCharacter
				then (charPelletCounts[vis.HitCharacter] or 1)
				else math.max(surfacePelletCount, 1)
			local isPrimaryImpact = if vis.HitCharacter ~= nil
				then (idx == bestCharIdx[vis.HitCharacter])
				else (not anyTargetHit and vis.AudioPrio > 0 and idx == bestSurfIdx)
			remotes.PistolVisual:FireAllClients(
				muzzlePos,
				vis.HitPoint,
				vis.HitNormal,
				vis.HitCharacter,
				stats.WeaponId,
				vis.HitMatName,
				vis.IsHeadHit,
				shooter,
				vis.IsFirstPellet,
				vis.HitLimb,
				pelletHits,
				vis.ShotDistance,
				isPrimaryImpact
			)
		end

		for hitCharacter, totalDamage in damageByCharacter do
			local isLethal = not dyingBeforeShot[hitCharacter] and isCharacterDying(hitCharacter)
			notifyAttackLanded(shooter, hitCharacter, totalDamage, isLethal)
		end

		for hitCharacter, agg in aggregatedHits do
			local headZeroOrClose = agg.ShotDistance <= stats.HeadshotRagdollMaxStuds
				or LimbHealthService.GetLimbHealth(hitCharacter, "Head") <= 0
			if hitCharacter:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
				RagdollRigSetup.SetCharacterMode(hitCharacter, "FullRagdoll")
			elseif agg.IsHeadshot and agg.Impact.HeadshotInstantRagdoll and headZeroOrClose and not agg.GrazedGuard then
				RagdollRigSetup.SetCharacterMode(hitCharacter, "FullRagdoll")
			elseif agg.Severed and LimbConfig.LegNameSet[agg.Limb] then
				-- Leg severing triggers collapse -> auto-recover straight into Crawl via ActiveRagdollController
			elseif
				hitCharacter:GetAttribute("IsInjuryNPC") == true
				and hitCharacter:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
				and hitCharacter:GetAttribute(LimbConfig.IsDeadAttribute) ~= true
				and not LimbHealthService.IsDowned(hitCharacter)
			then
				-- Shot NPCs pause and stumble in place (~1.15s) clutching their wound before limping away slower
				local painDur = 1.15
				hitCharacter:SetAttribute(ATTR.PainStumbleUntil, Workspace:GetServerTimeNow() + painDur)
				RagdollRigSetup.SetCharacterMode(hitCharacter, "Stumble")
				local nextSeq = (painStumbleSeqByChar[hitCharacter] or 0) + 1
				painStumbleSeqByChar[hitCharacter] = nextSeq
				task.delay(painDur, function()
					if painStumbleSeqByChar[hitCharacter] ~= nextSeq or not hitCharacter:IsDescendantOf(Workspace) then
						return
					end
					if hitCharacter:GetAttribute("ActiveRagdollMode") ~= "Stumble" then
						return
					end
					if
						hitCharacter:GetAttribute(LimbConfig.IsDeadAttribute) == true
						or hitCharacter:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
						or LimbHealthService.IsDowned(hitCharacter)
						or LimbHealthService.GetVitality(hitCharacter) <= (LimbConfig.MaxVitality * LimbConfig.LowHpStumbleThresholdRatio)
					then
						return
					end
					RagdollRigSetup.SetCharacterMode(hitCharacter, "ActiveWalk")
				end)
			end

			HitReactionController.TriggerForCharacter(hitCharacter, agg.Limb, agg.Dir, agg.HitPoint, shooterPos, agg.Impact)
			remotes.BulletHit:FireAllClients(
				hitCharacter,
				agg.Limb,
				agg.Dir,
				agg.HitPoint,
				shooterPos,
				agg.Impact,
				stats.WeaponId,
				charPelletCounts[hitCharacter] or 1
			)
		end
	end)
end

return PistolService
