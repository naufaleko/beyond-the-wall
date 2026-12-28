"""Upload the 14 Sculta+Blender prop variant GLBs through Roblox Open Cloud.

The manifest is resumable because published asset uploads cannot be deleted.
Credentials are read from the Windows user environment and are never printed.
"""

import json
import pathlib
import sys
import time


HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(REPO / "tools" / "roblox-asset-uploader"))
import upload_asset as ua  # noqa: E402


MANIFEST = HERE / "manifest_prop_variants.json"
ASSET_KEYS = [
    "TropicalBanyanTree_V2",
    "TropicalTrembesi_V3",
    "TropicalKapokPalm_V4",
    "TropicalUnderbrush_V2",
    "TropicalUnderbrush_V3",
    "TropicalUnderbrush_V4",
    "KampungHouse_V2",
    "KampungHouse_V3",
    "KampungHouse_V4",
    "Ruko_V2",
    "SimatupangTower_V2",
    "SimatupangTower_V3",
    "SimatupangMidOffice_V2",
    "SimatupangMidOffice_V3",
]


def upload(name, path, api_key, user_id):
    payload = json.dumps({
        "assetType": "Model",
        "displayName": name,
        "description": "Beyond the Wall South Jakarta Sculta+Blender prop variant",
        "creationContext": {"creator": {"userId": str(user_id)}},
    })
    body, content_type = ua.build_multipart(payload, str(path), "model/gltf-binary")
    headers = {
        "x-api-key": api_key,
        "Content-Type": content_type,
        "Content-Length": str(len(body)),
    }

    for attempt in range(1, 5):
        status, operation = ua.http_json(
            "https://apis.roblox.com/assets/v1/assets",
            "POST",
            headers,
            data=body,
            timeout=120,
        )
        if status == 429 or status >= 500:
            time.sleep(4.0 * attempt)
            continue
        if status not in (200, 201):
            return None, f"HTTP {status}: {json.dumps(operation)[:300]}"

        operation_path = operation.get("path") or f"operations/{operation.get('operationId', '')}"
        deadline = time.time() + 180
        while not operation.get("done") and time.time() < deadline:
            time.sleep(2.0)
            poll_status, poll_result = ua.http_json(
                f"https://apis.roblox.com/assets/v1/{operation_path.lstrip('/')}",
                "GET",
                {"x-api-key": api_key},
                timeout=30,
            )
            if poll_status == 200:
                operation = poll_result
            elif poll_status == 429 or poll_status >= 500:
                continue
            else:
                return None, f"poll HTTP {poll_status}: {json.dumps(poll_result)[:300]}"

        if not operation.get("done"):
            return None, "operation poll timeout"
        if operation.get("error"):
            return None, json.dumps(operation["error"])[:300]
        response = operation.get("response", {})
        return {
            "assetId": int(response["assetId"]),
            "moderation": response.get("moderationResult", {}).get("moderationState", "Unknown"),
        }, "OK"

    return None, "exhausted retries"


def main():
    api_key = ua.read_user_env("ROBLOX_API_KEY")
    user_id = ua.read_user_env("ROBLOX_USER_ID")
    if not api_key or not user_id:
        print("Missing ROBLOX_API_KEY or ROBLOX_USER_ID")
        return 1

    missing = [str(HERE / f"{k}.glb") for k in ASSET_KEYS if not (HERE / f"{k}.glb").is_file()]
    if missing:
        print("Missing GLB files:")
        for m in missing:
            print(f"  {m}")
        return 1

    manifest = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    failures = 0
    for key in ASSET_KEYS:
        if key in manifest:
            print(f"SKIP  {key} -> {manifest[key]['assetId']}")
            continue
        info, status = upload(key, HERE / f"{key}.glb", api_key, user_id)
        if info:
            manifest[key] = info
            MANIFEST.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
            print(f"OK    {key} -> {info['assetId']} ({info['moderation']})")
        else:
            failures += 1
            print(f"FAIL  {key} -> {status}")

    print(f"SUMMARY | uploaded={len(manifest)}/{len(ASSET_KEYS)} failures={failures}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
