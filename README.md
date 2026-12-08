# SnapTab

A minimal, text-only, native macOS window switcher built in Swift and AppKit.

SnapTab runs quietly in the menu bar with near-zero idle CPU and low memory usage — no screenshots, no thumbnails, no background polling.

## Features

- **Zero-bloat text HUD**: Native translucent macOS panel showing app names, window titles, and `1`–`9` quick-jump numbers.
- **Configurable `⌘ Cmd + Tab` and `⌥ Option (Alt) + Tab`**:
  - **`⌘ Cmd + Tab`** (default: *One Window per App*) — switches between the main window of each open app.
  - **`⌥ Option (Alt) + Tab`** (default: *Active App Windows*) — switches strictly between open windows of the currently active app.
  - Both shortcuts can be independently enabled/disabled and configured to *One Window per App*, *Active App Windows*, or *All Windows* from the `⇥` menu bar menu.
- **Fast navigation**:
  - `Tab` / `⇧ Shift + Tab` — cycle forward / backward
  - `↑` / `↓` — move selection
  - `1`–`9` — jump directly to a window
  - `Return` or release modifier — switch to selected window
  - `Esc` — cancel
  - Mouse hover & click supported
- **Background agent**: Runs in the menu bar (`LSUIElement`), no Dock icon, optional **Launch at Login** when packaged as `SnapTab.app`.

## Requirements

- macOS 13.0 (Ventura) or later
- Swift 6.0+ (Xcode or Apple Command Line Tools, if building from source)
- **Accessibility** permission (System Settings → Privacy & Security → Accessibility) to intercept global `Cmd + Tab` / `Option + Tab` shortcuts and raise specific windows.

## Install

### Homebrew

```bash
brew tap <owner>/snaptab https://github.com/<owner>/SnapTab
brew install --cask snaptab
```

### DMG

Download `SnapTab.dmg` from [Releases](https://github.com/<owner>/SnapTab/releases), open it, and drag **SnapTab** into **Applications**.

## Build & Run

### Run from source

```bash
swift build -c release
.build/release/SnapTab
```

### Build `SnapTab.app` bundle

```bash
./scripts/build-app.sh
open dist/SnapTab.app
```

Move `dist/SnapTab.app` into `/Applications` to keep Accessibility permissions persistent across launches and enable **Launch at Login** from the `⇥` menu bar menu.

### Run tests

```bash
swift run SnapTabTests
```

## License

MIT — see [LICENSE](LICENSE).
