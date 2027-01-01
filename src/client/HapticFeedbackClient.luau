--!strict
-- Native Roblox HapticEffect player (0.0-1.0 hardware amplitude on Android/iOS/DualSense)
-- with automatic HapticService gamepad fallback.

local HapticService = game:GetService("HapticService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local HapticPresets = require(SharedFolder:WaitForChild("HapticPresets") :: ModuleScript)

local HapticFeedbackClient = {}

local activeEffects: { Instance } = {}
local hapticEffectSupported: boolean? = nil

local function checkHapticEffectSupport(): boolean
	if hapticEffectSupported ~= nil then
		return hapticEffectSupported
	end

	local ok, inst = pcall(function()
		return Instance.new("HapticEffect")
	end)
	if ok and inst then
		inst:Destroy()
		hapticEffectSupported = true
		return true
	end

	hapticEffectSupported = false
	return false
end

local function cleanupEffect(effect: Instance)
	local idx = table.find(activeEffects, effect)
	if idx then
		table.remove(activeEffects, idx)
	end
	pcall(function()
		(effect :: any):Stop()
	end)
	if effect.Parent then
		effect:Destroy()
	end
end

local function playGamepadFallback(durationSec: number, peakAmp: number)
	local supportedOk, isSupported = pcall(function()
		return HapticService:IsVibrationSupported(Enum.UserInputType.Gamepad1)
	end)
	if not supportedOk or not isSupported then
		return
	end

	local clamped = math.clamp(peakAmp, 0, 1)
	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, clamped)
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, clamped * 0.75)
	end)

	task.delay(math.max(0.03, durationSec), function()
		pcall(function()
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
		end)
	end)
end

function HapticFeedbackClient.IsSupported(): boolean
	return checkHapticEffectSupport()
end

function HapticFeedbackClient.GetPresetOrder(): { string }
	return HapticPresets.Order
end

function HapticFeedbackClient.GetPreset(presetId: string): HapticPresets.HapticPresetDef?
	return HapticPresets.ById[presetId]
end

function HapticFeedbackClient.StopAll()
	for i = #activeEffects, 1, -1 do
		local eff = activeEffects[i]
		table.remove(activeEffects, i)
		pcall(function()
			(eff :: any):Stop()
		end)
		if eff.Parent then
			eff:Destroy()
		end
	end

	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
	end)
end

function HapticFeedbackClient.Play(presetId: string, intensityMult: number?): boolean
	local preset = HapticPresets.ById[presetId]
	if not preset then
		return false
	end

	local mult = math.clamp(intensityMult or 1.0, 0.05, 1.5)
	local peakAmp = 0

	if checkHapticEffectSupport() then
		local keys = table.create(#preset.Keyframes)
		for i, pt in ipairs(preset.Keyframes) do
			local amp = math.clamp(pt.Value * mult, 0, 1)
			if amp > peakAmp then
				peakAmp = amp
			end
			keys[i] = FloatCurveKey.new(pt.Time, amp)
		end

		local ok, played = pcall(function()
			local effect = Instance.new("HapticEffect") :: any
			effect.Name = "BTWHaptic_" .. preset.Id
			effect.Type = Enum.HapticEffectType.Custom
			effect:SetWaveformKeys(keys)
			effect.Parent = SoundService
			table.insert(activeEffects, effect)
			effect:Play()

			task.delay(preset.DurationSec + 0.2, function()
				cleanupEffect(effect)
			end)
			return true
		end)

		if ok and played then
			return true
		end
	else
		for _, pt in ipairs(preset.Keyframes) do
			local amp = math.clamp(pt.Value * mult, 0, 1)
			if amp > peakAmp then
				peakAmp = amp
			end
		end
	end

	playGamepadFallback(preset.DurationSec, peakAmp)
	return false
end

return HapticFeedbackClient
