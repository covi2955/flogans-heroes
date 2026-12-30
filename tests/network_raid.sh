#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
port=$((30000 + RANDOM))
pids=()

cleanup() {
  for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
  wait || true
  cat "$tmp"/*.log
  rm -rf "$tmp"
}
trap cleanup EXIT

start_instance() {
  XDG_DATA_HOME="$tmp/$1" godot --headless --script tests/network_raid.gd -- "$1" "$port" >"$tmp/$1.log" 2>&1 &
  pids+=("$!")
}

wait_for_event() {
  for _ in {1..150}; do
    if grep -q "^$2" "$tmp/$1.log"; then return; fi
    if grep -q 'ERROR:' "$tmp"/*.log; then break; fi
    sleep .1
  done
  echo "Missing $1 event $2" >&2
  exit 1
}

start_instance host
wait_for_event host SERVER_READY
start_instance builder
wait_for_event host BULKHEAD_BUILT
start_instance late
for role in host builder late; do wait_for_event "$role" "PASS $role "; done
for pid in "${pids[@]}"; do wait "$pid"; done
! grep -q 'ERROR:' "$tmp"/*.log
