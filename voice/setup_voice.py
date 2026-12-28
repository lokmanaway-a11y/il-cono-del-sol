"""Install Il Cono del Sol's French voice recognition runtime on the current platform."""

import argparse
import hashlib
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import venv
import zipfile

ROOT = Path(__file__).resolve().parent
MODEL = "vosk-model-small-fr-0.22"
MODEL_URL = f"https://alphacephei.com/vosk/models/{MODEL}.zip"
MODEL_SHA256 = "cabf6180e177eb9b3a9a9d43a437bd5e549f3a7d09525e5d69a3fed787be12ad"


def user_runtime():
    engine = "Godot"
    if sys.platform == "win32":
        data = Path(os.environ["APPDATA"])
    elif sys.platform == "darwin":
        data = Path.home() / "Library" / "Application Support"
    else:
        data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local" / "share")
        engine = "godot"
    return data / engine / "app_userdata" / "Il Cono del Sol" / "voice_runtime"


def prepare_model(runtime, supplied_archive):
    destination = runtime / MODEL
    if (destination / "am" / "final.mdl").is_file():
        return
    if destination.exists():
        raise ValueError(f"Dossier modèle incomplet. Déplacez le dossier {destination} avant de relancer.")
    with tempfile.TemporaryDirectory(prefix="dictum-model-", dir=runtime) as temporary:
        staging = Path(temporary)
        archive = supplied_archive
        if archive is None:
            archive = staging / f"{MODEL}.zip"
            print("Téléchargement du modèle français Vosk (41 Mo)…", flush=True)
            with urllib.request.urlopen(MODEL_URL, timeout=60) as source, archive.open("wb") as target:
                shutil.copyfileobj(source, target)
        with archive.open("rb") as source:
            if hashlib.file_digest(source, "sha256").hexdigest() != MODEL_SHA256:
                raise ValueError(f"Empreinte inattendue pour {archive}")
        with zipfile.ZipFile(archive) as source:
            source.extractall(staging)
        (staging / MODEL).rename(destination)


def copy_bundle_licenses(python, runtime):
    location = subprocess.check_output([
        str(python), "-c", "import sysconfig; print(sysconfig.get_path('purelib'))",
    ], text=True).strip()
    target = runtime / "licences-tierces"
    for package in Path(location).glob("*.dist-info"):
        for notice in [*package.glob("LICENSE*"), *package.glob("COPYING*"), *package.glob("licenses/**/*")]:
            if notice.is_file():
                destination = target / package.name / notice.relative_to(package)
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(notice, destination)
    python_locations = subprocess.check_output([
        str(python), "-c", "import sys; import sysconfig; print(sys.base_prefix); print(sysconfig.get_path('stdlib'))",
    ], text=True).splitlines()
    for directory in python_locations:
        notice = Path(directory) / "LICENSE.txt"
        if notice.is_file():
            target.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(notice, target / "CPython-LICENSE.txt")
            break
    if sys.platform.startswith("linux"):
        for name in ("libgcc-s1", "libstdc++6"):
            notice = Path("/usr/share/doc") / name / "copyright"
            if notice.is_file():
                target.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(notice, target / f"{name}-copyright.txt")


def install(args):
    if sys.version_info < (3, 11):
        raise ValueError("Python 3.11 ou ultérieur est requis. Python 3.12 a été testé.")
    runtime = (args.runtime or (user_runtime() if args.user else ROOT / ".runtime")).resolve()
    runtime.mkdir(parents=True, exist_ok=True)
    source = ROOT / "recognizer.py"
    script = runtime / source.name
    if source.resolve() != script.resolve():
        shutil.copyfile(source, script)
    for name in ("LICENCES.md", "LICENSE-APACHE-2.0.txt"):
        original = ROOT / name
        target = runtime / name
        if original.is_file() and original.resolve() != target.resolve():
            shutil.copyfile(original, target)
    environment = runtime / "venv"
    python = environment / ("Scripts/python.exe" if sys.platform == "win32" else "bin/python")
    if not python.is_file():
        venv.EnvBuilder(with_pip=True).create(environment)
    requirements = ["vosk==0.3.44" if sys.platform == "darwin" else "vosk==0.3.45"]
    if args.bundle:
        requirements.append("pyinstaller>=6.12,<7")
    pip = [str(python), "-m", "pip", "install", "--disable-pip-version-check"]
    if args.wheelhouse is not None:
        pip += ["--no-index", "--find-links", str(args.wheelhouse.resolve())]
    subprocess.run(pip + requirements, check=True)
    prepare_model(runtime, args.model_zip)
    subprocess.run([str(python), "-B", "-c", "import vosk; print('Vosk prêt')"], check=True)
    if args.bundle:
        with tempfile.TemporaryDirectory(prefix="dictum-bundle-", dir=runtime) as temporary:
            subprocess.run([
                str(python), "-m", "PyInstaller", "--noconfirm", "--onedir", "--name", "dictum-voice",
                "--specpath", temporary, "--workpath", str(Path(temporary) / "build"),
                "--distpath", str(runtime), "--collect-all", "vosk", str(script),
            ], check=True)
        copy_bundle_licenses(python, runtime)
        print(f"Pour distribuer le runtime, copiez dictum-voice/, {MODEL}/ et les licences.")
    print(f"Voix d’Il Cono del Sol installée dans {runtime}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    destination = parser.add_mutually_exclusive_group()
    destination.add_argument("--runtime", type=Path, help="dossier d’installation personnalisé")
    destination.add_argument("--user", action="store_true", help="installation pour le profil Il Cono del Sol")
    parser.add_argument("--model-zip", type=Path, help="archive officielle Vosk déjà disponible")
    parser.add_argument("--wheelhouse", type=Path, help="roues Python préchargées pour installation hors ligne")
    parser.add_argument("--bundle", action="store_true", help="construire un auxiliaire autonome pour la plateforme courante")
    try:
        install(parser.parse_args())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Installation voix interrompue : {error}\n")
