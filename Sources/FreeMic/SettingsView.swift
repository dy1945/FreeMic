import SwiftUI
import AppKit
import Combine
import FreeBudsKit
import FreeMicCore

/// The settings window. A plain `NSWindow` because SwiftUI's `Settings` scene
/// can't be opened reliably from a menu-bar-only app on every macOS we support.
final class SettingsWindow {
    static let shared = SettingsWindow()

    private var window: NSWindow?
    private var titleUpdates: AnyCancellable?

    func show(audio: AudioManager) {
        let window = self.window ?? makeWindow(audio: audio)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(audio: AudioManager) -> NSWindow {
        let hosting = NSHostingView(rootView: SettingsView(audio: audio))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: hosting.fittingSize),
                              styleMask: [.titled, .closable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.contentView = hosting
        window.isReleasedWhenClosed = false
        window.center()
        // `$language` fires before the value changes, hence the hop.
        titleUpdates = Localization.shared.$language
            .receive(on: DispatchQueue.main)
            .sink { [weak window] _ in window?.title = Localization.shared.t("FreeMic 设置", "FreeMic Settings") }
        return window
    }
}

/// Soft mint, as in the panel.
private let accent = Color(red: 0.18, green: 0.78, blue: 0.66)

struct SettingsView: View {
    let audio: AudioManager
    @ObservedObject private var loc = Localization.shared

    var body: some View {
        TabView {
            GeneralSettings(audio: audio)
                .tabItem { Text(loc.t("通用", "General")) }
            ShortcutSettings()
                .tabItem { Text(loc.t("快捷键", "Shortcuts")) }
            HeadsetSettings(headset: audio.headset)
                .tabItem { Text(loc.t("耳机与手势", "Headset & Gestures")) }
            CardSettings(audio: audio)
                .tabItem { Text(loc.t("开盖卡片", "Connect Card")) }
        }
        .tint(accent)
        .padding(16)
        .frame(width: 500, height: 480)
    }
}

// MARK: - General

struct GeneralSettings: View {
    @ObservedObject var audio: AudioManager
    @ObservedObject private var loginItem = LoginItem.shared
    @ObservedObject private var updates = UpdateChecker.shared
    @ObservedObject private var loc = Localization.shared

