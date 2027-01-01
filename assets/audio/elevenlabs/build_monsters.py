"""Mix four variations of nine sounds for every monster species and add them to selection.json.

One generated voice alone is muffled and thin. Each clip stacks a voice, a slower copy, the species' chest layer that
follows the voice, and short textures, then evens out the spectrum and adds a short diffuse tail.
"""
import json
import os
import sys

import numpy as np

import hound_voice
import bull_voice
import crocodile_voice
import lurker_voice
from fetch_and_measure import HERE, RATE, RAW, decode
from mix_layers import band, metallic, thump
from prepare_clips import CLEAN, heard_db, write

EDGES = [60, 150, 400, 1000, 3000, 9000]
ROOM = np.random.default_rng(7)

# tilt: wanted share of each EDGES band in dB. ring: machine edge as (Hz, amount). textures: key and playback speed
SPECIES = {
    "StalkerHound": {"voice": 1.0, "tilt": [-7, -3, 0, -1, -6], "ring": (58, 0.25), "drive": 2.2,
                     "textures": [("HoundMech.servo", 1.15), ("MonsterWeaponArmClunk", 1.1)], "hit": [("HoundBiteSnap", 0.9), ("MetalHitA", 0.9)], "low": (170, 85)},
    "NocturnalAlphaHound": {"voice": 0.84, "tilt": [-3, 0, -1, -3, -9], "ring": (36, 0.2), "drive": 2.4,
                            "textures": [("HoundMech.roar", 0.75), ("HoundMech.servo", 0.75)], "hit": [("HoundBiteSnap", 0.65), ("BoneCrack", 0.7)], "low": (150, 68)},
    "RukoLurker": {"voice": 1.0, "tilt": [-10, -4, -1, 0, -3], "ring": None, "drive": 1.8,
                   "textures": [("SquishyBoneA", 1.1), ("SquishyBoneB", 1.0)], "hit": [("FleshSlashA", 1.0), ("FleshSlashC", 1.05)], "low": (190, 95)},
    "ArmoredBehemoth": {"voice": 0.9, "tilt": [-1, 0, -1, -4, -9], "ring": None, "drive": 2.6,
                        "textures": [("BehemothArmorClank", 0.8), ("Slam.steel", 0.75)], "hit": [("Slam.concrete", 0.8), ("Slam.steel", 0.7)], "low": (150, 62)},
    "CiliwungCrawler": {"voice": 0.92, "tilt": [-4, 0, -1, -3, -6], "ring": None, "drive": 2.0,
                        "textures": [("MonsterAcidSplash", 0.75), ("StepWater", 0.8)], "hit": [("SquishyBoneA", 0.75), ("MonsterAcidSplash", 0.85)], "low": (160, 75)},
    "WendigoWalker": {"voice": 0.95, "tilt": [-7, -2, 0, 0, -5], "ring": None, "drive": 1.9,
                      "textures": [("BoneCrack", 0.8), ("TraumaCartilageRip", 0.8)], "hit": [("TraumaBoneFracture", 0.8), ("FleshSlashB", 0.8)], "low": (165, 80)},
    "CinderGoliath": {"voice": 0.78, "tilt": [0, 0, -1, -3, -7], "ring": None, "drive": 3.0,
                      "textures": [("Slam.concrete", 0.6), ("HubCampfire", 0.7)], "hit": [("Slam.concrete", 0.6), ("BlastBody", 0.7)], "low": (135, 54)},
}
# seconds, loudness target in dB, and four (voice, speed, start s, second voice) recipes.
# There is one generated voice per event, so some variations borrow another voice of the same monster.
REPLACED = ["HoundAggro", "HoundTelegraphMelee", "HoundTelegraphSpit", "HoundTeethSnap", "HoundDeath", "HoundFootstepFront",
            "HoundFootstepRear", "BehemothAggro", "BehemothBellow", "BehemothTelegraphMelee", "BehemothTelegraphCharge",
            "BehemothScrapeDirt", "BehemothTelegraphSpit", "BehemothGroanShort", "BehemothHornImpact", "BehemothDeath",
            "BehemothFootstepHeavy", "BehemothArmorClank"]
