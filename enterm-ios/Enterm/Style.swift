import EntermCore
import SwiftUI
import UIKit

/// The shared design language (`Sources/EntermCore/DesignTokens.swift`) in the phone's colours.
/// The terminal has its own colours and stays dark in both themes.
enum Palette {
    static let surface0 = Color(Tone.page), surface1 = Color(Tone.panel), surface2 = Color(Tone.raised)
    static let text1 = Color(Tone.text1), text2 = Color(Tone.text2), text3 = Color(Tone.text3)
    static let hair = Color(Tone.hair), hair2 = Color(Tone.hair2), fill = Color(Tone.fill), fillSelected = Color(Tone.fillSelected)
    static let need = Color(Tone.need), limit = Color(Tone.limit), err = Color(Tone.err), add = Color(Tone.add)
    static let errFill = Color(Tone.errFill)
    static let btn = Color(Tone.btn), btnfg = Color(Tone.btnfg)
    /// Only for telling things apart, never for a state.
    static let g1 = Color(Tone.g1)
    /// Fields follow the theme. Only what a program wrote stays on the terminal's own ground.
    static let field = Color(Tone.well)
    static let terminal = Color.black, terminalText = Color(uiColor: terminalForeground(dark: true))

    // The names the screens were written with.
    static var bg: Color { surface0 }
    static var panel: Color { surface1 }
    static var raise: Color { surface2 }
    static var line: Color { hair }
    static var line2: Color { hair2 }
    static var fg: Color { text1 }
    static var dim: Color { text2 }

    /// One colour around the terminal and under it: SwiftTerm's iOS renderer draws its cells on black.
    static func terminalBackground(dark: Bool) -> UIColor { .black }
    static func terminalForeground(dark: Bool) -> UIColor { UIColor(Tone.fieldText.dark, alpha: 1) }
}

extension UIColor {
    convenience init(_ hex: UInt32, alpha: Double) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
    }
}

extension UIFont {
    static let wordmark = UIFont.monospacedSystemFont(ofSize: 46, weight: .bold)
}

extension Color {
    init(_ tone: Tone) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .light ? UIColor(tone.light, alpha: tone.lightAlpha) : UIColor(tone.dark, alpha: tone.darkAlpha) })
    }
}

extension Font {
    /// Only for what a program wrote or what will be typed into one.
    static let mono = Font.system(.footnote, design: .monospaced)
    static let monoBold = Font.system(.footnote, design: .monospaced).weight(.semibold)
    static let monoLarge = Font.system(.largeTitle, design: .monospaced).weight(.semibold)
    /// The sign on the first screens and the one symbol of an empty or locked page.
    static let sign = Font.system(size: 34, weight: .semibold, design: .monospaced)
    /// The name on the very first screen. A mark, not text to read, so it keeps its size.
    static let wordmark = Font(UIFont.wordmark)
    static let symbol = Font.system(size: 34)
}

/// All text outside the terminal. Sizes come from the iOS styles, so they follow the system setting.
struct Txt: View {
    let text: String
    var color = Palette.text1
    var bold = false
    var style: Font.TextStyle
    var weight: Font.Weight?
    init(_ text: String, color: Color = Palette.text1, bold: Bool = false, style: Font.TextStyle? = nil, weight: Font.Weight? = nil) {
        self.text = text
        self.color = color
        self.bold = bold
        self.style = style ?? (bold ? .headline : .body)
        self.weight = weight
    }
    var body: some View {
        Text(text)
            .font(.system(style).weight(weight ?? (bold ? .semibold : .regular)))
            .monospacedDigit()
            .foregroundColor(color)
    }
}

struct DimTxt: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Txt(text, color: Palette.text2, style: .subheadline) }
}

/// Yellow for the one main action, red for refusing and for what cannot be undone, grey for the rest.
enum ActionStyle { case primary, outline, destructive }

/// Every touch target is at least 44 points tall and grows with the text.
struct ActionButton: View {
    @Environment(\.isEnabled) private var enabled
    let title: String
    var style = ActionStyle.outline
    let action: () -> Void
    init(_ title: String, style: ActionStyle = .outline, action: @escaping () -> Void) {
        self.title = title
        self.style = style
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundColor(!enabled ? Palette.text3 : (style == .primary ? Palette.btnfg : (style == .destructive ? Palette.err : Palette.text1)))
                .padding(.horizontal, Space.s)
                .padding(.vertical, Space.xs)
                .frame(maxWidth: .infinity, minHeight: Height.button)
                .background(!enabled ? Palette.fill : (style == .primary ? Palette.btn : (style == .destructive ? Palette.errFill : Palette.fill)))
                .cornerRadius(Radius.control)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Two buttons side by side; under large text one above the other, the main one first.
struct ButtonPair<Secondary: View, Main: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @ViewBuilder let secondary: () -> Secondary
    @ViewBuilder let main: () -> Main
    var body: some View {
        if size.isAccessibilitySize {
            VStack(spacing: Space.m) {
                main()
                secondary()
            }
        } else {
            HStack(spacing: Space.m) {
                secondary()
                main()
            }
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: Space.m, content: content)
            .padding(Space.page)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardGround()
    }
}

extension View {
    /// The ground of every card and group: one colour and one corner. The colour alone tells it from the page.
    func cardGround(_ fill: Color = Palette.surface1) -> some View { background(fill).cornerRadius(Radius.card) }
}

/// The round arrow at the end of every writing line.
struct SendButton: View {
    let label: String
    let enabled: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: Icon.up).font(.body.weight(.bold)).foregroundColor(enabled ? Palette.btnfg : Palette.text3)
                .frame(width: Height.touch, height: Height.touch).background(enabled ? Palette.btn : Palette.fill).clipShape(Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(L(label))
    }
}

