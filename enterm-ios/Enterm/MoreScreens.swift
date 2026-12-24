import EntermCore
import SwiftUI

/// The top of every opened screen: back, the title, and the screen's own one action.
struct RouteHeader: View {
    @EnvironmentObject var model: PhoneModel
    /// Where back leads; read out by VoiceOver.
    let back: String
    var trailing: String?
    /// The step of a flow goes under its name, so the page needs no second title.
    var subtitle: String?
    /// A screen's one own action, such as adding, sits on the right.
    var action: (symbol: String, label: String, run: () -> Void)?
    var body: some View {
        TopBar(title: trailing ?? "") {
            CircleControl(symbol: Icon.back, label: back) { if !model.route.isEmpty { model.route.removeLast() } }
        } under: {
            if let subtitle { Txt(subtitle, color: Palette.text2, style: .subheadline) }
        } trailing: {
            if let action { CircleControl(symbol: action.symbol, label: action.label, action: action.run) }
        }
    }
}

private struct GroupedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var navGrouped: Bool {
        get { self[GroupedKey.self] }
        set { self[GroupedKey.self] = newValue }
    }
}

/// Rows that belong together share one group, with a line between them.
struct NavGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: Space.none, content: content)
            .environment(\.navGrouped, true)
            // Every row draws its line above itself; the first one's is pushed out of sight.
            .padding(.top, -1)
            .clipped()
            .padding(.vertical, Space.xs)
            .cardGround()
    }
}

struct NavRow: View {
    /// Where the words of a row with a symbol start.
    static let textInset: CGFloat = 76
    @Environment(\.navGrouped) private var grouped
    let title: String
    var icon: String?
    var value: String?
    let action: () -> Void
    init(_ title: String, icon: String? = nil, value: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.value = value
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.l) {
                if let icon { Tile(symbol: icon) }
                Txt(title).multilineTextAlignment(.leading)
                Spacer(minLength: Space.s)
                if let value { Txt(value, color: Palette.text2).lineLimit(1) }
                Image(systemName: Icon.next).font(.footnote.weight(.semibold)).foregroundColor(Palette.text3)
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: Height.row)
            .background(grouped ? Color.clear : Palette.surface1)
            .overlay(alignment: .top) { if grouped { RowLine(inset: icon == nil ? Space.l : Self.textInset) } }
            .cornerRadius(grouped ? 0 : Radius.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// One of several choices in a group: the title and its note on the left, a check on the chosen one.
struct PickRow: View {
    @Environment(\.navGrouped) private var grouped
    let title: String
    var note: String?
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.m) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Txt(title, weight: selected ? .semibold : nil).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.leading)
                    if let note { Txt(note, color: Palette.text2, style: .subheadline).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: Space.s)
                Image(systemName: Icon.check).font(.body.weight(.semibold)).foregroundColor(Palette.add).opacity(selected ? 1 : 0)
            }
            .padding(.horizontal, Space.page)
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity, minHeight: Height.row, alignment: .leading)
            .overlay(alignment: .top) { if grouped { RowLine() } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A name and its value on one line in a group; a long value is cut in the middle, where it matters least.
struct ValueRow: View {
    @Environment(\.navGrouped) private var grouped
    let title: String
    let value: String
    var body: some View {
        HStack(spacing: Space.m) {
            Txt(title).lineLimit(1)
            Spacer(minLength: Space.s)
            Txt(value, color: Palette.text2, style: .subheadline).lineLimit(1).truncationMode(.middle)
        }
        .padding(.horizontal, Space.page)
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, minHeight: Height.button)
        .overlay(alignment: .top) { if grouped { RowLine() } }
    }
}

/// A choice that acts at once: what it does, and a chevron saying it goes on from here.
struct ChoiceCard: View {
    let title: String
    let note: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.m) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Txt(title, bold: true).multilineTextAlignment(.leading)
                    DimTxt(note).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Space.s)
                Image(systemName: Icon.next).font(.footnote.weight(.semibold)).foregroundColor(Palette.text3)
            }
            .padding(Space.page)
            .frame(maxWidth: .infinity, minHeight: Height.row, alignment: .leading)
            .cardGround()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The main action of a page that does not scroll it away: pinned under the content.
struct BottomAction<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: Space.s, content: content)
            .padding(.horizontal, Space.page)
            .padding(.vertical, Space.m)
            .frame(maxWidth: .infinity)
            .background(Palette.bg)
    }
}

/// One selection style: neutral. Yellow is for the main action, approvals and the tab count.
struct Choice<Value: Hashable>: View {
    @Environment(\.dynamicTypeSize) private var size
    let options: [(Value, String)]
    @Binding var value: Value
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.xxs)) : AnyLayout(HStackLayout(spacing: Space.xxs))
        layout {
            ForEach(options, id: \.0) { option in
                let on = option.0 == value
                Button { value = option.0 } label: {
                    Txt(option.1, color: on ? Palette.text1 : Palette.text2, style: .subheadline, weight: on ? .medium : .regular)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Space.xs)
                        .frame(maxWidth: .infinity, minHeight: Height.round)
                        .background(on ? Palette.fillSelected : Color.clear)
                        .cornerRadius(Radius.control - Space.xxs)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(Space.xxs)
        .background(Palette.fill)
        .cornerRadius(Radius.control)
    }
}

struct InputField: View {
    let placeholder: String
    @Binding var text: String
    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundColor(Palette.text3), axis: .vertical)
            .font(.body)
            .foregroundColor(Palette.text1)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(.horizontal, Space.page)
            .padding(.vertical, Space.s)
            .frame(minHeight: Height.button)
            .background(Palette.surface2)
            .cornerRadius(Radius.control)
    }
}

/// What a command looks like before it runs: all of it, never cut.
struct CommandText: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.mono)
            .foregroundColor(Palette.terminalText)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.terminal)
            .cornerRadius(Radius.inner)
    }
}

/// Loads an answer from the Mac and says plainly when it cannot.
struct Loaded<T: Decodable, Content: View>: View {
    @EnvironmentObject var model: PhoneModel
    let call: PhoneCall
    let type: T.Type
    @ViewBuilder let content: (T, @escaping () -> Void) -> Content
    @State private var value: T?
    @State private var problem: String?
    @State private var generation = 0

    var body: some View {
        Group {
            if let value {
                content(value) { generation += 1 }
            } else if let problem {
                Card {
                    Txt(problem, color: Palette.err)
                    ActionButton("Tekrar Dene") {
                        self.problem = nil
                        generation += 1
                    }
                }
                .padding(Space.l)
            } else {
                HStack(spacing: Space.s) {
                    ProgressView().controlSize(.small)
                    DimTxt("Bilgisayardan Okunuyor")
                }
                .frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading)
                .padding(Space.l)
            }
        }
        .task(id: generation) {
            switch await model.call(call, as: type) {
            case .success(let answer):
                value = answer
                problem = nil
            case .failure(let error):
                problem = error.message
            }
        }
    }
}

