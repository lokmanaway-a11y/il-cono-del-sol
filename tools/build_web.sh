#!/usr/bin/env bash
# Export isolé pour éviter toute dépendance aux GDExtensions natives.
set -eu
cd "$(dirname "$0")/.."
dest=$(realpath -m "${1:-../builds/v037/web}")
mkdir -p "$dest"
root=$PWD
work=$(mktemp -d)
cp -R art main.gd* main.tscn net project.godot export_presets.cfg sim ui voice world "$work"
cd "$work"
godot --headless --import >import.log 2>&1 || { tail -60 import.log; exit 1; }
godot --headless --export-release Web "$dest/index.html" >export.log 2>&1 || { tail -60 export.log; exit 1; }
grep -E 'ERROR|WARNING' import.log export.log|head -14
ls -lh "$dest"
echo "$work"
cd "$root"
python3 tools/web/prepare.py "$dest" "$dest/../windows/web"
