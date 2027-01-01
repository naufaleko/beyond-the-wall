#!/usr/bin/env python3
"""Jalankan dari root repo: python3 apply_bag_grid.py (boleh setelah apply_bag_rework.py atau tanpa itu)"""
import pathlib, sys

HUD = pathlib.Path("src/client/LimbHUD.luau")
SRV = pathlib.Path("src/server/survival/BackpackService.luau")
if not (HUD.exists() and SRV.exists()):
    sys.exit("Jalankan dari root repo.")
h = HUD.read_text(encoding="utf-8")
v = SRV.read_text(encoding="utf-8")
if "DropWeapon" in v:
    sys.exit("Sudah pernah dipasang.")

def sub(s, old, new):
    if s.count(old) != 1:
        sys.exit(f"Batal, tidak ada yang diubah. Tidak cocok: {old[:70]!r}")
    return s.replace(old, new)

if "PickedWeapon" not in h:
    h = sub(h, "\t\tSelectedPerkId: string,\n", "\t\tSelectedPerkId: string,\n\t\tPickedWeapon: string?,\n")
    h = sub(h, '\t\tSelectedPerkId = "ArmorShatter",\n', '\t\tSelectedPerkId = "ArmorShatter",\n\t\tPickedWeapon = nil,\n')
    h = sub(h, "\tself.OpenedFromStation = (fromStation == true)\n", "\tself.OpenedFromStation = (fromStation == true)\n\tself.PickedWeapon = nil\n")

# Bag pakai lebar penuh; kolom slot lama disembunyikan
h = sub(h, "local leftColW = layoutSpec.BackpackLeftColWidth\n", "local leftColW = 0\n")
h = sub(h, 'leftCol.Name = "HotbarActiveCol"\n', 'leftCol.Name = "HotbarActiveCol"\n\t\tleftCol.Visible = false\n')

start = h.find('\tif self.SelectedBagTab == "Weapons" then\n')
end = h.find('\telseif self.SelectedBagTab == "Loot" then\n')
if start < 0 or end < start:
    sys.exit("Batal, blok Weapons tidak ketemu.")

GRID = '''	if self.SelectedBagTab == "Weapons" then
		local ammo: { string } = {}
		for _, t in BackpackConfig.AmmoTypesOrder do
			table.insert(ammo, string.format("%s %d", string.upper(t), (bag.AmmoReserve and bag.AmmoReserve[t]) or 0))
		end
		self.BagZoneHintLbl.Text = table.concat(ammo, "   ")
		self.BagZoneHintLbl.TextColor3 = ShdUiTheme.Colors.TextMuted

		local items: { { Id: string, Slot: number? } } = {}
		for i, wid in bag.HotbarWeapons do
			table.insert(items, { Id = wid, Slot = i })
		end
		for _, wid in bag.ReserveWeapons do
			table.insert(items, { Id = wid, Slot = nil })
		end

		local cells = math.max(6, #items + #items % 2)
		local grid = Instance.new("Frame")
		grid.Size = UDim2.new(1, -8, 0, (cells / 2) * 96)
		grid.BackgroundTransparency = 1
		grid.Parent = self.BagContentScroll
		local layout = Instance.new("UIGridLayout")
		layout.CellSize = UDim2.new(0.5, -4, 0, 88)
		layout.CellPadding = UDim2.fromOffset(8, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = grid

		for idx = 1, cells do
			local item = items[idx]
			local cell = Instance.new("TextButton")
			cell.LayoutOrder = idx
			cell.Text = ""
			cell.AutoButtonColor = false
			cell.BorderSizePixel = 0
			cell.BackgroundColor3 = ShdUiTheme.Colors.Surface
			cell.BackgroundTransparency = if item then 0.05 else 0.65
			cell.Parent = grid
			if not item then
				continue
			end

			local wid, slot = item.Id, item.Slot
			local cat = BackpackConfig.GetWeaponEntry(wid)
			local snap = if slot then liveSlots[slot] else nil
			local open = self.PickedWeapon == wid
			ShdUiTheme.AddStroke(cell, if open then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.Hairline, 1, if open then 0 else 0.7)
			if snap and snap.IsEquipped then
				ShdUiTheme.AddLeftAccent(cell, ShdUiTheme.Colors.SignalOrange, 2)
			end

			local function label(y: number, text: string, size: number, color: Color3)
				local l = Instance.new("TextLabel")
				l.Position = UDim2.fromOffset(12, y)
				l.Size = UDim2.new(1, -24, 0, 18)
				l.BackgroundTransparency = 1
				l.Font = ShdUiTheme.Fonts.Bold
				l.TextSize = size
				l.TextXAlignment = Enum.TextXAlignment.Left
				l.TextTruncate = Enum.TextTruncate.AtEnd
				l.TextColor3 = color
				l.Text = text
				l.Parent = cell
			end
			label(10, if cat then cat.DisplayName else wid, 14, ShdUiTheme.Colors.TextPrimary)

			if not open then
				label(30, if cat then cat.RoleTag else "", 11, ShdUiTheme.Colors.TextMuted)
				label(62, if slot then "SLOT " .. slot else "IN BAG", 11, if slot then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextMuted)
				local gBox = Instance.new("Frame")
				gBox.Position = UDim2.new(1, -44, 0, 64)
				gBox.Size = UDim2.fromOffset(32, 14)
				gBox.BackgroundTransparency = 1
				gBox.Parent = cell
				ShdUiTheme.CreateWeaponGlyph(gBox, wid, ShdUiTheme.Colors.TextSecondary)
			else
				label(27, if cat then string.format("DMG %d   TEAR %d", cat.DamageLabel, cat.TearLabel) else "", 11, ShdUiTheme.Colors.TextMuted)
				local actions: { { Text: string, Run: () -> () } } = {}
				local function send(action: string, a: any, b: any)
					if self.SurvivalRemotes then
						self.SurvivalRemotes.BackpackAction:FireServer(action, a, b)
					end
				end
				if slot then
					table.insert(actions, { Text = "DRAW", Run = function()
						if self.WeaponStrip then
							self.WeaponStrip:EquipSlot(slot)
						end
					end })
					if slot > 1 then
						table.insert(actions, { Text = "MOVE UP", Run = function()
							send("MoveHotbarSlot", slot, -1)
						end })
					end
				else
					for s = 1, BackpackConfig.MaxHotbarSlots do
						table.insert(actions, { Text = "SLOT " .. s, Run = function()
							send("SwapReserveToSlot", wid, s)
						end })
					end
				end
				table.insert(actions, { Text = "DROP", Run = function()
					send("DropWeapon", wid, nil)
				end })

				local n = #actions
				for i, a in actions do
					local b = Instance.new("TextButton")
					b.Position = UDim2.new((i - 1) / n, 6, 1, -40)
					b.Size = UDim2.new(1 / n, -8, 0, 34)
					b.BorderSizePixel = 0
					b.BackgroundColor3 = if i == 1 then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.SurfaceAlt
					b.TextColor3 = if i == 1 then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
					b.Font = ShdUiTheme.Fonts.Bold
					b.TextSize = 11
					b.Text = a.Text
					b.Parent = cell
					b.Activated:Connect(function()
						self.PickedWeapon = nil
						a.Run()
						task.delay(0.15, function()
							if self.IsTerminalOpen then
								self:_refreshBackpackPane()
							end
						end)
					end)
				end
			end

			cell.Activated:Connect(function()
				self.PickedWeapon = if self.PickedWeapon == wid then nil else wid
				self:_refreshBackpackPane()
			end)
		end
'''
h = h[:start] + GRID + h[end:]

