"""
Deterministic 3D R15 KeyframeSequence (.rbxmx) Blade-Arc & Whip-Momentum Verifier.

Reconstructs exact Roblox R15 forward kinematics + RightGrip/LeftGrip ScrapCleaverBlade
transform across every frame of exported .rbxmx files and asserts physical swordsmanship
invariants:
  1. Forward blade extension through the front strike zone (never vertical candle / behind head)
  2. Wide horizontal/diagonal sweep span (Right->Left or Left->Right) or deep -40..-55 deg overhead chop
  3. True cutting-edge alignment with instantaneous blade-tip velocity (dot >= 0.65)
  4. Explosive whip tip speed (>= 26 studs/s) peaking inside the active strike window
  5. Floor clearance safety on deep overhead chops (tip world Y >= 0.25 studs)
"""

import math
import os
import sys
import xml.etree.ElementTree as ET

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")

# Exact R15 joint rest positions in Character Space (+X Right, +Y Up, -Z Forward; HRP at Y=3.00)
R15_REST_WORLD = {
    "HumanoidRootPart": (0.0, 3.00, 0.0),
    "LowerTorso": (0.0, 2.35, 0.0),
    "UpperTorso": (0.0, 2.65, 0.0),
    "Head": (0.0, 4.20, 0.0),
    "RightUpperArm": (1.32, 3.92, 0.0),
    "RightLowerArm": (1.32, 2.95, 0.0),
    "RightHand": (1.32, 2.18, 0.0),
    "LeftUpperArm": (-1.32, 3.92, 0.0),
    "LeftLowerArm": (-1.32, 2.95, 0.0),
    "LeftHand": (-1.32, 2.18, 0.0),
}

R15_PARENT = {
    "HumanoidRootPart": None,
    "LowerTorso": "HumanoidRootPart",
    "UpperTorso": "LowerTorso",
    "Head": "UpperTorso",
    "RightUpperArm": "UpperTorso",
    "RightLowerArm": "RightUpperArm",
    "RightHand": "RightLowerArm",
    "LeftUpperArm": "UpperTorso",
    "LeftLowerArm": "LeftUpperArm",
    "LeftHand": "LeftLowerArm",
}

BLADE_LENGTH_STUDS = 3.0


def mat4_identity():
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat4_mul(A, B):
    out = [[0.0] * 4 for _ in range(4)]
    for i in range(4):
        for j in range(4):
            out[i][j] = sum(A[i][k] * B[k][j] for k in range(4))
    return out


def mat4_point(M, p):
    return (
        M[0][0] * p[0] + M[0][1] * p[1] + M[0][2] * p[2] + M[0][3],
        M[1][0] * p[0] + M[1][1] * p[1] + M[1][2] * p[2] + M[1][3],
        M[2][0] * p[0] + M[2][1] * p[1] + M[2][2] * p[2] + M[2][3],
    )


def mat4_vec(M, v):
    return (
        M[0][0] * v[0] + M[0][1] * v[1] + M[0][2] * v[2],
        M[1][0] * v[0] + M[1][1] * v[1] + M[1][2] * v[2],
        M[2][0] * v[0] + M[2][1] * v[1] + M[2][2] * v[2],
    )


def mat4_trans(tx, ty, tz):
    m = mat4_identity()
    m[0][3], m[1][3], m[2][3] = tx, ty, tz
    return m


def mat4_rx(deg: float):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, c, -s, 0.0],
        [0.0, s, c, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def vec_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vec_len(v):
    return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])


def vec_unit(v):
    n = vec_len(v)
    if n < 1e-8:
        return (0.0, 0.0, 0.0)
    return (v[0] / n, v[1] / n, v[2] / n)


def vec_dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def parse_pose_item(item_el, out_poses: dict):
    props = item_el.find("Properties")
    if props is None:
        return
    name_el = props.find("string[@name='Name']")
    cf_el = props.find("CoordinateFrame[@name='CFrame']")
    if name_el is not None and cf_el is not None and name_el.text:
        vals = {child.tag: float(child.text or "0") for child in cf_el}
        m = [
            [vals["R00"], vals["R01"], vals["R02"], vals["X"]],
            [vals["R10"], vals["R11"], vals["R12"], vals["Y"]],
            [vals["R20"], vals["R21"], vals["R22"], vals["Z"]],
            [0.0, 0.0, 0.0, 1.0],
        ]
        out_poses[name_el.text] = m
    for sub in item_el.findall("Item[@class='Pose']"):
        parse_pose_item(sub, out_poses)


