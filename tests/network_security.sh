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
  : >"$tmp/$1.log"
  XDG_DATA_HOME="$tmp/$1" godot --headless --script tests/network_security.gd -- "$1" "$port" >"$tmp/$1.log" 2>&1 &
  pids+=("$!")
}

wait_for_host() {
  for _ in {1..300}; do
    if grep -q "^$1" "$tmp/host.log"; then return; fi
    if grep -q 'ERROR:' "$tmp"/*.log; then break; fi
    sleep .1
  done
  echo "Missing host event $1" >&2
  exit 1
}

start_instance host
wait_for_host SERVER_READY
start_instance scout
wait_for_host HIGH_SAVED
start_instance late
for pid in "${pids[@]}"; do wait "$pid"; done
pids=()
XDG_DATA_HOME="$tmp/host" godot --headless --script tests/network_security.gd -- restore "$port" >"$tmp/restore.log" 2>&1
for role in host scout late restore; do grep -q "^PASS $role " "$tmp/$role.log"; done
! grep -q 'ERROR:' "$tmp"/*.log
