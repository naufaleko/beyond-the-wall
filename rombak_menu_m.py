#!/usr/bin/env python3
"""Rombak menu [M] (PC) ala inventory The Division. Pakai: python rombak_menu_m.py [folder_repo] [--dry-run]"""
import difflib
import pathlib
import sys

VIEW = r'''--!strict
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival"):WaitForChild("BackpackConfig"))
local C = Theme.Colors

type Stat = { Label: string, Value: number, Max: number }
type Action = { Key: Enum.KeyCode, Label: string, Run: () -> () }
type Item = { Id: string, Name: string, Tag: string, Badge: string, Glyph: string?, Stats: { Stat }, Note: string, Equipped: boolean, Actions: { Action } }

local View = {}
local selected: { [string]: string } = {}
local renderCount = 0

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class) :: any
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
		o.BackgroundTransparency = 1
	end
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function text(parent: Instance, str: string, x: number, y: number, size: number, color: Color3, right: boolean?): TextLabel
	return make("TextLabel", parent, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.new(1, -x - 10, 0, size + 4),
		Font = if size >= 14 then Theme.Fonts.Heavy else Theme.Fonts.Bold,
		TextSize = size,
		TextColor3 = color,
		Text = str,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
	})
end

local function isShown(obj: Instance): boolean
	local node: Instance? = obj
	while node and node:IsA("GuiObject") do
		if not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil
end

local function render(container: GuiObject, viewId: string, items: { Item }, height: number)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if #items == 0 then
		return
	end
	local current, base = items[1], items[1]
	for _, item in items do
		if item.Id == selected[viewId] then
			current = item
		end
		if item.Equipped then
			base = item
		end
	end

	local root = make("Frame", container, { Size = UDim2.new(1, -8, 0, height) })
	local list = make("ScrollingFrame", root, {
		Size = UDim2.new(0.56, -8, 1, 0),
		CanvasSize = UDim2.fromOffset(0, #items * 70),
		ScrollBarThickness = 3,
	})

	for i, item in items do
		local on = item == current
		local ink = if on then C.OrangeInk else C.TextPrimary
		local row = make("TextButton", list, {
			Position = UDim2.fromOffset(0, (i - 1) * 70),
			Size = UDim2.new(1, -8, 0, 64),
			BackgroundColor3 = if on then C.SignalOrange else C.Surface,
			BackgroundTransparency = if on then 0 else 0.15,
			Text = "",
		})
		if not on then
			local glow = make("Frame", row, { Size = UDim2.new(0.4, 0, 1, 0), BackgroundColor3 = C.DivisionAmber, BackgroundTransparency = 0 })
			make("UIGradient", glow, { Transparency = NumberSequence.new(0.45, 1) })
		end
		make("Frame", row, { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = if item.Equipped then C.TextPrimary else C.SignalOrange, BackgroundTransparency = 0 })
		if item.Glyph then
			local box = make("Frame", row, { Position = UDim2.fromOffset(16, 24), Size = UDim2.fromOffset(32, 14) })
			Theme.CreateWeaponGlyph(box, item.Glyph, ink)
		end
		text(row, item.Name, 64, 7, 15, ink)
		text(row, item.Badge, 64, 7, 13, ink, true)
		for s, stat in item.Stats do
			local mine, ref = stat.Value, stat.Value
			for _, other in base.Stats do
				if other.Label == stat.Label then
					ref = other.Value
				end
			end
			local arrow = if mine > ref then " ▲" elseif mine < ref then " ▼" else ""
			local color = if on then C.OrangeInk elseif mine > ref then C.SafeEmerald elseif mine < ref then C.CriticalRed else C.TextSecondary
			local x = 64 + (s - 1) * 78
			text(row, stat.Label, x, 29, 10, if on then C.OrangeInk else C.TextMuted)
			text(row, tostring(mine) .. arrow, x, 42, 14, color)
		end
		row.Activated:Connect(function()
			selected[viewId] = item.Id
			render(container, viewId, items, height)
		end)
	end

	local detail = make("Frame", root, {
		Position = UDim2.fromScale(0.56, 0),
		Size = UDim2.new(0.44, 0, 1, 0),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.08,
		ClipsDescendants = true,
	})
	local head = make("Frame", detail, { Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = C.SignalOrange, BackgroundTransparency = 0 })
	text(head, current.Name, 12, 8, 17, C.OrangeInk)
	text(head, current.Tag, 12, 30, 11, C.OrangeInk)
	for s, stat in current.Stats do
		local y = 62 + (s - 1) * 34
		text(detail, stat.Label, 12, y, 12, C.TextMuted)
		text(detail, tostring(stat.Value), 12, y, 16, C.TextPrimary, true)
		local track = make("Frame", detail, { Position = UDim2.fromOffset(12, y + 23), Size = UDim2.new(1, -24, 0, 3), BackgroundColor3 = C.TrackDark, BackgroundTransparency = 0 })
		make("Frame", track, { Size = UDim2.fromScale(math.clamp(stat.Value / stat.Max, 0, 1), 1), BackgroundColor3 = C.TextPrimary, BackgroundTransparency = 0 })
	end
	local noteY = 70 + #current.Stats * 34
	local note = text(detail, current.Note, 12, noteY, 13, C.TextSecondary)
	note.Size = UDim2.new(1, -24, 0, 54)
	note.TextWrapped = true
	note.TextYAlignment = Enum.TextYAlignment.Top
	note.TextTruncate = Enum.TextTruncate.None

	for i, action in current.Actions do
		local button = make("TextButton", detail, {
			Position = UDim2.new((i - 1) % 2 * 0.5, 8, 1, -46 - math.floor((i - 1) / 2) * 42),
			Size = UDim2.new(0.5, -12, 0, 36),
			BackgroundColor3 = if i == 1 then C.SignalOrange else C.SurfaceAlt,
			BackgroundTransparency = 0,
			TextColor3 = if i == 1 then C.OrangeInk else C.TextPrimary,
			Font = Theme.Fonts.Heavy,
			TextSize = 12,
			Text = string.format("[%s] %s", action.Key.Name, action.Label),
		})
		button.Activated:Connect(action.Run)
	end

	if #current.Actions == 0 then
		return
	end
	renderCount += 1
	local bindName = "ShdInventoryKeys" .. renderCount
	local keys: { Enum.KeyCode } = {}
	for _, action in current.Actions do
		table.insert(keys, action.Key)
	end
	ContextActionService:BindActionAtPriority(bindName, function(_, state: Enum.UserInputState, input: InputObject)
		-- Pass the key through when the menu is closed or on another tab
		if not isShown(root) or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			for _, action in current.Actions do
				if action.Key == input.KeyCode then
					action.Run()
					break
				end
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 60, table.unpack(keys))
	root.Destroying:Connect(function()
		ContextActionService:UnbindAction(bindName)
	end)
end

function View.Weapons(container: GuiObject, bag: any, live: any, strip: any, remotes: any, refresh: () -> (), height: number)
	local items: { Item } = {}
	local function send(action: string, a: any, b: any)
		if remotes then
			remotes.BackpackAction:FireServer(action, a, b)
		end
	end
	local function add(id: string, slot: number?)
		local def = Config.GetWeaponEntry(id)
		if not def then
			return
		end
		local actions: { Action } = {}
		if slot then
			table.insert(actions, { Key = Enum.KeyCode.F, Label = "DRAW", Run = function()
				if strip then
					strip:EquipSlot(slot)
					task.delay(0.1, refresh)
				end
			end })
			if slot > 1 then
				table.insert(actions, { Key = Enum.KeyCode.V, Label = "MOVE UP", Run = function()
					send("MoveHotbarSlot", slot, -1)
				end })
			end
		else
			for s, key in { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C } do
				table.insert(actions, { Key = key, Label = "SLOT " .. s, Run = function()
					send("SwapReserveToSlot", id, s)
				end })
			end
		end
		table.insert(actions, { Key = Enum.KeyCode.G, Label = "DROP", Run = function()
			send("DropWeapon", id, nil)
		end })
		local ammo = def.AmmoType
		table.insert(items, {
			Id = id,
			Name = def.DisplayName,
			Tag = def.RoleTag,
			Badge = if slot then "SLOT " .. slot else "BAG",
			Glyph = id,
			Stats = {
				{ Label = "DMG", Value = def.DamageLabel, Max = 110 },
				{ Label = "TEAR", Value = def.TearLabel, Max = 100 },
				{ Label = "RANGE", Value = tonumber((string.gsub(def.RangeLabel, "m", ""))) or 0, Max = 215 },
			},
			Note = if ammo then string.format("Ammo %s: %d in reserve", ammo, (bag.AmmoReserve and bag.AmmoReserve[ammo]) or 0) else "Melee weapon. No ammo needed.",
			Equipped = slot ~= nil and live[slot] ~= nil and live[slot].IsEquipped == true,
			Actions = actions,
		})
	end
	for slot, id in bag.HotbarWeapons do
		add(id, slot)
	end
	for _, id in bag.ReserveWeapons do
		add(id, nil)
	end
	render(container, "Weapons", items, height)
end

function View.Armor(container: GuiObject, bag: any, slotId: any, remotes: any, height: number)
	local items: { Item } = {}
	for _, id in (Config.ArmorBySlot :: any)[slotId] or {} do
		local def = Config.GetArmorDef(id)
		if not def then
			continue
		end
		local equipped = bag.EquippedArmor[slotId] == id
		local owned = def.StarterOwned or bag.OwnedArmor[id] == true
		local note = def.BonusSummary
		local actions: { Action } = {}
		if not owned then
			local matId = def.CraftMaterialId or ""
			local mat = Config.GetMaterialDef(matId)
			note ..= string.format("\nNeeds %d/%d %s", bag.MonsterLoot[matId] or 0, def.CraftMaterialCount or 1, if mat then mat.DisplayName else matId)
		end
		if not equipped then
			table.insert(actions, { Key = Enum.KeyCode.F, Label = if owned then "EQUIP" else "CRAFT", Run = function()
				if remotes then
					remotes.BackpackAction:FireServer(if owned then "EquipArmor" else "CraftArmor", id)
				end
			end })
		end
		table.insert(items, {
			Id = id,
			Name = def.DisplayName,
			Tag = "TIER " .. def.Tier,
			Badge = if equipped then "EQUIPPED" elseif owned then "OWNED" else "LOCKED",
			Stats = { { Label = "ARMOR %", Value = def.MitigationPct, Max = 40 }, { Label = "TIER", Value = def.Tier, Max = 3 } },
			Note = note,
			Equipped = equipped,
			Actions = actions,
		})
	end
	render(container, "Armor" .. tostring(slotId), items, height)
end

return View
'''

