--!strict

-- A step completes when its Signal happens in the game. "Guide:<screen>" means that screen's guide was read to the end.
export type OnboardingStep = {
	Id: string,
	Title: string,
	Why: string,
	WhyTouch: string?,
	Key: string,
	Touch: string,
	Keys: { Enum.KeyCode },
	Signal: string,
	TargetName: string?,
	TargetPosition: Vector3?,
	TargetLabel: string?,
}

export type OnboardingLesson = {
	Id: string,
	Title: string,
	Steps: { OnboardingStep },
}

-- Target is the Name of a GuiObject inside the open screen. An empty list explains the whole screen.
export type ScreenGuideStep = {
	Targets: { string },
	Title: string,
	Purpose: string,
	Action: string,
}

export type ScreenGuide = {
	Name: string,
	Steps: { ScreenGuideStep },
}

export type FirstTimeTip = {
	Title: string,
	Text: string,
	Key: string,
	Touch: string,
}

export type OnboardingSync = {
	Active: boolean,
	WelcomePending: boolean,
	LessonIndex: number,
	StepIndex: number,
	Completed: boolean,
	Seen: { string },
	FinishedLessons: { number }?,
}

local OnboardingConfig = {}

local K = Enum.KeyCode

local MEDICAL = { Name = "Station_ShelterMedical", Position = Vector3.new(-22, 93.4, 2788), Label = "Medical Station" }
local DUMMY = { Name = "Duel Test Dummy", Position = Vector3.new(-30, 82.1, 2626), Label = "Training dummy" }
local SCRAP = { Name = "SalvageCrate_Ring1GateWest", Position = Vector3.new(-38, 78.2, 2574), Label = "Scrap pile" }
local SMELTER = { Name = "Station_Refinery_SmelterSafeShelter", Position = Vector3.new(22, 94.1, 2815), Label = "Smelter" }
local MOLDER = { Name = "Station_Refinery_MoldingSafeShelter", Position = Vector3.new(22, 94.1, 2822.5), Label = "Molding Press" }
local BENCH = { Name = "Station_ArtisanWorkbench_SafeShelter", Position = Vector3.new(22, 93.55, 2806), Label = "Workbench" }

local function step(
	id: string,
	signal: string,
	title: string,
	why: string,
	key: string,
	touch: string,
	keys: { Enum.KeyCode },
	target: { Name: string, Position: Vector3, Label: string }?,
	whyTouch: string?
): OnboardingStep
	return table.freeze({
		Id = id,
		Signal = signal,
		Title = title,
		Why = why,
		WhyTouch = whyTouch,
		Key = key,
		Touch = touch,
		Keys = keys,
		TargetName = if target then target.Name else nil,
		TargetPosition = if target then target.Position else nil,
		TargetLabel = if target then target.Label else nil,
	})
end