/// 1.4T and 1.5T, on the session the program was asked for in.
struct FoundCardView: View {
    @EnvironmentObject var model: PhoneModel
    let info: SessionInfo
    @State private var card: PhoneFoundCard?
    @State private var dismissed = false

    private var command: String? {
        if info.status == .notFound { return info.tool.command }
        return nil
    }

    var body: some View {
        // A stack, not a group: an empty group is no view at all, and its task would never run.
        VStack(spacing: Space.none) {
            if let card, !dismissed {
                Card {
                    Txt(card.title, bold: true)
                    CommandText(text: card.command)
                    DimTxt(card.note).fixedSize(horizontal: false, vertical: true)
                    ActionButton(card.button, style: .primary) {
                        Task {
                            guard await PhoneAuth.confirm("Komutu bilgisayarda çalıştırmak için doğrulayın.") else { return }
                            model.input(info.number, Data((card.command + "\r").utf8))
                            dismissed = true
                        }
                    }
                    ActionButton("Vazgeç") { dismissed = true }
                }
            }
        }
        .task(id: "\(info.status.rawValue)-\(model.missingProgram ?? "")") {
            guard let name = command ?? (model.openSession == info.number ? model.missingProgram : nil) else { return }
            dismissed = false
            if case .success(let answer) = await model.call(PhoneCall("foundCard", number: info.number, args: ["command": name]), as: PhoneFoundCard.self) {
                card = answer
            }
            model.missingProgram = nil
        }
    }
}

struct RouteScreen: View {
    let route: PhoneRoute
    var body: some View {
        Group {
            switch route {
            case .details(let number): DetailsScreen(number: number)
            case .changes(let number): ChangesScreen(number: number)
            case .diff(let number, let path): DiffScreen(number: number, path: path)
            case .browser(let number): BrowserScreen(number: number)
            case .linkTarget(let number): LinkTargetScreen(number: number)
            case .linkPermission(let from, let to): LinkPermissionScreen(from: from, to: to)
            case .messages(let number): MessagesScreen(number: number)
            case .card(let number): PermissionCardScreen(number: number)
            case .limit(let number): LimitScreen(number: number)
            case .accounts: AccountsScreen()
            case .accountAdd: AccountAddScreen()
            case .cost: CostScreen()
            case .power: PowerScreen()
            case .races: RaceScreen()
            case .teamStart: TeamStartScreen()
            case .teamRoster: TeamRosterScreen()
            case .teamDecisions: TeamDecisionsScreen()
            case .report(let id): ReportScreen(id: id)
            case .install(let tool): InstallScreen(tool: tool)
            case .approval(let id): ApprovalDetailScreen(id: id)
            case .queued(let id): QueuedScreen(id: id)
            case .limitOpened: LimitOpenedScreen()
            case .resumeFailed(let number): ResumeFailedScreen(number: number)
            case .codexLimit(let number): CodexLimitScreen(number: number)
            case .usage: UsageScreen()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.bg)
    }
}

// MARK: Details

/// 4.2T and 4.6T: what the session runs on, and where each of its tools opens.
struct DetailsScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    @State private var closing = false
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Oturum", trailing: "Ayrıntılar")
            if let info = model.session(number) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Card {
                            HStack(spacing: Space.s) {
                                Txt(model.title(info), bold: true).lineLimit(1)
                                Spacer(minLength: Space.s)
                                StatusText(info: info).fixedSize()
                            }
                            DimTxt(info.cwd).lineLimit(1).truncationMode(.middle)
                        }
                        if info.tool != .terminal {
                            Card {
                                Txt("Model ve Akış · \(info.tool.title)", bold: true)
                                DimTxt(flow(info))
                                ForEach(info.subagents ?? []) { agent in
                                    HStack(spacing: Space.s) {
                                        Txt(agent.type ?? "Alt Ajan").lineLimit(1)
                                        Spacer(minLength: Space.s)
                                        DimTxt(agent.running ? "● Çalışıyor" : "✓ Bitti")
                                    }
                                    .frame(minHeight: Height.line)
                                }
                                if info.tool == .codex { DimTxt("Codex alt ajan bilgisi kısmen gelir.") }
                                LimitLines(limit: info.limit)
                            }
                        }
                        NavGroup {
                            NavRow("Değişiklikler", icon: Icon.changes) { model.route.append(.changes(number)) }
                            NavRow("Tarayıcı", icon: Icon.browser) { model.route.append(.browser(number)) }
                            NavRow("Bağlantı Kur", icon: Icon.link) { model.route.append(.linkTarget(number)) }
                            NavRow("Mesajlar", icon: Icon.messages) { model.route.append(.messages(number)) }
                            if info.tool != .terminal { NavRow("Yetki Kartı", icon: Icon.approvals) { model.route.append(.card(number)) } }
                        }
                        ActionButton("Oturumu Kapat", style: .destructive) { closing = true }
                            .disabled(model.connection != .connected)
                            .padding(.top, Space.s)
                            // The same question as on the Mac: one tap must not end running work.
                            .confirmationDialog(L("\(model.title(info)) Kapatılsın mı?"), isPresented: $closing, titleVisibility: .visible) {
                                Button(L("Oturumu Kapat"), role: .destructive) {
                                    model.close(number)
                                    model.route = []
                                    model.openSession = nil
                                }
                                Button(L("Vazgeç"), role: .cancel) {}
                            } message: {
                                Text("Çalışan program da kapanır. Konuşma programın kendi geçmişinde kalır.")
                            }
                    }
                    .page()
                }
            } else {
                EmptyPage("Oturum Bulunamadı", symbol: Icon.unknown)
            }
        }
    }
    private func flow(_ info: SessionInfo) -> String {
        var parts: [String] = []
        if let name = info.model { parts.append(name) }
        if let effort = info.effort { parts.append(L("Efor: \(effort)")) }
        if let tokens = info.contextTokens { parts.append("\(PhoneCost.short(tokens)) Token") }
        return parts.isEmpty ? "Henüz Bilinmiyor" : parts.joined(separator: " · ")
    }
}

struct LimitLines: View {
    @Environment(\.dynamicTypeSize) private var size
    let limit: LimitSnapshot?
    var body: some View {
        if let window = limit?.fiveHour { line("5 Saatlik", window) }
        if let window = limit?.sevenDay { line("7 Günlük", window) }
    }
    @ViewBuilder private func line(_ title: String, _ window: LimitWindow) -> some View {
        if size.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.xxs) {
                DimTxt("\(title) \(Loc.percent(Int(window.usedPercent)))")
                if let resets = window.resetsAt { DimTxt(resets.turkish()) }
            }
        } else {
            HStack {
                DimTxt("\(title) \(Loc.percent(Int(window.usedPercent)))")
                Spacer()
                if let resets = window.resetsAt { DimTxt(resets.turkish()) }
            }
        }
    }
}

// MARK: Changes

