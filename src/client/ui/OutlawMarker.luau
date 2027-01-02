--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local ShdIcons = require(script.Parent:WaitForChild("ShdIcons"))

export type TrackedArea = {
	UserId: number,
	PlayerName: string,
	X: number,
	Z: number,
	Radius: number,
}

local ATTR = SurvivalTypes.Attributes
local C = ShdUiTheme.Colors

local OutlawMarker = {}

-- Shared by the bounty board panel (writer) and the tactical map (reader)
local trackedArea: TrackedArea? = nil

function OutlawMarker.SetTrackedArea(area: TrackedArea?)
	trackedArea = area
end

function OutlawMarker.GetTrackedArea(): TrackedArea?
	return trackedArea
end

-- Returns the bounty, or nil when the player is not an Outlaw
function OutlawMarker.GetBounty(player: Player): number?
	local wanted = player:GetAttribute(ATTR.WantedLevel)
	if typeof(wanted) ~= "number" or wanted <= 0 then
		return nil
	end
	local bounty = player:GetAttribute(ATTR.BountyGold)
	return if typeof(bounty) == "number" then math.floor(bounty) else 0
end

function OutlawMarker.CreateIcon(parent: Instance, sizePx: number, zIndex: number): Frame
	local badge = Instance.new("Frame")
	badge.Name = "OutlawIcon"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.5, 0.5)
	badge.Size = UDim2.fromOffset(sizePx, sizePx)
	badge.BackgroundColor3 = C.CriticalRed
	badge.BorderSizePixel = 0
	badge.ZIndex = zIndex
	badge.Parent = parent
	ShdIcons.Create(badge, "Skull", math.floor(sizePx * 0.74), C.OrangeInk, zIndex + 1)
	return badge
end

return OutlawMarker
