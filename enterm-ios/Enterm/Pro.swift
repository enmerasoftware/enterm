import EntermCore
import StoreKit
import SwiftUI

/// The subscription, as Apple knows it. Enterm's own server hears nothing about it: who has Pro is asked on the phone.
@MainActor
final class ProStore: ObservableObject {
    static let shared = ProStore()
    static let productID = "tr.com.enmera.enterm.pro.monthly"

    @Published private(set) var product: Product?
    @Published private(set) var loading = false
    /// While Apple's own window is open, or the account is being asked.
    @Published private(set) var busy = false
    /// Why it did not go through, in one sentence.
    @Published var note: String?
    private var listening: Task<Void, Never>?
    private var ending: Task<Void, Never>?

    /// Listens from the first moment: a renewal, a refund or a purchase someone else approved can arrive at any time.
    func start() {
        guard listening == nil else { return }
        listening = Task {
            for await result in StoreKit.Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await refresh()
            }
        }
        Task { await refresh() }
    }

    func returnedToFront() {
        guard listening != nil else { return }
        Task { await refresh() }
    }

    /// Whether this Apple account has Pro right now. Works without a connection too: the phone keeps Apple's signed answer.
    func refresh() async {
        var on = false
        var ends: Date?
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.productID == Self.productID, transaction.revocationDate == nil else { continue }
            on = true
            ends = transaction.expirationDate
        }
        set(on)
        askAgain(at: ends)
    }

    /// Apple announces a renewal but not an end, so the end of the paid month is asked about when it comes.
    private func askAgain(at date: Date?) {
        ending?.cancel()
        guard let left = date?.timeIntervalSinceNow, left > 0 else { return }
        ending = Task {
            try? await Task.sleep(nanoseconds: UInt64((left + 2) * 1_000_000_000))
            if !Task.isCancelled { await refresh() }
        }
    }

    func load() async {
        guard product == nil, !loading else { return }
        loading = true
        product = try? await Product.products(for: [Self.productID]).first
        loading = false
    }

    func buy(_ purchase: (Product) async throws -> Product.PurchaseResult) async {
        guard let product, !busy else { return }
        busy = true
        note = nil
        defer { busy = false }
        do {
            switch try await purchase(product) {
            case .success(.verified(let transaction)):
                set(true)
                await transaction.finish()
                askAgain(at: transaction.expirationDate)
            case .success(.unverified):
                note = "Satın alma doğrulanamadı. Satın Almayı Geri Yükle ile yeniden deneyin."
            case .pending:
                note = "Satın alma onay bekliyor. Onaylanınca Enterm Pro kendiliğinden açılır."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch StoreKitError.userCancelled {
        } catch {
            note = "Satın alma tamamlanamadı. Yeniden deneyin."
        }
    }

    /// For a new phone, or when Apple's answer did not come by itself. Apple may ask for the account's password.
    func restore() async {
        guard !busy else { return }
        busy = true
        note = nil
        defer { busy = false }
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return
        } catch {
            note = "App Store'a ulaşılamadı. Yeniden deneyin."
            return
        }
        await refresh()
        if !PhoneModel.shared.isPro { note = "Bu Apple hesabında açık bir Enterm Pro aboneliği yok." }
    }

    private func set(_ on: Bool) {
        if PhoneModel.shared.isPro != on { PhoneModel.shared.isPro = on }
    }
}

extension PhoneRoute {
    /// Every page over the first screen is Pro, except the one that opens Pro.
    var part: PhonePart { self == .pro ? .settings : .pages }
}

/// What Enterm Pro is and what it costs. It stands in the place of what it opens, so that place shows itself once Pro is on.
struct ProScreen: View {
    @EnvironmentObject var model: PhoneModel
    /// Risen from below, over a screen that stays as it was.
    var sheet = false

    var body: some View {
        if sheet {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.none) {
                    HStack {
                        Spacer()
                        Button { model.proOpen = false } label: {
                            Image(systemName: Icon.close).font(.body.weight(.medium)).foregroundColor(Palette.text1)
                                .frame(width: Height.touch, height: Height.touch).background(Palette.fill).clipShape(Circle()).contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("Kapat"))
                    }
                    ProOffer()
                }
                .padding(Space.page)
            }
            .presentationBackground(Palette.bg)
        } else {
            Page(TopBar(title: "Enterm Pro") {
                CircleControl(symbol: Icon.back, label: "Geri") { model.goBack() }
            } under: {} trailing: {}) {
                ScrollView { ProOffer().page() }
            }
        }
    }
}

