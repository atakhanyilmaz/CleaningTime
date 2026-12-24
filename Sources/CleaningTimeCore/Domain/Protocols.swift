import Foundation

public enum BlockedInputKind: String, Equatable, Sendable {
    case keyboard
    case pointer
}

public struct InputBlockerConfiguration: Equatable, Sendable {
    public static let defaultDualCommandHoldDuration: TimeInterval = 1.5

    public let lockKeyboard: Bool
    public let lockPointer: Bool
    public let unlockShortcut: ShortcutConfiguration
    public let dualCommandHoldDuration: TimeInterval

    public init(
        lockKeyboard: Bool,
        lockPointer: Bool,
        unlockShortcut: ShortcutConfiguration,
        dualCommandHoldDuration: TimeInterval = InputBlockerConfiguration.defaultDualCommandHoldDuration
    ) {
        self.lockKeyboard = lockKeyboard
        self.lockPointer = lockPointer
        self.unlockShortcut = unlockShortcut
        self.dualCommandHoldDuration = max(0.2, dualCommandHoldDuration)
    }
}

public enum InputBlockerError: Error, Equatable, Sendable, LocalizedError {
    case accessibilityPermissionDenied
    case eventTapCreationFailed

    public var errorDescription: String? {
        switch self {
        case .accessibilityPermissionDenied:
            return "Accessibility permission is required to lock keyboard and pointer input."
        case .eventTapCreationFailed:
            return "Unable to start the macOS input shield. Please verify Accessibility permission."
        }
    }
}

public protocol InputBlocking: AnyObject {
    var isBlocking: Bool { get }
    var onUnlockTriggered: (@MainActor @Sendable () -> Void)? { get set }
    var onDimToggleTriggered: (@MainActor @Sendable () -> Void)? { get set }
    var onInputBlocked: (@MainActor @Sendable (BlockedInputKind) -> Void)? { get set }

    func startBlocking(configuration: InputBlockerConfiguration) throws
    func updateConfiguration(_ configuration: InputBlockerConfiguration)
    func stopBlocking()
}

public protocol HotkeyListening: AnyObject {
    var onHotkeyTriggered: (@MainActor @Sendable () -> Void)? { get set }

    func register(shortcut: ShortcutConfiguration)
    func unregister()
}

public struct OverlayHUDState: Equatable, Sendable {
    public let shortcutDisplay: String
    public let elapsedSeconds: Int
    public let blockedKeystrokes: Int
    public let blockedPointerEvents: Int
    public let showHint: Bool
    public let opacity: Double

    public init(
        shortcutDisplay: String,
        elapsedSeconds: Int,
        blockedKeystrokes: Int,
        blockedPointerEvents: Int,
        showHint: Bool,
        opacity: Double
    ) {
        self.shortcutDisplay = shortcutDisplay
        self.elapsedSeconds = max(0, elapsedSeconds)
        self.blockedKeystrokes = max(0, blockedKeystrokes)
        self.blockedPointerEvents = max(0, blockedPointerEvents)
        self.showHint = showHint
        self.opacity = CleaningPreferences.clampOpacity(opacity)
    }

    public var totalBlockedInputs: Int {
        blockedKeystrokes + blockedPointerEvents
    }
}

@MainActor
public protocol ScreenDimming: AnyObject {
    var isVisible: Bool { get }

    func show(state: OverlayHUDState)
    func update(state: OverlayHUDState)
    func hide()
}

public protocol PermissionChecking: AnyObject, Sendable {
    func isAccessibilityGranted() -> Bool
    @discardableResult
    func requestAccessibilityPermission() -> Bool
    func openAccessibilitySettings()
}

public protocol PreferencesStoring: AnyObject, Sendable {
    func load() -> CleaningPreferences
    func save(_ preferences: CleaningPreferences)
}

public protocol SessionStatsStoring: AnyObject, Sendable {
    func loadStats() -> LifetimeStats
    func loadRecentSessions() -> [CleaningSession]
    @discardableResult
    func record(session: CleaningSession) -> LifetimeStats
    func reset()
}

public enum RemarkContext: Equatable, Sendable {
    case idle
    case starting
    case activeMilestone(elapsedSeconds: Int, blockedKeystrokes: Int, blockedPointerEvents: Int)
    case inputBurst(blockedKeystrokes: Int, blockedPointerEvents: Int)
    case completed(session: CleaningSession)
    case tapped(state: CleaningState)
    case permissionNeeded
}

public protocol CompanionMessaging: Sendable {
    func remark(for context: RemarkContext) -> String
}
