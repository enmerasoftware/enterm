/// The parts of the phone app, and which of them need Enterm Pro. This table is the only place that decides it:
/// the screens, the notifications and what is sent to the Mac all ask here.
public enum PhonePart: CaseIterable {
    /// Joining the phone and a Mac.
    case pairing
    /// Every session's name, what it did last and how it is doing, and what waits for an answer.
    case sessionList
    /// That a session needs the person.
    case notifications
    case settings
    /// A session from the inside: its conversation, its terminal, writing to it, closing it.
    case session
    /// Allowing and denying from the phone.
    case decisions
    /// Starting work from the phone.
    case start
    case canvas
    /// Every page over the first screen: details, changes, browser, races, team, accounts, usage and cost.
    case pages
    /// The Live Activity on the Lock Screen.
    case liveStatus

    public var needsPro: Bool {
        switch self {
        case .pairing, .sessionList, .notifications, .settings: return false
        case .session, .decisions, .start, .canvas, .pages, .liveStatus: return true
        }
    }

    /// The part a question to the Mac belongs to. The first screen asks only what waits there.
    public init(call name: String) { self = name == "attention" ? .sessionList : .pages }
}
