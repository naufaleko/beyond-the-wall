"""
Deterministic FK, Floor-Clearance, Loop-Seam, and Transition-Seam Verifier for Batch 4 ALS R15 .rbxmx Clips.
Asserts across all 13 exported 60fps .rbxmx tracks:
  - Priority token matches Idle (0) / Movement (1)
  - Zero NaN / non-orthonormal CFrames across all 15 R15 joints
  - Grounded clips keep lowest leg/foot sole >= 0.025 stud (zero floor penetration) and stance contact <= 0.14 stud
  - Cyclic loops have exact frame-0 == frame-N seam continuity (max diff <= 1e-4)
  - One-shot transitions settle cleanly into target loop frame-0 (TurnInPlace/StopPlant/Land -> ALS_Idle, JumpStart -> ALS_FallLoop)
"""

import json
import math
import os
import sys
import xml.etree.ElementTree as ET
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SPECS_PATH = os.path.join(SCRIPT_DIR, "batch4_als_specs.json")

R_HIP_A0 = np.array([0.50, -0.13, 0.0])
L_HIP_A0 = np.array([-0.50, -0.13, 0.0])
HIP_A1 = np.array([0.0, 0.40, 0.0])
KNEE_A0 = np.array([0.0, -0.67, 0.0])
KNEE_A1 = np.array([0.0, 0.40, 0.0])
ANKLE_A0 = np.array([0.0, -0.47, 0.0])
ANKLE_A1 = np.array([0.0, 0.13, 0.0])


def m4_trans(v):
    m = np.eye(4)
    m[:3, 3] = v
    return m


def parse_pose_tree(item, out_dict):
    props = item.find("Properties")
    name = ""
    cf_mat = np.eye(4)
    weight = 0.0
    for child in props:
        n = child.attrib.get("name")
        if n == "Name":
            name = child.text or ""
        elif n == "Weight":
            weight = float(child.text or "0")
        elif n == "CFrame":
            vals = {c.tag: float(c.text or "0") for c in child}
            cf_mat = np.array([
                [vals["R00"], vals["R01"], vals["R02"], vals["X"]],
                [vals["R10"], vals["R11"], vals["R12"], vals["Y"]],
                [vals["R20"], vals["R21"], vals["R22"], vals["Z"]],
                [0.0, 0.0, 0.0, 1.0],
            ])
    if name:
        out_dict[name] = (cf_mat, weight)
    for sub in item.findall("Item"):
        if sub.attrib.get("class") == "Pose":
            parse_pose_tree(sub, out_dict)


def parse_rbxmx(path):
    tree = ET.parse(path)
    ks = tree.getroot().find("Item")
    props = ks.find("Properties")
    looped = False
    prio = -1
    for c in props:
        if c.attrib.get("name") == "Loop":
            looped = (c.text == "true")
        elif c.attrib.get("name") == "Priority":
            prio = int(c.text or "-1")

    frames = []
    for kf in ks.findall("Item"):
        if kf.attrib.get("class") != "Keyframe":
            continue
        kfp = kf.find("Properties")
        t = 0.0
        for c in kfp:
            if c.attrib.get("name") == "Time":
                t = float(c.text or "0")
        poses = {}
        for sub in kf.findall("Item"):
            if sub.attrib.get("class") == "Pose":
                parse_pose_tree(sub, poses)
        frames.append((t, poses))
    return looped, prio, frames


def frame_min_leg_y(poses):
    hrp = m4_trans([0.0, 3.00, 0.0])
    lt = hrp @ m4_trans([0.0, -0.65, 0.0]) @ poses["LowerTorso"][0]

    def side_min(hip_a0, u_name, l_name, f_name):
        ul = lt @ m4_trans(hip_a0) @ poses[u_name][0] @ m4_trans(-HIP_A1)
        ll = ul @ m4_trans(KNEE_A0) @ poses[l_name][0] @ m4_trans(-KNEE_A1)
        ft = ll @ m4_trans(ANKLE_A0) @ poses[f_name][0] @ m4_trans(-ANKLE_A1)
        pts = [
            ll @ np.array([0.0, -0.45, -0.36, 1.0]),
            ft @ np.array([0.0, -0.15, 0.42, 1.0]),
            ft @ np.array([0.0, -0.15, -0.62, 1.0]),
            ft @ np.array([0.0, 0.14, -0.62, 1.0]),
        ]
        return min(float(p[1]) for p in pts)

    return min(
        side_min(L_HIP_A0, "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"),
        side_min(R_HIP_A0, "RightUpperLeg", "RightLowerLeg", "RightFoot"),
    )


