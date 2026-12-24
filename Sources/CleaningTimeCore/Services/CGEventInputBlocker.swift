import ApplicationServices
import CoreGraphics
import Foundation

public final class CGEventInputBlocker: InputBlocking, @unchecked Sendable {
    private static let systemDefinedEventRawValue: UInt32 = 14
    private static let pointerMoveNotificationInterval: TimeInterval = 0.14

    private let lock = NSLock()
    private let timerQueue = DispatchQueue(
        label: "com.cleaningtime.dual-command-timer",
        qos: .userInteractive
    )
    private let permissionChecker: any PermissionChecking

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var configuration: InputBlockerConfiguration
    private var gestureDetector: UnlockGestureDetector
    private var dualCommandTimer: DispatchWorkItem?
    private var lastPointerMoveNotification: Date = .distantPast

    private var _onUnlockTriggered: (@MainActor @Sendable () -> Void)?
    private var _onDimToggleTriggered: (@MainActor @Sendable () -> Void)?
    private var _onInputBlocked: (@MainActor @Sendable (BlockedInputKind) -> Void)?

    public init(permissionChecker: any PermissionChecking = AccessibilityPermissionService()) {
        self.permissionChecker = permissionChecker
        let initialConfig = InputBlockerConfiguration(
            lockKeyboard: true,
            lockPointer: true,
            unlockShortcut: .defaultShortcut
        )
        self.configuration = initialConfig
        self.gestureDetector = UnlockGestureDetector(
            unlockShortcut: initialConfig.unlockShortcut,
            dualCommandHoldDuration: initialConfig.dualCommandHoldDuration
        )
    }

    deinit {
        stopBlocking()
    }

    public var isBlocking: Bool {
        lock.withLock { eventTap != nil }
    }

    public var onUnlockTriggered: (@MainActor @Sendable () -> Void)? {
        get { lock.withLock { _onUnlockTriggered } }
        set { lock.withLock { _onUnlockTriggered = newValue } }
    }

    public var onDimToggleTriggered: (@MainActor @Sendable () -> Void)? {
        get { lock.withLock { _onDimToggleTriggered } }
        set { lock.withLock { _onDimToggleTriggered = newValue } }
    }

    public var onInputBlocked: (@MainActor @Sendable (BlockedInputKind) -> Void)? {
        get { lock.withLock { _onInputBlocked } }
        set { lock.withLock { _onInputBlocked = newValue } }
    }

    public func startBlocking(configuration: InputBlockerConfiguration) throws {
        guard permissionChecker.isAccessibilityGranted() else {
            throw InputBlockerError.accessibilityPermissionDenied
        }

        stopBlocking()

        let mask = Self.buildEventMask()
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: Self.eventTapCallback,
            userInfo: userInfo
        ) else {
            throw InputBlockerError.eventTapCreationFailed
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            throw InputBlockerError.eventTapCreationFailed
        }

        lock.withLock {
            self.configuration = configuration
            self.gestureDetector = UnlockGestureDetector(
                unlockShortcut: configuration.unlockShortcut,
                dualCommandHoldDuration: configuration.dualCommandHoldDuration
            )
            self.eventTap = tap
            self.runLoopSource = source
            self.lastPointerMoveNotification = .distantPast
        }

        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    public func updateConfiguration(_ configuration: InputBlockerConfiguration) {
        lock.withLock {
            self.configuration = configuration
            self.gestureDetector.updateConfiguration(
                shortcut: configuration.unlockShortcut,
                dualCommandHoldDuration: configuration.dualCommandHoldDuration
            )
        }
    }

    public func stopBlocking() {
        let (tap, source, timer) = lock.withLock {
            let oldTap = self.eventTap
            let oldSource = self.runLoopSource
            let oldTimer = self.dualCommandTimer
            self.eventTap = nil
            self.runLoopSource = nil
            self.dualCommandTimer = nil
            self.gestureDetector.reset()
            return (oldTap, oldSource, oldTimer)
        }

        timer?.cancel()

        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap {
            CFMachPortInvalidate(tap)
        }
    }

    private static func buildEventMask() -> CGEventMask {
        let eventTypes: [CGEventType] = [
            .keyDown,
            .keyUp,
            .flagsChanged,
            .leftMouseDown,
            .leftMouseUp,
            .rightMouseDown,
            .rightMouseUp,
            .otherMouseDown,
            .otherMouseUp,
            .mouseMoved,
            .leftMouseDragged,
            .rightMouseDragged,
            .otherMouseDragged,
            .scrollWheel
        ]

        var mask: CGEventMask = 0
        for type in eventTypes {
            mask |= (CGEventMask(1) << type.rawValue)
        }
        mask |= (CGEventMask(1) << CGEventMask(systemDefinedEventRawValue))
        return mask
    }

