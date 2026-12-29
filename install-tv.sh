#!/bin/bash
# Usage: sudo bash install-tv.sh IMAGE_DIR. Adds the Android TV image; run install.sh first.
# IMAGE_DIR holds system.img and vendor.img from the waydroid-androidtv-builds 20260403 release.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
SRC=$(dirname "$(readlink -f "$0")")
IMG=$(readlink -f "$1")
BASE=/opt/waydroid
pm() { podman --root "$BASE/storage" --runroot /run/waydroid-podman/run --tmpdir /run/waydroid-podman/tmp "$@"; }

w=$(mktemp -d "$BASE/build.XXXXXX")
cid=
cleanup() {
  mountpoint -q "$w/sys" && umount "$w/sys"
  mountpoint -q "$w/ven" && umount "$w/ven"
  [ -z "$cid" ] || pm rm -f "$cid" >/dev/null
  rm -rf --one-file-system "$w"
}
trap cleanup EXIT
mkdir "$w/sys" "$w/ven" "$w/empty"
modprobe loop
mount -o ro,loop,nosuid,nodev "$IMG/system.img" "$w/sys"
mount -o ro,loop,nosuid,nodev "$IMG/vendor.img" "$w/ven"

echo "Building the TV image (a few GB)..."
printf 'FROM scratch\nCOPY . /\n' > "$w/Containerfile"
pm build -q --network none -t localhost/waydroid-deck-tv:base -f "$w/Containerfile" "$w/empty" >/dev/null
cid=$(pm create localhost/waydroid-deck-tv:base /init)
m=$(pm mount "$cid")
copy() { tar -C "$1" --xattrs --xattrs-include=security.capability --numeric-owner -cf - . |
         tar -C "$2" --xattrs --xattrs-include=security.capability --numeric-owner -xpf -; }
# podman may have pre-created mount points that clash with links in the image.
find "$m" -mindepth 1 -maxdepth 1 -exec rm -rf --one-file-system {} +
copy "$w/sys" "$m"
copy "$w/ven" "$m/vendor"

python3 -I "$SRC/patch-init.py" "$w/sys/system/bin/init" "$w/init" ccfaf99154306379f07c6283d5496f06f027811bd1f3f78c3f19b92b648b5bfe
install -o 0 -g 2000 -m 755 "$w/init" "$m/system/bin/init"
r=$(pm image mount localhost/waydroid-deck:2)
install -o 0 -g 2000 -m 755 "$r/system/bin/waydroid-preinit" "$m/system/bin/waydroid-preinit-docker"
pm image unmount localhost/waydroid-deck:2 >/dev/null
install -m 644 "$SRC/tv-entry.sh" "$m/tv-entry.sh"
echo "# Dummy prop files" > "$m/vendor/waydroid.prop"
: > "$m/.dockerenv"
rm "$m/etc"; mkdir -m 755 "$m/etc"
# In Google TV mode the image forces 1080p. waydroid-ctl mounts this copy over it, which follows the screen.
sed 's/wm size 1920x1080$/wm size reset/; s/wm density 320$/wm density reset/' \
  "$w/sys/system/product/etc/init/gapps.rc" > "$w/gapps.rc"
[ "$(grep -cE 'wm (size|density) reset$' "$w/gapps.rc")" = 4 ] || { echo "gapps.rc does not look as expected"; exit 1; }
install -o root -g root -m 644 "$w/gapps.rc" "$BASE/bin/gapps.rc"

pm unmount "$cid" >/dev/null
pm commit -q "$cid" localhost/waydroid-deck-tv:1
echo "TV image installed."