/// 4.3T: what the session changed, file by file, and a note back to it.
struct ChangesScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    @State private var note = ""
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: model.session(number).map { model.title($0) } ?? "Oturum", trailing: "Değişiklikler")
            Loaded(call: PhoneCall("changes", number: number), type: PhoneChanges.self) { changes, reload in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        if !changes.isRepository {
                            EmptyNote("Bu klasör bir git deposu değil.", symbol: Icon.folder)
                        } else {
                            HStack(spacing: Space.s) {
                                Txt("\(changes.files.count) Dosya", bold: true)
                                Spacer(minLength: Space.s)
                                DimTxt(changes.branch).lineLimit(1).truncationMode(.middle)
                            }
                            .frame(minHeight: Height.line)
                            if changes.files.isEmpty {
                                EmptyNote("Değişiklik Yok.", symbol: Icon.check)
                            } else {
                                NavGroup {
                                    ForEach(changes.files) { file in fileRow(file) }
                                }
                            }
                            ActionButton("Yenile", action: reload)
                        }
                        GroupLabel("Oturuma Not Bırak")
                        InputField(placeholder: "Not yazın", text: $note)
                        Txt("Oturuma sizin yazınız olarak gider.", color: Palette.text2, style: .subheadline).padding(.horizontal, Space.xs)
                        ActionButton("Gönder", style: .primary) {
                            if model.say(number, note.trimmingCharacters(in: .whitespacesAndNewlines)) { note = "" }
                        }
                        .disabled(model.connection != .connected || note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .page()
                }
            }
        }
    }

    /// The file's own name is the end of the path, so a long path loses its start, not its name.
    private func fileRow(_ file: PhoneChangedFile) -> some View {
        Button { model.route.append(.diff(number, file.path)) } label: {
            HStack(spacing: Space.s) {
                Txt(file.path).lineLimit(1).truncationMode(.head)
                Spacer(minLength: Space.s)
                if file.added > 0 { Txt("+\(file.added)", color: Palette.add, style: .subheadline) }
                if file.removed > 0 { Txt("-\(file.removed)", color: Palette.err, style: .subheadline) }
                Image(systemName: Icon.next).font(.footnote.weight(.semibold)).foregroundColor(Palette.text3)
            }
            .padding(.horizontal, Space.page)
            .frame(maxWidth: .infinity, minHeight: Height.button)
            .overlay(alignment: .top) { RowLine() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct DiffScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    let path: String
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Değişiklikler", trailing: URL(fileURLWithPath: path).lastPathComponent)
            Loaded(call: PhoneCall("diff", number: number, args: ["path": path]), type: String.self) { text, _ in
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    EmptyPage("Değişiklik Yok", symbol: Icon.check)
                } else {
                    // Lines are never wrapped: a diff reads by column.
                    ScrollView([.vertical, .horizontal]) {
                        VStack(alignment: .leading, spacing: Space.none) {
                            ForEach(Array(text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, line in
                                Text(verbatim: String(line))
                                    .font(.mono)
                                    .foregroundColor(color(line))
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                        }
                        .padding(.horizontal, Space.page)
                        .padding(.top, Space.s)
                        .padding(.bottom, Space.xl)
                    }
                }
            }
        }
    }
    private func color(_ line: Substring) -> Color {
        if line.hasPrefix("+") { return Palette.add }
        if line.hasPrefix("-") { return Palette.err }
        if line.hasPrefix("@@") { return Palette.dim }
        return Palette.fg
    }
}

// MARK: Browser

/// 5.1T: the picture comes from the Mac, a picture a second while this screen is open.
struct BrowserScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    @State private var state: PhoneBrowser?
    @State private var problem: String?
    @State private var address = ""
    @State private var text = ""

    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: model.session(number).map { model.title($0) } ?? "Oturum",
                        trailing: state?.agent != nil && state?.userHasControl == false ? "● Ajan Kullanıyor" : "Tarayıcı")
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    InputField(placeholder: "localhost:5173", text: $address)
                    ActionButton("Aç") {
                        Task { _ = await model.call(PhoneCall("browserOpen", args: ["address": address]), as: PhoneNothing.self) }
                    }
                    .frame(width: 72)
                }
                if let problem { Txt(problem, color: Palette.err) }
                if let failure = state?.failure { Txt(failure, color: Palette.err) }
                if let data = state?.image, let image = UIImage(data: data) {
                    GeometryReader { geometry in
                        ZoomableImage(image: image, onTap: { point in
                            guard state?.userHasControl == true else { return }
                            let x = String(Double(point.x / geometry.size.width))
                            let y = String(Double(point.y / geometry.size.height))
                            Task { _ = await model.call(PhoneCall("browserTap", args: ["x": x, "y": y]), as: PhoneNothing.self) }
                        }, onScroll: { distance in
                            guard state?.userHasControl == true else { return }
                            scroll(Double(-distance / geometry.size.height))
                        })
                    }
                    .background(Palette.surface1)
                    .cornerRadius(Radius.card)
                } else {
                    VStack(spacing: Space.s) {
                        Image(systemName: Icon.browser).font(.title2).foregroundColor(Palette.text3)
                        DimTxt(state?.isOpen == true ? "Görüntü Bekleniyor" : "Tarayıcı Kapalı. Adres Yazıp Açın.").multilineTextAlignment(.center)
                    }
                    .padding(Space.l)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cardGround()
                }
                Txt("Görüntü bilgisayardan gelir. Devralınca parmakla kaydırın. İki parmakla yakınlaştırın.", color: Palette.text2, style: .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                if let agent = state?.agent, let step = state?.lastStep, state?.userHasControl == false {
                    DimTxt("\(agent): \(step)").lineLimit(2).truncationMode(.tail)
                }
                if state?.userHasControl == true {
                    HStack(spacing: Space.s) {
                        InputField(placeholder: "Odaktaki alana yaz", text: $text)
                        ActionButton("Yaz") {
                            let value = text
                            text = ""
                            Task { _ = await model.call(PhoneCall("browserType", args: ["text": value]), as: PhoneNothing.self) }
                        }
                        .frame(width: 72)
                    }
                    ActionButton("Ajana Geri Ver") { control(false) }
                } else {
                    ActionButton("Devral", style: .primary) { control(true) }
                }
            }
            .padding(.horizontal, Space.page)
            .padding(.top, Space.s)
            .padding(.bottom, Space.m)
        }
        .task {
            // Stops by itself when the screen goes away.
            while !Task.isCancelled {
                switch await model.call(PhoneCall("browser"), as: PhoneBrowser.self) {
                case .success(let answer):
                    state = answer
                    problem = nil
                    if address.isEmpty, answer.isOpen { address = answer.address }
                case .failure(let error):
                    problem = error.message
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func control(_ on: Bool) {
        Task { _ = await model.call(PhoneCall("browserControl", args: ["on": on ? "1" : "0"]), as: PhoneNothing.self) }
    }

    private func scroll(_ amount: Double) {
        Task { _ = await model.call(PhoneCall("browserScroll", args: ["by": String(amount)]), as: PhoneNothing.self) }
    }
}

struct ZoomableImage: View {
    let image: UIImage
    let onTap: (CGPoint) -> Void
    let onScroll: (CGFloat) -> Void
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1
    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
            .scaleEffect(scale * pinch, anchor: .top)
            .gesture(MagnificationGesture().updating($pinch) { value, state, _ in state = value }.onEnded { scale = max(1, min(4, scale * $0)) })
            .simultaneousGesture(SpatialTapGesture().onEnded { onTap($0.location) })
            .simultaneousGesture(DragGesture(minimumDistance: 12).onEnded { onScroll($0.translation.height) })
            .clipped()
    }
}

// MARK: Links

/// 6.1T: no dragging on a phone. A tap on the box it should link to.
struct LinkTargetScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    private let columns = [GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s)]
    var body: some View {
        VStack(alignment: .leading, spacing: Space.none) {
            RouteHeader(back: "Vazgeç", trailing: "Bağlantı Kur", subtitle: "Adım 1 / 2")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    Txt("\(model.session(number).map { model.title($0) } ?? "") Kime Bağlansın?", bold: true).lineLimit(2)
                    DimTxt("Sürükleme yok: kutuya dokunun.")
                    if model.sessions.count < 2 {
                        EmptyNote("Bağlanacak Başka Oturum Yok.", symbol: Icon.link)
                    } else {
                        LazyVGrid(columns: columns, spacing: Space.s) {
                            ForEach(model.sessions.filter { $0.number != number }) { info in
                                Button { model.route.append(.linkPermission(number, info.number)) } label: {
                                    VStack(alignment: .leading, spacing: Space.m) {
                                        Txt(model.title(info), bold: true).lineLimit(1)
                                        StatusText(info: info).lineLimit(1)
                                    }
                                    .padding(Space.m)
                                    .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
                                    .cardGround()
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Loaded(call: PhoneCall("links"), type: [PhoneLink].self) { links, reload in
                        VStack(alignment: .leading, spacing: Space.m) {
                            if !links.isEmpty { GroupLabel("Bağlantılar") }
                            ForEach(links) { link in
                                Card {
                                    Txt("\(link.fromName) \(link.bothWays ? "↔" : "→") \(link.toName)", bold: true).lineLimit(2)
                                    DimTxt(link.permission.title)
                                    ActionButton("Bağlantıyı Sil", style: .destructive) {
                                        Task {
                                            _ = await model.call(PhoneCall("linkRemove", args: ["id": link.id]), as: PhoneNothing.self)
                                            reload()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .page()
            }
        }
    }
}

/// 6.2T
struct LinkPermissionScreen: View {
    @EnvironmentObject var model: PhoneModel
    let from: UInt32
    let to: UInt32
    @State private var permission = LinkPermission.delegate
    @State private var bothWays = false
    @State private var problem: String?
    var body: some View {
        VStack(alignment: .leading, spacing: Space.none) {
            RouteHeader(back: "Geri", trailing: "Bağlantı Kur", subtitle: "Adım 2 / 2")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    Txt("\(model.session(from).map { model.title($0) } ?? "") → \(model.session(to).map { model.title($0) } ?? "")", bold: true).lineLimit(2)
                    GroupLabel("Ne Yapabilsin?")
                    NavGroup {
                        ForEach(LinkPermission.allCases) { option in
                            PickRow(title: option.title, note: option.note, selected: permission == option) { permission = option }
                        }
                    }
                    GroupLabel("Yön")
                    Choice(options: [(false, "Tek Yön"), (true, "Çift Yön")], value: $bothWays)
                    Txt("Bağlantı yetki vermez, ajan mesajı onay sayılmaz.", color: Palette.text2, style: .subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Space.xs)
                    if let problem { Txt(problem, color: Palette.err) }
                }
                .page()
            }
            // Always in reach, however many options there are above it.
            BottomAction {
                ActionButton("Bağla", style: .primary) {
                    Task {
                        let args = ["to": String(to), "permission": permission.rawValue, "both": bothWays ? "1" : "0"]
                        switch await model.confirmedCall("Bağlantı kurmak için doğrulayın.", PhoneCall("linkAdd", number: from, args: args), as: PhoneNothing.self) {
                        case .success:
                            model.route.removeAll { if case .linkTarget = $0 { return true }; if case .linkPermission = $0 { return true }; return false }
                        case .failure(let error):
                            problem = error.message
                        }
                    }
                }
            }
        }
    }
}

/// 7.1T
struct MessagesScreen: View {
    let number: UInt32
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: model.session(number).map { model.title($0) } ?? "Oturum", trailing: "Mesajlar")
            Loaded(call: PhoneCall("messages", number: number), type: [AgentMail].self) { mails, _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        ForEach(mails) { mail in
                            Card {
                                HStack(spacing: Space.s) {
                                    Txt("\(mail.fromName) → \(mail.toName)", bold: true).lineLimit(1)
                                    Spacer(minLength: Space.s)
                                    DimTxt(mail.at.turkish(date: .omitted)).fixedSize()
                                }
                                Txt(mail.text).fixedSize(horizontal: false, vertical: true)
                                if mail.claimedApproval {
                                    Txt("✕ Onay Sayılmadı", color: Palette.err, bold: true)
                                    DimTxt("Ajan mesajı onay değildir. İstek size düştü.")
                                    if let id = model.session(number)?.pendingApproval?.id {
                                        ActionButton("Onay İsteğini Aç", style: .primary) { model.route.append(.approval(id)) }
                                    }
                                }
                            }
                        }
                    }
                    .page()
                }
                .overlay {
                    if mails.isEmpty { EmptyPage("Henüz Mesaj Yok", symbol: Icon.messages) }
                }
            }
        }
    }
}

/// 8.3T
struct PermissionCardScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    @State private var open: PermissionCategory?
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: model.session(number).map { model.title($0) } ?? "Oturum", trailing: "Yetki Kartı")
            Loaded(call: PhoneCall("card", number: number), type: PermissionCard.self) { card, reload in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        NavGroup {
                            ForEach(PermissionCategory.allCases) { category in
                                Button { open = open == category ? nil : category } label: {
                                    HStack(spacing: Space.s) {
                                        Txt(category.title).lineLimit(1)
                                        Spacer(minLength: Space.s)
                                        Txt(card.mode(category).title, color: Palette.text2, style: .subheadline).lineLimit(1)
                                        Image(systemName: Icon.open)
                                            .font(.footnote.weight(.semibold))
                                            .foregroundColor(Palette.text3)
                                            .rotationEffect(.degrees(open == category ? 180 : 0))
                                    }
                                    .padding(.horizontal, Space.page)
                                    .frame(maxWidth: .infinity, minHeight: Height.button)
                                    .overlay(alignment: .top) { RowLine() }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if open == category {
                                    Choice(options: PermissionMode.allCases.map { ($0, $0.title) }, value: Binding(
                                        get: { card.mode(category) },
                                        set: { (mode: PermissionMode) in
                                            Task { @MainActor in
                                                _ = await model.setPermission(number, category: category, from: card.mode(category), to: mode)
                                                open = nil
                                                reload()
                                            }
                                        }))
                                    .padding(.horizontal, Space.m)
                                    .padding(.bottom, Space.m)
                                }
                            }
                        }
                        Txt("Satıra dokununca üç seçenek açılır. Yetkiyi genişletmek doğrulama ister.", color: Palette.text2, style: .subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Space.xs)
                    }
                    .page()
                }
            }
        }
    }
}

