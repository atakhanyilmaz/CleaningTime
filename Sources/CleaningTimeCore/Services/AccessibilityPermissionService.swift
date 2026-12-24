import AppKit
import ApplicationServices
import Foundation

public final class AccessibilityPermissionService: PermissionChecking, Sendable {
    public static let accessibilitySettingsURLString =
        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"

    private static let promptOptionKey = "AXTrustedCheckOptionPrompt"

    public init() {}

    public func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    @discardableResult
    public func requestAccessibilityPermission() -> Bool {
        let options = [Self.promptOptionKey: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    public func openAccessibilitySettings() {
        guard let url = URL(string: Self.accessibilitySettingsURLString) else {
            return
        }
        if Thread.isMainThread {
            NSWorkspace.shared.open(url)
        } else {
            DispatchQueue.main.async {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
