--!strict

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OnboardingConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival"):WaitForChild("OnboardingConfig")
)

type OnboardingStep = OnboardingConfig.OnboardingStep
type FirstTimeTip = OnboardingConfig.FirstTimeTip

local InputLabels = {}

local MOVEMENT_KEYS: { [Enum.KeyCode]: boolean } = table.freeze({
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.A] = true,
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.D] = true,
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.LeftShift] = true,
	[Enum.KeyCode.RightShift] = true,
	[Enum.KeyCode.Up] = true,
	[Enum.KeyCode.Down] = true,
	[Enum.KeyCode.Left] = true,
	[Enum.KeyCode.Right] = true,
})

local IGNORED_KEYS: { [Enum.KeyCode]: boolean } = table.freeze({
	[Enum.KeyCode.Unknown] = true,
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.P] = true,
	[Enum.KeyCode.O] = true,
	[Enum.KeyCode.LeftSuper] = true,
	[Enum.KeyCode.RightSuper] = true,
	[Enum.KeyCode.Print] = true,
	[Enum.KeyCode.F1] = true,
	[Enum.KeyCode.F2] = true,
	[Enum.KeyCode.F3] = true,
	[Enum.KeyCode.F4] = true,
	[Enum.KeyCode.F5] = true,
	[Enum.KeyCode.F6] = true,
	[Enum.KeyCode.F7] = true,
	[Enum.KeyCode.F8] = true,
	[Enum.KeyCode.F9] = true,
	[Enum.KeyCode.F10] = true,
	[Enum.KeyCode.F11] = true,
	[Enum.KeyCode.F12] = true,
})

local FRIENDLY_KEYS: { [Enum.KeyCode]: string } = table.freeze({
	[Enum.KeyCode.LeftShift] = "Shift",
	[Enum.KeyCode.RightShift] = "Shift",
	[Enum.KeyCode.LeftControl] = "Left Ctrl",
	[Enum.KeyCode.RightControl] = "Right Ctrl",
	[Enum.KeyCode.LeftAlt] = "Left Alt",
	[Enum.KeyCode.RightAlt] = "Right Alt",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.Five] = "5",
	[Enum.KeyCode.Six] = "6",
	[Enum.KeyCode.Seven] = "7",
	[Enum.KeyCode.Eight] = "8",
	[Enum.KeyCode.Nine] = "9",
	[Enum.KeyCode.Zero] = "0",
	[Enum.KeyCode.Return] = "Enter",
	[Enum.KeyCode.Backspace] = "Backspace",
	[Enum.KeyCode.Tab] = "Tab",
	[Enum.KeyCode.Space] = "Space",
})

function InputLabels.IsTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

function InputLabels.OnPreferredInputChanged(callback: () -> ()): RBXScriptConnection
	return UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(callback)
end

function InputLabels.GetStepPrompt(step: OnboardingStep): (string, string)
	if InputLabels.IsTouch() then
		return step.Touch, step.WhyTouch or step.Why
	end
	return step.Key, step.Why
end

function InputLabels.GetTipKey(tip: FirstTimeTip): string
	if InputLabels.IsTouch() then
		return tip.Touch
	end
	return tip.Key
end

function InputLabels.FormatInputName(input: InputObject): string?
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		return "Left click"
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		return "Right click"
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		return "Middle click"
	elseif input.UserInputType == Enum.UserInputType.Keyboard then
		local kc = input.KeyCode
		if IGNORED_KEYS[kc] then
			return nil
		end
		return FRIENDLY_KEYS[kc] or kc.Name
	end
	return nil
end

function InputLabels.IsWrongGameplayInput(input: InputObject, step: OnboardingStep): (boolean, string?)
	if InputLabels.IsTouch() then
		return false, nil
	end
	local uType = input.UserInputType
	if uType == Enum.UserInputType.Keyboard then
		local kc = input.KeyCode
		if IGNORED_KEYS[kc] or MOVEMENT_KEYS[kc] then
			return false, nil
		end
		if table.find(step.Keys, kc) ~= nil then
			return false, nil
		end
		-- Allow keys commonly used while reaching a target or drawing a weapon before combat steps.
		local name = InputLabels.FormatInputName(input)
		return name ~= nil, name
	elseif uType == Enum.UserInputType.MouseButton1 then
		local lowerKey = string.lower(step.Key)
		if string.find(lowerKey, "left click", 1, true) ~= nil then
			return false, nil
		end
		return true, "Left click"
	elseif uType == Enum.UserInputType.MouseButton2 then
		local lowerKey = string.lower(step.Key)
		if string.find(lowerKey, "right click", 1, true) ~= nil then
			return false, nil
		end
		return true, "Right click"
	elseif uType == Enum.UserInputType.MouseButton3 then
		if step.Signal == "LockOn" then
			return false, nil
		end
		return true, "Middle click"
	end
	return false, nil
end

return InputLabels
