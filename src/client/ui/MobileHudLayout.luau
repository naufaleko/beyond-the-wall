--!strict
-- Single source of truth for touch HUD positions. Every owner places its own buttons
-- from these slots, so no module has to find and move another module's UI.

local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local MobileHudLayout = {}

local REF_HEIGHT = 402.0

-- Thumb arc: { centre px from right, centre px from bottom, diameter }, device-safe area
local THUMB = {
	Primary = { 74, 76, 60 },
	Secondary = { 138, 52, 48 },
	Dodge = { 142, 112, 44 },
	Jump = { 96, 146, 44 },
	Reload = { 38, 140, 44 },
	Stance = { 36, 194, 44 },
	Steady = { 196, 84, 44 },
	GuardWheel = { 252, 163, 116 },
}

-- Top right buttons: { px from the right edge, px below the safe top }
local TOP_RIGHT = {
	Bag = { 14, 0 },
	Scan = { 64, 0 },
	Flashlight = { 114, 0 },
	DevTools = { 114, 50 },
	DuelGyro = { 64, 50 },
}

-- The top of a phone is split into three lanes that never touch:
-- minimap and mission text on the left, one banner in the middle, buttons on the right
local MINIMAP_LEFT = 12
local MINIMAP_PX = 104
local LANE_GAP = 8
MobileHudLayout.TelemetryWidth = 160
local BUTTON_LANE = 14 + 3 * 44 + 2 * 6
-- Banner lane rows, px below the safe top: boss bar, then a banner, then a slim row above the dock.
-- On the shortest phone (360 px) the dock row starts right under row 3, so row 3 holds 44 px at most.
MobileHudLayout.BannerRow2 = 72
MobileHudLayout.BannerRow3 = 118

-- Bottom centre stack, above the weapon dock
MobileHudLayout.MedBarOffsetX = -60
MobileHudLayout.GadgetLeftX = 32
MobileHudLayout.RowBottom = 62
MobileHudLayout.StealthBottom = 112
MobileHudLayout.CarryBottom = 110
MobileHudLayout.CarryLeftX = 32
MobileHudLayout.TopButtonSize = 44
MobileHudLayout.MinimapLeft = MINIMAP_LEFT
MobileHudLayout.MinimapPx = MINIMAP_PX

local function bindViewport(target: Instance, apply: (scale: number, minimapScale: number) -> ())
	local function run()
		local cam = Workspace.CurrentCamera
		local height = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize.Y else REF_HEIGHT
		-- Floor at 0.95 keeps 44px targets from shrinking on short screens
		apply(math.clamp(height / REF_HEIGHT, 0.95, 1.08), math.clamp(height / REF_HEIGHT, 0.78, 1.0))
	end
	run()
	-- The top bar reports its height only after the first frames, so the lanes follow it live
	local conns = { GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(run) }
	local cam = Workspace.CurrentCamera
	if cam then
		table.insert(conns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(run))
	end
	target.Destroying:Once(function()
		for _, conn in conns do
			conn:Disconnect()
		end
	end)
end

-- First free pixel under Roblox's own top bar, for guis that ignore the inset
function MobileHudLayout.GetTop(): number
	return math.max(58, GuiService:GetGuiInset().Y)
end

function MobileHudLayout.PlaceThumb(target: GuiObject, slot: string)
	local spec = (THUMB :: { [string]: { number } })[slot]
	assert(spec, "unknown thumb slot " .. slot)
	bindViewport(target, function(scale: number)
		local size = math.max(44, math.round(spec[3] * scale))
		target.AnchorPoint = Vector2.new(0.5, 0.5)
		target.Position = UDim2.new(1, -math.round(spec[1] * scale), 1, -math.round(spec[2] * scale))
		target.Size = UDim2.fromOffset(size, size)
	end)
end

function MobileHudLayout.PlaceTopRight(target: GuiObject, slot: string)
	local spec = (TOP_RIGHT :: { [string]: { number } })[slot]
	assert(spec, "unknown top slot " .. slot)
	target.AnchorPoint = Vector2.new(1, 0)
	target.Size = UDim2.fromOffset(MobileHudLayout.TopButtonSize, MobileHudLayout.TopButtonSize)
	bindViewport(target, function()
		target.Position = UDim2.new(1, -spec[1], 0, MobileHudLayout.GetTop() + spec[2])
	end)
