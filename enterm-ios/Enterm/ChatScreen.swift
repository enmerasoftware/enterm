import EntermCore
import SwiftUI

/// A Claude Code or Codex session read as a conversation. The Mac sends its transcript a piece at a time,
/// only while this screen is open; what is typed here goes into the same terminal, so the Mac stays the truth.
@MainActor
final class PhoneChatFeed: ObservableObject {
    @Published private(set) var items: [ChatItem] = []
    @Published private(set) var missing = false
    private var parser = ChatParser()
    private var offset: Int64?
    private var task: Task<Void, Never>?

    func start(_ number: UInt32, model: PhoneModel) {
        stop()
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pull(number, model: model)
                // A conversation changes in bursts; a second and a half keeps up without keeping the link busy.
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func pull(_ number: UInt32, model: PhoneModel) async {
        if model.isDemo {
            if items.isEmpty { items = Self.demo }
            return
        }
        guard let piece = await model.chat(number, from: offset) else {
            if offset == nil { missing = true }
            return
        }
        missing = false
        if piece.reset {
            parser = ChatParser()
            items = []
        }
        offset = piece.offset
        guard !piece.text.isEmpty else { return }
        parser.feed(piece.text)
        items = parser.items
    }

    /// Read when it is shown, so it is in the language the person has chosen.
    private static var demo: [ChatItem] {
        [
            ChatItem(id: 0, role: .user, text: L("Ödeme sayfası telefonda yavaş açılıyor. Nedenini bul.")),
            ChatItem(id: 1, role: .tool, text: "Read Checkout.tsx"),
            ChatItem(id: 2, role: .tool, text: "Bash npm run build"),
            ChatItem(id: 3, role: .assistant, text: L("Neden ürün görselleri: sayfa açılırken hepsi tam boyda iniyor. Ekrana göre küçültüp sırası gelince yükleyebilirim.")),
            ChatItem(id: 4, role: .user, text: L("Tamam, düzelt ve testleri çalıştır.")),
            ChatItem(id: 5, role: .tool, text: "Edit ProductImage.tsx"),
            ChatItem(id: 6, role: .tool, text: "Bash npm test"),
            ChatItem(id: 7, role: .assistant, text: L("Görseller artık ekrana göre küçülüyor ve sırası gelince yükleniyor. **Testler geçti.** Sepet sayfasına da aynısını uyguluyorum.")),
        ]
    }
}

struct ChatPane: View {
    @EnvironmentObject var model: PhoneModel
    let info: SessionInfo
    @StateObject private var feed = PhoneChatFeed()
    @State private var draft = ""
    /// Whether the newest message is kept in view. Reading further up lets go of it, coming back down takes it up again.
    @State private var following = true
    /// Something came in below while the person was reading further up.
    @State private var unseen = false
    @FocusState private var typing: Bool

    private struct Position: Equatable {
        var top: CGFloat
        var height: CGFloat
        var room: CGFloat
        var atEnd: Bool { top + height <= room + 80 }
    }

    var body: some View {
        ScrollViewReader { reader in
            GeometryReader { room in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Space.page) {
                        if feed.items.isEmpty {
                            DimTxt(feed.missing ? "Konuşma dosyası henüz yok. İlk yanıttan sonra burada görünür." : "Konuşma okunuyor.")
                                .padding(.top, Space.xl)
                        }
                        ForEach(ChatRun.runs(feed.items)) { run in
                            if run.isTools { ToolSteps(items: run.items) } else { PhoneChatRow(item: run.items[0]) }
                        }
                        if info.status == .running {
                            HStack(spacing: Space.s) {
                                Circle().fill(Palette.add).frame(width: 6, height: 6)
                                DimTxt(info.lastActivity ?? "Çalışıyor")
                            }
                        }
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding(Space.page)
                    .background(GeometryReader { content in
                        let frame = content.frame(in: .named("chat"))
                        let now = Position(top: frame.minY, height: frame.height, room: room.size.height)
                        Color.clear.onChange(of: now) { old, new in moved(old, new) }
                    })
                }
                .coordinateSpace(name: "chat")
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: feed.items.count) { old, _ in
                    guard following else { unseen = true; return }
                    // The first look at a conversation starts at its end, without a ride through all of it.
                    withAnimation(old == 0 ? nil : .easeOut(duration: 0.2)) { reader.scrollTo("end", anchor: .bottom) }
                }
                .onChange(of: room.size.height) { _, _ in if following { reader.scrollTo("end", anchor: .bottom) } }
                .onAppear { reader.scrollTo("end", anchor: .bottom) }
                .overlay(alignment: .bottom) {
                    if !following {
                        ToNewest(unseen: unseen) {
                            following = true
                            unseen = false
                            withAnimation(.easeOut(duration: 0.25)) { reader.scrollTo("end", anchor: .bottom) }
                        }
                        .padding(.bottom, Space.s)
                    }
                }
            }
        }
        .pinned(.bottom) { inputBar }
        .background(Palette.bg)
        .onAppear {
            draft = model.chatDrafts[info.number] ?? ""
            feed.start(info.number, model: model)
        }
        .onChange(of: draft) { _, text in model.chatDrafts[info.number] = text.isEmpty ? nil : text }
        .onDisappear { feed.stop() }
    }

    /// Only the person's own scrolling lets go of the newest message; new text and the keyboard do not.
    private func moved(_ old: Position, _ new: Position) {
        guard old.height == new.height, old.room == new.room else { return }
        following = new.atEnd
        if following { unseen = false }
    }

    private var inputBar: some View {
        // Without a link nothing is sent and nothing is lost: the words wait in the line.
        WritingLine(placeholder: "Yanıt yazın", text: $draft, typing: $typing, sendLabel: "Gönder",
                    canSend: model.connection == .connected && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, send: send) { EmptyView() } leading: { EmptyView() }
            .padding(.vertical, Space.s)
    }

    private func send() {
        guard model.say(info.number, draft.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
        draft = ""
        following = true
        UseCount.note(.chat)
    }
}