# Server: aksi drop. Kepemilikan tetap, jadi senjata tidak hilang permanen
DROP = '''	elseif rawAction == "DropWeapon" then
		if typeof(arg1) ~= "string" or not char or isCharacterBusyWithCombatAction(char) then
			return
		end
		local wid = arg1
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or findSpecialToolTemplate(wid) then
			return
		end
		local hot = table.find(state.HotbarWeapons, wid)
		local res = table.find(state.ReserveWeapons, wid)
		if hot then
			table.remove(state.HotbarWeapons, hot)
		elseif res then
			table.remove(state.ReserveWeapons, res)
		else
			return
		end
		ensureHotbarToolsOnPlayer(player)
		syncPlayer(player)

		local entry = BackpackConfig.GetWeaponEntry(wid)
		local drop = Instance.new("Part")
		drop.Name = "DroppedWeapon_" .. wid
		drop.Size = Vector3.new(2.4, 0.5, 0.8)
		drop.Color = Color3.fromRGB(246, 116, 32)
		drop.Material = Enum.Material.Metal
		drop.Anchored = true
		drop.CanCollide = false
		drop.Position = root.Position + root.CFrame.LookVector * 4 - Vector3.new(0, 2, 0)
		drop.Parent = workspace
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Pick up"
		prompt.ObjectText = if entry then entry.DisplayName else wid
		prompt.RequiresLineOfSight = false
		prompt.Parent = drop
		prompt.Triggered:Connect(function(who: Player)
			if who ~= player or not drop.Parent or profiles[player] ~= state then
				return
			end
			drop:Destroy()
			if not table.find(state.HotbarWeapons, wid) and not table.find(state.ReserveWeapons, wid) then
				table.insert(state.ReserveWeapons, wid)
				syncPlayer(player)
			end
		end)
		player.AncestryChanged:Connect(function()
			if not player.Parent then
				drop:Destroy()
			end
		end)
'''
v = sub(v, '\telseif rawAction == "SellLoot" then\n', DROP + '\telseif rawAction == "SellLoot" then\n')
# Perbaikan bug: syncPlayer dipakai sebelum dideklarasikan (upgrade senjata bisa error)
v = sub(v, "local function findSpecialToolTemplate", "local syncPlayer: (player: Player) -> ()\n\nlocal function findSpecialToolTemplate")
v = sub(v, "local function syncPlayer(player: Player)\n", "function syncPlayer(player: Player)\n")

HUD.write_text(h, encoding="utf-8")
SRV.write_text(v, encoding="utf-8")
print("Selesai: bag grid, quick action, dan drop terpasang.")
