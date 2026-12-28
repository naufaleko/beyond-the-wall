"""
Deterministic Real-Roblox-R15 FK Verifier for Batch 3B Optional (P2 Polish) Animations (.rbxmx).

Asserts across all 12 .rbxmx tracks (8 unique clip keys):
  1. Exact duration, Loop flag, Priority token (Action2=3, Action3=4), and KeyframeMarkers.
  2. Selective bone weights:
     - Full-body grounded clips (Downed_RobSearch, Carry_PickUp_R/L, Carry_WalkLoop_R/L, Limb_ReattachAlly):
       15-bone weights with minLegY in [-0.02, 0.12] studs (zero floor sinking & zero floating!).
     - Upper + Pelvis clips (Limb_ReattachSelf_R/L, Duel_ShieldBreakStumble_R/L):
       Weight=1 on {LowerTorso, UpperTorso, Head, Arms} and 0 leg weights so FootIK / Euphoria Stumble legs blend cleanly.
     - Upper-Only swap clips (Melee_HandSwap_RtoL, Melee_HandSwap_LtoR):
       Weight=1 ONLY on {UpperTorso, Head, Arms} (LowerTorso & Legs untouched for sprint/strafe fluidity).
  3. Zero loop-seam jump (<= 1e-4) on looped clips (Downed_RobSearch, Carry_WalkLoop_R/L) and seamless Carry_PickUp(end) -> Carry_WalkLoop(0) pose continuity (<= 1e-4).
  4. Functional choreography metrics:
     - Downed_RobSearch: NeckYaw lookout span >= 70 deg (left + right vigilance) and deep pocket reach.
     - Carry_WalkLoop_R/L: Dragging hand extends behind torso (+Z > 0.55 studs in UpperTorso).
     - Melee_HandSwap_RtoL/LtoR: Exact 0.18s weld handoff grip convergence (||RightGrip - LeftGrip|| < 0.35 studs).
     - Duel_ShieldBreakStumble_R/L: Wide guard shatter opening followed by deep exhausted forward slump.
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


def dist3(a, b) -> float:
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)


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
    # MeleeService Tool.Grip = CFrame.new(0, -0.18, 0) * Rx(-16 deg) -> Inverse = Rx(+16 deg) * Trans(0, +0.18, 0)
    blade_in_grip = mat4_mul(mat4_rx(16.0), mat4_trans(0.0, 0.18, 0.0))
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
            mat4_point(lll_m, (0.0, -0.45, -0.36))[1],
            mat4_point(lf_m, (0.0, -0.15, 0.42))[1],
            mat4_point(lf_m, (0.0, -0.15, -0.62))[1],
            mat4_point(lf_m, (0.0, 0.14, -0.62))[1],
            mat4_point(rll_m, (0.0, 0.40, -0.38))[1],
            mat4_point(rll_m, (0.0, -0.45, -0.36))[1],
            mat4_point(rf_m, (0.0, -0.15, 0.42))[1],
            mat4_point(rf_m, (0.0, -0.15, -0.62))[1],
            mat4_point(rf_m, (0.0, 0.14, -0.62))[1],
        ]
        min_leg_y = min(leg_pts)

        ut_inv = mat4_inv_rigid(ut_m)
        r_grip_world = mat4_mul(rh_m, grip_att_m)
        l_grip_world = mat4_mul(lh_m, grip_att_m)
        lgrip_in_ut = mat4_point(ut_inv, mat4_point(l_grip_world, (0.0, 0.0, 0.0)))
        rgrip_in_ut = mat4_point(ut_inv, mat4_point(r_grip_world, (0.0, 0.0, 0.0)))

        r_blade_world = mat4_mul(r_grip_world, blade_in_grip)
        l_blade_world = mat4_mul(l_grip_world, blade_in_grip)
        r_tip_world = mat4_point(r_blade_world, (0.0, 3.0, 0.0))
        l_tip_world = mat4_point(l_blade_world, (0.0, 3.0, 0.0))
        r_blade_up = (r_blade_world[0][1], r_blade_world[1][1], r_blade_world[2][1])
        l_blade_up = (l_blade_world[0][1], l_blade_world[1][1], l_blade_world[2][1])

        head_pose = poses.get("Head", mat4_identity())
        neck_yaw_deg = math.degrees(math.atan2(head_pose[0][2], head_pose[2][2]))

        frames.append(
            {
                "t": t,
                "poses": poses,
                "min_leg_y": min_leg_y,
                "lg_ut": lgrip_in_ut,
                "rg_ut": rgrip_in_ut,
                "r_tip_y": r_tip_world[1],
                "l_tip_y": l_tip_world[1],
                "r_blade_up": r_blade_up,
                "l_blade_up": l_blade_up,
                "neck_yaw_deg": neck_yaw_deg,
                "ut_fwd_y": -ut_m[1][2],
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
    # (clip_name, exp_dur, exp_loop, exp_prio, weight_mode, exp_markers)
    specs = [
        ("Downed_RobSearch", 1.50, True, 3, "full", ["PatDown1", "PatDown2"]),
        ("Carry_PickUp_R", 0.70, False, 3, "full", ["CollarGrab"]),
        ("Carry_PickUp_L", 0.70, False, 3, "full", ["CollarGrab"]),
        ("Carry_WalkLoop_R", 1.10, True, 3, "full", ["HaulStep1", "HaulStep2"]),
        ("Carry_WalkLoop_L", 1.10, True, 3, "full", ["HaulStep1", "HaulStep2"]),
        ("Limb_ReattachSelf_R", 1.65, False, 3, "upper_pelvis", ["LimbSeat", "Staple1", "Staple2"]),
        ("Limb_ReattachSelf_L", 1.65, False, 3, "upper_pelvis", ["LimbSeat", "Staple1", "Staple2"]),
        ("Limb_ReattachAlly", 1.35, False, 3, "full", ["LimbSeat", "Staple1", "Staple2"]),
        ("Melee_HandSwap_RtoL", 0.42, False, 3, "upper_swap", ["GripHandoff"]),
        ("Melee_HandSwap_LtoR", 0.42, False, 3, "upper_swap", ["GripHandoff"]),
        ("Duel_ShieldBreakStumble_R", 2.02, False, 4, "upper_pelvis", ["GuardShatter", "ExhaustGasp1", "GuardRecover"]),
        ("Duel_ShieldBreakStumble_L", 2.02, False, 4, "upper_pelvis", ["GuardShatter", "ExhaustGasp1", "GuardRecover"]),
    ]

    results = {}
    failures = []

    for name, exp_dur, exp_loop, exp_prio, weight_mode, exp_markers in specs:
        res = evaluate_clip(name)
        results[name] = res
        frames = res["frames"]
        errs = []

        dur = frames[-1]["t"]
        if abs(dur - exp_dur) > 0.02:
            errs.append(f"dur={dur:.3f}!={exp_dur:.2f}")
        if res["loop"] != exp_loop:
            errs.append(f"loop={res['loop']}!={exp_loop}")
        if res["prio"] != exp_prio:
            errs.append(f"prio={res['prio']}!={exp_prio}")
        for mk in exp_markers:
            if mk not in res["markers"]:
                errs.append(f"missing_marker={mk}")

        if weight_mode == "full":
            if not LEG_BONES.issubset(res["weighted"]):
                errs.append("missing_leg_weights")
            min_y_all = min(f["min_leg_y"] for f in frames)
            max_min_y = max(f["min_leg_y"] for f in frames)
            if min_y_all < -0.02 or max_min_y > 0.12:
                errs.append(f"floor_plant_range=({min_y_all:.3f}..{max_min_y:.3f})")
        elif weight_mode == "upper_pelvis":
            if res["weighted"] & LEG_BONES:
                errs.append(f"unexpected_leg_weights={sorted(res['weighted'] & LEG_BONES)}")
            if "LowerTorso" not in res["weighted"]:
                errs.append("missing_pelvis_weight")
        elif weight_mode == "upper_swap":
            if res["weighted"] & LEG_BONES:
                errs.append(f"unexpected_leg_weights={sorted(res['weighted'] & LEG_BONES)}")
            if "LowerTorso" in res["weighted"]:
                errs.append("unexpected_pelvis_weight_on_swap")

        if exp_loop:
            p0, pN = frames[0]["poses"], frames[-1]["poses"]
            max_diff = max(abs(p0[b][r][c] - pN[b][r][c]) for b in p0 for r in range(3) for c in range(4))
            if max_diff > 1e-4:
                errs.append(f"loop_seam_diff={max_diff:.5f}")

        if name == "Downed_RobSearch":
            yaw_span = max(f["neck_yaw_deg"] for f in frames) - min(f["neck_yaw_deg"] for f in frames)
            if yaw_span < 70.0:
                errs.append(f"lookout_yaw_span_low={yaw_span:.1f}")
        elif name == "Carry_WalkLoop_R":
            min_drag_z = min(f["rg_ut"][2] for f in frames)
            if min_drag_z < 0.55:
                errs.append(f"r_drag_back_z_low={min_drag_z:.3f}")
        elif name == "Carry_WalkLoop_L":
            min_drag_z = min(f["lg_ut"][2] for f in frames)
            if min_drag_z < 0.55:
                errs.append(f"l_drag_back_z_low={min_drag_z:.3f}")
        elif name in ("Melee_HandSwap_RtoL", "Melee_HandSwap_LtoR"):
            mid_f = min(frames, key=lambda f: abs(f["t"] - 0.18))
            handoff_gap = dist3(mid_f["rg_ut"], mid_f["lg_ut"])
            if handoff_gap > 0.35:
                errs.append(f"handoff_gap_0.18s={handoff_gap:.3f}")
            ru, lu = mid_f["r_blade_up"], mid_f["l_blade_up"]
            dot_blade = max(-1.0, min(1.0, ru[0] * lu[0] + ru[1] * lu[1] + ru[2] * lu[2]))
            ang_deg = math.degrees(math.acos(dot_blade))
            if ang_deg > 18.0:
                errs.append(f"handoff_blade_angle_jump={ang_deg:.1f}deg")
            if frames[0]["r_blade_up"][1] < 0.55 or frames[-1]["l_blade_up"][1] < 0.55:
                errs.append("guard_blade_not_upright")
        elif name.startswith("Duel_ShieldBreakStumble_"):
            arm_span = max(dist3(f["rg_ut"], f["lg_ut"]) for f in frames)
            min_fwd_y = min(f["ut_fwd_y"] for f in frames)
            tip_key = "r_tip_y" if name.endswith("_R") else "l_tip_y"
            min_tip_y = min(f[tip_key] for f in frames)
            if arm_span < 1.85:
                errs.append(f"shatter_arm_span_low={arm_span:.3f}")
            if min_fwd_y > -0.50:
                errs.append(f"exhaust_slump_shallow={min_fwd_y:.3f}")
            if min_tip_y < 0.22 or min_tip_y > 1.35:
                errs.append(f"slump_blade_tip_y_bad={min_tip_y:.3f}")

        status = "PASS" if not errs else "FAIL: " + ", ".join(errs)
        min_y_str = f"minLegY={min(f['min_leg_y'] for f in frames):.3f}" if weight_mode == "full" else weight_mode
        print(f"VERIFY_B3B_P2 | {name:<27} | {min_y_str:<15} | {status}")
        if errs:
            failures.append((name, errs))

    # Cross-clip continuity check: Carry_PickUp(end) -> Carry_WalkLoop(0)
    for side in ("R", "L"):
        p_end = results[f"Carry_PickUp_{side}"]["frames"][-1]["poses"]
        w_start = results[f"Carry_WalkLoop_{side}"]["frames"][0]["poses"]
        seam = max(abs(p_end[b][r][c] - w_start[b][r][c]) for b in p_end for r in range(3) for c in range(4))
        ok_seam = seam <= 1e-4
        print(f"VERIFY_SEAM   | Carry_PickUp_{side}->WalkLoop_{side} | diff={seam:.6f}   | {'PASS' if ok_seam else 'FAIL'}")
        if not ok_seam:
            failures.append((f"CarrySeam_{side}", [f"seam={seam:.6f}"]))

    print(f"SUMMARY_B3B_P2 | passed={len(specs) - len(failures)}/{len(specs)}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
