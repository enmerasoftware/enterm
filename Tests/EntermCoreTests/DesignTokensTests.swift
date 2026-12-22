import AppKit
import Testing
@testable import EntermCore

@Test func everySymbolIsOneTheSystemKnows() {
    for name in Icon.all { #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)") }
}

/// Text has to be readable on every ground it is drawn on, in both themes (WCAG: 4.5 to 1).
@Test func textReadsOnEveryGround() {
    func light(_ hex: UInt32) -> Double {
        let parts = [16, 8, 0].map { (shift: UInt32) -> Double in
            let c = Double((hex >> shift) & 0xff) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
    }
    func contrast(_ a: UInt32, _ b: UInt32) -> Double { (max(light(a), light(b)) + 0.05) / (min(light(a), light(b)) + 0.05) }
    for text in [Tone.text1, .text2, .text3, .need, .limit, .err, .add] {
        for ground in [Tone.surface0, .surface1, .surface2, .page, .panel, .well] {
            #expect(contrast(text.dark, ground.dark) >= 4.5)
            #expect(contrast(text.light, ground.light) >= 4.5)
        }
    }
    #expect(contrast(Tone.btn.dark, Tone.btnfg.dark) >= 4.5)
    // Red words on their own red ground, over a card.
    func over(_ top: UInt32, _ alpha: Double, _ base: UInt32) -> UInt32 {
        [16, 8, 0].reduce(0) { (sum: UInt32, shift: UInt32) in
            let mixed = Double((top >> shift) & 0xff) * alpha + Double((base >> shift) & 0xff) * (1 - alpha)
            return sum | (UInt32(mixed.rounded()) << shift)
        }
    }
    #expect(contrast(Tone.err.dark, over(Tone.errFill.dark, Tone.errFill.darkAlpha, Tone.panel.dark)) >= 4.5)
    #expect(contrast(Tone.err.light, over(Tone.errFill.light, Tone.errFill.lightAlpha, Tone.panel.light)) >= 4.5)
}

@Test func onlyTheFirstThreePlacesHaveAMedal() {
    #expect(Tone.medal(1) == .gold)
    #expect(Tone.medal(3) == .bronze)
    #expect(Tone.medal(4) == nil)
}
