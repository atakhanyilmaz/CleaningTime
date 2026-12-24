import Foundation
import Testing
@testable import CleaningTimeCore

@Suite("CleaningCoordinator")
@MainActor
struct CleaningCoordinatorTests {
    private func makeSUT(
        accessibilityGranted: Bool = true,
        preferences: CleaningPreferences = .default,
        celebrationDuration: TimeInterval = 0.08
    ) -> (
        coordinator: CleaningCoordinator,
        blocker: MockInputBlocker,
        hotkey: MockHotkeyListener,
        dimmer: MockScreenDimmer,
        permissions: MockPermissionChecker,
        preferencesStore: InMemoryPreferencesStore,
        statsStore: InMemoryStatsStore,
        remarks: RecordingRemarkEngine,
        clock: ManualClock
    ) {
        let blocker = MockInputBlocker()
        let hotkey = MockHotkeyListener()
        let dimmer = MockScreenDimmer()
        let permissions = MockPermissionChecker(granted: accessibilityGranted)
        let preferencesStore = InMemoryPreferencesStore(initial: preferences)
        let statsStore = InMemoryStatsStore()
        let remarks = RecordingRemarkEngine()
        let clock = ManualClock()

        let coordinator = CleaningCoordinator(
            inputBlocker: blocker,
            hotkeyListener: hotkey,
            screenDimmer: dimmer,
            permissionChecker: permissions,
            preferencesStore: preferencesStore,
            statsStore: statsStore,
            remarkEngine: remarks,
            celebrationDuration: celebrationDuration,
            clock: { clock.now() }
        )

        return (coordinator, blocker, hotkey, dimmer, permissions, preferencesStore, statsStore, remarks, clock)
    }

    @Test("Init loads preferences, registers hotkey, and sets permission state")
    func initLoadsPreferencesRegistersHotkeyAndSetsPermissionState() {
        let sut = makeSUT(accessibilityGranted: true)
        #expect(sut.coordinator.state == .idle)
        #expect(sut.coordinator.isAccessibilityGranted)
        #expect(sut.coordinator.currentRemark == "mock-idle")
        #expect(sut.hotkey.registeredShortcuts == [.defaultShortcut])
    }

    @Test("Start cleaning denied when Accessibility permission is missing")
    func startCleaningBlockedWhenAccessibilityPermissionDenied() {
        let sut = makeSUT(accessibilityGranted: false)
        #expect(sut.coordinator.currentRemark == "mock-permission")

        sut.coordinator.startCleaning()

        #expect(sut.coordinator.state == .idle)
        #expect(!sut.blocker.isBlocking)
        #expect(!sut.dimmer.isVisible)
        #expect(sut.coordinator.lastErrorMessage != nil)
    }

    @Test("Start cleaning succeeds in dim-only mode without Accessibility permission")
    func startCleaningSucceedsInDimOnlyModeWithoutAccessibilityPermission() {
        let dimOnlyPrefs = CleaningPreferences(
            lockKeyboard: false,
            lockPointer: false,
            dimScreen: true
        )
        let sut = makeSUT(accessibilityGranted: false, preferences: dimOnlyPrefs)

        sut.coordinator.startCleaning()

        #expect(sut.coordinator.state.isCleaning)
        #expect(!sut.blocker.isBlocking)
        #expect(sut.dimmer.isVisible)
        #expect(sut.coordinator.isScreenDimmed)
    }

    @Test("Full cleaning lifecycle records stats and auto-transitions to idle")
    func fullCleaningLifecycleStatsAccumulationAndAutoIdleTransition() async {
        let sut = makeSUT(accessibilityGranted: true, celebrationDuration: 0.08)

        sut.coordinator.startCleaning()
        #expect(sut.coordinator.state.isCleaning)
        #expect(sut.blocker.isBlocking)
        #expect(sut.dimmer.isVisible)
        #expect(sut.coordinator.currentRemark == "mock-starting")

        let initialPulseID = sut.coordinator.lastInputPulseID
        sut.blocker.simulateBlockedInput(.keyboard)
        #expect(sut.coordinator.activeBlockedKeystrokes == 1)
        #expect(sut.coordinator.lastInputPulseKind == "keyboard")
        #expect(sut.coordinator.lastInputPulseID != initialPulseID)

        sut.blocker.simulateBlockedInput(.pointer)
        #expect(sut.coordinator.activeBlockedPointerEvents == 1)
        #expect(sut.coordinator.lastInputPulseKind == "pointer")
        #expect(sut.coordinator.activeTotalBlockedInputs == 2)

        sut.clock.advance(by: 12)
        sut.coordinator.stopCleaning()

        guard case let .celebrating(session) = sut.coordinator.state else {
            Issue.record("Expected .celebrating state")
            return
        }
        #expect(abs(session.duration - 12) < 0.001)
        #expect(session.blockedKeystrokes == 1)
        #expect(session.blockedPointerEvents == 1)
        #expect(!sut.blocker.isBlocking)
        #expect(!sut.dimmer.isVisible)
        #expect(sut.coordinator.lifetimeStats.totalSessions == 1)
        #expect(sut.coordinator.lifetimeStats.totalBlockedInputs == 2)
        #expect(sut.coordinator.currentRemark == "mock-completed-2")

        try? await Task.sleep(for: .milliseconds(160))
        #expect(sut.coordinator.state == .idle)
    }

