import EntermCore
import SwiftUI

/// Whoever holds an unlocked phone would otherwise have a shell on the Mac. The gate comes before everything.
struct LockGate: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        if model.locked, model.peer != nil {
            VStack(alignment: .leading, spacing: Space.m) {
                Spacer()
                Image(systemName: Icon.locked).font(.symbol).foregroundColor(Palette.text2)
                Txt("Uygulama Kilitli", style: .title3, weight: .semibold)
                Txt("Bu telefon bilgisayarda komut çalıştırabilir. Açmak için doğrulayın.", color: Palette.text2)
                Spacer()
                ActionButton("Kilidi Aç", style: .primary) { Task { await model.unlock() } }
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Palette.surface0)
            .task { await model.unlock() }
        } else {
            RootScreen()
        }
    }
}

struct RootScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        switch model.pairing {
        case .scanning: ScanScreen()
        case .connecting: ConnectingScreen()
        case .compare(let number): CompareScreen(number: number, waiting: false)
        case .waitingOther(let number): CompareScreen(number: number, waiting: true)
        case .failed(let reason): PairingProblem(reason: reason)
        case .none:
            if model.peer == nil { WelcomeScreen() } else { MainTabs() }
        }
    }
}

/// The code is read: the camera is no longer needed, and a link from outside never asked for it.
struct ConnectingScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Spacer()
            Txt("Bilgisayara Bağlanılıyor", bold: true)
            ActionButton("Vazgeç") { model.cancelPairing() }
            Spacer()
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Palette.bg)
    }
}

/// The home screen, and what opens over it. Decisions rise from below.
struct MainTabs: View {
    @EnvironmentObject var model: PhoneModel
    @State private var sheetHeight: CGFloat = 420

