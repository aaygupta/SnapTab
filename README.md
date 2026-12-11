# SnapTab

A minimal, fast, native macOS window switcher built in Swift and AppKit.

SnapTab runs quietly in the background with near-zero idle CPU and low memory usage — no screenshots, no thumbnails, no background polling.

## Features

- **Clean native HUD**: Translucent macOS panel showing app icons, app names, window titles, and `1`–`9` quick-jump numbers.
- **Dynamic MRU ordering**: Always keeps the current app at `#1` and the last switched app at `#2`, across both desktop and full-screen Spaces.
- **Configurable `⌘ Cmd + Tab` and `⌥ Option (Alt) + Tab`**:
  - **`⌘ Cmd + Tab`** (default: *One Window per App*) — switches between the main window of each open app.
  - **`⌥ Option (Alt) + Tab`** (default: *Active App Windows*) — switches strictly between open windows of the currently active app.
  - Both shortcuts can be independently enabled/disabled and configured to *One Window per App*, *Active App Windows*, or *All Windows* from Settings or the menu bar menu.
- **Fast navigation**:
  - `Tab` / `⇧ Shift + Tab` — cycle forward / backward
  - `↑` / `↓` — move selection
  - `1`–`9` — jump directly to a window
  - `Return` or release modifier — switch to selected window
  - `Esc` — cancel
  - Mouse hover & click supported
- **Optional menu bar icon**: Hide the menu bar icon anytime from Settings or the menu bar menu. When hidden, open **SnapTab** from **Applications** or **Spotlight** to access Settings.
- **Background agent**: Runs without a Dock icon (`LSUIElement`), with optional **Launch at Login** when installed in `/Applications`.

## Requirements

- macOS 13.0 (Ventura) or later
- Swift 6.0+ (Xcode or Apple Command Line Tools, if building from source)
- **Accessibility** permission (System Settings → Privacy & Security → Accessibility) to intercept global `Cmd + Tab` / `Option + Tab` shortcuts and raise specific windows.

## Install

### Homebrew

```bash
brew install --cask aaygupta/snaptab/snaptab
```

To upgrade later, run `brew upgrade --cask snaptab`. To remove SnapTab, run `brew uninstall --cask snaptab`.

### DMG

Download `SnapTab.dmg` from [Releases](https://github.com/aaygupta/SnapTab/releases) (latest: **v1.0.1**), open it, and drag **SnapTab** into **Applications**.

## Build from Source

### Run

```bash
swift build -c release
.build/release/SnapTab
```

### Run tests

```bash
swift run SnapTabTests
```

## Contributing

Contributions are welcome! Whether it's a bug fix, UX improvement, or new feature:

1. **Fork & clone** the repository:
   ```bash
   git clone https://github.com/<your-username>/SnapTab.git
   cd SnapTab
   ```
2. **Create a branch** for your change:
   ```bash
   git checkout -b feat/your-feature-name
   ```
3. **Explore the codebase**:
   - `Sources/SnapTabCore/` — core switcher logic, hotkey monitoring, window enumeration/activation, preferences, HUD panel, and Settings UI.
   - `Sources/SnapTabApp/` — app entry point.
   - `Tests/SnapTabTests/` — unit tests for window cycling, filtering, MRU sorting, and preferences.
4. **Build & test** locally:
   ```bash
   swift build
   swift run SnapTabTests
   ```
   *(To test global shortcuts locally, grant Accessibility permission to your terminal or the built binary in System Settings → Privacy & Security → Accessibility.)*
5. **Open a Pull Request** against `main` with a clear description of what changed and why. Please keep PRs focused and avoid adding third-party dependencies so SnapTab stays lightweight and native.

## Support

If you find SnapTab useful, consider supporting the project:

<a href="https://buymeacoffee.com/aaygupta" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="44" /></a>

## License

MIT — see [LICENSE](LICENSE).
