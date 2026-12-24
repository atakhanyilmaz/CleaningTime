import Foundation
import Testing
@testable import CleaningTimeCore

@Suite("CompanionRemarkEngine")
struct CompanionRemarkEngineTests {
    @Test("All remark contexts produce non-empty English strings")
    func allContextsProduceNonEmptyEnglishRemarks() {
        let engine = CompanionRemarkEngine()
        let now = Date(timeIntervalSince1970: 5000)
        let session = CleaningSession(
            startedAt: now,
            endedAt: now.addingTimeInterval(22),
            blockedKeystrokes: 14,
            blockedPointerEvents: 3
        )
        let zeroSession = CleaningSession(
            startedAt: now,
            endedAt: now.addingTimeInterval(10),
            blockedKeystrokes: 0,
            blockedPointerEvents: 0
        )

        let contexts: [RemarkContext] = [
            .idle,
            .starting,
            .activeMilestone(elapsedSeconds: 30, blockedKeystrokes: 18, blockedPointerEvents: 4),
            .inputBurst(blockedKeystrokes: 25, blockedPointerEvents: 5),
            .completed(session: session),
            .completed(session: zeroSession),
            .tapped(state: .idle),
            .tapped(state: .cleaning(startedAt: now)),
            .tapped(state: .celebrating(lastSession: session)),
            .permissionNeeded
        ]

        for context in contexts {
            let text = engine.remark(for: context)
            #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @Test("Sequential remarks rotate across idle quips")
    func sequentialRemarksRotateAcrossIdleQuips() {
        let engine = CompanionRemarkEngine()
        let first = engine.remark(for: .idle)
        let second = engine.remark(for: .idle)
        #expect(first != second)
    }

    @Test("Custom RemarkStrategy injection overrides default behavior")
    func customStrategyInjectionOverridesBehavior() {
        struct CustomIdleStrategy: RemarkStrategy {
            func supports(_ context: RemarkContext) -> Bool {
                if case .idle = context { return true }
                return false
            }

            func generate(for context: RemarkContext, index: Int) -> String {
                "Custom idle #\(index)"
            }
        }

        let engine = CompanionRemarkEngine(strategies: [CustomIdleStrategy()])
        #expect(engine.remark(for: .idle) == "Custom idle #0")
        #expect(engine.remark(for: .idle) == "Custom idle #1")
    }
}
