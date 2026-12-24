import EntermCore
import SwiftUI

/// The Mac's side of the count: which page is which part, the question that is asked once, and the switch in Settings.
/// What is sent, and when, is in EntermCore/Usage.swift, which the phone uses too.
enum UseCount {
    static let shared = UsageCounter(app: "mac", version: EntermVersion.current)

    /// Once, on a free window: never over the welcome, a page or another question.
    static func askOnce() {
        let model = AppModel.shared
        guard shared.shouldAsk, model.page == nil, model.overlay == nil else { return }
#if ENTERM_TEST_DRIVER
        if ProcessInfo.processInfo.environment["ENTERM_START_TERMINAL"] != nil { return }
#endif
        model.overlay = .useCount
    }

    /// Closed without an answer (Esc, a click beside it) is a no, and it is not asked again. The model tells, not the
    /// view: a view also goes away when the window builds its layers anew. Another question in its place is no answer.
    static func closed() {
        if shared.state.allowed == nil { shared.answer(false) }
    }
}

extension Page {
    /// Pages that say something about what Enterm is used for. A race counts when it starts, the phone when it calls.
    var usage: UsageFeature? {
        switch self {
        case .timeline: return .timeline
        case .library: return .library
        case .inbox: return .approvals
        case .board: return .board
        case .team, .manager: return .team
        case .changes: return .changes
        case .files, .editor: return .files
        case .browser: return .browser
        case .designCheck: return .design
        case .remote: return .ssh
        case .cost: return .cost
        case .history: return .history
        case .scheduler: return .schedule
        case .whiteboard: return .whiteboard
        case .simulator: return .simulator
        default: return nil
        }
    }
}

/// Both answers look the same, and no key means yes: someone typing into a terminal must not agree by accident.
struct UseCountDialog: View {
    @ObservedObject private var appearance = AppearanceTick.shared
    @ObservedObject private var counter = UseCount.shared
    @ObservedObject var model = AppModel.shared
    var body: some View {
        Panel {
            PanelHeader(title: "Kullanımı Sayalım mı?")
            VStack(alignment: .leading, spacing: 16) {
                T("Enterm'i geliştirirken neyin işe yaradığını bilmek isteriz. İzin verirseniz günde en çok bir kez yalnız şu gönderilir:")
                    .fixedSize(horizontal: false, vertical: true)
                Mono(Self.sample)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(Theme.palette.fill))
                    .cornerRadius(Theme.cornerCard)
                Dim("Sürüm, açıldığı ve hangi bölümlerin kullanıldığı. Komut, dosya adı, konuşma ya da sizi tanıtan bir kimlik gönderilmez. Kararınızı Ayarlar → Hakkında bölümünden değiştirebilirsiniz.")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            DialogButtons {
                Btn("İzin Verme") { close(false) }
                Btn("İzin Ver") { close(true) }
            }
        }
        .frame(width: 520)
    }

    private static let sample = UsageReport(app: "mac", version: EntermVersion.current, used: ["library", "race"], week: true, month: false, first: false).json
        .replacingOccurrences(of: ",\"", with: ", \"")

    private func close(_ yes: Bool) {
        counter.answer(yes)
        model.overlay = nil
    }
}

struct UseCountLine: View {
    @ObservedObject private var counter = UseCount.shared
    var body: some View {
        SettingsLine(title: "Anonim Kullanım Sayımı", note: "Günde en çok bir kez sürümü ve kullanılan bölümleri gönderir. Terminal içeriği bilgisayardan çıkmaz.") {
            Seg(options: [(false, "Kapalı"), (true, "Açık")], value: Binding(get: { counter.isOn }, set: { counter.answer($0) }))
        }
    }
}
