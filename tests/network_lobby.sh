#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
port=$((30000 + RANDOM))
discovery=$((port + 1))
pids=()

cleanup() {
  for child in "${pids[@]}"; do kill "$child" 2>/dev/null || true; done
  wait || true
  cat "$tmp"/*.log
  rm -rf "$tmp"
}
trap cleanup EXIT

start_instance() {
  XDG_DATA_HOME="$tmp/$1" godot --headless --max-fps 60 --script tests/network_lobby.gd -- \
    "$1" "$discovery" "$2" "$tmp/confirmed" >"$tmp/$1.log" 2>&1 &
  pids+=("$!")
}

wait_for_event() {
  for _ in {1..300}; do
    if grep -q "^$2" "$tmp/$1.log"; then return; fi
    if grep -q 'ERROR:' "$tmp"/*.log; then break; fi
    sleep .1
  done
  echo "Missing $1 event $2" >&2
  exit 1
}

start_instance host "$port"
wait_for_event host INVITE
invite=$(awk '/^INVITE / {print $2}' "$tmp/host.log")
# The other games receive the displayed invite, never an address or game port.
start_instance observer "$invite"
wait_for_event observer REJECTION_OK
start_instance guest "$invite"
wait_for_event observer 'PASS observer'
touch "$tmp/confirmed"
wait_for_event host 'PASS host'
wait_for_event guest 'PASS guest'
for pid in "${pids[@]}"; do wait "$pid"; done
pids=()
for role in host observer guest; do grep -q "^PASS $role" "$tmp/$role.log"; done
! grep -q 'ERROR:' "$tmp"/*.log
