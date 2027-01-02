--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local ShdIcons = require(script.Parent.Parent:WaitForChild("ShdIcons"))
local SurvivalShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))

local C = Theme.Colors
local F = Theme.Fonts
local localPlayer = Players.LocalPlayer

type BagStack = BackpackConfig.BagStack
type Action = { Label: string, Primary: boolean, Run: () -> () }

local ShdBagGrid = {}

local selectedIndex = 0
local confirmDropKey = ""

local THROWABLE_TEXT = table.freeze({
	DecoyCan = { Name = "Decoy Can", Note = "Makes noise where it lands and draws monsters there. Press G outside the shelter to throw it." },
	AcidVial = { Name = "Acid Vial", Note = "Softens monster armor so parts break faster. Press G to throw, Y to change type." },
	ShockBomb = { Name = "Stormburst Bomb", Note = "Stuns monsters and shakes armor loose. Press G to throw, Y to change type." },
}) :: { [string]: { Name: string, Note: string } }

local STACK_ICONS = table.freeze({
	Bandage = "Bandage",
	Splint = "Splint",
	FieldMedkit = "Medkit",
	DecoyCan = "Decoy",
	AcidVial = "Acid",
	ShockBomb = "Bolt",
}) :: { [string]: string }

local MEDICAL_NOTES = table.freeze({
	Bandage = "Stops bleeding and restores some health.",
	Splint = "Fixes a broken arm or leg so you can move and fight normally.",
	FieldMedkit = "Heals the most health and repairs damaged limbs. It takes the longest to use.",
}) :: { [string]: string }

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

local function label(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }): TextLabel
	local lbl = make("TextLabel", parent, {
		BackgroundTransparency = 1,
		FontFace = F.Bold,
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = text,
	})
	for k, v in props do
		lbl[k] = v
	end
	return lbl
end

local function describe(stack: BagStack): (string, string)
	if stack.Kind == "Weapon" then
		local def = BackpackConfig.GetWeaponEntry(stack.Id)
		return if def then def.DisplayName else stack.Id, "Spare weapon. Put it in a hotbar slot from the Weapons tab."
	elseif stack.Kind == "Medical" then
		local def = MedicalConfig.GetItem(stack.Id :: any)
		return if def then def.DisplayName else stack.Id, MEDICAL_NOTES[stack.Id] or ""
	elseif stack.Kind == "Throwable" then
		local text = THROWABLE_TEXT[stack.Id]
		return if text then text.Name else stack.Id, if text then text.Note else ""
	end
	local def = BackpackConfig.GetMaterialDef(stack.Id)
	if not def then
		return stack.Id, ""
	end
	local source = if def.OriginHint and def.OriginHint ~= "" then "Found: " .. def.OriginHint .. ". " else ""
	return def.DisplayName, source .. "Drops if you go down outside. The shelter stores it in your Locker."
end

