# FreeMic

**English** · [中文](README.md)

**Keep your Bluetooth headphones sounding good during calls.** FreeMic is a free, open-source macOS menu bar app: it leaves the microphone to your Mac so the headset stays in high-quality mode, and when an app grabs the Bluetooth mic, it tells you which one.

[![Release](https://img.shields.io/github/v/release/dy1945/FreeMic?color=2ec4a6)](https://github.com/dy1945/FreeMic/releases/latest) ![macOS 13+](https://img.shields.io/badge/macOS-13%2B-2ec4a6) ![Universal](https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-2ec4a6) [![MIT](https://img.shields.io/badge/license-MIT-2ec4a6)](LICENSE)

<p align="center">
  <img src="https://github.com/user-attachments/assets/4e2a5ef6-8af3-46f1-8de1-ee0c40432d0a" width="300" align="middle" alt="The FreeMic menu bar panel: headset battery, noise control and input devices">
  &nbsp;&nbsp;
  <img src="https://github.com/user-attachments/assets/a9b76553-e5db-405c-aedb-d931b463c75f" width="373" align="middle" alt="The card that drops from the notch when headphones connect">
</p>

## The problem it solves

A Bluetooth headset has two mutually exclusive modes:

| Mode | Sound | Headset mic |
|------|-------|-------------|
| **A2DP** | High-bitrate stereo | Unavailable |
| **HFP / SCO** (calls) | Mono, 8–16 kHz telephone quality | Available |

As soon as an app opens the headset mic (video meetings and voice calls are the classic cases), macOS switches the whole headset to HFP, and **everything you hear turns muffled too**. After the call, the system often doesn't switch back.

FreeMic picks up your voice with the built-in mic (or your USB mic) and leaves the headset to playback, so it stays in A2DP.

## Install

1. Download the latest zip from [Releases](https://github.com/dy1945/FreeMic/releases/latest), unzip it and drag `FreeMic.app` into Applications.
2. macOS blocks the first launch because FreeMic isn't notarized by Apple. Double-click it once, then go to `System Settings → Privacy & Security` and click “Open Anyway”. On macOS 14 and earlier you can also right-click the app → “Open”.

Or allow it from Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/FreeMic.app
```

Requires macOS 13 or later, on Apple Silicon or Intel.

> The preferred mic, launch at login, update check and Cultivation skin aren't in a release yet. To try them now, [build from source](#build-from-source).

## Features

### 🎙 Protect the sound

- **One-click mic switching**: the panel lists every input device; click one to use it.
- **Auto-revert after calls**: when the headset mic is released, the input goes back to your preferred mic. Works with any conferencing app or system call (on by default).
- **Disable Bluetooth mic**: switches away the moment the input becomes a Bluetooth mic, without waiting for the call to end. Other mics can still be picked (off by default).
- **Preferred mic**: pick your USB mic and FreeMic returns to it when you plug it back in. The default, Automatic, puts the built-in mic first and uses another physical mic on Macs without one (such as a Mac mini).

### 🔍 See who's using the mic

- **Names the app**: some meeting apps bypass the system setting and open the Bluetooth mic directly. FreeMic shows the app's name in the panel, can send a notification, and keeps a “last mic grab” note afterwards.
- **Sound quality at a glance**: a green menu bar icon means A2DP, amber means HFP call mode. A call on your phone shows as “In a call on another device” instead of a warning.

### 🎧 Connect card

When headphones connect, a card drops from the notch: the case flips open, the buds rise and the battery rings fill up. Hover to pause, click to dismiss; it goes away after about 6 seconds. Headsets that only report one combined level show a single ring, and over-ear headphones get a headphones icon.

<p align="center">
  <img src="docs/images/connect-card.gif" width="400" alt="The opening animation in the Cultivation skin">
</p>

Change its look in Settings → Connect Card, with Original, Christmas and Cultivation skins:

<p align="center">
  <img src="docs/images/skins-en.png" width="460" alt="Three card skins: Original, Christmas and Cultivation">
</p>

Original can also show the official product photo of FreeBuds Pro 5 and FreeClip 2, in your colour:

<p align="center">
  <img src="https://github.com/user-attachments/assets/ca2da13c-d4f3-4742-9bfc-0579fe6da45c" width="420" alt="Picking a FreeBuds Pro 5 or FreeClip 2 colour in Settings">
</p>

### 🔗 FreeBuds direct link (prototype)

Reads the exact left / right / case battery, noise-control mode, gesture settings and the other connected device from FreeBuds / FreeClip / FreeLace headsets, and confirms at the top of the screen when you switch noise control on the buds. **Read-only**: it never changes a headset setting. Off by default; switch it on in Settings → Headset & Gestures, which asks for Bluetooth permission the first time.

AirPods and other headsets use the battery level macOS reports and don't need this.

### ✨ Also

- **Volume HUD**: shows the output device and volume at the top of the screen (can be turned off).
- **Launch at login**: in Settings → General.
- **Update check**: asks GitHub once a day and tells you about new versions; never installs by itself (can be turned off).
- **中文 / English UI**: follows the system language, or pick one in Settings.
- **Keyboard-light easter egg**: `⌃K` toggles the keyboard backlight, `⌃⌥=` brightens and `⌃⌥-` dims. While it's on, `⌃K` no longer deletes to the end of the line in text fields and terminals; you can turn it off in Settings.

## Privacy and permissions

- **No recording, no microphone permission**: FreeMic only reads and switches the system's audio devices.
- **Bluetooth permission** is requested only if you switch on the FreeBuds direct link, and notification permission only the first time there's something to report.
- **The only network request** is the update check, which you can turn off.
- Pure system APIs, no third-party dependencies.

## Build from source

Requires Xcode or the Command Line Tools:

```bash
./build.sh          # compile and package FreeMic.app (arm64 + x86_64)
open FreeMic.app    # the icon appears in the menu bar
```

A build of your own opens without a warning. To debug device detection, print what FreeMic sees:

```bash
FreeMic.app/Contents/MacOS/FreeMic --list
```

### Official product photos (when building from source)

```bash
uv run tools/device_art.py   # downloads from Huawei's site and cuts the layers into Resources/DeviceArt/
./build.sh
```

The released app already includes them; this is only for building from source, as the photos aren't in the repository. Without them the card uses its own drawings. The photos come from publicly available material (Huawei's website) and are © Huawei.

## How it works

<details>
<summary><b>How it knows the call ended</b></summary>

<br>

It doesn't identify specific apps (fragile and requires per-app adaptation); it listens to the audio session state directly:

1. It listens to `kAudioDevicePropertyDeviceIsRunningSomewhere` on every **Bluetooth input device** — `true` while the headset mic is in use (an HFP call), `false` once released.
2. On a `true → false` transition (the mic was just released), it **debounces 1.8s** and re-checks, to ride out HFP→A2DP teardown jitter and brief mid-meeting mutes.
3. It only reverts when the **default input is still a Bluetooth device**, that device is **genuinely idle**, and there is **another mic to use**: the preferred mic first, then the built-in one, then any other physical mic. Virtual devices and iPhone mics are only used if you make them the preferred mic.

So it's **conferencing-app-agnostic** — works with any app that grabs the headset mic; the whole path only reads CoreAudio properties, so it likewise **needs no permission**. It's **on by default** and can be toggled off in Settings (persisted in `UserDefaults`, key `autoRevertToBuiltInMic`).

</details>

<details>
<summary><b>Limits of the FreeBuds direct link</b></summary>

<br>

- The protocol is undocumented and reverse-engineered by the community, so a firmware update may break it. When it can't be read, battery falls back to what macOS reports.
- It only works while the headset is **already connected to this Mac and is the current output**. FreeMic never connects the headset itself, so it can't pull it away from your phone.
- Play / pause and track gestures reach the Mac as media keys, not over the data channel, so there's no feedback for them. Volume gestures are covered by the volume HUD.
- If something's off, copy the diagnostics from Settings → Headset & Gestures. They contain the raw data the headset sent, without the names or addresses of paired devices.

</details>

<details>
<summary><b>Code structure</b></summary>

<br>

| File | Role |
|------|------|
| `Sources/FreeMic/FreeMicApp.swift` | Entry point, `MenuBarExtra` menu bar scene |
| `Sources/FreeMic/AudioManager.swift` | Observable state model wrapping read/switch/listen |
| `Sources/FreeMic/CoreAudioHelpers.swift` | Typed wrappers over the CoreAudio HAL property API |
| `Sources/FreeMic/PopoverView.swift` | The fresh-styled panel UI |
| `Sources/FreeMic/VolumeHUD.swift` | Dynamic-Island-style volume HUD (`NSPanel` + SwiftUI) |
| `Sources/FreeMic/SettingsView.swift` | Settings window (General / Headset & Gestures / Connect Card) |
| `Sources/FreeMic/DevicePhoto.swift` | Opening animation for the official photos; models and colours |
| `tools/device_art.py` | Downloads the official photos and cuts them into layers |
| `Sources/FreeMic/CardSkin.swift` | Card skins: colours and artwork; add skins here |
| `Sources/FreeMic/CultivationSkin.swift` | Artwork for the Cultivation skin |
| `Sources/FreeMic/ConnectCard.swift` | Headphone connect card (case opens, buds pop out, battery rings) |
| `Sources/FreeMic/Localization.swift` | Lightweight in-code 中文 / English string table |
| `Sources/FreeMic/HeadsetLink.swift` | Direct link to Huawei headsets: when to connect, retries, state, diagnostics report |
| `Sources/FreeMic/HeadsetChannel.swift` | The Bluetooth data channel (IOBluetooth RFCOMM) |
| `Sources/FreeMic/HeadsetHUD.swift` | Pill confirming noise control switched on the buds |
| `Sources/FreeMic/FreeBudsText.swift` | Localized names for noise-control modes and gestures |
| `Sources/FreeMic/LoginItem.swift` | Launch at login (`SMAppService`) |
| `Sources/FreeMic/UpdateChecker.swift` | Asks GitHub for the latest release once a day |
| `Sources/FreeMicCore/` | Rules for choosing a mic and comparing versions, no system frameworks |
| `Sources/FreeBudsKit/` | Huawei headset protocol: parsing and session logic, no system frameworks |
| `Tests/` | Protocol and rule tests (`swift test`, needs Xcode) |
| `icon_build/MakeIcon.swift` | Script generating the app icon + menu-bar template via CoreGraphics |
| `Resources/AppIcon.icns` | App icon bundled into the `.app` |
| `Info.plist` / `build.sh` | Config and script for packaging the `.app` |

</details>

## Thanks and sources

- **[OpenFreebuds](https://github.com/melianmiko/OpenFreebuds)** (by [melianmiko](https://github.com/melianmiko) and contributors, GPL-3.0) — a big thank you! The FreeBuds direct link exists because of this project's work reverse-engineering Huawei's Bluetooth protocol. FreeMic relied on it as a reference for the packet format and checksum, the command numbers and field meanings for battery, noise control, gestures and dual connection, and what each model supports. FreeMic is an independent Swift implementation and copies none of its code. For full control of a Huawei headset from a computer, use OpenFreebuds
- [Huawei's website](https://consumer.huawei.com/en/headphones/) — product photos and colour names of [FreeBuds Pro 5](https://consumer.huawei.com/en/headphones/freebuds-pro-5/) and [FreeClip 2](https://consumer.huawei.com/en/headphones/freeclip2/). The photos come from publicly available material, are © Huawei, and only serve to show the matching model. FreeMic isn't affiliated with Huawei; if there's a rights concern, open an issue and they'll be removed

## License

Released under the [MIT License](LICENSE) — free to use, modify, and distribute.
