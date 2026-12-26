# FreeMic

[English](README.en.md) · **中文**

**开会时，蓝牙耳机的音质不再变差。** FreeMic 是一个免费、开源的 macOS 菜单栏小工具：把麦克风留给 Mac，让耳机一直保持高音质；有应用占用蓝牙麦克风时，直接告诉你是哪一个。

[![Release](https://img.shields.io/github/v/release/dy1945/FreeMic?color=2ec4a6)](https://github.com/dy1945/FreeMic/releases/latest) ![macOS 13+](https://img.shields.io/badge/macOS-13%2B-2ec4a6) ![Universal](https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-2ec4a6) [![MIT](https://img.shields.io/badge/license-MIT-2ec4a6)](LICENSE)

<p align="center">
  <img src="https://github.com/user-attachments/assets/4e2a5ef6-8af3-46f1-8de1-ee0c40432d0a" width="300" align="middle" alt="FreeMic 菜单栏面板：耳机电量、降噪状态和输入设备">
  &nbsp;&nbsp;
  <img src="https://github.com/user-attachments/assets/a9b76553-e5db-405c-aedb-d931b463c75f" width="373" align="middle" alt="耳机连接时从刘海弹出的卡片">
</p>

## 解决什么问题

蓝牙耳机有两套互斥的工作模式：

| 模式 | 音质 | 耳机麦克风 |
|------|------|------------|
| **A2DP** | 高码率立体声 | 不可用 |
| **HFP / SCO**（通话） | 单声道，8–16 kHz 电话音质 | 可用 |

只要有应用打开耳机麦克风（视频会议、语音通话最典型），macOS 就会把整副耳机切到 HFP，**连你听到的声音也一起变闷**。会议结束后，系统还常常不会自动切回来。

FreeMic 的办法是用内置麦克风（或你的 USB 麦）收音，让耳机只负责播放，始终停在 A2DP。

## 安装

1. 到 [Releases](https://github.com/dy1945/FreeMic/releases/latest) 下载最新的 zip，解压后把 `FreeMic.app` 拖进「应用程序」。
2. 首次打开会被 macOS 拦下，因为 FreeMic 没有做 Apple 公证。先双击一次，再到 `系统设置 → 隐私与安全性` 点「仍要打开」。macOS 14 及更早版本也可以右键 App →「打开」。

或者在终端里放行：

```bash
xattr -dr com.apple.quarantine /Applications/FreeMic.app
```

需要 macOS 13 或更高版本，Apple 芯片和 Intel 都支持。

> 首选麦克风、登录时自动启动、检查更新和「凡人修仙」皮肤还没有随 Release 发布，想先用可以[从源码编译](#从源码编译)。

## 功能

### 🎙 守住音质

- **一键切换麦克风**：面板列出所有输入设备，点一下就切换。
- **会议结束自动切回**：耳机麦克风一被释放，就切回首选麦克风。钉钉、飞书、Zoom、系统电话都适用（默认开启）。
- **禁用蓝牙麦克风**：输入一变成蓝牙麦就立刻切回，不用等会议结束。其他麦克风照常可选（默认关闭）。
- **首选麦克风**：用 USB 麦的话选它，拔掉再插上也会自动切回。默认「自动」：内置麦优先，没有内置麦的 Mac（如 Mac mini）用其他实体麦克风。

### 🔍 看清是谁在占用

- **点名占用的应用**：有些会议应用会绕过系统设置，直接打开蓝牙麦。FreeMic 会在面板上显示它的名字，也可以发系统通知，结束后保留「上次占用」记录。
- **音质状态一眼可见**：菜单栏图标绿色是 A2DP 高音质，琥珀色是 HFP 通话模式。手机通话造成的切换会显示「其他设备通话中」，不会误报。

### 🎧 耳机连接卡片

耳机连上时，刘海处弹出一张卡片：充电盒翻盖，耳机升起，电量圆环转满。悬停暂停，单击收起，约 6 秒后自动消失。只报总电量的耳机显示单个圆环，头戴式耳机显示耳机图标。

<p align="center">
  <img src="docs/images/connect-card.gif" width="400" alt="「凡人修仙」皮肤的开盖动画">
</p>

在设置 → 开盖卡片里可以换皮肤，有「原装」「圣诞」和「凡人修仙」三款：

<p align="center">
  <img src="docs/images/skins-zh.png" width="460" alt="三款卡片皮肤：原装、圣诞、凡人修仙">
</p>

「原装」还能显示 FreeBuds Pro 5 和 FreeClip 2 的官方产品图，并按你的配色选择：

<p align="center">
  <img src="https://github.com/user-attachments/assets/ca2da13c-d4f3-4742-9bfc-0579fe6da45c" width="420" alt="在设置里选择 FreeBuds Pro 5 和 FreeClip 2 的配色">
</p>

### 🔗 直连 FreeBuds（原型）

读取 FreeBuds / FreeClip / FreeLace 左右耳和充电盒的精确电量、降噪模式、手势设置，以及双连接的另一台设备；在耳机上切换降噪时，屏幕顶部会有提示。**只读**，不会修改耳机的任何设置。默认关闭，在设置 → 耳机与手势里打开，首次会请求蓝牙权限。

AirPods 等其他耳机使用 macOS 提供的电量，不需要打开这一项。

### ✨ 其他

- **音量提示**：调音量时，屏幕顶部显示当前输出设备和音量（可关闭）。
- **登录时自动启动**：在设置 → 通用里打开。
- **检查更新**：每天向 GitHub 查询一次，有新版本时提示，不会自动安装（可关闭）。
- **中文 / English 界面**：默认跟随系统，也可以手动切换。
- **键盘灯彩蛋**：`⌃K` 开关键盘背光，`⌃⌥=` 调亮，`⌃⌥-` 调暗。开启时，文本框和终端里的 `⌃K`「删除到行尾」会失效，可在设置里关闭。

## 隐私与权限

- **不录音，也不需要麦克风权限**：FreeMic 只读取和切换系统的音频设备。
- **蓝牙权限**只在你打开「直连 FreeBuds」时才请求，通知权限只在第一次需要提醒时请求。
- **唯一的联网请求**是检查更新，可以关掉。
- 纯系统 API，没有第三方依赖。

## 从源码编译

需要 Xcode 或 Command Line Tools：

```bash
./build.sh          # 编译并打包成 FreeMic.app（arm64 + x86_64）
open FreeMic.app    # 图标出现在菜单栏
```

自己编译的版本可以直接打开。想排查设备识别问题，可以在命令行打印检测结果：

```bash
FreeMic.app/Contents/MacOS/FreeMic --list
```

### 使用官方产品图（从源码编译时）

```bash
uv run tools/device_art.py   # 从华为官网下载并拆层，存到 Resources/DeviceArt/
./build.sh
```

Release 里的 App 已经带图；自己从源码编译时才需要这一步，图片不在仓库里。没有图片时，卡片使用手绘造型。产品图来源于网络公开资料（华为官网），版权归华为所有。

## 实现细节

<details>
<summary><b>怎么判断「会议结束」</b></summary>

<br>

不靠识别具体 App（钉钉 / 飞书 / Zoom……那样既脆弱又要逐个适配），而是直接听音频会话状态：

1. 监听每个**蓝牙输入设备**的 `kAudioDevicePropertyDeviceIsRunningSomewhere`——耳机麦克风被占用（进入 HFP 通话）时为 `true`，被释放时变 `false`。
2. 捕捉到 `true → false`（麦克风刚被放开）后，**去抖 1.8 秒**再复检，避开 HFP→A2DP 拆链抖动和会议中途的短暂静音。
3. 仅当此刻**默认输入仍是蓝牙设备**、它**确已空闲**、且**有别的麦克风可用**时，才切回：首选麦克风优先，其次内置麦，再次其他实体麦克风。虚拟声卡和 iPhone 麦克风只有被你设为首选时才会用。

因此它**与会议软件无关**，钉钉 / 飞书 / Zoom / 系统电话乃至任何占用耳机麦克风的程序都适用；整条链路只读 CoreAudio 属性，**同样无需任何权限**。该配置**默认开启**，可在设置里随时关闭（持久化在 `UserDefaults`，键 `autoRevertToBuiltInMic`）。

</details>

<details>
<summary><b>直连 FreeBuds 的限制</b></summary>

<br>

- 协议没有官方文档，来自社区逆向，固件更新可能使其失效。读不到时自动退回系统提供的电量。
- 只在耳机**已连上这台 Mac、并且是当前输出设备**时工作，不会主动去连耳机，以免把它从手机上抢过来。
- 播放 / 暂停、切歌这类手势走的是系统媒体键，耳机不会通过数据通道上报，所以没有对应的反馈；音量手势由音量提示负责。
- 遇到问题可在设置 → 耳机与手势里复制诊断信息，内容是耳机发来的原始数据，不含已配对设备的名称和地址。

</details>

<details>
<summary><b>代码结构</b></summary>

<br>

| 文件 | 作用 |
|------|------|
| `Sources/FreeMic/FreeMicApp.swift` | 入口，`MenuBarExtra` 菜单栏场景 |
| `Sources/FreeMic/AudioManager.swift` | 可观察状态模型，封装读取/切换/监听 |
| `Sources/FreeMic/CoreAudioHelpers.swift` | CoreAudio HAL 属性读写的类型化封装 |
| `Sources/FreeMic/PopoverView.swift` | 清新风格面板 UI |
| `Sources/FreeMic/VolumeHUD.swift` | 灵动岛风格音量悬浮窗（`NSPanel` + SwiftUI） |
| `Sources/FreeMic/SettingsView.swift` | 设置窗口（通用 / 耳机与手势 / 开盖卡片） |
| `Sources/FreeMic/ConnectCard.swift` | 耳机连接动效卡片（开盒 / 弹出 / 电量圆环） |
| `Sources/FreeMic/DevicePhoto.swift` | 官方产品图的分层开盖动画、型号与配色 |
| `tools/device_art.py` | 下载官方产品图并拆成图层 |
| `Sources/FreeMic/CardSkin.swift` | 卡片皮肤：配色与贴图；加皮肤改这里 |
| `Sources/FreeMic/CultivationSkin.swift` | 「凡人修仙」皮肤的贴图 |
| `Sources/FreeMic/HeadsetLink.swift` | 直连华为耳机：何时连接、重试、状态发布与诊断报告 |
| `Sources/FreeMic/HeadsetChannel.swift` | 蓝牙数据通道（IOBluetooth RFCOMM）的收发 |
| `Sources/FreeMic/HeadsetHUD.swift` | 在耳机上切换降噪时的反馈胶囊 |
| `Sources/FreeMic/FreeBudsText.swift` | 降噪模式 / 手势的中英文名称 |
| `Sources/FreeMic/LoginItem.swift` | 登录时自动启动（`SMAppService`） |
| `Sources/FreeMic/UpdateChecker.swift` | 每天查询一次 GitHub Release |
| `Sources/FreeMicCore/` | 选哪个麦克风、版本号比较的规则，不依赖系统框架 |
| `Sources/FreeBudsKit/` | 华为耳机协议的解析与会话逻辑，不依赖系统框架 |
| `Tests/` | 协议与规则测试（`swift test`，需要 Xcode） |
| `icon_build/MakeIcon.swift` | 用 CoreGraphics 生成 App 图标与菜单栏模板图的脚本 |
| `Resources/AppIcon.icns` | 打包进 `.app` 的应用图标 |
| `Info.plist` / `build.sh` | 打包成 `.app` 的配置与脚本 |

</details>

## 致谢与参考来源
- **[OpenFreebuds](https://github.com/melianmiko/OpenFreebuds)**（作者 [melianmiko](https://github.com/melianmiko) 及贡献者，GPL-3.0）—— 特别感谢！「直连 FreeBuds」能做出来，全靠这个项目对华为耳机蓝牙协议的逆向研究。FreeMic 参考了它的协议资料：数据帧格式与校验方式，电量、降噪、手势、双连接的命令编号和字段含义，以及各型号支持的功能。FreeMic 用 Swift 独立实现，没有复制它的代码。想在电脑上完整控制华为耳机，推荐直接用它
- [华为官网](https://consumer.huawei.com/cn/headphones/) —— [FreeBuds Pro 5](https://consumer.huawei.com/cn/headphones/freebuds-pro-5/)、[FreeClip 2](https://consumer.huawei.com/cn/headphones/freeclip2/) 的产品图与配色名称。产品图来源于网络公开资料，版权归华为所有，仅用于展示对应型号。FreeMic 与华为无关联，如有侵权请提 issue，会立即移除
- [LINUX DO](https://linux.do/) - 新的理想型社区

## 许可协议

本项目基于 [MIT License](LICENSE) 开源，可自由使用、修改与分发。
