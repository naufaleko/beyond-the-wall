"""Build sounds that one prompt cannot carry from several ElevenLabs layers."""
import json
import os
import wave

import numpy as np

from fetch_and_measure import HERE, RATE, RAW, decode, measure

# The game stops both sounds after about 2.1 s
LENGTH = 2.1


def layer(name: str, speed: float = 1.0, start: float = 0.0) -> np.ndarray:
    """Loudest 50 ms at level 1. A lower speed also lowers the pitch, which makes the source sound bigger."""
    x = decode(os.path.join(RAW, name + ".mp3"))[int(start * RATE):]
    x = np.interp(np.arange(0, len(x) - 1, speed), np.arange(len(x)), x)
    n = RATE // 20
    return x / np.sqrt(np.convolve(x ** 2, np.ones(n) / n, mode="same").max())


def band(x: np.ndarray, low: float, high: float) -> np.ndarray:
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    gain = 1 / np.sqrt(1 + (f / high) ** 4)
    if low:
        gain = gain * (f / low) ** 2 / np.sqrt(1 + (f / low) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


def mix(parts) -> np.ndarray:
    out = np.zeros(int(LENGTH * RATE))
    for x, level, at in parts:
        i = int(at * RATE)
        x = x[: len(out) - i]
        out[i : i + len(x)] += level * x
    return out


def thump(high: float, low: float, decay: float) -> np.ndarray:
    """Falling tone: weight that small speakers can still play, unlike the sub layer."""
    t = np.arange(int(0.9 * RATE)) / RATE
    freq = low + (high - low) * np.exp(-t / 0.05)
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.exp(-t / decay) * np.clip(t / 0.002, 0, 1) * 1.4


def finish(x: np.ndarray, drive: float, fade: float) -> np.ndarray:
    n = int(fade * RATE)
    x = np.tanh(drive * x / np.abs(x).max())
    x[-n:] *= np.linspace(1, 0, n) ** 1.5
    return 0.9 * x / np.abs(x).max()


def weight(x: np.ndarray) -> np.ndarray:
    """Room for the 60 to 250 Hz range that is heard as mass, by cutting what most speakers cannot play."""
    x = band(x, 45, 20000)
    return x + 0.8 * band(x, 90, 240)


def metallic(x: np.ndarray, freq: float, amount: float) -> np.ndarray:
    """Ring modulation gives a throat the hard, machine-made edge."""
    t = np.arange(len(x)) / RATE
    return (1 - amount) * x + amount * x * np.sin(2 * np.pi * freq * t)


def swell(x: np.ndarray) -> np.ndarray:
    t = np.arange(len(x)) / RATE
    return x * np.interp(t, [0, 0.35, 0.6, 1.4, LENGTH], [0.45, 0.7, 1.0, 0.9, 0.2])


def build() -> dict[str, np.ndarray]:
    sub = np.tanh(2.5 * layer("Slam_sub_1", 1.0, 0.14))
    return {
        "BehemothGroundSlam_3": finish(weight(mix([
            (layer("Slam_concrete_1", 0.80, 0.27), 1.0, 0),
            (band(layer("Slam_steel_1", 0.60, 0.52), 0, 1800), 0.55, 0.01),
            (thump(190, 72, 0.24), 0.8, 0), (sub, 0.22, 0.03)])), 2.6, 0.5),
        "BehemothGroundSlam_4": finish(weight(mix([
            (layer("Slam_concrete_2", 0.66, 0.43), 1.0, 0),
            (band(layer("Slam_steel_2", 0.50, 0.57), 0, 1400), 0.8, 0.02),
            (thump(160, 62, 0.34), 0.9, 0), (sub, 0.3, 0.05),
            (layer("Slam_concrete_1", 0.55, 0.45), 0.25, 0.35)])), 3.2, 0.6),
        "BehemothGroundSlam_5": finish(weight(mix([
            (layer("Slam_concrete_3", 0.72, 0.43), 1.0, 0),
            (band(layer("Slam_steel_3", 0.55, 0.46), 0, 1600), 0.7, 0.01),
            (thump(175, 66, 0.28), 0.9, 0), (sub, 0.25, 0.03)])), 2.9, 0.5),
        "BehemothGroundSlam_6": finish(weight(mix([
            (layer("Slam_concrete_1", 0.70, 0.27), 0.9, 0),
            (band(layer("Slam_steel_2", 0.62, 0.57), 0, 1800), 0.75, 0.01),
            (thump(200, 68, 0.30), 0.9, 0), (sub, 0.25, 0.04),
            (layer("Slam_concrete_3", 0.60, 0.43), 0.3, 0.28)])), 3.0, 0.5),
        "HoundAggro_3": finish(swell(mix([
            (metallic(layer("HoundMech_roar_1", 0.88, 0.02), 62, 0.45), 1.0, 0.05),
            (band(layer("HoundMech_servo_2", 1.0, 0.85), 300, 9000), 0.45, 0)])), 2.0, 0.35),
        "HoundAggro_4": finish(swell(mix([
            (metallic(layer("HoundMech_roar_2", 0.80, 0.01), 38, 0.35), 1.0, 0.04),
            (band(layer("HoundMech_roar_2", 0.50, 0.01), 0, 900), 0.6, 0.04),
            (band(layer("HoundMech_servo_1", 1.0, 0.10), 400, 10000), 0.5, 0)])), 2.4, 0.35),
        "HoundAggro_5": finish(swell(mix([
            (metallic(layer("HoundMech_roar_3", 0.84, 0.02), 48, 0.4), 1.0, 0.04),
            (band(layer("HoundMech_roar_3", 0.55, 0.02), 0, 900), 0.5, 0.04),
            (band(layer("HoundMech_servo_2", 0.9, 0.85), 300, 9000), 0.45, 0)])), 2.2, 0.35),
        "HoundAggro_6": finish(swell(mix([
            (metallic(layer("HoundMech_roar_4", 0.78, 0.02), 70, 0.4), 1.0, 0.05),
            (band(layer("HoundMech_roar_1", 0.50, 0.02), 0, 900), 0.5, 0.05),
            (band(layer("HoundMech_servo_1", 0.9, 0.10), 400, 10000), 0.5, 0)])), 2.3, 0.35),
    }


def heartbeat() -> np.ndarray:
    """Exactly 1.6 beats a second: SwordAudioClient drives the screen pulse from TimePosition at that rate."""
    beat = int(0.625 * RATE)
    src = decode(os.path.join(RAW, "HeartbeatLoop_1.mp3"))
    peaks = [0.67, 1.76, 2.97, 4.09, 5.19, 6.26, 7.45]
    out = np.zeros(beat * 16)
    for i in range(16):
        hit = src[int((peaks[i % 7] - 0.05) * RATE) : int((peaks[i % 7] + 0.22) * RATE)].astype(np.float64)
        hit = hit / np.abs(hit).max() * np.hanning(2 * len(hit))[: len(hit)] ** 0.2
        hit[-2000:] *= np.linspace(1, 0, 2000)
        second = np.interp(np.arange(0, len(hit) - 1, 1.18), np.arange(len(hit)), hit)
        # Peaks sit at phase 0.08 and 0.28 of each beat, like the curve in GetHeartbeatThrob
        for part, level, peak, lead in ((hit, 1.0, 0.05, 0.05), (second, 0.6, 0.175, 0.05 / 1.18)):
            at = i * beat + int((peak - lead) * RATE)
            np.add.at(out, np.arange(at, at + len(part)) % len(out), level * part)
    # Overtones keep the beat audible on phone speakers
    return 0.9 * np.tanh(2.5 * out / np.abs(out).max())


def long_loop(key: str, level_db: float) -> np.ndarray:
    """Both takes joined with one second crossfades at each end, so the hub bed repeats half as often."""
    a, b = (decode(os.path.join(RAW, f"{key}_{n}.mp3")).astype(np.float64) for n in (1, 2))
    a, b = (x * 10 ** (level_db / 20) / np.sqrt(np.mean(x ** 2)) for x in (a, b))
    f = RATE
    up, down = np.sqrt(np.linspace(0, 1, f)), np.sqrt(np.linspace(1, 0, f))
    return np.concatenate([b[-f:] * down + a[:f] * up, a[f:-f], a[-f:] * down + b[:f] * up, b[f:-f]])


if __name__ == "__main__":
    path = os.path.join(HERE, "takes.json")
    with open(path, encoding="utf-8") as fh:
        takes = json.load(fh)
    for name, x in {**build(), "HeartbeatLoop_3": heartbeat(),
                    "HubCampfire_3": long_loop("HubCampfire", -27), "HubWind_3": long_loop("HubWind", -27)}.items():
        file = os.path.join(RAW, name + ".wav")
        with wave.open(file, "wb") as out:
            out.setparams((1, 2, RATE, 0, "NONE", ""))
            out.writeframes((x * 32767).astype("<i2").tobytes())
        takes["mix:" + name] = {"key": name.rsplit("_", 1)[0], "file": name + ".wav", **measure(file)}
        S, q = np.abs(np.fft.rfft(x)) ** 2, np.fft.rfftfreq(len(x), 1 / RATE)
        edges = [0, 60, 120, 250, 1000, 4000, 22050]
        print(name, [round(100 * float(S[(q >= a) & (q < b)].sum() / S.sum())) for a, b in zip(edges, edges[1:])],
              [round(float(np.sqrt(np.mean(c ** 2))), 2) for c in np.array_split(x, 10)], takes["mix:" + name])
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(takes, fh, indent=2)
