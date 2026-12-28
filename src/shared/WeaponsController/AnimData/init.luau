--!strict
--!nonstrict
-- Thin assembler for modular weapon animation data (AnimDataModules.{PoseLibrary, ClipTable, Sampler}).
local PoseLibrary = require(script:WaitForChild("PoseLibrary"))
local ClipTable = require(script:WaitForChild("ClipTable"))
local Sampler = require(script:WaitForChild("Sampler"))

local AnimData = {}
for k, v in PoseLibrary do
	AnimData[k] = v
end
AnimData.CLIPS = ClipTable

Sampler.attach(AnimData)

local weaponFolder = script
if weaponFolder then
	for _, modName in {
		"AnimFrames_Greatsword",
		"AnimFrames_Warhammer",
		"AnimFrames_Halberd",
		"AnimFrames_TwinKatanas",
	} do
		local mod = weaponFolder:FindFirstChild(modName)
		if mod and mod:IsA("ModuleScript") then
			AnimData.addFrames(require(mod))
		end
	end
end

return AnimData
