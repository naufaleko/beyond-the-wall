--!strict
-- Single source of truth for desktop HUD positions, the PC twin of MobileHudLayout.
-- Bottom left: map and key hints. Top right: clock, mission, notices. Bottom right: weapons.

local Workspace = game:GetService("Workspace")

local PcHudLayout = {}

local REF_HEIGHT = 900.0

PcHudLayout.Margin = 24
PcHudLayout.HintRowH = 22
PcHudLayout.RadarPx = 196
PcHudLayout.RadarHeaderH = 26
PcHudLayout.ColumnWidth = 296
PcHudLayout.WeaponDockH = 122

PcHudLayout.MinimapBottom = PcHudLayout.Margin + PcHudLayout.HintRowH + 8
PcHudLayout.GadgetBottom = PcHudLayout.Margin + PcHudLayout.WeaponDockH + 6

-- One scale for every desktop HUD gui, so text keeps its size on screen from 720p to 4K
function PcHudLayout.BindScale(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Name = "PcHudScale"
	scale.Parent = gui

	local camConn: RBXScriptConnection? = nil
	local function bind()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local function run()
			scale.Scale = math.clamp(cam.ViewportSize.Y / REF_HEIGHT, 0.9, 1.7)
		end
		run()
		camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(run)
	end
	bind()
	local curConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bind)
	gui.Destroying:Once(function()
		curConn:Disconnect()
		if camConn then
			camConn:Disconnect()
		end
	end)
end

return PcHudLayout
