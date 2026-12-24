import EntermCore
import SwiftUI

// The phone's shell: one page that shows what waits and what runs, and one line to start work from.

/// A round control. Everything at the top of a screen is one of these.
struct CircleControl: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundColor(Palette.text1)
                .frame(width: Height.round, height: Height.round)
                .background(Palette.surface1)
                .clipShape(Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L(label))
    }
}

/// The top of the two screens beside the home screen, the canvas and the settings.
struct ShellTitle: View {
    @EnvironmentObject var model: PhoneModel
    let text: String
    var body: some View {
        TopBar(title: text) {
            CircleControl(symbol: Icon.back, label: "Oturumlar") { model.tab = 0 }
        } under: {} trailing: {}
    }
}

/// A soft pulse of light around what is alive. Still when the person asked for less motion.
struct Pulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let color: Color
    var radius: CGFloat = 16
    @State private var high = false
    func body(content: Content) -> some View {
        content
            .shadow(color: color.opacity(reduce ? 0.4 : (high ? 0.75 : 0.25)), radius: reduce ? radius / 2 : (high ? radius : radius / 3))
            .onAppear {
                guard !reduce else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { high = true }
            }
    }
}

extension View {
    func pulse(_ color: Color, radius: CGFloat = 16) -> some View { modifier(Pulse(color: color, radius: radius)) }
}

/// What the next session will be. The sheet sets it, the line on the home screen uses it.
@MainActor final class StartDraft: ObservableObject {
    static let shared = StartDraft()
    /// What to do. It stays until the Mac has taken it, also when another screen opens in between.
    @Published var text = ""
    /// On its way to the Mac, or waiting for the person to confirm.
    @Published var starting = false
    @Published var tool = ToolKind.claude
    @Published var folder = ""
    @Published var account = ""
    @Published var template = PermissionTemplate.development
    @Published var modelName = ""
    @Published var effort = ""
    /// Only Claude Code takes a model and an effort from Enterm. The others start with their own settings.
    var takesModel: Bool { tool == .claude }
}

// MARK: Home

/// Everything open, what waits first. Decisions are taken here, without going anywhere.
struct HomeScreen: View {
    @EnvironmentObject var model: PhoneModel
    @ObservedObject private var draft = StartDraft.shared
    @State private var adding = false
    @FocusState private var typing: Bool

    private var connected: Bool { model.connection == .connected }
    /// What needs the person is above as a card; here is the rest, what works first.
    private var sessions: [SessionInfo] {
        let rest = model.sessions.filter { $0.pendingApproval == nil && $0.status != .limitReached }
        return rest.filter { $0.status == .running } + rest.filter { $0.status != .running }
    }
    private var isEmpty: Bool { model.sessions.isEmpty && model.attention.queue.isEmpty && model.attention.count == 0 && connected }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.page) {
                OfflineCard()
                waiting
                if !sessions.isEmpty {
                    NavGroup { ForEach(sessions) { SessionRow(info: $0) } }
                }
                queued
                if connected, !isEmpty { UseCountCard() }
            }
            .page()
        }
        .scrollDismissesKeyboard(.interactively)
        .overlay { if isEmpty { welcome } }
        .pinned(.top) { header }
        .pinned(.bottom) {
            VStack(spacing: Space.none) {
                problems
                if model.allows(.start) { composer } else { ProBar() }
            }
            .padding(.vertical, Space.s)
        }
        .background(Palette.bg.ignoresSafeArea())
#if DEBUG
        .onAppear { if ProcessInfo.processInfo.environment["ENTERM_DEMO_SCREEN"] == "start" { adding = true } }