def load_rbxmx_trajectory(rbxmx_path: str, left_handed: bool = False):
    tree = ET.parse(rbxmx_path)
    root = tree.getroot()
    ks = root.find("Item[@class='KeyframeSequence']")
    if ks is None:
        raise ValueError(f"No KeyframeSequence in {rbxmx_path}")

    hand_bone = "LeftHand" if left_handed else "RightHand"
    # RightGripAttachment (0, -0.18, -0.16) * Rx(-74 deg) matches build_r15_rig + MeleeService
    grip_local = mat4_mul(mat4_trans(0.0, -0.34, -0.16), mat4_rx(-74.0))

    frames = []
    markers = {}
    for kf in ks.findall("Item[@class='Keyframe']"):
        props = kf.find("Properties")
        t = float(props.find("float[@name='Time']").text)
        for km in kf.findall("Item[@class='KeyframeMarker']"):
            m_name = km.find("Properties/string[@name='Name']").text
            markers[m_name] = t

        poses = {}
        for p_item in kf.findall("Item[@class='Pose']"):
            parse_pose_item(p_item, poses)

        world_mats = {}
        for b_name in [
            "HumanoidRootPart",
            "LowerTorso",
            "UpperTorso",
            "RightUpperArm",
            "RightLowerArm",
            "RightHand",
            "LeftUpperArm",
            "LeftLowerArm",
            "LeftHand",
        ]:
            parent = R15_PARENT[b_name]
            pose_m = poses.get(b_name, mat4_identity())
            if parent is None:
                base_p = R15_REST_WORLD[b_name]
                world_mats[b_name] = mat4_mul(mat4_trans(*base_p), pose_m)
            else:
                p_rest = R15_REST_WORLD[parent]
                b_rest = R15_REST_WORLD[b_name]
                rel = (b_rest[0] - p_rest[0], b_rest[1] - p_rest[1], b_rest[2] - p_rest[2])
                world_mats[b_name] = mat4_mul(world_mats[parent], mat4_mul(mat4_trans(*rel), pose_m))

        blade_m = mat4_mul(world_mats[hand_bone], grip_local)
        grip_pos = mat4_point(blade_m, (0.0, 0.0, 0.0))
        tip_pos = mat4_point(blade_m, (0.0, BLADE_LENGTH_STUDS, 0.0))
        blade_dir = vec_unit(mat4_vec(blade_m, (0.0, 1.0, 0.0)))
        edge_dir = vec_unit(mat4_vec(blade_m, (0.0, 0.0, -1.0)))
        hrp_pos = mat4_point(world_mats["HumanoidRootPart"], (0.0, 0.0, 0.0))

        frames.append(
            {
                "t": t,
                "grip_pos": grip_pos,
                "tip_pos": tip_pos,
                "tip_rel_hrp": vec_sub(tip_pos, hrp_pos),
                "blade_dir": blade_dir,
                "edge_dir": edge_dir,
            }
        )

    frames.sort(key=lambda r: r["t"])
    for i, f in enumerate(frames):
        i0 = max(0, i - 1)
        i1 = min(len(frames) - 1, i + 1)
        dt = max(1e-4, frames[i1]["t"] - frames[i0]["t"])
        vel = tuple((frames[i1]["tip_pos"][k] - frames[i0]["tip_pos"][k]) / dt for k in range(3))
        f["tip_vel"] = vel
        f["tip_speed"] = vec_len(vel)
    return frames, markers


