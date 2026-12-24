import Foundation

public struct CleaningSession: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let duration: TimeInterval
    public let blockedKeystrokes: Int
    public let blockedPointerEvents: Int

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        duration: TimeInterval? = nil,
        blockedKeystrokes: Int,
        blockedPointerEvents: Int
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = max(0, duration ?? endedAt.timeIntervalSince(startedAt))
        self.blockedKeystrokes = max(0, blockedKeystrokes)
        self.blockedPointerEvents = max(0, blockedPointerEvents)
    }

    public var totalBlockedInputs: Int {
        blockedKeystrokes + blockedPointerEvents
    }
}

public struct LifetimeStats: Codable, Equatable, Sendable {
    public static let empty = LifetimeStats()

    public var totalSessions: Int
    public var totalDuration: TimeInterval
    public var totalBlockedKeystrokes: Int
    public var totalBlockedPointerEvents: Int

    public init(
        totalSessions: Int = 0,
        totalDuration: TimeInterval = 0,
        totalBlockedKeystrokes: Int = 0,
        totalBlockedPointerEvents: Int = 0
    ) {
        self.totalSessions = max(0, totalSessions)
        self.totalDuration = max(0, totalDuration)
        self.totalBlockedKeystrokes = max(0, totalBlockedKeystrokes)
        self.totalBlockedPointerEvents = max(0, totalBlockedPointerEvents)
    }

    public var totalBlockedInputs: Int {
        totalBlockedKeystrokes + totalBlockedPointerEvents
    }

    public func recording(_ session: CleaningSession) -> LifetimeStats {
        LifetimeStats(
            totalSessions: totalSessions + 1,
            totalDuration: totalDuration + max(0, session.duration),
            totalBlockedKeystrokes: totalBlockedKeystrokes + max(0, session.blockedKeystrokes),
            totalBlockedPointerEvents: totalBlockedPointerEvents + max(0, session.blockedPointerEvents)
        )
    }
}
