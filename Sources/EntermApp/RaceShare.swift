import AppKit
import EntermCore
import SwiftUI

// MARK: Sending

extension RaceCenter {
    /// Posts the result and its card to the website; the page's address comes back and is kept on the race.
    func share(_ id: String, _ share: RaceShare, card: Data, done: @escaping (String?) -> Void) {
        var fields = share.body(lang: Loc.isTurkish ? "tr" : "en", card: card)
        fields["device"] = CommunityLibrary.deviceID
        send(RaceShare.endpoint, fields) { [weak self] status, json in
            if status == 201, let url = json["url"] as? String, let shareID = json["id"] as? String {
                self?.remember(id, url: url, shareID: shareID)
                done(nil)
                return
            }
            switch status {
            case 0: done(L("Sunucuya ulaşılamadı. İnternet bağlantınızı denetleyip yeniden deneyin."))
            case 429: done(L("Kısa sürede çok paylaştınız. Biraz sonra yeniden deneyin."))
            default: done((json["error"] as? String) ?? L("Paylaşılamadı."))
            }
        }
    }

    /// Takes the page down. The race keeps no link afterwards, even if the site was out of reach.
    func unshare(_ id: String) {
        guard let shareID = race(id)?.shareID else { return }
        send(RaceShare.deleteEndpoint, ["id": shareID, "device": CommunityLibrary.deviceID]) { _, _ in }
        remember(id, url: nil, shareID: nil)
    }

    private func send(_ url: URL, _ fields: [String: Any], _ done: @escaping (Int, [String: Any]) -> Void) {
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Enterm/\(EntermVersion.current)", forHTTPHeaderField: "User-Agent")
        request.httpBody = try? JSONSerialization.data(withJSONObject: fields)
        URLSession.shared.dataTask(with: request) { data, response, _ in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let json = data.flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] } ?? [:]
            DispatchQueue.main.async { done(status, json) }
        }.resume()
    }
}

// MARK: The card

/// The picture of a result, 1200×630 like a link preview. Fixed colours: it looks the same in any theme.
struct RaceCard: View {
    let share: RaceShare

    private static let background = Color(red: 0.055, green: 0.067, blue: 0.075)
    private static let panel = Color(red: 0.09, green: 0.105, blue: 0.118)
    private static let text = Color(red: 0.91, green: 0.93, blue: 0.94)
    private static let dim = Color(red: 0.58, green: 0.63, blue: 0.65)
    private static let green = Color(red: 0.53, green: 0.82, blue: 0.6)
    private static let red = Color(red: 1, green: 0.48, blue: 0.48)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                if let icon = NSImage(named: "AppIcon") ?? NSApp.applicationIconImage {
                    Image(nsImage: icon).resizable().frame(width: 52, height: 52)
                }
                Text(verbatim: L("Ajan Yarışı")).font(.system(size: 30, weight: .bold)).foregroundColor(Self.text)
                Spacer()
                Text(verbatim: "Enterm").font(.system(size: 26, weight: .semibold)).foregroundColor(Self.dim)
            }
            Text(verbatim: share.task)
                .font(.system(size: 38, weight: .semibold))
                .foregroundColor(Self.text)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .padding(.top, 34)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 24)
            VStack(spacing: 12) {
                ForEach(Array(share.lanes.prefix(3).enumerated()), id: \.offset) { _, lane in row(lane) }
            }
            Spacer(minLength: 24)
            HStack {
                Text(verbatim: L("Aynı görev, ayrı worktree'ler, aynı başlangıç.")).foregroundColor(Self.dim)
                Spacer()
                Text(verbatim: "enterm.enmeraapps.com").foregroundColor(Self.text)
            }
            .font(.system(size: 22, weight: .medium))
        }
        .padding(56)
        .frame(width: 1200, height: 630)
        .background(Self.background)
    }

    private func row(_ lane: RaceShare.Lane) -> some View {
        HStack(spacing: 22) {
            ZStack {
                Circle().fill(lane.place.flatMap { RaceLaneView.medal($0) }.map { Color($0) } ?? Self.panel)
                    .overlay(Circle().stroke(Self.dim.opacity(lane.place == nil ? 0.5 : 0), lineWidth: 2))
                Text(verbatim: lane.place.map { "\($0)" } ?? "–")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(lane.place == nil ? Self.dim : Self.background)
            }
            .frame(width: 54, height: 54)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 10) {
                    Text(verbatim: lane.title).font(.system(size: 30, weight: .bold)).foregroundColor(Self.text)
                    if lane.winner {
                        Text(verbatim: L("Kazanan")).font(.system(size: 18, weight: .bold)).foregroundColor(Self.background)
                            .padding(.horizontal, 10).padding(.vertical, 3)
                            .background(Capsule().fill(Color(RaceLaneView.medal(1)!)))
                    }
                }
                Text(verbatim: lane.place == nil ? L("Bitirmedi") : "\(RaceLaneView.files(lane.files)) · +\(lane.insertions) −\(lane.deletions)")
                    .font(.system(size: 21)).foregroundColor(Self.dim)
            }
            Spacer()
            if let tests = lane.tests {
                Text(verbatim: tests == "passed" ? "✓ " + L("Testler Geçti") : "✗ " + L("Testler Kaldı"))
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundColor(tests == "passed" ? Self.green : Self.red)
            }
            Text(verbatim: RaceShare.clock(lane.seconds))
                .font(.system(size: 34, weight: .bold).monospacedDigit())
                .foregroundColor(lane.place == nil ? Self.dim : Self.text)
                .frame(minWidth: 110, alignment: .trailing)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Self.panel))
    }

    /// The card as PNG bytes.
    @MainActor static func png(_ share: RaceShare) -> Data? {
        let renderer = ImageRenderer(content: RaceCard(share: share))
        renderer.scale = 1
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
}

