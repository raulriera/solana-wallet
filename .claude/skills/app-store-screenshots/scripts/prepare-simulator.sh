#!/bin/bash
# Prepares a simulator for captures: dark mode, a 9:41 status bar, and the app reset with only the dev wallet.
# Usage: prepare-simulator.sh <UDID>
set -euo pipefail
source "$(dirname "$0")/local-config.sh"

simulator=${1:?Pass the simulator UDID}
seed=$(local_setting DEVNET_TEST_SEED)

xcrun simctl bootstatus "$simulator" -b >/dev/null
xcrun simctl status_bar "$simulator" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl ui "$simulator" appearance dark
SIMCTL_CHILD_UI_TEST_RESET=1 SIMCTL_CHILD_UI_TEST_WALLET="$seed" \
    xcrun simctl launch --terminate-running-process "$simulator" com.raulriera.pubkey >/dev/null

echo "Prepared $simulator: dark mode, 9:41 status bar, app reset with the dev wallet."
