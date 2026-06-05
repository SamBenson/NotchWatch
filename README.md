# NotchWatch

Get notified in your MacBook's notch when **Claude Code** finishes a task or needs your input.

NotchWatch is a tiny, native macOS menu-bar-less app that lives in the notch. When a Claude Code session stops or asks for input, a toast slides down out of the notch showing the project and the last message. Click it to jump straight back to that terminal.

- 🟢 **Done** — Claude finished and is waiting; shows its last line.
- 🔵 **Needs input** — Claude is asking you something.
- Click a toast to **focus the terminal** running that session.
- Hover to keep toasts open while you read; they auto-dismiss after 10s otherwise.
- Lives in the menu bar (a small bell icon) with **Open at Login** and **Quit** — otherwise stays out of the way in the notch.

Works on any Mac (the toasts render at the top-center of the screen even without a physical notch).

## Install

### Option A — Download a release (recommended)

1. Download `NotchWatch.zip` from the [latest release](../../releases/latest).
2. Unzip and drag **NotchWatch.app** to your `Applications` folder.
3. Open it. The build is signed and notarized by Apple, so it launches without warnings.

NotchWatch adds itself to your login items on first launch so it's there every time you log in. Toggle this any time from the menu bar bell icon (**Open at Login**) or in **System Settings → General → Login Items**.

**To quit it:** click the menu bar bell icon → **Quit NotchWatch**.

### Option B — Build from source

Requires the Swift toolchain (Xcode or the Command Line Tools).

```bash
git clone https://github.com/SamBenson/NotchWatch.git
cd NotchWatch
./build-app.sh            # builds & ad-hoc signs into ~/Applications/NotchWatch.app
open ~/Applications/NotchWatch.app
```

## How it works

On first launch NotchWatch sets up two [Claude Code hooks](https://docs.claude.com/en/docs/claude-code/hooks) for you (idempotently):

- It writes `~/.claude/notchwatch/emit.sh`, a small script that appends each hook payload as one JSON line to `~/.claude/notchwatch/events.jsonl`.
- It merges `Stop` and `Notification` hook entries into `~/.claude/settings.json` that call that script.

The app then watches `events.jsonl` (via a filesystem event source, no polling) and renders a toast for each new `Stop` / `Notification` event. Nothing leaves your machine — there's no network access at all.

To remove the hooks, delete the `Stop`/`Notification` entries that reference `notchwatch/emit.sh` from `~/.claude/settings.json` and remove `~/.claude/notchwatch/`.

## Releasing (maintainers)

```bash
# one-time: store an app-specific password for the notary service
xcrun notarytool store-credentials notarytool \
    --apple-id "you@example.com" --team-id "TEAMID"

# build universal + sign + notarize + staple + zip
SIGN="Developer ID Application: Your Name (TEAMID)" ./release.sh

# attach the artifact to a GitHub release
gh release create v1.0.0 NotchWatch.zip --title "v1.0.0" --generate-notes
```

## Requirements

- macOS 14 (Sonoma) or later
- [Claude Code](https://docs.claude.com/en/docs/claude-code)

## License

[MIT](LICENSE)