HUD = "src/client/LimbHUD.luau"
LAYOUT = "src/client/ui/limb/LimbHudPcLayout.luau"
NEW = "src/client/ui/limb/ShdInventoryView.luau"


def height_of(name):
    return f"math.max(340, math.floor(self.{name}.AbsoluteSize.Y / self.LayoutSpec.ContentScale) - 4)"


# (file, anchor, replacement)
EDITS = [
    (HUD, 'local LimbHudMobileLayout = require(LimbUiFolder:WaitForChild("LimbHudMobileLayout"))\n',
     'local LimbHudMobileLayout = require(LimbUiFolder:WaitForChild("LimbHudMobileLayout"))\n'
     'local ShdInventoryView = require(LimbUiFolder:WaitForChild("ShdInventoryView"))\n'),
    (HUD, "\t\tself.BagZoneHintLbl.TextColor3 = ShdUiTheme.Colors.TextMuted\n",
     "\t\tself.BagZoneHintLbl.TextColor3 = ShdUiTheme.Colors.TextMuted\n\n"
     "\t\tif not self.IsTouch then\n"
     "\t\t\tShdInventoryView.Weapons(self.BagContentScroll, bag, liveSlots, self.WeaponStrip, self.SurvivalRemotes, function()\n"
     "\t\t\t\tif self.IsTerminalOpen then\n\t\t\t\t\tself:_refreshBackpackPane()\n\t\t\t\tend\n"
     f"\t\t\tend, {height_of('BagContentScroll')})\n"
     "\t\t\treturn\n\t\tend\n"),
    (HUD, "\tlocal currentEq = bag.EquippedArmor[self.SelectedArmorSlot]\n",
     "\tlocal currentEq = bag.EquippedArmor[self.SelectedArmorSlot]\n"
     "\tif not self.IsTouch then\n"
     f"\t\tShdInventoryView.Armor(self.ArmorChoiceScroll, bag, self.SelectedArmorSlot, self.SurvivalRemotes, {height_of('ArmorChoiceScroll')})\n"
     "\t\treturn\n\tend\n"),
    # Left rail becomes a top tab bar
    (LAYOUT, "\trail.AnchorPoint = Vector2.new(0, 0.5)\n\trail.Position = UDim2.new(0, 22, 0.5, 8)\n\trail.Size = UDim2.fromOffset(252, 520)\n",
     "\trail.Position = UDim2.new(0, 22, 0, math.max(14, safeTopY))\n\trail.Size = UDim2.new(1, -196, 0, 44)\n"),
    (LAYOUT, "\tpipRow.BackgroundTransparency = 1\n", "\tpipRow.BackgroundTransparency = 1\n\tpipRow.Visible = false\n"),
    (LAYOUT, "\t\trowBtn.Position = UDim2.fromOffset(0, 50 + (idx - 1) * 47)\n\t\trowBtn.Size = UDim2.new(1, 0, 0, 44)\n",
     "\t\trowBtn.Position = UDim2.new((idx - 1) / 6, math.round(50 - (idx - 1) * 100 / 6), 0, 0)\n\t\trowBtn.Size = UDim2.new(1 / 6, -21, 0, 44)\n"),
    (LAYOUT, "tLbl.Size = UDim2.new(1, -74, 1, 0)", "tLbl.Size = UDim2.new(1, -56, 1, 0)"),
    (LAYOUT, "tagLbl.Size = UDim2.fromOffset(58, 44)", "tagLbl.Size = UDim2.fromOffset(44, 44)"),
    (LAYOUT, '"1. ARMOR LOADOUT"', '"ARMOR"'),
    (LAYOUT, '"2. BACKPACK & LOOT"', '"INVENTORY"'),
    (LAYOUT, '"3. AGENT STATS"', '"STATS"'),
    (LAYOUT, '"4. MASTERY TREE"', '"MASTERY"'),
    (LAYOUT, '"5. SQUAD"', '"SQUAD"'),
    (LAYOUT, '"6. SETTINGS"', '"SETTINGS"'),
    (LAYOUT, "\tscoreCard.Position = UDim2.fromOffset(0, 338)\n\tscoreCard.Size = UDim2.new(1, 0, 0, 54)\n",
     "\tscoreCard.Position = UDim2.new(0, 22, 1, -124)\n\tscoreCard.Size = UDim2.fromOffset(252, 54)\n\tscoreCard.ZIndex = 12\n"),
    (LAYOUT, "scoreCard.Parent = rail", "scoreCard.Parent = vigRoot"),
    (LAYOUT, "\tdirBlock.Position = UDim2.fromOffset(2, 398)\n\tdirBlock.Size = UDim2.new(1, -4, 0, 62)\n",
     "\tdirBlock.Position = UDim2.new(0, 24, 1, -198)\n\tdirBlock.Size = UDim2.fromOffset(248, 68)\n\tdirBlock.ZIndex = 12\n"),
    (LAYOUT, "dirBlock.Parent = rail", "dirBlock.Parent = vigRoot"),
    (LAYOUT, "\tdevToggle.Position = UDim2.fromOffset(0, 464)\n\tdevToggle.Size = UDim2.new(1, 0, 0, 44)\n",
     "\tdevToggle.Position = UDim2.new(0, 22, 1, -60)\n\tdevToggle.Size = UDim2.fromOffset(252, 40)\n\tdevToggle.ZIndex = 12\n"),
    (LAYOUT, "devToggle.Parent = rail", "devToggle.Parent = vigRoot"),
    # Armor tab needs room for list + detail
    (LAYOUT, '\t\tif tab == "Body" or tab == "Stats" or tab == "Squad" or tab == "Settings" then\n',
     '\t\tif tab == "Body" then\n\t\t\tworkspaceFrame.Size = UDim2.new(0.6, -24, 1, -(topY + 20))\n\t\t\treturn "Front"\n'
     '\t\telseif tab == "Stats" or tab == "Squad" or tab == "Settings" then\n'),
]


