--!strict
-- Centralized non-invasive haptic integration for Beyond the Wall.
-- Automatically hooks all PlayerGui buttons, Duel/Melee/Pistol combat,
-- HZD Monster events, Limb damage/medical/heartbeat, and locomotion impact.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
if not localPlayer then
	return
end

local clientFolder = script.Parent
if not clientFolder then
	return
end

local HapticFeedbackClient = require(clientFolder:WaitForChild("HapticFeedbackClient") :: ModuleScript)
local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(SharedFolder:WaitForChild("CharacterRemotes") :: ModuleScript)
local LimbConfig = require(SharedFolder:WaitForChild("LimbConfig") :: ModuleScript)
local SurvivalShared = SharedFolder:WaitForChild("survival")
local SurvivalRemotes = require(SurvivalShared:WaitForChild("SurvivalRemotes") :: ModuleScript)
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes") :: ModuleScript)

local ATTR = SurvivalTypes.Attributes
local lastPlayedByChannel: { [string]: number } = {}
local boundButtons: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local CONFIRM_KEYWORDS = {
	"attack",
	"fire",
	"heavy",
	"light",
	"parry",
	"dodge",
	"unlock",
	"craft",
	"buy",
	"equip",
	"calibrate",
	"confirm",
	"reset",
	"bandage",
	"medkit",
	"revive",
	"drop",
	"scan",
	"reload",
	"throw",
	"use",
}

local function playHaptic(channel: string, presetId: string, intensity: number, cooldownSec: number)
	if localPlayer:GetAttribute("LocalHapticsDisabled") == true then
		return
	end
	local now = os.clock()
	local prev = lastPlayedByChannel[channel] or 0
	if (now - prev) < cooldownSec then
		return
	end
	lastPlayedByChannel[channel] = now
	HapticFeedbackClient.Play(presetId, intensity)
end

local function getLocalRootPos(): Vector3?
	local char = localPlayer.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function distanceScale(worldPos: Vector3?, maxDist: number): number
	if not worldPos then
		return 0.65
	end
	local myPos = getLocalRootPos()
	if not myPos then
		return 0.0
	end
	local dist = (myPos - worldPos).Magnitude
	if dist >= maxDist then
		return 0.0
	end
	return math.clamp(1.0 - (dist / maxDist), 0.15, 1.0)
end

local function isConfirmButton(btn: GuiButton): boolean
	local nameLower = string.lower(btn.Name)
	local textLower = ""
	if btn:IsA("TextButton") then
		textLower = string.lower(btn.Text)
	end
	for _, kw in ipairs(CONFIRM_KEYWORDS) do
		if string.find(nameLower, kw, 1, true) or string.find(textLower, kw, 1, true) then
			return true
		end
	end
	return false
end

local function isInsideHapticLabGui(inst: Instance): boolean
	local cur: Instance? = inst
	while cur do
		if cur.Name == "BTWHapticLabGui" then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function bindGuiButton(btn: GuiButton)
	if boundButtons[btn] or isInsideHapticLabGui(btn) then
		return
	end
	boundButtons[btn] = true

	-- Fire on press-down so mobile touch buttons feel instantaneous on S10+.
	btn.MouseButton1Down:Connect(function()
		if not btn.Active or not btn.Visible then
			return
		end
		if isConfirmButton(btn) then
			playHaptic("ui", "UIConfirm", 0.9, 0.045)
		else
			playHaptic("ui", "UITap", 0.85, 0.04)
		end
	end)
end

local function setupGlobalUiHaptics()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	for _, desc in ipairs(playerGui:GetDescendants()) do
		if desc:IsA("GuiButton") then
			bindGuiButton(desc)
		end
	end
	playerGui.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("GuiButton") then
			bindGuiButton(desc)
		end
	end)
end

