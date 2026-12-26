import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - 🥚 Easter egg: ⌃K toggles the Mac keyboard backlight
//
// A tiny hidden treat. A system-wide ⌃K hotkey flips the built-in keyboard's
// backlight on/off, with a little Dynamic-Island-style pill for feedback —
// echoing the volume HUD. Everything here is best-effort: on a Mac without a
// backlit keyboard (or if the private API ever disappears) it simply no-ops.

/// Owns the global hotkey and wires it to the backlight toggle + HUD.
/// A single shared instance, started once at launch.
final class KeyboardLightEgg: ObservableObject {
    static let shared = KeyboardLightEgg()

    /// Setting: whether the global hotkeys are armed. Persisted; defaults ON.
    /// Turning it off unregisters the hotkeys so the key combos go back to the
    /// focused app.
    @Published var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
            if enabled { start() } else { stop() }
        }
    }
    private static let enabledKey = "keyboardLightHotkeys"

    private let backlight = KeyboardBacklight()
    private lazy var hud = KeyboardLightHUDController()
    private var hotKeys: [UInt32] = []

    /// One brightness step for the brighten / dim hotkeys (20%).
    private let step: Float = 0.2

    private init() {
        enabled = UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    /// Registers the system-wide hotkeys if the setting is on. Idempotent.
    /// Carbon hot keys work app-wide without Accessibility / Input-Monitoring
    /// permission, which keeps this a zero-friction easter egg.
    ///   ⌃K   toggle on/off
    ///   ⌃⌥=  brighten one step  (the "+" key)
    ///   ⌃⌥-  dim one step
    /// (⌃K is also "delete to end of line" in text fields and the terminal, which
    ///  lose it while the hotkeys are on. Brightness uses the = / - keys rather
    ///  than arrows so it doesn't collide with Magnet, which owns the ⌃⌥ + arrow
    ///  keys.)
    func start() {
        guard enabled, hotKeys.isEmpty else { return }
        register(kVK_ANSI_K, controlKey) { $0.toggle() }
        register(kVK_ANSI_Equal, controlKey | optionKey) { [step] in $0.step(by: step) }
        register(kVK_ANSI_Minus, controlKey | optionKey) { [step] in $0.step(by: -step) }
    }

    /// Unregisters the hotkeys. Idempotent.
    func stop() {
        hotKeys.forEach(HotKeyCenter.shared.unregister)
        hotKeys.removeAll()
    }

    /// `change` returns the new brightness, which the HUD then shows.
    private func register(_ keyCode: Int, _ modifiers: Int, change: @escaping (KeyboardBacklight) -> Float) {
        let id = HotKeyCenter.shared.register(keyCode: UInt32(keyCode), modifiers: UInt32(modifiers)) { [weak self] in
            guard let self else { return }
            let level = change(self.backlight)
            self.hud.show(on: level > 0.01, level: level)
        }
        if let id { hotKeys.append(id) }
    }
}

// MARK: - Keyboard backlight (private CoreBrightness API)

/// Objective-C surface of the private `KeyboardBrightnessClient`. We declare
/// just the two methods we call; the real object satisfies this protocol so we
/// can message it through an `unsafeBitCast` proxy without a bridging header.
@objc private protocol KeyboardBrightnessClientProtocol {
    func brightnessForKeyboard(_ keyboard: UInt64) -> Float
    func setBrightness(_ brightness: Float, forKeyboard keyboard: UInt64) -> Bool
}

/// Reads / sets the built-in keyboard backlight via the private
/// `CoreBrightness.KeyboardBrightnessClient`. Best-effort: if the framework or
/// class is unavailable, every call is a silent no-op.
final class KeyboardBacklight {
    private let client: AnyObject?
    private let keyboardID: UInt64 = 1
    /// Level used when toggling on: the system's lowest F-key step (1/16),
    /// so ⌃K never blasts the backlight — brighten with ⌃⌥= if needed.
    /// (Must stay above the 0.01 on/off threshold in `toggle`.)
    private let minOnLevel: Float = 1.0 / 16.0

