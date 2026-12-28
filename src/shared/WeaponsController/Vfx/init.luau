--!strict
-- Thin facade for modular Horizon weapon VFX (VFXModules.{Primitives, SlashAndHitFX, GroundSlamFX}).
local SkillFX = require(script:WaitForChild('SkillFX'))
local Primitives = require(script:WaitForChild('Primitives'))
local SlashAndHitFX = require(script:WaitForChild('SlashAndHitFX'))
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

VFX.chargeAura = SkillFX.chargeAura
VFX.solarWave = SkillFX.solarWave
VFX.lavaCracks = SkillFX.lavaCracks
VFX.stormCharge = SkillFX.stormCharge
VFX.phaseStep = SkillFX.phaseStep

return VFX

