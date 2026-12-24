import EntermCore
import Foundation
import LocalAuthentication
import SwiftTerm
import SwiftUI
import UIKit
import UserNotifications

/// Screens that open over the tabs, one on top of the other.
enum PhoneRoute: Hashable {
    case details(UInt32)
    case changes(UInt32)
    case diff(UInt32, String)
    case browser(UInt32)
    case linkTarget(UInt32)
    case linkPermission(UInt32, UInt32)
    case messages(UInt32)
    case card(UInt32)
    case limit(UInt32)
    case accounts
    case accountAdd
    case cost
    case power
    case teamStart
    case teamRoster
    case teamDecisions
    case report(String)
    case install(ToolKind)
    case approval(String)
    case queued(String)
    case limitOpened
    case resumeFailed(UInt32)
    case codexLimit(UInt32)
    case usage
    case races
    case pro
}

/// The phone's view of the Mac. Sessions run there, this only shows them.
/// The phone's own lock: Face ID, Touch ID or the passcode. Enterm never sees which, and never sees a code.
/// A phone with no lock set has nothing to ask. This runs on the phone: the Mac cannot check it.
enum PhoneAuth {
    @MainActor static func confirm(_ reason: String) async -> Bool {
#if DEBUG
        if let answer = ProcessInfo.processInfo.environment["ENTERM_TEST_AUTH"] {
            TestDriver.authAsked += 1
            return answer == "allow"
        }
#endif
        let context = LAContext()
        var problem: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &problem) else {
            return problem?.code == LAError.passcodeNotSet.rawValue
        }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: L(reason))) ?? false
    }
}

struct PhoneProblem: Error, Equatable {
    let message: String
}

@MainActor
final class PhoneModel: ObservableObject {
    static let shared = PhoneModel()

    enum Connection: Equatable {
        case connecting
        case connected
        case unreachable(attempt: Int)
        case sleeping(since: Date)
    }
    enum Pairing: Equatable {
        case none
        case scanning
        case connecting
        case compare(String)
        case waitingOther(String)
        case failed(String)
    }

    @Published private(set) var peer: PairedPeer?
    @Published private(set) var connection = Connection.connecting
    @Published private(set) var sessions: [SessionInfo] = []
    @Published private(set) var lastKnownAt: Date?
    @Published var pairing = Pairing.none
    @Published var tab = 0 {
        didSet { if tab == 1, oldValue != 1, allows(.canvas) { UseCount.note(.canvas) } }
    }
    /// The session whose decision is open in the sheet.
    @Published var sheetApproval: UInt32?
    /// Sample sessions, for someone who has no Mac paired yet. Nothing here reaches any computer.
    private(set) var isDemo = false

    func beginDemo(sessions samples: [SessionInfo]) {
        isDemo = true
        peer = PairedPeer(name: "Örnek Mac", relay: "", key: Data())
        sessions = samples
        connection = .connected
        locked = false
    }

    /// Whether Enterm Pro is on. `ProStore` sets it from Apple's answer; the last answer is kept, so a subscriber
    /// never sees the offer while the app starts.
    @Published var isPro = UserDefaults.standard.bool(forKey: "pro") {
        didSet {
            UserDefaults.standard.set(isPro, forKey: "pro")
            NotificationActions.register()
            if isPro { proOpen = false }
        }
    }
    /// The offer, risen over the screen the person is on.
    @Published var proOpen = false

    /// Whether this part is open to the person. The samples are: they show what the app is, without a Mac behind them.
    func allows(_ part: PhonePart) -> Bool {
        if isPro || !part.needsPro { return true }
#if DEBUG
        // To look at the samples as someone without Pro sees their own sessions.
        if ProcessInfo.processInfo.environment["ENTERM_SAMPLES_LOCKED"] != nil { return false }
#endif
        return isDemo
    }

    /// The same, for something the person is about to do: when it needs Pro, the offer opens and nothing is sent.
    func allowsOrOffers(_ part: PhonePart) -> Bool {
        if allows(part) { return true }
        proOpen = true
        return false
    }