    var body: some View {
        VStack(spacing: Space.none) {
            ConnectionBanner()
            if !model.allows(place) {
                ProScreen()
            } else if let route = model.route.last {
                RouteScreen(route: route)
            } else if let number = model.openSession, let info = model.sessions.first(where: { $0.number == number }) {
                SessionScreen(info: info)
            } else {
                switch model.tab {
                case 1: CanvasScreen()
                case 3: MoreScreen()
                default: HomeScreen()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .swipeBack()
        .background(Palette.bg)
        .sheet(isPresented: Binding(get: { model.proOpen || approvalInSheet != nil }, set: { if !$0 { model.sheetApproval = nil; model.proOpen = false } })) {
            if model.proOpen {
                ProScreen(sheet: true).environmentObject(model).presentationDetents([.large]).presentationDragIndicator(.visible)
            } else if let approvalInSheet, let approval = approvalInSheet.pendingApproval {
                ApprovalSheet(info: approvalInSheet, approval: approval, height: $sheetHeight)
                    .environmentObject(model)
                    .presentationDetents([.height(sheetHeight)])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    /// The part of the app that is on the screen now.
    private var place: PhonePart {
        if let route = model.route.last { return route.part }
        if model.openSession != nil { return .session }
        return model.tab == 1 ? .canvas : (model.tab == 3 ? .settings : .sessionList)
    }

    private var approvalInSheet: SessionInfo? {
        guard let number = model.sheetApproval else { return nil }
        return model.sessions.first { $0.number == number && $0.pendingApproval != nil }
    }
}

/// The state of the link, in the same words as the drawing.
struct ConnectionBanner: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        switch model.connection {
        case .connected:
            EmptyView()
        case .connecting:
            bar("○ Bağlanıyor", color: Palette.dim)
        case .unreachable:
            bar("■ Bağlantı Yok", color: Palette.limit)
        case .sleeping:
            bar("○ Bilgisayar Uyuyor", color: Palette.dim)
        }
    }
    private func bar(_ text: String, color: Color) -> some View {
        Txt(text, color: color, style: .subheadline, weight: .medium)
            .frame(maxWidth: .infinity, minHeight: Height.line, alignment: .leading)
            .padding(.horizontal, Space.l)
            .background(Palette.panel)
    }
}

/// 12.3T and 12.4T take over the list: what was last known, and what can be done now.
struct OfflineCard: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        switch model.connection {
        case .unreachable(let attempt):
            Card {
                Txt("Bilgisayara Ulaşılamıyor", bold: true)
                DimTxt("Oturumlar bilgisayarda sürüyor olabilir. Telefon internete bağlanınca kendiliğinden döner.")
                DimTxt("Deneme \(attempt)")
                ActionButton("Şimdi Dene") { model.retryNow() }
                DimTxt("Bağlantı yokken onay verilemez. Onaylar bağlantı dönünce düşer.")
            }
        case .sleeping(let since):
            Card {
                Txt("Bilgisayar Uyku Modunda", bold: true)
                DimTxt("Oturumlar duraklatıldı, işler kaybolmadı. Bilgisayar uyanınca kaldığı yerden sürer.")
                DimTxt("Son Görülme: \(since.turkish(date: .omitted))")
                DimTxt("Bir dahaki sefer için bilgisayarda: Ayarlar › Uyku.")
            }
        default:
            EmptyView()
        }
    }
}

/// How a session is doing, in its own colour, under its name or at the end of its row.
struct StatusLine: View {
    let info: SessionInfo
    var body: some View {
        HStack(spacing: Space.s) {
            Circle().fill(color).frame(width: 8, height: 8)
            Txt(info.status.title, color: color, style: .footnote, weight: .semibold).lineLimit(1)
        }
    }
    private var color: Color {
        switch info.status {
        case .running: return Palette.add
        case .needsApproval: return Palette.need
        case .limitReached: return Palette.limit
        case .failed, .notFound: return Palette.err
        default: return Palette.text2
        }
    }
}

/// One badge everywhere: neutral, and in colour only when it asks for something.
struct StatusText: View {
    let info: SessionInfo
    @ScaledMetric private var symbol: CGFloat = 9
    var body: some View {
        HStack(spacing: Space.xs) {
            Image(systemName: icon).font(.system(size: symbol, weight: .semibold)).foregroundColor(symbolColor)
            Txt(info.status.title, color: textColor, style: .footnote, weight: strong ? .semibold : .medium).lineLimit(1)
        }
        .padding(.leading, Space.s)
        .padding(.trailing, Space.s)
        .frame(minHeight: Height.badge)
        .background(ground)
        .cornerRadius(Radius.small)
    }
    private var icon: String {
        switch info.status {
        case .running: return Icon.running
        case .queued: return Icon.queued
        case .needsApproval: return Icon.needsApproval
        case .limitReached: return Icon.limit
        case .failed, .notFound: return Icon.failed
        case .exited: return Icon.done
        default: return Icon.idle
        }
    }
    private var strong: Bool { [.needsApproval, .limitReached, .failed, .notFound].contains(info.status) }
    private var accent: Color {
        switch info.status {
        case .needsApproval: return Palette.need
        case .limitReached: return Palette.limit
        default: return Palette.err
        }
    }
    private var symbolColor: Color {
        if strong { return accent }
        return info.status == .running ? Palette.add : Palette.text2
    }
    private var textColor: Color { strong ? accent : Palette.text1 }
    private var ground: Color { strong ? accent.opacity(0.16) : Palette.fill }
}

/// 0.1T and 4.1T: the session itself, with the keys a phone keyboard lacks.
struct SessionScreen: View {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.dynamicTypeSize) private var size
    let info: SessionInfo
    @State private var controlOn = false
    /// Nil until the person picks: Claude Code and Codex open as a conversation, everything else as the terminal.
    @State private var chatChoice: Bool?

    private var canChat: Bool { info.tool == .claude || info.tool == .codex }
    private var showsChat: Bool { canChat && (chatChoice ?? true) }

    var body: some View {
        let terminal = model.host(for: info.number)
        Group {
            if showsChat {
                ChatPane(info: info).pinned(.top) { top }
            } else {
                // The terminal scrolls in its own frame, on its own black.
                VStack(spacing: Space.none) {
                    top
                    TerminalSurface(terminal: terminal)
                        .onAppear {
                            model.attach(info.number)
                            // With a decision waiting or large text there is no room for the keyboard yet. A tap on the terminal opens it.
                            if info.pendingApproval == nil, !size.isAccessibilitySize { _ = terminal.view.becomeFirstResponder() }
                        }
                        .onDisappear { model.detach(info.number) }
                    keyRow(terminal)
                }
            }
        }
        .background(Palette.bg)
    }

    /// The name and the controls, and under them what the session waits for.
    private var top: some View {
        VStack(spacing: Space.none) {
            // How it is doing under its name; on the right the other way to look at it, and its details.
            TopBar(title: model.title(info)) {
                CircleControl(symbol: Icon.back, label: "Geri") { model.openSession = nil }
            } under: {
                StatusLine(info: info)
            } trailing: {
                HStack(spacing: Space.s) {
                    if canChat {
                        CircleControl(symbol: showsChat ? Icon.terminal : Icon.messages, label: showsChat ? "Terminal" : "Sohbet") { chatChoice = !showsChat }
                    }
                    CircleControl(symbol: Icon.info, label: "Ayrıntılar") { model.route.append(.details(info.number)) }
                }
            }
            if let other = model.waitingApprovals.first(where: { $0.number != info.number }) {
                Button { model.sheetApproval = other.number } label: {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Image(systemName: Icon.needsApproval).font(.caption2).foregroundColor(Palette.need)
                        Txt("\(model.title(other)) onay istiyor", color: Palette.need, style: .subheadline, weight: .medium)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: Space.none)
                        Image(systemName: Icon.next).font(.caption.weight(.semibold)).foregroundColor(Palette.need)
                    }
                    .padding(.horizontal, Space.page)
                    .padding(.vertical, Space.s)
                    .frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if let approval = info.pendingApproval {
                ApprovalCard(info: info, approval: approval).padding(.horizontal, Space.l).padding(.bottom, Space.s)
            }
            if info.status == .limitReached {
                ActionButton("■ Limit Doldu: Seçenekleri Gör") { model.route.append(.limit(info.number)) }.padding(.horizontal, Space.l).padding(.bottom, Space.s)
            }
            FoundCardView(info: info).padding(.horizontal, Space.l)
        }
    }

    private func keyRow(_ terminal: PhoneTerminal) -> some View {
        let first = HStack(spacing: Space.xs) {
            key("Esc") { terminal.press("\u{1b}") }
            key("Tab") { terminal.press("\t") }
            key("Ctrl", on: controlOn) {
                controlOn.toggle()
                terminal.view.controlModifier = controlOn
            }
        }
        let second = HStack(spacing: Space.xs) {
            key(symbol: Icon.up, label: "Yukarı") { terminal.press("\u{1b}[A") }
            key(symbol: Icon.down, label: "Aşağı") { terminal.press("\u{1b}[B") }
            key(symbol: Icon.enter, label: "Enter") { terminal.press("\r") }
        }
        return Group {
            if size.isAccessibilitySize {
                VStack(spacing: Space.xs) {
                    first
                    second
                }
            } else {
                HStack(spacing: Space.xs) {
                    first
                    second
                }
            }
        }
        .padding(Space.xs)
        .background(Palette.surface1)
        .onReceive(NotificationCenter.default.publisher(for: .terminalViewControlModifierReset)) { _ in controlOn = false }
    }

    private func key(_ title: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundColor(Palette.text1)
                .frame(maxWidth: .infinity, minHeight: Height.touch)
                .background(on ? Palette.fillSelected : Palette.fill)
                .cornerRadius(Radius.control)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func key(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundColor(Palette.text1)
                .frame(maxWidth: .infinity, minHeight: Height.touch)
                .background(Palette.fill)
                .cornerRadius(Radius.control)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L(label))
    }
}

struct ApprovalCard: View {
    @EnvironmentObject var model: PhoneModel
    let info: SessionInfo
    let approval: ApprovalRequest
    private var decides: Bool { model.allows(.decisions) }

