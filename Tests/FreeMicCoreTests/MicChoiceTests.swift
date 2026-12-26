import XCTest
@testable import FreeMicCore

final class MicChoiceTests: XCTestCase {
    private struct Mic: Microphone, Equatable {
        var uid: String
        var name: String
        var isBuiltIn = false
        var isBluetooth = false
        var isLastResort = false
    }

    private let builtIn = Mic(uid: "builtin", name: "MacBook Pro Microphone", isBuiltIn: true)
    private let usb = Mic(uid: "usb-port-1", name: "Yeti")
    private let buds = Mic(uid: "buds", name: "FreeBuds", isBluetooth: true)
    private let virtual = Mic(uid: "virtual", name: "BlackHole", isLastResort: true)

    func testPrefersTheChosenMicOverTheBuiltInOne() {
        let preferred = PreferredMic(uid: usb.uid, name: usb.name)
        XCTAssertEqual(fallbackMic(in: [buds, builtIn, usb], preferred: preferred), usb)
    }

    func testUsesTheBuiltInMicWithoutAPreferenceOrWhileItIsUnplugged() {
        XCTAssertEqual(fallbackMic(in: [buds, usb, builtIn], preferred: nil), builtIn)
        let preferred = PreferredMic(uid: usb.uid, name: usb.name)
        XCTAssertEqual(fallbackMic(in: [buds, builtIn], preferred: preferred), builtIn)
    }

    func testMacsWithoutABuiltInMicUseAnotherPhysicalOne() {
        XCTAssertEqual(fallbackMic(in: [buds, virtual, usb], preferred: nil), usb)
    }

    func testVirtualMicsAreOnlyALastResort() {
        XCTAssertNil(fallbackMic(in: [buds, virtual], preferred: nil))
        XCTAssertEqual(fallbackMic(in: [buds, virtual], preferred: nil, allowingLastResort: true), virtual)
        XCTAssertEqual(fallbackMic(in: [builtIn, virtual], preferred: PreferredMic(uid: "virtual", name: "BlackHole")), virtual)
    }

    func testNeverPicksABluetoothMic() {
        XCTAssertNil(fallbackMic(in: [buds], preferred: PreferredMic(uid: buds.uid, name: buds.name), allowingLastResort: true))
    }

    func testFindsThePreferredMicInAnotherPort() {
        let preferred = PreferredMic(uid: "usb-port-2", name: "Yeti")
        XCTAssertEqual(preferred.find(in: [builtIn, usb]), usb)
        let twin = Mic(uid: "usb-port-2", name: "Yeti")
        XCTAssertEqual(preferred.find(in: [usb, twin]), twin, "the exact device wins over its name")
        XCTAssertNil(PreferredMic(uid: "", name: "Other").find(in: [Mic(uid: "", name: "Yeti")]))
    }
}
