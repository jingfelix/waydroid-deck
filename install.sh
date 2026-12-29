#!/bin/bash
# Usage: sudo bash install.sh [--no-sudo-rule]
# Everything lives in /opt/waydroid; SteamOS keeps /opt on the /home partition, so updates leave it alone.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
SRC=$(dirname "$(readlink -f "$0")")
BASE=/opt/waydroid
ID=6321b5d9b4ea7bbdc0f21f7440f27f445429f51c85aeb6d19b8d105f8839534f
IMAGE=docker.io/supechicken/waydroid:lineage-23.2-20260519
RULE=/etc/sudoers.d/zz-waydroid
pm() { podman --root "$BASE/storage" --runroot /run/waydroid-podman/run --tmpdir /run/waydroid-podman/tmp "$@"; }

findmnt /opt >/dev/null || { echo "/opt is not on the home partition, aborting"; exit 1; }
install -d -o root -g root -m 755 "$BASE" "$BASE/bin"
install -d -o root -g root -m 700 "$BASE/storage"
install -o root -g root -m 755 "$SRC/waydroid-ctl" "$SRC/waydroid-session" "$BASE/bin/"
install -o root -g root -m 644 "$SRC/loop-nodes.py" "$SRC/ethernet-config.py" "$BASE/bin/"
rm -f "$BASE/dockerenv"

if ! pm image exists "$ID"; then
  echo "Loading image (a few GB)..."
  if [ -f "$SRC/image.tar" ]; then pm load -i "$SRC/image.tar"; else pm pull "$IMAGE"; fi
  pm image exists "$ID" || { echo "image ID mismatch"; exit 1; }
fi

echo "Building the patched image..."
ctx=$(mktemp -d); trap 'rm -rf "$ctx"' EXIT
mnt=$(pm image mount "$ID")
python3 -I "$SRC/patch-init.py" "$mnt/system/bin/init" "$ctx/init" \
  82fcb03a9c20755d6f46a02f6feb4ea52e36e994b88b109404a8e97137c452f3
pm image unmount "$ID" >/dev/null
: > "$ctx/dockerenv"
pm build -q --pull=never --network none -t localhost/waydroid-deck:tmp -f "$SRC/Containerfile" "$ctx"
# The image's pre-init empties /etc and then links it to /system/etc. Upstream ships that link
# already in place, so the cleanup would delete Android's own files. Give it an empty directory.
cid=$(pm create localhost/waydroid-deck:tmp)
mnt=$(pm mount "$cid")
[ ! -L "$mnt/etc" ] || rm "$mnt/etc"
mkdir -p -m 755 "$mnt/etc"
pm unmount "$cid" >/dev/null
pm commit -q "$cid" localhost/waydroid-deck:2
pm rm "$cid" >/dev/null
pm rmi localhost/waydroid-deck:tmp >/dev/null
pm rmi localhost/waydroid-deck:1 >/dev/null 2>&1 || true

# Game Mode cannot prompt for a password, so the Steam shortcut needs this rule.
if [ "${1:-}" != --no-sudo-rule ]; then
  tmp=$(mktemp)
  echo "deck ALL=(root) NOPASSWD: $BASE/bin/waydroid-ctl" > "$tmp"
  visudo -cf "$tmp"
  install -o root -g root -m 440 "$tmp" "$RULE"; rm -f "$tmp"
  echo "$RULE" > /etc/atomic-update.conf.d/waydroid.conf
fi

echo "Installed in $BASE. "
