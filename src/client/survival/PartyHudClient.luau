--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local SurvivalShared = Shared:WaitForChild("survival")
local PartyConfig = require(SurvivalShared:WaitForChild("PartyConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))

local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))

export type PartyMemberInfo = PartyConfig.PartyMemberInfo
export type PartyStateSnapshot = PartyConfig.PartyStateSnapshot
export type PartyInvitePayload = PartyConfig.PartyInvitePayload

export type PartyHudClient = {
	GetSnapshot: (self: PartyHudClient) -> PartyStateSnapshot,
	GetPendingInvite: (self: PartyHudClient) -> PartyInvitePayload?,
	OnChanged: (self: PartyHudClient, fn: () -> ()) -> () -> (),
	SendInvite: (self: PartyHudClient, targetUserId: number) -> (),
	AcceptInvite: (self: PartyHudClient, inviterUserId: number?) -> (),
	DeclineInvite: (self: PartyHudClient, inviterUserId: number?) -> (),
	LeaveParty: (self: PartyHudClient) -> (),
	KickMember: (self: PartyHudClient, targetUserId: number) -> (),
	Destroy: (self: PartyHudClient) -> (),
}

type AllyChevronWidget = {
	Gui: BillboardGui,
	NameLbl: TextLabel,
	StateLbl: TextLabel,
	HpFill: Frame,
	Diamond: Frame,
}

local ATTR = SurvivalTypes.Attributes
local SQUAD_CYAN = Color3.fromRGB(56, 189, 248)

local PartyHudClient = {}
local localPlayer = Players.LocalPlayer

local function createAllyChevronGui(adornPart: BasePart, playerGui: Instance, displayName: string): AllyChevronWidget
	local bill = Instance.new("BillboardGui")
	bill.Name = "ShdSquadChevron"
	bill.Adornee = adornPart
	bill.Size = UDim2.fromOffset(162, 42)
	bill.StudsOffsetWorldSpace = Vector3.new(0, 2.35, 0)
	bill.AlwaysOnTop = true
	bill.LightInfluence = 0
	bill.MaxDistance = 320
	bill.ResetOnSpawn = false
	bill.Parent = playerGui
	CollectionService:AddTag(bill, "ShdWorldBillboard")

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(154, 34)
	card.BackgroundColor3 = Color3.fromRGB(8, 16, 26)
	card.BackgroundTransparency = 0.16
	card.BorderSizePixel = 0
	card.Parent = bill
	ShdUiTheme.AddStroke(card, SQUAD_CYAN, 1.2, 0.22)

	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0, 0.5)
	diamond.Position = UDim2.new(0, 8, 0, 12)
	diamond.Size = UDim2.fromOffset(7, 7)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = SQUAD_CYAN
	diamond.BorderSizePixel = 0
	diamond.Parent = card

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.fromOffset(21, 3)
	nameLbl.Size = UDim2.new(1, -26, 0, 16)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = ShdUiTheme.Fonts.Heavy
	nameLbl.TextSize = 12
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	nameLbl.Text = displayName
	nameLbl.Parent = card

	local barTrack = Instance.new("Frame")
	barTrack.Position = UDim2.fromOffset(8, 23)
	barTrack.Size = UDim2.new(1, -16, 0, 5)
	barTrack.BackgroundColor3 = Color3.fromRGB(20, 30, 42)
	barTrack.BorderSizePixel = 0
	barTrack.Parent = card

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
	hpFill.BorderSizePixel = 0
	hpFill.Parent = barTrack

	local stateLbl = Instance.new("TextLabel")
	stateLbl.AnchorPoint = Vector2.new(1, 0)
	stateLbl.Position = UDim2.new(1, -6, 0, 3)
	stateLbl.Size = UDim2.fromOffset(96, 16)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = ShdUiTheme.Fonts.Mono
	stateLbl.TextSize = 10
	stateLbl.TextXAlignment = Enum.TextXAlignment.Right
	stateLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	stateLbl.Text = ""
	stateLbl.Visible = false
	stateLbl.Parent = card

	return {
		Gui = bill,
		NameLbl = nameLbl,
		StateLbl = stateLbl,
		HpFill = hpFill,
		Diamond = diamond,
	}
