--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local WorkbenchConfig = require(SurvivalShared:WaitForChild("WorkbenchConfig"))
local ZoneConfig = require(SurvivalShared:WaitForChild("ZoneConfig"))

local ServerRoot = script.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))

local MonsterAiService = require(script.Parent:WaitForChild("MonsterAiService"))
local MonsterComponentService = require(script.Parent:WaitForChild("MonsterComponentService"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type ThrowableKind = WorkbenchConfig.ThrowableKind

type PlayerThrowableState = {
	DecoyCan: number,
	AcidVial: number,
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

local function syncAttributes(player: Player, st: PlayerThrowableState)
	if not player.Parent then
		return
	end
	-- Auto-switch active slot when current selection hits 0 and the other gadget has stock
	if st.ActiveKind == "DecoyCan" and st.DecoyCan <= 0 and st.AcidVial > 0 then
		st.ActiveKind = "AcidVial"
	elseif st.ActiveKind == "AcidVial" and st.AcidVial <= 0 and st.DecoyCan > 0 then
		st.ActiveKind = "DecoyCan"
	end
	player:SetAttribute(ATTR.ThrowableDecoyCount, st.DecoyCan)
	player:SetAttribute(ATTR.ThrowableAcidCount, st.AcidVial)
	player:SetAttribute(ATTR.ActiveThrowableKind, st.ActiveKind)
end

local function getState(player: Player): PlayerThrowableState
	local existing = states[player]
	if existing then
		return existing
	end
	local fresh: PlayerThrowableState = {
		-- Start every survivor with 1 salvaged tin can so stealth luring is immediately playable on Expedition 1
		DecoyCan = 1,
		AcidVial = 0,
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
	local st = getState(player)
	return if kind == "AcidVial" then st.AcidVial else st.DecoyCan
end

function ThrowableService.AddThrowable(player: Player, kind: ThrowableKind, amount: number): number
	if not player.Parent or amount <= 0 then
		return 0
	end
	local st = getState(player)
	local cap = if kind == "AcidVial" then WorkbenchConfig.ThrowableCaps.AcidVial else WorkbenchConfig.ThrowableCaps.DecoyCan
	local cur = if kind == "AcidVial" then st.AcidVial else st.DecoyCan
	local nextVal = math.clamp(cur + math.floor(amount), 0, cap)
	local gained = nextVal - cur
	if gained <= 0 then
		return 0
	end
	if kind == "AcidVial" then
		st.AcidVial = nextVal
		st.ActiveKind = "AcidVial"
	else
		st.DecoyCan = nextVal
		if st.AcidVial <= 0 then
			st.ActiveKind = "DecoyCan"
		end
	end
	syncAttributes(player, st)
	return gained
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

local function resolveImpact(proj: SimProjectile, hitPos: Vector3)
	local ev = eventRemote
	if proj.Kind == "DecoyCan" then
		local lured = MonsterAiService.NotifyDecoyLure(hitPos, WorkbenchConfig.DecoyLureRadiusStuds)
		if ev then
			ev:FireAllClients("DecoyImpact", hitPos, lured)
		end
		if lured > 0 and proj.Thrower.Parent then
			toast(proj.Thrower, "Info", string.format("Decoy Can lured %d nearby threat%s.", lured, if lured == 1 then "" else "s"))
		end
	else
		LimbHealthService.MarkPlayerCombatTagged(proj.Thrower)
		MonsterComponentService.ApplyAcidSplash(
			proj.Thrower,
			hitPos,
			WorkbenchConfig.AcidSplashRadiusStuds,
			WorkbenchConfig.AcidArmorTearDamage,
			WorkbenchConfig.AcidBodyDamage,
			WorkbenchConfig.AcidSoftenDurationSec
		)
		if ev then
			ev:FireAllClients("AcidImpact", hitPos)
		end
	end
end

local function handleThrowableAction(player: Player, rawAction: unknown, rawTargetPos: unknown, rawCharge: unknown)
	if typeof(rawAction) ~= "string" then
		return
	end
	local st = getState(player)
	if rawAction == "CycleKind" then
		st.ActiveKind = if st.ActiveKind == "DecoyCan" then "AcidVial" else "DecoyCan"
		player:SetAttribute(ATTR.ActiveThrowableKind, st.ActiveKind)
		local label = if st.ActiveKind == "AcidVial" then "Acid Vial Bomb" else "Acoustic Decoy Can"
		toast(player, "Info", "Selected throwable [G]: " .. label)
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
	if ZoneService.IsInSafeShelter(player.Character) then
		toast(player, "Info", "Step outside Safe Shelter to throw tactical gadgets.")
		return
	end

	local kind = st.ActiveKind
	local have = if kind == "AcidVial" then st.AcidVial else st.DecoyCan
	if have <= 0 then
		local altKind: ThrowableKind = if kind == "AcidVial" then "DecoyCan" else "AcidVial"
		local altHave = if altKind == "AcidVial" then st.AcidVial else st.DecoyCan
		if altHave > 0 then
			kind = altKind
			st.ActiveKind = altKind
			have = altHave
		else
			toast(player, "Info", "No throwables left. Craft Decoy Cans or Acid Vials at the Artisan Workbench.")
			return
		end
	end

	st.LastThrowAt = now
	if kind == "AcidVial" then
		st.AcidVial = math.max(0, st.AcidVial - 1)
	else
		st.DecoyCan = math.max(0, st.DecoyCan - 1)
	end
	syncAttributes(player, st)

	local startPos = root.Position + Vector3.new(0, 1.35, 0) + root.CFrame.LookVector * 1.2
	local aimDir = root.CFrame.LookVector
	if typeof(rawTargetPos) == "Vector3" and isFiniteVector(rawTargetPos :: Vector3) then
		local delta = (rawTargetPos :: Vector3) - startPos
		if delta.Magnitude > 0.5 then
			aimDir = delta.Unit
		end
	end

	local speed = if kind == "AcidVial" then WorkbenchConfig.AcidThrowSpeed else WorkbenchConfig.DecoyThrowSpeed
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
			ActiveKind = "DecoyCan",
		}
	end
	return {
		DecoyCan = st.DecoyCan,
		AcidVial = st.AcidVial,
		ActiveKind = st.ActiveKind,
	}
end

function ThrowableService.ApplyProfileData(player: Player, rawData: unknown)
	local st = getState(player)
	st.DecoyCan = 1
	st.AcidVial = 0
	st.ActiveKind = "DecoyCan"
	if type(rawData) == "table" then
		local data = rawData :: { [string]: any }
		if type(data.DecoyCan) == "number" and data.DecoyCan == data.DecoyCan then
			st.DecoyCan = math.clamp(math.floor(data.DecoyCan), 0, WorkbenchConfig.ThrowableCaps.DecoyCan)
		end
		if type(data.AcidVial) == "number" and data.AcidVial == data.AcidVial then
			st.AcidVial = math.clamp(math.floor(data.AcidVial), 0, WorkbenchConfig.ThrowableCaps.AcidVial)
		end
		if data.ActiveKind == "AcidVial" or data.ActiveKind == "DecoyCan" then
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
		if #activeProjectiles == 0 then
			return
		end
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
					resolveImpact(proj, hit.Position)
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
