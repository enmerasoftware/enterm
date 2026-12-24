import AppKit
import EntermCore
import SwiftUI

// MARK: Team setup

struct TeamSetupPage: View {
    @ObservedObject private var appearance = AppearanceTick.shared
    @ObservedObject var model = AppModel.shared
    @State private var step = 1
    @State private var brief = ""
    @State private var templateKey = "software"
    @State private var members: [TeamMember] = []
    @State private var folder = ""
    var body: some View {
        PageFrame(title: "Ekibini Kur · Adım \(step) / 2", wide: step == 2) {
            if step == 1 { request } else { proposal }
        }
        .onAppear { folder = model.focusedInfo?.cwd ?? NSHomeDirectory() }
    }

    private var request: some View {
        VStack(alignment: .leading, spacing: 16) {
            T("Projeyi Bir Cümleyle Anlatın", bold: true)
            EntermField(placeholder: "> Kupon ve iade akışını düzeltip test edelim", text: $brief)
            T("Ya da Şablon Seçin", bold: true)
            Panel {
                MenuList {
                    templateRow("software", "Yazılım", "Yönetici, Geliştirici, Test, İnceleme")
                    templateRow("marketing", "Pazarlama", "Yönetici, Strateji, Metin, Sosyal Medya")
                    templateRow("company", "Tam Şirket", "Yazılım, Tasarım, İçerik, Pazarlama, Çeviri")
                    templateRow("empty", "Boş", "Yalnız Yönetici, Kalanını Siz Eklersiniz")
                }
            }
            Dim("Klasör: \(model.displayPath(folder))")
            HStack {
                Btn("Vazgeç", kind: .plain, key: "Esc") { model.page = nil }
                Btn("Kadro Öner", kind: .primary, key: "⏎") {
                    members = Team.template(templateKey)
                    step = 2
                }
                .keyboardShortcut(.defaultAction)
                Spacer()
                Dim("Onayınız Olmadan Hiçbir Ajan Başlamaz")
            }
        }
    }

    private func templateRow(_ key: String, _ title: String, _ note: String) -> some View {
        MenuRow(title: title, note: note, key: templateKey == key ? "Seçili" : "", selected: templateKey == key) { templateKey = key }
    }

    private var proposal: some View {
        VStack(alignment: .leading, spacing: 16) {
            T("Kadro Önerisi", bold: true)
            Panel {
                ForEach($members) { $member in
                    if member.id != members.first?.id { Line() }
                    HStack(spacing: 8) {
                        EntermField(placeholder: "Ad", text: $member.name).frame(width: 110)
                        EntermField(placeholder: "Rol", text: $member.role).frame(width: 130)
                        // The app's own pop-up, 30 tall like the fields and the button beside it.
                        ChoiceMenu(options: [ToolKind.claude, .codex, .antigravity].map { ($0, ToolCatalog.shared.pickerTitle($0)) }, value: $member.tool)
                            .frame(width: 140, alignment: .leading)
                        // Empty starts the member with the program's own setting. Only Claude Code takes a model from Enterm.
                        if member.tool == .claude {
                            EntermField(placeholder: "Kendi Ayarı", text: $member.model).frame(width: 100)
                        } else {
                            Dim("Kendi Ayarı").frame(width: 100, alignment: .leading)
                        }
                        ChoiceMenu(options: PermissionTemplate.allCases.map { ($0, $0.title) }, value: $member.template)
                            .frame(width: 140, alignment: .leading)
                        EntermField(placeholder: "Kaynaklar", text: $member.sources)
                        Btn("−", kind: .plain) { members.removeAll { $0.id == member.id } }
                    }
                    // 12 like the other rows of controls in a panel, such as the phone's device rows.
                    .padding(12)
                }
            }
            HStack {
                Btn("Üye Ekle +", kind: .plain) { members.append(TeamMember(name: "Üye \(members.count + 1)", role: "Yazılım")) }
                Spacer()
                Dim("Herkes \(members.first?.name ?? "yöneticiye") rapor verir. Yönetici raporları kontrol eder, kararları size getirir.")
            }
            Dim("Ekip El Kitabı: ekip/EL-KITABI.md yazılacak. Dosya sizindir, elle de düzenlersiniz. Boşta duran ajan token harcamaz.")
            HStack {
                Btn("Geri", kind: .plain) { step = 1 }
                Btn("Onayla ve Ekibi Kur", kind: .primary, key: "⏎") { TeamBuilder.build(brief: brief, folder: folder, members: members) }
            }
        }
    }
}

