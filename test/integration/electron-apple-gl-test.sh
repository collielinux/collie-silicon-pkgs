#!/bin/bash
# collie-mac's Electron GL setup, run as the runtime's user hardware setup runs it
# on an Apple Silicon Mac without a render GPU.

set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/runtime-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

dri="$test_tmp/dri"
mkdir -p "$dri"

grep -Fq 'user/platform-setup.sh' "$ROOT/install/user/all.sh" && [[ -x $MAC/lib/electron-desktop-entries ]] ||
  fail "Apple Electron GL setup runs during user hardware setup, through collie-mac"
pass "Apple Electron GL setup runs during user hardware setup, through collie-mac"

compatible="$test_tmp/compatible"
printf 'apple,j613\0apple,t8122\n' >"$compatible"
looknfeel="$test_tmp/home/.config/niri/looknfeel.kdl"
mkdir -p "$(dirname "$looknfeel")"
printf '%s\n' '// User look and feel' >"$looknfeel"
rm -f "$dri/renderD128"

apple_stub="$test_tmp/apple-stub"
mkdir -p "$apple_stub"
cat >"$apple_stub/collie-hw-apple-silicon" <<'SH'
#!/bin/bash
[[ -f ${COLLIE_DEVICE_TREE_COMPATIBLE:-} ]] && grep -qi apple "$COLLIE_DEVICE_TREE_COMPATIBLE"
SH
cat >"$apple_stub/collie-hw-platform" <<'SH'
#!/bin/bash
if collie-hw-apple-silicon; then echo aarch64-apple; else echo x86; fi
SH
chmod +x "$apple_stub/collie-hw-apple-silicon" "$apple_stub/collie-hw-platform"

run_apple_gl() {
  HOME="$test_tmp/home" \
    PATH="$apple_stub:$ROOT/bin:$PATH" \
    COLLIE_DEVICE_TREE_COMPATIBLE="$compatible" \
    COLLIE_DRI_PATH="$dri" \
    COLLIE_CHROMIUM_BIN=/dev/null/missing \
    COLLIE_1PASSWORD_BIN=/dev/null/missing \
    COLLIE_CURSOR_BIN=/dev/null/missing \
    "$MAC/lib/electron-desktop-entries"
}

run_apple_gl
if [[ $(<"$looknfeel") != '// User look and feel' ]]; then
  fail "Apple Electron GL setup leaves the user's Niri look and feel alone"
fi
pass "Apple Electron GL setup leaves the user's Niri look and feel alone"