/// 9.4T: the same choices as on the Mac. The account changes only by this choice.
struct LimitScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    @State private var problem: String?
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Oturum", trailing: "■ Limit Doldu")
            Loaded(call: PhoneCall("limitChoices", number: number), type: [PhoneChoice].self) { choices, reload in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        DimTxt("İş kaybolmadı, oturum bekliyor.")
                        if let problem { Txt(problem, color: Palette.err, style: .subheadline) }
                        ForEach(choices) { choice in
                            ChoiceCard(title: choice.title, note: choice.note) {
                                Task {
                                    let result = await model.confirmedCall("Hesap değişimi için doğrulayın.", PhoneCall("limitRun", number: number, args: ["index": String(choice.id), "title": choice.title]), as: PhoneNothing.self)
                                    switch result {
                                    case .success:
                                        model.route = []
                                        model.openSession = nil
                                    case .failure(let error):
                                        problem = error.message
                                        reload()
                                    }
                                }
                            }
                        }
                        Txt("Hesap Değişimi Yalnız Sizin Seçiminizle", color: Palette.text2, style: .subheadline).padding(.horizontal, Space.xs)
                    }
                    .page()
                }
            }
        }
    }
}

// MARK: Accounts and cost

/// 9.1T
struct AccountsScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            // Adding sits where every screen keeps its one action: the right-hand circle.
            RouteHeader(back: "Ayarlar", trailing: "Hesaplar", action: (Icon.add, "Hesap Ekle", { model.route.append(.accountAdd) }))
            Loaded(call: PhoneCall("accounts"), type: [PhoneAccount].self) { accounts, _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        if accounts.isEmpty { EmptyNote("Henüz Bilgi Yok.", symbol: Icon.account) }
                        ForEach(accounts) { account in
                            Card {
                                Txt(account.tool.title, bold: true)
                                DimTxt("\(account.name) · \(account.sessions) Oturum").lineLimit(1).truncationMode(.middle)
                                if account.isAPIKey {
                                    DimTxt("Abonelik Limiti Yok · Kullanıma Göre")
                                } else if account.tool == .antigravity {
                                    DimTxt("Limit Bilinmiyor")
                                } else if account.limit == nil {
                                    DimTxt("Henüz Bilinmiyor. İlk yanıttan sonra görünür.")
                                } else {
                                    LimitLines(limit: account.limit)
                                }
                            }
                        }
                        Txt("Hesap ekleme bilgisayarda sağlayıcının ekranında tamamlanır.", color: Palette.text2, style: .subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Space.xs)
                    }
                    .page()
                }
            }
        }
    }
}

