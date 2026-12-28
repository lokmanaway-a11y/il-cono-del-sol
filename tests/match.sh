#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
logs=$(mktemp -d)
export XDG_DATA_HOME="$logs"/profiles
echo "Journaux dans $logs"
for role in host client; do
  godot --headless --max-fps 90 --script res://tests/match.gd -- "$role" >"$logs/$role" 2>&1 &
  if [[ $role == host ]]; then host_pid=$!; sleep .65; else guest_pid=$!; fi
done
ok=0
wait "$host_pid" || ok=1
wait "$guest_pid" || ok=1
cat "$logs/host" "$logs/client"
if grep -q 'ERROR:' "$logs/host" "$logs/client"; then ok=1; fi
exit "$ok"
