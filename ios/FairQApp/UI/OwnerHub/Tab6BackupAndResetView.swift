import SwiftUI
import UniformTypeIdentifiers

public extension UTType {
    static let fairqBackup = UTType(exportedAs: "com.fairq.backup", conformingTo: .data)
}

/// Tab 6 — App Settings, Backup, Restore, Language & 1-Hour Factory Reset (Section 5D Tab 6).
public struct Tab6BackupAndResetView: View {
    @ObservedObject public var viewModel: OwnerHubViewModel
    @EnvironmentObject private var localization: LocalizationManager

    public let factoryResetManager: FactoryResetManager
    public let onExportBackup: (String) -> Void
    public let onImportBackupURL: (URL) -> Void

    @State private var backupPassword: String = ""
    @State private var revealPassword: Bool = false
    @State private var showImportPicker: Bool = false
    @State private var enteredResetSalonName: String = ""
    @State private var enteredResetOwnerPin: String = ""
    @State private var statusBanner: String?

    public init(
        viewModel: OwnerHubViewModel,
        factoryResetManager: FactoryResetManager = FactoryResetManager(),
        onExportBackup: @escaping (String) -> Void = { _ in },
        onImportBackupURL: @escaping (URL) -> Void = { _ in }
    ) {
        self.viewModel = viewModel
        self.factoryResetManager = factoryResetManager
        self.onExportBackup = onExportBackup
        self.onImportBackupURL = onImportBackupURL
    }

    public var body: some View {
        Form {
            Section(header: Text(localization.string(for: "setup.language.label"))) {
                Picker("App Language", selection: Binding(
                    get: { localization.language },
                    set: { localization.setLanguage($0) }
                )) {
                    Text("English").tag(AppLanguage.en)
                    Text("Tiếng Việt").tag(AppLanguage.vi)
                }
                .pickerStyle(.segmented)
            }

            Section(header: Text("Offline Encrypted Backup (.fairqbackup)")) {
                HStack {
                    Group {
                        if revealPassword {
                            TextField("Backup Password", text: $backupPassword)
                        } else {
                            SecureField("Backup Password", text: $backupPassword)
                        }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)

                    Button {
                        revealPassword.toggle()
                    } label: {
                        Image(systemName: revealPassword ? "eye.slash" : "eye")
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(revealPassword ? "Hide backup password" : "Show backup password")
                }

                Text(localization.string(for: "backup.export.reminder"))
                    .font(.caption)
                    .foregroundColor(FairQTheme.espressoSecondary)

                Button("Export .fairqbackup") {
                    onExportBackup(backupPassword)
                }
                .disabled(TextNormalizer.normalizeBackupPassword(backupPassword) == nil)

                Button("Import / Restore .fairqbackup") {
                    showImportPicker = true
                }
            }

            Section(header: Text("1-Hour Factory Reset")) {
                if let mins = factoryResetManager.bannerMinutesRemaining() {
                    Text("Salon will be deleted in \(mins) minute(s)")
                        .font(.subheadline.bold())
                        .foregroundColor(.red)
                    Button("Cancel Reset") {
                        try? factoryResetManager.cancelReset()
                        statusBanner = "Factory Reset canceled."
                    }
                    .foregroundColor(FairQTheme.sageTeal)
                } else {
                    TextField("Confirm exact Salon Name", text: $enteredResetSalonName)
                        .autocorrectionDisabled(true)
                    SecureField("Owner Master PIN / Passcode", text: $enteredResetOwnerPin)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                    Button("Schedule Factory Reset (1 Hour)", role: .destructive) {
                        do {
                            try factoryResetManager.initiateReset(
                                enteredSalonName: enteredResetSalonName,
                                expectedSalonName: viewModel.liveQueue.salonName,
                                ownerCredential: enteredResetOwnerPin,
                                authService: viewModel.liveQueue.authService
                            )
                            statusBanner = "Factory Reset scheduled (1 hour grace period)."
                        } catch {
                            statusBanner = "Salon name or Owner PIN/Passcode incorrect."
                        }
                    }
                }
            }

            if let statusBanner {
                Section {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundColor(FairQTheme.espressoSecondary)
                }
            }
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
}
