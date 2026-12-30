"""Construit un ZIP Windows natif. Le moteur, le tunnel et la voix sont déjà compilés."""
import argparse
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument("--base", type=Path, default=root / "builds/v0317/windows")
parser.add_argument("--output", type=Path, default=root / "Il-Cono-del-Sol-0317.zip")
args = parser.parse_args()
required = ["libwebrtc_native.windows.template_release.x86_64.dll", "Licences/webrtc_native/LICENSE.webrtc-native",
            "Il Cono del Sol.exe", "Il Cono del Sol.pck", "cloudflared.exe", "tunnel-watch.exe",
            "voice_runtime/sol-voice/sol-voice.exe", "voice_runtime/sol-voice/sol-mic.exe",
            "voice_runtime/sol-voice/licences/tinyASR-Apache-2.0.txt",
            "voice_runtime/sol-voice/licences/Silero-VAD-MIT.txt", "voice_runtime/sol-voice/licences/tinyASR.md"]
for name in required:
    if not (args.base / name).is_file():
        raise SystemExit(f"Composant manquant — {name}")
hashes = {"cloudflared.exe":"6957105acaf646bd45a85f651057bde93738a7124dc41d6324f8abfe530a7264"}
hashes["libwebrtc_native.windows.template_release.x86_64.dll"]="3a8053d325a874493f596630b0f165f3a83e265c61d9fd87d82da6cb4c2a81fd"
hashes["voice_runtime/tinyasr-fr/fr-de.tzf"]="18d414e8063fc51930fde88790432d1072043f8a23962c494371471d3cdbb4dc"
hashes["voice_runtime/tinyasr-fr/silero_vad.onnx"]="f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31"
if (args.base/"voice_runtime/kroko-fr").exists():
    raise SystemExit("Choisissez un répertoire propre, un autre modèle de voix est présent.")
for name, digest in hashes.items():
    if sha256((args.base / name).read_bytes()).hexdigest() != digest:
        raise SystemExit(f"Empreinte invalide — {name}")
with ZipFile(args.output, "w", compression=ZIP_DEFLATED, compresslevel=6) as archive:
    for source in sorted(args.base.rglob("*")):
        if not source.is_file() or source.is_symlink() or source.suffix == ".log":
            continue
        archive.write(source, source.relative_to(args.base))
print(args.output, args.output.stat().st_size)
