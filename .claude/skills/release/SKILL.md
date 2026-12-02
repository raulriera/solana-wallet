---
name: release
description: Cut a Pubkey release. Tags the latest origin/main as vX.Y.Z, which starts the Xcode Cloud Release workflow, then drafts the GitHub release after the on-device checks. With dry-run, it runs every check but tags, pushes, and drafts nothing. Use only when the user types /release.
disable-model-invocation: true
argument-hint: [major|minor|patch] [dry-run]
allowed-tools: Bash(git status --porcelain), Bash(git fetch origin main --tags), Bash(git rev-parse HEAD origin/main), Bash(git describe *), Bash(git log *), Bash(git tag -a v*), Bash(git push origin v*), Bash(xcrun simctl list *), Bash(xcrun simctl spawn *), Bash(xcrun xcresulttool *), Bash(pgrep *), Bash(wc -m *), Bash(gh release create v*), Read, Write, Agent
---

# Release

A release is an annotated `vX.Y.Z` tag on `origin/main`. Pushing it starts Xcode Cloud's Release workflow, which takes the version from the tag name and TestFlight's What to Test from the tag message.

With `dry-run` in `$ARGUMENTS`, every step runs through the confirm, and the tag, push, and draft commands are only printed.

## Pre-flight

- Working tree: !`git status --porcelain`

## Phase 1: Prepare

### 1. Check the checkout

```bash
git fetch origin main --tags && git rev-parse HEAD origin/main && git describe --tags --match 'v[0-9]*' --abbrev=0 HEAD
```

Stop if the working tree is not empty or the two commits differ, and ask the user to fix it. Never pull, reset, or rebase yourself. In a dry-run, two different commits are a warning, not a stop. The last line is the latest release tag; an error there means no release exists yet.

### 2. Find the next version

- No tag: release `v0.1.0`, skip step 3, and give step 5 the Features section of `README.md`.
- Otherwise, bump the latest tag by the bump in `$ARGUMENTS` (`major`, `minor` by default, or `patch`) and zero the lower parts: 0.4.1 becomes 1.0.0, 0.5.0, or 0.4.2. Betas stay at 0.x until the 1.0.0 launch.

### 3. List what ships

```bash
git log {latest-tag}..HEAD --format='- %s' --no-merges
```

Stop if the list is empty.

### 4. Run the tests

Use the booted regular iPhone simulator, as [references/testing.md](../../../references/testing.md) says; if none or several are booted, ask which. Stop if `pgrep -fl 'xcodebuild.*test'` shows another test run. The UI plan needs the setup in [App/Tests/UI/README.md](../../../App/Tests/UI/README.md); stop if `Configuration/Local.xcconfig` is missing.

Before the UI plan, start this log stream into a scratchpad file, and stop it after the run:

```bash
xcrun simctl spawn {udid} log stream --style compact --level debug --predicate 'process == "Pubkey" OR subsystem == "com.apple.network" OR subsystem == "com.apple.CFNetwork"'
```

Run `Unit` with a 600-second limit, then `UI` with a 1200-second limit, each once, writing to your scratchpad directory:

```bash
rm -rf {scratchpad}/{plan}.xcresult; set -o pipefail; perl -e 'alarm shift; exec @ARGV' {seconds} xcodebuild test -project Pubkey.xcodeproj -scheme Pubkey -testPlan {plan} -parallel-testing-enabled NO -collect-test-diagnostics never -destination 'platform=iOS Simulator,id={udid}' -resultBundlePath {scratchpad}/{plan}.xcresult 2>&1 | tee {scratchpad}/{plan}.log | xcsift -f toon -w
```

Only the opt-in tests that need `BIOMETRIC_TEST_STATE` or `VERIFY_RETAINED_WALLET` may skip. Any failure, timeout, or other skip stops the release: report the cause from the log stream and `xcrun xcresulttool get test-results test-details`, and never rerun. Strip URLs from log lines you print, since they can hold the API key.

### 5. Write the notes

Use the Agent tool with `model: "haiku"`. Give it the list from step 3, or the README Features section, with this prompt:

> Write release notes for testers of Pubkey, a Solana wallet for iPhone and iPad.
> - First release: a short intro that says what the app does and what to try first.
> - Later releases: turn the commits into notes under the lines `New`, `Improved`, and `Fixed`. Leave out empty sections. Put a blank line between sections, and start each item with `- `.
> - One short, plain sentence per item, for people who use the app: no jargon, code names, file names, or pull request numbers.
> - No `#` headings, no other Markdown, and no attribution.
> - If nothing changes for people who use the app, write only: Bug fixes and performance improvements.
> - At most 4,000 characters. Output only the notes.

Write the notes to a file in your scratchpad directory. If `wc -m < {notes-file}` is over 4,000, ask the agent to shorten them.

### 6. Confirm

Show this and wait for a yes:

```
Release v{version}
Commit: {short-sha} {subject}
Tests: Unit {passed} passed, {skipped} opt-in skipped; UI {passed} passed

{notes}

Tag and push v{version}?
```

If the user changes the notes or the bump, update the notes file, check its length again, and show this again. Without a yes, stop. In a dry-run, end with `Dry run: nothing is tagged or pushed.` instead of the question, and go on to step 7 without waiting.

## Phase 2: Push

### 7. Tag and push

`--cleanup=verbatim` keeps the notes file exactly as approved:

```bash
git tag -a v{version} --cleanup=verbatim -F {notes-file} HEAD
git push origin v{version}
```

In a dry-run, print these two commands and the Phase 3 command with their real values, run none of them, and stop here.

## STOP: Dogfood gate

Tell the user, then wait:

```
v{version} is pushed. Xcode Cloud's Release workflow is building it.
The GitHub release is not drafted yet.

When the build is in TestFlight, on a real device:
□ Answer the export compliance questions in App Store Connect, if it asks.
□ Scan a Cash Code with the camera and redeem it.
□ Show a recovery phrase with real Face ID or the passcode.
□ Open each tab, then send a small amount. Face ID signs it, and nothing crashes.
□ Move the build to your external TestFlight group.

Tell me when the checks pass, and I'll draft the GitHub release.
```

If the Xcode Cloud build fails, fix it on `main` and release the next patch.

## Phase 3: Draft the GitHub release

After the user confirms the checks:

```bash
gh release create v{version} --draft --verify-tag --notes-from-tag --title "Pubkey {version}"
```

Then tell the user: "Draft saved. Publish it on GitHub when the build is out."

## Never

- Commit anything, or change `main`.
- Move, delete, or force-push a pushed tag.
- Publish the GitHub release.
- Tag, push, or draft anything in a dry-run.
- Add AI attribution to the tag, the notes, or the release.