enum TeamBuilder {
    /// Writes the handbook, starts each member with the official program, and draws report lines.
    static func build(brief: String, folder: String, members: [TeamMember]) {
        let model = AppModel.shared
        var team = Team()
        team.name = URL(fileURLWithPath: folder).lastPathComponent
        team.folder = folder
        team.brief = brief
        team.members = members
        team.managerID = members.first?.id
        let directory = URL(fileURLWithPath: folder).appendingPathComponent("ekip", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let handbook = directory.appendingPathComponent("EL-KITABI.md")
        if !FileManager.default.fileExists(atPath: handbook.path) {
            try? team.handbook().write(to: handbook, atomically: true, encoding: .utf8)
        }
        team.save()
        model.page = nil
        startMembers(team, index: 0)
    }

    private static func startMembers(_ team: Team, index: Int) {
        guard index < team.members.count else {
            finish(team)
            return
        }
        let member = team.members[index]
        let isManager = member.id == team.managerID
        let manager = team.members.first { $0.id == team.managerID }?.name ?? "yönetici"
        let intro = isManager
            ? "Sen \(member.name), \(member.role). ekip/EL-KITABI.md dosyasını oku. Kullanıcı iş verene kadar bekle, işi ekibe is_ver aracıyla dağıt, gelen raporları kontrol et, neyi kontrol edemediğini söyle."
            : "Sen \(member.name), \(member.role). ekip/EL-KITABI.md dosyasını oku. \(manager) iş verene kadar bekle. Bitince rapor_yaz aracıyla raporla."
        var plan = SettingsStore.shared.settings.defaultPlan
        // The model shows in the member's row and goes along. The effort has no field anywhere, so it never does.
        plan.main = member.model
        let arguments = member.tool == .antigravity ? "" : NotFoundActions.shellQuote(intro)
        ToolLauncher.start(member.tool, cwd: team.folder, name: member.name, extraArguments: arguments, group: team.name, plan: plan, announcesQueue: false) { info in
            var updated = team
            updated.members[index].sessionID = info.id
            updated.save()
            var book = PermissionBook.load()
            book.cards[info.id] = member.template.card
            book.save()
            AppModel.shared.connection.send(WireMessage(op: "reloadPermissions"))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { startMembers(updated, index: index + 1) }
        }
        if PowerCenter.shared.queue.contains(where: { $0.spec.name == member.name }) {
            startMembers(team, index: index + 1)
        }
    }

    private static func finish(_ team: Team) {
        let manager = team.members.first { $0.id == team.managerID }
        for member in team.members where member.id != team.managerID {
            guard let from = manager?.sessionID, let to = member.sessionID else { continue }
            LinkStore.shared.add(SessionLink(from: from, to: to, permission: .delegate, bothWays: true))
        }
        TeamStore.shared.reload()
        AppModel.shared.hint = "✓ Ekip Kuruldu. El Kitabı: ekip/EL-KITABI.md"
        AppModel.shared.connection.send(WireMessage(op: "reloadPermissions"))
    }
}

struct ManagerPage: View {
    @ObservedObject private var appearance = AppearanceTick.shared
    @ObservedObject var store = TeamStore.shared
    @ObservedObject var model = AppModel.shared
    var body: some View {
        PageFrame(title: "Yönetici Görünümü", wide: true) {
            if let team = store.team {
                HStack {
                    T(team.name, bold: true)
                    Spacer()
                    Btn("El Kitabını Aç", kind: .plain) { model.page = .editor(team.folder + "/ekip/EL-KITABI.md") }
                }
                Panel {
                    ForEach(team.members) { member in
                        let info = model.sessions.first { $0.id == member.sessionID }
                        if member.id != team.members.first?.id { Line() }
                        Row {
                            T(member.name, bold: true).frame(width: 120, alignment: .leading)
                            Dim("\(member.role) · \(member.tool.title)").frame(width: 240, alignment: .leading)
                            Dim(member.template.title)
                            Spacer()
                            if let info { StatusBadge(status: info.status) } else { Dim("Çalışmıyor") }
                        }
                    }
                }
                T("Bekleyen Kararlar", bold: true)
                let pending = model.sessions.compactMap(\.pendingApproval)
                if pending.isEmpty { Dim("Bekleyen karar yok.") }
                ForEach(pending) { request in
                    HStack {
                        T("◆ \(request.summary)", color: Theme.palette.need).lineLimit(1)
                        Spacer()
                        Btn("Reddet") { Approvals.decide(id: request.id, decision: "deny") }
                        Btn("İzin Ver", kind: .primary) { Approvals.decide(id: request.id, decision: "allow") }
                    }
                }
                T("Raporlar", bold: true)
                if team.reports.isEmpty { Dim("Henüz rapor gelmedi.") }
                ForEach(team.reports) { report in ReportCard(report: report) }
                T("Kurallar", bold: true)
                VStack(alignment: .leading, spacing: 4) {
                    Dim("✓ Aynı dosyaya iki ajan aynı anda dokunmaz (Claude Code).")
                    Dim("✓ Alt ajanlar ekibe mesaj yazamaz (Claude Code).")
                    Dim("✓ Yetkisi olmayan iş başka ajana devredilemez.")
                    Dim("✓ Ajan mesajı onay sayılmaz. Karar düğmesine yalnız siz basarsınız.")
                    Dim("✓ Mesaj sınırına takılan rapor dosyada kalır: ekip/raporlar/")
                }
                T("Ağır İş Sırası", bold: true)
                HeavyQueueList()
            } else {
                Dim("Henüz ekip yok.")
                Btn("Ekibini Kur", kind: .primary) { model.page = .team }
            }
        }
    }
}

struct ReportCard: View {
    let report: AgentReport
    var body: some View {
        Panel {
            PanelHeader(title: "\(report.author) Raporu") { Dim("Ajan Raporu · \(report.at.formatted(date: .omitted, time: .shortened))") }
            VStack(alignment: .leading, spacing: 4) {
                line("Ne Değişti", report.changed)
                line("Ne Denendi", report.tried)
                line("Ne Denenmedi", report.notTried)
                line("Ne Bekliyor", report.waiting)
                if let file = report.file { Dim("Tamamı: \(file)") }
                Dim("Bu kart ajan mesajıdır, onay sayılmaz.")
            }
            .padding(12)
        }
    }
    private func line(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            T(title, bold: true).frame(width: 130, alignment: .leading)
            T(value)
        }
    }
}

