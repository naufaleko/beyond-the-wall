import json
src = r"C:\Users\ASUS\Documents\Code\Roblox Development\Test-map\assets\blender\horizon_arsenal\hzd_combat_anims.json"
out = r"C:\Users\ASUS\Documents\Code\Roblox Development\Test-map\assets\blender\horizon_arsenal\AnimData.luau"
data = json.load(open(src, encoding="utf-8"))
bones = [
    "LowerTorso", "UpperTorso", "Head",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
]

def fmt(v):
    if abs(v) < 1e-4:
        return "0"
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s

lines = [
    "-- Sampled 30fps R15 combat animations authored in Blender 5.2.1 LTS.",
    "-- LowerTorso packs 7 floats (tx,ty,tz,qx,qy,qz,qw); all other bones pack 4 floats (qx,qy,qz,qw).",
    "local D = {}",
    "D.B = {" + ",".join(f'"{b}"' for b in bones) + "}",
]
for name, spec in data.items():
    frames = spec["frames"]
    sub = frames[::2]
    if sub[-1] is not frames[-1]:
        sub.append(frames[-1])
    fstrs = []
    for fr in sub:
        vals = []
        for b in bones:
            vals.extend(fmt(v) for v in fr[b])
        fstrs.append("{" + ",".join(vals) + "}")
    lines.append(f'D["{name}"]={{d={spec["duration"]},n={len(sub)},f={{' + ",".join(fstrs) + "}}")
lines.append("return D")
txt = "\n".join(lines) + "\n"
with open(out, "w", encoding="utf-8") as f:
    f.write(txt)
print(f"WROTE {out} bytes={len(txt)} clips={len(data)}")
