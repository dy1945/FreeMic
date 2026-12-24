// CI-only: renders the UI to PNGs so it can be looked at without a Mac. Not kept.
import AppKit
import Carbon.HIToolbox
import SwiftUI
import XCTest
@testable import FreeBudsKit
@testable import FreeMic

@MainActor
final class RenderTests: XCTestCase {
    private func snapshot(_ name: String, size: NSSize?, dark: Bool = false, settle: Double = 2, _ view: some View) throws {
        let host = NSHostingView(rootView: view)
        host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        host.frame = NSRect(origin: .zero, size: size ?? host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = host.appearance
        window.backgroundColor = dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.95, alpha: 1)
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: 50, y: 50)); window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(settle))
        if size == nil { window.setContentSize(host.fittingSize); RunLoop.main.run(until: Date().addingTimeInterval(0.4)) }
        let rep = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width) * 2, pixelsHigh: Int(host.bounds.height) * 2,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: rep)
        let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        let dir = ProcessInfo.processInfo.environment["RENDER_DIR"] ?? NSTemporaryDirectory()
        try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        print("rendered \(name) \(Int(host.bounds.width))x\(Int(host.bounds.height))")
        window.orderOut(nil)
    }

    private func frame(_ command: UInt16, _ fields: [(UInt8, [UInt8])]) -> [UInt8] {
        Frame(command: command, fields: fields.map { .init(tag: $0.0, value: $0.1) }).bytes
    }

    private func feed(_ s: FreeBudsSession, phone: UInt8) {
        s.receive(frame(0x0108, [(1, [92]), (2, [92, 85, 64]), (3, [0, 0, 1]), (5, [0, 0])]))
        s.receive(frame(0x2B2A, [(1, [3, 1])]))
        s.receive(frame(0x2B93, [(1, [3]), (2, [0]), (3, [6]), (4, [5])]))
        s.receive(frame(0x2B1F, [(1, [0])]))
        s.receive(frame(0x0120, [(1, [1]), (2, [1])]))
        s.receive(frame(0x2B31, [(2, [2]), (3, [0]), (4, [1, 2, 3, 4, 5, 6]), (5, [1]), (9, Array("MacBook Pro".utf8))]))
        s.receive(frame(0x2B31, [(2, [2]), (3, [1]), (4, [9, 2, 3, 4, 5, 6]), (5, [phone]), (9, Array("Yang's iPhone".utf8))]))
    }

    /// Plays the card on the controller's timeline and saves a frame every 50 ms.
    func testRecordCard() throws {
        Localization.shared.language = .zh
        let m = ConnectCardModel()
        m.deviceName = "HUAWEI FreeBuds Pro 5"; m.form = .earbuds; m.topInset = 0; m.skin = .christmas
        let host = NSHostingView(rootView: ConnectCardView(model: m))
        host.frame = NSRect(x: 0, y: 0, width: 460, height: 220)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false; window.contentView = host
        window.setFrameOrigin(NSPoint(x: 50, y: 50)); window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        var steps: [(Double, () -> Void)] = [
            (0.02, { m.phase = .pill }), (0.22, { m.phase = .expanded }), (0.50, { m.lidOpen = true }),
            (0.72, { m.budsOut = true }), (0.95, { m.ringsOn = true }),
            (1.30, {
                m.battery = BatteryReading(single: nil, left: 92, right: 85, caseLevel: 64, form: .earbuds, charging: [.chargingCase])
                m.batteryLoaded = true; m.budsInCase = true; m.gestureHint = [GestureSetting].cardHintSample
            }), (1.60, { m.floating = true }),
        ]
        let dir = ProcessInfo.processInfo.environment["RENDER_DIR"] ?? NSTemporaryDirectory()
        let start = Date(); var n = 0
        while Date().timeIntervalSince(start) < 3.2 {
            let t = Date().timeIntervalSince(start)
            while let next = steps.first, next.0 <= t { next.1(); steps.removeFirst() }
            if t >= Double(n) * 0.05 {
                let rep = try XCTUnwrap(NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: 460, pixelsHigh: 220, bitsPerSample: 8, samplesPerPixel: 4,
                    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
                host.cacheDisplay(in: host.bounds, to: rep)
                try XCTUnwrap(rep.representation(using: .png, properties: [:]))
                    .write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "frame-%04d.png", Int(t * 1000))))
                n = Int(t / 0.05) + 1
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.008))
        }
        window.orderOut(nil)
    }

    /// A combo can be registered here only if the app hasn't taken it.
    func testHotKeys() throws {
        func isTaken(_ modifiers: Int, _ key: Int = kVK_ANSI_K) -> Bool {
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(UInt32(key), UInt32(modifiers), EventHotKeyID(signature: 1, id: 9), GetApplicationEventTarget(), 0, &ref)
            if let ref { UnregisterEventHotKey(ref) }
            print("hotkey \(modifiers) \(key): \(status)")
            return status != noErr
        }
        _ = NSApplication.shared
        let egg = KeyboardLightEgg.shared
        XCTAssertTrue(egg.enabled, "on by default")
        egg.start(); egg.start()
        XCTAssertTrue(isTaken(controlKey | optionKey)); XCTAssertFalse(isTaken(controlKey), "plain ctrl-K stays free")
        egg.enabled = false
        XCTAssertFalse(isTaken(controlKey | optionKey)); XCTAssertFalse(isTaken(controlKey | optionKey, kVK_ANSI_Equal))
        egg.start()
        XCTAssertFalse(isTaken(controlKey | optionKey), "start() respects the setting")
        egg.enabled = true
        XCTAssertTrue(isTaken(controlKey | optionKey))
        XCTAssertTrue(AudioManager().volumeHUDEnabled, "on by default")
    }

    /// Opens the real window twice, switches language and tabs, and captures it with its title bar.
    func testSettingsWindow() throws {
        _ = NSApplication.shared
        Localization.shared.language = .zh
        let audio = AudioManager()
        SettingsWindow.shared.show(audio: audio)
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        let window = try XCTUnwrap(NSApp.windows.first { $0.title == "FreeMic 设置" })
        XCTAssertTrue(window.isVisible)
        XCTAssertEqual(window.contentView?.frame.size, NSSize(width: 500, height: 480))
        func tabView(_ v: NSView) -> NSTabView? { (v as? NSTabView) ?? v.subviews.lazy.compactMap(tabView).first }
        let tabs = tabView(window.contentView!)
        print("tab view: \(tabs.map { "\($0.numberOfTabViewItems) tabs" } ?? "none")")
        for i in 0..<3 {
            tabs?.selectTabViewItem(at: i)
            RunLoop.main.run(until: Date().addingTimeInterval(0.7))
            let frame = window.contentView!.superview!
            let rep = try XCTUnwrap(frame.bitmapImageRepForCachingDisplay(in: frame.bounds))
            frame.cacheDisplay(in: frame.bounds, to: rep)
            let dir = ProcessInfo.processInfo.environment["RENDER_DIR"] ?? NSTemporaryDirectory()
            try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: dir).appendingPathComponent("window-\(i).png"))
        }
        Localization.shared.language = .en
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        XCTAssertEqual(window.title, "FreeMic Settings")
        window.close()
        SettingsWindow.shared.show(audio: audio)
        XCTAssertTrue(window.isVisible, "reopens after being closed")
        window.close()
        // The choice of skin survives a restart.
        audio.connectCardSkin = .christmas
        XCTAssertEqual(AudioManager().connectCardSkin, .christmas)
        audio.connectCardSkin = .classic
    }

    func testRenderEverything() throws {
        for language in [AppLanguage.zh, .en] {
            Localization.shared.language = language
            let l = language.rawValue

            for (name, inCase, inset) in [("card-lid", true, CGFloat(0)), ("card-notch", false, 38)] {
                let m = ConnectCardModel()
                m.deviceName = "HUAWEI FreeBuds Pro 5"; m.form = .earbuds; m.topInset = inset
                m.battery = BatteryReading(single: nil, left: 92, right: 85, caseLevel: 64, form: .earbuds, charging: [.chargingCase])
                m.batteryLoaded = true; m.phase = .expanded; m.lidOpen = true; m.budsOut = true; m.ringsOn = true
                m.budsInCase = inCase; m.gestureHint = [GestureSetting].cardHintSample
                try snapshot("\(name)-\(l)", size: NSSize(width: 460, height: 150 + 26 + 44 + inset), ConnectCardView(model: m))
            }

            for form in [BatteryReading.Form.earbuds, .overEar] {
                let m = ConnectCardModel(); m.skin = .christmas
                m.deviceName = "HUAWEI FreeBuds Pro 5"; m.form = form; m.topInset = 0
                m.battery = BatteryReading(single: nil, left: 92, right: 85, caseLevel: 64, form: .earbuds, charging: [.chargingCase])
                m.batteryLoaded = true; m.phase = .expanded; m.lidOpen = true; m.budsOut = true; m.ringsOn = true
                m.budsInCase = true; m.gestureHint = [GestureSetting].cardHintSample
                try snapshot("xmas-\(form == .earbuds ? "buds" : "over")-\(l)", size: NSSize(width: 460, height: 220), ConnectCardView(model: m))
            }

            for (i, noise) in [NoiseControl(level: 3, mode: 1)!, NoiseControl(level: 0, mode: 2)!, NoiseControl(level: 0, mode: 0)!].enumerated() {
                let m = HeadsetHUDModel()
                m.symbol = noise.symbol; m.title = noise.title; m.detail = noise.detailTitle; m.shown = true
                try snapshot("pill-\(i)-\(l)", size: NSSize(width: 300, height: 66), settle: 0.5, HeadsetHUDView(model: m))
            }

            let audio = AudioManager()
            audio.outputName = "HUAWEI FreeBuds Pro 5"; audio.outputIsBluetooth = true; audio.headphoneProfile = .a2dp
            audio.inputDevices = [.init(id: 1, name: "MacBook Pro Microphone", isBuiltIn: true, isBluetooth: false),
                                  .init(id: 2, name: "HUAWEI FreeBuds Pro 5", isBuiltIn: false, isBluetooth: true)]
            audio.currentInputID = 1
            audio.battery = BatteryReading(single: 100, left: nil, right: nil, caseLevel: nil, form: .earbuds)
            let link = audio.headset
            link.outputChanged(name: "HUAWEI FreeBuds Pro 5", uid: "")
            try snapshot("panel-off-\(l)", size: nil, settle: 0.5, PopoverView(audio: audio))
            let window = NSSize(width: 500, height: 480), dark = language == .en
            try snapshot("set-window-\(l)", size: window, dark: dark, settle: 1, SettingsView(audio: audio))
            try snapshot("set-headset-off-\(l)", size: window, dark: dark, settle: 1, HeadsetSettings(headset: link))
            audio.connectCardSkin = .christmas
            try snapshot("set-card-\(l)", size: window, dark: dark, settle: 1, CardSettings(audio: audio))
            audio.connectCardSkin = .classic

            let session = FreeBudsSession(model: FreeBudsModel(deviceName: "HUAWEI FreeBuds Pro 5")!, send: { _ in }, after: { _, _ in })
            feed(session, phone: 9)
            link.enabled = true; link.ownAddress = BluetoothAddress(bytes: [1, 2, 3, 4, 5, 6]); link.state = session.state; link.status = .ready
            audio.battery = BatteryReading(session.state.battery!, deviceName: "HUAWEI FreeBuds Pro 5")
            audio.headphoneProfile = .busyElsewhere
            try snapshot("panel-ready-\(l)", size: nil, settle: 0.5, PopoverView(audio: audio))
            try snapshot("set-headset-\(l)", size: NSSize(width: 500, height: 680), dark: dark, settle: 1, HeadsetSettings(headset: link))
            link.status = .needsPermission
            link.enabled = false
        }
    }
}
