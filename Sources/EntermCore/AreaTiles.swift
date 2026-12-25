import CoreGraphics

/// How large a box draws on the all-areas surface, where the boxes tile themselves and nobody can zoom.
/// A terminal there has to stay readable at any window size: below the smallest text its lines get shorter instead.
public enum AreaTiles {
    /// A box this wide shows a terminal at its own size.
    public static let fullWidth: CGFloat = 760
    /// The smallest scale: 13 point text draws at 8.
    public static let smallestScale: CGFloat = 0.62
    /// Title line, footer and margins, and four lines of text. Under this a box shows its name alone.
    public static let leastHeight: CGFloat = 110

    public static func scale(width: CGFloat) -> CGFloat {
        min(1, max(smallestScale, width / fullWidth))
    }

    public static func showsTerminal(height: CGFloat) -> Bool { height >= leastHeight }
}
