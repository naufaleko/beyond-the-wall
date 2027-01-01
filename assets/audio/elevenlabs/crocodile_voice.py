"""The sound of the Ciliwung Crawler: a bull crocodile as big as a car, with river water in its throat.

Crocodiles do not sing. They bellow so low that the chest shakes, they hiss before they bite, and the bite itself is one burst.
Every event is built from those three. The machine is only a thin edge here, no Hound, wolf or Lurker recording is used.
"""
import numpy as np

from alpha_howl import held, level, metallic, overload, pipe, stretched
from fetch_and_measure import RATE
from hound_voice import balance, fit, unit
from mix_layers import band

PITCH = (1.0, 0.92, 1.06, 0.96)
# start and end in s inside each raw take
BELLOWS = [(1.4, 3.7), (1.5, 3.9), (1.3, 3.6), (1.8, 3.9)]
HISSES = [(1.0, 4.0), (0.7, 3.4), (1.0, 3.3), (0.9, 3.4)]
SNARLS = [("Snarl", 1, 2.55, 3.15), ("Snarl", 2, 0.75, 2.40), ("Pain", 4, 0.42, 1.80), ("Snarl", 4, 2.55, 3.40)]
PAINS = [(1.40, 2.35), (1.40, 2.90), (0.85, 2.60), (0.42, 1.80)]
GURGLES = [("Retch", 1, 0.9, 2.3), ("Retch", 3, 0.9, 2.3), ("Retch", 4, 1.7, 2.8), ("Retch", 2, 1.1, 2.3)]
HEAVES = [("Retch", 2, 0.42, 1.0), ("Retch", 4, 2.10, 2.75), ("Retch", 3, 1.16, 1.9), ("Pain", 1, 1.42, 2.0)]
ROLLS = [(0.58, 2.40), (0.20, 1.60), (0.18, 2.20), (0.38, 1.60)]


def take(kind: str, number: int, start: float, end: float, seconds: float, pitch: float = 1.0) -> np.ndarray:
    x = stretched(f"raw_Croc{kind}_{number}.mp3", start, end, seconds, pitch)
    return x / (level(x, 0.05).max() + 1e-9)


def slowed(x: np.ndarray, rate: float, last: float | None = None) -> np.ndarray:
    """Played slower, so the animal itself gets bigger. The speed may slide from rate to last."""
    last = rate if last is None else last
    at = np.cumsum(np.linspace(rate, last, int(len(x) * 2 / (rate + last))))
    return np.interp(at[at < len(x) - 1], np.arange(len(x)), x)


def chest(x: np.ndarray, variation: int, weight: float = 1.0) -> np.ndarray:
    """An octave below, the water dance tremble of a real bellow, and overtones that small speakers can play."""
    pitch = PITCH[variation]
    under = fit(slowed(x, 0.5), len(x))
    follow = level(x, 0.03)
    t = np.arange(len(x)) / RATE
    tremble = 1 + 0.55 * np.sin(2 * np.pi * 21 * pitch * t + 0.7 * np.sin(2 * np.pi * 3.1 * t))
    grit = overload(x * tremble, 3.2)
    metal = pipe(overload(metallic(x, 47 * pitch, 0.5), 2.0), 2.9, 0.45)
    low = band(under, 70, 900) * follow * tremble
    return unit(x) + 0.75 * weight * unit(low) + 0.6 * unit(grit) + 0.22 * unit(metal)