    var body: some View {
        Form {
            PreferredMicsSection(audio: audio)
            Section(loc.t("麦克风", "Microphone")) {
                Toggle(isOn: $audio.lockBuiltInMic) {
                    Text(loc.t("禁用蓝牙麦克风", "Disable Bluetooth mic"))
                    Text(loc.t("输入一变成蓝牙麦就立刻按上面的顺序切走", "Switches to the best mic above at once"))
                }
                // Locking covers this one, so it shows as on and can't be changed.
                Toggle(isOn: audio.lockBuiltInMic ? .constant(true) : $audio.autoRevertEnabled) {
                    Text(loc.t("会议结束后按上面的顺序切回", "Switch back to the best mic above after calls"))
                }
                .disabled(audio.lockBuiltInMic)
                Toggle(isOn: $audio.hfpNotifyEnabled) {
                    Text(loc.t("音质降级（HFP）时通知我", "Notify when audio degrades (HFP)"))
                }
            }
            Section {
                Toggle(isOn: Binding(get: { loginItem.isOn }, set: { loginItem.set($0) })) {
                    Text(loc.t("登录时自动启动", "Launch at login"))
                    if loginItem.mustMoveFirst {
                        Text(loc.t("请先把 FreeMic 移到「应用程序」文件夹再重新打开", "Move FreeMic to the Applications folder and reopen it first"))
                    } else if loginItem.failed {
                        Text(loc.t("设置失败，请在系统设置的登录项里手动添加", "That didn't work. Add FreeMic in System Settings → Login Items"))
                    }
                }
                .disabled(loginItem.mustMoveFirst && !loginItem.isOn)
                if loginItem.status == .requiresApproval || loginItem.failed {
                    LabeledContent(loginItem.failed ? loc.t("登录项", "Login Items")
                                                    : loc.t("需要在系统设置里允许", "Needs your approval in System Settings")) {
                        Button(loc.t("去设置…", "Open Settings…")) { loginItem.openSystemSettings() }
                    }
                }
                Toggle(isOn: $audio.volumeHUDEnabled) {
                    Text(loc.t("调音量时在屏幕顶部提示", "Show volume changes at the top of the screen"))
                }
            }
            Section {
                Picker(loc.t("语言", "Language"), selection: $loc.language) {
                    Text(loc.t("跟随系统", "System")).tag(AppLanguage.system)
                    Text("中文").tag(AppLanguage.zh)
                    Text("English").tag(AppLanguage.en)
                }
                LabeledContent(loc.t("版本", "Version")) {
                    HStack(spacing: 10) {
                        Text(appVersion)
                        updateStatus
                        Button(loc.t("关于…", "About…")) { showAbout() }
                    }
                }
                Toggle(isOn: $updates.automatic) {
                    Text(loc.t("自动检查更新", "Check for updates automatically"))
                    Text(loc.t("每天向 GitHub 查询一次，不会自动下载安装", "Asks GitHub once a day; never downloads or installs by itself"))
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { loginItem.refresh() }
        // Back from System Settings, perhaps.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem.refresh()
        }
    }

    // MARK: Version

    @ViewBuilder
    private var updateStatus: some View {
        if let version = updates.available {
            Button(loc.t("下载 ", "Download ") + version) { updates.openReleasePage() }
        } else {
            switch updates.status {
            case .idle: EmptyView()
            case .checking: ProgressView().controlSize(.small)
            case .upToDate: Text(loc.t("已是最新", "Up to date")).foregroundStyle(.secondary)
            case .failed: Text(loc.t("检查失败", "Check failed")).foregroundStyle(.secondary)
            }
            Button(loc.t("检查更新", "Check Now")) { updates.check() }
                .disabled(updates.status == .checking)
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    /// The standard macOS About panel, with a short description.
    private func showAbout() {
        let body = loc.t(
            "菜单栏麦克风 / 蓝牙耳机切换工具。\n把麦克风留在内置输入，让耳机始终保持 A2DP 高音质。\n\nhttps://github.com/dy1945/FreeMic",
            "Menu-bar microphone / Bluetooth switcher.\nKeeps your headset in high-quality A2DP audio by keeping the mic on the built-in input.\n\nhttps://github.com/dy1945/FreeMic")
        let credits = NSAttributedString(string: body, attributes: [
            .font: NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor,
        ])
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits, .applicationName: "FreeMic"])
    }
}

/// The mics to use instead of a Bluetooth one, in order. Drag a row onto
/// another, or use its arrows.
private struct PreferredMicsSection: View {
    @ObservedObject var audio: AudioManager
    @ObservedObject private var loc = Localization.shared

    var body: some View {
        Section {
            ForEach(Array(audio.preferredMics.enumerated()), id: \.element) { index, mic in
                row(mic, at: index)
            }
            LabeledContent {
                Menu(loc.t("添加", "Add")) {
                    ForEach(choices) { mic in
                        Button(mic.name) { audio.setPreferredMics(audio.preferredMics + [PreferredMic(uid: mic.uid, name: mic.name)]) }
                    }
                }
                .fixedSize()
                .disabled(choices.isEmpty)
            } label: {
                if audio.preferredMics.isEmpty {
                    Text(loc.t("自动（内置优先）", "Automatic (built-in first)"))
                } else {
                    Text(loc.t("都不在时用内置麦克风", "Built-in mic if none is connected")).foregroundStyle(.secondary)
                }
            }
        } header: {
            Text(loc.t("麦克风优先级", "Mic priority"))
        } footer: {
            Text(loc.t("不用蓝牙麦时，用最靠前的那个；拔掉就换下一个，插回来再切回去。",
                       "The topmost connected mic is used instead of a Bluetooth one. Unplug it and the next takes over; plug it back in and it returns."))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Connected mics not in the list yet.
    private var choices: [AudioManager.Device] {
        let listed = audio.preferredMics.compactMap { $0.find(in: audio.inputDevices)?.id }
        return audio.inputDevices.filter { !$0.isBluetooth && !$0.uid.isEmpty && !listed.contains($0.id) }
    }

    private func row(_ mic: PreferredMic, at index: Int) -> some View {
        let isConnected = mic.find(in: audio.inputDevices) != nil
        return HStack(spacing: 8) {
            Text("\(index + 1)").monospacedDigit().foregroundStyle(.secondary)
            Text(mic.name + (isConnected ? "" : loc.t("（未连接）", " (not connected)")))
                .foregroundStyle(isConnected ? .primary : .secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            button("chevron.up", loc.t("上移", "Move up")) { move(from: index, to: index - 1) }
                .disabled(index == 0)
            button("chevron.down", loc.t("下移", "Move down")) { move(from: index, to: index + 1) }
                .disabled(index == audio.preferredMics.count - 1)
            button("minus.circle", loc.t("移除", "Remove")) {
                audio.setPreferredMics(audio.preferredMics.filter { $0 != mic })
            }
        }
        .contentShape(Rectangle())
        .draggable(Self.dragPrefix + String(index))
        .dropDestination(for: String.self) { items, _ in
            guard let item = items.first, item.hasPrefix(Self.dragPrefix),
                  let source = Int(item.dropFirst(Self.dragPrefix.count)) else { return false }
            move(from: source, to: index)
            return true
        }
    }

    private static let dragPrefix = "freemic-mic-"

    private func button(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 16, height: 16).contentShape(Rectangle()) }
            .buttonStyle(.borderless)
            .help(title)
            .accessibilityLabel(title)
    }

    private func move(from source: Int, to target: Int) {
        var mics = audio.preferredMics
        guard mics.indices.contains(source), mics.indices.contains(target), source != target else { return }
        mics.insert(mics.remove(at: source), at: target)
        audio.setPreferredMics(mics)
    }
}

// MARK: - Shortcuts

struct ShortcutSettings: View {
    @ObservedObject private var keyboardLight = KeyboardLightEgg.shared
    @ObservedObject private var loc = Localization.shared

    var body: some View {
        Form {
            Section {
                ForEach(ShortcutAction.allCases) { ShortcutRow(action: $0) }
            } footer: {
                Text(loc.t("在任何 App 里都有效，不需要额外权限。静音对所有麦克风生效，退出 FreeMic 时恢复。",
                           "They work in every app and need no permission. Muting covers all mics and ends when FreeMic quits."))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Section {
                Toggle(isOn: $keyboardLight.enabled) {
                    Text(loc.t("键盘灯快捷键", "Keyboard-light hotkeys"))
                    Text(loc.t("⌃K 开关，⌃⌥= 调亮，⌃⌥- 调暗", "⌃K on/off, ⌃⌥= brighter, ⌃⌥- dimmer"))
                }
            }
        }
        .formStyle(.grouped)
        .onDisappear { Shortcuts.shared.stopRecording() }
    }
}

// MARK: - Headset

struct HeadsetSettings: View {
    @ObservedObject var headset: HeadsetLink
    @ObservedObject private var loc = Localization.shared

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $headset.enabled) {
                    Text(loc.t("直连 FreeBuds", "FreeBuds direct link"))
                    Text(loc.t("读取精确电量、降噪和手势，不修改耳机设置；需要蓝牙权限",
                               "Reads exact battery, noise control and gestures without changing them. Needs Bluetooth permission"))
                }
                if headset.enabled {
                    LabeledContent(loc.t("状态", "Status")) {
                        HStack(spacing: 10) {
                            Text(statusTitle)
                            if headset.status == .needsPermission {
                                Button(loc.t("去开启…", "Open Settings…")) { openBluetoothPrivacySettings() }
                            }
                        }
                    }
                }
            }

            if headset.status == .ready, !headset.state.gestures.isEmpty {
                Section {
                    ForEach(headset.state.gestures, id: \.gesture) { setting in
                        LabeledContent(setting.gesture.title) {
                            VStack(alignment: .trailing, spacing: 2) {
                                ForEach(setting.actionTitles, id: \.self) { Text($0) }
                            }
                        }
                    }
                } header: {
                    Text(loc.t("手势", "Gestures"))
                } footer: {
                    footer(gestureNote)
                }
            } else {
                Section(loc.t("手势", "Gestures")) {
                    Text(headset.enabled
                         ? loc.t("连上华为耳机后，这里会列出它当前的手势。", "Connect a Huawei headset to see its gestures here.")
                         : loc.t("打开「直连 FreeBuds」后，这里会列出耳机当前的手势。", "Turn on FreeBuds direct link to see the headset's gestures here."))
                        .foregroundStyle(.secondary)
                }
            }

            if headset.enabled {
                Section {
                    LabeledContent(loc.t("诊断信息", "Diagnostics")) {
                        Button(loc.t("复制", "Copy")) { headset.copyReport() }
                    }
                } footer: {
                    footer(loc.t("耳机发来的原始数据，不含已配对设备的名称和地址。",
                                 "What the headset sent, without paired devices' names or addresses."))
                }
            }
        }
        .formStyle(.grouped)
    }