// MARK: Board

struct BoardPage: View {
    @ObservedObject private var appearance = AppearanceTick.shared
    @ObservedObject var store = BoardStore.shared
    @ObservedObject var model = AppModel.shared
    @State private var selected: String?
    @State private var newTitle = ""
    var body: some View {
        ZStack(alignment: .trailing) {
            PageFrame(title: nil, wide: true) {
                HStack(alignment: .top) {
                    PageTitle(text: "Pano")
                    Dim("\(store.board.cards.count) Kart").padding(.top, 12)
                    Spacer()
                    EntermField(placeholder: "Yeni Kart Başlığı", text: $newTitle)
                        .frame(width: 280)
                        .onSubmit(addCard)
                    Btn("+ Kart", kind: .primary) { addCard() }
                    Btn("GitHub'dan Al", kind: .plain, icon: "arrow.down.circle") { IssueSync.pull() }
                        .help("Bu klasördeki deponun açık issue'larını kart yapar. gh programı gerekir.")
                }
                if store.board.cards.isEmpty {
                    Panel {
                        VStack(alignment: .leading, spacing: 8) {
                            T("Pano Boş", bold: true)
                            Dim("Kart yazın, üye olarak kendinizi ya da bir ajanı ekleyin. Ajan iş bitince raporla kartı Kontrolde'ye taşır, Bitti'ye yalnız siz alırsınız.")
                        }
                        .padding(12)
                    }
                }
                HStack(alignment: .top, spacing: 12) {
                    ForEach(BoardColumn.allCases) { column in
                        let cards = store.board.cards.filter { $0.column == column }.sorted { $0.priority > $1.priority }
                        VStack(alignment: .leading, spacing: 8) {
                            Rectangle().fill(Color(column.lineColor)).frame(height: 2).padding(.horizontal, -8).padding(.top, -8)
                            HStack {
                                T(column.title, color: column.lineColor, bold: true, style: .secondary)
                                Spacer()
                                T("\(cards.count)", color: Theme.palette.text3, style: .secondary)
                            }
                            .frame(height: 24)
                            // 8 + 12 = 20, the same x as the text inside the cards.
                            .padding(.horizontal, 12)
                            ForEach(cards) { card in
                                Button { selected = card.id } label: { BoardCardView(card: card, lit: selected == card.id) }
                                    .buttonStyle(.press)
                                    .onDrag { NSItemProvider(object: card.id as NSString) }
                            }
                            Spacer(minLength: 40)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)
                        .background(Color(Theme.palette.fill))
                        // Never rounder inside than outside: the cards in it are cornerCard.
                        .cornerRadius(Theme.cornerFloat)
                        .onDrop(of: [.text], isTargeted: nil) { providers in
                            providers.first?.loadObject(ofClass: NSString.self) { item, _ in
                                guard let id = item as? String else { return }
                                DispatchQueue.main.async {
                                    store.change { board in
                                        if let index = board.cards.firstIndex(where: { $0.id == id }) { board.cards[index].column = column }
                                    }
                                    BoardDispatch.cardMoved(id: id, to: column)
                                    IssueSync.cardMoved(id: id, to: column)
                                }
                            }
                            return true
                        }
                    }
                }
            }
            if let selected, store.board.cards.contains(where: { $0.id == selected }) {
                CardDrawer(cardID: selected) { self.selected = nil }
                    .frame(width: 520)
                    .background(Color(Theme.palette.panel))
                    .overlay(alignment: .leading) { Rectangle().fill(Color(Theme.palette.line2)).frame(width: 1) }
            }
        }
    }
    private func addCard() {
        guard !newTitle.isEmpty else { return }
        let card = BoardCard(title: newTitle)
        store.change { $0.cards.append(card) }
        newTitle = ""
    }
}

