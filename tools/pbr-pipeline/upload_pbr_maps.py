"""
Resumable Official Roblox Open Cloud Batch Uploader for all 44 1024x1024 PBR maps (11 families x 4 channels).

Reads ROBLOX_API_KEY and ROBLOX_USER_ID (or ROBLOX_GROUP_ID) via upload_asset.py without ever printing secrets.
Persists every approved direct Image Asset ID immediately into manifest_pbr_1k.json.
"""

import json
import pathlib
import sys
import time

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
UPLOADER_DIR = REPO_ROOT / "tools" / "roblox-asset-uploader"
if str(UPLOADER_DIR) not in sys.path:
    sys.path.insert(0, str(UPLOADER_DIR))

import upload_asset as ua  # noqa: E402

PBR_DIR = pathlib.Path(__file__).resolve().parent
GEN_DIR = PBR_DIR / "generated_1k"
MANIFEST_PATH = PBR_DIR / "manifest_pbr_1k.json"

FAMILIES = [
    "ScrapCleaverBlade",
    "Firearms",
    "MutantBeast",
    "MonsterCarveDrops",
    "MedicalGear",
    "FrontierFort",
    "JakartaRock",
    "JakartaHighrise",
    "JakartaInfrastructure",
    "JakartaKampungRuko",
    "JakartaFoliageAndCamp",
]
CHANNELS = ["Albedo", "Normal", "Metalness", "Roughness"]


def upload_one_texture(
    file_path: str,
    display_name: str,
    api_key: str,
    creator: dict,
    asset_type: str = "Image",
    poll_timeout: int = 90,
) -> tuple[bool, int, str]:
    payload = {
        "assetType": asset_type,
        "displayName": display_name,
        "description": f"Beyond the Wall 1024x1024 PBR map ({display_name})",
        "creationContext": {"creator": creator},
    }
    body, content_type = ua.build_multipart(json.dumps(payload), file_path, "image/png")
    headers = {
        "x-api-key": api_key,
        "Content-Type": content_type,
        "Content-Length": str(len(body)),
    }

    for attempt in range(1, 5):
        status, op = ua.http_json("https://apis.roblox.com/assets/v1/assets", "POST", headers, data=body, timeout=90)
        if status == 429 or status >= 500:
            wait_s = 3.5 * attempt
            print(f"RETRY | {display_name} HTTP={status} attempt={attempt} sleep={wait_s}s", flush=True)
            time.sleep(wait_s)
            continue
        if status not in (200, 201):
            return False, 0, f"HTTP {status}: {json.dumps(op)}"

        op_path = op.get("path") or f"operations/{op.get('operationId', '')}"
        deadline = time.time() + poll_timeout
        final_op = op
        while not final_op.get("done") and time.time() < deadline:
            time.sleep(1.6)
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


def main() -> int:
    api_key = ua.read_user_env("ROBLOX_API_KEY")
    user_id = ua.read_user_env("ROBLOX_USER_ID")
    group_id = ua.read_user_env("ROBLOX_GROUP_ID")
    if not api_key:
        print("ERROR: ROBLOX_API_KEY missing in environment.", file=sys.stderr)
        return 2
    if not user_id and not group_id:
        print("ERROR: ROBLOX_USER_ID / ROBLOX_GROUP_ID missing in environment.", file=sys.stderr)
        return 2

    creator = {"groupId": str(group_id)} if group_id else {"userId": str(user_id)}
    manifest: dict[str, dict[str, int]] = {}
    if MANIFEST_PATH.is_file():
        manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    uploaded = 0
    skipped = 0
    failed = 0

    for fam in FAMILIES:
        fam_entry = manifest.setdefault(fam, {})
        for ch in CHANNELS:
            img_key = f"{ch}Image"
            existing_img = fam_entry.get(img_key, 0)
            if isinstance(existing_img, int) and existing_img > 0:
                skipped += 1
                print(f"SKIP_EXISTING | {fam}_{img_key}={existing_img}", flush=True)
                continue

            png_path = GEN_DIR / fam / f"{fam}_{ch}.png"
            if not png_path.is_file():
                print(f"MISSING_FILE | {png_path}", file=sys.stderr)
                failed += 1
                continue

            display_name = f"BTW_PBR1K_{fam}_{ch}"
            ok, asset_id, msg = upload_one_texture(str(png_path), display_name, api_key, creator, asset_type="Image")
            if ok and asset_id > 0:
                fam_entry[img_key] = asset_id
                MANIFEST_PATH.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
                uploaded += 1
                print(f"UPLOADED_IMAGE_OK | {fam}_{img_key}={asset_id}", flush=True)
                time.sleep(0.35)
            else:
                failed += 1
                print(f"UPLOAD_ERR | {fam}_{img_key} -> {msg}", file=sys.stderr, flush=True)

    print(f"PBR_UPLOAD_SUMMARY | uploaded={uploaded} skipped={skipped} failed={failed}", flush=True)
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
