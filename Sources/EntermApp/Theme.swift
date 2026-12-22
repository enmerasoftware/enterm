import AppKit
import EntermCore
import SwiftUI

/// The shared design language (`EntermCore/DesignTokens.swift`) in the Mac's colours. The terminal keeps its own two.
struct Palette {
    let terminal, terminalText: NSColor
    let surface0, surface1, surface2, surface3: NSColor
    let text1, text2, text3: NSColor
    let hair, hair2, focus, fill, fillSelected, knob: NSColor
    var need: NSColor
    let limit, err, add: NSColor
    var btn: NSColor
    let btnfg, g1, g2: NSColor
    let scrim: NSColor
    let shadowBox, shadowFloat: NSColor

    static let dark = Palette(
        terminal: .dark(.field), terminalText: .dark(.fieldText),
        surface0: .dark(.surface0), surface1: .dark(.surface1), surface2: .dark(.surface2), surface3: .dark(.surface3),
        text1: .dark(.text1), text2: .dark(.text2), text3: .dark(.text3),
        hair: .dark(.hair), hair2: .dark(.hair2), focus: .dark(.focus), fill: .dark(.fill), fillSelected: .dark(.fillSelected), knob: .dark(.knob),
        need: .dark(.need), limit: .dark(.limit), err: .dark(.err), add: .dark(.add),
        btn: .dark(.btn), btnfg: .dark(.btnfg), g1: .dark(.g1), g2: .dark(.g2),
        scrim: NSColor(srgbRed: 3 / 255, green: 5 / 255, blue: 5 / 255, alpha: 0.60),
        shadowBox: NSColor.black.withAlphaComponent(0.35), shadowFloat: NSColor.black.withAlphaComponent(0.45))

    static let light = Palette(
        terminal: .light(.field), terminalText: .light(.fieldText),
        surface0: .light(.surface0), surface1: .light(.surface1), surface2: .light(.surface2), surface3: .light(.surface3),
        text1: .light(.text1), text2: .light(.text2), text3: .light(.text3),
        hair: .light(.hair), hair2: .light(.hair2), focus: .light(.focus), fill: .light(.fill), fillSelected: .light(.fillSelected), knob: .light(.knob),
        need: .light(.need), limit: .light(.limit), err: .light(.err), add: .light(.add),
        btn: .light(.btn), btnfg: .light(.btnfg), g1: .light(.g1), g2: .light(.g2),
        scrim: NSColor(srgbRed: 60 / 255, green: 62 / 255, blue: 50 / 255, alpha: 0.35),
        shadowBox: NSColor(srgbRed: 40 / 255, green: 44 / 255, blue: 30 / 255, alpha: 0.12), shadowFloat: NSColor(srgbRed: 40 / 255, green: 44 / 255, blue: 30 / 255, alpha: 0.16))

    // The names most pages were written with.
    var fg: NSColor { text1 }
    var dim: NSColor { text2 }
    var line: NSColor { hair }
    var line2: NSColor { hair2 }
    var panel: NSColor { surface1 }
    var raise: NSColor { surface2 }
}

/// The only text sizes outside the terminal.
enum TextStyle {
    case title, section, body, secondary, hint

    var size: CGFloat {
        switch self {
        case .title: return 26
        case .section: return 15
        case .body: return 13
        case .secondary: return 12
        case .hint: return 11
        }
    }
    var line: CGFloat {
        switch self {
        case .title: return 32
        case .section: return 20
        case .body: return 18
        case .secondary: return 16
        case .hint: return 14
        }
    }
}

/// The palette is a plain value, so a view that takes nothing but text would keep its old colours.
/// Every view that uses a colour watches this. It only fires when the look changes, so it costs nothing otherwise.
final class AppearanceTick: ObservableObject {
    static let shared = AppearanceTick()
    func fire() { objectWillChange.send() }
}

enum Theme {
    static var isLight = false { didSet { refreshPalette() } }
    /// Read many times a frame, so it is kept ready and rebuilt only when the look changes.
    private(set) static var palette: Palette = .dark

    static func refreshPalette() {
        var result: Palette = isLight ? .light : .dark
        if let accent = AccentChoice.all.first(where: { $0.id == SettingsStore.shared.settings.accent }), accent.id != "lime" {
            result.need = .hex(isLight ? accent.light : accent.dark)
            result.btn = .hex(accent.dark)
        }
        palette = result
    }
    static let fontSize: CGFloat = 13.333
    static let lineHeight: CGFloat = 20

    /// Terminal and commands only: what a program wrote or what will be typed into one.
    static func font(size: CGFloat = fontSize, bold: Bool = false) -> NSFont {
        let family = SettingsStore.shared.settings.fontName
        if !family.isEmpty, let font = NSFontManager.shared.font(withFamily: family, traits: bold ? .boldFontMask : [], weight: bold ? 9 : 5, size: size) { return font }
        let name = bold ? "JetBrainsMono-SemiBold" : "JetBrainsMono-Regular"
        if let font = NSFont(name: name, size: size) { return font }
        return NSFont.monospacedSystemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }
    static func swiftFont(bold: Bool = false, size: CGFloat = fontSize) -> Font {
        Font(font(size: size, bold: bold))
    }
    /// Everything else.
    static func ui(_ style: TextStyle = .body, weight: NSFont.Weight = .regular) -> NSFont {
        NSFont.systemFont(ofSize: style.size, weight: weight)
    }
    static func uiFont(_ style: TextStyle = .body, weight: Font.Weight = .regular) -> Font {
        Font.system(size: style.size, weight: weight)
    }
    static let cornerControl = MacRadius.control
    static let cornerCard = MacRadius.card
    static let cornerFloat = MacRadius.float
}

extension NSColor {
    static func hex(_ value: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((value >> 16) & 0xff) / 255,
                green: CGFloat((value >> 8) & 0xff) / 255,
                blue: CGFloat(value & 0xff) / 255, alpha: 1)
    }
    static func dark(_ tone: Tone) -> NSColor { hex(tone.dark).withAlphaComponent(tone.darkAlpha) }
    static func light(_ tone: Tone) -> NSColor { hex(tone.light).withAlphaComponent(tone.lightAlpha) }
    static func white(_ alpha: CGFloat) -> NSColor { NSColor(srgbRed: 1, green: 1, blue: 1, alpha: alpha) }
    static func black(_ alpha: CGFloat) -> NSColor { NSColor(srgbRed: 0, green: 0, blue: 0, alpha: alpha) }
}

extension NSAttributedString {
    static func enterm(_ text: String, color: NSColor? = nil, bold: Bool = false, size: CGFloat = Theme.fontSize) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: Theme.font(size: size, bold: bold),
            .foregroundColor: color ?? Theme.palette.fg,
        ])
    }
}
