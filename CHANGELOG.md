# XRoute changelog

**English** · [简体中文](CHANGELOG.zh-CN.md)

Versions 1.0 through 1.6 were reconstructed from backups, release files and source snapshots. Inferred changes are marked. Unknown release dates have been omitted.

## Unreleased

<!-- See AGENTS.md. Keep this heading and add user-visible changes here. -->

## 1.9 · English and Simplified Chinese (2026-12-22)

- Choose Follow System, English or 简体中文 in **Settings → Language**. XRoute remembers your choice and switches immediately without interrupting routing.
- Both languages are available in the main window, menu bar, help, authorization prompts and routing errors, as well as in the installation guide and documentation.
- **Upgrade note** — XRoute now follows the system by default. Chinese uses Simplified Chinese and other languages use English. Existing rules and network settings stay intact. A running helper retains the language selected at session start.

## 1.8 · Routing status and interface improvements (2026-12-21)

- Overview uses solid lines for active paths and dashed lines for inactive ones. Only the LAN path lights up during fallback. The menu bar avoids duplicate interface details.
- Updated light and dark themes, sidebar and rules. Route Check compares actual and expected interfaces side by side. Settings now explains the disconnect policy and separates detected DNS from manual input.

## 1.7.1 · Long-running sessions (2026-12-18)

- Fixed a file descriptor leak that could stop routing with a “Bad file descriptor” error. Launch errors now identify the failed command.
- **Upgrade note** — Restart routing to load the new helper. Restart your Mac if a previous failure left temporary routes behind.

## 1.7 · Space Cat and Paw Prints

- Double-click XRoute in the sidebar to keep the cat around for 15 seconds. Feed it three fish to earn a paw print. Open the album from Help and collect all four for a title.
- **Upgrade note** — Progress stays on this Mac. Previously unlocked themes count toward the collection. Other milestones start with 1.7.

## 1.6.1 · Hidden theme colors (2026-12-17)

- Fixed cards, fields, separators and buttons that retained the default dark palette. Aligned icons, text and illustrations across windows, panels and dialogs.

## 1.6 · Hidden features

- Click the version seven times to unlock Matrix and Neon. A cat occasionally peeks around the sidebar.
- Route Check accepts localhost for the IPv4 loopback route and has special replies for 127.0.0.1, 1.1.1.1 and 8.8.8.8.

## 1.5 · Planets and Space Cat

- Scroll or use the arrows in Route Universe to switch between Earth, Mars, Saturn and a black hole. The selection persists.
- Double-click the star to summon the cat and click it to make it flip.

## 1.4.1 · Route Universe shortcut

- Option-click the menu bar icon to open Route Universe from the expanded panel.

## 1.4 · Live traffic and Route Universe

- The expanded panel shows interface rates, gateways, DNS, traffic totals and switch counts.
- Added menu bar animations and a traffic map accessible by clicking the app icon five times. Both respect Reduce Motion.

## 1.3.2 · Dock visibility

- Closing the window hides the Dock icon while keeping routing active. Reopening restores the icon. Minimizing keeps it visible.

## 1.3.1 · Menu bar panel

- Inferred changes to panel visibility, focus and keyboard handling, including Esc and ⌘Q.

## 1.3 · Interface selection and disconnect policies

- Choose two distinct interfaces with non-overlapping directly connected subnets.
- On WAN loss, switch to LAN or stop routing. LAN loss stops routing. Restart manually after a stop.

## 1.2.2 · Theme selection

- Switch immediately between System, Light and Dark in Settings. The selection persists.

## 1.2.1 · Automatic interface selection

- Prefer interfaces with IPv4 addresses and gateways. Keep selected interfaces fixed during a session.
- **Upgrade note** — The legacy default pair `en0 / en7` switches to automatic selection. Select and save it again if you chose it manually.

## 1.2 · System appearance

- Follow light and dark appearance changes while the window is open.

## 1.1.2 · Dismissing the panel

- Inferred changes to dismissal on outside clicks and Space changes.

## 1.1.1 · Panel positioning

- Inferred adjustments to positioning relative to the menu bar icon and after resizing.

## 1.1 · Menu bar and login

- View status, toggle routing and reopen the window from the menu bar. Parallel lines indicate Ethernet only.
- Optionally launch at login. Starting routing still requires manual authorization.

## 1.0 · Dual-interface routing

- Set LAN rules by IPv4 address, subnet or domain and compare actual and expected routes.
- Install temporary routes and proxy exceptions while routing. Clean up on stop or normal exit.
