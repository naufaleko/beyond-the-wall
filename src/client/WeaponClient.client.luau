--!strict
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local WeaponsFolder = ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController')
local WeaponConfig = require(WeaponsFolder:WaitForChild('Config'))
local WeaponController = require(WeaponsFolder)
local WeaponVFX = require(WeaponsFolder:WaitForChild('Vfx'))
local WeaponAudio = require(WeaponsFolder:WaitForChild('Audio'))
local Feel = require(WeaponsFolder:WaitForChild('Feel'))
local RemoteObserver = require(WeaponsFolder:WaitForChild('RemoteObserver'))
local WeaponHUD = require(script.Parent:WaitForChild('ui'):WaitForChild('WeaponHud'))
local PerformanceTierClient = require(script.Parent:WaitForChild('ui'):WaitForChild('PerformanceTierClient'))

RemoteObserver.start()

WeaponVFX.setSlamQuality(PerformanceTierClient.GetPresetId())
PerformanceTierClient.OnChanged(function(presetId)
	WeaponVFX.setSlamQuality(presetId)
end)

local player = Players.LocalPlayer
local curCtrl = nil
local curHud = nil

local function onCharacter(character)
	if curCtrl then curCtrl:destroy(); curCtrl = nil end
	if curHud then curHud:destroy(); curHud = nil end
	curCtrl = WeaponController.new(character)
	curHud = WeaponHUD.new(character)
end

if player.Character then
	task.spawn(onCharacter, player.Character)
end
player.CharacterAdded:Connect(onCharacter)

-- Replicate slam & hit VFX/SFX from other players cleanly.
task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild('WeaponRemotes', 15)
	if not remotes then return end
	local ev = remotes:WaitForChild('WeaponVFXBroadcast', 10)
	if not ev then return end
	local charging = {}
	ev.OnClientEvent:Connect(function(srcPlayer, kind, weaponId, pos, vec, arg1, arg2)
		local cfg = WeaponConfig.weapons[weaponId]
		if not cfg then return end
		-- Server-decided skill hits are shown to everyone, including the caster.
		if kind == 'skillhit' then
			WeaponVFX.spawnHitFX(pos, -vec.Unit, cfg, arg1 == true)
			WeaponAudio.playHit(pos, cfg.element, arg1 == true)
			Feel.flashTarget(arg2, cfg.primaryColor, 0.25)
			if srcPlayer == player then Feel.impact(vec, 0.6) end
			return
		end
		if srcPlayer == player then return end
		if kind == 'charge' or kind == 'skill' then -- end a remote player's charge effects
			local stop = charging[srcPlayer]
			if stop then stop() end
		end
		if kind == 'charge' then
			local root = srcPlayer.Character and srcPlayer.Character:FindFirstChild('HumanoidRootPart')
			if not root then return end
			local setAura, stopAura = WeaponVFX.chargeAura(root, cfg)
			local setHum, stopHum = WeaponAudio.chargeLoop(root)
			local started = os.clock()
			local conn
			local function stop()
				charging[srcPlayer] = nil
				conn:Disconnect()
				stopAura()
				stopHum()
			end
			conn = game:GetService('RunService').Heartbeat:Connect(function()
				local t = (os.clock() - started) / cfg.skill.chargeTime
				setAura(t)
				setHum(t)
				if t > 2 then stop() end -- the caster was interrupted
			end)
			charging[srcPlayer] = stop
			return
		end
		if kind == 'skill' then
			local sk = cfg.skill
			if sk.kind == 'solarWave' then
				local width = sk.minWidth + (sk.width - sk.minWidth) * arg2
				WeaponVFX.solarWave(pos, vec, arg1, width, arg1 / sk.speed, cfg, arg2)
			elseif sk.kind == 'stormCharge' then
				WeaponVFX.stormCharge(pos, pos + vec * arg1, sk.dashTime, cfg)
			elseif sk.kind == 'phaseStep' then
				WeaponVFX.phaseStep(srcPlayer.Character, pos, pos + vec * arg1, sk.dashTime, sk.detonate, cfg)
			end
			return
		end
		if kind == 'slam' then
			local mat = Enum.Material[arg1] or Enum.Material.Concrete
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			local excl = {}
			local vf = workspace:FindFirstChild('WeaponVFX')
			if vf then table.insert(excl, vf) end
			local ar = workspace:FindFirstChild('CombatTestArena')
			if ar then table.insert(excl, ar) end
			rp.FilterDescendantsInstances = excl
			local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -6, 0), rp)
			local gInst = hit and hit.Instance or nil
			local gCol = if gInst and gInst:IsA('BasePart') then gInst.Color else Color3.fromRGB(130, 130, 128)
			WeaponVFX.spawnGroundSlam(pos, vec, mat, gCol, cfg, arg2 or 1.0, gInst)
			WeaponAudio.playSlam(pos, arg2 or 1.0)
		elseif kind == 'hit' then
			WeaponVFX.spawnHitFX(pos, vec, cfg, arg1 == true)
			WeaponAudio.playHit(pos, cfg.element, arg1 == true)
		end
	end)
end)


