#!/bin/bash
# Puts text on the simulator's pasteboard for the app's Paste button, and restores the Mac clipboard after.
# Usage: pasteboard.sh <UDID> key      puts HELIUS_API_KEY from Configuration/Local.xcconfig, without printing it
#        pasteboard.sh <UDID> <text>   puts the text
#        pasteboard.sh <UDID> restore  clears the simulator pasteboard and restores the Mac clipboard
# The simulator syncs its pasteboard with the Mac, so both get the value.
set -euo pipefail

simulator=${1:?Pass the simulator UDID}
value=${2:?Pass key, the text, or restore}
saved="$HOME/Library/Caches/app-store-screenshots/clipboard"
placed="$saved.placed"
mkdir -p "$(dirname "$saved")"

if [[ $value == restore ]]; then
    printf '' | xcrun simctl pbcopy "$simulator"
    if [[ -f $placed && $(pbpaste) == "$(cat "$placed")" ]]; then
        pbcopy < "$saved"
    fi
    rm -f "$saved" "$placed"
    echo "Restored the clipboard."
    exit 0
fi

if [[ $value == key ]]; then
    config="$(git rev-parse --show-toplevel)/Configuration/Local.xcconfig"
    value=$(sed -n -E 's/^[[:space:]]*HELIUS_API_KEY[[:space:]]*=[[:space:]]*//p' "$config" | head -1)
    if [[ -z $value ]]; then
        echo "Set HELIUS_API_KEY in $config." >&2
        exit 1
    fi
fi

[[ -f $placed ]] || pbpaste > "$saved"
printf %s "$value" > "$placed"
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