/// Issues become cards through the person's own `gh`. Nothing runs unless they press the button or say yes.
enum IssueSync {
    private static func shell(_ line: String, folder: String) -> (ok: Bool, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh")
        process.arguments = ["-ilc", line]
        process.currentDirectoryURL = URL(fileURLWithPath: folder)
        let pipe = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return (false, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus == 0, String(decoding: data, as: UTF8.self))
    }

    static func pull() {
        let model = AppModel.shared
        let folder = model.currentRunner.folder
        model.hint = "GitHub'a Bakılıyor"
        DispatchQueue.global(qos: .userInitiated).async {
            let result = shell("gh issue list --json number,title --limit 50", folder: folder)
            var added = 0
            let items: [[String: Any]]? = {
                guard result.ok, let start = result.output.firstIndex(of: "[") else { return nil }
                return (try? JSONSerialization.jsonObject(with: Data(result.output[start...].utf8))) as? [[String: Any]]
            }()
            DispatchQueue.main.async {
                guard let items else {
                    model.hint = "Issue Alınamadı: gh Kurulu mu, Klasör Depo mu?"
                    return
                }
                let store = BoardStore.shared
                for item in items {
                    guard let number = item["number"] as? Int, let title = item["title"] as? String,
                          !store.board.cards.contains(where: { $0.issue == number }) else { continue }
                    var card = BoardCard(title: "#\(number) \(title)")
                    card.issue = number
                    store.change { $0.cards.append(card) }
                    added += 1
                }
                model.hint = added == 0 ? "Yeni Issue Yok" : "\(added) Issue Karta Dönüştü"
            }
        }
    }

