# 更新日志 · Changelog

## v0.2.0 — 🎚️ 麦克风优先级与快捷键 / Mic priority and shortcuts

- 🎚️ **麦克风优先级**：首选麦克风从一个变成一份可排序的列表。不用蓝牙麦时用最靠前的那个；它被拔掉就换下一个，插回来再切回去（正在使用当前麦克风时不打断）。v0.1.0 选过的首选麦克风会自动带过来（`UserDefaults` 键 `preferredMics`）。
  **Mic priority**: the preferred mic is now an ordered list. FreeMic uses the topmost connected one instead of a Bluetooth mic, moves to the next when it's unplugged, and returns when it's back (unless the current mic is in use). The mic picked in v0.1.0 carries over (`UserDefaults` key `preferredMics`).
- ⌨️ **全局快捷键**：在设置 → 快捷键里自己录制，可以静音 / 打开麦克风、切换到下一个麦克风、开关「禁用蓝牙麦克风」，屏幕顶部会弹出提示。默认都不设置，不需要额外权限。
  **Global shortcuts**: record your own in Settings → Shortcuts to mute or unmute the mic, switch to the next one, or toggle “Disable Bluetooth mic”, each confirmed at the top of the screen. None are set by default, and no permission is needed.
- 🔇 **静音麦克风**：一次静音所有麦克风，会议软件选了别的麦克风也有效；面板里也有开关，静音时菜单栏图标带标记。退出 FreeMic 时恢复，异常退出则在下次启动时恢复。虚拟声卡和 iPhone 麦克风只在正被选用时静音。
  **Mute mic** silences every mic at once, so it works even if a meeting app uses another one. There's a switch in the panel too, and the menu-bar icon shows it. It ends when FreeMic quits, or on the next launch after a crash. Virtual devices and iPhone mics are muted only while selected.
- 🪶 **后台更省电**：耳机电量从每分钟读一次改为每 5 分钟一次，打开面板时会再读。多数耳机的电量要靠启动系统工具 `system_profiler` 读取，这是常驻时最大的开销。
  **Lighter in the background**: headphone battery is read every 5 minutes instead of every minute, and again when the panel opens. For most headsets that means launching `system_profiler`, the biggest cost while idle.
- 🍺 **Homebrew 安装**：`brew tap dy1945/freemic https://github.com/dy1945/FreeMic`，再 `brew install --cask dy1945/freemic/freemic`。安装时会去掉 macOS 的隔离标记，首次打开不再被拦。
  **Homebrew**: run the two commands above. Installing clears macOS's quarantine flag, so the first launch isn't blocked.
- 💡 键盘灯快捷键的开关移到了设置 → 快捷键。
  The keyboard-light hotkeys' switch moved to Settings → Shortcuts.

---

## v0.1.0 — ⭐ 首选麦克风 / Preferred mic

- ⭐ **首选麦克风**：在设置里选一个麦克风，离开蓝牙麦时切到它，重新插上时也会切回来（正在使用当前麦克风时不打断）。默认「自动」，内置麦优先。
  **Preferred mic**: pick one in Settings; FreeMic uses it instead of a Bluetooth mic, and goes back to it when it's plugged in again (unless the current mic is in use). The default, Automatic, puts the built-in mic first.
- 🔒 **「禁用蓝牙麦克风」只锁蓝牙麦**：开启时仍可在面板里切换 USB 等其他麦克风。
  **“Disable Bluetooth mic” only locks Bluetooth mics**: USB and other mics can still be picked in the panel.
- 🚀 **登录时自动启动**：设置里新增开关，不用再去系统设置手动添加。
  **Launch at login**: a switch in Settings, no more adding it by hand in System Settings.
- ⬆️ **检查更新**：每天向 GitHub 查询一次，有新版本时在面板里提示，不会自动下载安装（`UserDefaults` 键 `checkForUpdates`，默认开）。
  **Update check**: asks GitHub once a day and shows new versions in the panel; never downloads or installs by itself (`UserDefaults` key `checkForUpdates`, default on).

### 修复 / Fixes

- 🖥️ **没有内置麦的 Mac 也会在会议结束后切回**：改用其他实体麦克风。虚拟声卡和 iPhone 麦克风不会被自动选中。
  **Macs without a built-in mic now switch back after calls too**, to another physical mic. Virtual devices and iPhone mics aren't picked automatically.

---

## v0.0.9 — 🔗 直连 FreeBuds（原型）/ FreeBuds direct link (prototype)