struct AccountAddScreen: View {
    @EnvironmentObject var model: PhoneModel
    @State private var tool = ToolKind.claude
    @State private var name = ""
    @State private var started = false
    var body: some View {
        VStack(alignment: .leading, spacing: Space.none) {
            RouteHeader(back: "Hesaplar", trailing: "Hesap Ekle")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    GroupLabel("Program")
                    Choice(options: [(ToolKind.claude, "Claude Code"), (ToolKind.codex, "Codex")], value: $tool)
                    GroupLabel("Hesap")
                    InputField(placeholder: "Bu Hesabın Adı: İş, Kişisel", text: $name)
                    if started {
                        Card {
                            Txt("● Giriş Bekleniyor", bold: true)
                            DimTxt("Bilgisayarda yeni bir terminal açıldı. Resmi program kendi giriş ekranını gösterir, giriş orada tamamlanır.")
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, Space.s)
                    } else {
                        Txt("Giriş sağlayıcının kendi ekranında tamamlanır. Enterm abonelik şifresi görmez.", color: Palette.text2, style: .subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Space.xs)
                        ActionButton("Girişi Başlat", style: .primary) {
                            Task {
                                if case .success = await model.call(PhoneCall("accountAdd", args: ["tool": tool.rawValue, "name": name]), as: PhoneNothing.self) { started = true }
                            }
                        }
                        .padding(.top, Space.s)
                    }
                }
                .page()
            }
        }
    }
}

/// 10.2T: only numbers the programs reported. What is not reported separately says so.
struct CostScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Ayarlar", trailing: "Model ve Maliyet")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    let lines = PhoneCost.byModel(model.sessions)
                    GroupLabel("Model")
                    if lines.isEmpty {
                        EmptyNote("Çalışan Ajan Yok.", symbol: Icon.model)
                    } else {
                        NavGroup {
                            ForEach(lines) { line in ValueRow(title: line.name, value: PhoneCost.short(line.tokens)) }
                        }
                    }
                    Card {
                        HStack(spacing: Space.s) {
                            Txt("Danışman")
                            Spacer(minLength: Space.s)
                            Txt("Ayrı Sayım Yok", color: Palette.text2, style: .subheadline)
                        }
                        DimTxt("Tüketim limit yüzdesine dahildir, ayrı okunamıyor. Toplam gerçek kullanımdan düşük görünebilir.")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    let agents = model.sessions.filter { $0.tool != .terminal }
                    if !agents.isEmpty { GroupLabel("Oturumlar") }
                    ForEach(agents) { info in
                        Card {
                            HStack(spacing: Space.s) {
                                Txt(model.title(info), bold: true).lineLimit(1)
                                Spacer(minLength: Space.s)
                                DimTxt(info.contextTokens.map(PhoneCost.short) ?? "-")
                            }
                            if let name = info.model { DimTxt(name).lineLimit(1) }
                            if let cost = info.costUSD { DimTxt(String(format: "$%.2f Liste Fiyatı", cost)) }
                        }
                    }
                }
                .page()
            }
        }
    }
}

/// 13.4T
struct PowerScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Ayarlar", trailing: "Güç Sınırı")
            Loaded(call: PhoneCall("power"), type: PhonePower.self) { power, reload in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        DimTxt("Bilgisayardaki Enterm'e uygulanır.").padding(.horizontal, Space.xs)
                        NavGroup {
                            // On or off is a switch, as everywhere else in settings.
                            SwitchRow(title: "Düşük Güçlü Bilgisayar", isOn: Binding(
                                get: { power.settings.lowPower },
                                set: { value in set(["lowPower": value ? "1" : "0"], reload) }))
                            ChoiceRow(title: "Bilgisayarın Gücünün En Çok Şu Kadarını Kullan", options: [(25, "%25"), (50, "%50"), (75, "%75"), (100, "Sınırsız")], value: Binding(
                                get: { power.settings.cpuLimit },
                                set: { value in set(["cpuLimit": String(value)], reload) }))
                            ChoiceRow(title: "Aynı Anda En Çok Şu Kadar Oturum Çalışsın: \(power.effectiveSessions)", options: [(true, "Otomatik"), (false, "Elle")], value: Binding(
                                get: { power.settings.sessionsAutomatic },
                                set: { value in set(["automatic": value ? "1" : "0"], reload) }))
                        }
                        Txt("Üst hedeftir, kesin ölçüm değildir. Yeni iş sıraya girer, düz terminallere dokunulmaz.", color: Palette.text2, style: .subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Space.xs)
                        GroupLabel("Şu Anki Kullanım")
                        NavGroup {
                            ValueRow(title: "Enterm", value: power.enterm)
                            ValueRow(title: "Claude Code ve Codex", value: power.agents)
                        }
                    }
                    .page()
                }
            }
        }
    }
    private func set(_ args: [String: String], _ reload: @escaping () -> Void) {
        Task {
            _ = await model.call(PhoneCall("powerSet", args: args), as: PhonePower.self)
            reload()
        }
    }
}

