import Combine
import Foundation

@MainActor
public final class CleaningCoordinator: ObservableObject {
    @Published public private(set) var state: CleaningState = .idle
    @Published public private(set) var isAccessibilityGranted: Bool
    @Published public private(set) var preferences: CleaningPreferences
    @Published public private(set) var currentRemark: String
    @Published public private(set) var activeBlockedKeystrokes: Int = 0
    @Published public private(set) var activeBlockedPointerEvents: Int = 0
    @Published public private(set) var activeElapsedSeconds: Int = 0
    @Published public private(set) var lifetimeStats: LifetimeStats
    @Published public private(set) var lastInputPulseID: UUID = UUID()
    @Published public private(set) var lastInputPulseKind: String = BlockedInputKind.keyboard.rawValue
    @Published public private(set) var isScreenDimmed: Bool = false
    @Published public private(set) var lastErrorMessage: String?

    private let inputBlocker: any InputBlocking
    private let hotkeyListener: any HotkeyListening
    private let screenDimmer: any ScreenDimming
    private let permissionChecker: any PermissionChecking
    private let preferencesStore: any PreferencesStoring
    private let statsStore: any SessionStatsStoring
    private let remarkEngine: any CompanionMessaging
    private let celebrationDuration: TimeInterval
    private let clock: @Sendable () -> Date

    private var elapsedTimerTask: Task<Void, Never>?
    private var celebrationTask: Task<Void, Never>?
    private var lastBlockerUnlockAt: Date?

    private static let hotkeyDuplicateSuppressionWindow: TimeInterval = 0.35
    private static let milestoneIntervalSeconds: Int = 15
    private static let inputBurstStep: Int = 20

    public var activeTotalBlockedInputs: Int {
        activeBlockedKeystrokes + activeBlockedPointerEvents
    }

    public init(
        inputBlocker: any InputBlocking,
        hotkeyListener: any HotkeyListening,
        screenDimmer: any ScreenDimming,
        permissionChecker: any PermissionChecking,
        preferencesStore: any PreferencesStoring,
        statsStore: any SessionStatsStoring,
        remarkEngine: any CompanionMessaging,
        celebrationDuration: TimeInterval = 4.5,
        clock: @escaping @Sendable () -> Date = Date.init
    ) {
        self.inputBlocker = inputBlocker
        self.hotkeyListener = hotkeyListener
        self.screenDimmer = screenDimmer
        self.permissionChecker = permissionChecker
        self.preferencesStore = preferencesStore
        self.statsStore = statsStore
        self.remarkEngine = remarkEngine
        self.celebrationDuration = max(0.05, celebrationDuration)
        self.clock = clock

        let loadedPreferences = preferencesStore.load().validated()
        let granted = permissionChecker.isAccessibilityGranted()
        self.preferences = loadedPreferences
        self.isAccessibilityGranted = granted
        self.lifetimeStats = statsStore.loadStats()
        self.currentRemark = remarkEngine.remark(for: granted ? .idle : .permissionNeeded)

        wireCallbacks()
        hotkeyListener.register(shortcut: loadedPreferences.shortcut)
    }

    deinit {
        elapsedTimerTask?.cancel()
        celebrationTask?.cancel()
    }

    public static func makeLive() -> CleaningCoordinator {
        let permissionService = AccessibilityPermissionService()
        return CleaningCoordinator(
            inputBlocker: CGEventInputBlocker(permissionChecker: permissionService),
            hotkeyListener: GlobalHotkeyService(),
            screenDimmer: ScreenOverlayController(),
            permissionChecker: permissionService,
            preferencesStore: UserDefaultsPreferencesStore(),
            statsStore: SessionHistoryStore(),
            remarkEngine: CompanionRemarkEngine()
        )
    }

