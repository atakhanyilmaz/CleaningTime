import AppKit
import SwiftUI

// MARK: - Brand Palette & Adaptive Tokens

enum CleaningTheme {
    // Brand Accents
    static let primaryCyan = Color(hex: 0x38BDF8)
    static let secondaryMint = Color(hex: 0x2DD4BF)
    static let deepAccent = Color(hex: 0x0284C7)
    static let activeTeal = Color(hex: 0x14B8A6)
    static let celebrationGold = Color(hex: 0xFBBF24)
    static let permissionAmber = Color(hex: 0xF59E0B)

    static let brandGradient = LinearGradient(
        colors: [primaryCyan, secondaryMint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let activeGradient = LinearGradient(
        colors: [activeTeal, Color(hex: 0x0D9488)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Adaptive Surfaces
    static func windowTint(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x0B1220).opacity(0.76) : Color(hex: 0xF1F5F9).opacity(0.78)
    }

    static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x131D31).opacity(0.72) : Color.white.opacity(0.78)
    }

    static func cardBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : Color(hex: 0x0F172A).opacity(0.07)
    }

    static func pillFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x1E293B) : Color(hex: 0xE2E8F0)
    }

    static func pillBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x334155) : Color(hex: 0xCBD5E1)
    }

    static func textPrimary(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xF8FAFC) : Color(hex: 0x0F172A)
    }

    static func textSecondary(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x94A3B8) : Color(hex: 0x475569)
    }

    static func textMuted(for scheme: ColorScheme) -> Color {
        Color(hex: 0x64748B)
    }

    // Layout Metrics
    static let windowWidth: CGFloat = 440
    static let windowHeight: CGFloat = 580
    static let horizontalPadding: CGFloat = 20
    static let sectionSpacing: CGFloat = 14
    static let cardCornerRadius: CGFloat = 16
    static let ctaCornerRadius: CGFloat = 14
    static let ctaHeight: CGFloat = 48
}

// MARK: - Color Hex Helper

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

// MARK: - macOS Vibrancy Background

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .underWindowBackground
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Card Styling Modifier

struct SurfaceCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = CleaningTheme.cardCornerRadius
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(CleaningTheme.cardFill(for: colorScheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(CleaningTheme.cardBorder(for: colorScheme), lineWidth: 1)
            )
    }
}

extension View {
    func cleaningCard(
        cornerRadius: CGFloat = CleaningTheme.cardCornerRadius,
        padding: CGFloat = 14
    ) -> some View {
        modifier(SurfaceCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}

// MARK: - Bundle Resource Locator

enum AppResourceLocator {
    /// Locates the bundled offline Three.js HTML page.
    static func webIndexURL() -> URL? {
        let candidates = ["Resources/Web", "Web", nil]
        for subdir in candidates {
            if let url = Bundle.module.url(forResource: "index", withExtension: "html", subdirectory: subdir) {
                return url
            }
        }
        return nil
    }

    /// Loads the bundled macOS `.icns` application icon if present.
    static func appIconImage() -> NSImage? {
        let candidates = ["Resources/Assets", "Assets", nil]
        for subdir in candidates {
            if let url = Bundle.module.url(forResource: "AppIcon", withExtension: "icns", subdirectory: subdir),
               let image = NSImage(contentsOf: url) {
                return image
            }
        }
        return nil
    }

    /// Loads the monochrome template image for the macOS menu bar item, falling back to an SF Symbol.
    static func menuBarTemplateImage(isCleaning: Bool) -> NSImage {
        if !isCleaning, let custom = loadBundledMenuBarTemplate() {
            return custom
        }
        let symbolName = isCleaning ? "lock.shield.fill" : "sparkles"
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        if let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: "CleaningTime")?
            .withSymbolConfiguration(config) {
            symbol.isTemplate = true
            return symbol
        }
        if let custom = loadBundledMenuBarTemplate() {
            return custom
        }
        return NSImage()
    }

    private static func loadBundledMenuBarTemplate() -> NSImage? {
        let subdirs = ["Resources/Assets", "Assets", nil]
        for subdir in subdirs {
            let url1x = Bundle.module.url(forResource: "MenuBarIconTemplate", withExtension: "png", subdirectory: subdir)
            let url2x = Bundle.module.url(forResource: "MenuBarIconTemplate@2x", withExtension: "png", subdirectory: subdir)
            if url1x != nil || url2x != nil {
                let image = NSImage(size: NSSize(width: 18, height: 18))
                if let url1x, let rep1x = NSImageRep(contentsOf: url1x) {
                    rep1x.size = NSSize(width: 18, height: 18)
                    image.addRepresentation(rep1x)
                }
                if let url2x, let rep2x = NSImageRep(contentsOf: url2x) {
                    rep2x.size = NSSize(width: 18, height: 18)
                    image.addRepresentation(rep2x)
                }
                if !image.representations.isEmpty {
                    image.isTemplate = true
                    return image
                }
            }
        }
        return nil
    }
}