function ShdBagGrid.Render(container: GuiObject, bag: any, remotes: any, columns: number, isTouch: boolean, refresh: () -> ())
	local stacks = BackpackConfig.BuildBagStacks(bag.ReserveWeapons, bag.UnsecuredLoot or {}, function(attribute: string): number
		local value = localPlayer:GetAttribute(attribute)
		return if typeof(value) == "number" then value else 0
	end)
	local rawCapacity = localPlayer:GetAttribute(BackpackConfig.BagCapacityAttribute)
	local capacity = if typeof(rawCapacity) == "number" then rawCapacity else BackpackConfig.BagSlots
	local used = #stacks
	if selectedIndex > used then
		selectedIndex = 0
	end

	local isFull = used >= capacity
	local isLoud = used >= BackpackConfig.LoudBagSlots
	local tone = if isFull then C.CriticalRed elseif isLoud then C.AmberWarning else C.SafeEmerald
	local status = if isFull
		then "Full. New items stay on the ground."
		elseif isLoud then "Heavy. Monsters hear you sprint."
		else string.format("%d free", capacity - used)

	local meter = make("Frame", container, {
		Name = "BagCapacityMeter",
		LayoutOrder = 1,
		Size = UDim2.new(1, -8, 0, 40),
		BackgroundTransparency = 1,
	})
	label(meter, string.format("%d / %d slots", used, capacity), 16, C.TextPrimary, { Size = UDim2.new(0.4, 0, 0, 22) })
	label(meter, status, 14, tone, { Position = UDim2.fromScale(0.4, 0), Size = UDim2.new(0.6, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right })
	local track = make("Frame", meter, { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = C.TrackDark })
	make("Frame", track, { Size = UDim2.fromScale(math.clamp(used / capacity, 0, 1), 1), BackgroundColor3 = tone })

	local current = stacks[selectedIndex]
	local detail = make("Frame", container, {
		Name = "BagItemDetail",
		-- Phones show two rows at most, so the details open under the tapped row and stay slim until then
		LayoutOrder = if isTouch and current then 11 + math.ceil(selectedIndex / columns) * 2 else 2,
		Size = UDim2.new(1, -8, 0, if not isTouch then 92 elseif current then 66 else 30),
		BackgroundColor3 = C.Surface,
		BackgroundTransparency = 0.06,
	})
	if not current then
		label(
			detail,
			if used == 0 then "Your bag is empty. Search scrap piles outside the gate." else "Select an item to see what it does.",
			14,
			C.TextSecondary,
			{
				Position = UDim2.fromOffset(12, if isTouch then 0 else 12),
				Size = UDim2.new(1, -24, 1, if isTouch then 0 else -24),
				TextYAlignment = if isTouch then Enum.TextYAlignment.Center else Enum.TextYAlignment.Top,
			}
		)
	else
		local name, note = describe(current)
		local dropKey = current.Id .. selectedIndex
		local actions: { Action } = {}
		if current.Kind == "Medical" then
			table.insert(actions, { Label = "Use", Primary = true, Run = function()
				remotes.MedicalUse:FireServer(current.Id)
			end })
		elseif current.Kind == "Weapon" or current.Kind == "Material" then
			local confirming = confirmDropKey == dropKey
			table.insert(actions, { Label = if confirming then "Confirm drop" else "Drop", Primary = confirming, Run = function()
				if not confirming then
					confirmDropKey = dropKey
					refresh()
					return
				end
				confirmDropKey = ""
				selectedIndex = 0
				if current.Kind == "Weapon" then
					remotes.BackpackAction:FireServer("DropWeapon", current.Id)
				else
					remotes.BackpackAction:FireServer("DropMaterial", current.Id, current.Count)
				end
			end })
		end
		local textWidth = if #actions > 0 then -152 else -24
		label(detail, name, 16, C.TextPrimary, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, textWidth, 0, 20) })
		label(detail, note, 14, C.TextSecondary, { FontFace = F.Body, Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, textWidth, 1, -34) })
		for _, action in actions do
			local btn = make("TextButton", detail, {
				Name = "BagItemAction",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(120, 44),
				BackgroundColor3 = if action.Primary then C.SignalOrange else C.SurfaceAlt,
				TextColor3 = if action.Primary then C.OrangeInk else C.TextPrimary,
				FontFace = F.Heavy,
				TextSize = 14,
				Text = action.Label,
			})
			btn.Activated:Connect(action.Run)
		end
	end

	local rows = math.ceil(math.max(capacity, used) / columns)
	local function makeGrid(order: number, rowCount: number): Frame
		local frame: Frame = make("Frame", container, {
			Name = "BagSlotGrid",
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, rowCount * 78 - 6),
			BackgroundTransparency = 1,
		})
		make("UIGridLayout", frame, {
			CellSize = UDim2.new(1 / columns, -6, 0, 72),
			CellPadding = UDim2.fromOffset(6, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
		return frame
	end
	local grid = makeGrid(if isTouch then 12 else 3, if isTouch then 1 else rows)
	for index = 1, math.max(capacity, used) do
		if isTouch and index > 1 and (index - 1) % columns == 0 then
			grid = makeGrid(10 + math.ceil(index / columns) * 2, 1)
		end
		local stack = stacks[index]
		if not stack then
			local empty = make("Frame", grid, { LayoutOrder = index, BackgroundColor3 = C.Surface, BackgroundTransparency = 0.65 })
			Theme.AddStroke(empty, C.Hairline, 1, 0.7)
			continue
		end
		local isSelected = index == selectedIndex
		local cell = make("TextButton", grid, {
			Name = "BagSlot_" .. index,
			LayoutOrder = index,
			BackgroundColor3 = if isSelected then C.SurfaceAlt else C.Surface,
			BackgroundTransparency = 0.05,
			AutoButtonColor = true,
			Text = "",
		})
		Theme.AddStroke(cell, if isSelected then C.SignalOrange else C.Hairline, if isSelected then 2 else 1, if isSelected then 0 else 0.5)
		label(cell, (describe(stack)), 14, C.TextPrimary, { Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -14, 0, 34) })
		if stack.Kind == "Weapon" then
			local box = make("Frame", cell, { Position = UDim2.new(0, 8, 1, -30), Size = UDim2.fromOffset(54, 24), BackgroundTransparency = 1 })
			local glyph = Theme.CreateWeaponGlyph(box, stack.Id, C.TextSecondary)
			local glyphScale = Instance.new("UIScale")
			glyphScale.Scale = 2
			glyphScale.Parent = glyph
		else
			local icon = ShdIcons.Create(cell, STACK_ICONS[stack.Id] or "Gem", 20, if stack.Kind == "Material" then C.AmberWarning else C.TextSecondary, 3)
			icon.Position = UDim2.new(0, 18, 1, -15)
		end
		if stack.Kind == "Material" then
			label(cell, "At risk", 13, C.AmberWarning, { Position = UDim2.new(0, 33, 1, -23), Size = UDim2.new(0.6, 0, 0, 16) })
		end
		if stack.Kind ~= "Weapon" then
			label(cell, "x" .. stack.Count, 15, C.TextPrimary, {
				Position = UDim2.new(0.5, 0, 1, -22),
				Size = UDim2.new(0.5, -8, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Right,
			})
		end
		cell.Activated:Connect(function()
			selectedIndex = if isSelected then 0 else index
			confirmDropKey = ""
			refresh()
		end)
	end
end

return ShdBagGrid
