# mac-layout-switcher

Minimalist native macOS (13+) keyboard layout switcher written in pure Swift for instant switching without system delays, typing rollbacks, or intrusive popups.

> **Note:** Because Russia started the war, the Russian language will never be supported — Russian keyboard layouts are completely excluded from discovery, UI, and switching.

---

## Features

- **Instant switching (~1–5 ms):** Direct Carbon `TISSelectInputSource` switching with in-memory caching and rapid-switch race protection.
- **Smart `🌐` (Globe / Fn) key:** Short tap switches layouts; fast-typing rollover is preserved; `Fn+Backspace`, `Fn+Arrows`, and `Fn+F1..F12` work normally.
- **Flexible shortcuts (`CGEventTap`):**
  - Key combos (`⌃Space`, `⌘Space`, `⌥Space`, etc.) trigger on `keyDown` and swallow key-up/repeat events.
  - Modifier-only chords (`⌥⇧`, `⌘⇧`, `⌃⇧`).
  - Single-side modifier taps (e.g. Left `⌘` → EN, Right `⌘` → UA).
  - Optional hybrid **Caps Lock** (short tap switches layout, long hold toggles Caps Lock).
- **Floating text-caret indicator:** Optional customizable badge (`EN`, `UA`, etc.) near the active text caret (position, style, size, duration).
- **Minimalist menu bar UI:** No Dock icon (`LSUIElement`), compact language code in the menu bar, per-app layout memory, built-in macOS diagnostics, `CGEventTap` watchdog, and Launch at Login (`SMAppService`).

---

## Installation

### Option 1: Prebuilt release (no repo clone)

Requires an authenticated [GitHub CLI (`gh`)](https://cli.github.com/):

```bash
gh api -H "Accept: application/vnd.github.raw" repos/SergiiVdovareize/mac-layout-switcher/contents/scripts/install-release.sh | bash -s -- --configure-macos
```

### Option 2: Build from source

Requires **Xcode Command Line Tools**:

```bash
git clone https://github.com/SergiiVdovareize/mac-layout-switcher.git
cd mac-layout-switcher
./install.sh --configure-macos
```

`--configure-macos` sets `AppleFnUsageType = 0` (`🌐 → Do Nothing`) and disables the built-in macOS cursor indicator (`TSMLanguageIndicatorEnabled = false`). Omit it to install without modifying system defaults.

### Make targets

```bash
make test            # Run unit tests
make build           # Build build/LayoutSwitcher.app
make install         # Build and install to /Applications
make install-full    # Install + apply recommended macOS defaults
make install-release # Install latest GitHub Release
make uninstall       # Remove the app
```

---

## First-Time Setup

1. **Grant Accessibility permission:** *System Settings → Privacy & Security → Accessibility* → enable **LayoutSwitcher**.
2. **Disable conflicting system shortcuts (recommended):** *System Settings → Keyboard → Keyboard Shortcuts → Input Sources*.

---

## Uninstall

```bash
./uninstall.sh         # Remove app
./uninstall.sh --purge # Remove app and saved preferences
```

---

## Known macOS Limitations

- **Secure Input (password fields):** macOS blocks third-party key event monitoring while a password field is focused; switch via the menu bar icon instead.
- **Third-party keyboards:** Some non-Apple keyboards handle `Fn` in hardware without sending macOS events — use a key combo or modifier shortcut on those keyboards.
