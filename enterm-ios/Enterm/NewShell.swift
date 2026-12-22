import EntermCore
import SwiftUI

// The phone's shell: one place to start work, a drawer for everything open, decisions rising from below.

/// A round control. Everything floating at the top of a screen is one of these.
struct CircleControl: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundColor(Palette.text1)
                .frame(width: Height.touch, height: Height.touch)
                .background(Palette.surface1)
                .overlay(Circle().stroke(Palette.hair2))
                .clipShape(Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The title of a top-level screen, with the way to the drawer.
struct ShellTitle: View {
    @EnvironmentObject var model: PhoneModel
    let text: String
    var body: some View {
        TopBar(title: text) {
            CircleControl(symbol: Icon.menu, label: "Oturumlar") { model.setDrawer(true) }
        } trailing: {
            Color.clear
        }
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

/// The line under a working session's title: light running along it.
struct ScanLine: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var moved = false
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle().fill(Palette.hair)
                if !reduce {
                    Rectangle().fill(Palette.add)
                        .frame(width: 140)
                        .shadow(color: Palette.add, radius: 6)
                        .offset(x: moved ? geometry.size.width : -140)
                }
            }
        }
        .frame(height: 2)
        .clipped()
        .onAppear { withAnimation(.linear(duration: 1.9).repeatForever(autoreverses: false)) { moved = true } }
    }
}

/// What the next session will be. The sheet sets it, the line on the home screen uses it.
@MainActor final class StartDraft: ObservableObject {
    static let shared = StartDraft()
    @Published var tool = ToolKind.claude
    @Published var folder = ""
    @Published var account = ""
    @Published var template = PermissionTemplate.development
    @Published var modelName = ""
    @Published var effort = ""
}

// MARK: Home