def main():
    args = [a for a in sys.argv[1:] if a != "--dry-run"]
    dry = "--dry-run" in sys.argv
    root = pathlib.Path(args[0] if args else ".")
    if not (root / HUD).is_file():
        sys.exit("Folder repo salah: LimbHUD.luau tidak ketemu.")
    if (root / NEW).exists():
        sys.exit("Sudah pernah diterapkan, tidak ada yang diubah.")

    old, new, crlf = {}, {}, {}
    for name in (HUD, LAYOUT):
        raw = (root / name).read_bytes().decode("utf-8")
        crlf[name] = "\r\n" in raw
        old[name] = new[name] = raw.replace("\r\n", "\n")

    # Check every anchor before writing anything
    for name, anchor, repl in EDITS:
        if new[name].count(anchor) != 1:
            sys.exit(f"Gagal, kode {name} sudah berubah. Anchor: {anchor.strip()[:60]!r}. Tidak ada file diubah.")
        new[name] = new[name].replace(anchor, repl)

    if dry:
        for name in new:
            sys.stdout.writelines(difflib.unified_diff(old[name].splitlines(True), new[name].splitlines(True), name, name))
        return
    for name, body in new.items():
        (root / name).write_bytes((body.replace("\n", "\r\n") if crlf[name] else body).encode("utf-8"))
    (root / NEW).write_bytes(VIEW.encode("utf-8"))
    print("Beres. Cek dengan `git diff`, lalu playtest F5.")


if __name__ == "__main__":
    main()
