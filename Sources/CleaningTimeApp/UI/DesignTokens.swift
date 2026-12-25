import AppKit
import SwiftUI

// MARK: - Anime Maid Brand Palette & Adaptive Tokens

enum CleaningTheme {
    // Palette sampled directly from the CleaningTime anime maid app icon:
    // purple hair, coral-pink collar bow, mint microfiber cloth, pastel sky-lavender aura.
    static let maidViolet = Color(hex: 0x7C5CE6)
    static let maidVioletSoft = Color(hex: 0x9B82F3)
    static let ribbonPink = Color(hex: 0xF46B9C)
    static let clothMint = Color(hex: 0x2EC9BC)
    static let clothMintBright = Color(hex: 0x67E8DF)
    static let auraSky = Color(hex: 0x8ED8FF)
    static let auraPeriwinkle = Color(hex: 0x9AA5FF)
    static let sapphireEye = Color(hex: 0x2F85F2)
    static let celebrationGold = Color(hex: 0xFBBF24)
    static let permissionAmber = Color(hex: 0xF59E0B)

    // Primary CTA ("Start Cleaning") — violet hair into coral-pink maid ribbon
    static let brandGradient = LinearGradient(
        colors: [
            Color(hex: 0x7458E8),
            Color(hex: 0x9965E6),
            Color(hex: 0xEB6B9E)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Active Cleaning CTA ("Finish Cleaning") — microfiber cloth mint into sky sapphire
    static let activeGradient = LinearGradient(
        colors: [
            Color(hex: 0x23C4B6),
            Color(hex: 0x4E96F5)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Hero companion stage backdrop matching the icon's sky-to-lavender aura
    static func stageBackdropGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color(hex: 0x1A1838),
                    Color(hex: 0x241B4B),
                    Color(hex: 0x1B264A)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [
                    Color(hex: 0xC8F0FF),
                    Color(hex: 0xC4DBFF),
                    Color(hex: 0xB3B0FF)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // Adaptive Surfaces
    static func windowTint(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x120F24).opacity(0.80) : Color(hex: 0xF4F2FF).opacity(0.82)
    }

    static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x1D1836).opacity(0.76) : Color.white.opacity(0.84)
    }

    static func cardBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xD8CCFF).opacity(0.13) : Color(hex: 0x7C5CE6).opacity(0.14)
    }

    static func pillFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x292247) : Color(hex: 0xEEEAFE)
    }

    static func pillBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x453A75) : Color(hex: 0xD6CCFA)
    }

    static func textPrimary(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xFAF8FF) : Color(hex: 0x241B3E)
    }

    static func textSecondary(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xBFB6DE) : Color(hex: 0x5B4F7D)
    }

    static func textMuted(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x8A7FB0) : Color(hex: 0x8579A8)
    }

    static func accent(for scheme: ColorScheme) -> Color {
        scheme == .dark ? maidVioletSoft : maidViolet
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
