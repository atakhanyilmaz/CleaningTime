import Foundation

public final class SessionHistoryStore: SessionStatsStoring, @unchecked Sendable {
    public static let defaultStatsKey = "com.cleaningtime.lifetimeStats.v1"
    public static let defaultSessionsKey = "com.cleaningtime.recentSessions.v1"
    public static let maxStoredSessions = 50

    private let userDefaults: UserDefaults
    private let statsKey: String
    private let sessionsKey: String
    private let lock = NSLock()

    public init(
        userDefaults: UserDefaults = .standard,
        statsKey: String = SessionHistoryStore.defaultStatsKey,
        sessionsKey: String = SessionHistoryStore.defaultSessionsKey
    ) {
        self.userDefaults = userDefaults
        self.statsKey = statsKey
        self.sessionsKey = sessionsKey
    }

    public func loadStats() -> LifetimeStats {
        lock.withLock {
            loadStatsUnlocked()
        }
    }

    public func loadRecentSessions() -> [CleaningSession] {
        lock.withLock {
            loadSessionsUnlocked()
        }
    }

    @discardableResult
    public func record(session: CleaningSession) -> LifetimeStats {
        lock.withLock {
            let updatedStats = loadStatsUnlocked().recording(session)
            if let encodedStats = try? JSONEncoder().encode(updatedStats) {
                userDefaults.set(encodedStats, forKey: statsKey)
            }

            var sessions = loadSessionsUnlocked()
            sessions.insert(session, at: 0)
            if sessions.count > Self.maxStoredSessions {
                sessions = Array(sessions.prefix(Self.maxStoredSessions))
            }
            if let encodedSessions = try? JSONEncoder().encode(sessions) {
                userDefaults.set(encodedSessions, forKey: sessionsKey)
            }

            return updatedStats
        }
    }

    public func reset() {
        lock.withLock {
            userDefaults.removeObject(forKey: statsKey)
            userDefaults.removeObject(forKey: sessionsKey)
        }
    }

    private func loadStatsUnlocked() -> LifetimeStats {
        guard let data = userDefaults.data(forKey: statsKey),
              let decoded = try? JSONDecoder().decode(LifetimeStats.self, from: data) else {
            return .empty
        }
        return decoded
    }

    private func loadSessionsUnlocked() -> [CleaningSession] {
        guard let data = userDefaults.data(forKey: sessionsKey),
              let decoded = try? JSONDecoder().decode([CleaningSession].self, from: data) else {
            return []
        }
        return decoded
    }
}
