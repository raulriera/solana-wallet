#!/bin/bash
# Puts text on the simulator's pasteboard for the app's Paste button, and restores the Mac clipboard after.
# The Simulator mirrors the Mac clipboard onto the simulator and overwrites direct writes, so the text goes
# through the Mac clipboard: clipboard.swift keeps it out of clipboard history and Universal Clipboard.
# Usage: pasteboard.sh <UDID> key      puts HELIUS_API_KEY from Configuration/Local.xcconfig, without printing it
#        pasteboard.sh <UDID> <text>   puts the text
#        pasteboard.sh <UDID> restore  puts back the Mac clipboard, which the simulator then mirrors
set -euo pipefail
source "$(dirname "$0")/local-config.sh"

simulator=${1:?Pass the simulator UDID}
value=${2:?Pass key, the text, or restore}
clipboard="$(dirname "$0")/clipboard.swift"

if [[ $value == restore ]]; then
    swift "$clipboard" restore
    echo "Restored the clipboard."
    exit 0
fi

if [[ $value == key ]]; then
    value=$(local_setting HELIUS_API_KEY)
fi
printf %s "$value" | swift "$clipboard" put
for _ in {1..20}; do
    sleep 0.5
    if [[ $(xcrun simctl pbpaste "$simulator") == "$value" ]]; then
        echo "Ready: tap Paste, then run this script with restore."
        exit 0
    fi
done
echo "The simulator pasteboard didn't update." >&2
exit 1
