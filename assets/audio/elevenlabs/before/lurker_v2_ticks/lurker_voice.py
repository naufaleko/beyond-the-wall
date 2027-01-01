"""The sound of the Ruko Lurker: a blind machine that clicks to see and shrieks to hurt.

It shares the dry, close finish of the Hounds but none of their wolf recordings. The clicks are placed one by one, so their
pace can tell the player what it does: slow while it listens, faster and faster before it strikes, dying out in its death.
"""
import numpy as np

from alpha_howl import NOISE, held, level, metallic, overload, pipe, pitch_track, stretched, synthesizer
from fetch_and_measure import RATE
from hound_voice import balance, fit, unit, vocoder
from mix_layers import band

DRONE = 155.0
THROAT = 0.8
# start and end in s inside each raw take
SCREAMS = [(0.32, 3.30), (0.45, 3.00), (0.35, 2.40), (0.70, 4.30)]
HURTS = [(1.00, 2.30), (0.74, 1.75), (0.95, 1.55), (0.53, 1.35)]
DEATHS = [(0.85, 2.90), (0.82, 3.50), (0.31, 4.00), (0.50, 4.30)]
LISTENS = [(0.45, 3.60), (0.30, 4.20), (0.40, 3.90), (0.35, 3.10)]
BREATHS = [(1.20, 2.60), (1.20, 2.40), (0.50, 1.50), (1.05, 1.75)]
# Loudest single clicks of the click takes: take, second
CLICKS = [(1, 2.06), (2, 1.60), (3, 0.60), (4, 1.78)]
PITCH = (1.0, 0.93, 1.06, 0.97)
CACHE: dict[tuple, np.ndarray] = {}


def click(variation: int, pitch: float = 1.0) -> np.ndarray:
    """One hollow throat click with a short metal ring behind it, which makes it a sonar and not a tongue."""
    key = (variation, round(pitch, 3))
    if key not in CACHE:
        number, at = CLICKS[variation]
        x = fit(stretched(f"raw_LurkerClicks_{number}.mp3", at - 0.02, at + 0.07, 0.09, pitch), int(0.20 * RATE))
        t = np.arange(len(x)) / RATE
        ring = sum(np.sin(2 * np.pi * f * pitch * t) * np.exp(-t / d) for f, d in ((1180, 0.030), (2410, 0.022), (3950, 0.014)))
        ring *= np.clip((t - 0.018) / 0.002, 0, 1)
        x = x / np.abs(x).max() + 0.28 * ring
        CACHE[key] = pipe(overload(x, 1.8), THROAT, 0.55)
    return CACHE[key]


def train(seconds: float, times, levels, variation: int, pitches=None) -> np.ndarray:
    out = np.zeros(int(seconds * RATE))
    for i, (at, amount) in enumerate(zip(times, levels)):
        x = click(variation, 1.0 if pitches is None else float(pitches[i])) * amount
        start = int(at * RATE)
        x = x[: max(0, len(out) - start)]
        out[start : start + len(x)] += x
    return out / (np.abs(out).max() + 1e-9)


def faster(start: float, end: float, first_gap: float, last_gap: float) -> list[float]:
    times, t = [], start
    while t < end:
        times.append(t)
        t += first_gap * (last_gap / first_gap) ** ((t - start) / (end - start))
    return times


def shriek(name: str, cut: tuple[float, float], seconds: float, variation: int, size: float = 1.0, sink: bool = False,
           machine: float = 1.0) -> np.ndarray:
    """Raspy scream, doubled by a stepped synthesizer and a buzzing vocoder that both follow it."""
    pitch = PITCH[variation] * size
    raw = held(stretched(name, cut[0], cut[1], seconds, pitch), 0.25)
    raw /= level(raw, 0.05).max()
    follow = level(raw, 0.02)
    tone = pitch_track(raw, 1150 * pitch, 2400 * pitch) / 2
    buzz = DRONE * (1, 1.06, 0.94, 1.12)[variation]
    if sink:
        # The machine loses power: its voice sinks away from the animal
        tone = tone * 2 ** (-np.interp(np.linspace(0, 1, len(tone)), [0, 0.35, 1], [0, 0, 19]) / 12)
    voice = unit(synthesizer(raw, 2.0, tone)) + 0.8 * unit(vocoder(raw, buzz))
    voice = pipe(0.6 * voice + 0.6 * metallic(voice, 190 * pitch, 1.0), 0.7 * THROAT, 0.65)
    metal = pipe(overload(metallic(raw, 110 * pitch, 0.6), 2.4), THROAT + 0.1 * variation, 0.6)
    breath = band(NOISE.standard_normal(len(raw)), 2200, 8500) * follow
    out = 0.95 * unit(raw) + 0.55 * unit(overload(raw, 2.4)) + 0.55 * unit(metal) + 0.60 * machine * unit(voice) + 0.12 * unit(breath)
    return out * np.clip(follow / follow.max() / 0.02, 0, 1)


