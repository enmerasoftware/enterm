import XCTest
@testable import EntermCore

final class PhonePlanTests: XCTestCase {
    /// What stays free is a short list. A part added later is Pro unless someone puts it here on purpose.
    func testOnlyTheseAreFree() {
        XCTAssertEqual(PhonePart.allCases.filter { !$0.needsPro }, [.pairing, .sessionList, .notifications, .settings])
    }

    /// The free screen asks the Mac one thing. Everything that reads or changes more is Pro.
    func testOnlyTheWaitingListIsAskedForFree() {
        XCTAssertFalse(PhonePart(call: "attention").needsPro)
        for call in ["options", "start", "cardSet", "install", "browser", "races", "teamBuild", "queueStart", "attentionClear", ""] {
            XCTAssertTrue(PhonePart(call: call).needsPro, call)
        }
    }
}
