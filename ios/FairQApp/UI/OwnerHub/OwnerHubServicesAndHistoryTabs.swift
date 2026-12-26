import SwiftUI

extension OwnerHubView {
    // MARK: - Services Tab

    func servicesTab(containerSize: CGSize) -> some View {
        let isLandscapeTablet = horizontalSizeClass == .regular && containerSize.width > containerSize.height
        let canSaveService = TextNormalizer.normalizeSingleLine(newServiceName) != nil
        let sortedServices = viewModel.liveQueue.catalogServices.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }

        let addServiceCard = SalonSettingsSectionCard(
            id: "services.add",
            title: localization.string(for: "settings.services.section.add"),
            activeSection: $activeSectionId
        ) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    fieldTitle(localization.string(for: "settings.services.field.name"))
                    styledTextField(
                        localization.string(for: "settings.services.field.name"),
                        text: $newServiceName
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        fieldTitle(localization.string(for: "settings.services.field.price"))
                        Spacer()
                        Text("$\(Int(newServicePriceDollars.rounded()))")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(FairQTheme.ivoryBackground)
                            .cornerRadius(7)
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
                            )
                    }
                    Slider(value: $newServicePriceDollars, in: 1...250, step: 1) {
                        Text(localization.string(for: "settings.services.field.price"))
                    } minimumValueLabel: {
                        Text("$1")
                            .font(.caption2.monospacedDigit())
                            .foregroundColor(FairQTheme.espressoSecondary)
                    } maximumValueLabel: {
                        Text("$250")
                            .font(.caption2.monospacedDigit())
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    .tint(FairQTheme.sageTeal)
                }

                VStack(alignment: .leading, spacing: 6) {
                    fieldTitle(localization.string(for: "settings.services.field.station"))
                    StationPhotoSegmentedControl(
                        selection: $newServiceStation,
                        furnitureStore: viewModel.liveQueue.furnitureStore,
                        onSelect: { activeSectionId = "services.add" }
                    )
                }

                if viewModel.lastErrorTab == .services, let err = viewModel.lastErrorMessage {
                    Text(err)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.red)
                }

                Button {
                    FairQKeypadFeedback.buttonTap()
                    activeSectionId = "services.add"
                    let cents = Int(newServicePriceDollars.rounded()) * 100
                    if viewModel.addService(
                        name: newServiceName,
                        priceCents: cents,
                        stationType: newServiceStation,
                        categoryName: SalonConstants.protectedCategoryCanonicalName
                    ) {
                        newServiceName = ""
                        FairQKeyboardDismiss.dismiss()
                        triggerCreatedDoneToast()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                        Text(localization.string(for: "settings.services.action.save"))
                            .font(.subheadline.bold())
                        Spacer()
                    }
                    .foregroundColor(.white)
                    .frame(minHeight: 46)
                    .background(canSaveService ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                    .cornerRadius(10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canSaveService)
            }
        }

        let catalogCard = SalonSettingsSectionCard(
            id: "services.catalog",
            title: localization.string(
                for: "settings.services.section.catalog",
                params: ["count": "\(sortedServices.count)"]
            ),
            activeSection: $activeSectionId
        ) {
            VStack(spacing: 0) {
                ForEach(Array(sortedServices.enumerated()), id: \.element.id) { idx, svc in
                    HStack(spacing: 12) {
                        StationIconPhotoView(
                            stationType: svc.stationType,
                            furnitureStore: viewModel.liveQueue.furnitureStore,
                            size: 36
                        )
                        .padding(4)
                        .background(FairQTheme.ivoryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            Button {
                                activeSectionId = "services.catalog"
                                activeSheet = .editService(svc)
                            } label: {
                                Text(svc.name)
                                    .font(.subheadline.bold())
                                    .underline()
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .multilineTextAlignment(.leading)
                            }
                            .buttonStyle(.plain)
                            Text(Self.formatCatalogPrice(cents: svc.priceCents))
                                .font(.caption.monospacedDigit())
                                .foregroundColor(FairQTheme.espressoSecondary)
                        }
                        Spacer()

                        Button(role: .destructive) {
                            activeSectionId = "services.catalog"
                            activeAlert = .deleteService(svc)
                        } label: {
                            Text("X")
                                .font(.caption.weight(.bold))
                                .foregroundColor(.red)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.red.opacity(0.08))
                                .cornerRadius(7)
                                .frame(minWidth: 38, minHeight: 38)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(localization.string(for: "settings.tech.action.delete"))
                    }
                    .padding(.vertical, 8)

                    if idx < sortedServices.count - 1 {
                        Divider()
                    }
                }
            }
        }

        return Group {
            if isLandscapeTablet {
                HStack(alignment: .top, spacing: 18) {
                    addServiceCard
                        .frame(maxWidth: .infinity, alignment: .top)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            sponsorsAdCard
                            catalogCard
                        }
                        .padding(.bottom, 16)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(16)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        sponsorsAdCard
                        addServiceCard
                        catalogCard
                    }
                    .padding(16)
                }
            }
        }
        .background(FairQTheme.ivoryBackground)
    }

    static func formatCatalogPrice(cents: Int) -> String {
        FairQCurrencyFormat.dollars(cents: cents)
    }

    // MARK: - History Tab (Merged Live Shift Dashboard + History & PDF Export)

    var historyTab: some View {
        let report = viewModel.selectedHistoryReport
        let summary = report.summary
        let isLive = viewModel.isViewingLiveShift
        let snap = viewModel.liveQueue.rosterSnapshot
        let hasEventsLogged = !report.events.isEmpty

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                if viewModel.liveQueue.shiftState.clockTamperingDetected {
                    Text(localization.string(for: "settings.history.clock_mismatch"))
                        .foregroundColor(.red)
                        .font(.caption.bold())
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.08))
                        .cornerRadius(12)
                }

                SalonSettingsSectionCard(
                    id: "history.date",
                    title: localization.string(for: "settings.history.date_label"),
                    activeSection: $activeSectionId
                ) {
                    HStack(spacing: 12) {
                        DatePicker(
                            localization.string(for: "settings.history.date_label"),
                            selection: $viewModel.selectedHistoryDate,
                            in: ...max(viewModel.clock.nowWallClock, viewModel.selectedHistoryDate),
                            displayedComponents: [.date]
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .tint(FairQTheme.sageTeal)

                        Spacer()

                        if !isLive {
                            Button {
                                activeSectionId = "history.date"
                                viewModel.resetHistoryDateToToday()
                            } label: {
                                Text(localization.string(for: "settings.history.today_button"))
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(FairQTheme.sageTeal)
                                    .cornerRadius(8)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "history.live",
                    title: isLive
                        ? localization.string(for: "settings.history.section.live_shift", params: ["date": summary.shiftDate])
                        : localization.string(for: "settings.history.section.past_shift", params: ["date": summary.shiftDate]),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        if !isLive && !hasEventsLogged && summary.servedClientsCount == 0 && summary.totalTenths == 0 {
                            Text(
                                localization.string(
                                    for: "settings.history.no_records_for_date",
                                    params: ["date": summary.shiftDate]
                                )
                            )
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .padding(.vertical, 4)
                        } else {
                            LabeledContentRow(localization.string(for: "settings.history.served_clients"), "\(summary.servedClientsCount)")
                            if isLive {
                                Divider()
                                LabeledContentRow(localization.string(for: "settings.history.active_techs"), "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)")
                                Divider()
                                LabeledContentRow(localization.string(for: "settings.history.status_split"), "\(snap.busy.count) / \(snap.idle.count) / \(snap.onBreak.count)")
                            }
                            Divider()
                            LabeledContentRow(localization.string(for: "settings.history.total_points"), "\(QueueMath.formatTenths(summary.totalTenths)) pts")
                            if !viewModel.omitDollarValuesInPDF {
                                Divider()
                                LabeledContentRow(localization.string(for: "settings.history.shift_revenue"), String(format: "$%.2f", Double(summary.totalRevenueCents) / 100.0))
                            }
                            if isLive {
                                let clockedInTechs = viewModel.liveQueue.shiftState.technicians.values
                                    .filter { $0.activeStatus == .active && $0.isClockedIn }
                                    .sorted {
                                        if $0.turnPointsTenths != $1.turnPointsTenths {
                                            return $0.turnPointsTenths > $1.turnPointsTenths
                                        }
                                        return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
                                    }
                                if !clockedInTechs.isEmpty {
                                    Divider()
                                    VStack(alignment: .leading, spacing: 6) {
                                        ForEach(clockedInTechs) { tech in
                                            LabeledContentRow(
                                                tech.displayName,
                                                "\(QueueMath.formatTenths(tech.turnPointsTenths)) pts"
                                            )
                                        }
                                    }
                                }
                            }
                            Divider()
                            Toggle(
                                localization.string(for: "settings.history.omit_dollars"),
                                isOn: $viewModel.omitDollarValuesInPDF
                            )
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(FairQTheme.espresso)
                            .tint(FairQTheme.sageTeal)

                            Button {
                                activeSectionId = "history.live"
                                guard !isExportingPDF else { return }
                                isExportingPDF = true
                                Task { @MainActor in
                                    defer { isExportingPDF = false }
                                    do {
                                        let url = try await viewModel.exportActiveShiftPDFAsync(localization: localization)
                                        activeSheet = .shareFile(url)
                                    } catch {
                                        NSLog("[FairQ PDF] Export failed: %@", error.localizedDescription)
                                        viewModel.reportHistoryError(localization.string(for: "settings.history.pdf_export_failed"))
                                    }
                                }
                            } label: {
                                HStack {
                                    Spacer()
                                    if isExportingPDF {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    } else {
                                        Label(localization.string(for: "settings.history.export_pdf"), systemImage: "square.and.arrow.up")
                                            .font(.subheadline.bold())
                                    }
                                    Spacer()
                                }
                                .foregroundColor(.white)
                                .frame(minHeight: 44)
                                .background(FairQTheme.sageTeal)
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isExportingPDF)

                            if viewModel.lastErrorTab == .history, let err = viewModel.lastErrorMessage {
                                Text(err)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.red)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                if hasEventsLogged && !summary.techTotals.isEmpty {
                    SalonSettingsSectionCard(
                        id: "history.breakdown",
                        title: localization.string(for: "settings.history.section.breakdown"),
                        activeSection: $activeSectionId
                    ) {
                        VStack(spacing: 10) {
                            ForEach(Array(summary.techTotals.enumerated()), id: \.element.id) { idx, row in
                                LabeledContentRow(row.displayName, "\(row.turnCount) turns • \(QueueMath.formatTenths(row.totalTenths)) pts")
                                if idx < summary.techTotals.count - 1 {
                                    Divider()
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
    }
}
