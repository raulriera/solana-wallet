---
name: release
description: Cut a Pubkey release. Tags the latest origin/main as vX.Y.Z, which starts the Xcode Cloud Release workflow, then drafts the GitHub release after the on-device checks. Use only when the user types /release.
disable-model-invocation: true
argument-hint: [major|minor|patch]
allowed-tools: Bash(git *), Bash(perl *), Bash(xcrun *), Bash(pgrep *), Bash(gh release *), Read, Write, Agent
---

# Release

A release is an annotated `vX.Y.Z` tag on `origin/main`. Pushing it starts the Xcode Cloud **Release** workflow: `ci_scripts/ci_post_clone.sh` sets `MARKETING_VERSION` from the tag, the archive uploads to App Store Connect, and `ci_scripts/ci_post_xcodebuild.sh` copies the tag message to TestFlight's What to Test. The repository keeps `MARKETING_VERSION = 0.0.0` and never gets a version commit.

## Pre-flight

- Branch: !`git branch --show-current`
- Working tree: !`git status --porcelain`

## Phase 1: Prepare

### 1. Check the checkout

Stop if the working tree is not empty or the branch is not `main`. Then:

```bash
git fetch origin main --tags
git rev-parse main origin/main
```

Stop if the two commits differ, and ask the user to update `main`. Never pull, reset, or rebase it yourself.

### 2. Find the next version

```bash
git describe --tags --match 'v[0-9]*' --abbrev=0 origin/main
```

- No tag: the release is `v0.1.0`, whatever the argument.
- Otherwise, bump the latest tag with `$ARGUMENTS` (default `minor`):

| Argument | Bump | Example |
|----------|------|---------|
| `major` | X+1.0.0 | 0.4.1 → 1.0.0 |
| `minor` (default) | X.Y+1.0 | 0.4.1 → 0.5.0 |
| `patch` | X.Y.Z+1 | 0.4.1 → 0.4.2 |

Betas stay at 0.x. `major` from 0.x is the 1.0.0 App Store launch.

### 3. List what ships

Skip this step for the first release. Otherwise:

```bash
git log {latest-tag}..origin/main --format='- %s' --no-merges
```

Stop if the list is empty.

### 4. Run the tests

Use the booted regular iPhone simulator from `xcrun simctl list devices available`, never the iPhone Duo or an iPad. If none or several fit, ask which. Stop if `pgrep -fl 'xcodebuild.*test'` shows another test run.

The UI plan needs `Configuration/Local.xcconfig` with `HELIUS_API_KEY` and `DEVNET_TEST_SEED`, and a funded dev wallet. Stop if the file is missing.

Run each plan once, Unit first. Put the logs and result bundles in your scratchpad directory. Before the UI plan, start this log stream into a scratchpad file, and stop it after the run:

```bash
xcrun simctl spawn {udid} log stream --style compact --level debug --predicate 'process == "Pubkey" OR subsystem == "com.apple.network" OR subsystem == "com.apple.CFNetwork"'
```

```bash
set -o pipefail; perl -e 'alarm shift; exec @ARGV' 600 xcodebuild test -project Pubkey.xcodeproj -scheme Pubkey -testPlan Unit -parallel-testing-enabled NO -destination 'platform=iOS Simulator,id={udid}' -resultBundlePath {scratchpad}/unit.xcresult 2>&1 | tee {scratchpad}/unit.log | xcsift -f toon -w
set -o pipefail; perl -e 'alarm shift; exec @ARGV' 1200 xcodebuild test -project Pubkey.xcodeproj -scheme Pubkey -testPlan UI -parallel-testing-enabled NO -destination 'platform=iOS Simulator,id={udid}' -resultBundlePath {scratchpad}/ui.xcresult 2>&1 | tee {scratchpad}/ui.log | xcsift -f toon -w
```

The Unit plan skips exactly 3 opt-in tests. Any failure, timeout, or other skip stops the release. Report the cause from the log stream and `xcrun xcresulttool get test-results test-details`. Never rerun a failed test. Strip URLs from log lines you print, since they can hold the API key. If `xcodebuild` hangs in `simctl diagnose` after the tests, kill that process.

### 5. Write the notes

Use the Agent tool with `model: "haiku"`. Give it the list from step 3, or for the first release the Features section of `README.md`, with this prompt:

> Write release notes for testers of Pubkey, a Solana wallet for iPhone and iPad.
> - First release: a short intro that says what the app does and what to try first.
> - Later releases: turn the commits into notes under the lines `New`, `Improved`, and `Fixed`. Leave out empty sections. Put a blank line between sections, and start each item with `- `.
> - One short, plain sentence per item, for people who use the app: no jargon, code names, file names, or pull request numbers.
> - No `#` headings, no other Markdown, and no attribution.
> - If nothing changes for people who use the app, write only: Bug fixes and performance improvements.
> - At most 4,000 characters. Output only the notes.

### 6. Confirm

Show this and wait for a yes:

```
Release v{version}
Commit: {short-sha} {subject}
Tests: Unit {count} passed (3 opt-in tests did not run), UI {count} passed

{notes}

Tag and push v{version}?
```

If the user changes the notes, show them again. Without a yes, stop.

## Phase 2: Push

### 7. Tag and push

Write the approved notes to a file in your scratchpad directory, then:

```bash
git tag -a v{version} --cleanup=verbatim -F {notes-file} origin/main
git push origin v{version}
```

`--cleanup=verbatim` keeps the notes exactly as approved. The push starts the Release workflow.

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

- Commit, push, or change `main`, or set `MARKETING_VERSION` in the repository.
- Tag a commit other than `origin/main`, or tag before the tests pass and the user says yes.
- Move, delete, or force-push a pushed tag.
- Commit notes files or a `TestFlight/` folder.
- Skip the dogfood gate, or draft the GitHub release before the user confirms the checks.
- Publish the GitHub release.
- Add AI attribution to the tag, the notes, or the release.
