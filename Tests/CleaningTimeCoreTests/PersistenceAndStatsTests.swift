import Foundation
import Testing
@testable import CleaningTimeCore

@Suite("Persistence and Stats")
struct PersistenceAndStatsTests {
    private func makeIsolatedDefaults() -> (suiteName: String, defaults: UserDefaults) {
        let suiteName = "com.cleaningtime.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (suiteName, defaults)
    }

    @Test("Preferences store defaults and round-trip save/load")
    func preferencesStoreDefaultsAndRoundTrip() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = UserDefaultsPreferencesStore(userDefaults: defaults)
        #expect(store.load() == .default)

        let customShortcut = ShortcutConfiguration(keyCode: 40, modifiers: [.maskCommand, .maskShift])
        let custom = CleaningPreferences(
            lockKeyboard: true,
            lockPointer: false,
            dimScreen: true,
            screenDimOpacity: 0.85,
            showOverlayHint: false,
            enableCompanionRemarks: false,
            shortcut: customShortcut
        )

        store.save(custom)
        #expect(store.load() == custom)
    }

    @Test("Preferences validation clamps opacity and rejects modifierless shortcut")
    func preferencesValidationClampsOpacityAndRejectsModifierlessShortcut() {
        let invalidShortcut = ShortcutConfiguration(keyCode: 37, modifiers: [])
        let raw = CleaningPreferences(
            screenDimOpacity: 0.10,
            shortcut: invalidShortcut
        )
        let validated = raw.validated()
        #expect(validated.screenDimOpacity == CleaningPreferences.minimumDimOpacity)
        #expect(validated.shortcut == .defaultShortcut)

        let tooHigh = CleaningPreferences(screenDimOpacity: 1.40)
        #expect(tooHigh.screenDimOpacity == CleaningPreferences.maximumDimOpacity)
    }

    @Test("SessionHistoryStore accumulates lifetime stats and resets cleanly")
    func sessionHistoryStoreAccumulatesStatsAndResets() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SessionHistoryStore(userDefaults: defaults)
        #expect(store.loadStats() == .empty)
        #expect(store.loadRecentSessions().isEmpty)

        let t0 = Date(timeIntervalSince1970: 10_000)
        let session1 = CleaningSession(
            startedAt: t0,
            endedAt: t0.addingTimeInterval(30),
            blockedKeystrokes: 12,
            blockedPointerEvents: 5
        )
        let session2 = CleaningSession(
            startedAt: t0.addingTimeInterval(100),
            endedAt: t0.addingTimeInterval(145),
            blockedKeystrokes: 20,
            blockedPointerEvents: 8
        )

        let after1 = store.record(session: session1)
        #expect(after1.totalSessions == 1)
        #expect(abs(after1.totalDuration - 30) < 0.001)
        #expect(after1.totalBlockedKeystrokes == 12)
        #expect(after1.totalBlockedPointerEvents == 5)
        #expect(after1.totalBlockedInputs == 17)

        let after2 = store.record(session: session2)
        #expect(after2.totalSessions == 2)
        #expect(abs(after2.totalDuration - 75) < 0.001)
        #expect(after2.totalBlockedKeystrokes == 32)
        #expect(after2.totalBlockedPointerEvents == 13)
        #expect(after2.totalBlockedInputs == 45)
        #expect(store.loadStats() == after2)
        #expect(store.loadRecentSessions().map(\.id) == [session2.id, session1.id])

        store.reset()
        #expect(store.loadStats() == .empty)
        #expect(store.loadRecentSessions().isEmpty)
    }
}
