"""Recognize individual DICTUM commands over a private loopback UDP socket."""

import argparse
import json
from pathlib import Path
import socket
import time
import unicodedata

WORDS = (
    "Effacement", "Paralysie", "Répulsion", "Permutation", "Retour", "Gravité",
    "Inversion", "Ancrage", "Silence", "Ricochet", "Duplication", "Compression",
    "Rupture spatiale", "Singularité", "Boucle temporelle",
)
RATE = 16000
MAX_PCM = RATE * 2 * 4
MIN_CONFIDENCE = 0.60


def normalized(text):
    unfolded = unicodedata.normalize("NFKD", text.casefold())
    return " ".join("".join(c for c in unfolded if not unicodedata.combining(c)).split())


KEYS = {normalized(word): index for index, word in enumerate(WORDS)}
GRAMMAR = json.dumps([word.lower() for word in WORDS] + ["[unk]"], ensure_ascii=False)


class CommandRecognizer:
    def __init__(self, path):
        from vosk import KaldiRecognizer, Model, SetLogLevel

        SetLogLevel(-1)
        self.model = Model(str(path))
        self.recognizer = KaldiRecognizer(self.model, RATE, GRAMMAR)
        self.recognizer.SetWords(True)
        self.segments = []

    def reset(self):
        self.recognizer.Reset()
        self.segments.clear()

    def feed(self, pcm):
        if self.recognizer.AcceptWaveform(pcm):
            self.segments.append(json.loads(self.recognizer.Result()))

    def finish(self):
        self.segments.append(json.loads(self.recognizer.FinalResult()))
        text = " ".join(segment.get("text", "") for segment in self.segments)
        spell = KEYS.get(normalized(text))
        if spell is None:
            return None
        confidences = [
            float(word["conf"])
            for segment in self.segments
            for word in segment.get("result", ())
        ]
        confidence = min(confidences, default=0.0)
        if confidence < MIN_CONFIDENCE:
            return None
        return spell, confidence


def run(model, owner_port):
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as channel:
        channel.bind(("127.0.0.1", 0))
        channel.connect(("127.0.0.1", owner_port))
        channel.settimeout(1.0)

        def reply(kind, **fields):
            wire = json.dumps({"kind": kind, "protocol": 1, **fields}, ensure_ascii=False)
            channel.send(wire.encode("utf-8"))

        try:
            engine = CommandRecognizer(model)
        except Exception as error:
            print(f"DICTUM Vosk: {error}", flush=True)
            reply("error")
            return
        reply("ready")

        utterance = -1
        pcm_size = 0
        last_packet = time.monotonic()
        while time.monotonic() - last_packet < 10:
            try:
                request = channel.recv(2048)
            except TimeoutError:
                continue
            except ConnectionRefusedError:
                return
            if request == b"X":
                return
            if request == b"P":
                last_packet = time.monotonic()
                reply("pong")
                continue
            if len(request) < 5:
                continue
            command = request[0:1]
            serial = int.from_bytes(request[1:5], "little")
            audio = request[5:]
            if command == b"A" and 0 < len(audio) <= 1280 and len(audio) % 2 == 0:
                last_packet = time.monotonic()
                if serial != utterance:
                    engine.reset()
                    utterance = serial
                    pcm_size = 0
                pcm_size += len(audio)
                if pcm_size <= MAX_PCM:
                    engine.feed(audio)
            elif command == b"E" and not audio and serial == utterance:
                last_packet = time.monotonic()
                result = engine.finish() if 0 < pcm_size <= MAX_PCM else None
                utterance = -1
                pcm_size = 0
                if result is None:
                    reply("rejected", utterance=serial)
                else:
                    spell, confidence = result
                    reply("command", utterance=serial, spell=spell, confidence=confidence)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", type=Path, required=True)
    parser.add_argument("--owner-port", type=int, required=True)
    args = parser.parse_args()
    run(args.model, args.owner_port)
