"""The sound of both Hounds: a close, dry wolf doubled by a machine voice. The Alpha is big, the Stalker smaller and brighter.

The howl (Roar) is in alpha_howl.py. This file gives every other sound the same layers and the same balance of lows and highs.
"""
import numpy as np

import alpha_howl
from alpha_howl import NOISE, bass, held, level, metallic, overload, pipe, pitch_track, stretched, synthesizer
from fetch_and_measure import RATE
from mix_layers import band

# pitch of the animal, pitch of the machine voice in Hz, metal throat in ms, share of energy below 350 Hz
ANIMALS = {
    "NocturnalAlphaHound": dict(size=0.92, drone=87.0, throat=1.5, low=0.18),
    "StalkerHound": dict(size=1.18, drone=123.0, throat=1.0, low=0.10),
}
# event: seconds, drive, how much the level is evened out, and (start, end) in s of the four wolf takes
GROWLS = {
    "Attack": (1.4, 2.6, 0.15, [(0.00, 1.3), (1.34, 2.4), (0.94, 2.2), (0.15, 1.45)]),
    "Charge": (1.7, 2.8, 0.35, [(1.75, 3.60), (0.85, 2.75), (1.70, 3.60), (1.75, 3.60)]),
    "Spit": (1.5, 2.4, 0.25, [(3.42, 4.62), (2.45, 4.15), (3.38, 4.42), (2.45, 4.10)]),
    "Idle": (2.6, 2.4, 0.30, [(1.10, 4.00), (0.60, 3.60), (0.90, 3.80), (0.60, 3.60)]),
}
CRIES = {
    "Hurt": (0.9, 2.4, 0.20, [(0.37, 0.90), (1.17, 1.65), (0.05, 0.55), (0.53, 1.00)], (330, 1500)),
    "Death": (2.9, 2.6, 0.35, [(0.30, 5.00), (0.10, 5.10), (0.05, 5.40), (0.42, 5.00)], (230, 900)),
}


def unit(x: np.ndarray) -> np.ndarray:
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-9)


def vocoder(x: np.ndarray, drone: float) -> np.ndarray:
    """A buzzing machine that speaks the growl: each band of the buzz gets the loudness of the same band of the wolf."""
    t = np.arange(len(x)) / RATE
    # The drone falls in three fixed steps, like the machine voice under the howl
    steps = drone * np.array([1.0, 0.944, 0.841])[np.minimum((3 * t / t[-1]).astype(int), 2)]
    out = np.zeros(len(x))
    buzz = np.zeros(len(x))
    for detune in (0.993, 1.0, 1.5):
        phase = np.cumsum(steps * detune) / RATE
        buzz += 2 * (phase % 1) - 1
    edges = np.geomspace(140, 9000, 19)
    for a, b in zip(edges, edges[1:]):
        out += unit(band(buzz, a, b)) * level(band(x, a, b), 0.018) * (a / 140) ** 0.25
    return out


def balance(x: np.ndarray, low: float, high: float) -> np.ndarray:
    """Same share of lows and highs in every clip, which is what makes them one family. At most 15 dB of change."""
    spectrum, f = np.fft.rfft(x), np.fft.rfftfreq(len(x), 1 / RATE)
    parts = [float(np.sum(np.abs(spectrum[m]) ** 2)) + 1e-9 for m in (f < 350, (f >= 350) & (f < 1200), f >= 1200)]
    wanted = [low, 1 - low - high, high]
    db = np.array([10 * np.log10(w / p) for w, p in zip(wanted, parts)])
    db = np.clip(db - db[1], -15, 15)
    curve = np.interp(np.log(np.maximum(f, 1)), np.log([220, 420, 1000, 1700]), [db[0], 0, 0, db[2]])
    curve[f < 60] = -40
    return np.fft.irfft(spectrum * 10 ** (curve / 20), len(x))


def fit(x: np.ndarray, size: int) -> np.ndarray:
    return np.pad(x[:size], (0, max(0, size - len(x))))


def style(wolf: np.ndarray, voice: np.ndarray, animal: dict, variation: int, drive: float, servo_level: float = 0.20) -> np.ndarray:
    """The layers of the howl, at the same levels."""
    t = np.arange(len(wolf)) / RATE
    seconds = len(wolf) / RATE
    ring = (83, 67, 97, 74)[variation] * animal["size"]
    throat = animal["throat"] + 0.12 * variation
    follow = level(wolf, 0.02)
    servo = fit(stretched(f"HoundMech_servo_{1 + variation % 2}.mp3", 0.1, 1.5, seconds, 1.15 * animal["size"] + 0.08 * variation), len(wolf))
    servo = band(servo, 900, 9000) * (0.25 + 0.75 * follow / follow.max())
    machine = pipe(overload(metallic(wolf, ring, 0.6), drive), throat, 0.6)
    voice = pipe(0.6 * voice + 0.7 * metallic(voice, 2 * ring, 1.0), 0.7 * throat, 0.7)
    breath = band(NOISE.standard_normal(len(t)), 1800, 8500) * follow
    out = (0.62 * unit(overload(wolf, drive)) + 0.55 * unit(wolf) + 0.70 * unit(machine) + 0.85 * unit(voice)
           + servo_level * unit(servo) + 0.14 * unit(breath))
    # The feedback of the metal throat must not smear over the silence after a bark
    return out * np.clip(follow / follow.max() / 0.02, 0, 1)


