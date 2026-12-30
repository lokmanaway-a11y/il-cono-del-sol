#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
logs=$(mktemp -d)
export ICS_TEST_INVITATION="$logs/link"
export XDG_DATA_HOME="$logs/data"
echo "Dossier de test $logs"
godot --headless --max-fps 30 --script tests/cloudflare_direct.gd -- host >"$logs/host" 2>&1 &
host=$!
for i in {1..1550}; do
    if ! kill -0 "$host" 2>/dev/null; then cat "$logs/host";exit 1;fi
    if [[ -s "$ICS_TEST_INVITATION" ]]; then break;fi
    sleep 1
done
ok=0
if [[ -s "$ICS_TEST_INVITATION" ]]; then
    godot --headless --max-fps 30 --script tests/cloudflare_direct.gd -- guest > "$logs/guest" 2>&1 || ok=1
    cat "$logs/guest"
else
    ok=1
fi
wait "$host" || ok=1
cat "$logs/host"
exit "$ok"
