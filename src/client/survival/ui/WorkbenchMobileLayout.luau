--!strict

local WorkbenchPcLayout = require(script.Parent:WaitForChild("WorkbenchPcLayout"))

type WorkbenchStripSpec = WorkbenchPcLayout.WorkbenchStripSpec

local WorkbenchMobileLayout = {}

WorkbenchMobileLayout.StripSpec = {
	AnchorPoint = Vector2.new(0, 0),
	GetPosition = function(safeTopY: number): UDim2
		return UDim2.new(0, 12, 0, safeTopY)
	end,
	Size = UDim2.fromOffset(230, 118),
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
	VerticalAlignment = Enum.VerticalAlignment.Top,
	SalvageSize = UDim2.fromOffset(224, 28),
	SalvageTextSize = 12,
	TextAlign = Enum.TextXAlignment.Left,
	SuppressorSize = UDim2.fromOffset(208, 30),
	ThrowRowSize = UDim2.fromOffset(228, 44),
	SwapSize = UDim2.fromOffset(60, 44),
	SwapTextSize = 12,
	SwapText = "Swap",
	ThrowBtnSize = UDim2.fromOffset(162, 44),
	ThrowBtnPos = UDim2.fromOffset(66, 0),
	ThrowAcidLabel = "Throw Acid Vial",
	ThrowDecoyLabel = "Throw Decoy Can",
} :: WorkbenchStripSpec

return WorkbenchMobileLayout
