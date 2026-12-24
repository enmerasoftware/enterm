import Foundation

/// The choices a phone was shown, kept per session until one is picked. The Mac's own dialog keeps its list
/// apart, so two sessions that wait at the same time can never answer for each other.
public struct ChoiceBook {
    public struct Choice {
        public let title: String
        public let run: () -> Void
        public init(title: String, run: @escaping () -> Void) {
            self.title = title
            self.run = run
        }
    }

    private var lists: [UInt32: [Choice]] = [:]
    private var latest: UInt32?

    public init() {}

    public mutating func offer(_ choices: [Choice], for number: UInt32) {
        lists[number] = choices
        latest = number
    }

    /// The choice at that place in the list this session was shown. With a title it has to be the same choice still.
    /// A phone from before the session's number was sent along means the list it was shown last.
    public func pick(_ index: Int, for number: UInt32?, title: String? = nil) -> Choice? {
        guard let key = number ?? latest, let list = lists[key], list.indices.contains(index) else { return nil }
        let choice = list[index]
        if let title, title != choice.title { return nil }
        return choice
    }

    public mutating func forget(_ number: UInt32?) {
        guard let key = number ?? latest else { return }
        lists[key] = nil
        if latest == key { latest = nil }
    }
}