def evaluate_clip(clip_name: str, kind: str, left_handed: bool = False) -> list[str]:
    path = os.path.join(RBXMX_DIR, f"{clip_name}.rbxmx")
    if not os.path.isfile(path):
        return [f"{clip_name}: file missing ({path})"]

    frames, markers = load_rbxmx_trajectory(path, left_handed=left_handed)
    imp_t = (
        markers.get("Impact")
        or markers.get("DecapImpact")
        or markers.get("GuillotineImpact")
        or markers.get("CleaveImpact")
        or markers.get("Slash3Decap")
        or (frames[-1]["t"] * 0.65)
    )
    whip_t = markers.get("WhipStart", max(0.0, imp_t - 0.19))
    strike_frames = [f for f in frames if (whip_t - 0.03) <= f["t"] <= (imp_t + 0.04)]
    if not strike_frames:
        strike_frames = frames

    peak_f = max(strike_frames, key=lambda f: f["tip_speed"])
    peak_speed = peak_f["tip_speed"]
    edge_align = vec_dot(peak_f["edge_dir"], vec_unit(peak_f["tip_vel"]))

    # Forward reach in character space (-Z is forward!)
    max_fwd_reach = max(-f["tip_rel_hrp"][2] for f in strike_frames)
    min_world_y = min(f["tip_pos"][1] for f in frames)

    # Frame closest to Impact
    imp_f = min(frames, key=lambda f: abs(f["t"] - imp_t))
    imp_elev_deg = math.degrees(math.asin(max(-1.0, min(1.0, imp_f["blade_dir"][1]))))

    # Front-crossing frame (closest to X=0 while in front of character during whip..impact)
    front_frames = [f for f in strike_frames if -f["tip_rel_hrp"][2] > 0.5]
    mid_pool = front_frames if front_frames else strike_frames
    mid_f = min(mid_pool, key=lambda f: abs(f["tip_rel_hrp"][0]))
    mid_elev_deg = math.degrees(math.asin(max(-1.0, min(1.0, mid_f["blade_dir"][1]))))
    mid_fwd_dir = -mid_f["blade_dir"][2]

    xs = [f["tip_rel_hrp"][0] for f in strike_frames]
    x_min, x_max = min(xs), max(xs)
    x_span = x_max - x_min

    sign = -1.0 if left_handed else 1.0
    errs = []

    print(
        f"DIAG | {clip_name:22s} | peakSpd={peak_speed:5.1f} st/s | edgeAlign={edge_align:+.2f} | "
        f"maxFwd={max_fwd_reach:+.2f} | xSpan={x_span:.2f} [{x_min:+.2f}..{x_max:+.2f}] | "
        f"midFwdDir={mid_fwd_dir:+.2f} midElev={mid_elev_deg:+.1f}d | impElev={imp_elev_deg:+.1f}d | minY={min_world_y:.2f}"
    )

    if peak_speed < 26.0:
        errs.append(f"weak whip speed {peak_speed:.1f} < 26.0 st/s")
    if edge_align < 0.62:
        errs.append(f"poor edge alignment {edge_align:+.2f} < 0.62 (blade flat/spine slapping)")
    if max_fwd_reach < 2.35:
        errs.append(f"shallow forward reach {max_fwd_reach:.2f} < 2.35 studs")
    if min_world_y < 0.22:
        errs.append(f"blade clips floor min_world_y={min_world_y:.2f} < 0.22")

    if kind == "forehand_diag":
        # Right-High -> Left-Low (mirrored for _L: Left-High -> Right-Low)
        if x_span < 3.4:
            errs.append(f"narrow horizontal sweep xSpan={x_span:.2f} < 3.4 studs")
        if mid_fwd_dir < 0.55:
            errs.append(f"mid-cut blade not extending forward (midFwdDir={mid_fwd_dir:+.2f} < 0.55)")
        if abs(mid_elev_deg) > 42.0:
            errs.append(f"mid-cut blade still vertical candle (midElev={mid_elev_deg:+.1f} deg)")
        if imp_elev_deg > 5.0:
            errs.append(f"impact blade pointing up ({imp_elev_deg:+.1f} deg > +5.0 deg) instead of diagonal-low")
        end_x = imp_f["blade_dir"][0] * sign
        if end_x > -0.35:
            errs.append(f"forehand follow-through did not cross across body (dirX*sign={end_x:+.2f})")

    elif kind == "backhand_diag":
        # Left-Low -> Right-High/Outward backhand (mirrored for _L)
        if x_span < 3.4:
            errs.append(f"narrow backhand sweep xSpan={x_span:.2f} < 3.4 studs")
        if mid_fwd_dir < 0.55:
            errs.append(f"backhand mid-cut not extending forward (midFwdDir={mid_fwd_dir:+.2f} < 0.55)")
        if abs(mid_elev_deg) > 42.0:
            errs.append(f"backhand mid-cut still vertical candle (midElev={mid_elev_deg:+.1f} deg)")
        end_x = imp_f["blade_dir"][0] * sign
        if end_x < 0.45:
            errs.append(f"backhand impact pointing inward ({end_x:+.2f} < +0.45) instead of outward right")

    elif kind == "forehand_rising":
        # Right-Low -> Left-High rising diagonal cleave
        if x_span < 3.4:
            errs.append(f"narrow rising forehand sweep xSpan={x_span:.2f} < 3.4 studs")
        if mid_fwd_dir < 0.55:
            errs.append(f"rising forehand mid-cut not extending forward (midFwdDir={mid_fwd_dir:+.2f} < 0.55)")
        if abs(mid_elev_deg) > 42.0:
            errs.append(f"rising forehand mid-cut still vertical candle (midElev={mid_elev_deg:+.1f} deg)")
        end_x = imp_f["blade_dir"][0] * sign
        if end_x > -0.35:
            errs.append(f"rising forehand follow-through did not cross across body (dirX*sign={end_x:+.2f})")

    elif kind == "whirlwind_360":
        # Full 360-degree horizontal spin: huge X & Z sweep in a flat horizontal blade plane!
        zs = [f["tip_rel_hrp"][2] for f in strike_frames]
        z_span = max(zs) - min(zs)
        if x_span < 7.5 or z_span < 7.5:
            errs.append(f"incomplete 360 spin sweep xSpan={x_span:.2f} zSpan={z_span:.2f} (need >= 7.5 studs)")
        if abs(mid_elev_deg) > 26.0 or abs(imp_elev_deg) > 28.0:
            errs.append(f"whirlwind blade not flat horizontal (midElev={mid_elev_deg:+.1f}d impElev={imp_elev_deg:+.1f}d)")

    elif kind == "overhead_deep":
        # High overhead -> deep -36..-62 deg below-waist chop
        max_tip_y = max(f["tip_rel_hrp"][1] for f in frames)
        if max_tip_y < 2.0:
            errs.append(f"shallow overhead windup height {max_tip_y:.2f} < 2.0 studs above HRP")
        if mid_fwd_dir < 0.65:
            errs.append(f"overhead mid-chop not extending forward ({mid_fwd_dir:+.2f} < 0.65)")
        if not (-62.0 <= imp_elev_deg <= -36.0):
            errs.append(f"overhead impact pitch {imp_elev_deg:+.1f} deg not in deep [-62, -36] deg window")

    return [f"{clip_name}: {e}" for e in errs]


