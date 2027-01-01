--!strict

local CraterTravelConfig = {}

CraterTravelConfig.PortalXZ = Vector2.new(-258.0, -2410.0)
CraterTravelConfig.PortalRadius = 5.0
CraterTravelConfig.DestinationStopId = "Ring3CraterRim"
CraterTravelConfig.HoldSec = 5.0
-- Idle sway and small physics nudges stay under this distance
CraterTravelConfig.StillToleranceStuds = 0.6
CraterTravelConfig.ScanOutSec = 2.6
CraterTravelConfig.ScanInSec = 2.0

-- Character attributes, so every viewer plays the scan without a remote
CraterTravelConfig.StateAttribute = "CraterPortalState" -- "Waiting" | "Out" | "In"
CraterTravelConfig.StartedAtAttribute = "CraterPortalStartedAt"

CraterTravelConfig.TrailHalfWidth = 7.5
-- Control points of the road surface. The hairpins climb the outer slope from the rim convoy stop.
-- They match the crater terrain, so recompute them if that terrain changes
CraterTravelConfig.HairpinPoints = table.freeze({
	Vector3.new(-220, 156, -1925),
	Vector3.new(-220, 156.2, -1945),
	Vector3.new(-224, 157, -1975),
	Vector3.new(-262, 160, -1996),
	Vector3.new(-284, 166.5, -2016),
	Vector3.new(-262, 174.5, -2036),
	Vector3.new(-215, 182, -2044),
	Vector3.new(-170, 190, -2054),
	Vector3.new(-152, 197, -2076),
	Vector3.new(-172, 200, -2094),
	Vector3.new(-215, 202, -2100),
	Vector3.new(-262, 208.5, -2108),
	Vector3.new(-282, 213.5, -2130),
	Vector3.new(-262, 215, -2149),
	Vector3.new(-215, 217, -2154),
	Vector3.new(-176, 223, -2164),
	Vector3.new(-164, 229.5, -2184),
	Vector3.new(-184, 233.5, -2203),
	Vector3.new(-222, 235.5, -2214),
})
-- One full turn down the inner wall to the boss beacon. The line sits inside the rock, so the road is cut in, not built up
CraterTravelConfig.SpiralPoints = table.freeze({
	Vector3.new(-281, 234.1, -2240),
	Vector3.new(-313, 230.7, -2245),
	Vector3.new(-344, 227.2, -2254),
	Vector3.new(-374, 223.7, -2265),
	Vector3.new(-403, 220.3, -2278),
	Vector3.new(-432, 216.8, -2293),
	Vector3.new(-459, 213.3, -2311),
	Vector3.new(-483, 209.9, -2333),
	Vector3.new(-505, 206.4, -2357),
	Vector3.new(-523, 202.9, -2383),
	Vector3.new(-537, 199.5, -2413),
	Vector3.new(-546, 196, -2444),
	Vector3.new(-554, 192.5, -2474),
	Vector3.new(-563, 189.1, -2503),
	Vector3.new(-574, 185.6, -2532),
	Vector3.new(-588, 182.2, -2561),
	Vector3.new(-603, 178.7, -2592),
	Vector3.new(-614, 175.2, -2625),
	Vector3.new(-619, 171.8, -2660),
	Vector3.new(-617, 168.3, -2694),
	Vector3.new(-608, 164.8, -2728),
	Vector3.new(-594, 161.4, -2759),
	Vector3.new(-575, 157.9, -2788),
	Vector3.new(-555, 154.4, -2815),
	Vector3.new(-535, 151, -2842),
	Vector3.new(-514, 147.5, -2868),
	Vector3.new(-491, 144.1, -2892),
	Vector3.new(-467, 140.6, -2914),
	Vector3.new(-440, 137.1, -2935),
	Vector3.new(-413, 133.7, -2953),
	Vector3.new(-383, 130.2, -2969),
	Vector3.new(-351, 126.7, -2980),
	Vector3.new(-318, 123.3, -2983),
	Vector3.new(-284, 119.8, -2980),
	Vector3.new(-251, 116.3, -2974),
	Vector3.new(-220, 112.9, -2971),
	Vector3.new(-190, 109.4, -2969),
	Vector3.new(-159, 106, -2966),
	Vector3.new(-129, 102.5, -2961),
	Vector3.new(-98, 99, -2954),
	Vector3.new(-69, 95.6, -2945),
	Vector3.new(-40, 92.1, -2932),
	Vector3.new(-15, 88.6, -2913),
	Vector3.new(7, 85.2, -2891),
	Vector3.new(26, 81.7, -2867),
	Vector3.new(48, 78.2, -2845),
	Vector3.new(71, 74.8, -2825),
	Vector3.new(93, 71.3, -2802),
	Vector3.new(109, 67.8, -2776),
	Vector3.new(121, 64.4, -2747),
	Vector3.new(129, 60.9, -2716),
	Vector3.new(134, 57.5, -2686),
	Vector3.new(137, 54, -2655),
	Vector3.new(137, 50.5, -2625),
	Vector3.new(130, 47.1, -2595),
	Vector3.new(121, 43.6, -2566),
	Vector3.new(111, 40.1, -2538),
	Vector3.new(102, 36.7, -2511),
	Vector3.new(92, 33.2, -2484),
	Vector3.new(80, 29.7, -2458),
	Vector3.new(64, 26.3, -2434),
	Vector3.new(43, 22.8, -2414),
	Vector3.new(21, 19.4, -2396),
	Vector3.new(-1, 15.9, -2380),
	Vector3.new(-23, 12.4, -2365),
	Vector3.new(-46, 9, -2350),
	Vector3.new(-68, 5.5, -2335),
	Vector3.new(-89, 2, -2319),
	Vector3.new(-113, -1.4, -2303),
	Vector3.new(-138, -4.9, -2291),
	Vector3.new(-165, -8.4, -2284),
	Vector3.new(-193, -11.8, -2281),
	Vector3.new(-218, -13.9, -2312),
	Vector3.new(-219, -13.9, -2345),
	Vector3.new(-220, -13.9, -2380),
	Vector3.new(-220, -13.9, -2412),
})

return table.freeze(CraterTravelConfig)
