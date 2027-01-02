--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local ShdUiTheme = require(script.Parent.Parent:WaitForChild("ShdUiTheme"))
local PcHudLayout = require(script.Parent.Parent:WaitForChild("PcHudLayout"))
local ShdIcons = require(script.Parent.Parent:WaitForChild("ShdIcons"))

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

local ShdWaistHudPcLayout = {}

local MED_ORDER: { MedicalItemId } = { "Bandage", "Splint", "FieldMedkit" }
-- Must match the hotkeys in ShdWaistHudClient
local MED_KEY: { [MedicalItemId]: string } = {
	Bandage = "H",
	Splint = "T",
	FieldMedkit = "J",
}

ShdWaistHudPcLayout.Spec = {
	TopRightSize = Vector2.new(PcHudLayout.ColumnWidth, 190),
	StealthEyePos = UDim2.new(0.5, 0, 1, -PcHudLayout.Margin),
	CanvasW = 308,
	CanvasH = 168,
	BaseSizeStuds = Vector2.new(0.88, 0.48),
	Interactive = true,
	ScanTrackY = 128,
	AmmoSubEmpty = "",
	AngularHeightFrac = 0.46,
	TargetYOffsetFactor = -0.02,
	BaseTiltYaw = 11.0,
	ComputeClampBounds = function(halfW: number, halfH: number, planeW: number, planeH: number): (number, number, number, number)
		local minX = -halfW + planeW * 0.56
		local maxX = halfW - planeW * 0.56
		local minY = -halfH + planeH * 0.58
		local maxY = halfH - planeH * 0.62
		return minX, maxX, minY, maxY
	end,
} :: WaistLayoutSpec

function ShdWaistHudPcLayout.CreateDockAndCarry(
	_gui: ScreenGui,
	_safeTopY: number,
	_callbacks: WaistLayoutCallbacks
): WaistDockHandle
	-- Menu and map keys live in the hint row under the minimap, so the PC dock has nothing to draw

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
	local pcMedBtns: { [MedicalItemId]: TextButton } = {}
	local pcMedCntLbls: { [MedicalItemId]: TextLabel } = {}
	local pcMedStrokes: { [MedicalItemId]: UIStroke } = {}

	local pcMedsRow = Instance.new("Frame")
	pcMedsRow.Name = "ConditionalMedsRow"
	pcMedsRow.Position = UDim2.fromOffset(0, 124)
	pcMedsRow.Size = UDim2.new(1, 0, 0, 44)
	pcMedsRow.BackgroundTransparency = 1
	pcMedsRow.Visible = false
	pcMedsRow.Parent = holoRoot

	for idx, itemId in MED_ORDER do
		local scaleW = 1 / #MED_ORDER
		local mb = Instance.new("TextButton")
		mb.Name = "WaistMed_" .. itemId
		mb.Position = UDim2.new((idx - 1) * scaleW, if idx == 1 then 0 else 2, 0, 0)
		mb.Size = UDim2.new(scaleW, -3, 1, 0)
		mb.BackgroundColor3 = ShdUiTheme.Colors.Obsidian
		mb.BackgroundTransparency = 0.2
		mb.BorderSizePixel = 0
		mb.Text = ""
		mb.AutoButtonColor = false
		mb.Parent = pcMedsRow
		local st = ShdUiTheme.AddStroke(mb, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

		local cap = ShdUiTheme.CreateKeyCap(mb, MED_KEY[itemId], 22)
		cap.AnchorPoint = Vector2.new(0, 0.5)
		cap.Position = UDim2.new(0, 8, 0.5, 0)
		local medIcon = ShdIcons.Create(mb, itemId, 24, ShdUiTheme.Colors.TextPrimary)
		medIcon.Position = UDim2.fromScale(0.52, 0.5)

		local cLbl = Instance.new("TextLabel")
		cLbl.AnchorPoint = Vector2.new(1, 0.5)
		cLbl.Position = UDim2.new(1, -9, 0.5, 0)
		cLbl.Size = UDim2.fromOffset(24, 24)
		cLbl.BackgroundTransparency = 1
		cLbl.FontFace = ShdUiTheme.Fonts.Heavy
		cLbl.TextSize = 19
		cLbl.TextXAlignment = Enum.TextXAlignment.Right
		cLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
		cLbl.Text = "0"
		cLbl.Parent = mb

		pcMedBtns[itemId] = mb
		pcMedCntLbls[itemId] = cLbl
		pcMedStrokes[itemId] = st

		local chosen = itemId
		mb.Activated:Connect(function()
			callbacks.OnUseMedical(chosen)
		end)
	end

	local carryBtn = Instance.new("TextButton")
	carryBtn.Name = "WaistDropCarryBtn"
	carryBtn.Position = UDim2.fromOffset(0, 124)
	carryBtn.Size = UDim2.new(1, 0, 0, 44)
	carryBtn.BorderSizePixel = 0
	carryBtn.FontFace = ShdUiTheme.Fonts.Heavy
	carryBtn.TextSize = 17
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
			_snaps: { WaistSlotSnap },
			isWounded: boolean,
			isCarrying: boolean,
			carryingWho: string,
			counts: { [MedicalItemId]: number },
			urgentMed: { [MedicalItemId]: boolean }
		)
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
						cLbl.Text = tostring(counts[itemId])
						cLbl.TextColor3 = if counts[itemId] > 0 then ShdUiTheme.Colors.TextPrimary else ShdUiTheme.Colors.CriticalRed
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
