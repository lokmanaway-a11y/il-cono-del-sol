"""Exercise the local Vosk engine against real PCM synthesized by eSpeak NG."""

import argparse
from array import array
import io
import math
from pathlib import Path
import random
import statistics
import subprocess
import sys
import time
import wave

from recognizer import CommandRecognizer, RATE, WORDS


def synthesize(espeak, language, speed, text):
    data = subprocess.check_output([espeak, "--stdout", "-v", language, "-s", str(speed), text])
    with wave.open(io.BytesIO(data), "rb") as source:
        samples = array("h", source.readframes(source.getnframes()))
        if sys.byteorder != "little":
            samples.byteswap()
        ratio = source.getframerate() / RATE
    converted = []
    for i in range(int((len(samples) - 1) / ratio)):
        position = i * ratio
        left = int(position)
        position -= left
        converted.append(round(samples[left] * (1 - position) + samples[left + 1] * position))
    active = [i for i, sample in enumerate(converted) if abs(sample) > 160]
    if not active:
        raise ValueError(f"Enregistrement sans signal : {text}")
    lead = RATE * 180 // 1000
    tail = RATE * 480 // 1000
    signal = converted[max(0, active[0] - 160):active[-1] + 161]
    return [0] * lead + signal + [0] * tail, lead + len(signal)


def noisy(samples, end, snr, seed):
    rng = random.Random(seed)
    active = samples[RATE * 180 // 1000:end]
    rms = math.sqrt(sum(x * x for x in active) / len(active))
    amplitude = rms * 10 ** (-snr / 20) / math.sqrt(0.7**2 + (0.7 / math.sqrt(2))**2)
    return [max(-32768, min(32767, round(x + amplitude * (
        0.7 * rng.gauss(0, 1) + 0.7 * math.sin(2 * math.pi * 140 * i / RATE)
    )))) for i, x in enumerate(samples)]


def pcm_bytes(samples):
    data = array("h", samples)
    if sys.byteorder != "little":
        data.byteswap()
    return data.tobytes()


def recognition(engine, samples):
    engine.reset()
    start = time.perf_counter()
    pcm = pcm_bytes(samples)
    for offset in range(0, len(pcm), 1280):
        engine.feed(pcm[offset:offset + 1280])
    result = engine.finish()
    elapsed = (time.perf_counter() - start) * 1000
    return (result[0] if result is not None else -1), elapsed


def label(index):
    return WORDS[index] if index >= 0 else "rejet"


def run(args):
    engine = CommandRecognizer(args.model)
    variants = [
        ("france", "fr-fr", 158, 0),
        ("belgique", "fr-be", 165, 0),
        ("suisse", "fr-ch", 150, 0),
        ("timbre_f", "fr-fr+f3", 177, 0),
        ("bruit_12db", "fr-fr", 158, 12),
    ]
    failures = 0
    for condition, language, speed, snr in variants:
        durations = []
        errors = []
        ends = []
        if args.wavs is not None:
            (args.wavs / condition).mkdir(parents=True, exist_ok=True)
        for index, word in enumerate(WORDS):
            samples, voice_end = synthesize(args.espeak, language, speed, word)
            if snr:
                samples = noisy(samples, voice_end, snr, 101 + index)
            actual, elapsed = recognition(engine, samples)
            durations.append(elapsed)
            ends.append(str(voice_end))
            if args.wavs is not None:
                with wave.open(str(args.wavs / condition / f"{index}.wav"), "wb") as target:
                    target.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
                    target.writeframes(pcm_bytes(samples))
            if actual != index:
                errors.append(f"{word} → {label(actual)}")
        if args.wavs is not None:
            (args.wavs / condition / "ends.txt").write_text("\n".join(ends) + "\n")
        print(f"{condition} : {len(WORDS) - len(errors)}/{len(WORDS)}, calcul médian "
              f"{statistics.median(durations):.1f} ms, max {max(durations):.1f} ms")
        if errors:
            print("  " + ", ".join(errors))
        if condition == "france":
            failures += len(errors)
    negatives = ["bonjour", "les arbres sont verts", "tu m’entends", "pas maintenant",
                 "je voudrais du café", "reviens par ici", "gravité retour", "retour retour",
                 "aujourd’hui il pleut", "croissant", "retourne à gauche"]
    false_positives = []
    for word in negatives:
        samples, _ = synthesize(args.espeak, "fr-fr", 158, word)
        actual, _ = recognition(engine, samples)
        if actual >= 0:
            false_positives.append(f"{word} → {label(actual)}")
    source_noise = random.Random(31)
    plain_noise = [round(source_noise.gauss(0, 900)) for _ in range(RATE)]
    for word, samples in [("silence", [0] * RATE), ("bruit seul", plain_noise)]:
        actual, _ = recognition(engine, samples)
        if actual >= 0:
            false_positives.append(f"{word} → {label(actual)}")
    print(f"Rejets : {len(negatives) + 2 - len(false_positives)}/{len(negatives) + 2}")
    if false_positives:
        print("  " + ", ".join(false_positives))
    return int(failures > 0 or bool(false_positives))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", type=Path, required=True)
    parser.add_argument("--espeak", default="espeak-ng")
    parser.add_argument("--wavs", type=Path, help="écrire aussi les WAV de test pour Godot")
    raise SystemExit(run(parser.parse_args()))