def release(x: np.ndarray, full: float, fall: float) -> np.ndarray:
    """Full level until `full` s, then a fall to a third in `fall` s, ending at zero: the takes are cut, throats are not."""
    t = np.arange(len(x)) / RATE
    return x * np.exp(-np.maximum(t - full, 0) / fall) * np.clip((t[-1] - t) / 0.08, 0, 1)


def put(x: np.ndarray, size: int, at: float) -> np.ndarray:
    out, i = np.zeros(size), int(at * RATE)
    x = x[: size - i]
    out[i : i + len(x)] = x
    return out


def servo(seconds: float, variation: int, pitch: float) -> np.ndarray:
    return unit(band(stretched(f"HoundMech_servo_{1 + variation % 2}.mp3", 0.1, 1.5, seconds, pitch), 900, 9000))


def build(species: str, event: str, variation: int) -> np.ndarray:
    v = variation
    if event == "Roar":
        seconds, at = 2.5, 0.32
        size = int(seconds * RATE)
        scream = put(shriek(f"raw_LurkerScream_{v + 1}.mp3", SCREAMS[v], seconds - at, v), size, at)
        clicks = train(seconds, (0.0, 0.13, 0.23, 0.30), (0.7, 0.85, 1.0, 1.0), v)
        return balance(unit(scream) + 4.0 * clicks + 0.12 * servo(seconds, v, 1.5), 0.05, 0.45)
    if event == "Attack":
        take = (v + 1) % 4
        x = shriek(f"raw_LurkerHurt_{take + 1}.mp3", HURTS[take], 1.0, v, 0.86)
        size = int(1.4 * RATE)
        x = release(x, 0.38, 0.28)
        return balance(unit(fit(x, size)) + 3.0 * train(1.4, (0.0, 0.07), (1.0, 0.8), v), 0.06, 0.42)
    if event == "Charge":
        # The clip crouches for 0.70 s, then leaves the ground
        seconds, leap = 1.7, 0.70
        size = int(seconds * RATE)
        times = faster(0.0, leap, 0.14, 0.035)
        clicks = train(seconds, times, np.linspace(0.45, 1.0, len(times)), v, np.linspace(0.9, 1.25, len(times)))
        take = (v + 2) % 4
        x = put(shriek(f"raw_LurkerScream_{take + 1}.mp3", (SCREAMS[take][0], SCREAMS[take][0] + 1.3), seconds - leap, v, 1.08), size, leap)
        return balance(unit(x) + 5.0 * clicks + 0.15 * servo(seconds, v, 1.7), 0.05, 0.45)
    if event == "Spit":
        # The sac fills for 0.85 s, then the scream leaves it
        seconds, leave = 2.05, 0.85
        size = int(seconds * RATE)
        start, end = BREATHS[v]
        air = held(stretched(f"raw_LurkerBreath_{v + 1}.mp3", start, end, leave, 0.9 * PITCH[v]), 0.4)
        t = np.linspace(0, 1, len(air))
        air = unit(pipe(air, THROAT * 1.6, 0.5)) * (0.25 + 0.75 * t ** 1.5) * np.clip((1 - t) / 0.05, 0, 1)
        scream = shriek(f"raw_LurkerScream_{v + 1}.mp3", SCREAMS[v], seconds - leave, v, 1.04, machine=1.35)
        rise = servo(leave, v, 1.9) * t ** 2
        return balance(unit(put(scream, size, leave)) + 0.55 * put(air, size, 0) + 0.16 * put(rise, size, 0), 0.06, 0.45)
    if event == "Sonar":
        # Clicks gather for 0.90 s, then one hard ping leaves with the wave
        seconds, leave = 1.75, 0.90
        size = int(seconds * RATE)
        times = faster(0.0, leave - 0.05, 0.17, 0.030)
        clicks = train(seconds, times, np.linspace(0.35, 0.8, len(times)), v, np.linspace(0.85, 1.2, len(times)))
        t = np.arange(size - int(leave * RATE)) / RATE
        base = (1480, 1380, 1560, 1430)[v]
        bend = base * (1 + 0.10 * np.exp(-t / 0.03))
        phase = 2 * np.pi * np.cumsum(bend) / RATE
        ping = (np.sin(phase) + 0.45 * np.sin(2.01 * phase) + 0.25 * np.sin(2.76 * phase)) * np.exp(-t / 0.17)
        ping = 0.75 * pipe(overload(ping, 1.5), THROAT, 0.5) + 1.2 * fit(click(v, 0.75), len(t))
        return balance(clicks + 0.9 * put(ping / np.abs(ping).max(), size, leave) + 0.02 * servo(seconds, v, 1.5), 0.05, 0.35)
    if event == "Hurt":
        start, end = HURTS[v]
        length = min(0.85, end - start)
        x = release(shriek(f"raw_LurkerHurt_{v + 1}.mp3", (start, start + length), length, v, 1.05), 0.22, 0.20)
        return balance(fit(x, int(0.95 * RATE)), 0.04, 0.42)
    if event == "Death":
        seconds = 2.9
        x = shriek(f"raw_LurkerDeath_{v + 1}.mp3", DEATHS[v], 2.5, v, 0.95, sink=True, machine=1.3)
        x = release(x, 0.95, 0.42)
        times = [1.15, 1.25, 1.38, 1.56, 1.80, 2.12, 2.55]
        clicks = train(seconds, times, np.linspace(1.0, 0.55, 7), v, np.linspace(1.0, 0.45, 7))
        return balance(unit(fit(x, int(seconds * RATE))) + 4.5 * clicks, 0.07, 0.36)
    if event == "Idle":
        seconds = 2.6
        start, end = LISTENS[v]
        rattle = held(stretched(f"raw_LurkerListen_{v + 1}.mp3", start, end, seconds, 1.06 * PITCH[v]), 0.4)
        rattle = band(rattle, 220, 9000)
        metal = pipe(overload(metallic(rattle, 120, 0.5), 2.0), THROAT * 1.3, 0.55)
        beats = [(0.15, 0.33, 1.15, 1.33, 2.05), (0.25, 0.95, 1.13, 1.95), (0.10, 0.80, 1.50, 1.66, 1.82), (0.30, 0.50, 1.40, 2.05)][v]
        t = np.arange(len(rattle)) / RATE
        # Breathes in and out, so the clicks stand in the quiet
        wave = 0.25 + 0.75 * np.sin(np.pi * np.clip((t - 0.35) / 1.5, 0, 1)) ** 2
        return balance((0.40 * unit(rattle) + 0.35 * unit(metal)) * wave + 7.0 * train(seconds, beats, [0.9] * len(beats), v), 0.08, 0.35)
    raise KeyError(event)


def body(x: np.ndarray, species: str, event: str, variation: int) -> np.ndarray:
    """Claws and hands: dry metal on flesh. A claw hit gets one short click of its throat, a step a small servo."""
    metal = pipe(overload(metallic(unit(x), 140 * PITCH[variation], 0.6), 1.7), THROAT, 0.55)
    follow = level(x, 0.02)
    out = unit(x) + 0.6 * unit(metal)
    if event == "Strike":
        out += 1.6 * train(len(x) / RATE, (0.0, 0.055), (0.8, 0.5), variation, (1.3, 1.15))[: len(x)]
    motor = fit(stretched(f"HoundMech_servo_{1 + variation % 2}.mp3", 0.3, 0.7, 0.35, 1.7), len(x))
    out += 0.15 * unit(band(motor, 1200, 9000)) * np.clip(follow / follow.max() * 3, 0, 1)
    return balance(out, 0.16, 0.30)
