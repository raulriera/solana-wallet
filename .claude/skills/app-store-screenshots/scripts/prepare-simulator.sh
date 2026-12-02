#!/bin/bash
set -euo pipefail

simulator=${1:?Pass the simulator UDID}
root=$(git rev-parse --show-toplevel)
config="$root/Configuration/Local.xcconfig"
app=com.raulriera.pubkey

seed=$(sed -n -E 's/^[[:space:]]*DEVNET_TEST_SEED[[:space:]]*=[[:space:]]*//p' "$config" | head -1)
if [[ -z $seed ]]; then
    echo "Set DEVNET_TEST_SEED in $config." >&2
    exit 1
fi

xcrun simctl boot "$simulator" 2>/dev/null || true
xcrun simctl bootstatus "$simulator" -b >/dev/null
xcrun simctl status_bar "$simulator" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl ui "$simulator" appearance dark
SIMCTL_CHILD_UI_TEST_RESET=1 SIMCTL_CHILD_UI_TEST_WALLET="$seed" \
    xcrun simctl launch --terminate-running-process "$simulator" "$app" >/dev/null

echo "Prepared $simulator: dark mode, 9:41 status bar, app reset with the dev wallet."
