# How Amphetamine keeps a Mac awake

Research notes that shaped Nocturne's design. Taken from the shipped
Amphetamine binary (universal Mach-O, arm64 slice, SHA-256
`19402c33…6fc303eef`) by reading its imported symbols, linked frameworks and
embedded strings. No decompilation was done, so call order and conditions are
inferred from names, not observed.

## Mechanisms found

| Mechanism | Evidence in the binary | Role |
| --- | --- | --- |
| IOKit power assertions | Imports `IOPMAssertionCreateWithName`, `IOPMAssertionRelease`, `IOPMCopyAssertionsByProcess`. Strings `PreventUserIdleSystemSleep`, `PreventUserIdleDisplaySleep`. | The core of every session. Same API as `caffeinate`. |
| Synthetic mouse movement | Imports `CGEventCreateMouseEvent`, `CGEventPost`, `CGEventSourceSecondsSinceLastEventType`, `AXIsProcessTrustedWithOptions`. Settings `pSess_MoveMouse`, `pSess_MoveMouseInterval`, `pSess_MoveMouseInactDelay`. | Optional. Moves the cursor after a period of inactivity so apps that track presence (chat status, remote sessions) see activity. Needs Accessibility. |
| Closed-display mode | Strings `createClosedDisplayModeEnhancerFile`, `Checking for Amphetamine Enhancer...`, `pmset -g \| awk '/SleepDisabled/{print $2}'`, `ioreg -r -k AppleClamshellState`. | Optional. Assertions do not stop lid-close sleep on battery. Amphetamine writes a marker file that the separate, root-installed "Amphetamine Enhancer" helper watches; the helper toggles `pmset disablesleep`. The app itself only reads `pmset -g`. |
| Shell commands | `NSTask` with `/bin/sh`, `/bin/bash`, `/bin/zsh`; `pmset -g batt`, `ioreg`. | Read-only status checks (battery, lid state, `SleepDisabled`). |
| Triggers | Strings for running apps, Wi-Fi, volumes, battery, CPU (`host_processor_info`), Bluetooth, location. | Start or stop sessions automatically. |

## Answer to "mouse jiggle or caffeinate?"

Neither as the main mechanism. Amphetamine calls the IOKit assertion API
directly, the same API the `caffeinate` command wraps. Mouse movement is an
add-on for presence detection, not for preventing sleep.

## What Nocturne keeps and drops

| Feature | Nocturne |
| --- | --- |
| `PreventUserIdleSystemSleep` assertion | Kept: every session holds it. |
| `PreventUserIdleDisplaySleep` assertion | Kept: "Keep Display On" toggle. |
| Timed and indefinite sessions | Kept: presets from 15 minutes to 8 hours. |
| Launch at login | Kept, through `SMAppService` instead of a helper app. |
| Mouse movement | Dropped: needs Accessibility, and does not affect sleep. |
| Closed-display mode | Kept, same `pmset disablesleep` approach, through an `SMAppService` launchd daemon instead of a separately installed script. |
| Sounds on start / end | Kept: two toggles, system sounds. |
| End session on low battery | Kept: fixed thresholds. |
| Time remaining in the menu bar | Kept. |
| Triggers, Drive Alive, cursor movement, statistics, hot keys | Dropped. |
