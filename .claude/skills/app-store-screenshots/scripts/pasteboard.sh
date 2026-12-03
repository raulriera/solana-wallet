#!/bin/bash
# Puts text on the simulator's pasteboard for the app's Paste button, and restores the Mac clipboard after.
# The simulator syncs its pasteboard with the Mac, so the script writes both.
# Usage: pasteboard.sh <UDID> key      puts HELIUS_API_KEY from Configuration/Local.xcconfig, without printing it
#        pasteboard.sh <UDID> <text>   puts the text
#        pasteboard.sh <UDID> restore  puts the Mac clipboard back on both pasteboards
set -euo pipefail
source "$(dirname "$0")/local-config.sh"

simulator=${1:?Pass the simulator UDID}
value=${2:?Pass key, the text, or restore}
saved="$HOME/Library/Caches/app-store-screenshots/clipboard"

if [[ $value == restore ]]; then
    pbcopy < "$saved"
    xcrun simctl pbcopy "$simulator" < "$saved"
    rm "$saved"
    echo "Restored the clipboard."
    exit 0
fi

if [[ $value == key ]]; then
    value=$(local_setting HELIUS_API_KEY)
fi
mkdir -p "$(dirname "$saved")"
[[ -f $saved ]] || pbpaste > "$saved"
printf %s "$value" | pbcopy
printf %s "$value" | xcrun simctl pbcopy "$simulator"
for _ in {1..20}; do
    if [[ $(xcrun simctl pbpaste "$simulator") == "$value" ]]; then
        echo "Ready: tap Paste, then run this script with restore."
        exit 0
    fi
    sleep 0.5
done
echo "The simulator pasteboard didn't update." >&2
exit 1