    var body: some View {
        Card {
            HStack(spacing: Space.s) {
                ApprovalTitle(name: model.title(info))
                Spacer(minLength: Space.s)
                if decides {
                    Button { model.route.append(.approval(approval.id)) } label: {
                        Image(systemName: Icon.next).font(.body.weight(.semibold)).foregroundColor(Palette.text3)
                            .frame(width: Height.touch, height: Height.touch).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Ayrıntı"))
                }
            }
            CommandWell(text: approval.summary)
            if decides {
                ButtonPair {
                    ActionButton("Reddet", style: .destructive) {
                        Haptic.warning()
                        model.decide(id: approval.id, decision: "deny")
                    }
                } main: {
                    ActionButton("İzin Ver", style: .primary) {
                        Haptic.success()
                        Approval.allow(id: approval.id)
                    }
                }
                if model.connection != .connected {
                    DimTxt("Bağlantı dönünce gider.")
                }
            } else {
                ActionButton("Telefondan Yanıtla") { model.proOpen = true }
                DimTxt("Bilgisayarınızda da yanıtlayabilirsiniz.")
            }
        }
    }
}

/// 2.2T: every box at a glance, with the decision on the box.
struct CanvasScreen: View {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.dynamicTypeSize) private var size
    private var perRow: Int { size.isAccessibilitySize ? 1 : 2 }
    /// The sessions two by two. A grid, not a lazy grid: the two boxes of a row grow to the taller one.
    private var rows: [[SessionInfo]] {
        stride(from: 0, to: model.sessions.count, by: perRow).map { Array(model.sessions[$0..<min($0 + perRow, model.sessions.count)]) }
    }
    var body: some View {
        Page(ShellTitle(text: "Tuval")) {
            if model.sessions.isEmpty {
                EmptyPage(model.connection == .connected ? "Açık Oturum Yok" : "Henüz Bilgi Yok", symbol: Icon.canvas)
            } else {
                ScrollView {
                    Grid(horizontalSpacing: Space.m, verticalSpacing: Space.m) {
                        ForEach(rows, id: \.first?.number) { row in
                            GridRow {
                                ForEach(row) { info in box(info) }
                                // An odd last box keeps half the width, so every box is the same size.
                                if row.count < perRow { Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }
                            }
                        }
                    }
                    .page()
                }
            }
        }
    }