// MARK: The sheet

/// Shows the card, lets the person reword the task, then copies the picture or publishes a page with it.
struct RaceShareSheet: View {
    @ObservedObject private var appearance = AppearanceTick.shared
    @ObservedObject var center = RaceCenter.shared
    let id: String
    let close: () -> Void
    @State private var task = ""
    @State private var sending = false
    @State private var note = ""
    @State private var problem = ""

    private var share: RaceShare? { center.race(id).map { RaceShare(race: $0, task: task) } }

    var body: some View {
        let palette = Theme.palette
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: L("Sonucu Paylaş")).font(.system(size: 17, weight: .semibold)).foregroundColor(Color(palette.text1))
            if let share {
                RaceCard(share: share)
                    .scaleEffect(0.45, anchor: .topLeading)
                    .frame(width: 540, height: 284, alignment: .topLeading)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                EntermField(placeholder: "Kartta görünecek görev", text: $task)
                Dim("Sayfada yalnız bu görev, ajanların adları, süreleri, değişen satır sayıları, test sonuçları ve bu görsel görünür. Klasör adları, kod ve konuşmalar gönderilmez. Gizli bir ayrıntı varsa görevi yeniden yazın.")
                    .fixedSize(horizontal: false, vertical: true)
                if let url = center.race(id)?.shareURL {
                    HStack(spacing: 8) {
                        T(url, color: palette.focus, style: .secondary)
                        Spacer()
                        Btn("Bağlantıyı Kopyala", kind: .outline) { copy(url); note = L("Bağlantı kopyalandı.") }
                        Btn("Aç", kind: .plain) { if let link = URL(string: url) { NSWorkspace.shared.open(link) } }
                        Btn("Sayfayı Kaldır", kind: .plain) { center.unshare(id); note = "" }
                    }
                }
                if !problem.isEmpty { T(problem, color: palette.err, style: .secondary) }
                if !note.isEmpty { T(note, color: palette.add, style: .secondary) }
                HStack(spacing: 8) {
                    Btn("Görseli Kopyala", kind: .outline, icon: "doc.on.doc") {
                        guard let data = RaceCard.png(share) else { return }
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setData(data, forType: .png)
                        note = L("Görsel kopyalandı; bir gönderiye yapıştırabilirsiniz.")
                    }
                    Spacer()
                    Btn("Kapat", kind: .plain, key: "Esc") { close() }
                    if center.race(id)?.shareURL == nil {
                        Btn(sending ? "Paylaşılıyor…" : "Sayfa Olarak Paylaş", kind: .primary, key: "⏎") { publish(share) }
                    }
                }
            } else {
                Dim("Bu yarış artık yok.")
                HStack { Spacer(); Btn("Kapat", kind: .plain, key: "Esc") { close() } }
            }
        }
        .padding(20)
        .frame(width: 580)
        .onAppear { task = center.race(id)?.task ?? "" }
    }

    private func publish(_ share: RaceShare) {
        guard !sending else { return }
        if let reason = share.problem { problem = L(reason); return }
        guard let card = RaceCard.png(share) else { problem = L("Görsel hazırlanamadı."); return }
        sending = true
        problem = ""
        center.share(id, share, card: card) { failure in
            sending = false
            if let failure { problem = failure; return }
            if let url = center.race(id)?.shareURL { copy(url) }
            note = L("Sayfa yayında; bağlantısı kopyalandı.")
        }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
