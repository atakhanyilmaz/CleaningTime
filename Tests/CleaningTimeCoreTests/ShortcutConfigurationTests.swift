import Carbon.HIToolbox
import CoreGraphics
import Foundation
import Testing
@testable import CleaningTimeCore

@Suite("ShortcutConfiguration")
struct ShortcutConfigurationTests {
    @Test("Default shortcut matches Command+Option+L")
    func defaultShortcutMatchesCommandOptionL() {
        let shortcut = ShortcutConfiguration.defaultShortcut
        #expect(shortcut.keyCode == 37)
        #expect(shortcut.displayString == "⌘⌥L")
        #expect(shortcut.hasModifier)
        #expect(shortcut.matches(keyCode: 37, flags: [.maskCommand, .maskAlternate]))
    }

    @Test("Matches ignores irrelevant flags and rejects extra or missing modifiers")
    func matchesIgnoresIrrelevantFlagsAndRejectsExtraModifiers() {
        let shortcut = ShortcutConfiguration.defaultShortcut

        let flagsWithNoise = CGEventFlags(
            rawValue: CGEventFlags([.maskCommand, .maskAlternate, .maskAlphaShift]).rawValue | 0x0000_0008
        )
        #expect(shortcut.matches(keyCode: 37, flags: flagsWithNoise))
        #expect(!shortcut.matches(keyCode: 37, flags: [.maskCommand, .maskAlternate, .maskShift]))
        #expect(!shortcut.matches(keyCode: 37, flags: [.maskCommand]))
        #expect(!shortcut.matches(keyCode: 38, flags: [.maskCommand, .maskAlternate]))
    }

    @Test("Carbon modifier mask conversion includes all four modifiers")
    func carbonModifiersConversion() {
        let shortcut = ShortcutConfiguration(
            keyCode: UInt16(kVK_ANSI_K),
            modifiers: [.maskCommand, .maskShift, .maskControl, .maskAlternate]
        )

        #expect(shortcut.displayString == "⌘⌃⌥⇧K")
        let expected = UInt32(cmdKey) | UInt32(shiftKey) | UInt32(controlKey) | UInt32(optionKey)
        #expect(shortcut.carbonModifiers == expected)
    }

    @Test("Display string formatting and Codable round-trip")
    func displayStringFormattingAndCodableRoundTrip() throws {
        let custom = ShortcutConfiguration(
            keyCode: UInt16(kVK_ANSI_K),
            modifiers: [.maskCommand, .maskShift]
        )
        #expect(custom.displayString == "⌘⇧K")

        let encoded = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(ShortcutConfiguration.self, from: encoded)
        #expect(decoded == custom)
    }
}