#endif
        .sheet(isPresented: $adding) {
            StartSheet(start: send).environmentObject(model).presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            VStack(alignment: .leading, spacing: Space.none) {
                HStack(spacing: Space.s) {
                    Circle().fill(connected ? Palette.add : Palette.limit).frame(width: 8, height: 8)
                    Txt(model.peer?.name ?? "Bilgisayar", color: Palette.text2, style: .subheadline, weight: .medium).lineLimit(1)
                }
                Txt("Oturumlar", style: .largeTitle, weight: .bold).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: Space.s)
            CircleControl(symbol: Icon.canvas, label: "Tuval") { model.tab = 1 }
            CircleControl(symbol: Icon.races, label: "Yarışlar") { model.route.append(.races) }
            CircleControl(symbol: Icon.settings, label: "Ayarlar") { model.tab = 3 }
        }
        .padding(.horizontal, Space.page)
        .padding(.top, Space.s)
        .padding(.bottom, Space.m)
    }

    /// What cannot go on without the person.
    @ViewBuilder private var waiting: some View {
        ForEach(model.waitingApprovals) { info in
            if let approval = info.pendingApproval { ApprovalCard(info: info, approval: approval) }
        }
        ForEach(model.sessions.filter { $0.status == .limitReached }) { info in
            Card {
                HStack(spacing: Space.l) {
                    Tile(symbol: Icon.limit, color: Palette.limit, ground: Palette.limit.opacity(0.14))
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Txt(model.title(info), bold: true).lineLimit(1)
                        Txt("Limit doldu, iş korundu.", color: Palette.limit, style: .subheadline, weight: .medium)
                    }
                }
                ActionButton("Seçenekleri Gör") { model.route.append(.limit(info.number)) }
            }
        }
        if model.attention.count > 0 {
            NavGroup {
                if model.attention.limitReturnAccount != nil {
                    NavRow("Limit Açıldı, Dönülsün mü?", icon: Icon.done) { model.route.append(.limitOpened) }
                }
                ForEach(model.attention.resumeFailed, id: \.self) { number in
                    NavRow("\(name(number)): Konuşma Sürdürülemedi", icon: Icon.warning) { model.route.append(.resumeFailed(number)) }
                }
                ForEach(model.attention.codexLimit, id: \.self) { number in
                    NavRow("\(name(number)): Kontrol Edin", icon: Icon.warning) { model.route.append(.codexLimit(number)) }
                }
            }
        }
    }

    private func name(_ number: UInt32) -> String { model.session(number).map { model.title($0) } ?? L("Oturum") }

    /// Work that waits for room on the Mac. Its page says why, and can start it anyway.
    @ViewBuilder private var queued: some View {
        if !model.attention.queue.isEmpty {
            GroupLabel("Sırada")
            NavGroup {
                ForEach(model.attention.queue) { item in NavRow(item.name, icon: Icon.queued) { model.route.append(.queued(item.id)) } }
            }
        }
    }

    private var welcome: some View {
        VStack(spacing: Space.m) {
            Sign()
            if model.allows(.start) {
                Txt("Ne Başlatalım?", style: .title, weight: .bold)
                Txt("İşi aşağıya yazın. Bilgisayarınızda başlar, burada izlersiniz.", color: Palette.text2).multilineTextAlignment(.center)
            } else {
                Txt("Açık Oturum Yok", style: .title, weight: .bold)
                Txt("Bilgisayarınızda açtığınız oturumlar burada görünür.", color: Palette.text2).multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, Space.xxl)
    }

    @ViewBuilder private var problems: some View {
        if draft.starting, !adding {
            DimTxt("Başlatılıyor").frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading).padding(.horizontal, Space.page)
        }
        if let problem = model.startProblem {
            Button { model.startProblem = nil } label: {
                Txt(problem, color: Palette.err, style: .subheadline).frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading).padding(.horizontal, Space.page)
            }
            .buttonStyle(.plain)
        }
        if model.showQueuedNote {
            DimTxt("Sırada: Yer açılınca kendiliğinden başlar. Çalışan iş durmadı.")
                .frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading)
                .padding(.horizontal, Space.page)
        }
    }

    private var composer: some View {
        WritingLine(placeholder: "Bir iş yazın ya da konuşun", text: $draft.text, typing: $typing, sendLabel: "Başlat", canSend: canSend, send: send) {} leading: {
            Button { typing = false; adding = true } label: {
                Image(systemName: Icon.add).font(.title3).foregroundColor(Palette.text1)
                    .frame(width: Height.touch, height: Height.touch).background(Palette.fill).clipShape(Circle()).contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Yeni Oturum"))
        }
    }

    private var canSend: Bool { connected && !draft.starting && !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func send() {
        let prompt = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard connected, !draft.starting, draft.tool == .terminal || !prompt.isEmpty else { return }
        typing = false
        draft.starting = true
        let chosen = draft
        Task {
            let taken = await model.start(tool: chosen.tool, folder: chosen.folder, account: chosen.account, template: chosen.tool == .terminal ? "" : chosen.template.rawValue,
                                          model: chosen.takesModel ? chosen.modelName : "", effort: chosen.takesModel ? chosen.effort : "",
                                          prompt: chosen.tool == .terminal ? "" : prompt)
            chosen.starting = false
            // Not taken: the words stay where they were typed, with the reason next to them.
            guard taken else { return }
            if chosen.tool != .terminal { chosen.text = "" }
            adding = false
        }
    }
}

/// The app's sign with its light, on the first screens.
struct Sign: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var breathing = false
    var body: some View {
        ZStack {
            Circle().fill(Palette.need.opacity(0.18)).frame(width: 72, height: 72).blur(radius: 12).scaleEffect(breathing ? 1.14 : 0.92)
            Text(verbatim: "❯_").font(.sign).foregroundColor(Palette.need).shadow(color: Palette.need.opacity(0.7), radius: 10)
        }
        .accessibilityHidden(true)
        .onAppear {
            guard !reduce else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { breathing = true }
        }
    }
}

