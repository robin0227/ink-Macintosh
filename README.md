# ink Macintosh

English | [简体中文](README.zh-CN.md)

`ink Macintosh` is a native macOS companion for Xteink X3 and CrossMux AirPage. It turns an idle e-ink reader into an automatically refreshed desk display for Codex usage, Home Assistant smart home dashboard, weather, tasks, and a weekly calendar.

The project is designed around the AirPage workflow provided by [0x1abin/crossmux](https://github.com/0x1abin/crossmux): the firmware displays a pairing QR code, receives a four-level grayscale image, and can be refreshed through AirPage/MQTT. This macOS app generates the image and sends it to the paired device. It does not replace or modify the CrossMux firmware.

Current app version: `1.2.0` (Build `39`) · *Reprised by Shawn Rain ✨*.

## Features

- **Home Assistant smart home board**: connects to your local or remote Home Assistant instance via standard REST API and Long-Lived Access Token; features weighted multi-factor smart sensor matching for room temperature and humidity (compatible with Xiaomi/Mijia and standard HA integrations), active lighting statistics (`💡 3 / 8 on`), and key smart device states. Includes graceful mock preview data when offline or unconfigured.
- **Continuous curvature Bezier curves (Squircle / G2 continuity)**: hardware-grade smooth rounded corners powered by Apple's cubic Bézier superellipse geometry across both the e-ink bitmap renderer and SwiftUI control panels.
- **Undo and Redo (⌘Z / ⇧⌘Z)**: full undo/redo stack for all layout dragging, resizing, toggling, and reordering operations.
- **Fluid responsive window layouts**: all widgets adapt fluidly to custom dimensions and aspect ratios with unified title bar typography (34px height, 20pt title font, 20×20 close box) and minimum dimension enforcement to prevent visual distortion.
- **Codex quota board**: reads official Codex `rateLimits` data through the local official Codex app-server and displays remaining, used, and reset windows.
- **Official browser authorization flow**: hands ChatGPT OAuth/Passkey login to Safari or Chrome without reading browser cookies, passwords, or `~/.codex/auth.json`.
- **Weather board**: configurable city or address (defaulting to Beijing); powered by Open-Meteo with no API key required.
- **Weather icons**: rounded monochrome redraws based on open-source [Tabler Icons](https://github.com/tabler/tabler-icons) weather SVG geometry, optimized for four-level e-ink displays.
- **To-do board**: manual tasks or live Apple Reminders integration, with list selection and synchronization.
- **Weekly calendar**: Monday-first layout with the current date highlighted.
- **Smart snapping & haptic feedback**: iWork/Keynote-style multi-dimensional smart snapping (canvas boundaries, centers, window edges, and standard gaps) with alignment guide lines and trackpad haptic vibrations (`NSHapticFeedbackManager`).
- **Responsive Live Preview & grid alignment**: responsive dual-panel layout ensuring the live canvas is always 100% visible without truncation, paired with one-click symmetrical auto-arrangement for any combination of 1–5 windows.
- **Flexible display layout**: portrait `528×792` or landscape `792×528`, rectangular/square shapes, free dragging, resizing, overlap, z-order management, named layout presets, and custom menu text/icon.
- **Four-level grayscale output**: 2-bit/pixel BMP for X3/AirPage displays, with black-on-white and white-on-black (inverted) palettes.
- **Codex pet frame**: reads the currently selected local Codex pet and places it at the bottom layer of the canvas.
- **Device pairing**: camera QR scanning, image QR scanning, or manual 16-character AirPage ID entry with automatic X3/X4 model detection.
- **Reliable delivery**: uploads BMP over HTTPS, triggers MQTT refresh notifications with QoS 1/PUBACK handling, and automatically retries failed pushes with exponential backoff.
- **Menu bar mode**: keep automatic background refresh active while hiding the main window.

## Compatibility

- macOS 13 or newer
- Apple Silicon Mac (`arm64` build)
- Xteink X3 using the CrossMux/AirPage workflow
- X4 model selection is available in the pairing and layout UI; physical transport details may depend on the installed firmware/AirPage service
- A 16-character AirPage device ID, available from the device pairing page or QR code
- Optional: Home Assistant 2023+ instance with Long-Lived Access Token

## Download

The repository contains the latest Apple Silicon archive:

- [ink-Macintosh-macOS-arm64.zip](Build/ink-Macintosh-macOS-arm64.zip)

Unzip it and open `ink Macintosh.app`. The app is locally signed for development; if macOS shows a Gatekeeper warning, use Finder's Open command once or allow it in System Settings.

## Quick start

1. Install a CrossMux firmware build with AirPage support on the Xteink device, connect the device to Wi-Fi, and open its AirPage pairing page.
2. Open `ink Macintosh` and go to **Device Pairing**.
3. Choose **Camera Scan** and point the Mac camera at the device QR code.
4. In **Codex Authorization**, choose **Login / Refresh Quota** to connect official Codex limits.
5. In **Home Assistant** (optional), configure your HA instance URL and Long-Lived Access Token to display indoor temperature, humidity, and device statuses.
6. In **Weather & Location**, enter your city or address.
7. In **Display Board**, choose portrait or landscape, toggle the desired boards, drag/resize with smart snapping, and click **Auto-Arrange** for perfect alignment.
8. Click **Push Now**, or enable automatic refresh.

## Build from source

The project uses the macOS Command Line Tools and does not require a full Xcode project.

```sh
zsh Scripts/build_app.sh
zsh Scripts/run_smoke_tests.sh
```

The build script produces:

```text
Build/ink Macintosh.app
```

It compiles the native SwiftUI/AppKit app for Apple Silicon macOS 13+, links AppKit, SwiftUI, EventKit, AVFoundation, Vision, and ImageIO, copies the app icon and privacy descriptions, and applies an ad-hoc development signature.

## Project layout

```text
Sources/        SwiftUI interface, pixel renderer, Home Assistant/AirPage/MQTT services, Codex integration
Scripts/        Build, preview export, smoke-test, and icon-generation scripts
Resources/      App icon sources and ink Macintosh artwork
Info.plist      App metadata and camera/Reminders permission descriptions
VERSION         Marketing version
BUILD_NUMBER    Build number
```

## Privacy and network behavior

- Codex authorization and quota reading are delegated to the local official Codex app-server. The app does not collect or upload ChatGPT passwords, browser cookies, or `auth.json`.
- Home Assistant communication uses direct local REST API calls (`/api/` and `/api/states`) with your configured token. All settings and tokens are stored exclusively in macOS local preferences.
- The generated display image is uploaded to the configured AirPage HTTPS endpoint and the paired device receives an MQTT refresh notification.
- Weather requests go to Open-Meteo. Apple Reminders access is optional and controlled by macOS permission settings.
- No credentials, access tokens, or personal device IDs are included in this repository.

## Upstream and license

CrossMux is maintained by the upstream community at [0x1abin/crossmux](https://github.com/0x1abin/crossmux) and is an MIT-licensed firmware project. `ink Macintosh` is an independent macOS companion that uses the AirPage protocol/workflow; it is not an official CrossMux component.

Original project by [Robin 0227](https://github.com/robin0227/ink-Macintosh), reprised and extended by [Shawn Rain](https://github.com/ShawnRn).

This repository is released under the MIT License. See [LICENSE](LICENSE).

