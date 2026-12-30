#!/usr/bin/env python3
"""Build the offline tinyASR voice worker for Il Cono del Sol."""

import argparse
import gzip
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import urllib.request

ROOT = Path(__file__).resolve().parent
REVISION = "c2e03f26442ab2e4b9e14c3919a85eede2f86d84"
UPSTREAM_URL = f"https://raw.githubusercontent.com/dkaraush/tinyasr/{REVISION}"
# Git blob IDs and sizes at REVISION. Fetch only the source and French model.
UPSTREAM = {
    "Cargo.toml": (789, "23592e87e9ab4211b50490d267fc4fa648f87811"),
    "LICENSE": (11358, "d645695673349e3947e8e5ae42332d0ac3164cd7"),
    "README.md": (26774, "7d1f616fdeb6bdde7f38ab4b007a24ba4b36b201"),
    "models/fr-de.tzf.gz": (32274593, "12ade73014b8d33d2b7b12fa23b8e8fd5e9180e0"),
    "models/silero_vad.onnx.gz": (1936861, "a7c248644718ed29544de783889463a292995045"),
    "src/compat.rs": (4132, "6edbe2439ea19afc8a26198aed9edf8c0469f93d"),
    "src/context.rs": (23069, "b2074108a458ccb72cc081a052d439627b46e844"),
    "src/fbank.rs": (6842, "febdeb0d80c9489d33a816bfc0523607b5438e20"),
    "src/ffi.rs": (22087, "4d4f8ccce059ad3fd35fedaa4b094930252cb615"),
    "src/file.rs": (19786, "d76166887bea0dc462dc1fec28fe70b1820d5095"),
    "src/kernels.rs": (286732, "3d3684f215f753a8c4ac26c3e48bd6531633c454"),
    "src/lib.rs": (13293, "1928d3049158f03fb7bf11316b6bd689fd520e86"),
    "src/lid/ffi.rs": (12623, "10804f66b676f3252448dc6c2235b66fd9039ec5"),
    "src/lid/gemm.rs": (9801, "41661ef2802f53588dac1a25635dc020cdecfa0d"),
    "src/lid/mod.rs": (49462, "9b950bfff36681bcf38ba99db072c9ab967539eb"),
    "src/model.rs": (114293, "d9b258861e0ffac110e8292eb1102e96e2417216"),
    "src/no_std_runtime.rs": (2397, "5ff1bd27becf34e61c227847e67ee68bc4b36775"),
    "src/onnx.rs": (9121, "6835a91c979cbbdaa8c4d21573bd27d5ddd08d4f"),
    "src/par.rs": (21490, "d76c87d8bf20d4d2eba91fb5dd18155aaff2ded6"),
    "src/pool.rs": (4407, "919ac62a427ff66c772b49bfcdb0d8f0532cdf85"),
    "src/session.rs": (32793, "21ba6570779dc511cde440abbad5007941c735fe"),
    "src/text.rs": (15110, "6359e554c5b568146d430256ee97fc419bdcf20a"),
    "src/tinypar.rs": (45375, "d4dd3a7f6eaea9dea96283702713bf1239bc37ac"),
    "src/vad.rs": (5859, "2acc62ea2a3d7727bbe1dcefd0de54e8db82f739"),
    "src/zapformer.rs": (31631, "7a54c7270b1f40f0f43ee1199f187bddc9e7bab5"),
}
SILERO_LICENSE = (
    "https://raw.githubusercontent.com/snakers4/silero-vad/"
    "446da2ad95fc90d67a3b12e12ea3f5410b9b3ec4/LICENSE"
)
SILERO_BLOB = "0bf5e90cac691b999d4a35044f97167d7bbbf0b9"
MODEL_FILES = ("fr-de.tzf", "silero_vad.onnx")
TARGETS = {"linux": "x86_64-unknown-linux-gnu", "windows": "x86_64-pc-windows-gnu"}


def matches_blob(path, blob, size):
    if not path.is_file() or (size is not None and path.stat().st_size != size):
        return False
    digest = hashlib.sha1(f"blob {path.stat().st_size}\0".encode("ascii"))
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest() == blob