/// 1.4T when the program was chosen rather than typed.
struct InstallScreen: View {
    @EnvironmentObject var model: PhoneModel
    let tool: ToolKind
    var body: some View {
        VStack(alignment: .leading, spacing: Space.none) {
            RouteHeader(back: "Vazgeç", trailing: "Kurulum")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    Txt("\(tool.title) Bilgisayarda Kurulu Değil", bold: true)
                    CommandText(text: ToolPresence.installCommand(tool) ?? "")
                    DimTxt("Siz onaylamadan çalışmaz, önce doğrulama ister. Onaylarsanız bilgisayarda yeni terminalde görünür şekilde çalışır.")
                        .fixedSize(horizontal: false, vertical: true)
                    ActionButton("Bilgisayarda Çalıştır", style: .primary) {
                        Task {
                            if await model.install(tool) { model.route = [] }
                        }
                    }
                }
                .page()
            }
        }
    }
}

// MARK: Team

/// Kept while the three steps of building a team go on.
@MainActor
final class TeamDraft: ObservableObject {
    static let shared = TeamDraft()
    @Published var brief = ""
    @Published var folder = ""
    @Published var members: [TeamMember] = []
}

/// 14.1T
struct TeamStartScreen: View {
    @EnvironmentObject var model: PhoneModel
    @ObservedObject var draft = TeamDraft.shared
    private let templates = [("software", "Yazılım", "Yönetici, Geliştirici, Test"), ("marketing", "Pazarlama", "Yönetici, Strateji, Metin"),
                             ("company", "Tam Şirket", "Yazılım, Tasarım, İçerik"), ("empty", "Boş", "Yalnız Yönetici")]
    @State private var key = "software"
    @State private var picking = false
    var body: some View {
        VStack(alignment: .leading, spacing: Space.none) {
            RouteHeader(back: "Ayarlar", trailing: "Ekibini Kur", subtitle: "Adım 1 / 3")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    GroupLabel("Projeyi Bir Cümleyle Anlatın")
                    InputField(placeholder: "Kuponlu e-ticaret sitesine iade akışı", text: $draft.brief)
                    GroupLabel("Ya da Şablon Seçin")
                    NavGroup {
                        ForEach(templates, id: \.0) { item in
                            PickRow(title: item.1, note: item.2, selected: key == item.0) { key = item.0 }
                        }
                    }
                    GroupLabel("Klasör")
                    InputField(placeholder: "~/projeler/magaza", text: $draft.folder)
                    ActionButton("Klasör Seç") { picking = true }
                    ActionButton("Kadro Öner", style: .primary) {
                        draft.members = Team.template(key)
                        model.route.append(.teamRoster)
                    }
                    .disabled(draft.folder.isEmpty)
                    .padding(.top, Space.s)
                    if draft.folder.isEmpty { Txt("Önce klasör yazın.", color: Palette.text2, style: .subheadline).padding(.horizontal, Space.xs) }
                }
                .page()
            }
        }
        .sheet(isPresented: $picking) {
            FilePicker(start: draft.folder.isEmpty ? "~" : draft.folder, foldersOnly: true) { draft.folder = $0 }.environmentObject(model)
        }
    }
}

