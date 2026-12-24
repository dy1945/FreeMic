import SwiftUI
import AppKit
import FreeBudsKit

/// The clean, fresh-styled panel shown when clicking the menu bar icon.
struct PopoverView: View {
    @ObservedObject var audio: AudioManager
    @ObservedObject var headset: HeadsetLink
    @ObservedObject private var loc = Localization.shared
    @State private var showsGestures = false

    /// Soft mint accent — the "fresh" look.
    private let accent = Color(red: 0.18, green: 0.78, blue: 0.66)

    init(audio: AudioManager) {
        self.audio = audio
        headset = audio.headset
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if !batteryParts.isEmpty {
                batteryStrip.padding(.top, 12)
            }

            if audio.headphoneProfile == .hfp {
                hfpBanner
                    .padding(.top, 12)
                    .transition(.opacity)
            } else if let note = audio.lastHFPNote {
                HStack(spacing: 5) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 10))
                    Text(loc.t("上次占用麦克风：", "Last mic grab: ") + note)
                        .font(.system(size: 10))
                }
                .foregroundStyle(.tertiary)
                .padding(.top, 8)
                .transition(.opacity)
            }

            if headset.status == .ready {
                headsetDetails.padding(.top, 12)
            }

            Divider().padding(.vertical, 12)

            sectionTitle(loc.t("输入设备", "Input Devices"))

            if audio.inputDevices.isEmpty {
                Text(loc.t("未发现可用输入设备", "No input devices found"))
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 2) {
                    ForEach(audio.inputDevices) { dev in
                        inputRow(dev)
                    }
                }
            }

            Divider().padding(.vertical, 12)

            settingsSection

            Divider().padding(.vertical, 12)

            footer
        }
        .padding(16)
        .frame(width: 300)
        .animation(.easeInOut(duration: 0.2), value: audio.headphoneProfile)
    }

    /// Amber banner shown while the headset is stuck in HFP call mode. It names
    /// the app only when Bluetooth input IO is active; output-only HFP instead
    /// explains that playback or system routing triggered the degraded profile.
    private var hfpBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(bannerTitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(bannerDetail)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
    }

    private var bannerTitle: String {
        if audio.bluetoothMicIsRunning {
            if let who = audio.hfpMicUsers.first {
                return String(
                    format: loc.t("%@ 正在占用耳机麦克风", "%@ is using the headphone mic"),
                    who)
            }
            return loc.t(
                "通话模式（HFP）· 蓝牙麦克风正在使用",
                "Call mode (HFP) · Bluetooth mic is active")
        }
        return loc.t(
            "通话模式（HFP）· 输出已降为电话音质",
            "Call mode (HFP) · output switched to call quality")
    }

    private var bannerDetail: String {
        if audio.bluetoothMicIsRunning {
            return loc.t(
                "输出已降为电话音质，占用结束后自动恢复 A2DP",
                "Output degraded to call quality; A2DP resumes when the mic is released")
        }
        return loc.t(
            "未检测到蓝牙麦克风占用，可能由 App 播放或系统音频路由触发",
            "No Bluetooth mic use detected; app playback or system audio routing may have triggered it")
    }

    // MARK: - Huawei headset details (direct link)

    private var headsetDetails: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let noise = headset.state.noiseControl {
                detailRow(loc.t("噪声控制", "Noise control"),
                          [noise.title, noise.detailTitle].compactMap { $0 }.joined(separator: " · "))
            }
            ForEach(headset.otherHosts, id: \.address) { host in
                detailRow(loc.t("双连接", "Also connected"),
                          hostName(host) + " · " + (host.isInUse
                              ? loc.t("正在使用耳机", "using the headset")
                              : loc.t("已连接", "idle")))
            }
            if !headset.state.gestures.isEmpty {
                Button { showsGestures.toggle() } label: {
                    HStack(spacing: 4) {
                        Text(loc.t("手势", "Gestures"))
                        Spacer()
                        Image(systemName: showsGestures ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if showsGestures {
                    ForEach(headset.state.gestures, id: \.gesture) { setting in
                        detailRow(setting.gesture.title, setting.actionTitle
                            + (setting.isFactoryDefault ? loc.t("（出厂默认）", " (default)") : ""))
                            .padding(.leading, 8)
                    }
                }
            }
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
        }
        .font(.system(size: 11))
    }

    private func hostName(_ host: FreeBudsHost) -> String {
        host.name.isEmpty ? loc.t("另一台设备", "Another device") : host.name
    }

    /// The link's switch, with a caption saying what it does or what it's waiting for.
    private var headsetLinkSetting: some View {
        VStack(alignment: .leading, spacing: 3) {
            settingRow(loc.t("直连 FreeBuds", "FreeBuds direct link"), isOn: $headset.enabled)
            HStack(spacing: 6) {
                Text(headsetLinkCaption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if headset.status == .needsPermission {
                    Button(loc.t("去开启", "Open Settings")) { openBluetoothPrivacySettings() }
                } else if headset.enabled {
                    Button(loc.t("复制诊断", "Copy report")) { headset.copyReport() }
                        .help(loc.t("复制耳机发来的原始数据，不含已配对设备的名称和地址",
                                    "Copies what the headset sent, without paired devices' names or addresses"))
                }
            }
            .buttonStyle(.link)
            .font(.system(size: 10))
        }
    }

    private var headsetLinkCaption: String {
        guard headset.enabled else {
            return loc.t("精确电量、降噪和手势。只读取，不改耳机设置；需要蓝牙权限",
                         "Exact battery, noise control and gestures. Read-only; needs Bluetooth permission")
        }
        switch headset.status {
        case .off: return loc.t("连接华为耳机后自动启用", "Starts when a Huawei headset is connected")
        case .needsPermission: return loc.t("需要蓝牙权限", "Needs Bluetooth permission")
        case .connecting: return loc.t("正在连接耳机…", "Connecting to the headset…")
        case .ready: return loc.t("已连接", "Connected")
        }
    }

    private func openBluetoothPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth")
        else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(loc.t("设置", "Settings"))

            settingRow(loc.t("禁用蓝牙麦克风", "Disable Bluetooth Mic"),
                       isOn: $audio.lockBuiltInMic)

            // Lock subsumes auto-revert: when it's on, show this switch forced
            // on and disabled, so the linkage reads visually — no extra text.
            settingRow(loc.t("会议结束后切回内置麦", "Revert to built-in after calls"),
                       isOn: audio.lockBuiltInMic ? .constant(true) : $audio.autoRevertEnabled,
                       disabled: audio.lockBuiltInMic)

            settingRow(loc.t("音质降级（HFP）时通知我", "Notify when audio degrades (HFP)"),
                       isOn: $audio.hfpNotifyEnabled)

            settingRow(loc.t("连接耳机时弹出动画卡片", "Show card when headphones connect"),
                       isOn: $audio.connectCardEnabled)

            if headset.isSupported || headset.enabled {
                headsetLinkSetting
            }

            languageRow

            if audio.autoRevertNotice {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(accent)
                    Text(loc.t("已自动切回内置麦克风", "Switched back to built-in mic"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: audio.lockBuiltInMic)
        .animation(.easeInOut(duration: 0.2), value: audio.autoRevertNotice)
    }

    /// A settings row with the label on the left and the switch right-aligned,
    /// so every toggle lines up on the same edge.
    private func settingRow(_ title: String, isOn: Binding<Bool>, disabled: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .opacity(disabled ? 0.4 : 1)
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(accent)
                .controlSize(.small)
                .disabled(disabled)
        }
    }

    private var languageRow: some View {
        HStack(spacing: 8) {
            Text(loc.t("语言", "Language"))
                .font(.system(size: 12))
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            Picker("", selection: $loc.language) {
                Text(loc.t("跟随系统", "System")).tag(AppLanguage.system)
                Text("中文").tag(AppLanguage.zh)
                Text("English").tag(AppLanguage.en)
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
            .tint(accent)
            .fixedSize()
        }
    }

    // MARK: - Header (current output / Bluetooth headphone)

    private var header: some View {
        HStack(spacing: 12) {
            Button { audio.previewConnectCard() } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(0.15))
                        .frame(width: 46, height: 46)
                    Image(systemName: audio.outputIsBluetooth ? "airpodspro" : "headphones")
                        .font(.system(size: 21))
                        .foregroundStyle(accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(loc.t("播放连接动画", "Play the connect animation"))
            VStack(alignment: .leading, spacing: 3) {
                Text(audio.outputIsBluetooth ? audio.outputName : loc.t("未连接蓝牙耳机", "No Bluetooth headphones"))
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 7, height: 7)
                    Text(headerStatus)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            batteryBadge
        }
    }

    /// Header status line: the headphone's live A2DP/HFP profile when it's a
    /// Bluetooth output, else the name of the current non-Bluetooth output.
    private var headerStatus: String {
        guard audio.outputIsBluetooth else {
            return loc.t("当前输出：", "Output: ") + audio.outputName
        }
        switch audio.headphoneProfile {
        case .a2dp: return loc.t("A2DP · 高音质输出", "A2DP · High-quality output")
        case .hfp: return loc.t("HFP · 通话模式（音质降级）", "HFP · Call mode (degraded)")
        case .busyElsewhere:
            let name = headset.otherHostInUse.map(hostName) ?? loc.t("另一台设备", "Another device")
            return String(format: loc.t("%@ 正在使用耳机", "In use by %@"), name)
        case .notBluetooth: return loc.t("已连接 · 正在输出", "Connected · Output")
        }
    }

    private var statusDotColor: Color {
        guard audio.outputIsBluetooth else { return Color.secondary.opacity(0.45) }
        switch audio.headphoneProfile {
        case .hfp: return .orange
        case .busyElsewhere: return Color.secondary.opacity(0.45)
        case .a2dp, .notBluetooth: return .green
        }
    }

    // MARK: - Battery

    private struct BatteryPart: Identifiable {
        let id: BatteryReading.Part
        let title: String
        let level: Int
        let isCharging: Bool
    }

    /// Left / right / case, for headsets that report them separately.
    private var batteryParts: [BatteryPart] {
        guard audio.outputIsBluetooth else { return [] }
        let b = audio.battery
        let parts: [(BatteryReading.Part, String, Int?)] = [
            (.left, loc.t("左耳", "Left"), b.left),
            (.right, loc.t("右耳", "Right"), b.right),
            (.chargingCase, loc.t("充电盒", "Case"), b.caseLevel),
        ]
        return parts.compactMap { part, title, level in
            level.map { BatteryPart(id: part, title: title, level: $0, isCharging: b.charging.contains(part)) }
        }
    }

    private var batteryStrip: some View {
        HStack(spacing: 6) {
            ForEach(batteryParts) { part in
                HStack(spacing: 4) {
                    Text(part.title)
                        .foregroundStyle(.secondary)
                    if part.isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(batteryColor(part.level))
                    }
                    Text("\(part.level)%")
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
                .font(.system(size: 11))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(batteryColor(part.level).opacity(0.12))
                )
            }
        }
    }

    /// Compact battery indicator, shown only when a Bluetooth headphone is the
    /// output and it reports a level — so the header is unchanged otherwise.
    @ViewBuilder
    private var batteryBadge: some View {
        if audio.outputIsBluetooth, let pct = audio.battery.primary {
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: batterySymbol(pct))
                        .font(.system(size: 13))
                        .foregroundStyle(batteryColor(pct))
                    Text("\(pct)%")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                }
                if let detail = batteryDetail {
                    Text(detail)
                        .font(.system(size: 9).monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .help(loc.t("耳机电量", "Headphone battery"))
            .transition(.opacity)
        }
    }

    /// The form factor ("耳机" / "头戴"), so a lone value is never mistaken for
    /// the charging case. Not needed when `batteryStrip` spells out the parts.
    private var batteryDetail: String? {
        guard batteryParts.isEmpty else { return nil }
        switch audio.battery.form {
        case .earbuds: return loc.t("耳机", "Earbuds")   // single value = the buds, not the case
        case .overEar: return loc.t("头戴", "Headphones")
        case .unknown: return nil
        }
    }

    /// Tiered SF Symbol battery glyph for the level.
    private func batterySymbol(_ pct: Int) -> String {
        switch pct {
        case ..<13:  return "battery.0"
        case ..<38:  return "battery.25"
        case ..<63:  return "battery.50"
        case ..<88:  return "battery.75"
        default:     return "battery.100"
        }
    }

    /// Green when healthy, amber when low, red when critical.
    private func batteryColor(_ pct: Int) -> Color {
        switch pct {
        case ..<20: return .red
        case ..<40: return .orange
        default:    return accent
        }
    }

    // MARK: - Input device row

    private func inputRow(_ dev: AudioManager.Device) -> some View {
        let selected = dev.id == audio.currentInputID
        // Under lock mode, every row except the locked (selected) one is disabled.
        let locked = audio.lockBuiltInMic && !selected
        return Button {
            audio.selectInput(dev.id)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon(for: dev))
                    .font(.system(size: 14))
                    .foregroundStyle(selected ? accent : .secondary)
                    .frame(width: 20)
                Text(dev.name)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(accent)
                } else if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? accent.opacity(0.12) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.45 : 1)
        .help(locked ? loc.t("已锁定内置麦克风，禁止切换到此设备", "Locked to built-in mic; switching disabled") : "")
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Button { audio.refresh() } label: {
                Label(loc.t("刷新", "Refresh"), systemImage: "arrow.clockwise")
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Spacer()

            Button { showAbout() } label: {
                HStack(spacing: 3) {
                    Image(systemName: "info.circle")
                    Text("FreeMic \(appVersion)")
                }
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help(loc.t("关于", "About"))

            Spacer()

            Button(loc.t("退出", "Quit")) { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    /// App version from the bundle, e.g. "v0.0.3".
    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        return "v\(v)"
    }

    /// Opens the standard macOS About panel with the app icon, version, and a
    /// short description (localized).
    private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let body = loc.isEnglish
            ? "Menu-bar microphone / Bluetooth switcher.\nKeeps your headset in high-quality A2DP audio by keeping the mic on the built-in input.\n\nhttps://github.com/dy1945/FreeMic"
            : "菜单栏麦克风 / 蓝牙耳机切换工具。\n把麦克风留在内置输入，让耳机始终保持 A2DP 高音质。\n\nhttps://github.com/dy1945/FreeMic"
        let credits = NSAttributedString(string: body, attributes: [
            .font: NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor,
        ])
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: credits,
            .applicationName: "FreeMic",
        ])
    }

    // MARK: - Helpers

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.bottom, 6)
    }

    private func icon(for dev: AudioManager.Device) -> String {
        if dev.isBuiltIn { return "laptopcomputer" }
        if dev.isBluetooth { return "airpods" }
        return "mic"
    }
}