/// A setting with more choices than fit side by side: its value, and a menu behind it.
struct MenuRow: View {
    let title: String
    let value: String
    let options: [(String, () -> Void)]
    var icon: String?
    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { index in Button(L(options[index].0), action: options[index].1) }
        } label: { MenuRowLabel(title: title, value: value, icon: icon) }
    }
}

/// A menu shows the up-down mark iOS uses for a pop-up; what opens a page gets a chevron (`NavRow`).
struct MenuRowLabel: View {
    let title: String
    let value: String
    var icon: String?
    @Environment(\.navGrouped) private var grouped
    var body: some View {
        HStack(spacing: Space.s) {
            if let icon { Tile(symbol: icon).padding(.trailing, Space.s) }
            Txt(title).lineLimit(1)
            Spacer(minLength: Space.s)
            Txt(value, color: Palette.text2).lineLimit(1).truncationMode(.middle)
            Image(systemName: Icon.pick).font(.caption.weight(.semibold)).foregroundColor(Palette.text3)
        }
        .padding(.horizontal, Space.l)
        .frame(minHeight: icon == nil ? Height.button : Height.row)
        .overlay(alignment: .top) { if grouped { RowLine(inset: icon == nil ? Space.l : NavRow.textInset) } }
        .contentShape(Rectangle())
    }
}

/// The back control used everywhere: a symbol and where it leads.
struct BackLabel: View {
    let title: String
    var body: some View {
        HStack(spacing: Space.xs) {
            Image(systemName: Icon.back).font(.body.weight(.semibold))
            Text(title).font(.body).lineLimit(1)
        }
        .foregroundColor(Palette.text1)
        .frame(minHeight: Height.touch)
        .contentShape(Rectangle())
    }
}

extension Date {
    /// Dates follow the app's language, not the phone's region.
    func turkish(date: Date.FormatStyle.DateStyle = .abbreviated, time: Date.FormatStyle.TimeStyle = .shortened) -> String {
        formatted(Date.FormatStyle(date: date, time: time, locale: Loc.locale))
    }
}

extension Text {
    /// Every string the app puts on screen goes through the language table, written out or built.
    /// Names, paths and commands are not in it and show as they are.
    init(_ content: String) { self.init(verbatim: L(content)) }
}

/// The top of every screen: the way back, the title beside it, and what the screen can do on the right.
struct TopBar<Leading: View, Under: View, Trailing: View>: View {
    let title: String
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var under: () -> Under
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        HStack(spacing: Space.m) {
            leading()
            VStack(alignment: .leading, spacing: Space.xxs) {
                Txt(title, style: .title3, weight: .semibold).lineLimit(1).truncationMode(.middle).accessibilityAddTraits(.isHeader)
                under()
            }
            Spacer(minLength: Space.s)
            trailing()
        }
        .padding(.horizontal, Space.page)
        .padding(.top, Space.s)
        .padding(.bottom, Space.m)
        .frame(minHeight: Height.row)
    }
}

/// A page under its header. What scrolls goes under the header and melts into it.
struct Page<Header: View, Content: View>: View {
    private let header: Header
    private let content: Content
    init(_ header: Header, @ViewBuilder content: () -> Content) {
        self.header = header
        self.content = content()
    }
    var body: some View {
        VStack(spacing: Space.none) { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .pinned(.top) { header }
    }
}

extension View {
    /// What stays at the top or at the bottom while the page scrolls under it, blurred by iOS itself: the scroll edge
    /// effect of iOS 26. That blur is weakest where a tall header has its title, so a veil in the page's colour keeps
    /// the words readable. Before iOS 26 the veil does the work alone. Nothing pinned has a ground of its own.
    @ViewBuilder func pinned<Bar: View>(_ edge: VerticalEdge, @ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: edge == .top ? .top : .bottom)
                .safeAreaBar(edge: edge, spacing: Space.none) { bar().background(Veil(edge: edge, strength: 0.9)) }
        } else {
            safeAreaInset(edge: edge, spacing: Space.none) { bar().background(Veil(edge: edge, strength: 0.96)) }
        }
    }
}

/// The page's own colour behind what is pinned, and gone a little past it. It has no edge to see.
private struct Veil: View {
    let edge: VerticalEdge
    let strength: Double
    var body: some View {
        let ground = Palette.bg.opacity(strength)
        VStack(spacing: Space.none) {
            if edge == .top { ground }
            LinearGradient(colors: [ground, Palette.bg.opacity(0)], startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top)
                .frame(height: 30)
            if edge == .bottom { ground }
        }
        .padding(edge == .top ? .bottom : .top, -Space.l)
        .ignoresSafeArea(.container)
        .allowsHitTesting(false)
    }
}

