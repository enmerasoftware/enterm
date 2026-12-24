import EntermCore
import StoreKit
import StoreKitTest
import XCTest
@testable import Enterm

/// Buying, ending and refunding Enterm Pro against Apple's test store on this machine. No account, no money.
@MainActor
final class ProStoreTests: XCTestCase {
    private var session: SKTestSession!
    private let store = ProStore.shared
    private let model = PhoneModel.shared

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "EntermPro")
        session.disableDialogs = true
        session.askToBuyEnabled = false
        session.clearTransactions()
        store.start()
        await store.refresh()
        XCTAssertFalse(model.isPro, "starts without Pro")
        XCTAssertFalse(model.isDemo)
    }

    override func tearDown() async throws {
        // The test store keeps its settings for the next one who asks.
        session.askToBuyEnabled = false
        session.clearTransactions()
        await store.refresh()
        model.proOpen = false
    }

    private func until(_ what: String, _ holds: () -> Bool) async {
        for _ in 0..<100 where !holds() { try? await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertTrue(holds(), what)
    }

    func testPriceComesFromTheStore() async throws {
        await store.load()
        let product = try XCTUnwrap(store.product)
        XCTAssertEqual(product.price, 99)
        XCTAssertEqual(product.priceFormatStyle.currencyCode, "TRY")
        XCTAssertEqual(product.subscription?.subscriptionPeriod, .monthly)
    }

    func testBuyingOpensEverythingAndClosesTheOffer() async {
        await store.load()
        for part in PhonePart.allCases { XCTAssertEqual(model.allows(part), !part.needsPro) }
        XCTAssertFalse(model.allowsOrOffers(.start))
        XCTAssertTrue(model.proOpen, "the offer opened")
        await store.buy { try await $0.purchase() }
        XCTAssertTrue(model.isPro)
        XCTAssertFalse(model.proOpen, "and closed once it was bought")
        XCTAssertNil(store.note)
        for part in PhonePart.allCases { XCTAssertTrue(model.allows(part)) }
        await store.refresh()
        XCTAssertTrue(model.isPro, "Apple's own list says the same")
    }

    /// Bought on another device, or approved by a parent: nobody is on the offer when it arrives.
    func testArrivesByItself() async throws {
        try await session.buyProduct(identifier: ProStore.productID)
        await until("Pro turned on") { model.isPro }
    }

    func testEndsWhenItIsRefunded() async throws {
        try await session.buyProduct(identifier: ProStore.productID)
        await until("Pro turned on") { model.isPro }
        try session.refundTransaction(identifier: XCTUnwrap(session.allTransactions().last).identifier)
        await until("Pro turned off") { !model.isPro }
    }

    func testWaitsForApproval() async throws {
        await store.load()
        session.askToBuyEnabled = true
        await store.buy { try await $0.purchase() }
        XCTAssertFalse(model.isPro)
        XCTAssertEqual(store.note, "Satın alma onay bekliyor. Onaylanınca Enterm Pro kendiliğinden açılır.")
        let asked = try XCTUnwrap(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: asked.identifier)
        await until("Pro turned on") { model.isPro }
    }

    func testAFailureIsSaidAndNothingOpens() async {
        await store.load()
        await store.buy { _ in throw StoreKitError.networkError(URLError(.notConnectedToInternet)) }
        XCTAssertFalse(model.isPro)
        XCTAssertEqual(store.note, "Satın alma tamamlanamadı. Yeniden deneyin.")
        await store.buy { _ in .userCancelled }
        XCTAssertNil(store.note, "changing one's mind is not an error")
    }

    /// The Mac hears nothing from a phone without Pro, whatever screen or notification the request came from.
    func testNothingIsSentWithoutPro() async {
        XCTAssertFalse(model.say(1, "merhaba"))
        let taken = await model.start(tool: .terminal)
        XCTAssertFalse(taken)
        XCTAssertTrue(model.proOpen, "starting opens the offer")
        let chat = await model.chat(1, from: nil)
        XCTAssertNil(chat)
        let answer = await model.call(PhoneCall("options"), as: PhoneOptions.self)
        guard case .failure(let problem) = answer else { return XCTFail("answered") }
        XCTAssertEqual(problem.message, "Bu bölüm Enterm Pro ile açılır.")
        model.proOpen = false
        model.decide(id: "x", decision: "allow")
        XCTAssertTrue(model.proOpen, "a decision opens the offer")
    }

    /// The app stays open while a month that will not renew runs out. Here a month lasts a few seconds.
    func testEndsByItselfWhileOpen() async throws {
        session.timeRate = .oneRenewalEveryTwoSeconds
        defer { session.timeRate = .realTime }
        try await session.buyProduct(identifier: ProStore.productID)
        await until("Pro turned on") { model.isPro }
        try session.disableAutoRenewForTransaction(identifier: XCTUnwrap(session.allTransactions().last).identifier)
        await until("Pro turned off") { !model.isPro }
    }
}
