--!strict

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRemotes = require(Shared:WaitForChild("CharacterRemotes"))
local LimbConfig = require(Shared:WaitForChild("LimbConfig"))
local SurvivalTypes = require(Shared:WaitForChild("survival"):WaitForChild("SurvivalTypes"))
local SwordAudioClient = require(script.Parent:WaitForChild("SwordAudioClient"))
local UiFolder = script.Parent.Parent:WaitForChild("ui")
local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))
local UiPlatform = require(UiFolder:WaitForChild("UiPlatform"))
local MobileHudLayout = require(UiFolder:WaitForChild("MobileHudLayout"))

type CharacterRemoteBundle = CharacterRemotes.RemoteBundle

export type VictimFeedbackOptions = {
	OnHitFlinch: ((hitDirWorld: Vector3, intensity: number) -> ())?,
}

export type VictimFeedbackClient = {
	Destroy: (self: VictimFeedbackClient) -> (),
}

local VictimFeedbackClient = {}
local localPlayer = Players.LocalPlayer

-- Build a pure-UI 4-edge crimson vignette + crisp non-blocking death banner (zero external asset IDs)
local function buildVignetteGui(): (ScreenGui, { Frame }, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SurvivalVictimVignette"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local edges: { Frame } = {}
	local specs = {
		{ Name = "TopEdge", Size = UDim2.new(1, 0, 0.22, 0), Pos = UDim2.fromScale(0, 0), Rot = 90 },
		{ Name = "BottomEdge", Size = UDim2.new(1, 0, 0.24, 0), Pos = UDim2.fromScale(0, 0.76), Rot = -90 },
		{ Name = "LeftEdge", Size = UDim2.new(0.16, 0, 1, 0), Pos = UDim2.fromScale(0, 0), Rot = 0 },
		{ Name = "RightEdge", Size = UDim2.new(0.16, 0, 1, 0), Pos = UDim2.fromScale(0.84, 0), Rot = 180 },
	}

	for _, spec in specs do
		local frame = Instance.new("Frame")
		frame.Name = spec.Name
		frame.Size = spec.Size
		frame.Position = spec.Pos
		frame.BackgroundColor3 = Color3.fromRGB(145, 16, 22)
		frame.BackgroundTransparency = 1.0
		frame.BorderSizePixel = 0
		frame.Active = false
		frame.Parent = gui

		local grad = Instance.new("UIGradient")
		grad.Rotation = spec.Rot
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.0),
			NumberSequenceKeypoint.new(0.55, 0.65),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		grad.Parent = frame
		table.insert(edges, frame)
	end

	local deathBanner = Instance.new("Frame")
	deathBanner.Name = "DeathStatusBanner"
	deathBanner.AnchorPoint = Vector2.new(0.5, 0)
	deathBanner.Position = UDim2.new(0.5, 0, 0.16, 0)
	deathBanner.Size = UDim2.fromOffset(312, 72)
	deathBanner.BackgroundColor3 = Color3.fromRGB(11, 12, 14)
	deathBanner.BackgroundTransparency = 0.06
	deathBanner.BorderSizePixel = 0
	deathBanner.Visible = false
	deathBanner.Parent = gui
	if UiPlatform.IsMobileLayout() then
		-- The vignette runs under the notch, the text must not
		local bannerGui = Instance.new("ScreenGui")
		bannerGui.Name = "DeathStatusGui"
		bannerGui.ResetOnSpawn = false
		bannerGui.IgnoreGuiInset = true
		bannerGui.DisplayOrder = 30
		bannerGui.Parent = localPlayer:WaitForChild("PlayerGui")
		deathBanner.Parent = bannerGui
		gui.Destroying:Once(function()
			bannerGui:Destroy()
		end)
		MobileHudLayout.PlaceBanner(deathBanner, MobileHudLayout.BannerRow2, 312)
	end
	ShdUiTheme.AddStroke(deathBanner, ShdUiTheme.Colors.CriticalRed, 1.5, 0.12)
	ShdUiTheme.AddCornerBrackets(deathBanner, ShdUiTheme.Colors.CriticalRed, 7)
	ShdUiTheme.AddLeftAccent(deathBanner, ShdUiTheme.Colors.CriticalRed, 4)

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(12, 10)
	title.Size = UDim2.new(1, -24, 0, 28)
	title.BackgroundTransparency = 1
	title.FontFace = ShdUiTheme.Fonts.Heavy
	title.TextSize = 22
	title.TextColor3 = ShdUiTheme.Colors.CriticalRed
	title.Text = "You died"
	ShdUiTheme.StyleWorldText(title)
	title.Parent = deathBanner

	local sub = Instance.new("TextLabel")
	sub.Name = "Subtitle"
	sub.Position = UDim2.fromOffset(12, 40)
	sub.Size = UDim2.new(1, -24, 0, 20)
	sub.BackgroundTransparency = 1
	sub.FontFace = ShdUiTheme.Fonts.Bold
	sub.TextSize = if UiPlatform.IsMobileLayout() then 14 else 16
	sub.TextColor3 = ShdUiTheme.Colors.TextPrimary
	sub.Text = "Taking you back to the shelter"
	ShdUiTheme.StyleWorldText(sub)
	sub.Parent = deathBanner

	return gui, edges, deathBanner