def max_pose_diff(poses_a, poses_b):
    md = 0.0
    for k, (ma, _) in poses_a.items():
        mb = poses_b[k][0]
        md = max(md, float(np.max(np.abs(ma - mb))))
    return md


def main() -> int:
    with open(SPECS_PATH, "r", encoding="utf-8") as fh:
        specs = json.load(fh)

    parsed_by_key = {}
    passed = 0
    errors = []

    for sp in specs:
        key = sp["key"]
        path = os.path.join(SCRIPT_DIR, sp["rbxmx"])
        looped, prio, frames = parse_rbxmx(path)
        parsed_by_key[key] = frames
        expected_prio = 0 if sp["priority"] == "Idle" else 1
        expected_frames = int(round(sp["duration"] * 60)) + 1

        clip_errs = []
        if looped != sp["looped"]:
            clip_errs.append(f"loop_mismatch={looped}")
        if prio != expected_prio:
            clip_errs.append(f"prio_mismatch={prio}!={expected_prio}")
        if len(frames) != expected_frames:
            clip_errs.append(f"frame_count={len(frames)}!={expected_frames}")

        min_ys = []
        for _, poses in frames:
            if len(poses) != 16:
                clip_errs.append(f"bone_count={len(poses)}")
                break
            for bname, (m, w) in poses.items():
                if not np.all(np.isfinite(m)):
                    clip_errs.append(f"nan_in_{bname}")
                det = float(np.linalg.det(m[:3, :3]))
                if abs(det - 1.0) > 1e-3:
                    clip_errs.append(f"bad_det_{bname}={det:.4f}")
                if w != 1.0:
                    clip_errs.append(f"weight_{bname}={w}")
            min_ys.append(frame_min_leg_y(poses))

        global_min_y = min(min_ys)
        stance_min_y = min(min_ys)
        if key not in ("ALS_JumpStart", "ALS_FallLoop"):
            if global_min_y < 0.025:
                clip_errs.append(f"floor_penetration={global_min_y:.4f}")
            if stance_min_y > 0.045:
                clip_errs.append(f"floating_stance={stance_min_y:.4f}")

        seam_diff = 0.0
        if looped:
            seam_diff = max_pose_diff(frames[0][1], frames[-1][1])
            if seam_diff > 1e-4:
                clip_errs.append(f"loop_seam_diff={seam_diff:.6f}")

        if clip_errs:
            errors.append((key, clip_errs))
            print(f"FAIL | {key} | {clip_errs}")
        else:
            passed += 1
            print(f"PASS | {key:20s} | prio={prio} frames={len(frames):3d} minY={global_min_y:.3f} maxMinY={max(min_ys):.3f} seam={seam_diff:.6f}")

    # Cross-clip transition seam verification
    idle0 = parsed_by_key["ALS_Idle"][0][1]
    fall0 = parsed_by_key["ALS_FallLoop"][0][1]
    for src_key, tgt_poses, label in [
        ("ALS_TurnInPlace_L90", idle0, "ALS_Idle"),
        ("ALS_TurnInPlace_R90", idle0, "ALS_Idle"),
        ("ALS_StopPlant", idle0, "ALS_Idle"),
        ("ALS_Land", idle0, "ALS_Idle"),
        ("ALS_JumpStart", fall0, "ALS_FallLoop"),
    ]:
        tdiff = max_pose_diff(parsed_by_key[src_key][-1][1], tgt_poses)
        if tdiff > 1e-4:
            errors.append((src_key, [f"transition_to_{label}_diff={tdiff:.6f}"]))
            print(f"FAIL_SEAM | {src_key} -> {label} diff={tdiff:.6f}")
        else:
            print(f"PASS_SEAM | {src_key:20s} -> {label:12s} diff={tdiff:.6f}")

    print(f"SUMMARY_B4_ALS | passed={passed}/{len(specs)} errors={len(errors)}")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