设置里新增「直连 FreeBuds」（`UserDefaults` 键 `freeBudsDirectLink`，默认关）。打开后走耳机自己的蓝牙数据通道读取信息，**只读**，不修改耳机设置；首次打开会请求蓝牙权限。
New setting “FreeBuds direct link” (`UserDefaults` key `freeBudsDirectLink`, off by default). It reads from the headset over its own Bluetooth data channel. **Read-only**; asks for Bluetooth permission when first switched on.

- 🙏 **致谢**：协议资料参考自开源项目 [OpenFreebuds](https://github.com/melianmiko/OpenFreebuds)（GPL-3.0），感谢作者与贡献者。FreeMic 为独立实现，未使用其代码。
  **Thanks** to the open-source project [OpenFreebuds](https://github.com/melianmiko/OpenFreebuds) (GPL-3.0) and its contributors for the protocol reference. FreeMic is an independent implementation and uses none of its code.
- 🔋 **精确电量**：左耳 / 右耳 / 充电盒分别显示，充电中带闪电标记；面板新增电量条，连接卡片显示三个圆环。
  **Exact battery** for left / right / case, with a bolt while charging: a strip in the panel and three rings on the connect card.
- 📦 **开盖提示**：连上时两只耳机还在盒里，卡片显示「已开盖 · 取出即可使用」。30 秒内再次开盖也会弹出。
  **Lid-open prompt**: if both buds are still in the case when they connect, the card says “Case open · ready to use”. Lifting the lid again within 30 s shows it again.
- 🎬 **开盖动画重做**：盒盖沿后侧铰链向后翻开、露出内侧，始终与底座相连，耳机从盒中升起。
  **Lid animation redrawn**: the lid tips back on its rear hinge and shows its inside, attached to the case throughout, as the buds rise out.
- 🎄 **卡片皮肤**：连接卡片可以换肤，先提供「原装」和「圣诞」（雪顶盒盖、毛衣图案、盒内彩灯、戴圣诞帽的耳机、飘雪）。在设置 → 开盖卡片里点选，点了就播放一次（`UserDefaults` 键 `connectCardSkin`）。
  **Card skins**: the connect card can change its look — Original and Christmas (snowy lid, knitted pattern, fairy lights, buds in Santa hats, falling snow) to start with. Pick one in Settings → Connect Card and it plays right away (`UserDefaults` key `connectCardSkin`).
- 📷 **官方原图**：「原装」皮肤认得 FreeBuds Pro 5 和 FreeClip 2，直接用华为官网的产品图做开盖动画，并可在设置里选配色（`UserDefaults` 键 `headsetColours`）。产品图来源于网络公开资料（华为官网），版权归华为所有。从源码编译时先运行 `uv run tools/device_art.py` 下载；没有图片时用手绘款。
  **Official photos**: the Original skin recognises FreeBuds Pro 5 and FreeClip 2 and opens the case in Huawei's own product photo, in the colour picked in Settings (`UserDefaults` key `headsetColours`). The photos come from publicly available material (Huawei's website) and are © Huawei. When building from source, fetch them with `uv run tools/device_art.py`; without them the app uses its drawings.
- 📎 **适配 FreeClip 2**：其他皮肤下画成耳夹造型，不再是耳机柄。
  **FreeClip 2**: drawn as clip-on buds in the other skins, instead of stems.
- ⚙️ **独立设置窗口**：面板只留常看的状态和「禁用蓝牙麦克风」，其余开关、手势说明、语言和关于都移到「设置…」。
  **Settings window**: the panel keeps the live status and “Disable Bluetooth Mic”; every other switch, the gesture list, language and About moved to “Settings…”.
- 👆 **手势提示**：读取耳机当前的手势设置，在连接卡片底部显示一行，完整列表在设置窗口里。
  **Gesture hints**: the gestures as currently set on the headset — one line on the connect card, the full list in the settings window.
- 💬 **降噪反馈**：在耳机上切换降噪 / 透传 / 关闭时，屏幕顶部弹出胶囊确认。
  **Noise-control feedback**: a pill confirms switching between noise cancellation, awareness and off on the buds.
- 📱 **双连接**：面板显示耳机同时连着的另一台设备。耳机掉到通话音质、而它报告是另一台设备在使用时，不再报琥珀色警告。
  **Dual connection**: the panel shows the other device the headset is connected to. When the headset drops to call quality and reports that its other device is using it, the amber warning stays off.

### 修复 / Fixes

- 📞 **手机通话不再误报**：耳机同时连着 Mac 和手机、手机在通话时，只要本机既没用耳机麦也没往耳机放声，就显示「其他设备通话中 · 本机未受影响」，不变琥珀色、不发通知。不需要打开「直连 FreeBuds」。
  **No false alarm during phone calls**: with a headset on both the Mac and a phone, a phone call no longer turns the Mac amber or posts a notification as long as nothing on the Mac uses the headset's mic or plays to it. Works without the FreeBuds direct link.
- ⌨️ **键盘灯快捷键可以关闭**：设置里新增开关（`UserDefaults` 键 `keyboardLightHotkeys`，默认开）。关掉后，文本框和终端里的 `⌃K`「删除到行尾」恢复可用。
  **The keyboard-light hotkeys can be turned off** in Settings (`UserDefaults` key `keyboardLightHotkeys`, default on), which gives `⌃K` "delete to end of line" back to text fields and terminals.
- 🔋 **电量不再可能显示成键盘 / 鼠标的**：按设备名匹配，兜底时只接受音频类设备。
  **The battery badge can't show a keyboard's or mouse's level any more**: readings are matched by device name, and the fallback only accepts audio devices.
- 🏝️ 设置里新增音量提示的开关（`UserDefaults` 键 `volumeHUDEnabled`，默认开）。
  A switch for the volume HUD (`UserDefaults` key `volumeHUDEnabled`, default on).
- ⚡️ 插拔设备时只刷新一次；电量读取 30 秒内不重复，不再同时启动多个 `system_profiler`。
  Plugging a device refreshes once, and battery reads are throttled to 30 s, so several `system_profiler` runs no longer start at once.
- 🌐 「未知设备」随界面语言切换；`build.sh` 额外输出 `FreeMic-v<版本>.zip` 及 sha256，供 GitHub Release / Homebrew 使用。
  "Unknown device" is localized; `build.sh` also emits `FreeMic-v<version>.zip` and its sha256 for GitHub Releases / Homebrew.

---

## v0.0.8 — 🎉 连接动效卡片 / Connect card

- 致敬 FreeBuds 开盖弹窗：蓝牙耳机连上 Mac 的瞬间，刘海里「长」出一张黑色卡片——胶囊先从刘海尺寸展开成卡片，充电盒翻盖，两只耳机错峰弹出并缓慢悬浮，左耳 / 右耳 / 充电盒电量圆环依次转满、百分比数字同步跳动。悬停暂停倒计时，单击立刻收起，约 6 秒后自动缩回刘海；无刘海机型从屏幕顶边垂下。
  A nod to the FreeBuds lid-open pop-up: as soon as a Bluetooth headphone connects, a black card grows out of the notch — the pill expands into a card, the case lid flips open, the buds pop out one after the other and hover, and the Left / Right / Case battery rings sweep up with counting percentages. Hover pauses the countdown, a click dismisses it, and it shrinks back into the notch after ~6s (it hangs from the top edge on Macs without a notch).
- 电量往往要 1–2 秒才读到（第三方耳机走 `system_profiler`），卡片先显示「正在读取电量…」，读到后圆环再动画填充；只报总电量的耳机显示单个圆环，头戴式耳机换成耳机图标入场。
  Battery often takes a second or two to read (third-party headsets go through `system_profiler`), so the card shows “Reading battery…” and animates the rings in once it arrives. Single-level devices get one ring; over-ear headphones get a headphones glyph.
- 只在真实的连接切换时弹出（启动时已连接不弹），同一耳机 30 秒内不重复弹；调音量时让位给音量胶囊。尊重「减弱动态效果」辅助功能设置（关闭悬浮动画）。
  Plays only on a real connect transition (not for the state at launch), at most once per device per 30s, and yields to the volume HUD. Honors “Reduce motion” (no idle hover).
- 点击面板左上角的耳机图标可随时重播；新增设置项「连接耳机时弹出动画卡片」（`UserDefaults` 键 `connectCardOnConnect`，默认开）；`FreeMic --demo-card` 启动即预览。
  Click the headphone icon at the panel's top-left to replay it; new setting “Show card when headphones connect” (`UserDefaults` key `connectCardOnConnect`, default on); `FreeMic --demo-card` previews it on launch.

---

## v0.0.7 — A2DP / HFP 状态感知与占用归因 / A2DP / HFP awareness & offender attribution

- 🚦 **实时 profile 显示**：面板头部与菜单栏图标直接告诉你耳机此刻是 **A2DP 高音质**（绿色）还是 **HFP 通话模式**（琥珀色，音质降级）。判定用双重信号：蓝牙输出的 CoreAudio 采样率（< 32kHz 即通话模式）+ 蓝牙麦的 IO 占用状态，任一成立即判 HFP，避免单一信号滞后。
  **Live profile display**: the panel header and menu-bar glyph now show whether the headset is in **A2DP high-quality** (green) or **HFP call mode** (amber, degraded). Detection ORs two signals — the output's CoreAudio sample rate (< 32kHz means call mode) and the Bluetooth mic's running state — so neither signal's lag leaves a blind spot.
- 🔍 **占用归因**：有 App **绕过默认输入锁定、直接打开蓝牙麦**时，面板弹出琥珀色横幅**点名占用者**（macOS 12+ AudioProcessObject API），并可推送系统通知（默认开启，首次真正触发时才请求通知权限）；占用结束后保留「上次占用」记录。`--list` 的 "HFP suspect" 与 `--watch` 日志也同步点名。
  **Offender attribution**: when an app opens the Bluetooth mic *directly* — bypassing the default-input lock — an amber banner **names the culprit** (macOS 12+ AudioProcessObject API), with an optional system notification (on by default; permission is only requested on the first real event). A "last mic grab" note lingers after the episode ends. `--list`'s "HFP suspect" and `--watch` logs name names too.
- 新增设置项「音质降级（HFP）时通知我」（`UserDefaults` 键 `hfpDegradeNotify`，默认开）。
  New setting “Notify when audio degrades (HFP)” (`UserDefaults` key `hfpDegradeNotify`, default on).

---

## v0.0.6 — 键盘灯：开灯始终最低亮度 / Keyboard light: always turn on at minimum brightness

- `Control + K` 开灯时不再恢复上次的亮度，而是固定用最低亮度（1/16 ≈ 6.25%，即系统 F 键调节的最低一档），需要更亮再用 `Control + Option + =` 逐档调高。
  `Control + K` no longer restores the last brightness when turning on; it always lands on the minimum level (1/16 ≈ 6.25%, the system's lowest F-key step). Brighten from there with `Control + Option + =` if needed.

---

## v0.0.5 — 🥚 键盘灯彩蛋 / Keyboard-light easter egg

一个纯属玩乐的隐藏小彩蛋：用全局快捷键点亮 / 调节 Mac 的键盘背光，屏幕顶部还会掉下一枚灵动岛风格的胶囊提示。

A hidden, just-for-fun easter egg: use global hotkeys to toggle and dial the Mac's keyboard backlight, with a Dynamic-Island-style pill dropping from the top of the screen for feedback.

**快捷键 / Hotkeys**

| 快捷键 / Hotkey | 功能 / Action |
| --- | --- |
| `Control + K` | 开 / 关键盘背光 · Toggle backlight on/off |
| `Control + Option + =`（+ 键） | 调亮一档（+20%）· Brighten one step (+20%) |
| `Control + Option + -` | 调暗一档（−20%）· Dim one step (−20%) |

**说明 / Notes**

- 全局生效，App 在后台也能用；基于 Carbon `RegisterEventHotKey`，**无需辅助功能 / 输入监控权限**。
  Works system-wide even when the app is in the background; built on Carbon `RegisterEventHotKey`, so **no Accessibility / Input-Monitoring permission** is needed.
- 背光通过私有的 `CoreBrightness` 接口控制，尽力而为：没有背光键盘的机型会静默忽略。开 / 关会记住上次的非零亮度并恢复。
  The backlight is driven through the private `CoreBrightness` API on a best-effort basis: Macs without a backlit keyboard simply no-op. The on/off toggle remembers and restores your last non-zero level.

**另外 / Also in this release**

- 🔋 头部新增蓝牙耳机**电量徽章**：当蓝牙耳机作为输出且上报电量时，显示总电量与左 / 右 / 仓的分项。
  🔋 A Bluetooth-headphone **battery badge** in the header: when a Bluetooth headphone is the output and reports a level, it shows the overall charge plus per-bud / case detail.

---

## v0.0.4

- 状态感知的菜单栏图标（蓝牙输出转绿、内置麦锁定显示小锁）。
  State-aware menu-bar icon (green for Bluetooth output, lock badge when the built-in mic is locked).
