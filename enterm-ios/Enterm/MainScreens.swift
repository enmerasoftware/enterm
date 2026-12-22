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

/// One place to start from. Everything else is in the drawer; decisions rise from below.
struct MainTabs: View {
    @EnvironmentObject var model: PhoneModel
    @GestureState private var dragged: CGFloat = 0
    @State private var sheetHeight: CGFloat = 320
    private let drawerWidth: CGFloat = 320

    var body: some View {
        ZStack(alignment: .leading) {
            VStack(spacing: Space.none) {
                if let route = model.route.last {
                    RouteScreen(route: route)
                } else if let number = model.openSession, let info = model.sessions.first(where: { $0.number == number }) {
                    SessionScreen(info: info)
                } else {
                    switch model.tab {
                    case 1: CanvasScreen()
                    case 2: ApprovalsScreen()
                    case 3: MoreScreen()
                    default: HomeScreen()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Palette.bg)
            .overlay {
                if model.drawerOpen {
                    Color.black.opacity(0.55).ignoresSafeArea().onTapGesture { model.setDrawer(false) }.transition(.opacity)
                }
            }
            if model.drawerOpen {
                SessionDrawer()
                    .frame(width: drawerWidth)
                    .offset(x: min(0, dragged))
                    .gesture(DragGesture().updating($dragged) { value, state, _ in state = value.translation.width }
                        .onEnded { if $0.translation.width < -80 { model.setDrawer(false) } })
                    .transition(.move(edge: .leading))
                    .zIndex(1)
            }
        }
        .sheet(isPresented: Binding(get: { approvalInSheet != nil }, set: { if !$0 { model.sheetApproval = nil } })) {
            if let approvalInSheet, let approval = approvalInSheet.pendingApproval {
                ApprovalSheet(info: approvalInSheet, approval: approval, height: $sheetHeight)
                    .environmentObject(model)
                    .presentationDetents([.height(sheetHeight)])
                    .presentationDragIndicator(.visible)
            }
        }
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
            .padding(.horizontal, Space.l)
        case .sleeping(let since):
            Card {
                Txt("Bilgisayar Uyku Modunda", bold: true)
                DimTxt("Oturumlar duraklatıldı, işler kaybolmadı. Bilgisayar uyanınca kaldığı yerden sürer.")
                DimTxt("Son Görülme: \(since.turkish(date: .omitted))")
                DimTxt("Bir dahaki sefer için bilgisayarda: Ayarlar › Uyku.")
            }
            .padding(.horizontal, Space.l)
        default:
            EmptyView()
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
        VStack(spacing: Space.none) {
            // Back on the left, the session in the middle, its details on the right.
            TopBar(title: model.title(info), subtitle: model.folder(info)) {
                CircleControl(symbol: Icon.back, label: "Geri") { model.openSession = nil }
            } trailing: {
                CircleControl(symbol: Icon.info, label: "Ayrıntılar") { model.route.append(.details(info.number)) }
            }
            // How it is doing, and how to look at it: a conversation or the terminal itself.
            HStack(spacing: Space.m) {
                StatusText(info: info).fixedSize()
                if canChat {
                    Choice(options: [(true, "Sohbet"), (false, "Terminal")], value: Binding(get: { showsChat }, set: { chatChoice = $0 }))
                        .frame(maxWidth: 220)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Space.l)
            .padding(.bottom, Space.s)
            .overlay(alignment: .bottom) {
                if info.status == .running { ScanLine() } else { Rectangle().fill(Palette.hair).frame(height: 1) }
            }
            if let other = model.waitingApprovals.first(where: { $0.number != info.number }) {
                Button { model.openSession = nil; model.tab = 2 } label: {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Image(systemName: Icon.needsApproval).font(.caption2).foregroundColor(Palette.need)
                        Txt("\(model.title(other)) onay istiyor", color: Palette.need, style: .subheadline, weight: .medium)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: Space.none)
                        Image(systemName: Icon.next).font(.caption.weight(.semibold)).foregroundColor(Palette.need)
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, Space.s)
                    .frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if let approval = info.pendingApproval {
                ApprovalCard(info: info, approval: approval, showsName: false).padding(Space.s)
            }
            if info.status == .limitReached {
                ActionButton("■ Limit Doldu: Seçenekleri Gör") { model.route.append(.limit(info.number)) }.padding(Space.s)
            }
            FoundCardView(info: info).padding(.horizontal, Space.s)
            if showsChat {
                ChatPane(info: info)
            } else {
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
        .background(Palette.bg)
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
                .foregroundColor(on ? Palette.text1 : Palette.text1)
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
        .accessibilityLabel(label)
    }
}

struct ApprovalCard: View {
    @EnvironmentObject var model: PhoneModel
    let info: SessionInfo
    let approval: ApprovalRequest
    /// On the session's own screen the title above already says it.
    var showsName = true

    var body: some View {
        Card {
            HStack {
                if showsName {
                    Txt(model.title(info), bold: true).lineLimit(1)
                    Spacer(minLength: Space.s)
                }
                Txt("◆ Onay", color: Palette.need, bold: true).fixedSize()
                if !showsName { Spacer(minLength: Space.none) }
            }
            Text(verbatim: approval.summary).font(.mono).foregroundColor(Palette.text1).lineLimit(4)
            DimTxt("Yetki: \(approval.category.title)")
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
            ActionButton("Ayrıntı") { model.route.append(.approval(approval.id)) }
            if model.connection != .connected {
                DimTxt("Bağlantı dönünce gider.")
            }
        }
    }
}

/// 11.1T
struct ApprovalsScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            ConnectionBanner()
            ShellTitle(text: "Onay Kutusu")
            ScrollView {
                VStack(spacing: Space.s) {
                    ForEach(model.waitingApprovals) { info in
                        if let approval = info.pendingApproval { ApprovalCard(info: info, approval: approval) }
                    }
                    if model.attention.limitReturnAccount != nil {
                        NavRow("✓ Limit Açıldı, Dönülsün mü?") { model.route.append(.limitOpened) }
                    }
                    ForEach(model.attention.resumeFailed, id: \.self) { number in
                        NavRow("■ \(model.session(number).map { model.title($0) } ?? "Oturum"): Konuşma Sürdürülemedi") { model.route.append(.resumeFailed(number)) }
                    }
                    ForEach(model.attention.codexLimit, id: \.self) { number in
                        NavRow("■ \(model.session(number).map { model.title($0) } ?? "Oturum"): Kontrol Edin") { model.route.append(.codexLimit(number)) }
                    }
                    ForEach(model.sessions.filter { $0.status == .limitReached }) { info in
                        Card {
                            HStack {
                                Txt(model.title(info), bold: true)
                                Spacer()
                                Txt("■ Limit", color: Palette.limit, bold: true)
                            }
                            DimTxt("Limit doldu, iş korundu.")
                            ActionButton("Seçenekleri Gör") { model.route.append(.limit(info.number)) }
                        }
                    }
                    if model.waitingApprovals.isEmpty && model.attention.count == 0 && !model.sessions.contains(where: { $0.status == .limitReached }) {
                        DimTxt("Bekleyen Karar Yok.").frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, Space.l)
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
        VStack(spacing: Space.none) {
            ConnectionBanner()
            ShellTitle(text: "Tuval")
            ScrollView {
                if model.sessions.isEmpty {
                    EmptyNote(model.connection == .connected ? "Açık Oturum Yok." : "Henüz Bilgi Yok.", symbol: Icon.canvas).page()
                } else {
                    Grid(horizontalSpacing: Space.s, verticalSpacing: Space.s) {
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
            VStack(alignment: .leading, spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Txt(model.title(info), bold: true).lineLimit(1)
                    DimTxt(model.folder(info)).lineLimit(1).truncationMode(.middle)
                }
                StatusText(info: info).lineLimit(1)
                if let activity = info.lastActivity {
                    Text(verbatim: activity).font(.caption2.monospaced()).foregroundColor(Palette.text2).lineLimit(5)
                        .padding(Space.s)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .background(Palette.field)
                        .cornerRadius(Radius.control)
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
            .padding(Space.m)
            // As tall as what it shows, never shorter than a tidy row; the row's taller box sets the height.
            .frame(maxWidth: .infinity, minHeight: 140, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette.surface1)
            .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(info.pendingApproval != nil ? Palette.need : (info.status == .running ? Palette.add : Palette.hair2)))
            .cornerRadius(Radius.card)
            .pulse(info.pendingApproval != nil ? Palette.need : (info.status == .running ? Palette.add : .clear), radius: 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 13.1T
struct MoreScreen: View {
    @EnvironmentObject var model: PhoneModel
    @State private var confirming = false

    var body: some View {
        VStack(spacing: Space.none) {
            ConnectionBanner()
            ShellTitle(text: "Ayarlar")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s) {
                    // The Mac this phone belongs to, first.
                    HStack(spacing: Space.m) {
                        Image(systemName: Icon.computer)
                            .font(.title3)
                            .foregroundColor(Palette.text1)
                            .frame(width: Height.touch, height: Height.touch)
                            .background(Palette.fill)
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: Space.xxs) {
                            Txt(model.peer?.name ?? "Bilgisayar", bold: true).lineLimit(1)
                            HStack(spacing: Space.s) {
                                Circle().fill(model.connection == .connected ? Palette.add : Palette.text3).frame(width: 7, height: 7)
                                Txt(model.connection == .connected ? "Bağlı" : "Bağlı Değil", color: Palette.text2, style: .subheadline)
                                if let peer = model.peer { Txt("· \(peer.pairedAt.turkish(date: .abbreviated, time: .omitted))", color: Palette.text3, style: .subheadline) }
                            }
                        }
                        Spacer(minLength: Space.none)
                    }
                    .padding(Space.m)
                    .cardGround()
                    DimTxt("Telefon bu bilgisayara uçtan uca şifreli bağlanır. Oturumlar telefonda çalışmaz, yalnız görünür.")
                        .padding(.horizontal, Space.xs)

                    GroupLabel("Çalışma")
                    NavGroup {
                        NavRow("Ekibini Kur", icon: Icon.team) { model.route.append(.teamStart) }
                        NavRow("Yönetici: Kararlar", icon: Icon.decisions) { model.route.append(.teamDecisions) }
                        NavRow("Hesaplar", icon: Icon.account) { model.route.append(.accounts) }
                        NavRow("Model ve Maliyet", icon: Icon.usage) { model.route.append(.cost) }
                        NavRow("Güç Sınırı", icon: Icon.power) { model.route.append(.power) }
                    }

                    GroupLabel(L("Görünüm", context: "ayar"))
                    NavGroup {
                        ChoiceRow(title: "Tema", options: [("dark", "Koyu"), ("light", L("Açık", context: "tema")), ("system", "Sistem")], value: $model.theme)
                        ChoiceRow(title: "Dil", options: [("system", "Sistem"), ("tr", "Türkçe"), ("en", "English")], value: $model.language)
                    }

                    GroupLabel("Güvenlik")
                    NavGroup {
                        SwitchRow(title: "Onayda Face ID", note: "İzin vermeden önce sizi doğrular.", isOn: Binding(
                            get: { model.faceIDForApprovals },
                            set: { value in Task { await model.setFaceIDForApprovals(value) } }))
                        SwitchRow(title: "Uygulama Kilidi", note: "Açılışta ve bir dakikadan uzun aradan sonra doğrulama ister. Terminal bilgisayarda komut çalıştırır.", isOn: Binding(
                            get: { model.appLockOn },
                            set: { value in Task { await model.setAppLock(value) } }))
                    }

                    GroupLabel("Bildirimler")
                    NavGroup {
                        NavRow("Bildirimlere İzin Ver", icon: Icon.notifications) { model.askForNotifications() }
                    }

                    ActionButton("Bilgisayarı Kaldır", style: .destructive) { confirming = true }
                        .padding(.top, Space.l)
                        .confirmationDialog(L("Bu Bilgisayar Kaldırılsın mı?"), isPresented: $confirming, titleVisibility: .visible) {
                            Button(L("Kaldır"), role: .destructive) { model.unpair() }
                            Button(L("Vazgeç"), role: .cancel) {}
                        } message: {
                            Text("Tekrar kullanmak için yeniden eşleştirirsiniz. Oturumlar bilgisayarda çalışmaya devam eder.")
                        }
                }
                .padding(.horizontal, Space.l)
                .padding(.bottom, Space.xl)
            }
        }
    }
}
