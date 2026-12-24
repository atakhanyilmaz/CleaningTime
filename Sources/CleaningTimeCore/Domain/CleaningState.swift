import Foundation

public enum CleaningState: Equatable, Sendable {
    case idle
    case cleaning(startedAt: Date)
    case celebrating(lastSession: CleaningSession)

    public var isIdle: Bool {
        if case .idle = self { return true }
        return false
    }

    public var isCleaning: Bool {
        if case .cleaning = self { return true }
        return false
    }

    public var isCelebrating: Bool {
        if case .celebrating = self { return true }
        return false
    }
}
