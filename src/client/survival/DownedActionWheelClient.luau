--!strict

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local RigUtils = require(Shared:WaitForChild("RigUtils"))
local SurvivalShared = Shared:WaitForChild("survival")
local MedicalConfig = require(SurvivalShared:WaitForChild("MedicalConfig"))
local SurvivalTypes = require(SurvivalShared:WaitForChild("SurvivalTypes"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))
local OutlawMarker = require(UiFolder:WaitForChild("OutlawMarker"))
local SpatialProjector = require(UiFolder:WaitForChild("SpatialProjector"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))

type DownedAction = SurvivalTypes.DownedAction
type DownedEventKind = SurvivalTypes.DownedEventKind
type SurvivalRemoteBundle = SurvivalTypes.SurvivalRemoteBundle

export type DownedActionWheelOptions = {
	OnFinisherStarted: ((
		actorChar: Model,
		victimChar: Model,
		style: string,
		durationSec: number,
		impactDelaySec: number,
		approachSec: number,
		targetPartName: string
	) -> ())?,
	OnFinisherCameraKick: ((dirWorld: Vector3, intensity: number, fovPunchDeg: number?) -> ())?,
	HasExternalInteractPriority: (() -> boolean)?,
	OnVictimRevived: ((victimChar: Model) -> ())?,
}

export type DownedActionWheelClient = {
	Destroy: (self: DownedActionWheelClient) -> (),
}

type WheelSlotWidgets = {
	Action: DownedAction,
	KeyCode: Enum.KeyCode,
	Button: TextButton,
	Fill: Frame,
	Stroke: UIStroke,
	TitleLabel: TextLabel,
	SubtextLabel: TextLabel?,
	BaseColor: Color3,
}

type WheelRig = {
	Root: Frame,
	HubStatus: TextLabel,
	HubName: TextLabel,
	VictimHpBar: Frame,
	Slots: { [DownedAction]: WheelSlotWidgets },
}

local DownedActionWheelClient = {}

local localPlayer = Players.LocalPlayer
local ATTR = SurvivalTypes.Attributes
local DOWNED = MedicalConfig.DownedActions
local FINISHER = MedicalConfig.Finisher

-- One row above the weapon dock: header, then up to four 64px hold buttons
local MOBILE_BTN_W = 64
local MOBILE_ROW_H = 44
local MOBILE_GAP = 6
local MOBILE_MIN_W = 180
local MOBILE_ACTION_TOP = 32
local MOBILE_ACTION_ORDER: { DownedAction } = { "Execute", "Revive", "Carry", "Rob" }

-- SHD Obsidian + Signal Orange FUI palette (WCAG AA contrast >= 4.5:1)
local COLOR_BG = ShdUiTheme.Colors.Obsidian
local COLOR_SURFACE = ShdUiTheme.Colors.Surface
local COLOR_BORDER = ShdUiTheme.Colors.Hairline
local COLOR_TEXT = ShdUiTheme.Colors.TextPrimary
local COLOR_CRIMSON_BG = ShdUiTheme.Colors.CriticalBg
local COLOR_CRIMSON_BORDER = ShdUiTheme.Colors.CriticalRed
local COLOR_CRIMSON_FILL = ShdUiTheme.Colors.CriticalRed
local COLOR_EMERALD = ShdUiTheme.Colors.SafeEmerald
local COLOR_SKY = ShdUiTheme.Colors.PostureCyan
local COLOR_AMBER = ShdUiTheme.Colors.SignalOrange

-- Matches the server, which rejects a Confirm sent before this much hold time
local HOLD_SEC_BY_ACTION: { [string]: number } = table.freeze({
	Revive = DOWNED.ReviveHoldSec,
	Carry = DOWNED.CarryHoldSec,
	Rob = DOWNED.RobHoldSec,
	Execute = DOWNED.ExecuteHoldSec,
})

local getTorso = SwordAudioClient.GetCharacterAnchorPart

local function horizontalDistance(a: Vector3, b: Vector3): (number, number)
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz), math.abs(a.Y - b.Y)
end

local function isLocalActorReady(char: Model?): boolean
	if not char or not char:IsDescendantOf(Workspace) then
		return false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	if char:GetAttribute(LimbConfig.IsDeadAttribute) == true or char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return false
	end
	if char:GetAttribute("ActiveRagdollMode") == "FullRagdoll" then
		return false
	end
	if char:GetAttribute(ATTR.IsCarrying) == true or char:GetAttribute(ATTR.FinisherActive) == true then
		return false
	end
	local downed = char:GetAttribute(ATTR.DownedState)
	if typeof(downed) == "string" and downed ~= "None" then
		return false
	end
	return true
end

local function getTargetHealthRatio(candidate: Model): number
	local attr = candidate:GetAttribute(LimbConfig.VitalityRatioAttribute)
	if typeof(attr) == "number" then
		return math.clamp(attr, 0.0, 1.0)
	end
	local hum = candidate:FindFirstChildOfClass("Humanoid")
	if hum and hum.MaxHealth > 0 then
		return math.clamp(hum.Health / hum.MaxHealth, 0.0, 1.0)
	end
	return 1.0
end

-- Show HUD only for helpless targets below 30% HP (Execute & Rob further require < 25% HP)
local function isVictimDownedEligible(localChar: Model, candidate: Model): boolean
	if candidate == localChar or not candidate:IsDescendantOf(Workspace) then
		return false
	end
	local hum = candidate:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	if candidate:GetAttribute(LimbConfig.IsDeadAttribute) == true or candidate:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true then
		return false
	end
	local lockOwner = candidate:GetAttribute(ATTR.DownedLockOwner)
	if typeof(lockOwner) == "string" and lockOwner ~= "" then
		return false
	end
	local carriedBy = candidate:GetAttribute(ATTR.BeingCarriedBy)
	if typeof(carriedBy) == "string" and carriedBy ~= "" then
		return false
	end
	if getTargetHealthRatio(candidate) >= DOWNED.CarryReviveMaxHealthRatio then
		return false
	end
	local downed = candidate:GetAttribute(ATTR.DownedState)
	local isDowned = typeof(downed) == "string" and downed ~= "None"
	local isRagdolled = candidate:GetAttribute("ActiveRagdollMode") == "FullRagdoll"
	return isDowned or isRagdolled
end

