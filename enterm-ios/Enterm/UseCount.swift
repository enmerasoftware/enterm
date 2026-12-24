import EntermCore
import SwiftUI

/// The phone's side of the count. What is sent, and when, is in EntermCore/Usage.swift, which the Mac uses too.
/// The sample screens count nothing and do not ask.
@MainActor
enum UseCount {
    static let shared = UsageCounter(app: "iphone", version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0")

    static func note(_ feature: UsageFeature?) {
        if !PhoneModel.shared.isDemo { shared.note(feature) }
    }
    static func report() {
        if PhoneModel.shared.peer != nil, !PhoneModel.shared.isDemo { shared.report() }
    }
}

extension PhoneRoute {
    var usage: UsageFeature? {
        switch self {
        case .races: return .race
        case .changes, .diff: return .changes
        case .browser: return .browser
        case .teamStart, .teamRoster, .teamDecisions: return .team
        case .cost: return .cost
        default: return nil
        }
    }
}

/// Asked once, at the end of the home screen, where it is in nobody's way. Both answers look the same.
struct UseCountCard: View {
    @EnvironmentObject var model: PhoneModel
    @ObservedObject private var counter = UseCount.shared
    var body: some View {
        if counter.shouldAsk, !model.isDemo {
            Card {
                HStack(spacing: Space.l) {
                    Tile(symbol: Icon.usage)
                    Txt("Kullanımı Sayalım mı?", bold: true).fixedSize(horizontal: false, vertical: true)
                }
                Txt("İzin verirseniz günde en çok bir kez uygulamanın açıldığı, sürümü ve kullanılan bölümler gönderilir. Komut, konuşma ya da sizi tanıtan bir kimlik gönderilmez.", color: Palette.text2, style: .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                ButtonPair {
                    ActionButton("İzin Verme") { answer(false) }
                } main: {
                    ActionButton("İzin Ver") { answer(true) }
                }
                .padding(.top, Space.xs)
            }
        }
    }

    private func answer(_ yes: Bool) { withAnimation(.easeOut(duration: 0.2)) { counter.answer(yes) } }
}

/// The same choice in Settings.
struct UseCountSwitch: View {
    @ObservedObject private var counter = UseCount.shared
    var body: some View {
        NavGroup {
            SwitchRow(title: "Anonim Kullanım Sayımı", icon: Icon.usage, isOn: Binding(get: { counter.isOn }, set: { counter.answer($0) }))
        }
        Txt("Günde en çok bir kez sürümü ve kullanılan bölümleri gönderir. Komut, konuşma ya da kimlik göndermez.", color: Palette.text2, style: .subheadline)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Space.xs)
    }
}
