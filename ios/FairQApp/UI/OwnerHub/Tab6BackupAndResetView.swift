import SwiftUI
import UniformTypeIdentifiers

public extension UTType {
    static let fairqBackup = UTType(exportedAs: "com.fairq.backup", conformingTo: .data)
}

/// Backup & Reset tab — Offline Encrypted Backup (.fairqbackup) & Immediate Factory Reset.
public struct Tab6BackupAndResetView: View {
    private enum BackupActionMode: Equatable {
        case export
        case restore(URL)
    }

    @ObservedObject public var viewModel: OwnerHubViewModel
    @EnvironmentObject private var localization: LocalizationManager

    public let factoryResetManager: FactoryResetManager
    public let onExportBackup: (String) -> Void
    public let onRestoreBackup: (URL, String) async throws -> Void
    public let onFactoryResetCompleted: () -> Void

    @State private var activeBackupMode: BackupActionMode?
    @State private var backupPassword: String = ""
    @State private var revealPassword: Bool = false
    @State private var isRestoring: Bool = false
    @State private var backupStatusError: String?
    @State private var showImportPicker: Bool = false

    @State private var showResetSalonNameModal: Bool = false
    @State private var confirmedResetSalonName: String = ""
    @State private var pendingResetAuthRequest: AdaptiveAuthRequest?
    @State private var statusBanner: String?
    @State private var activeSectionId: String?

    public init(
        viewModel: OwnerHubViewModel,
        factoryResetManager: FactoryResetManager = FactoryResetManager(),
        onExportBackup: @escaping (String) -> Void = { _ in },
        onRestoreBackup: @escaping (URL, String) async throws -> Void = { _, _ in },
        onFactoryResetCompleted: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.factoryResetManager = factoryResetManager
        self.onExportBackup = onExportBackup
        self.onRestoreBackup = onRestoreBackup
        self.onFactoryResetCompleted = onFactoryResetCompleted
    }

