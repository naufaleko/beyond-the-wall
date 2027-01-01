--!strict
-- PC weapon board: 5 equipped slots + backpack, per-row buttons, drag and drop
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival"):WaitForChild("BackpackConfig"))
local C = Theme.Colors

local Board = {}
local selected = ""

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class) :: any
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function text(parent: Instance, str: string, x: number, y: number, size: number, color: Color3, rightPad: number?): TextLabel
	return make("TextLabel", parent, {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.new(1, -x - (rightPad or 8), 0, size + 4),
		Font = Theme.Fonts.Bold,
		TextSize = size,
		TextColor3 = color,
		Text = str,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
end

local function contains(gui: GuiObject, p: Vector3): boolean
	local a, s = gui.AbsolutePosition, gui.AbsoluteSize
	return p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y
end

function Board.Render(container: GuiObject, bag: any, live: any, strip: any, remotes: any, refresh: () -> (), height: number)
	local root = make("Frame", container, { Size = UDim2.new(1, -8, 0, height), BackgroundTransparency = 1 })
	local list = make("ScrollingFrame", root, {
		Name = "WeaponSpareList",
		Size = UDim2.new(0.5, -8, 1, 0),
		BackgroundTransparency = 1,
		ScrollBarThickness = 3,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
	})
	local detail = make("ScrollingFrame", root, {
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
		ScrollBarThickness = 3,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
		BackgroundColor3 = C.SmokeGlass,
		BackgroundTransparency = 0.08,
	})

	local function send(action: string, a: any, b: any)
		if remotes then
			remotes.BackpackAction:FireServer(action, a, b)
		end
	end

	local slotRows: { GuiObject } = {}
	local conns: { RBXScriptConnection } = {}
	local drag: { Id: string, Slot: number?, Start: Vector3, Ghost: TextLabel? }? = nil

	local function endDrag()
		if drag and drag.Ghost then
			drag.Ghost:Destroy()
		end
		drag = nil
	end

	local function row(parent: Instance, y: number, id: string?, slot: number?): TextButton
		local def = if id then Config.GetWeaponEntry(id) else nil
		local inHand = slot ~= nil and live[slot] ~= nil and live[slot].IsEquipped == true
		local b: TextButton = make("TextButton", parent, {
			Position = UDim2.fromOffset(8, y),
			Size = UDim2.new(1, -16, 0, 46),
			BackgroundColor3 = if inHand then C.SurfaceAlt else C.Surface,
			BackgroundTransparency = if def then 0.05 else 0.6,
			Text = "",
			AutoButtonColor = false,
		})
		if id and selected == id then
			Theme.AddStroke(b, C.SignalOrange, 1.5, 0)
		end
		local prefix = if slot then string.format("[%d] ", slot) else ""
		if not def or not id then
			text(b, prefix .. "EMPTY", 10, 14, 13, C.TextMuted)
			return b
		end
		text(b, prefix .. def.DisplayName, 10, 6, 14, C.TextPrimary, 190)
		text(b, string.format("DMG %d  TEAR %d  %s", def.DamageLabel, def.TearLabel, def.RangeLabel), 10, 25, 11, C.TextMuted, 190)

		local actions: { { any } } = {}
		if slot then
			table.insert(actions, { "DRAW", function()
				if strip and not inHand then
					strip:EquipSlot(slot)
					task.delay(0.1, refresh)
				end
			end })
			table.insert(actions, { "STOW", function()
				send("StowWeapon", id, nil)
			end })
		else
			table.insert(actions, { "EQUIP", function()
				-- first free slot, or slot 5 when full
				send("SwapReserveToSlot", id, math.min(#bag.HotbarWeapons + 1, Config.MaxHotbarSlots))
			end })
		end
		table.insert(actions, { "DROP", function()
			send("DropWeapon", id, nil)
		end })
		for i, action in actions do
			local btn = make("TextButton", b, {
				Position = UDim2.new(1, -(#actions - i + 1) * 60, 0, 8),
				Size = UDim2.fromOffset(54, 30),
				BackgroundColor3 = if i == 1 then C.SignalOrange else C.SurfaceAlt,
				TextColor3 = if i == 1 then C.OrangeInk else C.TextPrimary,
				Font = Theme.Fonts.Heavy,
				TextSize = 11,
				Text = action[1],
			})
			btn.Activated:Connect(action[2])
		end

		b.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				drag = { Id = id, Slot = slot, Start = input.Position, Ghost = nil }
			end
		end)
		return b
	end

	local function showDetail(id: string?)
		for _, child in detail:GetChildren() do
			child:Destroy()
		end
		local def = if id then Config.GetWeaponEntry(id) else nil
		if def then
			text(detail, def.DisplayName, 12, 8, 17, C.TextPrimary)
			text(detail, def.RoleTag, 12, 32, 11, C.SignalOrange)
			text(detail, string.format("DMG %d   TEAR %d   RANGE %s", def.DamageLabel, def.TearLabel, def.RangeLabel), 12, 54, 13, C.TextPrimary)
			local ammo = def.AmmoType
			text(detail, if ammo then string.format("Ammo %s: %d reserve", ammo, bag.AmmoReserve[ammo] or 0) else "Melee, no ammo", 12, 74, 12, C.TextSecondary)
		end

		text(detail, "CURRENT ACTIVE", 12, 100, 12, C.SignalOrange)
		local active: any = nil
		for _, snap in live do
			if snap.IsEquipped then
				active = snap
			end
		end
		local activeDef = if active then Config.GetWeaponEntry(active.WeaponId) else nil
		text(detail, if activeDef then activeDef.DisplayName elseif active then active.ShortName else "UNARMED", 12, 118, 16, C.TextPrimary)
		if active then
			local ammoLine = if active.IsMelee then "MELEE" else string.format("MAG %d/%d  RSV %d", active.AmmoInMag, active.MagSize, active.AmmoReserve)
			text(detail, string.format("SLOT %d  %s", active.Slot, ammoLine), 12, 140, 12, C.TextSecondary)
		end
	end
	showDetail(if Config.GetWeaponEntry(selected) then selected else bag.HotbarWeapons[1])

	local equippedBox = make("Frame", detail, {
		Name = "WeaponEquippedList",
		Position = UDim2.fromOffset(0, 166),
		Size = UDim2.new(1, 0, 0, 22 + Config.MaxHotbarSlots * 50),
		BackgroundTransparency = 1,
	})
	text(equippedBox, "EQUIPPED", 12, 2, 12, C.SignalOrange)
	for s = 1, Config.MaxHotbarSlots do
		slotRows[s] = row(equippedBox, 22 + (s - 1) * 50, bag.HotbarWeapons[s], s)
	end
	text(list, "BACKPACK", 8, 0, 12, C.SignalOrange)
	for i, id in bag.ReserveWeapons do
		row(list, 20 + (i - 1) * 50, id, nil)
	end

	table.insert(conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		local d = drag
		if not d or input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		if not d.Ghost then
			if (input.Position - d.Start).Magnitude < 8 then
				return
			end
			d.Ghost = make("TextLabel", container:FindFirstAncestorOfClass("ScreenGui") :: Instance, {
				Size = UDim2.fromOffset(200, 34),
				BackgroundColor3 = C.SignalOrange,
				TextColor3 = C.OrangeInk,
				Font = Theme.Fonts.Heavy,
				TextSize = 12,
				ZIndex = 100,
			})
		end
		local ghost = d.Ghost :: TextLabel
		local inset = GuiService:GetGuiInset()
		ghost.Position = UDim2.fromOffset(input.Position.X + inset.X + 12, input.Position.Y + inset.Y + 8)
		local def = Config.GetWeaponEntry(d.Id)
		ghost.Text = if contains(root, input.Position) then (if def then def.DisplayName else d.Id) else "RELEASE TO DROP"
	end))

	table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		local d = drag
		if not d or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local dragged = d.Ghost ~= nil
		endDrag()
		if not dragged then
			selected = d.Id
			refresh()
			return
		end
		if not contains(root, input.Position) then
			send("DropWeapon", d.Id, nil)
			return
		end
		for s, target in slotRows do
			if contains(target, input.Position) then
				if not d.Slot then
					send("SwapReserveToSlot", d.Id, s)
				elseif d.Slot ~= s then
					send("SwapHotbarSlots", d.Slot, s)
				end
				return
			end
		end
		-- equipped weapon released on the backpack list goes back to the bag
		if d.Slot and contains(list, input.Position) then
			send("StowWeapon", d.Id, nil)
		end
	end))

	root.Destroying:Connect(function()
		endDrag()
		for _, c in conns do
			c:Disconnect()
		end
	end)
end

return Board
