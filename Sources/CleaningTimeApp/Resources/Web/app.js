/**
 * CleaningTime — WKWebView Stage Bootstrapper & Swift Bridge
 *
 * Exposes `window.CleaningBridge` for native SwiftUI/AppKit control:
 *   - setState("idle" | "cleaning" | "celebrating")
 *   - triggerBlockedInput("keyboard" | "pointer")
 *   - setTheme("dark" | "light")
 *
 * Dispatches native callbacks via `window.webkit?.messageHandlers?.cleaningTime?.postMessage(...)`:
 *   - { type: "ready" }
 *   - { type: "buddyTapped" }
 */
(function (global) {
  "use strict";

  function postToSwift(payload) {
    try {
      const handler = global.webkit && global.webkit.messageHandlers && global.webkit.messageHandlers.cleaningTime;
      if (handler && typeof handler.postMessage === "function") {
        handler.postMessage(payload);
      }
    } catch (_err) {
      // Silently ignore when running outside WKWebView
    }
  }

  function bootstrap() {
    const canvas = document.getElementById("stage-canvas");
    if (!canvas || !global.CleaningTimeScene || !global.THREE) {
      return;
    }

    const { CleaningStageApp } = global.CleaningTimeScene;
    const stage = new CleaningStageApp(canvas, {
      onBuddyTapped: () => {
        postToSwift({ type: "buddyTapped" });
      },
    });

    global.CleaningBridge = Object.freeze({
      setState(stateName) {
        stage.setState(stateName);
      },
      triggerBlockedInput(kind) {
        stage.triggerBlockedInput(kind);
      },
      setTheme(themeName) {
        stage.setTheme(themeName);
      },
      dispose() {
        stage.dispose();
      },
    });

    global.addEventListener("beforeunload", () => {
      stage.dispose();
    });

    postToSwift({ type: "ready" });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bootstrap, { once: true });
  } else {
    bootstrap();
  }
})(window);
