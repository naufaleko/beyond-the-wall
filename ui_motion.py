#!/usr/bin/env python3
"""Jalankan dari root repo: python ui_motion.py"""
import pathlib, sys

EDITS = [('src/client/LimbHUD.luau', 'local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))\n', 'local ShdUiTheme = require(UiFolder:WaitForChild("ShdUiTheme"))\nlocal ShdUiMotion = require(UiFolder:WaitForChild("ShdUiMotion"))\n'), ('src/client/LimbHUD.luau', '\t\tShdTerminalHolo.Attach(vigRoot, nav.LeftRail, workspaceFrame)\n\tend\n', '\t\tShdTerminalHolo.Attach(vigRoot, nav.LeftRail, workspaceFrame)\n\tend\n\tShdUiMotion.Attach(vigRoot, workspaceFrame)\n\tif nav.LeftRail then\n\t\tShdUiMotion.Watch(nav.LeftRail)\n\tend\n\tif nav.MobileTopBar then\n\t\tShdUiMotion.Watch(nav.MobileTopBar)\n\tend\n'), ('src/client/LimbHUD.luau', '\t\t\t\tself.SelectedBagTab = chosenSub\n\t\t\t\tself:_refreshBackpackPane()\n', '\t\t\t\tself.SelectedBagTab = chosenSub\n\t\t\t\tself:_refreshBackpackPane()\n\t\t\t\tShdUiMotion.Blink(self.BagContentScroll)\n')]