    public func startCleaning() {
        guard !state.isCleaning else { return }

        celebrationTask?.cancel()
        celebrationTask = nil

        let granted = permissionChecker.isAccessibilityGranted()
        isAccessibilityGranted = granted

        let requiresInputShield = preferences.lockKeyboard || preferences.lockPointer
        if requiresInputShield {
            guard granted else {
                lastErrorMessage = InputBlockerError.accessibilityPermissionDenied.localizedDescription
                currentRemark = remarkEngine.remark(for: .permissionNeeded)
                return
            }

            do {
                try inputBlocker.startBlocking(configuration: currentBlockerConfiguration())
            } catch {
                isAccessibilityGranted = permissionChecker.isAccessibilityGranted()
                lastErrorMessage = error.localizedDescription
                currentRemark = remarkEngine.remark(for: .permissionNeeded)
                return
            }
        } else if granted {
            // Even in screen-dim-only mode, attach the non-blocking tap when permitted
            // so the dual-Command 1.5s failsafe remains available.
            try? inputBlocker.startBlocking(configuration: currentBlockerConfiguration())
        }

        lastErrorMessage = nil
        activeBlockedKeystrokes = 0
        activeBlockedPointerEvents = 0
        activeElapsedSeconds = 0

        let startedAt = clock()
        state = .cleaning(startedAt: startedAt)

        if preferences.dimScreen {
            screenDimmer.show(state: currentOverlayHUDState())
            isScreenDimmed = true
        } else {
            isScreenDimmed = false
        }

        if preferences.enableCompanionRemarks {
            currentRemark = remarkEngine.remark(for: .starting)
        }

        startElapsedTimer(startedAt: startedAt)
    }

    public func stopCleaning() {
        guard case let .cleaning(startedAt) = state else { return }

        elapsedTimerTask?.cancel()
        elapsedTimerTask = nil

        inputBlocker.stopBlocking()
        screenDimmer.hide()
        isScreenDimmed = false

        let endedAt = clock()
        let session = CleaningSession(
            startedAt: startedAt,
            endedAt: endedAt,
            blockedKeystrokes: activeBlockedKeystrokes,
            blockedPointerEvents: activeBlockedPointerEvents
        )

        lifetimeStats = statsStore.record(session: session)
        state = .celebrating(lastSession: session)

        if preferences.enableCompanionRemarks {
            currentRemark = remarkEngine.remark(for: .completed(session: session))
        }

        scheduleCelebrationReset()
    }

    public func toggleCleaning() {
        if state.isCleaning {
            stopCleaning()
        } else {
            startCleaning()
        }
    }

    public func toggleScreenDimming() {
        guard state.isCleaning else { return }
        if screenDimmer.isVisible {
            screenDimmer.hide()
            isScreenDimmed = false
        } else {
            screenDimmer.show(state: currentOverlayHUDState())
            isScreenDimmed = true
        }
    }

    public func refreshPermissionStatus() {
        let previouslyGranted = isAccessibilityGranted
        let granted = permissionChecker.isAccessibilityGranted()
        isAccessibilityGranted = granted

        if granted {
            lastErrorMessage = nil
            if !previouslyGranted && state.isIdle && preferences.enableCompanionRemarks {
                currentRemark = remarkEngine.remark(for: .idle)
            }
        } else if state.isIdle && preferences.enableCompanionRemarks {
            currentRemark = remarkEngine.remark(for: .permissionNeeded)
        }
    }

    public func requestAccessibilityPermission() {
        let granted = permissionChecker.requestAccessibilityPermission()
        isAccessibilityGranted = granted
        if granted {
            lastErrorMessage = nil
            if state.isIdle && preferences.enableCompanionRemarks {
                currentRemark = remarkEngine.remark(for: .idle)
            }
        }
    }

    public func openAccessibilitySettings() {
        permissionChecker.openAccessibilitySettings()
    }

    public func updatePreferences(_ newPreferences: CleaningPreferences) {
        let validated = newPreferences.validated()
        let shortcutChanged = validated.shortcut != preferences.shortcut
        let remarksReEnabled = !preferences.enableCompanionRemarks && validated.enableCompanionRemarks

        preferences = validated
        preferencesStore.save(validated)

        if shortcutChanged {
            hotkeyListener.register(shortcut: validated.shortcut)
        }

        if state.isCleaning {
            if inputBlocker.isBlocking {
                inputBlocker.updateConfiguration(currentBlockerConfiguration())
            } else if (validated.lockKeyboard || validated.lockPointer) && isAccessibilityGranted {
                try? inputBlocker.startBlocking(configuration: currentBlockerConfiguration())
            }

            if validated.dimScreen {
                let hud = currentOverlayHUDState()
                if screenDimmer.isVisible {
                    screenDimmer.update(state: hud)
                } else {
                    screenDimmer.show(state: hud)
                }
                isScreenDimmed = true
            } else {
                screenDimmer.hide()
                isScreenDimmed = false
            }
        }

        if remarksReEnabled {
            refreshRemark()
        }
    }

    public func resetStats() {
        statsStore.reset()
        lifetimeStats = .empty
    }

