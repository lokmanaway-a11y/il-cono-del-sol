#!/usr/bin/env bash
set -euo pipefail

project=$(cd -- "$(dirname -- "$0")/.." && pwd)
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
    "${GODOT:-godot}" --headless --max-fps 60 --quit-after 1500 --path "$project" --script res://net/test_session.gd -- "$1" >"$logs/$1.log" 2>&1 &
    pids+=("$!")
}

wait_marker() {
    for ((i = 0; i < 80; i++)); do
        if [[ -f "$logs/$1.log" ]] && grep -qx "$2" "$logs/$1.log"; then
            return 0
        fi
        if ! kill -0 "${pids[0]}" 2>/dev/null; then
            break
        fi
        sleep 0.07
    done
    cat "$logs/"*.log
    printf 'Marqueur %s absent dans le journal %s.\n' "$2" "$1" >&2
    return 1
}

mode=${1:-session}
if [[ "$mode" == capacity ]]; then
    marker=FULL
    host_log=capacity
    clients=(seat{1..7})
    rejected=overflow
else
    marker=MATCH
    host_log=host
    clients=(malformed outdated a b)
    rejected=late
fi
start "$host_log"
wait_marker "$host_log" LISTENING
for client in "${clients[@]}"; do
    start "$client"
done
wait_marker "$host_log" "$marker"
start "$rejected"

result=0
for pid in "${pids[@]}"; do
    wait "$pid" || result=1
done
cat "$logs/"*.log
if grep -q 'ERROR:' "$logs/"*.log; then
    result=1
fi
for role in "$host_log" "${clients[@]}" "$rejected"; do
    grep -qx "$role OK" "$logs/$role.log" || result=1
done
exit "$result"
