--!strict
-- Solar cut drawn on the blade's own baked path, so its direction, height and timing always match the clip.
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local BladePaths = require(script.Parent:WaitForChild("BladePaths"))
local Primitives = require(script.Parent:WaitForChild("Primitives"))

-- Clip frames at 60 fps: the blade lets go, slows down again, and is closest to the target's chest
export type CutTiming = { From: number, To: number, Contact: number }

export type CutOptions = {
	Character: Model,
	Root: BasePart,
	Path: BladePaths.BladePath,
	-- The cut follows this animation track, or GetFrame for clips that no track plays. GetFrame returns nil once the swing is over.
	AssetId: number?,
	GetFrame: (() -> number?)?,
	Timing: CutTiming?,
	Speed: number,
	Elapsed: number,
	Scale: number,
	PrimaryColor: Color3,
	CoreColor: Color3,
	SecondaryColor: Color3,
	IsCurrent: () -> boolean,
	OnContact: () -> (),
}

local FPS = 60
local DUEL_TIMING: CutTiming = { From = 33, To = 47, Contact = 39 }
local GLEAM_FRAMES = 9
local TAIL_FRAMES = 9
local SEGMENTS = 12
local FADE_SEC = 0.24
-- Source: assets/textures/solar_cut/make_textures.py
local FLAME = "rbxassetid://135056531096825"
local GLOW = "rbxassetid://86826102049394"
local SPARK = "rbxassetid://81087755471612"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
-- A beam whose picture is still loading shows as a solid slab, so the first cut of a session would look broken
task.spawn(function()
	ContentProvider:PreloadAsync({ FLAME, GLOW, SPARK, FIRE })
end)
-- Sparks start at set places on the path, so a low frame rate does not thin them out
local BURSTS = 8

type LayerStyle = {
	Texture: string,
	Tail: Color3,
	Head: Color3,
	Brightness: number,
	Emission: number,
	Width: number,
	Inset: number,
	Alpha: number,
	FaceCamera: boolean?,
}

type Layer = {
	Draw: (tail: number, head: number, fade: number) -> (),
}

