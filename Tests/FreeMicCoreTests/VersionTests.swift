import XCTest
@testable import FreeMicCore

final class VersionTests: XCTestCase {
    func testOrdersNumerically() throws {
        XCTAssertLessThan(try XCTUnwrap(Version("0.0.9")), try XCTUnwrap(Version("v0.1.0")))
        XCTAssertLessThan(try XCTUnwrap(Version("0.9.0")), try XCTUnwrap(Version("0.10.0")))
        XCTAssertLessThan(try XCTUnwrap(Version("0.1")), try XCTUnwrap(Version("0.1.1")))
        XCTAssertEqual(Version("1.0"), Version("v1.0.0"))
    }

    func testRejectsAnythingElse() {
        for text in ["", "v", "0.1.0-beta", "1..2", "1.-2", "latest"] {
            XCTAssertNil(Version(text), text)
        }
    }
}