EVENTS = {
    "Roar": (2.5, -11, [("Roar", 1.0, 0, "Charge"), ("Roar", 0.86, 0, "Attack"), ("Charge", 0.85, 0, "Roar"), ("Roar", 1.1, 0, "Hurt")]),
    "Attack": (1.4, -11, [("Attack", 1.0, 0, "Hurt"), ("Attack", 0.86, 0, "Roar"), ("Hurt", 0.88, 0, "Attack"), ("Attack", 1.1, 0, "Charge")]),
    "Charge": (1.7, -11, [("Charge", 1.0, 0, "Roar"), ("Charge", 0.88, 0, "Attack"), ("Roar", 1.12, 0, "Charge"), ("Charge", 1.1, 0, "Hurt")]),
    "Spit": (1.5, -12, [("Spit", 1.0, 0, "Attack"), ("Spit", 0.87, 0, "Hurt"), ("Spit", 1.1, 0, "Charge"), ("Spit", 0.94, 0, "Roar")]),
    "Strike": (1.2, -10, [("Strike", 1.0, 0, "Attack"), ("Strike", 0.88, 0, "Hurt"), ("Strike", 1.1, 0, "Charge"), ("Strike", 0.94, 0, "Attack")]),
    "Hurt": (1.0, -13, [("Hurt", 1.0, 0, "Attack"), ("Hurt", 0.88, 0, "Charge"), ("Attack", 1.15, 0, "Hurt"), ("Hurt", 1.12, 0, "Roar")]),
    "Death": (2.9, -11, [("Death", 1.0, 0, "Hurt"), ("Death", 0.88, 0, "Roar"), ("Death", 1.1, 0, "Attack"), ("Death", 0.94, 0, "Charge")]),
    "Idle": (2.6, -16, [("Idle", 1.0, 0, None), ("Idle", 0.87, 0, None), ("Idle", 1.1, 0.25, None), ("Body", 0.9, 0.2, "Idle")]),
    "Step": (0.8, -14, [("Step", 1.0, 0, None), ("Step", 0.9, 0, None), ("Step", 1.1, 0, None), ("Step", 0.96, 0, None)]),
    "Sonar": (1.75, -13, []),
    "Roll": (2.25, -11, []),
    "Crash": (2.7, -10, []),
}
WITH_HIT = {"Strike", "Death", "Step"}
# Species with a recipe of their own, and the sounds only one of them has
VOICES = {**{name: hound_voice for name in hound_voice.ANIMALS}, "RukoLurker": lurker_voice, "CiliwungCrawler": crocodile_voice, "ArmoredBehemoth": bull_voice}
EXTRA = {"RukoLurker": ["Sonar"], "CiliwungCrawler": ["Roll"], "ArmoredBehemoth": ["Crash"]}
# Seconds at full level, then the time to fall to a third: leveling would otherwise leave impacts without punch
FALL = {"Strike": (0.09, 0.30), "Step": (0.04, 0.14), "Hurt": (0.35, 0.28), "Attack": (0.60, 0.40), "Spit": (0.95, 0.35)}
DECODED: dict[str, np.ndarray] = {}


def unit(x: np.ndarray) -> np.ndarray:
    n = RATE // 20
    return x / (np.sqrt(np.convolve(x ** 2, np.ones(n) / n, mode="same").max()) + 1e-9)


def take(key: str, number: int, speed: float, start: float = 0.0) -> np.ndarray:
    """One recording from its first sound on, at level 1. Numbers past the last take wrap around."""
    rows = [t for t in TAKES if t["key"] == key]
    row = rows[number % len(rows)]
    if row["file"] not in DECODED:
        DECODED[row["file"]] = decode(os.path.join(RAW, row["file"])).astype(np.float64)
    x = DECODED[row["file"]][int((min(row["seek"], row["duration"] / 2) + start) * RATE):]
    return unit(np.interp(np.arange(0, len(x) - 1, speed), np.arange(len(x)), x))


