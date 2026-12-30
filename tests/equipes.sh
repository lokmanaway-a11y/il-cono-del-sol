#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
logs=$(mktemp -d)
echo "Journaux dans $logs"
export ICS_OBSERVED="$logs"
clients=()
for n in 0 1 2 3;do
 XDG_DATA_HOME="$logs/profil-$n" timeout 145 godot --headless --max-fps 60 --script res://tests/equipes.gd -- "$n" >"$logs/pair-$n" 2>&1 &
 clients+=("$!")
 if [ "$n" = 0 ];then sleep 1.4;fi
done
ok=0
for pid in "${clients[@]}";do wait "$pid" || ok=1;done
cat "$logs"/pair-*
if grep -qE 'SCRIPT ERROR:|^ERROR: [^0-9]' "$logs"/pair-*;then ok=1;fi
exit "$ok"