local function spawnFinisherBladeSweep(
	actorChar: Model,
	victim: Model,
	style: MedicalConfig.FinisherStyle,
	effect: MedicalConfig.FinisherHitEffect
)
	if effect ~= "Decap" and effect ~= "SeverArm" and effect ~= "FleshLight" and effect ~= "FleshRip" then
		return
	end
	local actorTorso = getTorso(actorChar)
	local headInst = victim:FindFirstChild("Head")
	local useHead = effect == "Decap" or effect == "FleshRip"
	local anchor: BasePart? = if useHead and headInst and headInst:IsA("BasePart") then headInst else getTorso(victim)
	if not anchor then
		return
	end

	local forward = Vector3.new(0, 0, -1)
	if actorTorso then
		local delta = anchor.Position - actorTorso.Position
		local flat = Vector3.new(delta.X, 0.0, delta.Z)
		if flat.Magnitude > 0.15 then
			forward = flat.Unit
		else
			local look = actorTorso.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0.0, look.Z)
			if flatLook.Magnitude > 1e-4 then
				forward = flatLook.Unit
			end
		end
	end

	local leftMirror = if actorChar:GetAttribute(ATTR.MeleeHand) == "Left" then -1.0 else 1.0
	local centerPos = anchor.Position + Vector3.new(0, 0.32, 0)
	local baseCF = CFrame.lookAt(centerPos, centerPos + forward, Vector3.yAxis)

	local startAngle: CFrame
	local endAngle: CFrame
	local arcSize: Vector3
	local arcColor: Color3
	if style == "BladeGuillotine" and effect == "Decap" then
		startAngle = CFrame.Angles(math.rad(58), 0, math.rad(88))
		endAngle = CFrame.Angles(math.rad(-58), 0, math.rad(88))
		arcSize = Vector3.new(5.4, 0.20, 1.70)
		arcColor = Color3.fromRGB(246, 72, 54)
	elseif effect == "SeverArm" then
		startAngle = CFrame.Angles(math.rad(-22), math.rad(42 * leftMirror), math.rad(-18 * leftMirror))
		endAngle = CFrame.Angles(math.rad(-22), math.rad(-44 * leftMirror), math.rad(-12 * leftMirror))
		arcSize = Vector3.new(4.6, 0.16, 1.45)
		arcColor = Color3.fromRGB(232, 58, 52)
	elseif effect == "FleshRip" then
		startAngle = CFrame.Angles(math.rad(-18), math.rad(28 * leftMirror), math.rad(-20 * leftMirror))
		endAngle = CFrame.Angles(math.rad(10), math.rad(-52 * leftMirror), math.rad(-12 * leftMirror))
		arcSize = Vector3.new(4.8, 0.16, 1.45)
		arcColor = Color3.fromRGB(228, 66, 54)
	elseif effect == "Decap" then
		startAngle = CFrame.Angles(math.rad(-22), math.rad(-44 * leftMirror), math.rad(26 * leftMirror))
		endAngle = CFrame.Angles(math.rad(-22), math.rad(48 * leftMirror), math.rad(18 * leftMirror))
		arcSize = Vector3.new(5.2, 0.19, 1.65)
		arcColor = Color3.fromRGB(244, 56, 50)
	else
		startAngle = CFrame.Angles(math.rad(-24), math.rad(-38 * leftMirror), math.rad(24 * leftMirror))
		endAngle = CFrame.Angles(math.rad(-24), math.rad(42 * leftMirror), math.rad(18 * leftMirror))
		arcSize = Vector3.new(4.3, 0.14, 1.30)
		arcColor = Color3.fromRGB(224, 232, 240)
	end

	local arc = Instance.new("Part")
	arc.Name = "FinisherBladeSweepVfx"
	arc.Anchored = true
	arc.CanCollide = false
	arc.CanQuery = false
	arc.CanTouch = false
	arc.CastShadow = false
	arc.Material = Enum.Material.Neon
	arc.Color = arcColor
	arc.Transparency = 0.16
	arc.Size = arcSize
	arc.CFrame = baseCF * startAngle
	arc.Parent = Workspace
	TweenService:Create(arc, TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = baseCF * endAngle,
		Size = Vector3.new(arcSize.X * 1.18, 0.04, arcSize.Z * 1.12),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(arc, 0.21)
end

local function spawnFinisherHitVfx(victim: Model, effect: MedicalConfig.FinisherHitEffect)
	local headInst = victim:FindFirstChild("Head")
	local useHead = effect == "Decap" or effect == "GunExec" or effect == "PommelBash" or effect == "StompFirst" or effect == "StompLethal"
	local anchor: BasePart? = if useHead and headInst and headInst:IsA("BasePart") then headInst else getTorso(victim)
	if not anchor then
		return
	end
	local pos = anchor.Position

	local isBlunt = effect == "PommelBash" or effect == "StompFirst" or effect == "StompLethal" or effect == "PuntKick" or effect == "BootPullout"
	local ring = Instance.new("Part")
	ring.Name = "FinisherImpactRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = if effect == "Decap" or effect == "SeverArm"
		then Color3.fromRGB(228, 38, 36)
		elseif effect == "GunExec" then Color3.fromRGB(255, 214, 112)
		elseif isBlunt then Color3.fromRGB(224, 210, 186)
		else Color3.fromRGB(196, 30, 34)
	ring.Transparency = 0.22
	local endDiam = if effect == "Decap" or effect == "PuntKick" or effect == "StompLethal" then 5.4 else 3.6
	ring.Size = Vector3.new(0.12, 0.85, 0.85)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.04, endDiam, endDiam),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(ring, 0.28)

	if effect == "FleshStab" then
		local thrust = Instance.new("Part")
		thrust.Name = "FinisherPlungeArc"
		thrust.Anchored = true
		thrust.CanCollide = false
		thrust.CanQuery = false
		thrust.CanTouch = false
		thrust.CastShadow = false
		thrust.Material = Enum.Material.Neon
		thrust.Color = Color3.fromRGB(218, 38, 40)
		thrust.Transparency = 0.14
		thrust.Size = Vector3.new(0.22, 3.4, 0.72)
		thrust.CFrame = CFrame.new(pos + Vector3.new(0, 1.0, 0)) * CFrame.Angles(math.rad(12), math.random() * math.pi, 0)
		thrust.Parent = Workspace
		TweenService:Create(thrust, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(math.rad(12), math.random() * math.pi, 0),
			Size = Vector3.new(0.06, 4.0, 0.95),
			Transparency = 1.0,
		}):Play()
		Debris:AddItem(thrust, 0.24)
	elseif effect == "GunExec" then
		local flash = Instance.new("Part")
		flash.Name = "FinisherGunFlash"
		flash.Shape = Enum.PartType.Ball
		flash.Anchored = true
		flash.CanCollide = false
		flash.CanQuery = false
		flash.CanTouch = false
		flash.CastShadow = false
		flash.Material = Enum.Material.Neon
		flash.Color = Color3.fromRGB(255, 238, 168)
		flash.Transparency = 0.06
		flash.Size = Vector3.new(0.9, 0.9, 0.9)
		flash.Position = pos + Vector3.new(0, 0.25, 0)
		flash.Parent = Workspace
		TweenService:Create(flash, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(2.8, 2.8, 2.8),
			Transparency = 1.0,
		}):Play()
		Debris:AddItem(flash, 0.22)
	end

	local dropCount = if effect == "Decap"
		then 14
		elseif effect == "SeverArm" or effect == "FleshStab" or effect == "BootPullout" then 10
		elseif effect == "StompLethal" or effect == "PuntKick" then 8
		else 6
	for i = 1, dropCount do
		local drop = Instance.new("Part")
		drop.Name = "FinisherImpactDrop"
		drop.Anchored = true
		drop.CanCollide = false
		drop.CanQuery = false
		drop.CanTouch = false
		drop.CastShadow = false
		drop.Material = Enum.Material.SmoothPlastic
		if isBlunt and i <= 4 then
			drop.Color = Color3.fromRGB(205, 194, 174)
		else
			drop.Color = if (i % 2) == 0 then Color3.fromRGB(168, 22, 26) else Color3.fromRGB(122, 10, 14)
		end
		drop.Size = Vector3.new(0.17, 0.17, 0.17)
		drop.Position = pos + Vector3.new(0, 0.22, 0)
		drop.Parent = Workspace
		local angle = (i / dropCount) * math.pi * 2.0 + math.random() * 0.4
		local radius = 1.4 + math.random() * (if effect == "PuntKick" or effect == "Decap" then 2.8 else 2.0)
		local targetPos = pos + Vector3.new(math.cos(angle) * radius, 0.30 + math.random() * 1.4, math.sin(angle) * radius)
		TweenService:Create(drop, TweenInfo.new(0.22 + (i % 3) * 0.04, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = targetPos,
			Size = Vector3.new(0.03, 0.03, 0.03),
			Transparency = 1.0,
		}):Play()
		Debris:AddItem(drop, 0.34)
	end