    @Test("Blocker unlock suppresses immediate duplicate global hotkey")
    func blockerUnlockSuppressesImmediateDuplicateGlobalHotkey() {
        let sut = makeSUT(accessibilityGranted: true)

        sut.hotkey.simulateHotkeyPress()
        #expect(sut.coordinator.state.isCleaning)

        sut.blocker.simulateUnlock()
        #expect(sut.coordinator.state.isCelebrating)

        sut.clock.advance(by: 0.05)
        sut.hotkey.simulateHotkeyPress()
        #expect(sut.coordinator.state.isCelebrating)

        sut.clock.advance(by: 0.50)
        sut.hotkey.simulateHotkeyPress()
        #expect(sut.coordinator.state.isCleaning)
    }

    @Test("Update preferences re-registers hotkey and updates active session")
    func updatePreferencesReRegistersHotkeyAndUpdatesActiveSession() {
        let sut = makeSUT(accessibilityGranted: true)
        sut.coordinator.startCleaning()

        let newShortcut = ShortcutConfiguration(keyCode: 40, modifiers: [.maskCommand, .maskShift])
        var updated = sut.coordinator.preferences
        updated.shortcut = newShortcut
        updated.lockPointer = false
        updated.screenDimOpacity = 1.0
        updated.showOverlayHint = false

        sut.coordinator.updatePreferences(updated)

        #expect(sut.preferencesStore.saveCallCount == 1)
        #expect(sut.hotkey.registeredShortcuts.last == newShortcut)
        #expect(sut.blocker.lastConfiguration?.unlockShortcut == newShortcut)
        #expect(sut.blocker.lastConfiguration?.lockPointer == false)
        #expect(sut.dimmer.updateStates.last?.opacity == 1.0)
        #expect(sut.dimmer.updateStates.last?.showHint == false)

        updated.dimScreen = false
        sut.coordinator.updatePreferences(updated)
        #expect(!sut.dimmer.isVisible)
        #expect(!sut.coordinator.isScreenDimmed)
    }

    @Test("Burst remark triggers at twenty blocked inputs")
    func burstRemarkTriggeredAtTwentyBlockedInputs() {
        let sut = makeSUT(accessibilityGranted: true)
        sut.coordinator.startCleaning()

        for _ in 0..<20 {
            sut.blocker.simulateBlockedInput(.keyboard)
        }

        #expect(sut.coordinator.activeBlockedKeystrokes == 20)
        #expect(sut.coordinator.currentRemark == "mock-burst-20")
    }

    @Test("Permission actions, buddy tap, and stats reset")
    func permissionActionsBuddyTapAndResetStats() {
        let sut = makeSUT(accessibilityGranted: false)

        sut.coordinator.openAccessibilitySettings()
        #expect(sut.permissions.openSettingsCallCount == 1)

        sut.permissions.requestResult = true
        sut.coordinator.requestAccessibilityPermission()
        #expect(sut.permissions.requestCallCount == 1)
        #expect(sut.coordinator.isAccessibilityGranted)
        #expect(sut.coordinator.currentRemark == "mock-idle")

        sut.coordinator.handleBuddyTapped()
        #expect(sut.coordinator.currentRemark == "mock-tapped-idle")

        sut.coordinator.startCleaning()
        sut.coordinator.stopCleaning()
        #expect(sut.coordinator.lifetimeStats.totalSessions == 1)

        sut.coordinator.resetStats()
        #expect(sut.coordinator.lifetimeStats == .empty)
        #expect(sut.statsStore.resetCallCount == 1)
    }

    @Test("Escape toggles screen darkness without unlocking or mutating saved preference")
    func escapeDimToggleTogglesScreenDarknessWithoutUnlockingOrMutatingPreference() {
        let sut = makeSUT(accessibilityGranted: true)
        sut.coordinator.startCleaning()
        #expect(sut.coordinator.state.isCleaning)
        #expect(sut.dimmer.isVisible)
        #expect(sut.coordinator.isScreenDimmed)

        sut.blocker.simulateDimToggle()
        #expect(sut.coordinator.state.isCleaning)
        #expect(sut.blocker.isBlocking)
        #expect(!sut.dimmer.isVisible)
        #expect(!sut.coordinator.isScreenDimmed)
        #expect(sut.coordinator.preferences.dimScreen)

        sut.blocker.simulateDimToggle()
        #expect(sut.coordinator.state.isCleaning)
        #expect(sut.dimmer.isVisible)
        #expect(sut.coordinator.isScreenDimmed)

        sut.coordinator.stopCleaning()
        #expect(!sut.coordinator.isScreenDimmed)
    }
}
