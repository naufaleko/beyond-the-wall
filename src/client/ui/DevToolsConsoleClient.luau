--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local DevAccessConfig = require(SurvivalShared:WaitForChild("DevAccessConfig"))
local MissionConfig = require(SurvivalShared:WaitForChild("MissionConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ShdUiTheme = require(script.Parent:WaitForChild("ShdUiTheme"))
local ShdIcons = require(script.Parent:WaitForChild("ShdIcons"))
local UiPlatform = require(script.Parent:WaitForChild("UiPlatform"))

type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle
type DevCategoryId = "Weapons" | "Items" | "Monsters" | "Time" | "Player" | "Vehicles" | "Map" | "Sys"
type DevItemFilterId = "MedsGadgets" | "AmmoCredits" | "Materials"
type DevMonsterAiMode = "Hostile" | "PassivePatrol" | "FreezeStill"

type CommandEntry = {
	Category: DevCategoryId,
	ItemFilter: DevItemFilterId?,
	MapRing: number?,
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
	panel.BackgroundColor3 = Color3.fromRGB(13, 14, 16)
	panel.BackgroundTransparency = 0.06
	panel.BorderSizePixel = 0
	panel.Parent = gui
	ShdUiTheme.AddStroke(panel, ShdUiTheme.Colors.SignalOrange, 1.2, 0.25)

	-- Draggable Header
	local header = Instance.new("Frame")
	header.Name = "DragHeader"
	header.Size = UDim2.new(1, 0, 0, 44)
	header.BackgroundColor3 = Color3.fromRGB(21, 22, 24)
	header.BorderSizePixel = 0
	header.Parent = panel

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(12, 0)
	titleLbl.Size = UDim2.new(1, -64, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = ShdUiTheme.Fonts.Heavy
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	titleLbl.Text = "DEV CONSOLE [F8]"
	titleLbl.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, 0, 0, 0)
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.BackgroundColor3 = Color3.fromRGB(29, 30, 32)
	closeBtn.BorderSizePixel = 0
	closeBtn.FontFace = ShdUiTheme.Fonts.Bold
	closeBtn.TextSize = 14
	closeBtn.Text = ""
	closeBtn.Parent = header
	ShdIcons.Create(closeBtn, "Close", 16, ShdUiTheme.Colors.TextPrimary, 3)

	-- Search Bar
	local searchBox = Instance.new("TextBox")
	searchBox.Position = UDim2.fromOffset(10, 52)
	searchBox.Size = UDim2.new(1, -20, 0, 44)
	searchBox.BackgroundColor3 = Color3.fromRGB(9, 10, 12)
	searchBox.BorderSizePixel = 0
	searchBox.FontFace = ShdUiTheme.Fonts.Body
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
	local selectedTargetUserId: number = localPlayer.UserId
	local sysGoldText = "1000"
	local sysItemKind: "Med" | "Gadget" | "Ammo" | "Weapon" | "Material" = "Med"
	local sysItemIdText = "Bandage"
	local sysItemAmtText = "5"
	local isFlying = false
	local lastSpaceTapAt = 0.0
	local flightAtt: Attachment? = nil
	local flightLinVel: LinearVelocity? = nil
	local flightAlignOri: AlignOrientation? = nil
	local flightHeartbeat: RBXScriptConnection? = nil
	local isOpen = false
	local destroyed = false
	local connections: { RBXScriptConnection } = {}

	local function stopFlight()
		isFlying = false
		if flightHeartbeat then
			flightHeartbeat:Disconnect()
			flightHeartbeat = nil
		end
		if flightLinVel then
			flightLinVel:Destroy()
			flightLinVel = nil
		end
		if flightAlignOri then
			flightAlignOri:Destroy()
			flightAlignOri = nil
		end
		if flightAtt then
			flightAtt:Destroy()
			flightAtt = nil
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum and hum.Health > 0 then
			hum.PlatformStand = false
		end
	end

	local function startFlight()
		if localPlayer:GetAttribute("DevFlightEnabled") ~= true then
			return
		end
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not char or not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 or hum.SeatPart ~= nil then
			return
		end
		stopFlight()
		isFlying = true
		hum.PlatformStand = true

		local att = Instance.new("Attachment")
		att.Name = "DevFlightAtt"
		att.Parent = hrp
		flightAtt = att

		local lv = Instance.new("LinearVelocity")
		lv.Name = "DevFlightVel"
		lv.Attachment0 = att
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
		lv.MaxForce = math.huge
		lv.VectorVelocity = Vector3.zero
		lv.Parent = hrp
		flightLinVel = lv

		local ao = Instance.new("AlignOrientation")
		ao.Name = "DevFlightOri"
		ao.Attachment0 = att
		ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.MaxTorque = 1e6
		ao.Responsiveness = 18
		ao.CFrame = hrp.CFrame
		ao.Parent = hrp
		flightAlignOri = ao

		flightHeartbeat = RunService.Heartbeat:Connect(function()
			if not isFlying or destroyed or localPlayer:GetAttribute("DevFlightEnabled") ~= true then
				stopFlight()
				return
			end
			local cNow = localPlayer.Character
			local hNow = if cNow then cNow:FindFirstChildOfClass("Humanoid") else nil
			local rNow = if cNow then cNow:FindFirstChild("HumanoidRootPart") else nil
			if not cNow or not hNow or hNow.Health <= 0 or hNow.SeatPart ~= nil or not rNow or not rNow:IsA("BasePart") then
				stopFlight()
				return
			end
			local cam = Workspace.CurrentCamera
			local look = if cam then cam.CFrame.LookVector else rNow.CFrame.LookVector
			local right = if cam then cam.CFrame.RightVector else rNow.CFrame.RightVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			if flatLook.Magnitude < 0.01 then
				flatLook = Vector3.new(0, 0, -1)
			else
				flatLook = flatLook.Unit
			end
			local flatRight = Vector3.new(right.X, 0, right.Z)
			if flatRight.Magnitude < 0.01 then
				flatRight = Vector3.new(1, 0, 0)
			else
				flatRight = flatRight.Unit
			end

			local moveDir = Vector3.zero
			local typing = UserInputService:GetFocusedTextBox() ~= nil
			if not typing then
				if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += flatLook end
				if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= flatLook end
				if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += flatRight end
				if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= flatRight end
			end
			local horizSpeed = if (not typing and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)))
				then 110.0
				else 52.0
			local vertSpeed = 0.0
			if not typing then
				if UserInputService:IsKeyDown(Enum.KeyCode.Space) then vertSpeed += 38.0 end
				if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.C) then vertSpeed -= 38.0 end
			end
			local horizVel = if moveDir.Magnitude > 0.05 then moveDir.Unit * horizSpeed else Vector3.zero
			if flightLinVel then
				flightLinVel.VectorVelocity = horizVel + Vector3.new(0, vertSpeed, 0)
			end
			if flightAlignOri then
				flightAlignOri.CFrame = CFrame.lookAt(rNow.Position, rNow.Position + flatLook)
			end
		end)
	end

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
		runFn: () -> (),
		mapRing: number?
	)
		table.insert(commands, {
			Category = cat,
			ItemFilter = itemFilter,
			MapRing = mapRing,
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
		addCmd("Weapons", nil, w.DisplayName, wid .. " - " .. tostring(w.SlotKind or "Weapon"), "GIVE", false, function()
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
		addCmd("Items", "Materials", mat.DisplayName, string.format("%s - %s T%d", matId, originTag, mat.Tier), "GIVE +5", false, function()
			sendDevAction({ Command = "GiveItem", ItemKind = "Material", ItemId = matId, Amount = 5 })
		end)
	end

	-- 3. Monsters
	addCmd("Monsters", nil, "Spawn StalkerHound (T1)", "14 studs ahead - uses selected AI", "SPAWN T1", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "StalkerHound", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn RukoLurker (T1)", "14 studs ahead - blind acoustic stalker", "SPAWN LURKER", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "RukoLurker", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn NocturnalAlphaHound", "14 studs ahead - night alpha variant", "SPAWN ALPHA", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "NocturnalAlphaHound", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn CiliwungCrawler (T2)", "16 studs ahead - river ambush", "SPAWN CRAWLER", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "CiliwungCrawler", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn WendigoWalker (T2)", "18 studs ahead - bipedal stalker", "SPAWN WENDIGO", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "WendigoWalker", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn ArmoredBehemoth (T2)", "18 studs ahead - uses selected AI", "SPAWN T2", false, function()
		sendDevAction({ Command = "SpawnMonster", SpeciesId = "ArmoredBehemoth", AiMode = activeAiMode })
	end)
	addCmd("Monsters", nil, "Spawn CinderGoliath (T3 Apex)", "24 studs ahead - Ring 3 volcanic boss", "SPAWN APEX", false, function()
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
	addCmd("Player", nil, "Creative Mode", "No damage, no monster aggro, flight", "CREATIVE", false, function()
		local cur = localPlayer:GetAttribute(DevAccessConfig.CreativeModeAttribute) == true
		sendDevAction({ Command = "PlayerAction", Action = "ToggleCreative", Enabled = not cur })
	end)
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

	-- 6. Vehicles (Dev-only)
	addCmd("Vehicles", nil, "Spawn Pickup 4x4 (Solo)", "Dev-only offroad Hilux 4x4 without trailer", "SPAWN SOLO", false, function()
		sendDevAction({ Command = "SpawnDevVehicle", WithTrailer = false })
	end)
	addCmd("Vehicles", nil, "Spawn Pickup 4x4 + Loot Trailer", "Offroad Hilux 4x4 + detachable cargo trailer ([E] at hitch)", "SPAWN + TRL", false, function()
		sendDevAction({ Command = "SpawnDevVehicle", WithTrailer = true })
	end)
	addCmd("Vehicles", nil, "Despawn Dev Vehicle + Trailer", "Removes Pickup 4x4 and returns trailer loot to bag", "DESPAWN", true, function()
		sendDevAction({ Command = "DespawnDevVehicle" })
	end)

	-- 7. Map Stage Unlocks (Rings 1-3)
	addCmd("Map", nil, "Ring 1: Perimeter", "Unlocks M1 + Ring 1 POIs on tactical map", "UNLOCK R1", false, function()
		sendDevAction({ Command = "SetUnlockedMapRing", Ring = 1 })
	end, 1)
	addCmd("Map", nil, "Ring 2: Lawless Frontier", "Unlocks M1-M2 + Ring 2 villages & camp", "UNLOCK R2", false, function()
		sendDevAction({ Command = "SetUnlockedMapRing", Ring = 2 })
	end, 2)
	addCmd("Map", nil, "Ring 3: Ground Zero", "Unlocks M1-M3 + Ring 3 boss zone", "UNLOCK R3", false, function()
		sendDevAction({ Command = "SetUnlockedMapRing", Ring = 3 })
	end, 3)
	addCmd("Map", nil, "Reset Map Locks", "Re-locks Rings 1-3 (Safe Shelter only)", "LOCK ALL", true, function()
		sendDevAction({ Command = "SetUnlockedMapRing", Ring = 0 })
	end, 0)

	local catBtns: { [DevCategoryId]: TextButton } = {}
	local catDefs: { { Id: DevCategoryId, Label: string } } = {
		{ Id = "Weapons", Label = "WEAP" },
		{ Id = "Items", Label = "ITEM" },
		{ Id = "Monsters", Label = "MOB" },
		{ Id = "Time", Label = "TIME" },
		{ Id = "Player", Label = "PLR" },
		{ Id = "Vehicles", Label = "VEH" },
		{ Id = "Map", Label = "MAP" },
		{ Id = "Sys", Label = "SYS" },
	}

	local function makeSysLabel(parent: Instance, text: string, y: number, color: Color3?): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, y)
		lbl.Size = UDim2.new(1, -20, 0, 18)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = ShdUiTheme.Fonts.Mono
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = color or ShdUiTheme.Colors.TextSecondary
		lbl.Text = text
		lbl.Parent = parent
		return lbl
	end

	local function makeSysButton(parent: Instance, text: string, pos: UDim2, size: UDim2, primary: boolean, danger: boolean, onClick: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Position = pos
		b.Size = size
		b.BorderSizePixel = 0
		b.FontFace = ShdUiTheme.Fonts.Bold
		b.TextSize = 13
		b.Text = text
		b.BackgroundColor3 = if primary
			then ShdUiTheme.Colors.SignalOrange
			elseif danger then Color3.fromRGB(127, 29, 29)
			else Color3.fromRGB(33, 34, 36)
		b.TextColor3 = if primary
			then ShdUiTheme.Colors.OrangeInk
			elseif danger then Color3.fromRGB(254, 202, 202)
			else ShdUiTheme.Colors.TextPrimary
		b.Parent = parent
		ShdUiTheme.AddStroke(
			b,
			if danger then Color3.fromRGB(239, 68, 68) else ShdUiTheme.Colors.SignalOrange,
			1,
			0.35
		)
		b.Activated:Connect(onClick)
		return b
	end

	local function makeSysCard(order: number, height: number): Frame
		local card = Instance.new("Frame")
		card.LayoutOrder = order
		card.Size = UDim2.new(1, -6, 0, height)
		card.BackgroundColor3 = Color3.fromRGB(20, 21, 23)
		card.BorderSizePixel = 0
		card.Parent = scroll
		ShdUiTheme.AddStroke(card, ShdUiTheme.Colors.HairlineBright, 1, 0.45)
		return card
	end

	local SYS_QUICK_ITEMS: { [string]: { string } } = {
		Med = { "Bandage", "Splint", "FieldMedkit" },
		Gadget = { "DecoyCan", "AcidVial", "ShockBomb", "ImprovisedSuppressor" },
		Ammo = { "Light", "Shell", "Heavy", "AntiMateriel" },
		Weapon = { "ALL", "ScrapCleaverBlade", "BlockSMG", "BlockShotgun", "FrontierRifle", "HeavySniper" },
		Material = { "ScrapReceiver_T1", "TemperedSpring_T1", "SalvagedPowder_T1", "HoundChitinPlate_T1", "AcidGland_T1", "StalkerCore_T1" },
	}

	local rebuildSysPanel: () -> ()
	rebuildSysPanel = function()
		for _, child in scroll:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end

		-- Ensure selected target is still in server
		if not Players:GetPlayerByUserId(selectedTargetUserId) then
			selectedTargetUserId = localPlayer.UserId
		end

		-- 1. Flight Mode Card (Double-Space Minecraft-style)
		local flightOn = localPlayer:GetAttribute("DevFlightEnabled") == true
		local flightCard = makeSysCard(1, 98)
		local flightStateTxt = if isFlying then "FLYING" elseif flightOn then "READY (DOUBLE SPACE)" else "OFF"
		makeSysLabel(flightCard, "FLIGHT MODE - " .. flightStateTxt, 8, if flightOn then Color3.fromRGB(167, 243, 208) else ShdUiTheme.Colors.TextSecondary)
		local flDesc = Instance.new("TextLabel")
		flDesc.Position = UDim2.fromOffset(10, 26)
		flDesc.Size = UDim2.new(1, -20, 0, 18)
		flDesc.BackgroundTransparency = 1
		flDesc.FontFace = ShdUiTheme.Fonts.Body
		flDesc.TextSize = 13
		flDesc.TextXAlignment = Enum.TextXAlignment.Left
		flDesc.TextColor3 = ShdUiTheme.Colors.TextMuted
		flDesc.Text = "Double-tap [Space] to fly/land. [Ctrl] down, [Shift] boost."
		flDesc.Parent = flightCard
		local flBtn = makeSysButton(
			flightCard,
			if flightOn then "DISABLE FLIGHT" else "ENABLE FLIGHT",
			UDim2.fromOffset(10, 48),
			UDim2.new(1, -20, 0, 44),
			not flightOn,
			flightOn,
			function()
				sendDevAction({ Command = "SysAction", Action = "SetFlight", Enabled = not flightOn })
			end
		)
		flBtn.TextSize = 14

		-- 2. Target Player Picker
		local allPlayers = Players:GetPlayers()
		local rows = math.max(1, math.ceil(#allPlayers / 2))
		local pCard = makeSysCard(2, 32 + rows * 48 + 4)
		makeSysLabel(pCard, "TARGET PLAYER (" .. tostring(#allPlayers) .. " ONLINE)", 8)
		for idx, plr in allPlayers do
			local col = (idx - 1) % 2
			local r = math.floor((idx - 1) / 2)
			local isSel = (plr.UserId == selectedTargetUserId)
			local isAdm = plr:GetAttribute("DevIsAdmin") == true
			local label = plr.DisplayName .. (if isAdm then " [ADM]" else "")
			local b = makeSysButton(
				pCard,
				label,
				UDim2.new(col * 0.5, if col == 0 then 10 else 4, 0, 28 + r * 48),
				UDim2.new(0.5, -14, 0, 44),
				isSel,
				false,
				function()
					selectedTargetUserId = plr.UserId
					rebuildSysPanel()
				end
			)
			b.TextTruncate = Enum.TextTruncate.AtEnd
		end

		local targetPlr = Players:GetPlayerByUserId(selectedTargetUserId) or localPlayer

		-- 3. In-Game Admin Access
		local admCard = makeSysCard(3, 82)
		makeSysLabel(admCard, "ADMIN ACCESS FOR " .. string.upper(targetPlr.DisplayName), 8)
		makeSysButton(admCard, "MAKE ADMIN", UDim2.fromOffset(10, 30), UDim2.new(0.5, -14, 0, 44), true, false, function()
			sendDevAction({ Command = "SysAction", Action = "GrantAdmin", TargetUserId = selectedTargetUserId })
		end)
		makeSysButton(admCard, "REVOKE ADMIN", UDim2.new(0.5, 4, 0, 30), UDim2.new(0.5, -14, 0, 44), false, true, function()
			sendDevAction({ Command = "SysAction", Action = "RevokeAdmin", TargetUserId = selectedTargetUserId })
		end)

		-- 4. Give Gold
		local goldCard = makeSysCard(4, 134)
		makeSysLabel(goldCard, "SEND GOLD TO " .. string.upper(targetPlr.DisplayName), 8)
		local goldBox = Instance.new("TextBox")
		goldBox.Position = UDim2.fromOffset(10, 30)
		goldBox.Size = UDim2.new(1, -138, 0, 44)
		goldBox.BackgroundColor3 = Color3.fromRGB(9, 10, 12)
		goldBox.BorderSizePixel = 0
		goldBox.FontFace = ShdUiTheme.Fonts.Mono
		goldBox.TextSize = 14
		goldBox.TextColor3 = ShdUiTheme.Colors.TextPrimary
		goldBox.ClearTextOnFocus = false
		goldBox.Text = sysGoldText
		goldBox.Parent = goldCard
		ShdUiTheme.AddStroke(goldBox, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		goldBox:GetPropertyChangedSignal("Text"):Connect(function()
			sysGoldText = goldBox.Text
		end)
		makeSysButton(goldCard, "SEND GOLD", UDim2.new(1, -120, 0, 30), UDim2.fromOffset(110, 44), true, false, function()
			local amt = tonumber(goldBox.Text) or 0
			if amt > 0 then
				sendDevAction({ Command = "SysAction", Action = "GiveGold", TargetUserId = selectedTargetUserId, Amount = math.floor(amt) })
			end
		end)
		makeSysButton(goldCard, "+500 G", UDim2.fromOffset(10, 82), UDim2.new(0.5, -14, 0, 44), false, false, function()
			sendDevAction({ Command = "SysAction", Action = "GiveGold", TargetUserId = selectedTargetUserId, Amount = 500 })
		end)
		makeSysButton(goldCard, "+5,000 G", UDim2.new(0.5, 4, 0, 82), UDim2.new(0.5, -14, 0, 44), false, false, function()
			sendDevAction({ Command = "SysAction", Action = "GiveGold", TargetUserId = selectedTargetUserId, Amount = 5000 })
		end)

		-- 5. Give Item
		local quickList = SYS_QUICK_ITEMS[sysItemKind] or {}
		local qRows = math.max(1, math.ceil(#quickList / 2))
		local itemCard = makeSysCard(5, 186 + qRows * 48)
		makeSysLabel(itemCard, "GIVE ITEM TO " .. string.upper(targetPlr.DisplayName), 8)
		local kinds: { "Med" | "Gadget" | "Ammo" | "Weapon" | "Material" } = { "Med", "Gadget", "Ammo", "Weapon", "Material" }
		for i, k in kinds do
			makeSysButton(
				itemCard,
				if k == "Material" then "Mat" elseif k == "Weapon" then "Weap" else k,
				UDim2.new((i - 1) / #kinds, if i == 1 then 10 else 2, 0, 30),
				UDim2.new(1 / #kinds, if i == 1 or i == #kinds then -12 else -4, 0, 44),
				sysItemKind == k,
				false,
				function()
					sysItemKind = k
					local defaults = SYS_QUICK_ITEMS[k]
					if defaults and defaults[1] then
						sysItemIdText = defaults[1]
					end
					rebuildSysPanel()
				end
			).TextSize = 12
		end
		local itemIdBox = Instance.new("TextBox")
		itemIdBox.Position = UDim2.fromOffset(10, 82)
		itemIdBox.Size = UDim2.new(1, -94, 0, 44)
		itemIdBox.BackgroundColor3 = Color3.fromRGB(9, 10, 12)
		itemIdBox.BorderSizePixel = 0
		itemIdBox.FontFace = ShdUiTheme.Fonts.Mono
		itemIdBox.TextSize = 14
		itemIdBox.TextColor3 = ShdUiTheme.Colors.TextPrimary
		itemIdBox.ClearTextOnFocus = false
		itemIdBox.Text = sysItemIdText
		itemIdBox.Parent = itemCard
		ShdUiTheme.AddStroke(itemIdBox, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		itemIdBox:GetPropertyChangedSignal("Text"):Connect(function()
			sysItemIdText = itemIdBox.Text
		end)
		local amtBox = Instance.new("TextBox")
		amtBox.Position = UDim2.new(1, -76, 0, 82)
		amtBox.Size = UDim2.fromOffset(66, 44)
		amtBox.BackgroundColor3 = Color3.fromRGB(9, 10, 12)
		amtBox.BorderSizePixel = 0
		amtBox.FontFace = ShdUiTheme.Fonts.Mono
		amtBox.TextSize = 14
		amtBox.TextColor3 = ShdUiTheme.Colors.TextPrimary
		amtBox.ClearTextOnFocus = false
		amtBox.Text = sysItemAmtText
		amtBox.Parent = itemCard
		ShdUiTheme.AddStroke(amtBox, ShdUiTheme.Colors.HairlineBright, 1, 0.35)
		amtBox:GetPropertyChangedSignal("Text"):Connect(function()
			sysItemAmtText = amtBox.Text
		end)
		makeSysButton(itemCard, "GIVE ITEM", UDim2.fromOffset(10, 134), UDim2.new(1, -20, 0, 44), true, false, function()
			local amt = math.max(1, math.floor(tonumber(amtBox.Text) or 1))
			local idTrim = string.gsub(itemIdBox.Text, "^%s*(.-)%s*$", "%1")
			if idTrim ~= "" then
				sendDevAction({
					Command = "SysAction",
					Action = "GiveItem",
					TargetUserId = selectedTargetUserId,
					ItemKind = sysItemKind,
					ItemId = idTrim,
					Amount = amt,
				})
			end
		end)
		for qi, qId in quickList do
			local qc = (qi - 1) % 2
			local qr = math.floor((qi - 1) / 2)
			local qb = makeSysButton(
				itemCard,
				qId,
				UDim2.new(qc * 0.5, if qc == 0 then 10 else 4, 0, 184 + qr * 48),
				UDim2.new(0.5, -14, 0, 44),
				sysItemIdText == qId,
				false,
				function()
					sysItemIdText = qId
					itemIdBox.Text = qId
					rebuildSysPanel()
				end
			)
			qb.TextSize = 12
			qb.TextTruncate = Enum.TextTruncate.AtEnd
		end
	end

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

		if query == "" and activeCat == "Sys" then
			subBar.Visible = false
			scroll.Position = UDim2.fromOffset(10, 156)
			scroll.Size = UDim2.new(1, -20, 1, -166)
			rebuildSysPanel()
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
				b.FontFace = ShdUiTheme.Fonts.Bold
				b.TextSize = 13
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
				b.FontFace = ShdUiTheme.Fonts.Bold
				b.TextSize = 13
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
				if query == "" and activeCat == "Sys" then
			subBar.Visible = false
			scroll.Position = UDim2.fromOffset(10, 156)
			scroll.Size = UDim2.new(1, -20, 1, -166)
			rebuildSysPanel()
			return
		end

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
				row.BackgroundColor3 = Color3.fromRGB(20, 21, 23)
				row.BorderSizePixel = 0
				row.Parent = scroll
				ShdUiTheme.AddStroke(row, ShdUiTheme.Colors.HairlineBright, 1, 0.45)

				local tLbl = Instance.new("TextLabel")
				tLbl.Position = UDim2.fromOffset(10, 5)
				tLbl.Size = UDim2.new(1, -124, 0, 22)
				tLbl.BackgroundTransparency = 1
				tLbl.FontFace = ShdUiTheme.Fonts.Bold
				tLbl.TextSize = 14
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
				tLbl.Text = cmd.Title
				tLbl.Parent = row

				local mLbl = Instance.new("TextLabel")
				mLbl.Position = UDim2.fromOffset(10, 27)
				mLbl.Size = UDim2.new(1, -124, 0, 18)
				mLbl.BackgroundTransparency = 1
				mLbl.FontFace = ShdUiTheme.Fonts.Mono
				mLbl.TextSize = 12
				mLbl.TextXAlignment = Enum.TextXAlignment.Left
				mLbl.TextColor3 = ShdUiTheme.Colors.TextSecondary
				mLbl.Text = cmd.Meta
				mLbl.Parent = row

				local unlockedRingsRaw = localPlayer:GetAttribute(MissionConfig.UnlockedRingsAttribute)
				local unlockedRings = if typeof(unlockedRingsRaw) == "number" then unlockedRingsRaw else 0
				local toggleAttr = if cmd.Title == "Infinite Ammo"
					then "DevInfiniteAmmo"
					elseif cmd.Title == "Creative Mode" then DevAccessConfig.CreativeModeAttribute
					else nil
				local isToggleOn = toggleAttr ~= nil and localPlayer:GetAttribute(toggleAttr) == true
				local isMapUnlocked = cmd.MapRing ~= nil and cmd.MapRing > 0 and unlockedRings >= cmd.MapRing
				local actBtn = Instance.new("TextButton")
				actBtn.AnchorPoint = Vector2.new(1, 0.5)
				actBtn.Position = UDim2.new(1, -6, 0.5, 0)
				actBtn.Size = UDim2.fromOffset(108, 44)
				actBtn.BorderSizePixel = 0
				actBtn.FontFace = ShdUiTheme.Fonts.Bold
				actBtn.TextSize = 13
				actBtn.TextColor3 = if isToggleOn or isMapUnlocked
					then Color3.fromRGB(167, 243, 208)
					elseif cmd.IsDanger then Color3.fromRGB(254, 202, 202)
					else ShdUiTheme.Colors.SignalOrange
				actBtn.Text = if toggleAttr
					then (if isToggleOn then "ON" else "OFF")
					elseif isMapUnlocked then string.format("R%d: OPEN", cmd.MapRing :: number)
					else cmd.BtnText
				actBtn.BackgroundColor3 = if isToggleOn or isMapUnlocked
					then Color3.fromRGB(16, 68, 44)
					elseif cmd.IsDanger then Color3.fromRGB(127, 29, 29)
					else Color3.fromRGB(33, 34, 36)
				actBtn.Parent = row
				ShdUiTheme.AddStroke(
					actBtn,
					if isToggleOn or isMapUnlocked
						then Color3.fromRGB(16, 185, 129)
						elseif cmd.IsDanger then Color3.fromRGB(239, 68, 68)
						else ShdUiTheme.Colors.SignalOrange,
					1,
					0.35
				)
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

	local catCount = #catDefs
	for i, def in catDefs do
		local b = Instance.new("TextButton")
		b.Position = UDim2.new((i - 1) / catCount, if i == 1 then 0 else 3, 0, 0)
		b.Size = UDim2.new(1 / catCount, if i == 1 then -2 else -3, 0, 44)
		b.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
		b.BorderSizePixel = 0
		b.FontFace = ShdUiTheme.Fonts.Bold
		b.TextSize = if panelW < 380 then 12 else 12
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
	table.insert(connections, localPlayer:GetAttributeChangedSignal(DevAccessConfig.CreativeModeAttribute):Connect(rebuildSubBar))
	table.insert(connections, localPlayer:GetAttributeChangedSignal(MissionConfig.UnlockedRingsAttribute):Connect(rebuildSubBar))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("DevFlightEnabled"):Connect(function()
		if localPlayer:GetAttribute("DevFlightEnabled") ~= true then
			stopFlight()
		end
		if activeCat == "Sys" then
			rebuildSysPanel()
		end
	end))
	table.insert(connections, Players.PlayerAdded:Connect(function()
		if isOpen and activeCat == "Sys" then
			rebuildSysPanel()
		end
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function()
		if isOpen and activeCat == "Sys" then
			rebuildSysPanel()
		end
	end))
	table.insert(connections, localPlayer.CharacterAdded:Connect(function()
		stopFlight()
	end))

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
		stopFlight()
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
			elseif input.KeyCode == Enum.KeyCode.Space and localPlayer:GetAttribute("DevFlightEnabled") == true then
				local nowTap = os.clock()
				if (nowTap - lastSpaceTapAt) <= 0.32 then
					lastSpaceTapAt = 0.0
					if isFlying then
						stopFlight()
					else
						startFlight()
					end
					if isOpen and activeCat == "Sys" then
						rebuildSysPanel()
					end
				else
					lastSpaceTapAt = nowTap
				end
			end
		end)
	)

	refreshCategoryPills()
	return self
end

return DevToolsConsoleClient
