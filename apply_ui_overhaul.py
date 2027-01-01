#!/usr/bin/env python3
"""Jalankan dari root repo beyond-the-wall: python3 apply_ui_overhaul.py"""
import pathlib, re, sys

THEME = pathlib.Path("src/client/ui/ShdUiTheme.luau")
if not THEME.exists():
    sys.exit("Jalankan dari root repo (ShdUiTheme.luau tidak ketemu).")
src = THEME.read_text(encoding="utf-8")

def sub(old, new):
    global src
    if src.count(old) != 1:
        sys.exit(f"Batal, tidak ada yang diubah. Teks tidak cocok: {old!r}")
    src = src.replace(old, new)

# Palet: grafit netral, orange lebih matang, putih tidak menyilaukan
for name, rgb in {
    "Obsidian": "8, 10, 13", "SmokeGlass": "14, 17, 21", "Surface": "20, 24, 29",
    "SurfaceAlt": "30, 35, 42", "TrackDark": "34, 39, 46", "Hairline": "92, 100, 112",
    "HairlineBright": "170, 178, 190", "SignalOrange": "246, 116, 32",
    "OrangeHover": "255, 144, 66", "OrangeGlow": "255, 178, 112",
    "TextPrimary": "238, 240, 242", "TextSecondary": "204, 210, 218",
    "TextMuted": "146, 155, 168",
}.items():
    src, n = re.subn(rf"(\b{name} = Color3\.fromRGB\()[\d, ]+(\))", rf"\g<1>{rgb}\g<2>", src)
    if n != 1:
        sys.exit(f"Batal, warna {name} tidak cocok.")

# Garis dekoratif jadi samar; stroke status (orange, merah, cyan) tetap tegas
sub("\tstroke.Transparency = transparency or 0\n",
    "\tstroke.Transparency = transparency or 0\n"
    "\tif color == ShdUiTheme.Colors.Hairline or color == ShdUiTheme.Colors.HairlineBright then\n"
    "\t\tstroke.Thickness = math.min(thickness, 1)\n"
    "\t\tstroke.Transparency = math.max(transparency or 0, 0.72)\n"
    "\tend\n")
# Outline teks lebih halus di dalam panel
sub("strokeAlpha or 0.45", "strokeAlpha or 0.72")
# Corner bracket lebih pendek dan tipis, hazard stripe lebih redup
sub("local len = armLenPx or 6", "local len = math.min(armLenPx or 5, 5)")
sub("f.BackgroundColor3 = color\n\t\tf.BorderSizePixel = 0\n\t\tf.Active = false\n\t\tf.ZIndex = z",
    "f.BackgroundColor3 = color\n\t\tf.BackgroundTransparency = 0.5\n\t\tf.BorderSizePixel = 0\n\t\tf.Active = false\n\t\tf.ZIndex = z")
sub("transparency or 0.72", "transparency or 0.86")
# Bar bersegmen: celah lebih rapat
sub("local gapPx = 3", "local gapPx = 2")
THEME.write_text(src, encoding="utf-8")

# Seragamkan font di seluruh client, termasuk yang di-hardcode
FONTS = {
    "GothamBlack": "BuilderSansBold", "GothamBold": "BuilderSansBold",
    "GothamSemibold": "BuilderSansBold", "GothamMedium": "BuilderSansMedium",
    "Gotham": "BuilderSans", "SourceSansBold": "BuilderSansBold",
    "SourceSansSemibold": "BuilderSansMedium", "SourceSans": "BuilderSans",
    "Code": "RobotoMono",
}
pattern = re.compile(r"Enum\.Font\.(" + "|".join(FONTS) + r")\b")
total = 0
for path in pathlib.Path("src").rglob("*.luau"):
    text = path.read_bytes().decode("utf-8")
    new, n = pattern.subn(lambda m: "Enum.Font." + FONTS[m.group(1)], text)
    if n:
        path.write_bytes(new.encode("utf-8"))
        total += n
        print(f"{n:4d}  {path}")
print(f"Selesai: theme diperbarui, {total} pemakaian font diseragamkan.")
