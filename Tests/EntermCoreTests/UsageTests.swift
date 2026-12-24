@testable import EntermCore
import XCTest

final class UsageTests: XCTestCase {
    private var file: URL!
    private var sent: [UsageReport] = []
    private var arrives = true
    private var time = Date()

    override func setUp() {
        file = FileManager.default.temporaryDirectory.appendingPathComponent("usage-\(UUID().uuidString)/usage.json")
        sent = []
        arrives = true
        time = day("2026-12-24")
    }
    override func tearDown() { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

    private func day(_ text: String, hour: Double = 9) -> Date { UsageCalendar.date(text)!.addingTimeInterval(hour * 3600) }
    private func counter() -> UsageCounter {
        UsageCounter(app: "mac", version: "0.1.11", file: file, now: { self.time }, deliver: { report, done in
            self.sent.append(report)
            done(self.arrives)
        })
    }

    func testNothingIsNotedOrSentBeforeAYes() {
        let counter = counter()
        XCTAssertTrue(counter.shouldAsk)
        counter.note(.race)
        counter.report()
        XCTAssertEqual(sent, [])
        XCTAssertEqual(counter.state, UsageState())
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testNoIsRememberedAndNothingIsSent() {
        counter().answer(false)
        let next = counter()
        XCTAssertFalse(next.shouldAsk)
        next.note(.library)
        next.report()
        XCTAssertEqual(sent, [])
        XCTAssertEqual(next.state.used, [])
    }

    func testOneReportADayWithWhatWasUsed() {
        let first = counter()
        first.answer(true)
        XCTAssertEqual(sent, [UsageReport(app: "mac", version: "0.1.11", used: [], week: true, month: true, first: true)])
        first.note(.timeline)
        first.note(.race)
        first.note(.race)
        first.note(nil)
        first.report()
        XCTAssertEqual(sent.count, 1, "not twice on one day")
        time = day("2026-12-25")
        counter().report() // opened again: what was noted is still there
        XCTAssertEqual(sent.last, UsageReport(app: "mac", version: "0.1.11", used: ["race", "timeline"], week: false, month: false, first: false))
        XCTAssertEqual(counter().state.used, [])
    }

    func testWeeksAndMonthsAreCountedOnce() {
        let counter = counter()
        counter.answer(true) // Thursday
        time = day("2026-12-28") // Monday
        counter.report()
        XCTAssertEqual(sent.last.map { [$0.week, $0.month, $0.first] }, [true, false, false])
        time = day("2027-01-01") // Friday of the same week, a new month
        counter.report()
        XCTAssertEqual(sent.last.map { [$0.week, $0.month, $0.first] }, [false, true, false])
    }

    func testAReportThatDidNotArriveIsTriedAgainLater() {
        let counter = counter()
        arrives = false
        counter.answer(true)
        counter.note(.board)
        counter.report()
        XCTAssertEqual(sent.count, 1, "not at once")
        XCTAssertNil(counter.state.lastDay)
        arrives = true
        time = time.addingTimeInterval(3601)
        counter.report()
        XCTAssertEqual(sent.last?.used, ["board"])
        XCTAssertEqual(sent.last?.first, true)
        XCTAssertEqual(counter.state.lastDay, "2026-12-24")
    }

    func testTurningItOffForgetsWhatWasNoted() {
        let counter = counter()
        counter.answer(true)
        counter.note(.voice)
        counter.answer(false)
        XCTAssertEqual(counter.state.used, [])
        time = day("2026-12-26")
        counter.report()
        XCTAssertEqual(sent.count, 1)
    }

    func testTheReportHoldsOnlyWhatIsPromised() throws {
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(counter().next.json.utf8)) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["app", "version", "used", "week", "month", "first"])
    }

    func testWhereNothingMayBeSentNothingIsAsked() {
        XCTAssertFalse(UsageCounter(app: "mac", version: "1.0.0", file: file, deliver: nil).shouldAsk)
    }
}
