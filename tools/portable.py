"""Construit un ZIP Windows ou Linux natif. Le moteur, le tunnel et la voix sont déjà compilés."""
import argparse
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

root = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument("--linux", action="store_true")
parser.add_argument("--base", type=Path)
parser.add_argument("--output", type=Path)
args = parser.parse_args()
args.base = args.base or root / ("builds/v0328/linux" if args.linux else "builds/v0328/windows")
args.output = args.output or root / ("Il-Cono-del-Sol-0328-Linux.zip" if args.linux else "Il-Cono-del-Sol-0328.zip")
required = [".kasumi/catalogue.json", "Launcher" if args.linux else "Launcher.exe", "Licences/webrtc_native/LICENSE.webrtc-native", "Licences/CREDITS.md",
            "LIRE-MOI.txt", "POUVOIRS.txt", "TESTS.txt", "VOIX.txt",
            "voice_runtime/sol-voice/licences/tinyASR-Apache-2.0.txt",
            "voice_runtime/sol-voice/licences/Silero-VAD-MIT.txt", "voice_runtime/sol-voice/licences/tinyASR.md"]
if args.linux:
    required += ["Lancer.sh", "Il-Cono-del-Sol.x86_64", "Il-Cono-del-Sol.pck", "cloudflared",
                 "libwebrtc_native.linux.template_release.x86_64.so", "libeffekseer.x86_64.so",
                 "libterrain.linux.release.x86_64.so", "libvoxel.linux.template_release.x86_64.so",
                 "voice_runtime/sol-voice/sol-voice"]
    hashes = {
        "cloudflared": "758796d8fdea3c095a6899865e50a7a80b99d12d63a6e0e881ac14dcb1da51c2",
        "libwebrtc_native.linux.template_release.x86_64.so": "88c927c551592f526fdb13fab28536629fae026f8d738d7d83ce2cf2493db9e3",
        "voice_runtime/sol-voice/sol-voice": "28289e3c61ca89512d6729b1c2c9380606fa134d04476a7313db87ff05c5717c",
    }
    for name in ("Launcher", "Lancer.sh", "Il-Cono-del-Sol.x86_64", "cloudflared", "voice_runtime/sol-voice/sol-voice"):
        if not (args.base / name).stat().st_mode & 0o100:
            raise SystemExit(f"Composant sans droit d’exécution — {name}")
else:
    required += ["libwebrtc_native.windows.template_release.x86_64.dll", "libeffekseer.x86_64.dll",
                 "libterrain.windows.release.x86_64.dll", "libvoxel.windows.template_release.x86_64.dll",
                 "Il Cono del Sol.exe", "Il Cono del Sol.pck", "cloudflared.exe", "tunnel-watch.exe",
                 "voice_runtime/sol-voice/sol-voice.exe", "voice_runtime/sol-voice/sol-mic.exe"]
    hashes = {
        "cloudflared.exe": "6957105acaf646bd45a85f651057bde93738a7124dc41d6324f8abfe530a7264",
        "libwebrtc_native.windows.template_release.x86_64.dll": "3a8053d325a874493f596630b0f165f3a83e265c61d9fd87d82da6cb4c2a81fd",
    }
for name in required:
    path = args.base / name
    if not path.is_file() or path.is_symlink():
        raise SystemExit(f"Composant manquant — {name}")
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
        name = source.relative_to(args.base).as_posix()
        if name.startswith(".kasumi/") and name != ".kasumi/catalogue.json":
            continue
        item = ZipInfo(name, (2026, 12, 30, 0, 0, 0))
        item.create_system = 3
        mode = 0o755 if args.linux and source.stat().st_mode & 0o100 else 0o644
        item.external_attr = (0o100000 | mode) << 16
        archive.writestr(item, source.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=6)
print(args.output, args.output.stat().st_size)
