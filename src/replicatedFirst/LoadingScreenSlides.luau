--!strict

export type MapSlide = {
	Id: string,
	SectorTag: string,
	Title: string,
	Subtitle: string,
	ImageId: string,
	AccentColor: Color3,
	BackdropTop: Color3,
	BackdropBottom: Color3,
}

local LoadingScreenSlides = {}

LoadingScreenSlides.SlideDurationSec = 4.2
LoadingScreenSlides.CrossfadeSec = 0.95

-- Populate ImageId with uploaded map screenshot decals ("rbxassetid://<id>") to display real map photos.
-- Slides with empty ImageId fall back to zone-tinted atmospheric gradients without broken image boxes.
LoadingScreenSlides.Slides = table.freeze({
	table.freeze({
		Id = "SafeShelter",
		SectorTag = "SECTOR 01 // RING 0",
		Title = "SAFE SHELTER CITADEL",
		Subtitle = "Fortified perimeter walls, medical triage stations, and artisan workbenches.",
		ImageId = "rbxassetid://126875334459363",
		AccentColor = Color3.fromRGB(56, 228, 164),
		BackdropTop = Color3.fromRGB(10, 22, 26),
		BackdropBottom = Color3.fromRGB(6, 9, 14),
	}) :: MapSlide,

	table.freeze({
		Id = "JakartaTollway",
		SectorTag = "SECTOR 02 // TRANSIT CORRIDOR",
		Title = "SOUTH JAKARTA CORRIDOR",
		Subtitle = "Abandoned towers and overgrown transit arteries beyond the fortified walls.",
		ImageId = "rbxassetid://72543034347697",
		AccentColor = Color3.fromRGB(255, 112, 12),
		BackdropTop = Color3.fromRGB(28, 18, 14),
		BackdropBottom = Color3.fromRGB(6, 9, 14),
	}) :: MapSlide,

	table.freeze({
		Id = "Ring1Perimeter",
		SectorTag = "SECTOR 03 // RING 1",
		Title = "WALL PERIMETER",
		Subtitle = "Watchtower-monitored frontier where stalker packs prowl the road shoulders.",
		ImageId = "rbxassetid://94700728477651",
		AccentColor = Color3.fromRGB(90, 165, 219),
		BackdropTop = Color3.fromRGB(12, 20, 32),
		BackdropBottom = Color3.fromRGB(6, 9, 14),
	}) :: MapSlide,

	table.freeze({
		Id = "Ring2Villages",
		SectorTag = "SECTOR 04 // RING 2",
		Title = "CILIWUNG OUTER VILLAGES",
		Subtitle = "Flooded riverbanks, overgrown kampung alleys, and lawless salvage zones.",
		ImageId = "rbxassetid://84117327090698",
		AccentColor = Color3.fromRGB(242, 134, 24),
		BackdropTop = Color3.fromRGB(24, 20, 14),
		BackdropBottom = Color3.fromRGB(6, 9, 14),
	}) :: MapSlide,

	table.freeze({
		Id = "SmugglerCamp",
		SectorTag = "SECTOR 05 // OUTLAW ENCLAVE",
		Title = "SMUGGLER CAMP",
		Subtitle = "Black-market staging ground deep in the valley. Expect hostile scavengers.",
		ImageId = "rbxassetid://132882394690642",
		AccentColor = Color3.fromRGB(255, 188, 32),
		BackdropTop = Color3.fromRGB(26, 22, 12),
		BackdropBottom = Color3.fromRGB(6, 9, 14),
	}) :: MapSlide,

	table.freeze({
		Id = "Ring3GroundZero",
		SectorTag = "SECTOR 06 // RING 3",
		Title = "GROUND ZERO CRATER",
		Subtitle = "Basalt spires and ash vents haunted by apex armored beasts.",
		ImageId = "rbxassetid://80202476136642",
		AccentColor = Color3.fromRGB(248, 68, 82),
		BackdropTop = Color3.fromRGB(30, 12, 16),
		BackdropBottom = Color3.fromRGB(6, 9, 14),
	}) :: MapSlide,
}) :: { MapSlide }

return table.freeze(LoadingScreenSlides)
