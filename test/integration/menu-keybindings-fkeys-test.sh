#!/bin/bash

set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/runtime-test.sh"

# The keybindings menu must show Mac physical key names: on Apple Silicon
# MacBook keyboards XF86MonBrightnessUp/Down ARE F2/F1, so raw symbols leak
# meaningless rows like "Shift + XF86MonBrightnessUp" (issue #194).

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/bin" "$tmpdir/home/.config/niri"

cat >"$tmpdir/home/.config/niri/bindings.kdl" <<'KDL'
binds {
    Mod+Ctrl+Alt+F12 hotkey-overlay-title="Unrelated binding" { close-window; }
}
KDL

# collie-mac names the keys in the platform root (key-names), which a copy of
# the menu reads from the staged package.
"$MAC/install" "$tmpdir/pkg" >/dev/null
ln -s "$tmpdir/pkg/usr/share/collie-platform" "$tmpdir/platform"
platform_root_copy "$ROOT/bin/collie-menu-keybindings" "$tmpdir/bin/collie-menu-keybindings" "$tmpdir/platform"
output=$(HOME="$tmpdir/home" XDG_STATE_HOME="$tmpdir/home/.local/state" COLLIE_PATH="$ROOT" \
  "$tmpdir/bin/collie-menu-keybindings" --print)

grep -qxF 'F2 → Brightness up' <<<"$output" ||
  fail "XF86MonBrightnessUp renders as F2 with its description" "$output"
grep -qxF 'Shift + F1 → Brightness minimum' <<<"$output" ||
  fail "a modifier combination keeps the F-key name" "$output"
! grep -qF 'XF86MonBrightness' <<<"$output" ||
  fail "raw XF86MonBrightness symbols leak into the menu" "$output"
grep -qxF 'Mod + Ctrl + Alt + F12 → Unrelated binding' <<<"$output" ||
  fail "unrelated bindings render unchanged" "$output"

pass "keybindings menu shows Mac physical key names (F1/F2)"
