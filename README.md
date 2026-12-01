# DualBrowser

DualBrowser is a lightweight macOS menu bar utility written in native Swift that acts as your default web browser and routes clicked links between your Work and Personal browsers. Instead of forcing every link from Slack, Mail, or Terminal into a single browser profile, it selects the target browser from your recent focus, a weekly schedule, or a timed override.

## Features

- Follow Last Active (Auto): Tracks `NSWorkspace` application activation events exclusively for your two configured browsers, ignoring terminals, editors, and chat apps so non-browser tools never hijack your active browser state.
- Time-Based Schedule: Routes links to your Work browser during configured work hours and active weekdays (default Mon to Fri, 09:00 to 18:00), and to your Personal browser outside those hours.
- Always Work or Always Personal: Pins all incoming links to one configured browser until you change modes.
- Timed Temporary Overrides: Switches to Personal or Work mode for 30 minutes, 1 hour, 2 hours, or 12 hours (`Until Tomorrow`), then automatically reverts to your underlying routing mode when the timer expires.
- Automatic Browser Discovery: Detects browsers registered for `http` URLs via LaunchServices (excluding terminals and utilities) along with common apps in `/Applications` such as Brave, Chrome, Zen, Safari, Firefox, Arc, Microsoft Edge, Vivaldi, and Orion.
- Native Menu Bar Agent: Built solely on `AppKit` and `Foundation` with zero third-party dependencies, running with `LSUIElement` enabled so it stays out of the Dock.
- Scriptable Automation: Exposes the `db-switch` CLI helper, `dualbrowser://` URL commands, and binary CLI flags for integration with Raycast, Alfred, or macOS Shortcuts.

## Requirements

- macOS 13.0 (Ventura) or later
- Swift 5.9 or later (Xcode or Xcode Command Line Tools) to build from source

## Build and Install

Clone the repository and run the build script to compile a release binary, package `DualBrowser.app`, ad-hoc sign it, register it with macOS LaunchServices, install it to `~/Applications/DualBrowser.app`, and launch it:

```bash
git clone https://github.com/subtleseeker/dualbrowser.git
cd dualbrowser
./scripts/build_app.sh --install --start
```

If you only want to verify compilation with Swift Package Manager:

```bash
swift build
```

To build `build/DualBrowser.app` locally without copying to `~/Applications`:

```bash
./scripts/build_app.sh
```

## Setup

### Set DualBrowser as Your Default Browser

1. Click the DualBrowser icon in the macOS menu bar.
2. Select `Set as Default Web Browser...` (or open `Preferences...` and click `Set DualBrowser as Default`).
3. Confirm the macOS prompt by clicking `Use DualBrowser`.

You can also change this manually in System Settings under `Desktop & Dock` -> `Default web browser`.

### Configure Browsers and Schedule

Open `Preferences...` (`Cmd+,`) from the menu bar menu:

- Work Browser and Personal Browser: Pick your two target browsers. On first launch, DualBrowser defaults to Brave or Chrome for Work and Zen, Firefox, or Safari for Personal when present.
- Default Routing: Choose `Follow Last Active (Auto)`, `Time-Based Schedule`, `Always Work Browser`, or `Always Personal Browser`.
- Work Hours: Set start and end times alongside active weekdays for `Time-Based Schedule`.

## Usage

### Menu Bar and Shortcuts

Click the menu bar icon to inspect the active target browser, trigger a timed override, or change routing modes. When the menu is open, the following shortcuts apply:

- `Ctrl+Option+P`: Switch to Personal Browser
- `Ctrl+Option+W`: Switch to Work Browser
- `Cmd+,`: Open Preferences
- `Cmd+Q`: Quit DualBrowser

### CLI Helper (`db-switch`)

Use `scripts/db-switch` to query status or switch modes from the terminal:

```bash
# Show current preferences and available commands
./scripts/db-switch status

# Toggle between Work and Personal override for 60 minutes
./scripts/db-switch toggle

# Temporary Personal override (defaults to 60 minutes)
./scripts/db-switch personal 60

# Temporary Work override (defaults to 60 minutes)
./scripts/db-switch work 60

# Clear any active temporary override
./scripts/db-switch clear

# Switch routing mode to Follow Last Active
./scripts/db-switch auto

# Switch routing mode to Time-Based Schedule
./scripts/db-switch schedule

# Open a URL explicitly through DualBrowser
./scripts/db-switch open https://example.com
```

You can symlink `db-switch` onto your `PATH`:

```bash
ln -sf "$PWD/scripts/db-switch" /usr/local/bin/db-switch
```

### URL Scheme and Binary Flags

DualBrowser registers the `dualbrowser://` URL scheme for automation tools:

- `dualbrowser://toggle`
- `dualbrowser://override?browser=personal&minutes=60`
- `dualbrowser://override?browser=work&minutes=60`
- `dualbrowser://override?browser=clear`
- `dualbrowser://set?mode=lastActive`
- `dualbrowser://set?mode=timeBased`
- `dualbrowser://set?mode=work`
- `dualbrowser://set?mode=personal`

The executable also accepts `--toggle` (`-t`), `--work` (`-w`), `--personal` (`-p`), `--auto` (`-a`), or an `http://`, `https://`, or `dualbrowser://` URL directly on launch.

## Launch at Login

Install a user LaunchAgent (`~/Library/LaunchAgents/com.subtleseeker.DualBrowser.plist`) to start DualBrowser automatically at login:

```bash
./scripts/setup_login_item.sh
```

Remove the LaunchAgent and disable auto-start:

```bash
./scripts/setup_login_item.sh --disable
```

## Diagnostics

DualBrowser appends routing and activation events to `/tmp/dualbrowser.log`.

## License

DualBrowser is released under the MIT License. See [LICENSE](LICENSE) for details.