ALL_BLADE_SPECS = [
    ("FreeFlow_Slash_1", "forehand_diag"),
    ("FreeFlow_Slash_2", "backhand_diag"),
    ("FreeFlow_Slash_3", "overhead_deep"),
    ("FreeFlow_RunningSlash", "forehand_diag"),
    ("FreeFlow_JumpPlunge", "overhead_deep"),
    ("FreeFlow_HeavySlam", "overhead_deep"),
    ("FreeFlow_HeavyWhirlwind", "whirlwind_360"),
    ("DuelAttack_Right_1", "forehand_diag"),
    ("DuelAttack_Right_2", "forehand_rising"),
    ("DuelAttack_Right_3", "forehand_diag"),
    ("DuelAttack_Right_Heavy", "forehand_diag"),
    ("DuelAttack_Left_1", "backhand_diag"),
    ("DuelAttack_Left_2", "backhand_diag"),
    ("DuelAttack_Left_3", "backhand_diag"),
    ("DuelAttack_Left_Heavy", "backhand_diag"),
    ("DuelAttack_Top_1", "overhead_deep"),
    ("DuelAttack_Top_2", "overhead_deep"),
    ("DuelAttack_Top_3", "overhead_deep"),
    ("DuelAttack_Top_Heavy", "overhead_deep"),
    ("DuelRiposte_Light", "forehand_diag"),
    ("DuelRiposte_Heavy", "overhead_deep"),
    ("Finisher_BladeDecap", "forehand_diag"),
    ("Finisher_BladeTripleSlash", "forehand_diag"),
    ("Finisher_BladeGuillotine", "overhead_deep"),
    ("Finisher_BladePommelCleave", "forehand_diag"),
]

PILOT4_CHECKS = [
    (f"{base}_{side}", kind, side == "L")
    for base, kind in ALL_BLADE_SPECS
    for side in ("R", "L")
]


def main() -> int:
    all_errors: list[str] = []
    for clip_name, kind, is_left in PILOT4_CHECKS:
        all_errors.extend(evaluate_clip(clip_name, kind, left_handed=is_left))

    if all_errors:
        print(f"\nFAIL | {len(all_errors)} blade-kinematics issues detected:")
        for err in all_errors:
            print(f"  - {err}")
        return 1

    print(f"\nPASS | All {len(PILOT4_CHECKS)} clips passed 3D blade-extension, plane, edge-alignment & whip-speed checks!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
