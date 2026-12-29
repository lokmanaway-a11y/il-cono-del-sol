#!/usr/bin/env bash
set -euo pipefail

project=$(cd -- "$(dirname -- "$0")/.." && pwd)
port=${DICTUM_TEST_PORT:-43842}
logs=$(mktemp -d)
pids=()
cleanup() {
    if ((${#pids[@]} > 0)); then
        kill "${pids[@]}" 2>/dev/null || true
    fi
    rm -rf -- "$logs"
}
trap cleanup EXIT

start() {
    "${GODOT:-godot}" --headless --max-fps 60 --path "$project" --script res://net/test_session.gd -- "$1" "$port" >"$logs/$1.log" 2>&1 &
    pids+=("$!")
}

mode=${1:-session}
if [[ "$mode" == capacity ]]; then
    start capacity
    for seat in {1..7}; do
        start "seat$seat"
    done
    marker=FULL
    host_log=capacity
    candidate=overflow
    expected=9
else
    start host
    start wrong
    start outdated
    start a
    start b
    marker=MATCH
    host_log=host
    candidate=late
    expected=6
fi
for ((i = 0; i < 80; i++)); do
    if [[ -f "$logs/$host_log.log" ]] && grep -qx "$marker" "$logs/$host_log.log"; then
        start "$candidate"
        break
    fi
    sleep 0.07
done

result=0
for pid in "${pids[@]}"; do
    wait "$pid" || result=1
done
cat "$logs/"*.log
if grep -q 'ERROR:' "$logs/"*.log; then
    result=1
fi
(( ${#pids[@]} == expected )) || result=1
exit "$result"