    init() {
        _ = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness",
                   RTLD_LAZY)
        if let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type {
            client = cls.init()
        } else {
            client = nil
        }
    }

    private var proxy: KeyboardBrightnessClientProtocol? {
        guard let client else { return nil }
        return unsafeBitCast(client, to: KeyboardBrightnessClientProtocol.self)
    }

    /// Toggles the backlight, returning the resulting brightness in `0...1`.
    /// Turning on always lands on `minOnLevel`, never a remembered level.
    @discardableResult
    func toggle() -> Float {
        guard let proxy else { return 0 }
        let current = proxy.brightnessForKeyboard(keyboardID)
        if current > 0.01 {
            _ = proxy.setBrightness(0, forKeyboard: keyboardID)
            return 0
        } else {
            _ = proxy.setBrightness(minOnLevel, forKeyboard: keyboardID)
            return minOnLevel
        }
    }

    /// Nudges the backlight by `delta` (negative dims), clamped to `0...1`, and
    /// returns the resulting brightness.
    @discardableResult
    func step(by delta: Float) -> Float {
        guard let proxy else { return 0 }
        let target = max(0, min(1, proxy.brightnessForKeyboard(keyboardID) + delta))
        _ = proxy.setBrightness(target, forKeyboard: keyboardID)
        return target
    }
}

// MARK: - Feedback HUD (mirrors the volume pill)

/// A borderless pill that drops from the screen top to confirm the toggle —
/// the same lightweight, single-reused-panel approach as `VolumeHUDController`.
final class KeyboardLightHUDController {
    private let model = KeyboardLightHUDModel()
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    private let hudWidth: CGFloat = 320
    private let hudHeight: CGFloat = 78

    func show(on: Bool, level: Float) {
        model.on = on
        model.level = Double(max(0, min(1, level)))

        let panel = ensurePanel()
        position(panel)
        if !panel.isVisible {
            model.shown = false
            panel.orderFrontRegardless()
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { model.shown = true }

        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: work)
    }

    private func hide() {
        withAnimation(.easeOut(duration: 0.24)) { model.shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            self?.panel?.orderOut(nil)
        }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let hosting = NSHostingView(rootView: KeyboardLightHUDView(model: model))
        hosting.frame = NSRect(x: 0, y: 0, width: hudWidth, height: hudHeight)
        let panel = NSPanel(contentRect: hosting.frame,
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.panel = panel
        return panel
    }

    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let f = screen.frame
        let x = f.midX - hudWidth / 2
        let y = f.maxY - hudHeight        // panel top flush with the screen top edge
        panel.setFrame(NSRect(x: x, y: y, width: hudWidth, height: hudHeight), display: true)
    }
}

/// Observable backing store for the keyboard-light HUD.
final class KeyboardLightHUDModel: ObservableObject {
    @Published var on = false
    @Published var level: Double = 0
    @Published var shown = false
}

/// The pill: keyboard glyph + on/off caption + brightness bar, pinned to the
/// top so it hangs flush from the screen's top edge (notch / Dynamic Island).
struct KeyboardLightHUDView: View {
    @ObservedObject var model: KeyboardLightHUDModel
    @ObservedObject private var loc = Localization.shared
    private let accent = Color(red: 0.18, green: 0.78, blue: 0.66)

    private let pillWidth: CGFloat = 280
    private let pillHeight: CGFloat = 50
    private var cornerRadius: CGFloat { pillHeight / 2 }

    var body: some View {
        VStack(spacing: 0) {
            pill
            Spacer(minLength: 0)
        }
        .frame(width: 320, height: 78)
    }

    private var pill: some View {
        HStack(spacing: 11) {
            Image(systemName: model.on ? "keyboard.fill" : "keyboard")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 4) {
                Text(loc.t("键盘灯", "Keyboard Light"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(1)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.18))
                        Capsule()
                            .fill(model.on ? accent : Color.white.opacity(0.4))
                            .frame(width: max(4, geo.size.width * (model.on ? model.level : 0)))
                    }
                }
                .frame(height: 5)
            }

            Text(model.on ? loc.t("开", "On") : loc.t("关", "Off"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .frame(width: pillWidth, height: pillHeight)
        .background(shape.fill(.black))
        .clipShape(shape)
        .shadow(color: .black.opacity(0.35), radius: 11, x: 0, y: 5)
        .scaleEffect(model.shown ? 1 : 0.9, anchor: .top)
        .opacity(model.shown ? 1 : 0)
    }

    /// Square top, rounded bottom — flush against the screen edge.
    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 0,
                               bottomLeadingRadius: cornerRadius,
                               bottomTrailingRadius: cornerRadius,
                               topTrailingRadius: 0,
                               style: .continuous)
    }
}