/// A session in a list: its name, what it did last, and how it is doing when that matters.
struct SessionRow: View {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.dynamicTypeSize) private var size
    let info: SessionInfo
    var body: some View {
        Button { if model.connection == .connected { model.tab = 0; model.openSession = info.number } } label: {
            HStack(spacing: Space.l) {
                Tile(symbol: Icon.terminal)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Txt(model.title(info), weight: .semibold).lineLimit(1)
                    Txt(info.lastActivity ?? model.folder(info), color: Palette.text2, style: .subheadline).lineLimit(1)
                    if info.status != .idle, size.isAccessibilitySize { StatusLine(info: info) }
                }
                Spacer(minLength: Space.s)
                if info.status != .idle, !size.isAccessibilitySize { StatusLine(info: info).fixedSize() }
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, minHeight: Height.row)
            .overlay(alignment: .top) { RowLine(inset: NavRow.textInset) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: Approval

/// A decision rises from below, wherever the person is.
struct ApprovalSheet: View {
    @EnvironmentObject var model: PhoneModel
    let info: SessionInfo
    let approval: ApprovalRequest
    /// How tall the content is, so the sheet rises exactly that far.
    @Binding var height: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            ApprovalTitle(name: model.title(info), large: true)
            CommandWell(text: approval.summary, lines: 6)
            DimTxt("Yetki: \(L(approval.category.title))")
            VStack(spacing: Space.m) {
                ActionButton("İzin Ver", style: .primary) {
                    Haptic.success()
                    Approval.allow(id: approval.id)
                    model.sheetApproval = nil
                }
                ActionButton("Reddet", style: .destructive) {
                    Haptic.warning()
                    model.decide(id: approval.id, decision: "deny")
                    model.sheetApproval = nil
                }
                ActionButton("Ayrıntı") {
                    model.sheetApproval = nil
                    model.route.append(.approval(approval.id))
                }
            }
        }
        .padding(Space.page)
        .padding(.top, Space.m)
        .frame(maxWidth: .infinity, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { proxy in
            Color.clear
                .onAppear { height = proxy.size.height }
                .onChange(of: proxy.size.height) { _, value in height = value }
        })
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationBackground(Palette.surface1)
    }
}

/// Who asks: the yellow mark, the session, and that it waits for an answer.
struct ApprovalTitle: View {
    let name: String
    var large = false
    var body: some View {
        HStack(spacing: Space.l) {
            Tile(symbol: Icon.needsApproval, color: Palette.need, ground: Palette.need.opacity(0.14))
            VStack(alignment: .leading, spacing: Space.xxs) {
                Txt(name, style: large ? .title2 : .headline, weight: large ? .bold : .semibold).lineLimit(1)
                Txt("İzin istiyor", color: Palette.need, style: .subheadline, weight: .medium)
            }
        }
    }
}

// MARK: Start

