"""Construit un ZIP Windows natif. Le moteur, le tunnel et la voix sont déjà compilés."""
import argparse
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument("--base", type=Path, default=root / "builds/v0311/windows")
parser.add_argument("--output", type=Path, default=root / "Il-Cono-del-Sol-0311.zip")
parser.add_argument("--light", action="store_true", help="Récupération du modèle vocal au premier usage")
args = parser.parse_args()
required = ["Il Cono del Sol.exe", "Il Cono del Sol.pck", "cloudflared.exe", "tunnel-watch.exe",
            "voice_runtime/sol-voice/sol-voice.exe", "voice_runtime/sol-voice/sol-mic.exe"]
for name in required:
    if not (args.base / name).is_file():
        raise SystemExit(f"Composant manquant — {name}")
hashes = {"cloudflared.exe":"6957105acaf646bd45a85f651057bde93738a7124dc41d6324f8abfe530a7264"}
if not args.light:
    hashes["voice_runtime/kroko-fr/encoder.onnx"]="e02facae1daf6f1f13da67ea3ace7c722516d0868d1768d78c0580bc22cc0c5b"
for name, digest in hashes.items():
    if sha256((args.base / name).read_bytes()).hexdigest() != digest:
        raise SystemExit(f"Empreinte invalide — {name}")
with ZipFile(args.output, "w", compression=ZIP_DEFLATED, compresslevel=6) as archive:
    for source in sorted(args.base.rglob("*")):
        if not source.is_file() or source.is_symlink() or source.suffix == ".log":
            continue
        if args.light and source.name == "encoder.onnx":
            continue
        archive.write(source, source.relative_to(args.base))
print(args.output, args.output.stat().st_size)
