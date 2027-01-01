"""Howl of the Alpha Hound: a close, dry wolf howl doubled by a voice synthesizer, both through an overloaded metal throat.

No reverb and no glitches. A far away howl is a smooth tone without highs, so closeness comes from overtones, breath and
a level that holds to the end. The bass is only tones one and two octaves under the howl: the wide low growl of the first
version made it a bull.
"""
import os
import subprocess

import numpy as np

from fetch_and_measure import RATE, RAW
from mix_layers import band, metallic

SECONDS = 3.2
NOISE = np.random.default_rng(11)
# wolf take, its start and end in s, pitch; robot take, its start in s, pitch; second throat in semitones; ring in Hz; drive
VARIATIONS = [
    dict(wolf=(1, 0.78, 6.1, 1.00), robot=(2, 0.45, 1.00), throat=-1.0, ring=83, drive=2.8),
    dict(wolf=(2, 0.72, 5.4, 0.96), robot=(4, 0.10, 0.94), throat=0.8, ring=67, drive=3.4),
    dict(wolf=(3, 0.88, 5.2, 1.12), robot=(1, 0.40, 1.22), throat=-1.2, ring=97, drive=3.0),
    dict(wolf=(4, 0.52, 6.6, 1.30), robot=(3, 0.25, 1.08), throat=1.3, ring=74, drive=3.6),
]


def level(x: np.ndarray, seconds: float) -> np.ndarray:
    n = int(seconds * RATE)
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, mode="same") + 1e-9)


def stretched(name: str, start: float, end: float, seconds: float, pitch: float) -> np.ndarray:
    """A full howl lasts about 5 s. Rubber Band shortens it without raising the voice."""
    chain = f"atrim={start}:{end},asetpts=PTS-STARTPTS,rubberband=tempo={(end - start) / seconds:.5f}:pitch={pitch:.5f}:formant=preserved"
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(RAW, name), "-af", chain, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).astype(np.float64)[: int(seconds * RATE)]
    x = np.pad(x, (0, int(seconds * RATE) - len(x)))
    return x / level(x, 0.05).max()


def held(x: np.ndarray, amount: float = 0.6) -> np.ndarray:
    """Even level until the end. A howl that fades slowly sounds like it moves away."""
    e = level(x, 0.12)
    return x / (e / e.max() + 0.06) ** amount


def overload(x: np.ndarray, drive: float) -> np.ndarray:
    """Uneven clipping: a symmetric one gives a near pure tone only odd overtones and a hollow, clarinet-like sound."""
    y = np.tanh(drive * x + 0.55) - np.tanh(0.55)
    return band(y, 120, 20000)


def pipe(x: np.ndarray, ms: float, feedback: float) -> np.ndarray:
    """Resonance of a metal throat, far too short to be heard as an echo."""
    freqs = np.fft.rfftfreq(2 * len(x), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x, 2 * len(x)) / (1 - feedback * np.exp(-2j * np.pi * freqs * ms / 1000)))[: len(x)]