/// A new session: what to do, large; where and with what, as chips that already hold a good answer.
struct StartSheet: View {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var draft = StartDraft.shared
    let start: () -> Void
    @State private var accounts: [PhoneAccount] = []
    @State private var picking = false
    @FocusState private var typing: Bool

    private var ready: Bool {
        model.connection == .connected && !draft.starting && (draft.tool == .terminal || !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.page) {
                HStack {
                    Txt("Yeni Oturum", style: .title2, weight: .bold).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: Icon.close).font(.body.weight(.medium)).foregroundColor(Palette.text1)
                            .frame(width: Height.touch, height: Height.touch).background(Palette.fill).clipShape(Circle()).contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Kapat"))
                }
                if draft.tool != .terminal {
                    TextField("", text: $draft.text, prompt: Text("Ne yapılsın?").foregroundColor(Palette.text3), axis: .vertical)
                        .font(.title3)
                        .foregroundColor(Palette.text1)
                        .lineLimit(4...10)
                        .focused($typing)
                        .padding(Space.page)
                        .background(Palette.field)
                        .cornerRadius(Radius.card)
                }
                chips
                ActionButton(draft.starting ? "Başlatılıyor" : "Başlat", style: .primary, action: start).disabled(!ready)
                if let problem = model.startProblem { Txt(problem, color: Palette.err, style: .subheadline).padding(.horizontal, Space.xs) }
                Txt("Oturum bilgisayarda başlar, telefon bağlanır.", color: Palette.text2, style: .footnote).padding(.horizontal, Space.xs)
            }
            .padding(Space.page)
            .padding(.top, Space.s)
        }
        .scrollDismissesKeyboard(.interactively)
        .presentationBackground(Palette.surface1)
        .onAppear { typing = true }
        .sheet(isPresented: $picking) {
            FilePicker(start: draft.folder.isEmpty ? "~" : draft.folder, foldersOnly: true) { draft.folder = $0 }.environmentObject(model)
        }
        .task {
            if case .success(let options) = await model.call(PhoneCall("options"), as: PhoneOptions.self) { accounts = options.accounts }
        }
    }

    private var chips: some View {
        Wrap(spacing: Space.s) {
            Button { picking = true } label: { Chip(symbol: Icon.folder, text: draft.folder.isEmpty ? "Ana Klasör" : URL(fileURLWithPath: draft.folder).lastPathComponent) }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Klasör"))
            menu("Program", Icon.terminal, draft.tool.title, ToolKind.allCases.map { kind in (kind.title, { draft.tool = kind; draft.account = "" }) })
            if draft.tool != .terminal {
                menu("Yetki", Icon.approvals, draft.template.title, PermissionTemplate.allCases.map { item in (item.title, { draft.template = item }) })
            }
            if draft.takesModel {
                menu("Model", Icon.model, L("Model: \(L(title(of: draft.modelName, in: Self.models)))"), Self.models.map { item in (item.1, { draft.modelName = item.0 }) })
                menu("Efor", Icon.power, L("Efor: \(L(title(of: draft.effort, in: Self.efforts)))"), Self.efforts.map { item in (item.1, { draft.effort = item.0 }) })
            }
            if draft.tool != .terminal {
                let mine = accounts.filter { $0.tool == draft.tool }
                if mine.count > 1 {
                    menu("Hesap", Icon.account, mine.first { $0.id == draft.account }?.name ?? mine[0].name, mine.map { item in (item.name, { draft.account = item.id }) })
                }
            }
        }
    }

    private func menu(_ label: String, _ symbol: String, _ value: String, _ options: [(String, () -> Void)]) -> some View {
        Menu {
            ForEach(options.indices, id: \.self) { index in Button(L(options[index].0), action: options[index].1) }
        } label: { Chip(symbol: symbol, text: value) }
            .accessibilityLabel(L(label))
            .accessibilityValue(L(value))
    }

    private static let models = [("", "Otomatik"), ("haiku", "Haiku"), ("sonnet", "Sonnet"), ("opus", "Opus"), ("fable", "Fable")]
    private static let efforts = [("", "Otomatik"), ("medium", "Orta"), ("high", "Yüksek")]
    private func title(of value: String, in list: [(String, String)]) -> String { list.first { $0.0 == value }?.1 ?? "Otomatik" }
}

