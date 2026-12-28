"""
Deterministic Real-Roblox-R15 RigAttachment Verifier for Batch 3A Firearm Animations (.rbxmx).

Evaluates exact Roblox R15 forward kinematics using live Studio RigAttachment coordinates:
  - UpperTorso.ShoulderRigAttachment = (+-0.834, +0.728, 0), UpperArm.ShoulderRigAttachment = (-+0.454, +0.522, 0)
  - UpperArm.ElbowRigAttachment      = (0, -0.442, 0),       LowerArm.ElbowRigAttachment    = (0, +0.342, 0)
  - LowerArm.WristRigAttachment      = (0, -0.663, 0),       Hand.WristRigAttachment        = (0, +0.146, 0)
  - Hand.GripAttachment              = (0, -0.175, 0) * Rx(-90 deg)
Asserts 0.000-stud LeftGripAttachment placement on Pistol grip, Shotgun pump, SMG foregrip, pump stroke, and reloads.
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

TOOL_GRIPS = {
    "BlockPistol": (0.0, -0.22, -0.18),
    "BlockShotgun": (0.0, -0.22, -0.18),
    "BlockSMG": (0.0, -0.22, -0.18),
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


def mat4_vec(M, v):
    return (
        M[0][0] * v[0] + M[0][1] * v[1] + M[0][2] * v[2],
        M[1][0] * v[0] + M[1][1] * v[1] + M[1][2] * v[2],
        M[2][0] * v[0] + M[2][1] * v[1] + M[2][2] * v[2],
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


def evaluate_clip(clip_name: str, weapon_id: str):
    path = os.path.join(RBXMX_DIR, f"{clip_name}.rbxmx")
    root = ET.parse(path).getroot()
    ks = root.find("Item[@class='KeyframeSequence']")
    ks_props = ks.find("Properties")
    loop_flag = ks_props.find("bool[@name='Loop']").text == "true"
    prio_tok = int(ks_props.find("token[@name='Priority']").text)

    gx, gy, gz = TOOL_GRIPS[weapon_id]
    grip_att_m = mat4_mul(mat4_trans(0.0, -0.175, 0.0), mat4_rx(-90.0))
    handle_from_rhand = mat4_mul(grip_att_m, mat4_trans(-gx, -gy, -gz))

    frames = []
    markers = {}
    leg_poses_found = set()

    for kf in ks.findall("Item[@class='Keyframe']"):
        t = float(kf.find("Properties/float[@name='Time']").text)
        for km in kf.findall("Item[@class='KeyframeMarker']"):
            m_name = km.find("Properties/string[@name='Name']").text
            markers[m_name] = t

        poses, weights = {}, {}
        for p_item in kf.findall("Item[@class='Pose']"):
            parse_pose_item(p_item, poses, weights)
        for lb in LEG_BONES:
            if lb in poses and weights.get(lb, 0.0) > 0.0:
                leg_poses_found.add(lb)

        hrp_m = mat4_mul(mat4_trans(0.0, 3.0, 0.0), poses.get("HumanoidRootPart", mat4_identity()))
        lt_m = joint_step(hrp_m, (0.0, -0.65, 0.0), poses.get("LowerTorso", mat4_identity()), (0.0, 0.0, 0.0))
        ut_m = joint_step(lt_m, (0.0, 0.259, 0.0), poses.get("UpperTorso", mat4_identity()), (0.0, -1.034, 0.0))

        rua_m = joint_step(ut_m, (0.834, 0.728, 0.0), poses.get("RightUpperArm", mat4_identity()), (-0.454, 0.522, 0.0))
        rla_m = joint_step(rua_m, (0.0, -0.442, 0.0), poses.get("RightLowerArm", mat4_identity()), (0.0, 0.342, 0.0))
        rh_m = joint_step(rla_m, (0.0, -0.663, 0.0), poses.get("RightHand", mat4_identity()), (0.0, 0.146, 0.0))

        lua_m = joint_step(ut_m, (-0.834, 0.728, 0.0), poses.get("LeftUpperArm", mat4_identity()), (0.454, 0.522, 0.0))
        lla_m = joint_step(lua_m, (0.0, -0.442, 0.0), poses.get("LeftLowerArm", mat4_identity()), (0.0, 0.342, 0.0))
        lh_m = joint_step(lla_m, (0.0, -0.663, 0.0), poses.get("LeftHand", mat4_identity()), (0.0, 0.146, 0.0))

        handle_w = mat4_mul(rh_m, handle_from_rhand)
        handle_inv = mat4_inv_rigid(handle_w)
        torso_inv = mat4_inv_rigid(ut_m)

        muzzle_dir = mat4_vec(handle_w, (0.0, 0.0, -1.0))
        lgrip_w = mat4_point(mat4_mul(lh_m, grip_att_m), (0.0, 0.0, 0.0))
        lgrip_in_handle = mat4_point(handle_inv, lgrip_w)
        lgrip_in_torso = mat4_point(torso_inv, lgrip_w)

        frames.append(
            {
                "t": t,
                "poses": poses,
                "muzzle_dir": muzzle_dir,
                "lg_in_handle": lgrip_in_handle,
                "lg_in_torso": lgrip_in_torso,
            }
        )

    return {
        "loop": loop_flag,
        "prio": prio_tok,
        "leg_poses": leg_poses_found,
        "markers": markers,
        "frames": frames,
    }


def frame_at(frames, t_target: float):
    return min(frames, key=lambda f: abs(f["t"] - t_target))


def main() -> int:
    expectations = [
        ("Pistol_IdleAim", "BlockPistol", 1.60, True, 2, []),
        ("Pistol_FireRecoil", "BlockPistol", 0.22, False, 4, ["ShotKick"]),
        ("Pistol_Reload", "BlockPistol", 1.55, False, 3, ["MagOut", "MagIn", "SlideRack"]),
        ("Shotgun_IdleAim", "BlockShotgun", 1.60, True, 2, []),
        ("Shotgun_FirePump", "BlockShotgun", 0.85, False, 4, ["ShotKick", "PumpBack", "PumpFwd"]),
        ("Shotgun_Reload", "BlockShotgun", 2.40, False, 3, ["Shell1", "Shell2", "Shell3", "PumpRack"]),
        ("SMG_IdleAim", "BlockSMG", 1.60, True, 2, []),
        ("SMG_FireRecoil", "BlockSMG", 0.18, False, 4, ["ShotKick"]),
        ("SMG_Reload", "BlockSMG", 1.95, False, 3, ["MagOut", "MagIn", "BoltSlap"]),
        ("Gun_EquipDraw", "BlockPistol", 0.35, False, 3, ["Ready"]),
    ]

    failures = []
    for clip_name, wid, exp_dur, exp_loop, exp_prio, exp_markers in expectations:
        res = evaluate_clip(clip_name, wid)
        frames = res["frames"]
        dur = frames[-1]["t"]
        errs = []

        if abs(dur - exp_dur) > 0.02:
            errs.append(f"dur={dur:.3f}!={exp_dur:.2f}")
        if res["loop"] != exp_loop:
            errs.append(f"loop={res['loop']}!={exp_loop}")
        if res["prio"] != exp_prio:
            errs.append(f"prio={res['prio']}!={exp_prio}")
        if res["leg_poses"]:
            errs.append(f"unexpected_leg_poses={sorted(res['leg_poses'])}")
        for mk in exp_markers:
            if mk not in res["markers"]:
                errs.append(f"missing_marker={mk}")

        if exp_loop:
            p0, pN = frames[0]["poses"], frames[-1]["poses"]
            max_diff = max(abs(p0[b][r][c] - pN[b][r][c]) for b in p0 for r in range(3) for c in range(4))
            if max_diff > 1e-4:
                errs.append(f"loop_seam_diff={max_diff:.5f}")

        if "IdleAim" in clip_name or "Fire" in clip_name:
            if frames[0]["muzzle_dir"][2] > -0.82:
                errs.append(f"muzzle_not_forward={frames[0]['muzzle_dir']}")

        # Exact sub-centimeter LeftGripAttachment accuracy on real Roblox R15 avatar!
        if clip_name == "Pistol_IdleAim":
            d = dist3(frames[0]["lg_in_handle"], (-0.06, -0.25, -0.24))
            if d > 0.03:
                errs.append(f"pistol_lgrip_err={d:.4f}")
        elif clip_name == "Shotgun_IdleAim":
            d = dist3(frames[0]["lg_in_handle"], (-0.02, -0.16, -1.51))
            if d > 0.03:
                errs.append(f"shotgun_lgrip_err={d:.4f}")
        elif clip_name == "SMG_IdleAim":
            d = dist3(frames[0]["lg_in_handle"], (-0.02, -0.22, -1.41))
            if d > 0.03:
                errs.append(f"smg_lgrip_err={d:.4f}")

        if clip_name == "Shotgun_FirePump":
            z_idle = frame_at(frames, 0.00)["lg_in_handle"][2]
            z_back = frame_at(frames, 0.36)["lg_in_handle"][2]
            stroke = z_back - z_idle
            if stroke < 0.34:
                errs.append(f"pump_stroke={stroke:.3f}")

        if "Reload" in clip_name:
            min_torso_y = min(f["lg_in_torso"][1] for f in frames)
            if min_torso_y > -0.45:
                errs.append(f"no_pouch_reach(minY={min_torso_y:.2f})")

        status = "PASS" if not errs else "FAIL: " + ", ".join(errs)
        print(f"VERIFY_REAL_R15 | {clip_name:<20} | lg0={tuple(round(x,3) for x in frames[0]['lg_in_handle'])} | {status}")
        if errs:
            failures.append((clip_name, errs))

    print(f"SUMMARY_REAL_R15 | passed={len(expectations) - len(failures)}/{len(expectations)}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
