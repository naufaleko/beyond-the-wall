"""Upload the Sculta test bridge (textureless GLB + per-material PBR maps) via Open Cloud.

Resumable: every approved asset ID is written to manifest_upload.json right away and
skipped on the next run, because Open Cloud uploads are permanent and cannot be deleted.
Reads ROBLOX_API_KEY / ROBLOX_USER_ID through upload_asset.py and never prints them.
"""

import json
import pathlib
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(REPO / "tools" / "roblox-asset-uploader"))
import upload_asset as ua  # noqa: E402

MANIFEST = HERE / "manifest_upload.json"
KEY = "CiliwungHighwayBridge"
# Flat black metalness maps are skipped: SurfaceAppearance treats a missing map as non-metal.
JOBS = [("Model", f"{KEY}_ScultaTest", HERE / f"{KEY}_upload.glb", "model/gltf-binary")]
for part, kinds in (("Asphalt", ("Albedo", "Normal", "Roughness")),
                    ("Concrete", ("Albedo", "Normal", "Roughness")),
                    ("Steel", ("Albedo", "Normal", "Metalness", "Roughness"))):
    for kind in kinds:
        JOBS.append(("Image", f"{KEY}_{part}_{kind}", HERE / "textures" / f"{KEY}_{part}_{kind}.png", "image/png"))
# Fresh Image assets can 502 on the texture CDN for a long time; Decal uploads are the proven fallback here.
for part in ("Asphalt", "Concrete"):
    JOBS.append(("Decal", f"{KEY}_{part}_AlbedoDecal", HERE / "textures" / f"{KEY}_{part}_Albedo.png", "image/png"))


def upload(asset_type, name, path, mime, api_key, user_id):
    payload = json.dumps({
        "assetType": asset_type,
        "displayName": name,
        "description": "Beyond the Wall: Sculta + Blender test build of CiliwungHighwayBridge",
        "creationContext": {"creator": {"userId": str(user_id)}},
    })
    body, ctype = ua.build_multipart(payload, str(path), mime)
    headers = {"x-api-key": api_key, "Content-Type": ctype, "Content-Length": str(len(body))}
    for attempt in range(1, 5):
        status, op = ua.http_json("https://apis.roblox.com/assets/v1/assets", "POST", headers, data=body, timeout=120)
        if status == 429 or status >= 500:
            time.sleep(4.0 * attempt)
            continue
        if status not in (200, 201):
            return None, f"HTTP {status}: {json.dumps(op)[:300]}"
        op_path = op.get("path") or f"operations/{op.get('operationId', '')}"
        deadline = time.time() + 180
        while not op.get("done") and time.time() < deadline:
            time.sleep(2.0)
            p_status, p_data = ua.http_json(f"https://apis.roblox.com/assets/v1/{op_path.lstrip('/')}", "GET",
                                            {"x-api-key": api_key}, timeout=30)
            if p_status == 200:
                op = p_data
        if not op.get("done"):
            return None, "operation poll timeout"
        if op.get("error"):
            return None, json.dumps(op["error"])[:300]
        resp = op.get("response", {})
        return {"assetId": int(resp["assetId"]),
                "moderation": resp.get("moderationResult", {}).get("moderationState", "Unknown")}, "OK"
    return None, "exhausted retries"


def main():
    api_key = ua.read_user_env("ROBLOX_API_KEY")
    user_id = ua.read_user_env("ROBLOX_USER_ID")
    if not api_key or not user_id:
        print("Missing ROBLOX_API_KEY or ROBLOX_USER_ID")
        return 1
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    failures = 0
    for asset_type, name, path, mime in JOBS:
        if name in manifest:
            print(f"SKIP  {name} -> {manifest[name]['assetId']}")
            continue
        result, msg = upload(asset_type, name, path, mime, api_key, user_id)
        if result is None:
            failures += 1
            print(f"FAIL  {name}: {msg}")
            continue
        manifest[name] = result
        MANIFEST.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        print(f"OK    {name} -> {result['assetId']} ({result['moderation']})", flush=True)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