    private func footer(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var gestureNote: String {
        let assumed = headset.state.gestures.filter(\.isFactoryDefault).map(\.gesture.title)
        let change = loc.t("要修改手势，请用手机上的华为耳机 App。", "To change them, use Huawei's headset app on your phone.")
        guard !assumed.isEmpty else { return change }
        return assumed.joined(separator: loc.t("、", ", "))
            + loc.t("为出厂默认，耳机不上报这几项。", " are factory defaults; the headset doesn't report them. ") + change
    }

    private var statusTitle: String {
        switch headset.status {
        case .off: return loc.t("等待华为耳机连接", "Waiting for a Huawei headset")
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
}

// MARK: - Connect card

struct CardSettings: View {
    @ObservedObject var audio: AudioManager
    @ObservedObject private var loc = Localization.shared

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $audio.connectCardEnabled) {
                    Text(loc.t("连接耳机时弹出动画卡片", "Show the card when headphones connect"))
                }
            }
            Section(loc.t("皮肤", "Skin")) {
                HStack(spacing: 10) {
                    ForEach(CardSkin.allCases) { skin in
                        SkinTile(skin: skin, photo: photo(for: skin), isSelected: skin == audio.connectCardSkin) {
                            audio.connectCardSkin = skin
                            audio.previewConnectCard()
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 4)
                LabeledContent(loc.t("点选皮肤会在屏幕顶部播放一次", "Picking a skin plays it at the top of the screen")) {
                    Button(loc.t("再播一次", "Play again")) { audio.previewConnectCard() }
                }
            }
            if PhotographedHeadset.photosAreIncluded {
                Section {
                    ForEach(PhotographedHeadset.allCases) { colourRow($0) }
                } header: {
                    Text(loc.t("耳机配色", "Headset colour"))
                } footer: {
                    Text(loc.t("耳机不上报自己的颜色，选一次就会记住。用于「原装」皮肤。\n产品图来源于网络公开资料（华为官网），版权归华为所有。",
                               "The headset doesn't report its colour, so pick yours once. Used by the Original skin.\nProduct photos come from publicly available material (Huawei's website), © Huawei."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var connected: PhotographedHeadset? {
        audio.outputIsBluetooth ? PhotographedHeadset(deviceName: audio.outputName) : nil
    }

    private func photo(for skin: CardSkin) -> NSImage? {
        guard skin == .classic else { return nil }
        let headset = connected ?? .freeBudsPro5
        return headset.thumbnail(colour: audio.colour(of: headset))
    }

    private func colourRow(_ headset: PhotographedHeadset) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(headset.title)
            HStack(spacing: 6) {
                ForEach(headset.colours) { colour in
                    let isSelected = audio.colour(of: headset) == colour.id
                    let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
                    Button {
                        audio.headsetColours[headset.id] = colour.id
                        audio.connectCardSkin = .classic
                        audio.previewConnectCard(of: headset)
                    } label: {
                        VStack(spacing: 4) {
                            Image(nsImage: headset.thumbnail(colour: colour.id) ?? NSImage())
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .padding(5)
                                .frame(width: 60, height: 60)
                                .background(shape.fill(Color(white: 0.5).opacity(0.18)))
                                .overlay(shape.strokeBorder(isSelected ? accent : .clear, lineWidth: 2))
                            Text(colour.title)
                                .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? .primary : .secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(width: 62)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(headset.title + " " + colour.title)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// A skin's case, open, as a picture to pick.
private struct SkinTile: View {
    let skin: CardSkin
    /// Shown instead of the drawing.
    let photo: NSImage?
    let isSelected: Bool
    let action: () -> Void

    @StateObject private var model: ConnectCardModel

    init(skin: CardSkin, photo: NSImage?, isSelected: Bool, action: @escaping () -> Void) {
        self.skin = skin
        self.photo = photo
        self.isSelected = isSelected
        self.action = action
        _model = StateObject(wrappedValue: {
            let model = ConnectCardModel()
            model.skin = skin
            model.lidOpen = true
            model.budsOut = true
            return model
        }())
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            VStack(spacing: 6) {
                picture
                    .frame(width: 136, height: 132)
                    .background {
                        ZStack {
                            Color.black
                            skin.backdrop(isMoving: false)
                        }
                    }
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(isSelected ? accent : .clear, lineWidth: 3))
                Text(skin.title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(skin.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var picture: some View {
        if let photo {
            Image(nsImage: photo).resizable().interpolation(.high).scaledToFit().padding(12)
        } else {
            EarbudsCaseArt(model: model)
        }
    }
}
