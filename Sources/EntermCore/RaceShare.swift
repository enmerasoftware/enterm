import Foundation

/// A race result sent to the website, so a link can show who finished first. Only what the card shows leaves the Mac:
/// the task as the person edited it, the program names, times, changed-line counts, test results and the card image.
/// Folders, branches, diffs and transcripts never do.
public struct RaceShare: Equatable {
    public struct Lane: Equatable {
        public var program: String
        public var title: String
        public var place: Int?
        public var seconds: Int?
        public var files: Int
        public var insertions: Int
        public var deletions: Int
        public var tests: String?
        public var winner: Bool
    }

    public var task: String
    public var test: String?
    public var lanes: [Lane]

    /// The share for a race: lanes in finishing order, those that did not finish after them without a time.
    public init(race: Race, task: String? = nil) {
        self.task = (task ?? race.task).trimmingCharacters(in: .whitespacesAndNewlines)
        test = race.testCommand.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : String($0.prefix(200)) }
        lanes = race.standings.map { entrant in
            let place = race.place(of: entrant.branch)
            return Lane(program: entrant.tool, title: entrant.title, place: place,
                        seconds: place == nil ? nil : entrant.duration.map { Int($0.rounded()) },
                        files: entrant.stat.files, insertions: entrant.stat.insertions, deletions: entrant.stat.deletions,
                        tests: entrant.tests.flatMap { $0 == .passed ? "passed" : $0 == .failed ? "failed" : nil },
                        winner: race.winner == entrant.branch)
        }
    }

    /// Why it cannot be shared, in the person's words; nil when it can.
    public var problem: String? {
        if task.count < 3 { return "Görevi yazın." }
        if task.count > 300 { return "Görev en çok 300 karakter olabilir." }
        if lanes.count < 2 { return "Paylaşmak için en az iki ajan gerekir." }
        if !lanes.contains(where: { $0.place != nil }) { return "Henüz kimse bitirmedi." }
        return nil
    }

    /// The request body for `POST /api/race/share`, without the device id, which the sender adds.
    public func body(lang: String, card: Data) -> [String: Any] {
        var fields: [String: Any] = [
            "lang": lang,
            "task": task,
            "card": card.base64EncodedString(),
            "entrants": lanes.map { lane -> [String: Any] in
                [
                    "program": lane.program,
                    "place": lane.place.map { $0 as Any } ?? NSNull(),
                    "seconds": lane.seconds.map { $0 as Any } ?? NSNull(),
                    "files": lane.files,
                    "insertions": lane.insertions,
                    "deletions": lane.deletions,
                    "tests": lane.tests.map { $0 as Any } ?? NSNull(),
                    "winner": lane.winner,
                ]
            },
        ]
        fields["test"] = test.map { $0 as Any } ?? NSNull()
        return fields
    }

    public static var endpoint: URL { CommunityLibrary.server.appendingPathComponent("api/race/share") }
    public static var deleteEndpoint: URL { CommunityLibrary.server.appendingPathComponent("api/race/delete") }

    /// 4:05 for 245 seconds.
    public static func clock(_ seconds: Int?) -> String {
        guard let seconds else { return "–" }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
