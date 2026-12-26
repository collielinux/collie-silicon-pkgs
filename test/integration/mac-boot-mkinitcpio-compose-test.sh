#!/bin/bash

set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/runtime-test.sh"

# collie-mac-boot's 90-94 drop-ins sort after the platform baseline
# (00-collie-hooks.conf) and before collie_hooks.conf. On a Mac they must
# turn that baseline into the encrypted systemd image, and leave a legacy
# busybox encrypt line exactly as its owner set it up.
require_platform_fixtures "the Apple boot drop-ins on the platform baseline"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fake_platform "$tmp/platform" "$(runtime_platform aarch64-apple)"
mkdir -p "$tmp/bin"
# No kernel modules here: the HID drop-in adds only what modinfo finds.
printf '#!/bin/bash\nexit 1\n' >"$tmp/bin/modinfo"
chmod +x "$tmp/bin/modinfo"

# The drop-ins read /etc/vconsole.conf and /usr/lib/initcpio/install/plymouth;
# point both at fixtures so the test never depends on host packages.
plymouth_hook="$tmp/plymouth-hook"
touch "$plymouth_hook"
compose() {
  local stock=$1 config=$tmp/buildconfig conf
  local -a conf_files=()
  mkdir -p "$tmp/conf.d"
  rm -f "$tmp/conf.d"/*.conf
  cp "$ROOT"/etc/mkinitcpio.conf.d/*.conf "$BOOT"/files/etc/mkinitcpio.conf.d/*.conf "$tmp/conf.d/"
  sed -i -e "s|/etc/vconsole.conf|$tmp/vconsole.conf|g" \
    -e "s|/usr/lib/initcpio/install/plymouth|$plymouth_hook|g" "$tmp/conf.d"/*.conf
  printf 'MODULES=()\nBINARIES=()\nFILES=()\nHOOKS=(%s)\n' "$stock" >"$config"
  mapfile -d '' conf_files < <(LC_ALL=C.UTF-8 find "$tmp/conf.d" -maxdepth 1 -xtype f -name '*.conf' -print0 |
    sed -z 's/.*\///' | LC_ALL=C.UTF-8 sort -zVu)
  for conf in "${conf_files[@]}"; do
    cat -- "$tmp/conf.d/$conf" >>"$config"
  done
  COLLIE_PROC_ROOT="$tmp/platform/proc" PATH="$tmp/bin:$tmp/platform/bin:$ROOT/bin:$PATH" "$BASH" -c '
    . "$1" || exit 1
    printf "HOOKS=%s\nFILES=%s\n" "${HOOKS[*]}" "${FILES[*]}"
  ' -- "$config"
}

stock="base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck"
apple="base systemd plymouth autodetect microcode modconf kms keyboard sd-vconsole block asahi collie-vendorfw collie-mac-encrypt sd-encrypt filesystems fsck"

printf 'KEYMAP=dk-latin1\nXKBLAYOUT=dk\n' >"$tmp/vconsole.conf"
out=$(compose "$stock") || fail "the baseline and the Apple drop-ins source cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "$apple" ]] ||
  fail "a Mac builds the encrypted systemd image from the baseline" "$out"
[[ $(sed -n 's/^FILES=//p' <<<"$out") == *"$tmp/vconsole.conf"* ]] || fail "a Latin layout reaches the image" "$out"
pass "on the platform baseline the Apple drop-ins add firmware, conversion and sd-encrypt once"

printf 'KEYMAP=ru\nXKBLAYOUT=ru\n' >"$tmp/vconsole.conf"
out=$(compose "$stock") || fail "a non-Latin layout sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "${apple/ sd-vconsole / }" && $(sed -n 's/^FILES=//p' <<<"$out") != *vconsole* ]] ||
  fail "a non-Latin layout stays out of the image" "$out"
pass "a non-Latin layout keeps the prompt on the US map"

legacy="base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt asahi filesystems fsck"
printf 'KEYMAP=dk-latin1\nXKBLAYOUT=dk\n' >"$tmp/vconsole.conf"
out=$(compose "$legacy") || fail "a legacy line sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "$legacy" ]] || fail "a busybox encrypt Mac keeps its own HOOKS" "$out"
pass "a legacy busybox encrypt Mac keeps its line"

# A busybox encrypt Mac that relied on 90-collie-mac.conf to insert asahi keeps
# that insertion and remains on busybox encrypt.
legacy_no_asahi="base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck"
out=$(compose "$legacy_no_asahi") || fail "a busybox encrypt line without asahi sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt asahi collie-vendorfw filesystems fsck" ]] ||
  fail "a busybox encrypt Mac without asahi still gets asahi and collie-vendorfw before filesystems" "$out"
pass "a legacy busybox encrypt Mac without asahi still gains asahi and collie-vendorfw"

# Asahi Arch Linux ARM (#65): early asahi without busybox encrypt must still
# gain collie-vendorfw before encryption/filesystems (with and without plymouth).
alarm_asahi="base asahi udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck"
out=$(compose "$alarm_asahi") || fail "an Asahi ALARM line sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "$apple" ]] ||
  fail "an Asahi ALARM install gets asahi and collie-vendorfw before encryption and filesystems" "$out"
rm -f "$plymouth_hook"
out=$(compose "$alarm_asahi") || fail "an Asahi ALARM line without plymouth sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "${apple/ plymouth / }" ]] ||
  fail "an Asahi ALARM install without plymouth still gets asahi and collie-vendorfw" "$out"
touch "$plymouth_hook"
pass "an Asahi ALARM install gets asahi and collie-vendorfw once in canonical order"

# Late asahi after filesystems must move once before encryption/filesystems.
late_asahi="base systemd autodetect microcode modconf kms keyboard sd-vconsole block filesystems asahi fsck"
out=$(compose "$late_asahi") || fail "a late-asahi line sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "$apple" ]] ||
  fail "a late asahi hook is normalized once before encryption and filesystems" "$out"
pass "a late asahi hook is not duplicated and lands before filesystems"

# Existing collie-vendorfw must not be duplicated.
existing_vendorfw="base systemd asahi autodetect microcode modconf kms keyboard sd-vconsole block collie-vendorfw filesystems fsck"
out=$(compose "$existing_vendorfw") || fail "an existing collie-vendorfw line sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "$apple" ]] ||
  fail "existing asahi and collie-vendorfw are deduplicated in canonical order" "$out"
pass "existing asahi and collie-vendorfw are not duplicated"

# Without filesystems, asahi and collie-vendorfw still land once before encryption.
no_filesystems="base asahi systemd keyboard block"
no_filesystems_expected="base systemd plymouth keyboard sd-vconsole block asahi collie-vendorfw collie-mac-encrypt sd-encrypt"
out=$(compose "$no_filesystems") || fail "a line without filesystems sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "$no_filesystems_expected" ]] ||
  fail "a line without filesystems appends asahi and collie-vendorfw once" "$out"
pass "a line without filesystems appends asahi and collie-vendorfw once"

# Existing sd-encrypt (collie-mac-boot's systemd.conf fixture shape) gets
# asahi and collie-vendorfw right before collie-mac-encrypt sd-encrypt.
existing_sd_encrypt="base systemd asahi autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck"
out=$(compose "$existing_sd_encrypt") || fail "an existing sd-encrypt line sources cleanly"
[[ $(sed -n 's/^HOOKS=//p' <<<"$out") == "$apple" ]] ||
  fail "an existing sd-encrypt line keeps asahi and collie-vendorfw before encryption" "$out"
pass "an existing sd-encrypt line gets asahi and collie-vendorfw before encryption"
