#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
pids=()
port=$((30000 + RANDOM))
cleanup() {
  for child in "${pids[@]}"; do kill "$child" 2>/dev/null || true; done
  wait || true
  cat "$tmp"/*.log
  rm -rf "$tmp"
}
trap cleanup EXIT
start_instance() {
  XDG_DATA_HOME="$tmp/$1" godot --headless --max-fps 60 --script tests/network.gd -- "$1" "$port" >"$tmp/$1.log" 2>&1 &
  pid=$!
  pids+=("$pid")
}
wait_for_event() {
  for i in {1..350}; do
    if grep -q "$1" "$tmp/host.log"; then return; fi
    if grep -q 'ERROR:' "$tmp"/*.log; then return 1; fi
    sleep .1
  done
  exit 1
}
start_instance host
host_pid=$pid
wait_for_event SERVER_READY
start_instance dig
dig_pid=$pid
wait_for_event BRACE_CONFIRMED
others=()
for name in 1 2 3; do
  start_instance "$name"
  others+=("$pid")
done
start_instance late
wait "$pid"
for child in "${others[@]}"; do wait "$child"; done
wait "$dig_pid"
wait "$host_pid"
! grep -q 'ERROR:' "$tmp"/*.log