end

local function spawnHealPulseOnActor(actorChar: Model)
	local torso = getTorso(actorChar)
	if not torso then
		return
	end
	local aura = Instance.new("Part")
	aura.Name = "FinisherHealRing"
	aura.Shape = Enum.PartType.Cylinder
	aura.Anchored = true
	aura.CanCollide = false
	aura.CanQuery = false
	aura.CanTouch = false
	aura.CastShadow = false
	aura.Material = Enum.Material.Neon
	aura.Color = COLOR_EMERALD
	aura.Transparency = 0.28
	aura.Size = Vector3.new(0.12, 2.2, 2.2)
	aura.CFrame = CFrame.new(torso.Position - Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
	aura.Parent = Workspace
	TweenService:Create(aura, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(torso.Position + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.pi * 0.5),
		Size = Vector3.new(0.06, 4.0, 4.0),
		Transparency = 1.0,
	}):Play()
	Debris:AddItem(aura, 0.5)
end

local function makeSlotButton(
	parent: Instance,
	action: DownedAction,
	keyLabel: string,
	title: string,
	subtext: string?,
	pos: UDim2,
	size: UDim2,
	bgColor: Color3,
	borderColor: Color3,
	fillColor: Color3,
	isMobileLayout: boolean
): (TextButton, Frame, UIStroke, TextLabel, TextLabel?)
	local btn = Instance.new("TextButton")
	btn.Name = "WheelSlot_" .. action
	btn.Position = pos
	btn.Size = size
	btn.BackgroundColor3 = bgColor
	btn.BackgroundTransparency = if action == "Execute" then 0.24 else 0.42
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.ClipsDescendants = true
	btn.Text = ""
	btn.ZIndex = 4
	btn.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.0
	stroke.Transparency = 0.42
	stroke.Color = borderColor
	stroke.Parent = btn

	ShdUiTheme.AddLeftAccent(btn, fillColor, 3)
	if action == "Execute" then
		ShdUiTheme.AddHazardStripes(btn, COLOR_CRIMSON_BORDER, 0.78, 10)
	end

	local fill = Instance.new("Frame")
	fill.Name = "HoldFill"
	fill.Position = UDim2.fromScale(0, 0)
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = fillColor
	fill.BackgroundTransparency = 0.50
	fill.BorderSizePixel = 0
	fill.ZIndex = 5
	fill.Parent = btn

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.ZIndex = 6
	content.Parent = btn

	local header = Instance.new("TextLabel")
	header.Name = "Title"
	header.Position = UDim2.fromOffset(10, 0)
	header.Size = UDim2.new(1, if subtext then -74 else -14, 1, 0)
	header.BackgroundTransparency = 1
	header.FontFace = ShdUiTheme.Fonts.Mono
	header.TextSize = 14
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = COLOR_TEXT
	header.Text = if isMobileLayout then string.upper(title) else ("[" .. keyLabel .. "] " .. string.upper(title))
	header.ZIndex = 6
	ShdUiTheme.StyleHoloText(header)
	header.Parent = content
	if isMobileLayout then
		header.Position = UDim2.fromOffset(3, 0)
		header.Size = UDim2.new(1, -3, 1, 0)
		header.TextSize = 12
		header.TextXAlignment = Enum.TextXAlignment.Center
	end

	local subLabel: TextLabel? = nil
	if subtext then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtext"
		sub.AnchorPoint = Vector2.new(1, 0)
		sub.Position = UDim2.new(1, -8, 0, 0)
		-- No room for the bonus text on a 64px mobile button
		sub.Size = if isMobileLayout then UDim2.fromOffset(0, 0) else UDim2.fromOffset(66, size.Y.Offset)
		sub.TextTransparency = if isMobileLayout then 1 else 0
		sub.BackgroundTransparency = 1
		sub.FontFace = ShdUiTheme.Fonts.Mono
		sub.TextSize = 13
		sub.TextXAlignment = Enum.TextXAlignment.Right
		sub.TextColor3 = COLOR_EMERALD
		sub.Text = subtext
		sub.ZIndex = 6
		ShdUiTheme.StyleHoloText(sub)
		sub.Parent = content
		subLabel = sub
	end

	return btn, fill, stroke, header, subLabel