def fetch(path, url, blob, size=None):
    if matches_blob(path, blob, size):
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(".download")
    try:
        with urllib.request.urlopen(url, timeout=60) as source, temporary.open("wb") as target:
            shutil.copyfileobj(source, target)
        if not matches_blob(temporary, blob, size):
            raise ValueError(f"Fichier amont différent de la révision attendue : {path.name}")
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def prepare(cache):
    upstream = cache / "upstream"
    for name, (size, blob) in UPSTREAM.items():
        fetch(upstream / name, f"{UPSTREAM_URL}/{name}", blob, size)
    fetch(cache / "Silero-VAD-MIT.txt", SILERO_LICENSE, SILERO_BLOB)
    engine = cache / "tinyasr-engine"
    for name in UPSTREAM:
        if name.startswith("models/"):
            continue
        data = (upstream / name).read_bytes()
        if name == "src/lib.rs":
            data += b"\n" + (ROOT / "tinyasr" / "short_utterance.rs").read_bytes()
        write_changed(engine / name, data)
    wrapper = cache / "wrapper"
    for name in ("Cargo.toml", "src/lib.rs"):
        write_changed(wrapper / name, (ROOT / "tinyasr" / name).read_bytes())


def write_changed(path, data):
    if not path.is_file() or path.read_bytes() != data:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


def stage(platform, output, cache, cargo, zig, cc):
    target = TARGETS[platform]
    env = os.environ.copy()
    env.setdefault("ZIG_LOCAL_CACHE_DIR", str(cache / "zig-cache"))
    env.setdefault("ZIG_GLOBAL_CACHE_DIR", str(cache / "zig-global"))
    subprocess.run([
        cargo, "build", "--release", "--offline", "--jobs", "1",
        "--manifest-path", str(cache / "wrapper" / "Cargo.toml"), "--target", target,
        "--target-dir", str(cache / "target"),
    ], check=True, env=env)
    library = cache / "target" / target / "release" / "libsol_tinyasr.a"
    work = cache / "bin" / platform
    work.mkdir(parents=True, exist_ok=True)
    if platform == "windows":
        compiler = [zig, "cc", "-target", "x86_64-windows-gnu"]
        flags = [
            "-municode", "-lws2_32", "-lbcrypt", "-luserenv", "-lntdll", "-lpsapi",
            "-lapi-ms-win-core-synch-l1-2-0", "-lunwind",
        ]
        executable = work / "sol-voice.exe"
        subprocess.run([
            *compiler, "-O2", "-s", str(ROOT / "microphone.c"),
            "-municode", "-lws2_32", "-lwinmm", "-o", str(work / "sol-mic.exe"),
        ], env=env, check=True)
    else:
        compiler = [cc] if cc else [zig, "cc", "-target", "x86_64-linux-gnu.2.17"]
        flags = ["-ldl", "-lpthread", "-lm", "-lrt", "-lutil"]
        if not cc:
            flags.append("-lunwind")
        executable = work / "sol-voice"
    subprocess.run([
        *compiler, "-O2", "-s", "-Wall", "-Wextra", "-Werror",
        str(ROOT / "dictum_voice.c"), str(library), *flags, "-o", str(executable),
    ], env=env, check=True)

    runtime = output / platform / "voice_runtime"
    application = runtime / "sol-voice"
    application.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(executable, application / executable.name)
    (application / executable.name).chmod(0o755)
    if platform == "windows":
        shutil.copyfile(work / "sol-mic.exe", application / "sol-mic.exe")
    models = runtime / "tinyasr-fr"
    models.mkdir(exist_ok=True)
    for name in MODEL_FILES:
        with gzip.open(cache / "upstream" / "models" / f"{name}.gz", "rb") as source:
            with (models / name).open("wb") as target_file:
                shutil.copyfileobj(source, target_file)
    notices = application / "licences"
    notices.mkdir(exist_ok=True)
    shutil.copyfile(cache / "upstream" / "LICENSE", notices / "tinyASR-Apache-2.0.txt")
    shutil.copyfile(cache / "Silero-VAD-MIT.txt", notices / "Silero-VAD-MIT.txt")
    shutil.copyfile(ROOT / "licences" / "tinyASR.md", notices / "tinyASR.md")
    print(application / executable.name, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--zig", default=shutil.which("zig") or "zig")
    parser.add_argument("--cargo", default=shutil.which("cargo") or "cargo")
    parser.add_argument("--cc", help="use this Linux C compiler in place of Zig")
    parser.add_argument("--platform", choices=TARGETS, action="append")
    parser.add_argument("--archive-dir", type=Path, help="directory for downloads and build cache")
    parser.add_argument("--prepare-only", action="store_true", help="cache and verify sources and models")
    args = parser.parse_args()
    output = args.output.resolve()
    cache = args.archive_dir.resolve() if args.archive_dir else output / "archives"
    prepare(cache)
    if not args.prepare_only:
        for platform in args.platform or TARGETS:
            stage(platform, output, cache, args.cargo, args.zig, args.cc)


if __name__ == "__main__":
    main()
