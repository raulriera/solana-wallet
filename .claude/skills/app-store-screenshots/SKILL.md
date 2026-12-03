---
name: app-store-screenshots
description: Capture the app in the simulator and render the App Store screenshots from slides.json. Use to make, update, or add App Store screenshots.
---

# App Store screenshots

[slides.json](slides.json) lists each slide: headline, subhead, and the captures it shows.
It also lists the creatives: the product page header and the search result.
[template.html](template.html) draws a slide: dark background, headline, device frame, and fade.
[creative.html](creative.html) draws a creative from the app icon's keys. Both use
[frame.js](frame.js) for the device frame. To change words, edit `slides.json` and render again. To
add a slide, add it there and add its capture step below.

Work in `.claude/screenshots/<device>/` from the repository root. Git ignores it.

## Rules

- Never tap Review, Send, or Confirm. The dev wallet opens on mainnet.
- Never show or print the Helius key or the recovery phrase. Only
  [scripts/pasteboard.sh](scripts/pasteboard.sh) handles the key, and the phrase never goes on the
  pasteboard.
- Don't use a simulator that another session is testing on: check `pgrep -fl 'xcodebuild.*test'`.

## Devices

Each device in `slides.json` is a set at its App Store size, captured on its own simulator. Find the
simulators with `xcrun simctl list devices available`. Set up and restore use the simulator tool.

| Device | Simulator | Set up | Restore |
| --- | --- | --- | --- |
| `iphone` | The regular iPhone. | Nothing: it stays in portrait. | Nothing. |
| `ipad` | The 13-inch iPad. | `rotate` with `left`. | `rotate` with `right`. |
| `duo` | The iPhone Duo. | `set_posture` with `open`. | `set_posture` with `closed`. |

On the Duo, pass the inner display to every screenshot: `xcrun simctl io <UDID> screenshot` without
`--display` lists the displays; use the one that is 2007 × 2853.

## Capture

1. Build the Debug app once, and install it on each simulator you capture:

   ```sh
   set -o pipefail; xcodebuild -project Pubkey.xcodeproj -scheme Pubkey -configuration Debug -destination 'generic/platform=iOS Simulator' build 2>&1 | xcsift -f toon -w
   app=$(xcodebuild -project Pubkey.xcodeproj -scheme Pubkey -configuration Debug -destination 'generic/platform=iOS Simulator' -showBuildSettings | sed -n 's/^ *BUILT_PRODUCTS_DIR = //p')/Pubkey.app
   xcrun simctl install <UDID> "$app"
   ```

2. Run `bash .claude/skills/app-store-screenshots/scripts/prepare-simulator.sh <UDID>`. It sets dark
   mode and a 9:41 status bar, and restarts the app with only the dev wallet. Then do the device's set
   up from the table.
3. Open each screen and save it with
   `xcrun simctl io <UDID> screenshot .claude/screenshots/<device>/captures/<capture>.png`:

   | Capture | Screen |
   | --- | --- |
   | `theme-original` | Settings › Appearance, with Original selected, in light mode: `xcrun simctl ui <UDID> appearance light` before you capture, `dark` after. |
   | `theme-solana` | Select Solana on the same screen. Keep Solana for the other captures. |
   | `security` | Settings › Security & Privacy. |
   | `rpc` | Settings › RPC, with Solana selected. |
   | `portfolio` | First choose RPC › Helius, run `pasteboard.sh <UDID> key`, tap Paste, run `pasteboard.sh <UDID> restore`, and confirm. Then Portfolio › Add Token: run `pasteboard.sh <UDID> FoXyMu5xwXre7zEoSvzViRk3nGawHUp9kUh97y2NDhcq`, tap Paste, run `pasteboard.sh <UDID> restore`, check the preview says Famous Fox Federation, and confirm. Capture the Portfolio. |
   | `private-balance` | Portfolio › SOL › Turn On Private Balance. It only reads the recovery phrase and saves keys on the device. Scroll until the Private Balance section shows. |
   | `cash-code` | Send Privately › Send with a Cash Code › type 0.001. Then go back. |

   Run `pasteboard.sh` as `bash .claude/skills/app-store-screenshots/scripts/pasteboard.sh`. On the
   iPad and Duo, select FOXY before the `portfolio` capture, so its details fill the other column.

4. Restore the simulator: do the device's restore from the table, then run

   ```sh
   xcrun simctl status_bar <UDID> clear
   xcrun simctl ui <UDID> appearance light
   ```

## Render

```sh
swift .claude/skills/app-store-screenshots/scripts/render.swift <device>
```

It writes `.claude/screenshots/<device>/output/<slide id>.png` at the device's App Store size, with no
transparency. `{device}` in a headline becomes the device's name. Landscape slides put each headline on
one line. Check each slide before you upload it.

## Creatives

The header and the search result use App Store Connect's dedicated sizes. They draw the keys from the
app icon in `icon`, and the search result shows the iPhone `portfolio` capture, so capture the iPhone
set first. Render them with

```sh
swift .claude/skills/app-store-screenshots/scripts/render.swift creatives
```

It writes `.claude/screenshots/creatives/<id>.png`, and for each creative with `video` set, a 10-second
`<id>.mov` loop in which the field of keys drifts. The video takes about two minutes. Check each file in
App Store Connect's preview before you submit it, since the header's crop changes with the device.

## Troubleshooting

- A tap that lands before a sheet finishes opening does nothing: take a screenshot before the next tap.
- If a screen keeps the old orientation's layout after a rotation, relaunch the app with
  `xcrun simctl launch --terminate-running-process <UDID> com.raulriera.pubkey`.
- A Face ID prompt: match it with `xcrun devicectl device simulate biometrics --device <UDID> --success`.