    private static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }
        let blocker = Unmanaged<CGEventInputBlocker>.fromOpaque(userInfo).takeUnretainedValue()
        return blocker.handleEvent(type: type, event: event)
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            let tap = lock.withLock { self.eventTap }
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        if type == .keyDown || type == .keyUp || type == .flagsChanged {
            return handleKeyboardEvent(type: type, event: event)
        }

        if type.rawValue == Self.systemDefinedEventRawValue {
            let shouldBlock = lock.withLock { configuration.lockKeyboard }
            if shouldBlock {
                notifyBlockedInput(.keyboard)
                return nil
            }
            return Unmanaged.passUnretained(event)
        }

        if Self.isPointerEvent(type) {
            return handlePointerEvent(type: type, event: event)
        }

        return Unmanaged.passUnretained(event)
    }

    private func handleKeyboardEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        let isAutoRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        let now = Date()

        let (evaluation, lockKeyboard): (UnlockEvaluation, Bool) = lock.withLock {
            let result: UnlockEvaluation
            switch type {
            case .keyDown:
                result = gestureDetector.evaluateKeyDown(
                    keyCode: keyCode,
                    flags: flags,
                    isAutoRepeat: isAutoRepeat,
                    now: now
                )
            case .keyUp:
                result = gestureDetector.evaluateKeyUp(keyCode: keyCode)
            case .flagsChanged:
                result = gestureDetector.evaluateFlagsChanged(keyCode: keyCode, flags: flags, now: now)
            default:
                result = .none
            }
            return (result, configuration.lockKeyboard)
        }

        switch evaluation {
        case .unlockByShortcut:
            cancelDualCommandTimer()
            triggerUnlock()
            return nil
        case .toggleScreenDim:
            triggerDimToggle()
            return nil
        case .swallowShortcutKeyUp:
            return nil
        case .dualCommandHoldStarted(let remainingDuration):
            scheduleDualCommandTimer(after: remainingDuration)
        case .dualCommandHoldCancelled:
            cancelDualCommandTimer()
        case .unlockByDualCommand:
            cancelDualCommandTimer()
            triggerUnlock()
            return nil
        case .none:
            break
        }

        if lockKeyboard {
            if type == .keyDown && !isAutoRepeat {
                notifyBlockedInput(.keyboard)
            }
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func handlePointerEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let shouldBlock: Bool = lock.withLock { configuration.lockPointer }
        guard shouldBlock else {
            return Unmanaged.passUnretained(event)
        }

        let isClick = (type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown)
        let shouldNotify: Bool
        if isClick {
            shouldNotify = true
        } else {
            let now = Date()
            shouldNotify = lock.withLock {
                if now.timeIntervalSince(lastPointerMoveNotification) >= Self.pointerMoveNotificationInterval {
                    lastPointerMoveNotification = now
                    return true
                }
                return false
            }
        }

        if shouldNotify {
            notifyBlockedInput(.pointer)
        }

        return nil
    }

    private func scheduleDualCommandTimer(after duration: TimeInterval) {
        cancelDualCommandTimer()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let shouldUnlock = self.lock.withLock { () -> Bool in
                guard self.eventTap != nil else { return false }
                // Add tiny 15ms slack to accommodate dispatch timer jitter.
                return self.gestureDetector.checkDualCommandElapsed(
                    now: Date().addingTimeInterval(0.015)
                )
            }
            if shouldUnlock {
                self.triggerUnlock()
            }
        }

        lock.withLock {
            self.dualCommandTimer = workItem
        }
        timerQueue.asyncAfter(deadline: .now() + duration, execute: workItem)
    }

    private func cancelDualCommandTimer() {
        let timer = lock.withLock { () -> DispatchWorkItem? in
            let current = self.dualCommandTimer
            self.dualCommandTimer = nil
            return current
        }
        timer?.cancel()
    }

    private func triggerUnlock() {
        let handler = lock.withLock { _onUnlockTriggered }
        guard let handler else { return }
        Task { @MainActor in
            handler()
        }
    }

    private func triggerDimToggle() {
        let handler = lock.withLock { _onDimToggleTriggered }
        guard let handler else { return }
        Task { @MainActor in
            handler()
        }
    }

    private func notifyBlockedInput(_ kind: BlockedInputKind) {
        let handler = lock.withLock { _onInputBlocked }
        guard let handler else { return }
        Task { @MainActor in
            handler(kind)
        }
    }

    private static func isPointerEvent(_ type: CGEventType) -> Bool {
        switch type {
        case .leftMouseDown,
             .leftMouseUp,
             .rightMouseDown,
             .rightMouseUp,
             .otherMouseDown,
             .otherMouseUp,
             .mouseMoved,
             .leftMouseDragged,
             .rightMouseDragged,
             .otherMouseDragged,
             .scrollWheel:
            return true
        default:
            return false
        }
    }
}
