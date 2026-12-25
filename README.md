<div align="center">
  <img src="docs/assets/app-icon.png" alt="CleaningTime App Icon" width="140" />

  <h1>CleaningTime</h1>

  <p><strong>Lock your keyboard &amp; trackpad, darken every display, and clean your Mac safely — accompanied by an offline interactive Anime Maid companion.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
    <img src="https://img.shields.io/badge/Companion-Anime%20Maid%202.5D-7C5CE6?style=flat-square" alt="Anime Maid Companion" />
    <img src="https://img.shields.io/badge/License-MIT-22C55E?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## Overview

**CleaningTime** is a native, open-source macOS utility built for wiping down your keyboard, trackpad, mouse, and displays without accidentally triggering shortcuts, deleting files, or sending half-typed messages. Inspired by tools like Cleanup Buddy, CleaningTime combines low-level macOS input lockdown (`CGEventTap`), multi-display blackout overlays, an unbreakable emergency unlock failsafe, and a playful 100% offline **Live2D-style Anime Maid Companion** matched directly to the app icon — all in a lightweight native SwiftUI/AppKit menu bar app with zero external dependencies and zero telemetry.

## Features

- **System-Wide Keyboard, Trackpad & Mouse Lockdown (`CGEventTap`)** — Safely intercepts keystrokes, clicks, drags, gestures, and scroll events across macOS while you wipe down your hardware. Choose to lock keyboard, pointer, or both independently.
- **Single Global Shortcut Toggle (`⌘⌥L`)** — Press `⌘⌥L` (fully customizable via the built-in Shortcut Recorder in Settings) from anywhere on your Mac to instantly lock & darken, and press it again to unlock & restore.
- **Instant `Esc` Screen-Dim Toggle** — While locked, tap `Esc` anytime to toggle the dark screen overlay on or off so you can spot every speck of dust, fingerprint, and smudge without ending your cleaning session.
- **1.5s Dual-`⌘` Emergency Unlock Failsafe** — Hold both the **Left `⌘` and Right `⌘`** keys simultaneously for `1.5` seconds as an unbreakable hardware escape hatch, even if you forget your custom shortcut.
- **Multi-Display Screen Blackout & Floating HUD Pill** — Covers every connected display with an adjustable dark overlay (**60%–100% Pitch Black**) and a subtle twilight-plum floating HUD pill displaying live elapsed time, blocked input counts, and unlock hints.
- **Offline Interactive Anime Maid Companion** — Modeled directly after the CleaningTime app icon (purple hair, scalloped white maid headdress, sapphire eyes, coral-pink bow, and stitched mint microfiber cloth) with smooth cursor eye-tracking, 2.5D head/hair parallax, natural blinking & signature winking, active cloth-wiping animation, lavender-mint magic barrier ripples on blocked inputs, and celebratory sparkle & heart showers across both Dark and Light macOS themes.
- **Cohesive Icon-Matched Theme** — Every surface, accent, toggle, and speech bubble adapts seamlessly between Dark and Light mode using the icon's violet, coral-pink, microfiber-mint, and pastel sky-lavender palette.
- **Playful Companion Commentary & Local Session Stats** — Lighthearted English companion remarks paired with on-device lifetime statistics (total sessions, cleaning time, and blocked keystrokes/clicks) stored locally via `UserDefaults` — **100% offline, zero telemetry**.
- **Native macOS Menu Bar App** — Lives unobtrusively in your menu bar with a crisp custom template icon for one-click start/stop, settings, and quick dashboard access.

---

## Anime Maid Companion

The companion renders 100% locally inside a transparent native `WKWebView` using a rigged multi-layer SVG character paired with dual HiDPI Canvas2D particle and magic-barrier layers — zero third-party JS bundles, zero network calls:

<div align="center">
  <img src="docs/assets/anime-maid-companion.png" alt="CleaningTime Anime Maid Companion across Dark Idle, Cleaning Mode Magic Barrier, Celebration Sparkle Shower, and Light Idle states" width="100%" />
</div>

---

## Shortcuts & Controls

| Action | Default Control | Behavior |
| :--- | :--- | :--- |
| **Start / Stop Cleaning Mode** | `⌘⌥L` *(customizable in Settings)* | Globally toggles keyboard/pointer lockdown and the multi-display dark screen overlay. |
| **Toggle Screen Darkness** | `Esc` *(while locked)* | Instantly toggles the blackout overlay on/off to inspect smudges without unlocking input. |
| **Emergency Unlock Failsafe** | Hold **Left `⌘` + Right `⌘`** (`1.5s`) | Always-available failsafe that immediately unlocks input and restores all displays. |

---

## Architecture (OOP & SOLID)

CleaningTime separates its native presentation layer, testable Swift 6 core domain/services, and offline Live2D-style interactive companion stage along strict protocol boundaries (**7 core protocols** injected into `CleaningCoordinator`):