def place(x: np.ndarray, size: int, at: float = 0.0) -> np.ndarray:
    out, i = np.zeros(size), int(at * RATE)
    x = x[: max(0, size - i)].copy()
    n = min(len(x) // 2, RATE // 50)
    if n:
        x[-n:] *= np.linspace(1, 0, n)
    out[i : i + len(x)] = x
    return out


def envelope(x: np.ndarray, seconds: float) -> np.ndarray:
    n = int(seconds * RATE)
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, mode="same") + 1e-9)


def even_out(x: np.ndarray, tilt: list[float]) -> np.ndarray:
    """Move each band towards the wanted balance, by 14 dB at most, so nothing but hiss is never pulled up fully."""
    spectrum, freqs = np.fft.rfft(x), np.fft.rfftfreq(len(x), 1 / RATE)
    level = np.array([10 * np.log10(np.sum(np.abs(spectrum[(freqs >= a) & (freqs < b)]) ** 2) + 1e-9) for a, b in zip(EDGES, EDGES[1:])])
    change = np.array(tilt) - level
    change = np.clip(change - np.median(change), -14, 14)
    centers = np.log([np.sqrt(a * b) for a, b in zip(EDGES, EDGES[1:])])
    curve = np.interp(np.log(np.maximum(freqs, 1)), centers, change)
    curve[freqs < 45] = -40
    return np.fft.irfft(spectrum * 10 ** (curve / 20), len(x))


def tail(x: np.ndarray, decay: float) -> np.ndarray:
    """Dense noise tail without single echoes: separate reflections are what makes a sound hollow."""
    t = np.arange(int(decay * 3 * RATE)) / RATE
    ir = ROOM.standard_normal(len(t)) * np.exp(-t / decay * 2.3) * np.clip(t / 0.012, 0, 1)
    ir = band(ir, 180, 4500)
    n = len(x) + len(ir)
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir / np.sqrt(np.sum(ir ** 2)), n), n)[: len(x)]


def finish_dry(x: np.ndarray, event: str) -> np.ndarray:
    # Dry on purpose: any tail moves the voice away from the animal
    x = np.tanh(0.7 * unit(x))
    n = int(min(0.22, 0.25 * len(x) / RATE) * RATE)
    x[-n:] *= np.linspace(1, 0, n) ** 1.2
    rise = 60 if event in ("Step", "Strike") else 200
    x[:rise] *= np.linspace(0, 1, rise)
    return x * 10 ** ((EVENTS[event][1] - heard_db(x).max()) / 20)


