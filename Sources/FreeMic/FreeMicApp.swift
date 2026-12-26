import SwiftUI
import Foundation
import AppKit

/// Menu-bar glyph: a broadcast headset (headphones + boom mic), matching the
/// app icon. Embedded as a template PNG so macOS tints it for light/dark menu
/// bars — no resource bundle needed for the SPM executable.
private let menuBarIcon: NSImage = {
    let base64 = "iVBORw0KGgoAAAANSUhEUgAAADYAAAA2CAYAAACMRWrdAAAAAXNSR0IArs4c6QAAADhlWElmTU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAAANqADAAQAAAABAAAANgAAAADQiwyeAAADvklEQVRoBe2ZyWsUQRTGM+4rXuISUSdxQcQFPHhwARHv4sE/Q4MLHoWcvOtFEUQiHgX1JogkYkQERUQDHoQMKASUuMSIGy6/j0w5PT1dXdUz1ZlE+oOPqnlV9b33qnuqq6s7OgoUM1DMQJ4zUMpTHO1ZsAeW4TL4B36GlSp/Uc4YdBLpMXgbfoFKJokT2O/Ao3AFnLbQlbkMv8OkRNJsGqOx3XDaYC6RnIHfYFrwPm1fq1qzKduKLrwPQZ+gs/R5gObKdmWmW28kh6TMBEh7fbPJlZocqNl8BMsp48dpuwHvwmH4FgpaKLbCg/Aw1GppQ4WGPXDU1iGkfQ5iD6GZ2Xj5ibaTcBF0YTEdTkOtkHEd81u3pf7HuaMPD8ZpvLxPWzfMijIDBmFcz/zuoy1X6J63rX43adPVbBbzGXgLmmSipR4HG5sV9hl31eJ4ALsCaxWamHswmpSp97cqbhu/moYfCU61RVprG9SEvcyYj9AkZMqf2HJ5BGhBME6i5QnsodGLYNSHqZ8K7Uh6SbfIGPaFOThbgOZ7aBIypWIIinmoabtjHJjyUlAv9WLaOxo/ptTC5bX067XCB5vopFmMQw/fvDCYIKwFanOCvcHkm1h3w8hJw3OLPYT5mUVkncVeZ/ZNbGndqNoPs02qWcLV3lmk0rZg/4b4Jmbrp3s/L7SkbQs4Hqz2f0lYnmQMZNObeBL03AyG7SiZlSlaXsFeCualJiTNfhj1Zeo7at1ar2kHboTj5fnW5RsUpBn3Y34rliBYg4rrHGNXEE+TItIySSSVepYpplT4/McOoaAHdBqOpDVmbHNp6VmmmFLhk5hzdvDg0yc1kEijj5azj09iPn1Cnir5aDljcnaIzOSMqhaJzajLRbA+V0xvsy58cHXI0O6j5YzJJ7EBj6AGPfr4dvHR8onJy59OoJIelrI9hj4rmZejqpY0bf4USzAsQek6jDvTq3oeByzSlHbcn2JQLMGxE8VeqIOdfcHVGwXPYjLJnWtstluyHnA+RUqcKoxEHFUidWc1a2IuQW119kO9cWtPZ6i9pqmrlN8X8ALUBtuGbZGG15H6lFZ3420CmlvHpxyif9kS5RbsWtal8xt2QW+EvGLH8aqvJ1mwl84VqPONYfgG6grqyh+A5q1CK+EobAuSzgF9rpqrT4VsdLzeNvTg+RV0Barz/3GoK3QNPoFJX3B0W1+EnTAzSplHpA/Qrb0B6oGtWypO81GDpjponM4LV0HdfmPwJdSHiALFDBQzUMxAMQPFDBQz8L/MwF9GaH02QfQijgAAAABJRU5ErkJggg=="
    let data = Data(base64Encoded: base64)!
    let img = NSImage(data: data)!
    img.size = NSSize(width: 18, height: 18)
    img.isTemplate = true
    return img
}()

/// Glyph green when a Bluetooth headphone is the current output (A2DP).
private let headphoneGreen = Color(red: 0.22, green: 0.80, blue: 0.40)

/// Glyph amber while the headset is in HFP call mode — output is degraded,
/// so the menu bar should read as a warning instead of healthy green.
private let headphoneAmber = Color(red: 0.96, green: 0.62, blue: 0.20)

/// What the glyph's corner says. Muted matters more than locked.
private enum Badge: String {
    case muted = "mic.slash.fill"
    case locked = "lock.fill"
}

