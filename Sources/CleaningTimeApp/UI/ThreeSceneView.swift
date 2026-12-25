import AppKit
import SwiftUI
import WebKit

/// Visual states mirrored into the offline Three.js stage via `window.CleaningBridge`.
enum ThreeSceneVisualState: String, Equatable {
    case idle
    case cleaning
    case celebrating
}

/// Interactive offline Three.js 3D stage embedded in a transparent `WKWebView`,
/// with a smooth native SwiftUI fallback while the WebGL canvas initializes.
struct ThreeSceneStageView: View {
    let visualState: ThreeSceneVisualState
    let inputPulseID: UUID
    let inputPulseKind: String
    let onBuddyTapped: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var stageModel = ThreeSceneStageModel()

    private var themeName: String {
        colorScheme == .dark ? "dark" : "light"
    }

    var body: some View {
        ZStack {
            if !stageModel.isWebReady {
                ThreeSceneFallbackView(visualState: visualState)
                    .transition(.opacity)
            }

            ThreeSceneWebView(
                visualState: visualState,
                themeName: themeName,
                inputPulseID: inputPulseID,
                inputPulseKind: inputPulseKind,
                onReady: {
                    withAnimation(.easeOut(duration: 0.35)) {
                        stageModel.isWebReady = true
                    }
                },
                onBuddyTapped: onBuddyTapped
            )
            .opacity(stageModel.isWebReady ? 1 : 0)
        }
        .animation(.easeOut(duration: 0.3), value: stageModel.isWebReady)
    }
}

// MARK: - Transparent WKWebView Wrapper

private struct ThreeSceneWebView: NSViewRepresentable {
    let visualState: ThreeSceneVisualState
    let themeName: String
    let inputPulseID: UUID
    let inputPulseKind: String
    let onReady: () -> Void
    let onBuddyTapped: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onReady: onReady, onBuddyTapped: onBuddyTapped)
    }

    func makeNSView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        let weakProxy = WeakScriptMessageHandler(target: context.coordinator)
        contentController.add(weakProxy, name: "cleaningTime")

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        configuration.suppressesIncrementalRendering = false

        let webView = TransparentClickThroughWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false

        context.coordinator.attach(webView: webView)
        context.coordinator.sync(
            state: visualState,
            theme: themeName,
            pulseID: inputPulseID,
            pulseKind: inputPulseKind
        )

        if let indexURL = AppResourceLocator.webIndexURL() {
            let webDirectory = indexURL.deletingLastPathComponent()
            webView.loadFileURL(indexURL, allowingReadAccessTo: webDirectory)
        }

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.onReady = onReady
        context.coordinator.onBuddyTapped = onBuddyTapped
        context.coordinator.sync(
            state: visualState,
            theme: themeName,
            pulseID: inputPulseID,
            pulseKind: inputPulseKind
        )
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: "cleaningTime")
        nsView.navigationDelegate = nil
        coordinator.detach()
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var onReady: () -> Void
        var onBuddyTapped: () -> Void

        private weak var webView: WKWebView?
        private var isBridgeReady = false
        private var lastSyncedState: ThreeSceneVisualState?
        private var lastSyncedTheme: String?
        private var lastSyncedPulseID: UUID?

        private var pendingState: ThreeSceneVisualState = .idle
        private var pendingTheme: String = "dark"

        init(onReady: @escaping () -> Void, onBuddyTapped: @escaping () -> Void) {
            self.onReady = onReady
            self.onBuddyTapped = onBuddyTapped
        }

        func attach(webView: WKWebView) {
            self.webView = webView
        }

        func detach() {
            webView = nil
            isBridgeReady = false
        }

        func sync(
            state: ThreeSceneVisualState,
            theme: String,
            pulseID: UUID,
            pulseKind: String
        ) {
            pendingState = state
            pendingTheme = theme

            guard isBridgeReady else {
                // Record initial pulseID so we don't fire a stale pulse right on boot.
                if lastSyncedPulseID == nil {
                    lastSyncedPulseID = pulseID
                }
                return
            }

            if lastSyncedTheme != theme {
                lastSyncedTheme = theme
                evaluateBridgeCall("window.CleaningBridge?.setTheme(\(jsString(theme)))")
            }

            if lastSyncedState != state {
                lastSyncedState = state
                evaluateBridgeCall("window.CleaningBridge?.setState(\(jsString(state.rawValue)))")
            }

            if lastSyncedPulseID != pulseID {
                let hadInitial = lastSyncedPulseID != nil
                lastSyncedPulseID = pulseID
                if hadInitial {
                    let safeKind = (pulseKind == "pointer") ? "pointer" : "keyboard"
                    evaluateBridgeCall("window.CleaningBridge?.triggerBlockedInput(\(jsString(safeKind)))")
                }
            }
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == "cleaningTime",
                  let payload = message.body as? [String: Any],
                  let type = payload["type"] as? String else {
                return
            }

            switch type {
            case "ready":
                markReadyAndFlush()
            case "buddyTapped":
                onBuddyTapped()
            default:
                break
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            // Fallback in case the JS side loaded before the message handler ran
            webView.evaluateJavaScript("Boolean(window.CleaningBridge)") { [weak self] result, _ in
                guard let self, let exists = result as? Bool, exists else { return }
                Task { @MainActor in
                    self.markReadyAndFlush()
                }
            }
        }

        private func markReadyAndFlush() {
            if !isBridgeReady {
                isBridgeReady = true
                onReady()
            }
            lastSyncedTheme = pendingTheme
            lastSyncedState = pendingState
            evaluateBridgeCall("window.CleaningBridge?.setTheme(\(jsString(pendingTheme)))")
            evaluateBridgeCall("window.CleaningBridge?.setState(\(jsString(pendingState.rawValue)))")
        }

        private func evaluateBridgeCall(_ script: String) {
            webView?.evaluateJavaScript(script, completionHandler: nil)
        }

        private func jsString(_ value: String) -> String {
            let escaped = value
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            return "\"\(escaped)\""
        }
    }
}

/// Breaks the strong reference cycle between `WKUserContentController` and its message handler.
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?

    init(target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

/// Keeps the `WKWebView` crisp and disables right-click web context menus so it feels 100% native.
private final class TransparentClickThroughWebView: WKWebView {
    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        menu.removeAllItems()
    }
}

// MARK: - Stage ViewModel & Graceful SwiftUI Fallback

@MainActor
private final class ThreeSceneStageModel: ObservableObject {
    @Published var isWebReady = false
}

@MainActor
private final class FallbackAnimationState: ObservableObject {
    @Published var floating = false
}

private struct ThreeSceneFallbackView: View {
    let visualState: ThreeSceneVisualState
    @StateObject private var animState = FallbackAnimationState()

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            CleaningTheme.maidVioletSoft.opacity(visualState == .cleaning ? 0.34 : 0.24),
                            CleaningTheme.ribbonPink.opacity(0.10),
                            .clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 88
                    )
                )
                .frame(width: 176, height: 176)

            Group {
                if let icon = AppResourceLocator.appIconImage() {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: CleaningTheme.maidViolet.opacity(0.32), radius: 14, y: 6)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(CleaningTheme.brandGradient)
                            .frame(width: 82, height: 82)
                            .shadow(color: CleaningTheme.maidViolet.opacity(0.35), radius: 16, y: 6)

                        Image(systemName: visualState == .cleaning ? "shield.lefthalf.filled" : "sparkles")
                            .font(.system(size: 32, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                }
            }
            .offset(y: animState.floating ? -4 : 4)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                animState.floating = true
            }
        }
    }
}
