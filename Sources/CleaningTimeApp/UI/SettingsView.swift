import CleaningTimeCore
import SwiftUI

/// Settings sheet for configuring shortcuts, screen dimming opacity, overlay hints,
/// companion commentary, and lifetime statistics.
struct SettingsView: View {
    @ObservedObject var coordinator: CleaningCoordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var dialogState = SettingsDialogState()

    private var opacityPercent: Int {
        Int((coordinator.preferences.screenDimOpacity * 100).rounded())
    }

    private var isPitchBlack: Bool {
        opacityPercent >= 100
    }

    var body: some View {
        ZStack {
            VisualEffectBackground()
                .ignoresSafeArea()
            CleaningTheme.windowTint(for: colorScheme)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                Divider()
                    .opacity(0.45)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        shortcutSection
                        screenDarknessSection
                        experienceSection
                        statisticsSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
        }
        .frame(width: 410, height: 500)
        .alert("Reset Cleaning Statistics?", isPresented: $dialogState.showingResetConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                coordinator.resetStats()
            }
        } message: {
            Text("This clears your lifetime session count, blocked input tally, and total cleaning time. Your preferences will not be affected.")
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(CleaningTheme.accent(for: colorScheme))
                Text("Settings")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
            }

            Spacer()

            Button("Done") {
                dismiss()
            }
            .keyboardShortcut(.defaultAction)
            .buttonStyle(.borderedProminent)
            .tint(CleaningTheme.maidViolet)
            .controlSize(.small)
        }
    }

    // MARK: - Global Shortcut

    private var shortcutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "Global Shortcut", icon: "command")

            ShortcutRecorderView(shortcut: coordinator.preferences.shortcut) { newShortcut in
                updatePreferences { $0.shortcut = newShortcut }
            }

            VStack(alignment: .leading, spacing: 5) {
                infoRow(
                    icon: "arrow.triangle.2.circlepath",
                    text: "The same shortcut toggles Cleaning Mode on and off from any app."
                )
                infoRow(
                    icon: "moon.stars",
                    text: "Press Esc anytime while cleaning to toggle screen dimming without unlocking."
                )
                infoRow(
                    icon: "lock.open.fill",
                    text: "Emergency failsafe: hold both ⌘ keys together for 1.5 seconds to always unlock."
                )
            }
            .padding(.top, 2)
        }
        .cleaningCard()
    }

    // MARK: - Screen Darkness

    private var screenDarknessSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader(title: "Screen Darkness", icon: "moon.fill")
                Spacer()
                HStack(spacing: 6) {
                    if isPitchBlack {
                        Text("Pitch Black")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(CleaningTheme.celebrationGold)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(CleaningTheme.celebrationGold.opacity(0.16))
                            )
                    }

                    Text("\(opacityPercent)%")
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(CleaningTheme.pillFill(for: colorScheme))
                        )
                }
            }

            Slider(
                value: Binding(
                    get: { coordinator.preferences.screenDimOpacity },
                    set: { newValue in
                        updatePreferences { $0.screenDimOpacity = newValue }
                    }
                ),
                in: CleaningPreferences.minimumDimOpacity...CleaningPreferences.maximumDimOpacity,
                step: 0.01
            )
            .tint(CleaningTheme.maidViolet)

            HStack {
                Text("60% Dimmed")
                    .font(.system(size: 11))
                    .foregroundStyle(CleaningTheme.textMuted(for: colorScheme))
                Spacer()
                Text("100% Pitch Black (best for spotting dust)")
                    .font(.system(size: 11))
                    .foregroundStyle(CleaningTheme.textMuted(for: colorScheme))
            }
        }
        .cleaningCard()
    }

    // MARK: - Overlay Hint & Buddy Remarks

    private var experienceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "Experience", icon: "sparkles")

            settingsToggleRow(
                title: "Show unlock hint on darkened screen",
                subtitle: "Displays your unlock shortcut, Esc dim toggle, and live session counter.",
                isOn: Binding(
                    get: { coordinator.preferences.showOverlayHint },
                    set: { value in updatePreferences { $0.showOverlayHint = value } }
                )
            )

            Divider()
                .opacity(0.35)

            settingsToggleRow(
                title: "Playful companion commentary",
                subtitle: "Show your cleaning maid's playful remarks in the dashboard.",
                isOn: Binding(
                    get: { coordinator.preferences.enableCompanionRemarks },
                    set: { value in updatePreferences { $0.enableCompanionRemarks = value } }
                )
            )
        }
        .cleaningCard()
    }

    // MARK: - Statistics

    private var statisticsSection: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Lifetime Statistics")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
                Text("\(coordinator.lifetimeStats.totalSessions) sessions · \(coordinator.lifetimeStats.totalBlockedInputs) blocked inputs")
                    .font(.system(size: 11.5))
                    .foregroundStyle(CleaningTheme.textSecondary(for: colorScheme))
            }

            Spacer()

            Button(role: .destructive) {
                dialogState.showingResetConfirmation = true
            } label: {
                Text("Reset Statistics")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(
                coordinator.lifetimeStats.totalSessions == 0 &&
                coordinator.lifetimeStats.totalBlockedInputs == 0 &&
                coordinator.lifetimeStats.totalDuration == 0
            )
        }
        .cleaningCard()
    }

    // MARK: - Reusable Subviews

    private func sectionHeader(title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(CleaningTheme.accent(for: colorScheme))
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
        }
    }

    private func infoRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(CleaningTheme.textMuted(for: colorScheme))
                .frame(width: 14, alignment: .center)
                .padding(.top, 2)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(CleaningTheme.textSecondary(for: colorScheme))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func settingsToggleRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>
    ) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(CleaningTheme.textPrimary(for: colorScheme))
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(CleaningTheme.textSecondary(for: colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(.switch)
        .tint(CleaningTheme.maidViolet)
    }

    private func updatePreferences(_ mutate: (inout CleaningPreferences) -> Void) {
        var next = coordinator.preferences
        mutate(&next)
        coordinator.updatePreferences(next)
    }
}

@MainActor
private final class SettingsDialogState: ObservableObject {
    @Published var showingResetConfirmation = false
}
