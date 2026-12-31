#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out=${1:?répertoire de sortie absolu}
mkdir -p "$out"
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp embleme.png "$stage/"
cp ui/{ui.gd,ui.tscn,project.godot,export_presets.cfg} ../../art/{cover.png,OpenSans-Bold.ttf,OpenSans-ExtraBoldItalic.ttf} "$stage/"
godot --headless --single-threaded-scene --path "$stage" --import 2>&1 | tee "$out/godot.log"
if grep -qE "^(SCRIPT ERROR|ERROR):" "$out/godot.log"; then exit 1;fi
godot --headless --single-threaded-scene --path "$stage" --export-pack Linux "$PWD/display.pck" 2>&1 | tee "$out/godot.log"
if grep -qE "^(SCRIPT ERROR|ERROR):" "$out/godot.log"; then exit 1;fi
export CGO_ENABLED=0 GOARCH=amd64
GOOS=linux go build -buildvcs=false -trimpath -ldflags '-s -w' -o "$out/Launcher" .
go run github.com/akavel/rsrc@v0.10.2 -ico eclipse.ico -arch amd64 -o resource_windows_amd64.syso
GOOS=windows go build -buildvcs=false -trimpath -ldflags '-s -w -H=windowsgui' -o "$out/Launcher.exe" .
