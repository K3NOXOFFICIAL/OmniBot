# Virtual screen: contract

Agents use other apps on a private display. The user keeps the main screen, sees what happens and can take over or stop at any time.

Layers: `VirtualScreenEngine` (baselib, Shizuku or root) < `VirtualScreenController` (app) < agent tools, MCP tools, Flutter page.

## Rules
- Off by default. Only the user can turn it on, in the app. No tool, MCP call or web request can turn it on or change the blocked list.
- One display and one agent owner at a time. The owner is the agent session. A second session gets `in_use`.
- While the user has control, every agent action fails with `user_control`. Only the user hands control back.
- Blocked apps cannot be launched. If one is visible anywhere on the display, also behind a dialog or in a second pane, agent input, capture and elements fail with `blocked_app`. Omnibot itself, Shizuku, Android Settings, the package installer and permission dialogs are always blocked. The default list also holds common banking, payment, wallet, password and authenticator apps. The user can edit that part.
- The display must not capture protected (FLAG_SECURE) content. Never ask Android for a secure display. While a protected window is in front, elements and pictures fail with `blocked_app`.
- Needs Android 12, because older versions cannot give a borrowed task back to the main screen.
- An app that is in front on the main screen is not moved: `vscreen_open` fails with `in_use`.
- The display has no home screen, so HOME fails with `invalid`. RECENTS switches to the next app on the display.
- Pictures stay in memory. Log action names and packages only, never typed text or pictures.
- The display closes when the user stops it, turns the feature off, the owner session closes, or after 10 idle minutes. A notification with Stop is shown while it is open.
- Closing ends a running call, which fails with `not_open`, and refuses new ones. A close that cannot finish fails with `failed`: the display stays open and is shown as open, its session is over, and the next stop or `vscreen_open` closes it first.

## Agent tools
`vscreen_open {package}`, `vscreen_look {image?: bool}` (elements with index and bounds, optional picture), `vscreen_tap {index? | x,y, long?}`, `vscreen_swipe {direction | from/to}`, `vscreen_type {text, index?, submit?}`, `vscreen_key {key: BACK|ENTER|DELETE|RECENTS}`, `vscreen_close {}`.
They are offered only while the feature is on and available. Each action returns the elements after a short settle time.

## Method channel `cn.com.omnimind.bot/VirtualScreen`
- `getState` -> `{enabled, available, availabilityCode, availabilityMessage, open, width, height, foregroundPackage, foregroundLabel, owner, userControl, lastAction, lastActionAt, blocked: [{packageName, label, locked}]}`. `locked` entries cannot be removed. `owner` is a display name or null.
- `setEnabled {enabled}` -> state. `takeControl` -> state. `handBack` -> state. `stop` -> state. `setBlocked {packageNames}` -> state.
- `capture {maxSide}` -> `{jpeg: bytes, width, height}`; works during user control. A blocked app gives error code `blocked_app`.
- `userTap {x, y, long}`, `userSwipe {fromX, fromY, toX, toY, durationMs}`, `userText {text}`, `userKey {key: BACK|ENTER|DELETE|RECENTS}`; only during user control.
- `listApps` -> `[{packageName, label}]`; launchable apps for the blocked list.
- Native calls `onStateChanged {state}` on the same channel.
- Errors use the codes of `VirtualScreenException` as `PlatformException.code`.

## Origin
Ideas and any ported code: https://github.com/kilolonion/agent-vscreen (MIT, Copyright (c) 2026 kilolonion), commit 1df7656. Ported files name the source and the license; docs/third-party/agent-vscreen-NOTICE.md has the entry. Do not take the AGPL detector model.
