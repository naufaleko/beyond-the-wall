--!strict
-- Plays the duel's solar cut on the free-mode swings. No baked path here: it is computed from the clip on the
-- live rig, so it fits every avatar's proportions.
local WeaponsFolder = script.Parent
local AnimData = require(WeaponsFolder:WaitForChild('AnimData')) :: any
local SolarCutVfx = require(WeaponsFolder:WaitForChild('Vfx'):WaitForChild('SolarCutVfx'))

local SolarSwing = {}

local FPS = 60
local LEAD_FRAMES = 10
local CHAIN = { 'Root', 'Waist', 'RightShoulder', 'RightElbow', 'RightWrist' }

local function buildPath(self: any, first: number, last: number): { First: number, Points: { { Vector3 } } }?
	local handle = self.equippedTool and self.equippedTool:FindFirstChild('Handle')
	local hand = self.character:FindFirstChild('RightHand')
	local tip = handle and handle:FindFirstChild('SwooshTip')
	if not handle or not hand or not tip then
		return nil
	end
	local links: { { Name: string, In: CFrame, Out: CFrame } } = {}
	for _, name in CHAIN do
		local joint = self.joints[name]
		if not joint or not joint.Attachment0 or not joint.Attachment1 then
			return nil
		end
		table.insert(links, { Name = name, In = joint.Attachment0.CFrame, Out = joint.Attachment1.CFrame:Inverse() })
	end
	local grip = hand.CFrame:ToObjectSpace(handle.CFrame)
	local pose: { [string]: CFrame } = {}
	local points: { { Vector3 } } = {}
	for frame = first, last do
		AnimData.sampleClip(self.animClipName, frame / FPS, pose, self.weaponId)
		local cf = CFrame.identity
		for _, link in links do
			cf = cf * link.In * (pose[link.Name] or CFrame.identity) * link.Out
		end
		cf *= grip
		table.insert(points, { cf.Position, cf * tip.Position })
	end
	return { First = first, Points = points }
end

-- Call right after a combo swing starts. False means this weapon keeps its generic slash wave.
function SolarSwing.start(self: any): boolean
	self.solarBurst = nil
	self.solarActive = false
	local spec = self.attackSpec
	local cut = spec and spec.solarCut
	if not cut then
		return false
	end
	local path = buildPath(self, math.max(0, cut.From - LEAD_FRAMES), cut.To + 2)
	if not path then
		return false
	end
	local swing = (self.solarSwing or 0) + 1
	self.solarSwing = swing
	self.solarActive = true
	local cfg = self.weaponCfg
	self.solarBurst = SolarCutVfx.Play({
		Character = self.character,
		Root = self.hrp,
		Path = path,
		Timing = cut,
		Speed = 1,
		Elapsed = 0,
		Scale = cut.Scale or 1,
		PrimaryColor = cfg.primaryColor,
		CoreColor = cfg.coreColor,
		SecondaryColor = cfg.secondaryColor,
		GetFrame = function(): number?
			return if self.attacking then self.animTime * FPS else nil
		end,
		IsCurrent = function(): boolean
			return not self.destroyed and self.solarSwing == swing and self.attackSpec == spec
		end,
		OnContact = function() end,
	})
	return true
end

-- The front-arc hit test would otherwise land while the blade is still behind the head.
function SolarSwing.hasArrived(self: any, spec: any): boolean
	local cut = spec and spec.solarCut
	return not cut or self.animTime * FPS >= cut.Contact
end

return SolarSwing
