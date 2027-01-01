--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local BackpackConfig = require(SurvivalShared:WaitForChild("BackpackConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))

type MedicalItemId = SurvivalTypes.MedicalItemId

export type WaistSlotSnap = {
	WeaponId: string,
	ShortCode: string,
	IsEquipped: boolean,
	IsMelee: boolean,
	AmmoInMag: number,
	AmmoReserve: number,
	IsReloading: boolean,
}

export type WaistLayoutSpec = {
	TopRightSize: Vector2,
	StealthEyePos: UDim2,
	CanvasW: number,
	CanvasH: number,
	BaseSizeStuds: Vector2,
	Interactive: boolean,
	ScanTrackY: number,
	AmmoSubEmpty: string,
	AngularHeightFrac: number,
	TargetYOffsetFactor: number,
	BaseTiltYaw: number,
	ComputeClampBounds: (halfW: number, halfH: number, planeW: number, planeH: number) -> (number, number, number, number),
}

export type WaistLayoutCallbacks = {
	OnUseMedical: (itemId: MedicalItemId) -> (),
	OnOpenTerminal: () -> (),
	OnDropCarry: () -> (),
	OnEquipSlot: (slotIndex: number) -> (),
}

export type WaistDockHandle = {
	UpdateMedsAndCarry: (
		self: WaistDockHandle,
		isWounded: boolean,
		isCarrying: boolean,
		carryingWho: string,
		counts: { [MedicalItemId]: number },
		urgentMed: { [MedicalItemId]: boolean }
	) -> (),
	HideCarry: (self: WaistDockHandle) -> (),
}

export type WaistHoloExtrasHandle = {
	Update: (
		self: WaistHoloExtrasHandle,
		snaps: { WaistSlotSnap },
		isWounded: boolean,
		isCarrying: boolean,
		carryingWho: string,
		counts: { [MedicalItemId]: number },
		urgentMed: { [MedicalItemId]: boolean }
	) -> (),
}

type WaistSlotTile = {
	Btn: TextButton,
	Stroke: UIStroke,
	TopEdge: Frame,
	BotEdge: Frame,
	SlotNumLbl: TextLabel,
	AmmoLbl: TextLabel,
	CodeLbl: TextLabel,
	GlyphHolder: Frame,
	Glyph: Frame?,
	LastWeaponId: string,
}

local ShdWaistHudPcLayout = {}

local MED_ORDER: { MedicalItemId } = { "Bandage", "Splint", "FieldMedkit" }
local MED_SHORT: { [MedicalItemId]: string } = {
	Bandage = "BND",
	Splint = "SPL",
	FieldMedkit = "KIT",
}
-- Must match the hotkeys in ShdWaistHudClient
local MED_KEY: { [MedicalItemId]: string } = {
	Bandage = "H",
	Splint = "T",
	FieldMedkit = "J",
}

local function addKeyHint(parent: Instance, text: string)
	local hint = Instance.new("TextLabel")
	hint.Position = UDim2.fromOffset(0, 27)
	hint.Size = UDim2.new(1, 0, 0, 12)
	hint.BackgroundTransparency = 1
	hint.Font = ShdUiTheme.Fonts.Body
	hint.TextSize = 10
	hint.TextColor3 = ShdUiTheme.Colors.TextSecondary
	hint.Text = text
	hint.Parent = parent
end

ShdWaistHudPcLayout.Spec = {
	TopRightSize = Vector2.new(264, 190),
	StealthEyePos = UDim2.new(0.5, 0, 1, -76),
	CanvasW = 308,
	CanvasH = 222,
	BaseSizeStuds = Vector2.new(0.88, 0.63),
	Interactive = true,
	ScanTrackY = 128,
	AmmoSubEmpty = "[1-3]",
	AngularHeightFrac = 0.365,
	TargetYOffsetFactor = -0.02,
	BaseTiltYaw = 17.0,
	ComputeClampBounds = function(halfW: number, halfH: number, planeW: number, planeH: number): (number, number, number, number)
		local minX = -halfW + planeW * 0.56
		local maxX = halfW - planeW * 0.56
		local minY = -halfH + planeH * 0.58
		local maxY = halfH - planeH * 0.62
		return minX, maxX, minY, maxY
	end,
} :: WaistLayoutSpec

function ShdWaistHudPcLayout.CreateDockAndCarry(
	gui: ScreenGui,
	_safeTopY: number,
	callbacks: WaistLayoutCallbacks
): WaistDockHandle
	local persistentBottomDock = Instance.new("Frame")
	persistentBottomDock.Name = "PersistentMenuAndMobileMedsDock"
	persistentBottomDock.AnchorPoint = Vector2.new(1, 1)
	persistentBottomDock.Position = UDim2.new(1, -14, 1, -14)
	persistentBottomDock.Size = UDim2.fromOffset(60, 46)
	persistentBottomDock.BackgroundTransparency = 1
	persistentBottomDock.Parent = gui

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	dockLayout.Padding = UDim.new(0, 6)
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Parent = persistentBottomDock

	local persistentMBtn = Instance.new("TextButton")
	persistentMBtn.Name = "PersistentOpenStageBtn"
	persistentMBtn.Size = UDim2.fromOffset(58, 44)
	persistentMBtn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	persistentMBtn.BackgroundTransparency = 0.06
	persistentMBtn.BorderSizePixel = 0
	persistentMBtn.Font = ShdUiTheme.Fonts.Heavy
	persistentMBtn.TextSize = 14
	persistentMBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	persistentMBtn.Text = "[M]"
	persistentMBtn.AutoButtonColor = false
	persistentMBtn.LayoutOrder = 10
	ShdUiTheme.AddStroke(persistentMBtn, ShdUiTheme.Colors.SignalOrange, 1.8, 0.08)
	persistentMBtn.Parent = persistentBottomDock
	persistentMBtn.Activated:Connect(callbacks.OnOpenTerminal)

	local handle: WaistDockHandle = {
		UpdateMedsAndCarry = function(
			_self: WaistDockHandle,
			_isWounded: boolean,
			_isCarrying: boolean,
			_carryingWho: string,
			_counts: { [MedicalItemId]: number },
			_urgentMed: { [MedicalItemId]: boolean }
		)
		end,
		HideCarry = function(_self: WaistDockHandle)
		end,
	}

	return handle
end

function ShdWaistHudPcLayout.CreateHoloExtras(
	holoRoot: Frame,
	callbacks: WaistLayoutCallbacks
): WaistHoloExtrasHandle
	local waistSlots: { WaistSlotTile } = {}
	local pcMedBtns: { [MedicalItemId]: TextButton } = {}
	local pcMedCntLbls: { [MedicalItemId]: TextLabel } = {}
	local pcMedStrokes: { [MedicalItemId]: UIStroke } = {}

	local slotsRow = Instance.new("Frame")
	slotsRow.Name = "Unified3dLoadoutRow"
	slotsRow.Position = UDim2.fromOffset(0, 62)
	slotsRow.Size = UDim2.new(1, 0, 0, 46)
	slotsRow.BackgroundTransparency = 1
	slotsRow.Visible = false -- Weapons moved to fixed bottom-center Split Focus Dock (ShdWeaponStripPcLayout)
	slotsRow.Parent = holoRoot

	for i = 1, BackpackConfig.MaxHotbarSlots do
		local scaleW = 1.0 / BackpackConfig.MaxHotbarSlots
		local b = Instance.new("TextButton")
		b.Name = "WaistWeaponSlot_" .. tostring(i)
		b.Position = UDim2.new((i - 1) * scaleW, if i == 1 then 0 else 2, 0, 0)
		b.Size = UDim2.new(scaleW, if i == 1 then -2 else -3, 1, 0)
		b.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		b.BackgroundTransparency = 0.08
		b.BorderSizePixel = 0
		b.Text = ""
		b.AutoButtonColor = false
		b.Parent = slotsRow

		local topEdge, botEdge = ShdUiTheme.ApplyDivisionAmberBar(b)
		topEdge.Visible = false
		botEdge.Visible = false
		b.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		b.BackgroundTransparency = 0.08
		local st = ShdUiTheme.AddStroke(b, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

		local sNum = Instance.new("TextLabel")
		sNum.Position = UDim2.fromOffset(5, 3)
		sNum.Size = UDim2.fromOffset(18, 17)
		sNum.BackgroundTransparency = 1
		sNum.Font = ShdUiTheme.Fonts.Heavy
		sNum.TextSize = 13
		sNum.TextXAlignment = Enum.TextXAlignment.Left
		sNum.TextColor3 = ShdUiTheme.Colors.SignalOrange
		sNum.Text = tostring(i)
		sNum.Parent = b

		local sAmmo = Instance.new("TextLabel")
		sAmmo.AnchorPoint = Vector2.new(1, 0)
		sAmmo.Position = UDim2.new(1, -5, 0, 3)
		sAmmo.Size = UDim2.fromOffset(52, 17)
		sAmmo.BackgroundTransparency = 1
		sAmmo.Font = ShdUiTheme.Fonts.Heavy
		sAmmo.TextSize = 12
		sAmmo.TextXAlignment = Enum.TextXAlignment.Right
		sAmmo.TextColor3 = ShdUiTheme.Colors.TextPrimary
		sAmmo.Text = "--"
		sAmmo.Parent = b

		local sCode = Instance.new("TextLabel")
		sCode.Position = UDim2.fromOffset(5, 24)
		sCode.Size = UDim2.fromOffset(34, 17)
		sCode.BackgroundTransparency = 1
		sCode.Font = ShdUiTheme.Fonts.Heavy
		sCode.TextSize = 12
		sCode.TextXAlignment = Enum.TextXAlignment.Left
		sCode.TextColor3 = ShdUiTheme.Colors.TextPrimary
		sCode.Text = "---"
		sCode.Parent = b

		local gHolder = Instance.new("Frame")
		gHolder.AnchorPoint = Vector2.new(1, 1)
		gHolder.Position = UDim2.new(1, -4, 1, -5)
		gHolder.Size = UDim2.fromOffset(24, 11)
		gHolder.BackgroundTransparency = 1
		gHolder.Active = false
		gHolder.Parent = b

		waistSlots[i] = {
			Btn = b,
			Stroke = st,
			TopEdge = topEdge,
			BotEdge = botEdge,
			SlotNumLbl = sNum,
			AmmoLbl = sAmmo,
			CodeLbl = sCode,
			GlyphHolder = gHolder,
			Glyph = nil,
			LastWeaponId = "",
		}

		local slotIdx = i
		b.Activated:Connect(function()
			callbacks.OnEquipSlot(slotIdx)
		end)
	end

	local pcMedsRow = Instance.new("Frame")
	pcMedsRow.Name = "ConditionalMedsRow"
	pcMedsRow.Position = UDim2.fromOffset(0, 170)
	pcMedsRow.Size = UDim2.new(1, 0, 0, 44)
	pcMedsRow.BackgroundTransparency = 1
	pcMedsRow.Visible = false
	pcMedsRow.Parent = holoRoot

	for idx, itemId in MED_ORDER do
		local scaleW = 0.25
		local mb = Instance.new("TextButton")
		mb.Name = "WaistMed_" .. itemId
		mb.Position = UDim2.new((idx - 1) * scaleW, if idx == 1 then 0 else 2, 0, 0)
		mb.Size = UDim2.new(scaleW, -3, 1, 0)
		mb.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		mb.BackgroundTransparency = 0.08
		mb.BorderSizePixel = 0
		mb.Text = ""
		mb.AutoButtonColor = false
		mb.Parent = pcMedsRow
		local st = ShdUiTheme.AddStroke(mb, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

		local kLbl = Instance.new("TextLabel")
		kLbl.Position = UDim2.fromOffset(6, 5)
		kLbl.Size = UDim2.fromOffset(34, 20)
		kLbl.BackgroundTransparency = 1
		kLbl.Font = ShdUiTheme.Fonts.Heavy
		kLbl.TextSize = 14
		kLbl.TextXAlignment = Enum.TextXAlignment.Left
		kLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
		kLbl.Text = MED_SHORT[itemId]
		kLbl.Parent = mb
		addKeyHint(mb, "PRESS " .. MED_KEY[itemId])

		local cLbl = Instance.new("TextLabel")
		cLbl.AnchorPoint = Vector2.new(1, 0)
		cLbl.Position = UDim2.new(1, -6, 0, 5)
		cLbl.Size = UDim2.fromOffset(20, 20)
		cLbl.BackgroundTransparency = 1
		cLbl.Font = ShdUiTheme.Fonts.Heavy
		cLbl.TextSize = 14
		cLbl.TextXAlignment = Enum.TextXAlignment.Right
		cLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		cLbl.Text = "00"
		cLbl.Parent = mb

		pcMedBtns[itemId] = mb
		pcMedCntLbls[itemId] = cLbl
		pcMedStrokes[itemId] = st

		local chosen = itemId
		mb.Activated:Connect(function()
			callbacks.OnUseMedical(chosen)
		end)
	end

	local waistMBtn = Instance.new("TextButton")
	waistMBtn.Name = "WaistOpenStageBtn"
	waistMBtn.Position = UDim2.new(0.75, 2, 0, 0)
	waistMBtn.Size = UDim2.new(0.25, -2, 1, 0)
	waistMBtn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
	waistMBtn.BackgroundTransparency = 0.06
	waistMBtn.BorderSizePixel = 0
	waistMBtn.Font = ShdUiTheme.Fonts.Heavy
	waistMBtn.TextSize = 14
	waistMBtn.TextColor3 = ShdUiTheme.Colors.SignalOrange
	waistMBtn.Text = ""
	waistMBtn.AutoButtonColor = false
	ShdUiTheme.AddStroke(waistMBtn, ShdUiTheme.Colors.SignalOrange, 1.5, 0.12)
	waistMBtn.Parent = pcMedsRow
	local menuLbl = Instance.new("TextLabel")
	menuLbl.Position = UDim2.fromOffset(0, 5)
	menuLbl.Size = UDim2.new(1, 0, 0, 20)
	menuLbl.BackgroundTransparency = 1
	menuLbl.Font = ShdUiTheme.Fonts.Heavy
	menuLbl.TextSize = 14
	menuLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	menuLbl.Text = "MENU"
	menuLbl.Parent = waistMBtn
	addKeyHint(waistMBtn, "PRESS M")
	waistMBtn.Activated:Connect(callbacks.OnOpenTerminal)

	local carryBtn = Instance.new("TextButton")
	carryBtn.Name = "WaistDropCarryBtn"
	carryBtn.Position = UDim2.fromOffset(0, 170)
	carryBtn.Size = UDim2.new(1, 0, 0, 44)
	carryBtn.BorderSizePixel = 0
	carryBtn.Font = ShdUiTheme.Fonts.Heavy
	carryBtn.TextSize = 13
	carryBtn.Text = "[B] DROP CARRIED"
	carryBtn.Visible = false
	carryBtn.AutoButtonColor = false
	carryBtn.ZIndex = 5
	ShdUiTheme.ApplyDivisionAmberBar(carryBtn)
	carryBtn.Parent = holoRoot
	carryBtn.Activated:Connect(callbacks.OnDropCarry)

	local extras: WaistHoloExtrasHandle = {
		Update = function(
			_self: WaistHoloExtrasHandle,
			snaps: { WaistSlotSnap },
			isWounded: boolean,
			isCarrying: boolean,
			carryingWho: string,
			counts: { [MedicalItemId]: number },
			urgentMed: { [MedicalItemId]: boolean }
		)
			for i = 1, BackpackConfig.MaxHotbarSlots do
				local wSlot = waistSlots[i]
				local snap = snaps[i]
				if wSlot then
					if snap then
						wSlot.Btn.Visible = true
						wSlot.CodeLbl.Text = snap.ShortCode
						local ammoStr = if snap.IsMelee
							then "BLD"
							elseif snap.IsReloading then "RLD"
							else string.format("%02d/%02d", snap.AmmoInMag, snap.AmmoReserve)
						wSlot.AmmoLbl.Text = ammoStr

						if wSlot.LastWeaponId ~= snap.WeaponId then
							wSlot.LastWeaponId = snap.WeaponId
							if wSlot.Glyph then
								wSlot.Glyph:Destroy()
							end
							wSlot.Glyph = ShdUiTheme.CreateWeaponGlyph(
								wSlot.GlyphHolder,
								snap.WeaponId,
								if snap.IsEquipped then ShdUiTheme.Colors.OrangeInk else ShdUiTheme.Colors.TextPrimary
							)
						end

						if snap.IsEquipped then
							wSlot.Btn.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
							wSlot.Btn.BackgroundTransparency = 0.02
							wSlot.TopEdge.Visible = true
							wSlot.BotEdge.Visible = true
							wSlot.Stroke.Color = ShdUiTheme.Colors.OrangeGlow
							wSlot.Stroke.Transparency = 0.05
							wSlot.SlotNumLbl.TextColor3 = ShdUiTheme.Colors.OrangeInk
							wSlot.AmmoLbl.TextColor3 = ShdUiTheme.Colors.OrangeInk
							wSlot.CodeLbl.TextColor3 = ShdUiTheme.Colors.OrangeInk
							if wSlot.Glyph then
								ShdUiTheme.SetWeaponGlyphColor(wSlot.Glyph, ShdUiTheme.Colors.OrangeInk)
							end
						else
							wSlot.Btn.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
							wSlot.Btn.BackgroundTransparency = 0.08
							wSlot.TopEdge.Visible = false
							wSlot.BotEdge.Visible = false
							wSlot.Stroke.Color = ShdUiTheme.Colors.HairlineBright
							wSlot.Stroke.Transparency = 0.40
							wSlot.SlotNumLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
							wSlot.AmmoLbl.TextColor3 = if (not snap.IsMelee and snap.AmmoInMag <= 0 and snap.AmmoReserve <= 0)
								then ShdUiTheme.Colors.CriticalRed
								elseif (not snap.IsMelee and snap.AmmoInMag <= 0)
								then ShdUiTheme.Colors.SignalOrange
								else ShdUiTheme.Colors.TextPrimary
							wSlot.CodeLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
							if wSlot.Glyph then
								ShdUiTheme.SetWeaponGlyphColor(wSlot.Glyph, ShdUiTheme.Colors.TextPrimary)
							end
						end
					else
						wSlot.Btn.Visible = false
					end
				end
			end

			if isCarrying then
				pcMedsRow.Visible = false
				carryBtn.Visible = true
				carryBtn.Text = "[B] DROP " .. carryingWho
			elseif isWounded then
				carryBtn.Visible = false
				pcMedsRow.Visible = true
				for _, itemId in MED_ORDER do
					local mb = pcMedBtns[itemId]
					local cLbl = pcMedCntLbls[itemId]
					local st = pcMedStrokes[itemId]
					if mb and cLbl and st then
						cLbl.Text = string.format("%02d", counts[itemId])
						if urgentMed[itemId] and counts[itemId] > 0 then
							mb.BackgroundColor3 = ShdUiTheme.Colors.CriticalBg
							st.Color = ShdUiTheme.Colors.CriticalRed
						else
							mb.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
							st.Color = ShdUiTheme.Colors.HairlineBright
						end
					end
				end
			else
				carryBtn.Visible = false
				pcMedsRow.Visible = false
			end
		end,
	}

	return extras
end

return ShdWaistHudPcLayout
