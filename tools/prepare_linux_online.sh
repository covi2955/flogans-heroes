#!/usr/bin/env bash
# Run after setup_online.py --configure-export, before exporting Linux.
# Only the GD-EOS bridge needs a C23 strtoul implementation on Debian 12.
set -euo pipefail
cd "$(dirname "$0")/.."
bridge=build/online/addons/gd-eos/bin/linux/libgdeos.linux.x86_64.so
original=401e9ab8765bad73a7f41bde69640183f50a11fc1d9c1d3961fa10b2dd050ea2
compatible=db9cf18b692b2cf1c2efdf63fbba9f56096a217fe957c1896383e59b7c5790d6
revision=e8107d6b05aab7dfe1f52ff3d362c15909cb03ff
source_hash=ff6bd3be3f2fd919143150b49a9ab98d9370f0e37b110482a934e8bb79308e3c

verify() {
  printf '%s  %s\n' "$1" "$2" | sha256sum --check --status
}

if [[ ! -f "$bridge" ]]; then
  echo "Stage the Online export with tools/setup_online.py --configure-export first." >&2
  exit 1
fi
if verify "$compatible" "$bridge"; then
  echo "The staged GD-EOS bridge already supports Debian 12."
  exit 0
fi
if ! verify "$original" "$bridge"; then
  echo "Unrecognized GD-EOS bridge. Check the plugin version before preparing Linux." >&2
  exit 1
fi

tmp=$(mktemp -d build/linux-compat.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
if [[ -n "${1:-}" ]]; then
  cp "$1" "$tmp/source.tar.gz"
else
  curl -fsSL "https://codeload.github.com/corsix/polyfill-glibc/tar.gz/$revision" -o "$tmp/source.tar.gz"
fi
if ! verify "$source_hash" "$tmp/source.tar.gz"; then
  echo "Unexpected polyfill-glibc archive checksum." >&2
  exit 1
fi
tar -xzf "$tmp/source.tar.gz" --strip-components=1 -C "$tmp"
# This revision must also refresh the parent ELF version count when an
# interior requirement is removed. Otherwise readelf reports a stale count.
sed -i '193a\        g->state |= VER_EDIT_STATE_DIRTY;' "$tmp/src/erw.c"
ninja -C "$tmp" polyfill-glibc
"$tmp/polyfill-glibc" --target-glibc=2.36 --output "$tmp/bridge.so" "$bridge"
if ! verify "$compatible" "$tmp/bridge.so"; then
  echo "Unexpected GD-EOS output. The staged library was left unchanged." >&2
  exit 1
fi
chmod 644 "$tmp/bridge.so"
mv "$tmp/bridge.so" "$bridge"
echo "Prepared the Linux Online build for Debian 12 and newer."
