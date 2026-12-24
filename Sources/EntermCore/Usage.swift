import Combine
import Foundation

/// The parts of Enterm that are counted when they are opened. The server takes these names and no others
/// (`USAGE_FEATURES` in site/server.mjs; a test there compares the two lists).
public enum UsageFeature: String, CaseIterable, Codable {
    case session, terminal, chat, canvas, race, timeline, library, approvals
    case board, team, changes, files, browser, design, voice, phone, ssh
    case cost, history, schedule, whiteboard, simulator
}

/// Everything that is ever sent: nothing here says who or which computer it was, and there is no id.
/// `week`, `month` and `first` let the server count weeks and months without having to recognise anyone.
public struct UsageReport: Codable, Equatable {
    public var app: String
    public var version: String
    public var used: [String]
    /// The first report of this week, of this month, and ever.
    public var week: Bool
    public var month: Bool
    public var first: Bool

    public init(app: String, version: String, used: [String], week: Bool, month: Bool, first: Bool) {
        self.app = app
        self.version = version
        self.used = used
        self.week = week
        self.month = month
        self.first = first
    }

    public var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}

/// What the person decided, and what waits for the next report. Kept in `usage.json` on this device.
public struct UsageState: Codable, Equatable {
    /// `nil` until the person has answered.
    public var allowed: Bool?
    public var used: Set<String> = []
    /// The day of the last report, in UTC like the server's days: "2026-12-24".
    public var lastDay: String?
    public init() {}
}

public enum UsageCalendar {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
    public static func day(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
    static func sameWeek(_ a: Date, _ b: Date) -> Bool { calendar.isDate(a, equalTo: b, toGranularity: .weekOfYear) }
    static func sameMonth(_ a: Date, _ b: Date) -> Bool { calendar.isDate(a, equalTo: b, toGranularity: .month) }
}

/// Counts how Enterm is used, the same way on the Mac and on the phone, and only after the person said yes.
/// No timer: the app asks for a report when it comes to the front, and at most one a day goes out. Main thread only.
public final class UsageCounter: ObservableObject {
    public typealias Deliver = (UsageReport, @escaping (Bool) -> Void) -> Void

    @Published public private(set) var state: UsageState
    private let app: String
    private let version: String
    private let file: URL
    private let now: () -> Date
    private let deliver: Deliver?
    private var sending = false
    private var lastTry: Date?

    /// `deliver` is nil where nothing may be sent; the question is not asked there either.
    public init(app: String, version: String, file: URL = EntermPaths.support.appendingPathComponent("usage.json"),
                now: @escaping () -> Date = Date.init, deliver: Deliver? = UsageCounter.server) {
        self.app = app
        self.version = version
        self.file = file
        self.now = now
        self.deliver = deliver
        state = JSONStore.load(UsageState.self, from: file) ?? UsageState()
    }

    public var isOn: Bool { state.allowed == true }
    public var shouldAsk: Bool { deliver != nil && state.allowed == nil }

    /// Yes sends the first report now. No forgets what was noted.
    public func answer(_ yes: Bool) {
        state.allowed = yes
        state.used = []
        lastTry = nil
        save()
        if yes { report() }
    }

    public func note(_ feature: UsageFeature?) {
        guard isOn, let feature, state.used.insert(feature.rawValue).inserted else { return }
        save()
    }

    /// The report as it would go out now.
    public var next: UsageReport {
        let today = now()
        let last = state.lastDay.flatMap(UsageCalendar.date)
        return UsageReport(app: app, version: version, used: state.used.sorted(),
                           week: last.map { !UsageCalendar.sameWeek($0, today) } ?? true,
                           month: last.map { !UsageCalendar.sameMonth($0, today) } ?? true,
                           first: last == nil)
    }

    /// Sends today's report if it has not gone yet. One that did not arrive is tried again after an hour at the soonest.
    public func report() {
        let time = now(), today = UsageCalendar.day(time)
        guard isOn, !sending, state.lastDay != today, let deliver else { return }
        if let lastTry, time.timeIntervalSince(lastTry) < 3600 { return }
        lastTry = time
        sending = true
        let report = next
        deliver(report) { [weak self] arrived in
            guard let self else { return }
            sending = false
            // Turned off while it was on its way: nothing more is noted.
            guard arrived, isOn else { return }
            state.lastDay = today
            state.used.subtract(report.used)
            save()
        }
    }

    private func save() { JSONStore.save(state, to: file) }

    /// Enterm's own server. A copy being worked on counts nothing, unless it is pointed at a local server.
    public static var server: Deliver? {
#if DEBUG
        guard ProcessInfo.processInfo.environment["ENTERM_LIBRARY_SERVER"] != nil else { return nil }
#endif
        return { report, done in
            var request = URLRequest(url: CommunityLibrary.server.appendingPathComponent("api/usage"), timeoutInterval: 15)
            request.httpMethod = "POST"
            request.httpBody = Data(report.json.utf8)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            // The system would add its own version and the person's languages here. They are not part of the report.
            request.setValue("Enterm", forHTTPHeaderField: "User-Agent")
            request.setValue("*", forHTTPHeaderField: "Accept-Language")
            URLSession(configuration: .ephemeral).dataTask(with: request) { _, response, _ in
                let arrived = (response as? HTTPURLResponse)?.statusCode == 200
                DispatchQueue.main.async { done(arrived) }
            }.resume()
        }
    }
}
