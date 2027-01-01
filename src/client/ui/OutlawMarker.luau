--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))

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
	local function block(host: Instance, x: number, y: number, w: number, h: number, color: Color3, layer: number, rounded: boolean): Frame
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(x, y)
		frame.Size = UDim2.fromScale(w, h)
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.ZIndex = layer
		frame.Parent = host
		if rounded then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = frame
		end
		return frame
	end

	local badge = block(parent, 0.5, 0.5, 0, 0, C.CriticalBg, zIndex, true)
	badge.Name = "OutlawIcon"
	badge.Size = UDim2.fromOffset(sizePx, sizePx)
	ShdUiTheme.AddStroke(badge, C.CriticalRed, math.max(1.4, sizePx * 0.07), 0)
	block(badge, 0.5, 0.42, 0.56, 0.48, C.TextPrimary, zIndex + 1, true)
	block(badge, 0.5, 0.68, 0.32, 0.20, C.TextPrimary, zIndex + 1, false)
	block(badge, 0.39, 0.45, 0.14, 0.16, C.CriticalBg, zIndex + 2, true)
	block(badge, 0.61, 0.45, 0.14, 0.16, C.CriticalBg, zIndex + 2, true)
	return badge
end

return OutlawMarker
