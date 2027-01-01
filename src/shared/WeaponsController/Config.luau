--!strict
-- Horizon Zero Dawn 4-weapon arsenal config.
-- Action slices map straight onto native-framerate Blender R15 AnimData clips.
-- bladeBox values are measured in Handle local space to match the actual damaging blade/head mesh.
local Config = {}

Config.comboResetSec = 1.15
Config.comboCancelAt = 0.68
Config.maxHitDistance = 24.0
Config.airMinHeight = 3.2
Config.airDiveSpeed = 68.0

Config.sfx = {
	charge = { -- Solar Cleave Wave; swap these ids for dedicated charge sounds if you have them
		rumble = { 'rbxassetid://134374719665917', 'rbxassetid://76661372712681', 'rbxassetid://109122427953752', 'rbxassetid://135316994796163' },
		pulse = { 'rbxassetid://96720618614314', 'rbxassetid://100671476651995', 'rbxassetid://80152356984840', 'rbxassetid://76414150831639' },
		full = { 'rbxassetid://136012318503705', 'rbxassetid://103836495202835', 'rbxassetid://124166400571194', 'rbxassetid://129836602147424' },
	},
	swing = {
		light = { 'rbxassetid://81264981665481', 'rbxassetid://88531845561048', 'rbxassetid://77347870369166', 'rbxassetid://113747170779846' },
		heavy = { 'rbxassetid://118987599468609', 'rbxassetid://102042230696086', 'rbxassetid://126285775956189', 'rbxassetid://104489876963318' },
		energy = { 'rbxassetid://88459288395107', 'rbxassetid://115063845145337', 'rbxassetid://83798720019353', 'rbxassetid://137736252887001' },
	},
	hit = {
		metal = { 'rbxassetid://124323371625768', 'rbxassetid://78784016602135', 'rbxassetid://108259160830692', 'rbxassetid://100611189737777' },
		heavy = { 'rbxassetid://110359696960128', 'rbxassetid://104595799457610', 'rbxassetid://74985953351258', 'rbxassetid://120700712583027' },
		shock = { 'rbxassetid://130474943933427', 'rbxassetid://76580715600933', 'rbxassetid://107527490058782', 'rbxassetid://101391208025795' },
	},
	slam = {
		rock = { 'rbxassetid://115035349970974', 'rbxassetid://95773120957561', 'rbxassetid://137053191326658', 'rbxassetid://112566968752535' },
		deep = { 'rbxassetid://74076906579680', 'rbxassetid://106565738956001', 'rbxassetid://88108221103153', 'rbxassetid://134753342434257' },
	},
	equip = { 'rbxassetid://136805907468830', 'rbxassetid://102107882078722', 'rbxassetid://89147487534346', 'rbxassetid://134944812032713' },
}

Config.sharedAnims = {
	GroundSlam = {
		animKey = 'GROUND_SLAM',
		dur = 0.96,
		jumpAt = 0.15,
		windupAt = 0.04,
		swingAt = 0.40,
		activeStart = 0.44,
		impactAt = 0.58,
		activeEnd = 0.72,
	},
	AirDive = {
		animKey = 'AIR_DIVE',
		dur = 0.68,
		holdAt = 0.24,
		landStart = 0.29,
		impactAt = 0.40,
	},
}

