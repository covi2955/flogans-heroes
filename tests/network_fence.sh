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
  XDG_DATA_HOME="$tmp/$1" godot --headless --script tests/network_fence.gd -- "$1" "$port" >"$tmp/$1.log" 2>&1 &
  pids+=("$!")
}

start_instance host
for _ in {1..300}; do
  if grep -q '^SERVER_READY' "$tmp/host.log"; then break; fi
  if grep -q 'ERROR:' "$tmp/host.log"; then exit 1; fi
  sleep .1
done
grep -q '^SERVER_READY' "$tmp/host.log"
start_instance runner
for pid in "${pids[@]}"; do wait "$pid"; done
grep -q '^PASS host ' "$tmp/host.log"
grep -q '^PASS runner ' "$tmp/runner.log"
! grep -q 'ERROR:' "$tmp"/*.log
