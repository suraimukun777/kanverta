import XCTest
@testable import Kanverta

/// レート推移ウィジェットのグラフの縦の幅。差がごくわずかなのに
/// 上下いっぱいに振れて、大きく動いたように見えていた。
final class WidgetChartScaleTests: XCTestCase {
    /// 0〜1（下端〜上端）の位置。
    private func positions(_ values: [Double]) -> [Double] {
        values.map { WidgetChartScale.position(of: $0, in: values) }
    }

    func testTinyChangesStayNearTheMiddle() {
        let p = positions([159.63, 159.64, 159.62, 159.63])
        for v in p { XCTAssertEqual(v, 0.5, accuracy: 0.05) }
    }

    func testRealMoveUsesTheFullHeight() {
        let p = positions([150, 155, 160])
        XCTAssertEqual(p[0], 0, accuracy: 0.001)
        XCTAssertEqual(p[2], 1, accuracy: 0.001)
    }

    func testFlatLineIsInTheMiddle() {
        for v in positions([1.09, 1.09]) { XCTAssertEqual(v, 0.5, accuracy: 1e-9) }
    }
}
