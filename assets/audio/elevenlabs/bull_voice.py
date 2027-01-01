"""The sound of the Armored Behemoth: a fighting bull the size of a truck, with plates of steel on its back.

A bull warns with wet breath through the nose and a hoof in the dirt, and only then bellows. Every event keeps that order.
The times match the clips: the hooves, the horns and the wall sound when they are seen. No Hound, wolf, Lurker or crocodile recording is used.
"""
import numpy as np

from alpha_howl import held, level, metallic, overload, pipe, stretched
from crocodile_voice import put, slowed
from fetch_and_measure import RATE
from hound_voice import balance, fit, unit
from mix_layers import band

PITCH = (1.0, 0.91, 1.07, 0.96)
# start and end in s inside each raw take
BELLOWS = [(2.0, 4.3), (1.2, 4.1), (1.6, 4.1), (1.5, 4.4)]
GRUNTS = [(0.45, 1.8), (0.25, 1.2), (0.55, 1.7), (0.50, 1.6)]
PAINS = [(1.9, 4.0), (1.4, 4.1), (1.3, 3.9), (2.2, 4.5)]
SNORTS = [(3.05, 3.95), (1.15, 1.90), (2.45, 3.30), (3.15, 4.00), (2.55, 3.05)]
RAMS = [(0.15, 1.5), (0.35, 1.7), (0.35, 1.5), (0.45, 1.8)]
SCRAPES = [((1, 3.15, 3.75), (1, 1.50, 2.05)), ((2, 0.48, 1.0), (2, 1.45, 2.05)), ((4, 2.85, 3.70), (4, 0.48, 1.0)), ((2, 2.75, 3.40), (4, 1.45, 2.1))]


def take(kind: str, number: int, start: float, end: float, seconds: float, pitch: float = 1.0) -> np.ndarray:
    x = stretched(f"raw_Siege{kind}_{number}.mp3", start, end, seconds, pitch)
    return x / (level(x, 0.05).max() + 1e-9)


def chest(x: np.ndarray, variation: int, weight: float = 1.0) -> np.ndarray:
    """A barrel of a chest: an octave below, a slow throat rattle, and the plates on the back that buzz along."""
    pitch = PITCH[variation]
    under = fit(slowed(x, 0.5), len(x))
    t = np.arange(len(x)) / RATE
    rattle = 1 + 0.4 * np.sin(2 * np.pi * 33 * pitch * t + 1.1 * np.sin(2 * np.pi * 4.3 * t))
    low = band(under, 65, 700) * level(x, 0.03)
    grit = overload(x * rattle, 3.6)
    plates = pipe(overload(metallic(x, 71 * pitch, 0.4), 1.8), 1.7, 0.4)
    return unit(x) + 0.85 * weight * unit(low) + 0.65 * unit(grit) + 0.16 * unit(plates)


def bellow(v: int, seconds: float, pitch: float = 0.86) -> np.ndarray:
    start, end = BELLOWS[v]
    return chest(held(take("Bellow", v + 1, start, end, seconds, pitch * PITCH[v]), 0.3), v)


def grunt(v: int, seconds: float, pitch: float = 0.84) -> np.ndarray:
    start, end = GRUNTS[v]
    x = chest(take("Grunt", v + 1, start, end, min(seconds, end - start) * 1.1, pitch * PITCH[v]), v, 1.2)
    return x * np.exp(-np.maximum(np.arange(len(x)) / RATE - 0.4, 0) / 0.35)


def snort(v: int, seconds: float, pitch: float = 0.80) -> np.ndarray:
    start, end = SNORTS[v % 5]
    x = take("Snort", 4 if v % 5 == 4 else v % 5 + 1, start, end, seconds, pitch)
    return unit(x) + 0.5 * unit(overload(band(x, 120, 4000), 2.2)) + 0.4 * unit(band(fit(slowed(x, 0.5), len(x)), 60, 500))


def scrape(v: int, which: int, seconds: float) -> np.ndarray:
    number, start, end = SCRAPES[v][which]
    x = take("Scrape", number, start, end, seconds, 0.72 * PITCH[v])
    return unit(x) + 0.6 * unit(band(fit(slowed(x, 0.5), len(x)), 60, 600))


