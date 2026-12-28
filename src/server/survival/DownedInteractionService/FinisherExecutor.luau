--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local LimbTypes = require(Shared:WaitForChild("LimbTypes"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local SurvivalShared = Shared:WaitForChild("survival")
local CrimeConfig = require(SurvivalShared:WaitForChild("CrimeConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local MeleeConfig = require(SurvivalShared:WaitForChild("MeleeConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ServerRoot = script.Parent.Parent.Parent
local LimbHealthService = require(ServerRoot:WaitForChild("LimbHealthService"))
local PistolService = require(ServerRoot:WaitForChild("PistolService"))
local RagdollRigSetup = require(ServerRoot:WaitForChild("RagdollRigSetup"))
local BountyCrimeService = require(script.Parent.Parent:WaitForChild("BountyCrimeService"))
local DuelCombatService = require(script.Parent.Parent:WaitForChild("DuelCombatService"))
local LimbReattachService = require(script.Parent.Parent:WaitForChild("LimbReattachService"))
local MasteryService = require(script.Parent.Parent:WaitForChild("MasteryService"))
local MeleeService = require(script.Parent.Parent:WaitForChild("MeleeService"))
local ZoneService = require(script.Parent.Parent:WaitForChild("ZoneService"))
local Types = require(script.Parent.Types)

type FinisherSession = Types.FinisherSession
type ServiceState = Types.ServiceState

local ATTR = SurvivalTypes.Attributes
local FINISHER = MedicalConfig.Finisher

return function(state: ServiceState, helpers: any, carryTriage: any)
local function finishExecutionSession(session: FinisherSession)
	if state.FinishersByActor[session.Actor] == session then
		state.FinishersByActor[session.Actor] = nil
	end
	if state.FinisherVictims[session.Victim] == session then
		state.FinisherVictims[session.Victim] = nil
	end
	for _, nc in session.NoCollides do
		if nc.Parent then
			nc:Destroy()
		end
	end
	table.clear(session.NoCollides)
	if session.ActorChar.Parent then
		session.ActorChar:SetAttribute(ATTR.FinisherActive, false)
		session.ActorChar:SetAttribute(ATTR.DownedActorAction, "")
		-- Always restore forward blade grip in case a BladeImpale finisher was interrupted mid-flip
		MeleeService.SetBladeReverseGrip(session.ActorChar, false)
		local hum = session.ActorChar:FindFirstChildOfClass("Humanoid")
		-- Compare with tolerance because Roblox stores Humanoid.WalkSpeed as float32
		if hum and math.abs(hum.WalkSpeed - session.AppliedWalkSpeed) <= 0.25 then
			hum.WalkSpeed = session.PrevWalkSpeed
		end
	end
	if session.Victim.Parent and session.Victim:GetAttribute(ATTR.DownedLockOwner) == tostring(session.Actor.UserId) then
		session.Victim:SetAttribute(ATTR.DownedLockOwner, "")
	end
end

local function pickWeightedStyle(entries: { { Style: MedicalConfig.FinisherStyle, Weight: number } }, lastStyle: string?): MedicalConfig.FinisherStyle
	local total = 0.0
	for _, entry in entries do
		-- Anti-repeat: heavily penalize repeating the exact same execution back-to-back while keeping a safe fallback
		local w = if entry.Style == lastStyle then entry.Weight * 0.05 else entry.Weight
		total += w
	end
	if total <= 0.0 then
		return entries[1].Style
	end
	local roll = math.random() * total
	local accum = 0.0
	for _, entry in entries do
		local w = if entry.Style == lastStyle then entry.Weight * 0.05 else entry.Weight
		accum += w
		if roll <= accum then
			return entry.Style
		end
	end
	return entries[#entries].Style
end

-- Contextual Head-vs-Chest weighted random pool with anti-repeat (zero UI clutter)
local function pickFinisherStyle(
	actor: Player,
	actorChar: Model,
	victim: Model,
	gunTool: Tool?
): MedicalConfig.FinisherStyle
	if gunTool and (not FINISHER.GunExecRequiresAmmo or PistolService.HasLoadedExecutionGun(actorChar)) then
		return "GunExec"
	end

	local lastStyle = state.LastFinisherStyleByActor[actor]
	local actorRoot = helpers.getRootPart(actorChar)
	local vHeadInst = victim:FindFirstChild("Head")
	local vHead = if vHeadInst and vHeadInst:IsA("BasePart") and vHeadInst:GetAttribute("LimbSevered") ~= true
		then vHeadInst
		else nil
	local vTorso = helpers.getTorso(victim)

	local nearHead = false
	local nearChest = false
	if actorRoot and vHead and vTorso then
		local headDist = select(1, helpers.horizontalDistance(vHead.Position, actorRoot.Position))
		local torsoDist = select(1, helpers.horizontalDistance(vTorso.Position, actorRoot.Position))
		if headDist + 0.35 < torsoDist then
			nearHead = true
		elseif torsoDist + 0.35 < headDist then
			nearChest = true
		end
	end

	if helpers.isHoldingBlade(actorChar) then
		local pool: { { Style: MedicalConfig.FinisherStyle, Weight: number } }
		if not vHead then
			pool = {
				{ Style = "BladeImpale", Weight = 3.0 },
				{ Style = "BladeGuillotine", Weight = 2.0 },
				{ Style = "BladeTripleSlash", Weight = 1.5 },
			}
		elseif nearHead then
			pool = {
				{ Style = "BladeDecap", Weight = 2.4 },
				{ Style = "BladePommelCleave", Weight = 2.4 },
				{ Style = "BladeTripleSlash", Weight = 2.2 },
				{ Style = "BladeGuillotine", Weight = 2.0 },
				{ Style = "BladeImpale", Weight = 1.0 },
			}
		elseif nearChest then
			pool = {
				{ Style = "BladeImpale", Weight = 3.0 },
				{ Style = "BladeGuillotine", Weight = 2.2 },
				{ Style = "BladeTripleSlash", Weight = 2.0 },
				{ Style = "BladePommelCleave", Weight = 1.2 },
				{ Style = "BladeDecap", Weight = 1.0 },
			}
		else
			pool = {
				{ Style = "BladeImpale", Weight = 2.0 },
				{ Style = "BladeTripleSlash", Weight = 2.0 },
				{ Style = "BladeGuillotine", Weight = 2.0 },
				{ Style = "BladePommelCleave", Weight = 2.0 },
				{ Style = "BladeDecap", Weight = 1.6 },
			}
		end
		local chosen = pickWeightedStyle(pool, lastStyle)
		state.LastFinisherStyleByActor[actor] = chosen
		return chosen
	end

	local unarmedPool: { { Style: MedicalConfig.FinisherStyle, Weight: number } } = if nearHead
		then {
			{ Style = "UnarmedDoubleStomp", Weight = 2.6 },
			{ Style = "UnarmedPuntKick", Weight = 1.4 },
		}
		elseif nearChest then {
			{ Style = "UnarmedPuntKick", Weight = 2.6 },
			{ Style = "UnarmedDoubleStomp", Weight = 1.4 },
		}
		else {
			{ Style = "UnarmedDoubleStomp", Weight = 2.0 },
			{ Style = "UnarmedPuntKick", Weight = 2.0 },
		}
	local chosen = pickWeightedStyle(unarmedPool, lastStyle)
	state.LastFinisherStyleByActor[actor] = chosen
	return chosen
end

local function startFinisher(actor: Player, actorChar: Model, victim: Model)
	if helpers.isInShelter(actorChar) or helpers.isInShelter(victim) then
		helpers.toast(actor, "Info", "Executions are not possible inside the Safe Shelter.")
		return
	end
	if state.FinishersByActor[actor] or state.FinisherVictims[victim] then
		return
	end

	local actorCarry = state.CarriesByRescuer[actor]
	if actorCarry then
		carryTriage.endCarry(actorCarry, nil)
	end
	local carry = state.CarriedVictims[victim]
	if carry then
		carryTriage.endCarry(carry, nil)
	end
	LimbReattachService.DropCarriedLimb(actor, nil)

	local hum = actorChar:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end

	local gunTool = helpers.getEquippedBallisticGun(actorChar)
	local style = pickFinisherStyle(actor, actorChar, victim, gunTool)
	local spec = MedicalConfig.GetFinisherSpec(style)
	local targetPartName = spec.TargetPartName
	local stopDist = spec.StopDist
	local strikeDuration = spec.DurationSec
	local lethalHitDelay = MedicalConfig.GetFinisherLethalDelay(spec)

	local actorRoot = helpers.getRootPart(actorChar)
	local standPos, lookPoint = MedicalConfig.ComputeFinisherStandGoal(
		if actorRoot then actorRoot.Position else Vector3.zero,
		victim,
		targetPartName,
		stopDist,
		style == "GunExec"
	)

	local approachSec = 0.0
	if actorRoot and standPos and lookPoint then
		local gap = select(1, helpers.horizontalDistance(standPos, actorRoot.Position))
		if gap > 0.25 then
			-- Allow generous walk time so the actor reaches beside the victim's neck/chest before starting the strike
			approachSec = math.clamp(gap / (FINISHER.ApproachSpeed * 0.85) + 0.12, 0.14, FINISHER.MaxApproachSec)
		end
		local faceTarget = if gap > 0.45 then standPos else lookPoint
		local delta = faceTarget - actorRoot.Position
		local flat = Vector3.new(delta.X, 0.0, delta.Z)
		if flat.Magnitude > 0.15 then
			actorRoot.CFrame = CFrame.lookAt(actorRoot.Position, actorRoot.Position + flat.Unit, Vector3.yAxis)
		end
	end

	-- Temporarily disable collision between actor & victim parts so walking around/over legs to the neck never snags
	local noCollides: { NoCollisionConstraint } = {}
	if actorRoot then
		local actorParts: { BasePart } = { actorRoot }
		for _, pName in { "LowerTorso", "UpperTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } do
			local ap = actorChar:FindFirstChild(pName)
			if ap and ap:IsA("BasePart") then
				table.insert(actorParts, ap)
			end
		end
		for _, vChild in victim:GetChildren() do
			if vChild:IsA("BasePart") then
				for _, ap in actorParts do
					local nc = Instance.new("NoCollisionConstraint")
					nc.Name = "FinisherApproachNoCollide"
					nc.Part0 = ap
					nc.Part1 = vChild
					nc.Parent = actorRoot
					table.insert(noCollides, nc)
				end
			end
		end
	end

	local totalDuration = approachSec + strikeDuration
	local totalImpactDelay = approachSec + lethalHitDelay

	local prevWalkSpeed = if hum.WalkSpeed >= 4.0 then hum.WalkSpeed else 16.0
	local targetSpeed = if approachSec > 0.05 then FINISHER.ApproachSpeed else 1.5
	hum.WalkSpeed = targetSpeed
	local appliedSpeed = hum.WalkSpeed

	local session: FinisherSession = {
		Actor = actor,
		ActorChar = actorChar,
		Victim = victim,
		PrevWalkSpeed = prevWalkSpeed,
		AppliedWalkSpeed = appliedSpeed,
		NoCollides = noCollides,
		EndsAt = os.clock() + totalDuration,
	}
	state.FinishersByActor[actor] = session
	state.FinisherVictims[victim] = session

	-- Slow actor right when approach completes and the strike animation locks in
	if approachSec > 0.05 then
		task.delay(approachSec, function()
			if state.FinishersByActor[actor] ~= session or not actorChar.Parent then
				return
			end
			local h = actorChar:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				h.WalkSpeed = 1.4
				session.AppliedWalkSpeed = h.WalkSpeed
			end
		end)
	end

	-- Schedule reverse-grip blade flip & restore when specified by the finisher choreography (e.g. Centurion BladeImpale)
	if spec.ReverseGripStartSec then
		task.delay(approachSec + spec.ReverseGripStartSec, function()
			if state.FinishersByActor[actor] == session and actorChar.Parent then
				MeleeService.SetBladeReverseGrip(actorChar, true)
			end
		end)
	end
	if spec.ReverseGripEndSec then
		task.delay(approachSec + spec.ReverseGripEndSec, function()
			if state.FinishersByActor[actor] == session and actorChar.Parent then
				MeleeService.SetBladeReverseGrip(actorChar, false)
			end
		end)
	end

	-- Activate 50% damage reduction & procedural finisher pose state for the full animation window
	actorChar:SetAttribute(ATTR.FinisherActive, true)
	actorChar:SetAttribute(ATTR.DownedActorAction, "Finisher_" .. style)
	victim:SetAttribute(ATTR.DownedLockOwner, tostring(actor.UserId))
	RagdollRigSetup.SetCharacterMode(victim, "FullRagdoll")

	if state.Remotes then
		state.Remotes.DownedInteract:FireAllClients(
			"FinisherStart",
			actorChar,
			victim,
			style,
			totalDuration,
			totalImpactDelay,
			approachSec,
			targetPartName
		)
	end

	local function isActorStillExecuting(): boolean
		if state.FinishersByActor[actor] ~= session or not actorChar.Parent or not helpers.isAlive(actorChar) then
			return false
		end
		return actorChar:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
	end

	local function grantFinisherHealReward(isGunExec: boolean)
		local beforeVit = LimbHealthService.GetVitality(actorChar)
		if FINISHER.HealVitality > 0 then
			LimbHealthService.HealVitality(actorChar, FINISHER.HealVitality, true)
		end
		local vitGained = math.max(0.0, LimbHealthService.GetVitality(actorChar) - beforeVit)
		DuelCombatService.RestoreStamina(actorChar, FINISHER.AdrenalineStaminaRestore)

		local healedLimbName: string? = nil
		local limbGained = 0.0
		if FINISHER.HealWorstLimbHp > 0 then
			healedLimbName, limbGained = LimbHealthService.HealWorstIntactLimb(actorChar, FINISHER.HealWorstLimbHp)
		end

		if not isGunExec and FINISHER.AdrenalineSuppressSec > 0 then
			actorChar:SetAttribute(ATTR.AdrenalineSuppressUntil, Workspace:GetServerTimeNow() + FINISHER.AdrenalineSuppressSec)
		end

		if state.Remotes then
			state.Remotes.DownedInteract:FireAllClients(
				"FinisherHeal",
				actorChar,
				math.floor(vitGained + 0.5),
				false,
				healedLimbName or "",
				math.floor(limbGained + 0.5)
			)
		end

		local parts: { string } = {
			string.format("+%d HP", math.floor(FINISHER.HealVitality + 0.5)),
			string.format("+%d Stamina", math.floor(FINISHER.AdrenalineStaminaRestore + 0.5)),
		}
		if isGunExec then
			table.insert(parts, "-1 Round (Loud Shot)")
		else
			table.insert(parts, string.format("%ds Adrenaline", math.floor(FINISHER.AdrenalineSuppressSec + 0.5)))
		end
		helpers.toast(actor, "Medical", string.format("Finisher on %s: %s.", helpers.displayName(victim), table.concat(parts, " | ")))
	end

	-- Execute every ordered hit milestone (non-lethal wounds/severing first, PvP-interruptible lethal kill + heal at Lethal Hit)
	for _, hit in spec.Hits do
		task.delay(approachSec + hit.DelaySec, function()
			if not isActorStillExecuting() then
				if state.FinishersByActor[actor] == session then
					finishExecutionSession(session)
				end
				return
			end

			local victimAlive = victim.Parent ~= nil and helpers.isAlive(victim)
			local vHeadInst = victim:FindFirstChild("Head")
			local vHead = if vHeadInst and vHeadInst:IsA("BasePart") then vHeadInst else nil
			local vTorso = helpers.getTorso(victim)
			local aRoot = helpers.getRootPart(actorChar)
			local strikeDir = if aRoot and vTorso and (vTorso.Position - aRoot.Position).Magnitude > 0.1
				then (vTorso.Position - aRoot.Position).Unit
				else Vector3.new(0, 0, -1)

			if victim.Parent then
				if hit.Effect == "FleshLight" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						LimbHealthService.ApplyLimbDamage(victim, "UpperTorso", 18)
						LimbHealthService.ApplyBulletWound(victim, "UpperTorso", Vector3.new(0.18, 0.1, -0.3), -strikeDir, 6, 2.5, true)
					end
					if vTorso then
						vTorso:ApplyImpulse((strikeDir * 0.4 + Vector3.new(0, -0.8, 0)).Unit * (vTorso.Mass * 8.0))
					end
				elseif hit.Effect == "FleshStab" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						LimbHealthService.ApplyLimbDamage(victim, "UpperTorso", 48)
						LimbHealthService.ApplyBulletWound(victim, "UpperTorso", Vector3.new(0, 0.12, -0.35), Vector3.new(0, 0, -1), 12, 6.0, true)
					end
					if vTorso then
						vTorso:ApplyImpulse(Vector3.new(0, -1, 0) * (vTorso.Mass * 16.0))
					end
				elseif hit.Effect == "SeverArm" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						local severTarget: LimbTypes.LimbName? = nil
						local rightArm = victim:FindFirstChild("RightUpperArm")
						local leftArm = victim:FindFirstChild("LeftUpperArm")
						if rightArm and rightArm:IsA("BasePart") and rightArm:GetAttribute("LimbSevered") ~= true then
							severTarget = "RightUpperArm"
						elseif leftArm and leftArm:IsA("BasePart") and leftArm:GetAttribute("LimbSevered") ~= true then
							severTarget = "LeftUpperArm"
						end
						if severTarget then
							local sideDir = (Vector3.new(-strikeDir.Z, 0.45, strikeDir.X) + strikeDir * 0.35).Unit
							LimbHealthService.SeverLimb(victim, severTarget, sideDir, 22.0)
						else
							LimbHealthService.ApplyBulletWound(victim, "UpperTorso", Vector3.new(-0.2, 0.1, -0.3), -strikeDir, 8, 4.0, true)
						end
					end
					if vTorso then
						vTorso:ApplyImpulse((Vector3.new(-strikeDir.Z, 0.15, strikeDir.X)).Unit * (vTorso.Mass * 10.0))
					end
				elseif hit.Effect == "PommelBash" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						LimbHealthService.ApplyLimbDamage(victim, "Head", 28)
					end
					if vHead then
						vHead:ApplyImpulse((strikeDir * 0.35 + Vector3.new(0, 0.94, 0)).Unit * (vHead.Mass * 13.0))
					elseif vTorso then
						vTorso:ApplyImpulse(Vector3.new(0, 1, 0) * (vTorso.Mass * 8.0))
					end
				elseif hit.Effect == "StompFirst" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						LimbHealthService.ApplyLimbDamage(victim, "Head", 30)
						LimbHealthService.ApplyBulletWound(victim, "Head", Vector3.new(0, 0.08, -0.25), Vector3.new(0, 1, 0), 8, 2.0, true)
					end
					if vHead then
						vHead:ApplyImpulse(Vector3.new(0, -1, 0) * (vHead.Mass * 14.0))
					elseif vTorso then
						vTorso:ApplyImpulse(Vector3.new(0, -1, 0) * (vTorso.Mass * 12.0))
					end
				elseif hit.Effect == "FleshRip" then
					-- Follow-up violent sideways blade rip after Guillotine decap
					if vTorso then
						local sideYank = Vector3.new(strikeDir.Z, 0.28, -strikeDir.X).Unit
						vTorso:ApplyImpulse(sideYank * (vTorso.Mass * 12.0))
					end
				elseif hit.Effect == "BootPullout" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						BountyCrimeService.RecordCrimeAction(actor, victim, "Murder")
						LimbHealthService.ApplyLimbDamage(victim, "UpperTorso", 90)
						LimbHealthService.ApplyBulletWound(victim, "UpperTorso", Vector3.new(0, 0.12, -0.35), Vector3.new(0, 0, -1), 60, 8.0, true)
						LimbHealthService.ForceMortalCollapse(victim, FINISHER.CollapseSec)
					end
					if vTorso then
						local kickPush = (strikeDir * 0.90 + Vector3.new(0.0, 0.24, 0.0)).Unit
						vTorso:ApplyImpulse(kickPush * (vTorso.Mass * 19.0))
					end
				elseif hit.Effect == "Decap" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						BountyCrimeService.RecordCrimeAction(actor, victim, "Murder")
						local throwSpeed = if style == "BladeGuillotine" then 32.0 elseif style == "BladeTripleSlash" then 28.0 else 26.0
						local decapDir = (strikeDir * 0.65 + Vector3.new(0.0, 0.75, 0.0)).Unit
						local severed = LimbHealthService.SeverLimb(victim, "Head", decapDir, throwSpeed)
						if not severed then
							LimbHealthService.ForceMortalCollapse(victim, FINISHER.CollapseSec)
						end
					end
					if vTorso then
						local crushMult = if style == "BladeGuillotine" then 22.0 else 10.0
						vTorso:ApplyImpulse(Vector3.new(0, -1, 0) * (vTorso.Mass * crushMult))
					end
				elseif hit.Effect == "StompLethal" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						BountyCrimeService.RecordCrimeAction(actor, victim, "Murder")
						LimbHealthService.ApplyLimbDamage(victim, "Head", 90)
						LimbHealthService.ForceMortalCollapse(victim, FINISHER.CollapseSec)
					end
					if vHead then
						vHead:ApplyImpulse(Vector3.new(0, -1, 0) * (vHead.Mass * 22.0))
					end
					if vTorso then
						vTorso:ApplyImpulse(Vector3.new(0, -1, 0) * (vTorso.Mass * 18.0))
					end
				elseif hit.Effect == "PuntKick" then
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						BountyCrimeService.RecordCrimeAction(actor, victim, "Murder")
						LimbHealthService.ApplyLimbDamage(victim, "UpperTorso", 85)
						LimbHealthService.ForceMortalCollapse(victim, FINISHER.CollapseSec)
					end
					local launchDir = (strikeDir * 0.88 + Vector3.new(0.0, 0.48, 0.0)).Unit
					if vTorso then
						vTorso:ApplyImpulse(launchDir * (vTorso.Mass * 42.0))
					end
					if vHead then
						vHead:ApplyImpulse(launchDir * (vHead.Mass * 36.0))
					end
				elseif hit.Effect == "GunExec" then
					local consumed = true
					if FINISHER.GunExecRequiresAmmo then
						consumed = select(1, PistolService.TryConsumeRoundForExecution(actor, actorChar))
					end
					if not consumed then
						helpers.toast(actor, "Danger", "Chamber empty - Gun Execution aborted!")
						finishExecutionSession(session)
						return
					end
					if victimAlive then
						LimbHealthService.RecordAttacker(victim, actor)
						BountyCrimeService.RecordCrimeAction(actor, victim, "Murder")
						local aimPart = vHead or vTorso
						local hitPos = if aimPart then aimPart.Position else Vector3.zero
						local muzzlePos = hitPos + Vector3.new(0, 2.2, 0)
						if gunTool and gunTool.Parent == actorChar then
							local handle = gunTool:FindFirstChild("Handle")
							if handle and handle:IsA("BasePart") then
								muzzlePos = handle.Position + handle.CFrame.LookVector * 0.8
							end
						elseif aRoot then
							muzzlePos = aRoot.Position + Vector3.new(0, 1.1, 0) + aRoot.CFrame.LookVector * 1.4
						end
						local shotDir = if (hitPos - muzzlePos).Magnitude > 0.05 then (hitPos - muzzlePos).Unit else Vector3.new(0, -1, 0)
						local stats = if gunTool and gunTool.Parent == actorChar then WeaponConfig.ReadFromTool(gunTool) else nil
						local execWeaponId = if stats then stats.WeaponId else "BlockPistol"
						local execPellets = if stats then stats.PelletCount else 1
						local execDist = (hitPos - muzzlePos).Magnitude
						if state.CharRemotesRef then
							state.CharRemotesRef.PistolVisual:FireAllClients(
								muzzlePos,
								hitPos,
								-shotDir,
								victim,
								execWeaponId,
								"Plastic",
								true,
								actor,
								false,
								"Head",
								execPellets,
								execDist,
								true
							)
							state.CharRemotesRef.BulletHit:FireAllClients(victim, "Head", shotDir, hitPos, muzzlePos, nil, execWeaponId, execPellets)
						end
						local isPointBlankShotgun = stats ~= nil and stats.CanDismember and not stats.DismemberRequiresZeroHp
						if isPointBlankShotgun and vHead then
							LimbHealthService.SeverLimb(victim, "Head", shotDir, stats.DismemberThrowSpeed)
						else
							LimbHealthService.ApplyLimbDamage(victim, "Head", 60)
							LimbHealthService.ApplyBulletWound(victim, "Head", Vector3.new(0, 0.05, -0.35), -shotDir, 100, 14.0, true)
							LimbHealthService.ForceMortalCollapse(victim, 0.45)
						end
						if aimPart then
							aimPart:ApplyImpulse(shotDir * (aimPart.Mass * 18.0))
						end
					end
				end
			end

			if hit.IsLethal then
				grantFinisherHealReward(style == "GunExec")
			end
		end)
	end

	task.delay(totalDuration, function()
		finishExecutionSession(session)
	end)
end


	return {
		finishExecutionSession = finishExecutionSession,
		startFinisher = startFinisher,
	}
end