def build(species: str, event: str, variation: int) -> np.ndarray:
    if species in VOICES and event not in WITH_HIT - {"Death"}:
        return finish_dry(VOICES[species].build(species, event, variation), event)
    look = SPECIES[species]
    seconds, target, recipes = EVENTS[event]
    voice, speed, start, second = recipes[variation]
    size, rate = int(seconds * RATE), look["voice"] * speed
    raw = lambda name: f"raw.{species}{name}"

    main = place(take(raw(voice), 0, rate, start), size)
    if look["ring"] and event not in ("Step", "Strike"):
        main = metallic(main, *look["ring"])
    follow = envelope(main, 0.06)
    follow /= follow.max()
    out = main + 0.45 * place(take(raw(voice), 0, rate * 0.72, start), size, 0.015)
    if second:
        out += 0.4 * place(take(raw(second), 0, rate * 0.93), size, 0.03)
    if event != "Step":
        chest = take(raw("Body"), 0, look["voice"] * (0.9 + 0.06 * variation))
        chest = np.tile(chest, 1 + size // len(chest))[:size]
        out += (0.3 if event == "Strike" else 0.7) * chest * follow
    for i, (key, pitch) in enumerate(look["textures"]):
        x = take(key, variation + i, pitch * (0.95 + 0.04 * variation))
        level = {"Step": 0.25, "Idle": 0.18}.get(event, 0.38)
        out += level * band(place(x, size, 0.02 + 0.13 * i * seconds), 350, 12000)
    if event in WITH_HIT:
        # A body hits the ground late in the death sound, not at its start
        at = 0.62 * seconds if event == "Death" else 0.0
        level = 0.45 if event == "Step" else 0.8
        for i, (key, pitch) in enumerate(look["hit"]):
            out += level * place(take(key, variation + i, pitch * (0.95 + 0.04 * variation)), size, at + 0.012 * i)
        out += level * 0.7 * place(thump(look["low"][0], look["low"][1], 0.10 if event == "Step" else 0.2), size, at)

    # Overtones from saturation give the muffled voices the presence they were generated without
    out = unit(out)
    out = out + 0.5 * band(np.tanh(3 * band(out, 500, 3500)), 1200, 10000)
    out = unit(even_out(out, look["tilt"]))
    if event not in ("Step", "Strike"):
        out = out / (envelope(out, 0.12) / envelope(out, 0.12).max() + 0.12) ** 0.2
    out = np.tanh(look["drive"] * out / (3 * np.sqrt(np.mean(unit(out) ** 2)) + 1e-9) * 0.55)
    if event in FALL:
        hold, fall = FALL[event]
        out *= np.exp(-np.maximum(np.arange(size) / RATE - hold, 0) / fall)
    if species in VOICES:
        return finish_dry(VOICES[species].body(out, species, event, variation), event)
    size_tail = 0.16 if event == "Step" else 0.38
    out = unit(out) + 0.3 * unit(tail(out, size_tail))
    n = int(min(0.35, 0.3 * seconds) * RATE)
    out[-n:] *= np.linspace(1, 0, n) ** 1.3
    out[:110] *= np.linspace(0, 1, 110)
    return out * 10 ** ((target - heard_db(out).max()) / 20)


if __name__ == "__main__":
    with open(os.path.join(HERE, "takes.json"), encoding="utf-8") as fh:
        TAKES = list(json.load(fh).values())
    path = os.path.join(HERE, "selection.json")
    with open(path, encoding="utf-8") as fh:
        selection = json.load(fh)
    only = sys.argv[1:]
    for species in SPECIES:
        for event in [e for e in EVENTS if all(e not in names for names in EXTRA.values())] + EXTRA.get(species, []):
            key = species + event
            if only and key not in only:
                continue
            selection[key], stats = [], []
            for v in range(4):
                x = build(species, event, v)
                name = f"{key}_v{v + 1}.ogg"
                write(os.path.join(CLEAN, name), x)
                selection[key].append({"file": name, "from": "build_monsters.py", "gain": 1.0, "seconds": round(len(x) / RATE, 2)})
                S, f = np.abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / RATE)
                stats.append([round(100 * float(S[(f >= a) & (f < b)].sum() / S.sum())) for a, b in zip(EDGES, EDGES[1:])])
                db = heard_db(x)
                stats[-1].append(f"{100 * np.mean(db > db.max() - 12):.0f}%")
            print(key, stats[0], stats[2])
    if not only or "MonsterBodyHit" in only:
        selection["MonsterBodyHit"] = []
        for v in range(4):
            # The generated hits were a dull thud only: 77% of it below 120 Hz
            size = int(0.7 * RATE)
            x = (place(take("MonsterBodyHit", v, 1.0), size) + 0.7 * place(take("HitLimbMetalFlesh", v, 0.85), size)
                 + 0.5 * place(take("MetalHitB", v, 0.8), size) + 0.5 * place(take("BulletHitFleshB", v, 0.9), size, 0.01))
            x = np.tanh(1.5 * unit(even_out(x, [-4, 0, -1, -2, -6])))
            x *= np.exp(-np.maximum(np.arange(size) / RATE - 0.06, 0) / 0.16)
            name = f"MonsterBodyHit_v{v + 1}.ogg"
            write(os.path.join(CLEAN, name), x * 10 ** ((-12 - heard_db(x).max()) / 20))
            selection["MonsterBodyHit"].append({"file": name, "from": "build_monsters.py", "gain": 1.0, "seconds": 0.7})
    for key in REPLACED:
        selection.pop(key, None)
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(selection, fh, indent=1)