def slam(v: int, size: float = 1.0) -> np.ndarray:
    """Tons of bull on dirt: a push of air, a crack and stones that fall back."""
    t = np.arange(int(0.75 * RATE)) / RATE
    noise = np.random.default_rng(70 + v).standard_normal(len(t))
    push = np.sin(2 * np.pi * np.cumsum(46 * PITCH[v] * (1 + 2.4 * np.exp(-t / 0.035))) / RATE) * np.exp(-t / (0.16 * size))
    crack = band(noise, 220, 2600) * np.exp(-t / (0.045 * size))
    stones = band(noise, 900, 6000) * np.exp(-t / 0.22) * (np.random.default_rng(80 + v).random(len(t)) > 0.994)
    stones = np.convolve(stones, np.exp(-np.arange(RATE // 60) / (RATE / 400)), mode="same")
    return 1.1 * push + 0.8 * crack / np.abs(crack).max() + 0.25 * stones / (np.abs(stones).max() + 1e-9)


def build(species: str, event: str, variation: int) -> np.ndarray:
    v, other = variation, (variation + 2) % 4
    if event == "Roar":
        x = 0.7 * put(snort(v, 0.45), 2.9, 0) + put(bellow(v, 2.4), 2.9, 0.38) + 0.35 * put(bellow(other, 1.8, 0.70), 2.9, 0.6)
        return balance(x, 0.46, 0.14)
    if event == "Attack":
        # The head dips for 0.5 s, then the horns go up under the prey
        x = 0.6 * put(snort(v, 0.50), 1.5, 0.02) + 1.35 * put(grunt(v, 1.0), 1.5, 0.50)
        return balance(x, 0.42, 0.18)
    if event == "Charge":
        # A hoof rakes at 0.26 and 0.62 s, the charge starts at 1.10 s
        x = 0.9 * put(scrape(v, 0, 0.30), 2.0, 0.20) + put(scrape(v, 1, 0.34), 2.0, 0.56)
        x += 0.75 * put(snort(v, 0.28), 2.0, 0.42) + 0.85 * put(snort(v + 1, 0.30), 2.0, 0.79) + 1.3 * put(bellow(v, 0.95, 0.90), 2.0, 1.04)
        return balance(x, 0.42, 0.18)
    if event == "Spit":
        # Two rear-ups, the hooves land at 0.74 and 1.62 s
        x = 0.6 * put(snort(v, 0.45), 2.5, 0.05) + 0.75 * put(grunt(other, 0.7), 2.5, 0.34) + 1.7 * put(slam(v, 0.8), 2.5, 0.74)
        x += 1.1 * put(bellow(v, 0.85, 0.92), 2.5, 0.92) + 2.6 * put(slam(other, 1.3), 2.5, 1.62)
        return balance(x, 0.48, 0.14)
    if event == "Crash":
        start, end = RAMS[v]
        wall = take("Ram", v + 1, start, end, end - start, 0.82)
        start, end = PAINS[v]
        daze = chest(held(take("Pain", v + 1, start, end, 1.5, 0.78 * PITCH[v]), 0.4), v)
        x = 1.5 * put(unit(wall), 2.7, 0) + 2.2 * put(slam(v, 1.1), 2.7, 0) + 0.7 * put(daze, 2.7, 0.55) + 0.4 * put(snort(v + 1, 0.5), 2.7, 2.05)
        return balance(x, 0.44, 0.18)
    if event == "Hurt":
        start, end = PAINS[v]
        x = chest(take("Pain", v + 1, start + 0.1, min(end, start + 1.1), 0.8, 0.9 * PITCH[v]), v)
        return balance(put(x, 0.95, 0) + 0.3 * put(snort(v, 0.35), 0.95, 0.5), 0.38, 0.18)
    if event == "Death":
        start, end = PAINS[v]
        cry = chest(take("Pain", v + 1, start, end, 1.3, 0.82 * PITCH[v]), v)
        # The last breath sinks, then the whole weight falls
        last = slowed(take("Bellow", v + 1, *BELLOWS[v], 1.5, 0.85 * PITCH[v]), 1.0, 0.45)
        x = put(cry, 2.9, 0) + 0.85 * put(chest(held(last, 0.4), v), 2.9, 0.8) + 1.8 * put(slam(v, 1.3), 2.9, 1.85) + 0.3 * put(snort(other, 0.6), 2.9, 2.2)
        return balance(x, 0.46, 0.14)
    if event == "Idle":
        x = 0.8 * put(snort(v, 0.6, 0.72), 2.6, 0.1) + 0.7 * put(bellow(other, 1.6, 0.66), 2.6, 0.7) + 0.5 * put(snort(v + 2, 0.5, 0.7), 2.6, 1.9)
        return balance(x, 0.48, 0.12)
    raise KeyError(event)


def body(x: np.ndarray, species: str, event: str, variation: int) -> np.ndarray:
    """Hooves keep their weight, a strike gets the horn hitting plus one short grunt."""
    out = unit(x)
    if event == "Strike":
        out = 0.8 * out + 1.6 * fit(slam(variation, 0.7), len(x)) + 0.7 * fit(grunt((variation + 1) % 4, 0.5), len(x))
    elif event == "Step":
        out = out + 0.9 * fit(slam(variation, 0.6), len(x))
    return balance(out, 0.46, 0.14)
