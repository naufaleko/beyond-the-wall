"""Upload 16 4K (4x4 1024x1024) semi-3D geologic map tiles to Roblox Open Cloud in parallel."""

from concurrent.futures import ThreadPoolExecutor, as_completed
import json
from pathlib import Path
import re
import subprocess
import sys

WORK_DIR = Path(__file__).resolve().parent / "work"
TILES_DIR = WORK_DIR / "map_tiles_4k"
MANIFEST_PATH = WORK_DIR / "map_tiles_4k_manifest.json"
UPLOADER = Path(__file__).resolve().parents[1] / "roblox-asset-uploader" / "upload_asset.py"


def upload_one(key: str) -> tuple[str, int]:
    png = TILES_DIR / f"{key}.png"
    cmd = [
        sys.executable,
        str(UPLOADER),
        str(png),
        "--name",
        f"JakselGeo4K_{key}",
        "--desc",
        f"4K South Jakarta semi-3D geologic map tile {key}",
        "--type",
        "Decal",
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    out = res.stdout + "\n" + res.stderr
    m = re.search(r"assetId[^\d]*(\d+)", out, re.I) or re.search(r"rbxassetid://(\d+)", out)
    if res.returncode != 0 or not m:
        raise RuntimeError(f"Failed {key}: exit={res.returncode} out={out[-300:]}")
    return key, int(m.group(1))


def main() -> None:
    manifest: dict[str, int] = {}
    if MANIFEST_PATH.exists():
        manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    keys = [f"r{r}c{c}" for r in range(4) for c in range(4)]
    todo = [k for k in keys if k not in manifest]
    print(f"Uploading {len(todo)}/16 tiles in parallel...")

    with ThreadPoolExecutor(max_workers=4) as ex:
        futs = {ex.submit(upload_one, k): k for k in todo}
        for fut in as_completed(futs):
            k, aid = fut.result()
            manifest[k] = aid
            MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, sort_keys=True), encoding="utf-8")
            print(f"DONE {k} -> {aid}")

    print("ALL_16_DONE", json.dumps(manifest, sort_keys=True))


if __name__ == "__main__":
    main()
