import XCTest
import SwiftUI
import Carbon.HIToolbox
import CoreAudio
@testable import FreeMic
@testable import FreeMicCore

final class CheckTests: XCTestCase {
    func spin(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    func testMute() throws {
        let audio = AudioManager()
        print("INPUTS", audio.inputDevices, "current", audio.currentInputID)
        for d in audio.inputDevices { print("DEV", d.name, "silent", ca_inputIsSilent(d.id), "vol", ca_inputVolume(d.id) as Any) }
        guard !audio.inputDevices.isEmpty else { throw XCTSkip("no input") }
        audio.activateMuting()
        let id = audio.currentInputID
        let before = ca_inputVolume(id)
        audio.perform(.muteMic); spin(0.5)
        XCTAssertTrue(audio.micIsMuted); XCTAssertTrue(ca_inputIsSilent(id))
        // opened by accident: silenced again
        _ = ca_setInputMuted(id, false); spin(0.7)
        XCTAssertTrue(ca_inputIsSilent(id)); XCTAssertTrue(audio.micIsMuted)
        // insisted on: give in
        _ = ca_setInputMuted(id, false); spin(0.7)
        XCTAssertFalse(audio.micIsMuted); XCTAssertFalse(ca_inputIsSilent(id))
        XCTAssertEqual(ca_inputVolume(id), before)
        // crash recovery
        audio.perform(.muteMic); spin(0.3); XCTAssertTrue(ca_inputIsSilent(id))
        let next = AudioManager(); XCTAssertTrue(ca_inputIsSilent(id), "--list leaves it alone")
        next.activateMuting(); XCTAssertFalse(ca_inputIsSilent(id))
        audio.releaseMute()
        audio.perform(.switchMic); audio.perform(.toggleBluetoothLock); audio.perform(.toggleBluetoothLock)
    }

    func testHotKeys() {
        let c = HotKeyCenter.shared
        var hits = 0
        let a = c.register(keyCode: UInt32(kVK_F18), modifiers: UInt32(controlKey)) { hits += 1 }
        XCTAssertNotNil(a)
        XCTAssertNil(c.register(keyCode: UInt32(kVK_F18), modifiers: UInt32(controlKey)) {}, "duplicate")
        c.pause()
        c.resume()
        XCTAssertNil(c.register(keyCode: UInt32(kVK_F18), modifiers: UInt32(controlKey)) {}, "still ours after resuming")
        var ev: EventRef?
        CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &ev)
        var hk = EventHotKeyID(signature: 0x46724D63, id: a!)
        SetEventParameter(ev, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &hk)
        SendEventToEventTarget(ev, GetApplicationEventTarget())
        XCTAssertEqual(hits, 1)
        c.unregister(a!)
        XCTAssertNotNil(c.register(keyCode: UInt32(kVK_F18), modifiers: UInt32(controlKey)) {})
    }

    func testRecording() throws {
        func key(_ code: Int, _ f: NSEvent.ModifierFlags, _ ch: String) -> NSEvent {
            NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: f, timestamp: 0, windowNumber: 0, context: nil,
                             characters: ch, charactersIgnoringModifiers: ch, isARepeat: false, keyCode: UInt16(code))!
        }
        XCTAssertNil(Shortcut(key(kVK_ANSI_M, [], "m")))
        XCTAssertNil(Shortcut(key(kVK_ANSI_M, [.shift], "M")))
        XCTAssertEqual(Shortcut(key(kVK_ANSI_M, [.control, .option, .command], "m"))?.title, "⌃⌥⌘M")
        XCTAssertEqual(Shortcut(key(kVK_F5, [], ""))?.title, "F5")
        _ = NSApplication.shared
        Shortcuts.shared.start { _ in }
        Shortcuts.shared.record(.muteMic)
        NSApp.sendEvent(key(kVK_ANSI_M, [.control, .option, .command], "m"))
        NSApp.postEvent(key(kVK_ANSI_M, [.control, .option, .command], "m"), atStart: false)
        print("RECORDED", Shortcuts.shared.all, Shortcuts.shared.recording as Any)
    }

    func testRender() throws {
        _ = NSApplication.shared
        let dir = ProcessInfo.processInfo.environment["RENDER_DIR"]!
        Localization.shared.language = .zh
        let audio = AudioManager()
        audio.setPreferredMics([PreferredMic(uid: "a", name: "Shure MV7"), PreferredMic(uid: "b", name: "Yeti Stereo Microphone")]
            + audio.inputDevices.prefix(1).map { PreferredMic(uid: $0.uid, name: $0.name) })
        func shot(_ v: some View, _ size: NSSize, _ name: String) throws {
            let host = NSHostingView(rootView: v.environment(\.colorScheme, .light))
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.appearance = NSAppearance(named: .aqua)
            w.contentView = host; w.orderFrontRegardless(); spin(1)
            let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: dir + "/" + name + ".png"))
            w.orderOut(nil)
        }
        try shot(GeneralSettings(audio: audio), NSSize(width: 470, height: 720), "general")
        let sc = try JSONDecoder().decode(Shortcut.self, from: Data(#"{"keyCode":46,"modifiers":6400,"key":"M"}"#.utf8))
        print("TITLE", sc.title)
        try shot(ShortcutSettings(), NSSize(width: 470, height: 420), "shortcuts")
        try shot(PopoverView(audio: audio), NSSize(width: 300, height: 420), "popover")
        let m = HeadsetHUDModel(); m.symbol = "mic.slash.fill"; m.title = "麦克风已静音"; m.shown = true
        try shot(HeadsetHUDView(model: m), NSSize(width: 300, height: 70), "hud")
    }
}
