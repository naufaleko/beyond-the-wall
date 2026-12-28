--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local UiPlatform = require(script.Parent:WaitForChild("UiPlatform"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type DevCategoryId = "Weapons" | "Items" | "Monsters" | "Time" | "Player"
type DevItemFilterId = "MedsGadgets" | "AmmoCredits" | "Materials"
type DevMonsterAiMode = "Hostile" | "PassivePatrol" | "FreezeStill"

type CommandEntry = {
	Category: DevCategoryId,
	ItemFilter: DevItemFilterId?,
	Title: string,
	Meta: string,
	BtnText: string,
	IsDanger: boolean,
	SearchText: string,
	Run: () -> (),
}

export type DevToolsConsoleClient = {
	SetOpen: (self: DevToolsConsoleClient, open: boolean) -> (),
	Toggle: (self: DevToolsConsoleClient) -> (),
	IsOpen: (self: DevToolsConsoleClient) -> boolean,
	BindRemotes: (self: DevToolsConsoleClient, remotes: SurvivalRemoteBundle) -> (),
	Destroy: (self: DevToolsConsoleClient) -> (),
}

local DevToolsConsoleClient = {}

function DevToolsConsoleClient.new(): DevToolsConsoleClient
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local panelSize = UiPlatform.Select(Vector2.new(440, 540), Vector2.new(340, 460))
	local panelW = panelSize.X
	local panelH = panelSize.Y

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShdFloatingDevConsole"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 85
	gui.IgnoreGuiInset = false
	gui.Enabled = false
	gui.Parent = playerGui
	local panel = Instance.new("Frame")
	panel.Name = "FloatingConsolePanel"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -18, 0.5, 0)
	panel.Size = UDim2.fromOffset(panelW, panelH)
	panel.BackgroundColor3 = Color3.fromRGB(9, 13, 20)
	panel.BackgroundTransparency = 0.06
	panel.BorderSizePixel = 0
	panel.Parent = gui
	ShdUiTheme.AddStroke(panel, ShdUiTheme.Colors.SignalOrange, 1.2, 0.25)

	-- Draggable Header
	local header = Instance.new("Frame")
	header.Name = "DragHeader"
	header.Size = UDim2.new(1, 0, 0, 44)
	header.BackgroundColor3 = Color3.fromRGB(15, 22, 33)
	header.BorderSizePixel = 0
	header.Parent = panel

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(12, 0)
	titleLbl.Size = UDim2.new(1, -64, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = ShdUiTheme.Fonts.Heavy
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	titleLbl.Text = "DEV CONSOLE [F8]"
	titleLbl.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, 0, 0, 0)
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.BackgroundColor3 = Color3.fromRGB(22, 30, 44)
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = ShdUiTheme.Fonts.Bold
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	closeBtn.Text = "X"
	closeBtn.Parent = header

	-- Search Bar
	local searchBox = Instance.new("TextBox")
	searchBox.Position = UDim2.fromOffset(10, 52)
	searchBox.Size = UDim2.new(1, -20, 0, 44)
	searchBox.BackgroundColor3 = Color3.fromRGB(6, 9, 14)
	searchBox.BorderSizePixel = 0
	searchBox.Font = ShdUiTheme.Fonts.Body
	searchBox.TextSize = 14
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.TextColor3 = ShdUiTheme.Colors.TextPrimary
	searchBox.PlaceholderColor3 = ShdUiTheme.Colors.TextSecondary
	searchBox.PlaceholderText = "Search weapon, item, monster, time..."
	searchBox.ClearTextOnFocus = false
	searchBox.Text = ""
	searchBox.Parent = panel
	ShdUiTheme.AddStroke(searchBox, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = searchBox

	-- Category Tabs (5 clean pills)
	local catBar = Instance.new("Frame")
	catBar.Position = UDim2.fromOffset(10, 104)
	catBar.Size = UDim2.new(1, -20, 0, 44)
	catBar.BackgroundTransparency = 1
	catBar.Parent = panel

	-- Context Sub-Bar (Items filter or Monster AI mode)
	local subBar = Instance.new("Frame")
	subBar.Position = UDim2.fromOffset(10, 154)
	subBar.Size = UDim2.new(1, -20, 0, 44)
	subBar.BackgroundTransparency = 1
	subBar.Visible = false
	subBar.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(10, 156)
	scroll.Size = UDim2.new(1, -20, 1, -166)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = ShdUiTheme.Colors.SignalOrange
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = panel

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	local remotesRef: SurvivalRemoteBundle? = nil
	local activeCat: DevCategoryId = "Weapons"
	local activeItemFilter: DevItemFilterId = "MedsGadgets"
	local activeAiMode: DevMonsterAiMode = "Hostile"
	local isOpen = false
	local destroyed = false
	local connections: { RBXScriptConnection } = {}

	local function sendDevAction(payload: { [string]: unknown })
		if remotesRef and remotesRef.DevToolsAction then
			remotesRef.DevToolsAction:FireServer(payload)
			return
		end
		local srFolder = ReplicatedStorage:FindFirstChild("SurvivalRemotes")
		local ev = if srFolder then srFolder:FindFirstChild("DevToolsAction") else nil
		if ev and ev:IsA("RemoteEvent") then
			ev:FireServer(payload)
		end
	end

	local commands: { CommandEntry } = {}
	local function addCmd(
		cat: DevCategoryId,
		itemFilter: DevItemFilterId?,
		title: string,
		meta: string,
		btnText: string,
		isDanger: boolean,
		runFn: () -> ()
	)
		table.insert(commands, {
			Category = cat,
			ItemFilter = itemFilter,
			Title = title,
			Meta = meta,
			BtnText = btnText,
			IsDanger = isDanger,
			SearchText = string.lower(title .. " " .. meta .. " " .. cat),
			Run = runFn,
		})
	end

	-- 1. Weapons
	addCmd("Weapons", nil, "Infinite Ammo", "No mag or reserve drain while ON", "TOGGLE INF", false, function()
		local cur = localPlayer:GetAttribute("DevInfiniteAmmo") == true
		sendDevAction({ Command = "ToggleInfiniteAmmo", Enabled = not cur })
	end)
	addCmd("Weapons", nil, "Unlock All Weapons (all)", "Every blade, special & firearm", "UNLOCK ALL", false, function()
		sendDevAction({ Command = "GiveWeapon", WeaponId = "ALL" })
	end)
	for _, w in BackpackConfig.Weapons do
		local wid = w.WeaponId
		addCmd("Weapons", nil, w.DisplayName, wid .. " // " .. tostring(w.SlotKind or "Weapon"), "GIVE", false, function()
			sendDevAction({ Command = "GiveWeapon", WeaponId = wid })
		end)
	end

	-- 2. Items: Meds & Gadgets
	addCmd("Items", "MedsGadgets", "Bandage (+3)", "Stops bleeding & minor heal", "+3 BANDAGE", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Med", ItemId = "Bandage", Amount = 3 })
	end)
	addCmd("Items", "MedsGadgets", "Splint (+2)", "Stabilizes broken limb", "+2 SPLINT", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Med", ItemId = "Splint", Amount = 2 })
	end)
	addCmd("Items", "MedsGadgets", "Field Medkit (+2)", "Heavy trauma heal", "+2 MEDKIT", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Med", ItemId = "FieldMedkit", Amount = 2 })
	end)
	addCmd("Items", "MedsGadgets", "Decoy Can (+3)", "Acoustic lure throwable", "+3 DECOY", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Gadget", ItemId = "DecoyCan", Amount = 3 })
	end)
	addCmd("Items", "MedsGadgets", "Acid Vial (+3)", "Armor tear & splash", "+3 ACID", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Gadget", ItemId = "AcidVial", Amount = 3 })
	end)
	addCmd("Items", "MedsGadgets", "Stormburst Bomb (+2)", "EMP blast, ragdoll throwable", "+2 EMP", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Gadget", ItemId = "ShockBomb", Amount = 2 })
	end)
	addCmd("Items", "MedsGadgets", "Improvised Suppressor (12)", "12 quiet shots", "EQUIP 12", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Gadget", ItemId = "ImprovisedSuppressor", Amount = 1 })
	end)

	-- 2b. Items: Ammo & Gold
	addCmd("Items", "AmmoCredits", "Light Ammo (+24)", "BlockPistol & BlockSMG", "+24 LIGHT", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Ammo", ItemId = "Light", Amount = 24 })
	end)
	addCmd("Items", "AmmoCredits", "Shotgun Shells (+12)", "BlockShotgun", "+12 SHELL", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Ammo", ItemId = "Shell", Amount = 12 })
	end)
	addCmd("Items", "AmmoCredits", "Heavy Ammo (+15)", "FrontierRifle", "+15 HEAVY", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Ammo", ItemId = "Heavy", Amount = 15 })
	end)
	addCmd("Items", "AmmoCredits", "Anti-Materiel .50 BMG (+10)", "HeavySniper", "+10 .50", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Ammo", ItemId = "AntiMateriel", Amount = 10 })
	end)
	addCmd("Items", "AmmoCredits", "Credits (+1000 G)", "Survival currency", "+1000 G", false, function()
		sendDevAction({ Command = "GiveItem", ItemKind = "Credits", ItemId = "Gold", Amount = 1000 })
	end)

	-- 2c. Items: City & Bio Drops (all 16 materials 1-by-1)
	for _, mat in BackpackConfig.Materials do
		local matId = mat.MaterialId
		local originTag = if mat.OriginKind == "City" then "City Salvage" else "Monster Drop"
		addCmd("Items", "Materials", mat.DisplayName, string.format("%s // %s T%d", matId, originTag, mat.Tier), "GIVE +5", false, function()
			sendDevAction({ Command = "GiveItem", ItemKind = "Material", ItemId = matId, Amount = 5 })
		end)
	end

	-- 3. Monsters
	addCmd("Monsters", nil, "Spawn StalkerHound (T1)", "14 studs ahead // uses selected AI", "SPAWN T1", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "StalkerHound", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn RukoLurker (T1)", "14 studs ahead // blind acoustic stalker", "SPAWN LURKER", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "RukoLurker", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn NocturnalAlphaHound", "14 studs ahead // night alpha variant", "SPAWN ALPHA", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "NocturnalAlphaHound", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn CiliwungCrawler (T2)", "16 studs ahead // river ambush", "SPAWN CRAWLER", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "CiliwungCrawler", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn WendigoWalker (T2)", "18 studs ahead // bipedal stalker", "SPAWN WENDIGO", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "WendigoWalker", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn ArmoredBehemoth (T2)", "18 studs ahead // uses selected AI", "SPAWN T2", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "ArmoredBehemoth", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn CinderGoliath (T3 Apex)", "24 studs ahead // Ring 3 volcanic boss", "SPAWN APEX", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "CinderGoliath", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Clear Dev Monsters", "Removes all dev-spawned monsters", "CLEAR ALL", true, function()
		sendDevAction({ Command = "ClearDevMonsters" })
	end)

	-- 4. World Time
	addCmd("Time", nil, "Set Time: DAY", "Bright daylight cycle", "SET DAY", false, function()
		sendDevAction({ Command = "SetWorldTime", Phase = "Day" })
	end)
	addCmd("Time", nil, "Set Time: DUSK", "Amber sunset transition", "SET DUSK", false, function()
		sendDevAction({ Command = "SetWorldTime", Phase = "Dusk" })
	end)
	addCmd("Time", nil, "Set Time: NIGHT", "Pitch-dark night & flashlights", "SET NIGHT", false, function()
		sendDevAction({ Command = "SetWorldTime", Phase = "Night" })
	end)
	addCmd("Time", nil, "Freeze / Resume Time", "Locks or unlocks day/night cycle", "TOGGLE FREEZE", false, function()
		local currentlyFrozen = Workspace:GetAttribute("SurvivalTimeFrozen") == true
		sendDevAction({ Command = "SetTimeFrozen", Frozen = not currentlyFrozen })
	end)

	-- 5. Player
	addCmd("Player", nil, "Full Heal & 15 Limbs", "100% Vitality, Stamina & limbs", "HEAL FULL", false, function()
		sendDevAction({ Command = "PlayerAction", Action = "FullHeal" })
	end)
	addCmd("Player", nil, "Recover Ragdoll / Downed", "Forces ActiveWalk & +35 HP", "RECOVER", false, function()
		sendDevAction({ Command = "PlayerAction", Action = "Recover" })
	end)
	addCmd("Player", nil, "Add +250 Breaker & Scout XP", "Test Level Up & Stat Points", "+250 XP", false, function()
		sendDevAction({ Command = "PlayerAction", Action = "LevelUp" })
	end)
	addCmd("Player", nil, "Test Arm Injury (-35 HP)", "Hits RightLowerArm for triage", "INJURE ARM", true, function()
		sendDevAction({ Command = "PlayerAction", Action = "TestArmInjury" })
	end)
	addCmd("Player", nil, "Force Save Profile", "Commits DataStore snapshot", "SAVE", false, function()
		sendDevAction({ Command = "PlayerAction", Action = "ForceSaveProfile" })
	end)
	addCmd("Player", nil, "Wipe Profile (Reset)", "Resets level, gear & stash", "WIPE", true, function()
		sendDevAction({ Command = "PlayerAction", Action = "WipeProfile" })
	end)

	local catBtns: { [DevCategoryId]: TextButton } = {}
	local catDefs: { { Id: DevCategoryId, Label: string } } = {
		{ Id = "Weapons", Label = "WEAP" },
		{ Id = "Items", Label = "ITEM" },
		{ Id = "Monsters", Label = "MOB" },
		{ Id = "Time", Label = "TIME" },
		{ Id = "Player", Label = "PLR" },
	}

	local function rebuildSubBar()
		for _, child in subBar:GetChildren() do
			child:Destroy()
		end
		local query = string.gsub(searchBox.Text, "^%s*(.-)%s*$", "%1")
		if query ~= "" then
			subBar.Visible = false
			scroll.Position = UDim2.fromOffset(10, 156)
			scroll.Size = UDim2.new(1, -20, 1, -166)
			return
		end

		if activeCat == "Items" then
			subBar.Visible = true
			scroll.Position = UDim2.fromOffset(10, 206)
			scroll.Size = UDim2.new(1, -20, 1, -216)
			local filters: { { Id: DevItemFilterId, Label: string } } = {
				{ Id = "MedsGadgets", Label = "Meds/Gadget" },
				{ Id = "AmmoCredits", Label = "Ammo/Gold" },
				{ Id = "Materials", Label = "Drops (16)" },
			}
			for i, f in filters do
				local b = Instance.new("TextButton")
				b.Position = UDim2.new((i - 1) / 3, if i == 1 then 0 else 3, 0, 0)
				b.Size = UDim2.new(1 / 3, if i == 1 then -2 else -3, 0, 44)
				b.BackgroundColor3 = if activeItemFilter == f.Id then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
				b.BorderSizePixel = 0
				b.Font = ShdUiTheme.Fonts.Bold
				b.TextSize = 12
				b.TextColor3 = if activeItemFilter == f.Id then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
				b.Text = f.Label
				b.Parent = subBar
				ShdUiTheme.AddStroke(b, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
				b.Activated:Connect(function()
					activeItemFilter = f.Id
					rebuildSubBar()
				end)
			end
		elseif activeCat == "Monsters" then
			subBar.Visible = true
			scroll.Position = UDim2.fromOffset(10, 206)
			scroll.Size = UDim2.new(1, -20, 1, -216)
			local modes: { { Mode: DevMonsterAiMode, Label: string } } = {
				{ Mode = "Hostile", Label = "AI: Hostile" },
				{ Mode = "PassivePatrol", Label = "AI: Patrol" },
				{ Mode = "FreezeStill", Label = "AI: Still" },
			}
			for i, m in modes do
				local b = Instance.new("TextButton")
				b.Position = UDim2.new((i - 1) / 3, if i == 1 then 0 else 3, 0, 0)
				b.Size = UDim2.new(1 / 3, if i == 1 then -2 else -3, 0, 44)
				b.BackgroundColor3 = if activeAiMode == m.Mode then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
				b.BorderSizePixel = 0
				b.Font = ShdUiTheme.Fonts.Bold
				b.TextSize = 12
				b.TextColor3 = if activeAiMode == m.Mode then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
				b.Text = m.Label
				b.Parent = subBar
				ShdUiTheme.AddStroke(b, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
				b.Activated:Connect(function()
					activeAiMode = m.Mode
					rebuildSubBar()
				end)
			end
		else
			subBar.Visible = false
			scroll.Position = UDim2.fromOffset(10, 156)
			scroll.Size = UDim2.new(1, -20, 1, -166)
		end

		for _, child in scroll:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end

		local lq = string.lower(query)
		local order = 0
		for _, cmd in commands do
			local matches = false
			if lq ~= "" then
				matches = string.find(cmd.SearchText, lq, 1, true) ~= nil
			elseif cmd.Category == activeCat then
				if activeCat == "Items" then
					matches = (cmd.ItemFilter == activeItemFilter)
				else
					matches = true
				end
			end

			if matches then
				order += 1
				local row = Instance.new("Frame")
				row.LayoutOrder = order
				row.Size = UDim2.new(1, -6, 0, 52)
				row.BackgroundColor3 = Color3.fromRGB(14, 21, 31)
				row.BorderSizePixel = 0
				row.Parent = scroll
				ShdUiTheme.AddStroke(row, ShdUiTheme.Colors.HairlineBright, 1, 0.45)

				local tLbl = Instance.new("TextLabel")
				tLbl.Position = UDim2.fromOffset(10, 5)
				tLbl.Size = UDim2.new(1, -124, 0, 22)
				tLbl.BackgroundTransparency = 1
				tLbl.Font = ShdUiTheme.Fonts.Bold
				tLbl.TextSize = 14
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
				tLbl.Text = cmd.Title
				tLbl.Parent = row

				local mLbl = Instance.new("TextLabel")
				mLbl.Position = UDim2.fromOffset(10, 27)
				mLbl.Size = UDim2.new(1, -124, 0, 18)
				mLbl.BackgroundTransparency = 1
				mLbl.Font = ShdUiTheme.Fonts.Mono
				mLbl.TextSize = 11
				mLbl.TextXAlignment = Enum.TextXAlignment.Left
				mLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
				mLbl.Text = cmd.Meta
				mLbl.Parent = row

				local actBtn = Instance.new("TextButton")
				actBtn.AnchorPoint = Vector2.new(1, 0.5)
				actBtn.Position = UDim2.new(1, -6, 0.5, 0)
				actBtn.Size = UDim2.fromOffset(108, 44)
				actBtn.BackgroundColor3 = if cmd.IsDanger then Color3.fromRGB(127, 29, 29) else Color3.fromRGB(24, 34, 48)
				actBtn.BorderSizePixel = 0
				actBtn.Font = ShdUiTheme.Fonts.Bold
				actBtn.TextSize = 12
				actBtn.TextColor3 = if cmd.IsDanger then Color3.fromRGB(254, 202, 202) else ShdUiTheme.Colors.SignalOrange
				actBtn.Text = if cmd.Title == "Infinite Ammo"
					then (if localPlayer:GetAttribute("DevInfiniteAmmo") == true then "INF: ON" else "INF: OFF")
					else cmd.BtnText
				actBtn.BackgroundColor3 = if cmd.Title == "Infinite Ammo" and localPlayer:GetAttribute("DevInfiniteAmmo") == true
					then Color3.fromRGB(16, 68, 44)
					elseif cmd.IsDanger then Color3.fromRGB(127, 29, 29)
					else Color3.fromRGB(24, 34, 48)
				actBtn.Parent = row
				ShdUiTheme.AddStroke(actBtn, if cmd.IsDanger then Color3.fromRGB(239, 68, 68) else ShdUiTheme.Colors.SignalOrange, 1, 0.35)
				actBtn.Activated:Connect(cmd.Run)
			end
		end
	end

	local function refreshCategoryPills()
		for _, def in catDefs do
			local b = catBtns[def.Id]
			if b then
				local active = (activeCat == def.Id)
				b.BackgroundColor3 = if active then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
				b.TextColor3 = if active then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
			end
		end
		rebuildSubBar()
	end

	for i, def in catDefs do
		local b = Instance.new("TextButton")
		b.Position = UDim2.new((i - 1) / 5, if i == 1 then 0 else 3, 0, 0)
		b.Size = UDim2.new(1 / 5, if i == 1 then -2 else -3, 0, 44)
		b.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
		b.BorderSizePixel = 0
		b.Font = ShdUiTheme.Fonts.Bold
		b.TextSize = 12
		b.Text = def.Label
		b.Parent = catBar
		ShdUiTheme.AddStroke(b, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		catBtns[def.Id] = b
		b.Activated:Connect(function()
			activeCat = def.Id
			searchBox.Text = ""
			refreshCategoryPills()
		end)
	end

	-- Simple header drag support on desktop
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = panel.Position
	table.insert(
		connections,
		header.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = Vector2.new(input.Position.X, input.Position.Y)
				startPos = panel.Position
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
				panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	)

	table.insert(connections, searchBox:GetPropertyChangedSignal("Text"):Connect(rebuildSubBar))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("DevInfiniteAmmo"):Connect(rebuildSubBar))

	local self = {} :: DevToolsConsoleClient

	function self:SetOpen(open: boolean)
		if destroyed then
			return
		end
		isOpen = open
		gui.Enabled = open
		if open then
			refreshCategoryPills()
		end
	end

	function self:Toggle()
		self:SetOpen(not isOpen)
	end

	function self:IsOpen(): boolean
		return isOpen
	end

	function self:BindRemotes(remotes: SurvivalRemoteBundle)
		remotesRef = remotes
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		gui:Destroy()
	end

	closeBtn.Activated:Connect(function()
		self:SetOpen(false)
	end)

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if input.KeyCode == Enum.KeyCode.F8 then
				self:Toggle()
			end
		end)
	)

	refreshCategoryPills()
	return self
end

return DevToolsConsoleClient
