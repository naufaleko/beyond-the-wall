"""Upload the road-kit GLB and separate PBR maps through Roblox Open Cloud.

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


MANIFEST = HERE / "manifest_road_surface_kit.json"
KEY = "JakartaRoadSurfaceKit"
JOBS = [
    ("Model", f"{KEY}_ScultaV4", HERE / "road_surface_kit_upload.glb", "model/gltf-binary"),
]

# Metalness maps are flat zero for both families; MetalnessMap stays empty instead of spending two uploads.
for family in ("Asphalt", "Paint"):
    for kind in ("Albedo", "Normal", "Roughness"):
        JOBS.append((
            "Image",
            f"{KEY}_{family}_{kind}Image",
            HERE / "textures" / f"{KEY}_{family}_{kind}.png",
            "image/png",
        ))

for family in ("Asphalt", "Paint"):
    JOBS.append((
        "Decal",
        f"{KEY}_{family}_AlbedoDecal",
        HERE / "textures" / f"{KEY}_{family}_Albedo.png",
        "image/png",
    ))


def upload(asset_type, name, path, mime, api_key, user_id):
    payload = json.dumps({
        "assetType": asset_type,
        "displayName": name,
        "description": "Beyond the Wall modular Jakarta road surface test kit",
        "creationContext": {"creator": {"userId": str(user_id)}},
    })
    body, content_type = ua.build_multipart(payload, str(path), mime)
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

    missing = [str(path) for _, _, path, _ in JOBS if not path.is_file()]
    if missing:
        print("Missing upload files:")
        for path in missing:
            print(f"  {path}")
        return 1

    manifest = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    failures = 0
    for asset_type, name, path, mime in JOBS:
        if name in manifest:
            print(f"SKIP  {name} -> {manifest[name]['assetId']}")
            continue
        result, message = upload(asset_type, name, path, mime, api_key, user_id)
        if result is None:
            failures += 1
            print(f"FAIL  {name}: {message}", flush=True)
            continue
        manifest[name] = result
        MANIFEST.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        print(f"OK    {name} -> {result['assetId']} ({result['moderation']})", flush=True)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
