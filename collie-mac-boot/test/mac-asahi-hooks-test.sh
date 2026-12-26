#!/bin/bash

# 90-collie-mac.conf: ensure asahi and collie-vendorfw appear once before
# encryption/filesystems in systemd initramfs configs (even when mkinitcpio.conf
# already carries asahi, as on Asahi Arch Linux ARM installs), while leaving
# legacy busybox encrypt lines with asahi untouched and preserving insertion for
# busybox encrypt lines that lack asahi.

set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

confd=$ROOT/files/etc/mkinitcpio.conf.d
dropin=$confd/90-collie-mac.conf
encrypt_dropin=$confd/91-collie-mac-encrypt.conf

[[ -f $dropin ]] || fail "90-collie-mac.conf is in the package files tree"

# Usage: run_dropins FILE... -- HOOK...
run_dropins() {
  local -a files=()
  while (($#)); do
    if [[ $1 == "--" ]]; then
      shift
      break
    fi
    files+=("$1")
    shift
  done
  bash -euo pipefail -c '
    n=$1
    shift
    files=("${@:1:n}")
    shift "$n"
    HOOKS=("$@")
    for f in "${files[@]}"; do source "$f" || exit 1; done
    printf "%s\n%s\n" "${HOOKS[*]}" "$(compgen -v | grep ^_collie_asahi || true)"
  ' bash "${#files[@]}" "${files[@]}" "$@"
}

# Usage: assert_hooks DESC EXPECTED FILE... -- HOOK...
assert_hooks() {
  local desc=$1 expected=$2 output
  shift 2
  output=$(run_dropins "$@") || fail "$desc: drop-in sourcing failed" "$output"
  local -a out=()
  mapfile -t out <<<"$output"
  [[ ${out[0]:-} == "$expected" ]] || fail "$desc" "expected: $expected"$'\n'"actual:   ${out[0]:-}"
  [[ -z ${out[1]:-} ]] || fail "$desc: left helper variables behind" "${out[1]:-}"
  pass "$desc"
}

# 1. Stock busybox baseline without asahi or encrypt
assert_hooks "stock line gets asahi and collie-vendorfw before filesystems" \
  "base udev autodetect microcode modconf kms keyboard keymap consolefont block asahi collie-vendorfw filesystems fsck" \
  "$dropin" -- \
  base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck

# 2. Asahi Arch Linux ARM (#65): early asahi without encrypt
assert_hooks "Asahi ALARM early-asahi line adds collie-vendorfw and normalizes placement before filesystems" \
  "base systemd autodetect microcode modconf kms keyboard sd-vconsole block asahi collie-vendorfw collie-mac-encrypt sd-encrypt filesystems fsck" \
  "$dropin" "$encrypt_dropin" -- \
  base asahi udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck

# 3. Late asahi after filesystems (no duplication)
assert_hooks "late asahi after filesystems is moved once before filesystems with collie-vendorfw" \
  "base systemd autodetect microcode modconf kms keyboard sd-vconsole block asahi collie-vendorfw collie-mac-encrypt sd-encrypt filesystems fsck" \
  "$dropin" "$encrypt_dropin" -- \
  base systemd autodetect microcode modconf kms keyboard sd-vconsole block filesystems asahi fsck

# 4. Busybox + encrypt legacy lines
assert_hooks "busybox encrypt line with trailing asahi stays untouched" \
  "base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt asahi filesystems fsck" \
  "$dropin" "$encrypt_dropin" -- \
  base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt asahi filesystems fsck

assert_hooks "busybox encrypt line with early asahi stays untouched" \
  "base asahi udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck" \
  "$dropin" "$encrypt_dropin" -- \
  base asahi udev autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck

assert_hooks "busybox encrypt line without asahi still gets asahi and collie-vendorfw before filesystems" \
  "base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt asahi collie-vendorfw filesystems fsck" \
  "$dropin" "$encrypt_dropin" -- \
  base udev plymouth autodetect microcode modconf kms keyboard keymap consolefont block encrypt filesystems fsck

# 5. Existing collie-vendorfw and repeated sourcing stay deduplicated and idempotent
assert_hooks "existing asahi and collie-vendorfw are not duplicated" \
  "base systemd keyboard block asahi collie-vendorfw filesystems fsck" \
  "$dropin" "$dropin" -- \
  base asahi systemd collie-vendorfw keyboard block asahi filesystems fsck

assert_hooks "90 after 91 is idempotent and keeps canonical order" \
  "base systemd keyboard block asahi collie-vendorfw collie-mac-encrypt sd-encrypt filesystems fsck" \
  "$dropin" "$encrypt_dropin" "$dropin" -- \
  base systemd keyboard block filesystems fsck

# 6. No filesystems hook appends asahi and collie-vendorfw once at the end
assert_hooks "line without filesystems appends asahi and collie-vendorfw once" \
  "base systemd keyboard block asahi collie-vendorfw" \
  "$dropin" -- \
  base asahi systemd keyboard block

# 7. Existing sd-encrypt (without collie-vendorfw) places asahi collie-vendorfw before encryption
assert_hooks "existing sd-encrypt gets asahi and collie-vendorfw before collie-mac-encrypt sd-encrypt" \
  "base systemd autodetect microcode modconf kms keyboard sd-vconsole block asahi collie-vendorfw collie-mac-encrypt sd-encrypt filesystems fsck" \
  "$dropin" "$encrypt_dropin" -- \
  base systemd asahi autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck
