"""Download finished ElevenLabs takes and measure Seek and Gain for SoundVariants.luau.

Usage: python fetch_and_measure.py <status.json> [<status.json> ...]
Each input is a saved creative_get_flow_run_status result. Its signed links expire, so they are never stored here.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.join(HERE, "raw")
RATE = 44100
ALLOWED_HOST = "https://elevenlabsusercontent.com/"
FALLBACK_HOST = "https://storage.googleapis.com/xi-backend/"
# Loudest 50 ms window every take is matched to, so Gain is comparable between sounds
TARGET_DB = -12.0


def decode(path: str) -> np.ndarray:
    out = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
        check=True, capture_output=True,
    ).stdout
    return np.frombuffer(out, dtype=np.float32)


def measure(path: str) -> dict:
    x = decode(path)
    peak = float(np.abs(x).max())
    hop = RATE // 200
    frames = np.sqrt(np.mean(x[: len(x) // hop * hop].reshape(-1, hop) ** 2, axis=1))
    loud = frames.max()
    onset = int(np.argmax(frames > loud * 0.1))
    # Deep sub is measured out: it is barely heard, and counting it made heavy sounds too quiet
    bins = np.fft.rfft(x)
    bins[np.fft.rfftfreq(len(x), 1 / RATE) < 80] = 0
    heard = np.fft.irfft(bins, len(x))[: len(x) // hop * hop].reshape(-1, hop)
    win = np.convolve(np.mean(heard ** 2, axis=1), np.ones(10) / 10, mode="same")
    rms_db = 10 * np.log10(win.max() + 1e-12)
    spectrum = np.abs(np.fft.rfft(x)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1 / RATE)
    total = spectrum.sum() + 1e-12
    return {
        "duration": round(len(x) / RATE, 2),
        # 10 ms of lead-in keeps the attack from being clipped
        "seek": round(max(0.0, onset * hop / RATE - 0.01), 2),
        "peak_at": round(int(np.argmax(frames)) * hop / RATE, 2),
        "peak": round(peak, 2),
        "gain": round(float(10 ** ((TARGET_DB - rms_db) / 20)), 2),
        "low_pct": round(100 * float(spectrum[freqs < 200].sum() / total)),
        "high_pct": round(100 * float(spectrum[freqs > 4000].sum() / total)),
        "end_level": round(float(frames[-4:].mean() / loud), 2),
    }


def save(takes: dict) -> None:
    with open(os.path.join(HERE, "takes.json"), "w", encoding="utf-8") as fh:
        json.dump(takes, fh, indent=2)


def main() -> int:
    with open(os.path.join(HERE, "sounds.json"), encoding="utf-8") as fh:
        plan = json.load(fh)
    with open(os.path.join(HERE, "catalog.json"), encoding="utf-8") as fh:
        catalog = json.load(fh)
    by_prompt = {s["prompt"]: s["key"] for s in plan["sounds"] + plan["layers"] + catalog if "prompt" in s}
    takes_path = os.path.join(HERE, "takes.json")
    takes: dict[str, dict] = {}
    if os.path.isfile(takes_path):
        with open(takes_path, encoding="utf-8") as fh:
            takes = json.load(fh)
    os.makedirs(RAW, exist_ok=True)
    waiting = 0
    refused: list[str] = []

    for arg in sys.argv[1:]:
        with open(arg, encoding="utf-8") as fh:
            status = json.load(fh)
        fallback = {g["generation_id"]: g["fallback_download_url"] for g in status["generation_links"]}
        if not all(u.startswith(FALLBACK_HOST) for u in fallback.values()):
            raise ValueError("Unexpected fallback host")
        for gen in status["generations"]:
            # The iterator entry is the list run itself, not a sound
            if gen["id"] in takes or gen["model_id"] == "iterator":
                continue
            # Long lists finish without links for every item
            if gen["status"] != "completed" or "content_url" not in gen:
                waiting += 1
                continue
            key, url = by_prompt[gen["prompt"]], gen["content_url"]
            if not url.startswith(ALLOWED_HOST):
                raise ValueError(f"Unexpected download host for {gen['id']}")
            number = 1 + sum(t["key"] == key for t in takes.values())
            name = f"{key.replace('.', '_')}_{number}.mp3"
            data = None
            # The status result lists a second link for when the first host does not answer
            for link in (url, fallback.get(gen["id"])):
                try:
                    with urllib.request.urlopen(link, timeout=10) as resp:
                        data = resp.read()
                    break
                except (urllib.error.URLError, OSError, AttributeError) as err:
                    problem = err
            if data is None:
                refused.append(f"{name} {problem}")
                if len(refused) >= 6:
                    break
                time.sleep(5)
                continue
            with open(os.path.join(RAW, name), "wb") as fh:
                fh.write(data)
            takes[gen["id"]] = {"key": key, "file": name, **measure(os.path.join(RAW, name))}
            save(takes)
            time.sleep(0.2)

    if len(sys.argv) == 1:
        for take in takes.values():
            take.update(measure(os.path.join(RAW, take["file"])))
    save(takes)
    print(f"TOTAL | {len(takes)} takes, {waiting} not ready, {len(refused)} refused {refused[:5]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