end

function MobileHudLayout.PlaceMinimap(target: GuiObject, scaleInst: UIScale)
	bindViewport(target, function(_scale: number, minimapScale: number)
		scaleInst.Scale = minimapScale
		target.Position = UDim2.fromOffset(MINIMAP_LEFT, MobileHudLayout.GetTop())
	end)
end

-- Mission text lane, right beside the minimap
function MobileHudLayout.PlaceTelemetry(target: GuiObject)
	target.AnchorPoint = Vector2.new(0, 0)
	bindViewport(target, function(_scale: number, minimapScale: number)
		local left = MINIMAP_LEFT + math.round(MINIMAP_PX * minimapScale) + LANE_GAP
		target.Position = UDim2.fromOffset(left, MobileHudLayout.GetTop())
	end)
end

-- Spot directly under the minimap
function MobileHudLayout.PlaceUnderMinimap(target: GuiObject, headerPx: number)
	target.AnchorPoint = Vector2.new(0, 0)
	bindViewport(target, function(_scale: number, minimapScale: number)
		target.Position = UDim2.fromOffset(
			MINIMAP_LEFT,
			MobileHudLayout.GetTop() + math.round((MINIMAP_PX + headerPx) * minimapScale) + 6
		)
	end)
end

function MobileHudLayout.GetBannerLeft(minimapScale: number?): number
	local cam = Workspace.CurrentCamera
	local height = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize.Y else REF_HEIGHT
	local scale = minimapScale or math.clamp(height / REF_HEIGHT, 0.78, 1.0)
	return MINIMAP_LEFT + math.round(MINIMAP_PX * scale) + LANE_GAP * 2 + MobileHudLayout.TelemetryWidth
end

function MobileHudLayout.GetBannerRight(): number
	local cam = Workspace.CurrentCamera
	return (if cam then cam.ViewportSize.X else 874) - BUTTON_LANE - LANE_GAP
end

-- Banner lane between the mission text and the buttons. Width follows the screen, height is the owner's.
function MobileHudLayout.PlaceBanner(target: GuiObject, rowY: number, maxWidth: number)
	local limit = target:FindFirstChildOfClass("UISizeConstraint") or Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(maxWidth, math.huge)
	limit.Parent = target
	target.AnchorPoint = Vector2.new(0, 0)
	bindViewport(target, function(_scale: number, minimapScale: number)
		local left = MobileHudLayout.GetBannerLeft(minimapScale)
		target.Position = UDim2.fromOffset(left, MobileHudLayout.GetTop() + rowY)
		target.Size = UDim2.new(1, -(left + BUTTON_LANE + LANE_GAP), target.Size.Y.Scale, target.Size.Y.Offset)
	end)
end

-- Same lane for things that size themselves to their text
function MobileHudLayout.PlaceInBannerLane(target: GuiObject, rowY: number)
	target.AnchorPoint = Vector2.new(0, 0)
	bindViewport(target, function(_scale: number, minimapScale: number)
		target.Position = UDim2.fromOffset(MobileHudLayout.GetBannerLeft(minimapScale), MobileHudLayout.GetTop() + rowY)
	end)
end

-- Wide text card for moments when the mission lane is empty (tutorial steps)
function MobileHudLayout.PlaceWideBanner(target: GuiObject, maxWidth: number)
	local limit = target:FindFirstChildOfClass("UISizeConstraint") or Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(maxWidth, math.huge)
	limit.Parent = target
	target.AnchorPoint = Vector2.new(0, 0)
	bindViewport(target, function(_scale: number, minimapScale: number)
		local left = MINIMAP_LEFT + math.round(MINIMAP_PX * minimapScale) + LANE_GAP
		target.Position = UDim2.fromOffset(left, MobileHudLayout.GetTop())
		target.Size = UDim2.new(1, -(left + BUTTON_LANE + LANE_GAP), target.Size.Y.Scale, target.Size.Y.Offset)
	end)
end

return MobileHudLayout
