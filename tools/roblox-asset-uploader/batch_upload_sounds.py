"""
Resumable Open Cloud audio uploader for assets/audio/elevenlabs/clean.

Uploads the first variant of every sound, then every second one, so a monthly upload limit still leaves each sound replaced.
Saves every asset ID at once in manifest_sounds.json and stops at the first limit or permission error. Never prints API keys.
"""

import argparse
import hashlib
import json
import os
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)

import upload_asset as ua

AUDIO_DIR = os.path.join(SCRIPT_DIR, "..", "..", "assets", "audio", "elevenlabs")
MANIFEST = os.path.join(AUDIO_DIR, "manifest_sounds.json")
WORKERS = 4
ASSETS_URL = "https://apis.roblox.com/assets/v1/"


def load(path: str, default):
    if not os.path.isfile(path):
        return default
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def upload(path: str, name: str, api_key: str, creator: dict) -> tuple[str, str]:
    """Returns (result, asset id or reason). Result: ok, rejected (this file only) or stop."""
    payload = {
        "assetType": "Audio",
        "displayName": name,
        "description": "Beyond the Wall sound effect",
        "creationContext": {"creator": creator},
    }
    body, content_type = ua.build_multipart(json.dumps(payload), path, "audio/ogg")
    headers = {"x-api-key": api_key, "Content-Type": content_type}
    for attempt in range(1, 5):
        status, op = ua.http_json(ASSETS_URL + "assets", "POST", headers, data=body, timeout=90)
        text = json.dumps(op)
        # A used-up quota also answers 429: waiting does not help there
        if status == 429 and ("quota" in text.lower() or "limit" in text.lower() and attempt > 2):
            return "stop", f"HTTP 429: {text}"
        if status == 429 or status >= 500:
            time.sleep(10.0 * attempt)
            continue
        if status in (401, 403):
            return "stop", f"HTTP {status}: {text}"
        if status not in (200, 201):
            return "rejected", f"HTTP {status}: {text}"
        op_path = op.get("path") or f"operations/{op.get('operationId', '')}"
        deadline = time.time() + 90
        while not op.get("done") and time.time() < deadline:
            time.sleep(1.5)
            p_status, p_data = ua.http_json(ASSETS_URL + op_path.lstrip("/"), "GET", {"x-api-key": api_key}, timeout=30)
            if p_status == 200:
                op = p_data
        asset_id = str(op.get("response", {}).get("assetId", ""))
        if asset_id.isdigit():
            return "ok", asset_id
        return "rejected", json.dumps(op.get("error") or op)
    return "stop", "Still 429 or 5xx after 4 tries"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--max", type=int, default=100000, help="Most files to upload in this run")
    args = parser.parse_args()
    api_key = ua.read_user_env("ROBLOX_API_KEY")
    user_id, group_id = ua.read_user_env("ROBLOX_USER_ID"), ua.read_user_env("ROBLOX_GROUP_ID")
    if not api_key or not (user_id or group_id):
        print("ERROR: ROBLOX_API_KEY or creator id missing in environment.", file=sys.stderr)
        return 2
    creator = {"groupId": group_id} if group_id else {"userId": user_id}

    selection = load(os.path.join(AUDIO_DIR, "selection.json"), {})
    manifest = load(MANIFEST, {})
    queue = [(key, i) for i in range(4) for key, clips in selection.items() if i < len(clips)]
    todo = []
    for key, i in queue:
        name = selection[key][i]["file"]
        path = os.path.join(AUDIO_DIR, "clean", name)
        with open(path, "rb") as fh:
            digest = hashlib.sha1(fh.read()).hexdigest()[:12]
        if manifest.get(name, {}).get("sha1") != digest:
            todo.append((key, i, name, path, digest))

    sent = refused = 0
    halted = threading.Event()

    def work(job):
        key, i, name, path, digest = job
        if halted.is_set():
            return name, digest, "skipped", ""
        result, value = upload(path, f"BTW {key} v{i + 1}"[:50], api_key, creator)
        if result == "stop":
            halted.set()
        return name, digest, result, value

    with ThreadPoolExecutor(WORKERS) as pool:
        for name, digest, result, value in pool.map(work, todo[: args.max]):
            if result == "ok":
                sent += 1
                manifest[name] = {"id": int(value), "sha1": digest}
                with open(MANIFEST, "w", encoding="utf-8") as fh:
                    json.dump(manifest, fh, indent=1)
                if sent <= 3 or sent % 50 == 0:
                    print(f"OK {sent} {name} {value}", flush=True)
            elif result != "skipped":
                refused += result == "rejected"
                print(f"{result.upper()} {name}: {value}", flush=True)
                if refused >= 8:
                    halted.set()
    print(f"DONE | uploaded {sent} now, {len(manifest)}/{len(queue)} in manifest, {refused} rejected")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
