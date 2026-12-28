--!strict
-- Combat "weight" helpers shared by Weapons and Duel (client side).
-- Tune everything about impact strength here.
local Debris = game:GetService('Debris')
local TweenService = game:GetService('TweenService')

local Primitives = require(script.Parent:WaitForChild('Vfx'):WaitForChild('Primitives'))

local Feel = {}

Feel.swingRate = {
	windup = 0.82, -- slower coil: the player reads the weight
	strike = 1.32, -- fast release through the active frames
	recover = 0.92, -- heavy settle afterwards
}
Feel.hitstopAnimRate = 0.02

-- Playback speed multiplier for a swing at normalized time p.
function Feel.swingSpeed(spec, p, mass)
	local heft = math.clamp(((mass or 16) - 11) / 19, 0, 1) -- 0 = katana, 1 = warhammer
	local strikeFrom = (spec.activeStart or 0.35) - 0.07
	local strikeTo = spec.activeEnd or 0.62
	local r = Feel.swingRate
	if p < strikeFrom then
		return r.windup - 0.08 * heft
	elseif p <= strikeTo then
		return r.strike + 0.10 * heft
	end
	return r.recover - 0.10 * heft
end

-- Duel attacks reuse the free-mode baked clips. The server decides when the hit lands,
-- so clip time is remapped to put blade contact just before that moment.
Feel.duel = {
	light = { contact = 0.86, whip = 0.18, tail = 0.24 },
	heavy = { contact = 0.88, whip = 0.16, tail = 0.36 },
}

function Feel.duelTiming(isHeavy)
	return if isHeavy then Feel.duel.heavy else Feel.duel.light
end

-- Total visual length, including the recovery that outlasts the server's attack window.
function Feel.duelAnimLength(dur, isHeavy)
	return dur + Feel.duelTiming(isHeavy).tail
end

function Feel.duelClipTime(clip, elapsed, dur, isHeavy)
	local t = Feel.duelTiming(isHeavy)
	local coilAt = math.max(0, (clip.activeStart or 0.35) - 0.07) * clip.dur
	local contactAt = (clip.waveAt or clip.activeStart or 0.45) * clip.dur
	local endAt = 0.9 * clip.dur
	local x = elapsed / math.max(dur, 0.05)
	local whipFrom = t.contact - t.whip
	if x < whipFrom then -- coil, easing into a held top
		local u = math.clamp(x / whipFrom, 0, 1)
		return coilAt * (1 - (1 - u) ^ 2)
	elseif x < t.contact then -- accelerate into the hit
		local u = (x - whipFrom) / t.whip
		return coilAt + (contactAt - coilAt) * u ^ 1.6
	end
	local contactSec = t.contact * dur
	local u = math.clamp((elapsed - contactSec) / (Feel.duelAnimLength(dur, isHeavy) - contactSec), 0, 1)
	return contactAt + (endAt - contactAt) * (1 - (1 - u) ^ 2)
end

-- Hitstop length for one confirmed hit.
function Feel.hitstop(base, heavy)
	if (base or 0) <= 0 then return 0 end
	return math.min(0.17, base * 1.55 + (if heavy then 0.028 else 0.012))
end

function Feel.flashTarget(model, color, duration)
	if not model or not model.Parent then return end
	local old = model:FindFirstChild('CombatHitFlash')
	if old then old:Destroy() end
	local h = Instance.new('Highlight')
	h.Name = 'CombatHitFlash'
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.FillColor = Color3.new(1, 1, 1)
	h.FillTransparency = 0.1
	h.OutlineColor = color
	h.OutlineTransparency = 0
	h.Parent = model
	TweenService:Create(h, TweenInfo.new(duration or 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		FillColor = color,
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(h, (duration or 0.22) + 0.05)
end

-- Camera response for the player who lands or receives a hit. worldDir = direction of the blow.
function Feel.impact(worldDir, strength)
	Primitives.addShake(strength)
	Primitives.addKick(worldDir, strength)
end

return Feel