/// 14.2T
struct TeamRosterScreen: View {
    @EnvironmentObject var model: PhoneModel
    @ObservedObject var draft = TeamDraft.shared
    @State private var open: String?
    @State private var problem: String?
    @State private var picking: String?
    var body: some View {
        VStack(alignment: .leading, spacing: Space.none) {
            RouteHeader(back: "Geri", trailing: "Kadro Önerisi", subtitle: "Adım 2 / 3")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    if draft.members.isEmpty { EmptyNote("Üye Yok", symbol: Icon.team) }
                    ForEach($draft.members) { $member in
                        // The member and, when open, its editor share one card, so it is clear what is being edited.
                        VStack(alignment: .leading, spacing: Space.m) {
                            Button { open = open == member.id ? nil : member.id } label: {
                                HStack(spacing: Space.s) {
                                    VStack(alignment: .leading, spacing: Space.xxs) {
                                        Txt("\(member.name) · \(member.role)", bold: true).lineLimit(1)
                                        DimTxt(summary(member)).lineLimit(1)
                                    }
                                    Spacer(minLength: Space.s)
                                    Image(systemName: Icon.open)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundColor(Palette.text3)
                                        .rotationEffect(.degrees(open == member.id ? 180 : 0))
                                }
                                .frame(maxWidth: .infinity, minHeight: Height.touch, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if open == member.id {
                                InputField(placeholder: "Ad", text: $member.name)
                                InputField(placeholder: "Rol", text: $member.role)
                                Choice(options: [(ToolKind.claude, "Claude"), (ToolKind.codex, "Codex")], value: $member.tool)
                                if member.tool == .claude { InputField(placeholder: "Model", text: $member.model) }
                                MenuRow(title: "Yetki", value: member.template.title, options: PermissionTemplate.allCases.map { item in (item.title, { member.template = item }) })
                                    .background(Palette.fill)
                                    .cornerRadius(Radius.control)
                                InputField(placeholder: "Kaynak Dosyalar", text: $member.sources)
                                ButtonPair {
                                    ActionButton("Üyeyi Çıkar", style: .destructive) { draft.members.removeAll { $0.id == member.id } }
                                } main: {
                                    ActionButton("Kaynak Dosya Seç") { picking = member.id }
                                }
                            }
                        }
                        .padding(Space.m)
                        .cardGround()
                    }
                    ActionButton("Üye Ekle") { draft.members.append(TeamMember(name: "Yeni Üye", role: "Geliştirici")) }
                    Txt("Satıra dokununca rol, araç, model, yetki kartı ve kaynak dosyalar açılır.", color: Palette.text2, style: .subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Space.xs)
                    Txt("Onayınız Olmadan Hiçbir Ajan Başlamaz", color: Palette.need, style: .subheadline, weight: .medium)
                        .padding(.horizontal, Space.xs)
                        .padding(.top, Space.s)
                    if let problem { Txt(problem, color: Palette.err) }
                    ActionButton("Onayla ve Ekibi Kur", style: .primary) { build() }
                }
                .page()
            }
        }
        .sheet(isPresented: Binding(get: { picking != nil }, set: { if !$0 { picking = nil } })) {
            FilePicker(start: draft.folder.isEmpty ? "~" : draft.folder, foldersOnly: false) { path in
                guard let index = draft.members.firstIndex(where: { $0.id == picking }) else { return }
                let current = draft.members[index].sources
                draft.members[index].sources = current.isEmpty ? path : current + ", " + path
            }
            .environmentObject(model)
        }
    }
    /// A member without a model of its own runs on the account's default; nothing is said about it then.
    private func summary(_ member: TeamMember) -> String {
        [member.tool.title, member.tool == .claude ? member.model : "", L("Kart: \(member.template.title)")].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func build() {
        guard let data = try? JSONEncoder().encode(draft.members) else { return }
        let args = ["brief": draft.brief, "folder": draft.folder, "members": String(decoding: data, as: UTF8.self)]
        Task {
            switch await model.confirmedCall("Ekibi başlatmak için doğrulayın.", PhoneCall("teamBuild", args: args), as: PhoneNothing.self) {
            case .success:
                model.route = [.teamDecisions]
            case .failure(let error):
                problem = error.message
            }
        }
    }
}

/// 14.6T: what waits for the person, and the reports behind it.
struct TeamDecisionsScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Ayarlar", trailing: "Kararlar", subtitle: "Adım 3 / 3")
            Loaded(call: PhoneCall("team"), type: Team.self) { team, reload in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        if !team.members.isEmpty {
                            Txt("\(team.name) Ekibi", bold: true).lineLimit(1)
                            let pending = model.waitingApprovals
                            GroupLabel("Bekleyen Kararlar \(pending.count)")
                            if pending.isEmpty { EmptyNote("Bekleyen Karar Yok.", symbol: Icon.approvals) }
                            ForEach(pending) { info in
                                if let approval = info.pendingApproval { ApprovalCard(info: info, approval: approval) }
                            }
                            ForEach(team.members) { member in
                                let info = model.sessions.first { $0.id == member.sessionID }
                                if let info, let used = info.limit?.fiveHour?.usedPercent, used >= 90 {
                                    Card {
                                        Txt("Hesap: \(member.name)", bold: true).lineLimit(1)
                                        DimTxt("Hesap %\(Int(used)) dolu, iş bitmeyebilir.")
                                        ActionButton("Seçenekler") { model.route.append(.limit(info.number)) }
                                    }
                                }
                            }
                            GroupLabel("Kadro")
                            NavGroup {
                                ForEach(team.members) { member in
                                    let info = model.sessions.first { $0.id == member.sessionID }
                                    HStack(spacing: Space.s) {
                                        VStack(alignment: .leading, spacing: Space.xxs) {
                                            Txt(member.name).lineLimit(1)
                                            Txt(member.role, color: Palette.text2, style: .subheadline).lineLimit(1)
                                        }
                                        Spacer(minLength: Space.s)
                                        if let info { StatusText(info: info).fixedSize() } else { DimTxt("Çalışmıyor") }
                                    }
                                    .padding(.horizontal, Space.page)
                                    .padding(.vertical, Space.s)
                                    .frame(maxWidth: .infinity, minHeight: Height.button)
                                    .overlay(alignment: .top) { RowLine() }
                                }
                            }
                            GroupLabel("Raporlar \(team.reports.count)")
                            if team.reports.isEmpty {
                                EmptyNote("Henüz Rapor Gelmedi.", symbol: Icon.report)
                            } else {
                                NavGroup {
                                    ForEach(team.reports) { report in
                                        NavRow("\(report.author): \(report.changed)", icon: Icon.report) { model.route.append(.report(report.id)) }
                                    }
                                }
                            }
                            Txt("Ajan mesajı onay sayılmaz.", color: Palette.text2, style: .subheadline).padding(.horizontal, Space.xs)
                            ActionButton("Yenile", action: reload)
                        }
                    }
                    .page()
                }
                .overlay {
                    if team.members.isEmpty { EmptyPage("Henüz Ekip Yok", symbol: Icon.team, action: ("Ekibini Kur", { model.route.append(.teamStart) })) }
                }
            }
        }
    }
}

