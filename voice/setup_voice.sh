#!/bin/sh
set -eu
voice_directory=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "${DICTUM_PYTHON:-python3}" "$voice_directory/setup_voice.py" "$@"