def build(species: str, event: str, variation: int) -> np.ndarray:
    a = ANIMALS[species]
    small = species == "StalkerHound"
    if event == "Roar":
        return alpha_howl.build(variation, 1.27, 2.3, 0.28) if small else alpha_howl.build(variation)
    # The two species start from different takes for the same slot, so a pack does not sound like one animal
    take = (variation + 2 * small) % 4
    pitch = a["size"] * (0.97, 1.03, 1.0, 0.94)[variation]
    if event in GROWLS:
        seconds, drive, even, cuts = GROWLS[event]
        start, end = cuts[take]
        wolf = stretched(f"raw_Wolf{event}_{take + 1}.mp3", start, end, min(seconds, 1.15 * (end - start)), pitch)
        wolf = fit(held(wolf, even), int(seconds * RATE))
        if event == "Attack":
            # The bark alone is over in 0.2 s, a snarl carries the rest of the lunge
            c_start, _ = GROWLS["Charge"][3][take]
            snarl = held(stretched(f"raw_WolfCharge_{take + 1}.mp3", c_start + 0.45, c_start + 1.75, seconds, pitch), 0.3)
            t = np.arange(len(wolf)) / RATE
            wolf = unit(wolf) * 0.9 + 0.55 * unit(snarl) * np.interp(t, [0, 0.12, 0.3, 0.75, seconds], [0.2, 0.7, 1, 0.7, 0])
        wolf /= level(wolf, 0.05).max()
        out = style(wolf, vocoder(wolf, a["drone"] * (1, 1.06, 0.94, 1.12)[variation]), a, variation, drive)
        return balance(out, a["low"] * (1.35 if event == "Idle" else 1.0), 0.22)
    if event in CRIES:
        seconds, drive, even, cuts, (lowest, highest) = CRIES[event]
        start, end = cuts[take]
        length = seconds if event == "Death" else end - start
        wolf = fit(held(stretched(f"raw_Wolf{event}_{take + 1}.mp3", start, end, length, pitch), even), int(seconds * RATE))
        wolf /= level(wolf, 0.05).max()
        tone = pitch_track(wolf, lowest * pitch, highest * pitch)
        if event == "Death":
            # The machine loses power: its voice sinks away from the animal
            t = np.linspace(0, 1, len(tone))
            sink = 2 ** (-np.interp(t, [0, 0.45, 1], [0, 0, 14]) / 12)
            out = style(wolf, synthesizer(wolf, 1.5, tone * sink), a, variation, drive, 0.28)
        else:
            out = style(wolf, synthesizer(wolf, 1.5, tone), a, variation, drive)
        out = unit(out) + 0.45 * unit(bass(wolf, tone))
        return balance(out, a["low"], 0.20)
    raise KeyError(event)


def body(x: np.ndarray, species: str, event: str, variation: int) -> np.ndarray:
    """Jaws and paws are no voice: they only get the metal throat, a servo and the shared balance."""
    a = ANIMALS[species]
    ring = (83, 67, 97, 74)[variation] * a["size"]
    metal = pipe(overload(metallic(unit(x), ring, 0.6), 1.6), a["throat"] + 0.12 * variation, 0.55)
    follow = level(x, 0.02)
    out = unit(x) + 0.55 * unit(metal)
    if event == "Strike":
        # One short bark under the bite
        take = (variation + 2 * (species == "StalkerHound")) % 4
        start, _ = GROWLS["Attack"][3][take]
        wolf = fit(stretched(f"raw_WolfAttack_{take + 1}.mp3", start, start + 0.5, 0.5, a["size"]), len(x))
        out += 0.5 * unit(style(wolf, vocoder(wolf, a["drone"]), a, variation, 2.4))
    servo = fit(stretched(f"HoundMech_servo_{1 + variation % 2}.mp3", 0.3, 0.7, 0.4, 1.3 * a["size"]), len(x))
    out += 0.15 * unit(band(servo, 1200, 9000)) * np.clip(follow / follow.max() * 3, 0, 1)
    return balance(out, 0.30 if species == "NocturnalAlphaHound" else 0.20, 0.25)
