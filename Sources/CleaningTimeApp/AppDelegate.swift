import AppKit
import CleaningTimeCore
import SwiftUI

/// Bridges the SwiftUI `DashboardView` with `AppDelegate` so menu bar and main-menu commands
/// can open Settings directly.
@MainActor
private final class WindowUIState: ObservableObject {
    @Published var isSettingsPresented = false
}

private struct RootDashboardContainer: View {
    @ObservedObject var coordinator: CleaningCoordinator
    @ObservedObject var uiState: WindowUIState

    var body: some View {
        DashboardView(
            coordinator: coordinator,
            isSettingsPresented: $uiState.isSettingsPresented
        )
    }
}

/// Application delegate owning the live `CleaningCoordinator`, main dashboard window,
/// native menu bar status item, and macOS lifecycle hooks.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let coordinator = CleaningCoordinator.makeLive()
    private let uiState = WindowUIState()
    private var mainWindow: NSWindow?
    private var menuBarController: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let appIcon = AppResourceLocator.appIconImage() {
            NSApp.applicationIconImage = appIcon
        }

        setupMainMenu()
        setupMainWindow()
        setupMenuBar()

        showMainWindow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep CleaningTime active in the menu bar and listening for the global shortcut.
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showMainWindow()
        } else {
            mainWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Always release input lock and screen overlay cleanly on exit.
        if coordinator.state.isCleaning {
            coordinator.stopCleaning()
        }
    }

    // MARK: - Window Setup

    private func setupMainWindow() {
        let contentRect = NSRect(
            x: 0,
            y: 0,
            width: CleaningTheme.windowWidth,
            height: CleaningTheme.windowHeight
        )

        let styleMask: NSWindow.StyleMask = [
            .titled,
            .closable,
            .miniaturizable,
            .fullSizeContentView
        ]

        let window = NSWindow(
            contentRect: contentRect,
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        window.title = "CleaningTime"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.minSize = NSSize(
            width: CleaningTheme.windowWidth,
            height: CleaningTheme.windowHeight
        )
        window.delegate = self

        let rootView = RootDashboardContainer(coordinator: coordinator, uiState: uiState)
        let hostingController = NSHostingController(rootView: rootView)
        window.contentViewController = hostingController
        window.center()

        mainWindow = window
    }

    private func setupMenuBar() {
        menuBarController = MenuBarController(
            coordinator: coordinator,
            onOpenWindow: { [weak self] in
                self?.showMainWindow()
            },
            onOpenSettings: { [weak self] in
                self?.openSettings()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "CleaningTime")
        appMenu.addItem(
            withTitle: "About CleaningTime",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(handleOpenSettingsMenuItem),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())

        appMenu.addItem(
            withTitle: "Hide CleaningTime",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        let hideOthersItem = appMenu.addItem(
            withTitle: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(
            withTitle: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "Quit CleaningTime",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Window Menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(
            withTitle: "Close",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        windowMenu.addItem(
            withTitle: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    // MARK: - Actions

    func showMainWindow() {
        if mainWindow == nil {
            setupMainWindow()
        }
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func openSettings() {
        showMainWindow()
        uiState.isSettingsPresented = true
    }

    @objc private func handleOpenSettingsMenuItem() {
        openSettings()
    }
}