struct HomeScreen: View {
    @EnvironmentObject var model: PhoneModel
    @ObservedObject private var draft = StartDraft.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var text = ""
    @State private var adding = false
    @State private var breathing = false
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: Space.s) {
            ConnectionBanner()
            // The Mac in the middle, a round control on each side: the drawer and every box at a glance.
            ZStack {
                macPill.padding(.horizontal, 64)
                HStack {
                    CircleControl(symbol: Icon.menu, label: "Oturumlar") { model.setDrawer(true) }
                    Spacer()
                    CircleControl(symbol: Icon.canvas, label: "Tuval") { model.tab = 1 }
                }
            }
            .padding(.horizontal, Space.l)
            .frame(minHeight: Height.bar)
            Spacer(minLength: Space.none)
            OfflineCard()
            if !typing { hero }
            Spacer(minLength: Space.none)
            problems
            if let waiting = model.waitingApprovals.first {
                approvalStrip(waiting)
            }
            composer
        }
        .padding(.bottom, Space.s)
        .background(Palette.bg.ignoresSafeArea())
        .sheet(isPresented: $adding) {
            AddSheet().environmentObject(model).presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }

    private var macPill: some View {
        let on = model.connection == .connected
        return Button { model.tab = 1 } label: {
            HStack(spacing: Space.s) {
                Circle().fill(on ? Palette.add : Palette.text3).frame(width: 8, height: 8).pulse(on ? Palette.add : .clear, radius: 8)
                Txt(model.peer?.name ?? "Bilgisayar", style: .subheadline, weight: .medium).lineLimit(1)
            }
            .padding(.horizontal, Space.m)
            .frame(minHeight: Height.touch)
            .background(Palette.surface1)
            .overlay(Capsule().stroke(Palette.hair2))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var hero: some View {
        VStack(spacing: Space.l) {
            ZStack {
                Circle().fill(Palette.need.opacity(0.18)).frame(width: 72, height: 72).blur(radius: 12)
                    .scaleEffect(breathing ? 1.14 : 0.92)
                Text("❯_").font(.sign).foregroundColor(Palette.need)
                    .shadow(color: Palette.need.opacity(0.7), radius: 10)
            }
            .onAppear {
                guard !reduce else { return }
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { breathing = true }
            }
            Txt("Ne Başlatalım?", style: .title, weight: .semibold)
            DimTxt(summary)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    private var summary: String {
        let running = model.sessions.filter { $0.status == .running }.count
        let waiting = model.waitingApprovals.count
        if running == 0 && waiting == 0 { return "Şu an çalışan iş yok" }
        var parts: [String] = []
        if running > 0 { parts.append(L("Çalışıyor: \(running)")) }
        if waiting > 0 { parts.append(L("Sizi Bekliyor: \(waiting)")) }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private var problems: some View {
        if let problem = model.startProblem {
            Button { model.startProblem = nil } label: {
                Txt(problem, color: Palette.err, style: .subheadline).frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading).padding(.horizontal, Space.l)
            }
            .buttonStyle(.plain)
        }
        if model.showQueuedNote {
            DimTxt("Sırada: Yer açılınca kendiliğinden başlar. Çalışan iş durmadı.")
                .frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading)
                .padding(.horizontal, Space.l)
        }
    }

    private func approvalStrip(_ info: SessionInfo) -> some View {
        Button { model.sheetApproval = info.number } label: {
            HStack(spacing: Space.s) {
                Image(systemName: Icon.needsApproval).font(.caption).foregroundColor(Palette.need)
                Txt("\(model.title(info)) izin istiyor", style: .subheadline, weight: .medium).lineLimit(1)
                Spacer(minLength: Space.none)
                Image(systemName: Icon.next).font(.caption.weight(.semibold)).foregroundColor(Palette.need)
            }
            .padding(.horizontal, Space.m)
            .frame(minHeight: Height.row)
            .background(Palette.need.opacity(0.09))
            .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(Palette.need.opacity(0.45)))
            .cornerRadius(Radius.card)
            .pulse(Palette.need, radius: 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Space.l)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if typing {
                HStack(spacing: Space.s) {
                    Button { adding = true } label: {
                        Txt("\(draft.tool.title) · \(draft.template.title)", color: Palette.text2, style: .footnote, weight: .medium)
                            .padding(.horizontal, Space.s)
                            .frame(minHeight: Height.line)
                            .background(Palette.fill)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, Space.m)
                .transition(.opacity)
            }
            HStack(alignment: .bottom, spacing: Space.s) {
                Button { adding = true } label: {
                    Image(systemName: Icon.add).font(.title3).foregroundColor(Palette.text1)
                        .frame(width: Height.touch, height: Height.touch).background(Palette.fill).clipShape(Circle()).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Oturuma Ekle")
                TextField("", text: $text, prompt: Text("Bir iş yazın ya da konuşun").foregroundColor(Palette.text3), axis: .vertical)
                    .focused($typing)
                    .lineLimit(1...5)
                    .foregroundColor(Palette.text1)
                    .padding(.vertical, Space.s)
                    .frame(minHeight: Height.touch)
                SendButton(label: "Başlat", enabled: canSend, action: send)
            }
            .padding(Space.s)
        }
        .background(Palette.surface1)
        .overlay(RoundedRectangle(cornerRadius: Radius.pill).stroke(Palette.hair2))
        .cornerRadius(Radius.pill)
        .padding(.horizontal, Space.m)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: typing)
    }

    private var canSend: Bool { model.connection == .connected && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func send() {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        text = ""
        typing = false
        let chosen = draft
        Task {
            await model.start(tool: chosen.tool, folder: chosen.folder, account: chosen.account, template: chosen.tool == .terminal ? "" : chosen.template.rawValue,
                              model: chosen.modelName, effort: chosen.effort, prompt: chosen.tool == .terminal ? "" : prompt)
        }
    }
}

// MARK: Drawer

struct SessionDrawer: View {
    @EnvironmentObject var model: PhoneModel
    private var needing: [SessionInfo] { model.sessions.filter { $0.pendingApproval != nil || $0.status == .limitReached || $0.status == .failed } }
    private var working: [SessionInfo] { model.sessions.filter { $0.status == .running && $0.pendingApproval == nil } }
    private var others: [SessionInfo] {
        let shown = Set((needing + working).map(\.number))
        return model.sessions.filter { !shown.contains($0.number) }
    }

    var body: some View {
        VStack(spacing: Space.none) {
            // Close on the left, the name in the middle, settings on the right: the same top as every screen.
            ZStack {
                Text(verbatim: "enterm").font(.system(.title3, design: .monospaced).weight(.semibold)).foregroundColor(Palette.text1)
                HStack {
                    CircleControl(symbol: Icon.close, label: "Kapat") { model.setDrawer(false) }
                    Spacer()
                    CircleControl(symbol: Icon.settings, label: "Ayarlar") { go { model.tab = 3 } }
                }
            }
            .padding(.horizontal, Space.l)
            .frame(minHeight: Height.bar)
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s) {
                    NavGroup {
                        NavRow("Tuval", icon: Icon.canvas) { go { model.tab = 1 } }
                        NavRow("Yarışlar", icon: Icon.races) { go { model.route.append(.races) } }
                        NavRow("Onay Kutusu", icon: Icon.approvals) { go { model.tab = 2 } }
                        NavRow("Kullanım", icon: Icon.usage) { go { model.route.append(.usage) } }
                    }
                    section("Sizi Bekliyor", needing)
                    section("Çalışıyor", working)
                    queued
                    section("Son Oturumlar", others)
                    if model.sessions.isEmpty, model.attention.queue.isEmpty { EmptyNote("Açık Oturum Yok.", symbol: Icon.terminal).padding(.top, Space.m) }
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.s)
                // Room for the new-session button floating over the end of the list.
                .padding(.bottom, 96)
            }
        }
        .overlay(alignment: .bottom) {
            PillButton(title: "Yeni Oturum", symbol: Icon.add, wide: true) { go { model.tab = 0; model.openSession = nil } }
            .pulse(Palette.need, radius: 12)
            .padding(.horizontal, Space.l)
            .padding(.bottom, Space.l)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }

    private func go(_ action: () -> Void) {
        model.route = []
        action()
        model.setDrawer(false)
    }

    @ViewBuilder private func section(_ title: String, _ items: [SessionInfo]) -> some View {
        if !items.isEmpty {
            GroupLabel("\(L(title)) · \(items.count)")
            NavGroup {
                ForEach(items) { row($0) }
            }
        }
    }

    /// Work that waits for room on the Mac. Its page says why, and can start it anyway.
    @ViewBuilder private var queued: some View {
        let items = model.attention.queue
        if !items.isEmpty {
            GroupLabel("\(L("Sırada")) · \(items.count)")
            NavGroup {
                ForEach(items) { item in NavRow(item.name, icon: Icon.queued) { go { model.route.append(.queued(item.id)) } } }
            }
        }
    }

    private func row(_ info: SessionInfo) -> some View {
        Button {
            guard model.connection == .connected else { return }
            go {
                model.tab = 0
                if info.pendingApproval != nil { model.sheetApproval = info.number } else { model.openSession = info.number }
            }
        } label: {
            HStack(spacing: Space.m) {
                dot(info)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Txt(model.title(info), weight: info.pendingApproval != nil ? .semibold : .regular).lineLimit(1)
                    Txt(model.folder(info), color: Palette.text3, style: .caption).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: Space.s)
                mark(info)
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: Height.row)
            .overlay(alignment: .top) { Rectangle().fill(Palette.hair).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// One dot per row in the colour of its state; only what is alive or asking glows.
    private func dot(_ info: SessionInfo) -> some View {
        let color: Color = info.pendingApproval != nil ? Palette.need
            : info.status == .limitReached ? Palette.limit
            : info.status == .failed ? Palette.err
            : info.status == .running ? Palette.add
            : Palette.text3
        let glows = info.pendingApproval != nil || info.status == .running
        return Circle().fill(color).frame(width: 8, height: 8).pulse(glows ? color : .clear, radius: 6)
    }

    @ViewBuilder private func mark(_ info: SessionInfo) -> some View {
        if info.pendingApproval != nil {
            Txt("◆ Onay", color: Palette.need, style: .subheadline, weight: .medium)
        } else if info.status == .limitReached {
            Txt("■ Limit", color: Palette.limit, style: .subheadline, weight: .medium)
        } else if info.status == .failed {
            Image(systemName: Icon.failed).font(.caption.weight(.bold)).foregroundColor(Palette.err)
        } else if info.status == .running {
            ProgressView().tint(Palette.add).controlSize(.small)
        }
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
        VStack(alignment: .leading, spacing: Space.m) {
            Txt("◆ İzin İstiyor", color: Palette.need, style: .subheadline, weight: .semibold)
            Txt("\(model.title(info)) izin bekliyor", style: .title2, weight: .semibold)
            Text(approval.summary)
                .font(.mono)
                .foregroundColor(Palette.text1)
                .lineLimit(6)
                .padding(Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.field)
                .cornerRadius(Radius.card)
            HStack {
                DimTxt("Yetki: \(approval.category.title)")
                Spacer()
                Button {
                    model.sheetApproval = nil
                    model.route.append(.approval(approval.id))
                } label: { Txt("Ayrıntı", style: .subheadline).frame(minHeight: Height.touch) }
                    .buttonStyle(.plain)
            }
            HStack(spacing: Space.s) {
                ActionButton("Reddet", style: .destructive) {
                    Haptic.warning()
                    model.decide(id: approval.id, decision: "deny")
                    model.sheetApproval = nil
                }
                ActionButton("İzin Ver", style: .primary) {
                    Haptic.success()
                    Approval.allow(id: approval.id)
                    model.sheetApproval = nil
                }
                .pulse(Palette.need)
            }
        }
        .padding(Space.l)
        .padding(.top, Space.s)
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

// MARK: Add

struct AddSheet: View {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var draft = StartDraft.shared
    @State private var accounts: [PhoneAccount] = []
    @State private var picking = false

    var body: some View {
        VStack(spacing: Space.none) {
            TopBar(title: "Oturuma Ekle") {
                CircleControl(symbol: Icon.close, label: "Kapat") { dismiss() }
            } trailing: {
                Color.clear
            }
            .padding(.top, Space.s)
            ScrollView {
                VStack(spacing: Space.m) {
                    group {
                        Button { picking = true } label: {
                            MenuRowLabel(title: "Klasör", value: draft.folder.isEmpty ? "Ana Klasör" : URL(fileURLWithPath: draft.folder).lastPathComponent, opensPage: true)
                        }.buttonStyle(.plain)
                    }
                    group {
                        MenuRow(title: "Program", value: draft.tool.title, options: ToolKind.allCases.map { kind in (kind.title, { draft.tool = kind; draft.account = "" }) })
                        if draft.tool != .terminal {
                            divider
                            MenuRow(title: "Yetki", value: draft.template.title, options: PermissionTemplate.allCases.map { item in (item.title, { draft.template = item }) })
                        }
                    }
                    if draft.tool != .terminal {
                        group {
                            MenuRow(title: "Model", value: title(of: draft.modelName, in: Self.models), options: Self.models.map { item in (item.1, { draft.modelName = item.0 }) })
                            divider
                            MenuRow(title: "Efor", value: title(of: draft.effort, in: Self.efforts), options: Self.efforts.map { item in (item.1, { draft.effort = item.0 }) })
                            let mine = accounts.filter { $0.tool == draft.tool }
                            if mine.count > 1 {
                                divider
                                MenuRow(title: "Hesap", value: mine.first { $0.id == draft.account }?.name ?? mine[0].name, options: mine.map { item in (item.name, { draft.account = item.id }) })
                            }
                        }
                    }
                    Txt("Oturum bilgisayarda başlar, telefon bağlanır.", color: Palette.text2, style: .footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Space.xs)
                }
                .page()
            }
        }
        .background(Palette.surface1.ignoresSafeArea())
        .sheet(isPresented: $picking) {
            FilePicker(start: draft.folder.isEmpty ? "~" : draft.folder, foldersOnly: true) { draft.folder = $0 }.environmentObject(model)
        }
        .task {
            if case .success(let options) = await model.call(PhoneCall("options"), as: PhoneOptions.self) { accounts = options.accounts }
        }
    }

    private static let models = [("", "Otomatik"), ("haiku", "Haiku"), ("sonnet", "Sonnet"), ("opus", "Opus")]
    private static let efforts = [("", "Otomatik"), ("medium", "Orta"), ("high", "Yüksek")]
    private func title(of value: String, in list: [(String, String)]) -> String { list.first { $0.0 == value }?.1 ?? "Otomatik" }
    private var divider: some View { Rectangle().fill(Palette.hair).frame(height: 1).padding(.leading, Space.l) }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: Space.none, content: content)
            .cardGround(Palette.raise)
    }
}

// MARK: Usage

struct UsageScreen: View {
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Geri", trailing: "Kullanım")
            Loaded(call: PhoneCall("options"), type: PhoneOptions.self) { options, _ in
                let known = options.accounts.filter { $0.limit?.fiveHour != nil || $0.limit?.sevenDay != nil }
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Txt(Self.sentence(known)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, Space.xs)
                        ForEach(known) { account in
                            GroupLabel(account.isAPIKey ? "\(account.tool.title) · \(account.name)" : account.tool.title)
                            if let window = account.limit?.fiveHour { card("5 Saatlik", window) }
                            if let window = account.limit?.sevenDay { card("Haftalık", window) }
                        }
                        if known.isEmpty { EmptyNote("Henüz Bilinmiyor. İlk Yanıttan Sonra Görünür.", symbol: Icon.usage) }
                    }
                    .page()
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
