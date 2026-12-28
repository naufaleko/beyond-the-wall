"""
Resumable Official Roblox Open Cloud Animation Batch Uploader + WeaponAnimations.luau Generator.

Reads ROBLOX_API_KEY and ROBLOX_USER_ID (or ROBLOX_GROUP_ID) from process env or Windows User Environment.
Never logs or prints API keys.
Persists every approved Asset ID immediately into manifest_animations.json so interrupted batches resume cleanly.
"""

import argparse
import json
import os
import sys
import time

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import upload_asset as ua

# Seed manifest with already-approved Phase 1 Pilot animations so we never re-upload them
PILOT_SEED_CLIPS = {
    "Finisher_BladeDecap": {
        "RightAssetId": 88840712052449,
        "LeftAssetId": 105346042294602,
        "BaseDurationSec": 1.24,
        "Looped": False,
        "Priority": "Action4",
        "FadeInSec": 0.08,
        "FadeOutSec": 0.16,
        "HasRecoveryTail": False,
        "DrivesLowerBody": True,
    },
    "DuelAttack_Right_1": {
        "RightAssetId": 85726696761506,
        "LeftAssetId": 106044391771879,
        "BaseDurationSec": 0.90,
        "Looped": False,
        "Priority": "Action3",
        "FadeInSec": 0.06,
        "FadeOutSec": 0.14,
        "HasRecoveryTail": True,
        "DrivesLowerBody": False,
    },
}


def upload_one_rbxmx(file_path: str, display_name: str, api_key: str, creator: dict, poll_timeout: int = 90) -> tuple[bool, int, str]:
    payload = {
        "assetType": "Animation",
        "displayName": display_name,
        "description": f"Blender 5.2 R15 {display_name}",
        "creationContext": {"creator": creator},
    }
    body, content_type = ua.build_multipart(json.dumps(payload), file_path, "model/x-rbxm")
    headers = {
        "x-api-key": api_key,
        "Content-Type": content_type,
        "Content-Length": str(len(body)),
    }

    for attempt in range(1, 4):
        status, op = ua.http_json("https://apis.roblox.com/assets/v1/assets", "POST", headers, data=body, timeout=90)
        if status == 429 or status >= 500:
            wait_s = 3.0 * attempt
            print(f"RETRY | {display_name} HTTP={status} attempt={attempt} sleep={wait_s}s", flush=True)
            time.sleep(wait_s)
            continue
        if status not in (200, 201):
            return False, 0, f"HTTP {status}: {json.dumps(op)}"

        op_path = op.get("path") or f"operations/{op.get('operationId', '')}"
        deadline = time.time() + poll_timeout
        final_op = op
        while not final_op.get("done") and time.time() < deadline:
            time.sleep(1.5)
            poll_url = f"https://apis.roblox.com/assets/v1/{op_path.lstrip('/')}"
            p_status, p_data = ua.http_json(poll_url, "GET", {"x-api-key": api_key}, timeout=30)
            if p_status == 200:
                final_op = p_data
        if not final_op.get("done"):
            return False, 0, "Operation poll timeout"
        if final_op.get("error"):
            return False, 0, json.dumps(final_op["error"])
        aid_str = str(final_op.get("response", {}).get("assetId", ""))
        if not aid_str.isdigit():
            return False, 0, f"Unexpected response: {json.dumps(final_op)}"
        return True, int(aid_str), "OK"

    return False, 0, "Exhausted retries (429/5xx)"


