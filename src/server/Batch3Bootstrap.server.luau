--!strict

local DayNightService = require(script.Parent:WaitForChild("survival"):WaitForChild("DayNightService"))
local EncounterSpawnerService = require(script.Parent:WaitForChild("survival"):WaitForChild("EncounterSpawnerService"))
local HighwayBuilderService = require(script.Parent:WaitForChild("survival"):WaitForChild("HighwayBuilderService"))

DayNightService.Start()
EncounterSpawnerService.Start()
HighwayBuilderService.Start()