-- Outer blade end, direction along the blade and direction of travel at any frame of the path.
local function sample(path: BladePaths.BladePath, frame: number): (Vector3, Vector3, Vector3)
	local points = path.Points
	local function tipAt(f: number): Vector3
		local x = math.clamp(f - path.First + 1, 1, #points)
		local i = math.clamp(math.floor(x), 1, #points - 1)
		local u = x - i
		local p0, p1, p2, p3 = points[math.max(1, i - 1)][2], points[i][2], points[i + 1][2], points[math.min(#points, i + 2)][2]
		return 0.5 * ((2 * p1) + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u ^ 2 + (3 * p1 - p0 - 3 * p2 + p3) * u ^ 3)
	end
	local x = math.clamp(frame - path.First + 1, 1, #points)
	local i = math.clamp(math.floor(x), 1, #points - 1)
	local inner = points[i][1]:Lerp(points[i + 1][1], x - i)
	local tip = tipAt(frame)
	local travel = tipAt(frame + 0.5) - tipAt(frame - 0.5)
	return tip, (tip - inner).Unit, if travel.Magnitude > 1e-3 then travel.Unit else Vector3.xAxis
end

local function newLayer(holder: BasePart, path: BladePaths.BladePath, style: LayerStyle): Layer
	local attachments: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 1, SEGMENTS + 1 do
		local a = Instance.new("Attachment")
		a.Parent = holder
		attachments[i] = a
	end
	-- One gradient and one picture over the whole ribbon; the same on every beam shows as stripes
	for i = 1, SEGMENTS do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = attachments[i], attachments[i + 1]
		b.Color = ColorSequence.new(style.Tail:Lerp(style.Head, (i - 1) / SEGMENTS), style.Tail:Lerp(style.Head, i / SEGMENTS))
		b.Texture = style.Texture
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureLength = 1 / SEGMENTS
		b.TextureSpeed = 0
		b.LightEmission = style.Emission
		b.LightInfluence = 0
		b.Brightness = style.Brightness
		b.Segments = 4
		b.FaceCamera = style.FaceCamera == true
		b.Transparency = NumberSequence.new(1)
		b.Parent = holder
		beams[i] = b
	end

	-- Fullest just behind the blade, pointed at the tail
	local function profile(x: number): number
		return math.sin(math.pi * math.clamp(x, 0, 1) ^ 1.5 * 0.62) ^ 0.8
	end
	return {
		Draw = function(tail: number, head: number, fade: number)
			local widths: { number } = {}
			local alphas: { number } = {}
			local positions: { Vector3 } = {}
			for i = 1, SEGMENTS + 1 do
				local x = (i - 1) / SEGMENTS
				local tip, along, travel = sample(path, tail + (head - tail) * x)
				local w = style.Width * profile(x) * (1 - fade * 0.7)
				local pos = tip - along * (style.Inset + w * 0.5)
				widths[i], positions[i] = w, pos
				local a = style.Alpha + (1 - style.Alpha) * (1 - x) ^ 2.2
				alphas[i] = math.clamp(a + (1 - a) * fade, 0, 1)
				attachments[i].CFrame = CFrame.fromMatrix(pos, travel, (along - travel * along:Dot(travel)).Unit)
			end
			for i, beam in beams do
				local reach = (positions[i + 1] - positions[i]).Magnitude / 3
				beam.Width0, beam.Width1 = widths[i], widths[i + 1]
				beam.CurveSize0, beam.CurveSize1 = reach, reach
				beam.Transparency = NumberSequence.new(alphas[i], alphas[i + 1])
				-- The flame stays in the air while the ribbon moves on, so it licks backwards
				beam:SetTextureOffset(((i - 1) / SEGMENTS + tail * 0.07) % 1)
			end
		end,
	}
end

local function findTrack(character: Model, assetId: number): AnimationTrack?
	local animator = character:FindFirstChildWhichIsA("Animator", true)
	if not animator then
		return nil
	end
	local url = "rbxassetid://" .. tostring(assetId)
	for _, track in animator:GetPlayingAnimationTracks() do
		local animation = track.Animation
		if animation and animation.AnimationId == url then
			return track
		end
	end
	return nil
end

-- The heat that leaves the blade at the contact and flies on.
local function releaseWave(frame: CFrame, o: CutOptions, timing: CutTiming)
	local seconds = 0.28
	local holder = Primitives.newHolder(frame, seconds + 0.2)
	local body = newLayer(holder, o.Path, {
		Texture = FLAME, Tail = o.SecondaryColor, Head = o.PrimaryColor, Brightness = 2.4, Emission = 0.6, Width = 2.6 * o.Scale, Inset = 0, Alpha = 0.1,
	})
	local rim = newLayer(holder, o.Path, {
		Texture = GLOW, Tail = o.PrimaryColor, Head = o.CoreColor, Brightness = 5, Emission = 1, Width = 0.75 * o.Scale, Inset = -0.3, Alpha = 0, FaceCamera = true,
	})
	Primitives.animate(seconds, function(u: number)
		holder.CFrame = frame * CFrame.new(0, 0, -4.2 * o.Scale * Primitives.easeOut(u, 2))
		-- Grows with the blade; drawn in full at once it would run ahead of it
		local head = (timing.Contact + 1) + math.min(4, u * seconds * FPS)
		body.Draw((timing.Contact + 1) - 6 + 2 * u, head, u)
		rim.Draw((timing.Contact + 1) - 6 + 3 * u, head, u * u)
	end)
end

local SolarCutVfx = {}

function SolarCutVfx.GetPath(clipKey: string): BladePaths.BladePath?
	return BladePaths[clipKey]
end

-- Seconds from the start of the attack until the blade lets go, for the swing sound.
function SolarCutVfx.GetWhipDelay(speed: number): number
	return DUEL_TIMING.From / FPS / speed
end

-- Returns the spark burst; the caller fires it only when the blade really hits somebody.
function SolarCutVfx.Play(o: CutOptions): (Vector3) -> ()
	local path = o.Path
	local timing = o.Timing or DUEL_TIMING
	local gleamFrom = timing.From - GLEAM_FRAMES
	local tailFrames = math.min(TAIL_FRAMES, timing.To - timing.From)
	local startedAt = os.clock() - o.Elapsed
	local holder = Primitives.newHolder(o.Root.CFrame, 3)
	local pri, core, sec, scale = o.PrimaryColor, o.CoreColor, o.SecondaryColor, o.Scale
	local layers = {
		newLayer(holder, path, { Texture = FLAME, Tail = sec, Head = sec, Brightness = 1.6, Emission = 0.3, Width = 5 * scale, Inset = -0.5, Alpha = 0.1 }),
		newLayer(holder, path, { Texture = FLAME, Tail = sec, Head = sec:Lerp(pri, 0.5), Brightness = 1.9, Emission = 0.5, Width = 2.9 * scale, Inset = -0.3, Alpha = 0 }),
		-- From the player's camera the cut lies almost edge-on, so these keep their body from any side
		newLayer(holder, path, { Texture = GLOW, Tail = sec, Head = sec, Brightness = 1.4, Emission = 0.4, Width = 3.4 * scale, Inset = -1.6, Alpha = 0.2, FaceCamera = true }),
		newLayer(holder, path, { Texture = GLOW, Tail = sec:Lerp(pri, 0.2), Head = pri:Lerp(core, 0.6), Brightness = 3, Emission = 0.9, Width = 0.95 * scale, Inset = -0.45, Alpha = 0, FaceCamera = true }),
		newLayer(holder, path, { Texture = GLOW, Tail = sec, Head = pri, Brightness = 3, Emission = 0.8, Width = 0.3, Inset = 2.6, Alpha = 0.1 }),
		newLayer(holder, path, { Texture = GLOW, Tail = sec, Head = sec, Brightness = 3, Emission = 0.8, Width = 0.24, Inset = 3.5, Alpha = 0.2 }),
	}

	local function attachAt(f: number): Attachment
		local pos, along, travel = sample(path, f)
		local a = Instance.new("Attachment")
		-- Emitters throw along Y, the way the blade is moving
		a.CFrame = CFrame.fromMatrix(pos - along * 0.8, (along - travel * along:Dot(travel)).Unit, travel)
		a.Parent = holder
		return a
	end
	local bursts: { { Frame: number, Embers: ParticleEmitter, Chips: ParticleEmitter, Licks: ParticleEmitter, Done: boolean } } = {}
	for i = 1, BURSTS do
		local f = timing.From + 2 + (timing.To - timing.From - 3.5) * (i - 1) / (BURSTS - 1)
		local a = attachAt(f)
		table.insert(bursts, {
			Frame = f,
			Done = false,
			Embers = Primitives.newEmitter(a, {
				color = ColorSequence.new(pri, sec),
				size = NumberSequence.new(0.3, 0),
				lifetime = NumberRange.new(0.3, 0.75),
				speed = NumberRange.new(4, 20),
				spread = Vector2.new(40, 40),
				accel = Vector3.new(0, 10, 0),
				drag = 4,
				brightness = 4,
			}),
			-- Long slivers thrown off the edge, falling in an arc
			Chips = Primitives.newEmitter(a, {
				texture = SPARK,
				color = ColorSequence.new(pri:Lerp(sec, 0.45), sec),
				size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * scale), NumberSequenceKeypoint.new(0.5, 0.55 * scale), NumberSequenceKeypoint.new(1, 0.1) }),
				transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) }),
				lifetime = NumberRange.new(0.3, 0.7),
				speed = NumberRange.new(16, 44),
				spread = Vector2.new(30, 30),
				accel = Vector3.new(0, -42, 0),
				drag = 2,
				brightness = 2.4,
				streak = true,
			}),
			Licks = Primitives.newEmitter(a, {
				texture = FIRE,
				color = ColorSequence.new(pri, sec),
				size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5 * scale), NumberSequenceKeypoint.new(0.3, 1.1 * scale), NumberSequenceKeypoint.new(1, 0) }),
				transparency = NumberSequence.new(0.35, 1),
				lifetime = NumberRange.new(0.16, 0.34),
				speed = NumberRange.new(3, 12),
				spread = Vector2.new(25, 25),
				accel = Vector3.new(0, 8, 0),
				drag = 5,
				emission = 0.7,
				brightness = 3,
			}),
		})
	end
	local burstPoint = attachAt(timing.Contact)
	local sparks = Primitives.newEmitter(burstPoint, {
		texture = SPARK,
		color = ColorSequence.new(pri:Lerp(sec, 0.45), sec),
		size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.15 * scale), NumberSequenceKeypoint.new(0.5, 0.8 * scale), NumberSequenceKeypoint.new(1, 0.1) }),
		transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		lifetime = NumberRange.new(0.3, 0.75),
		speed = NumberRange.new(28, 74),
		spread = Vector2.new(34, 34),
		accel = Vector3.new(0, -48, 0),
		drag = 2.5,
		brightness = 2.8,
		streak = true,
	})
	-- The helper flattens streaks across their flight, which would turn these slivers into dots
	sparks.Squash = NumberSequence.new(-0.9)
	for _, burst in bursts do
		burst.Chips.Squash = NumberSequence.new(-0.9)
	end
	local tip = Instance.new("Attachment")
	tip.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = sec:Lerp(pri, 0.35)
	light.Range = 18
	light.Brightness = 0
	light.Parent = tip
	local gleamWide = Primitives.newStreak(holder, o.CoreColor, 9)
	local gleamTall = Primitives.newStreak(holder, o.PrimaryColor, 7)

	local swordTip = o.Character:FindFirstChild("SwooshTip", true)
	local drop: number? = nil
	local track: AnimationTrack? = nil
	local frame = 0.0
	local fade = 0.0
	local released = false
	local contacted = false
	local ended = false
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(dt: number)
		if not o.Root.Parent or not holder.Parent then
			connection:Disconnect()
			Debris:AddItem(holder, 0)
			return
		end
		if not ended then
			local clipFrame = if o.GetFrame then o.GetFrame() else nil
			track = track or if o.AssetId then findTrack(o.Character, o.AssetId) else nil
			if o.GetFrame then
				ended = clipFrame == nil or not o.IsCurrent()
				if clipFrame and not ended then
					frame = math.max(frame, clipFrame)
				end
			elseif track then
				-- A block, parry or dodge stops the clip; the fire dies where the blade stopped
				ended = not track.IsPlaying or not o.IsCurrent()
				if not ended then
					frame = math.max(frame, track.TimePosition * FPS)
				end
			else
				ended = not o.IsCurrent()
				frame = math.max(frame, (os.clock() - startedAt) * o.Speed * FPS)
			end
			-- The game lowers the hips by a varying amount, so the height comes from the real sword
			if swordTip and swordTip:IsA("Attachment") and frame >= gleamFrom and frame <= timing.To then
				local baked = sample(path, frame)
				local off = math.clamp(o.Root.CFrame:PointToObjectSpace(swordTip.WorldPosition).Y - baked.Y, -1.5, 1.5)
				drop = if drop then drop + (off - drop) * (1 - math.exp(-14 * dt)) else off
			end
			holder.CFrame = o.Root.CFrame * CFrame.new(0, drop or 0, 0)
		end
		if ended and frame < timing.From then
			connection:Disconnect()
			holder:Destroy()
			return
		end

		local head = math.clamp(frame, timing.From, timing.To)
		if ended or frame >= timing.To then
			fade = math.min(1, fade + dt / FADE_SEC)
		end
		local tail = math.max(timing.From, head - tailFrames * (1 - fade * 0.75))
		if frame > timing.From then
			for _, layer in layers do
				layer.Draw(tail, head, fade)
			end
		end

		local pos, along = sample(path, math.clamp(frame, gleamFrom, timing.To))
		tip.Position = pos - along * 0.5
		local cutting = not ended and frame >= timing.From + 2 and frame < timing.To - 2
		for _, burst in bursts do
			if not burst.Done and not ended and frame >= burst.Frame then
				burst.Done = true
				burst.Embers:Emit(14)
				burst.Chips:Emit(math.floor(11 * scale))
				burst.Licks:Emit(5)
			end
		end
		light.Brightness = if cutting then 2.6 * math.exp(-((frame - (timing.Contact + 1)) / 5) ^ 2) + 0.4 else light.Brightness * math.exp(-14 * dt)

		-- Sun glint that tells the eye the cut is coming
		local g = math.clamp((frame - gleamFrom) / (timing.From - gleamFrom), 0, 1)
		local glow = if ended then 0 else math.sin(math.pi * g)
		local camera = workspace.CurrentCamera
		if camera then
			local right = holder.CFrame:VectorToObjectSpace(camera.CFrame.RightVector) * 1.7 * glow * o.Scale
			local up = holder.CFrame:VectorToObjectSpace(camera.CFrame.UpVector) * 0.95 * glow * o.Scale
			gleamWide(pos - right, pos + right, 0.02, 0.22 * glow, 1 - glow)
			gleamTall(pos - up, pos + up, 0.02, 0.2 * glow, 1 - glow)
		end

		if not contacted and not ended and frame >= timing.Contact then
			contacted = true
			o.OnContact()
		end
		if not released and not ended and frame >= (timing.Contact + 1) then
			released = true
			releaseWave(holder.CFrame, o, timing)
		end
		if fade >= 1 then
			connection:Disconnect()
			-- Left long enough for the last embers to burn out
			Debris:AddItem(holder, 0.9)
		end
	end)

	return function(position: Vector3)
		if holder.Parent then
			burstPoint.WorldPosition = position
			sparks:Emit(math.floor(60 * scale))
		end
	end
end

return table.freeze(SolarCutVfx)
