import CoreGraphics
import Foundation
import Testing
@testable import CleaningTimeCore

@Suite("UnlockGestureDetector")
struct UnlockGestureDetectorTests {
    @Test("Shortcut keyDown unlocks and swallows matching keyUp")
    func shortcutKeyDownUnlocksAndSwallowsMatchingKeyUp() {
        var detector = UnlockGestureDetector(unlockShortcut: .defaultShortcut)
        let now = Date(timeIntervalSince1970: 1000)

        let downEval = detector.evaluateKeyDown(
            keyCode: 37,
            flags: [.maskCommand, .maskAlternate],
            now: now
        )
        #expect(downEval == .unlockByShortcut)

        let upEval = detector.evaluateKeyUp(keyCode: 37)
        #expect(upEval == .swallowShortcutKeyUp)

        let secondUpEval = detector.evaluateKeyUp(keyCode: 37)
        #expect(secondUpEval == .none)
    }

    @Test("Dual Command hold with device flags unlocks after 1.5s once")
    func dualCommandHoldWithDeviceFlagsUnlocksAfterHoldDuration() {
        var detector = UnlockGestureDetector(
            unlockShortcut: .defaultShortcut,
            dualCommandHoldDuration: 1.5
        )
        let t0 = Date(timeIntervalSince1970: 2000)

        let leftOnlyFlags = CGEventFlags(
            rawValue: CGEventFlags.maskCommand.rawValue | UnlockGestureDetector.leftCommandDeviceMask
        )
        let eval1 = detector.evaluateFlagsChanged(
            keyCode: UnlockGestureDetector.leftCommandKeyCode,
            flags: leftOnlyFlags,
            now: t0
        )
        #expect(eval1 == .none)
        #expect(detector.isLeftCommandHeld)
        #expect(!detector.isRightCommandHeld)

        let bothFlags = CGEventFlags(
            rawValue: CGEventFlags.maskCommand.rawValue
                | UnlockGestureDetector.leftCommandDeviceMask
                | UnlockGestureDetector.rightCommandDeviceMask
        )
        let eval2 = detector.evaluateFlagsChanged(
            keyCode: UnlockGestureDetector.rightCommandKeyCode,
            flags: bothFlags,
            now: t0.addingTimeInterval(0.2)
        )
        #expect(eval2 == .dualCommandHoldStarted(remainingDuration: 1.5))
        #expect(detector.isBothCommandsHeld)

        let tooEarly = detector.checkDualCommandElapsed(now: t0.addingTimeInterval(1.2))
        let onTime = detector.checkDualCommandElapsed(now: t0.addingTimeInterval(1.7))
        let duplicateCheck = detector.checkDualCommandElapsed(now: t0.addingTimeInterval(2.5))
        #expect(!tooEarly)
        #expect(onTime)
        #expect(!duplicateCheck)
    }

    @Test("Dual Command hold cancels when released early")
    func dualCommandHoldCancelledWhenReleasedEarly() {
        var detector = UnlockGestureDetector(
            unlockShortcut: .defaultShortcut,
            dualCommandHoldDuration: 1.5
        )
        let t0 = Date(timeIntervalSince1970: 3000)

        let bothFlags = CGEventFlags(
            rawValue: CGEventFlags.maskCommand.rawValue
                | UnlockGestureDetector.leftCommandDeviceMask
                | UnlockGestureDetector.rightCommandDeviceMask
        )
        let startEval = detector.evaluateFlagsChanged(
            keyCode: UnlockGestureDetector.rightCommandKeyCode,
            flags: bothFlags,
            now: t0
        )
        #expect(startEval == .dualCommandHoldStarted(remainingDuration: 1.5))

        let leftOnlyFlags = CGEventFlags(
            rawValue: CGEventFlags.maskCommand.rawValue | UnlockGestureDetector.leftCommandDeviceMask
        )
        let cancelEval = detector.evaluateFlagsChanged(
            keyCode: UnlockGestureDetector.rightCommandKeyCode,
            flags: leftOnlyFlags,
            now: t0.addingTimeInterval(0.8)
        )
        #expect(cancelEval == .dualCommandHoldCancelled)
        #expect(!detector.isBothCommandsHeld)

        let elapsedAfterCancel = detector.checkDualCommandElapsed(now: t0.addingTimeInterval(3.0))
        #expect(!elapsedAfterCancel)
    }

