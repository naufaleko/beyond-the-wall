--!strict
-- Thin facade for modular Horizon weapon VFX (VFXModules.{Primitives, SlashAndHitFX, GroundSlamFX}).
local SkillFX = require(script:WaitForChild('SkillFX'))
local Primitives = require(script:WaitForChild('Primitives'))
local SlashAndHitFX = require(script:WaitForChild('SlashAndHitFX'))
local GroundFracture = require(script:WaitForChild('GroundFracture'))
local GroundSlamFX = require(script:WaitForChild('GroundSlamFX'))

local VFX = {}

VFX.addShake = Primitives.addShake
VFX.addKick = Primitives.addKick
function VFX.spawnElementBurst(pos, wCfg, power)
	local holder = Primitives.newHolder(CFrame.new(pos), 1.0)
	SlashAndHitFX.elementBurst(holder, wCfg, Vector3.zero, power or 1)
end
VFX.setTrailsEnabled = Primitives.setTrailsEnabled
VFX.spawnSlashWave = SlashAndHitFX.spawnSlashWave
VFX.spawnHitFX = SlashAndHitFX.spawnHitFX
VFX.spawnGroundSlam = GroundSlamFX.spawnGroundSlam
VFX.playGroundSlam = GroundSlamFX.play
VFX.setSlamQuality = GroundSlamFX.setQuality
VFX.castFloor = GroundFracture.castFloor
VFX.groundStyleOf = GroundFracture.styleOf
VFX.dressGroundTop = GroundFracture.dressTop

VFX.chargeAura = SkillFX.chargeAura
VFX.solarWave = SkillFX.solarWave
VFX.stormCharge = SkillFX.stormCharge
VFX.phaseStep = SkillFX.phaseStep

return VFX

