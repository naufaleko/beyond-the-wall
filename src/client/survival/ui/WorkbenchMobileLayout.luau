--!strict

local WorkbenchPcLayout = require(script.Parent:WaitForChild("WorkbenchPcLayout"))

type WorkbenchStripSpec = WorkbenchPcLayout.WorkbenchStripSpec

local MobileHudLayout = require(script.Parent.Parent.Parent:WaitForChild("ui"):WaitForChild("MobileHudLayout"))

local WorkbenchMobileLayout = {}

-- Sits right of centre, one row above the weapon dock, clear of the thumb arc
WorkbenchMobileLayout.StripSpec = {
	AnchorPoint = Vector2.new(0, 1),
	GetPosition = function(_safeTopY: number): UDim2
		return UDim2.new(0.5, MobileHudLayout.GadgetLeftX, 1, -MobileHudLayout.RowBottom)
	end,
	Size = UDim2.fromOffset(104, 130),
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	SalvageSize = UDim2.fromOffset(104, 28),
	SalvageTextSize = 12,
	TextAlign = Enum.TextXAlignment.Left,
	SuppressorSize = UDim2.fromOffset(104, 30),
	ThrowRowSize = UDim2.fromOffset(104, 44),
	SwapSize = UDim2.fromOffset(44, 44),
	SwapTextSize = 10,
	SwapText = "SWP",
	ThrowBtnSize = UDim2.fromOffset(56, 44),
	ThrowBtnPos = UDim2.fromOffset(48, 0),
	ThrowAcidLabel = "ACID",
	ThrowDecoyLabel = "DECOY",
	Compact = true,
} :: WorkbenchStripSpec

return WorkbenchMobileLayout
