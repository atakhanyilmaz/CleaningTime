import AppKit
import Carbon.HIToolbox
import CleaningTimeCore
import CoreGraphics
import SwiftUI

/// Interactive macOS keyboard shortcut recorder.
/// Captures a modifier + key combination via a local `NSEvent` monitor and validates it.
struct ShortcutRecorderView: View {
    let shortcut: ShortcutConfiguration
    let onChange: (ShortcutConfiguration) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var captureController = ShortcutCaptureController()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button(action: toggleRecording) {
                    HStack(spacing: 8) {
                        Image(systemName: captureController.isRecording ? "record.circle.fill" : "keyboard")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(
                                captureController.isRecording
                                    ? CleaningTheme.accent(for: colorScheme)
                                    : CleaningTheme.textSecondary(for: colorScheme)
                            )

                        Text(captureController.isRecording ? "Press shortcut…" : shortcut.displayString)
                            .font(
                                captureController.isRecording
                                    ? .system(size: 13, weight: .medium, design: .rounded)
                                    : .system(size: 13.5, weight: .semibold, design: .monospaced)
                            )
                            .foregroundStyle(
                                captureController.isRecording
                                    ? CleaningTheme.accent(for: colorScheme)
                                    : CleaningTheme.textPrimary(for: colorScheme)
                            )

                        Spacer()

                        Text(captureController.isRecording ? "Esc to cancel" : "Record Shortcut")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(CleaningTheme.textSecondary(for: colorScheme))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(CleaningTheme.pillFill(for: colorScheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                captureController.isRecording
                                    ? CleaningTheme.accent(for: colorScheme)
                                    : CleaningTheme.pillBorder(for: colorScheme),
                                lineWidth: captureController.isRecording ? 1.5 : 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .help("Click to record a new global shortcut")

                Button(action: resetToDefault) {
                    Text("Reset to \(ShortcutConfiguration.defaultShortcut.displayString)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(
                            shortcut == .defaultShortcut
                                ? CleaningTheme.textMuted(for: colorScheme)
                                : CleaningTheme.accent(for: colorScheme)
                        )
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(CleaningTheme.pillFill(for: colorScheme).opacity(0.65))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(CleaningTheme.pillBorder(for: colorScheme), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .disabled(shortcut == .defaultShortcut)
                .help("Restore default shortcut (\(ShortcutConfiguration.defaultShortcut.displayString))")
            }

            if let validationMessage = captureController.validationMessage {
                Label(validationMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(CleaningTheme.permissionAmber)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: captureController.isRecording)
        .animation(.easeInOut(duration: 0.2), value: captureController.validationMessage)
        .onDisappear {
            captureController.stopRecording()
        }
    }

    private func toggleRecording() {
        captureController.validationMessage = nil
        if captureController.isRecording {
            captureController.stopRecording()
        } else {
            captureController.startRecording { result in
                switch result {
                case .captured(let newShortcut):
                    captureController.validationMessage = nil
                    onChange(newShortcut)
                case .missingModifier:
                    captureController.validationMessage = "Include at least one modifier key (⌘, ⌥, ⌃, or ⇧)."
                case .cancelled:
                    captureController.validationMessage = nil
                }
            }
        }
    }

    private func resetToDefault() {
        captureController.stopRecording()
        captureController.validationMessage = nil
        onChange(.defaultShortcut)
    }
}

// MARK: - Local NSEvent Capture Controller

private enum ShortcutCaptureResult {
    case captured(ShortcutConfiguration)
    case missingModifier
    case cancelled
}

@MainActor
private final class ShortcutCaptureController: ObservableObject {
    @Published private(set) var isRecording = false
    @Published var validationMessage: String?

    nonisolated(unsafe) private var eventMonitor: Any?

    private static let modifierOnlyKeyCodes: Set<UInt16> = [
        UInt16(kVK_Command),
        UInt16(kVK_RightCommand),
        UInt16(kVK_Shift),
        UInt16(kVK_RightShift),
        UInt16(kVK_Option),
        UInt16(kVK_RightOption),
        UInt16(kVK_Control),
        UInt16(kVK_RightControl),
        UInt16(kVK_CapsLock),
        UInt16(kVK_Function)
    ]

    deinit {
        if let monitor = eventMonitor {
            nonisolated(unsafe) let capturedMonitor = monitor
            DispatchQueue.main.async {
                NSEvent.removeMonitor(capturedMonitor)
            }
        }
    }

    func startRecording(onResult: @escaping (ShortcutCaptureResult) -> Void) {
        stopRecording()
        isRecording = true

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let keyCode = event.keyCode

            if Self.modifierOnlyKeyCodes.contains(keyCode) {
                return nil
            }

            let cgFlags = Self.cgEventFlags(from: event.modifierFlags)

            // Bare Escape cancels recording cleanly.
            if keyCode == UInt16(kVK_Escape) && cgFlags.isEmpty {
                self.stopRecording()
                onResult(.cancelled)
                return nil
            }

            guard !cgFlags.isEmpty else {
                onResult(.missingModifier)
                return nil
            }

            let config = ShortcutConfiguration(keyCode: keyCode, modifiers: cgFlags)
            self.stopRecording()
            onResult(.captured(config))
            return nil
        }
    }

    func stopRecording() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        isRecording = false
    }

    private static func cgEventFlags(from modifierFlags: NSEvent.ModifierFlags) -> CGEventFlags {
        var flags: CGEventFlags = []
        if modifierFlags.contains(.command) { flags.insert(.maskCommand) }
        if modifierFlags.contains(.option) { flags.insert(.maskAlternate) }
        if modifierFlags.contains(.control) { flags.insert(.maskControl) }
        if modifierFlags.contains(.shift) { flags.insert(.maskShift) }
        return flags
    }
}
