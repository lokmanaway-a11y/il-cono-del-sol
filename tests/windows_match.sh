#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
logs=${ICS_CAPTURES:-$(mktemp -d)}
mkdir -p "$logs"
export ICS_CAPTURES="$logs"
echo "$logs"
export LP_NUM_THREADS=2
for role in host client; do
  x=0
  display=$DISPLAY
  if [[ $role == client ]]; then
    display=${ICS_GUEST_DISPLAY:-$DISPLAY}
    if [[ $display == "$DISPLAY" ]]; then x=812; fi
  fi
  DISPLAY="$display" XDG_DATA_HOME="$logs/$role-data" godot --rendering-method gl_compatibility --audio-driver Dummy --max-fps 16 --resolution 800x450 --position "$x,0" --script res://tests/match.gd -- "$role" >"$logs/$role.log" 2>&1 &
  if [[ $role == host ]]; then host_pid=$!; sleep 2.5; else guest_pid=$!; fi
done
ok=0
wait "$host_pid" || ok=1
wait "$guest_pid" || ok=1
cat "$logs/host.log" "$logs/client.log"
if grep -q 'ERROR:' "$logs/host.log" "$logs/client.log"; then ok=1; fi
exit "$ok"