/// A small, plain overlay (no disc/ring) for a badge. Kept subtle on purpose;
/// sits in the bottom-trailing corner of the glyph.
private func badgeOverlay(_ badge: Badge, _ color: Color?) -> some View {
    Image(systemName: badge.rawValue)
        .font(.system(size: 7, weight: .semibold))
        .foregroundStyle(color ?? Color.primary)
        .offset(x: 2, y: 1)
}

/// Pre-renders a tinted (Bluetooth-output) glyph as a *non-template* image.
///
/// MenuBarExtra flattens its SwiftUI label into a template (monochrome) image,
/// which would strip the tint. So we rasterize the composition ourselves with
/// `ImageRenderer` and mark the result non-template, so macOS keeps the color.
@MainActor
private func coloredGlyph(_ tint: Color, badge: Badge?) -> NSImage {
    let composition = ZStack(alignment: .bottomTrailing) {
        Image(nsImage: menuBarIcon)
            .renderingMode(.template)
            .foregroundStyle(tint)
        if let badge { badgeOverlay(badge, .white) }
    }
    .frame(width: 18, height: 18)
    .padding(1)

    let renderer = ImageRenderer(content: composition)
    renderer.scale = 2
    let img = renderer.nsImage ?? menuBarIcon
    img.isTemplate = false   // keep the tint; do not let macOS monochrome it
    return img
}

/// State-aware menu-bar label.
///  • Bluetooth output in A2DP → green glyph; in HFP (degraded) → amber glyph.
///  • Built-in output, or the headset busy with its other device → default
///    template glyph that adapts to light/dark.
///  • Mic muted, or Bluetooth mics disabled → a small overlay, in either case.
private struct MenuBarLabel: View {
    @ObservedObject var audio: AudioManager

    var body: some View {
        if audio.outputIsBluetooth && audio.headphoneProfile != .busyElsewhere {
            // Tints need color, so use pre-rendered non-template images.
            let hfp = audio.headphoneProfile == .hfp
            Image(nsImage: Self.glyph(hfp: hfp, badge: badge))
        } else {
            // Default color: a live template label macOS tints to the menu bar.
            // The badge overlays in the same template, so it stays adaptive too.
            ZStack(alignment: .bottomTrailing) {
                Image(nsImage: menuBarIcon)
                if let badge { badgeOverlay(badge, nil) }
            }
        }
    }

    private var badge: Badge? {
        audio.micIsMuted ? .muted : audio.lockBuiltInMic ? .locked : nil
    }

    /// Each is rendered once, on first use.
    @MainActor private static var glyphs: [String: NSImage] = [:]
    @MainActor private static func glyph(hfp: Bool, badge: Badge?) -> NSImage {
        let key = "\(hfp) \(badge?.rawValue ?? "")"
        if let glyph = glyphs[key] { return glyph }
        let glyph = coloredGlyph(hfp ? headphoneAmber : headphoneGreen, badge: badge)
        glyphs[key] = glyph
        return glyph
    }
}

@main
struct FreeMicApp: App {
    @StateObject private var audio: AudioManager

    init() {
        let manager = AudioManager()
        // Headless debug path: print device state and exit without showing UI.
        if CommandLine.arguments.contains("--list") {
            manager.printDebug()
            exit(0)
        }
        // Live HFP diagnostic: watch input running-state transitions until Ctrl-C.
        if CommandLine.arguments.contains("--watch") {
            runInputWatch()   // -> Never
        }
        _audio = StateObject(wrappedValue: manager)

        // Preview the connect card without pairing anything.
        if CommandLine.arguments.contains("--demo-card") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { manager.previewConnectCard() }
        }

        // Deferred so any Bluetooth permission prompt finds the app running.
        DispatchQueue.main.async { manager.headset.activate() }

        DispatchQueue.main.async { UpdateChecker.shared.start() }

        // 🥚 Easter egg: arm the global ⌃K → keyboard-backlight toggle. Deferred
        // to the next runloop tick so the app's Carbon event target is ready.
        DispatchQueue.main.async {
            KeyboardLightEgg.shared.start()
            Shortcuts.shared.start { manager.perform($0) }
        }

        // Also reopens mics that a crash left muted.
        manager.activateMuting()
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            manager.releaseMute()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(audio: audio)
        } label: {
            MenuBarLabel(audio: audio)
        }
        .menuBarExtraStyle(.window)
    }
}
