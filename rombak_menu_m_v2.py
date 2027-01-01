#!/usr/bin/env python3
"""Menu [M] jadi AR 3D, karakter di kiri. Jalankan SETELAH v1: python rombak_menu_m_v2.py [folder_repo] [--dry-run]"""
import difflib
import pathlib
import sys

HOLO = r'''--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ShdHoloPlane3D = require(script.Parent.Parent:WaitForChild("ShdHoloPlane3D"))

local BIND = "ShdTerminalHoloFollow"
local DISTANCE = 6
local CANVAS_HEIGHT = 900
-- Screen area the panel covers; the avatar owns the left third
local LEFT, RIGHT, TOP, BOTTOM = 0.38, 0.94, 0.12, 0.94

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
		rail.Position = UDim2.fromOffset(0, 0)
		rail.Size = UDim2.new(1, 0, 0, 44)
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
'''

HUD = "src/client/LimbHUD.luau"
LAYOUT = "src/client/ui/limb/LimbHudPcLayout.luau"
CAMERA = "src/client/SmoothCameraController.luau"
WORLD = "src/client/ui/ShdWorldArClient.luau"
VIEW = "src/client/ui/limb/ShdInventoryView.luau"
NEW = "src/client/ui/limb/ShdTerminalHolo.luau"

REQUIRE = 'local ShdInventoryView = require(LimbUiFolder:WaitForChild("ShdInventoryView"))\n'
EDITS = [
    (HUD, REQUIRE, REQUIRE + 'local ShdTerminalHolo = require(LimbUiFolder:WaitForChild("ShdTerminalHolo"))\n'),
    (HUD, "\tself.RightWorkspace = workspaceFrame\n",
     "\tself.RightWorkspace = workspaceFrame\n\tif not isTouch then\n\t\tShdTerminalHolo.Attach(vigRoot, nav.LeftRail, workspaceFrame)\n\tend\n"),
    (CAMERA, '\telseif viewMode == "MobileLeft" then\n',
     '\telseif viewMode == "AR" then\n\t\tgoalNormX = 0.21\n\telseif viewMode == "MobileLeft" then\n'),
    (WORLD, 'or viewMode == "MobileLeft"\n', 'or viewMode == "MobileLeft"\n\t\t\tor viewMode == "AR"\n'),
    # Keys must be released once the 3D panel is hidden
    (VIEW, "return node ~= nil\n", 'return node ~= nil and (not node:IsA("LayerCollector") or node.Enabled)\n'),
    (VIEW, "text(row, item.Name, 64,", "text(row, item.Name, if item.Glyph then 64 else 16,"),
    (VIEW, "text(row, item.Badge, 64,", "text(row, item.Badge, if item.Glyph then 64 else 16,"),
    (VIEW, "local x = 64 + (s - 1) * 78", "local x = (if item.Glyph then 64 else 16) + (s - 1) * 78"),
]

BOUNDS = '''\tResolveStageViewMode = function(_tab: TerminalTabId): string
\t\treturn "AR"
\tend,
\tApplyWorkspaceBounds = function(workspaceFrame: Frame, _tab: TerminalTabId, _safeTopY: number): string
\t\tworkspaceFrame.AnchorPoint = Vector2.zero
\t\tworkspaceFrame.Position = UDim2.fromOffset(0, 54)
\t\tworkspaceFrame.Size = UDim2.new(1, 0, 1, -54)
\t\treturn "AR"
\tend,
'''


def main():
    args = [a for a in sys.argv[1:] if a != "--dry-run"]
    dry = "--dry-run" in sys.argv
    root = pathlib.Path(args[0] if args else ".")
    if not (root / VIEW).is_file():
        sys.exit("Jalankan rombak_menu_m.py (v1) dulu, atau folder repo salah.")
    if (root / NEW).exists():
        sys.exit("v2 sudah diterapkan, tidak ada yang diubah.")

    old, new, crlf = {}, {}, {}
    for name in (HUD, LAYOUT, CAMERA, WORLD, VIEW):
        raw = (root / name).read_bytes().decode("utf-8")
        crlf[name] = "\r\n" in raw
        old[name] = new[name] = raw.replace("\r\n", "\n")

    for name, anchor, repl in EDITS:
        if new[name].count(anchor) != 1:
            sys.exit(f"Gagal di {name}, anchor: {anchor.strip()[:60]!r}. Tidak ada file diubah.")
        new[name] = new[name].replace(anchor, repl)

    start = new[LAYOUT].find("\tResolveStageViewMode = function")
    end = new[LAYOUT].find("} :: LimbLayoutSpec")
    if start < 0 or end < start:
        sys.exit("Gagal baca layout PC. Tidak ada file diubah.")
    new[LAYOUT] = new[LAYOUT][:start] + BOUNDS + new[LAYOUT][end:]

    if dry:
        for name in new:
            sys.stdout.writelines(difflib.unified_diff(old[name].splitlines(True), new[name].splitlines(True), name, name))
        return
    for name, body in new.items():
        (root / name).write_bytes((body.replace("\n", "\r\n") if crlf[name] else body).encode("utf-8"))
    (root / NEW).write_bytes(HOLO.encode("utf-8"))
    print("Beres. Playtest F5.")


if __name__ == "__main__":
    main()