end

function VictimFeedbackClient.new(charRemotes: CharacterRemoteBundle, options: VictimFeedbackOptions?): VictimFeedbackClient
	local opts: VictimFeedbackOptions = options or {}
	SwordAudioClient.Preload()
	local gui, edges, deathBanner = buildVignetteGui()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local lowHealthColorCorrection = Instance.new("ColorCorrectionEffect")
	lowHealthColorCorrection.Name = "SurvivalLowHealthColorCorrection"
	lowHealthColorCorrection.Saturation = 0
	lowHealthColorCorrection.Contrast = 0
	lowHealthColorCorrection.Brightness = 0
	lowHealthColorCorrection.Enabled = false
	lowHealthColorCorrection.Parent = Lighting

	local lowHealthBlur = Instance.new("BlurEffect")
	lowHealthBlur.Name = "SurvivalLowHealthBlur"
	lowHealthBlur.Size = 0
	lowHealthBlur.Enabled = false
	lowHealthBlur.Parent = Lighting

	local connections: { RBXScriptConnection } = {}
	local hitFlashAlpha = 0.0
	local lowHealthScreenAlpha = 0.0

	table.insert(
		connections,
		charRemotes.BulletHit.OnClientEvent:Connect(
			function(
				hitCharacter: unknown,
				limbName: unknown,
				bulletDir: unknown,
				_hitPos: unknown,
				_shooterPos: unknown,
				_rawImpact: unknown,
				rawWeaponId: unknown,
				rawPelletCount: unknown
			)
				local localChar = localPlayer.Character
				if not localChar or hitCharacter ~= localChar then
					return
				end
				if typeof(bulletDir) ~= "Vector3" then
					return
				end

				local limbStr = if typeof(limbName) == "string" then limbName else "UpperTorso"
				local weaponStr = if typeof(rawWeaponId) == "string" then rawWeaponId else "BlockPistol"
				local pelletCount = if typeof(rawPelletCount) == "number" then rawPelletCount else 1
				SwordAudioClient.PlayLocalVictimHit(weaponStr, limbStr, pelletCount)

				local intensity = if limbStr == "Head"
					then 1.35
					elseif limbStr == "UpperTorso" or limbStr == "LowerTorso" then 1.0
					else 0.72
				hitFlashAlpha = math.min(0.62, hitFlashAlpha + 0.34 * intensity)

				if opts.OnHitFlinch then
					opts.OnHitFlinch(bulletDir :: Vector3, intensity)
				end
			end
		)
	)

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			local safeDt = math.min(dt, 0.1)
			hitFlashAlpha = math.max(0.0, hitFlashAlpha - safeDt * 1.8)

			local baseAlpha = 0.0
			local isDeadNow = false
			local isAliveNow = false
			local healthLowIntensity = 0.0
			local healthCritical = false
			local char = localPlayer.Character
			if char and char.Parent then
				local hum = char:FindFirstChildOfClass("Humanoid")
				local vitAttr = char:GetAttribute(LimbConfig.VitalityRatioAttribute)
				local isBleeding = char:GetAttribute(LimbConfig.IsBleedingAttribute) == true
				local isAgony = char:GetAttribute(LimbConfig.IsAgonyCurlAttribute) == true
				local isDying = char:GetAttribute(LimbConfig.IsMortallyDyingAttribute) == true
				isDeadNow = char:GetAttribute(LimbConfig.IsDeadAttribute) == true
				isAliveNow = hum ~= nil and hum.Health > 0 and not isDeadNow
				local vitRatio = if typeof(vitAttr) == "number" then math.clamp(vitAttr, 0.0, 1.0) else 1.0

				if isAliveNow and not (isDying or isDeadNow) then
					-- Only trigger heartbeat / EKG / low-HP critical pulse when vitality is truly red (<= 25%)
					if vitRatio <= 0.25 then
						local hpFactor = math.clamp((0.25 - vitRatio) / 0.22, 0.0, 1.0)
						healthLowIntensity = math.clamp(0.25 + hpFactor * 0.75, 0.0, 1.0)
						healthCritical = vitRatio <= 0.15
					end
				end

				-- Keep the EKG active through AgonyCurl; mute only when the character enters mortal death
				local isAudioDowned = isDying or isDeadNow
				SwordAudioClient.SetLowHealthState(safeDt, healthLowIntensity, healthCritical, isAliveNow, isAudioDowned)
				local heartThrob = SwordAudioClient.GetHeartbeatThrob()

				if isDying or isDeadNow then
					baseAlpha = 0.72
				elseif isAgony then
					baseAlpha = 0.42 + heartThrob * 0.24
				elseif vitRatio <= 0.25 then
					local injuryFactor = math.clamp((0.25 - vitRatio) / 0.22, 0.0, 1.0)
					baseAlpha = math.clamp(0.18 + injuryFactor * 0.28 + heartThrob * 0.14, 0.0, 0.58)
				elseif isBleeding then
					baseAlpha = 0.08
				end
			else
				SwordAudioClient.SetLowHealthState(safeDt, 0.0, false, false)
			end

			local lowHealthTarget = if isAliveNow then healthLowIntensity else 0.0
			local lowHealthRate = if lowHealthTarget > lowHealthScreenAlpha then 6.5 else 3.8
			lowHealthScreenAlpha += (lowHealthTarget - lowHealthScreenAlpha)
				* (1.0 - math.exp(-lowHealthRate * safeDt))

			if lowHealthScreenAlpha > 0.01 then
				lowHealthColorCorrection.Enabled = true
				lowHealthColorCorrection.Saturation = -0.86 * lowHealthScreenAlpha
				lowHealthColorCorrection.Contrast = 0.10 * lowHealthScreenAlpha
				lowHealthColorCorrection.Brightness = -0.035 * lowHealthScreenAlpha
				lowHealthBlur.Enabled = true
				lowHealthBlur.Size = 2.2 + 5.8 * lowHealthScreenAlpha
			else
				lowHealthScreenAlpha = 0.0
				lowHealthColorCorrection.Enabled = false
				lowHealthColorCorrection.Saturation = 0
				lowHealthColorCorrection.Contrast = 0
				lowHealthColorCorrection.Brightness = 0
				lowHealthBlur.Enabled = false
				lowHealthBlur.Size = 0
			end

			deathBanner.Visible = isDeadNow
			local sub = deathBanner:FindFirstChild("Subtitle")
			if isDeadNow and sub and sub:IsA("TextLabel") then
				local wanted = localPlayer:GetAttribute(SurvivalTypes.Attributes.WantedLevel)
				local isOutlaw = typeof(wanted) == "number" and wanted > 0
				sub.Text = if isOutlaw then "Respawning at Smuggler Camp..." else "Respawning at Safe Shelter..."
			end

			local combined = math.clamp(math.max(baseAlpha, hitFlashAlpha), 0.0, 0.80)
			local transparency = 1.0 - combined
			for _, edge in edges do
				edge.BackgroundTransparency = transparency
			end
		end)
	)

	local self = {} :: VictimFeedbackClient
	function self:Destroy()
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		SwordAudioClient.SetLowHealthState(0.016, 0.0, false, true)
		lowHealthColorCorrection:Destroy()
		lowHealthBlur:Destroy()
		gui:Destroy()
	end
	return self
end

return VictimFeedbackClient
