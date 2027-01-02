--!strict

export type WorkbenchStripSpec = {
	AnchorPoint: Vector2,
	GetPosition: (safeTopY: number) -> UDim2,
	Size: UDim2,
	HorizontalAlignment: Enum.HorizontalAlignment,
	VerticalAlignment: Enum.VerticalAlignment,
	SalvageSize: UDim2,
	SalvageTextSize: number,
	TextAlign: Enum.TextXAlignment,
	SuppressorSize: UDim2,
	ThrowRowSize: UDim2,
	SwapSize: UDim2,
	SwapTextSize: number,
	SwapText: string,
	ThrowBtnSize: UDim2,
	ThrowBtnPos: UDim2,
	ThrowAcidLabel: string,
	ThrowDecoyLabel: string,
	Compact: boolean,
}

local PcHudLayout = require(script.Parent.Parent.Parent:WaitForChild("ui"):WaitForChild("PcHudLayout"))

local WorkbenchPcLayout = {}

WorkbenchPcLayout.StripSpec = {
	AnchorPoint = Vector2.new(1, 1),
	GetPosition = function(_safeTopY: number): UDim2
		return UDim2.new(1, -PcHudLayout.Margin, 1, -PcHudLayout.GadgetBottom)
	end,
	Size = UDim2.fromOffset(PcHudLayout.ColumnWidth, 118),
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	SalvageSize = UDim2.fromOffset(PcHudLayout.ColumnWidth, 26),
	SalvageTextSize = 14,
	TextAlign = Enum.TextXAlignment.Right,
	SuppressorSize = UDim2.fromOffset(224, 32),
	ThrowRowSize = UDim2.fromOffset(PcHudLayout.ColumnWidth, 40),
	SwapSize = UDim2.fromOffset(62, 40),
	SwapTextSize = 13,
	SwapText = "Y",
	ThrowBtnSize = UDim2.fromOffset(PcHudLayout.ColumnWidth - 66, 40),
	ThrowBtnPos = UDim2.fromOffset(66, 0),
	ThrowAcidLabel = "Acid Vial",
	ThrowDecoyLabel = "Decoy Can",
	Compact = false,
} :: WorkbenchStripSpec

return WorkbenchPcLayout
