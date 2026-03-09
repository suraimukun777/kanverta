import XCTest
@testable import Kanverta

final class KanvertaTests: XCTestCase {

    func testConversionSourceRoundTrip() {
        for source in [ConversionSource.manual, .camera, .formula, .widget, .tipCalc, .billSplit, .taxCalc] {
            let raw = source.rawValue
            XCTAssertEqual(ConversionSource(rawValue: raw), source)
        }
    }

    func testAlertDirectionRoundTrip() {
        for dir in [AlertDirection.above, .below] {
            let raw = dir.rawValue
            XCTAssertEqual(AlertDirection(rawValue: raw), dir)
        }
    }
}