    @Published var openSession: UInt32?
    @Published var missingProgram: String?
    @Published var route: [PhoneRoute] = [] {
        didSet { if route.count > oldValue.count, let last = route.last, allows(last.part) { UseCount.note(last.usage) } }
    }
    @Published var startProblem: String?
    @Published var showQueuedNote = false
    @Published private(set) var faceIDForApprovals = UserDefaults.standard.object(forKey: "faceIDForApprovals") as? Bool ?? true
    @Published private(set) var appLockOn = UserDefaults.standard.object(forKey: "appLock") as? Bool ?? true
    @Published var locked = UserDefaults.standard.object(forKey: "appLock") as? Bool ?? true
    @Published var attention = PhoneAttention()
    @Published var theme = UserDefaults.standard.string(forKey: "theme") ?? "dark" {
        didSet {
            UserDefaults.standard.set(theme, forKey: "theme")
            hosts.values.forEach { $0.applyTheme(dark: theme == "dark") }
        }
    }
    /// "system", "tr" or "en". Changing it redraws every screen in the new language at once.
    @Published var language = Loc.override ?? "system" {
        didSet {
            Loc.override = language == "system" ? nil : language
            NotificationActions.register()
        }
    }
    /// What was typed into a conversation and not sent yet, so that leaving the screen does not lose it.
    var chatDrafts: [UInt32: String] = [:]
    private var leftAt: Date?

    private var link: TunnelLink?
    private var agent: PairingAgent?
    private var decoder = WireDecoder()
    private var hosts: [UInt32: PhoneTerminal] = [:]
    private var attached = Set<UInt32>()
    private var attempt = 0
    private var pendingDecisions: [(id: String, decision: String)] = []
    private var pushToken: String?
    private var pending: [String: (WireMessage) -> Void] = [:]
    private let linkQueue = DispatchQueue(label: "enterm.link")

    var waitingApprovals: [SessionInfo] { sessions.filter { $0.pendingApproval != nil } }

