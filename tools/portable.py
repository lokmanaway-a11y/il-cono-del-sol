"""Crée un ZIP portable avec le binaire Godot natif et les ressources du serveur Web."""
import sys
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED

root = Path(__file__).resolve().parents[2]
version = "037"
base = root / "builds" / f"v{version}" / "windows"
full = "--full" in sys.argv
path = root / ("Il-Cono-del-Sol-" + version + ("-complet" if full else "") + ".zip")
with ZipFile(path, "w", compression=ZIP_DEFLATED, compresslevel=6) as archive:
    for source in sorted(base.rglob("*")):
        if not source.is_file() or source.name == "portal-linux":
            continue
        if not full and source.name == "encoder.onnx":
            continue
        archive.write(source, source.relative_to(base), compress_type=ZIP_STORED if source.suffix == ".gz" else ZIP_DEFLATED)
print(path, path.stat().st_size)
