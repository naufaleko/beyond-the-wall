--!strict

-- Sends the route the monster really follows to the scan, as one short text attribute.
-- TrackRoute is "kind|x,y,z;x,y,z|x,y,z" with the current leg first and the next patrol leg after it.
-- TrackTrail is "x,y,z;x,y,z" with the newest footprint last.

local Players = game:GetService("Players")

local Types = require(script.Parent.Types)

type MonsterSlot = Types.MonsterSlot

local PUBLISH_RANGE_STUDS = 420.0
local RANGE_CHECK_SEC = 1.0
local CHASE_INTERVAL_SEC = 0.3
local TRAIL_INTERVAL_SEC = 1.0
local TRAIL_MIN_STUDS = 5.0
local TRAIL_MAX_POINTS = 7
local MAX_POINTS = 26

type PublishState = {
	LastText: string,
	LastTrail: string,
	LastVersion: number,
	LastLeg: { Vector3 }?,
	LastPhase: string,
	LastWaiting: boolean,
	NextAt: number,
	NextRangeAt: number,
	InRange: boolean,
}

local function encode(points: { Vector3 }, first: number): string
	local parts: { string } = {}
	for i = first, math.min(#points, first + MAX_POINTS - 1) do
		local p = points[i]
		table.insert(parts, string.format("%.1f,%.1f,%.1f", p.X, p.Y, p.Z))
	end
	return table.concat(parts, ";")
end

return function(smartNav: any)
	local stateBySlot: { [MonsterSlot]: PublishState } = setmetatable({}, { __mode = "k" }) :: any

	local function reset(slot: MonsterSlot)
		stateBySlot[slot] = nil
		table.clear(slot.TrailPoints)
		slot.NextTrailRecordAt = 0.0
	end

	local function getState(slot: MonsterSlot): PublishState
		local found = stateBySlot[slot]
		if found then
			return found
		end
		local created: PublishState = {
			LastText = "",
			LastTrail = "",
			LastVersion = -1,
			LastLeg = nil,
			LastPhase = "",
			LastWaiting = false,
			NextAt = 0.0,
			NextRangeAt = 0.0,
			InRange = false,
		}
		stateBySlot[slot] = created
		return created
	end

	local function isPlayerInRange(pos: Vector3): boolean
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") and (root.Position - pos).Magnitude <= PUBLISH_RANGE_STUDS then
				return true
			end
		end
		return false
	end

	local function stepTrail(slot: MonsterSlot, pub: PublishState, model: Model, now: number)
		if now < slot.NextTrailRecordAt then
			return
		end
		slot.NextTrailRecordAt = now + TRAIL_INTERVAL_SEC
		local feet: Vector3 = smartNav.feetOf(slot)
		local last = slot.TrailPoints[#slot.TrailPoints]
		if not last or (feet - last).Magnitude >= TRAIL_MIN_STUDS then
			table.insert(slot.TrailPoints, feet)
			if #slot.TrailPoints > TRAIL_MAX_POINTS then
				table.remove(slot.TrailPoints, 1)
			end
		end
		local text = if pub.InRange then encode(slot.TrailPoints, 1) else ""
		if text ~= pub.LastTrail then
			pub.LastTrail = text
			model:SetAttribute("TrackTrail", text)
		end
	end

	local function step(slot: MonsterSlot, now: number)
		local rig = slot.Rig
		if not rig then
			return
		end
		local pub = getState(slot)
		if now >= pub.NextRangeAt then
			pub.NextRangeAt = now + RANGE_CHECK_SEC
			local inRange = isPlayerInRange(slot.Position)
			if inRange ~= pub.InRange then
				pub.InRange = inRange
				pub.LastVersion = -1
			end
		end
		stepTrail(slot, pub, rig.Model, now)

		-- An attack has no route. The last one stays up, the hunt goes on from there.
		local phase = slot.Phase
		if phase ~= "Patrol" and phase ~= "Chase" and phase ~= "Return" then
			return
		end
		local version: number = smartNav.getRouteVersion(slot)
		local leg: { Vector3 }? = if phase == "Patrol" then smartNav.getPreparedLeg(slot) else nil
		local waiting = phase == "Patrol" and slot.PatrolWaiting
		if
			version == pub.LastVersion
			and leg == pub.LastLeg
			and phase == pub.LastPhase
			and waiting == pub.LastWaiting
		then
			return
		end
		if phase == pub.LastPhase and now < pub.NextAt then
			return
		end
		pub.NextAt = now + CHASE_INTERVAL_SEC
		pub.LastVersion, pub.LastLeg, pub.LastPhase, pub.LastWaiting = version, leg, phase, waiting

		local text = ""
		if pub.InRange then
			local points: { Vector3 } = {}
			if not waiting and slot.PathIndex <= #slot.PathWaypoints then
				table.insert(points, smartNav.feetOf(slot))
				for i = slot.PathIndex, #slot.PathWaypoints do
					table.insert(points, slot.PathWaypoints[i])
				end
			end
			local kind = if phase == "Chase" then "C" elseif phase == "Return" then "R" else "P"
			text = kind .. "|" .. encode(points, 1) .. "|" .. (if leg then encode(leg, 1) else "")
		end
		if text ~= pub.LastText then
			pub.LastText = text
			rig.Model:SetAttribute("TrackRoute", text)
		end
	end

	return {
		reset = reset,
		step = step,
	}
end
