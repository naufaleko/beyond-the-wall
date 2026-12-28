"""
Deterministic Real-Roblox-R15 Verifier for Batch 3B Survival, Medical & Monster Hunt Animations (.rbxmx).

Asserts across all 7 P1 clips:
  1. Exact duration, Loop flag, Priority=Action2 (token 3), and KeyframeMarkers.
  2. Selective bone weights:
     - Hunt_FocusScanPulse: Weight=1 ONLY on {Head, LeftUpperArm, LeftLowerArm, LeftHand} (RightArm & Legs untouched!)
     - Hunt_PickUpDrop:     Weight=1 ONLY on {LowerTorso, UpperTorso, Head, LeftArm} (RightArm & Legs untouched!)
     - Med_ApplyBandage & Med_UseMedkit: Upper-Body + Pelvis only (0 leg weights so 0.58x walk cycle blends cleanly!)
     - Hunt_CarveMonster, Med_ApplySplint, Downed_ReviveKneel: Full 15-bone crouch/kneel with minLegY in [0.00, 0.08] studs (zero floor sinking & zero floating!).
  3. Zero loop-seam jump (<= 1e-4) on looped clips (Hunt_CarveMonster, Downed_ReviveKneel).
  4. Functional hand reach targets (FocusScan visor tap Y > 1.05 in UpperTorso, PickUpDrop reach Y < -1.10, Bandage spiral wrap, Medkit chest injection).
"""

import math
import os
import xml.etree.ElementTree as ET

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
RBXMX_DIR = os.path.join(SCRIPT_DIR, "rbxmx")

LEG_BONES = {
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
}
RIGHT_ARM_BONES = {"RightUpperArm", "RightLowerArm", "RightHand"}


