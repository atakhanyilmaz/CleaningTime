import Foundation

public struct CleaningPreferences: Codable, Equatable, Sendable {
    public static let minimumDimOpacity: Double = 0.60
    public static let maximumDimOpacity: Double = 1.00
    public static let defaultDimOpacity: Double = 0.96

    public static let `default` = CleaningPreferences()

    public var lockKeyboard: Bool
    public var lockPointer: Bool
    public var dimScreen: Bool
    public var screenDimOpacity: Double
    public var showOverlayHint: Bool
    public var enableCompanionRemarks: Bool
    public var shortcut: ShortcutConfiguration

    public init(
        lockKeyboard: Bool = true,
        lockPointer: Bool = true,
        dimScreen: Bool = true,
        screenDimOpacity: Double = CleaningPreferences.defaultDimOpacity,
        showOverlayHint: Bool = true,
        enableCompanionRemarks: Bool = true,
        shortcut: ShortcutConfiguration = .defaultShortcut
    ) {
        self.lockKeyboard = lockKeyboard
        self.lockPointer = lockPointer
        self.dimScreen = dimScreen
        self.screenDimOpacity = Self.clampOpacity(screenDimOpacity)
        self.showOverlayHint = showOverlayHint
        self.enableCompanionRemarks = enableCompanionRemarks
        self.shortcut = shortcut
    }

    public func validated() -> CleaningPreferences {
        CleaningPreferences(
            lockKeyboard: lockKeyboard,
            lockPointer: lockPointer,
            dimScreen: dimScreen,
            screenDimOpacity: Self.clampOpacity(screenDimOpacity),
            showOverlayHint: showOverlayHint,
            enableCompanionRemarks: enableCompanionRemarks,
            shortcut: shortcut.hasModifier ? shortcut : .defaultShortcut
        )
    }

    public static func clampOpacity(_ value: Double) -> Double {
        min(max(value, minimumDimOpacity), maximumDimOpacity)
    }
}
