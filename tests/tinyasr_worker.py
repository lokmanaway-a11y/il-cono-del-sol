#!/usr/bin/env python3
"""Exercise the staged tinyASR worker directly over the game's loopback protocol."""

import argparse
import json
import os
from pathlib import Path
import socket
import struct
import subprocess
import time
import wave


def receive(owner, worker, kind):
    deadline = time.monotonic() + 40
    while time.monotonic() < deadline:
        if worker.poll() is not None:
            raise RuntimeError(f"voice worker exited ({worker.returncode})")
        try:
            data, address = owner.recvfrom(1024)
        except TimeoutError:
            continue
        message = json.loads(data)
        if message.get("protocol") != 2 or message.get("kind") == "error":
            raise RuntimeError(f"invalid worker response: {message}")
        if message.get("kind") == kind:
            return message, address
    raise TimeoutError(f"missing {kind} response from voice worker")


def transcribe(owner, worker, sample, utterance):
    with wave.open(str(sample), "rb") as recording:
        if (recording.getnchannels(), recording.getsampwidth(), recording.getframerate()) != (1, 2, 16000):
            raise ValueError(f"expected mono PCM signed 16-bit at 16 kHz: {sample}")
        pcm = recording.readframes(recording.getnframes())
    if not pcm or len(pcm) > 16000 * 2 * 4:
        raise ValueError(f"expected between zero and four seconds of audio: {sample}")
    serial = struct.pack("<I", utterance)
    for offset in range(0, len(pcm), 1280):
        owner.send(b"A" + serial + pcm[offset:offset + 1280])
    start = time.monotonic()
    owner.send(b"E" + serial)
    result, _ = receive(owner, worker, "transcript")
    if result["utterance"] != utterance:
        raise RuntimeError(f"unexpected utterance ID: {result}")
    return result["text"], round((time.monotonic() - start) * 1000)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runtime", type=Path)
    parser.add_argument("--wine", help="Wine launcher for the Windows worker on Linux")
    parser.add_argument("--expect", metavar=("WAV", "TEXT"), nargs=2, action="append", required=True)
    args = parser.parse_args()
    root = args.runtime.resolve()
    models = root / "tinyasr-fr"
    executable = "sol-voice.exe" if args.wine or os.name == "nt" else "sol-voice"
    worker = root / "sol-voice" / executable
    command = [str(worker), "--model", str(models)]
    if args.wine:
        command = [args.wine, str(worker), "--model", "Z:" + str(models).replace("/", "\\")]

    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as owner:
        owner.bind(("127.0.0.1", 0))
        owner.settimeout(0.5)
        process = subprocess.Popen([*command, "--owner-port", str(owner.getsockname()[1])])
        ready = False
        try:
            _, address = receive(owner, process, "ready")
            owner.connect(address)
            ready = True
            owner.send(b"P")
            receive(owner, process, "pong")
            failures = 0
            for utterance, (wav, expected) in enumerate(args.expect):
                text, latency = transcribe(owner, process, wav, utterance)
                print(f"{Path(wav).name} → « {text} » ({latency} ms)", flush=True)
                failures += text.strip().rstrip(".!?").casefold() != expected.casefold()
            return int(failures > 0)
        finally:
            if ready:
                owner.send(b"X")
            else:
                process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


if __name__ == "__main__":
    raise SystemExit(main())
