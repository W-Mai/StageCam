<div align="center">

<img src="docs/icon.png" alt="StageCam App Icon" width="128" />

# StageCam

**Turn your iPhone into a floating macro demo camera on macOS.**

A lightweight, zero-dependency native SwiftUI utility built for hardware demos, live coding, screen recordings, and livestreams — powered by Apple's standard Continuity Camera & AVFoundation.

[![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift 6](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://swift.org/)
[![Zero Dependencies](https://img.shields.io/badge/Dependencies-0-10B981)](#)
[![License: MIT](https://img.shields.io/badge/License-MIT-3B82F6)](LICENSE)

[English](README.md) · [简体中文](README.zh-CN.md)

<br />

<img src="docs/screenshots/stagecam-hud.png" alt="StageCam floating Continuity Camera HUD" width="680" />

</div>

---

## Why StageCam?

When recording a hardware demo, soldering board, mobile app walkthrough, or tabletop showcase on your Mac, QuickTime and OBS preview windows get in the way with heavy chrome, lose focus behind your IDE, and make zooming into a tiny MCU display painful.

**StageCam** gets out of your way: it connects natively to your iPhone over **Continuity Camera**, floats cleanly **always-on-top across every Space and Full-Screen window**, hides its translucent HUD the instant your cursor leaves, and lets you zoom, pan, lock focus/exposure, and freeze frames with single keystrokes.

---

## Highlights

| Feature | What it does |
| :--- | :--- |
| **Native Continuity Camera** | Automatically discovers and prioritizes your iPhone Continuity Camera, Desk View, external USB capture cards, and built-in Mac cameras via standard `AVFoundation` — zero phone app required. |
| **Always-on-Top Picture-in-Picture** | Floats cleanly above IDEs, slides, and full-screen apps (`canJoinAllSpaces` + `fullScreenAuxiliary`) with a frameless transparent titlebar. |
| **Auto-Hiding Translucent HUD** | Controls appear smoothly on hover and vanish completely when recording. Pin the HUD anytime with `⌘H`. |
| **Smooth Zoom, Pan & Presets** | Zoom continuously via slider, trackpad pinch, scroll wheel, or quick presets (`1.0×` / `1.5×` / `2.0×` / `3.0×` / `5.0×`). Drag to pan macro shots, double-click to reset. |
| **Tap-to-Focus & AE/AF Lock** | Click anywhere in the viewport to set focus & exposure, then lock AE/AF (`⌘L`) so screen reflections never cause brightness pumping. |
| **Instant Lens & Format Switching** | Switch between iPhone cameras, Desk View, or Mac cameras (`⌘T`) and pick resolution / frame rate (`1080p·60`, etc.) on the fly. |
| **Stage Tools Built for Demos** | 90° rotation (`⌘R`), horizontal mirror (`⌘M`), Aspect Fill/Fit, **Freeze Frame (`Space`)** to pause and point at details, and **1-click Desktop Snapshot (`⌘S`)**. |

---

## StageCam in Action

Floating seamlessly over an IDE / live-coding studio with the HUD automatically hidden while demonstrating real ESP32-C3 hardware:

<div align="center">
  <img src="docs/screenshots/stagecam-in-action.png" alt="StageCam floating seamlessly over a live coding studio" width="880" />
</div>

---

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘T` | Cycle camera / lens |
| `⌘+` / `⌘-` | Zoom in / Zoom out |
| `⌘0` | Reset zoom & pan |
| `⌘R` | Rotate 90° clockwise |
| `⌘M` | Toggle horizontal mirror |
| `⌘L` | Lock / unlock auto-exposure & auto-focus (AE/AF) |
| `Space` | Freeze / resume live frame |
| `⌘S` | Save snapshot to Desktop |
| `⌘P` | Toggle always-on-top window |
| `⌘H` | Pin / auto-hide HUD toolbar |

---

## Install & Build

### Download Release (macOS 14+ Apple Silicon)

Download the latest `.dmg` or `.zip` from [GitHub Releases](../../releases), drag `StageCam.app` into `/Applications`, and launch.

> **First-launch note:** Release builds are ad-hoc signed. If macOS Gatekeeper warns on first launch, right-click `StageCam.app` → **Open**, or run:
> ```bash
> xattr -dr com.apple.quarantine /Applications/StageCam.app
> ```

### Build from Source

Requires **macOS 14.0+** and **Xcode / Swift 6.0+**. No third-party packages or CocoaPods needed.

```bash
git clone https://github.com/W-Mai/StageCam.git
cd StageCam
./build-app.sh
open StageCam.app
```

To also create release `.zip` and `.dmg` packages under `dist/`:

```bash
VERSION=1.0.0 ./build-app.sh --package
```

---

## Continuity Camera Tips

1. Sign in with the same Apple ID on both your Mac and iPhone, with Wi-Fi & Bluetooth enabled (or connect via USB cable for lowest latency).
2. Enable **Settings → General → AirPlay & Continuity → Continuity Camera** on your iPhone.
3. Launch **StageCam** and grant camera permission — your iPhone will be picked up automatically.

---

## License

[MIT](LICENSE)
