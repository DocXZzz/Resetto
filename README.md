# Resetto

A macOS menu bar app that shows your Claude Code usage limits at a glance.

## What it shows

- Menu bar label such as `42% · 2h13m`: current usage and time until reset. At normal levels it starts with a small pixel icon that empties as the quota is used.
- A pixel art scene at the top of the panel. The picture shows the session quota left, and the digits underneath show percent used and time until reset. A character falls drowsy and then asleep as the session or weekly limit fills up.
- Session (5-hour) and weekly limits, each with its reset time.
- Today: tokens and messages, read from local Claude Code logs in `~/.claude/projects` only. Today covers Claude Code only, not claude.ai or desktop chat.

### Settings

The gear in the panel footer opens a settings page (⌘,). Esc or the back button returns to the panel.

- Theme: MP potion or Moon. The choice applies at once, to the scene and the menu bar icon.
- Motion: animates the scene while the panel is open, and stops when it closes. It stays still when Reduce Motion is on in System Settings.
- Launch at login: works once the app is in `/Applications`.

## Requirements

- macOS 26
- Claude Pro subscription, with Claude Code installed and signed in (`claude` on PATH in a standard location, e.g. Homebrew or the native installer)

## Install

1. Download `Resetto-<version>.zip` from the [latest release](https://github.com/SukritLove/resetto/releases/latest).
2. Unzip it and move `Resetto.app` to `/Applications`.
3. Open the app. macOS blocks it on first launch because the app is not notarized. Click Done.
4. Open System Settings → Privacy & Security, scroll down, click **Open Anyway** and confirm with your password.
5. If a Keychain prompt appears, choose **Always Allow**.

The icon appears in the menu bar. Turn on Launch at login in Settings (⌘,) if you like.

Terminal alternative to steps 3–4:

```sh
xattr -dr com.apple.quarantine /Applications/Resetto.app
```

### Update

Download the new zip and replace `Resetto.app` in `/Applications`. macOS may ask you to repeat step 4.

## Build from source

Extra requirement: Swift 6.4 toolchain (Xcode 27).

Build and test:

```sh
swift build -Xswiftc -warnings-as-errors
swift test -Xswiftc -warnings-as-errors
```

Bundle, then open:

```sh
scripts/bundle.sh
open build/Resetto.app
```

The bundle is ad-hoc signed. To sign with your own certificate, pass its SHA-1 from `security find-identity -v -p codesigning` as `CODESIGN_IDENTITY=<sha1> scripts/bundle.sh`.

Copy `build/Resetto.app` to `/Applications`. Launch at login works from there.

## Keychain access

The app reads the Claude Code OAuth credentials from the login Keychain item `Claude Code-credentials`, using `/usr/bin/security`. It never writes to the Keychain itself.

When the access token has expired, the app runs the installed `claude` CLI so the CLI renews its own token. The CLI runs headless, in a clean environment and a temporary working directory, with a 60 s timeout, at most once per 10 minutes.

A Keychain prompt may appear on first run. Choose Always Allow.

## Caveat

Usage data comes from an unofficial, undocumented endpoint, `api.anthropic.com/api/oauth/usage`. It may change or stop working at any time.

## Privacy

The token is never logged. It is sent only to `api.anthropic.com`.

## Disclaimer

Resetto is an independent project. It is not affiliated with, endorsed by, or sponsored by Anthropic. Claude and Claude Code are trademarks of Anthropic. Use at your own risk.

## License

MIT. See [LICENSE](LICENSE).
