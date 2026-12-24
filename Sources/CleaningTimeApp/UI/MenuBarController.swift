import AppKit
import CleaningTimeCore
import Combine
import Foundation

/// Manages the native macOS menu bar (`NSStatusItem`) icon and quick-action dropdown.
@MainActor
final class MenuBarController: NSObject {
    private let coordinator: CleaningCoordinator
    private let onOpenWindow: () -> Void
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let statusMenuItem = NSMenuItem(title: "Status: Ready", action: nil, keyEquivalent: "")
    private let toggleCleaningItem = NSMenuItem(title: "Start Cleaning", action: nil, keyEquivalent: "")
    private let toggleDimmingItem = NSMenuItem(title: "Darken Screen (Esc)", action: nil, keyEquivalent: "")
    private let openAppItem = NSMenuItem(title: "Open CleaningTime", action: nil, keyEquivalent: "")
    private let settingsItem = NSMenuItem(title: "Settings…", action: nil, keyEquivalent: ",")
    private let quitItem = NSMenuItem(title: "Quit CleaningTime", action: nil, keyEquivalent: "q")

    private var cancellables: Set<AnyCancellable> = []

    init(
        coordinator: CleaningCoordinator,
        onOpenWindow: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.coordinator = coordinator
        self.onOpenWindow = onOpenWindow
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        configureMenu()
        bindCoordinator()
        refreshUI()
    }

    private func configureMenu() {
        statusMenuItem.isEnabled = false

        toggleCleaningItem.target = self
        toggleCleaningItem.action = #selector(handleToggleCleaning)

        toggleDimmingItem.target = self
        toggleDimmingItem.action = #selector(handleToggleDimming)
        toggleDimmingItem.isHidden = true

        openAppItem.target = self
        openAppItem.action = #selector(handleOpenWindow)

        settingsItem.target = self
        settingsItem.action = #selector(handleOpenSettings)
        settingsItem.keyEquivalentModifierMask = [.command]

        quitItem.target = self
        quitItem.action = #selector(handleQuit)
        quitItem.keyEquivalentModifierMask = [.command]

        menu.addItem(statusMenuItem)
        menu.addItem(.separator())
        menu.addItem(toggleCleaningItem)
        menu.addItem(toggleDimmingItem)
        menu.addItem(openAppItem)
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func bindCoordinator() {
        coordinator.$state
            .sink { [weak self] _ in
                self?.refreshUI()
            }
            .store(in: &cancellables)

        coordinator.$preferences
            .sink { [weak self] _ in
                self?.refreshUI()
            }
            .store(in: &cancellables)

        coordinator.$isScreenDimmed
            .sink { [weak self] _ in
                self?.refreshUI()
            }
            .store(in: &cancellables)

        coordinator.$activeElapsedSeconds
            .sink { [weak self] _ in
                guard let self, self.coordinator.state.isCleaning else { return }
                self.refreshStatusTitle()
            }
            .store(in: &cancellables)
    }

    private func refreshUI() {
        let isCleaning = coordinator.state.isCleaning
        let shortcut = coordinator.preferences.shortcut.displayString

        if let button = statusItem.button {
            let icon = AppResourceLocator.menuBarTemplateImage(isCleaning: isCleaning)
            icon.size = NSSize(width: 18, height: 18)
            button.image = icon
            button.toolTip = isCleaning
                ? "CleaningTime — Cleaning Active (\(shortcut) to unlock)"
                : "CleaningTime — Ready (\(shortcut) to start)"
        }

        toggleCleaningItem.title = isCleaning
            ? "Stop Cleaning (\(shortcut))"
            : "Start Cleaning (\(shortcut))"

        toggleDimmingItem.isHidden = !isCleaning
        toggleDimmingItem.title = coordinator.isScreenDimmed
            ? "Brighten Screen (Esc)"
            : "Darken Screen (Esc)"

        refreshStatusTitle()
    }

    private func refreshStatusTitle() {
        switch coordinator.state {
        case .idle:
            statusMenuItem.title = "Status: Ready"
        case .cleaning:
            let elapsed = formatElapsed(coordinator.activeElapsedSeconds)
            statusMenuItem.title = "Status: Cleaning Active · \(elapsed)"
        case .celebrating:
            statusMenuItem.title = "Status: Sparkling Clean!"
        }
    }

    private func formatElapsed(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    @objc private func handleToggleCleaning() {
        coordinator.toggleCleaning()
    }

    @objc private func handleToggleDimming() {
        coordinator.toggleScreenDimming()
    }

    @objc private func handleOpenWindow() {
        onOpenWindow()
    }

    @objc private func handleOpenSettings() {
        onOpenSettings()
    }

    @objc private func handleQuit() {
        onQuit()
    }
}
