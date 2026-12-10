# ClaudeUsage

A macOS menu bar app that shows your Claude usage at a glance.

## What it shows

- Menu bar label such as `42% · 2h13m`: current usage and time until reset.
- Session (5-hour) and weekly limits, each with its reset time.
- Today: tokens and messages, read from local Claude Code logs in `~/.claude/projects` only. Today covers Claude Code only, not claude.ai or desktop chat.

## Requirements

- macOS 26
- Swift 6.4 toolchain (Xcode 27)
- A code-signing identity
- Claude Pro subscription, with Claude Code installed and signed in (`claude` on PATH in a standard location, e.g. Homebrew or the native installer)

## Build and test

```sh
swift build -Xswiftc -warnings-as-errors
swift test -Xswiftc -warnings-as-errors
```

## Run

Find your signing identity SHA-1:

```sh
security find-identity -v -p codesigning
```

Bundle, then open:

```sh
CODESIGN_IDENTITY=<sha1> scripts/bundle.sh
open build/ClaudeUsage.app
```

## Install

Copy `build/ClaudeUsage.app` to `/Applications`. Launch at login works from there.

## Keychain access

The app reads the Claude Code OAuth credentials from the login Keychain item `Claude Code-credentials`, using `/usr/bin/security`. It never writes to the Keychain itself.

When the access token has expired, the app runs the installed `claude` CLI so the CLI renews its own token. The CLI runs headless, in a clean environment and a temporary working directory, with a 60 s timeout, at most once per 10 minutes.

A Keychain prompt may appear on first run. Choose Always Allow.

## Caveat

Usage data comes from an unofficial, undocumented endpoint, `api.anthropic.com/api/oauth/usage`. It may change or stop working at any time.

## Privacy

The token is never logged. It is sent only to `api.anthropic.com`.
