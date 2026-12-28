--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ShdHoloPlane3D = require(script.Parent.Parent:WaitForChild("ShdHoloPlane3D"))

local BIND = "ShdTerminalHoloFollow"
local DISTANCE = 6
local CANVAS_HEIGHT = 900
-- Screen area the panel covers; the avatar owns the left third (TOP=0.145 keeps tilted top-right unclipped)
local LEFT, RIGHT, TOP, BOTTOM = 0.38, 0.94, 0.145, 0.94

local ShdTerminalHolo = {}

function ShdTerminalHolo.Attach(vigRoot: Frame, rail: Frame?, workspaceFrame: Frame)
	local holo = ShdHoloPlane3D.new({
		Name = "ShdTerminalPanel",
		CanvasSize = Vector2.new(1090, CANVAS_HEIGHT),
		BaseSizeStuds = Vector2.new(5.6, 4.6),
		ParallaxDepthStuds = 0.18,
		EnableTether = false,
		Interactive = true,
	})
	holo.FrontGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	holo.FrontGui.Brightness = 1.1
	holo:SetVisible(false)

	workspaceFrame.Parent = holo.Root
	if rail then
		rail.Position = UDim2.fromOffset(8, 8)
		rail.Size = UDim2.new(1, -16, 0, 44)
		rail.Parent = holo.Root
	end

	local shownAt = 0
	local function follow()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local view = camera.ViewportSize
		local height = 2 * DISTANCE * math.tan(math.rad(camera.FieldOfView) / 2)
		local width = height * view.X / math.max(view.Y, 1)
		local size = Vector2.new((RIGHT - LEFT) * width, (BOTTOM - TOP) * height)
		local canvas = Vector2.new(math.floor(CANVAS_HEIGHT * size.X / size.Y), CANVAS_HEIGHT)
		if holo.FrontGui.CanvasSize ~= canvas then
			holo:SetCanvasAndStuds(canvas, size)
		end

		local mouse = UserInputService:GetMouseLocation()
		local mx = math.clamp(mouse.X / math.max(view.X, 1) - 0.5, -0.5, 0.5)
		local my = math.clamp(mouse.Y / math.max(view.Y, 1) - 0.5, -0.5, 0.5)
		local open = math.clamp((os.clock() - shownAt) / 0.4, 0, 1)
		local swing = (1 - open) ^ 3
		-- Right edge leans toward the viewer and swings into place on open
		local yaw = math.rad(-12 - 30 * swing + 4 * mx)
		local offset = CFrame.new(((LEFT + RIGHT) / 2 - 0.5) * width, (0.5 - (TOP + BOTTOM) / 2) * height, -DISTANCE)
		holo:SetTransform(camera.CFrame * offset * CFrame.Angles(math.rad(3 * my), yaw, 0) * CFrame.Angles(0, math.pi, 0), size)
	end

	vigRoot:GetPropertyChangedSignal("Visible"):Connect(function()
		RunService:UnbindFromRenderStep(BIND)
		holo:SetVisible(vigRoot.Visible)
		if vigRoot.Visible then
			shownAt = os.clock()
			follow()
			RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 10, follow)
		end
	end)
	vigRoot.Destroying:Connect(function()
		RunService:UnbindFromRenderStep(BIND)
		holo:Destroy()
	end)
end

return ShdTerminalHolo
