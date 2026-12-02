---
name: app-store-screenshots
description: Capture the app in the simulator and render the App Store screenshots from slides.json. Use to make, update, or add App Store screenshots.
---

# App Store screenshots

[slides.json](slides.json) lists each slide: headline, subhead, layout, and the captures it shows.
[template.html](template.html) draws a slide: dark background, headline, device frame, and fade.
To change words, edit `slides.json` and render again. To add a slide, add it there and add its
capture step below.

Work in `.claude/screenshots/<device>/` from the repository root. Git ignores it.

## Rules

- Never tap Review, Send, or Confirm. The dev wallet opens on mainnet.
- Never show, print, paste, or copy the Helius key or the recovery phrase. Only
  [scripts/type-key.py](scripts/type-key.py) types the key.
- Don't use a simulator that another session is testing on: check `pgrep -fl "xcodebuild test"`.

## Capture

1. Find the simulators with `xcrun simctl list devices available`. For `iphone`, use the regular
   iPhone whose screenshots are 1206 × 2622.
2. Build and install the Debug app:

   ```sh
   xcodebuild -project Pubkey.xcodeproj -scheme Pubkey -configuration Debug \
     -destination "id=<UDID>" -derivedDataPath .claude/screenshots/build build
   xcrun simctl install <UDID> .claude/screenshots/build/Build/Products/Debug-iphonesimulator/Pubkey.app
   ```

3. Run `bash .claude/skills/app-store-screenshots/scripts/prepare-simulator.sh <UDID>`. It sets dark
   mode and a 9:41 status bar, and restarts the app with only the dev wallet.
4. Open each screen and save it with
   `xcrun simctl io <UDID> screenshot .claude/screenshots/<device>/captures/<capture>.png`:

   | Capture | Screen |
   | --- | --- |
   | `theme-original` | Settings › Appearance, with Original selected, in light mode: `xcrun simctl ui <UDID> appearance light` before you capture, `dark` after. |
   | `theme-solana` | Select Solana on the same screen. Keep Solana for the other captures. |
   | `security` | Settings › Security & Privacy. |
   | `rpc` | Settings › RPC, with Solana selected. |
   | `portfolio` | First choose RPC › Helius, focus the key field, show the on-screen keyboard, and run `python3 -I .claude/skills/app-store-screenshots/scripts/type-key.py <UDID>`. Confirm, then hide the keyboard. Then Portfolio › Add Token: save the Mac clipboard, put `FoXyMu5xwXre7zEoSvzViRk3nGawHUp9kUh97y2NDhcq` on both `pbcopy` and `xcrun simctl pbcopy <UDID>` (the simulator syncs with the Mac), wait until `xcrun simctl pbpaste <UDID>` returns it, tap Paste, and restore the Mac clipboard. Check the preview says Famous Fox Federation, and confirm. Capture the Portfolio. |
   | `private-balance` | Portfolio › SOL › Turn On Private Balance. It only reads the recovery phrase and saves keys on the device. Scroll until the Private Balance section shows. |
   | `cash-code` | Send Privately › Send with a Cash Code › type 0.001. Then go back. |

5. Restore the simulator:

   ```sh
   xcrun simctl status_bar <UDID> clear
   xcrun simctl ui <UDID> appearance light
   ```

## Render

```sh
swift .claude/skills/app-store-screenshots/scripts/render.swift <device> .claude/screenshots
```

It writes `.claude/screenshots/<device>/output/<slide id>.png` at the device's App Store size, with no
transparency. Check each slide before you upload it.

## Troubleshooting

- AXe needs a Developer folder with SimulatorKit in PrivateFrameworks. `type-key.py` makes one in
  `~/Library/Caches/app-store-screenshots/`.
- If AXe taps stop reaching the app, shut down and boot the simulator.
- A Face ID prompt: match it with
  `xcrun simctl spawn <UDID> notifyutil -p com.apple.BiometricKit_Sim.pearl.match`.