NEW_FILES = {'src/client/ui/ShdUiMotion.luau': '--!strict\n-- Hover depth, press squash and spawn-style blink for the terminal (M menu)\nlocal TweenService = game:GetService("TweenService")\n\nlocal Theme = require(script.Parent:WaitForChild("ShdUiTheme"))\n\nlocal ShdUiMotion = {}\nlocal FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)\nlocal token = 0\n\nlocal function overlay(button: GuiButton): Frame?\n\tif button:FindFirstChildWhichIsA("UIGridStyleLayout") then\n\t\treturn nil\n\tend\n\tlocal found = button:FindFirstChild("ShdFx")\n\tif found and found:IsA("Frame") then\n\t\treturn found\n\tend\n\tlocal f = Instance.new("Frame")\n\tf.Name = "ShdFx"\n\tf.Size = UDim2.fromScale(1, 1)\n\tf.BackgroundColor3 = Theme.Colors.SignalOrange\n\tf.BackgroundTransparency = 1\n\tf.BorderSizePixel = 0\n\tf.ZIndex = 50\n\tf.Parent = button\n\treturn f\nend\n\nlocal function animate(button: GuiButton)\n\tif button:GetAttribute("ShdMotion") or button:FindFirstChildOfClass("UIScale") then\n\t\treturn\n\tend\n\tbutton:SetAttribute("ShdMotion", true)\n\tlocal scale = Instance.new("UIScale")\n\tscale.Parent = button\n\tlocal baseZ = button.ZIndex\n\tlocal hovering = false\n\n\tlocal function to(value: number, glow: number)\n\t\tTweenService:Create(scale, FAST, { Scale = value }):Play()\n\t\tlocal fx = overlay(button)\n\t\tif fx then\n\t\t\tTweenService:Create(fx, FAST, { BackgroundTransparency = glow }):Play()\n\t\tend\n\tend\n\n\tbutton.MouseEnter:Connect(function()\n\t\thovering = true\n\t\tbutton.ZIndex = baseZ + 5\n\t\tto(1.03, 0.9)\n\tend)\n\tbutton.MouseLeave:Connect(function()\n\t\thovering = false\n\t\tbutton.ZIndex = baseZ\n\t\tto(1, 1)\n\tend)\n\tbutton.MouseButton1Down:Connect(function()\n\t\tto(0.95, 0.75)\n\tend)\n\tbutton.MouseButton1Up:Connect(function()\n\t\tto(if hovering then 1.03 else 1, if hovering then 0.9 else 1)\n\tend)\nend\n\nfunction ShdUiMotion.Watch(root: Instance)\n\tfor _, d in root:GetDescendants() do\n\t\tif d:IsA("GuiButton") then\n\t\t\tanimate(d)\n\t\tend\n\tend\n\troot.DescendantAdded:Connect(function(d: Instance)\n\t\tif d:IsA("GuiButton") then\n\t\t\t-- wait a frame so the builder has finished setting it up\n\t\t\ttask.defer(animate, d)\n\t\tend\n\tend)\nend\n\nfunction ShdUiMotion.Blink(target: Instance)\n\ttoken += 1\n\tlocal mine = token\n\ttask.defer(function()\n\t\tlocal buttons: { GuiButton } = {}\n\t\tfor _, d in target:GetDescendants() do\n\t\t\tif d:IsA("GuiButton") and d.Visible then\n\t\t\t\ttable.insert(buttons, d)\n\t\t\tend\n\t\tend\n\t\ttable.sort(buttons, function(a, b)\n\t\t\treturn a.AbsolutePosition.Y < b.AbsolutePosition.Y\n\t\tend)\n\t\tfor i, button in buttons do\n\t\t\tlocal fx = overlay(button)\n\t\t\tif not fx then\n\t\t\t\tcontinue\n\t\t\tend\n\t\t\ttask.spawn(function()\n\t\t\t\ttask.wait(math.min(i * 0.015, 0.25))\n\t\t\t\tfor _, alpha in { 0.2, 1, 0.4, 1, 0.65, 1 } do\n\t\t\t\t\tif not fx.Parent then\n\t\t\t\t\t\treturn\n\t\t\t\t\tend\n\t\t\t\t\tfx.BackgroundTransparency = alpha\n\t\t\t\t\ttask.wait(0.055)\n\t\t\t\t\tif token ~= mine then\n\t\t\t\t\t\tbreak\n\t\t\t\t\tend\n\t\t\t\tend\n\t\t\t\tfx.BackgroundTransparency = 1\n\t\t\tend)\n\t\tend\n\tend)\nend\n\nfunction ShdUiMotion.Attach(vigRoot: Frame, workspaceFrame: Frame)\n\tShdUiMotion.Watch(workspaceFrame)\n\tlocal function watchPane(pane: Instance)\n\t\tif pane:IsA("Frame") then\n\t\t\tpane:GetPropertyChangedSignal("Visible"):Connect(function()\n\t\t\t\tif pane.Visible and vigRoot.Visible then\n\t\t\t\t\tShdUiMotion.Blink(pane)\n\t\t\t\tend\n\t\t\tend)\n\t\tend\n\tend\n\tworkspaceFrame.ChildAdded:Connect(watchPane)\n\tvigRoot:GetPropertyChangedSignal("Visible"):Connect(function()\n\t\tif vigRoot.Visible then\n\t\t\tShdUiMotion.Blink(workspaceFrame)\n\t\tend\n\tend)\nend\n\nreturn ShdUiMotion\n'}

if any(pathlib.Path(n).exists() for n in NEW_FILES):
    sys.exit("Sudah pernah diterapkan, nggak ada yang diubah.")

files, eol, errors = {}, {}, []
for path, old, new in EDITS:
    p = pathlib.Path(path)
    if path not in files:
        if not p.is_file():
            sys.exit("File nggak ada: " + path + " (jalankan dari root repo)")
        raw = p.read_bytes().decode("utf-8")
        eol[path] = "\r\n" if "\r\n" in raw else "\n"
        files[path] = raw.replace("\r\n", "\n")
    text = files[path]
    if text.count(old) != 1:
        errors.append("%s: ketemu %d kali -> %r" % (path, text.count(old), old[:120]))
        continue
    files[path] = text.replace(old, new)

if errors:
    sys.exit("Nggak ada file yang diubah. Blok yang gagal:\n" + "\n".join(errors))

for path, text in files.items():
    pathlib.Path(path).write_bytes(text.replace("\n", eol[path]).encode("utf-8"))
    print("diubah:", path)
for path, text in NEW_FILES.items():
    pathlib.Path(path).write_bytes(text.encode("utf-8"))
    print("dibuat:", path)
