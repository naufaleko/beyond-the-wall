--!strict
-- Single source of truth for touch HUD positions. Every owner places its own buttons
-- from these slots, so no module has to find and move another module's UI.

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
	GuardWheel = { 252, 132, 116 },
}

-- Top row: px from right edge to the button's right side (telemetry owns the first 202px)
local TOP_RIGHT = {
	Scan = 202,
	Bag = 252,
	Flashlight = 302,
	DevTools = 352,
}

-- Bottom centre stack, above the weapon dock
MobileHudLayout.MedBarOffsetX = -60
MobileHudLayout.GadgetLeftX = 32
MobileHudLayout.RowBottom = 62
MobileHudLayout.StealthBottom = 112
MobileHudLayout.CarryBottom = 142
MobileHudLayout.TopButtonSize = 44

local function bindViewport(target: Instance, apply: (scale: number) -> ())
	local function run()
		local cam = Workspace.CurrentCamera
		local height = if cam and cam.ViewportSize.Y > 1 then cam.ViewportSize.Y else REF_HEIGHT
		-- Floor at 0.95 keeps 44px targets from shrinking on short screens
		apply(math.clamp(height / REF_HEIGHT, 0.95, 1.08))
	end
	run()
	local cam = Workspace.CurrentCamera
	if cam then
		local conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(run)
		target.Destroying:Once(function()
			conn:Disconnect()
		end)
	end
end

function MobileHudLayout.PlaceThumb(target: GuiObject, slot: string)
	local spec = (THUMB :: { [string]: { number } })[slot]
	assert(spec, "unknown thumb slot " .. slot)
	bindViewport(target, function(scale: number)
		local size = math.round(spec[3] * scale)
		target.AnchorPoint = Vector2.new(0.5, 0.5)
		target.Position = UDim2.new(1, -math.round(spec[1] * scale), 1, -math.round(spec[2] * scale))
		target.Size = UDim2.fromOffset(size, size)
	end)
end

function MobileHudLayout.PlaceTopRight(target: GuiObject, slot: string, safeTopY: number)
	local right = (TOP_RIGHT :: { [string]: number })[slot]
	assert(right, "unknown top slot " .. slot)
	target.AnchorPoint = Vector2.new(1, 0)
	target.Position = UDim2.new(1, -right, 0, safeTopY)
	target.Size = UDim2.fromOffset(MobileHudLayout.TopButtonSize, MobileHudLayout.TopButtonSize)
end

return MobileHudLayout
