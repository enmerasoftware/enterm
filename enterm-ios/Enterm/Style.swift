import EntermCore
import SwiftUI
import UIKit

/// The shared design language (`Sources/EntermCore/DesignTokens.swift`) in the phone's colours.
/// The terminal has its own colours and stays dark in both themes.
enum Palette {
    static let surface0 = Color(Tone.surface0), surface1 = Color(Tone.surface1), surface2 = Color(Tone.surface2)
    static let text1 = Color(Tone.text1), text2 = Color(Tone.text2), text3 = Color(Tone.text3)
    static let hair = Color(Tone.hair), hair2 = Color(Tone.hair2), fill = Color(Tone.fill), fillSelected = Color(Tone.fillSelected)
    static let need = Color(Tone.need), limit = Color(Tone.limit), err = Color(Tone.err), add = Color(Tone.add)
    static let errFill = Color(Tone.errFill)
    static let btn = Color(Tone.btn), btnfg = Color(Tone.btnfg)
    /// Fields follow the theme. Only what a program wrote stays on the terminal's own ground.
    static let field = Color(Tone.field)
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
                .foregroundColor(style == .primary ? Palette.btnfg : (style == .destructive ? Palette.err : Palette.text1))
                .padding(.horizontal, Space.s)
                .padding(.vertical, Space.xs)
                .frame(maxWidth: .infinity, minHeight: Height.touch)
                .background(style == .primary ? Palette.btn : (style == .destructive ? Palette.errFill : Palette.fill))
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
            VStack(spacing: Space.s) {
                main()
                secondary()
            }
        } else {
            HStack(spacing: Space.s) {
                secondary()
                main()
            }
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s, content: content)
            .padding(Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardGround()
    }
}

extension View {
    /// The ground of every card and group: one colour, one line, one corner.
    func cardGround(_ fill: Color = Palette.surface1, line: Color = Palette.hair) -> some View {
        background(fill).overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(line)).cornerRadius(Radius.card)
    }
}

/// The main action where a full-width button does not fit: a round-ended one as wide as its words, or as its row.
struct PillButton: View {
    let title: String
    var symbol: String?
    var wide = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                if let symbol { Image(systemName: symbol) }
                Text(title)
            }
            .font(wide ? .headline : .subheadline.weight(.semibold))
            .foregroundColor(Palette.btnfg)
            .padding(.horizontal, Space.l)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? Height.row : Height.line)
            .background(Palette.btn)
            .clipShape(Capsule())
            // The short one is drawn low and touched at full height.
            .frame(minHeight: Height.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The round arrow at the end of every writing line.
struct SendButton: View {
    let label: String
    let enabled: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: Icon.up).font(.body.weight(.bold)).foregroundColor(Palette.btnfg)
                .frame(width: Height.touch, height: Height.touch).background(Palette.btn).clipShape(Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.4)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

/// A setting with more choices than fit side by side: its value, and a menu behind it.
struct MenuRow: View {
    let title: String
    let value: String
    let options: [(String, () -> Void)]
    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { index in Button(L(options[index].0), action: options[index].1) }
        } label: { MenuRowLabel(title: title, value: value) }
    }
}

/// A menu shows the up-down mark iOS uses for a pop-up; what opens a page gets a chevron.
struct MenuRowLabel: View {
    let title: String
    let value: String
    var opensPage = false
    var body: some View {
        HStack(spacing: Space.s) {
            Txt(title).lineLimit(1)
            Spacer(minLength: Space.s)
            Txt(value, color: Palette.text2).lineLimit(1).truncationMode(.middle)
            Image(systemName: opensPage ? Icon.next : Icon.pick).font(.caption.weight(.semibold)).foregroundColor(Palette.text3)
        }
        .padding(.horizontal, Space.l)
        .frame(minHeight: Height.row)
        .contentShape(Rectangle())
    }
}

struct ScreenTitle: View {
    let text: String
    var body: some View {
        Txt(text, style: .title3, weight: .semibold)
            .frame(maxWidth: .infinity, minHeight: Height.row, alignment: .leading)
            .padding(.horizontal, Space.l)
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

/// The top of every screen: a round control on each side, the title in the middle.
/// A side with nothing to offer keeps the same room, so the title is always centred.
struct TopBar<Leading: View, Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        ZStack {
            VStack(spacing: Space.xxs) {
                Txt(title, bold: true).lineLimit(1)
                if let subtitle { Txt(subtitle, color: Palette.text2, style: .caption).lineLimit(1).truncationMode(.middle) }
            }
            .padding(.horizontal, 64)
            HStack {
                // Fixed room on both sides, whatever is in it, so the middle is the middle.
                leading().frame(width: Height.touch, height: Height.touch)
                Spacer()
                trailing().frame(width: Height.touch, height: Height.touch)
            }
        }
        .padding(.horizontal, Space.l)
        .frame(minHeight: Height.bar)
    }
}

/// A switch in a settings group: the title and its note on the left, the switch on the right.
struct SwitchRow: View {
    @Environment(\.navGrouped) private var grouped
    let title: String
    var note: String?
    @Binding var isOn: Bool
    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Txt(title)
                if let note { Txt(note, color: Palette.text2, style: .footnote) }
            }
        }
        .tint(Palette.add)
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, minHeight: Height.touch)
        .overlay(alignment: .top) { if grouped { Rectangle().fill(Palette.hair).frame(height: 1) } }
    }
}

/// A choice in a settings group: the title above, the options under it.
struct ChoiceRow<Value: Hashable>: View {
    @Environment(\.navGrouped) private var grouped
    let title: String
    let options: [(Value, String)]
    @Binding var value: Value
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Txt(title)
            Choice(options: options, value: $value)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { if grouped { Rectangle().fill(Palette.hair).frame(height: 1) } }
    }
}

/// The small heading over a settings group.
struct GroupLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Txt(text, color: Palette.text3, style: .footnote, weight: .semibold)
            .textCase(nil)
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
        .overlay(RoundedRectangle(cornerRadius: Radius.pill).stroke(Palette.hair2))
        .cornerRadius(Radius.pill)
        .padding(.horizontal, Space.m)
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
    /// The one margin of every scrolling page: 16 at the sides, room under the last row.
    func page() -> some View { padding(.horizontal, Space.l).padding(.top, Space.s).padding(.bottom, Space.xl) }
}

/// A decision is felt as well as seen: success when allowed, a warning when denied.
enum Haptic {
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}