    static func cardMoved(id: String, to column: BoardColumn) {
        guard column == .done, let card = BoardStore.shared.board.cards.first(where: { $0.id == id }), let number = card.issue else { return }
        let model = AppModel.shared
        let folder = model.currentRunner.folder
        model.confirm(title: "Issue #\(number) Kapatılsın mı?", detail: card.title, action: "GitHub'da Kapat", danger: false) {
            DispatchQueue.global(qos: .userInitiated).async {
                let result = shell("gh issue close \(number)", folder: folder)
                DispatchQueue.main.async { model.hint = result.ok ? "Issue #\(number) Kapatıldı" : "Issue Kapatılamadı" }
            }
        }
    }
}

extension BoardColumn {
    /// The colour of the line over the column: what is moving is lit, what waits for the person is the accent.
    var lineColor: NSColor {
        let palette = Theme.palette
        switch self {
        case .todo: return palette.text3
        case .doing: return palette.g1
        case .review: return palette.g2
        case .decision: return palette.need
        case .done: return palette.add
        }
    }
}

struct BoardCardView: View {
    @ObservedObject private var appearance = AppearanceTick.shared
    let card: BoardCard
    /// Its drawer is open.
    var lit = false
    @ObservedObject var model = AppModel.shared
    @State private var hovering = false
    var body: some View {
        // Under the pointer or open, the edge lights like a plain button's does on hover.
        let edge = card.column == .decision ? Theme.palette.need : (lit || hovering ? Theme.palette.focus.withAlphaComponent(0.35) : Theme.palette.hair)
        Panel(border: edge) {
            VStack(alignment: .leading, spacing: 4) {
                T(card.title, bold: true).lineLimit(2)
                Dim(card.members.isEmpty ? "Üye Yok" : card.members.joined(separator: ", ")).lineLimit(1)
                if let info = model.sessions.first(where: { $0.id == card.sessionID }) {
                    T("\(info.status.symbol) \(info.status.title)", color: Theme.palette.dim)
                }
                // Only when there is something to show: an empty row would still take the spacing and pad the bottom.
                if card.due != nil || card.priority > 0 || !card.comments.isEmpty {
                    HStack {
                        if let due = card.due { Dim(due.formatted(date: .abbreviated, time: .omitted)) }
                        if card.priority > 0 { Dim("Öncelikli") }
                        if !card.comments.isEmpty { Dim("Yorum \(card.comments.count)") }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onHover { hovering = $0 }
    }
}

struct CardDrawer: View {
    @ObservedObject private var appearance = AppearanceTick.shared
    let cardID: String
    let close: () -> Void
    @ObservedObject var store = BoardStore.shared
    @ObservedObject var model = AppModel.shared
    @State private var comment = ""
    private var card: BoardCard? { store.board.cards.first { $0.id == cardID } }
    private func edit(_ change: (inout BoardCard) -> Void) {
        store.change { board in
            if let index = board.cards.firstIndex(where: { $0.id == cardID }) { change(&board.cards[index]) }
        }
    }
    var body: some View {
        ScrollView {
            if let card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        T(card.title, bold: true)
                        Spacer()
                        Btn("Kapat", kind: .plain) { close() }
                    }
                    // One label width, so the three controls start on one line.
                    HStack {
                        T("Durum").frame(width: 80, alignment: .leading)
                        ChoiceMenu(options: BoardColumn.allCases.map { ($0, $0.title) }, value: Binding(get: { card.column }, set: { value in edit { $0.column = value } }))
                    }
                    HStack {
                        T("Son Tarih").frame(width: 80, alignment: .leading)
                        DatePicker("", selection: Binding(get: { card.due ?? Date() }, set: { value in edit { $0.due = value } }), displayedComponents: .date)
                            .labelsHidden()
                        if card.due != nil { Btn("Kaldır", kind: .plain) { edit { $0.due = nil } } }
                    }
                    HStack {
                        T("Öncelik").frame(width: 80, alignment: .leading)
                        Seg(options: [(0, "Normal"), (1, "Öncelikli")], value: Binding(get: { card.priority }, set: { value in edit { $0.priority = value } }))
                    }
                    T("Üyeler", bold: true)
                    HStack {
                        ForEach(card.members, id: \.self) { name in
                            Btn("\(name) ×", kind: .plain) { edit { $0.members.removeAll { $0 == name } } }
                        }
                        if !card.members.contains("Siz") { Btn("+ Siz · Kişi", kind: .plain) { edit { $0.members.append("Siz") } } }
                    }
                    T("Ajana Ata", bold: true)
                    let agents = model.sessions.filter { $0.tool != .terminal }
                    if !agents.isEmpty {
                        Panel {
                            MenuList {
                                ForEach(agents) { info in
                                    MenuRow(title: model.title(for: info), note: info.status.title, selected: card.sessionID == info.id) { assign(info) }
                                }
                            }
                        }
                    }
                    HStack {
                        Btn("Yeni Claude Code Aç ve Ata", kind: .primary) { startNew() }
                    }
                    Dim("Kart metni işe dönüşür. Güç sınırına gelinmişse iş Sırada bekler. Kartın yetkisi yoktur, ajanın kendi yetkisiyle çalışır.")
                    if let report = card.report { ReportCard(report: report) }
                    T("Yorumlar \(card.comments.count)", bold: true)
                    ForEach(card.comments.reversed()) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Dim("\(item.author) · \(item.isAgent ? "Ajan" : "Kişi") · \(item.at.formatted(date: .omitted, time: .shortened))")
                            T(item.text)
                        }
                    }
                    HStack {
                        EntermField(placeholder: "Yorum Yazın", text: $comment)
                        Btn("Gönder") {
                            guard !comment.isEmpty else { return }
                            let text = comment
                            edit { $0.comments.append(CardComment(author: "Siz", isAgent: false, text: text)) }
                            comment = ""
                        }
                    }
                    Dim("Ajan yorumu onay sayılmaz. Karar düğmesine yalnız siz basarsınız.")
                    EntermField(placeholder: "Kart Metni: Ajana Verilecek Ayrıntı", text: Binding(get: { card.details }, set: { value in edit { $0.details = value } }))
                    Btn("Kartı Sil", kind: .danger) {
                        store.change { $0.cards.removeAll { $0.id == cardID } }
                        close()
                    }
                }
                .padding(16)
            }
        }
    }
    private func assign(_ info: SessionInfo) {
        guard let card else { return }
        let name = AppModel.shared.title(for: info)
        edit {
            $0.sessionID = info.id
            if !$0.members.contains(name) { $0.members.append(name) }
            $0.column = .doing
        }
        let text = "Pano Kartı: \(card.title). \(card.details) Bitince rapor_yaz aracıyla raporla.\r"
        model.connection.sendInput(number: info.number, bytes: Data(text.utf8))
    }
    private func startNew() {
        guard let card else { return }
        let prompt = "Pano Kartı: \(card.title). \(card.details) Bitince rapor_yaz aracıyla raporla."
        let title = card.title
        model.page = nil
        ToolLauncher.start(.claude, name: String(title.prefix(24)), extraArguments: NotFoundActions.shellQuote(prompt)) { info in
            BoardStore.shared.change { board in
                if let index = board.cards.firstIndex(where: { $0.id == cardID }) {
                    board.cards[index].sessionID = info.id
                    board.cards[index].members.append(info.name.isEmpty ? "Claude Code" : info.name)
                    board.cards[index].column = .doing
                }
            }
        }
    }
}

/// A card dropped on "Sürüyor" starts work: its agent gets the text, an unassigned card asks who.
enum BoardDispatch {
    static func cardMoved(id: String, to column: BoardColumn) {
        guard column == .doing, let card = BoardStore.shared.board.cards.first(where: { $0.id == id }) else { return }
        let model = AppModel.shared
        guard let session = model.sessions.first(where: { $0.id == card.sessionID }), session.tool != .terminal else {
            model.hint = "Kartı Bir Ajana Atayın: Karta Tıklayın"
            return
        }
        let text = "Pano Kartı: \(card.title). \(card.details) Bitince rapor_yaz aracıyla raporla.\r"
        model.connection.sendInput(number: session.number, bytes: Data(text.utf8))
    }
}
