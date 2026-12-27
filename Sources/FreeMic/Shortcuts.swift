import SwiftUI
import AppKit
import Carbon.HIToolbox

/// What a global shortcut can do.
enum ShortcutAction: String, CaseIterable, Identifiable {
    case muteMic, switchMic, toggleBluetoothLock

    var id: String { rawValue }

    var title: String {
        let loc = Localization.shared
        switch self {
        case .muteMic: return loc.t("静音 / 打开麦克风", "Mute / unmute mic")
        case .switchMic: return loc.t("切换到下一个麦克风", "Switch to the next mic")
        case .toggleBluetoothLock: return loc.t("开关「禁用蓝牙麦克风」", "Toggle “Disable Bluetooth mic”")
        }
    }
}

/// A key combination, as typed by the user.
struct Shortcut: Codable, Equatable {
    let keyCode: UInt32
    /// Carbon modifier flags.
    let modifiers: UInt32
    /// The key's label on the keyboard layout it was recorded with.
    let key: String

    /// nil for keys that would get in the way of typing.
    init?(_ event: NSEvent) {
        let flags = event.modifierFlags
        let isFunctionKey = Self.functionKeys[Int(event.keyCode)] != nil
        guard isFunctionKey || !flags.isDisjoint(with: [.control, .option, .command]) else { return nil }
        guard let key = Self.functionKeys[Int(event.keyCode)] ?? Self.namedKeys[Int(event.keyCode)]
                ?? event.characters(byApplyingModifiers: [])?.uppercased(), !key.isEmpty else { return nil }
        self.key = key
        keyCode = UInt32(event.keyCode)
        modifiers = Self.symbols.reduce(0) { flags.contains($1.flag) ? $0 | UInt32($1.carbon) : $0 }
    }

    var title: String {
        Self.symbols.filter { modifiers & UInt32($0.carbon) != 0 }.map(\.symbol).joined() + key
    }

    func isSameCombination(as other: Shortcut) -> Bool {
        keyCode == other.keyCode && modifiers == other.modifiers
    }

    /// In the order macOS shows them.
    private static let symbols: [(flag: NSEvent.ModifierFlags, carbon: Int, symbol: String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘"),
    ]

    private static let namedKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_ANSI_KeypadEnter: "⌤",
    ]

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7",
        kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13",
        kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]
}

/// The user's global shortcuts. None are set at first, so FreeMic never takes a
/// key from another app unasked.
final class Shortcuts: ObservableObject {
    static let shared = Shortcuts()

    @Published private(set) var all: [ShortcutAction: Shortcut] = [:]
    /// The action whose shortcut is being typed.
    @Published private(set) var recording: ShortcutAction?
    /// The last combination typed for this action is already FreeMic's.
    @Published private(set) var conflict: ShortcutAction?

    private var perform: ((ShortcutAction) -> Void)?
    private var registered: [ShortcutAction: UInt32] = [:]
    private var keyMonitor: Any?
    private var focusObserver: Any?

    private init() {
        for action in ShortcutAction.allCases {
            guard let data = UserDefaults.standard.data(forKey: Self.key(action)) else { continue }
            all[action] = try? JSONDecoder().decode(Shortcut.self, from: data)
        }
    }

    private static func key(_ action: ShortcutAction) -> String { "shortcut." + action.rawValue }

    /// Arms the saved shortcuts.
    func start(perform: @escaping (ShortcutAction) -> Void) {
        self.perform = perform
        for (action, shortcut) in all { arm(action, shortcut) }
    }

    func clear(_ action: ShortcutAction) {
        stopRecording()
        disarm(action)
        all[action] = nil
        UserDefaults.standard.removeObject(forKey: Self.key(action))
    }

    @discardableResult
    private func arm(_ action: ShortcutAction, _ shortcut: Shortcut) -> Bool {
        registered[action] = HotKeyCenter.shared.register(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers) { [weak self] in
            self?.perform?(action)
        }
        return registered[action] != nil
    }

    private func disarm(_ action: ShortcutAction) {
        if let id = registered.removeValue(forKey: action) { HotKeyCenter.shared.unregister(id) }
    }

    // MARK: Recording

    /// Takes the next key combination typed. Esc cancels, ⌫ clears.
    func record(_ action: ShortcutAction) {
        stopRecording()
        recording = action
        HotKeyCenter.shared.pause()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.typed(event)
            return nil
        }
        focusObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [weak self] _ in self?.stopRecording() }
    }

    func stopRecording() {
        conflict = nil
        guard recording != nil else { return }
        recording = nil
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let focusObserver { NotificationCenter.default.removeObserver(focusObserver) }
        keyMonitor = nil
        focusObserver = nil
        HotKeyCenter.shared.resume()
    }

    private func typed(_ event: NSEvent) {
        guard let action = recording else { return }
        let isPlain = event.modifierFlags.isDisjoint(with: [.control, .option, .command, .shift])
        if isPlain, Int(event.keyCode) == kVK_Escape { return stopRecording() }
        if isPlain, Int(event.keyCode) == kVK_Delete { return clear(action) }
        guard let shortcut = Shortcut(event) else { return NSSound.beep() }
        stopRecording()
        set(shortcut, for: action)
    }

    private func set(_ shortcut: Shortcut, for action: ShortcutAction) {
        let old = all[action]
        if let old, old.isSameCombination(as: shortcut) { return }
        disarm(action)
        guard arm(action, shortcut) else {
            conflict = action
            if let old { arm(action, old) }
            return
        }
        all[action] = shortcut
        UserDefaults.standard.set(try? JSONEncoder().encode(shortcut), forKey: Self.key(action))
    }
}

/// Shows an action's shortcut and records a new one.
struct ShortcutRow: View {
    let action: ShortcutAction
    @ObservedObject private var shortcuts = Shortcuts.shared
    @ObservedObject private var loc = Localization.shared

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                Button(buttonTitle) {
                    if isRecording { shortcuts.stopRecording() } else { shortcuts.record(action) }
                }
                if shortcuts.all[action] != nil, !isRecording {
                    Button { shortcuts.clear(action) } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help(loc.t("清除快捷键", "Clear shortcut"))
                        .accessibilityLabel(loc.t("清除快捷键", "Clear shortcut"))
                }
            }
        } label: {
            Text(action.title)
            if shortcuts.conflict == action {
                Text(loc.t("FreeMic 已在用这个组合，换一个试试", "FreeMic already uses that one. Try another"))
            } else if isRecording {
                Text(loc.t("Esc 取消，⌫ 清除", "Esc to cancel, ⌫ to clear"))
            }
        }
    }

    private var isRecording: Bool { shortcuts.recording == action }

    private var buttonTitle: String {
        if isRecording { return loc.t("请按下组合键…", "Type a shortcut…") }
        return shortcuts.all[action]?.title ?? loc.t("设置…", "Set…")
    }
}