    private func box(_ info: SessionInfo) -> some View {
        Button { if model.connection == .connected { model.tab = 0; model.openSession = info.number } } label: {
            VStack(alignment: .leading, spacing: Space.m) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Txt(model.title(info), bold: true).lineLimit(1)
                    DimTxt(model.folder(info)).lineLimit(1).truncationMode(.middle)
                }
                StatusLine(info: info)
                if let activity = info.lastActivity {
                    Text(verbatim: activity).font(.caption2.monospaced()).foregroundColor(Palette.text2).lineLimit(5)
                        .padding(Space.m)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .background(Palette.field)
                        .cornerRadius(Radius.inner)
                }
                Spacer(minLength: Space.none)
                if let approval = info.pendingApproval {
                    // Side by side, as on every other decision; half a screen has room for short words only.
                    HStack(spacing: Space.s) {
                        ActionButton("Red", style: .destructive) {
                            Haptic.warning()
                            model.decide(id: approval.id, decision: "deny")
                        }
                        .accessibilityLabel(L("Reddet"))
                        ActionButton(L("İzin", context: "onay"), style: .primary) {
                            Haptic.success()
                            Approval.allow(id: approval.id)
                        }
                        .accessibilityLabel(L("İzin Ver"))
                    }
                }
            }
            .padding(Space.l)
            // As tall as what it shows, never shorter than a tidy row; the row's taller box sets the height.
            .frame(maxWidth: .infinity, minHeight: 140, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette.surface1)
            .cornerRadius(Radius.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 13.1T
struct MoreScreen: View {
    @EnvironmentObject var model: PhoneModel
    @State private var confirming = false
    private static var themes: [(String, String)] { [("dark", L("Koyu")), ("light", L("Açık", context: "tema")), ("system", L("Sistem"))] }
    private static var languages: [(String, String)] { [("system", L("Sistem")), ("tr", "Türkçe"), ("en", "English")] }
    private static func name(_ value: String, in list: [(String, String)]) -> String { list.first { $0.0 == value }?.1 ?? list[0].1 }

    var body: some View {
        Page(ShellTitle(text: "Ayarlar")) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    // The Mac this phone belongs to, first.
                    Card {
                        HStack(spacing: Space.l) {
                            Tile(symbol: Icon.computer)
                            VStack(alignment: .leading, spacing: Space.xxs) {
                                Txt(model.peer?.name ?? "Bilgisayar", bold: true).lineLimit(1)
                                HStack(spacing: Space.s) {
                                    Circle().fill(model.connection == .connected ? Palette.add : Palette.text3).frame(width: 8, height: 8)
                                    DimTxt(model.connection == .connected ? "Bağlı" : "Bağlı Değil")
                                }
                            }
                        }
                        DimTxt("Telefon bu bilgisayara uçtan uca şifreli bağlanır. Oturumlar telefonda çalışmaz, yalnız görünür.")
                    }

                    NavGroup {
                        NavRow("Enterm Pro", icon: Icon.pro, value: model.isPro ? L("Açık") : nil) { model.route.append(.pro) }
                    }

                    GroupLabel("Çalışma")
                    NavGroup {
                        NavRow("Kullanım", icon: Icon.usage, locked: !model.allows(.pages)) { model.route.append(.usage) }
                        NavRow("Model ve Maliyet", icon: Icon.model, locked: !model.allows(.pages)) { model.route.append(.cost) }
                        NavRow("Hesaplar", icon: Icon.account, locked: !model.allows(.pages)) { model.route.append(.accounts) }
                        NavRow("Ekip", icon: Icon.team, locked: !model.allows(.pages)) { model.route.append(.teamDecisions) }
                        NavRow("Güç Sınırı", icon: Icon.power, locked: !model.allows(.pages)) { model.route.append(.power) }
                    }

                    GroupLabel(L("Görünüm", context: "ayar"))
                    NavGroup {
                        MenuRow(title: "Tema", value: Self.name(model.theme, in: Self.themes), options: Self.themes.map { item in (item.1, { model.theme = item.0 }) }, icon: Icon.theme)
                        MenuRow(title: "Dil", value: Self.name(model.language, in: Self.languages), options: Self.languages.map { item in (item.1, { model.language = item.0 }) }, icon: Icon.language)
                    }

                    GroupLabel("Güvenlik")
                    NavGroup {
                        SwitchRow(title: "Onayda Face ID", icon: Icon.approvals, isOn: Binding(
                            get: { model.faceIDForApprovals },
                            set: { value in Task { await model.setFaceIDForApprovals(value) } }))
                        SwitchRow(title: "Uygulama Kilidi", icon: Icon.locked, isOn: Binding(
                            get: { model.appLockOn },
                            set: { value in Task { await model.setAppLock(value) } }))
                        NavRow("Bildirimlere İzin Ver", icon: Icon.notifications) { model.askForNotifications() }
                    }
                    Txt("Bu telefon bilgisayarda komut çalıştırabilir. Kilit, açılışta ve bir dakikadan uzun aradan sonra sizi doğrular.", color: Palette.text2, style: .subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Space.xs)

                    GroupLabel("Gizlilik")
                    UseCountSwitch()

                    ActionButton("Bilgisayarı Kaldır", style: .destructive) { confirming = true }
                        .padding(.top, Space.l)
                        .confirmationDialog(L("Bu Bilgisayar Kaldırılsın mı?"), isPresented: $confirming, titleVisibility: .visible) {
                            Button(L("Kaldır"), role: .destructive) { model.unpair() }
                            Button(L("Vazgeç"), role: .cancel) {}
                        } message: {
                            Text("Tekrar kullanmak için yeniden eşleştirirsiniz. Oturumlar bilgisayarda çalışmaya devam eder.")
                        }
                }
                .page()
            }
        }
    }
}