def generate_weapon_animations_luau(manifest: dict, out_luau_path: str):
    lines = [
        "--!strict",
        "",
        "-- Registry of Blender 5.2 R15 combat & world animations uploaded via official Roblox Open Cloud Assets API",
        "export type BlenderAnimClipSpec = {",
        "\tKey: string,",
        "\tRightAssetId: number,",
        "\tLeftAssetId: number,",
        "\tBaseDurationSec: number,",
        "\tLooped: boolean,",
        "\tPriority: Enum.AnimationPriority,",
        "\tFadeInSec: number,",
        "\tFadeOutSec: number,",
        "\tHasRecoveryTail: boolean,",
        "\tDrivesLowerBody: boolean,",
        "}",
        "",
        "local WeaponAnimations = {}",
        "",
        "local CLIPS: { [string]: BlenderAnimClipSpec } = table.freeze({",
    ]

    for key in sorted(manifest.keys()):
        c = manifest[key]
        lines.extend(
            [
                f"\t{key} = table.freeze({{",
                f'\t\tKey = "{key}",',
                f"\t\tRightAssetId = {int(c['RightAssetId'])},",
                f"\t\tLeftAssetId = {int(c['LeftAssetId'])},",
                f"\t\tBaseDurationSec = {c['BaseDurationSec']:.2f},",
                f"\t\tLooped = {'true' if c['Looped'] else 'false'},",
                f"\t\tPriority = Enum.AnimationPriority.{c['Priority']},",
                f"\t\tFadeInSec = {c['FadeInSec']:.2f},",
                f"\t\tFadeOutSec = {c['FadeOutSec']:.2f},",
                f"\t\tHasRecoveryTail = {'true' if c['HasRecoveryTail'] else 'false'},",
                f"\t\tDrivesLowerBody = {'true' if c['DrivesLowerBody'] else 'false'},",
                "\t}),",
            ]
        )

    lines.extend(
        [
            "})",
            "",
            "WeaponAnimations.Clips = CLIPS",
            "",
            "function WeaponAnimations.GetClip(key: string): BlenderAnimClipSpec?",
            "\treturn CLIPS[key]",
            "end",
            "",
            "function WeaponAnimations.GetFinisherClip(style: string): BlenderAnimClipSpec?",
            '\treturn CLIPS["Finisher_" .. style]',
            "end",
            "",
            "function WeaponAnimations.GetDuelGuardClip(dir: string): BlenderAnimClipSpec?",
            '\tif dir == "Top" then',
            "\t\treturn CLIPS.DuelGuard_Top",
            '\telseif dir == "Left" then',
            "\t\treturn CLIPS.DuelGuard_Left",
            '\telseif dir == "Right" then',
            "\t\treturn CLIPS.DuelGuard_Right",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetDuelAttackClip(",
            "\tdir: string,",
            "\tisHeavy: boolean,",
            "\tisRiposte: boolean,",
            "\tcomboStep: number",
            "): BlenderAnimClipSpec?",
            "\tif isRiposte then",
            "\t\treturn if isHeavy then CLIPS.DuelRiposte_Heavy else CLIPS.DuelRiposte_Light",
            "\tend",
            '\tlocal safeDir = if dir == "Left" or dir == "Top" or dir == "Right" then dir else "Top"',
            "\tif isHeavy then",
            '\t\treturn CLIPS["DuelAttack_" .. safeDir .. "_Heavy"]',
            "\tend",
            "\tlocal step = math.clamp(math.floor(comboStep), 1, 3)",
            '\treturn CLIPS["DuelAttack_" .. safeDir .. "_" .. tostring(step)]',
            "end",
            "",
            "function WeaponAnimations.GetDuelReactionClip(kind: string): BlenderAnimClipSpec?",
            '\tif kind == "BlockRecoil" then',
            "\t\treturn CLIPS.DuelReact_BlockRecoil",
            '\telseif kind == "ParryRiposte" then',
            "\t\treturn CLIPS.DuelReact_ParryDeflect",
            '\telseif kind == "ParriedStagger" then',
            "\t\treturn CLIPS.DuelReact_ParriedStagger",
            '\telseif kind == "ShieldBreakStumble" then',
            "\t\treturn CLIPS.Duel_ShieldBreakStumble",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetDuelDodgeClip(dodgeDir: string): BlenderAnimClipSpec?",
            '\tif dodgeDir == "Left" or dodgeDir == "Right" or dodgeDir == "Back" or dodgeDir == "Forward" then',
            '\t\treturn CLIPS["DuelDodge_" .. dodgeDir]',
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetDodgeRollClip(dodgeDir: string): BlenderAnimClipSpec?",
            '\tif dodgeDir == "Left" or dodgeDir == "Right" or dodgeDir == "Back" or dodgeDir == "Forward" then',
            '\t\treturn CLIPS["DodgeRoll_" .. dodgeDir]',
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetFreeFlowAttackClip(comboIndex: number): BlenderAnimClipSpec?",
            "\tif comboIndex == 1 then",
            "\t\treturn CLIPS.FreeFlow_Slash_1",
            "\telseif comboIndex == 2 then",
            "\t\treturn CLIPS.FreeFlow_Slash_2",
            "\telseif comboIndex == 3 then",
            "\t\treturn CLIPS.FreeFlow_Slash_3",
            "\telseif comboIndex == 4 then",
            "\t\treturn CLIPS.FreeFlow_RunningSlash",
            "\telseif comboIndex == 5 then",
            "\t\treturn CLIPS.FreeFlow_JumpPlunge",
            "\telseif comboIndex == 6 then",
            "\t\treturn CLIPS.FreeFlow_HeavySlam",
            "\telseif comboIndex == 7 then",
            "\t\treturn CLIPS.FreeFlow_HeavyWhirlwind",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetFirearmIdleClip(weaponId: string): BlenderAnimClipSpec?",
            '\tif weaponId == "BlockShotgun" then',
            "\t\treturn CLIPS.Shotgun_IdleAim",
            '\telseif weaponId == "BlockSMG" then',
            "\t\treturn CLIPS.SMG_IdleAim",
            '\telseif weaponId == "BlockPistol" then',
            "\t\treturn CLIPS.Pistol_IdleAim",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetFirearmFireClip(weaponId: string): BlenderAnimClipSpec?",
            '\tif weaponId == "BlockShotgun" then',
            "\t\treturn CLIPS.Shotgun_FirePump",
            '\telseif weaponId == "BlockSMG" then',
            "\t\treturn CLIPS.SMG_FireRecoil",
            '\telseif weaponId == "BlockPistol" then',
            "\t\treturn CLIPS.Pistol_FireRecoil",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetFirearmReloadClip(weaponId: string): BlenderAnimClipSpec?",
            '\tif weaponId == "BlockShotgun" then',
            "\t\treturn CLIPS.Shotgun_Reload",
            '\telseif weaponId == "BlockSMG" then',
            "\t\treturn CLIPS.SMG_Reload",
            '\telseif weaponId == "BlockPistol" then',
            "\t\treturn CLIPS.Pistol_Reload",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetFirearmEquipClip(): BlenderAnimClipSpec?",
            "\treturn CLIPS.Gun_EquipDraw",
            "end",
            "",
            "function WeaponAnimations.GetMedicalClip(itemId: string): BlenderAnimClipSpec?",
            '\tif itemId == "Bandage" then',
            "\t\treturn CLIPS.Med_ApplyBandage",
            '\telseif itemId == "Splint" then',
            "\t\treturn CLIPS.Med_ApplySplint",
            '\telseif itemId == "FieldMedkit" then',
            "\t\treturn CLIPS.Med_UseMedkit",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetSurvivalWorldClip(actionKey: string): BlenderAnimClipSpec?",
            '\tif actionKey == "FocusScan" then',
            "\t\treturn CLIPS.Hunt_FocusScanPulse",
            '\telseif actionKey == "PickUpDrop" then',
            "\t\treturn CLIPS.Hunt_PickUpDrop",
            '\telseif actionKey == "CarveMonster" then',
            "\t\treturn CLIPS.Hunt_CarveMonster",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetDownedLoopClip(actionKind: string): BlenderAnimClipSpec?",
            '\tif actionKind == "Revive" then',
            "\t\treturn CLIPS.Downed_ReviveKneel",
            '\telseif actionKind == "Rob" then',
            "\t\treturn CLIPS.Downed_RobSearch",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetCarryClip(stage: string): BlenderAnimClipSpec?",
            '\tif stage == "PickUp" then',
            "\t\treturn CLIPS.Carry_PickUp",
            '\telseif stage == "WalkLoop" then',
            "\t\treturn CLIPS.Carry_WalkLoop",
            "\tend",
            "\treturn nil",
            "end",
            "",
            "function WeaponAnimations.GetLimbReattachClip(isSelf: boolean): BlenderAnimClipSpec?",
            "\treturn if isSelf then CLIPS.Limb_ReattachSelf else CLIPS.Limb_ReattachAlly",
            "end",
            "",
            "function WeaponAnimations.GetMeleeHandSwapClip(toLeftHand: boolean): BlenderAnimClipSpec?",
            "\treturn if toLeftHand then CLIPS.Melee_HandSwap_RtoL else CLIPS.Melee_HandSwap_LtoR",
            "end",
            "",
            "function WeaponAnimations.GetAlsClip(alsKey: string): BlenderAnimClipSpec?",
            '\treturn CLIPS["ALS_" .. alsKey] or CLIPS[alsKey]',
            "end",
            "",
            "function WeaponAnimations.ResolveAssetId(clip: BlenderAnimClipSpec, leftHanded: boolean): number",
            "\tlocal id = if leftHanded and clip.LeftAssetId > 0 then clip.LeftAssetId else clip.RightAssetId",
            '\tif typeof(id) == "number" and id > 0 then',
            "\t\treturn id",
            "\tend",
            "\treturn 0",
            "end",
            "",
            "return table.freeze(WeaponAnimations)",
            "",
        ]
    )

    with open(out_luau_path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))
    print(f"GENERATED_LUAU | {out_luau_path} clips={len(manifest)}", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="Resumable batch uploader for Blender .rbxmx animations")
    parser.add_argument("--specs", required=True, help="Path to batch*_specs.json")
    parser.add_argument("--manifest", required=True, help="Path to persistent manifest_animations.json")
    parser.add_argument("--luau-out", required=True, help="Output path for src/shared/WeaponAnimations.luau")
    parser.add_argument("--delay", type=float, default=0.35, help="Delay seconds between uploads")
    parser.add_argument("--force-keys", default="", help="Comma-separated clip keys (or 'all') to re-upload and overwrite")
    args = parser.parse_args()

    api_key = ua.read_user_env("ROBLOX_API_KEY")
    user_id = ua.read_user_env("ROBLOX_USER_ID")
    group_id = ua.read_user_env("ROBLOX_GROUP_ID")
    if not api_key or (not user_id and not group_id):
        print("ERROR: Missing ROBLOX_API_KEY or ROBLOX_USER_ID/ROBLOX_GROUP_ID.", file=sys.stderr)
        return 2
    creator = {"groupId": str(group_id)} if group_id else {"userId": str(user_id)}

    specs_dir = os.path.dirname(os.path.abspath(args.specs))
    with open(args.specs, "r", encoding="utf-8") as fh:
        entries = json.load(fh)

    if os.path.isfile(args.manifest):
        with open(args.manifest, "r", encoding="utf-8") as fh:
            manifest = json.load(fh)
    else:
        manifest = {}

    # Merge pilot seed entries without overwriting newer uploads
    for k, v in PILOT_SEED_CLIPS.items():
        manifest.setdefault(k, dict(v))

    raw_force = args.force_keys.strip()
    force_all = raw_force.lower() == "all"
    force_set = set() if (not raw_force or force_all) else {s.strip() for s in raw_force.split(",") if s.strip()}

    def save_manifest():
        with open(args.manifest, "w", encoding="utf-8") as fh:
            json.dump(manifest, fh, indent=2, sort_keys=True)

    uploaded_count = 0
    skipped_count = 0
    failed = []

    for idx, entry in enumerate(entries, 1):
        key = entry["key"]
        clip_name = entry["clipName"]
        hand = entry["hand"]  # "R", "L", or "N"
        rbxmx_path = os.path.join(specs_dir, entry["rbxmx"])

        rec = manifest.setdefault(
            key,
            {
                "RightAssetId": 0,
                "LeftAssetId": 0,
                "BaseDurationSec": entry["duration"],
                "Looped": entry["looped"],
                "Priority": entry["priority"],
                "FadeInSec": entry["fadeIn"],
                "FadeOutSec": entry["fadeOut"],
                "HasRecoveryTail": entry["hasRecoveryTail"],
                "DrivesLowerBody": entry["drivesLowerBody"],
            },
        )
        # Keep metadata synchronized with latest Blender spec
        rec["BaseDurationSec"] = entry["duration"]
        rec["Looped"] = entry["looped"]
        rec["Priority"] = entry["priority"]
        rec["FadeInSec"] = entry["fadeIn"]
        rec["FadeOutSec"] = entry["fadeOut"]
        rec["HasRecoveryTail"] = entry["hasRecoveryTail"]
        rec["DrivesLowerBody"] = entry["drivesLowerBody"]

        field = "LeftAssetId" if hand == "L" else "RightAssetId"
        should_force = force_all or (key in force_set)
        if not should_force and rec.get(field, 0) > 0:
            skipped_count += 1
            if hand == "N" and rec.get("LeftAssetId", 0) == 0:
                rec["LeftAssetId"] = rec["RightAssetId"]
            continue

        ok, aid, detail = upload_one_rbxmx(rbxmx_path, clip_name, api_key, creator)
        if not ok:
            print(f"FAIL [{idx}/{len(entries)}] {clip_name}: {detail}", file=sys.stderr, flush=True)
            failed.append((clip_name, detail))
            continue

        rec[field] = aid
        if hand == "N":
            rec["LeftAssetId"] = aid
        uploaded_count += 1
        save_manifest()
        print(f"OK [{idx}/{len(entries)}] {clip_name} -> {aid}", flush=True)
        if args.delay > 0:
            time.sleep(args.delay)

    save_manifest()
    generate_weapon_animations_luau(manifest, args.luau_out)
    print(f"BATCH_DONE | uploaded={uploaded_count} skipped={skipped_count} failed={len(failed)}", flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
