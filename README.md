# FreeMic

[English](README.en.md) · **中文**

一个清新风格的 macOS 菜单栏小工具：显示当前蓝牙耳机与所有输入设备，一键切换麦克风输入（含切回内置麦克风）。
新增 Apple AirPods 和 Huawei Freebuds Pro、FreeClip2 兼容，支持查看电量，降噪模式，支持选择皮肤，可自行定制。

<img width="746" height="422" alt="image" src="https://github.com/user-attachments/assets/a9b76553-e5db-405c-aedb-d931b463c75f" />
<img width="600" height="716" alt="image" src="https://github.com/user-attachments/assets/4e2a5ef6-8af3-46f1-8de1-ee0c40432d0a" />
<img width="1000" height="1016" alt="image" src="https://github.com/user-attachments/assets/200ffff9-546c-422e-a52e-da45e584a7dd" />
<img width="1000" height="1016" alt="image" src="https://github.com/user-attachments/assets/ca2da13c-d4f3-4742-9bfc-0579fe6da45c" />



![menubar app](https://img.shields.io/badge/macOS-13%2B-mint) ![swift](https://img.shields.io/badge/Swift-SwiftUI-orange)

## 解决什么问题

蓝牙耳机有两套互斥的工作模式：

- **A2DP**：单向高码率立体声输出，音乐 / 视频音质好，但**没有麦克风**。
- **HFP / SCO**（免提通话）：双向，能用耳机麦克风，但整条链路被强制降到**单声道、8–16 kHz 的电话级低码率**——这时连*输出*音质也一起垮掉，声音发闷。

问题就出在这里：**只要有 App 激活了耳机麦克风**（视频会议、语音通话最典型），macOS 会把整副耳机从 A2DP 强制切到 HFP，音质瞬间劣化；而**会议结束后系统往往不会自动切回**高码率模式，于是你得一直忍受闷糊的声音，直到手动去「声音」设置里折腾。

FreeMic 的思路很简单：**把麦克风输入留给内置麦克风，让蓝牙耳机始终待在 A2DP 高音质输出模式**。一键就能在「耳机麦克风」和「内置麦克风」之间切换，既能正常开会，又不牺牲听感。

## 功能

- 🎧 顶部显示当前作为音频输出的**蓝牙耳机**名称与连接状态（绿点 = 已连接）
- 🎙 列出所有**输入设备**（内置麦克风 / 蓝牙耳机麦克风 / 外接设备），点击即切换，当前项打勾
- 🔒 **禁用蓝牙麦克风**：开启后**任何时刻**输入只要变成蓝牙麦就被**立刻**拽回首选麦克风——从源头杜绝 HFP，耳机永远停在 A2DP 高音质。比"自动切回"更强势（主动、即时，不等会议结束）。开启时面板里的蓝牙麦**置灰上锁**，其他麦克风照常切换，自动切回开关交由它接管（默认关闭，opt-in）
- ⭐ **首选麦克风**：用 USB 麦的话，在设置里选它，离开蓝牙麦时就切到它，而不是内置麦；拔掉后重新插上也会自动切回来。默认「自动」：内置麦优先，没有内置麦的 Mac（如 Mac mini）用其他实体麦克风
- 🤖 **会议结束自动切回**：检测到蓝牙耳机麦克风被释放（视频会议 / 通话结束）后，自动把输入切回首选麦克风，让耳机回到 A2DP 高音质——**App 无关**，钉钉 / 飞书 / Zoom / 系统电话通吃（默认开启，可在设置里关闭）
- 🚦 **A2DP / HFP 状态感知**：实时显示耳机当前处于 **A2DP 高音质**还是 **HFP 通话模式**（音质降级）——面板头部状态行 + 菜单栏图标（A2DP 绿色、HFP 琥珀色）。判定依据是 CoreAudio 输出采样率（低于 32kHz 即通话模式）与蓝牙麦占用状态，双重信号互补。耳机同时连着手机、由**手机通话**导致的通话模式（本机既没用麦也没放声）显示为「其他设备通话中」，不报警
- 🔍 **占用归因**：一旦有 App **直接打开**蓝牙麦（绕过「默认输入」锁定，例如某些会议 / 语音 App 自己指定麦克风），面板立即弹出琥珀色横幅**点名是谁**（基于 macOS 12+ 的 AudioProcessObject API），并可发送系统通知（默认开启，首次触发时才请求通知权限）；结束后保留一条「上次占用」记录，方便秋后算账
- 🎉 **连接动效卡片（FreeBuds 开盖弹窗同款）**：蓝牙耳机一连上，屏幕顶部的刘海就「长」出一张黑色卡片——充电盒翻盖、两只耳机从盒里弹出并轻轻悬浮，左耳 / 右耳 / 充电盒电量圆环依次转满、数字跟着跳。悬停暂停、单击收起，约 6 秒自动缩回刘海。头戴式耳机换成耳机图标入场；只报总电量的耳机（多数 FreeBuds）显示单个圆环。点面板左上角的耳机图标可随时重播（默认开启，可在设置里关闭）
- 🎄 **卡片皮肤**：在设置 → 开盖卡片里给动效卡片换肤，目前有「原装」「圣诞」「凡人修仙」（玉瓶充电盒、竹剑耳机、飞剑剑阵）和「紫灵」（紫玉匣、玉笛耳机、面纱与飘带），均为原创绘制。「原装」可以显示 FreeBuds Pro 5 / FreeClip 2 的官方产品图，并按你的配色选择，见[使用官方产品图](#使用官方产品图从源码编译时)
- 🔗 **直连 FreeBuds（原型）**：走耳机自己的蓝牙数据通道，直接读取左右耳 / 充电盒的精确电量与充电状态、降噪模式、手势设置，以及双连接的另一台设备。开盖时卡片提示「已开盖」并附一行手势提示；在耳机上切换降噪时，屏幕顶部弹出反馈。**只读**，不修改耳机的任何设置。默认关闭，在设置 → 耳机与手势里打开，首次会请求蓝牙权限；适用于名称含 FreeBuds / FreeClip / FreeLace 的华为耳机
- 🏝️ **灵动岛音量提示**：调节音量时在屏幕顶部（刘海 / 灵动岛位置）弹出一枚悬浮胶囊，显示当前**输出设备名称**与音量（**进度条 + 百分比**），约 1.6 秒自动消失。单窗口复用、事件驱动，尽量轻量（默认开启，可在设置里关闭）
- 🌐 **中文 / English 界面**：默认跟随系统语言，也可在设置的「语言 / Language」里手动切换，即时生效
- 🔄 插拔耳机、系统切换设备时**自动刷新**（CoreAudio 监听，无需手动点）
- 🚀 **登录时自动启动**：在设置里打开即可
- ⬆️ **检查更新**：每天向 GitHub 查询一次有没有新版本，有就在面板里提示，由你自己下载，不会自动安装（默认开启，可在设置里关闭）。这是 FreeMic 唯一的联网请求
- 🪶 常驻菜单栏，无 Dock 图标（`LSUIElement`），纯系统 API、零第三方依赖
- 🥚 **小彩蛋**：全局快捷键玩转 Mac 键盘背光，顶部弹出胶囊提示、无需任何权限——`Control + K` 开 / 关（开灯始终最低亮度），`Control + Option + =`（+ 键）调亮、`Control + Option + -` 调暗（每档 20%；用 =/- 键避开 Magnet 的 ⌃⌥+方向键；开启时文本框和终端里的 ⌃K「删除到行尾」会失效，可在设置里关闭）

## 构建与运行

需要 Swift 工具链（Xcode 或 Command Line Tools 均可）：

```bash
./build.sh          # 编译 + 打包成 FreeMic.app（arm64 + x86_64 通用二进制）
open FreeMic.app    # 启动，图标出现在菜单栏
```

调试设备检测（命令行打印，不开界面）：

```bash
FreeMic.app/Contents/MacOS/FreeMic --list
```

## 安装与首次打开

自己编译出来的 `FreeMic.app` 可直接 `open`。但如果是**从网上下载**别人发布的版本，由于本项目目前只做了**临时签名（ad-hoc）**、未经 Apple 公证，首次打开会被 Gatekeeper 拦下（提示「无法验证开发者」）。放行方式二选一：

- **右键** App → **打开** → 在弹窗里再点「打开」；或到 `系统设置 → 隐私与安全性 → 仍要打开`
- 或终端执行：`xattr -dr com.apple.quarantine /路径/FreeMic.app`

> 想做到双击零警告，需要 Apple 开发者账号（$99/年）做 **Developer ID 签名 + 公证**——`build.sh` 末尾已留好对应步骤的注释模板。无需上架 App Store。

## 开机自启（可选）

把 `FreeMic.app` 放进「应用程序」文件夹，在设置 → 通用里打开「登录时自动启动」。也可以在 `系统设置 → 通用 → 登录项` 里管理。

## 结构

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
| `Sources/FreeMic/VioletSkin.swift` | 「紫灵」皮肤的贴图 |
| `Sources/FreeMic/LayerAnimation.swift` | 皮肤里持续播放的动画，交给 Core Animation 合成以省 CPU |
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

## 说明

切换默认输入设备使用 CoreAudio 公共 API，不采集音频，因此**无需麦克风权限**。只有打开「直连 FreeBuds」才需要蓝牙权限，不打开就不会请求。

### 自动切回是怎么判断「会议结束」的

不靠识别具体 App（钉钉 / 飞书 / Zoom……那样既脆弱又要逐个适配），而是直接听音频会话状态：

1. 监听每个**蓝牙输入设备**的 `kAudioDevicePropertyDeviceIsRunningSomewhere`——耳机麦克风被占用（进入 HFP 通话）时为 `true`，被释放时变 `false`。
2. 捕捉到 `true → false`（麦克风刚被放开）后，**去抖 1.8 秒**再复检，避开 HFP→A2DP 拆链抖动和会议中途的短暂静音。
3. 仅当此刻**默认输入仍是蓝牙设备**、它**确已空闲**、且**有别的麦克风可用**时，才切回：首选麦克风优先，其次内置麦，再次其他实体麦克风。虚拟声卡和 iPhone 麦克风只有被你设为首选时才会用。

因此它**与会议软件无关**，钉钉 / 飞书 / Zoom / 系统电话乃至任何占用耳机麦克风的程序都适用；整条链路只读 CoreAudio 属性，**同样无需任何权限**。该配置**默认开启**，可在设置里随时关闭（持久化在 `UserDefaults`，键 `autoRevertToBuiltInMic`）。

### 使用官方产品图（从源码编译时）

```bash
uv run tools/device_art.py   # 从华为官网下载并拆层，存到 Resources/DeviceArt/
./build.sh
```

Release 里的 App 已经带图；自己从源码编译时才需要这一步，图片不在仓库里。没有图片时，卡片使用手绘造型。产品图来源于网络公开资料（华为官网），版权归华为所有。

### 直连 FreeBuds 的限制

- 协议没有官方文档，来自社区逆向，固件更新可能使其失效。读不到时自动退回系统提供的电量。
- 只在耳机**已连上这台 Mac、并且是当前输出设备**时工作，不会主动去连耳机，以免把它从手机上抢过来。
- 播放 / 暂停、切歌这类手势走的是系统媒体键，耳机不会通过数据通道上报，所以没有对应的反馈；音量手势由音量提示负责。
- 遇到问题可在设置 → 耳机与手势里复制诊断信息，内容是耳机发来的原始数据，不含已配对设备的名称和地址。

## 致谢与参考来源
- **[OpenFreebuds](https://github.com/melianmiko/OpenFreebuds)**（作者 [melianmiko](https://github.com/melianmiko) 及贡献者，GPL-3.0）—— 特别感谢！「直连 FreeBuds」能做出来，全靠这个项目对华为耳机蓝牙协议的逆向研究。FreeMic 参考了它的协议资料：数据帧格式与校验方式，电量、降噪、手势、双连接的命令编号和字段含义，以及各型号支持的功能。FreeMic 用 Swift 独立实现，没有复制它的代码。想在电脑上完整控制华为耳机，推荐直接用它
- [华为官网](https://consumer.huawei.com/cn/headphones/) —— [FreeBuds Pro 5](https://consumer.huawei.com/cn/headphones/freebuds-pro-5/)、[FreeClip 2](https://consumer.huawei.com/cn/headphones/freeclip2/) 的产品图与配色名称。产品图来源于网络公开资料，版权归华为所有，仅用于展示对应型号。FreeMic 与华为无关联，如有侵权请提 issue，会立即移除
- [LINUX DO](https://linux.do/) - 新的理想型社区

## 许可协议

本项目基于 [MIT License](LICENSE) 开源，可自由使用、修改与分发。
