import XCTest
@testable import FreeBudsKit

final class FrameTests: XCTestCase {
    func testCRCMatchesTheStandardCheckValue() {
        XCTAssertEqual(crc16(Array("123456789".utf8)[...]), 0x31C3)
    }

    func testBatteryRequestBytes() {
        XCTAssertEqual(FreeBudsQuery.battery.request.bytes, hex("5a0009 00 0108 0100 0200 0300 fbb9"))
    }

    /// Guards the promise that FreeMic never changes a headset setting: adding a
    /// command here should be a deliberate act.
    func testOnlyKnownReadsAreEverSent() {
        XCTAssertEqual(Set(FreeBudsQuery.allCases.map(\.request.command)),
                       [0x0108, 0x0120, 0x0126, 0x2B17, 0x2B1F, 0x2B2A, 0x2B31, 0x2B93])
    }

    func testDecodesWhatItEncodes() {
        let frame = Frame(command: 0x2B2A, fields: [.init(tag: 1, value: [3, 1]), .init(tag: 2, value: [])])
        var decoder = FrameDecoder()
        XCTAssertEqual(decoder.push(frame.bytes), [frame])
    }

    func testReassemblesSplitAndMergedPackets() {
        let a = Frame(reading: 0x0108, 1), b = Frame(reading: 0x2B31, 1)
        let stream = a.bytes + b.bytes
        for cut in 0...stream.count {
            var decoder = FrameDecoder()
            let frames = decoder.push(Array(stream[..<cut])) + decoder.push(Array(stream[cut...]))
            XCTAssertEqual(frames, [a, b], "cut at \(cut)")
        }
    }

    func testRecoversAfterGarbage() {
        let good = Frame(reading: 0x0108, 1)
        var corrupt = good.bytes
        corrupt[5] ^= 0x01
        let strayMagic: [UInt8] = [0x5A, 0xFF, 0xFF, 0x00]      // would announce 65535 bytes
        var decoder = FrameDecoder()
        XCTAssertEqual(decoder.push([0x00, 0x13] + corrupt + strayMagic + good.bytes), [good])
    }

    func testDropsFrameWhoseFieldRunsPastTheEnd() {
        // Valid CRC, but field 1 claims 9 bytes and has 1.
        let body = hex("5a0006 00 0108 0109 64")
        let crc = crc16(body[...])
        let good = Frame(reading: 0x0108, 1)
        var decoder = FrameDecoder()
        XCTAssertEqual(decoder.push(body + [UInt8(crc >> 8), UInt8(crc & 0xFF)] + good.bytes), [good])
    }
}

final class BluetoothAddressTests: XCTestCase {
    func testFindsAddressInDeviceUIDs() {
        for text in ["AA-BB-CC-01-02-0F:output", "aa:bb:cc:01:02:0f", "bt:AA-BB-CC-01-02-0F"] {
            XCTAssertEqual(BluetoothAddress(findingIn: text)?.description, "aa-bb-cc-01-02-0f", text)
        }
        for text in ["", "BuiltInSpeakerDevice", "AA-BB-CC-01-02", "GG-BB-CC-01-02-0F"] {
            XCTAssertNil(BluetoothAddress(findingIn: text), text)
        }
    }

    func testMatchesEitherByteOrder() throws {
        let address = try XCTUnwrap(BluetoothAddress(bytes: [1, 2, 3, 4, 5, 6]))
        XCTAssertTrue(address.matches(try XCTUnwrap(BluetoothAddress(bytes: [6, 5, 4, 3, 2, 1]))))
        XCTAssertFalse(address.matches(try XCTUnwrap(BluetoothAddress(bytes: [6, 5, 4, 3, 2, 9]))))
    }
}

/// Bytes from a hex string; spaces are only for reading.
func hex(_ text: String) -> [UInt8] {
    let digits = Array(text.filter { !$0.isWhitespace })
    return stride(from: 0, to: digits.count, by: 2).map { UInt8(String(digits[$0...($0 + 1)]), radix: 16)! }
}
