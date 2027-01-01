"""
Reusable Official Roblox Open Cloud Assets v1 Uploader (zero external deps, stdlib only).

Reads ROBLOX_API_KEY and ROBLOX_USER_ID (or ROBLOX_GROUP_ID) from process env or Windows User Environment.
Never prints or writes API keys.
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid

try:
    import winreg
except ImportError:
    winreg = None


def read_user_env(name: str) -> str:
    val = os.environ.get(name, "").strip()
    if val:
        return val
    if winreg is not None:
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Environment") as key:
                reg_val, _ = winreg.QueryValueEx(key, name)
                if isinstance(reg_val, str) and reg_val.strip():
                    return reg_val.strip()
        except OSError:
            pass
    return ""


def detect_mime_and_type(filepath: str, forced_type: str = "") -> tuple[str, str]:
    ext = os.path.splitext(filepath)[1].lower()
    if ext == ".glb":
        return "model/gltf-binary", forced_type or "Model"
    if ext == ".gltf":
        return "model/gltf+json", forced_type or "Model"
    if ext == ".fbx":
        return "model/fbx", forced_type or "Model"
    if ext == ".png":
        return "image/png", forced_type or "Decal"
    if ext in {".jpg", ".jpeg"}:
        return "image/jpeg", forced_type or "Decal"
    if ext == ".ogg":
        return "audio/ogg", forced_type or "Audio"
    if ext == ".mp3":
        return "audio/mpeg", forced_type or "Audio"
    if ext == ".rbxmx":
        return "model/x-rbxm", forced_type or "Animation"
    if ext == ".rbxm":
        return "model/x-rbxm", forced_type or "Model"
    return "application/octet-stream", forced_type or "Model"


def build_multipart(payload_json: str, file_path: str, file_mime: str) -> tuple[bytes, str]:
    boundary = "----AntigravityRbxBoundary" + uuid.uuid4().hex
    filename = os.path.basename(file_path)
    with open(file_path, "rb") as fh:
        file_bytes = fh.read()

    parts = [
        f"--{boundary}\r\n".encode("utf-8"),
        b'Content-Disposition: form-data; name="request"\r\n',
        b"Content-Type: application/json\r\n\r\n",
        payload_json.encode("utf-8"),
        b"\r\n",
        f"--{boundary}\r\n".encode("utf-8"),
        f'Content-Disposition: form-data; name="fileContent"; filename="{filename}"\r\n'.encode("utf-8"),
        f"Content-Type: {file_mime}\r\n\r\n".encode("utf-8"),
        file_bytes,
        b"\r\n",
        f"--{boundary}--\r\n".encode("utf-8"),
    ]
    return b"".join(parts), f"multipart/form-data; boundary={boundary}"


def http_json(url: str, method: str, headers: dict[str, str], data: bytes | None = None, timeout: int = 60) -> tuple[int, dict]:
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            return resp.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as err:
        raw = err.read().decode("utf-8", errors="replace")
        try:
            body = json.loads(raw)
        except Exception:
            body = {"raw": raw[:600]}
        return err.code, body


def try_download_rbxm(asset_id: str, api_key: str, out_path: str) -> tuple[bool, str]:
    meta_url = f"https://apis.roblox.com/asset-delivery-api/v1/assetId/{asset_id}"
    status, data = http_json(meta_url, "GET", {"x-api-key": api_key}, timeout=30)
    if status != 200:
        return False, f"asset-delivery-api HTTP {status}: {json.dumps(data)}"
    cdn_url = data.get("location")
    if not cdn_url:
        return False, f"No CDN location returned: {json.dumps(data)}"

    req = urllib.request.Request(cdn_url, method="GET")
    with urllib.request.urlopen(req, timeout=60) as resp:
        blob = resp.read()
    if len(blob) < 16 or not (blob.startswith(b"<roblox!") or blob.startswith(b"<roblox")):
        return False, f"Downloaded bytes ({len(blob)}) do not look like a Roblox .rbxm/.rbxmx file"

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, "wb") as fh:
        fh.write(blob)
    return True, f"Saved {len(blob)} bytes to {out_path}"


def main() -> int:
    parser = argparse.ArgumentParser(description="Upload 3D model to Roblox Open Cloud Assets v1")
    parser.add_argument("file", help="Path to .glb / .fbx / .png")
    parser.add_argument("--name", required=True, help="Display name on Roblox")
    parser.add_argument("--desc", default="Generated in Blender 5.2 and uploaded via Open Cloud", help="Asset description")
    parser.add_argument("--type", default="", help="Override assetType (default inferred from extension)")
    parser.add_argument("--save-rbxm", default="", help="Optional output path to download converted .rbxm via Asset Delivery API")
    parser.add_argument("--poll-timeout", type=int, default=90, help="Seconds to wait for async operation")
    args = parser.parse_args()

    api_key = read_user_env("ROBLOX_API_KEY")
    user_id = read_user_env("ROBLOX_USER_ID")
    group_id = read_user_env("ROBLOX_GROUP_ID")

    if not api_key:
        print("ERROR: ROBLOX_API_KEY not found in environment.", file=sys.stderr)
        return 2
    if not user_id and not group_id:
        print("ERROR: Neither ROBLOX_USER_ID nor ROBLOX_GROUP_ID found in environment.", file=sys.stderr)
        return 2
    if not os.path.isfile(args.file):
        print(f"ERROR: File not found: {args.file}", file=sys.stderr)
        return 2

    file_mime, asset_type = detect_mime_and_type(args.file, args.type)
    creator = {"groupId": str(group_id)} if group_id else {"userId": str(user_id)}
    payload = {
        "assetType": asset_type,
        "displayName": args.name,
        "description": args.desc,
        "creationContext": {"creator": creator},
    }

    body, content_type = build_multipart(json.dumps(payload), args.file, file_mime)
    headers = {
        "x-api-key": api_key,
        "Content-Type": content_type,
        "Content-Length": str(len(body)),
    }

    print(f"UPLOADING | file={os.path.basename(args.file)} mime={file_mime} assetType={asset_type} size={len(body)} bytes")
    status, op = http_json("https://apis.roblox.com/assets/v1/assets", "POST", headers, data=body, timeout=90)
    if status not in (200, 201):
        print(f"UPLOAD_FAILED | HTTP={status} body={json.dumps(op)}", file=sys.stderr)
        return 1

    op_path = op.get("path", "")
    op_id = op.get("operationId", "")
    if not op_path and op_id:
        op_path = f"operations/{op_id}"
    print(f"OPERATION_STARTED | path={op_path} done={op.get('done')}")

    deadline = time.time() + args.poll_timeout
    final_op = op
    while not final_op.get("done") and time.time() < deadline:
        time.sleep(2.5)
        poll_url = f"https://apis.roblox.com/assets/v1/{op_path.lstrip('/')}"
        p_status, p_data = http_json(poll_url, "GET", {"x-api-key": api_key}, timeout=30)
        if p_status != 200:
            print(f"POLL_WARN | HTTP={p_status} body={json.dumps(p_data)}")
            continue
        final_op = p_data
        print(f"POLL | done={final_op.get('done')}")

    if not final_op.get("done"):
        print("UPLOAD_TIMEOUT | Operation did not finish within poll timeout.", file=sys.stderr)
        return 1

    if "error" in final_op and final_op["error"]:
        print(f"OPERATION_ERROR | {json.dumps(final_op['error'])}", file=sys.stderr)
        return 1

    resp_obj = final_op.get("response", {})
    asset_id = str(resp_obj.get("assetId", ""))
    if not asset_id:
        print(f"UNEXPECTED_RESPONSE | {json.dumps(final_op)}", file=sys.stderr)
        return 1

    print(f"UPLOAD_SUCCESS | assetId={asset_id} displayName={resp_obj.get('displayName', args.name)}")

    if args.save_rbxm:
        ok, msg = try_download_rbxm(asset_id, api_key, args.save_rbxm)
        print(f"RBXM_DOWNLOAD | ok={ok} detail={msg}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
