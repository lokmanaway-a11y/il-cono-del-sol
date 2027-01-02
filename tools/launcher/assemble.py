"""Pack the launcher and build both portable ZIPs from a verified base release."""
import argparse
import base64
import gzip
import json
import struct
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
BASE = {
    "Windows": "00d3f089b1b19a4d7ccadba529e0b702aacddf79ab772c871daa3f4896f57671",
    "Linux": "0561147cbdc3e4197fff1d473433e015191183e0e446a4add35e239b617c3a88",
}
DOCS = {"LIRE-MOI.txt": "README.md", "POUVOIRS.txt": "sim/README.md",
        "Licences/Fuji.txt": "world/Fuji-Credits.txt",
        "Licences/Arbres.txt": "world/arbres/CREDITS.txt",
        **{"Licences/Kasumi-V3/" + f: "art/raiden/credits_v3/" + f for f in ("LICENCE.txt", "Quaternius.txt", "Modifications.md")},
        "Licences/LICENCE.txt": "art/raiden/LICENCE.txt",
        "Licences/Ivoire.txt": "art/raiden/Ivoire.txt",
        "Licences/BRUITAGES.txt": "art/audio/BRUITAGES.txt"}
EXECUTABLE = {"Launcher", "Lancer.sh", "Il-Cono-del-Sol.x86_64", "cloudflared",
              "voice_runtime/sol-voice/sol-voice"}


def write(z, name, data, linux):
    item = ZipInfo(name, (2026, 12, 30, 0, 0, 0))
    item.create_system = 3
    item.external_attr = (0o100755 if linux and name in EXECUTABLE else 0o100644) << 16
    z.writestr(item, data, compress_type=ZIP_DEFLATED, compresslevel=6)


def check(data, expected):
    if sha256(data).hexdigest() != expected:
        raise ValueError(f"Empreinte invalide, attendu {expected}")


def assemble(folder, assets, binaries):
    m = json.loads(base64.b64decode(json.loads((assets / "stable.json").read_bytes())["Body"]))
    for a in [m["Full"]] + [d["File"] for d in m["Deltas"].values()]:
        check((assets / a["Name"]).read_bytes(), a["Hash"])
    raw = gzip.decompress((assets / m["Full"]["Name"]).read_bytes())
    if raw[:8] != struct.pack("<II", 0xffffffff, m["Size"]):
        raise ValueError("Format du pack intégral")
    pck = raw[8:]
    check(pck, m["Target"])
    for platform, expected in BASE.items():
        linux = platform == "Linux"
        suffix = "-Linux.zip" if linux else ".zip"
        name = "Il-Cono-del-Sol.pck" if linux else "Il Cono del Sol.pck"
        launcher = "Launcher" if linux else "Launcher.exe"
        base = folder / ("Il-Cono-del-Sol-0320" + suffix)
        small = assets / f"Launcher-{platform}.zip"
        out = folder / ("Il-Cono-del-Sol-" + m["Version"].replace(".", "") + suffix)
        check(base.read_bytes(), expected)
        if binaries:
            with ZipFile(small, "w") as addon:
                for dest, src in DOCS.items():
                    write(addon, dest, (ROOT / src).read_bytes(), linux)
                if linux:
                    write(addon, "Lancer.sh", (ROOT / "tools/Lancer.sh").read_bytes(), True)
                write(addon, launcher, (binaries / launcher).read_bytes(), linux)
        # A PCK update preserves the installed voice runtime. Distribute the
        # matching native recognizer separately and in both fresh installs.
        worker = "voice_runtime/sol-voice/sol-voice" + ("" if linux else ".exe")
        with ZipFile(assets / f"Voix-{platform}.zip") as voice:
            if voice.namelist() != [worker]:
                raise ValueError("Contenu du correctif vocal inattendu")
            recognizer = voice.read(worker)
        with ZipFile(base) as old, ZipFile(small) as addon, ZipFile(out, "w") as game:
            if worker not in old.namelist():
                raise ValueError("Programme vocal absent du jeu de base")
            if set(addon.namelist()) != set(DOCS) | {launcher} | ({"Lancer.sh"} if linux else set()):
                raise ValueError("Fichiers du launcher inattendus")
            if name not in old.namelist():
                raise ValueError("Pack du jeu absent")
            # The unchanged launcher embeds the original catalogue. Also ship
            # this release's signed catalogue for a first start without internet.
            write(game, ".kasumi/catalogue.json", (assets / "stable.json").read_bytes(), linux)
            for file in sorted(set(old.namelist()) | set(addon.namelist())):
                source = addon if file in addon.namelist() else old
                contents = pck if file == name else recognizer if file == worker else source.read(file)
                write(game, file, contents, linux)
        print(out, out.stat().st_size, small, small.stat().st_size, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    parser.add_argument("assets", type=Path)
    parser.add_argument("--binaries", type=Path)
    args = parser.parse_args()
    assemble(args.folder, args.assets, args.binaries)
