import XCTest
@testable import EntermCore

final class RaceTests: XCTestCase {
    func testShortstat() {
        XCTAssertEqual(DiffStat.parse(" 3 files changed, 40 insertions(+), 2 deletions(-)\n"), DiffStat(files: 3, insertions: 40, deletions: 2))
        XCTAssertEqual(DiffStat.parse(" 1 file changed, 1 insertion(+)"), DiffStat(files: 1, insertions: 1, deletions: 0))
        XCTAssertEqual(DiffStat.parse(""), DiffStat())
    }

    func testSlugAndBranch() {
        XCTAssertEqual(RacePlan.slug("Kupon iadesini düzelt!"), "kupon-iadesini-duzelt")
        XCTAssertEqual(RacePlan.slug("   "), "gorev")
        XCTAssertLessThanOrEqual(RacePlan.slug(String(repeating: "uzun kelime ", count: 10)).count, 28)
        XCTAssertEqual(RacePlan.branch(task: "Giriş sayfası", tool: "claude", taken: []), "yaris/giris-sayfasi-claude")
        XCTAssertEqual(RacePlan.branch(task: "Giriş sayfası", tool: "claude", taken: ["yaris/giris-sayfasi-claude"]), "yaris/giris-sayfasi-claude-2")
        XCTAssertEqual(RacePlan.folder(root: "/p/app", branch: "yaris/x-codex"), "/p/app.worktrees/yaris-x-codex")
    }

    func testTestCommand() {
        XCTAssertEqual(RacePlan.testCommand(files: ["Package.swift"]), "swift test")
        XCTAssertEqual(RacePlan.testCommand(files: ["package.json", "pnpm-lock.yaml"]), "pnpm test")
        XCTAssertNil(RacePlan.testCommand(files: ["README.md"]))
    }

    func testStandingsAndProgress() {
        var race = Race(task: "t", root: "/r", base: "abc", testCommand: nil)
        race.entrants = [
            RaceEntrant(tool: "claude", title: "Claude Code", branch: "a", folder: "/a"),
            RaceEntrant(tool: "codex", title: "Codex", branch: "b", folder: "/b"),
            RaceEntrant(tool: "gemini", title: "Gemini", branch: "c", folder: "/c"),
        ]
        let now = Date()
        race.entrants[1].finishedAt = now
        race.entrants[2].finishedAt = now.addingTimeInterval(-5)
        race.entrants[0].stat = DiffStat(files: 1, insertions: 10, deletions: 0)
        XCTAssertEqual(race.standings.map(\.branch), ["c", "b", "a"])
        XCTAssertEqual(race.place(of: "c"), 1)
        XCTAssertNil(race.place(of: "a"))
        XCTAssertEqual(race.progress(of: "b"), 1)
        XCTAssertEqual(race.progress(of: "a"), 0.9, accuracy: 0.001)
        XCTAssertFalse(race.isFinished)
    }

