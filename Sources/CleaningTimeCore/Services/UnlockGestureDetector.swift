import CoreGraphics
import Foundation

public enum UnlockEvaluation: Equatable, Sendable {
    case none
    case dualCommandHoldStarted(remainingDuration: TimeInterval)
    case dualCommandHoldCancelled
    case unlockByShortcut
    case toggleScreenDim
    case swallowShortcutKeyUp
    case unlockByDualCommand
}

/// Pure state machine that evaluates keyboard events for:
/// 1. The configured toggle/unlock keyboard shortcut.
/// 2. Plain Escape (keyCode 53) to toggle screen dimming while staying locked.
/// 3. The emergency failsafe: holding both Left Command (55) and Right Command (54) continuously.
public struct UnlockGestureDetector: Sendable {
    public static let escapeKeyCode: UInt16 = 53
    public static let leftCommandKeyCode: UInt16 = 55
    public static let rightCommandKeyCode: UInt16 = 54

    /// IOKit device-dependent modifier bit masks (IOKit/hidsystem/IOLLEvent.h).
    public static let leftCommandDeviceMask: UInt64 = 0x0000_0008
    public static let rightCommandDeviceMask: UInt64 = 0x0000_0010

    public private(set) var unlockShortcut: ShortcutConfiguration
    public private(set) var dualCommandHoldDuration: TimeInterval

    public private(set) var isLeftCommandHeld: Bool = false
    public private(set) var isRightCommandHeld: Bool = false
    public private(set) var bothHeldSince: Date?

    private var hasTriggeredCurrentHold: Bool = false
    private var swallowedControlKeyCode: UInt16?

    public init(
        unlockShortcut: ShortcutConfiguration,
        dualCommandHoldDuration: TimeInterval = InputBlockerConfiguration.defaultDualCommandHoldDuration
    ) {
        self.unlockShortcut = unlockShortcut
        self.dualCommandHoldDuration = max(0.2, dualCommandHoldDuration)
    }

    public var isBothCommandsHeld: Bool {
        isLeftCommandHeld && isRightCommandHeld
    }

    public mutating func updateConfiguration(
        shortcut: ShortcutConfiguration,
        dualCommandHoldDuration: TimeInterval
    ) {
        self.unlockShortcut = shortcut
        self.dualCommandHoldDuration = max(0.2, dualCommandHoldDuration)
    }

    public mutating func reset() {
        isLeftCommandHeld = false
        isRightCommandHeld = false
        bothHeldSince = nil
        hasTriggeredCurrentHold = false
        swallowedControlKeyCode = nil
    }

    public mutating func evaluateKeyDown(
        keyCode: UInt16,
        flags: CGEventFlags,
        isAutoRepeat: Bool = false,
        now: Date
    ) -> UnlockEvaluation {
        if unlockShortcut.matches(keyCode: keyCode, flags: flags) {
            swallowedControlKeyCode = keyCode
            resetDualCommandHold()
            return .unlockByShortcut
        }

        if keyCode == Self.escapeKeyCode,
           flags.intersection(ShortcutConfiguration.relevantModifierMask).isEmpty {
            swallowedControlKeyCode = keyCode
            return isAutoRepeat ? .swallowShortcutKeyUp : .toggleScreenDim
        }

        if checkDualCommandElapsed(now: now) {
            return .unlockByDualCommand
        }

        return .none
    }

    public mutating func evaluateKeyUp(keyCode: UInt16) -> UnlockEvaluation {
        if swallowedControlKeyCode == keyCode {
            swallowedControlKeyCode = nil
            return .swallowShortcutKeyUp
        }
        return .none
    }

    public mutating func evaluateFlagsChanged(
        keyCode: UInt16,
        flags: CGEventFlags,
        now: Date
    ) -> UnlockEvaluation {
        let rawFlags = flags.rawValue
        let hasDeviceBits = (rawFlags & (Self.leftCommandDeviceMask | Self.rightCommandDeviceMask)) != 0

        if !flags.contains(.maskCommand) {
            isLeftCommandHeld = false
            isRightCommandHeld = false
        } else if hasDeviceBits {
            isLeftCommandHeld = (rawFlags & Self.leftCommandDeviceMask) != 0
            isRightCommandHeld = (rawFlags & Self.rightCommandDeviceMask) != 0
        } else {
            if keyCode == Self.leftCommandKeyCode {
                isLeftCommandHeld.toggle()
            } else if keyCode == Self.rightCommandKeyCode {
                isRightCommandHeld.toggle()
            }
        }

        if isLeftCommandHeld && isRightCommandHeld {
            if bothHeldSince == nil {
                bothHeldSince = now
                hasTriggeredCurrentHold = false
                return .dualCommandHoldStarted(remainingDuration: dualCommandHoldDuration)
            }
            if checkDualCommandElapsed(now: now) {
                return .unlockByDualCommand
            }
            return .none
        } else {
            let wasHolding = bothHeldSince != nil
            resetDualCommandHold()
            return wasHolding ? .dualCommandHoldCancelled : .none
        }
    }

    public mutating func checkDualCommandElapsed(now: Date) -> Bool {
        guard isLeftCommandHeld,
              isRightCommandHeld,
              !hasTriggeredCurrentHold,
              let since = bothHeldSince else {
            return false
        }
        if now.timeIntervalSince(since) >= dualCommandHoldDuration {
            hasTriggeredCurrentHold = true
            return true
        }
        return false
    }

    private mutating func resetDualCommandHold() {
        bothHeldSince = nil
        hasTriggeredCurrentHold = false
    }
}
