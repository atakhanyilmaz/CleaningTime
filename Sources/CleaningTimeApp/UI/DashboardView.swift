import AppKit
import CleaningTimeCore
import SwiftUI

/// Main CleaningTime dashboard view featuring the interactive Anime Maid companion stage,
/// one-click cleaning trigger, quick lock toggles, and lifetime stats footer.
struct DashboardView: View {
    @ObservedObject var coordinator: CleaningCoordinator
    @Binding var isSettingsPresented: Bool

    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var uiState = DashboardInteractionState()

    private var sceneVisualState: ThreeSceneVisualState {
        switch coordinator.state {
        case .idle:
            return .idle
        case .cleaning:
            return .cleaning
        case .celebrating:
            return .celebrating
        }
    }

    private var heroStageHeight: CGFloat {
        coordinator.isAccessibilityGranted ? 206 : 162
    }

    var body: some View {
        ZStack {
            VisualEffectBackground()
                .ignoresSafeArea()
            CleaningTheme.windowTint(for: colorScheme)
                .ignoresSafeArea()

            // Subtle ambient pastel aura echoing the anime maid app icon
            RadialGradient(
                colors: [
                    CleaningTheme.auraSky.opacity(colorScheme == .dark ? 0.11 : 0.24),
                    CleaningTheme.maidViolet.opacity(colorScheme == .dark ? 0.08 : 0.10),
                    .clear
                ],
                center: .topLeading,
                startRadius: 10,
                endRadius: 340
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            RadialGradient(
                colors: [
                    CleaningTheme.ribbonPink.opacity(colorScheme == .dark ? 0.09 : 0.14),
                    .clear
                ],
                center: .bottomTrailing,
                startRadius: 10,
                endRadius: 280
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: CleaningTheme.sectionSpacing) {
                topBar

                if !coordinator.isAccessibilityGranted {
                    accessibilityBanner
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                heroCompanionStage

                primaryCTAButton

                if let errorMessage = coordinator.lastErrorMessage, coordinator.isAccessibilityGranted {
                    Text(errorMessage)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(CleaningTheme.permissionAmber)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }

                quickControlsCard

                statsFooter
            }
            .padding(.top, 30)
            .padding(.bottom, 16)
            .padding(.horizontal, CleaningTheme.horizontalPadding)
            .animation(.spring(response: 0.35, dampingFraction: 0.86), value: coordinator.isAccessibilityGranted)
            .animation(.easeInOut(duration: 0.25), value: coordinator.state)
        }
        .frame(
            minWidth: CleaningTheme.windowWidth,
            idealWidth: CleaningTheme.windowWidth,
            minHeight: CleaningTheme.windowHeight,
            idealHeight: CleaningTheme.windowHeight
        )
        .sheet(isPresented: $isSettingsPresented) {
            SettingsView(coordinator: coordinator)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            coordinator.refreshPermissionStatus()
        }
        .task(id: coordinator.isAccessibilityGranted) {
            guard !coordinator.isAccessibilityGranted else { return }
            while !Task.isCancelled && !coordinator.isAccessibilityGranted {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { break }
                coordinator.refreshPermissionStatus()
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 9) {
            if let icon = AppResourceLocator.appIconImage() {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 22, height: 22)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .shadow(color: CleaningTheme.maidViolet.opacity(0.25), radius: 4, y: 1)
            }

            Text("CleaningTime")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))

            statusPill

            Spacer()

            Button {
                isSettingsPresented = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(CleaningTheme.textSecondary(for: colorScheme))
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(CleaningTheme.pillFill(for: colorScheme).opacity(0.82))
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(CleaningTheme.pillBorder(for: colorScheme), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .help("Open Settings (⌘,)")
        }
    }

    private var statusPill: some View {
        let (label, accent): (String, Color) = {
            switch coordinator.state {
            case .idle:
                return ("Ready", CleaningTheme.accent(for: colorScheme))
            case .cleaning:
                return ("Cleaning Active", CleaningTheme.clothMint)
            case .celebrating:
                return ("Sparkling Clean!", CleaningTheme.celebrationGold)
            }
        }()

        return HStack(spacing: 6) {
            Circle()
                .fill(accent)
                .frame(width: 7, height: 7)
                .shadow(color: accent.opacity(0.7), radius: 4)

            Text(label)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(accent.opacity(colorScheme == .dark ? 0.18 : 0.14))
        )
        .overlay(
            Capsule()
                .strokeBorder(accent.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Accessibility Permission Banner

    private var accessibilityBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(CleaningTheme.permissionAmber)

            Text("Accessibility access is needed to lock keys & trackpad.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
                .lineLimit(2)

            Spacer(minLength: 4)

            Button {
                coordinator.requestAccessibilityPermission()
                if !coordinator.isAccessibilityGranted {
                    coordinator.openAccessibilitySettings()
                }
            } label: {
                Text("Grant Access")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.88))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(CleaningTheme.permissionAmber)
                    )
            }
            .buttonStyle(.plain)
            .help("Request Accessibility permission and open System Settings")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(CleaningTheme.permissionAmber.opacity(colorScheme == .dark ? 0.15 : 0.13))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(CleaningTheme.permissionAmber.opacity(0.38), lineWidth: 1)
        )
    }

    // MARK: - Hero Anime Maid Companion Stage

    private var heroCompanionStage: some View {
        ZStack(alignment: .bottom) {
            ThreeSceneStageView(
                visualState: sceneVisualState,
                inputPulseID: coordinator.lastInputPulseID,
                inputPulseKind: coordinator.lastInputPulseKind,
                onBuddyTapped: {
                    coordinator.handleBuddyTapped()
                }
            )
            .frame(maxWidth: .infinity)
            .frame(height: heroStageHeight)
            .clipShape(RoundedRectangle(cornerRadius: CleaningTheme.cardCornerRadius, style: .continuous))

            if coordinator.state.isCleaning {
                VStack(spacing: 6) {
                    activeSessionBadge
                    if coordinator.preferences.enableCompanionRemarks {
                        speechBubble
                    }
                }
                .padding(.bottom, 8)
                .padding(.horizontal, 10)
            } else if coordinator.preferences.enableCompanionRemarks {
                speechBubble
                    .padding(.bottom, 8)
                    .padding(.horizontal, 10)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: CleaningTheme.cardCornerRadius, style: .continuous)
                .fill(CleaningTheme.stageBackdropGradient(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CleaningTheme.cardCornerRadius, style: .continuous)
                .strokeBorder(
                    coordinator.state.isCleaning
                        ? CleaningTheme.clothMint.opacity(0.55)
                        : (colorScheme == .dark
                            ? CleaningTheme.maidVioletSoft.opacity(0.28)
                            : Color.white.opacity(0.75)),
                    lineWidth: coordinator.state.isCleaning ? 1.5 : 1
                )
        )
        .shadow(
            color: (coordinator.state.isCleaning ? CleaningTheme.clothMint : CleaningTheme.maidViolet)
                .opacity(colorScheme == .dark ? 0.18 : 0.14),
            radius: 12,
            y: 4
        )
    }

    private var activeSessionBadge: some View {
        HStack(spacing: 8) {
            Label(formatDuration(TimeInterval(coordinator.activeElapsedSeconds)), systemImage: "timer")
            Text("·")
                .foregroundStyle(CleaningTheme.textMuted(for: colorScheme))
            Label("\(coordinator.activeTotalBlockedInputs) blocked", systemImage: "shield.checkered")
            Text("·")
                .foregroundStyle(CleaningTheme.textMuted(for: colorScheme))
            Button {
                coordinator.toggleScreenDimming()
            } label: {
                Label(
                    coordinator.isScreenDimmed ? "Dimmed (Esc)" : "Lit (Esc)",
                    systemImage: coordinator.isScreenDimmed ? "moon.fill" : "sun.max.fill"
                )
            }
            .buttonStyle(.plain)
            .help("Toggle screen dimming without unlocking (Esc)")
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(colorScheme == .dark ? CleaningTheme.clothMintBright : Color(hex: 0x0F766E))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(
                    colorScheme == .dark
                        ? Color(hex: 0x181330).opacity(0.90)
                        : Color.white.opacity(0.92)
                )
        )
        .overlay(
            Capsule()
                .strokeBorder(CleaningTheme.clothMint.opacity(0.5), lineWidth: 1)
        )
    }

    private var speechBubble: some View {
        Button {
            coordinator.refreshRemark()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkle")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(
                        coordinator.state.isCleaning
                            ? CleaningTheme.clothMint
                            : CleaningTheme.ribbonPink
                    )

                Text(coordinator.currentRemark)
                    .font(.system(size: 12.2, weight: .medium, design: .rounded))
                    .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6.5)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(
                        colorScheme == .dark
                            ? Color(hex: 0x1A1432).opacity(0.88)
                            : Color.white.opacity(0.93)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(
                        uiState.isRemarkHovered
                            ? CleaningTheme.ribbonPink.opacity(0.65)
                            : (colorScheme == .dark
                                ? CleaningTheme.maidVioletSoft.opacity(0.32)
                                : CleaningTheme.maidViolet.opacity(0.22)),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color(hex: 0x24154B).opacity(colorScheme == .dark ? 0.34 : 0.12), radius: 8, y: 3)
            .scaleEffect(uiState.isRemarkHovered ? 1.015 : 1.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) {
                uiState.isRemarkHovered = hovering
            }
        }
        .help("Click for a fresh remark from your cleaning maid")
    }

    // MARK: - Primary CTA Button

    private var primaryCTAButton: some View {
        let isCleaning = coordinator.state.isCleaning

        return Button {
            coordinator.toggleCleaning()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isCleaning ? "checkmark.shield.fill" : "sparkles")
                    .font(.system(size: 16, weight: .semibold))

                Text(isCleaning ? "Finish Cleaning" : "Start Cleaning")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))