    public func refreshRemark() {
        let context: RemarkContext
        switch state {
        case .idle:
            context = isAccessibilityGranted ? .idle : .permissionNeeded
        case .cleaning:
            context = .activeMilestone(
                elapsedSeconds: activeElapsedSeconds,
                blockedKeystrokes: activeBlockedKeystrokes,
                blockedPointerEvents: activeBlockedPointerEvents
            )
        case .celebrating(let session):
            context = .completed(session: session)
        }
        currentRemark = remarkEngine.remark(for: context)
    }

    public func handleBuddyTapped() {
        currentRemark = remarkEngine.remark(for: .tapped(state: state))
    }

    private func wireCallbacks() {
        inputBlocker.onUnlockTriggered = { [weak self] in
            self?.handleBlockerUnlock()
        }
        inputBlocker.onDimToggleTriggered = { [weak self] in
            self?.toggleScreenDimming()
        }
        inputBlocker.onInputBlocked = { [weak self] kind in
            self?.handleBlockedInput(kind)
        }
        hotkeyListener.onHotkeyTriggered = { [weak self] in
            self?.handleGlobalHotkey()
        }
    }

    private func handleBlockerUnlock() {
        guard state.isCleaning else { return }
        lastBlockerUnlockAt = clock()
        stopCleaning()
    }

    private func handleGlobalHotkey() {
        if let lastUnlock = lastBlockerUnlockAt,
           clock().timeIntervalSince(lastUnlock) < Self.hotkeyDuplicateSuppressionWindow {
            return
        }
        toggleCleaning()
    }

    private func handleBlockedInput(_ kind: BlockedInputKind) {
        guard state.isCleaning else { return }

        switch kind {
        case .keyboard:
            activeBlockedKeystrokes += 1
        case .pointer:
            activeBlockedPointerEvents += 1
        }

        lastInputPulseKind = kind.rawValue
        lastInputPulseID = UUID()

        if screenDimmer.isVisible {
            screenDimmer.update(state: currentOverlayHUDState())
        }

        let total = activeTotalBlockedInputs
        if preferences.enableCompanionRemarks && total > 0 && total % Self.inputBurstStep == 0 {
            currentRemark = remarkEngine.remark(
                for: .inputBurst(
                    blockedKeystrokes: activeBlockedKeystrokes,
                    blockedPointerEvents: activeBlockedPointerEvents
                )
            )
        }
    }

    private func startElapsedTimer(startedAt: Date) {
        elapsedTimerTask?.cancel()
        elapsedTimerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self, self.state.isCleaning else {
                    break
                }
                let elapsed = max(0, Int(self.clock().timeIntervalSince(startedAt)))
                self.activeElapsedSeconds = elapsed

                if self.screenDimmer.isVisible {
                    self.screenDimmer.update(state: self.currentOverlayHUDState())
                }

                if self.preferences.enableCompanionRemarks,
                   elapsed > 0,
                   elapsed % Self.milestoneIntervalSeconds == 0 {
                    self.currentRemark = self.remarkEngine.remark(
                        for: .activeMilestone(
                            elapsedSeconds: elapsed,
                            blockedKeystrokes: self.activeBlockedKeystrokes,
                            blockedPointerEvents: self.activeBlockedPointerEvents
                        )
                    )
                }
            }
        }
    }

    private func scheduleCelebrationReset() {
        celebrationTask?.cancel()
        let duration = celebrationDuration
        celebrationTask = Task { [weak self] in
            let nanoseconds = UInt64(max(0.05, duration) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled, let self, self.state.isCelebrating else {
                return
            }
            self.state = .idle
            if self.preferences.enableCompanionRemarks {
                self.currentRemark = self.remarkEngine.remark(
                    for: self.isAccessibilityGranted ? .idle : .permissionNeeded
                )
            }
        }
    }

    private func currentBlockerConfiguration() -> InputBlockerConfiguration {
        InputBlockerConfiguration(
            lockKeyboard: preferences.lockKeyboard,
            lockPointer: preferences.lockPointer,
            unlockShortcut: preferences.shortcut
        )
    }

    private func currentOverlayHUDState() -> OverlayHUDState {
        OverlayHUDState(
            shortcutDisplay: preferences.shortcut.displayString,
            elapsedSeconds: activeElapsedSeconds,
            blockedKeystrokes: activeBlockedKeystrokes,
            blockedPointerEvents: activeBlockedPointerEvents,
            showHint: preferences.showOverlayHint,
            opacity: preferences.screenDimOpacity
        )
    }
}