    func testTheClockStopsWhileABoxWaitsForThePerson() {
        let start = Date(timeIntervalSince1970: 1000)
        var race = Race(task: "t", root: "/r", base: "abc", testCommand: nil)
        var a = RaceEntrant(tool: "claude", title: "Claude Code", branch: "a", folder: "/a")
        var b = RaceEntrant(tool: "codex", title: "Codex", branch: "b", folder: "/b")
        a.startedAt = start
        b.startedAt = start
        // Codex asks to trust the folder for five minutes, then works for twenty seconds.
        b.pause(at: start)
        XCTAssertEqual(b.duration, 0)
        b.pause(at: start.addingTimeInterval(100))
        b.resume(at: start.addingTimeInterval(300))
        b.resume(at: start.addingTimeInterval(400))
        XCTAssertEqual(b.waited, 300)
        XCTAssertNil(b.waitingSince)
        b.finishedAt = start.addingTimeInterval(320)
        a.finishedAt = start.addingTimeInterval(30)
        XCTAssertEqual(b.duration, 20)
        XCTAssertEqual(a.duration, 30)
        race.entrants = [a, b]
        // It finished later on the wall clock and still took less time of its own.
        XCTAssertEqual(race.standings.map(\.branch), ["b", "a"])
        XCTAssertEqual(race.place(of: "b"), 1)
        // A race saved before the clock could stop still opens.
        let old = try! JSONDecoder().decode(RaceEntrant.self, from: Data(#"{"tool":"claude","title":"Claude Code","branch":"a","folder":"/a","stat":{"files":0,"insertions":0,"deletions":0}}"#.utf8))
        XCTAssertNil(old.waited)
    }

    func testOnlyTestsThatWereAlreadyThereCountAsTouched() {
        for path in ["test/settings.test.js", "src/__tests__/a.ts", "Tests/EntermCoreTests/RaceTests.swift", "pkg/store_test.go",
                     "tests/test_api.py", "spec/models/user_spec.rb", "src/__snapshots__/App.snap", "app/src/test/java/FooTest.java", "web/login.spec.ts"] {
            XCTAssertTrue(RaceTestFiles.isTest(path), path)
        }
        for path in ["src/settings.js", "README.md", "src/latest.js", "docs/contest.md", "src/testimonials.tsx", "Sources/App/Race.swift"] {
            XCTAssertFalse(RaceTestFiles.isTest(path), path)
        }
        let numstat = "3\t1\tsrc/settings.js\n1\t1\ttest/settings.test.js\n9\t0\ttest/grown.test.js\n12\t0\ttest/new.test.js\n0\t8\ttest/old.test.js\n-\t-\ttest/__snapshots__/a.png\n"
        // A rewritten or deleted test is flagged; a new file, or a new test added to an old file, is not.
        XCTAssertEqual(RaceTestFiles.touched(numstat: numstat), ["test/settings.test.js", "test/old.test.js", "test/__snapshots__/a.png"])
        XCTAssertEqual(RaceTestFiles.touched(numstat: ""), [])
    }

    func testFinishGraceWaitsOnlyForProgramsReadFromTheScreen() {
        XCTAssertEqual(RaceRules.finishGrace(tool: .claude, hooksReported: false), 0)
        XCTAssertEqual(RaceRules.finishGrace(tool: .codex, hooksReported: false), 0)
        XCTAssertEqual(RaceRules.finishGrace(tool: .gemini, hooksReported: true), 0)
        XCTAssertEqual(RaceRules.finishGrace(tool: .gemini, hooksReported: false), 20)
    }

    func testShareKeepsOnlyWhatTheCardShows() {
        var race = Race(task: "  Add a dark mode  ", root: "/secret/repo", base: "abc", testCommand: "npm test")
        var a = RaceEntrant(tool: "claude", title: "Claude Code", branch: "yaris/x-claude", folder: "/secret/repo.worktrees/a")
        a.startedAt = Date(timeIntervalSince1970: 0)
        a.finishedAt = Date(timeIntervalSince1970: 245)
        a.stat = DiffStat(files: 3, insertions: 40, deletions: 2)
        a.tests = .passed
        var b = RaceEntrant(tool: "gemini", title: "Gemini", branch: "yaris/x-gemini", folder: "/secret/repo.worktrees/b")
        b.startedAt = Date(timeIntervalSince1970: 0)
        race.entrants = [b, a]
        race.winner = a.branch
        let share = RaceShare(race: race)
        XCTAssertEqual(share.task, "Add a dark mode")
        XCTAssertEqual(share.lanes.map(\.program), ["claude", "gemini"])
        XCTAssertEqual(share.lanes[0].place, 1)
        XCTAssertEqual(share.lanes[0].seconds, 245)
        XCTAssertEqual(share.lanes[0].tests, "passed")
        XCTAssertTrue(share.lanes[0].winner)
        XCTAssertNil(share.lanes[1].place)
        XCTAssertNil(share.lanes[1].seconds)
        XCTAssertNil(share.problem)
        let body = share.body(lang: "en", card: Data([1, 2]))
        let text = String(decoding: try! JSONSerialization.data(withJSONObject: body), as: UTF8.self)
        XCTAssertFalse(text.contains("secret"))
        XCTAssertFalse(text.contains("yaris/"))
        XCTAssertEqual(RaceShare.clock(245), "4:05")
        XCTAssertEqual(RaceShare(race: race, task: "ab").problem, "Görevi yazın.")
    }
}
