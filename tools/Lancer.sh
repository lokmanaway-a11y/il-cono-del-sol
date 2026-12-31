#!/bin/sh
set -eu
cd -- "$(dirname -- "$0")"
for program in ./Launcher ./Il-Cono-del-Sol.x86_64 ./cloudflared ./voice_runtime/sol-voice/sol-voice; do
    if [ ! -x "$program" ]; then chmod u+x "$program"; fi
done
if [ "$#" -gt 0 ]; then exec ./Il-Cono-del-Sol.x86_64 "$@"; fi
exec ./Launcher