    private static var cacheFile: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("last-sessions.json")
    }

    init() {
        peer = PeerStore.load()
        if let data = try? Data(contentsOf: Self.cacheFile), let saved = try? JSONDecoder().decode(LastKnown.self, from: data) {
            sessions = saved.sessions
            lastKnownAt = saved.at
        }
    }

    private struct LastKnown: Codable {
        var sessions: [SessionInfo]
        var at: Date
    }

    func start() {
#if DEBUG
        if let screen = ProcessInfo.processInfo.environment["ENTERM_DEMO_SCREEN"] {
            startDemo()
            switch screen {
            case "canvas": tab = 1
            case "approval": route = [.approval("demo-approval")]
            case "details": route = [.details(2)]
            case "empty": beginDemo(sessions: [])
            case "power": route = [.power]
            case "accounts": route = [.accounts]
            case "teamStart": route = [.teamStart]
            case "report": route = [.report("x")]
            case "queued": route = [.queued("x")]
            case "emptycanvas":
                beginDemo(sessions: [])
                tab = 1
            case "settings": tab = 3
            case "usage": route = [.usage]
            case "races": route = [.races]
            case "sheet": sheetApproval = 1
            case "terminal": openSession = 2
            case "pro": route = [.pro]
            default: break
            }
        }
#endif
        guard !isDemo, let peer, link == nil else { return }
        let link = TunnelLink(peer: peer, role: .phone, queue: linkQueue)
        link.onState = { state in Task { @MainActor in PhoneModel.shared.linkChanged(state) } }
        link.onData = { data in Task { @MainActor in PhoneModel.shared.received(data) } }
        self.link = link
        link.start()
    }

    func returnedToFront() {
        link?.reconnectNow()
        // The samples reach no computer, so there is nothing to lock.
        if appLockOn, !isDemo, let leftAt, Date().timeIntervalSince(leftAt) > 60 { locked = true }
        leftAt = nil
    }

    func wentToBackground() {
        leftAt = Date()
    }

    func unlock() async {
        if await PhoneAuth.confirm("Enterm'i açmak için doğrulayın.") { locked = false }
    }

    /// Turning a safeguard off asks the owner. Turning it on never does.
    func setFaceIDForApprovals(_ on: Bool) async {
        if !on, !(await PhoneAuth.confirm("Onayda doğrulamayı kapatmak için doğrulayın.")) { return }
        faceIDForApprovals = on
        UserDefaults.standard.set(on, forKey: "faceIDForApprovals")
    }

    func setAppLock(_ on: Bool) async {
        if !on, !(await PhoneAuth.confirm("Uygulama kilidini kapatmak için doğrulayın.")) { return }
        appLockOn = on
        UserDefaults.standard.set(on, forKey: "appLock")
    }

    /// The same call, but only after the phone's owner has confirmed.
    func confirmedCall<T: Decodable>(_ reason: String, _ call: PhoneCall, as type: T.Type) async -> Result<T, PhoneProblem> {
        guard await PhoneAuth.confirm(reason) else { return .failure(PhoneProblem(message: "Doğrulama yapılmadı.")) }
        return await self.call(call, as: type)
    }

    func setPermission(_ number: UInt32, category: PermissionCategory, from old: PermissionMode, to new: PermissionMode) async -> Bool {
        let call = PhoneCall("cardSet", number: number, args: ["category": category.rawValue, "mode": new.rawValue])
        let result: Result<PermissionCard, PhoneProblem>
        if PhoneGuard.needsConfirmation(from: old, to: new) {
            result = await confirmedCall("Yetkiyi genişletmek için doğrulayın.", call, as: PermissionCard.self)
        } else {
            result = await self.call(call, as: PermissionCard.self)
        }
        if case .success = result { return true }
        return false
    }

    func install(_ tool: ToolKind) async -> Bool {
        let result = await confirmedCall("Kurulum komutunu bilgisayarda çalıştırmak için doğrulayın.", PhoneCall("install", args: ["tool": tool.rawValue]), as: PhoneNothing.self)
        if case .success = result { return true }
        return false
    }

    func refreshAttention() async {
        if case .success(let answer) = await call(PhoneCall("attention"), as: PhoneAttention.self) {
            attention = answer
            if answer.queue.isEmpty { showQueuedNote = false }
        }
    }

    func retryNow() {
        attempt = 0
        link?.reconnectNow()
    }

    // MARK: Pairing

    func read(code: String) -> Bool {
        guard let offer = PairingOffer(url: code) else {
            pairing = .failed("Bu bir Enterm kodu değil.")
            return false
        }
        begin(offer)
        return true
    }

    private func begin(_ offer: PairingOffer) {
        agent?.cancel()
        pairing = .connecting
        let agent = PairingAgent(answering: offer, name: UIDevice.current.name, queue: linkQueue)
        agent.onStage = { [weak agent] stage in
            let result = agent?.result
            Task { @MainActor in PhoneModel.shared.pairingChanged(stage, result: result) }
        }
        self.agent = agent
        agent.start()
    }

    private func pairingChanged(_ stage: PairingAgent.Stage, result: PairedPeer?) {
        switch stage {
        case .waiting: break
        case .compare(let number): pairing = .compare(number)
        case .confirmed:
            if case .compare(let number) = pairing { pairing = .waitingOther(number) }
        case .finished:
            guard let result else { return }
            guard PeerStore.save(result) else {
                pairing = .failed("Anahtar bu telefona kaydedilemedi.")
                return
            }
            peer = result
            pairing = .none
            agent = nil
            start()
            askForNotifications()
        case .failed:
            if case .none = pairing { return }
            pairing = .failed("Bağlantı kesildi. Bilgisayarda yeni kod alın.")
        }
    }

    func confirmNumber() { agent?.confirm() }

    func cancelPairing() {
        agent?.cancel()
        agent = nil
        pairing = .none
    }

    /// Forgets the Mac on this phone. Sessions on the Mac go on.
    func unpair() {
        isDemo = false
        link?.stop()
        link = nil
        PeerStore.clear()
        try? FileManager.default.removeItem(at: Self.cacheFile)
        peer = nil
        sessions = []
        lastKnownAt = nil
        hosts.removeAll()
        attached.removeAll()
        chatDrafts.removeAll()
        failPending()
        openSession = nil
        connection = .connecting
    }

    /// From the samples to a computer of one's own. The samples go first: the link does not start while they are shown.
    func pairInsteadOfDemo() {
        unpair()
        route = []
        tab = 0
        pairing = .scanning
    }

    // MARK: Going back

    /// Whether there is a screen under this one.
    var canGoBack: Bool { !route.isEmpty || openSession != nil || tab != 0 }

    /// One screen back, in the order they lie over each other: a page, a session, then the canvas or the settings.
    func goBack() {
        if !route.isEmpty {
            route.removeLast()
        } else if openSession != nil {
            openSession = nil
        } else {
            tab = 0
        }
    }

    // MARK: Link

    private func linkChanged(_ state: TunnelLink.State) {
        // Whatever was asked over the old link will not be answered on a new one.
        failPending()
        switch state {
        case .ready:
            attempt = 0
            connection = .connected
            decoder = WireDecoder()
            attached.removeAll()
            send(WireMessage(op: "hello"))
            if let pushToken { sendToken(pushToken) }
            Task { await refreshAttention() }
            for host in hosts.keys where host == openSession { attach(host) }
            let decisions = pendingDecisions
            pendingDecisions = []
            decisions.forEach { decide(id: $0.id, decision: $0.decision) }
        case .connecting, .waitingPeer, .rejected:
            if case .sleeping = connection { return }
            attempt += 1
            connection = .unreachable(attempt: attempt)
        }
    }

    private func received(_ data: Data) {
        for frame in decoder.feed(data) {
            switch frame.kind {
            case .json:
                if let message = WireMessage.decode(frame.payload) { handle(message) }
            case .output, .replay:
                if let (number, bytes) = frame.splitSession() {
                    hosts[number]?.show(bytes, replay: frame.kind == .replay)
                }
            default:
                break
            }
        }
    }

    private func handle(_ message: WireMessage) {
        if let id = message.id, let reply = pending.removeValue(forKey: id) {
            reply(message)
            return
        }
        switch message.op {
        case "state":
            sessions = (message.sessions ?? []).filter { $0.status != .exited }
            remember()
        case "session":
            guard let info = message.session else { return }
            if info.status == .exited {
                sessions.removeAll { $0.number == info.number }
                closeLocally(info.number)
            } else if let index = sessions.firstIndex(where: { $0.number == info.number }) {
                sessions[index] = info
            } else {
                sessions.append(info)
            }
            remember()
        case "removed":
            if let number = message.number {
                sessions.removeAll { $0.number == number }
                closeLocally(number)
            }
        case "size":
            if let number = message.number, let rows = message.rows, let cols = message.cols {
                host(for: number).setGrid(cols: cols, rows: rows)
            }
        case "macSleeping":
            connection = .sleeping(since: Date())
        case "unpaired":
            unpair()
        case "notFound":
            missingProgram = message.text
        case "phoneAttention":
            Task { await refreshAttention() }
        default:
            break
        }
    }

    private func closeLocally(_ number: UInt32) {
        hosts[number] = nil
        attached.remove(number)
        chatDrafts[number] = nil
        if openSession == number { openSession = nil }
    }

    private func remember() {
        lastKnownAt = Date()
        if let data = try? JSONEncoder().encode(LastKnown(sessions: sessions, at: Date())) {
            try? data.write(to: Self.cacheFile, options: .atomic)
        }
    }

    func send(_ message: WireMessage) {
        link?.send(message.frame().encoded())
    }

    // MARK: Sessions

    func host(for number: UInt32) -> PhoneTerminal {
        if let host = hosts[number] { return host }
        let host = PhoneTerminal(number: number)
        hosts[number] = host
        return host
    }

    func attach(_ number: UInt32) {
        guard allows(.session), !attached.contains(number) else { return }
        attached.insert(number)
        if isDemo {
            host(for: number).view.feed(text: Self.demoTerminal)
            return
        }
        UseCount.note(.terminal)
        host(for: number).prepareForReplay()
        var message = WireMessage(op: "attach")
        message.number = number
        send(message)
    }

    /// Output stops flowing as soon as nobody on the phone looks at it.
    func detach(_ number: UInt32) {
        attached.remove(number)
        var message = WireMessage(op: "detach")
        message.number = number
        send(message)
    }

    func input(_ number: UInt32, _ bytes: Data) {
        guard allows(.session) else { return }
        link?.send(WireFrame.session(.input, number: number, bytes: bytes).encoded())
    }

    /// Something said to the program in a session. Text and Enter go separately, the way a person types:
    /// a program may take a burst for a paste and leave it unsent. False when there is no link to carry it.
    func say(_ number: UInt32, _ text: String) -> Bool {
        guard allows(.session), connection == .connected, !text.isEmpty else { return false }
        input(number, Data(text.utf8))
        Task {
            try? await Task.sleep(nanoseconds: 80_000_000)
            input(number, Data("\r".utf8))
        }
        return true
    }

    /// Started by the Mac's own code, so PATH, a copy outside it, the account and the queue work the same.
    /// True once the Mac has taken the work; until then what was typed has to stay where it is.
    @discardableResult
    func start(tool: ToolKind, name: String = "", folder: String = "", account: String = "", template: String = "", model: String = "", effort: String = "", prompt: String = "") async -> Bool {
        startProblem = nil
        guard allowsOrOffers(.start) else { return false }
        if PhoneGuard.needsConfirmation(startingTool: tool), !(await PhoneAuth.confirm("\(tool.title) başlatmak için doğrulayın.")) { return false }
        let args = ["tool": tool.rawValue, "name": name, "folder": folder, "account": account, "template": template, "model": model, "effort": effort, "prompt": prompt]
        switch await call(PhoneCall("start", args: args), as: PhoneStart.self) {
        case .failure(let problem):
            startProblem = problem.message
            return false
        case .success(let result):
            if let missing = result.missingTool {
                route.append(.install(missing))
                return false
            }
            UseCount.note(.session)
            if result.queued {
                showQueuedNote = true
            } else if let number = result.number {
                tab = 0
                route = []
                openSession = number
            }
            return true
        }
    }

    /// A question to the window on the Mac. It may take a moment when the window has to open first.
    func call<T: Decodable>(_ call: PhoneCall, as type: T.Type) async -> Result<T, PhoneProblem> {
        if isDemo { return Self.demoAnswer(call, as: type) }
        guard allows(PhonePart(call: call.name)) else { return .failure(PhoneProblem(message: "Bu bölüm Enterm Pro ile açılır.")) }
        guard connection == .connected else { return .failure(PhoneProblem(message: "Bilgisayara bağlı değilsiniz.")) }
        guard let text = try? String(decoding: JSONEncoder().encode(call), as: UTF8.self) else { return .failure(PhoneProblem(message: "İstek hazırlanamadı.")) }
        var message = WireMessage(op: "appCall")
        message.text = text
        let reply = await answer(to: message)
        if let error = reply.error { return .failure(PhoneProblem(message: error)) }
        if T.self == String.self, let value = (reply.text ?? "") as? T { return .success(value) }
        if let data = reply.text?.data(using: .utf8), let value = try? JSONDecoder().decode(T.self, from: data) { return .success(value) }
        return .failure(PhoneProblem(message: "Yanıt okunamadı."))
    }

    func close(_ number: UInt32) {
        guard allows(.session) else { return }
        var message = WireMessage(op: "kill")
        message.number = number
        send(message)
    }

    /// The next piece of a session's conversation, from where the last one ended. Nil when the Mac has none.
    func chat(_ number: UInt32, from offset: Int64?) async -> (text: String, offset: Int64, reset: Bool)? {
        guard allows(.session), connection == .connected else { return nil }
        var message = WireMessage(op: "chat")
        message.number = number
        message.offset = offset
        let reply = await answer(to: message)
        // The service itself answers this one, at once. Silence means the link is dead although it looks alive.
        if reply.error == Self.noAnswer, connection == .connected { link?.restart() }
        guard reply.error == nil else { return nil }
        return (reply.text ?? "", reply.offset ?? offset ?? 0, reply.decision == "reset")
    }

    private static let noAnswer = "Bilgisayar yanıt vermedi."

    /// Sends a question and waits for its answer. It always returns: with the answer, when the link goes, or after 15 seconds.
    private func answer(to question: WireMessage) async -> WireMessage {
        var message = question
        let id = UUID().uuidString
        message.id = id
        return await withCheckedContinuation { continuation in
            pending[id] = { continuation.resume(returning: $0) }
            send(message)
            Task {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                giveUp(id, Self.noAnswer)
            }
        }
    }

    /// Answers a question the Mac did not. Each is answered once: the first to come takes it out of the list.
    private func giveUp(_ id: String, _ reason: String) {
        guard let reply = pending.removeValue(forKey: id) else { return }
        var message = WireMessage(op: "appReply")
        message.error = reason
        reply(message)
    }

    private func failPending() {
        pending.keys.forEach { giveUp($0, "Bağlantı koptu.") }
    }

    func decide(id: String, decision: String) {
        guard allowsOrOffers(.decisions) else { return }
        UseCount.note(.approvals)
        guard connection == .connected else {
            pendingDecisions.append((id, decision))
            return
        }
        var message = WireMessage(op: "decide")
        message.id = id
        message.decision = decision
        send(message)
    }

    /// The same name as on the Mac.
    func title(_ info: SessionInfo) -> String {
        SessionLabel.names(sessions)[info.number] ?? info.tool.title
    }

    /// The folder under the name. The Mac's home folder is not this phone's, so it is told by its last part.
    func folder(_ info: SessionInfo) -> String {
        URL(fileURLWithPath: info.cwd).lastPathComponent
    }

    func session(_ number: UInt32) -> SessionInfo? { sessions.first { $0.number == number } }

    // MARK: Notifications

    func askForNotifications() {
#if DEBUG
        // A test run has no finger to answer the system's question.
        if ProcessInfo.processInfo.environment["ENTERM_TEST"] != nil { return }
#endif
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
        }
    }

    func receivedToken(_ token: String) {
        pushToken = token
        if connection == .connected { sendToken(token) }
    }

    private func sendToken(_ token: String) {
        var message = WireMessage(op: "pushToken")
        message.text = token
        send(message)
    }

    func notice(from userInfo: [AnyHashable: Any]) -> PhoneNotice? {
        guard let sealed = userInfo["enc"] as? String, let peer, let plain = TunnelCrypto.openNotification(sealed, pairKey: peer.key) else { return nil }
        return try? JSONDecoder().decode(PhoneNotice.self, from: plain)
    }
}
