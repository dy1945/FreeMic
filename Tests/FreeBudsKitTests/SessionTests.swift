import XCTest
@testable import FreeBudsKit

final class SessionTests: XCTestCase {
    /// Stands in for the Bluetooth channel and the clock.
    private final class Headset {
        private(set) var asked: [Frame] = []
        private(set) var trace: [String] = []
        private(set) var changes = 0
        private var timers: [() -> Void] = []
        private(set) var session: FreeBudsSession!

        init(_ name: String = "HUAWEI FreeBuds Pro 5") {
            session = FreeBudsSession(
                model: FreeBudsModel(deviceName: name)!,
                send: { [unowned self] bytes in
                    var decoder = FrameDecoder()
                    asked += decoder.push(bytes)
                },
                after: { [unowned self] _, work in timers.append(work) })
            session.onTrace = { [unowned self] in trace.append($0) }
            session.onChange = { [unowned self] _ in changes += 1 }
        }

        var state: FreeBudsState { session.state }

        func sends(_ command: UInt16, _ fields: [UInt8: String]) {
            let fields = fields.sorted { $0.key < $1.key }.map { Frame.Field(tag: $0.key, value: hex($0.value)) }
            session.receive(Frame(command: command, fields: fields).bytes)
        }

        /// Runs every timer set so far, i.e. lets the current request time out.
        func waitForTimeout() {
            let due = timers
            timers = []
            due.forEach { $0() }
        }
    }

    // MARK: Requests

    func testAsksOneQueryAtATime() {
        let headset = Headset()
        headset.session.start()
        XCTAssertEqual(headset.asked.map(\.command), [0x0108])
        headset.sends(0x0108, [1: "50"])
        XCTAssertEqual(headset.asked.map(\.command), [0x0108, 0x2B2A])
    }

    func testAskJumpsAheadOfTheInitialRound() {
        let headset = Headset()
        headset.session.start()
        headset.session.ask(.hosts)
        headset.sends(0x0108, [1: "50"])
        XCTAssertEqual(headset.asked.map(\.command), [0x0108, 0x2B31])
        for _ in 0..<40 { headset.waitForTimeout() }
        XCTAssertEqual(headset.asked.filter { $0.command == 0x2B31 }.count, 2, "asked first, retried once, not asked again")
    }

    func testUnansweredQueriesAreRetriedOnceAfterTheOthers() {
        let headset = Headset()
        headset.session.start()
        let all = FreeBudsQuery.allCases.map(\.request.command)
        for _ in 0..<40 { headset.waitForTimeout() }
        XCTAssertEqual(headset.asked.map(\.command), all + all)
        XCTAssertFalse(headset.session.hasReplied)
    }

    func testLateTimerDoesNotSkipTheNextQuery() {
        let headset = Headset()
        headset.session.start()
        headset.sends(0x0108, [1: "50"])        // battery answered; its timer is still pending
        headset.waitForTimeout()                // fires battery's stale timer and noise control's real one
        XCTAssertEqual(headset.asked.map(\.command), [0x0108, 0x2B2A, 0x2B93])
    }

    // MARK: Battery

    func testBatteryPerPart() throws {
        let headset = Headset()
        headset.sends(0x0108, [1: "5a", 2: "5a5546", 3: "000001"])
        let battery = try XCTUnwrap(headset.state.battery)
        XCTAssertEqual(battery.left.level, 90)
        XCTAssertEqual(battery.right.level, 85)
        XCTAssertEqual(battery.chargingCase.level, 70)
        XCTAssertTrue(battery.chargingCase.isCharging)
        XCTAssertNil(battery.left.isInCase, "no flag and not charging: unknown, not 'out'")
        XCTAssertFalse(battery.lidIsOpen)
    }

    func testZeroAndNonsenseLevelsAreUnknown() throws {
        let headset = Headset()
        headset.sends(0x0108, [2: "0065ff"])
        let battery = try XCTUnwrap(headset.state.battery)
        XCTAssertNil(battery.left.level)
        XCTAssertNil(battery.right.level)
        XCTAssertNil(battery.chargingCase.level)
    }

    func testPushedUpdateKeepsFieldsItDoesNotMention() throws {
        let headset = Headset()
        headset.sends(0x0108, [2: "5a5546", 5: "0000"])
        headset.sends(0x0127, [2: "595446"])
        let battery = try XCTUnwrap(headset.state.battery)
        XCTAssertEqual(battery.left.level, 89)
        XCTAssertEqual(battery.left.isInCase, false)
    }

    func testLidIsOpenWhileBothBudsAreInTheCase() {
        let flagged = Headset()
        flagged.sends(0x0127, [2: "646454", 5: "0101"])
        XCTAssertEqual(flagged.state.battery?.lidIsOpen, true)
        flagged.sends(0x0127, [2: "646454", 5: "0001"])
        XCTAssertEqual(flagged.state.battery?.lidIsOpen, false)

        let chargingOnly = Headset()
        chargingOnly.sends(0x0127, [2: "505054", 3: "010100"])
        XCTAssertEqual(chargingOnly.state.battery?.lidIsOpen, true)
    }

    func testNeckbandHasOneBattery() throws {
        let headset = Headset("HUAWEI FreeLace Pro 2")
        headset.sends(0x0108, [1: "50", 2: "505050"])
        let battery = try XCTUnwrap(headset.state.battery)
        XCTAssertEqual(battery.overall, 80)
        XCTAssertNil(battery.left.level)
    }

    // MARK: Noise control

