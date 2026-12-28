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

local WorkbenchPcLayout = {}

WorkbenchPcLayout.StripSpec = {
	AnchorPoint = Vector2.new(1, 1),
	GetPosition = function(_safeTopY: number): UDim2
		return UDim2.new(1, -96, 1, -16)
	end,
	Size = UDim2.fromOffset(310, 118),
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	SalvageSize = UDim2.fromOffset(248, 30),
	SalvageTextSize = 13,
	TextAlign = Enum.TextXAlignment.Right,
	SuppressorSize = UDim2.fromOffset(224, 32),
	ThrowRowSize = UDim2.fromOffset(264, 46),
	SwapSize = UDim2.fromOffset(74, 46),
	SwapTextSize = 13,
	SwapText = "[5] Swap",
	ThrowBtnSize = UDim2.fromOffset(184, 46),
	ThrowBtnPos = UDim2.fromOffset(80, 0),
	ThrowAcidLabel = "[4] Acid Vial",
	ThrowDecoyLabel = "[4] Decoy Can",
	Compact = false,
} :: WorkbenchStripSpec

return WorkbenchPcLayout
