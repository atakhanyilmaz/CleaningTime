import Foundation
@testable import CleaningTimeCore

final class MockInputBlocker: InputBlocking, @unchecked Sendable {
    var isBlocking: Bool = false
    var onUnlockTriggered: (@MainActor @Sendable () -> Void)?
    var onDimToggleTriggered: (@MainActor @Sendable () -> Void)?
    var onInputBlocked: (@MainActor @Sendable (BlockedInputKind) -> Void)?

    var startError: Error?
    private(set) var startCallCount: Int = 0
    private(set) var stopCallCount: Int = 0
    private(set) var updateCallCount: Int = 0
    private(set) var lastConfiguration: InputBlockerConfiguration?

    func startBlocking(configuration: InputBlockerConfiguration) throws {
        startCallCount += 1
        if let startError {
            throw startError
        }
        lastConfiguration = configuration
        isBlocking = true
    }

    func updateConfiguration(_ configuration: InputBlockerConfiguration) {
        updateCallCount += 1
        lastConfiguration = configuration
    }

    func stopBlocking() {
        stopCallCount += 1
        isBlocking = false
    }

    @MainActor
    func simulateUnlock() {
        onUnlockTriggered?()
    }

    @MainActor
    func simulateDimToggle() {
        onDimToggleTriggered?()
    }

    @MainActor
    func simulateBlockedInput(_ kind: BlockedInputKind) {
        onInputBlocked?(kind)
    }
}

final class MockHotkeyListener: HotkeyListening, @unchecked Sendable {
    var onHotkeyTriggered: (@MainActor @Sendable () -> Void)?

    private(set) var registeredShortcuts: [ShortcutConfiguration] = []
    private(set) var unregisterCallCount: Int = 0

    func register(shortcut: ShortcutConfiguration) {
        registeredShortcuts.append(shortcut)
    }

    func unregister() {
        unregisterCallCount += 1
    }

    @MainActor
    func simulateHotkeyPress() {
        onHotkeyTriggered?()
    }
}

@MainActor
final class MockScreenDimmer: ScreenDimming {
    private(set) var isVisible: Bool = false
    private(set) var showStates: [OverlayHUDState] = []
    private(set) var updateStates: [OverlayHUDState] = []
    private(set) var hideCallCount: Int = 0

    func show(state: OverlayHUDState) {
        isVisible = true
        showStates.append(state)
    }

    func update(state: OverlayHUDState) {
        updateStates.append(state)
    }

    func hide() {
        isVisible = false
        hideCallCount += 1
    }
}

final class MockPermissionChecker: PermissionChecking, @unchecked Sendable {
    var granted: Bool
    var requestResult: Bool?
    private(set) var requestCallCount: Int = 0
    private(set) var openSettingsCallCount: Int = 0

    init(granted: Bool = true) {
        self.granted = granted
    }

    func isAccessibilityGranted() -> Bool {
        granted
    }

    @discardableResult
    func requestAccessibilityPermission() -> Bool {
        requestCallCount += 1
        if let requestResult {
            granted = requestResult
        }
        return granted
    }

    func openAccessibilitySettings() {
        openSettingsCallCount += 1
    }
}

final class InMemoryPreferencesStore: PreferencesStoring, @unchecked Sendable {
    var stored: CleaningPreferences
    private(set) var saveCallCount: Int = 0

    init(initial: CleaningPreferences = .default) {
        self.stored = initial
    }

    func load() -> CleaningPreferences {
        stored
    }

    func save(_ preferences: CleaningPreferences) {
        saveCallCount += 1
        stored = preferences
    }
}

final class InMemoryStatsStore: SessionStatsStoring, @unchecked Sendable {
    private(set) var stats: LifetimeStats
    private(set) var sessions: [CleaningSession] = []
    private(set) var resetCallCount: Int = 0

    init(initialStats: LifetimeStats = .empty) {
        self.stats = initialStats
    }

    func loadStats() -> LifetimeStats {
        stats
    }

    func loadRecentSessions() -> [CleaningSession] {
        sessions
    }

    @discardableResult
    func record(session: CleaningSession) -> LifetimeStats {
        sessions.insert(session, at: 0)
        stats = stats.recording(session)
        return stats
    }

    func reset() {
        resetCallCount += 1
        stats = .empty
        sessions = []
    }
}

final class RecordingRemarkEngine: CompanionMessaging, @unchecked Sendable {
    private let lock = NSLock()
    private var _recordedContexts: [RemarkContext] = []

    var recordedContexts: [RemarkContext] {
        lock.withLock { _recordedContexts }
    }

    func remark(for context: RemarkContext) -> String {
        lock.withLock {
            _recordedContexts.append(context)
        }
        switch context {
        case .idle:
            return "mock-idle"
        case .starting:
            return "mock-starting"
        case .activeMilestone(let elapsed, _, _):
            return "mock-milestone-\(elapsed)"
        case .inputBurst(let keys, let pointer):
            return "mock-burst-\(keys + pointer)"
        case .completed(let session):
            return "mock-completed-\(session.totalBlockedInputs)"
        case .tapped(let state):
            return "mock-tapped-\(state.isCleaning ? "cleaning" : state.isCelebrating ? "celebrating" : "idle")"
        case .permissionNeeded:
            return "mock-permission"
        }
    }
}

final class ManualClock: @unchecked Sendable {
    private let lock = NSLock()
    private var currentDate: Date

    init(start: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        self.currentDate = start
    }

    func now() -> Date {
        lock.withLock { currentDate }
    }

    func advance(by seconds: TimeInterval) {
        lock.withLock {
            currentDate = currentDate.addingTimeInterval(seconds)
        }
    }
}
