import Combine
import EntermCore
import SwiftUI

/// The races on the Mac, from the phone: who finished in which place, and the winner picked with a thumb.
struct RaceScreen: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        VStack(spacing: Space.none) {
            RouteHeader(back: "Geri", trailing: "Yarışlar")
            Loaded(call: PhoneCall("races"), type: [Race].self) { races, reload in
                RaceList(races: races, reload: reload)
            }
        }
        .background(Palette.bg)
    }
}

private struct RaceList: View {
    @EnvironmentObject var model: PhoneModel
    let races: [Race]
    let reload: () -> Void
    /// While someone is still running, the places change; a look every few seconds is enough.
    private let tick = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                ForEach(races) { race in RaceCard(race: race, reload: reload) }
            }
            .page()
        }
        .overlay {
            if races.isEmpty {
                EmptyPage("Henüz Yarış Yok", note: "Mac'te ⋯ menüsünden Yarış Başlat'ı seçin. Aynı görev birkaç ajana verilir, kazananı buradan da seçersiniz.", symbol: Icon.races)
            }
        }
        .onReceive(tick) { _ in
            if races.contains(where: { !$0.closed && !$0.isFinished }) { reload() }
        }
    }
}

private struct RaceCard: View {
    @EnvironmentObject var model: PhoneModel
    let race: Race
    let reload: () -> Void
    @State private var merging: RaceEntrant?
    @State private var dropping = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Txt(race.task, style: .title2, weight: .bold).lineLimit(3)
                HStack(spacing: Space.s) {
                    Circle().fill(statusColor).frame(width: 8, height: 8)
                    Txt(status, color: Palette.text2)
                }
            }
            .padding(.horizontal, Space.xs)
            .padding(.bottom, Space.xs)
            ForEach(race.standings, id: \.id) { entrant in row(entrant) }
            if let problem { Txt(problem, color: Palette.err, style: .subheadline) }
            if !race.closed {
                ButtonPair {
                    ActionButton("Yarışı Bırak", style: .destructive) { dropping = true }
                } main: {
                    ActionButton("Hepsini Test Et") { send(PhoneCall("raceTest", args: ["id": race.id])) }
                        .disabled(race.testCommand == nil)
                }
            }
        }
        .confirmationDialog(L("\(merging?.title ?? "") Birleştirilsin mi?"), isPresented: Binding(get: { merging != nil }, set: { if !$0 { merging = nil } }), titleVisibility: .visible) {
            Button(L("Birleştir")) {
                if let entrant = merging {
                    send(PhoneCall("raceMerge", args: ["id": race.id, "branch": entrant.branch]), asking: "Kazananı birleştirmek için doğrulayın.", success: true)
                }
            }
            Button(L("Vazgeç"), role: .cancel) {}
        } message: {
            Text("Dalı ana klasöre birleştirilir. Diğer kutular kapanır, bütün worktree'ler silinir.")
        }
        .confirmationDialog(L("Yarış Bırakılsın mı?"), isPresented: $dropping, titleVisibility: .visible) {
            Button(L("Yarışı Bırak"), role: .destructive) {
                send(PhoneCall("raceDrop", args: ["id": race.id]), asking: "Yarışı bırakmak için doğrulayın.")
            }
            Button(L("Vazgeç"), role: .cancel) {}
        } message: {
            Text("Bütün kutular kapanır, worktree'ler ve dallar silinir. Ana klasörünüz değişmez.")
        }
    }

    private var status: String {
        if let winner = race.winner, let entrant = race.entrants.first(where: { $0.branch == winner }) { return L("Kazanan: \(entrant.title)") }
        if race.closed { return "Bırakıldı" }
        return race.isFinished ? "Herkes Bitirdi · Kazananı Seçin" : "Yarış Sürüyor"
    }

    private var statusColor: Color {
        if race.winner != nil { return Palette.need }
        if race.closed { return Palette.text3 }
        return race.isFinished ? Palette.need : Palette.add
    }

    private func row(_ entrant: RaceEntrant) -> some View {
        let place = race.place(of: entrant.branch)
        let winner = race.winner == entrant.branch
        return Card {
            HStack(spacing: Space.l) {
                Text(verbatim: place.map { "\($0)" } ?? "…")
                    .font(.title3.weight(.bold))
                    .foregroundColor(place == nil ? Palette.text2 : Palette.btnfg)
                    .frame(width: Height.touch, height: Height.touch)
                    .background(Self.medal(place))
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: Space.xxs) {
                    HStack(spacing: Space.s) {
                        Txt(entrant.title, style: .title3, weight: .semibold).lineLimit(2)
                        if winner { Image(systemName: Icon.winner).font(.subheadline).foregroundColor(Palette.need) }
                    }
                    DimTxt("\(Self.files(entrant.stat.files)) · +\(entrant.stat.insertions) −\(entrant.stat.deletions)").lineLimit(3)
                }
                Spacer(minLength: Space.s)
                Txt(Self.clock(entrant.duration), style: .title2, weight: .semibold)
            }
            if let tests = entrant.tests {
                Txt(tests == .passed ? "✓ Testler Geçti" : (tests == .failed ? "✗ Testler Kaldı" : "Test Sürüyor…"),
                    color: tests == .passed ? Palette.add : (tests == .failed ? Palette.err : Palette.text2), style: .subheadline, weight: .semibold)
            }
            if let touched = entrant.touchedTests, !touched.isEmpty {
                // Not a verdict: an existing test can change for a good reason. The person reads the diff on the Mac.
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Txt("⚠ Var olan testleri değiştirdi", color: Palette.limit, style: .subheadline, weight: .semibold)
                    Txt(touched.prefix(3).joined(separator: ", ") + (touched.count > 3 ? " +\(touched.count - 3)" : ""), color: Palette.text2, style: .footnote)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            if !race.closed, race.isFinished {
                ActionButton("Kazanan Bu", style: place == 1 ? .primary : .outline) { merging = entrant }
            }
        }
    }

    /// What deletes branches and folders asks the owner of the phone first.
    private func send(_ call: PhoneCall, asking reason: String? = nil, success: Bool = false) {
        Task {
            let result = if let reason { await model.confirmedCall(reason, call, as: PhoneNothing.self) } else { await model.call(call, as: PhoneNothing.self) }
            switch result {
            case .success:
                problem = nil
                if success { Haptic.success() }
                reload()
            case .failure(let error):
                problem = error.message
            }
        }
    }

    static func medal(_ place: Int?) -> Color {
        guard let place else { return Palette.fill }
        return Tone.medal(place).map { Color($0) } ?? Palette.text3
    }

    static func clock(_ seconds: TimeInterval?) -> String {
        guard let seconds else { return "–" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func files(_ count: Int) -> String {
        Loc.isTurkish ? "\(count) dosya" : (count == 1 ? "1 file" : "\(count) files")
    }
}
