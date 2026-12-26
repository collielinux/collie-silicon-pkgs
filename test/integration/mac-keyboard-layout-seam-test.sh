#!/bin/bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/runtime-test.sh"

# A Danish Mac, from the vconsole.conf owner setup writes to the three places
# that read it: the Mac initramfs drop-ins that bundle it for the disk password
# prompt, the check that the built image carries it and what loads it, and the
# Niri input the desktop and its lock screen type with. The prompt (kbd
# KEYMAP on the console, XKB in Plymouth) and the desktop must end up on the
# same layout, since the disk password is also the login password.

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

# What systemd-firstboot --keymap=dk-latin1 writes (kbd-model-map's dk-latin1 row).
danish='KEYMAP=dk-latin1
XKBLAYOUT=dk
XKBMODEL=pc105
XKBOPTIONS=terminate:ctrl_alt_bksp'
printf '%s\n' "$danish" >"$tmpdir/vconsole.conf"

# Initramfs: the Mac chain over the stock HOOKS line, reading this vconsole.conf.
confd=$BOOT/files/etc/mkinitcpio.conf.d
mkdir -p "$tmpdir/confd"
for file in "$confd"/*.conf; do
  sed "s|/etc/vconsole.conf|$tmpdir/vconsole.conf|g" "$file" >"$tmpdir/confd/${file##*/}"
done
mapfile -t built < <(bash -c '
  HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)
  FILES=()
  for file in "$1"/9*.conf; do source "$file"; done
  printf "%s\n" "${HOOKS[*]}" "${FILES[*]}"
' bash "$tmpdir/confd")
[[ ${built[0]} == *"keyboard sd-vconsole"* && ${built[0]} != *" keymap "* ]] ||
  fail "the Danish Mac image loads KEYMAP through sd-vconsole" "HOOKS=(${built[0]})"
[[ " ${built[1]} " == *" $tmpdir/vconsole.conf "* ]] ||
  fail "the Danish Mac image bundles vconsole.conf for Plymouth and sd-vconsole" "FILES=(${built[1]})"
pass "the Mac initramfs drop-ins bundle a Danish vconsole.conf and load its KEYMAP with sd-vconsole"

# The built image, as lsinitcpio -x lays it out: what sd-vconsole and the
# plymouth hook add for this vconsole.conf.
source "$BOOT/lib/boot-image-layout.sh"
image=$tmpdir/image
mkdir -p "$image/etc" "$image/usr/bin" "$image/usr/lib/systemd" \
  "$image/usr/share/kbd/keymaps/i386/qwerty" "$image/usr/share/X11/xkb/symbols"
cp "$tmpdir/vconsole.conf" "$image/etc/vconsole.conf"
: >"$image/usr/bin/loadkeys"
: >"$image/usr/bin/plymouthd"
: >"$image/usr/lib/systemd/systemd-vconsole-setup"
: >"$image/usr/share/kbd/keymaps/i386/qwerty/dk-latin1.map.gz"
: >"$image/usr/share/X11/xkb/symbols/dk"
vconsole_layout_carried "$tmpdir/vconsole.conf" || fail "a Danish layout must be carried by the image"
boot_image_carries_vconsole "$image" "$tmpdir/vconsole.conf" || fail "the image carries the Danish vconsole.conf"
missing=$(boot_image_layout_missing "$image" "$tmpdir/vconsole.conf" 0)
[[ -z $missing ]] || fail "the image carries what loads the Danish layout" "$missing"
rm "$image/usr/share/kbd/keymaps/i386/qwerty/dk-latin1.map.gz" "$image/usr/share/X11/xkb/symbols/dk"
missing=$(boot_image_layout_missing "$image" "$tmpdir/vconsole.conf" 0)
[[ $missing == $'the dk-latin1 keymap\nthe XKB symbols for dk' ]] ||
  fail "an image without the dk-latin1 keymap or the dk symbols is caught" "$missing"
printf 'KEYMAP=us\nXKBLAYOUT=us\n' >"$image/etc/vconsole.conf"
! boot_image_carries_vconsole "$image" "$tmpdir/vconsole.conf" || fail "an image built with US is not the Danish one"
pass "the boot image check finds the Danish keymap and XKB symbols, and catches an image without them"

# Desktop: the Niri input the runtime generates from the same vconsole.conf.
# Its XKB names must be the ones Plymouth compiles (an unset model is XKB's
# default, pc105).
home=$tmpdir/home
mkdir -p "$home"
desktop=$(env -u XDG_CONFIG_HOME -u XDG_STATE_HOME HOME="$home" COLLIE_PATH="$ROOT" COLLIE_VCONSOLE_FILE="$tmpdir/vconsole.conf" \
  COLLIE_INPUT_METHOD_FILE="$tmpdir/none" bash "$ROOT/bin/collie-wm-config" --keyboard)
grep -Eq '^ *layout "dk"$' <<<"$desktop" && ! grep -Eq '^ *(variant|model|rules|file) ' <<<"$desktop" ||
  fail "a Danish Mac's desktop types with the XKB layout its disk password prompt uses (dk, no variant, pc105)" "$desktop"
pass "a Danish Mac's desktop and lock screen use the dk layout its disk password prompt uses"