OnboardingConfig.Lessons = table.freeze({
	{ Id = "Move", Title = "Move", Steps = {
		step("Walk", "Walk", "Walk around", "Look around with the mouse while you walk.", "W A S D", "Left stick", {}, nil, "Drag the right side of the screen to look around."),
		step("Sprint", "Sprint", "Hold to sprint", "Sprinting drains stamina. You also need stamina to fight.", "Hold Shift", "SPRINT", { K.LeftShift }),
		step("Dodge", "Dodge", "Tap to dodge", "Dodge just before a hit lands to avoid it. Dodge twice to roll.", "Left Ctrl", "DODGE", { K.LeftControl, K.LeftShift }),
		step("Crouch", "Crouch", "Crouch", "Monsters notice you from a shorter distance while you crouch.", "Z", "Tap STANCE", { K.Z }),
		step("Prone", "Prone", "Go prone", "This is the quietest way to move, and the slowest. Press it again to stand up.", "X", "Hold STANCE", { K.X }),
		step("Light", "Flashlight", "Turn on your flashlight", "It helps at night, but monsters see you from farther away.", "F", "LIGHT", { K.F }),
	} },
	{ Id = "Heal", Title = "Heal", Steps = {
		step("Restock", "Prompt:ShelterMedRestockPrompt", "Restock at the medical table", "Come back here whenever you run out of bandages or splints.", "E", "Tap the table prompt", { K.E }, MEDICAL),
		step("Bandage", "Use:Bandage", "Your arm is hurt. Use a bandage", "Bandages also stop bleeding, which drains your health until you treat it.", "H", "Bandage button", { K.H }),
		step("Splint", "Use:Splint", "Your leg is broken. Use a splint", "A broken leg makes you limp. Only a splint fixes it.", "T", "Splint button", { K.T }),
	} },
	{ Id = "Melee", Title = "Melee and duels", Steps = {
		step("DrawMelee", "DrawMelee", "Draw your melee weapon", "Number keys match the weapon slots on your screen.", "1", "Tap weapon slot 1", { K.One, K.Two, K.Three, K.Four, K.Five }, DUMMY, "Tap a weapon slot to draw that weapon."),
		step("LightAttack", "LightAttack", "Light attack", "Fast, and uses little stamina. Chain three for a combo.", "Left click", "ATK", {}, DUMMY),
		step("HeavyAttack", "HeavyAttack", "Heavy attack", "Slower and costs more stamina, but it hits harder.", "Q or right click", "HEAVY", { K.Q }, DUMMY),
		step("LockOn", "LockOn", "Lock on to the dummy", "Use it when you fight one person. It needs a melee weapon in your hand.", "Left Alt", "LOCK", { K.LeftAlt }, DUMMY),
		step("Guard", "GuardLeft", "Move your guard to the left", "You block a hit when your guard is on the side it comes from.", "Move the mouse left", "Swipe left", {}, DUMMY),
		step("Parry", "Parry", "Try the parry key", "Real enemies show a closing ring. Press this just as it closes to stagger them.", "Q or right click", "PARRY", { K.Q }, DUMMY),
	} },
	{ Id = "Guns", Title = "Guns", Steps = {
		step("DrawGun", "DrawGun", "Draw your gun", "You start with one loaded magazine, so do not waste it.", "2", "Tap weapon slot 2", { K.One, K.Two, K.Three, K.Four, K.Five }, DUMMY),
		step("Aim", "Aim", "Hold to aim", "Aiming makes your shots more accurate.", "Hold right click", "ADS", {}, DUMMY),
		step("Fire", "Fire", "Shoot the dummy", "Gunshots are loud. Nearby monsters come to look.", "Left click", "FIRE", {}, DUMMY),
		step("Reload", "Reload", "Reload", "Guns that use the same ammo type share your spare ammo.", "R", "RLD", { K.R }),
	} },
	{ Id = "Hunt", Title = "Hunt", Steps = {
		step("Scavenge", "Loot", "Search the scrap pile", "Scrap is the first thing you need to craft weapons. Searching makes some noise.", "Hold E", "Hold the scrap prompt", { K.E }, SCRAP),
		step("Scan", "Scan", "Scan the monster", "Weak points and nearby scrap light up. This monster will not attack.", "C", "SCAN", { K.C }),
		step("HitPart", "MonsterHit", "Attack a glowing part", "Weak points take more damage, and broken parts drop materials.", "Left click", "ATK or FIRE", {}),
		step("Carve", "Loot", "Defeat it, then carve it", "Walk up to the body and hold the key. Broken parts on the ground can be picked up too.", "Hold E", "Hold the carve prompt", { K.E }),
	} },
	{ Id = "Bag", Title = "Your bag", Steps = {
		step("OpenBag", "Guide:Bag.Items", "Open your bag", "See what you picked up and how much space is left.", "B", "Bag button", { K.B }),
		step("Return", "InShelter", "Bring your loot to the shelter", "If you go down out here, your materials drop. In the shelter they are stored for you.", "Follow the path", "Follow the path", {}, MEDICAL),
		step("Locker", "Guide:Bag.Loot", "Open your bag, then choose Locker", "This is where your stored materials are.", "B, then LOCKER", "Bag button, then LOCKER", { K.B }),
	} },
	{ Id = "Craft", Title = "Craft and grow", Steps = {
		step("Smelt", "Guide:Bench.smelt", "Open the Smelter", "Crafting step 1 of 3. It turns scrap into alloy.", "E", "Tap the Smelter prompt", { K.E }, SMELTER),
		step("Mold", "Guide:Bench.mold", "Open the Molding Press", "Crafting step 2 of 3. It turns alloy into weapon parts.", "E", "Tap the Press prompt", { K.E }, MOLDER),
		step("Bench", "Guide:Bench.weapons", "Open the Workbench", "Crafting step 3 of 3. It turns parts into weapons.", "E", "Tap the Workbench prompt", { K.E }, BENCH),
		step("Upgrade", "Guide:Bench.upgrades", "Choose Upgrade at the Workbench", "Make a weapon you already own stronger.", "E, then 5", "Tap Workbench, then UPGRADE", { K.E, K.Five }, BENCH),
		step("Stats", "Guide:Terminal.Stats", "Open the menu, then choose Stats", "You already have points to spend.", "Tab, then STATS", "Menu button, then STATS", { K.Tab, K.E, K.Q }),
		step("Mastery", "Guide:Terminal.Mastery", "Open the menu, then choose Mastery", "Unlock skills that fit how you play.", "Tab, then MASTERY", "Menu button, then MASTERY", { K.Tab, K.E, K.Q }),
	} },
	{ Id = "Map", Title = "Map and missions", Steps = {
		step("Map", "Guide:Map", "Open the map", "See which areas are open and where your mission is.", "M", "Tap the minimap", { K.M }),
		step("Waypoint", "Waypoint", "Set a waypoint", "Select a place on the map first. A marker then shows you the way.", "M, then F", "SET WAYPOINT", { K.M, K.F }),
	} },
}) :: { OnboardingLesson }

