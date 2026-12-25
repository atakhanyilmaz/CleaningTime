import Foundation

public protocol RemarkStrategy: Sendable {
    func supports(_ context: RemarkContext) -> Bool
    func generate(for context: RemarkContext, index: Int) -> String
}

public struct IdleRemarkStrategy: RemarkStrategy {
    private let quips: [String] = [
        "Microfiber cloth ready! Lock your keys and let's make your Mac shine.",
        "Spot a smudge? Hit Start Cleaning — I'll guard every single key!",
        "Zero accidental messages on my watch. Ready for polish duty!",
        "Keys looking dusty? Lock 'em down and wipe fearlessly!",
        "Dust and fingerprints don't stand a chance. Ready whenever you are!"
    ]

    public init() {}

    public func supports(_ context: RemarkContext) -> Bool {
        if case .idle = context { return true }
        return false
    }

    public func generate(for context: RemarkContext, index: Int) -> String {
        quips[abs(index) % quips.count]
    }
}

public struct StartingRemarkStrategy: RemarkStrategy {
    private let quips: [String] = [
        "Shields up! Scrub away — your keys can't touch a thing.",
        "Input locked. Time to make that MacBook sparkle.",
        "Go ahead, wipe right across the keyboard. I've got this.",
        "All keys safely neutralized. Polish to perfection!"
    ]

    public init() {}

    public func supports(_ context: RemarkContext) -> Bool {
        if case .starting = context { return true }
        return false
    }

    public func generate(for context: RemarkContext, index: Int) -> String {
        quips[abs(index) % quips.count]
    }
}

public struct ActiveMilestoneRemarkStrategy: RemarkStrategy {
    public init() {}

    public func supports(_ context: RemarkContext) -> Bool {
        if case .activeMilestone = context { return true }
        return false
    }

    public func generate(for context: RemarkContext, index: Int) -> String {
        guard case let .activeMilestone(elapsedSeconds, blockedKeystrokes, blockedPointerEvents) = context else {
            return "Shields holding steady — keep wiping!"
        }
        let total = blockedKeystrokes + blockedPointerEvents
        let templates: [String] = [
            "Looking spotless! \(total) stray inputs safely deflected so far.",
            "\(elapsedSeconds)s of fearless wiping — not a single typo escaped.",
            "Steady scrub! Blocked \(blockedKeystrokes) key presses and \(blockedPointerEvents) trackpad touches.",
            "Crystal clear progress. Your keyboard is in good hands!"
        ]
        return templates[abs(index) % templates.count]
    }
}

public struct InputBurstRemarkStrategy: RemarkStrategy {
    public init() {}

    public func supports(_ context: RemarkContext) -> Bool {
        if case .inputBurst = context { return true }
        return false
    }

    public func generate(for context: RemarkContext, index: Int) -> String {
        guard case let .inputBurst(blockedKeystrokes, blockedPointerEvents) = context else {
            return "Heavy scrubbing detected — shields holding strong!"
        }
        let total = blockedKeystrokes + blockedPointerEvents
        let templates: [String] = [
            "Whoa, power scrub! \(total) phantom inputs caught mid-air.",
            "Your cloth just tried to write a novel — \(blockedKeystrokes) keys blocked!",
            "Nice polish! \(total) accidental clicks and keystrokes stopped cold.",
            "That was a serious wipe-down — \(total) stray inputs neutralized."
        ]
        return templates[abs(index) % templates.count]
    }
}

public struct CompletionRemarkStrategy: RemarkStrategy {
    public init() {}

    public func supports(_ context: RemarkContext) -> Bool {
        if case .completed = context { return true }
        return false
    }

    public func generate(for context: RemarkContext, index: Int) -> String {
        guard case let .completed(session) = context else {
            return "Sparkling clean! You're all set."
        }
        let total = session.totalBlockedInputs
        let seconds = max(1, Int(session.duration.rounded()))
        let durationLabel = seconds >= 60
            ? "\(seconds / 60)m \(seconds % 60)s"
            : "\(seconds)s"

        if total == 0 {
            let zeroQuips = [
                "Sparkling clean in \(durationLabel)! Light touch, spotless Mac.",
                "Fresh display and gleaming keys in \(durationLabel). Nicely done!"
            ]
            return zeroQuips[abs(index) % zeroQuips.count]
        }

        let templates = [
            "Sparkling clean! \(total) stray inputs blocked in \(durationLabel).",
            "Fresh keyboard, zero accidental emails — \(total) inputs safely caught!",
            "Mission accomplished in \(durationLabel)! Deflected \(total) phantom presses."
        ]
        return templates[abs(index) % templates.count]
    }
}

public struct BuddyTappedRemarkStrategy: RemarkStrategy {
    public init() {}

    public func supports(_ context: RemarkContext) -> Bool {
        if case .tapped = context { return true }
        return false
    }

    public func generate(for context: RemarkContext, index: Int) -> String {
        guard case let .tapped(state) = context else {
            return "Hey there! Ready for a quick polish?"
        }
        let quips: [String]
        switch state {
        case .idle:
            quips = [
                "Hehe, ready for smudge duty! Grab your microfiber cloth~",
                "Reporting for sparkle service! Just click Start Cleaning.",
                "Pro tip: 100% darkness makes tiny dust specks super easy to spot!",
                "Hold both ⌘ keys for 1.5s anytime as an emergency unlock."
            ]
        case .cleaning:
            quips = [
                "Leave the keys to me — not a single typo is getting past my barrier!",
                "Barrier at 100%! Polish every corner with confidence.",
                "Wipe away! Every stray click and keystroke is safely blocked."
            ]
        case .celebrating:
            quips = [
                "Ta-da! Look at that gleaming, spotless finish!",
                "Mission complete! Your Mac looks sparkling brand new!"
            ]
        }
        return quips[abs(index) % quips.count]
    }
}

public struct PermissionNeededRemarkStrategy: RemarkStrategy {
    public init() {}

    public func supports(_ context: RemarkContext) -> Bool {
        if case .permissionNeeded = context { return true }
        return false
    }

    public func generate(for context: RemarkContext, index: Int) -> String {
        "Grant Accessibility access so I can shield your keyboard and trackpad."
    }
}

public final class CompanionRemarkEngine: CompanionMessaging, @unchecked Sendable {
    private let strategies: [any RemarkStrategy]
    private let lock = NSLock()
    private var counter: Int = 0

    public init(strategies: [any RemarkStrategy]? = nil) {
        self.strategies = strategies ?? [
            IdleRemarkStrategy(),
            StartingRemarkStrategy(),
            ActiveMilestoneRemarkStrategy(),
            InputBurstRemarkStrategy(),
            CompletionRemarkStrategy(),
            BuddyTappedRemarkStrategy(),
            PermissionNeededRemarkStrategy()
        ]
    }

    public func remark(for context: RemarkContext) -> String {
        let index = lock.withLock { () -> Int in
            let current = counter
            counter &+= 1
            return current
        }

        if let strategy = strategies.first(where: { $0.supports(context) }) {
            return strategy.generate(for: context, index: index)
        }
        return "Ready to make your Mac sparkle!"
    }
}