Config.weapons = {
	Greatsword = {
		displayName = 'Solaris Blade',
		archetype = 'Carja Greatsword',
		element = 'Solar Plasma',
		primaryColor = Color3.fromRGB(255, 174, 42),
		coreColor = Color3.fromRGB(255, 240, 178),
		secondaryColor = Color3.fromRGB(235, 108, 22),
		mass = 18.0, -- kg-equivalent momentum factor
		reach = 6.8,
		frontRadius = 8.2,
		frontHalfAngleDeg = 76,
		closeRange = 4.5,
		bladeBox = {
			base = Vector3.new(0, 0.70, 0),
			tip = Vector3.new(0, 6.10, 0),
			width = 1.85,
			thickness = 0.80,
			substeps = 8,
		},
		slamRadius = 15.0,
		slamCooldown = 6.0, -- cooldown of the E skill
		skill = { name = 'Solar Cleave Wave', kind = 'solarWave', chargeTime = 1.1, minCharge = 0.2, speed = 75, minRange = 14, range = 34, minWidth = 7, width = 13, minDamage = 26, damage = 56 },
		slamLiftVel = 24.0,
		slamImpulse = 48.0,
		slamDamage = 36,
		slamCraterWedges = 10,
		slamDebrisCount = 16,
		combos = {
			{
				name = 'Solar Cleave',
				solarCut = { From = 17, To = 26, Contact = 21, Scale = 1.0 }, -- clip frames at 60 fps
				animKey = 'GS_1', dur = 0.6944,
				windupAt = 0.05, swingAt = 0.346,
				activeStart = 0.396, activeEnd = 0.618, waveAt = 0.455,
				comboCancelAt = 0.68, walkExitAt = 0.72,
				wavePitch = -18, waveRoll = -32, waveRadius = 6.4, waveArcDeg = 162,
				lungeVel = 18.0, damage = 24, knockback = 28.0, upLift = 7.0,
				hitstop = 0.05, shake = 0.42, swingBank = 'heavy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Reverse Arc',
				solarCut = { From = 17, To = 27, Contact = 22, Scale = 1.0 }, -- clip frames at 60 fps
				animKey = 'GS_2', dur = 0.7168,
				windupAt = 0.04, swingAt = 0.329,
				activeStart = 0.379, activeEnd = 0.62, waveAt = 0.45,
				walkExitAt = 0.72,
				wavePitch = 10, waveRoll = 26, waveRadius = 7.5, waveArcDeg = 156,
				lungeVel = 20.0, damage = 26, knockback = 32.0, upLift = 9.0,
				hitstop = 0.055, shake = 0.48, swingBank = 'heavy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Sunfall Finisher',
				solarCut = { From = 20, To = 27, Contact = 25, Scale = 1.2 }, -- clip frames at 60 fps
				animKey = 'GS_3', dur = 0.8736,
				windupAt = 0.05, swingAt = 0.343,
				activeStart = 0.393, activeEnd = 0.62, waveAt = 0.452,
				walkExitAt = 0.78,
				wavePitch = -8, waveRoll = -86, waveRadius = 8.0, waveArcDeg = 148,
				lungeVel = 24.0, damage = 38, knockback = 50.0, upLift = 16.0,
				hitstop = 0.075, shake = 0.72, swingBank = 'energy', ragdollKind = 'ragdoll',
				fullBody = true,
			},
		},
	},

	Warhammer = {
		displayName = 'Forgebreaker',
		archetype = 'Blaze Warhammer',
		element = 'Molten Blaze',
		primaryColor = Color3.fromRGB(255, 86, 26),
		coreColor = Color3.fromRGB(255, 226, 128),
		secondaryColor = Color3.fromRGB(190, 40, 14),
		mass = 30.0,
		reach = 6.0,
		frontRadius = 7.2,
		frontHalfAngleDeg = 72,
		closeRange = 4.5,
		bladeBox = {
			base = Vector3.new(0, 3.20, 0),
			tip = Vector3.new(0, 5.55, 0),
			width = 3.25,
			thickness = 2.00,
			substeps = 7,
		},
		slamRadius = 19.5,
		slamCooldown = 4.0, -- cooldown of the E skill
		skill = { name = 'Ground Slam', kind = 'groundSlam' },
		slamLiftVel = 26.0,
		slamImpulse = 66.0,
		slamDamage = 48,
		slamCraterWedges = 12,
		slamDebrisCount = 22,
		combos = {
			{
				name = 'Anvil Sweep',
				animKey = 'WH_1', dur = 0.936,
				windupAt = 0.05, swingAt = 0.35,
				activeStart = 0.4, activeEnd = 0.664, waveAt = 0.506,
				walkExitAt = 0.74,
				wavePitch = -10, waveRoll = -14, waveRadius = 5.9,
				lungeVel = 16.0, damage = 30, knockback = 44.0, upLift = 11.0,
				hitstop = 0.065, shake = 0.58, swingBank = 'heavy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Furnace Bash',
				animKey = 'WH_2', dur = 0.962,
				windupAt = 0.05, swingAt = 0.331,
				activeStart = 0.381, activeEnd = 0.64, waveAt = 0.489,
				walkExitAt = 0.74,
				wavePitch = 8, waveRoll = 26, waveRadius = 6.2,
				lungeVel = 18.0, damage = 34, knockback = 50.0, upLift = 14.0,
				hitstop = 0.07, shake = 0.65, swingBank = 'heavy', ragdollKind = 'ragdoll',
				fullBody = false,
			},
			{
				name = 'Crater Breaker',
				animKey = 'WH_3', dur = 1.17,
				windupAt = 0.06, swingAt = 0.37,
				activeStart = 0.42, activeEnd = 0.66, waveAt = 0.492,
				walkExitAt = 0.80,
				wavePitch = 0, waveRoll = -90, waveRadius = 6.8,
				lungeVel = 22.0, damage = 52, knockback = 68.0, upLift = 20.0,
				hitstop = 0.085, shake = 0.92, swingBank = 'heavy', ragdollKind = 'ragdoll',
				fullBody = true, groundSlamScale = 0.96,
			},
		},
	},

	Halberd = {
		displayName = 'Tempest Lance',
		archetype = 'Stormbird Halberd',
		element = 'Arc Shock',
		primaryColor = Color3.fromRGB(40, 232, 255),
		coreColor = Color3.fromRGB(224, 252, 255),
		secondaryColor = Color3.fromRGB(24, 128, 255),
		mass = 15.0,
		reach = 8.4,
		frontRadius = 9.0,
		frontHalfAngleDeg = 70,
		closeRange = 4.5,
		bladeBox = {
			base = Vector3.new(0, 2.95, 0),
			tip = Vector3.new(0, 6.70, 0),
			width = 2.55,
			thickness = 1.15,
			substeps = 8,
		},
		slamRadius = 16.5,
		slamCooldown = 5.0, -- cooldown of the E skill
		skill = { name = 'Storm Charge', kind = 'stormCharge', windup = 0.18, dashTime = 0.3, recover = 0.3, range = 26, width = 6.5, damage = 28, shockDamage = 10 },
		slamLiftVel = 28.0,
		slamImpulse = 44.0,
		slamDamage = 34,
		slamCraterWedges = 11,
		slamDebrisCount = 14,
		combos = {
			{
				name = 'Storm Thrust',
				animKey = 'HB_1', dur = 0.616,
				windupAt = 0.04, swingAt = 0.331,
				activeStart = 0.381, activeEnd = 0.645, waveAt = 0.462,
				walkExitAt = 0.72,
				wavePitch = -6, waveRoll = -14, waveRadius = 8.0, isThrust = false,
				lungeVel = 28.0, damage = 22, knockback = 30.0, upLift = 8.0,
				hitstop = 0.045, shake = 0.38, swingBank = 'energy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Gale Sweep',
				animKey = 'HB_2', dur = 0.682,
				windupAt = 0.04, swingAt = 0.324,
				activeStart = 0.374, activeEnd = 0.642, waveAt = 0.475,
				walkExitAt = 0.72,
				wavePitch = -6, waveRoll = -10, waveRadius = 8.0,
				lungeVel = 18.0, damage = 24, knockback = 34.0, upLift = 9.0,
				hitstop = 0.05, shake = 0.44, swingBank = 'energy', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Skybreaker Arc',
				animKey = 'HB_3', dur = 0.836,
				windupAt = 0.05, swingAt = 0.335,
				activeStart = 0.385, activeEnd = 0.64, waveAt = 0.461,
				walkExitAt = 0.76,
				wavePitch = 14, waveRoll = 28, waveRadius = 8.6,
				lungeVel = 26.0, damage = 36, knockback = 48.0, upLift = 15.0,
				hitstop = 0.065, shake = 0.64, swingBank = 'energy', ragdollKind = 'ragdoll',
				fullBody = true,
			},
		},
	},

	TwinKatanas = {
		displayName = 'Override Twins',
		archetype = 'Dual Override Blades',
		element = 'Astral Override',
		primaryColor = Color3.fromRGB(184, 76, 255),
		coreColor = Color3.fromRGB(255, 206, 255),
		secondaryColor = Color3.fromRGB(255, 76, 178),
		mass = 11.0,
		reach = 5.4,
		frontRadius = 6.5,
		frontHalfAngleDeg = 72,
		closeRange = 4.2,
		bladeBox = {
			base = Vector3.new(0, 0.55, 0),
			tip = Vector3.new(0, 4.18, 0),
			width = 0.90,
			thickness = 0.55,
			substeps = 7,
		},
		slamRadius = 13.5,
		slamCooldown = 4.5, -- cooldown of the E skill
		skill = { name = 'Phase Step', kind = 'phaseStep', windup = 0.1, dashTime = 0.16, recover = 0.14, detonate = 0.5, range = 18, width = 7, damage = 34 },
		slamLiftVel = 30.0,
		slamImpulse = 40.0,
		slamDamage = 32,
		slamCraterWedges = 9,
		slamDebrisCount = 12,
		isDualWield = true,
		combos = {
			{
				name = 'Cross Rend',
				animKey = 'TK_1', dur = 0.52,
				comboCancelAt = 0.80,
				swingAt = 0.253,
				activeStart = 0.303, activeEnd = 0.623, waveAt = 0.404,
				walkExitAt = 0.78,
				wavePitch = -14, waveRoll = -38, waveRadius = 5.2, dualWave = true,
				lungeVel = 24.0, damage = 18, knockback = 22.0, upLift = 6.0,
				hitstop = 0.038, shake = 0.32, swingBank = 'light', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Twin Reave',
				animKey = 'TK_2', dur = 0.55,
				comboCancelAt = 0.82,
				swingAt = 0.259,
				activeStart = 0.309, activeEnd = 0.645, waveAt = 0.41,
				walkExitAt = 0.80,
				wavePitch = 10, waveRoll = 36, waveRadius = 5.6, dualWave = true,
				lungeVel = 26.0, damage = 20, knockback = 26.0, upLift = 7.0,
				hitstop = 0.042, shake = 0.36, swingBank = 'light', ragdollKind = 'stagger',
				fullBody = false,
			},
			{
				name = 'Override Spiral',
				animKey = 'TK_3', dur = 0.74,
				comboCancelAt = 0.98,
				finisherCooldown = 0.32,
				swingAt = 0.226,
				activeStart = 0.276, activeEnd = 0.72, waveAt = 0.394,
				walkExitAt = 0.85,
				wavePitch = -6, waveRoll = -48, waveRadius = 6.2, dualWave = true,
				lungeVel = 32.0, damage = 30, knockback = 42.0, upLift = 14.0,
				hitstop = 0.055, shake = 0.56, swingBank = 'energy', ragdollKind = 'ragdoll',
				fullBody = true,
			},
		},
	},
}

return Config

