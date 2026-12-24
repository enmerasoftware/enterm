import EntermCore
import SwiftUI

/// 12.0T: nothing is asked before the phone is actually wanted. The Mac's welcome on a narrow screen: a line comes down
/// past the agents, turns, and ends at the cursor.
struct WelcomeScreen: View {
    @EnvironmentObject var model: PhoneModel
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var size
    @State private var drawn = false

    var body: some View {
        GeometryReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    EnterCover(drawn: drawn)
                        .frame(height: size.isAccessibilitySize ? 96 : (page.size.height * 0.46).rounded())
                    VStack(alignment: .leading, spacing: Space.m) {
                        Txt("Bilgisayarınıza Bağlanın", style: .title, weight: .bold)
                        DimTxt("Terminal bilgisayarınızda çalışır. Telefon aynı ekrana bağlanır, bir kez eşleştirmek yeter.")
                    }
                    .rise(drawn, after: 0.7)
                    Spacer(minLength: Space.l)
                    VStack(alignment: .leading, spacing: Space.l) {
                        DimTxt("Mac'te Enterm'in üst çubuğundaki telefon simgesine dokunun.")
                        ActionButton("Kodu Okut", style: .primary) { model.pairing = .scanning }
                        ActionButton("Bilgisayar Olmadan Görün") { model.startDemo() }
                    }
                    .rise(drawn, after: 0.9)
                }
                .padding(Space.page)
                .frame(minHeight: page.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(CornerLights().ignoresSafeArea())
        .background(Palette.bg)
        .task {
            guard !drawn else { return }
            guard !reduce else { drawn = true; return }
            // The app's window is still growing out of its icon; the line starts when there is someone to see it.
            try? await Task.sleep(nanoseconds: 350_000_000)
            withAnimation(.timingCurve(0.6, 0, 0.2, 1, duration: 1.3)) { drawn = true }
        }
    }
}

/// Two faint lights in opposite corners, as on the Mac.
private struct CornerLights: View {
    var body: some View {
        ZStack {
            RadialGradient(colors: [Palette.need.opacity(0.12), .clear], center: .topTrailing, startRadius: 0, endRadius: 320)
            RadialGradient(colors: [Palette.g1.opacity(0.14), .clear], center: .bottomLeading, startRadius: 0, endRadius: 380)
        }
        .allowsHitTesting(false)
    }
}

/// Down from the top, one turn, then left to the cursor.
private struct EnterLine: Shape {
    static let turn: CGFloat = 28
    let start: CGFloat
    let downX: CGFloat
    let endX: CGFloat
    let y: CGFloat
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: downX, y: start))
        path.addLine(to: CGPoint(x: downX, y: y - Self.turn))
        path.addQuadCurve(to: CGPoint(x: downX - Self.turn, y: y), control: CGPoint(x: downX, y: y))
        path.addLine(to: CGPoint(x: endX, y: y))
        return path
    }
}

private struct EnterCover: View {
    let drawn: Bool
    @State private var comet: CGFloat = -0.1
    @State private var showComet = false

    private static let tracking: CGFloat = -1.8
    private static let cursor = CGSize(width: 18, height: 40)
    /// Measured from the letters, so the line always ends beside the cursor.
    private static let nameWidth = ("enterm" as NSString).size(withAttributes: [.font: UIFont.wordmark, .kern: tracking]).width

    var body: some View {
        GeometryReader { area in
            let y = area.size.height - Self.cursor.height / 2 - Space.s
            let downX = area.size.width - Space.m
            let endX = Self.nameWidth + Space.s + Self.cursor.width + Space.l
            // Without room for the line, as under very large text, the name stands alone.
            let tall = y > 170 && downX - endX > 60
            ZStack(alignment: .topLeading) {
                if tall {
                    let line = EnterLine(start: -Space.page, downX: downX, endX: endX, y: y)
                    ZStack(alignment: .topLeading) {
                        line.trim(from: 0, to: drawn ? 1 : 0)
                            .stroke(Palette.need, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .shadow(color: Palette.need.opacity(0.7), radius: 5)
                        if showComet {
                            line.trim(from: max(0, comet), to: min(1, comet + 0.09))
                                .stroke(Palette.text1, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        }
                    }
                    // It comes out of nothing under the status bar, not out of the clock.
                    .mask(alignment: .top) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.16))
                            .padding(.top, -Space.page)
                            .padding([.horizontal, .bottom], -Space.page)
                    }
                    Path { path in
                        path.move(to: CGPoint(x: endX + 13, y: y - 12))
                        path.addLine(to: CGPoint(x: endX, y: y))
                        path.addLine(to: CGPoint(x: endX + 13, y: y + 12))
                    }
                    .stroke(Palette.need, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .rise(drawn, after: 1.15, by: 0)
                    station("Claude Code", state: "Çalışıyor", color: Palette.g1, at: CGPoint(x: downX, y: y * 0.20), after: 0.35)
                    station("Codex", state: "Sıra Sizde", color: Palette.need, at: CGPoint(x: downX, y: y * 0.41), after: 0.5)
                    station("Antigravity", state: "Bitti", color: Palette.add, at: CGPoint(x: downX, y: y * 0.62), after: 0.65)
                }
                HStack(spacing: Space.s) {
                    Text(verbatim: "enterm").font(.wordmark).tracking(Self.tracking).foregroundColor(Palette.text1).fixedSize()
                    BlinkingCursor(size: Self.cursor)
                }
                .frame(height: 56)
                .offset(y: y - 28)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Enterm"))
        .task {
            // A light passes along the line now and then, only while this screen is open.
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            while !Task.isCancelled, !Stillness.wanted {
                comet = -0.1
                showComet = true
                withAnimation(.linear(duration: 1.4)) { comet = 1 }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                showComet = false
                try? await Task.sleep(nanoseconds: 4_500_000_000)
            }
        }
    }

    /// An agent on the way: how it is doing, its name, and its place on the line.
    private func station(_ name: String, state: String, color: Color, at place: CGPoint, after delay: Double) -> some View {
        HStack(spacing: Space.s) {
            Txt(state, color: color, style: .footnote)
            Text(verbatim: name).font(.subheadline.weight(.semibold)).foregroundColor(Palette.text1)
            Circle().fill(Palette.bg).overlay(Circle().stroke(color, lineWidth: 2)).frame(width: 12, height: 12).shadow(color: color.opacity(0.7), radius: 6)
        }
        .lineLimit(1)
        .frame(width: place.x + 6, height: Height.badge, alignment: .trailing)
        .offset(y: place.y - Height.badge / 2)
        .rise(drawn, after: delay)
    }
}

/// The terminal's block, awake.
private struct BlinkingCursor: View {
    let size: CGSize
    @State private var dim = false
    var body: some View {
        Rectangle()
            .fill(Palette.need)
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerSize: CGSize(width: 2, height: 2)))
            .shadow(color: Palette.need.opacity(0.7), radius: 10)
            .opacity(dim ? 0.25 : 1)
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 550_000_000)
                    dim = Stillness.wanted ? false : !dim
                }
            }
    }
}

/// What repeats stops for whoever asked for less motion, and while the phone saves its battery.
@MainActor private enum Stillness {
    static var wanted: Bool { UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled }
}

private struct Rise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let shown: Bool
    let delay: Double
    let distance: CGFloat
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : distance)
            .animation(reduce ? nil : .easeOut(duration: 0.4).delay(delay), value: shown)
    }
}

private extension View {
    func rise(_ shown: Bool, after delay: Double, by distance: CGFloat = 10) -> some View { modifier(Rise(shown: shown, delay: delay, distance: distance)) }
}