/// The way back down from further up in a conversation. It says so when something new came in meanwhile.
private struct ToNewest: View {
    let unseen: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                Image(systemName: Icon.down).font(.subheadline.weight(.semibold)).foregroundColor(unseen ? Palette.btnfg : Palette.text1)
                if unseen { Txt("Yeni Mesaj", color: Palette.btnfg, style: .subheadline, weight: .semibold) }
            }
            .padding(.horizontal, unseen ? Space.l : Space.none)
            .frame(minWidth: Height.touch, minHeight: Height.touch)
            .background(unseen ? Palette.btn : Palette.surface2)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L(unseen ? "Yeni Mesaj" : "En Alta İn"))
    }
}

/// Steps in a row are one thing to the reader: what was done between two sentences.
private struct ChatRun: Identifiable {
    let items: [ChatItem]
    var id: Int { items[0].id }
    var isTools: Bool { items[0].role == .tool }
    static func runs(_ items: [ChatItem]) -> [ChatRun] {
        var result: [[ChatItem]] = []
        for item in items {
            if item.role == .tool, result.last?.first?.role == .tool { result[result.count - 1].append(item) } else { result.append([item]) }
        }
        return result.map(ChatRun.init)
    }
}

/// Closed it says how many steps there were; a tap shows them.
private struct ToolSteps: View {
    let items: [ChatItem]
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Button { withAnimation(.easeOut(duration: 0.18)) { open.toggle() } } label: {
                HStack(spacing: Space.s) {
                    Image(systemName: Icon.check).font(.footnote.weight(.bold)).foregroundColor(Palette.add)
                    DimTxt(items.count == 1 ? items[0].text : "\(items.count) adım").lineLimit(1)
                    if items.count > 1 {
                        Image(systemName: Icon.open).font(.caption.weight(.semibold)).foregroundColor(Palette.text3).rotationEffect(.degrees(open ? 180 : 0))
                    }
                }
                .frame(minHeight: Height.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(items.count == 1)
            if open { ForEach(items) { PhoneChatRow(item: $0) } }
        }
    }
}

private struct PhoneChatRow: View {
    let item: ChatItem
    var body: some View {
        switch item.role {
        case .user:
            HStack {
                Spacer(minLength: 40)
                Text(item.text)
                    .font(.body)
                    .foregroundColor(Palette.text1)
                    .textSelection(.enabled)
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, Space.m)
                    .background(Palette.surface1)
                    .cornerRadius(Radius.card)
            }
        case .assistant:
            VStack(alignment: .leading, spacing: Space.s) {
                ForEach(Array(MarkdownBlock.parse(item.text).enumerated()), id: \.offset) { _, block in
                    PhoneMarkdownBlock(block: block)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .tool:
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Circle().fill(Palette.add).frame(width: 5, height: 5).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                Text(item.text)
                    .font(Font.mono)
                    .foregroundColor(Palette.text3)
                    .lineLimit(2)
            }
        }
    }
}

private struct PhoneMarkdownBlock: View {
    let block: MarkdownBlock
    var body: some View {
        switch block {
        case .heading(let text):
            Text(inline(text)).font(.headline).foregroundColor(Palette.text1)
        case .paragraph(let text):
            Text(inline(text)).font(.body).lineSpacing(4).foregroundColor(Palette.text1).textSelection(.enabled)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text("•").foregroundColor(Palette.text2)
                Text(inline(text)).font(.body).lineSpacing(4).foregroundColor(Palette.text1)
            }
        case .code(let text):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(text).font(Font.mono).foregroundColor(Palette.text1).padding(Space.s)
            }
            .background(Palette.field)
            .cornerRadius(Radius.control)
        }
    }

    private func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}