end

function PartyHudClient.new(remotesFolder: Instance): PartyHudClient
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local partyAction, partySync = PartyConfig.WaitForRemotes(remotesFolder, 10.0)
	local connections: { RBXScriptConnection } = {}
	local listeners: { () -> () } = {}
	local chevronsByModel: { [Model]: AllyChevronWidget } = {}
	local destroyed = false

	local currentSnapshot: PartyStateSnapshot = {
		PartyId = "",
		LeaderUserId = 0,
		Members = {},
	}
	local activeInvite: PartyInvitePayload? = nil
	local inviteExpiresClock = 0.0

	local function notifyListeners()
		for _, fn in listeners do
			task.spawn(fn)
		end
	end

	-- Non-intrusive Incoming Squad Invite Banner (44px tap targets, clear of Unibar & Top-Right Telemetry)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ShdPartyInviteGui"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 22
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	local safeTopY = ShdUiTheme.GetSafeTopInsetY()
	local banner = Instance.new("Frame")
	banner.Name = "IncomingPartyInviteBanner"
	banner.AnchorPoint = Vector2.new(1, 0)
	banner.Position = UDim2.new(1, -14, 0, safeTopY + 104)
	banner.Size = UDim2.fromOffset(252, 92)
	banner.BackgroundColor3 = Color3.fromRGB(8, 14, 22)
	banner.BackgroundTransparency = 0.04
	banner.BorderSizePixel = 0
	banner.Visible = false
	banner.Parent = screenGui
	ShdUiTheme.AddStroke(banner, SQUAD_CYAN, 1.4, 0.14)
	ShdUiTheme.AddLeftAccent(banner, SQUAD_CYAN, 3)

	local invTitle = Instance.new("TextLabel")
	invTitle.Position = UDim2.fromOffset(12, 6)
	invTitle.Size = UDim2.new(1, -20, 0, 18)
	invTitle.BackgroundTransparency = 1
	invTitle.Font = ShdUiTheme.Fonts.Mono
	invTitle.TextSize = 12
	invTitle.TextXAlignment = Enum.TextXAlignment.Left
	invTitle.TextColor3 = SQUAD_CYAN
	invTitle.Text = "SHD SQUAD INVITE"
	invTitle.Parent = banner

	local invFromLbl = Instance.new("TextLabel")
	invFromLbl.Position = UDim2.fromOffset(12, 23)
	invFromLbl.Size = UDim2.new(1, -20, 0, 18)
	invFromLbl.BackgroundTransparency = 1
	invFromLbl.Font = ShdUiTheme.Fonts.Heavy
	invFromLbl.TextSize = 14
	invFromLbl.TextXAlignment = Enum.TextXAlignment.Left
	invFromLbl.TextTruncate = Enum.TextTruncate.AtEnd
	invFromLbl.TextColor3 = ShdUiTheme.Colors.TextPrimary
	invFromLbl.Text = ""
	invFromLbl.Parent = banner

	local acceptBtn = Instance.new("TextButton")
	acceptBtn.Name = "AcceptPartyInviteBtn"
	acceptBtn.Position = UDim2.fromOffset(10, 44)
	acceptBtn.Size = UDim2.fromOffset(112, 44)
	acceptBtn.BackgroundColor3 = ShdUiTheme.Colors.SafeEmerald
	acceptBtn.BorderSizePixel = 0
	acceptBtn.Font = ShdUiTheme.Fonts.Heavy
	acceptBtn.TextSize = 13
	acceptBtn.TextColor3 = Color3.fromRGB(6, 14, 18)
	acceptBtn.Text = "ACCEPT"
	acceptBtn.AutoButtonColor = true
	acceptBtn.Parent = banner

	local declineBtn = Instance.new("TextButton")
	declineBtn.Name = "DeclinePartyInviteBtn"
	declineBtn.Position = UDim2.fromOffset(130, 44)
	declineBtn.Size = UDim2.fromOffset(112, 44)
	declineBtn.BackgroundColor3 = ShdUiTheme.Colors.SurfaceAlt
	declineBtn.BorderSizePixel = 0
	declineBtn.Font = ShdUiTheme.Fonts.Heavy
	declineBtn.TextSize = 13
	declineBtn.TextColor3 = ShdUiTheme.Colors.TextPrimary
	declineBtn.Text = "DECLINE"
	declineBtn.AutoButtonColor = true
	declineBtn.Parent = banner
	ShdUiTheme.AddStroke(declineBtn, ShdUiTheme.Colors.HairlineBright, 1, 0.35)

	local function refreshInviteBanner()
		if activeInvite and os.clock() < inviteExpiresClock then
			invFromLbl.Text = string.format(
				"%s (%d/%d)",
				activeInvite.InviterDisplayName,
				activeInvite.MemberCount,
				PartyConfig.MaxMembers
			)
			banner.Visible = localPlayer:GetAttribute("ShdTerminalOpen") ~= true
		else
			activeInvite = nil
			banner.Visible = false
		end
	end

	local function refreshWorldChevrons()
		local localChar = localPlayer.Character
		local myParty = RigUtils.GetCharacterPartyId(localChar)
		if localPlayer:GetAttribute("ShdTerminalOpen") == true or not myParty then
			for m, w in chevronsByModel do
				if w.Gui.Parent then
					w.Gui:Destroy()
				end
				chevronsByModel[m] = nil
			end
			return
		end

		local desired: { [Model]: string } = {}
		for _, plr in Players:GetPlayers() do
			if plr ~= localPlayer and plr.Character and plr.Character:IsDescendantOf(Workspace) then
				if RigUtils.GetCharacterPartyId(plr.Character) == myParty then
					desired[plr.Character] = plr.DisplayName
				end
			end
		end
		for _, tagged in CollectionService:GetTagged("ShdSyntheticPartyRig") do
			if tagged:IsA("Model") and tagged ~= localChar and not desired[tagged] and tagged:IsDescendantOf(Workspace) then
				if tagged:GetAttribute(PartyConfig.PartyIdAttribute) == myParty then
					desired[tagged] = tagged.Name
				end
			end
		end

		for m, w in chevronsByModel do
			if not desired[m] or not m.Parent then
				if w.Gui.Parent then
					w.Gui:Destroy()
				end
				chevronsByModel[m] = nil
			end
		end

		for model, dispName in desired do
			local head = model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model.PrimaryPart
			if head and head:IsA("BasePart") then
				local w = chevronsByModel[model]
				if not w then
					w = createAllyChevronGui(head, playerGui, dispName)
					chevronsByModel[model] = w
				elseif w.Gui.Adornee ~= head then
					w.Gui.Adornee = head
				end

				local ratioAttr = model:GetAttribute(LimbConfig.VitalityRatioAttribute)
				local hum = model:FindFirstChildOfClass("Humanoid")
				local ratio = if typeof(ratioAttr) == "number" and ratioAttr == ratioAttr
					then math.clamp(ratioAttr, 0.0, 1.0)
					elseif hum and hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0.0, 1.0)
					else 1.0
				w.HpFill.Size = UDim2.fromScale(ratio, 1)

				local downedState = model:GetAttribute(ATTR.DownedState)
				local isDowned = (typeof(downedState) == "string" and downedState ~= "" and downedState ~= "None")
					or model:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				if isDowned then
					w.HpFill.BackgroundColor3 = ShdUiTheme.Colors.CriticalRed
					w.Diamond.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
					w.StateLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
					w.StateLbl.Text = "DOWNED // REVIVE"
					w.StateLbl.Visible = true
					w.NameLbl.Size = UDim2.new(1, -110, 0, 16)
				else
					w.HpFill.BackgroundColor3 = if ratio < 0.35
						then ShdUiTheme.Colors.SignalOrange
						else ShdUiTheme.Colors.SafeEmerald
					w.Diamond.BackgroundColor3 = SQUAD_CYAN
					w.StateLbl.Visible = false
					w.NameLbl.Size = UDim2.new(1, -26, 0, 16)
				end
			end
		end
	end

	local self = {} :: PartyHudClient

	function self:GetSnapshot(): PartyStateSnapshot
		return currentSnapshot
	end

	function self:GetPendingInvite(): PartyInvitePayload?
		if activeInvite and os.clock() < inviteExpiresClock then
			return activeInvite
		end
		return nil
	end

	function self:OnChanged(fn: () -> ()): () -> ()
		table.insert(listeners, fn)
		return function()
			local idx = table.find(listeners, fn)
			if idx then
				table.remove(listeners, idx)
			end
		end
	end

	function self:SendInvite(targetUserId: number)
		if partyAction then
			partyAction:FireServer("Invite", targetUserId)
		end
	end

	function self:AcceptInvite(inviterUserId: number?)
		local uid = inviterUserId or (if activeInvite then activeInvite.InviterUserId else nil)
		activeInvite = nil
		refreshInviteBanner()
		if partyAction and uid then
			partyAction:FireServer("Accept", uid)
		end
		notifyListeners()
	end

	function self:DeclineInvite(inviterUserId: number?)
		local uid = inviterUserId or (if activeInvite then activeInvite.InviterUserId else nil)
		activeInvite = nil
		refreshInviteBanner()
		if partyAction and uid then
			partyAction:FireServer("Decline", uid)
		end
		notifyListeners()
	end

	function self:LeaveParty()
		if partyAction then
			partyAction:FireServer("Leave")
		end
	end

	function self:KickMember(targetUserId: number)
		if partyAction then
			partyAction:FireServer("Kick", targetUserId)
		end
	end

	table.insert(
		connections,
		acceptBtn.Activated:Connect(function()
			self:AcceptInvite(nil)
		end)
	)
	table.insert(
		connections,
		declineBtn.Activated:Connect(function()
			self:DeclineInvite(nil)
		end)
	)

	if partySync then
		table.insert(
			connections,
			partySync.OnClientEvent:Connect(function(kind: unknown, payload: unknown)
				if kind == "State" and typeof(payload) == "table" then
					currentSnapshot = payload :: PartyStateSnapshot
					refreshWorldChevrons()
					notifyListeners()
				elseif kind == "Invite" and typeof(payload) == "table" then
					local inv = payload :: PartyInvitePayload
					activeInvite = inv
					inviteExpiresClock = os.clock() + math.max(5.0, inv.ExpiresInSec or 30.0)
					refreshInviteBanner()
					notifyListeners()
				elseif kind == "InviteCleared" then
					if activeInvite and (payload == nil or activeInvite.InviterUserId == payload) then
						activeInvite = nil
						refreshInviteBanner()
						notifyListeners()
					end
				end
			end)
		)
	end

	table.insert(
		connections,
		localPlayer:GetAttributeChangedSignal("ShdTerminalOpen"):Connect(function()
			refreshInviteBanner()
			refreshWorldChevrons()
		end)
	)
	table.insert(
		connections,
		Players.PlayerAdded:Connect(function()
			notifyListeners()
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function()
			notifyListeners()
		end)
	)

	local accum = 0.0
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			accum += dt
			if accum < 0.20 then
				return
			end
			accum = 0.0
			if activeInvite and os.clock() >= inviteExpiresClock then
				refreshInviteBanner()
				notifyListeners()
			end
			refreshWorldChevrons()
		end)
	)

	if partyAction then
		partyAction:FireServer("RequestSync")
	end

	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		table.clear(listeners)
		for m, w in chevronsByModel do
			if w.Gui.Parent then
				w.Gui:Destroy()
			end
			chevronsByModel[m] = nil
		end
		screenGui:Destroy()
	end

	return self
end

return PartyHudClient
