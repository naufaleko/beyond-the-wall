--!strict

export type DuelGuardLayoutSpec = {
	BlockBrokenText: string,
	ParrySize: UDim2,
	ParryText: string,
	ShowKeyboardHintPill: boolean,
}

local DuelGuardPcLayout = {}

DuelGuardPcLayout.Spec = {
	BlockBrokenText = "CANNOT BLOCK [SPACE]",
	ParrySize = UDim2.fromOffset(146, 24),
	ParryText = "PARRY [RMB/Q]",
	ShowKeyboardHintPill = true,
} :: DuelGuardLayoutSpec

return DuelGuardPcLayout
