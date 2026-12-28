--!strict

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UserGameSettings = UserSettings():GetService("UserGameSettings")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local HitReactionController = require(Shared:WaitForChild("HitReactionController"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local SurvivalClientFolder = script.Parent:WaitForChild("survival")
local SwordAudioClient = require(SurvivalClientFolder:WaitForChild("SwordAudioClient"))
local PerformanceTierClient = require(script.Parent:WaitForChild("ui"):WaitForChild("PerformanceTierClient"))

type RemoteBundle = CharacterRemotes.RemoteBundle

local ATTR = SurvivalTypes.Attributes
-- Stamped by server LimbHealthService.DownedStateAttribute ("None" | "Crawl" | "AgonyCurl")
local DOWNED_STATE_ATTRIBUTE = "SurvivalDownedState"
local RIGHT_ARM_NAMES = { "RightUpperArm", "RightLowerArm", "RightHand" }
local LEFT_ARM_NAMES = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }
local LEFT_ARM_TRAUMA_SLOW = 1.45
local WALK_SETTLED_SPEED_MAX = 9.6
-- Server ammo acks that arrive later than this after our last shot are treated as authoritative (reload refill)
local AMMO_ACK_GRACE_SEC = 0.35

export type PistolClientOptions = {
	OnNpcHit: ((npcModel: Model) -> ())?,
	OnAimLockChanged: ((active: boolean) -> ())?,
	OnAdsChanged: ((active: boolean) -> ())?,
	OnTriggerChanged: ((active: boolean) -> ())?,
	OnRemoteWeaponFired: ((shooterChar: Model, weaponId: string, shotDir: Vector3) -> ())?,
	OnZoomWheel: ((deltaSteps: number) -> ())?,
	OnRecoilKick: ((
		pitchRad: number,
		yawRad: number,
		shakeStrength: number?,
		fovPunchDeg: number?,
		bodyRecoil: number?,
		weaponId: string?
	) -> ())?,
	OnWeaponEquipped: ((weaponId: string) -> ())?,
	OnReloadStarted: ((weaponId: string, reloadTimeSec: number) -> ())?,
	OnReloadCancelled: (() -> ())?,
	OnAimPitchUpdated: ((pitchRad: number?) -> ())?,
	CanCameraRotateCharacter: (() -> boolean)?,
}

export type PistolClient = {
	IsAimLocked: (self: PistolClient) -> boolean,
	SetTouchFireHeld: (self: PistolClient, held: boolean) -> (),
	ToggleTouchAds: (self: PistolClient) -> boolean,
	RequestReload: (self: PistolClient) -> (),
	Destroy: (self: PistolClient) -> (),
}

local PistolClient = {}

local localPlayer = Players.LocalPlayer

local function isFreeCursorModifierDown(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) or UserInputService:IsKeyDown(Enum.KeyCode.RightAlt)
end


local ReticleHud = require(script.ReticleHud)
local BallisticFx = require(script.BallisticFx)
local CURVED_ARC_SEG_COUNT = ReticleHud.CURVED_ARC_SEG_COUNT

type ShdScopeWidgets = ReticleHud.ShdScopeWidgets
type ShdCurvedHitVitals = ReticleHud.ShdCurvedHitVitals
type ShdReticleWidgets = ReticleHud.ShdReticleWidgets

local function isLocalShooterBlocked(char: Model): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return true
	end
	if
		char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
		or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
	then
		return true
	end
	local downed = char:GetAttribute(DOWNED_STATE_ATTRIBUTE)
	if typeof(downed) == "string" and downed ~= "None" then
		return true
	end
	if char:GetAttribute("LocalCarvingMonster") == true or char:GetAttribute(ATTR.CarvingMonster) == true then
		return true
	end
	local actorAction = char:GetAttribute(ATTR.DownedActorAction)
	if actorAction == "Revive" or actorAction == "Rob" or actorAction == "Reattach" then
		return true
	end
	local medEndsAt = char:GetAttribute(ATTR.MedicalActionEndsAt)
	if typeof(medEndsAt) == "number" and Workspace:GetServerTimeNow() < medEndsAt then
		local medSeq = char:GetAttribute(ATTR.MedicalActionSeq)
		local cancelledSeq = char:GetAttribute("LocalMedicalCancelledSeq")
		if typeof(medSeq) ~= "number" or medSeq ~= cancelledSeq then
			return true
		end
	end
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

local function readClientArmRatio(char: Model?, attrName: string, armNames: { string }): number
	if not char then
		return 1.0
	end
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

local function readReserveAmmoForStats(stats: WeaponConfig.WeaponStats): number
	if localPlayer:GetAttribute("BackpackManagedLoadout") ~= true then
		return stats.MagSize
	end
	local raw = localPlayer:GetAttribute(BackpackConfig.GetReserveAttrName(stats.AmmoType))
	return if typeof(raw) == "number" and raw == raw then math.max(0, math.floor(raw)) else 0
end

-- Lazy lookup keeps PistolClient free of extra wiring; returns nil until the survival server has created its remotes
local function findReloadRemote(): RemoteEvent?
	local folder = ReplicatedStorage:FindFirstChild(SurvivalRemotes.FolderName)
	if not folder then
		return nil
	end
	local remote = folder:FindFirstChild(SurvivalRemotes.Names.ReloadRequest)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

local function resolveClientMuzzlePos(tool: Tool, fallback: Vector3): Vector3
	local att = tool:FindFirstChild("MuzzlePoint", true)
	if att and att:IsA("Attachment") then
		return att.WorldPosition
	end
	local barrelPart = tool:FindFirstChild("BarrelTip")
		or tool:FindFirstChild("Frame")
		or tool:FindFirstChild("Handle")
	if barrelPart and barrelPart:IsA("BasePart") then
		return barrelPart.Position
	end
	return fallback
end

function PistolClient.new(remotes: RemoteBundle, optionsOrCallback: (PistolClientOptions | ((npcModel: Model) -> ()))?): PistolClient
	local options: PistolClientOptions = if typeof(optionsOrCallback) == "function"
		then { OnNpcHit = optionsOrCallback }
		elseif typeof(optionsOrCallback) == "table" then optionsOrCallback :: PistolClientOptions
		else {}

	local reticle = ReticleHud.buildCenterAimDot()
	local aimGui = reticle.Gui
	local aimDot = reticle.CenterPip
	local reticleBloomExtra = 0.0
	local currentTickGap = 13.0
	aimGui.Parent = localPlayer:WaitForChild("PlayerGui")
	SwordAudioClient.Preload()

	local connections: { RBXScriptConnection } = {}
	local charConnections: { RBXScriptConnection } = {}
	local equippedTool: Tool? = nil
	local isMouseLockApplied = false
	local isAdsHeld = false
	local isTriggerHeld = false
	local autoFireGen = 0
	local canFire = true
	local hitConfirmSeq = 0
	local lastLocalFireAt = 0.0
	local lastFastMoveAt = -10.0
	local lastRemoteFlashAt = 0.0
	local lockBindingName = "AJU_PistolCameraLock_" .. tostring(math.floor(os.clock() * 1000)) .. "_" .. tostring(math.random(1000, 9999))
	local isLockBound = false
	local predictedAmmo: number? = nil
	local lastReloadRequestAt = 0.0
	local reloadToken = 0
	local wasToolReloading = false
	local reloadStartedAt = 0.0
	local reloadExpectedDur = 0.0
	local shotPumpToken = 0
	local boltCycleStartedAt = 0.0
	local boltCycleDuration = 0.0
	local lastDryFireAt = 0.0
	local scopeZoomActive = false
	local scopePartsHidden = false
	local hiddenScopeParts: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local prevVitalHpRatio = -1.0
	local prevLimbHpSum = -1.0
	local adsHitVitalsUntil = 0.0
	local lastRangePollAt = 0.0
	local cachedScopeRangeText = "RNG // ---m"
	local cachedScopeTargetTag = ""
	local cachedScopeWeakHover = false
	local impactGateByShooter: { [Instance]: { At: number, Prio: number } } = setmetatable({}, { __mode = "k" }) :: any
	local toolAttrConnections: { RBXScriptConnection } = {}

	-- Track every hidden BasePart in a weak set so unequipping a Tool to Backpack while scoped still restores its mesh visibility
	local function setScopeCharacterHidden(hidden: boolean)
		if not hidden then
			if scopePartsHidden or next(hiddenScopeParts) ~= nil then
				scopePartsHidden = false
				for part in hiddenScopeParts do
					if part and part.Parent and part:FindFirstAncestorWhichIsA("Tool") == nil then
						part.LocalTransparencyModifier = 0.0
					end
				end
				table.clear(hiddenScopeParts)
			end
			-- Also clear any residual LocalTransparencyModifier left by Roblox TransparencyController after fast quickscope
			local char = localPlayer.Character
			if char then
				for _, desc in char:GetDescendants() do
					if desc:IsA("BasePart") and desc.LocalTransparencyModifier > 0.01 and desc:FindFirstAncestorWhichIsA("Tool") == nil then
						desc.LocalTransparencyModifier = 0.0
					end
				end
			end
			return
		end
		scopePartsHidden = true
		local char = localPlayer.Character
		if not char then
			return
		end
		for _, desc in char:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.LocalTransparencyModifier = 1.0
				hiddenScopeParts[desc] = true
			end
		end
	end

	local function setDirectScopeActive(active: boolean, defaultFov: number?)
		local rawBlend = localPlayer:GetAttribute("ShdScopeBlend")
		local scopeBlend = if typeof(rawBlend) == "number" then rawBlend else 0.0
		local hideMesh = active or scopeBlend > 0.35

		if scopeZoomActive == active then
			setScopeCharacterHidden(hideMesh)
			return
		end
		scopeZoomActive = active
		localPlayer:SetAttribute("ShdScopeZoomActive", active)
		if active and defaultFov ~= nil then
			localPlayer:SetAttribute("ShdScopeTargetFov", defaultFov)
		end
		if not active then
			localPlayer:SetAttribute("ShdHoldingBreath", false)
		end
		reticle.Scope.Root.Visible = active
		reticle.Ticks.Top.Visible = not active
		reticle.Ticks.Bottom.Visible = not active
		reticle.Ticks.Left.Visible = not active
		reticle.Ticks.Right.Visible = not active
		setScopeCharacterHidden(hideMesh)
		SwordAudioClient.PlayScopeZoom(active)
	end

	local function resolveGunAudioPos(tool: Tool): Vector3?
		local h = tool:FindFirstChild("Handle")
		if h and h:IsA("BasePart") then
			return h.Position
		end
		return nil
	end

	local function readToolAmmo(tool: Tool): number?
		local raw = tool:GetAttribute(ATTR.AmmoInMag)
		if typeof(raw) == "number" and raw == raw then
			return math.max(0, math.floor(raw))
		end
		return nil
	end

	local function cancelActiveReloadEffects(notifyCancelled: boolean)
		reloadToken += 1
		local hadReload = wasToolReloading
		wasToolReloading = false
		if notifyCancelled and hadReload and options.OnReloadCancelled then
			options.OnReloadCancelled()
		end
	end

	local function startReloadEffects(tool: Tool)
		reloadToken += 1
		local myTok = reloadToken
		wasToolReloading = true
		local stats = WeaponConfig.ReadFromTool(tool)
		local wId = stats.WeaponId
		local rawEffDur = tool:GetAttribute("ActiveReloadDuration")
		local relDur = if typeof(rawEffDur) == "number" and rawEffDur == rawEffDur and rawEffDur > 0.3
			then rawEffDur
			else math.max(stats.ReloadTime, 0.45)
		reloadStartedAt = os.clock()
		reloadExpectedDur = relDur

		if options.OnReloadStarted then
			options.OnReloadStarted(wId, relDur)
		end

		local function scheduleBeat(delaySec: number, fn: () -> ())
			task.delay(delaySec, function()
				if reloadToken ~= myTok or equippedTool ~= tool or tool:GetAttribute(ATTR.IsReloading) ~= true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				fn()
			end)
		end

		if wId == "BlockShotgun" then
			local scale = relDur / 2.40
			scheduleBeat(0.52 * scale, function()
				SwordAudioClient.PlayGunShellInsert(resolveGunAudioPos(tool))
			end)
			scheduleBeat(1.04 * scale, function()
				SwordAudioClient.PlayGunShellInsert(resolveGunAudioPos(tool))
			end)
			scheduleBeat(1.56 * scale, function()
				SwordAudioClient.PlayGunShellInsert(resolveGunAudioPos(tool))
			end)
			scheduleBeat(1.96 * scale, function()
				SwordAudioClient.PlayShotgunPumpBack(resolveGunAudioPos(tool))
			end)
			scheduleBeat(2.14 * scale, function()
				SwordAudioClient.PlayShotgunPumpForward(resolveGunAudioPos(tool))
			end)
		elseif wId == "HeavySniper" then
			local scale = relDur / 2.65
			scheduleBeat(0.32 * scale, function()
				SwordAudioClient.PlayGunMagOut(resolveGunAudioPos(tool))
				BallisticFx.spawnDroppedMagazine(tool, "HeavySniper")
			end)
			scheduleBeat(1.34 * scale, function()
				SwordAudioClient.PlayGunMagIn(resolveGunAudioPos(tool), "BlockSMG")
			end)
			scheduleBeat(1.88 * scale, function()
				SwordAudioClient.PlaySniperBoltOpen(resolveGunAudioPos(tool))
			end)
			scheduleBeat(2.22 * scale, function()
				SwordAudioClient.PlaySniperBoltClose(resolveGunAudioPos(tool))
			end)
		elseif wId == "BlockSMG" or wId == "FrontierRifle" then
			local baseDur = if wId == "FrontierRifle" then 2.15 else 1.95
			local scale = relDur / baseDur
			scheduleBeat(0.28 * scale, function()
				SwordAudioClient.PlayGunMagOut(resolveGunAudioPos(tool))
				BallisticFx.spawnDroppedMagazine(tool, wId)
			end)
			scheduleBeat(1.08 * scale, function()
				SwordAudioClient.PlayGunMagIn(resolveGunAudioPos(tool), "BlockSMG")
			end)
			scheduleBeat(1.52 * scale, function()
				SwordAudioClient.PlayGunSlideRack(resolveGunAudioPos(tool), true)
			end)
		else
			local scale = relDur / 1.55
			scheduleBeat(0.24 * scale, function()
				SwordAudioClient.PlayGunMagOut(resolveGunAudioPos(tool))
				BallisticFx.spawnDroppedMagazine(tool, "BlockPistol")
			end)
			scheduleBeat(0.88 * scale, function()
				SwordAudioClient.PlayGunMagIn(resolveGunAudioPos(tool), "BlockPistol")
			end)
			scheduleBeat(1.22 * scale, function()
				SwordAudioClient.PlayGunSlideRack(resolveGunAudioPos(tool), false)
			end)
		end
	end

	local function clearToolAttrConnections()
		for _, conn in toolAttrConnections do
			conn:Disconnect()
		end
		table.clear(toolAttrConnections)
	end

	-- Predict magazine locally so full-auto never shows phantom muzzle flashes while server decrements are in flight
	local function bindToolAmmo(tool: Tool?)
		clearToolAttrConnections()
		cancelActiveReloadEffects(true)
		shotPumpToken += 1
		predictedAmmo = if tool then readToolAmmo(tool) else nil
		if not tool then
			return
		end
		table.insert(
			toolAttrConnections,
			tool:GetAttributeChangedSignal(ATTR.AmmoInMag):Connect(function()
				local serverAmmo = readToolAmmo(tool)
				local current = predictedAmmo
				if
					serverAmmo == nil
					or current == nil
					or serverAmmo <= current
					or (os.clock() - lastLocalFireAt) > AMMO_ACK_GRACE_SEC
				then
					predictedAmmo = serverAmmo
				end
			end)
		)
		table.insert(
			toolAttrConnections,
			tool:GetAttributeChangedSignal(ATTR.IsReloading):Connect(function()
				if tool:GetAttribute(ATTR.IsReloading) == true then
					if not wasToolReloading then
						startReloadEffects(tool)
					end
				else
					predictedAmmo = readToolAmmo(tool)
					local endedEarly = wasToolReloading and (os.clock() - reloadStartedAt) < (reloadExpectedDur * 0.80)
					cancelActiveReloadEffects(endedEarly)
				end
			end)
		)
		table.insert(
			toolAttrConnections,
			tool:GetAttributeChangedSignal("LastTacticalTopUpSeq"):Connect(function()
				predictedAmmo = readToolAmmo(tool)
				SwordAudioClient.PlayTacticalTopUp(resolveGunAudioPos(tool))
			end)
		)
		if tool:GetAttribute(ATTR.IsReloading) == true then
			startReloadEffects(tool)
		end
	end

	-- Returns (canFireNow, shouldRequestReload)
	local function checkFireAllowed(tool: Tool): (boolean, boolean)
		local char = localPlayer.Character
		if not char or isLocalShooterBlocked(char) then
			return false, false
		end
		if tool:GetAttribute(ATTR.IsReloading) == true then
			return false, false
		end
		local stats = WeaponConfig.ReadFromTool(tool)
		if stats.TwoHandedLongGun and isLeftArmSevered(char) then
			return false, false
		end
		local ammo = predictedAmmo
		if ammo == nil then
			ammo = readToolAmmo(tool)
		end
		if localPlayer:GetAttribute("DevInfiniteAmmo") == true then
			return true, false
		end
		if ammo ~= nil and ammo <= 0 then
			return false, true
		end
		return true, false
	end

	local function clearTriggerHeld()
		if isTriggerHeld then
			isTriggerHeld = false
			localPlayer:SetAttribute("ShdTriggerHeld", false)
			if options.OnTriggerChanged then
				options.OnTriggerChanged(false)
			end
		elseif localPlayer:GetAttribute("ShdTriggerHeld") == true then
			localPlayer:SetAttribute("ShdTriggerHeld", false)
		end
		autoFireGen += 1
	end

	local function clearAdsHeld()
		setDirectScopeActive(false, nil)
		if isAdsHeld then
			isAdsHeld = false
			localPlayer:SetAttribute("ShdIsAiming", false)
			if options.OnAdsChanged then
				options.OnAdsChanged(false)
			end
		elseif localPlayer:GetAttribute("ShdIsAiming") == true then
			localPlayer:SetAttribute("ShdIsAiming", false)
		end
	end

	local function requestReload(tool: Tool)
		local char = localPlayer.Character
		if not char or tool.Parent ~= char or isLocalShooterBlocked(char) then
			return
		end
		if tool:GetAttribute(ATTR.IsReloading) == true then
			return
		end
		local stats = WeaponConfig.ReadFromTool(tool)
		if stats.TwoHandedLongGun and isLeftArmSevered(char) then
			return
		end
		local ammo = predictedAmmo or readToolAmmo(tool) or stats.MagSize
		if ammo >= stats.MagSize then
			return
		end
		local now = os.clock()
		local infAmmoNow = localPlayer:GetAttribute("DevInfiniteAmmo") == true
		local minCooldown = if not infAmmoNow and readReserveAmmoForStats(stats) <= 0 then 1.1 else 0.3
		if now - lastReloadRequestAt < minCooldown then
			return
		end
		local remote = findReloadRemote()
		if not remote then
			return
		end
		lastReloadRequestAt = now
		localPlayer:SetAttribute("ShdReloadPendingUntil", now + 0.45)
		clearTriggerHeld()
		if stats.DirectScope or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled) then
			clearAdsHeld()
		end
		remote:FireServer()
	end

	local function pulseReticleBloom(shakeStrength: number)
		reticleBloomExtra = math.clamp(reticleBloomExtra + 5.0 + shakeStrength * 11.0, 4.0, 22.0)
	end

	local function flashHitConfirm(isHeadshot: boolean?)
		hitConfirmSeq += 1
		local seq = hitConfirmSeq
		local hitCol = if isHeadshot then Color3.fromRGB(244, 63, 78) else Color3.fromRGB(255, 106, 0)
		aimDot.BackgroundColor3 = hitCol
		for _, ht in reticle.HitTicks do
			ht.BackgroundColor3 = hitCol
			ht.BackgroundTransparency = 0.0
		end
		task.delay(0.15, function()
			if hitConfirmSeq == seq and aimGui.Parent then
				aimDot.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
				for _, ht in reticle.HitTicks do
					TweenService:Create(ht, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						BackgroundTransparency = 1.0,
					}):Play()
				end
			end
		end)
	end

	local savedShiftLockBeforeGun = false

	local function releaseMouseLock(forceFreeCursor: boolean?)
		clearTriggerHeld()
		clearAdsHeld()
		prevVitalHpRatio = -1.0
		prevLimbHpSum = -1.0
		if not isMouseLockApplied then
			localPlayer:SetAttribute("ShdIsAiming", false)
			aimGui.Enabled = false
			return
		end
		isMouseLockApplied = false
		localPlayer:SetAttribute("ShdIsAiming", false)
		aimGui.Enabled = false
		if savedShiftLockBeforeGun and forceFreeCursor ~= true then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
			UserGameSettings.RotationType = Enum.RotationType.CameraRelative
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			UserGameSettings.RotationType = Enum.RotationType.MovementRelative
		end
		if options.OnAimPitchUpdated then
			options.OnAimPitchUpdated(nil)
		end
		if options.OnAimLockChanged then
			options.OnAimLockChanged(false)
		end
	end

	-- Enforce LockCenter and hide system cursor while GTA V shoulder camera is active
	local function stepMouseLock(dt: number)
		if not equippedTool then
			releaseMouseLock(false)
			return
		end

		local temporarilyUnlocked = GuiService.MenuIsOpen
			or UserInputService:GetFocusedTextBox() ~= nil
			or isFreeCursorModifierDown()
			or localPlayer:GetAttribute("ShdTerminalOpen") == true
			or localPlayer:GetAttribute("ShdModalOpen") == true

		if temporarilyUnlocked then
			releaseMouseLock(true)
			return
		end

		local allowCamRotate = if options.CanCameraRotateCharacter then options.CanCameraRotateCharacter() else true
		local isPureTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

		if not isPureTouch then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
		end
		aimGui.Enabled = true
		localPlayer:SetAttribute("ShdIsAiming", isAdsHeld)

		-- Animate SHD 4-tick reticle spread + RMB Aim / Reload micro vertical gauge
		local toolNow = equippedTool :: Tool
		local statsNow = WeaponConfig.ReadFromTool(toolNow)
		local charNow = localPlayer.Character
		local hrpNow = if charNow then charNow:FindFirstChild("HumanoidRootPart") else nil
		local moveSpd = if hrpNow and hrpNow:IsA("BasePart")
			then Vector3.new(hrpNow.AssemblyLinearVelocity.X, 0, hrpNow.AssemblyLinearVelocity.Z).Magnitude
			else 0.0
		local baseGap = if statsNow.WeaponId == "BlockShotgun"
			then (if isAdsHeld then 13.0 else 20.0)
			elseif statsNow.WeaponId == "BlockSMG" then (if isAdsHeld then 7.5 else 13.5)
			elseif statsNow.WeaponId == "FrontierRifle" then (if isAdsHeld then 4.2 else 9.8)
			else (if isAdsHeld then 6.0 else 11.5)
		local safeDt = math.clamp(if typeof(dt) == "number" then dt else 0.016, 0.001, 0.1)
		local stepClock = os.clock()
		if moveSpd > WALK_SETTLED_SPEED_MAX then
			lastFastMoveAt = stepClock
		end
		local settleSec = math.max(0.08, statsNow.FocusSettleSec)
		local sinceFast = stepClock - lastFastMoveAt
		local focusUnsettled = if moveSpd > WALK_SETTLED_SPEED_MAX
			then math.clamp((moveSpd - WALK_SETTLED_SPEED_MAX) / 8.5, 0.25, 1.25)
			elseif sinceFast < settleSec then (1.0 - sinceFast / settleSec) * 0.85
			else 0.0
		local rightArmR = readClientArmRatio(charNow, ATTR.RightArmHealthRatio, RIGHT_ARM_NAMES)
		local leftArmR = readClientArmRatio(charNow, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
		local rawStamCur = if charNow then charNow:GetAttribute(ATTR.DuelStamina) else nil
		local lowStamGap = if typeof(rawStamCur) == "number" and rawStamCur < 30.0
			then ((30.0 - math.max(0.0, rawStamCur)) / 30.0) * 5.0
			else 0.0
		local armTraumaGap = (if rightArmR < 0.65 then ((0.65 - rightArmR) / 0.65) * 6.0 else 0.0)
			+ (if statsNow.TwoHandedLongGun and leftArmR < 0.50 then ((0.50 - leftArmR) / 0.50) * 4.5 else 0.0)
		local focusSpreadPx = focusUnsettled * math.clamp(statsNow.MoveSpreadAddDeg * 2.4, 2.5, 11.0)
		local targetGap = baseGap + focusSpreadPx + armTraumaGap + lowStamGap + reticleBloomExtra
		currentTickGap += (targetGap - currentTickGap) * (1.0 - math.exp(-20.0 * safeDt))
		reticleBloomExtra = math.max(0.0, reticleBloomExtra - 62.0 * safeDt)

		local g = math.floor(currentTickGap + 0.5)
		reticle.Ticks.Top.Position = UDim2.new(0.5, 0, 0.5, -g)
		reticle.Ticks.Bottom.Position = UDim2.new(0.5, 0, 0.5, g)
		reticle.Ticks.Left.Position = UDim2.new(0.5, -g, 0.5, 0)
		reticle.Ticks.Right.Position = UDim2.new(0.5, g, 0.5, 0)

		local isReloadNow = toolNow:GetAttribute(ATTR.IsReloading) == true
		local shooterBlockedNow = charNow == nil or isLocalShooterBlocked(charNow)
		local isSprintingNow = charNow ~= nil and charNow:GetAttribute(ATTR.IsSprinting) == true
		if isAdsHeld and (shooterBlockedNow or isSprintingNow or (isReloadNow and statsNow.DirectScope)) then
			clearAdsHeld()
		end
		local wantsDirectScope = isAdsHeld
			and statsNow.DirectScope
			and not isReloadNow
			and not shooterBlockedNow
			and not isSprintingNow
		setDirectScopeActive(wantsDirectScope, statsNow.ScopeFov)

		local now = os.clock()
		local camera = Workspace.CurrentCamera

		-- Suppress waist hologram clutter during ADS while revealing the left-side curved arc only on active damage or bleeding
		local curHpRatio = 1.0
		local isBleedingNow = false
		local curLimbSum = 0.0
		if charNow then
			local vitAttr = charNow:GetAttribute(LimbConfig.VitalityRatioAttribute)
			local humNow = charNow:FindFirstChildOfClass("Humanoid")
			curHpRatio = if typeof(vitAttr) == "number"
				then math.clamp(vitAttr, 0.0, 1.0)
				elseif humNow and humNow.MaxHealth > 0 then math.clamp(humNow.Health / humNow.MaxHealth, 0.0, 1.0)
				else 1.0
			isBleedingNow = charNow:GetAttribute(LimbConfig.IsBleedingAttribute) == true
			for _, childPart in charNow:GetChildren() do
				if childPart:IsA("BasePart") then
					local lh = childPart:GetAttribute("LimbHealth")
					if typeof(lh) == "number" and lh == lh then
						curLimbSum += math.max(0.0, lh)
					end
				end
			end
			if prevVitalHpRatio >= 0.0 and (curHpRatio < prevVitalHpRatio - 0.003 or curLimbSum < prevLimbHpSum - 0.25) then
				adsHitVitalsUntil = now + 2.8
			end
			prevVitalHpRatio = curHpRatio
			prevLimbHpSum = curLimbSum
		end

		local showCurvedHit = isAdsHeld and ((now < adsHitVitalsUntil) or isBleedingNow or (curHpRatio <= 0.30))
		reticle.CurvedHit.Root.Visible = showCurvedHit
		if showCurvedHit then
			local critBlink = (0.5 + 0.5 * math.sin(now * 10.0)) > 0.35
			local isCrit = isBleedingNow or curHpRatio < 0.35
			local activeArcCol = if isCrit then Color3.fromRGB(248, 68, 82) else Color3.fromRGB(255, 112, 12)
			local dimArcCol = Color3.fromRGB(16, 22, 32)
			local litCount = math.clamp(math.ceil(curHpRatio * CURVED_ARC_SEG_COUNT - 0.02), if curHpRatio > 0.01 then 1 else 0, CURVED_ARC_SEG_COUNT)
			for idx, seg in reticle.CurvedHit.Segments do
				if idx <= litCount then
					seg.BackgroundColor3 = activeArcCol
					seg.BackgroundTransparency = if isCrit and not critBlink then 0.35 else 0.02
				else
					seg.BackgroundColor3 = dimArcCol
					seg.BackgroundTransparency = 0.45
				end
			end
			reticle.CurvedHit.HpLbl.Text = string.format("%d%%", math.clamp(math.floor(curHpRatio * 100 + 0.5), 0, 100))
			reticle.CurvedHit.HpLbl.TextColor3 = if isCrit then Color3.fromRGB(248, 68, 82) else Color3.fromRGB(255, 255, 255)
			reticle.CurvedHit.TagLbl.Text = if isBleedingNow then "BLEED" else "HIT"
			reticle.CurvedHit.TagLbl.TextColor3 = activeArcCol
		end

		-- Keep scope lens aperture, breath-hold prompt, and ballistic rangefinder synced with live viewport and target state
		if wantsDirectScope and camera then
			local viewportSize = camera.ViewportSize
			local overlaySize = reticle.Scope.Root.AbsoluteSize
			local overlayWidth = math.max(1, overlaySize.X)
			local overlayHeight = math.max(1, overlaySize.Y)
			local lensDia = math.floor(math.clamp(math.min(viewportSize.Y * 0.84, viewportSize.X * 0.68), 240, 760))
			if lensDia % 2 == 1 then
				lensDia += 1
			end
			local halfDia = lensDia * 0.5
			local cx = math.floor(overlayWidth * 0.5)
			local cy = math.floor(overlayHeight * 0.5)
			local topH = math.max(0, cy - halfDia)
			local botY = cy + halfDia
			local leftW = math.max(0, cx - halfDia)
			local rightX = cx + halfDia

			reticle.Scope.Lens.Size = UDim2.fromOffset(lensDia, lensDia)
			reticle.Scope.TopMask.Position = UDim2.fromOffset(0, 0)
			reticle.Scope.TopMask.Size = UDim2.new(1, 0, 0, topH)
			reticle.Scope.BotMask.Position = UDim2.fromOffset(0, botY)
			reticle.Scope.BotMask.Size = UDim2.new(1, 0, 0, math.max(0, overlayHeight - botY + 4))
			reticle.Scope.LeftMask.Position = UDim2.fromOffset(0, topH)
			reticle.Scope.LeftMask.Size = UDim2.fromOffset(leftW, lensDia)
			reticle.Scope.RightMask.Position = UDim2.fromOffset(rightX, topH)
			reticle.Scope.RightMask.Size = UDim2.fromOffset(math.max(0, overlayWidth - rightX + 4), lensDia)

			local stamRaw = if charNow then charNow:GetAttribute(ATTR.DuelStamina) else nil
			local hasBreathStam = typeof(stamRaw) ~= "number" or stamRaw > 6.0
			local shiftHeld = (not isPureTouch) and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
			local mobileSteady = localPlayer:GetAttribute("MobileHoldBreath") == true
			local holdingBreathNow = hasBreathStam and (shiftHeld or mobileSteady)
			if (localPlayer:GetAttribute("ShdHoldingBreath") == true) ~= holdingBreathNow then
				localPlayer:SetAttribute("ShdHoldingBreath", holdingBreathNow)
			end

			local magFactor = math.clamp(96.0 / math.max(10.0, statsNow.ScopeFov), 4.0, 9.0)
			reticle.Scope.ZoomLbl.Text = string.format("%.1fX // OPTIC", magFactor)
			reticle.Scope.BreathLbl.Text = if holdingBreathNow
				then "STEADY // LOCKED"
				elseif UserInputService.TouchEnabled then "[STEADY] HOLD BREATH"
				else "[SHIFT] HOLD BREATH"
			reticle.Scope.BreathLbl.TextColor3 = if holdingBreathNow
				then Color3.fromRGB(255, 112, 12)
				else Color3.fromRGB(186, 202, 222)

			if (now - lastRangePollAt) >= 0.07 then
				lastRangePollAt = now
				local vpRay = camera:ViewportPointToRay(viewportSize.X * 0.5, viewportSize.Y * 0.5)
				local rDir = if vpRay.Direction.Magnitude > 1e-4 then vpRay.Direction.Unit else camera.CFrame.LookVector
				local ignore: { Instance } = {}
				if charNow then
					table.insert(ignore, charNow)
					RigUtils.AppendPartyCharactersToIgnore(charNow, ignore)
				end
				local holoStage = Workspace:FindFirstChild("ShdClientHoloStage")
				if holoStage then
					table.insert(ignore, holoStage)
				end
				local rRes, tKind, hitMonsterModel, hitInst, hitLimbName =
					RigUtils.RaycastCombatTarget(vpRay.Origin + rDir * 0.4, rDir * statsNow.MaxRange, ignore)
				if rRes then
					local meters = math.max(1, math.floor((rRes.Position - vpRay.Origin).Magnitude * 0.28 + 0.5))
					cachedScopeRangeText = string.format("RNG // %03dm", meters)
					if tKind == "Humanoid" then
						local isHead = hitLimbName == "Head"
						cachedScopeWeakHover = isHead
						cachedScopeTargetTag = if isHead then "[HEAD // CRIT]" else "[TARGET LOCKED]"
					elseif tKind == "Monster" and hitInst then
						local pName = hitInst.Name
						local isAcid = string.find(pName, "Acid", 1, true) ~= nil
						local isCore = string.find(pName, "Core", 1, true) ~= nil
						local isPlate = string.find(pName, "Plate", 1, true) ~= nil
						local coreExposed = hitMonsterModel == nil or hitMonsterModel:GetAttribute(ATTR.MonsterCoreExposed) ~= false
						cachedScopeWeakHover = (isCore and coreExposed) or isAcid
						cachedScopeTargetTag = if isCore and coreExposed
							then string.format("[WEAKPOINT // %.1fX]", statsNow.WeakpointMult)
							elseif isCore then "[CORE SHIELDED]"
							elseif isAcid then "[ACID SAC // VOLATILE]"
							elseif isPlate then string.format("[ARMOR // TEAR %d]", math.floor(statsNow.TearPower + 0.5))
							else "[HOSTILE BIOMASS]"
					else
						cachedScopeWeakHover = false
						cachedScopeTargetTag = ""
					end
				else
					cachedScopeRangeText = string.format("RNG // >%dm", math.floor(statsNow.MaxRange * 0.28))
					cachedScopeWeakHover = false
					cachedScopeTargetTag = ""
				end
			end
			reticle.Scope.RangeLbl.Text = cachedScopeRangeText
			reticle.Scope.TargetTagLbl.Text = cachedScopeTargetTag
			reticle.Scope.TargetTagLbl.TextColor3 = if cachedScopeWeakHover
				then Color3.fromRGB(248, 68, 82)
				else Color3.fromRGB(255, 112, 12)
			if hitConfirmSeq == 0 or (now - lastLocalFireAt) > 0.18 then
				aimDot.BackgroundColor3 = if cachedScopeWeakHover
					then Color3.fromRGB(248, 68, 82)
					else Color3.fromRGB(255, 106, 0)
			end
		elseif localPlayer:GetAttribute("ShdHoldingBreath") == true then
			localPlayer:SetAttribute("ShdHoldingBreath", false)
		end

		local boltRem = (boltCycleStartedAt + boltCycleDuration) - now
		local isChamberingBolt = statsNow.WeaponId == "HeavySniper" and boltRem > 0.02 and not isReloadNow
		local showGauge = isAdsHeld or isReloadNow or isChamberingBolt
		reticle.ArcGroup.Visible = showGauge
		if showGauge then
			local curAmmo = predictedAmmo or readToolAmmo(toolNow) or statsNow.MagSize
			if isReloadNow then
				local frac = if reloadExpectedDur > 0.05
					then math.clamp((now - reloadStartedAt) / reloadExpectedDur, 0, 1)
					else 0.5
				reticle.ArcFill.Size = UDim2.new(1, 0, frac, 0)
				reticle.ArcFill.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
				reticle.ArcAmmoLbl.Text = "RLD"
				reticle.ArcAmmoLbl.TextColor3 = Color3.fromRGB(255, 106, 0)
				reticle.ArcStateLbl.Text = string.format("%02d%%", math.floor(frac * 100 + 0.5))
			elseif isChamberingBolt and curAmmo > 0 then
				local boltFrac = math.clamp((now - boltCycleStartedAt) / math.max(0.1, boltCycleDuration), 0.0, 1.0)
				reticle.ArcFill.Size = UDim2.new(1, 0, boltFrac, 0)
				reticle.ArcFill.BackgroundColor3 = Color3.fromRGB(255, 106, 0)
				reticle.ArcAmmoLbl.Text = string.format("%02d", curAmmo)
				reticle.ArcAmmoLbl.TextColor3 = Color3.fromRGB(255, 186, 104)
				reticle.ArcStateLbl.Text = "BOLT"
			else
				local ratio = math.clamp(curAmmo / math.max(1, statsNow.MagSize), 0, 1)
				reticle.ArcFill.Size = UDim2.new(1, 0, ratio, 0)
				local low = curAmmo <= math.max(1, math.floor(statsNow.MagSize * 0.25))
				local col = if curAmmo <= 0
					then Color3.fromRGB(244, 63, 78)
					elseif low then Color3.fromRGB(255, 106, 0)
					else Color3.fromRGB(246, 249, 252)
				local infAmmoRet = localPlayer:GetAttribute("DevInfiniteAmmo") == true
				local reserveCur = readReserveAmmoForStats(statsNow)
				reticle.ArcFill.BackgroundColor3 = if low and not infAmmoRet then Color3.fromRGB(255, 106, 0) else Color3.fromRGB(246, 249, 252)
				reticle.ArcAmmoLbl.Text = if infAmmoRet then "INF" else string.format("%02d", curAmmo)
				reticle.ArcAmmoLbl.TextColor3 = if infAmmoRet then Color3.fromRGB(56, 228, 164) else col
				reticle.ArcStateLbl.Text = if infAmmoRet
					then "∞"
					elseif curAmmo <= 0 and reserveCur <= 0 then "EMPTY"
					elseif curAmmo <= 0 then "[R]"
					else string.format("/%02d", reserveCur)
			end
		end

		local alsManualYaw = charNow ~= nil
			and (
				(charNow:GetAttribute(ATTR.IsSprinting) == true and not isTriggerHeld and not isAdsHeld and not isReloadNow)
				or charNow:GetAttribute("AlsManualRootYaw") == true
			)
		UserGameSettings.RotationType = if allowCamRotate and not alsManualYaw
			then Enum.RotationType.CameraRelative
			else Enum.RotationType.MovementRelative

		if camera and options.OnAimPitchUpdated then
			if allowCamRotate then
				local lookY = math.clamp(camera.CFrame.LookVector.Y, -0.95, 0.95)
				options.OnAimPitchUpdated(math.asin(lookY))
			else
				options.OnAimPitchUpdated(nil)
			end
		end

		if not isMouseLockApplied then
			isMouseLockApplied = true
			if options.OnAimLockChanged then
				options.OnAimLockChanged(true)
			end
		end
	end

	RunService:BindToRenderStep(lockBindingName, Enum.RenderPriority.Camera.Value + 1, stepMouseLock)
	isLockBound = true

	local function clearCharConnections()
		for _, conn in charConnections do
			conn:Disconnect()
		end
		table.clear(charConnections)
	end

	local function watchCharacter(character: Model?)
		clearCharConnections()
		equippedTool = nil
		character:SetAttribute("ShdFirearmEquipped", false)
		prevVitalHpRatio = -1.0
		prevLimbHpSum = -1.0
		adsHitVitalsUntil = 0.0
		releaseMouseLock()
		savedShiftLockBeforeGun = false

		if not character then
			return
		end

		local function onChildAdded(child: Instance)
			if WeaponConfig.IsBallisticGun(child) then
				local gun = child :: Tool
				if equippedTool == nil then
					savedShiftLockBeforeGun = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
						and UserGameSettings.RotationType == Enum.RotationType.CameraRelative
				end
				equippedTool = gun
				character:SetAttribute("ShdFirearmEquipped", true)
				prevVitalHpRatio = -1.0
				prevLimbHpSum = -1.0
				bindToolAmmo(gun)
				local stats = WeaponConfig.ReadFromTool(gun)
				SwordAudioClient.PreloadWeaponBank(stats.WeaponId)
				SwordAudioClient.PlayGunEquip(resolveGunAudioPos(gun))
				if options.OnWeaponEquipped then
					options.OnWeaponEquipped(stats.WeaponId)
				end
			end
		end

		local function onChildRemoved(child: Instance)
			if child == equippedTool then
				equippedTool = nil
				character:SetAttribute("ShdFirearmEquipped", false)
				bindToolAmmo(nil)
				releaseMouseLock()
			end
		end

		for _, child in character:GetChildren() do
			onChildAdded(child)
		end

		table.insert(charConnections, character.ChildAdded:Connect(onChildAdded))
		table.insert(charConnections, character.ChildRemoved:Connect(onChildRemoved))
		table.insert(
			charConnections,
			character:GetAttributeChangedSignal(ATTR.MedicalActionSeq):Connect(function()
				if isLocalShooterBlocked(character) then
					clearTriggerHeld()
					cancelActiveReloadEffects(true)
				end
			end)
		)
		table.insert(
			charConnections,
			character:GetAttributeChangedSignal("LocalCarvingMonster"):Connect(function()
				if character:GetAttribute("LocalCarvingMonster") == true then
					clearTriggerHeld()
					cancelActiveReloadEffects(true)
				end
			end)
		)
		table.insert(
			charConnections,
			character:GetAttributeChangedSignal(ATTR.CqbAimPunchSeq):Connect(function()
				if equippedTool == nil then
					return
				end
				clearTriggerHeld()
				cancelActiveReloadEffects(true)
				shotPumpToken += 1
				if scopeZoomActive then
					clearAdsHeld()
				end
				pulseReticleBloom(1.35)
				if options.OnRecoilKick then
					local yawJolt = (math.random() * 2.0 - 1.0) * math.rad(2.6)
					options.OnRecoilKick(math.rad(3.1), yawJolt, 0.72, 2.0, 1.15, nil)
				end
			end)
		)
	end

	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	table.insert(connections, localPlayer.CharacterAdded:Connect(watchCharacter))
	table.insert(
		connections,
		localPlayer.CharacterRemoving:Connect(function()
			clearCharConnections()
			equippedTool = nil
			bindToolAmmo(nil)
			releaseMouseLock()
		end)
	)

	local function fireOnce(gunTool: Tool): WeaponConfig.WeaponStats?
		local char = localPlayer.Character
		local camera = Workspace.CurrentCamera
		if not char or not camera or not gunTool.Parent then
			return nil
		end
		if not checkFireAllowed(gunTool) then
			return nil
		end

		local stats = WeaponConfig.ReadFromTool(gunTool)
		local currentAmmo = predictedAmmo
		if currentAmmo ~= nil then
			predictedAmmo = math.max(0, currentAmmo - 1)
		end

		local leftArmR = readClientArmRatio(char, ATTR.LeftArmHealthRatio, LEFT_ARM_NAMES)
		local isPumpOrBolt = stats.WeaponId == "BlockShotgun" or stats.WeaponId == "HeavySniper"
		local pumpSlow = if isPumpOrBolt and leftArmR <= 0.35 then LEFT_ARM_TRAUMA_SLOW else 1.0

		canFire = false
		task.delay(stats.FireRate * pumpSlow, function()
			canFire = true
		end)

		local camCF = camera.CFrame
		local vp = camera.ViewportSize
		-- Use exact center-viewport ray matching IgnoreGuiInset=true + (0.5, 0.5) reticle dot
		local vpRay = camera:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
		local aimDir = if vpRay.Direction.Magnitude > 1e-4 then vpRay.Direction.Unit else camCF.LookVector
		local muzzlePos = resolveClientMuzzlePos(gunTool, camCF.Position)

		local ignoreList: { Instance } = { char }
		RigUtils.AppendPartyCharactersToIgnore(char, ignoreList)
		local bloodFx = Workspace:FindFirstChild("ClientBloodCubes")
		if bloodFx then
			table.insert(ignoreList, bloodFx)
		end
		local severedDebris = Workspace:FindFirstChild("SeveredLimbDebris")
		if severedDebris then
			table.insert(ignoreList, severedDebris)
		end
		local holoStage = Workspace:FindFirstChild("ShdClientHoloStage")
		if holoStage then
			table.insert(ignoreList, holoStage)
		end

		local camRayStart = vpRay.Origin + aimDir * 0.35
		local aimResult, _, _, clientHitPart = RigUtils.RaycastCombatTarget(camRayStart, aimDir * stats.MaxRange, ignoreList)

		local aimPoint = if aimResult
			then aimResult.Position
			else (vpRay.Origin + aimDir * stats.MaxRange)

		if options.OnRecoilKick then
			local rawRecMult = char:GetAttribute(ATTR.GunRecoilMult)
			local recMult = if typeof(rawRecMult) == "number" then math.clamp(rawRecMult, 0.35, 2.0) else 1.0
			-- Fractured support arm doubles long-gun recoil; damaged trigger arm or < 30 Stamina adds recoil instability
			if stats.TwoHandedLongGun and leftArmR <= 0.35 then
				recMult *= 2.0
			elseif stats.TwoHandedLongGun and leftArmR < 0.65 then
				recMult *= (1.0 + ((0.65 - leftArmR) / 0.65) * 0.55)
			end
			local rightArmR = readClientArmRatio(char, ATTR.RightArmHealthRatio, RIGHT_ARM_NAMES)
			if rightArmR < 0.65 then
				recMult *= (1.0 + ((0.65 - rightArmR) / 0.65) * 0.45)
			end
			local rawStam = char:GetAttribute(ATTR.DuelStamina)
			if typeof(rawStam) == "number" and rawStam < 30.0 then
				recMult *= (1.0 + ((30.0 - math.max(0.0, rawStam)) / 30.0) * 0.35)
			end
			local yawKick = (math.random() * 2.0 - 1.0) * math.rad(stats.RecoilYawDeg) * recMult
			options.OnRecoilKick(
				math.rad(stats.RecoilPitchDeg) * recMult,
				yawKick,
				stats.CameraShake * math.min(recMult, 2.2),
				stats.FovPunchDeg,
				stats.BodyRecoil * math.min(recMult, 1.8),
				stats.WeaponId
			)
		end

		-- Immediate local frame-0 feedback: gunshot audio + muzzle flash + light + smoke + reticle bloom
		lastLocalFireAt = os.clock()
		SwordAudioClient.PlayGunFire(stats.WeaponId, muzzlePos)
		local shotDir = (aimPoint - muzzlePos)
		local flashScale = if stats.WeaponId == "HeavySniper"
			then 1.85
			elseif stats.WeaponId == "BlockShotgun" then 1.65
			elseif stats.WeaponId == "FrontierRifle" then 1.30
			elseif stats.WeaponId == "BlockSMG" then 0.85
			else 1.05
		BallisticFx.spawnMuzzleFlash(muzzlePos, shotDir, flashScale)
		if stats.WeaponId == "HeavySniper" then
			shotPumpToken += 1
			local myBoltTok = shotPumpToken
			boltCycleStartedAt = os.clock()
			boltCycleDuration = stats.FireRate * pumpSlow
			task.delay(0.36 * pumpSlow, function()
				if shotPumpToken ~= myBoltTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				local boltPos = resolveGunAudioPos(gunTool)
				SwordAudioClient.PlaySniperBoltOpen(boltPos)
				BallisticFx.spawnShellCasing(gunTool, "HeavySniper")
				task.delay(0.44, function()
					SwordAudioClient.PlayShellCasingDrop(boltPos, false)
				end)
			end)
			task.delay(0.80 * pumpSlow, function()
				if shotPumpToken ~= myBoltTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				SwordAudioClient.PlaySniperBoltClose(resolveGunAudioPos(gunTool))
			end)
		elseif stats.WeaponId == "BlockShotgun" then
			shotPumpToken += 1
			local myPumpTok = shotPumpToken
			task.delay(0.34 * pumpSlow, function()
				if shotPumpToken ~= myPumpTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				local pumpPos = resolveGunAudioPos(gunTool)
				SwordAudioClient.PlayShotgunPumpBack(pumpPos)
				BallisticFx.spawnShellCasing(gunTool, "BlockShotgun")
				task.delay(0.42, function()
					SwordAudioClient.PlayShellCasingDrop(pumpPos, true)
				end)
			end)
			task.delay(0.56 * pumpSlow, function()
				if shotPumpToken ~= myPumpTok or equippedTool ~= gunTool or gunTool:GetAttribute(ATTR.IsReloading) == true then
					return
				end
				local curChar = localPlayer.Character
				if not curChar or isLocalShooterBlocked(curChar) then
					return
				end
				SwordAudioClient.PlayShotgunPumpForward(resolveGunAudioPos(gunTool))
			end)
		else
			BallisticFx.spawnShellCasing(gunTool, stats.WeaponId)
			local casingPos = muzzlePos
			task.delay(0.40, function()
				SwordAudioClient.PlayShellCasingDrop(casingPos, false)
			end)
		end
		if isMouseLockApplied then
			pulseReticleBloom(stats.CameraShake)
		end

		remotes.PistolFire:FireServer(aimPoint, vpRay.Origin, aimDir, clientHitPart)
		return stats
	end

	local function triggerDryFireThenAutoReload(gunTool: Tool)
		local now = os.clock()
		if (now - lastDryFireAt) >= 0.35 then
			lastDryFireAt = now
			SwordAudioClient.PlayGunDryFire(resolveGunAudioPos(gunTool))
		end
		local stats = WeaponConfig.ReadFromTool(gunTool)
		if localPlayer:GetAttribute("DevInfiniteAmmo") ~= true and readReserveAmmoForStats(stats) <= 0 then
			return
		end
		task.delay(0.12, function()
			if equippedTool == gunTool then
				requestReload(gunTool)
			end
		end)
	end

	local function setTriggerHeld(held: boolean)
		if not held then
			clearTriggerHeld()
			return
		end
		if not equippedTool or GuiService.MenuIsOpen then
			return
		end
		if not isTriggerHeld then
			isTriggerHeld = true
			localPlayer:SetAttribute("ShdTriggerHeld", true)
			if options.OnTriggerChanged then
				options.OnTriggerChanged(true)
			end
		end
		local gunTool = equippedTool :: Tool
		local allowed, wantsReload = checkFireAllowed(gunTool)
		if not allowed then
			-- Play one crisp DryFire click first so empty mags register immediately before auto-reload begins
			if wantsReload then
				triggerDryFireThenAutoReload(gunTool)
			end
			return
		end
		if not canFire then
			return
		end

		local stats = fireOnce(gunTool)
		if stats and stats.IsAutomatic then
			autoFireGen += 1
			local myGen = autoFireGen
			task.spawn(function()
				while isTriggerHeld and autoFireGen == myGen and equippedTool == gunTool do
					local liveStats = WeaponConfig.ReadFromTool(gunTool)
					task.wait(liveStats.FireRate)
					if
						not isTriggerHeld
						or autoFireGen ~= myGen
						or equippedTool ~= gunTool
						or GuiService.MenuIsOpen
						or isFreeCursorModifierDown()
					then
						break
					end
					if not liveStats.IsAutomatic then
						break
					end
					if not fireOnce(gunTool) then
						local _, emptyAfterBurst = checkFireAllowed(gunTool)
						if emptyAfterBurst then
							triggerDryFireThenAutoReload(gunTool)
						end
						break
					end
				end
			end)
		end
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not equippedTool then
				return
			end
			if
				GuiService.MenuIsOpen
				or isFreeCursorModifierDown()
				or localPlayer:GetAttribute("ShdTerminalOpen") == true
				or localPlayer:GetAttribute("ShdModalOpen") == true
			then
				return
			end

			if input.KeyCode == Enum.KeyCode.R then
				requestReload(equippedTool :: Tool)
				return
			end

			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				if not isAdsHeld then
					isAdsHeld = true
					localPlayer:SetAttribute("ShdIsAiming", true)
					if options.OnAdsChanged then
						options.OnAdsChanged(true)
					end
				end
				return
			end

			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end

			setTriggerHeld(true)
		end)
	)

	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				setTriggerHeld(false)
			elseif input.UserInputType == Enum.UserInputType.MouseButton2 and isAdsHeld then
				clearAdsHeld()
			end
		end)
	)

	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or not isMouseLockApplied then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseWheel and options.OnZoomWheel then
				options.OnZoomWheel(input.Position.Z)
			end
		end)
	)

	table.insert(
		connections,
		remotes.BulletHit.OnClientEvent:Connect(
			function(
				hitCharacter: unknown,
				limbName: unknown,
				bulletDir: unknown,
				hitPos: unknown,
				shooterPos: unknown,
				rawImpact: unknown
			)
				if
					typeof(hitCharacter) ~= "Instance"
					or not hitCharacter:IsA("Model")
					or typeof(limbName) ~= "string"
					or typeof(bulletDir) ~= "Vector3"
					or typeof(hitPos) ~= "Vector3"
				then
					return
				end
				local resolvedShooterPos = if typeof(shooterPos) == "Vector3" then shooterPos else nil
				local impactPayload = if typeof(rawImpact) == "table"
					then (rawImpact :: WeaponConfig.BulletImpactPayload)
					else nil
				if hitCharacter == localPlayer.Character then
					adsHitVitalsUntil = os.clock() + 2.8
				end
				HitReactionController.TriggerForCharacter(
					hitCharacter :: Model,
					limbName,
					bulletDir,
					hitPos,
					resolvedShooterPos,
					impactPayload
				)
			end
		)
	)

	table.insert(
		connections,
		remotes.PistolVisual.OnClientEvent:Connect(
			function(
				muzzlePos: unknown,
				hitPos: unknown,
				hitNormal: unknown,
				hitCharacter: unknown,
				rawWeaponId: unknown,
				rawHitMaterial: unknown,
				rawIsHeadshot: unknown,
				rawShooter: unknown,
				rawIsFirstPellet: unknown,
				rawHitLimb: unknown,
				rawPelletHits: unknown,
				rawShotDistance: unknown,
				rawIsPrimaryImpact: unknown
			)
				if typeof(muzzlePos) ~= "Vector3" or typeof(hitPos) ~= "Vector3" or typeof(hitNormal) ~= "Vector3" then
					return
				end

				local hitModel = if typeof(hitCharacter) == "Instance" and hitCharacter:IsA("Model")
					then hitCharacter :: Model
					else nil
				local weaponId = if typeof(rawWeaponId) == "string" then rawWeaponId :: string else "BlockPistol"
				local hitMatName = if typeof(rawHitMaterial) == "string" then rawHitMaterial :: string else nil
				local isHeadshot = rawIsHeadshot == true
				local shooterPlr = if typeof(rawShooter) == "Instance" and rawShooter:IsA("Player")
					then rawShooter :: Player
					else nil
				local isFirstPellet = rawIsFirstPellet ~= false
				local hitLimb = if typeof(rawHitLimb) == "string" then rawHitLimb :: string else nil
				local pelletHits = if typeof(rawPelletHits) == "number" then rawPelletHits :: number else 1
				local shotDistance = if typeof(rawShotDistance) == "number"
					then rawShotDistance :: number
					else ((hitPos :: Vector3) - (muzzlePos :: Vector3)).Magnitude

				local now = os.clock()
				local tracerOrigin = muzzlePos :: Vector3
				local isLocalEcho = if shooterPlr ~= nil
					then (shooterPlr == localPlayer)
					else ((now - lastLocalFireAt) <= 0.10 and equippedTool ~= nil and equippedTool.Parent ~= nil)
				if isLocalEcho then
					if equippedTool and equippedTool.Parent then
						tracerOrigin = resolveClientMuzzlePos(equippedTool, tracerOrigin)
					end
				else
					if isFirstPellet then
						SwordAudioClient.PlayGunFire(weaponId, tracerOrigin)
						if shooterPlr and shooterPlr.Character and options.OnRemoteWeaponFired then
							options.OnRemoteWeaponFired(shooterPlr.Character, weaponId, (hitPos :: Vector3) - tracerOrigin)
						end
					end
					if (now - lastRemoteFlashAt) > 0.04 then
						lastRemoteFlashAt = now
						BallisticFx.spawnMuzzleFlash(tracerOrigin, (hitPos :: Vector3) - tracerOrigin, 1.0)
					end
				end
				BallisticFx.spawnTracer(tracerOrigin, hitPos :: Vector3)
				BallisticFx.spawnHitSparks(hitPos :: Vector3, hitNormal :: Vector3, hitModel ~= nil)

				-- Server pre-selects the single highest-priority pellet per shot; fallback gate covers legacy 4-arg callers
				if hitMatName ~= "Air" and hitMatName ~= "Monster" then
					local shouldPlay = false
					if typeof(rawIsPrimaryImpact) == "boolean" then
						shouldPlay = rawIsPrimaryImpact
					else
						local gateOwner: Instance = shooterPlr or hitModel or Workspace
						local prevGate = impactGateByShooter[gateOwner]
						if not prevGate or (now - prevGate.At) > 0.030 then
							impactGateByShooter[gateOwner] = { At = now, Prio = 1 }
							shouldPlay = true
						end
					end
					if shouldPlay then
						SwordAudioClient.PlayBulletImpact(
							hitPos :: Vector3,
							hitModel ~= nil,
							isHeadshot,
							hitMatName,
							weaponId,
							hitLimb,
							pelletHits,
							shotDistance
						)
					end
				end

				if hitModel then
					if isMouseLockApplied and (shooterPlr == nil or shooterPlr == localPlayer) then
						flashHitConfirm(isHeadshot)
					end
					if options.OnNpcHit and hitModel:GetAttribute("IsInjuryNPC") == true then
						options.OnNpcHit(hitModel)
					end
				end
			end
		)
	)

	local self = {} :: PistolClient

	function self:IsAimLocked(): boolean
		return isMouseLockApplied
	end

	function self:SetTouchFireHeld(held: boolean)
		setTriggerHeld(held)
	end

	function self:ToggleTouchAds(): boolean
		if not equippedTool then
			clearAdsHeld()
			return false
		end
		if isAdsHeld then
			clearAdsHeld()
			return false
		end
		isAdsHeld = true
		localPlayer:SetAttribute("ShdIsAiming", true)
		if options.OnAdsChanged then
			options.OnAdsChanged(true)
		end
		return true
	end

	function self:RequestReload()
		if equippedTool then
			requestReload(equippedTool)
		end
	end

	function self:Destroy()
		if isLockBound then
			isLockBound = false
			RunService:UnbindFromRenderStep(lockBindingName)
		end
		clearCharConnections()
		clearToolAttrConnections()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		equippedTool = nil
		releaseMouseLock()
		aimGui:Destroy()
	end

	return self
end

return PistolClient
