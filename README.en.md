# FreeMic

**English** · [中文](README.md)

A clean, fresh-styled macOS menu bar utility: see your current Bluetooth headphones and every input device, and switch the microphone input in one click (including back to the built-in mic).

![menubar app](https://img.shields.io/badge/macOS-13%2B-mint) ![swift](https://img.shields.io/badge/Swift-SwiftUI-orange)

## The problem it solves

A Bluetooth headset has two mutually exclusive modes:

- **A2DP**: one-way, high-bitrate stereo output — great for music/video, but **no microphone**.
- **HFP / SCO** (hands-free): two-way, the headset mic works, but the whole link is forced down to **mono, 8–16 kHz telephone-grade bitrate** — and the *output* quality collapses with it, sounding muffled.

That's the trap: **the moment any app activates the headset mic** (video meetings and voice calls being the classic cases), macOS forces the headset from A2DP into HFP and audio quality instantly degrades — and **after the call, the system often doesn't switch back**, so you're stuck with muffled sound until you go dig through Sound settings.

FreeMic's idea is simple: **keep the mic input on the built-in microphone so the Bluetooth headset always stays in high-quality A2DP output**. One click toggles between the headset mic and the built-in mic — join meetings normally without sacrificing audio quality.

## Features

- 🎧 Shows the current **Bluetooth headphones** used for output, with connection status (green dot = connected)
- 🎙 Lists every **input device** (built-in mic / Bluetooth headset mic / external), click to switch; the active one is checked
- 🔒 **Disable Bluetooth Mic**: once on, **any time** the input becomes a Bluetooth mic it's **immediately** pulled back to your preferred mic — eliminating HFP at the source so the headset always stays in high-quality A2DP. Stronger than auto-revert (proactive and instant, doesn't wait for the call to end). While on, Bluetooth mics are **greyed out and locked** (other mics can still be picked) and it takes over the auto-revert toggle (off by default, opt-in)
- ⭐ **Preferred mic**: if you use a USB mic, pick it in Settings and FreeMic goes to it instead of the built-in one when it leaves a Bluetooth mic, and again when you plug it back in. The default, Automatic, puts the built-in mic first, and uses another physical mic on Macs without one (such as a Mac mini)
- 🤖 **Auto-revert after calls**: when the Bluetooth headset mic is released (video meeting / call ends), the input automatically switches back to your preferred mic, returning the headset to high-quality A2DP — **app-agnostic**, works with any conferencing app or system call (on by default, can be turned off in Settings)
- 🚦 **A2DP / HFP awareness**: see at a glance whether the headset is in **A2DP high-quality** or **HFP call mode** (degraded) — the header status line plus the menu-bar glyph (green = A2DP, amber = HFP). Detection combines the CoreAudio output sample rate (telephony rates mean call mode) with the Bluetooth mic's running state, so one signal covers the other. Call mode caused by **another device** (e.g. a phone call on dual-connected buds, with nothing on the Mac using the mic or playing) shows as "In a call on another device" instead of a warning
- 🔍 **Offender attribution**: when an app opens the Bluetooth mic *directly* — bypassing the default-input lock, as some meeting / voice apps do — an amber banner **names the culprit** (via the macOS 12+ AudioProcessObject API), optionally as a system notification (on by default; the permission prompt only appears on the first real event). A "last mic grab" note stays behind afterwards so you can settle the score later
- 🎉 **Connect card (à la FreeBuds lid-open pop-up)**: the moment a Bluetooth headphone connects, a black card grows out of the notch: the charging case flips open, both buds pop out and hover, and the Left / Right / Case battery rings sweep up with counting numbers. Hover pauses it, a click dismisses it, and it shrinks back into the notch after ~6s. Over-ear headphones get a headphones glyph instead; devices that only report one combined level (most FreeBuds) show a single ring. Click the headphone icon at the top-left of the panel to replay it anytime (on by default, can be turned off in Settings)
- 🎄 **Card skins**: change the card's look in Settings → Connect Card; Original, Christmas, Cultivation (a jade-vial case, bamboo-sword buds and circling flying swords) and Violet (a violet jade casket, flute-stemmed buds in veils and a silk scarf) so far, all drawn from scratch. Original can show the official product photo of FreeBuds Pro 5 / FreeClip 2 in your colour, see [Official product photos](#official-product-photos-when-building-from-source)
- 🔗 **FreeBuds direct link (prototype)**: talks to the headset over its own Bluetooth data channel to read exact left / right / case battery and charging state, noise-control mode, gesture settings, and the other device it's connected to. Opening the lid shows "Case open" on the card with a line of gesture hints; switching noise control on the buds pops up a confirmation at the top of the screen. **Read-only** — it never changes a headset setting. Off by default; switch it on in Settings → Headset & Gestures, which asks for Bluetooth permission the first time. For Huawei headsets with FreeBuds / FreeClip / FreeLace in their name
- 🏝️ **Dynamic Island volume HUD**: when you change the volume, a pill drops from the top of the screen (notch / Dynamic Island area) showing the current **output device name** and volume (**progress bar + percentage**), auto-dismissing after ~1.6s. A single reused window, event-driven, intentionally lightweight (on by default, can be turned off in Settings)
- 🌐 **中文 / English UI**: follows the system language by default, switchable on the fly via "语言 / Language" in Settings
- 🔄 **Auto-refresh** when devices are plugged/unplugged or the system switches devices (CoreAudio listeners, no manual refresh needed)
- 🚀 **Launch at login**: one switch in Settings
- ⬆️ **Update check**: asks GitHub once a day whether there's a new version and says so in the panel; you download it yourself, nothing is installed automatically (on by default, can be turned off in Settings). This is FreeMic's only network request
- 🪶 Lives in the menu bar with no Dock icon (`LSUIElement`); pure system APIs, zero third-party dependencies
- 🥚 **Easter egg**: global hotkeys to play with the Mac keyboard backlight, with a little pill at the top and no permissions required — `Control + K` toggles on/off (always turns on at minimum brightness), `Control + Option + =` (the "+" key) brightens and `Control + Option + -` dims (20% per step; the =/- keys steer clear of Magnet's ⌃⌥ + arrows; while on, ⌃K no longer deletes to the end of the line in text fields and terminals, so they can be turned off in Settings)

## Build & run

Requires a Swift toolchain (Xcode or Command Line Tools both work):

```bash
./build.sh          # compile + package into FreeMic.app (arm64 + x86_64 universal binary)
open FreeMic.app    # launch; the icon appears in the menu bar
```

Debug device detection (prints to the command line, no UI):

```bash
FreeMic.app/Contents/MacOS/FreeMic --list
```

## Install & first launch

A `FreeMic.app` you built yourself can be `open`ed directly. But a build **downloaded from the internet** is only **ad-hoc signed** (no Apple notarization), so Gatekeeper blocks the first launch ("cannot verify the developer"). Allow it one of two ways:

- **Right-click** the app → **Open** → click "Open" in the dialog; or go to `System Settings → Privacy & Security → Open Anyway`
- Or run in Terminal: `xattr -dr com.apple.quarantine /path/to/FreeMic.app`

> For a zero-warning double-click experience you need an Apple Developer account ($99/yr) for **Developer ID signing + notarization** — `build.sh` has a commented template for those steps at the end. No App Store needed.

## Launch at login (optional)

Put `FreeMic.app` in the Applications folder and turn on Settings → General → “Launch at login”. You can also manage it in `System Settings → General → Login Items`.

## Structure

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

## Notes

Switching the default input device uses the public CoreAudio API and does not capture audio, so **no microphone permission is required**. Only the FreeBuds direct link needs Bluetooth permission, and it isn't requested unless you switch that on.

### How auto-revert detects "the call ended"

It doesn't identify specific apps (fragile and requires per-app adaptation); it listens to the audio session state directly:

1. It listens to `kAudioDevicePropertyDeviceIsRunningSomewhere` on every **Bluetooth input device** — `true` while the headset mic is in use (an HFP call), `false` once released.
2. On a `true → false` transition (the mic was just released), it **debounces 1.8s** and re-checks, to ride out HFP→A2DP teardown jitter and brief mid-meeting mutes.
3. It only reverts when the **default input is still a Bluetooth device**, that device is **genuinely idle**, and there is **another mic to use**: the preferred mic first, then the built-in one, then any other physical mic. Virtual devices and iPhone mics are only used if you make them the preferred mic.

So it's **conferencing-app-agnostic** — works with any app that grabs the headset mic; the whole path only reads CoreAudio properties, so it likewise **needs no permission**. It's **on by default** and can be toggled off in Settings (persisted in `UserDefaults`, key `autoRevertToBuiltInMic`).

### Official product photos (when building from source)

```bash
uv run tools/device_art.py   # downloads from Huawei's site and cuts the layers into Resources/DeviceArt/
./build.sh
```

The released app already includes them; this is only for building from source, as the photos aren't in the repository. Without them the card uses its own drawings. The photos come from publicly available material (Huawei's website) and are © Huawei.

