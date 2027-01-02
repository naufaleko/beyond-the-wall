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
		FontFace = Theme.Fonts.Bold,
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
			Size = UDim2.new(1, -16, 0, 50),
			BackgroundColor3 = if inHand then C.SurfaceAlt else C.Surface,
			BackgroundTransparency = if def then 0.05 else 0.6,
			Text = "",
			AutoButtonColor = false,
		})
		if id and selected == id then
			make("Frame", b, { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.SignalOrange, Active = false })
			b.BackgroundColor3 = C.SurfaceAlt
		end
		local textX = 50
		if slot then
			local cap = Theme.CreateKeyCap(b, tostring(slot), 20)
			cap.Position = UDim2.new(0, 12, 0.5, -10)
			textX = 82
		end
		if not def or not id then
			text(b, "Empty slot", 42, 15, 14, C.TextMuted)
			return b
		end
		local glyphBox = make("Frame", b, { Position = UDim2.new(0, textX - 38, 0.5, -6), Size = UDim2.fromOffset(30, 12), BackgroundTransparency = 1, Active = false })
		Theme.CreateWeaponGlyph(glyphBox, id, if inHand then C.SignalOrange else C.TextSecondary)
		text(b, def.DisplayName, textX, 6, 15, C.TextPrimary, if slot then 200 else 138)
		text(b, string.format("Damage %d, tear %d, %s", def.DamageLabel, def.TearLabel, def.RangeLabel), textX, 26, 13, C.TextMuted, if slot then 200 else 138)

		local actions: { { any } } = {}
		if slot then
			table.insert(actions, { if inHand then "In hand" else "Draw", function()
				if strip and not inHand then
					strip:EquipSlot(slot)
					task.delay(0.1, refresh)
				end
			end })
			table.insert(actions, { "Stow", function()
				send("StowWeapon", id, nil)
			end })
		else
			table.insert(actions, { "Equip", function()
				-- first free slot, or slot 5 when full
				send("SwapReserveToSlot", id, math.min(#bag.HotbarWeapons + 1, Config.MaxHotbarSlots))
			end })
		end
		table.insert(actions, { "Drop", function()
			send("DropWeapon", id, nil)
		end })
		for i, action in actions do
			local btn = make("TextButton", b, {
				Position = UDim2.new(1, -(#actions - i + 1) * 64, 0, 7),
				Size = UDim2.fromOffset(60, 36),
				-- Orange only on the chosen row, otherwise a full bag turns into a wall of orange
				BackgroundColor3 = if i == 1 and selected == id and not inHand then C.SignalOrange else C.SurfaceAlt,
				BackgroundTransparency = if i == 1 then 0 else 0.45,
				TextColor3 = if i == 1 and selected == id and not inHand then C.OrangeInk elseif i == 1 then C.TextPrimary else C.TextMuted,
				FontFace = Theme.Fonts.Heavy,
				TextSize = 14,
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
			text(detail, def.DisplayName, 12, 8, 21, C.TextPrimary)
			text(detail, def.RoleTag, 12, 33, 13, C.TextMuted)
			for i, stat in { { "Damage", def.DamageLabel, 110 }, { "Tear", def.TearLabel, 100 } } :: { { any } } do
				local y = 56 + (i - 1) * 22
				text(detail, stat[1], 12, y, 14, C.TextSecondary)
				text(detail, tostring(stat[2]), 74, y, 15, C.TextPrimary)
				local track = make("Frame", detail, { Position = UDim2.fromOffset(112, y + 7), Size = UDim2.new(1, -130, 0, 5), BackgroundColor3 = C.TrackDark, Active = false })
				make("Frame", track, { Size = UDim2.fromScale(math.clamp(stat[2] / stat[3], 0, 1), 1), BackgroundColor3 = C.TextPrimary, Active = false })
			end
			local ammo = def.AmmoType
			text(detail, string.format("Range %s. %s", def.RangeLabel, if ammo then string.format("%s ammo: %d left", ammo, bag.AmmoReserve[ammo] or 0) else "No ammo needed"), 12, 100, 14, C.TextSecondary)
		end

	end
	showDetail(if Config.GetWeaponEntry(selected) then selected else bag.HotbarWeapons[1])

	local equippedBox = make("Frame", detail, {
		Name = "WeaponEquippedList",
		Position = UDim2.fromOffset(0, 130),
		Size = UDim2.new(1, 0, 0, 24 + Config.MaxHotbarSlots * 55),
		BackgroundTransparency = 1,
	})
	text(equippedBox, "EQUIPPED", 12, 2, 14, C.TextPrimary)
	for s = 1, Config.MaxHotbarSlots do
		slotRows[s] = row(equippedBox, 24 + (s - 1) * 55, bag.HotbarWeapons[s], s)
	end
	text(list, "IN YOUR BAG", 8, 0, 14, C.TextPrimary)
	for i, id in bag.ReserveWeapons do
		row(list, 24 + (i - 1) * 55, id, nil)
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
				FontFace = Theme.Fonts.Heavy,
				TextSize = 13,
				ZIndex = 100,
			})
		end
		local ghost = d.Ghost :: TextLabel
		local inset = GuiService:GetGuiInset()
		ghost.Position = UDim2.fromOffset(input.Position.X + inset.X + 12, input.Position.Y + inset.Y + 8)
		local def = Config.GetWeaponEntry(d.Id)
		ghost.Text = if contains(root, input.Position) then (if def then def.DisplayName else d.Id) else "Release to drop"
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
