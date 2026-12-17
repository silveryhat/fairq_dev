import SwiftUI

/// Blurred Interactive Sandbox + Quick Start Modal (EN | VI toggle, Create my salon,
/// Have a salon backup?, Try the demo!) per Section 5A.
public struct QuickStartOverlayContainer: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    @EnvironmentObject private var localization: LocalizationManager

    public init(coordinator: OnboardingCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        ZStack {
            // Blurred Interactive Sandbox background
            LiveQueueScreen(viewModel: coordinator.sandboxViewModel)
                .allowsHitTesting(false)
                .blur(radius: 10)
                .overlay(Color.black.opacity(0.22))

            // Quick Start Modal Card
            VStack(spacing: 18) {
                HStack {
                    Text(localization.string(for: "app.name"))
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espressoSecondary)
                    Spacer()
                    languageTogglePill
                }

                VStack(spacing: 6) {
                    Text(localization.string(for: "onboarding.quick_start.title"))
                        .font(.title2.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .multilineTextAlignment(.center)
                    Text(localization.string(for: "onboarding.quick_start.subtitle"))
                        .font(.subheadline)
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 12) {
                    Button {
                        coordinator.route = .quickSetupWizard
                    } label: {
                        Text(localization.string(for: "onboarding.quick_start.setup_salon"))
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(FairQTheme.sageTeal)
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)

                    Button {
                        coordinator.showRestoreBackupSheet = true
                    } label: {
                        Text(localization.string(for: "onboarding.quick_start.restore_backup"))
                            .font(.subheadline.bold())
                            .foregroundColor(FairQTheme.espresso)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(FairQTheme.chromeSurface)
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)

                    Button {
                        coordinator.route = .interactiveSandbox
                    } label: {
                        Text(localization.string(for: "onboarding.quick_start.try_demo"))
                            .font(.subheadline.bold())
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
            .frame(maxWidth: 440)
            .background(FairQTheme.cardSurface)
            .cornerRadius(20)
            .shadow(color: Color.black.opacity(0.18), radius: 20, y: 8)
            .padding(20)
        }
        .sheet(isPresented: $coordinator.showRestoreBackupSheet) {
            NavigationView {
                VStack(spacing: 16) {
                    Text("Restore from .fairqbackup or Cloud Backup will be wired in Milestone T9.")
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .multilineTextAlignment(.center)
                        .padding()
                    Spacer()
                }
                .navigationTitle(localization.string(for: "onboarding.quick_start.restore_backup"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(localization.string(for: "common.close")) {
                            coordinator.showRestoreBackupSheet = false
                        }
                    }
                }
            }
            .navigationViewStyle(.stack)
        }
    }

    private var languageTogglePill: some View {
        HStack(spacing: 2) {
            ForEach(AppLanguage.allCases, id: \.self) { lang in
                Button {
                    coordinator.preSetupLanguage = lang
                    localization.setLanguage(lang)
                } label: {
                    Text(lang.rawValue.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(localization.language == lang ? .white : FairQTheme.espresso)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(localization.language == lang ? FairQTheme.sageTeal : Color.clear)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(FairQTheme.chromeSurface)
        .clipShape(Capsule())
    }
}

/// 100% ephemeral Interactive Sandbox with top CTA Banner ("Get Started" + "Demo Settings")
/// positioned above the Top Quick Control Bar / workspace so it remains accessible even in
/// Tablet Full Roster and Smartphone layouts.
public struct InteractiveSandboxView: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    @EnvironmentObject private var localization: LocalizationManager

    public init(coordinator: OnboardingCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top Demo CTA Banner
            HStack(spacing: 10) {
                Label("Demo Mode (Ephemeral)", systemImage: "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(FairQTheme.espresso)
                    .lineLimit(1)

                Spacer()

                Button {
                    coordinator.showDemoSettingsSheet = true
                } label: {
                    Label("Demo Settings", systemImage: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(FairQTheme.cardSurface)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    coordinator.route = .quickSetupWizard
                } label: {
                    Text("Get Started")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(FairQTheme.sageTeal)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(FairQTheme.upNextCoralBg.opacity(0.65))

            LiveQueueScreen(
                viewModel: coordinator.sandboxViewModel,
                onOpenOwnerHub: { coordinator.showCreateSalonGateAlert = true },
                onOpenTechPortal: { coordinator.showCreateSalonGateAlert = true }
            )
        }
        .alert("Create Your Salon Now", isPresented: $coordinator.showCreateSalonGateAlert) {
            Button("Get Started") {
                coordinator.route = .quickSetupWizard
            }
            Button(localization.string(for: "common.cancel"), role: .cancel) {}
        } message: {
            Text("Salon Portal and Technician Portal require a saved salon. Demo state is not saved.")
        }
        .sheet(isPresented: $coordinator.showDemoSettingsSheet) {
            DemoSettingsModalView(coordinator: coordinator)
                .environmentObject(localization)
        }
    }
}

public struct DemoSettingsModalView: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Language")) {
                    Picker("Language", selection: Binding(
                        get: { localization.language },
                        set: { newLang in
                            coordinator.preSetupLanguage = newLang
                            localization.setLanguage(newLang)
                        }
                    )) {
                        Text("English").tag(AppLanguage.en)
                        Text("Tiếng Việt").tag(AppLanguage.vi)
                    }
                    .pickerStyle(.segmented)
                }

                Section(header: Text("Seasonal Floor Theme")) {
                    Picker("Seasonal Theme", selection: $coordinator.sandboxViewModel.seasonalTheme) {
                        Text("None").tag(SeasonalFloorTheme.none)
                        Text("New Year").tag(SeasonalFloorTheme.newYear)
                        Text("Lunar New Year").tag(SeasonalFloorTheme.lunarNewYear)
                        Text("Summer").tag(SeasonalFloorTheme.summer)
                    }
                }

                Section {
                    Button("Reset Demo Salon") {
                        coordinator.resetSandbox()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Demo Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(localization.string(for: "common.done")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