end

local function buildWheelRig(parent: Instance, isMobileLayout: boolean): WheelRig
	local panelW = if isMobileLayout then MOBILE_MIN_W else 224
	local rowH = if isMobileLayout then MOBILE_ROW_H else 44
	local totalH = if isMobileLayout then MOBILE_ACTION_TOP + MOBILE_ROW_H else 34 + rowH * 3 + 18

	local root = Instance.new("Frame")
	root.Name = if isMobileLayout then "MobileDownedCalloutCluster" else "DesktopDownedCalloutCluster"
	if isMobileLayout then
		root.AnchorPoint = Vector2.new(0.5, 1)
		root.Position = UDim2.new(0.5, 0, 1, -MobileHudLayout.RowBottom)
	else
		root.Position = UDim2.fromOffset(0, 0)
	end
	-- Frameless floating holographic cluster (no opaque outer box; each action bar floats cleanly)
	root.Size = UDim2.fromOffset(panelW, totalH)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Visible = false
	root.ZIndex = 4
	root.Parent = parent

	local headerBar = ShdUiTheme.CreateSmokeScrim(
		root,
		"VictimHeader",
		UDim2.new(1, -12, 0, 24),
		UDim2.fromOffset(6, 5),
		0.32,
		0.82
	)
	headerBar.ZIndex = 5
	ShdUiTheme.AddLeftAccent(headerBar, COLOR_AMBER, 2)

	local hubName = Instance.new("TextLabel")
	hubName.Name = "TargetName"
	hubName.Position = UDim2.fromOffset(6, 2)
	hubName.Size = UDim2.new(0.56, -6, 0, 16)
	hubName.BackgroundTransparency = 1
	hubName.FontFace = ShdUiTheme.Fonts.Bold
	hubName.TextSize = 13
	hubName.TextTruncate = Enum.TextTruncate.AtEnd
	hubName.TextXAlignment = Enum.TextXAlignment.Left
	hubName.TextColor3 = COLOR_TEXT
	hubName.Text = "TARGET"
	hubName.ZIndex = 6
	hubName.Parent = headerBar

	local hubStatus = Instance.new("TextLabel")
	hubStatus.Name = "Status"
	hubStatus.AnchorPoint = Vector2.new(1, 0)
	hubStatus.Position = UDim2.new(1, -6, 0, 2)
	hubStatus.Size = UDim2.new(0.44, -6, 0, 16)
	hubStatus.BackgroundTransparency = 1
	hubStatus.FontFace = ShdUiTheme.Fonts.Mono
	hubStatus.TextSize = 13
	hubStatus.TextXAlignment = Enum.TextXAlignment.Right
	hubStatus.TextColor3 = COLOR_CRIMSON_BORDER
	hubStatus.Text = "DOWNED"
	hubStatus.ZIndex = 6
	hubStatus.Parent = headerBar

	local hpTrack = Instance.new("Frame")
	hpTrack.Position = UDim2.new(0, 0, 1, -3)
	hpTrack.Size = UDim2.new(1, 0, 0, 3)
	hpTrack.BackgroundColor3 = ShdUiTheme.Colors.TrackDark
	hpTrack.BorderSizePixel = 0
	hpTrack.ZIndex = 6
	hpTrack.Parent = headerBar

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(0.25, 1)
	hpFill.BackgroundColor3 = COLOR_CRIMSON_BORDER
	hpFill.BorderSizePixel = 0
	hpFill.ZIndex = 7
	hpFill.Parent = hpTrack

	local fullRowSize = UDim2.fromOffset(panelW - 12, rowH)
	local halfW = math.floor((panelW - 16) * 0.5)
	local halfRowSize = UDim2.fromOffset(halfW, rowH)

	local y1 = 33
	local y2 = y1 + rowH + 4
	local y3 = y2 + rowH + 4

	local finBtn, finFill, finStroke, finTitle, finSub = makeSlotButton(
		root,
		"Execute",
		"Y",
		"Finisher",
		string.format("+%d HP", math.floor(FINISHER.HealVitality + 0.5)),
		UDim2.fromOffset(6, y1),
		fullRowSize,
		COLOR_CRIMSON_BG,
		COLOR_CRIMSON_BORDER,
		COLOR_CRIMSON_FILL,
		isMobileLayout
	)
	local revBtn, revFill, revStroke, revTitle, revSub = makeSlotButton(
		root,
		"Revive",
		"E",
		"Revive",
		"+STITCH",
		UDim2.fromOffset(6, y2),
		fullRowSize,
		COLOR_SURFACE,
		COLOR_BORDER,
		COLOR_EMERALD,
		isMobileLayout
	)
	if revSub then
		revSub.Visible = false
	end
	local carBtn, carFill, carStroke, carTitle, carSub = makeSlotButton(
		root,
		"Carry",
		"L",
		"Drag",
		nil,
		UDim2.fromOffset(6, y3),
		halfRowSize,
		COLOR_SURFACE,
		COLOR_BORDER,
		COLOR_SKY,
		isMobileLayout
	)
	local robBtn, robFill, robStroke, robTitle, robSub = makeSlotButton(
		root,
		"Rob",
		"T",
		"Rob",
		nil,
		UDim2.fromOffset(6 + halfW + 4, y3),
		halfRowSize,
		COLOR_SURFACE,
		COLOR_BORDER,
		COLOR_AMBER,
		isMobileLayout
	)

	return {
		Root = root,
		HubStatus = hubStatus,
		HubName = hubName,
		VictimHpBar = hpFill,
		Slots = {
			Execute = {
				Action = "Execute",
				KeyCode = Enum.KeyCode.Y,
				Button = finBtn,
				Fill = finFill,
				Stroke = finStroke,
				TitleLabel = finTitle,
				SubtextLabel = finSub,
				BaseColor = COLOR_CRIMSON_BORDER,
			},
			Revive = {
				Action = "Revive",
				KeyCode = Enum.KeyCode.E,
				Button = revBtn,
				Fill = revFill,
				Stroke = revStroke,
				TitleLabel = revTitle,
				SubtextLabel = revSub,
				BaseColor = COLOR_BORDER,
			},
			Carry = {
				Action = "Carry",
				KeyCode = Enum.KeyCode.L,
				Button = carBtn,
				Fill = carFill,
				Stroke = carStroke,
				TitleLabel = carTitle,
				SubtextLabel = carSub,
				BaseColor = COLOR_BORDER,
			},
			Rob = {
				Action = "Rob",
				KeyCode = Enum.KeyCode.T,
				Button = robBtn,
				Fill = robFill,
				Stroke = robStroke,
				TitleLabel = robTitle,
				SubtextLabel = robSub,
				BaseColor = COLOR_BORDER,
			},
		},
	}