                Spacer()

                Text(coordinator.preferences.shortcut.displayString)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.95))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.black.opacity(0.22))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    )
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: CleaningTheme.ctaHeight)
            .background(
                RoundedRectangle(cornerRadius: CleaningTheme.ctaCornerRadius, style: .continuous)
                    .fill(isCleaning ? CleaningTheme.activeGradient : CleaningTheme.brandGradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CleaningTheme.ctaCornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(uiState.isCTAEnabledHover ? 0.36 : 0.20), lineWidth: 1)
            )
            .shadow(
                color: (isCleaning ? CleaningTheme.clothMint : CleaningTheme.maidViolet)
                    .opacity(uiState.isCTAEnabledHover ? 0.48 : 0.30),
                radius: uiState.isCTAEnabledHover ? 16 : 10,
                y: 5
            )
        }
        .buttonStyle(TactileScaleButtonStyle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.16)) {
                uiState.isCTAEnabledHover = hovering
            }
        }
        .help(
            isCleaning
                ? "Unlock input and finish cleaning (\(coordinator.preferences.shortcut.displayString))"
                : "Lock input and begin cleaning (\(coordinator.preferences.shortcut.displayString))"
        )
    }

    // MARK: - Quick Controls Card

    private var quickControlsCard: some View {
        VStack(spacing: 0) {
            quickControlRow(
                icon: "keyboard.fill",
                title: "Lock Keyboard",
                subtitle: "Ignore keystrokes while wiping keys",
                accent: CleaningTheme.accent(for: colorScheme),
                isOn: binding(for: \.lockKeyboard)
            )

            Divider()
                .opacity(0.35)
                .padding(.vertical, 9)

            quickControlRow(
                icon: "computermouse.fill",
                title: "Lock Trackpad & Mouse",
                subtitle: "Prevent accidental clicks and gestures",
                accent: CleaningTheme.ribbonPink,
                isOn: binding(for: \.lockPointer)
            )

            Divider()
                .opacity(0.35)
                .padding(.vertical, 9)

            quickControlRow(
                icon: "moon.fill",
                title: "Darken Screen",
                subtitle: "Spot smudges easily · Press Esc to toggle",
                accent: CleaningTheme.sapphireEye,
                isOn: binding(for: \.dimScreen)
            )
        }
        .cleaningCard(padding: 13)
    }

    private func quickControlRow(
        icon: String,
        title: String,
        subtitle: String,
        accent: Color,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isOn.wrappedValue
                            ? accent.opacity(colorScheme == .dark ? 0.20 : 0.14)
                            : CleaningTheme.pillFill(for: colorScheme)
                    )
                    .frame(width: 30, height: 30)

                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(
                        isOn.wrappedValue
                            ? accent
                            : CleaningTheme.textMuted(for: colorScheme)
                    )
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))

                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(CleaningTheme.textSecondary(for: colorScheme))
                    .lineLimit(1)
            }

            Spacer()

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(accent)
        }
    }

    // MARK: - Compact Stats Footer

    private var statsFooter: some View {
        HStack(spacing: 0) {
            statColumn(
                value: "\(coordinator.lifetimeStats.totalSessions)",
                label: "Sessions"
            )

            statDivider

            statColumn(
                value: formatCount(coordinator.lifetimeStats.totalBlockedKeystrokes),
                label: "Keys Blocked"
            )

            statDivider

            statColumn(
                value: formatDuration(coordinator.lifetimeStats.totalDuration),
                label: "Clean Time"
            )
        }
        .cleaningCard(cornerRadius: 14, padding: 10)
    }

    private func statColumn(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))

            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(CleaningTheme.textSecondary(for: colorScheme))
        }
        .frame(maxWidth: .infinity)
    }

    private var statDivider: some View {
        Rectangle()
            .fill(CleaningTheme.cardBorder(for: colorScheme))
            .frame(width: 1, height: 24)
    }

    // MARK: - Helpers

    private func binding(for keyPath: WritableKeyPath<CleaningPreferences, Bool>) -> Binding<Bool> {
        Binding(
            get: { coordinator.preferences[keyPath: keyPath] },
            set: { newValue in
                var updated = coordinator.preferences
                updated[keyPath: keyPath] = newValue
                coordinator.updatePreferences(updated)
            }
        )
    }

    private func formatCount(_ count: Int) -> String {
        if count >= 10_000 {
            return String(format: "%.1fk", Double(count) / 1000.0)
        }
        return NumberFormatter.localizedString(from: NSNumber(value: count), number: .decimal)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else if minutes > 0 {
            return "\(minutes)m \(secs)s"
        } else {
            return "\(secs)s"
        }
    }
}

// MARK: - Interaction State & Tactile Button Style

@MainActor
private final class DashboardInteractionState: ObservableObject {
    @Published var isCTAEnabledHover = false
    @Published var isRemarkHovered = false
}

private struct TactileScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}