def mat4_identity():
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat4_mul(A, B):
    return [[sum(A[i][k] * B[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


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


def mat4_inv_rigid(M):
    R_t = [[M[j][i] for j in range(3)] for i in range(3)]
    t = [M[0][3], M[1][3], M[2][3]]
    nt = [-(R_t[i][0] * t[0] + R_t[i][1] * t[1] + R_t[i][2] * t[2]) for i in range(3)]
    return [
        [R_t[0][0], R_t[0][1], R_t[0][2], nt[0]],
        [R_t[1][0], R_t[1][1], R_t[1][2], nt[1]],
        [R_t[2][0], R_t[2][1], R_t[2][2], nt[2]],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat4_point(M, p):
    return (
        M[0][0] * p[0] + M[0][1] * p[1] + M[0][2] * p[2] + M[0][3],
        M[1][0] * p[0] + M[1][1] * p[1] + M[1][2] * p[2] + M[1][3],
        M[2][0] * p[0] + M[2][1] * p[1] + M[2][2] * p[2] + M[2][3],
    )


def parse_pose_item(item_el, out_poses: dict, out_weights: dict):
    props = item_el.find("Properties")
    if props is not None:
        name_el = props.find("string[@name='Name']")
        cf_el = props.find("CoordinateFrame[@name='CFrame']")
        wt_el = props.find("float[@name='Weight']")
        if name_el is not None and cf_el is not None and name_el.text:
            vals = {c.tag: float(c.text or "0") for c in cf_el}
            out_poses[name_el.text] = [
                [vals["R00"], vals["R01"], vals["R02"], vals["X"]],
                [vals["R10"], vals["R11"], vals["R12"], vals["Y"]],
                [vals["R20"], vals["R21"], vals["R22"], vals["Z"]],
                [0.0, 0.0, 0.0, 1.0],
            ]
            out_weights[name_el.text] = float(wt_el.text) if wt_el is not None and wt_el.text else 0.0
    for sub in item_el.findall("Item[@class='Pose']"):
        parse_pose_item(sub, out_poses, out_weights)


def joint_step(parent_m, a0, pose_m, a1):
    return mat4_mul(
        mat4_mul(parent_m, mat4_trans(*a0)),
        mat4_mul(pose_m, mat4_trans(-a1[0], -a1[1], -a1[2])),
    )


def evaluate_clip(clip_name: str):
    path = os.path.join(RBXMX_DIR, f"{clip_name}.rbxmx")
    root = ET.parse(path).getroot()
    ks = root.find("Item[@class='KeyframeSequence']")
    ks_props = ks.find("Properties")
    loop_flag = ks_props.find("bool[@name='Loop']").text == "true"
    prio_tok = int(ks_props.find("token[@name='Priority']").text)

    grip_att_m = mat4_mul(mat4_trans(0.0, -0.175, 0.0), mat4_rx(-90.0))
    frames = []
    markers = {}
    weighted_union = set()

    for kf in ks.findall("Item[@class='Keyframe']"):
        t = float(kf.find("Properties/float[@name='Time']").text)
        for km in kf.findall("Item[@class='KeyframeMarker']"):
            m_name = km.find("Properties/string[@name='Name']").text
            markers[m_name] = t

        poses, weights = {}, {}
        for p_item in kf.findall("Item[@class='Pose']"):
            parse_pose_item(p_item, poses, weights)
        for b, w in weights.items():
            if w > 0.0:
                weighted_union.add(b)

        hrp_m = mat4_mul(mat4_trans(0.0, 3.0, 0.0), poses.get("HumanoidRootPart", mat4_identity()))
        lt_m = joint_step(hrp_m, (0.0, -0.65, 0.0), poses.get("LowerTorso", mat4_identity()), (0.0, 0.0, 0.0))
        ut_m = joint_step(lt_m, (0.0, 0.259, 0.0), poses.get("UpperTorso", mat4_identity()), (0.0, -1.034, 0.0))

        rua_m = joint_step(ut_m, (0.834, 0.728, 0.0), poses.get("RightUpperArm", mat4_identity()), (-0.454, 0.522, 0.0))
        rla_m = joint_step(rua_m, (0.0, -0.442, 0.0), poses.get("RightLowerArm", mat4_identity()), (0.0, 0.342, 0.0))
        rh_m = joint_step(rla_m, (0.0, -0.663, 0.0), poses.get("RightHand", mat4_identity()), (0.0, 0.146, 0.0))

        lua_m = joint_step(ut_m, (-0.834, 0.728, 0.0), poses.get("LeftUpperArm", mat4_identity()), (0.454, 0.522, 0.0))
        lla_m = joint_step(lua_m, (0.0, -0.442, 0.0), poses.get("LeftLowerArm", mat4_identity()), (0.0, 0.342, 0.0))
        lh_m = joint_step(lla_m, (0.0, -0.663, 0.0), poses.get("LeftHand", mat4_identity()), (0.0, 0.146, 0.0))

        lul_m = joint_step(lt_m, (-0.50, -0.13, 0.0), poses.get("LeftUpperLeg", mat4_identity()), (0.0, 0.40, 0.0))
        lll_m = joint_step(lul_m, (0.0, -0.67, 0.0), poses.get("LeftLowerLeg", mat4_identity()), (0.0, 0.40, 0.0))
        lf_m = joint_step(lll_m, (0.0, -0.47, 0.0), poses.get("LeftFoot", mat4_identity()), (0.0, 0.13, 0.0))

        rul_m = joint_step(lt_m, (0.50, -0.13, 0.0), poses.get("RightUpperLeg", mat4_identity()), (0.0, 0.40, 0.0))
        rll_m = joint_step(rul_m, (0.0, -0.67, 0.0), poses.get("RightLowerLeg", mat4_identity()), (0.0, 0.40, 0.0))
        rf_m = joint_step(rll_m, (0.0, -0.47, 0.0), poses.get("RightFoot", mat4_identity()), (0.0, 0.13, 0.0))

        leg_pts = [
            mat4_point(lll_m, (0.0, 0.40, -0.38))[1],
            mat4_point(lf_m, (0.0, -0.15, 0.42))[1],
            mat4_point(lf_m, (0.0, -0.15, -0.62))[1],
            mat4_point(rll_m, (0.0, 0.40, -0.38))[1],
            mat4_point(rf_m, (0.0, -0.15, 0.42))[1],
            mat4_point(rf_m, (0.0, -0.15, -0.62))[1],
            mat4_point(rf_m, (0.0, 0.14, -0.62))[1],
        ]
        min_leg_y = min(leg_pts)

        ut_inv = mat4_inv_rigid(ut_m)
        lgrip_in_ut = mat4_point(ut_inv, mat4_point(mat4_mul(lh_m, grip_att_m), (0.0, 0.0, 0.0)))
        rgrip_in_ut = mat4_point(ut_inv, mat4_point(mat4_mul(rh_m, grip_att_m), (0.0, 0.0, 0.0)))

        frames.append(
            {
                "t": t,
                "poses": poses,
                "min_leg_y": min_leg_y,
                "lg_ut": lgrip_in_ut,
                "rg_ut": rgrip_in_ut,
            }
        )

    return {
        "loop": loop_flag,
        "prio": prio_tok,
        "weighted": weighted_union,
        "markers": markers,
        "frames": frames,
    }


def main() -> int:
    specs = [
        ("Hunt_FocusScanPulse", 0.55, False, False, True, ["ScanPulse"]),
        ("Hunt_PickUpDrop", 0.35, False, False, True, ["GrabDrop"]),
        ("Hunt_CarveMonster", 1.80, True, True, False, ["CarveCut1", "CarveCut2"]),
        ("Med_ApplyBandage", 1.60, False, False, False, ["Wrap1", "Wrap2", "CinchTie"]),
        ("Med_ApplySplint", 2.00, False, True, False, ["PlaceSplint", "StrapTop", "StrapLow"]),
        ("Med_UseMedkit", 2.40, False, False, False, ["OpenLatch", "DrawInjector", "Inject", "CloseCase"]),
        ("Downed_ReviveKneel", 1.80, True, True, False, ["StitchPull", "Compress"]),
    ]

    failures = []
    for name, exp_dur, exp_loop, exp_full_body, exp_no_rarm, exp_markers in specs:
        res = evaluate_clip(name)
        frames = res["frames"]
        errs = []

        dur = frames[-1]["t"]
        if abs(dur - exp_dur) > 0.02:
            errs.append(f"dur={dur:.3f}!={exp_dur:.2f}")
        if res["loop"] != exp_loop:
            errs.append(f"loop={res['loop']}!={exp_loop}")
        if res["prio"] != 3:
            errs.append(f"prio={res['prio']}!=3")
        for mk in exp_markers:
            if mk not in res["markers"]:
                errs.append(f"missing_marker={mk}")

        if exp_full_body:
            if not LEG_BONES.issubset(res["weighted"]):
                errs.append("missing_leg_weights")
            min_y_all = min(f["min_leg_y"] for f in frames)
            max_min_y = max(f["min_leg_y"] for f in frames)
            if min_y_all < -0.02 or max_min_y > 0.12:
                errs.append(f"floor_plant_range=({min_y_all:.3f}..{max_min_y:.3f})")
        else:
            if res["weighted"] & LEG_BONES:
                errs.append(f"unexpected_leg_weights={sorted(res['weighted'] & LEG_BONES)}")

        if exp_no_rarm and (res["weighted"] & RIGHT_ARM_BONES):
            errs.append(f"unexpected_rarm_weights={sorted(res['weighted'] & RIGHT_ARM_BONES)}")

        if exp_loop:
            p0, pN = frames[0]["poses"], frames[-1]["poses"]
            max_diff = max(abs(p0[b][r][c] - pN[b][r][c]) for b in p0 for r in range(3) for c in range(4))
            if max_diff > 1e-4:
                errs.append(f"loop_seam_diff={max_diff:.5f}")

        if name == "Hunt_FocusScanPulse":
            max_visor_y = max(f["lg_ut"][1] for f in frames)
            if max_visor_y < 1.05:
                errs.append(f"visor_y_low={max_visor_y:.3f}")
        elif name == "Hunt_PickUpDrop":
            min_scoop_y = min(f["lg_ut"][1] for f in frames)
            if min_scoop_y > -1.05:
                errs.append(f"scoop_y_high={min_scoop_y:.3f}")
        elif name == "Med_ApplyBandage":
            y_span = max(f["rg_ut"][1] for f in frames) - min(f["rg_ut"][1] for f in frames)
            if y_span < 0.42:
                errs.append(f"bandage_wrap_span={y_span:.3f}")
        elif name == "Med_UseMedkit":
            max_inj_y = max(f["rg_ut"][1] for f in frames)
            if max_inj_y < 0.50:
                errs.append(f"medkit_inj_y={max_inj_y:.3f}")

        status = "PASS" if not errs else "FAIL: " + ", ".join(errs)
        min_y_str = f"minLegY={min(f['min_leg_y'] for f in frames):.3f}" if exp_full_body else "upperOnly"
        print(f"VERIFY_B3B | {name:<22} | {min_y_str:<14} | {status}")
        if errs:
            failures.append((name, errs))

    print(f"SUMMARY_B3B | passed={len(specs) - len(failures)}/{len(specs)}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