    @Test("Dual Command fallback works without device mask bits")
    func dualCommandFallbackWithoutDeviceMaskBits() {
        var detector = UnlockGestureDetector(
            unlockShortcut: .defaultShortcut,
            dualCommandHoldDuration: 1.5
        )
        let t0 = Date(timeIntervalSince1970: 4000)

        let eval1 = detector.evaluateFlagsChanged(keyCode: 55, flags: .maskCommand, now: t0)
        #expect(eval1 == .none)

        let eval2 = detector.evaluateFlagsChanged(keyCode: 54, flags: .maskCommand, now: t0.addingTimeInterval(0.1))
        #expect(eval2 == .dualCommandHoldStarted(remainingDuration: 1.5))

        let unlocked = detector.checkDualCommandElapsed(now: t0.addingTimeInterval(1.65))
        #expect(unlocked)

        let releaseEval = detector.evaluateFlagsChanged(keyCode: 55, flags: [], now: t0.addingTimeInterval(2.0))
        #expect(releaseEval == .dualCommandHoldCancelled)
        #expect(!detector.isLeftCommandHeld)
        #expect(!detector.isRightCommandHeld)
    }

    @Test("Dynamic shortcut update switches matching combo")
    func dynamicShortcutUpdate() {
        var detector = UnlockGestureDetector(unlockShortcut: .defaultShortcut)
        let newShortcut = ShortcutConfiguration(keyCode: 40, modifiers: [.maskCommand, .maskShift])
        detector.updateConfiguration(shortcut: newShortcut, dualCommandHoldDuration: 1.5)

        let now = Date()
        let oldEval = detector.evaluateKeyDown(keyCode: 37, flags: [.maskCommand, .maskAlternate], now: now)
        let newEval = detector.evaluateKeyDown(keyCode: 40, flags: [.maskCommand, .maskShift], now: now)
        #expect(oldEval == .none)
        #expect(newEval == .unlockByShortcut)
    }

    @Test("Plain Escape toggles screen dim, suppresses repeat, and swallows keyUp")
    func plainEscapeTogglesScreenDimSwallowsRepeatAndSwallowsKeyUp() {
        var detector = UnlockGestureDetector(unlockShortcut: .defaultShortcut)
        let now = Date()

        let escDown = detector.evaluateKeyDown(
            keyCode: UnlockGestureDetector.escapeKeyCode,
            flags: [],
            isAutoRepeat: false,
            now: now
        )
        #expect(escDown == .toggleScreenDim)

        let escRepeat = detector.evaluateKeyDown(
            keyCode: UnlockGestureDetector.escapeKeyCode,
            flags: [],
            isAutoRepeat: true,
            now: now
        )
        #expect(escRepeat == .swallowShortcutKeyUp)

        let escUp = detector.evaluateKeyUp(keyCode: UnlockGestureDetector.escapeKeyCode)
        #expect(escUp == .swallowShortcutKeyUp)

        let cmdEsc = detector.evaluateKeyDown(
            keyCode: UnlockGestureDetector.escapeKeyCode,
            flags: [.maskCommand],
            now: now
        )
        #expect(cmdEsc == .none)
    }

    @Test("Unlock shortcut takes precedence over Escape when configured with Escape")
    func unlockShortcutTakesPrecedenceOverEscapeWhenConfigured() {
        let cmdEsc = ShortcutConfiguration(keyCode: UnlockGestureDetector.escapeKeyCode, modifiers: [.maskCommand])
        var detector = UnlockGestureDetector(unlockShortcut: cmdEsc)

        let eval = detector.evaluateKeyDown(
            keyCode: UnlockGestureDetector.escapeKeyCode,
            flags: [.maskCommand],
            now: Date()
        )
        #expect(eval == .unlockByShortcut)
    }
}