    public var body: some View {
        let isPasswordValid = TextNormalizer.normalizeBackupPassword(backupPassword) != nil

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SalonSettingsSectionCard(
                    id: "backup.offline",
                    title: localization.string(for: "settings.backup.section.offline"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Button {
                                activeSectionId = "backup.offline"
                                backupStatusError = nil
                                if case .export = activeBackupMode, isPasswordValid {
                                    onExportBackup(backupPassword)
                                } else {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        activeBackupMode = .export
                                    }
                                }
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
                                .background(FairQTheme.sageTeal)
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                activeSectionId = "backup.offline"
                                backupStatusError = nil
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

                        if let mode = activeBackupMode {
                            Divider()

                            if case .restore(let fileURL) = mode {
                                HStack(spacing: 8) {
                                    Image(systemName: "doc.badge.checkmark")
                                        .foregroundColor(FairQTheme.sageTeal)
                                    Text(fileURL.lastPathComponent)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(FairQTheme.espresso)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                }
                            }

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

                            if case .export = mode {
                                Text(localization.string(for: "backup.export.reminder"))
                                    .font(.caption)
                                    .foregroundColor(FairQTheme.espressoSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Button {
                                activeSectionId = "backup.offline"
                                FairQKeyboardDismiss.dismiss()
                                switch mode {
                                case .export:
                                    onExportBackup(backupPassword)
                                case .restore(let fileURL):
                                    Task { await performRestore(from: fileURL) }
                                }
                            } label: {
                                HStack {
                                    Spacer()
                                    if isRestoring {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    } else {
                                        Text(
                                            mode == .export
                                                ? localization.string(for: "settings.backup.confirm_download")
                                                : localization.string(for: "settings.backup.confirm_restore")
                                        )
                                        .font(.subheadline.bold())
                                    }
                                    Spacer()
                                }
                                .foregroundColor(.white)
                                .frame(minHeight: 44)
                                .background((isPasswordValid && !isRestoring) ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!isPasswordValid || isRestoring)
                        }

                        if let backupStatusError {
                            Text(backupStatusError)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.red)
                                .fixedSize(horizontal: false, vertical: true)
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

                        Button(role: .destructive) {
                            activeSectionId = "backup.reset"
                            statusBanner = nil
                            FairQKeyboardDismiss.dismiss()
                            showResetSalonNameModal = true
                        } label: {
                            HStack {
                                Spacer()
                                Label(localization.string(for: "settings.backup.reset_button"), systemImage: "trash")
                                    .font(.subheadline.bold())
                                Spacer()
                            }
                            .foregroundColor(.white)
                            .frame(minHeight: 44)
                            .background(Color.red)
                            .cornerRadius(10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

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
        .sheet(isPresented: $showResetSalonNameModal) {
            FactoryResetSalonNameModal(
                expectedSalonName: viewModel.liveQueue.salonName,
                onConfirmedName: { enteredName in
                    confirmedResetSalonName = enteredName
                    showResetSalonNameModal = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        initiateResetPinModal()
                    }
                },
                onCancel: {
                    showResetSalonNameModal = false
                }
            )
            .environmentObject(localization)
        }
        .sheet(item: $pendingResetAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.liveQueue.authService,
                onDismiss: { pendingResetAuthRequest = nil }
            )
            .environmentObject(localization)
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [.fairqBackup, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                handleSelectedRestoreFile(url)
            case .failure(let error):
                backupStatusError = error.localizedDescription
            }
        }
    }

    private func handleSelectedRestoreFile(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let data = try Data(contentsOf: url)
            _ = try BackupArchiveHeader.parse(from: data)
            backupStatusError = nil
            backupPassword = ""
            withAnimation(.easeInOut(duration: 0.2)) {
                activeBackupMode = .restore(url)
            }
        } catch {
            activeBackupMode = nil
            backupStatusError = "Selected file is not a valid .fairqbackup archive."
        }
    }

    @MainActor
    private func performRestore(from url: URL) async {
        isRestoring = true
        backupStatusError = nil
        defer { isRestoring = false }
        do {
            try await onRestoreBackup(url, backupPassword)
            backupPassword = ""
            activeBackupMode = nil
        } catch {
            backupStatusError = "Could not restore backup. Please verify the file and password."
        }
    }

    private func initiateResetPinModal() {
        FairQKeyboardDismiss.dismiss()
        pendingResetAuthRequest = AdaptiveAuthRequest(
            title: localization.string(for: "settings.backup.section.reset"),
            mode: .ownerOnly(ownerMode: viewModel.liveQueue.ownerAuthMode, context: .factoryResetInitiation)
        ) {
            performImmediateReset()
        }
    }

    private func performImmediateReset() {
        do {
            try factoryResetManager.executeImmediateResetVerified(
                enteredSalonName: confirmedResetSalonName,
                expectedSalonName: viewModel.liveQueue.salonName,
                databaseManager: viewModel.persistenceStore?.databaseManager
            )
            statusBanner = nil
            confirmedResetSalonName = ""
            onFactoryResetCompleted()
        } catch {
            statusBanner = "Salon name does not match."
        }
    }
}

private struct FactoryResetSalonNameModal: View {
    let expectedSalonName: String
    let onConfirmedName: (String) -> Void
    let onCancel: () -> Void

    @EnvironmentObject private var localization: LocalizationManager
    @State private var enteredName: String = ""
    @State private var errorMessage: String?
    @State private var activeSectionId: String? = "reset.confirm"

    private var isExactMatch: Bool {
        guard let normEntered = TextNormalizer.normalizeSingleLine(enteredName),
              let normExpected = TextNormalizer.normalizeSingleLine(expectedSalonName) else {
            return false
        }
        return normEntered == normExpected
    }

    var body: some View {
        FairQModalScaffold(
            title: localization.string(for: "settings.backup.reset_modal_title"),
            headerLeading: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    FairQKeyboardDismiss.dismiss()
                    onCancel()
                }
            },
            headerTrailing: { EmptyView() }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "reset.confirm",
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
                                    params: ["name": expectedSalonName]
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

                            TextField(localization.string(for: "settings.backup.reset_salon_name"), text: $enteredName)
                                .autocorrectionDisabled(true)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(FairQTheme.ivoryBackground)
                                .cornerRadius(9)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                )

                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.red)
                            }

                            Button(role: .destructive) {
                                FairQKeyboardDismiss.dismiss()
                                if isExactMatch {
                                    errorMessage = nil
                                    onConfirmedName(enteredName)
                                } else {
                                    errorMessage = "Salon name does not match."
                                }
                            } label: {
                                HStack {
                                    Spacer()
                                    Label(localization.string(for: "settings.backup.reset_proceed"), systemImage: "trash")
                                        .font(.subheadline.bold())
                                    Spacer()
                                }
                                .foregroundColor(.white)
                                .frame(minHeight: 46)
                                .background(isExactMatch ? Color.red : FairQTheme.espressoSecondary.opacity(0.35))
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!isExactMatch)
                        }
                    }
                }
                .padding(16)
            }
        }
    }
}
