# ink Macintosh

English | [简体中文](README.zh-CN.md)

`ink Macintosh` is a native macOS companion for Xteink X3 and CrossMux AirPage. It turns an idle e-ink reader into an automatically refreshed desk display for Codex usage, weather, tasks, and a weekly calendar.

The project is designed around the AirPage workflow provided by [0x1abin/crossmux](https://github.com/0x1abin/crossmux): the firmware displays a pairing QR code, receives a four-level grayscale image, and can be refreshed through AirPage/MQTT. This macOS app generates the image and sends it to the paired device. It does not replace or modify the CrossMux firmware.

Current app version: `1.1.15` (Build `34`).

## Features

- Codex quota board: reads the official Codex `rateLimits` data through the local official Codex app-server and shows remaining, used, and reset information.
- Official browser authorization flow: hands ChatGPT OAuth/Passkey login to Safari or Chrome and does not read browser cookies, passwords, or `~/.codex/auth.json`.
- Weather board: configurable city or address, with Beijing as the default; uses Open-Meteo without an API key.
- Weather icons: original rounded monochrome redraws for clear, partly cloudy, cloudy, fog, rain, snow, and thunderstorms, informed by the visual language of the [SVGLOGO weather-warning collection](https://svglogo.top/directory/%E6%B0%94%E8%B1%A1%E9%A2%84%E8%AD%A6).
- To-do board: manual tasks or unfinished Apple Reminders, with list selection and refresh.
- Weekly calendar: Monday-first layout with the current date highlighted.
- Flexible display layout: portrait `528×792` or landscape `792×528`, rectangular/square windows, drag and resize in Live Preview, overlap, z-order, named layout presets, and custom menu text/icon.
- Four-level grayscale output: 2-bit/pixel BMP for the X3/AirPage display, with white-on-black and black-on-white palettes.
- Codex pet frame: reads the currently selected local Codex pet and places it at the bottom layer of the display.
- Device pairing: camera QR scanning, image QR scanning, or manual 16-character AirPage ID entry; X3/X4 model information is detected when included in the QR payload.
- Reliable delivery: uploads the BMP over HTTPS, sends the MQTT refresh notification with QoS 1/PUBACK handling, and retries a failed refresh after 10 seconds up to two times.
- Menu bar mode: hide the main window while keeping automatic refresh running in the background.

## Compatibility

- macOS 13 or newer
- Apple Silicon Mac (`arm64` build)
- Xteink X3 using the CrossMux/AirPage workflow
- X4 model selection is available in the pairing and layout UI; physical transport details may depend on the installed firmware/AirPage service
- A 16-character AirPage device ID, available from the device pairing page or QR code

## Download

The repository contains the latest Apple Silicon archive:

- [ink-Macintosh-macOS-arm64.zip](Build/ink-Macintosh-macOS-arm64.zip)

Unzip it and open `ink Macintosh.app`. The app is locally signed for development; if macOS shows a Gatekeeper warning, use Finder's Open command once or allow it in System Settings.

## Quick start

1. Install a CrossMux firmware build with AirPage support on the Xteink device, connect the device to Wi-Fi, and open its AirPage pairing page.
2. Open `ink Macintosh` and go to **Device Pairing**.
3. Choose **Camera Scan** and point the Mac camera at the device QR code. The first scan requests camera permission. Image scanning and manual ID entry remain available as fallbacks.
4. In **Codex Authorization**, choose **Login / Refresh Quota** and finish the official browser login. The local official Codex app-server provides the quota summary to the app.
5. In **Weather & Location**, enter a city or address, or keep Beijing.
6. In **Display Board**, select portrait or landscape, enable the boards you want, and adjust their positions, sizes, and layer order in Live Preview.
7. Click **Push Now**, or enable automatic refresh. Failed pushes wait 10 seconds before retrying and resume on the next scheduled interval after the retry limit is reached.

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

It compiles the SwiftUI/AppKit app for Apple Silicon macOS 13+, links AppKit, SwiftUI, EventKit, AVFoundation, Vision, and ImageIO, copies the app icon and privacy descriptions, and applies an ad-hoc development signature.

## Project layout

```text
Sources/        SwiftUI interface, renderer, AirPage/MQTT services, Codex integration
Scripts/        Build, preview export, smoke-test, and icon-generation scripts
Resources/      App icon sources and the ink Macintosh artwork
Info.plist      App metadata and camera/Reminders permission descriptions
VERSION         Marketing version
BUILD_NUMBER    Build number
```

## Privacy and network behavior

- Codex authorization and quota reading are delegated to the local official Codex app-server. The app does not collect or upload ChatGPT passwords, browser cookies, or `auth.json`.
- The generated display image is uploaded to the configured AirPage HTTPS endpoint and the paired device receives an MQTT refresh notification.
- The AirPage device ID and layout settings are stored in the app's local preferences.
- Weather requests go to Open-Meteo. Apple Reminders access is optional and controlled by macOS permission settings.
- No credentials, access tokens, or personal device IDs are included in this repository.

## Upstream and license

CrossMux is maintained by the upstream community at [0x1abin/crossmux](https://github.com/0x1abin/crossmux) and is an MIT-licensed firmware project. `ink Macintosh` is a separate macOS companion that uses the AirPage protocol/workflow; it is not an official CrossMux component.

This repository is released under the MIT License. See [LICENSE](LICENSE).
