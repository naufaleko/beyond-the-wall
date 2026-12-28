--!strict

local DuelGuardPcLayout = require(script.Parent:WaitForChild("DuelGuardPcLayout"))

type DuelGuardLayoutSpec = DuelGuardPcLayout.DuelGuardLayoutSpec

local DuelGuardMobileLayout = {}

DuelGuardMobileLayout.Spec = {
	BlockBrokenText = "CANNOT BLOCK: DODGE",
	ParrySize = UDim2.fromOffset(112, 24),
	ParryText = "PARRY!",
	ShowKeyboardHintPill = false,
} :: DuelGuardLayoutSpec

return DuelGuardMobileLayout
