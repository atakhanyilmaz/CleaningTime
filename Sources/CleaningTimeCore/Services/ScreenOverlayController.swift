import AppKit
import Foundation

@MainActor
public final class ScreenOverlayController: ScreenDimming {
    private var windows: [OverlayWindow] = []
    private var currentState: OverlayHUDState?
    private var screenObserverTask: Task<Void, Never>?
    private var visibilityGeneration: UInt64 = 0

    public private(set) var isVisible: Bool = false

    public init() {
        screenObserverTask = Task { @MainActor [weak self] in
            let stream = NotificationCenter.default.notifications(
                named: NSApplication.didChangeScreenParametersNotification
            )
            for await _ in stream {
                guard !Task.isCancelled else { break }
                self?.handleScreenParametersChanged()
            }
        }
    }

    deinit {
        screenObserverTask?.cancel()
    }

    public func show(state: OverlayHUDState) {
        visibilityGeneration &+= 1
        currentState = state
        isVisible = true

        rebuildWindowsIfNeeded(for: state)
        apply(state: state)

        for window in windows {
            window.orderFrontRegardless()
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.24
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            for window in windows {
                window.animator().alphaValue = 1.0
            }
        }
    }

    public func update(state: OverlayHUDState) {
        currentState = state
        guard isVisible else { return }

        rebuildWindowsIfNeeded(for: state)
        apply(state: state)
    }

    public func hide() {
        visibilityGeneration &+= 1
        let activeGeneration = visibilityGeneration
        isVisible = false
        currentState = nil

        let windowsToDismiss = windows
        guard !windowsToDismiss.isEmpty else { return }

        NSAnimationContext.runAnimationGroup(
            { context in
                context.duration = 0.20
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                for window in windowsToDismiss {
                    window.animator().alphaValue = 0.0
                }
            },
            completionHandler: { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self, self.visibilityGeneration == activeGeneration else {
                        return
                    }
                    for window in windowsToDismiss {
                        window.orderOut(nil)
                    }
                    self.windows.removeAll()
                }
            }
        )
    }

    private func handleScreenParametersChanged() {
        guard isVisible, let state = currentState else { return }
        teardownWindowsImmediately()
        rebuildWindowsIfNeeded(for: state)
        apply(state: state)
        for window in windows {
            window.alphaValue = 1.0
            window.orderFrontRegardless()
        }
    }

    private func rebuildWindowsIfNeeded(for state: OverlayHUDState) {
        let screens = NSScreen.screens
        let framesMatch = windows.count == screens.count &&
            zip(windows, screens).allSatisfy { $0.frame == $1.frame }

        guard !framesMatch else { return }

        teardownWindowsImmediately()

        windows = screens.map { screen in
            let window = OverlayWindow(screen: screen)
            window.alphaValue = 0.0
            window.updateHUD(state: state)
            return window
        }
    }

    private func apply(state: OverlayHUDState) {
        for window in windows {
            window.updateHUD(state: state)
        }
    }

    private func teardownWindowsImmediately() {
        for window in windows {
            window.orderOut(nil)
        }
        windows.removeAll()
    }
}

@MainActor
private final class OverlayWindow: NSWindow {
    private let overlayView: OverlayContentView

    init(screen: NSScreen) {
        self.overlayView = OverlayContentView(frame: CGRect(origin: .zero, size: screen.frame.size))
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        self.setFrame(screen.frame, display: true)
        self.level = .screenSaver
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.ignoresMouseEvents = true
        self.isReleasedWhenClosed = false
        self.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        self.contentView = overlayView
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func updateHUD(state: OverlayHUDState) {
        overlayView.apply(state: state)
    }
}

@MainActor
private final class OverlayContentView: NSView {
    private let backdropView = NSView()
    private let pillContainer = NSView()
    private let statusLabel = NSTextField(labelWithString: "")
    private let shortcutLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func apply(state: OverlayHUDState) {
        backdropView.layer?.backgroundColor = NSColor.black
            .withAlphaComponent(CGFloat(state.opacity))
            .cgColor

        pillContainer.isHidden = !state.showHint

        let elapsedText = Self.formatElapsed(state.elapsedSeconds)
        let blockedCount = state.totalBlockedInputs
        let blockedWord = blockedCount == 1 ? "input" : "inputs"

        statusLabel.stringValue = "✦ Cleaning Active  ·  \(elapsedText)  ·  \(blockedCount) \(blockedWord) blocked"
        shortcutLabel.stringValue = "Esc: toggle darkness  ·  \(state.shortcutDisplay): unlock  ·  Hold both ⌘ (1.5s): emergency unlock"
    }

    private func setupViews() {
        backdropView.translatesAutoresizingMaskIntoConstraints = false
        backdropView.wantsLayer = true
        backdropView.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.96).cgColor
        addSubview(backdropView)

        pillContainer.translatesAutoresizingMaskIntoConstraints = false
        pillContainer.wantsLayer = true
        pillContainer.layer?.backgroundColor = NSColor(
            calibratedRed: 0.11,
            green: 0.08,
            blue: 0.20,
            alpha: 0.88
        ).cgColor
        pillContainer.layer?.cornerRadius = 18
        pillContainer.layer?.borderWidth = 1
        pillContainer.layer?.borderColor = NSColor(
            calibratedRed: 0.77,
            green: 0.71,
            blue: 0.99,
            alpha: 0.24
        ).cgColor
        addSubview(pillContainer)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        statusLabel.textColor = NSColor.white.withAlphaComponent(0.92)
        statusLabel.alignment = .center

        shortcutLabel.translatesAutoresizingMaskIntoConstraints = false
        shortcutLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        shortcutLabel.textColor = NSColor.white.withAlphaComponent(0.64)
        shortcutLabel.alignment = .center

        let stack = NSStackView(views: [statusLabel, shortcutLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 4
        pillContainer.addSubview(stack)

        NSLayoutConstraint.activate([
            backdropView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backdropView.trailingAnchor.constraint(equalTo: trailingAnchor),
            backdropView.topAnchor.constraint(equalTo: topAnchor),
            backdropView.bottomAnchor.constraint(equalTo: bottomAnchor),

            pillContainer.centerXAnchor.constraint(equalTo: centerXAnchor),
            pillContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -84),

            stack.leadingAnchor.constraint(equalTo: pillContainer.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: pillContainer.trailingAnchor, constant: -22),
            stack.topAnchor.constraint(equalTo: pillContainer.topAnchor, constant: 13),
            stack.bottomAnchor.constraint(equalTo: pillContainer.bottomAnchor, constant: -13)
        ])
    }

    private static func formatElapsed(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