def pitch_track(x: np.ndarray, lowest: float = 280, highest: float = 850) -> np.ndarray:
    """Main pitch of the howl in Hz for every sample."""
    y, hop, size = band(x, 0.93 * lowest, 1.06 * highest), RATE // 100, 2048
    y = np.pad(y, (size // 2, size))
    low, high = int(RATE / highest), int(RATE / lowest)
    found = []
    for i in range(0, len(x), hop):
        w = y[i : i + size] * np.hanning(size)
        c = np.fft.irfft(np.abs(np.fft.rfft(w, 2 * size)) ** 2)[low:high]
        found.append(RATE / (low + int(np.argmax(c))))
    found = np.pad(found, 7, mode="edge")
    smooth = np.median(np.lib.stride_tricks.sliding_window_view(found, 15), axis=1)
    return np.interp(np.arange(len(x)), np.arange(len(smooth)) * hop, smooth)


def synthesizer(x: np.ndarray, step: float, tone: np.ndarray) -> np.ndarray:
    """Buzzing voice on the pitch of the howl. It moves in fixed steps, where an animal glides: that is what sounds like a machine."""
    stepped = 2 ** (np.round(np.log2(tone / 440) * 12 / step) * step / 12) * 440
    n = RATE // 125
    stepped = np.convolve(np.pad(stepped, n, mode="edge"), np.ones(n) / n, mode="same")[n:-n]
    out = np.zeros(len(x))
    for detune in (0.994, 1.0, 1.007):
        phase = 2 * np.pi * np.cumsum(stepped * detune) / RATE
        # Falling harmonics up to 9 kHz, summed one by one so none folds back as noise
        for k in range(1, 15):
            out += np.sin(k * phase) / k ** 0.75 * (k * stepped < 9000)
    return out * level(x, 0.03)


def bass(x: np.ndarray, tone: np.ndarray) -> np.ndarray:
    """Chest of a big animal, on the pitch of the howl so it reads as weight and not as a second voice."""
    phase = 2 * np.pi * np.cumsum(tone) / RATE
    # Light clipping adds overtones, so phone speakers still hint at it
    low = np.tanh(1.3 * (np.sin(phase / 2) + 0.8 * np.sin(phase / 4)))
    return band(low, 60, 420) * level(x, 0.06)


def build(variation: int, size: float = 1.0, seconds: float = SECONDS, weight: float = 0.42) -> np.ndarray:
    """size is the pitch of the animal: above 1 is a smaller one. weight is the share of bass."""
    v = VARIATIONS[variation]
    take, start, end, pitch = v["wolf"]
    pitch *= size
    name = f"raw_AlphaHowlClose_{take}.mp3"
    t = np.arange(int(seconds * RATE)) / RATE
    wolf = held(stretched(name, start, end, seconds, pitch))
    wolf /= level(wolf, 0.05).max()
    throat = held(stretched(name, start, end, seconds, pitch * 2 ** (v["throat"] / 12)))
    throat /= level(throat, 0.05).max()
    number, r_start, r_pitch = v["robot"]
    robot = band(stretched(f"raw_AlphaHowlRobot_{number}.mp3", r_start, 4.4, seconds, r_pitch * size), 500, 9000)

    # A rough throat flutters around 30 times a second
    growl = 1 + 0.20 * np.sin(2 * np.pi * (29 + 3 * variation) * t + 2 * np.sin(2 * np.pi * 3.1 * t))
    hot = overload((wolf + 0.35 * throat) * growl, v["drive"])
    machine = pipe(overload(metallic(wolf, v["ring"], 0.6), v["drive"]), 1.3 + 0.2 * variation, 0.6)
    tone = pitch_track(wolf, 280 * size, 850 * size)
    voice = synthesizer(wolf, 1.5, tone)
    voice = pipe(0.6 * voice + 0.7 * metallic(voice, 2.0 * v["ring"], 1.0), 0.9 + 0.15 * variation, 0.7)
    servo = stretched(f"HoundMech_servo_{1 + variation % 2}.mp3", 0.1, 1.5, seconds, 1.15 + 0.08 * variation)
    servo = band(servo, 900, 9000)
    follow = level(wolf, 0.02)
    breath = band(NOISE.standard_normal(len(t)), 1800, 8500) * follow * growl
    unit = lambda x: x / np.sqrt(np.mean(x ** 2))
    out = (0.62 * unit(hot) + 0.55 * unit(wolf) + 0.70 * unit(machine) + 0.85 * unit(voice)
           + 0.25 * unit(robot) + 0.22 * unit(servo) + 0.16 * unit(breath))
    # Presence range, where the ear judges distance
    out = out + 0.9 * band(out, 1800, 5000)
    out = band(out, 250, 11000)
    return out + weight * np.sqrt(np.mean(out ** 2)) * unit(bass(wolf, tone))