```mermaid
flowchart LR
    subgraph App["CleaningTimeApp (SwiftUI / AppKit + WKWebView Bridge)"]
        Delegate["AppDelegate & MenuBarController"]
        Views["DashboardView / SettingsView / ShortcutRecorderView"]
        Bridge["ThreeSceneView (WKWebView Bridge)"]
    end

    subgraph Core["CleaningTimeCore (Swift 6 Domain & Services)"]
        Coord["CleaningCoordinator (@MainActor)"]
        Protos["7 Protocols:\nInputBlocking · HotkeyListening · ScreenDimming\nPermissionChecking · PreferencesStoring\nSessionStatsStoring · CompanionMessaging"]
        Blocker["CGEventInputBlocker & UnlockGestureDetector"]
        Hotkey["GlobalHotkeyService"]
        Overlay["ScreenOverlayController"]
        Remarks["CompanionRemarkEngine"]
        Stores["AccessibilityPermissionService\nUserDefaultsPreferencesStore\nSessionHistoryStore"]
    end

    subgraph Web["Resources/Web (Offline SVG + Canvas2D Stage)"]
        Stage["AnimeMaidStageApp"]
        Rig["Rigged SVG Maid Character\n(Eye Tracking · Parallax · Cloth Wipe)"]
        FX["HiDPI Canvas2D FX\n(Bokeh · Sparkles · Magic Barrier · Hearts)"]
    end

    Delegate --> Coord
    Views --> Coord
    Bridge <--> Stage
    Coord --> Protos
    Protos -.-> Blocker
    Protos -.-> Hotkey
    Protos -.-> Overlay
    Protos -.-> Remarks
    Protos -.-> Stores
    Stage --> Rig
    Stage --> FX
```

---

## Installation & Building

### Option 1: Download Prebuilt Release

1. Download the latest `CleaningTime` macOS archive from the [**GitHub Releases**](https://github.com/atakhanyilmaz/CleaningTime/releases) page.
2. Unzip the archive and drag `CleaningTime.app` into your `/Applications` folder.
3. Launch **CleaningTime** (if macOS Gatekeeper prompts on an ad-hoc signed build, right-click `CleaningTime.app` → **Open**, or allow it in **System Settings → Privacy & Security**).

### Option 2: Build from Source

**Requirements:** macOS 14.0 (Sonoma) or later and Swift 6.0+ (Xcode 16 or Swift Command Line Tools).

```bash
# Clone the repository
git clone https://github.com/atakhanyilmaz/CleaningTime.git
cd CleaningTime

# Run the full unit test suite (26 tests)
swift test

# Build, bundle, and ad-hoc codesign the native macOS .app
./scripts/build-app.sh

# Launch CleaningTime
open dist/CleaningTime.app
```

---

## macOS Accessibility Permission & Privacy

To intercept keyboard, trackpad, and mouse events system-wide via `CGEventTap`, macOS requires **Accessibility** permission:

1. Launch **CleaningTime** and click **Start Cleaning** (or open the Accessibility prompt from the dashboard banner).
2. Open **System Settings → Privacy & Security → Accessibility**.
3. Toggle **CleaningTime** **ON** (if rebuilding locally, remove and re-add `CleaningTime.app` if macOS caches an older code signature).

> **100% Offline & Private**
> CleaningTime makes **zero network calls**, bundles **zero third-party trackers or telemetry**, and never logs or transmits what keys you press. Keystrokes and pointer events are simply discarded while Cleaning Mode is active, and only aggregate counts (blocked totals and session durations) are persisted locally on your Mac.

---

## Project Structure

```text
CleaningTime/
├── Package.swift
├── scripts/
│   └── build-app.sh                        # Release build, .app bundler & ad-hoc codesign
├── docs/
│   └── assets/
│       ├── app-icon.png
│       └── anime-maid-companion.png
├── Sources/
│   ├── CleaningTimeCore/                   # Pure Swift 6 domain, protocols & macOS services
│   │   ├── Application/
│   │   │   └── CleaningCoordinator.swift
│   │   ├── Domain/
│   │   │   ├── CleaningPreferences.swift
│   │   │   ├── CleaningSession.swift
│   │   │   ├── CleaningState.swift
│   │   │   ├── Protocols.swift
│   │   │   └── ShortcutConfiguration.swift
│   │   └── Services/
│   │       ├── AccessibilityPermissionService.swift
│   │       ├── CGEventInputBlocker.swift
│   │       ├── CompanionRemarkEngine.swift
│   │       ├── GlobalHotkeyService.swift
│   │       ├── ScreenOverlayController.swift
│   │       ├── SessionHistoryStore.swift
│   │       ├── UnlockGestureDetector.swift
│   │       └── UserDefaultsPreferencesStore.swift
│   └── CleaningTimeApp/                    # SwiftUI/AppKit app, Menu Bar & WKWebView companion host
│       ├── AppDelegate.swift
│       ├── main.swift
│       ├── UI/
│       │   ├── DashboardView.swift
│       │   ├── DesignTokens.swift
│       │   ├── MenuBarController.swift
│       │   ├── SettingsView.swift
│       │   ├── ShortcutRecorderView.swift
│       │   └── ThreeSceneView.swift
│       └── Resources/
│           ├── Assets/                     # AppIcon.icns & MenuBarIconTemplate(@2x).png
│           └── Web/                        # Offline AnimeMaidScene.js + app.js + index.html
└── Tests/
    └── CleaningTimeCoreTests/              # 26 Swift Testing unit tests with protocol mocks
```

---

## License

- **CleaningTime** is licensed under the [MIT License](LICENSE) — Copyright © 2026 Atakan Yılmaz.
- See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for dependency disclosures (zero bundled third-party runtime libraries).