/// A symbol on its own soft ground, at the start of a row.
struct Tile: View {
    @ScaledMetric private var side: CGFloat = 44
    let symbol: String
    var color = Palette.text1
    var ground = Palette.fill
    var body: some View {
        Image(systemName: symbol).font(.body.weight(.medium)).foregroundColor(color)
            .frame(width: side, height: side).background(ground).cornerRadius(Radius.inner)
            .accessibilityHidden(true)
    }
}

/// The line between two rows of a group. It starts where the words start.
struct RowLine: View {
    var inset = Space.page
    var body: some View { Rectangle().fill(Palette.hair).frame(height: 1).padding(.leading, inset) }
}

/// What a program is asked to run, or was: cut into the card it sits on.
struct CommandWell: View {
    let text: String
    var lines: Int? = 4
    var body: some View {
        Text(verbatim: text)
            .font(.system(.subheadline, design: .monospaced)).foregroundColor(Palette.text1).lineLimit(lines)
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.field)
            .cornerRadius(Radius.inner)
    }
}

/// A switch in a settings group: the title and its note on the left, the switch on the right.
struct SwitchRow: View {
    @Environment(\.navGrouped) private var grouped
    let title: String
    var icon: String?
    @Binding var isOn: Bool
    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: Space.l) {
                if let icon { Tile(symbol: icon) }
                Txt(title)
            }
        }
        .tint(Palette.add)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, minHeight: Height.row)
        .overlay(alignment: .top) { if grouped { RowLine(inset: icon == nil ? Space.l : NavRow.textInset) } }
    }
}

/// A choice in a settings group: the title above, the options under it.
struct ChoiceRow<Value: Hashable>: View {
    @Environment(\.navGrouped) private var grouped
    let title: String
    let options: [(Value, String)]
    @Binding var value: Value
    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Txt(title)
            Choice(options: options, value: $value)
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { if grouped { RowLine(inset: Space.l) } }
    }
}

/// The small heading over a settings group.
struct GroupLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Txt(text, style: .title3, weight: .semibold)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, Space.xs)
            .padding(.top, Space.m)
    }
}

/// What a page says when it has nothing at all: always in the middle of the room it has.
/// A list inside a page that shows other things too says it with `EmptyNote`.
struct EmptyPage: View {
    let title: String
    var note: String?
    let symbol: String
    var action: (title: String, run: () -> Void)?
    init(_ title: String, note: String? = nil, symbol: String, action: (title: String, run: () -> Void)? = nil) {
        self.title = title
        self.note = note
        self.symbol = symbol
        self.action = action
    }
    var body: some View {
        VStack(spacing: Space.m) {
            Image(systemName: symbol).font(.symbol).foregroundColor(Palette.text3)
            Txt(title, bold: true).multilineTextAlignment(.center)
            if let note { DimTxt(note).multilineTextAlignment(.center) }
            if let action { ActionButton(action.title, action: action.run).padding(.top, Space.xs) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The one place to write, on the home screen and in a conversation: a round-ended line with its arrow inside.
struct WritingLine<Above: View, Leading: View>: View {
    let placeholder: String
    @Binding var text: String
    let typing: FocusState<Bool>.Binding
    let sendLabel: String
    let canSend: Bool
    let send: () -> Void
    @ViewBuilder let above: () -> Above
    @ViewBuilder let leading: () -> Leading
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            above()
            HStack(alignment: .bottom, spacing: Space.s) {
                leading()
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(Palette.text3), axis: .vertical)
                    .focused(typing)
                    .lineLimit(1...5)
                    .foregroundColor(Palette.text1)
                    .padding(.vertical, Space.s)
                    // Without a button before it, the text keeps clear of the round end.
                    .padding(.leading, Leading.self == EmptyView.self ? Space.s : Space.none)
                    .frame(minHeight: Height.touch)
                SendButton(label: sendLabel, enabled: canSend, action: send)
            }
            .padding(Space.s)
        }
        .background(Palette.surface1)
        .cornerRadius(Radius.pill)
        .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
        .padding(.horizontal, Space.l)
    }
}

/// What a list says when it has nothing: a quiet symbol and one line, where the list would be.
struct EmptyNote: View {
    let text: String
    var symbol = Icon.empty
    init(_ text: String, symbol: String = Icon.empty) {
        self.text = text
        self.symbol = symbol
    }
    var body: some View {
        VStack(spacing: Space.s) {
            Image(systemName: symbol).font(.title3).foregroundColor(Palette.text3)
            DimTxt(text).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, minHeight: 112)
        .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(Palette.hair, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
    }
}

extension View {
    /// The one margin of every scrolling page: 20 at the sides, room under the last row.
    func page() -> some View {
        // Full width even when empty: what lies over an empty page is as wide as the page.
        frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Space.page).padding(.top, Space.s).padding(.bottom, Space.xxl)
    }
}

/// A decision is felt as well as seen: success when allowed, a warning when denied.
enum Haptic {
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}
