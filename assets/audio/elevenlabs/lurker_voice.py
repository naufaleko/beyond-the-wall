"""The sound of the Ruko Lurker: a blind thing with a crushed throat that croaks to see and shrieks to hurt.

It shares the dry, close finish of the Hounds but none of their wolf recordings. The croaks are whole performances, slowed
down and doubled from below. An earlier version placed single clean clicks on a beat, and that was a clock, not a horror.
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
BREATHS = [(1.20, 2.60), (1.20, 2.40), (0.50, 1.50), (1.05, 1.75)]
# Slow broken croaks, gasps that build up to their peak, one hard burst, and a moan
CROAKS = [(0.80, 3.20), (1.10, 3.40), (0.55, 3.10), (0.75, 3.40)]
GASPS = [(2.30, 3.70), (2.20, 3.50), (1.95, 3.15), (1.60, 2.98)]
BURSTS = [(0.80, 1.08), (0.55, 0.86), (0.10, 0.42), (0.70, 1.02)]
MOANS = [(2.60, 3.70), (1.20, 2.60), (1.70, 3.00), (3.10, 4.20)]
PITCH = (1.0, 0.93, 1.06, 0.97)


def deep(x: np.ndarray, rate: float, last: float | None = None) -> np.ndarray:
    """Plays slower, which makes the throat itself bigger and not only its tone lower. The speed may slide from rate to last."""
    last = rate if last is None else last
    at = np.cumsum(np.linspace(rate, last, int(len(x) * 2 / (rate + last))))
    return np.interp(at[at < len(x) - 1], np.arange(len(x)), x)


def throat(x: np.ndarray, variation: int) -> np.ndarray:
    """A croak gets a wet bite, a second throat an octave down, a chest that kicks on every pop, and a little metal."""
    x = x / level(x, 0.05).max()
    under = fit(deep(x, 0.5), len(x))
    follow = level(x, 0.008)
    t = np.arange(len(x)) / RATE
    kick = np.sin(2 * np.pi * 74 * PITCH[variation] * t) + 0.6 * np.sin(2 * np.pi * 111 * PITCH[variation] * t + 1.0)
    metal = pipe(overload(metallic(x, 61 * PITCH[variation], 0.5), 2.0), 2.3, 0.45)
    out = unit(x) + 0.55 * unit(overload(x, 2.6)) + 0.45 * unit(band(under, 90, 1400) * follow) + 0.35 * unit(metal)
    return out / 2 + 0.55 * unit(np.tanh(1.5 * kick) * follow)


def croak(variation: int, seconds: float, rate: float = 0.78) -> np.ndarray:
    start, end = CROAKS[variation]
    raw = stretched(f"raw_LurkerCroak_{variation + 1}.mp3", start, min(end, start + seconds * rate), min(end - start, seconds * rate), 1.0)
    return fit(throat(held(deep(raw, rate * PITCH[variation]), 0.25), variation), int(seconds * RATE))


def gasp(variation: int, seconds: float) -> np.ndarray:
    """Builds up and ends on its peak, so what follows it starts at the worst moment."""
    start, end = GASPS[variation]
    raw = stretched(f"raw_LurkerGasp_{variation + 1}.mp3", start, end, seconds * 0.84, 1.0)
    x = throat(held(fit(deep(raw, 0.84), int(seconds * RATE)), 0.45), variation)
    t = np.linspace(0, 1, len(x))
    return x * (0.35 + 0.65 * t) * np.clip((1 - t) / 0.03, 0, 1)


def burst(variation: int, seconds: float, rate: float = 0.75) -> np.ndarray:
    start, end = BURSTS[variation]
    raw = stretched(f"raw_LurkerCroak_{variation + 1}.mp3", start, end, end - start, 1.0)
    return fit(throat(deep(raw, rate), variation), int(seconds * RATE))


def moan(variation: int, seconds: float) -> np.ndarray:
    """Three voices a sour half step apart that all sink. The wave itself, and the opposite of a clean sonar tone."""
    start, end = MOANS[variation]
    out = np.zeros(int(seconds * RATE))
    for semis, amount in ((0.0, 1.0), (1.1, 0.8), (-5.9, 0.7)):
        raw = stretched(f"raw_LurkerMoan_{variation + 1}.mp3", start, end, seconds, 2 ** (semis / 12))
        sunk = deep(raw, 1.15, 0.62)
        out += amount * fit(sunk / level(sunk, 0.05).max(), len(out))
    t = np.arange(len(out)) / RATE
    drop = np.sin(2 * np.pi * np.cumsum(38 + 95 * np.exp(-t / 0.10)) / RATE) * np.exp(-t / 0.28)
    rough = pipe(overload(out * (1 + 0.5 * np.sin(2 * np.pi * 31 * t)), 2.6), THROAT * 2, 0.5)
    return (unit(out) + 0.9 * unit(rough)) * np.exp(-t / 0.45) + 2.2 * np.tanh(2 * drop)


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


def build(species: str, event: str, variation: int) -> np.ndarray:
    v = variation
    size = lambda seconds: int(seconds * RATE)
    if event == "Roar":
        seconds, at = 2.5, 0.36
        scream = put(shriek(f"raw_LurkerScream_{v + 1}.mp3", SCREAMS[v], seconds - at, v, 0.92), size(seconds), at)
        under = put(croak((v + 1) % 4, seconds - at), size(seconds), at)
        return balance(unit(scream) + 1.1 * burst(v, seconds) + 0.35 * unit(under), 0.14, 0.38)
    if event == "Attack":
        take = (v + 1) % 4
        x = release(shriek(f"raw_LurkerHurt_{take + 1}.mp3", HURTS[take], 1.0, v, 0.80), 0.38, 0.28)
        return balance(unit(fit(x, size(1.4))) + 0.9 * burst(v, 1.4), 0.15, 0.36)
    if event == "Charge":
        # The clip crouches for 0.70 s, then leaves the ground
        seconds, leap = 1.7, 0.70
        take = (v + 2) % 4
        x = put(shriek(f"raw_LurkerScream_{take + 1}.mp3", (SCREAMS[take][0], SCREAMS[take][0] + 1.3), seconds - leap, v, 0.97), size(seconds), leap)
        return balance(unit(x) + 1.3 * put(gasp(v, leap), size(seconds), 0), 0.15, 0.38)
    if event == "Spit":
        # The sac fills for 0.85 s, then the scream leaves it
        seconds, leave = 2.05, 0.85
        start, end = BREATHS[v]
        air = held(stretched(f"raw_LurkerBreath_{v + 1}.mp3", start, end, leave, 0.8 * PITCH[v]), 0.4)
        t = np.linspace(0, 1, len(air))
        air = unit(pipe(air, THROAT * 1.6, 0.5)) * (0.25 + 0.75 * t ** 1.5) * np.clip((1 - t) / 0.05, 0, 1)
        scream = shriek(f"raw_LurkerScream_{v + 1}.mp3", SCREAMS[v], seconds - leave, v, 1.0, machine=1.35)
        fill = 0.5 * air + 0.6 * gasp((v + 1) % 4, leave)[: len(air)]
        low = put(moan(v, seconds - leave), size(seconds), leave)
        return balance(unit(put(scream, size(seconds), leave)) + put(fill, size(seconds), 0) + 0.3 * unit(low), 0.14, 0.38)
    if event == "Sonar":
        # It chokes for 0.90 s, then the wave leaves as a moan
        seconds, leave = 1.95, 0.90
        return balance(put(gasp(v, leave), size(seconds), 0) + 0.85 * put(moan(v, seconds - leave), size(seconds), leave), 0.30, 0.18)
    if event == "Hurt":
        start, end = HURTS[v]
        length = min(0.85, end - start)
        x = release(shriek(f"raw_LurkerHurt_{v + 1}.mp3", (start, start + length), length, v, 0.92), 0.22, 0.20)
        return balance(fit(x, size(0.95)) + 0.5 * burst((v + 2) % 4, 0.95), 0.10, 0.36)
    if event == "Death":
        seconds, at = 2.9, 0.95
        x = release(shriek(f"raw_LurkerDeath_{v + 1}.mp3", DEATHS[v], 2.3, v, 0.85, sink=True, machine=1.3), 0.85, 0.35)
        # The last croak runs down like a tape without power
        start, end = CROAKS[v]
        raw = stretched(f"raw_LurkerCroak_{v + 1}.mp3", start, end, end - start, 1.0)
        last = throat(held(deep(raw, 0.95, 0.35), 0.5), v)
        last = release(fit(last, size(seconds - at)), 0.9, 0.7)
        return balance(unit(fit(x, size(seconds))) + 1.0 * put(last, size(seconds), at), 0.20, 0.25)
    if event == "Idle":
        seconds = 2.6
        start, end = MOANS[v]
        # A moan far down in the chest, under the gaps between the croaks
        air = held(stretched(f"raw_LurkerMoan_{v + 1}.mp3", start, end, seconds * 0.5, 1.0), 0.4)
        air = band(fit(deep(air, 0.5), size(seconds)), 70, 900)
        t = np.linspace(0, 1, len(air))
        return balance(unit(croak(v, seconds)) + 0.22 * unit(air) * np.sin(np.pi * t), 0.24, 0.20)
    raise KeyError(event)


def body(x: np.ndarray, species: str, event: str, variation: int) -> np.ndarray:
    """Claws and hands: dry metal on flesh. A claw hit gets one short burst of its throat, a step a small servo."""
    metal = pipe(overload(metallic(unit(x), 140 * PITCH[variation], 0.6), 1.7), THROAT, 0.55)
    follow = level(x, 0.02)
    out = unit(x) + 0.6 * unit(metal)
    if event == "Strike":
        out += 0.8 * fit(burst(variation, 0.4, 0.9), len(x))
    motor = fit(stretched(f"HoundMech_servo_{1 + variation % 2}.mp3", 0.3, 0.7, 0.35, 1.7), len(x))
    out += 0.15 * unit(band(motor, 1200, 9000)) * np.clip(follow / follow.max() * 3, 0, 1)
    return balance(out, 0.26 if event == "Strike" else 0.18, 0.28)