def put(x: np.ndarray, seconds: float, at: float) -> np.ndarray:
    out, i = np.zeros(int(seconds * RATE)), int(at * RATE)
    x = x[: len(out) - i].copy()
    n = min(len(x) // 3, RATE // 20)
    x[-n:] *= np.linspace(1, 0, n)
    out[i : i + len(x)] = x
    return out


def bellow(v: int, seconds: float, pitch: float = 1.0) -> np.ndarray:
    start, end = BELLOWS[v]
    return chest(held(take("Bellow", v + 1, start, end, seconds, pitch * PITCH[v]), 0.3), v)


def hiss(v: int, seconds: float, swell: float = 0.0) -> np.ndarray:
    """swell above 0 makes it grow until it stops at its loudest point."""
    start, end = HISSES[v]
    x = held(take("Hiss", v + 1, start, min(end, start + 1.6 * seconds), seconds, 0.86 * PITCH[v]), 0.5)
    x = unit(x) + 0.5 * unit(overload(x, 2.0))
    t = np.linspace(0, 1, len(x))
    return x * ((1 - swell) + swell * t ** 1.4) * np.clip(t / 0.05, 0, 1)


def snarl(v: int, seconds: float, pitch: float = 0.84) -> np.ndarray:
    kind, number, start, end = SNARLS[v]
    x = chest(take(kind, number, start, end, min(seconds, end - start) * 1.1, pitch * PITCH[v]), v, 1.2)
    t = np.arange(len(x)) / RATE
    return x * np.exp(-np.maximum(t - 0.35, 0) / 0.35)


def jaws(v: int, at_hz: float = 92) -> np.ndarray:
    """Two flat jaws slamming shut: a hollow clap of bone with a push of air under it."""
    t = np.arange(int(0.35 * RATE)) / RATE
    noise = np.random.default_rng(40 + v).standard_normal(len(t))
    clap = band(noise, 500, 5200) * np.exp(-t / 0.012) + 0.6 * band(noise, 180, 900) * np.exp(-t / 0.035)
    push = np.sin(2 * np.pi * np.cumsum(at_hz * (0.6 + 1.2 * np.exp(-t / 0.03))) / RATE) * np.exp(-t / 0.09)
    return clap / np.abs(clap).max() + 0.9 * push


def build(species: str, event: str, variation: int) -> np.ndarray:
    v = variation
    if event == "Roar":
        x = put(bellow(v, 2.4), 2.5, 0.06) + 0.5 * put(snarl(v, 0.9), 2.5, 0) + 0.28 * put(hiss((v + 1) % 4, 1.6), 2.5, 0.85)
        return balance(x, 0.46, 0.14)
    if event == "Attack":
        # Coils for 0.55 s, then the tail leaves
        x = 0.55 * put(hiss(v, 0.56, 0.8), 1.4, 0) + 0.35 * put(bellow((v + 2) % 4, 0.6), 1.4, 0) + 1.25 * put(snarl((v + 1) % 4, 0.9), 1.4, 0.54)
        return balance(x, 0.36, 0.22)
    if event == "Charge":
        # Lies flat for 0.62 s, the jaws shut at 0.82 s
        x = 0.6 * put(hiss((v + 1) % 4, 0.62, 0.85), 1.7, 0) + 1.3 * put(snarl(v, 1.1, 0.78), 1.7, 0.60) + 2.6 * put(jaws(v), 1.7, 0.82)
        return balance(x, 0.38, 0.22)
    if event == "Spit":
        # The sac pumps for 0.8 s, then three heaves, the same times as in the clip
        kind, number, start, end = GURGLES[v]
        x = 0.8 * put(chest(held(take(kind, number, start, end, 0.80, 0.8 * PITCH[v]), 0.4), v), 1.95, 0)
        for i, at in enumerate((0.78, 1.00, 1.22)):
            kind, number, start, end = HEAVES[(v + i) % 4]
            heave = chest(take(kind, number, start, end, 0.42, (0.80, 0.86, 0.76)[i] * PITCH[v]), v)
            x += (1.1, 1.0, 1.25)[i] * put(heave * np.exp(-np.arange(len(heave)) / RATE / 0.22), 1.95, at)
        return balance(x, 0.32, 0.24)
    if event == "Roll":
        # One heavy slam for every turn of 0.70 s
        start, end = ROLLS[v]
        water = held(take("Roll", v + 1, start, end, 1.1, 0.9 * PITCH[v]), 0.5)
        other = held(take("Roll", (v + 2) % 4 + 1, *ROLLS[(v + 2) % 4], 1.1, 0.84 * PITCH[v]), 0.5)
        x = 0.9 * put(unit(water), 2.25, 0) + 0.9 * put(unit(other), 2.25, 0.95) + 0.55 * put(bellow(v, 2.1, 1.08), 2.25, 0.05)
        t = np.arange(len(x)) / RATE
        x *= 0.55 + 0.6 * np.exp(-((t - 0.30) % 0.70) / 0.22)
        for i in range(3):
            x += 1.3 * put(jaws((v + i) % 4, 70), 2.25, 0.30 + 0.70 * i)
        return balance(x, 0.38, 0.22)
    if event == "Hurt":
        start, end = PAINS[v]
        x = chest(take("Pain", v + 1, start, min(end, start + 0.8), 0.75, 0.9 * PITCH[v]), v)
        return balance(put(x, 0.95, 0) + 0.3 * put(hiss(v, 0.6), 0.95, 0.30), 0.32, 0.22)
    if event == "Death":
        start, end = PAINS[v]
        cry = chest(take("Pain", v + 1, start, end, 1.1, 0.84 * PITCH[v]), v)
        # The last bellow runs out of air and sinks
        last = slowed(take("Bellow", v + 1, *BELLOWS[v], 1.6, PITCH[v]), 1.0, 0.45)
        x = put(cry, 2.9, 0) + 0.9 * put(chest(held(last, 0.4), v), 2.9, 0.7) + 0.35 * put(hiss((v + 2) % 4, 1.3), 2.9, 1.5)
        return balance(x, 0.42, 0.16)
    if event == "Idle":
        x = bellow((v + 1) % 4, 2.5, 0.80)
        x = put(x, 2.6, 0) * np.sin(np.pi * np.linspace(0.04, 1, int(2.6 * RATE))) ** 0.6
        return balance(x + 0.22 * put(hiss(v, 1.7), 2.6, 0.8), 0.48, 0.12)
    raise KeyError(event)


def body(x: np.ndarray, species: str, event: str, variation: int) -> np.ndarray:
    """Jaws and webbed feet keep their wet hit, a bite gets the slam of the jaws and one short growl."""
    out = unit(x)
    if event == "Strike":
        out = 0.8 * out + 3.0 * fit(jaws(variation), len(x)) + 0.7 * fit(snarl((variation + 2) % 4, 0.5), len(x))
    return balance(out, 0.34, 0.24)
