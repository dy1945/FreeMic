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
        XCTAssertEqual(fallbackMic(in: [buds, builtIn, usb], preferred: [preferred]), usb)
    }

    func testUsesTheBuiltInMicWithoutAPreferenceOrWhileItIsUnplugged() {
        XCTAssertEqual(fallbackMic(in: [buds, usb, builtIn], preferred: []), builtIn)
        let preferred = PreferredMic(uid: usb.uid, name: usb.name)
        XCTAssertEqual(fallbackMic(in: [buds, builtIn], preferred: [preferred]), builtIn)
    }

    func testMacsWithoutABuiltInMicUseAnotherPhysicalOne() {
        XCTAssertEqual(fallbackMic(in: [buds, virtual, usb], preferred: []), usb)
    }

    func testVirtualMicsAreOnlyALastResort() {
        XCTAssertNil(fallbackMic(in: [buds, virtual], preferred: []))
        XCTAssertEqual(fallbackMic(in: [buds, virtual], preferred: [], allowingLastResort: true), virtual)
        XCTAssertEqual(fallbackMic(in: [builtIn, virtual], preferred: [PreferredMic(uid: "virtual", name: "BlackHole")]), virtual)
    }

    func testNeverPicksABluetoothMic() {
        XCTAssertNil(fallbackMic(in: [buds], preferred: [PreferredMic(uid: buds.uid, name: buds.name)], allowingLastResort: true))
    }

    func testFindsThePreferredMicInAnotherPort() {
        let preferred = PreferredMic(uid: "usb-port-2", name: "Yeti")
        XCTAssertEqual(preferred.find(in: [builtIn, usb]), usb)
        let twin = Mic(uid: "usb-port-2", name: "Yeti")
        XCTAssertEqual(preferred.find(in: [usb, twin]), twin, "the exact device wins over its name")
        XCTAssertNil(PreferredMic(uid: "", name: "Other").find(in: [Mic(uid: "", name: "Yeti")]))
    }

    private func pref(_ mic: Mic) -> PreferredMic { PreferredMic(uid: mic.uid, name: mic.name) }
    private let podcast = Mic(uid: "podcast", name: "Podcast")

    func testFallsToTheNextMicInTheList() {
        let order = [pref(podcast), pref(usb)]
        XCTAssertEqual(fallbackMic(in: [buds, builtIn, usb, podcast], preferred: order), podcast)
        XCTAssertEqual(fallbackMic(in: [buds, builtIn, usb], preferred: order), usb)
        XCTAssertEqual(fallbackMic(in: [buds, builtIn], preferred: order), builtIn)
    }

    func testSwitchesToABetterMicWhenItIsPluggedIn() {
        let order = [pref(podcast), pref(usb)]
        guard case .better(let mic)? = micSwitch(from: [builtIn, usb], oldInput: usb, to: [builtIn, usb, podcast], preferred: order)
        else { return XCTFail("no switch") }
        XCTAssertEqual(mic, podcast)
        XCTAssertNil(micSwitch(from: [builtIn, podcast], oldInput: podcast, to: [builtIn, podcast, usb], preferred: order),
                     "a lower one isn't an improvement")
    }

    func testReplacesOnlyTheMicThatWasInUse() {
        let order = [pref(podcast), pref(usb)]
        guard case .replacement(let mic)? = micSwitch(from: [builtIn, usb, podcast], oldInput: podcast, to: [builtIn, usb], preferred: order)
        else { return XCTFail("no switch") }
        XCTAssertEqual(mic, usb)
        XCTAssertNil(micSwitch(from: [builtIn, usb, podcast], oldInput: builtIn, to: [builtIn, usb], preferred: order),
                     "the built-in mic was picked by hand")
        XCTAssertNil(micSwitch(from: [builtIn, usb], oldInput: usb, to: [builtIn], preferred: []))
    }

    func testCyclesThroughMics() {
        let all = [builtIn, buds, virtual, usb]
        XCTAssertEqual(nextMic(after: builtIn, in: all, preferred: [], allowingBluetooth: true), buds)
        XCTAssertEqual(nextMic(after: builtIn, in: all, preferred: [], allowingBluetooth: false), usb)
        XCTAssertEqual(nextMic(after: usb, in: all, preferred: [], allowingBluetooth: false), builtIn)
        XCTAssertEqual(nextMic(after: buds, in: all, preferred: [pref(virtual)], allowingBluetooth: true), virtual)
        XCTAssertNil(nextMic(after: builtIn, in: [builtIn, virtual], preferred: [], allowingBluetooth: true))
    }
}
