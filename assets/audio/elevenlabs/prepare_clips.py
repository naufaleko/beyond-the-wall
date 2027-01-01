"""Pick the best takes of every sound and write upload-ready clips to clean/ plus selection.json."""
import json
import os
import re
import subprocess

import numpy as np

from fetch_and_measure import HERE, RATE, RAW, TARGET_DB, decode
from mix_layers import band, metallic, weight

CLEAN = os.path.join(HERE, "clean")
KEEP = 4
# The game sets these ids on one looping Sound, so only one clip can be used
SINGLE = {"HeartbeatLoop", "HubCampfire", "HubWind"}
LAYER_ONLY = ("HoundMech.", "Slam.", "raw.")
# Built to a fixed tempo, see mix_layers.heartbeat
ONLY = {"HeartbeatLoop": "HeartbeatLoop_3.wav", "HubCampfire": "HubCampfire_3.wav", "HubWind": "HubWind_3.wav"}
MIXED = {"HoundAggro", "BehemothGroundSlam"}


def load(name: str):
    with open(os.path.join(HERE, name), encoding="utf-8") as fh:
        return json.load(fh)


def number(take: dict) -> int:
    return int(re.search(r"_(\d+)\.\w+$", take["file"]).group(1))


def heard_db(x: np.ndarray) -> np.ndarray:
    """Level of each 5 ms step over a 50 ms window, without the deep sub that is barely heard."""
    bins = np.fft.rfft(x)
    bins[np.fft.rfftfreq(len(x), 1 / RATE) < 80] = 0
    hop = RATE // 200
    y = np.fft.irfft(bins, len(x))[: len(x) // hop * hop].reshape(-1, hop)
    return 10 * np.log10(np.convolve(np.mean(y ** 2, axis=1), np.ones(10) / 10, mode="same") + 1e-12)


def similar(a: np.ndarray, b: np.ndarray) -> float:
    n = 2 * max(len(a), len(b))
    c = np.fft.irfft(np.fft.rfft(a, n) * np.conj(np.fft.rfft(b, n)), n)
    return float(np.abs(c).max() / np.sqrt(np.sum(a ** 2) * np.sum(b ** 2) + 1e-12))


def character(key: str, x: np.ndarray) -> np.ndarray:
    if key in MIXED:
        return x
    if key.startswith("Hound") and "Footstep" not in key:
        return metallic(x, 55, 0.35)
    if key.startswith("Behemoth"):
        # Saturation adds overtones, so the deep part is still heard on small speakers
        y = weight(x)
        return np.tanh(2.2 * y / (np.abs(y).max() + 1e-9))
    return x


def shape(key: str, take: dict, loop: bool) -> np.ndarray:
    x = decode(os.path.join(RAW, take["file"])).astype(np.float64)
    if loop:
        return x
    x = character(key, x[int(take["seek"] * RATE):])
    env = np.abs(x)
    last = int(np.nonzero(env > env.max() * 0.004)[0][-1]) + 1
    x = x[:last]
    n = min(len(x) // 3, int(0.04 * RATE))
    x[-n:] *= np.linspace(1, 0, n)
    return x


def write(path: str, x: np.ndarray) -> None:
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
         "-af", "alimiter=limit=0.7:level=false", "-c:a", "libvorbis", "-q:a", "6", path],
        input=x.astype(np.float32).tobytes(), check=True,
    )


def main() -> None:
    os.makedirs(CLEAN, exist_ok=True)
    takes = list(load("takes.json").values())
    pilot = {s["key"]: s for s in load("sounds.json")["sounds"]}
    loops = {c["key"] for c in load("catalog.json") if c["loop"]}
    keys = [k for k in dict.fromkeys([c["key"] for c in load("catalog.json")] + sorted(MIXED))
            if not k.startswith(LAYER_ONLY)]
    done = load("selection.json") if os.path.isfile(os.path.join(HERE, "selection.json")) else {}
    # build_monsters.py owns these
    selection = {k: v for k, v in done.items() if v and v[0]["from"] == "build_monsters.py"}
    from build_monsters import REPLACED
    keys = [k for k in keys if k not in selection and k not in REPLACED]
    for key in keys:
        skip = pilot.get(key, {}).get("skip_first", 0)
        ranked = []
        for take in sorted((t for t in takes if t["key"] == key), key=number)[skip:]:
            if take["file"] != ONLY.get(key, take["file"]):
                continue
            x = shape(key, take, key in loops)
            db = heard_db(x)
            contrast = float(db.max() - np.percentile(db, 10))
            gain = 10 ** ((TARGET_DB - db.max()) / 20)
            steady = key.startswith(("Hound", "Behemoth"))
            if key not in loops and (gain > 25 or len(x) < 0.04 * RATE or contrast < (4 if steady else 9)):
                continue
            # Quiet recordings carry more hiss once they are raised; a cut-off end sounds like a mistake
            score = np.log2(max(gain, 0.5)) + 6 * take["end_level"] + (3 if key == "Swish" and take["low_pct"] > 60 else 0)
            ranked.append((score, number(take), take, x, gain))
        ranked.sort(key=lambda r: r[:2])
        chosen = []
        for row in ranked:
            if len(chosen) == (1 if key in SINGLE else KEEP):
                break
            if all(similar(row[3], c[3]) < 0.85 for c in chosen):
                chosen.append(row)
        selection[key] = []
        for i, (_, _, take, x, gain) in enumerate(chosen, 1):
            name = f"{key.replace('.', '_')}_v{i}.ogg"
            clip = {"file": name, "from": take["file"], "gain": round(float(gain), 2), "seconds": round(len(x) / RATE, 2)}
            selection[key].append(clip)
            # An unchanged clip keeps its bytes, so the uploader does not send it again
            if clip not in done.get(key, []) or not os.path.isfile(os.path.join(CLEAN, name)):
                write(os.path.join(CLEAN, name), x * gain * pilot.get(key, {}).get("boost", 1.0))
    with open(os.path.join(HERE, "selection.json"), "w", encoding="utf-8") as fh:
        json.dump(selection, fh, indent=1)
    print(len(selection), "sounds,", sum(map(len, selection.values())), "clips")
    for key, clips in selection.items():
        if len(clips) < KEEP or max(c["gain"] for c in clips) > 12:
            print(key, [(c["gain"], c["seconds"]) for c in clips])


if __name__ == "__main__":
    main()
