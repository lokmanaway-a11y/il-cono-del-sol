#!/usr/bin/env python3
"""Build and stage the dependency-free Il Cono del Sol speech worker for Linux and Windows."""

import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parent
PLATFORMS = {
    "linux": (
        "x86_64-linux-gnu.2.17",
        "https://files.pythonhosted.org/packages/fc/ca/83398cfcd557360a3d7b2d732aee1c5f6999f68618d1645f38d53e14c9ff/vosk-0.3.45-py3-none-manylinux_2_12_x86_64.manylinux2010_x86_64.whl",
        "25e025093c4399d7278f543568ed8cc5460ac3a4bf48c23673ace1e25d26619f",
        ("libvosk.so",),
        ("-ldl",),
    ),
    "windows": (
        "x86_64-windows-gnu",
        "https://files.pythonhosted.org/packages/c0/4c/deb0861f7da9696f8a255f1731bb73e9412cca29c4b3888a3fcb2a930a59/vosk-0.3.45-py3-none-win_amd64.whl",
        "6994ddc68556c7e5730c3b6f6bad13320e3519b13ce3ed2aa25a86724e7c10ac",
        ("libvosk.dll", "libgcc_s_seh-1.dll", "libstdc++-6.dll", "libwinpthread-1.dll"),
        ("-municode", "-lws2_32"),
    ),
}


def stage(platform, output, zig):
    target, url, expected_digest, libraries, flags = PLATFORMS[platform]
    wheels = output / "wheels"
    wheels.mkdir(parents=True, exist_ok=True)
    wheel = wheels / url.rsplit("/", 1)[1]
    if not wheel.exists():
        temporary = wheel.with_suffix(".download")
        try:
            urllib.request.urlretrieve(url, temporary)
            if hashlib.sha256(temporary.read_bytes()).hexdigest() != expected_digest:
                raise ValueError(f"Empreinte SHA-256 incorrecte : {wheel.name}")
            temporary.replace(wheel)
        finally:
            temporary.unlink(missing_ok=True)
    if hashlib.sha256(wheel.read_bytes()).hexdigest() != expected_digest:
        raise ValueError(f"Empreinte SHA-256 incorrecte : {wheel.name}")
    application = output / platform / "dictum-voice"
    application.mkdir(parents=True, exist_ok=True)
    executable = application / ("dictum-voice.exe" if platform == "windows" else "dictum-voice")
    env = os.environ.copy()
    env.setdefault("ZIG_LOCAL_CACHE_DIR", str(output / "zig-cache"))
    env.setdefault("ZIG_GLOBAL_CACHE_DIR", str(output / "zig-global"))
    subprocess.run([
        zig, "cc", "-target", target, "-O2", "-g0", "-s", "-Wall", "-Wextra", "-Werror",
        str(ROOT / "dictum_voice.c"), *flags, "-o", str(executable),
    ], env=env, check=True)
    with zipfile.ZipFile(wheel) as archive:
        for library in libraries:
            (application / library).write_bytes(archive.read(f"vosk/{library}"))
    notices = application / "licences"
    notices.mkdir(exist_ok=True)
    filenames = ["Vosk.md", "Apache-2.0.txt"]
    if platform == "windows":
        filenames += ["Windows.md", "GPL-3.0.txt", "GCC-exception-3.1.txt", "Winpthreads.txt"]
    for name in filenames:
        shutil.copyfile(ROOT / "licences" / name, notices / name)
    print(executable)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--zig", default=shutil.which("zig") or "zig")
    parser.add_argument("--platform", choices=PLATFORMS, action="append")
    args = parser.parse_args()
    for platform in args.platform or PLATFORMS:
        stage(platform, args.output.resolve(), args.zig)


if __name__ == "__main__":
    main()