local function setupCharacterHaptics(character: Model)
	local charConns: { RBXScriptConnection } = {}
	local hum = character:WaitForChild("Humanoid", 10)
	local hrp = character:WaitForChild("HumanoidRootPart", 10)

	local lastHealth = if hum and hum:IsA("Humanoid") then hum.Health else 100
	local peakFallSpeed = 0.0
	local inFreefall = false

	if hum and hum:IsA("Humanoid") then
		table.insert(
			charConns,
			hum.HealthChanged:Connect(function(newHealth: number)
				local delta = newHealth - lastHealth
				lastHealth = newHealth
				if delta <= -4 and newHealth > 0 then
					local scale = math.clamp(math.abs(delta) / 42, 0.35, 0.95)
					playHaptic("damage", "GuardBreakStagger", scale, 0.14)
				end
			end)
		)

		table.insert(
			charConns,
			hum.StateChanged:Connect(function(_oldState: Enum.HumanoidStateType, newState: Enum.HumanoidStateType)
				if newState == Enum.HumanoidStateType.Freefall then
					inFreefall = true
					peakFallSpeed = 0.0
					task.spawn(function()
						while inFreefall and character.Parent and hrp and hrp:IsA("BasePart") do
							local vy = -hrp.AssemblyLinearVelocity.Y
							if vy > peakFallSpeed then
								peakFallSpeed = vy
							end
							task.wait(0.05)
						end
					end)
				elseif newState == Enum.HumanoidStateType.Landed then
					inFreefall = false
					if peakFallSpeed >= 22 then
						local impact = math.clamp((peakFallSpeed - 18) / 55, 0.3, 1.0)
						playHaptic("land", "LandImpact", impact, 0.18)
					end
					peakFallSpeed = 0.0
				elseif newState == Enum.HumanoidStateType.Jumping then
					playHaptic("jump", "FootstepSoft", 0.32, 0.18)
				end
			end)
		)
	end

	-- Medical action start feedback
	local lastMedSeq = character:GetAttribute(ATTR.MedicalActionSeq)
	table.insert(
		charConns,
		character:GetAttributeChangedSignal(ATTR.MedicalActionSeq):Connect(function()
			local seq = character:GetAttribute(ATTR.MedicalActionSeq)
			if seq ~= nil and seq ~= lastMedSeq then
				lastMedSeq = seq
				playHaptic("medical", "BandageWrap", 0.75, 0.25)
			end
		end)
	)

	-- Subtle ALS footstep contact ticks
	table.insert(
		charConns,
		character:GetAttributeChangedSignal("ALSStepCount"):Connect(function()
			local sprinting = character:GetAttribute("ALSSprinting") == true
			local intensity = if sprinting then 0.24 else 0.14
			playHaptic("footstep", "FootstepSoft", intensity, 0.22)
		end)
	)

	-- Watch local limb sever and fracture attributes
	local function bindLimbPart(part: BasePart)
		table.insert(
			charConns,
			part:GetAttributeChangedSignal("LimbSevered"):Connect(function()
				if part:GetAttribute("LimbSevered") == true then
					playHaptic("limb", "LimbDismember", 1.0, 0.2)
				end
			end)
		)
		table.insert(
			charConns,
			part:GetAttributeChangedSignal("LimbStatus"):Connect(function()
				if part:GetAttribute("LimbStatus") == "Broken" then
					playHaptic("limb", "GuardBreakStagger", 0.85, 0.2)
				end
			end)
		)
	end

	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("BasePart") then
			bindLimbPart(desc)
		end
	end

	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			for _, c in ipairs(charConns) do
				c:Disconnect()
			end
			table.clear(charConns)
		end
	end)
end

