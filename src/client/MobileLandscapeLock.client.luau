--!strict

-- Forces iOS/Android mobile and tablet players into Landscape immediately upon joining while allowing 180-degree flip
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local TARGET_ORIENTATION = Enum.ScreenOrientation.LandscapeSensor

pcall(function()
	StarterGui.ScreenOrientation = TARGET_ORIENTATION
end)

local localPlayer = Players.LocalPlayer
if localPlayer then
	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

	local function enforceLandscape()
		local current = playerGui.ScreenOrientation
		if
			current ~= TARGET_ORIENTATION
			and current ~= Enum.ScreenOrientation.LandscapeLeft
			and current ~= Enum.ScreenOrientation.LandscapeRight
		then
			playerGui.ScreenOrientation = TARGET_ORIENTATION
		end
	end

	playerGui.ScreenOrientation = TARGET_ORIENTATION
	playerGui:SetAttribute("MobileLandscapeLocked", true)
	playerGui:GetPropertyChangedSignal("ScreenOrientation"):Connect(enforceLandscape)
end
