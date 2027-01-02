--!strict
-- Compact SHD-styled melee status strip pinned above the weapon strip.
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local UserInputService = game:GetService('UserInputService')

local WeaponsConfig = require(ReplicatedStorage:WaitForChild('Shared'):WaitForChild('WeaponsController'):WaitForChild('Config'))
local ShdUiTheme = require(script.Parent:WaitForChild('ShdUiTheme'))

local C = ShdUiTheme.Colors
local WeaponHUD = {}
WeaponHUD.__index = WeaponHUD

local function promptLabels(cfg)
	local pref = UserInputService.PreferredInput
	local skill = if cfg and cfg.skill then cfg.skill.name else 'Skill'
	if cfg and cfg.skill and cfg.skill.kind == 'solarWave' then
		skill = 'Hold: ' .. skill
	end
	if pref == Enum.PreferredInput.Gamepad then
		return 'RT COMBO  |  Y ' .. string.upper(skill)
	elseif pref == Enum.PreferredInput.Touch then
		return 'TAP COMBO  |  ' .. string.upper(skill)
	end
	return 'LMB COMBO  |  V ' .. string.upper(skill)
end

function WeaponHUD.new(character)
	local self = setmetatable({}, WeaponHUD)
	self.character = character
	self.player = Players.LocalPlayer
	self.conns = {}
	self.destroyed = false

	local gui = Instance.new('ScreenGui')
	gui.Name = 'WeaponStatusHUD'
	gui.ResetOnSpawn = true
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 12
	gui.Parent = self.player:WaitForChild('PlayerGui')
	self.gui = gui

	local card = Instance.new('Frame')
	card.Name = 'StatusStrip'
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -74)
	card.Size = UDim2.fromOffset(396, 78)
	card.BackgroundColor3 = C.Obsidian
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	self.card = card

	local stroke = ShdUiTheme.AddStroke(card, C.SignalOrange, 1.2, 1)
	self.stroke = stroke
	ShdUiTheme.AddCornerBrackets(card, C.SignalOrange, 7)

	local accentBar = ShdUiTheme.AddLeftAccent(card, C.SignalOrange, 3)
	self.accentBar = accentBar

	local nameLbl = Instance.new('TextLabel')
	nameLbl.Name = 'WeaponName'
	nameLbl.Size = UDim2.fromOffset(230, 22)
	nameLbl.Position = UDim2.fromOffset(18, 9)
	nameLbl.BackgroundTransparency = 1
	nameLbl.FontFace = ShdUiTheme.Fonts.Heavy
	nameLbl.TextSize = 16
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = C.TextPrimary
	nameLbl.Text = 'SOLARIS BLADE'
	nameLbl.Parent = card
	self.nameLbl = nameLbl

	local subLbl = Instance.new('TextLabel')
	subLbl.Name = 'WeaponSub'
	subLbl.Size = UDim2.fromOffset(240, 16)
	subLbl.Position = UDim2.fromOffset(18, 30)
	subLbl.BackgroundTransparency = 1
	subLbl.FontFace = ShdUiTheme.Fonts.Mono
	subLbl.TextSize = 13
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = C.TextMuted
	subLbl.Text = 'GREATSWORD - SOLAR'
	subLbl.Parent = card
	self.subLbl = subLbl

	-- 3 tactical diamond combo pips.
	self.pips = {}
	for i = 1, 3 do
		local pip = Instance.new('Frame')
		pip.Name = 'ComboPip' .. i
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.Size = UDim2.fromOffset(12, 12)
		pip.Position = UDim2.new(1, -82 + (i - 1) * 24, 0, 26)
		pip.Rotation = 45
		pip.BackgroundColor3 = C.TrackDark
		pip.BorderSizePixel = 0
		pip.Parent = card
		local ps = ShdUiTheme.AddStroke(pip, C.HairlineBright, 1.2, 0.25)
		table.insert(self.pips, { frame = pip, stroke = ps })
	end

	local cdBg = Instance.new('Frame')
	cdBg.Name = 'SlamCooldownBg'
	cdBg.Size = UDim2.new(1, -30, 0, 4)
	cdBg.Position = UDim2.new(0, 18, 1, -26)
	cdBg.BackgroundColor3 = C.TrackDark
	cdBg.BorderSizePixel = 0
	cdBg.Parent = card

	local cdFill = Instance.new('Frame')
	cdFill.Name = 'SlamCooldownFill'
	cdFill.Size = UDim2.fromScale(1, 1)
	cdFill.BackgroundColor3 = C.SignalOrange
	cdFill.BorderSizePixel = 0
	cdFill.Parent = cdBg
	self.cdFill = cdFill

	local hintLbl = Instance.new('TextLabel')
	hintLbl.Name = 'Hints'
	hintLbl.Size = UDim2.new(1, -30, 0, 16)
	hintLbl.Position = UDim2.new(0, 18, 1, -19)
	hintLbl.BackgroundTransparency = 1
	hintLbl.FontFace = ShdUiTheme.Fonts.Mono
	hintLbl.TextSize = 13
	hintLbl.TextXAlignment = Enum.TextXAlignment.Left
	hintLbl.TextColor3 = C.TextSecondary
	hintLbl.Text = promptLabels()
	hintLbl.Parent = card
	self.hintLbl = hintLbl

	self:bind()
	return self
end

function WeaponHUD:refresh()
	-- Merged into bottom-center Split Focus Dock (ShdWeaponStripPcLayout / ShdWeaponStripClient)
	if self.gui then
		self.gui.Enabled = false
	end
	self.card.Visible = false
	return
end

function WeaponHUD:bind()
	for _, attr in { 'DuelLockedOn', 'EquippedWeapon', 'WeaponComboStep', 'ShdFirearmEquipped' } do
		table.insert(self.conns, self.character:GetAttributeChangedSignal(attr):Connect(function()
			self:refresh()
		end))
	end
	table.insert(self.conns, UserInputService:GetPropertyChangedSignal('PreferredInput'):Connect(function()
		self.hintLbl.Text = promptLabels(WeaponsConfig.weapons[self.character:GetAttribute('EquippedWeapon')])
	end))
	table.insert(self.conns, RunService.RenderStepped:Connect(function()
		if not self.card.Visible then return end
		local wId = self.character:GetAttribute('EquippedWeapon')
		local cfg = wId and WeaponsConfig.weapons[wId]
		if not cfg then return end
		local readyAt = self.character:GetAttribute('WeaponSlamReadyAt') or 0
		local rem = readyAt - os.clock()
		local pct = if rem <= 0 then 1 else math.clamp(1 - rem / cfg.slamCooldown, 0, 1)
		self.cdFill.Size = UDim2.new(pct, 0, 1, 0)
	end))
	self:refresh()
end

function WeaponHUD:destroy()
	self.destroyed = true
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	if self.gui then self.gui:Destroy(); self.gui = nil end
end

return WeaponHUD
