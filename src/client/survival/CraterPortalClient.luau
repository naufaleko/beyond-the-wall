--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CraterTravelConfig = require(Shared:WaitForChild("survival"):WaitForChild("CraterTravelConfig"))
local CharacterScanFx = require(script.Parent:WaitForChild("CharacterScanFx"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

export type CraterPortalClient = {
	Destroy: (self: CraterPortalClient) -> (),
}

type ActiveScan = { Character: Model, Mode: CharacterScanFx.ScanMode, Scan: CharacterScanFx.CharacterScan }

local STATE_ATTR = CraterTravelConfig.StateAttribute
local AT_ATTR = CraterTravelConfig.StartedAtAttribute
local C = ShdUiTheme.Colors
local F = ShdUiTheme.Fonts

local localPlayer = Players.LocalPlayer
local cachedControls: any = nil

local CraterPortalClient = {}

local function getControls(): any
	if cachedControls == nil then
		local playerScripts = localPlayer:FindFirstChildOfClass("PlayerScripts")
		local playerModule = if playerScripts then playerScripts:FindFirstChild("PlayerModule") else nil
		if playerModule and playerModule:IsA("ModuleScript") then
			local ok, controls = pcall(function()
				return (require(playerModule) :: any):GetControls()
			end)
			if ok then
				cachedControls = controls
			end
		end
	end
	return cachedControls
end

function CraterPortalClient.new(): CraterPortalClient
	local scans: { [Player]: ActiveScan } = {}
	local controlsLocked = false

	local gui = Instance.new("ScreenGui")
	gui.Name = "CraterPortalHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 23
	gui.Enabled = false
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.7)
	panel.Size = UDim2.fromOffset(280, 72)
	panel.BackgroundColor3 = C.Obsidian
	panel.BackgroundTransparency = 0.16
	panel.BorderSizePixel = 0
	panel.Parent = gui
	if UiPlatform.IsMobileLayout() then
		MobileHudLayout.PlaceBanner(panel, MobileHudLayout.BannerRow2, 280)
	end
	ShdUiTheme.AddCorner(panel, 4)
	ShdUiTheme.AddStroke(panel, C.PostureCyan, 1.2, 0.3)

	local function label(y: number, size: number, font: Font, color: Color3, text: string): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(10, y)
		lbl.Size = UDim2.new(1, -20, 0, 24)
		lbl.FontFace = font
		lbl.TextSize = size
		lbl.TextColor3 = color
		lbl.Text = text
		lbl.Parent = panel
		return lbl
	end
	label(6, 18, F.Heavy, C.TextPrimary, "Stand still")
	local countdownLbl = label(30, 16, F.Bold, C.PostureCyan, "")

	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 10, 1, -12)
	track.Size = UDim2.new(1, -20, 0, 4)
	track.BackgroundColor3 = C.SurfaceAlt
	track.BorderSizePixel = 0
	track.Parent = panel
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.PostureCyan
	fill.BorderSizePixel = 0
	fill.Parent = track

	local function setControlsLocked(locked: boolean)
		if locked == controlsLocked then
			return
		end
		controlsLocked = locked
		local controls = getControls()
		if controls then
			pcall(function()
				if locked then
					controls:Disable()
				else
					controls:Enable()
				end
			end)
		end
	end

	local function clearScan(player: Player)
		local active = scans[player]
		if active then
			scans[player] = nil
			active.Scan:Destroy()
		end
	end

	local function updateScan(player: Player, now: number)
		local character = player.Character
		local state = if character then character:GetAttribute(STATE_ATTR) else nil
		local startedAt = if character then character:GetAttribute(AT_ATTR) else nil
		if not character or typeof(startedAt) ~= "number" or (state ~= "Out" and state ~= "In") then
			clearScan(player)
			return
		end
		local mode = state :: CharacterScanFx.ScanMode
		local active = scans[player]
		if not active or active.Character ~= character or active.Mode ~= mode then
			clearScan(player)
			active = { Character = character, Mode = mode, Scan = CharacterScanFx.new(character, mode) }
			scans[player] = active
		end
		local duration = if mode == "Out" then CraterTravelConfig.ScanOutSec else CraterTravelConfig.ScanInSec
		if active then
			active.Scan:Update((now - startedAt) / duration)
		end
	end

	local renderConn = RunService.PreRender:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			updateScan(player, now)
		end

		local character = localPlayer.Character
		local state = if character then character:GetAttribute(STATE_ATTR) else nil
		local startedAt = if character then character:GetAttribute(AT_ATTR) else nil
		setControlsLocked(state == "Out" or state == "In")

		local isWaiting = state == "Waiting" and typeof(startedAt) == "number"
		gui.Enabled = isWaiting
		if isWaiting then
			local elapsed = math.clamp(now - (startedAt :: number), 0.0, CraterTravelConfig.HoldSec)
			local left = math.max(1, math.ceil(CraterTravelConfig.HoldSec - elapsed))
			countdownLbl.Text = string.format("Leaving the crater in %d", left)
			fill.Size = UDim2.fromScale(elapsed / CraterTravelConfig.HoldSec, 1)
		end
	end)
	local leaving = Players.PlayerRemoving:Connect(clearScan)

	local self = {} :: CraterPortalClient
	function self:Destroy()
		renderConn:Disconnect()
		leaving:Disconnect()
		for player in table.clone(scans) do
			clearScan(player)
		end
		setControlsLocked(false)
		gui:Destroy()
	end
	return self
end

return CraterPortalClient