### Limits of the FreeBuds direct link

- The protocol is undocumented and reverse-engineered by the community, so a firmware update may break it. When it can't be read, battery falls back to what macOS reports.
- It only works while the headset is **already connected to this Mac and is the current output**. FreeMic never connects the headset itself, so it can't pull it away from your phone.
- Play / pause and track gestures reach the Mac as media keys, not over the data channel, so there's no feedback for them. Volume gestures are covered by the volume HUD.
- If something's off, copy the diagnostics from Settings → Headset & Gestures. They contain the raw data the headset sent, without the names or addresses of paired devices.

## Thanks and sources

- **[OpenFreebuds](https://github.com/melianmiko/OpenFreebuds)** (by [melianmiko](https://github.com/melianmiko) and contributors, GPL-3.0) — a big thank you! The FreeBuds direct link exists because of this project's work reverse-engineering Huawei's Bluetooth protocol. FreeMic relied on it as a reference for the packet format and checksum, the command numbers and field meanings for battery, noise control, gestures and dual connection, and what each model supports. FreeMic is an independent Swift implementation and copies none of its code. For full control of a Huawei headset from a computer, use OpenFreebuds
- [Huawei's website](https://consumer.huawei.com/en/headphones/) — product photos and colour names of [FreeBuds Pro 5](https://consumer.huawei.com/en/headphones/freebuds-pro-5/) and [FreeClip 2](https://consumer.huawei.com/en/headphones/freeclip2/). The photos come from publicly available material, are © Huawei, and only serve to show the matching model. FreeMic isn't affiliated with Huawei; if there's a rights concern, open an issue and they'll be removed

## License

Released under the [MIT License](LICENSE) — free to use, modify, and distribute.
