import StoreKit
import SwiftUI

extension OwnerHubView {
    // MARK: - Membership Tab

    func membershipTab(containerSize: CGSize) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                SalonSettingsSectionCard(
                    id: "membership.current",
                    title: localization.string(for: "settings.membership.section.current"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        LabeledContentRow(
                            localization.string(for: "settings.membership.tier"),
                            viewModel.entitlementState.currentTier.rawValue.capitalized
                        )
                        Divider()
                        LabeledContentRow(
                            localization.string(for: "settings.membership.active_cap"),
                            "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)"
                        )
                        Divider()
                        HStack {
                            Text(localization.string(for: "settings.membership.floor_streaming"))
                                .foregroundColor(FairQTheme.espresso)
                            Spacer()
                            let supportsStreaming = viewModel.entitlementState.currentTier.supportsLiveDisplay
                            Image(systemName: supportsStreaming ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.subheadline.bold())
                                .foregroundColor(supportsStreaming ? .green : .red)
                        }
                        if let pending = viewModel.entitlementState.pendingDowngradeTier {
                            Text(
                                localization.string(
                                    for: "settings.membership.pending_downgrade",
                                    params: ["tier": pending.rawValue.capitalized]
                                )
                            )
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FairQTheme.upNextCoralText)
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "membership.plans",
                    title: localization.string(for: "settings.membership.section.plans"),
                    activeSection: $activeSectionId
                ) {
                    Group {
                        if horizontalSizeClass == .regular {
                            let availableWidth = max(320, containerSize.width - 80)
                            let stdFactor: CGFloat = focusedPlanIsPro == false ? 0.625 : (focusedPlanIsPro == true ? 0.375 : 0.5)
                            let proFactor: CGFloat = focusedPlanIsPro == true ? 0.625 : (focusedPlanIsPro == false ? 0.375 : 0.5)
                            HStack(alignment: .top, spacing: 16) {
                                membershipPlanCard(isPro: false)
                                    .frame(width: availableWidth * stdFactor)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                                            activeSectionId = "membership.plans"
                                            focusedPlanIsPro = false
                                        }
                                    }
                                membershipPlanCard(isPro: true)
                                    .frame(width: availableWidth * proFactor)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                                            activeSectionId = "membership.plans"
                                            focusedPlanIsPro = true
                                        }
                                    }
                            }
                        } else {
                            VStack(spacing: 16) {
                                membershipPlanCard(isPro: false)
                                membershipPlanCard(isPro: true)
                            }
                        }
                    }
                }
                .onChange(of: activeSectionId) { newSection in
                    if newSection != "membership.plans", focusedPlanIsPro != nil {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                            focusedPlanIsPro = nil
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "membership.manage",
                    title: localization.string(for: "settings.membership.section.manage"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Button {
                                activeSectionId = "membership.manage"
                                presentOfferCodeRedemption()
                            } label: {
                                Label(localization.string(for: "hub.membership.redeem_code"), systemImage: "giftcard")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(FairQTheme.ivoryBackground)
                                    .cornerRadius(10)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(FairQTheme.sageTeal.opacity(0.45), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isProcessingPurchase)

                            Button {
                                activeSectionId = "membership.manage"
                                Task { await viewModel.restorePurchases() }
                            } label: {
                                Label(localization.string(for: "settings.membership.restore_purchases"), systemImage: "arrow.clockwise")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(FairQTheme.ivoryBackground)
                                    .cornerRadius(10)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isProcessingPurchase)
                        }

                        if viewModel.isProcessingPurchase {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text(localization.string(for: "settings.membership.processing"))
                                    .font(.caption)
                                    .foregroundColor(FairQTheme.espressoSecondary)
                            }
                        }

                        if let status = viewModel.membershipStatusMessage {
                            Text(status)
                                .font(.caption)
                                .foregroundColor(FairQTheme.espressoSecondary)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
        .modifier(OfferCodeRedemptionModifier(isPresented: $showOfferCodeSheet) {
            Task { await viewModel.restorePurchases() }
        })
    }

    func membershipPlanCard(isPro: Bool) -> some View {
        let targetTier: SubscriptionTier = isPro ? .pro : .standard
        let isCurrent = (viewModel.entitlementState.currentTier == targetTier)
        let title = isPro ? "Pro" : "Standard"
        let price = isPro ? "$15" : "$8"
        let subtitle = isPro
            ? localization.string(for: "settings.membership.pro_subtitle")
            : localization.string(for: "settings.membership.standard_subtitle")
        let previewTechCount = isPro ? 20 : 12
        let previewTechs = sampleMembershipPreviewTechnicians(isPro: isPro)
        let benefits: [String] = isPro
            ? [
                localization.string(for: "settings.membership.pro.b1"),
                localization.string(for: "settings.membership.pro.b2"),
                localization.string(for: "settings.membership.pro.b3"),
                localization.string(for: "settings.membership.std.b4"),
                localization.string(for: "settings.membership.std.b5"),
                localization.string(for: "settings.membership.std.b6")
            ]
            : [
                localization.string(for: "settings.membership.std.b1"),
                localization.string(for: "settings.membership.std.b2"),
                localization.string(for: "settings.membership.std.b3"),
                localization.string(for: "settings.membership.std.b4"),
                localization.string(for: "settings.membership.std.b5"),
                localization.string(for: "settings.membership.std.b6")
            ]

        return VStack(alignment: .leading, spacing: 12) {
            // Header & Badge
            HStack(alignment: .center) {
                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
                if isCurrent {
                    Text(localization.string(for: "settings.membership.current_badge"))
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(FairQTheme.sageTeal)
                        .clipShape(Capsule())
                } else if !isPro {
                    Text(localization.string(for: "settings.membership.best_value"))
                        .font(.caption2.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(FairQTheme.lateAmberBg)
                        .clipShape(Capsule())
                }
            }

            // Price Point
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(price)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(FairQTheme.espresso)
                Text(localization.string(for: "settings.membership.per_month"))
                    .font(.subheadline)
                    .foregroundColor(FairQTheme.espressoSecondary)
            }

            Text(subtitle)
                .font(.caption)
                .foregroundColor(FairQTheme.espressoSecondary)

            // Visual Salon Preview for Standard vs. Pro
            ZStack(alignment: .bottomLeading) {
                SalonFloorView(
                    activeTechnicianCount: previewTechCount,
                    renderMode: .staticMode,
                    isObscured: false,
                    isInteractionEnabled: false,
                    seasonalTheme: viewModel.liveQueue.seasonalTheme,
                    floorTileStyle: viewModel.liveQueue.floorTileStyle,
                    wallSlatStyle: viewModel.liveQueue.wallSlatStyle,
                    ongDiaAltarStyle: viewModel.liveQueue.ongDiaAltarStyle,
                    waterFountainStyle: viewModel.liveQueue.waterFountainStyle,
                    uniformMode: viewModel.uniformMode,
                    uniformColorHex: viewModel.uniformColorHex,
                    salonName: viewModel.liveQueue.salonName,
                    technicians: previewTechs,
                    waitingClientPresetIds: isPro ? ["client_f_01", "client_m_01", "client_f_02"] : ["client_f_01"],
                    furnitureStore: viewModel.liveQueue.furnitureStore,
                    characterCache: viewModel.liveQueue.characterCache,
                    aquarium: viewModel.liveQueue.aquarium
                )
                .aspectRatio(1.48, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .background(FairQTheme.ivoryBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(FairQTheme.borderWarm, lineWidth: 1)
                )

                Text(
                    isPro
                        ? localization.string(for: "settings.membership.floor_pro_badge")
                        : localization.string(for: "settings.membership.floor_standard_badge")
                )
                .font(.caption2.bold())
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.55))
                .clipShape(Capsule())
                .padding(8)
            }

            // Benefits Bullet List
            VStack(alignment: .leading, spacing: 8) {
                ForEach(benefits, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 2)
                        Text(item)
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espresso)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // Pro vs. Standard Advantages Callout
            if isPro {
                VStack(alignment: .leading, spacing: 6) {
                    Text(localization.string(for: "settings.membership.pro_advantages_title"))
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 3)
                        Text(localization.string(for: "settings.membership.pro.adv1"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "tv.fill")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 3)
                        Text(localization.string(for: "settings.membership.pro.adv2"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "square.grid.3x3.fill")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 3)
                        Text(localization.string(for: "settings.membership.pro.adv3"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FairQTheme.sageTeal.opacity(0.09))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Spacer(minLength: 8)

            // Bottom CTA Button
            Button {
                activeSectionId = "membership.plans"
                let productId = isPro ? FairQProductIDs.proMonthly : FairQProductIDs.standardMonthly
                Task { await viewModel.purchaseSubscription(productId: productId) }
            } label: {
                HStack {
                    Spacer()
                    Text(
                        isCurrent
                            ? localization.string(for: "settings.membership.current_badge")
                            : (isPro
                                ? localization.string(for: "settings.membership.choose_pro")
                                : localization.string(for: "settings.membership.choose_standard"))
                    )
                    .font(.subheadline.bold())
                    Spacer()
                }
                .foregroundColor(.white)
                .frame(minHeight: 46)
                .background(
                    (isCurrent || viewModel.isProcessingPurchase)
                        ? FairQTheme.espressoSecondary.opacity(0.35)
                        : FairQTheme.sageTeal
                )
                .cornerRadius(10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isCurrent || viewModel.isProcessingPurchase)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(FairQTheme.ivoryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(!isPro ? FairQTheme.sageTeal.opacity(0.7) : FairQTheme.borderWarm, lineWidth: !isPro ? 2 : 1)
        )
    }

    func sampleMembershipPreviewTechnicians(isPro: Bool) -> [FloorTechRenderState] {
        let presets = SalonConstants.starterPresetIds
        if isPro {
            return [
                FloorTechRenderState(id: "pro_1", presetId: presets[0], queueState: .busy, occupiedSeat: .nailDesk(index: 0), activeClientPresetId: "client_f_01"),
                FloorTechRenderState(id: "pro_2", presetId: presets[1], queueState: .busy, occupiedSeat: .nailDesk(index: 2), activeClientPresetId: "client_m_01"),
                FloorTechRenderState(id: "pro_3", presetId: presets[2], queueState: .busy, occupiedSeat: .nailDesk(index: 5), activeClientPresetId: "client_f_02"),
                FloorTechRenderState(id: "pro_4", presetId: presets[3], queueState: .busy, occupiedSeat: .nailDesk(index: 8), activeClientPresetId: "client_m_02"),
                FloorTechRenderState(id: "pro_5", presetId: presets[4], queueState: .busy, occupiedSeat: .pedicureChair(index: 0), activeClientPresetId: "client_f_01"),
                FloorTechRenderState(id: "pro_6", presetId: presets[5], queueState: .busy, occupiedSeat: .pedicureChair(index: 3), activeClientPresetId: "client_m_01"),
                FloorTechRenderState(id: "pro_7", presetId: presets[6], queueState: .busy, occupiedSeat: .pedicureChair(index: 6), activeClientPresetId: "client_f_02"),
                FloorTechRenderState(id: "pro_8", presetId: presets[7], queueState: .idle),
                FloorTechRenderState(id: "pro_9", presetId: presets[8], queueState: .idle)
            ]
        } else {
            return [
                FloorTechRenderState(id: "std_1", presetId: presets[0], queueState: .busy, occupiedSeat: .nailDesk(index: 0), activeClientPresetId: "client_f_01"),
                FloorTechRenderState(id: "std_2", presetId: presets[1], queueState: .busy, occupiedSeat: .nailDesk(index: 3), activeClientPresetId: "client_m_01"),
                FloorTechRenderState(id: "std_3", presetId: presets[2], queueState: .busy, occupiedSeat: .pedicureChair(index: 1), activeClientPresetId: "client_f_02"),
                FloorTechRenderState(id: "std_4", presetId: presets[3], queueState: .idle)
            ]
        }
    }

    func presentOfferCodeRedemption() {
        if #available(iOS 16.0, *) {
            showOfferCodeSheet = true
        } else {
            SKPaymentQueue.default().presentCodeRedemptionSheet()
        }
    }
}

struct OfferCodeRedemptionModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onComplete: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.offerCodeRedemption(isPresented: $isPresented) { _ in
                onComplete()
            }
        } else {
            content
        }
    }
}
