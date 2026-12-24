import Foundation

// The design language both apps are drawn with, in one place. The Mac's Theme.swift and the phone's Style.swift
// turn these into their own colours and fonts; no screen writes a colour, a gap, a corner or a symbol of its own.
// `scripts/design.py --check` holds the phone's screens to it. The guide with the reasons is docs/design.md.

/// A colour in both themes. The alpha is for lines and fills that let the ground through.
public struct Tone: Equatable {
    public let dark: UInt32, light: UInt32
    public let darkAlpha: Double, lightAlpha: Double
    public init(_ dark: UInt32, _ light: UInt32) {
        self.init(dark, light, darkAlpha: 1, lightAlpha: 1)
    }
    public init(_ dark: UInt32, _ light: UInt32, darkAlpha: Double, lightAlpha: Double) {
        self.dark = dark
        self.light = light
        self.darkAlpha = darkAlpha
        self.lightAlpha = lightAlpha
    }
    /// White over dark, black over light.
    static func veil(_ dark: Double, _ light: Double) -> Tone { Tone(0xFFFFFF, 0x000000, darkAlpha: dark, lightAlpha: light) }

    // Grounds, from the page up.
    public static let surface0 = Tone(0x0B0E0F, 0xE4E3DC), surface1 = Tone(0x14181A, 0xF4F3EE)
    public static let surface2 = Tone(0x1C2123, 0xFFFFFF), surface3 = Tone(0x262C2E, 0xE9E8E1)
    // The phone's own grounds: a card stands out by its colour alone, so nothing needs an outline.
    public static let page = Tone(0x0D1011, 0xF5F6F2), panel = Tone(0x1A1F21, 0xFFFFFF), raised = Tone(0x262D30, 0xECEEE8)
    /// Where the person types and where a command is shown, cut into a card.
    public static let well = Tone(0x0D1011, 0xF1F3ED)
    /// Where the person types. On the Mac the terminal shares it.
    public static let field = Tone(0x07090A, 0xECEBE4), fieldText = Tone(0xE7EBE6, 0x161C1A)
    // Text: what matters, what explains, what only hints.
    public static let text1 = Tone(0xECEFEC, 0x161C1A), text2 = Tone(0xAEB7B3, 0x4C5652), text3 = Tone(0x858F8B, 0x5C6662)
    // Lines and fills.
    public static let hair = veil(0.08, 0.10), hair2 = veil(0.16, 0.18), focus = veil(0.40, 0.45)
    public static let fill = veil(0.07, 0.05), fillSelected = veil(0.14, 0.10), knob = veil(0.28, 0.28)
    // States. Yellow asks for a decision, orange is a limit, red is an error, green is alive or passed.
    public static let need = Tone(0xD8EE4E, 0x556300), limit = Tone(0xF2A552, 0x9C4E08)
    public static let err = Tone(0xF47F78, 0xAE241C), add = Tone(0x86D19A, 0x1B7038)
    /// The ground of a button that refuses or cannot be undone.
    public static let errFill = Tone(0xF47F78, 0xAE241C, darkAlpha: 0.16, lightAlpha: 0.14)
    // The main action, the same in both themes.
    public static let btn = Tone(0xD8EE4E, 0xD8EE4E), btnfg = Tone(0x10140A, 0x10140A)
    // Two more for telling things apart.
    public static let g1 = Tone(0x7FA6FF, 0x2C57C4), g2 = Tone(0xB79CFF, 0x6A45C4)
    // A race's first three places.
    public static let gold = Tone(0xF4C84A, 0xF4C84A), silver = Tone(0xC9D1D6, 0xC9D1D6), bronze = Tone(0xD39A6A, 0xD39A6A)

    /// The medal of a place; nil past the third.
    public static func medal(_ place: Int) -> Tone? {
        switch place {
        case 1: return gold
        case 2: return silver
        case 3: return bronze
        default: return nil
        }
    }
}

/// The only gaps. Inside a control 4 or 8, between things that belong together 12, the page's edge and inside a card 20, between sections 24.
public enum Space {
    public static let none: CGFloat = 0
    /// A title and the line right under it.
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    /// The edge of a page and the inside of a card.
    public static let page: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

/// The phone's only corners.
public enum Radius {
    /// A badge.
    public static let small: CGFloat = 8
    /// What sits inside a card: a command, a symbol's tile.
    public static let inner: CGFloat = 14
    /// A button, a field, a picker: the same as the card they sit on.
    public static let control: CGFloat = 20
    public static let card: CGFloat = 20
    /// The writing line: half its height, so its ends are round.
    public static let pill: CGFloat = 32
}

/// The Mac is denser, and so are its corners.
public enum MacRadius {
    public static let control: CGFloat = 6
    public static let card: CGFloat = 8
    public static let float: CGFloat = 12
}

/// Heights of what is touched. They are minimums: large text makes them grow.
public enum Height {
    public static let badge: CGFloat = 24
    public static let line: CGFloat = 32
    /// Nothing that can be touched is smaller.
    public static let touch: CGFloat = 44
    /// A round control, and the choices inside a picker.
    public static let round: CGFloat = 48
    /// A button or a field.
    public static let button: CGFloat = 54
    public static let row: CGFloat = 64
}

/// The symbols, by what they mean. All are Apple's SF Symbols, so weight and size follow the text beside them.
public enum Icon {
    // Moving around
    public static let menu = "line.3.horizontal", close = "xmark", back = "chevron.left", next = "chevron.right"
    public static let open = "chevron.down", pick = "chevron.up.chevron.down", add = "plus", up = "arrow.up", down = "arrow.down"
    public static let enter = "return", info = "info", check = "checkmark"
    // Places
    public static let canvas = "square.grid.2x2", races = "flag.checkered", approvals = "checkmark.shield", usage = "chart.bar"
    public static let settings = "gearshape", computer = "desktopcomputer", team = "person.3", decisions = "checklist"
    public static let account = "person", power = "gauge.with.needle", notifications = "bell", theme = "circle.lefthalf.filled", language = "globe", terminal = "terminal"
    public static let changes = "arrow.triangle.branch", browser = "safari", link = "link", messages = "bubble.left.and.bubble.right"
    public static let folder = "folder", file = "doc", report = "doc.text", model = "cpu", pro = "star"
    // States
    public static let running = "circle.fill", idle = "circle", needsApproval = "diamond.fill", limit = "square.fill"
    public static let failed = "xmark", done = "checkmark", queued = "clock", winner = "trophy.fill", locked = "lock.fill"
    public static let warning = "exclamationmark.triangle.fill", empty = "tray", unknown = "questionmark.square.dashed"
    // Lock Screen
    public static let working = "bolt.fill", waiting = "hand.raised.fill"

    /// Every symbol, for the test that asks the system whether it knows them.
    public static let all = [menu, close, back, next, open, pick, add, up, down, enter, info, check, canvas, races, approvals, usage, settings,
                             computer, team, decisions, account, power, notifications, theme, language, terminal, changes, browser, link, messages, folder, file,
                             report, model, pro, running, idle, needsApproval, limit, failed, done, queued, winner, locked, warning, empty, unknown,
                             working, waiting]
}
