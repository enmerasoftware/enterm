import XCTest
@testable import EntermCore

final class ChoiceBookTests: XCTestCase {
    private func book(_ log: @escaping (String) -> Void) -> ChoiceBook {
        var book = ChoiceBook()
        for number in [UInt32(1), 2] {
            book.offer(["hesap", "bekle"].map { title in ChoiceBook.Choice(title: title) { log("\(number)-\(title)") } }, for: number)
        }
        return book
    }

    func testEachSessionAnswersForItself() {
        var log: [String] = []
        let book = book { log.append($0) }
        // Session 2 was opened last; the pick for session 1 still runs session 1's choice.
        book.pick(0, for: 1, title: "hesap")?.run()
        book.pick(1, for: 2, title: "bekle")?.run()
        XCTAssertEqual(log, ["1-hesap", "2-bekle"])
    }

    func testAnOlderPhoneMeansTheListItSawLast() {
        var log: [String] = []
        book { log.append($0) }.pick(0, for: nil)?.run()
        XCTAssertEqual(log, ["2-hesap"])
    }

    func testAChangedListRunsNothing() {
        let book = book { _ in XCTFail("nothing may run") }
        XCTAssertNil(book.pick(0, for: 1, title: "bekle"))
        XCTAssertNil(book.pick(5, for: 1))
        XCTAssertNil(book.pick(-1, for: 1))
        XCTAssertNil(book.pick(0, for: 9))
    }

    func testAPickedListIsGone() {
        var book = book { _ in }
        book.forget(1)
        XCTAssertNil(book.pick(0, for: 1))
        XCTAssertNotNil(book.pick(0, for: 2))
        book.forget(nil)
        XCTAssertNil(book.pick(0, for: nil))
    }
}