end

local function layoutMobileActions(wheel: WheelRig)
	local visible: { TextButton } = {}
	for _, action in MOBILE_ACTION_ORDER do
		local slot = wheel.Slots[action]
		if slot and slot.Button.Visible then
			table.insert(visible, slot.Button)
		end
	end

	local rowW = math.max(0, #visible * (MOBILE_BTN_W + MOBILE_GAP) - MOBILE_GAP)
	local panelW = math.max(MOBILE_MIN_W, rowW)
	local x = math.floor((panelW - rowW) * 0.5)
	for _, button in visible do
		button.Position = UDim2.fromOffset(x, MOBILE_ACTION_TOP)
		button.Size = UDim2.fromOffset(MOBILE_BTN_W, MOBILE_ROW_H)
		x += MOBILE_BTN_W + MOBILE_GAP
	end

	wheel.Root.Size = UDim2.fromOffset(panelW, MOBILE_ACTION_TOP + MOBILE_ROW_H)
end

function DownedActionWheelClient.new(
	remotes: SurvivalRemoteBundle,
	options: DownedActionWheelOptions?
): DownedActionWheelClient
	local opts: DownedActionWheelOptions = options or {}
	local connections: { RBXScriptConnection } = {}
	local destroyed = false

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DownedActionWheelHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 18
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local healBanner = Instance.new("TextLabel")
	healBanner.Name = "FinisherHealBanner"
	healBanner.AnchorPoint = Vector2.new(0.5, 0)
	healBanner.Position = UDim2.new(0.5, 0, 0.22, 0)
	healBanner.Size = UDim2.fromOffset(0, 34)
	healBanner.AutomaticSize = Enum.AutomaticSize.X
	healBanner.BackgroundColor3 = ShdUiTheme.Colors.SmokeGlass
	healBanner.BackgroundTransparency = 0.36
	healBanner.FontFace = ShdUiTheme.Fonts.Bold
	healBanner.TextSize = 14
	healBanner.TextColor3 = COLOR_EMERALD
	healBanner.Text = "FINISHER +35 HP"
	healBanner.Visible = false
	healBanner.ZIndex = 20
	healBanner.Parent = screenGui
	if UiPlatform.IsMobileLayout() then
		MobileHudLayout.PlaceInBannerLane(healBanner, MobileHudLayout.BannerRow3)
	end

	local hbPad = Instance.new("UIPadding")
	hbPad.PaddingLeft = UDim.new(0, 14)
	hbPad.PaddingRight = UDim.new(0, 14)
	hbPad.Parent = healBanner
	healBanner.BorderSizePixel = 0
	healBanner.FontFace = ShdUiTheme.Fonts.Mono
	local hbStroke = Instance.new("UIStroke")
	hbStroke.Thickness = 1.2
	hbStroke.Color = COLOR_EMERALD
	hbStroke.Parent = healBanner

	-- Both Desktop 2.5D Spatial Leader-Line Callout and Mobile Screen-Space Callout live inside screenGui
	local desktopWheel = buildWheelRig(screenGui, false)
	local mobileWheel = buildWheelRig(screenGui, true)
	local allWheels: { WheelRig } = { desktopWheel, mobileWheel }
	local calloutLeader = SpatialProjector.NewLeaderLine(screenGui, COLOR_AMBER, 3)
	calloutLeader:SetVisible(false)
	local calloutSpring = SpatialProjector.NewSpring2D(26.0)
	local springTargetModel: Model? = nil

	local lastInputWasTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	table.insert(
		connections,
		UserInputService.LastInputTypeChanged:Connect(function(lastType: Enum.UserInputType)
			if lastType == Enum.UserInputType.Touch then
				lastInputWasTouch = true
			elseif
				lastType == Enum.UserInputType.Keyboard
				or lastType == Enum.UserInputType.MouseMovement
				or lastType == Enum.UserInputType.MouseButton1
			then
				lastInputWasTouch = false
			end
		end)
	)

	local activeTarget: Model? = nil
	local holdingAction: DownedAction? = nil
	local holdStartedAt = 0.0
	local holdTarget: Model? = nil
	local healBannerHideAt = 0.0

	local function resetAllFills()
		for _, wheel in allWheels do
			for _, slot in wheel.Slots do
				slot.Fill.Size = UDim2.fromScale(0, 1)
				slot.Stroke.Color = slot.BaseColor
			end
		end
	end

	local function clearLocalHoldLoopAudio()
		local localChar = localPlayer.Character
		if localChar then
			if localChar:GetAttribute("LocalHoldLoopAction") ~= "" then
				localChar:SetAttribute("LocalHoldLoopAction", "")
			end
			SwordAudioClient.StopCharacterActionAudio(localChar)
		end
	end

	local function cancelHold(notifyServer: boolean)
		if holdingAction == nil then
			return
		end
		local wasLooping = holdingAction == "Revive" or holdingAction == "Rob"
		holdingAction = nil
		holdTarget = nil
		resetAllFills()
		if wasLooping then
			clearLocalHoldLoopAudio()
		end
		if notifyServer then
			remotes.DownedInteract:FireServer("HoldCancel")
		end
	end

	local function isActionAvailable(action: DownedAction, target: Model): boolean
		local hpRatio = getTargetHealthRatio(target)
		local localChar = localPlayer.Character
		local inShelter = (localChar ~= nil and localChar:GetAttribute(ATTR.CurrentZone) == "SafeShelter")
			or target:GetAttribute(ATTR.CurrentZone) == "SafeShelter"
		local targetPlayer = Players:GetPlayerFromCharacter(target)
		if inShelter and targetPlayer then
			inShelter = OutlawMarker.GetBounty(targetPlayer) == nil and OutlawMarker.GetBounty(localPlayer) == nil
		end
		local downedState = target:GetAttribute(ATTR.DownedState)
		local isDowned = typeof(downedState) == "string" and downedState ~= "None"
		local sameParty = localChar ~= nil and RigUtils.AreInSameParty(localChar, target)
		if action == "Execute" then
			return isDowned and not inShelter and not sameParty and hpRatio < DOWNED.ExecuteMaxHealthRatio
		elseif action == "Rob" then
			return isDowned and not inShelter and not sameParty and target:GetAttribute(ATTR.DownedRobbed) ~= true and hpRatio < DOWNED.RobMaxHealthRatio
		end
		return hpRatio < DOWNED.CarryReviveMaxHealthRatio
	end

	local function beginHold(action: DownedAction)
		local target = activeTarget
		if not target or not isActionAvailable(action, target) then
			return
		end
		if holdingAction == action and holdTarget == target then
			return
		end
		cancelHold(holdingAction ~= nil)
		holdingAction = action
		holdTarget = target
		holdStartedAt = os.clock()
		if (action == "Revive" or action == "Rob") and localPlayer.Character then
			localPlayer.Character:SetAttribute("LocalHoldLoopAction", action)
		end
		remotes.DownedInteract:FireServer("HoldStart", action, target)
	end

	for _, wheel in allWheels do
		for action, slot in wheel.Slots do
			slot.Button.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					beginHold(action)
				end
			end)
			slot.Button.InputEnded:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					if holdingAction == action then
						cancelHold(true)
					end
				end
			end)
		end
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if
				gameProcessed
				or GuiService.MenuIsOpen
				or UserInputService:GetFocusedTextBox() ~= nil
				or localPlayer:GetAttribute("ShdTerminalOpen") == true
			then
				return
			end
			if not activeTarget then
				return
			end
			-- Yield [E] cleanly when LimbReattachClient owns an active floor pickup or carried-limb reattach prompt
			if input.KeyCode == Enum.KeyCode.E and opts.HasExternalInteractPriority and opts.HasExternalInteractPriority() then
				return
			end
			for action, slot in desktopWheel.Slots do
				if input.KeyCode == slot.KeyCode then
					beginHold(action)
					return
				end
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if holdingAction == nil then
				return
			end
			local curSlot = desktopWheel.Slots[holdingAction]
			if curSlot and input.KeyCode == curSlot.KeyCode then
				cancelHold(true)
			end
		end)
	)

	table.insert(
		connections,
		remotes.DownedInteract.OnClientEvent:Connect(function(kind: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown, a6: unknown, a7: unknown)
			if kind == "FinisherStart" then
				local actorChar = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
				local victimChar = if typeof(a2) == "Instance" and a2:IsA("Model") then a2 :: Model else nil
				local style = MedicalConfig.NormalizeFinisherStyle(a3)
				local spec = MedicalConfig.GetFinisherSpec(style)
				local durationSec = if typeof(a4) == "number" then a4 else spec.DurationSec
				local impactDelaySec = if typeof(a5) == "number" then a5 else MedicalConfig.GetFinisherLethalDelay(spec)
				local approachSec = if typeof(a6) == "number" then a6 else 0.0
				local targetPartName = if typeof(a7) == "string" and a7 ~= "" then a7 else spec.TargetPartName
				if not actorChar or not victimChar then
					return
				end

				if opts.OnFinisherStarted then
					opts.OnFinisherStarted(actorChar, victimChar, style, durationSec, impactDelaySec, approachSec, targetPartName)
				end

				local function isActorActiveNow(): boolean
					if destroyed or not actorChar.Parent then
						return false
					end
					local hum = actorChar:FindFirstChildOfClass("Humanoid")
					if not hum or hum.Health <= 0 then
						return false
					end
					return actorChar:GetAttribute("ActiveRagdollMode") ~= "FullRagdoll"
				end

				for hitIdx, hit in spec.Hits do
					local hitAt = approachSec + hit.DelaySec
					if hit.SwingLeadSec and hit.SwingLeadSec > 0.0 then
						local swingDelay = math.max(0.02, hitAt - hit.SwingLeadSec)
						task.delay(swingDelay, function()
							if not isActorActiveNow() then
								return
							end
							local aTorso = getTorso(actorChar)
							if aTorso then
								if hit.Effect == "PuntKick" then
									SwordAudioClient.PlayDodgeWhoosh(aTorso.Position)
								else
									SwordAudioClient.PlaySwing(aTorso.Position + Vector3.new(0, 0.6, 0), hit.IsLethal or hit.Effect ~= "FleshLight", math.min(hitIdx, 3))
									if victimChar.Parent then
										spawnFinisherBladeSweep(actorChar, victimChar, style, hit.Effect)
									end
								end
							end
						end)
					end

					task.delay(hitAt, function()
						if not isActorActiveNow() then
							return
						end
						if victimChar.Parent then
							spawnFinisherHitVfx(victimChar, hit.Effect)
							local headInst = victimChar:FindFirstChild("Head")
							local useHead = hit.Effect == "Decap"
								or hit.Effect == "PommelBash"
								or hit.Effect == "StompFirst"
								or hit.Effect == "StompLethal"
								or hit.Effect == "GunExec"
							local impactAnchor: BasePart? = if useHead and headInst and headInst:IsA("BasePart")
								then headInst
								else getTorso(victimChar)
							if impactAnchor then
								local pos = impactAnchor.Position
								if hit.Effect == "FleshLight" or hit.Effect == "FleshRip" then
									SwordAudioClient.PlayFleshHit(pos, false, false)
								elseif hit.Effect == "FleshStab" then
									SwordAudioClient.PlayFleshStab(pos, true)
								elseif hit.Effect == "SeverArm" then
									SwordAudioClient.PlayArmSever(pos)
								elseif hit.Effect == "Decap" then
									SwordAudioClient.PlayDecapSever(pos)
								elseif hit.Effect == "BootPullout" then
									SwordAudioClient.PlayBootPullout(pos)
								elseif hit.Effect == "PommelBash" then
									SwordAudioClient.PlayPommelBash(pos)
								elseif hit.Effect == "StompFirst" then
									SwordAudioClient.PlayStompImpact(pos, false)
								elseif hit.Effect == "StompLethal" then
									SwordAudioClient.PlayStompImpact(pos, true)
								elseif hit.Effect == "PuntKick" then
									SwordAudioClient.PlayPuntKick(pos)
								elseif hit.Effect == "GunExec" then
									local execWeaponId: string? = nil
									local toolInst = actorChar:FindFirstChildOfClass("Tool")
									if toolInst then
										local rawWid = toolInst:GetAttribute("WeaponId")
										execWeaponId = if typeof(rawWid) == "string" and rawWid ~= "" then rawWid else toolInst.Name
									end
									SwordAudioClient.PlayGunExecFinisher(pos, execWeaponId)
								end
							end
						end
						if actorChar == localPlayer.Character and opts.OnFinisherCameraKick then
							local aTorso = getTorso(actorChar)
							local vTorso = getTorso(victimChar)
							local dir = if aTorso and vTorso and (vTorso.Position - aTorso.Position).Magnitude > 0.1
								then (vTorso.Position - aTorso.Position).Unit
								else Vector3.new(0, -1, 0)
							opts.OnFinisherCameraKick(dir, hit.CameraIntensity, hit.FovPunchDeg)
						end
					end)
				end
			elseif kind == "FinisherHeal" then
				local actorChar = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
				local vitGained = if typeof(a2) == "number" then a2 else 0
				local bleedCured = a3 == true
				local limbName = if typeof(a4) == "string" then a4 else ""
				local limbGained = if typeof(a5) == "number" then a5 else 0
				if not actorChar then
					return
				end
				spawnHealPulseOnActor(actorChar)
				local aTorso = getTorso(actorChar)
				SwordAudioClient.PlayFinisherHealBurst(
					if aTorso then aTorso.Position else nil,
					actorChar == localPlayer.Character
				)
				if actorChar == localPlayer.Character then
					local chunks: { string } = { string.format("FINISHER +%d HP", math.max(vitGained, math.floor(FINISHER.HealVitality))) }
					if bleedCured then
						table.insert(chunks, "BLEED CURED")
					end
					if limbName ~= "" and limbGained > 0 then
						table.insert(chunks, string.format("+%d %s", limbGained, string.upper(limbName)))
					end
					healBanner.Text = table.concat(chunks, " | ")
					healBanner.Visible = true
					healBannerHideAt = os.clock() + 2.2
				end
			elseif (kind :: DownedEventKind) == "Revived" then
				local victimChar = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
				if victimChar then
					if opts.OnVictimRevived then
						opts.OnVictimRevived(victimChar)
					else
						local vTorso = getTorso(victimChar)
						if vTorso then
							SwordAudioClient.PlayReviveSuccessGasp(vTorso.Position)
						end
					end
				end
			elseif (kind :: DownedEventKind) == "Robbed" then
				local victimChar = if typeof(a1) == "Instance" and a1:IsA("Model") then a1 :: Model else nil
				local actorChar = if typeof(a2) == "Instance" and a2:IsA("Model") then a2 :: Model else nil
				local anchor = if victimChar then getTorso(victimChar) else nil
				if not anchor and actorChar then
					anchor = getTorso(actorChar)
				end
				if anchor then
					SwordAudioClient.PlayRobCompleteSnatch(anchor.Position)
				end
			end
		end)
	)

	local function findNearestDownedVictim(localChar: Model): Model?
		local myTorso = getTorso(localChar)
		if not myTorso then
			return nil
		end
		local best: Model? = nil
		local bestDist = DOWNED.PromptMaxDistance + 0.5
		for _, child in Workspace:GetChildren() do
			if not child:IsA("Model") then
				continue
			end
			if not isVictimDownedEligible(localChar, child) then
				continue
			end
			local vTorso = getTorso(child)
			if not vTorso then
				continue
			end
			local horizDist, vertDist = horizontalDistance(vTorso.Position, myTorso.Position)
			if horizDist < bestDist and vertDist <= 6.5 then
				bestDist = horizDist
				best = child
			end
		end
		return best
	end

	-- Med pills and throwables give up their row while this one is showing
	local function syncDownedMenuAttr()
		localPlayer:SetAttribute("ShdDownedMenuOpen", mobileWheel.Root.Visible or desktopWheel.Root.Visible)
	end
	table.insert(connections, mobileWheel.Root:GetPropertyChangedSignal("Visible"):Connect(syncDownedMenuAttr))
	table.insert(connections, desktopWheel.Root:GetPropertyChangedSignal("Visible"):Connect(syncDownedMenuAttr))

	local function hideBothWheels()
		desktopWheel.Root.Visible = false
		mobileWheel.Root.Visible = false
		calloutLeader:SetVisible(false)
		springTargetModel = nil
		calloutSpring:Reset(nil)
	end

	local scanAccum = 0.0
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			if destroyed then
				return
			end
			local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
			if pg and not screenGui.Parent then
				screenGui.Parent = pg
			end

			local now = os.clock()
			if healBanner.Visible and now >= healBannerHideAt then
				healBanner.Visible = false
			end

			local localChar = localPlayer.Character
			local termOpen = localPlayer:GetAttribute("ShdTerminalOpen") == true
			local ready = isLocalActorReady(localChar)
			if termOpen or not ready then
				activeTarget = nil
				cancelHold(termOpen and ready)
				hideBothWheels()
				return
			end

			scanAccum += dt
			if scanAccum >= 0.08 or activeTarget == nil then
				scanAccum = 0.0
				activeTarget = findNearestDownedVictim(localChar :: Model)
			elseif activeTarget then
				local aT = getTorso(localChar)
				local vT = getTorso(activeTarget)
				if not isVictimDownedEligible(localChar :: Model, activeTarget) or not aT or not vT then
					activeTarget = nil
				else
					local horizDist, vertDist = horizontalDistance(vT.Position, aT.Position)
					if horizDist > DOWNED.PromptMaxDistance + 1.2 or vertDist > 7.5 then
						activeTarget = nil
					end
				end
			end

			local target = activeTarget
			if not target then
				cancelHold(true)
				hideBothWheels()
				return
			end

			-- Inspect victim's severed limb pieces on floor for Opsi B Smart Wheel Morph (Auto-Stitch <= 8m vs distance hint)
			local hasAutoStitchPiece = false
			local farPieceLabel: string? = nil
			local farPieceDist = math.huge
			local debrisFolder = Workspace:FindFirstChild("SeveredLimbDebris")
			local vTorsoForPieces = getTorso(target)
			if debrisFolder and vTorsoForPieces then
				local nowSrv = Workspace:GetServerTimeNow()
				for _, piece in debrisFolder:GetChildren() do
					if not piece:IsA("Model") then
						continue
					end
					local ownerRef = piece:FindFirstChild("SeveredOwnerModel")
					if not ownerRef or not ownerRef:IsA("ObjectValue") or ownerRef.Value ~= target then
						continue
					end
					local heldBy = piece:GetAttribute(ATTR.SeveredPieceHeldBy)
					if typeof(heldBy) == "string" and heldBy ~= "" then
						continue
					end
					local exp = piece:GetAttribute(ATTR.SeveredPieceExpiresAt)
					if typeof(exp) == "number" and exp <= nowSrv then
						continue
					end
					local primary = piece.PrimaryPart or piece:FindFirstChildWhichIsA("BasePart")
					if not primary then
						continue
					end
					local ph = select(1, horizontalDistance(primary.Position, vTorsoForPieces.Position))
					if ph <= MedicalConfig.LimbReattach.AutoStitchRadiusStuds then
						hasAutoStitchPiece = true
					elseif ph < farPieceDist then
						farPieceDist = ph
						local reg = piece:GetAttribute(ATTR.SeveredPieceRegion)
						farPieceLabel = if reg == "LeftLeg"
							then "L.LEG"
							elseif reg == "RightLeg" then "R.LEG"
							elseif reg == "LeftArm" then "L.ARM"
							elseif reg == "RightArm" then "R.ARM"
							else "LIMB"
					end
				end
			end

			local isCritical = target:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
			local downedAttr = target:GetAttribute(ATTR.DownedState)
			local statusText = if hasAutoStitchPiece
				then "LIMB NEAR"
				elseif farPieceLabel ~= nil then string.format("%s %dm", farPieceLabel, math.floor(farPieceDist + 0.5))
				elseif isCritical then "CRITICAL"
				elseif downedAttr == "Crawl" then "CRAWLING"
				else "DOWNED"
			local statusColor = if hasAutoStitchPiece
				then COLOR_EMERALD
				elseif farPieceLabel ~= nil then COLOR_AMBER
				else COLOR_CRIMSON_BORDER
			local victimPlayer = Players:GetPlayerFromCharacter(target)
			local nameText = if victimPlayer then victimPlayer.DisplayName else target.Name

			local hpRatioNow = getTargetHealthRatio(target)
			for _, wheel in allWheels do
				wheel.HubStatus.Text = statusText
				wheel.HubStatus.TextColor3 = statusColor
				wheel.HubName.Text = string.upper(nameText)
				wheel.VictimHpBar.Size = UDim2.fromScale(math.clamp(hpRatioNow, 0, 1), 1)
				local revSlot = wheel.Slots.Revive
				if revSlot and revSlot.SubtextLabel then
					revSlot.SubtextLabel.Visible = hasAutoStitchPiece
					if hasAutoStitchPiece then
						revSlot.BaseColor = COLOR_EMERALD
						if holdingAction ~= "Revive" then
							revSlot.Stroke.Color = COLOR_EMERALD
						end
					else
						revSlot.BaseColor = COLOR_BORDER
						if holdingAction ~= "Revive" then
							revSlot.Stroke.Color = COLOR_BORDER
						end
					end
				end
				for action, slot in wheel.Slots do
					slot.Button.Visible = isActionAvailable(action, target)
				end
			end
			layoutMobileActions(mobileWheel)

			local cam = Workspace.CurrentCamera
			local useMobileWheel = UiPlatform.IsMobileLayout(lastInputWasTouch)

			local attach = getTorso(target)
			if useMobileWheel then
				desktopWheel.Root.Visible = false
				mobileWheel.Root.Visible = true
				if attach and cam then
					local raw = cam:WorldToViewportPoint(attach.Position)
					if raw.Z > 0.2 then
						local mp = mobileWheel.Root.AbsolutePosition + GuiService:GetGuiInset()
						calloutLeader:SetVisible(true)
						calloutLeader:SetColor(statusColor, 0.25)
						calloutLeader:Update(Vector2.new(raw.X, raw.Y), Vector2.new(mp.X, mp.Y + 22), 20)
					else
						calloutLeader:SetVisible(false)
					end
				else
					calloutLeader:SetVisible(false)
				end
			else
				mobileWheel.Root.Visible = false
				if attach then
					if springTargetModel ~= target then
						springTargetModel = target
						calloutSpring:Reset(nil)
					end
					local cardSize = desktopWheel.Root.AbsoluteSize
					local anchorPx, targetPos, onScreen = SpatialProjector.ProjectWorldPoint(
						attach.Position + Vector3.new(0, 0.35, 0),
						Vector2.new(44, -96),
						if cardSize.X > 10 then cardSize else Vector2.new(224, 184),
						false
					)
					if onScreen then
						local smoothPos = calloutSpring:Step(targetPos, dt)
						desktopWheel.Root.Position = UDim2.fromOffset(math.floor(smoothPos.X + 0.5), math.floor(smoothPos.Y + 0.5))
						desktopWheel.Root.Visible = true
						calloutLeader:SetVisible(true)
						calloutLeader:SetColor(statusColor, 0.22)
						calloutLeader:Update(anchorPx, Vector2.new(smoothPos.X, smoothPos.Y + 18), 18)
					else
						desktopWheel.Root.Visible = false
						calloutLeader:SetVisible(false)
					end
				else
					desktopWheel.Root.Visible = false
					calloutLeader:SetVisible(false)
				end
			end

			if holdingAction then
				if holdTarget ~= target or not isActionAvailable(holdingAction, target) then
					cancelHold(true)
					return
				end
				local holdDur = HOLD_SEC_BY_ACTION[holdingAction] or 0.8
				local frac = math.clamp((now - holdStartedAt) / math.max(holdDur, 0.1), 0.0, 1.0)
				for _, wheel in allWheels do
					local slot = wheel.Slots[holdingAction]
					if slot then
						slot.Fill.Size = UDim2.fromScale(frac, 1)
						slot.Stroke.Color = Color3.fromRGB(255, 244, 204)
					end
				end

				if frac >= 1.0 then
					local confirmedAction = holdingAction
					local confirmedTarget = target
					holdingAction = nil
					holdTarget = nil
					resetAllFills()
					if confirmedAction == "Revive" or confirmedAction == "Rob" then
						clearLocalHoldLoopAudio()
					end
					remotes.DownedInteract:FireServer("Confirm", confirmedAction, confirmedTarget)
				end
			end
		end)
	)

	local self = {} :: DownedActionWheelClient
	function self:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		cancelHold(false)
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		screenGui:Destroy()
	end
	return self
end

return DownedActionWheelClient
