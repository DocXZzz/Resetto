<div align="center">

# Resetto

**Know when your Claude Code limit runs out, before it does.**

A tiny pixel-art world in your macOS menu bar that shows how much Claude you have left and when it comes back.

[**Download**](https://github.com/DocXZzz/resetto/releases/latest) · [Install](#install) · [How it works](#how-resetto-gets-your-usage) · [Privacy](#privacy)

<img src="docs/images/panel.png" width="688" alt="Two Resetto panels in pixel art. MP potion theme: 42% used, resets in 2h13m, and a wizard beside a half-full potion says: Plenty of mana left. Moon theme: 78% used, and a drowsy rabbit under a crescent moon warns: The moon is thinning.">

</div>

## Why Resetto

You are deep in a refactor and Claude stops: limit reached. Resetto keeps the number in sight, so you can pace a session, finish the important part first, or plan a break around the reset.

- **One glance.** `42% · 2h13m` in the menu bar: how much is used, and how long until reset. No need to stop and type `/usage`.
- **Costs no quota.** Checking your usage makes no model call and spends no tokens.
- **Private by design.** Resetto reads no token, never touches the Keychain and opens no network connection of its own. It asks the Claude Code you already have.
- **Fun to look at.** Your quota is a potion, a moon, a bath or a cherry tree, and someone lives next to it and tells you how it is going. The whole panel is pixel art, with its own colors for each theme.

## Watch your session drain

<div align="center">
<img src="docs/images/session.gif" width="624" alt="Animation of a session going from 0% to 100% used. The potion empties and the moon wanes while the wizard and the rabbit get drowsy and fall asleep.">
</div>

| Theme | Quota left | Time until reset | Your companion |
|---|---|---|---|
| **MP potion** | The potion in the flask | The campfire | A wizard |
| **Moon** | The lit part of the moon | The ring around it | A rabbit |
| **Rubber duck** | The water in the tub | The candle | A duck |
| **Sakura** | The blossoms, one for each percent | The lanterns | A cat |

Your companion gets drowsy at 75% and falls asleep at 90%, for the session or the weekly limit, whichever is worse. When the session resets, the picture fills up again.

## What it shows

- **Menu bar:** current usage and time until reset. At normal levels it starts with a small pixel icon that empties as the quota is used.
- **Session (5-hour) and weekly limits**, each with its reset time. Ten small potions, moons, ducks or blossoms show how much of the week is left.
- **Today:** tokens and messages, read from local Claude Code logs in `~/.claude/projects` only. Today covers Claude Code only, not claude.ai or desktop chat.

### Settings

The gear in the panel footer opens a settings page (⌘,). Esc or the back button returns to the panel.

- Theme: MP potion, Moon, Rubber duck or Sakura. The choice applies at once, to the scene and the menu bar icon.
- Motion: animates the scene while the panel is open, and stops when it closes. It stays still when Reduce Motion is on in System Settings.
- Launch at login: works once the app is in `/Applications`.
- Live updates from Claude Code CLI: Connect (optional) refreshes the numbers after every message in Claude Code in Terminal. Move the app to `/Applications` first. See [How Resetto gets your usage](#how-resetto-gets-your-usage).

## Requirements

- macOS 26 on a Mac with Apple silicon (Intel Macs are not supported)
- Claude subscription (Pro or Max), with the Claude Code command-line tool installed and signed in. The Claude desktop app alone is not enough. Resetto finds `claude` in `~/.local/bin`, `~/.claude/local`, `/opt/homebrew/bin` or `/usr/local/bin` (native installer, Homebrew).

## Install

1. Download `Resetto-<version>.zip` from the [latest release](https://github.com/DocXZzz/resetto/releases/latest).
2. Unzip it and move `Resetto.app` to `/Applications`.
3. Open the app. macOS blocks it on first launch because the app is not notarized. Click Done.
4. Open System Settings → Privacy & Security, scroll down, click **Open Anyway** and confirm with your password.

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

The pixel font in `Resources/Fonts` is drawn by `scripts/pixel-font.mjs`. Run it with Node only if you change the letters.

Bundle, then open:

```sh
scripts/bundle.sh
open build/Resetto.app
```

The bundle is ad-hoc signed. To sign with your own certificate, pass its SHA-1 from `security find-identity -v -p codesigning` as `CODESIGN_IDENTITY=<sha1> scripts/bundle.sh`.

Copy `build/Resetto.app` to `/Applications`. Launch at login works from there.

## How Resetto gets your usage

Resetto reads no token, never touches the Keychain and opens no network connection. It uses two local sources, both written by your own, unmodified Claude Code.

- **`/usage` (always on).** Every 5 minutes, when you open the panel, and when you press Refresh, Resetto runs `claude -p "/usage"` headless: no model call, no tokens, about 1–2 s. The run uses a clean environment, an empty working folder and a 60 s timeout. Then Resetto reads the usage numbers Claude Code cached in `~/.claude.json`. Only the account id and that usage cache are read from the file; your email and name in it are ignored and never logged. The numbers cover all your Claude use, desktop app included, as long as the `claude` command is installed.
- **Live updates from Claude Code CLI (optional).** Settings → **Connect** adds a status line to `~/.claude/settings.json` (a backup is saved first, and a status line you already have is never replaced). After each message in Claude Code in Terminal, Claude Code runs `Resetto --statusline`, which saves only the two limit windows and the time to `~/Library/Application Support/Resetto/statusline.json`. The Claude desktop app does not run status lines. **Disconnect** removes only that entry. Your other settings keep their values, but the file is rewritten, so key order and indentation may change; `~/.claude/settings.json.resetto-backup` keeps the file as it was before the first change.

When both sources have a number for a limit, the window with the later reset time wins; inside the same window the higher value wins. The footer shows the age of the numbers ("Updated 2 hr ago"). If you are offline, Claude Code serves its last cached numbers and the footer shows their real age.

## Caveats

Usage data comes from Claude Code's own cache and from `claude -p "/usage"`. Neither is documented, so they may change at any time. If the format changes, Resetto shows "Usage data format changed" until it is updated.

- Resetto starts Claude Code with `--setting-sources project`, which keeps your hooks out of the run. It also skips the `env` block of your user settings (a proxy or a custom base URL, for example), so with those you may see only cached numbers.
- `claude` installed through nvm or another Node version manager is not found. Use the native installer or Homebrew.

> [!NOTE]
> Resetto never uses your Claude Code OAuth token. It runs your own Claude Code, which fetches the usage numbers as it does when you type `/usage`. Running `/usage` headless like this is not a documented use. Read Anthropic's [legal and compliance page](https://code.claude.com/docs/en/legal-and-compliance) and decide whether it fits your plan's terms.

## Privacy

Resetto never sees your Claude credentials and sends nothing anywhere. It reads `~/.claude.json` (account id and usage cache only), the local logs in `~/.claude/projects` (for Today), and its own `statusline.json` (limit windows and a timestamp, nothing else from Claude Code). The `claude` command that Resetto starts talks to Anthropic as usual.

## Disclaimer

Resetto is an independent project. It is not affiliated with, endorsed by, or sponsored by Anthropic. Claude and Claude Code are trademarks of Anthropic. Use at your own risk.

## License

MIT. See [LICENSE](LICENSE).
