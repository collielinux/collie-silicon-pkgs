#!/bin/bash

set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

python3 "$ROOT/test/helpers/aurora-firmware-ordering.py" || fail "Wi-Fi, Bluetooth and the sensors wait for the Mac's own firmware"
pass "Wi-Fi, Bluetooth and the sensors wait for the Mac's own firmware"