local function guide(name: string, steps: { { any } }): ScreenGuide
	local list: { ScreenGuideStep } = {}
	for _, raw in steps do
		table.insert(list, { Targets = raw[1], Title = raw[2], Purpose = raw[3], Action = raw[4] })
	end
	return { Name = name, Steps = list }
end

local RECIPE_STEPS = {
	{ { "WbLeftRail" }, "Recipes", "Everything you can make on this tab.", "Select a recipe to see what it needs." },
	{ { "WbRightCard" }, "Materials needed", "Compares what the recipe needs with what is in your Locker.", "Point at a material to see where to find it." },
	{ { "PrimaryForgeActionBtn" }, "Craft button", "Uses the materials and makes the item.", "Select it when every material is ready. It is gray if you are missing materials or already own the item." },
}

local function bench(name: string, title: string, purpose: string, action: string): ScreenGuide
	local steps: { { any } } = { { { "CategoryTabs" }, title, purpose, action } }
	for _, raw in RECIPE_STEPS do
		table.insert(steps, raw)
	end
	return guide(name, steps)
end

OnboardingConfig.ScreenGuides = table.freeze({
	["Bag.Items"] = guide("Bag", {
		{ { "InventoryBagTabBar" }, "Three tabs", "Bag is what you carry. Weapons sets your hotbar. Locker is what you stored.", "Select a tab to switch." },
		{ { "BagCapacityMeter" }, "Bag space", "You have 20 slots. When they are full, new items stay on the ground. From 15 slots, monsters hear you sprint.", "Drop items or visit the shelter before it fills up." },
		{ { "BagSlotGrid" }, "Your items", "Each square is one slot. Materials stack up to 5. Items marked At risk drop if you go down outside.", "Select an item." },
		{ { "BagItemDetail" }, "Item details", "Says what the item does and where it comes from.", "Use medical items here, or drop what you do not need." },
	}),
	["Bag.Weapons"] = guide("Weapons", {
		{ { "WeaponEquippedList" }, "Hotbar weapons", "Weapons in your numbered slots [1] to [5] can be drawn in combat. DMG is damage per hit, TEAR breaks monster parts, and RANGE is reach.", "Select Draw to hold one, or Stow to move it to your spares." },
		{ { "WeaponSpareList" }, "Spare weapons", "Extra weapons carried in your bag. Each spare weapon uses one bag slot.", "Equip a spare to a hotbar slot to use it. Carry one melee weapon and one gun." },
	}),
	["Bag.Loot"] = guide("Locker", {
		{ { "BackpackCompartmentCol" }, "Locker", "Materials you brought back to the shelter. You never lose them, and they take no bag space.", "Keep them for crafting, or sell extras for Gold in the shelter." },
	}),
	["Terminal.Body"] = guide("Armor", {
		{ { "ArmorLoadoutPane" }, "Armor", "Your head, chest, arms and legs are protected separately. More armor means less damage there.", "Select a body part at the top." },
		{ { "ArmorPieceChoices" }, "Armor pieces", "Pieces for the selected body part, with the materials they need.", "Select Craft or Equip on a better piece." },
	}),
	["Terminal.Stats"] = guide("Stats", {
		{ { "AgentLevelCard" }, "Stat points", "You get points when your level goes up. They make you stronger for good.", "Check how many free points (SP) you have here." },
		{ { "StatRowsList" }, "Choose a stat", "Each row says what it improves, like health, stamina or damage.", "Select + to spend a point. More health is a safe first choice." },
		{ { "StatBreakpointCard" }, "Bonuses", "Some totals unlock an extra bonus. After 12 points, each point gives less.", "Aim for the next bonus before you spread points out." },
		{ { "StatsResetBtn" }, "Reset", "Gives every point back for 150 Gold. It only works in the shelter.", "Use it if you want to try something else." },
	}),
	["Terminal.Mastery"] = guide("Mastery", {
		{ { "MasteryTrackTabs" }, "Five classes", "Breaker hunts monsters. Medic heals. Scout explores and finds loot. Warden fights people. Artisan crafts. You can level all five.", "Select a class. It levels up when you do what it is about." },
		{ { "WebViewport" }, "Skill tree", "Each shape is a skill. Filled ones are yours, bright outlines can be unlocked now, dim ones are still locked.", "Select one to read what it does." },
		{ { "MasteryInspectorPanel" }, "Skill details", "Shows the effect, the class level it needs and how many points it costs.", "Read this before you spend points." },
		{ { "MasteryUnlockActionBtn" }, "Unlock button", "Unlocks the skill. Skills called Keystones must also be equipped, and only in the shelter.", "Select it to spend your points." },
	}),
	["Terminal.Squad"] = guide("Squad", {
		{ { "SquadHeaderCard" }, "Squad", "Play with up to 3 other people. You cannot hurt each other, and you see each other on the map.", "Select Invite next to a player's name below." },
	}),
	["Terminal.Settings"] = guide("Settings", {
		{ { "SettingsPresetRow" }, "Settings", "Change graphics, sound and camera speed.", "If the game is slow, choose a lower graphics preset here." },
	}),
	["Bench.smelt"] = bench("Smelter", "Crafting step 1: Smelter", "Turns scrap and monster parts into alloy and resin.", "Start here when you have raw materials."),
	["Bench.mold"] = bench("Molding Press", "Crafting step 2: Molding Press", "Turns alloy and resin into the parts that weapons need.", "Come here after the Smelter."),
	["Bench.special"] = bench("Special weapons", "Special weapons", "Strong weapons, each with its own skill on V. They need Molding Press parts and Artisan levels.", "Come back here later. Start with the Weapons tab."),
	["Bench.weapons"] = bench("Weapons", "Weapons", "Standard guns and melee weapons.", "Pick your first new weapon here."),
	["Bench.ammo"] = bench("Ammo", "Ammo", "Bullets for each kind of gun.", "Make ammo before a long trip."),
	["Bench.gadgets"] = bench("Tools", "Tools", "Throwables that lure, weaken or stun monsters, and other field gear.", "Throw them with G outside the shelter."),
	["Bench.upgrades"] = guide("Upgrade", {
		{ { "WbLeftRail" }, "Your weapons", "Upgrades are saved on the weapon you choose.", "Select the weapon you use most." },
		{ { "ArSlotPin" }, "Attachment points", "Places on the weapon where parts go, like the barrel or the sight.", "Select one to see the parts that fit." },
		{ { "WbRightCard" }, "Upgrade or attach", "Shows upgrades for the selected slot. Frame upgrades raise damage for good. Part slots let you preview, craft, or install attachments.", "Check the cost, then select a part card or the upgrade button." },
	}),
	["Map"] = guide("Map", {
		{ { "MegaMapViewport" }, "The map", "The shelter is safe. Rings 1 to 3 get more dangerous, with better loot. Locked rings open when you finish missions.", "Drag to move. Scroll or pinch to zoom." },
		{ { "TopFilterRibbon" }, "Filters", "Show only what you are looking for, such as shops.", "Select a filter." },
		{ { "FloatingLeftInspector" }, "Place details", "Tells you about the place you selected.", "Select a place, then select Set waypoint." },
	}),
	["Store"] = guide("Shop", {
		{ {}, "Shop", "Each shopkeeper sells different things for Gold. You get Gold from missions and from selling materials.", "Choose how many you want at the top, then select an item to buy it." },
	}),
	["Bounty"] = guide("Bounty board", {
		{ { "Panel" }, "Bounty board", "Outlaws are players who attacked others. Defeat one to get their bounty.", "Track one Outlaw. Your map then shows roughly where they are." },
	}),
}) :: { [string]: ScreenGuide }