private struct ProOffer: View {
    @EnvironmentObject var model: PhoneModel
    @ObservedObject private var store = ProStore.shared
    @Environment(\.purchase) private var purchase
    @State private var managing = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            VStack(alignment: .leading, spacing: Space.s) {
                Txt(model.isPro ? "Enterm Pro Açık" : "İşinizi Telefondan Yönetin", style: .title, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                Txt(model.isPro ? "Telefondaki her bölüm kullanıma açık." : "Oturumlar bilgisayarınızda çalışır, siz nerede olursanız olun yanıtlarsınız.", color: Palette.text2)
            }
            .fixedSize(horizontal: false, vertical: true)
            NavGroup {
                point(Icon.messages, "Oturumu Açın", "Konuşmayı okuyun, yazın, terminali kullanın.")
                point(Icon.approvals, "İzin Verin", "İstekleri bilgisayara dönmeden yanıtlayın.")
                point(Icon.add, "İş Başlatın", "Yeni oturum, yarış ve ekip kurun.")
                point(Icon.canvas, "Hepsini Görün", "Tuval, değişiklikler, kullanım ve maliyet.")
            }
            if model.isPro {
                ActionButton("Aboneliği Yönet") { managing = true }
            } else {
                offer
            }
        }
        .manageSubscriptionsSheet(isPresented: $managing)
        .task { await store.load() }
        .onDisappear { store.note = nil }
    }

    private var offer: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if let product = store.product {
                Txt("Ayda \(product.displayPrice)", style: .title2, weight: .bold)
                ActionButton(store.busy ? "Bekleniyor" : "Enterm Pro'ya Geç", style: .primary) { Task { await store.buy { try await purchase($0) } } }
                    .disabled(store.busy)
            } else if store.loading {
                DimTxt("Fiyat Alınıyor").frame(minHeight: Height.button)
            } else {
                DimTxt("Fiyat şu an alınamadı. İnternet bağlantınızı denetleyip yeniden deneyin.")
                ActionButton("Yeniden Dene") { Task { await store.load() } }
            }
            if let note = store.note { Txt(note, color: Palette.need, style: .subheadline) }
            Txt("Abonelik her ay kendiliğinden yenilenir, ücret Apple hesabınızdan alınır. İstediğiniz zaman App Store'dan iptal edebilirsiniz. Eşleştirme, oturum listesi ve bildirimler ücretsiz kalır.",
                color: Palette.text2, style: .footnote)
            Wrap(spacing: Space.page) {
                Button { Task { await store.restore() } } label: { small("Satın Almayı Geri Yükle") }.disabled(store.busy)
                Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) { small("Kullanım Koşulları") }
                Link(destination: URL(string: "https://enterm.enmeraapps.com" + (Loc.isTurkish ? "/tr/privacy" : "/privacy"))!) { small("Gizlilik") }
            }
            .buttonStyle(.plain)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Space.xs)
    }

    private func small(_ text: String) -> some View {
        Txt(text, style: .footnote, weight: .semibold).frame(minHeight: Height.touch).contentShape(Rectangle())
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(spacing: Space.l) {
            Tile(symbol: symbol)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Txt(title, weight: .semibold)
                Txt(text, color: Palette.text2, style: .subheadline)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
        .frame(maxWidth: .infinity, minHeight: Height.row, alignment: .leading)
        .overlay(alignment: .top) { RowLine(inset: NavRow.textInset) }
        .accessibilityElement(children: .combine)
    }
}

/// Where the writing line would be. It says what writing from here needs, before anything is typed.
struct ProBar: View {
    @EnvironmentObject var model: PhoneModel
    var body: some View {
        Button { model.proOpen = true } label: {
            HStack(spacing: Space.l) {
                Tile(symbol: Icon.pro, color: Palette.need, ground: Palette.need.opacity(0.14))
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Txt("Enterm Pro", weight: .semibold)
                    Txt("Yazın, izin verin, iş başlatın.", color: Palette.text2, style: .subheadline)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: Space.none)
                Image(systemName: Icon.next).font(.footnote.weight(.semibold)).foregroundColor(Palette.text3)
            }
            .padding(Space.m)
            .background(Palette.surface1)
            .cornerRadius(Radius.pill)
            .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Space.l)
    }
}
