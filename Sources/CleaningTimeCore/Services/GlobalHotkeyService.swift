import AppKit
import Carbon.HIToolbox
import Foundation

public final class GlobalHotkeyService: HotkeyListening, @unchecked Sendable {
    private static let hotKeySignature: OSType = 0x434C_4E54 // 'CLNT'
    private static let hotKeyIdentifier: UInt32 = 1

    private let lock = NSLock()
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var registeredShortcut: ShortcutConfiguration?
    private var _onHotkeyTriggered: (@MainActor @Sendable () -> Void)?

    public init() {}

    deinit {
        unregister()
    }

    public var onHotkeyTriggered: (@MainActor @Sendable () -> Void)? {
        get { lock.withLock { _onHotkeyTriggered } }
        set { lock.withLock { _onHotkeyTriggered = newValue } }
    }

    public func register(shortcut: ShortcutConfiguration) {
        guard shortcut.hasModifier else { return }

        unregister()

        lock.withLock {
            registeredShortcut = shortcut
        }

        if registerCarbonHotKey(shortcut: shortcut) {
            return
        }

        installFallbackMonitors(shortcut: shortcut)
    }

    public func unregister() {
        let (hotKey, handler, globalMon, localMon) = lock.withLock {
            let currentHotKey = hotKeyRef
            let currentHandler = eventHandlerRef
            let currentGlobal = globalMonitor
            let currentLocal = localMonitor
            hotKeyRef = nil
            eventHandlerRef = nil
            globalMonitor = nil
            localMonitor = nil
            registeredShortcut = nil
            return (currentHotKey, currentHandler, currentGlobal, currentLocal)
        }

        if let hotKey {
            UnregisterEventHotKey(hotKey)
        }
        if let handler {
            RemoveEventHandler(handler)
        }
        if let globalMon {
            NSEvent.removeMonitor(globalMon)
        }
        if let localMon {
            NSEvent.removeMonitor(localMon)
        }
    }

    private func registerCarbonHotKey(shortcut: ShortcutConfiguration) -> Bool {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        var installedHandler: EventHandlerRef?
        let userData = Unmanaged.passUnretained(self).toOpaque()

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.carbonEventHandler,
            1,
            &eventSpec,
            userData,
            &installedHandler
        )

        guard installStatus == noErr, let installedHandler else {
            return false
        }

        let hotKeyID = EventHotKeyID(
            signature: Self.hotKeySignature,
            id: Self.hotKeyIdentifier
        )

        var registeredRef: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            UInt32(shortcut.keyCode),
            shortcut.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &registeredRef
        )

        guard registerStatus == noErr, let registeredRef else {
            RemoveEventHandler(installedHandler)
            return false
        }

        lock.withLock {
            self.eventHandlerRef = installedHandler
            self.hotKeyRef = registeredRef
        }
        return true
    }

    private func installFallbackMonitors(shortcut: ShortcutConfiguration) {
        let global = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleMonitorEvent(event, expected: shortcut)
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if self.matchesEvent(event, expected: shortcut) {
                self.fireTriggered()
                return nil
            }
            return event
        }

        lock.withLock {
            self.globalMonitor = global
            self.localMonitor = local
        }
    }

    private func handleMonitorEvent(_ event: NSEvent, expected: ShortcutConfiguration) {
        if matchesEvent(event, expected: expected) {
            fireTriggered()
        }
    }

    private func matchesEvent(_ event: NSEvent, expected: ShortcutConfiguration) -> Bool {
        let cgFlags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
        return expected.matches(keyCode: event.keyCode, flags: cgFlags)
    }

    private static let carbonEventHandler: EventHandlerUPP = { _, eventRef, userData in
        guard let eventRef, let userData else {
            return OSStatus(eventNotHandledErr)
        }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            eventRef,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )

        guard status == noErr,
              hotKeyID.signature == GlobalHotkeyService.hotKeySignature,
              hotKeyID.id == GlobalHotkeyService.hotKeyIdentifier else {
            return OSStatus(eventNotHandledErr)
        }

        let service = Unmanaged<GlobalHotkeyService>.fromOpaque(userData).takeUnretainedValue()
        service.fireTriggered()
        return noErr
    }

    private func fireTriggered() {
        let handler = lock.withLock { _onHotkeyTriggered }
        guard let handler else { return }
        Task { @MainActor in
            handler()
        }
    }
}