/// One choice with its answer in it.
struct Chip: View {
    let symbol: String
    let text: String
    var body: some View {
        HStack(spacing: Space.s) {
            Image(systemName: symbol).font(.subheadline).foregroundColor(Palette.text2)
            Txt(text, style: .subheadline, weight: .medium).lineLimit(1)
        }
        .padding(.horizontal, Space.l)
        .frame(minHeight: Height.touch)
        .background(Palette.fill)
        .clipShape(Capsule())
        .contentShape(Capsule())
    }
}

/// Lays its views out one after another and goes on in a new line when one is full.
struct Wrap: Layout {
    let spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let spots = places(width, subviews)
        return CGSize(width: proposal.width ?? spots.map(\.maxX).max() ?? 0, height: spots.map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, places(bounds.width, subviews)) {
            view.place(at: CGPoint(x: bounds.minX + spot.minX, y: bounds.minY + spot.minY), proposal: ProposedViewSize(spot.size))
        }
    }
    private func places(_ width: CGFloat, _ subviews: Subviews) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        return subviews.map { view in
            var size = view.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0, x + size.width > width {
                x = 0
                y += line + spacing
                line = 0
            }
            defer {
                x += size.width + spacing
                line = max(line, size.height)
            }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}

// MARK: Usage

struct UsageScreen: View {
    var body: some View {
        Page(RouteHeader(back: "Geri", trailing: "Kullanım")) {
            Loaded(call: PhoneCall("options"), type: PhoneOptions.self) { options, _ in
                let known = options.accounts.filter { $0.limit?.fiveHour != nil || $0.limit?.sevenDay != nil }
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        if !known.isEmpty { Txt(Self.sentence(known)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, Space.xs) }
                        ForEach(known) { account in
                            GroupLabel(account.isAPIKey ? "\(account.tool.title) · \(account.name)" : account.tool.title)
                            if let window = account.limit?.fiveHour { card("5 Saatlik", window) }
                            if let window = account.limit?.sevenDay { card("Haftalık", window) }
                        }
                    }
                    .page()
                }
                .overlay {
                    if known.isEmpty { EmptyPage("Henüz Bilinmiyor", note: "Limit bilgisi ilk yanıttan sonra görünür.", symbol: Icon.usage) }
                }
            }
        }
    }

    private func card(_ title: String, _ window: LimitWindow) -> some View {
        Card {
            HStack(spacing: Space.s) {
                Txt(title)
                Spacer(minLength: Space.s)
                DimTxt("\(Loc.percent(Int(window.usedPercent))) Dolu")
            }
            Bar(percent: window.usedPercent)
            if let date = window.resetsAt { Txt("Yenilenme: \(date.turkish(date: .abbreviated))", color: Palette.text2, style: .footnote) }
        }
    }

    /// Whether the week lasts at the pace so far, in one sentence.
    static func sentence(_ accounts: [PhoneAccount], now: Date = Date()) -> String {
        let weeks = accounts.compactMap { $0.limit?.sevenDay }
        guard let busiest = weeks.max(by: { $0.usedPercent < $1.usedPercent }) else { return "Limit bilgisi ilk yanıttan sonra görünür." }
        guard let reset = busiest.resetsAt, reset > now else { return "Haftalık kullanım \(Loc.percent(Int(busiest.usedPercent)))." }
        let week: TimeInterval = 7 * 86400
        let elapsed = max(week - reset.timeIntervalSince(now), 3600)
        let projected = busiest.usedPercent * week / elapsed
        let day = reset.formatted(Date.FormatStyle(locale: Loc.locale).weekday(.wide))
        return projected < 100 ? "Yolunda. Bu hızla \(day) yenilenmesine kadar limitiniz yetecek." : "Bu hızla limit \(day) yenilenmesinden önce dolabilir."
    }
}

struct Bar: View {
    let percent: Double
    @State private var shown = false
    var body: some View {
        let color = percent >= 90 ? Palette.err : (percent >= 70 ? Palette.limit : Palette.add)
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.fillSelected)
                Capsule().fill(color).frame(width: geometry.size.width * (shown ? min(max(percent, 0), 100) / 100 : 0)).shadow(color: color, radius: 5)
            }
        }
        .frame(height: 8)
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.85)) { shown = true } }
    }
}
