"""Construit le ZIP Windows après compilation de tools/windows.nsi."""
from pathlib import Path
from zipfile import ZipFile, ZIP_STORED

root = Path(__file__).resolve().parents[2]
version = "036"
base = root / f"Il-Cono-del-Sol-{version}"
with ZipFile(base.with_suffix(".zip"), "w", compression=ZIP_STORED) as archive:
    archive.write(base.with_suffix(".exe"), "Il Cono del Sol.exe")
    archive.write(root / "builds" / f"v{version}" / "windows" / "LIRE-MOI.txt", "LIRE-MOI.txt")