OnboardingConfig.Tips = table.freeze({
	Downed = { Title = "You are down", Text = "A teammate can revive you before the timer ends. If nobody is coming, you can give up and respawn.", Key = "Hold Backspace to give up", Touch = "Hold GIVE UP" },
	AllyDowned = { Title = "Someone near you is down", Text = "Revive them here. If it is dangerous, drag them somewhere safe first.", Key = "Hold E to revive, L to drag", Touch = "Hold REVIVE or DRAG" },
	BagHeavy = { Title = "Your bag is heavy", Text = "Monsters now hear you sprint. Walk, drop something, or go back to the shelter.", Key = "B opens your bag", Touch = "Tap the bag button" },
	BagFull = { Title = "Your bag is full", Text = "New items stay on the ground. Nothing is lost. Drop something, or store materials in the shelter.", Key = "B opens your bag", Touch = "Tap the bag button" },
	Outlaw = { Title = "You are now an Outlaw", Text = "You attacked someone unlawfully. Other players can track you and collect your bounty.", Key = "M opens the map", Touch = "Tap the minimap" },
	RingTwo = { Title = "Entering Ring 2", Text = "Monsters are stronger here and the loot is better. Store valuable materials before you go farther.", Key = "M opens the map", Touch = "Tap the minimap" },
	WeaponSkill = { Title = "This weapon has a skill", Text = "Special weapons have one strong skill. Some charge while you hold the key.", Key = "V", Touch = "SKILL" },
}) :: { [string]: FirstTimeTip }

-- Seen by these prefixes only, so a client cannot fill the save with arbitrary text
function OnboardingConfig.IsValidSeenId(id: string): boolean
	local kind, name = string.match(id, "^(%a+):(.+)$")
	if kind == "Guide" and name then
		return OnboardingConfig.ScreenGuides[name] ~= nil
	elseif kind == "Tip" and name then
		return OnboardingConfig.Tips[name] ~= nil
	end
	return false
end

OnboardingConfig.ClientSignals = table.freeze({
	Walk = true,
	Sprint = true,
	Crouch = true,
	Prone = true,
	Flashlight = true,
	DrawMelee = true,
	DrawGun = true,
	Aim = true,
	Fire = true,
	Reload = true,
	Scan = true,
	Waypoint = true,
	InShelter = true,
	Loot = true,
}) :: { [string]: boolean }

return table.freeze(OnboardingConfig)
