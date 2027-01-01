#!/usr/bin/env python3
"""Jalankan dari root repo: python3 apply_bag_rework.py"""
import pathlib, sys

F = pathlib.Path("src/client/LimbHUD.luau")
if not F.exists():
    sys.exit("Jalankan dari root repo.")
s = F.read_text(encoding="utf-8")
if "PickedWeapon" in s:
    sys.exit("Sudah pernah dipasang.")

def sub(old, new):
    global s
    if s.count(old) != 1:
        sys.exit(f"Batal, tidak ada yang diubah. Tidak cocok: {old[:70]!r}")
    s = s.replace(old, new)

sub("\t\tSelectedPerkId: string,\n", "\t\tSelectedPerkId: string,\n\t\tPickedWeapon: string?,\n")
sub('\t\tSelectedPerkId = "ArmorShatter",\n', '\t\tSelectedPerkId = "ArmorShatter",\n\t\tPickedWeapon = nil,\n')
sub("\tself.OpenedFromStation = (fromStation == true)\n",
    "\tself.OpenedFromStation = (fromStation == true)\n\tself.PickedWeapon = nil\n")

# Klik slot: kalau ada senjata terpilih, pasang di situ; kalau tidak, pakai seperti biasa
sub("""			selBtn.Activated:Connect(function()
				if self.WeaponStrip then
""", """			selBtn.Activated:Connect(function()
				local picked = self.PickedWeapon
				if picked and self.SurvivalRemotes then
					self.PickedWeapon = nil
					self.SurvivalRemotes.BackpackAction:FireServer("SwapReserveToSlot", picked, slotIdx)
					self:_refreshBackpackPane()
					return
				end
				if self.WeaponStrip then
""")

# Slot menyala saat menunggu tujuan
sub('		w.Row.BackgroundColor3 = if eq then Color3.fromRGB(26, 22, 16) else ShdUiTheme.Colors.Surface\n',
    '''		w.Row.BackgroundColor3 = if eq then Color3.fromRGB(26, 22, 16) else ShdUiTheme.Colors.Surface
		if self.PickedWeapon then
			w.Stroke.Color = ShdUiTheme.Colors.SignalOrange
			w.Stroke.Transparency = 0.2
		end
''')

# Daftar senjata cadangan jadi baris ringkas yang bisa dipilih
start = s.find('	if self.SelectedBagTab == "Weapons" then\n')
end = s.find('	elseif self.SelectedBagTab == "Loot" then\n')
if start < 0 or end < start:
    sys.exit("Batal, blok Weapons tidak ketemu.")
s = s[:start] + '''	if self.SelectedBagTab == "Weapons" then
		local picked = self.PickedWeapon
		self.BagZoneHintLbl.Text = if picked then "NOW TAP A SLOT ON THE LEFT"
			elseif #bag.ReserveWeapons == 0 then "NO SPARE WEAPONS. CRAFT AT THE WORKBENCH."
			else "TAP A WEAPON, THEN A SLOT"
		self.BagZoneHintLbl.TextColor3 = if picked then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.TextSecondary

		for idx, wid in bag.ReserveWeapons do
			local cat = BackpackConfig.GetWeaponEntry(wid)
			local sel = picked == wid
			local card = Instance.new("TextButton")
			card.Size = UDim2.new(1, -8, 0, 58)
			card.BackgroundColor3 = if sel then ShdUiTheme.Colors.SurfaceAlt else ShdUiTheme.Colors.Surface
			card.BackgroundTransparency = 0.06
			card.BorderSizePixel = 0
			card.Text = ""
			card.AutoButtonColor = false
			card.LayoutOrder = idx
			card.Parent = self.BagContentScroll
			ShdUiTheme.AddStroke(card, if sel then ShdUiTheme.Colors.SignalOrange else ShdUiTheme.Colors.Hairline, 1, if sel then 0 else 0.6)

			local function label(y: number, text: string, size: number, color: Color3, font: Enum.Font)
				local l = Instance.new("TextLabel")
				l.Position = UDim2.fromOffset(62, y)
				l.Size = UDim2.new(1, -70, 0, 18)
				l.BackgroundTransparency = 1
				l.Font = font
				l.TextSize = size
				l.TextXAlignment = Enum.TextXAlignment.Left
				l.TextTruncate = Enum.TextTruncate.AtEnd
				l.TextColor3 = color
				l.Text = text
				l.Parent = card
			end
			label(10, if cat then cat.DisplayName else wid, 15, ShdUiTheme.Colors.TextPrimary, ShdUiTheme.Fonts.Bold)
			label(31, if cat then string.format("%s · DMG %d · TEAR %d", cat.RoleTag, cat.DamageLabel, cat.TearLabel) else "RESERVE", 12, ShdUiTheme.Colors.TextMuted, ShdUiTheme.Fonts.Body)

			local gBox = Instance.new("Frame")
			gBox.Position = UDim2.fromOffset(14, 22)
			gBox.Size = UDim2.fromOffset(32, 14)
			gBox.BackgroundTransparency = 1
			gBox.Parent = card
			ShdUiTheme.CreateWeaponGlyph(gBox, wid, ShdUiTheme.Colors.SignalOrange)

			local chosenWid = wid
			card.Activated:Connect(function()
				self.PickedWeapon = if self.PickedWeapon == chosenWid then nil else chosenWid
				self:_refreshBackpackPane()
			end)
		end
''' + s[end:]

# Teks menu lebih pendek dan jelas
for old, new in {
    "ISAC // ARMOR_TRIAGE": "ARMOR", "ISAC // SHD_BACKPACK": "BACKPACK",
    "ISAC // AGENT_ATTRIBUTES": "STATS", "ISAC // MASTERY_CIRCUIT": "MASTERY",
    "ISAC // COOP_SQUAD": "SQUAD", "ISAC // SYSTEM_TUNING": "SETTINGS",
    "Equip or craft regional armor plates. Injured avatar parts blink Yellow or Red directly on body.": "Pick a body part, then equip or craft armor.",
    "Swap reserve weapons into active slots [1-3], inspect monster materials, or trade loot in Shelter.": "Change weapons, check loot, use items.",
    "Invest Stat Points earned from Agent and Mastery levels to boost combat & survival attributes.": "Spend your stat points.",
    "Unlock 3 tiers across 5 Frontier disciplines and equip up to 2 active perks in Safe Shelter.": "Equip up to 2 perks in Shelter.",
    "Form up to a 4-Agent squad. Friendly fire is disabled and bullets pierce cleanly past squadmates.": "Invite up to 3 agents.",
    "Switch manual LITE / BALANCED / HIGH presets for 3-4 GB RAM phones and tune look speed or audio.": "Graphics, controls and audio.",
    '"ACTIVE HUD SLOTS [1-3]"': '"EQUIPPED"',
    '"3 free weapon slots (tap to draw or reorder)"': '"Tap to draw. Arrows reorder."',
}.items():
    sub(old, new)

F.write_text(s, encoding="utf-8")
print("Selesai: bag dan teks menu [M] diperbarui.")