/// 14.5T
struct ReportScreen: View {
    @EnvironmentObject var model: PhoneModel
    let id: String
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Kararlar", trailing: "Ajan Raporu")
            Loaded(call: PhoneCall("team"), type: Team.self) { team, _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        if let report = team.reports.first(where: { $0.id == id }) {
                            Txt(report.author, bold: true).lineLimit(1)
                            section("Ne Değişti", report.changed)
                            section("Ne Denendi", report.tried)
                            section("Ne Denenmedi", report.notTried)
                            section("Ne Bekliyor", report.waiting)
                            Txt("Bu kart ajan mesajıdır, onay sayılmaz.", color: Palette.text2, style: .subheadline).padding(.horizontal, Space.xs)
                        }
                    }
                    .page()
                }
                .overlay {
                    if !team.reports.contains(where: { $0.id == id }) { EmptyPage("Rapor Bulunamadı", symbol: Icon.report) }
                }
            }
        }
    }
    private func section(_ title: String, _ text: String) -> some View {
        Card {
            Txt(title, color: Palette.text2, style: .subheadline, weight: .semibold)
            Txt(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}


// MARK: Waiting and limits

/// Browses the Mac's folders, because a phone has no other way to know their names.
struct FilePicker: View {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.dismiss) private var dismiss
    let start: String
    let foldersOnly: Bool
    let onPick: (String) -> Void
    @State private var path = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Space.none) {
            // The same top as every screen: close on the left, the folder in the middle, up on the right.
            TopBar(title: folderName) {
                CircleControl(symbol: Icon.close, label: "Vazgeç") { dismiss() }
            } under: {} trailing: {
                if !path.isEmpty, path != "/" {
                    CircleControl(symbol: Icon.up, label: "Üst Klasör") { path = (path as NSString).deletingLastPathComponent }
                }
            }
            Loaded(call: PhoneCall("files", args: ["path": path.isEmpty ? start : path]), type: PhoneFiles.self) { files, _ in
                let shown = files.items.filter { !foldersOnly || $0.isDirectory }
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        DimTxt(files.display).lineLimit(1).truncationMode(.head).padding(.horizontal, Space.xs)
                        if files.items.isEmpty {
                            EmptyNote("Bu Klasör Boş.", symbol: Icon.folder)
                        } else if !shown.isEmpty {
                            NavGroup {
                                ForEach(shown) { item in
                                    NavRow(item.isDirectory ? "\(item.name)/" : item.name, icon: item.isDirectory ? Icon.folder : Icon.file) {
                                        let full = (files.path as NSString).appendingPathComponent(item.name)
                                        if item.isDirectory {
                                            path = full
                                        } else {
                                            onPick((files.display as NSString).appendingPathComponent(item.name))
                                            dismiss()
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .page()
                }
                // Choosing stays under the thumb, however long the folder is.
                .safeAreaInset(edge: .bottom) {
                    if foldersOnly {
                        BottomAction {
                            ActionButton("Bu Klasörü Seç", style: .primary) {
                                onPick(files.display)
                                dismiss()
                            }
                        }
                    }
                }
            }
            .id(path)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.bg)
    }

    private var folderName: String {
        let current = path.isEmpty ? start : path
        let name = (current as NSString).lastPathComponent
        return name.isEmpty || current == "~" ? current : name
    }
}

/// The decision stays in reach, however long the command is: the box scrolls inside itself.
struct ApprovalDetailScreen: View {
    @EnvironmentObject var model: PhoneModel
    let id: String
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Onaylar", trailing: "Onay")
            if let info = model.sessions.first(where: { $0.pendingApproval?.id == id }), let approval = info.pendingApproval {
                VStack(alignment: .leading, spacing: Space.m) {
                    ApprovalTitle(name: model.title(info), large: true)
                    GroupLabel("Hangi Komut")
                    ScrollView {
                        Text(approval.summary)
                            .font(.mono)
                            .foregroundColor(Palette.terminalText)
                            .textSelection(.enabled)
                            .padding(Space.m)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .background(Palette.terminal)
                    .cornerRadius(Radius.control)
                    DimTxt("Yetki: \(approval.category.title)")
                    NavRow("Yetki Kartını Aç", icon: Icon.approvals) { model.route.append(.card(info.number)) }
                }
                .padding(.horizontal, Space.page)
                .padding(.top, Space.s)
                .padding(.bottom, Space.m)
                .safeAreaInset(edge: .bottom) {
                    BottomAction {
                        ButtonPair {
                            ActionButton("Reddet", style: .destructive) {
                                Haptic.warning()
                                model.decide(id: id, decision: "deny")
                            }
                        } main: {
                            ActionButton("İzin Ver", style: .primary) {
                                Haptic.success()
                                Approval.allow(id: id)
                            }
                        }
                    }
                }
            } else {
                EmptyPage("Bu istek artık bekliyor değil", symbol: Icon.approvals)
            }
        }
    }
}

/// 4.7T
struct QueuedScreen: View {
    @EnvironmentObject var model: PhoneModel
    let id: String
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Oturumlar", trailing: "◷ Sırada")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    if let item = model.attention.queue.first(where: { $0.id == id }) {
                        Card {
                            Txt(item.name, bold: true).lineLimit(1)
                            Txt("Yer Açılınca Kendiliğinden Başlar", color: Palette.text2, style: .subheadline, weight: .medium)
                            DimTxt(item.reason).fixedSize(horizontal: false, vertical: true)
                        }
                        DimTxt("Çalışan iş durmadı. Bu oturum henüz başlamadı, token harcamıyor.").fixedSize(horizontal: false, vertical: true)
                        if let program = item.tool.command { CommandText(text: program) }
                        ActionButton("Yine de Başlat", style: .primary) {
                            Task {
                                let result = await model.confirmedCall("\(item.tool.title) başlatmak için doğrulayın.", PhoneCall("queueStart", args: ["id": id]), as: PhoneNothing.self)
                                if case .success = result, !model.route.isEmpty { model.route.removeLast() }
                            }
                        }
                        NavRow("Güç Sınırı", icon: Icon.power) { model.route.append(.power) }
                    }
                }
                .page()
            }
            .overlay {
                if !model.attention.queue.contains(where: { $0.id == id }) { EmptyPage("Bu oturum artık sırada değil", symbol: Icon.queued) }
            }
        }
    }
}

/// 9.5T
struct LimitOpenedScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Onaylar", trailing: "✓ Limit Açıldı")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    if let account = model.attention.limitReturnAccount {
                        Txt("Başladığınız hesabın limiti açıldı, dönülsün mü?", bold: true).fixedSize(horizontal: false, vertical: true)
                        DimTxt("Dönülecek: \(account). Dönüş, hesap değişimi gibi ilk mesajda konuşmayı baştan okur.").fixedSize(horizontal: false, vertical: true)
                        // Staying is the quiet choice on the left, going back the main one on the right.
                        ButtonPair {
                            ActionButton("Burada Kalsın") {
                                Task {
                                    _ = await model.call(PhoneCall("limitReturn", args: ["go": "0"]), as: PhoneNothing.self)
                                    model.route = []
                                }
                            }
                        } main: {
                            ActionButton("\(account) Hesabına Dön", style: .primary) {
                                Task {
                                    let result = await model.confirmedCall("Hesap değişimi için doğrulayın.", PhoneCall("limitReturn", args: ["go": "1"]), as: PhoneNothing.self)
                                    if case .success = result { model.route = [] }
                                }
                            }
                        }
                        .padding(.top, Space.xs)
                    }
                }
                .page()
            }
            .overlay {
                if model.attention.limitReturnAccount == nil { EmptyPage("Bekleyen Bir Şey Yok", symbol: Icon.check) }
            }
        }
    }
}

/// 9.6T
struct ResumeFailedScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    @State private var problem: String?
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Onaylar", trailing: "■ Durdu")
            Loaded(call: PhoneCall("resumeChoices", number: number), type: [PhoneChoice].self) { choices, reload in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Txt(model.session(number).map { model.title($0) } ?? "Oturum", bold: true).lineLimit(1)
                        DimTxt("Konuşma bu hesapta açılmadı. İş kaybolmadı.")
                        if let problem { Txt(problem, color: Palette.err, style: .subheadline) }
                        ForEach(choices) { choice in
                            ChoiceCard(title: choice.title, note: choice.note) {
                                Task {
                                    let result = await model.confirmedCall("Devam etmek için doğrulayın.", PhoneCall("resumeRun", number: number, args: ["index": String(choice.id), "title": choice.title]), as: PhoneNothing.self)
                                    switch result {
                                    case .success: model.route = []
                                    case .failure(let error):
                                        problem = error.message
                                        reload()
                                    }
                                }
                            }
                        }
                    }
                    .page()
                }
            }
        }
    }
}

/// 9.7T
struct CodexLimitScreen: View {
    @EnvironmentObject var model: PhoneModel
    let number: UInt32
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Onaylar", trailing: "■ Kontrol Edin")
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    Card {
                        Txt(model.session(number).map { "\(model.title($0)) · Codex" } ?? "Codex", bold: true).lineLimit(1)
                        Txt("Limit Dolmuş Olabilir, Kontrol Edin", color: Palette.limit, style: .subheadline, weight: .semibold)
                        DimTxt("Son tur başarısız oldu, kesin bilgi gelmedi.")
                        LimitLines(limit: model.session(number)?.limit)
                    }
                    ButtonPair {
                        ActionButton("Terminale Bak") {
                            clear()
                            model.route = []
                            model.openSession = number
                        }
                    } main: {
                        ActionButton("Limit Doldu, Seçenekler", style: .primary) {
                            clear()
                            model.route.append(.limit(number))
                        }
                    }
                    ActionButton("Sorun Yok") {
                        clear()
                        model.route = []
                    }
                }
                .page()
            }
        }
    }
    private func clear() {
        Task { _ = await model.call(PhoneCall("attentionClear", number: number), as: PhoneNothing.self) }
    }
}
