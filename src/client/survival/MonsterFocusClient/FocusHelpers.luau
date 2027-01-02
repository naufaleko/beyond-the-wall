--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SurvivalShared = Shared:WaitForChild("survival")
local MonsterConfig = require(SurvivalShared:WaitForChild("MonsterConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local ClientRoot = script.Parent.Parent.Parent
local ShdUiTheme = require(ClientRoot:WaitForChild("ui"):WaitForChild("ShdUiTheme"))

local ATTR = SurvivalTypes.Attributes
local localPlayer = Players.LocalPlayer

local function getMonsterAnchorPart(model: Model): BasePart?
	local torso = model:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		return torso
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	local body = model:FindFirstChild("BodyCore")
	if body and body:IsA("BasePart") then
		return body
	end
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	return model:FindFirstChildWhichIsA("BasePart", true)
end

-- Scan effects sit on the ground, never on bodies, loot or other effects
local function setGroundFilter(params: RaycastParams, effectFolder: Instance)
	local excludes: { Instance } = { effectFolder }
	for _, name in { MonsterConfig.FolderName, MonsterConfig.DropFolderName, "ShdClientHoloStage" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(excludes, found)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excludes, player.Character)
		end
	end
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(excludes, child)
		end
	end
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = false
	params.FilterDescendantsInstances = excludes
end

local function alignToSurface(pos: Vector3, normal: Vector3): CFrame
	local vY = if normal.Magnitude > 1e-4 then normal.Unit else Vector3.yAxis
	local ref = if math.abs(vY.Y) < 0.99 then Vector3.yAxis else Vector3.xAxis
	local vX = ref:Cross(vY).Unit
	local vZ = vX:Cross(vY).Unit
	return CFrame.fromMatrix(pos + vY * 0.06, vX, vY, vZ)
end

local function isCharacterBlockedFromFocus(char: Model?): boolean
	if localPlayer:GetAttribute("ShdTerminalOpen") == true then
		return true
	end
	if not char or not char.Parent then
		return true
	end
	if char:GetAttribute(ATTR.InMenuTerminal) == true then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return true
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" or char:GetAttribute("RagdollState") == "FullRagdoll" then
		return true
	end
	local downed = char:GetAttribute(ATTR.DownedState)
	if typeof(downed) == "string" and downed ~= "" and downed ~= "None" then
		return true
	end
	return false
end

local function createArTargetBracketGui(anchor: BasePart, playerGui: Instance): (BillboardGui, TextLabel, TextLabel)
	local bill = Instance.new("BillboardGui")
	bill.Name = "ShdPulseThreatBracket"
	bill.Adornee = anchor
	bill.Size = UDim2.fromOffset(128, 114)
	bill.AlwaysOnTop = true
	bill.LightInfluence = 0
	bill.MaxDistance = 190
	bill.ResetOnSpawn = false
	bill.Parent = playerGui
	CollectionService:AddTag(bill, "ShdWorldBillboard")

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.new(0.5, 0, 0.36, 0)
	box.Size = UDim2.fromOffset(96, 92)
	box.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
	box.BackgroundTransparency = 0.72
	box.BorderSizePixel = 0
	box.Parent = bill

	-- Valorant-style snap-in ping animation when threat is first detected by the scan wave
	TweenService:Create(box, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(66, 62),
		BackgroundTransparency = 0.94,
	}):Play()

	-- 4 corner L-brackets around the scanned threat
	local corners = {
		{ Pos = UDim2.new(0, 0, 0, 0), Anc = Vector2.new(0, 0), W = 12, H = 2 },
		{ Pos = UDim2.new(0, 0, 0, 0), Anc = Vector2.new(0, 0), W = 2, H = 12 },
		{ Pos = UDim2.new(1, 0, 0, 0), Anc = Vector2.new(1, 0), W = 12, H = 2 },
		{ Pos = UDim2.new(1, 0, 0, 0), Anc = Vector2.new(1, 0), W = 2, H = 12 },
		{ Pos = UDim2.new(0, 0, 1, 0), Anc = Vector2.new(0, 1), W = 12, H = 2 },
		{ Pos = UDim2.new(0, 0, 1, 0), Anc = Vector2.new(0, 1), W = 2, H = 12 },
		{ Pos = UDim2.new(1, 0, 1, 0), Anc = Vector2.new(1, 1), W = 12, H = 2 },
		{ Pos = UDim2.new(1, 0, 1, 0), Anc = Vector2.new(1, 1), W = 2, H = 12 },
	}
	for i, c in corners do
		local f = Instance.new("Frame")
		f.Name = "Corner_" .. tostring(i)
		f.AnchorPoint = c.Anc
		f.Position = c.Pos
		f.Size = UDim2.fromOffset(c.W, c.H)
		f.BackgroundColor3 = ShdUiTheme.Colors.SignalOrange
		f.BorderSizePixel = 0
		f.Parent = box
	end

	local tagLbl = Instance.new("TextLabel")
	tagLbl.AnchorPoint = Vector2.new(0.5, 1)
	tagLbl.Position = UDim2.new(0.5, 0, 1, -18)
	tagLbl.Size = UDim2.new(1, 0, 0, 16)
	tagLbl.BackgroundTransparency = 1
	tagLbl.FontFace = ShdUiTheme.Fonts.Mono
	tagLbl.TextSize = 13
	tagLbl.TextColor3 = ShdUiTheme.Colors.SignalOrange
	tagLbl.Text = "SCAN 00m"
	ShdUiTheme.StyleHoloText(tagLbl)
	tagLbl.Parent = bill

	-- Placed cleanly at bottom below bracket & distance tag so monster HP bar never covers it
	local warnLbl = Instance.new("TextLabel")
	warnLbl.Name = "SpottedWarnTriangle"
	warnLbl.AnchorPoint = Vector2.new(0.5, 1)
	warnLbl.Position = UDim2.new(0.5, 0, 1, 0)
	warnLbl.Size = UDim2.new(1, 0, 0, 18)
	warnLbl.BackgroundTransparency = 1
	warnLbl.FontFace = ShdUiTheme.Fonts.Heavy
	warnLbl.TextSize = 14
	warnLbl.TextColor3 = ShdUiTheme.Colors.CriticalRed
	warnLbl.Text = "▲ SPOTTED"
	warnLbl.Visible = false
	ShdUiTheme.StyleHoloText(warnLbl)
	warnLbl.Parent = bill

	return bill, tagLbl, warnLbl
end

export type PooledBurstSlot = {
	Part: Part,
	Active: boolean,
	Origin: Vector3,
	Elapsed: number,
	Duration: number,
	StartDia: number,
	EndDia: number,
}

export type PooledSparkSlot = {
	Part: Part,
	Active: boolean,
	Origin: Vector3,
	TargetOffset: Vector3,
	Elapsed: number,
	Duration: number,
}

export type PooledDamageSlot = {
	Anchor: Part,
	Bill: BillboardGui,
	Label: TextLabel,
	Active: boolean,
	StartPos: Vector3,
	Elapsed: number,
	Duration: number,
}


return {
	getMonsterAnchorPart = getMonsterAnchorPart,
	setGroundFilter = setGroundFilter,
	alignToSurface = alignToSurface,
	isCharacterBlockedFromFocus = isCharacterBlockedFromFocus,
	createArTargetBracketGui = createArTargetBracketGui,
}
