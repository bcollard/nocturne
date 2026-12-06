# Nocturne

Nocturne is an open-source menu bar app that keeps your Mac awake. Click the
moon, pick "Stay Awake" or a duration, and the Mac will not idle-sleep until the
session ends.

No triggers, no mouse jiggling, no statistics.

- Menu bar only: no Dock icon, no windows.
- Indefinite sessions, or 15 min / 30 min / 1 h / 2 h / 4 h / 8 h.
- Optional: keep the display on too.
- Optional: keep the Mac awake with the lid closed (one-time helper approval).
- Optional: a sound when a session starts and when it ends.
- Optional: time remaining in the menu bar, end the session on low battery.
- Optional: start a session at launch, open at login.
- No Accessibility or other privacy permission, no network access.

Requires macOS 14 or later. Releases are universal (Apple silicon and Intel).

Website: <https://nocturne.runlocal.dev/>

## Install with Homebrew

```sh
brew tap bcollard/nocturne
brew trust --tap bcollard/nocturne   # Homebrew 6.0+ requires trusting third-party taps
brew install --cask nocturne
```

Or download the zip from the [releases page](https://github.com/bcollard/nocturne/releases).

## Build and run

Swift Package Manager builds it and a `Makefile` assembles the app bundle. No
Xcode project.

```sh
git clone https://github.com/bcollard/nocturne.git
cd nocturne
make run          # build, bundle into dist/, and launch
```

| Target           | What it does                                           |
| ---------------- | ------------------------------------------------------ |
| `make build`     | Compile the executable only                            |
| `make test`      | Run the unit tests                                     |
| `make app`       | Assemble `dist/Nocturne.app`                           |
| `make run`       | `make app`, then relaunch it                           |
| `make install`   | Copy the bundle into `/Applications`                   |
| `make uninstall` | Remove it from `/Applications`                         |
| `make notarize`  | Sign, notarize and staple for distribution             |
| `make release VERSION=x.y.z` | Universal + notarized + `dist/Nocturne-x.y.z.zip` and checksum |
| `make clean`     | Delete `.build/` and `dist/`                           |

The app icon is generated from `Tools/make_icon.swift`, so the repository
carries no binary assets.

## Menu

| Item                       | Effect                                                    |
| -------------------------- | --------------------------------------------------------- |
| Stay Awake (`S`)           | Start an indefinite session                               |
| Allow Sleep (`S`)          | End the running session                                   |
| Stay Awake For             | Start a timed session                                     |
| Keep Display On            | Also stop the display from sleeping (applies at once)     |
| Keep Awake with Lid Closed | Also stop lid-close sleep while a session runs (see below)|
| Settings > Show Time in Menu Bar | Remaining time next to the moon                     |
| Settings > Sound When a Session Starts / Ends | `Pop` on start, `Glass` on end (on by default) |
| Settings > End on Low Battery | End the session on battery at 10 / 20 / 30 / 50 %      |
| Settings > Stay Awake at Launch | Start an indefinite session whenever Nocturne opens  |
| Settings > Open at Login   | Register Nocturne as a login item                         |

The icon is `moon.zzz` when sleep is allowed and a filled moon with stars while a
session runs.

## How it works

Nocturne holds an IOKit power assertion, the same mechanism `caffeinate` uses:

| Setting            | Assertions held                                           |
| ------------------ | --------------------------------------------------------- |
| Default            | `PreventUserIdleSystemSleep`                              |
| Keep Display On    | `PreventUserIdleSystemSleep` + `PreventUserIdleDisplaySleep` |

The kernel releases an assertion when the owning process exits, so a crash or
force-quit cannot leave the Mac stuck awake. Check what is held at any time:

```sh
pmset -g assertions | grep Nocturne
```

### Lid closed

Power assertions do not stop the sleep that closing the lid triggers, unless the
Mac runs on power with an external display (clamshell mode). Only
`pmset disablesleep 1` does, and it needs root. With **Keep Awake with Lid
Closed** on, Nocturne asks a small root helper, `NocturneHelper`, to run it while
a session runs:

- The helper is a launchd daemon inside the app bundle, registered through
  `SMAppService`. The first time, macOS asks you to allow it in System Settings >
  General > Login Items & Extensions. No password prompt after that.
- It accepts connections only from Nocturne signed by the same team, and runs
  exactly one command: `pmset -a disablesleep 0|1`.
- It turns lid sleep back on when the session ends, when Nocturne quits or
  crashes (the XPC connection drops), and at boot if a marker file says it was
  left off.
- Settings > Remove Lid-Closed Helper unregisters it.

A Mac working in a closed bag gets hot. Use End on Low Battery with it.

Nocturne is not sandboxed: macOS only lets a sandboxed app register a sandboxed
daemon, and `pmset` needs root.

### Limits
- **Chat apps may still show you as away.** They watch for input events, not
  sleep. Nocturne does not move the mouse.
- **The screen saver and lock** follow their own timers. With "Keep Display On"
  the display stays on, but a screen saver set to a shorter delay can still start.

[docs/how-amphetamine-works.md](docs/how-amphetamine-works.md) has the research
behind these choices: what Amphetamine does, and what Nocturne leaves out.

## Privacy

Nocturne stores a few settings in `~/Library/Preferences/io.github.bcollard.Nocturne.plist`. The helper keeps one marker file in `/Library/Application Support/io.github.bcollard.Nocturne/` while lid sleep is off. Nocturne makes no
network connections and reads no files.

## Releasing

Push a tag like `v1.0.0`. `.github/workflows/release.yaml` builds a universal,
signed, notarized app, publishes the GitHub release and updates the cask in
`bcollard/homebrew-nocturne`. It needs these repository secrets:

| Secret                      | Content                                              |
| --------------------------- | ---------------------------------------------------- |
| `DEVELOPER_ID_P12_BASE64`   | Developer ID Application certificate + key, base64   |
| `DEVELOPER_ID_P12_PASSWORD` | Password of that `.p12`                              |
| `NOTARY_APPLE_ID`           | Apple ID used for notarization                       |
| `NOTARY_TEAM_ID`            | Team ID                                              |
| `NOTARY_PASSWORD`           | App-specific password for that Apple ID              |
| `HOMEBREW_TAP_TOKEN`        | Token with write access to `bcollard/homebrew-nocturne` |

`packaging/nocturne.rb` is the starting cask for the tap repository.

## License

MIT. See [LICENSE](LICENSE).
