#!/usr/bin/env python3
"""Build and stage the offline Il Cono del Sol voice runtime."""

import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import urllib.request

ROOT = Path(__file__).resolve().parent
SHERPA_VERSION = "2.0.4"
SHERPA_URL = "https://github.com/k2-fsa/sherpa-onnx"
ORT_VERSION = "1.28.2"
MODEL = "sherpa-onnx-streaming-zipformer-fr-kroko-2025-08-06"
MODEL_FILES = ("encoder.onnx", "decoder.onnx", "joiner.onnx", "tokens.txt", "README.md")
PLATFORMS = {
    "linux": (
        "linux-x64-shared-no-tts-lib",
        "dcf27991f0c4becbc631087df6bb7459ebd9a87cbf7d92d5fbd4c77a7ba61293",
        ("libsherpa-onnx-c-api.so", "libonnxruntime.so"),
    ),
    "windows": (
        "win-x64-shared-MT-Release-no-tts-lib",
        "cb82aa455d4058ab68b64ba0db79f35aabc407c93b679608116555ea1b6a18ae",
        ("sherpa-onnx-c-api.dll", "onnxruntime.dll", "onnxruntime_providers_shared.dll"),
    ),
}


def verified_file(cache, name, url, expected_digest):
    path = cache / name
    if not path.exists():
        temporary = path.with_suffix(".download")
        try:
            urllib.request.urlretrieve(url, temporary)
            check_digest(temporary, expected_digest)
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)
    check_digest(path, expected_digest)
    return path


def check_digest(path, expected):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != expected:
        raise ValueError(f"Empreinte SHA-256 incorrecte pour {path.name}")


def extract_files(archive_path, source, destination, names):
    destination.mkdir(parents=True, exist_ok=True)
    pending = {f"{source}/{name}": name for name in names}
    with tarfile.open(archive_path, "r|bz2") as archive:
        for member in archive:
            if member.isfile() and member.name in pending:
                with archive.extractfile(member) as contents, (destination / pending.pop(member.name)).open("wb") as target:
                    shutil.copyfileobj(contents, target)
                if not pending:
                    return
    raise ValueError(f"Fichiers manquants dans {archive_path.name} : {', '.join(pending)}")


def stage(platform, output, cache, header, model, notices, zig, cc):
    tag, digest, libraries = PLATFORMS[platform]
    package = f"sherpa-onnx-v{SHERPA_VERSION}-{tag}"
    archive = verified_file(cache, f"{package}.tar.bz2",
                            f"{SHERPA_URL}/releases/download/v{SHERPA_VERSION}/{package}.tar.bz2", digest)
    runtime = output / platform / "voice_runtime"
    application = runtime / "sol-voice"
    extract_files(archive, f"{package}/lib", application, libraries)
    extract_files(model, MODEL, runtime / "kroko-fr", MODEL_FILES)

    env = os.environ.copy()
    env.setdefault("ZIG_LOCAL_CACHE_DIR", str(output / "zig-cache"))
    env.setdefault("ZIG_GLOBAL_CACHE_DIR", str(output / "zig-global"))
    if platform == "windows":
        compiler = [zig, "cc", "-target", "x86_64-windows-gnu"]
        flags = ["-municode", "-lws2_32"]
        executable = application / "sol-voice.exe"
        subprocess.run([*compiler, "-O2", "-s", str(ROOT / "microphone.c"), *flags, "-lwinmm", "-o", str(application / "sol-mic.exe")], env=env, check=True)
    else:
        compiler = [cc] if cc else [zig, "cc", "-target", "x86_64-linux-gnu.2.17"]
        flags = ["-ldl"]
        executable = application / "sol-voice"
    subprocess.run([
        *compiler, "-O2", "-g0", "-s", "-Wall", "-Wextra", "-Werror",
        "-I", str(header.parent), str(ROOT / "dictum_voice.c"), *flags, "-o", str(executable),
    ], env=env, check=True)

    licence_dir = application / "licences"
    licence_dir.mkdir(exist_ok=True)
    for name in ("Apache-2.0.txt", "ONNX-Runtime-MIT.txt", "Kroko.md", "Kroko-model-card.md"):
        shutil.copyfile(ROOT / "licences" / name, licence_dir / name)
    shutil.copyfile(notices, licence_dir / "ONNX-Runtime-ThirdPartyNotices.txt")
    print(executable)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--zig", default=shutil.which("zig") or "zig")
    parser.add_argument("--cc", help="use this Linux C compiler in place of Zig")
    parser.add_argument("--platform", choices=PLATFORMS, action="append")
    parser.add_argument("--archive-dir", type=Path, help="directory for cached upstream files")
    args = parser.parse_args()
    output = args.output.resolve()
    cache = args.archive_dir.resolve() if args.archive_dir else output / "archives"
    cache.mkdir(parents=True, exist_ok=True)
    header = verified_file(
        cache, "c-api.h",
        f"https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/v{SHERPA_VERSION}/sherpa-onnx/c-api/c-api.h",
        "584fab7e0a2e5efc2655fcf181f5949bf2fb506fbec0994c042cdf57b3ed277b",
    )
    model = verified_file(
        cache, f"{MODEL}.tar.bz2", f"{SHERPA_URL}/releases/download/asr-models/{MODEL}.tar.bz2",
        "e6ffd3dc43725cd6c8137b05c739f15607d0df946b9b90eb141e10059efca024",
    )
    notices = verified_file(
        cache, "ONNX-Runtime-ThirdPartyNotices.txt",
        f"https://raw.githubusercontent.com/microsoft/onnxruntime/v{ORT_VERSION}/ThirdPartyNotices.txt",
        "0e07b95f3a8d6230037707c5c4a2b554d12c4cb67369669ac255635528ffcee2",
    )
    for platform in args.platform or PLATFORMS:
        stage(platform, output, cache, header, model, notices, args.zig, args.cc)


if __name__ == "__main__":
    main()