local function setupCombatAndWorldRemotes()
	-- Survival remotes (Duel, Melee, Monster, Zone)
	task.spawn(function()
		local remotes = SurvivalRemotes.WaitForClientRemotes(15)
		if not remotes then
			return
		end

		remotes.DuelEvent.OnClientEvent:Connect(function(kind: unknown, a1: unknown, a2: unknown, _a3: unknown, a4: unknown, _a5: unknown, _a6: unknown, a7: unknown)
			local localChar = localPlayer.Character
			if not localChar then
				return
			end
			local involvesLocal = (a1 == localChar) or (a2 == localChar)
			if not involvesLocal then
				return
			end

			if kind == "ParrySuccess" then
				playHaptic("combat", "ParryDeflect", 1.0, 0.08)
			elseif kind == "BlockClash" or kind == "FreeFlowDeflect" then
				playHaptic("combat", "SwordClashGrind", 0.85, 0.08)
			elseif kind == "ParryMiss" or kind == "ExhaustStumble" then
				playHaptic("combat", "GuardBreakStagger", 0.8, 0.1)
			elseif kind == "DodgeEvade" then
				playHaptic("combat", "DodgeWhoosh", 0.65, 0.1)
			elseif kind == "AttackHit" then
				local isHeavy = (a4 == true) or (a7 == true)
				playHaptic("combat", if isHeavy then "HeavyCleaverSlash" else "LightBladeStrike", 0.95, 0.07)
			elseif kind == "AttackStart" and a1 == localChar then
				local isHeavy = (a4 == true)
				playHaptic("swing", "FootstepSoft", if isHeavy then 0.45 else 0.28, 0.12)
			end
		end)

		remotes.MeleeVisual.OnClientEvent:Connect(function(attackerChar: unknown, _origin: unknown, _dir: unknown, comboIdx: unknown, hitPos: unknown)
			if attackerChar ~= localPlayer.Character then
				return
			end
			local idx = if typeof(comboIdx) == "number" then comboIdx else 1
			if typeof(hitPos) == "Vector3" then
				if idx >= 6 then
					playHaptic("combat", "HeavyCleaverSlash", 1.0, 0.08)
				else
					playHaptic("combat", "LightBladeStrike", 0.85, 0.06)
				end
			else
				playHaptic("swing", "FootstepSoft", 0.3, 0.12)
			end
		end)

		remotes.MonsterEvent.OnClientEvent:Connect(function(kind: unknown, a1: unknown, a2: unknown)
			local pos = if typeof(a2) == "Vector3"
				then a2 :: Vector3
				elseif typeof(a1) == "Vector3" then a1 :: Vector3
				elseif typeof(a1) == "Instance" and a1:IsA("Model") then (a1:GetPivot().Position)
				else nil

			if kind == "Aggro" then
				local sc = distanceScale(pos, 140)
				if sc > 0 then
					playHaptic("monster", "MonsterRoar", sc, 0.35)
				end
			elseif kind == "PartTorn" or kind == "LegCripple" then
				local sc = distanceScale(pos, 120)
				if sc > 0 then
					playHaptic("monster", "ArmorPartBreak", math.max(0.55, sc), 0.15)
				end
			elseif kind == "SacDetonate" then
				local sc = distanceScale(pos, 110)
				if sc > 0 then
					playHaptic("monster", "LimbDismember", math.max(0.6, sc), 0.2)
				end
			elseif kind == "AttackImpact" then
				local sc = distanceScale(pos, 90)
				if sc > 0 then
					playHaptic("monster", "MonsterHeavyStep", sc, 0.16)
				end
			elseif kind == "PerfectDodge" then
				playHaptic("combat", "ParryDeflect", 0.9, 0.1)
			elseif kind == "MonsterDeath" then
				local sc = distanceScale(pos, 140)
				if sc > 0 then
					playHaptic("monster", "MonsterRoar", sc * 0.8, 0.35)
				end
			elseif kind == "HitFeedback" then
				playHaptic("combat", "LightBladeStrike", 0.7, 0.06)
			elseif kind == "DropPicked" or kind == "Carved" then
				playHaptic("ui", "UIConfirm", 0.7, 0.12)
			elseif kind == "PartyScanShare" then
				playHaptic("scan", "FocusScanPulse", 0.65, 0.3)
			end
		end)

		remotes.ZoneChanged.OnClientEvent:Connect(function()
			playHaptic("zone", "FocusScanPulse", 0.4, 0.5)
		end)
	end)

	-- Character remotes (Pistol recoil, Bullet hit, Limb hit)
	task.spawn(function()
		local charRemotes = CharacterRemotes.WaitForClientRemotes(15)
		if not charRemotes then
			return
		end

		charRemotes.PistolVisual.OnClientEvent:Connect(function(shooter: unknown)
			if shooter == localPlayer or shooter == localPlayer.Character then
				playHaptic("pistol", "PistolRecoil", 0.95, 0.05)
			end
		end)

		charRemotes.BulletHit.OnClientEvent:Connect(function(a1: unknown, a2: unknown)
			if a1 == localPlayer or a1 == localPlayer.Character or a2 == localPlayer.Character then
				playHaptic("combat", "LightBladeStrike", 0.65, 0.05)
			end
		end)

		charRemotes.LimbHit.OnClientEvent:Connect(function(targetChar: unknown)
			if targetChar == localPlayer.Character then
				playHaptic("damage", "HeavyCleaverSlash", 0.85, 0.12)
			end
		end)
	end)
end

-- Low-HP / Bleeding subtle rhythmic heartbeat loop
local function startLowHpHeartbeatLoop()
	task.spawn(function()
		while true do
			task.wait(1.45)
			local char = localPlayer.Character
			if not char or not char:IsDescendantOf(Workspace) then
				continue
			end
			if char:GetAttribute(LimbConfig.IsDeadAttribute) == true then
				continue
			end
			local hum = char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or hum.MaxHealth <= 0 then
				continue
			end

			local hpRatio = hum.Health / hum.MaxHealth
			local bleeding = char:GetAttribute("IsBleeding") == true or char:GetAttribute("Bleeding") == true
			if hpRatio <= 0.30 then
				playHaptic("heartbeat", "LowHpHeartbeat", 0.8, 1.3)
			elseif bleeding then
				playHaptic("heartbeat", "LowHpHeartbeat", 0.45, 1.4)
			end
		end
	end)
end

setupGlobalUiHaptics()
setupCombatAndWorldRemotes()
startLowHpHeartbeatLoop()

if localPlayer.Character then
	setupCharacterHaptics(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(setupCharacterHaptics)