    func testNoiseControlModes() {
        let headset = Headset()
        let cases: [(String, NoiseControl.Mode, NoiseControl.Detail?)] = [
            ("0000", .off, nil), ("0301", .cancellation, .dynamic), ("0201", .cancellation, .ultra),
            ("0102", .awareness, .voiceBoost), ("0202", .awareness, nil),
        ]
        for (value, mode, detail) in cases {
            headset.sends(0x2B2A, [1: value])
            XCTAssertEqual(headset.state.noiseControl?.mode, mode, value)
            XCTAssertEqual(headset.state.noiseControl?.detail, detail, value)
        }
        headset.sends(0x2B2A, [1: "0009"])      // unknown mode
        XCTAssertEqual(headset.state.noiseControl?.mode, .awareness, "keeps the last known mode")
    }

    func testRereadsNoiseControlWhenTheBudsSayItChanged() {
        let headset = Headset()
        headset.sends(0x2B03, [1: "01"])
        XCTAssertEqual(headset.asked.map(\.command), [0x2B2A])
        headset.sends(0x2B03, [9: "01"])        // wear state, not noise control
        XCTAssertEqual(headset.asked.count, 1)
    }

    // MARK: Gestures

    func testGestureSettings() {
        let headset = Headset()
        headset.sends(0x2B1F, [1: "00"])
        headset.sends(0x0120, [1: "01", 2: "ff"])
        headset.sends(0x0126, [1: "63", 2: "63"])       // unknown action: leave it out
        XCTAssertEqual(headset.state.gestures.map(\.gesture), [.doubleTap, .swipe])
        XCTAssertEqual(headset.state.gestures[0].left, .playPause)
        XCTAssertEqual(headset.state.gestures[0].right, .off)
        XCTAssertEqual(headset.state.gestures[1].left, .volume)
    }

    func testPinchBudsAlsoListTheDefaultsTheyCannotReport() {
        let headset = Headset()
        headset.sends(0x2B93, [1: "03", 2: "00", 3: "06", 4: "05"])
        let gestures = headset.state.gestures
        XCTAssertEqual(gestures.map(\.gesture), [.pinch, .doublePinch, .triplePinch, .pinchHold])
        XCTAssertEqual(gestures.map(\.isFactoryDefault), [true, true, true, false])
        XCTAssertEqual(gestures[3].left, .noiseControl)
        XCTAssertEqual(gestures[3].right, .assistant)

        headset.sends(0x2B93, [1: "00", 2: "01", 3: "00"])      // a call gesture, not the one we show
        XCTAssertEqual(headset.state.gestures, gestures)
    }

    // MARK: Dual connection

    private static let mac = "a4b1c2d3e4f5", phone = "10203040506f"

    private func row(_ index: Int, of count: Int, _ address: String, state: String, name: String) -> [UInt8: String] {
        [2: "0\(count)", 3: "0\(index)", 4: address, 5: state, 9: name.utf8.map { String($0, radix: 16) }.joined()]
    }

    func testCollectsTheDeviceListFromOnePacketPerDevice() {
        let headset = Headset()
        headset.session.ask(.hosts)
        headset.sends(0x2B31, row(1, of: 2, Self.phone, state: "09", name: "iPhone"))
        XCTAssertEqual(headset.state.hosts, [], "incomplete list isn't published")
        headset.sends(0x2B31, row(0, of: 2, Self.mac, state: "01", name: "MacBook"))
        XCTAssertEqual(headset.state.hosts.map(\.name), ["MacBook", "iPhone"])
        XCTAssertEqual(headset.state.hosts.map(\.isInUse), [false, true])
        XCTAssertEqual(headset.changes, 1)
    }

    func testUnknownHostStateCountsAsInUse() {
        let headset = Headset()
        headset.sends(0x2B31, row(0, of: 1, Self.phone, state: "05", name: "iPhone"))
        XCTAssertEqual(headset.state.hosts.map(\.isInUse), [true])
        headset.sends(0x2B31, row(0, of: 1, Self.phone, state: "00", name: "iPhone"))
        XCTAssertEqual(headset.state.hosts.map(\.isConnected), [false])
    }

    func testRereadsTheDeviceListWhenItChanges() {
        let headset = Headset()
        headset.sends(0x2B36, [:])
        XCTAssertEqual(headset.asked.map(\.command), [0x2B31])
    }

    func testPublishesAPartialDeviceListRatherThanNothing() {
        let headset = Headset()
        headset.session.ask(.hosts)
        headset.sends(0x2B31, row(0, of: 2, Self.phone, state: "01", name: "iPhone"))
        headset.waitForTimeout()
        XCTAssertEqual(headset.state.hosts.map(\.name), ["iPhone"])
    }

    // MARK: Diagnostics

    func testTraceMasksNamesAndAddresses() {
        let headset = Headset()
        headset.sends(0x2B31, row(0, of: 1, Self.phone, state: "09", name: "iPhone"))
        headset.sends(0x0107, [9: "SERIAL-NUMBER-01".utf8.map { String($0, radix: 16) }.joined()])
        XCTAssertEqual(headset.trace, ["← 2b31 2=01 3=00 4=<6B> 5=09 9=<6B>", "← 0107 9=<16B>"])
    }

    // MARK: Models

    func testRecognisesHuaweiHeadsetsOnly() {
        for name in ["HUAWEI FreeBuds Pro 5", "FreeBuds 3", "huawei freeclip 2", "HUAWEI FreeLace Pro"] {
            XCTAssertNotNil(FreeBudsModel(deviceName: name), name)
        }
        for name in ["AirPods Pro", "WH-1000XM5", "Galaxy Buds2 Pro", ""] {
            XCTAssertNil(FreeBudsModel(deviceName: name), name)
        }
    }
}
