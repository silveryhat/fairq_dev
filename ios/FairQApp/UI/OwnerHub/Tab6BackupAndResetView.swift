import SwiftUI
import UniformTypeIdentifiers

public extension UTType {
    static let fairqBackup = UTType(exportedAs: "com.fairq.backup", conformingTo: .data)
}

/// Backup & Reset tab — Offline Encrypted Backup (.fairqbackup) & Immediate Factory Reset.
public struct Tab6BackupAndResetView: View {
    @ObservedObject public var viewModel: OwnerHubViewModel
    @EnvironmentObject private var localization: LocalizationManager

    public let factoryResetManager: FactoryResetManager
    public let onExportBackup: (String) -> Void
    public let onImportBackupURL: (URL) -> Void
    public let onFactoryResetCompleted: () -> Void

    @State private var backupPassword: String = ""
    @State private var revealPassword: Bool = false
    @State private var showImportPicker: Bool = false
    @State private var enteredResetSalonName: String = ""
    @State private var pendingResetAuthRequest: AdaptiveAuthRequest?
    @State private var showConfirmResetAlert: Bool = false
    @State private var statusBanner: String?
    @State private var activeSectionId: String?

    public init(
        viewModel: OwnerHubViewModel,
        factoryResetManager: FactoryResetManager = FactoryResetManager(),
        onExportBackup: @escaping (String) -> Void = { _ in },
        onImportBackupURL: @escaping (URL) -> Void = { _ in },
        onFactoryResetCompleted: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.factoryResetManager = factoryResetManager
        self.onExportBackup = onExportBackup
        self.onImportBackupURL = onImportBackupURL
        self.onFactoryResetCompleted = onFactoryResetCompleted
    }

    public var body: some View {
        let canExport = TextNormalizer.normalizeBackupPassword(backupPassword) != nil
        let canReset = TextNormalizer.normalizeSingleLine(enteredResetSalonName) != nil

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SalonSettingsSectionCard(
                    id: "backup.offline",
                    title: localization.string(for: "settings.backup.section.offline"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Group {
                                if revealPassword {
                                    TextField(localization.string(for: "settings.backup.password_placeholder"), text: $backupPassword)
                                } else {
                                    SecureField(localization.string(for: "settings.backup.password_placeholder"), text: $backupPassword)
                                }
                            }
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)

                            Button {
                                activeSectionId = "backup.offline"
                                revealPassword.toggle()
                            } label: {
                                Image(systemName: revealPassword ? "eye.slash" : "eye")
                                    .foregroundColor(FairQTheme.espressoSecondary)
                                    .frame(width: 40, height: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(revealPassword ? "Hide backup password" : "Show backup password")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(FairQTheme.ivoryBackground)
                        .cornerRadius(9)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                        )

                        Text(localization.string(for: "backup.export.reminder"))
                            .font(.caption)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 12) {
                            Button {
                                activeSectionId = "backup.offline"
                                onExportBackup(backupPassword)
                            } label: {
                                HStack {
                                    Spacer()
                                    Label(localization.string(for: "settings.backup.export_button"), systemImage: "square.and.arrow.up")
                                        .font(.subheadline.bold())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Spacer()
                                }
                                .padding(.horizontal, 8)
                                .foregroundColor(.white)
                                .frame(minHeight: 44)
                                .background(canExport ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!canExport)

                            Button {
                                activeSectionId = "backup.offline"
                                showImportPicker = true
                            } label: {
                                HStack {
                                    Spacer()
                                    Label(localization.string(for: "settings.backup.import_button"), systemImage: "square.and.arrow.down")
                                        .font(.subheadline.bold())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Spacer()
                                }
                                .padding(.horizontal, 8)
                                .foregroundColor(FairQTheme.sageTeal)
                                .frame(minHeight: 44)
                                .background(FairQTheme.ivoryBackground)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(FairQTheme.sageTeal.opacity(0.55), lineWidth: 1)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "backup.reset",
                    title: localization.string(for: "settings.backup.section.reset"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(localization.string(for: "settings.backup.reset_desc"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(
                            localization.string(
                                for: "settings.backup.reset_salon_label",
                                params: ["name": viewModel.liveQueue.salonName]
                            )
                        )
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(FairQTheme.ivoryBackground)
                        .cornerRadius(9)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                        )

                        TextField(localization.string(for: "settings.backup.reset_salon_name"), text: $enteredResetSalonName)
                            .autocorrectionDisabled(true)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(FairQTheme.ivoryBackground)
                            .cornerRadius(9)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
                            )

                        Button(role: .destructive) {
                            activeSectionId = "backup.reset"
                            initiateResetWithPinModal()
                        } label: {
                            HStack {
                                Spacer()
                                Label(localization.string(for: "settings.backup.reset_button"), systemImage: "trash")
                                    .font(.subheadline.bold())
                                Spacer()
                            }
                            .foregroundColor(.white)
                            .frame(minHeight: 44)
                            .background(canReset ? Color.red : FairQTheme.espressoSecondary.opacity(0.35))
                            .cornerRadius(10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!canReset)

                        if let statusBanner {
                            Text(statusBanner)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.red)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
        .sheet(item: $pendingResetAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.liveQueue.authService,
                onDismiss: { pendingResetAuthRequest = nil }
            )
            .environmentObject(localization)
        }
        .alert("Erase All Salon Data?", isPresented: $showConfirmResetAlert) {
            Button(localization.string(for: "settings.backup.reset_button"), role: .destructive) {
                performImmediateReset()
            }
            Button(localization.string(for: "common.cancel"), role: .cancel) {}
        } message: {
            Text(localization.string(for: "settings.backup.reset_desc"))
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [.fairqBackup, .data],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let first = urls.first {
                onImportBackupURL(first)
            }
        }
    }

    private func initiateResetWithPinModal() {
        guard let normEntered = TextNormalizer.normalizeSingleLine(enteredResetSalonName),
              let normExpected = TextNormalizer.normalizeSingleLine(viewModel.liveQueue.salonName),
              normEntered == normExpected else {
            statusBanner = "Salon name does not match."
            return
        }
        statusBanner = nil
        FairQKeyboardDismiss.dismiss()
        pendingResetAuthRequest = AdaptiveAuthRequest(
            title: localization.string(for: "settings.backup.section.reset"),
            mode: .ownerOnly(ownerMode: viewModel.liveQueue.ownerAuthMode, context: .factoryResetInitiation)
        ) {
            showConfirmResetAlert = true
        }
    }

    private func performImmediateReset() {
        do {
            try factoryResetManager.executeImmediateResetVerified(
                enteredSalonName: enteredResetSalonName,
                expectedSalonName: viewModel.liveQueue.salonName
            )
            statusBanner = nil
            enteredResetSalonName = ""
            onFactoryResetCompleted()
        } catch {
            statusBanner = "Salon name does not match."
        }
    }
}
