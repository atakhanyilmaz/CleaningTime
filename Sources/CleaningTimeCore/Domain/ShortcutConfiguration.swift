import Carbon.HIToolbox
import CoreGraphics
import Foundation

public struct ShortcutConfiguration: Codable, Equatable, Hashable, Sendable {
    public static let relevantModifierMask: CGEventFlags = [
        .maskCommand,
        .maskAlternate,
        .maskControl,
        .maskShift
    ]

    /// Default global toggle shortcut: ⌘⌥L (keyCode 37, Command + Option).
    public static let defaultShortcut = ShortcutConfiguration(
        keyCode: UInt16(kVK_ANSI_L),
        modifierRawValue: CGEventFlags([.maskCommand, .maskAlternate]).rawValue,
        displayString: "⌘⌥L"
    )

    public let keyCode: UInt16
    public let modifierRawValue: UInt64
    public let displayString: String

    public init(
        keyCode: UInt16,
        modifierRawValue: UInt64,
        displayString: String
    ) {
        self.keyCode = keyCode
        let normalizedFlags = CGEventFlags(rawValue: modifierRawValue)
            .intersection(Self.relevantModifierMask)
        self.modifierRawValue = normalizedFlags.rawValue
        self.displayString = displayString.isEmpty
            ? Self.displayString(for: keyCode, modifiers: normalizedFlags)
            : displayString
    }

    public init(
        keyCode: UInt16,
        modifiers: CGEventFlags,
        displayString: String? = nil
    ) {
        let normalizedFlags = modifiers.intersection(Self.relevantModifierMask)
        self.keyCode = keyCode
        self.modifierRawValue = normalizedFlags.rawValue
        self.displayString = displayString ?? Self.displayString(for: keyCode, modifiers: normalizedFlags)
    }

    public var eventFlags: CGEventFlags {
        CGEventFlags(rawValue: modifierRawValue).intersection(Self.relevantModifierMask)
    }

    public var hasModifier: Bool {
        !eventFlags.isEmpty
    }

    public var carbonModifiers: UInt32 {
        var result: UInt32 = 0
        let flags = eventFlags
        if flags.contains(.maskCommand) { result |= UInt32(cmdKey) }
        if flags.contains(.maskAlternate) { result |= UInt32(optionKey) }
        if flags.contains(.maskControl) { result |= UInt32(controlKey) }
        if flags.contains(.maskShift) { result |= UInt32(shiftKey) }
        return result
    }

    public func matches(keyCode: UInt16, flags: CGEventFlags) -> Bool {
        guard keyCode == self.keyCode else { return false }
        let relevantIncoming = flags.intersection(Self.relevantModifierMask)
        return relevantIncoming == self.eventFlags
    }

    public static func displayString(for keyCode: UInt16, modifiers: CGEventFlags) -> String {
        let relevant = modifiers.intersection(relevantModifierMask)
        var parts = ""
        if relevant.contains(.maskCommand) { parts.append("⌘") }
        if relevant.contains(.maskControl) { parts.append("⌃") }
        if relevant.contains(.maskAlternate) { parts.append("⌥") }
        if relevant.contains(.maskShift) { parts.append("⇧") }
        parts.append(keyLabel(for: keyCode))
        return parts
    }

    public static func keyLabel(for keyCode: UInt16) -> String {
        keyCodeLabels[keyCode] ?? "Key\(keyCode)"
    }

    private static let keyCodeLabels: [UInt16: String] = [
        UInt16(kVK_ANSI_A): "A",
        UInt16(kVK_ANSI_B): "B",
        UInt16(kVK_ANSI_C): "C",
        UInt16(kVK_ANSI_D): "D",
        UInt16(kVK_ANSI_E): "E",
        UInt16(kVK_ANSI_F): "F",
        UInt16(kVK_ANSI_G): "G",
        UInt16(kVK_ANSI_H): "H",
        UInt16(kVK_ANSI_I): "I",
        UInt16(kVK_ANSI_J): "J",
        UInt16(kVK_ANSI_K): "K",
        UInt16(kVK_ANSI_L): "L",
        UInt16(kVK_ANSI_M): "M",
        UInt16(kVK_ANSI_N): "N",
        UInt16(kVK_ANSI_O): "O",
        UInt16(kVK_ANSI_P): "P",
        UInt16(kVK_ANSI_Q): "Q",
        UInt16(kVK_ANSI_R): "R",
        UInt16(kVK_ANSI_S): "S",
        UInt16(kVK_ANSI_T): "T",
        UInt16(kVK_ANSI_U): "U",
        UInt16(kVK_ANSI_V): "V",
        UInt16(kVK_ANSI_W): "W",
        UInt16(kVK_ANSI_X): "X",
        UInt16(kVK_ANSI_Y): "Y",
        UInt16(kVK_ANSI_Z): "Z",
        UInt16(kVK_ANSI_0): "0",
        UInt16(kVK_ANSI_1): "1",
        UInt16(kVK_ANSI_2): "2",
        UInt16(kVK_ANSI_3): "3",
        UInt16(kVK_ANSI_4): "4",
        UInt16(kVK_ANSI_5): "5",
        UInt16(kVK_ANSI_6): "6",
        UInt16(kVK_ANSI_7): "7",
        UInt16(kVK_ANSI_8): "8",
        UInt16(kVK_ANSI_9): "9",
        UInt16(kVK_ANSI_Minus): "-",
        UInt16(kVK_ANSI_Equal): "=",
        UInt16(kVK_ANSI_LeftBracket): "[",
        UInt16(kVK_ANSI_RightBracket): "]",
        UInt16(kVK_ANSI_Semicolon): ";",
        UInt16(kVK_ANSI_Quote): "'",
        UInt16(kVK_ANSI_Comma): ",",
        UInt16(kVK_ANSI_Period): ".",
        UInt16(kVK_ANSI_Slash): "/",
        UInt16(kVK_ANSI_Backslash): "\\",
        UInt16(kVK_ANSI_Grave): "`",
        UInt16(kVK_Space): "Space",
        UInt16(kVK_Return): "↩",
        UInt16(kVK_Tab): "⇥",
        UInt16(kVK_Delete): "⌫",
        UInt16(kVK_ForwardDelete): "⌦",
        UInt16(kVK_Escape): "⎋",
        UInt16(kVK_LeftArrow): "←",
        UInt16(kVK_RightArrow): "→",
        UInt16(kVK_UpArrow): "↑",
        UInt16(kVK_DownArrow): "↓",
        UInt16(kVK_F1): "F1",
        UInt16(kVK_F2): "F2",
        UInt16(kVK_F3): "F3",
        UInt16(kVK_F4): "F4",
        UInt16(kVK_F5): "F5",
        UInt16(kVK_F6): "F6",
        UInt16(kVK_F7): "F7",
        UInt16(kVK_F8): "F8",
        UInt16(kVK_F9): "F9",
        UInt16(kVK_F10): "F10",
        UInt16(kVK_F11): "F11",
        UInt16(kVK_F12): "F12"
    ]
}
