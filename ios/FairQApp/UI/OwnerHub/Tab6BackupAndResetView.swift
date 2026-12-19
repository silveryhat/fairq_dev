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
    @State private var enteredResetOwnerPin: String = ""
    @State private var showConfirmResetAlert: Bool = false
    @State private var statusBanner: String?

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
        Form {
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

            Section(header: Text("Factory Reset")) {
                TextField("Confirm exact Salon Name", text: $enteredResetSalonName)
                    .autocorrectionDisabled(true)
                SecureField("Owner Master PIN / Passcode", text: $enteredResetOwnerPin)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                Button("Erase Salon & Reset Now", role: .destructive) {
                    showConfirmResetAlert = true
                }
                .disabled(
                    TextNormalizer.normalizeSingleLine(enteredResetSalonName) == nil ||
                    enteredResetOwnerPin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
            }

            if let statusBanner {
                Section {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
        }
        .alert("Erase All Salon Data?", isPresented: $showConfirmResetAlert) {
            Button("Erase Now", role: .destructive) {
                performImmediateReset()
            }
            Button(localization.string(for: "common.cancel"), role: .cancel) {}
        } message: {
            Text("This immediately deletes all salon technicians, shift history, services, and settings on this device. This cannot be undone.")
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

    private func performImmediateReset() {
        do {
            try factoryResetManager.executeImmediateReset(
                enteredSalonName: enteredResetSalonName,
                expectedSalonName: viewModel.liveQueue.salonName,
                ownerCredential: enteredResetOwnerPin,
                authService: viewModel.liveQueue.authService
            )
            statusBanner = nil
            enteredResetSalonName = ""
            enteredResetOwnerPin = ""
            onFactoryResetCompleted()
        } catch {
            statusBanner = "Salon name or Owner PIN/Passcode incorrect."
        }
    }
}
