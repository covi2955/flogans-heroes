#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
suite=${1:-intel}
case "$suite" in intel|economy|workshops|band|hijinks|greatcoat|laundry|vehicles|mail|sabotage) ;; *) exit 2 ;; esac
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
  XDG_DATA_HOME="$tmp/$1" godot --headless --script "tests/network_${suite}.gd" -- "$1" "$port" >"$tmp/$1.log" 2>&1 &
  pids+=("$!")
}

start_instance host
for _ in {1..150}; do
  if grep -q '^SERVER_READY' "$tmp/host.log"; then break; fi
  if grep -q 'ERROR:' "$tmp/host.log"; then exit 1; fi
  sleep .1
done
grep -q '^SERVER_READY' "$tmp/host.log"
start_instance courier
for pid in "${pids[@]}"; do wait "$pid"; done
grep -q '^PASS host ' "$tmp/host.log"
grep -q '^PASS courier ' "$tmp/courier.log"
! grep -q 'ERROR:' "$tmp"/*.log
