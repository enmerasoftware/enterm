@testable import EntermCore
import XCTest

final class AreaTilesTests: XCTestCase {
    /// Five sessions in a 1288 wide window: three boxes a row, 357 by 300 each. They showed nothing but their names.
    func testFiveBoxesInASmallWindowShowReadableTerminals() {
        XCTAssertEqual(AreaTiles.scale(width: 357), AreaTiles.smallestScale)
        XCTAssertGreaterThanOrEqual(13 * AreaTiles.scale(width: 357), 8)
        XCTAssertTrue(AreaTiles.showsTerminal(height: 300))
    }

    func testAWideBoxDrawsAtItsOwnSizeAndNeverLarger() {
        XCTAssertEqual(AreaTiles.scale(width: 760), 1)
        XCTAssertEqual(AreaTiles.scale(width: 1400), 1)
        XCTAssertEqual(AreaTiles.scale(width: 608), 0.8, accuracy: 0.001)
    }

    func testABoxWithNoRoomForLinesShowsItsName() {
        XCTAssertFalse(AreaTiles.showsTerminal(height: 75))
        XCTAssertTrue(AreaTiles.showsTerminal(height: 142))
    }
}
