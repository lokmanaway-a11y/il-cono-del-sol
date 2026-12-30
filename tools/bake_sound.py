#!/usr/bin/env python3
"""Build the original spatial effects from oscillators and filtered noise."""

import io
import subprocess
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile


RATE = 44_100
OUTPUT = Path(__file__).resolve().parents[1] / "art" / "audio"
RNG = np.random.default_rng(31418)


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def noise(t, low, high):
    band = signal.butter(2, [low, high], btype="bandpass", fs=RATE, output="sos")
    filtered = signal.sosfilt(band, RNG.standard_normal(t.size))
    return filtered / np.std(filtered)


def onset(t, attack, decay):
    positive = np.maximum(0.0, t)
    return (1.0 - np.exp(-positive / attack)) * np.exp(-positive / decay)


def oscillate(frequency):
    return np.sin(np.cumsum(frequency) * (2 * np.pi / RATE))


def downward(t, high, low, sweep):
    return oscillate(low + (high - low) * np.exp(-t / sweep))


def ring():
    t = time(0.32)
    result = np.zeros_like(t)
    modes = [(1930, .28, .088), (3087, .27, .066), (4780, .15, .043), (6910, .074, .021), (9060, .038, .013)]
    for delay, weight in [(0, 1.0), (.012, .53)]:
        strike = t - delay
        result += weight * .18 * noise(t, 2900, 11000) * onset(strike, .0003, .0045)
        for hz, gain, decay in modes:
            result += weight * gain * np.cos(2 * np.pi * hz * strike) * onset(strike, .0005, decay)
    return result


def wake():
    t = time(0.91)
    drive = .67 + .20 * np.sin(2 * np.pi * 13.7 * t) + .13 * np.sin(2 * np.pi * 18.9 * t + 0.6)
    frequency = 54 + 53 * np.exp(-((t - .34) / .31) ** 2) + 3.8 * np.sin(2 * np.pi * 8.3 * t)
    phase = np.cumsum(frequency) * (2 * np.pi / RATE)
    throat = np.tanh(2.6 * (np.sin(phase) + .46 * np.sin(2 * phase + .6)))
    formant = .30 * noise(t, 205, 385) + .19 * noise(t, 510, 870) + .097 * noise(t, 1160, 1640)
    harmonics = .28 * throat + .17 * downward(t, 62, 33, .25) + .11 * np.sin(3 * phase)
    air = .14 * noise(t, 1190, 5200) * onset(t - .02, .09, .19)
    body = (harmonics + formant * drive) * np.exp(-((t - .37) / .28) ** 2) * np.minimum(1, t / .055)
    return body + air


def claw():
    t = time(.175)
    scrape = np.zeros_like(t)
    for delay, high, gain in [(0.007, 2540, .42), (.019, 4340, .62), (.031, 6200, .46), (.047, 7800, .28)]:
        grit = noise(t, high * .40, high)
        scrape += gain * grit * onset(t - delay, .0045, .020)
    rip = noise(t, 185, 1250) * onset(t - .018, .008, .040)
    air = noise(t, 3900, 10200) * onset(t - .035, .012, .024)
    return scrape + .32 * rip + .13 * air


def impact():
    t = time(.34)
    sub = downward(t, 93, 36, .053) * onset(t, .0031, .099)
    ribs = noise(t, 102, 620) * onset(t - .003, .0028, .048)
    crack = noise(t, 900, 5900) * onset(t, .0005, .011)
    debris = noise(t, 330, 2600) * onset(t - .013, .0071, .051)
    tail = downward(t, 59, 39, .16) * onset(t - .06, .015, .062)
    return .67 * sub + .236 * ribs + .27 * crack + .116 * debris + .11 * tail


def fist():
    t = time(.23)
    slap = noise(t, 1150, 7800) * onset(t, .0005, .008)
    skin = noise(t, 230, 1770) * onset(t - .002, .0011, .019)
    chest = downward(t, 148, 51, .027) * onset(t - .003, .0014, .041)
    fabric = noise(t, 440, 2470) * onset(t - .012, .006, .045)
    return .27 * slap + .46 * skin + .55 * chest + .085 * fabric


def spell():
    t = time(.27)
    pop = noise(t, 660, 7600) * onset(t, .0007, .012)
    body = downward(t, 330, 102, .058) * onset(t, .0014, .056)
    sparks = np.zeros_like(t)
    for delay, frequency in [(.008, 1310), (.022, 1675), (.041, 1900), (.067, 1870), (.084, 2450)]:
        local = t - delay
        sparks += downward(t, frequency * 1.35, frequency, .031) * onset(local, .0008, .031)
    tail = noise(t, 1240, 5200) * onset(t - .016, .018, .044)
    return .32 * pop + .42 * body + .080 * sparks + .14 * tail


def push():
    t = time(.26)
    wind = np.zeros_like(t)
    for delay, low, gain in [(0, 130, .25), (.015, 260, .29), (.030, 650, .37), (.046, 1050, .21)]:
        wind += gain * noise(t, low, low * 4.0) * onset(t - delay, .014, .038)
    cloth = noise(t, 2700, 8900) * onset(t - .039, .017, .045)
    pulse = downward(t, 177, 68, .055) * onset(t, .014, .063)
    return wind + .12 * cloth + .30 * pulse


def encode(name, samples, peak_db):
    edge = round(0.011 * RATE)
    samples[:40] *= np.linspace(0.0, 1.0, 40)
    samples[-edge:] *= np.linspace(1.0, 0.0, edge) ** 2
    samples = np.tanh(samples * 1.3)
    samples *= 10 ** (peak_db / 20) / np.max(np.abs(samples))
    wav = io.BytesIO()
    wavfile.write(wav, RATE, np.round(samples * 32767).astype(np.int16))
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "wav", "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "6", str(OUTPUT / f"{name}.ogg")],
        input=wav.getvalue(),
        check=True,
    )


def main():
    for name, effect, peak_db in [
        ("rika_bague", ring, -4.5),
        ("rika_eveil", wake, -4.0),
        ("rika_griffe", claw, -5.0),
        ("rika_impact", impact, -3.2),
        ("poing_charge", fist, -3.4),
        ("sort_impact", spell, -4.0),
        ("parkour_propulsion", push, -5.5),
    ]:
        encode(name, effect(), peak_db)


if __name__ == "__main__":
    main()
