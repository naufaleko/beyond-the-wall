--!strict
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
		FontFace = if size >= 14 then Theme.Fonts.Heavy else Theme.Fonts.Bold,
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
	return node ~= nil and (not node:IsA("LayerCollector") or node.Enabled)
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
		local ink = C.TextPrimary
		local row = make("TextButton", list, {
			Position = UDim2.fromOffset(0, (i - 1) * 70),
			Size = UDim2.new(1, -8, 0, 64),
			BackgroundColor3 = if on then C.SurfaceAlt else C.Surface,
			BackgroundTransparency = if on then 0 else 0.3,
			Text = "",
		})
		if on then
			make("Frame", row, { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = C.SignalOrange, BackgroundTransparency = 0 })
		end
		if item.Glyph then
			local box = make("Frame", row, { Position = UDim2.fromOffset(16, 24), Size = UDim2.fromOffset(32, 14) })
			Theme.CreateWeaponGlyph(box, item.Glyph, ink)
		end
		text(row, item.Name, if item.Glyph then 64 else 16, 7, 15, ink)
		text(row, item.Badge, if item.Glyph then 64 else 16, 7, 13, if item.Equipped then C.SignalOrange else C.TextMuted, true)
		for s, stat in item.Stats do
			local mine, ref = stat.Value, stat.Value
			for _, other in base.Stats do
				if other.Label == stat.Label then
					ref = other.Value
				end
			end
			-- The signed difference says how much better, which an arrow alone does not
			local diff = mine - ref
			local change = if diff > 0 then string.format("  +%d", diff) elseif diff < 0 then string.format("  %d", diff) else ""
			local color = if diff > 0 then C.SafeEmerald elseif diff < 0 then C.CriticalRed else C.TextPrimary
			local x = (if item.Glyph then 64 else 16) + (s - 1) * 78
			text(row, stat.Label, x, 27, 12, C.TextMuted)
			text(row, tostring(mine) .. change, x, 41, 15, color)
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
	local head = make("Frame", detail, { Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = C.SurfaceAlt, BackgroundTransparency = 0 })
	make("Frame", head, { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.SignalOrange, BackgroundTransparency = 0 })
	text(head, current.Name, 12, 9, 19, C.TextPrimary)
	text(head, current.Tag, 12, 32, 13, C.TextMuted)
	for s, stat in current.Stats do
		local y = 62 + (s - 1) * 34
		text(detail, stat.Label, 12, y + 1, 14, C.TextSecondary)
		text(detail, tostring(stat.Value), 12, y, 16, C.TextPrimary, true)
		local track = make("Frame", detail, { Position = UDim2.fromOffset(12, y + 23), Size = UDim2.new(1, -24, 0, 3), BackgroundColor3 = C.TrackDark, BackgroundTransparency = 0 })
		make("Frame", track, { Size = UDim2.fromScale(math.clamp(stat.Value / stat.Max, 0, 1), 1), BackgroundColor3 = C.TextPrimary, BackgroundTransparency = 0 })
	end
	local noteY = 70 + #current.Stats * 34
	local note = text(detail, current.Note, 12, noteY, 15, C.TextSecondary)
	note.FontFace = Theme.Fonts.Body
	note.Size = UDim2.new(1, -24, 0, 78)
	note.TextWrapped = true
	note.TextYAlignment = Enum.TextYAlignment.Top
	note.TextTruncate = Enum.TextTruncate.None

	for i, action in current.Actions do
		local button = make("TextButton", detail, {
			Position = UDim2.new((i - 1) % 2 * 0.5, 8, 1, -52 - math.floor((i - 1) / 2) * 50),
			Size = UDim2.new(0.5, -12, 0, 44),
			BackgroundColor3 = if i == 1 then C.SignalOrange else C.SurfaceAlt,
			BackgroundTransparency = 0,
			TextColor3 = if i == 1 then C.OrangeInk else C.TextPrimary,
			FontFace = Theme.Fonts.Heavy,
			TextSize = 15,
			Text = action.Label,
			TextXAlignment = Enum.TextXAlignment.Left,
			AutoButtonColor = true,
		})
		make("UIPadding", button, { PaddingLeft = UDim.new(0, 40) })
		local cap = Theme.CreateKeyCap(button, action.Key.Name, 20)
		cap.AnchorPoint = Vector2.new(0, 0.5)
		cap.Position = UDim2.new(0, -30, 0.5, 0)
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
			if mat and mat.OriginHint and mat.OriginHint ~= "" then
				note ..= "\nWhere to get: " .. mat.OriginHint
			end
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
			Stats = { { Label = "Blocks %", Value = def.MitigationPct, Max = 40 }, { Label = "Tier", Value = def.Tier, Max = 3 } },
			Note = note,
			Equipped = equipped,
			Actions = actions,
		})
	end
	render(container, "Armor" .. tostring(slotId), items, height)
end

return View
