import SwiftUI

extension OwnerHubView {
    // MARK: - Salon Tab

    var uniformColorBinding: Binding<Color> {
        Binding(
            get: { Color.fromHex(viewModel.uniformColorHex) },
            set: { newColor in
                viewModel.uniformColorHex = newColor.toHexString()
            }
        )
    }

    var salonInfoTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                SalonSettingsSectionCard(
                    id: "salon.identity",
                    title: localization.string(for: "settings.salon.section.identity"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 5) {
                            fieldTitle(localization.string(for: "settings.salon.name.label"))
                            styledTextField(
                                localization.string(for: "settings.salon.name.label"),
                                text: $salonNameDraft
                            )
                            .onSubmit { flushSalonIdentityDrafts() }
                            .onChange(of: salonNameDraft) { _ in
                                scheduleIdentityDraftFlush()
                            }
                            if TextNormalizer.normalizeSingleLine(salonNameDraft) == nil {
                                Text(localization.string(for: "settings.salon.name.error_blank"))
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                            optionTip(localization.string(for: "settings.salon.name.tip"))
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 5) {
                            fieldTitle(localization.string(for: "settings.salon.address.label"))
                            styledTextField(
                                localization.string(for: "settings.salon.address.placeholder"),
                                text: $salonAddressDraft
                            )
                            .onSubmit { flushSalonIdentityDrafts() }
                            .onChange(of: salonAddressDraft) { _ in
                                scheduleIdentityDraftFlush()
                            }
                            optionTip(localization.string(for: "settings.salon.address.tip"))
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 5) {
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "settings.salon.timezone.label"),
                                selection: Binding(
                                    get: { viewModel.timezoneIdentifier },
                                    set: { viewModel.updateTimezone(to: $0) }
                                ),
                                options: FairQTimeZones.americaAndCanadaIdentifiers(including: viewModel.timezoneIdentifier).map { ($0, $0) },
                                isBoldTitle: true,
                                onSelect: { activeSectionId = "salon.identity" }
                            )
                            optionTip(localization.string(for: "settings.salon.timezone.tip"))
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 12) {
                                fieldTitle(localization.string(for: "settings.salon.language.label"))
                                Spacer()
                                FairQSegmentedControl(
                                    selection: Binding(
                                        get: { localization.language },
                                        set: { localization.setLanguage($0) }
                                    ),
                                    options: [
                                        (.en, "English"),
                                        (.vi, "Tiếng Việt")
                                    ],
                                    onSelect: { activeSectionId = "salon.identity" }
                                )
                                .frame(maxWidth: 240)
                            }
                            optionTip(localization.string(for: "settings.salon.language.tip"))
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.theme",
                    title: localization.string(for: "theme.section"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "theme.section"),
                                selection: $themeManager.currentTheme,
                                options: InterfaceTheme.allCases.map { ($0, localization.string(for: $0.localizationKey)) },
                                isBoldTitle: true,
                                onSelect: { activeSectionId = "salon.theme" }
                            )
                            optionTip(localization.string(for: "settings.salon.theme.tip"))
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 5) {
                            Toggle(
                                localization.string(for: "settings.salon.keep_awake.label"),
                                isOn: Binding(
                                    get: { viewModel.liveQueue.keepScreenAwakeWhenClockedIn },
                                    set: {
                                        activeSectionId = "salon.theme"
                                        viewModel.liveQueue.keepScreenAwakeWhenClockedIn = $0
                                    }
                                )
                            )
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            .tint(FairQTheme.sageTeal)
                            optionTip(localization.string(for: "settings.salon.keep_awake.tip"))
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.design",
                    title: localization.string(for: "settings.salon.section.design_and_preview"),
                    activeSection: $activeSectionId
                ) {
                    Group {
                        if horizontalSizeClass == .regular {
                            HStack(alignment: .top, spacing: 18) {
                                salonDesignOptionsColumn
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                salonFloorPreviewColumn
                                    .frame(maxWidth: .infinity, alignment: .top)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 16) {
                                salonFloorPreviewColumn
                                Divider()
                                salonDesignOptionsColumn
                            }
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.uniform",
                    title: localization.string(for: "settings.salon.section.uniform"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            fieldTitle(localization.string(for: "settings.salon.uniform.mode_label"))
                            FairQSegmentedControl(
                                selection: $viewModel.uniformMode,
                                options: [
                                    (.presetColors, localization.string(for: "settings.salon.uniform.preset")),
                                    (.salonUniform, localization.string(for: "settings.salon.uniform.salon_color"))
                                ],
                                onSelect: { activeSectionId = "salon.uniform" }
                            )
                        }

                        if viewModel.uniformMode == .salonUniform {
                            Divider()
                            VStack(alignment: .leading, spacing: 5) {
                                ColorPicker(
                                    localization.string(for: "settings.salon.uniform.color_label"),
                                    selection: uniformColorBinding,
                                    supportsOpacity: false
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(FairQTheme.espresso)
                                optionTip(localization.string(for: "settings.salon.uniform.color_tip"))
                            }
                        }

                        Divider()

                        uniformPreviewBlock
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.logics",
                    title: localization.string(for: "settings.salon.section.queue_logics"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 5) {
                            Toggle(
                                localization.string(for: "settings.salon.late_rule.label"),
                                isOn: Binding(
                                    get: { viewModel.liveQueue.shiftState.lateRule.enabled },
                                    set: {
                                        activeSectionId = "salon.logics"
                                        viewModel.setLateRuleEnabled($0)
                                    }
                                )
                            )
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            .tint(FairQTheme.sageTeal)
                            optionTip(localization.string(for: "settings.salon.late_rule.tip"))
                        }

                        if viewModel.liveQueue.shiftState.lateRule.enabled {
                            Divider()
                            VStack(alignment: .leading, spacing: 5) {
                                Stepper(
                                    localization.string(
                                        for: "settings.salon.grace.label",
                                        params: ["minutes": "\(viewModel.liveQueue.shiftState.lateRule.graceMinutes)"]
                                    ),
                                    value: Binding(
                                        get: { viewModel.liveQueue.shiftState.lateRule.graceMinutes },
                                        set: {
                                            activeSectionId = "salon.logics"
                                            viewModel.setLateRuleGraceMinutes($0)
                                        }
                                    ),
                                    in: 0...120,
                                    step: 5
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(FairQTheme.espresso)
                                optionTip(localization.string(for: "settings.salon.grace.tip"))
                            }
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 5) {
                            Stepper(
                                viewModel.liveQueue.appointmentReductionPct == 0
                                    ? localization.string(for: "settings.salon.appt_reduction.off")
                                    : localization.string(
                                        for: "settings.salon.appt_reduction.value",
                                        params: ["pct": "\(viewModel.liveQueue.appointmentReductionPct)"]
                                    ),
                                value: Binding(
                                    get: { viewModel.liveQueue.appointmentReductionPct },
                                    set: {
                                        activeSectionId = "salon.logics"
                                        viewModel.liveQueue.appointmentReductionPct = $0
                                    }
                                ),
                                in: 0...40,
                                step: 5
                            )
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            optionTip(localization.string(for: "settings.salon.appt_reduction.tip"))
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
    }

    func fieldTitle(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(FairQTheme.espresso)
    }

    func styledTextField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .autocorrectionDisabled(true)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(FairQTheme.ivoryBackground)
            .cornerRadius(9)
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
    }

    func optionTip(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundColor(FairQTheme.espressoSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    var salonDesignOptionsColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            if horizontalSizeClass == .regular {
                Text(localization.string(for: "settings.salon.design.header"))
                    .font(.subheadline.bold())
                    .foregroundColor(FairQTheme.espresso)
            }

            FairQFloorDesignPickersView(
                wallSlatStyle: $viewModel.liveQueue.wallSlatStyle,
                floorTileStyle: $viewModel.liveQueue.floorTileStyle,
                waterFountainStyle: $viewModel.liveQueue.waterFountainStyle,
                ongDiaAltarStyle: $viewModel.liveQueue.ongDiaAltarStyle,
                seasonalTheme: $viewModel.liveQueue.seasonalTheme,
                onSelect: { activeSectionId = "salon.design" }
            )

            Divider()

            // 6. Floor Mode
            HStack {
                Text(localization.string(for: "settings.salon.floor_mode.label"))
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(FairQTheme.espresso)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer()
                FairQSegmentedControl(
                    selection: $viewModel.liveQueue.renderMode,
                    options: [
                        (.live, localization.string(for: "queue.floor.mode.live")),
                        (.staticMode, localization.string(for: "queue.floor.mode.static"))
                    ],
                    onSelect: { activeSectionId = "salon.design" }
                )
                .frame(maxWidth: 190)
            }
        }
    }

    var salonFloorPreviewColumn: some View {
        VStack(alignment: .center, spacing: 8) {
            HStack {
                Text(localization.string(for: "settings.salon.preview.header"))
                    .font(.subheadline.bold())
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
            }

            SalonFloorView(
                activeTechnicianCount: viewModel.liveQueue.activeTechnicianCount,
                renderMode: .staticMode,
                isObscured: false,
                isInteractionEnabled: false,
                cameraFraming: .fitFullRoom,
                seasonalTheme: viewModel.liveQueue.seasonalTheme,
                floorTileStyle: viewModel.liveQueue.floorTileStyle,
                wallSlatStyle: viewModel.liveQueue.wallSlatStyle,
                ongDiaAltarStyle: viewModel.liveQueue.ongDiaAltarStyle,
                waterFountainStyle: viewModel.liveQueue.waterFountainStyle,
                uniformMode: viewModel.uniformMode,
                uniformColorHex: viewModel.uniformColorHex,
                salonName: viewModel.liveQueue.salonName,
                technicians: viewModel.liveQueue.floorTechRenderStates,
                waitingClientPresetIds: viewModel.liveQueue.waitingClientPresetIds,
                furnitureStore: viewModel.liveQueue.furnitureStore,
                characterCache: viewModel.liveQueue.characterCache,
                aquarium: viewModel.liveQueue.aquarium
            )
            .aspectRatio(1.38, contentMode: .fit)
            .frame(maxWidth: .infinity, minHeight: 250)
            .background(FairQTheme.ivoryBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
        }
    }

    var uniformPreviewBlock: some View {
        let previewPresetId = viewModel.liveQueue.shiftState.technicians.values
            .first(where: { $0.activeStatus == .active })?.presetId ?? "tech_f_01"
        let uniformColor = Color.fromHex(viewModel.uniformColorHex)
        let isUniform = (viewModel.uniformMode == .salonUniform)

        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(FairQTheme.ivoryBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isUniform ? uniformColor.opacity(0.65) : FairQTheme.borderWarm, lineWidth: isUniform ? 2 : 1)
                    )

                if let sheet = viewModel.liveQueue.characterCache?.techSheet(presetId: previewPresetId, anim: "idle", angle: .se),
                   let frame = sheet.croppedFrame(at: 0) {
                    let displayFrame: CGImage = {
                        guard isUniform else { return frame }
                        let key = "\(previewPresetId)_idle_se_0"
                        return UniformTintProcessor.tintedClothingImage(
                            from: frame,
                            uniformHex: viewModel.uniformColorHex,
                            cacheKey: key
                        ) ?? frame
                    }()
                    Image(decorative: displayFrame, scale: 2.0)
                        .resizable()
                        .scaledToFit()
                        .padding(6)
                } else {
                    BustAvatarView(
                        presetId: previewPresetId,
                        displayName: "Tech",
                        size: 56,
                        cache: viewModel.liveQueue.characterCache
                    )
                }

                if isUniform {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Circle()
                                .fill(uniformColor)
                                .frame(width: 18, height: 18)
                                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                                .shadow(color: Color.black.opacity(0.15), radius: 2, y: 1)
                                .padding(6)
                        }
                    }
                }
            }
            .frame(width: 84, height: 96)

            VStack(alignment: .leading, spacing: 6) {
                Text(
                    isUniform
                        ? localization.string(for: "settings.salon.uniform.preview_uniform_title")
                        : localization.string(for: "settings.salon.uniform.preview_preset_title")
                )
                .font(.subheadline.bold())
                .foregroundColor(FairQTheme.espresso)
                Text(
                    isUniform
                        ? localization.string(for: "settings.salon.uniform.preview_uniform_desc")
                        : localization.string(for: "settings.salon.uniform.preview_preset_desc")
                )
                .font(.caption)
                .foregroundColor(FairQTheme.espressoSecondary)
                .fixedSize(horizontal: false, vertical: true)

                if isUniform {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(uniformColor)
                            .frame(width: 16, height: 16)
                            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(FairQTheme.borderWarm, lineWidth: 1))
                        Text(viewModel.uniformColorHex)
                            .font(.caption.monospaced().bold())
                            .foregroundColor(FairQTheme.espresso)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Technicians Tab

    func techniciansTab(containerSize: CGSize) -> some View {
        let isTabletLandscape = horizontalSizeClass == .regular && containerSize.width > containerSize.height
        let availableRowWidth = max(320, containerSize.width - 32 - 36 - 20)
        let avatarColumnWidth = availableRowWidth * 0.35
        let techs = viewModel.liveQueue.shiftState.technicians.values
            .filter { $0.activeStatus != .deleted }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        let genderPresets = CuratedCharacterPreset.allPresets.filter { $0.gender == newTechGender }
        let currentAvatarIndex = genderPresets.firstIndex(where: { $0.presetId == newTechPresetId }) ?? 0
        let activePresetId = genderPresets.indices.contains(currentAvatarIndex)
            ? genderPresets[currentAvatarIndex].presetId
            : (genderPresets.first?.presetId ?? "tech_f_01")
        let canAddTech = TextNormalizer.normalizeSingleLine(newTechName) != nil
            && AuthService.validateTechPin(newTechPin)

        let numericPinBinding = Binding<String>(
            get: { newTechPin },
            set: { raw in
                let digitsOnly = raw.filter { $0.isNumber }
                newTechPin = String(digitsOnly.prefix(4))
            }
        )

        let leftInputs = VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                fieldTitle(localization.string(for: "settings.tech.field.name"))
                styledTextField(
                    localization.string(for: "settings.tech.field.name_placeholder"),
                    text: $newTechName
                )
            }

            VStack(alignment: .leading, spacing: 5) {
                fieldTitle(localization.string(for: "settings.tech.field.pin"))
                TextField(
                    localization.string(for: "settings.tech.field.pin_placeholder"),
                    text: numericPinBinding
                )
                .font(.system(.title3, design: .monospaced).bold())
                .foregroundColor(FairQTheme.espresso)
                .multilineTextAlignment(.center)
                .keyboardType(.numberPad)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(FairQTheme.upNextGoldBg.opacity(0.45))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 1.5)
                )
                .shadow(color: FairQTheme.highlightGlow.opacity(0.5), radius: 8, x: 0, y: 0)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldTitle(localization.string(for: "settings.tech.field.gender"))
                FairQSegmentedControl(
                    selection: $newTechGender,
                    options: [
                        (.female, localization.string(for: "portal.character.female")),
                        (.male, localization.string(for: "portal.character.male"))
                    ],
                    onSelect: { activeSectionId = "tech.add" }
                )
            }
            .onChange(of: newTechGender) { gender in
                let matching = CuratedCharacterPreset.allPresets.filter { $0.gender == gender }
                if !matching.contains(where: { $0.presetId == newTechPresetId }),
                   let first = matching.first {
                    newTechPresetId = first.presetId
                }
            }

            Button {
                FairQKeypadFeedback.buttonTap()
                activeSectionId = "tech.add"
                if viewModel.addTechnician(
                    displayName: newTechName,
                    pin4: newTechPin,
                    gender: newTechGender,
                    presetId: activePresetId
                ) != nil {
                    newTechName = ""
                    newTechPin = String(format: "%04d", Int.random(in: 0...9999))
                    let used = Set(
                        viewModel.liveQueue.shiftState.technicians.values
                            .filter { $0.activeStatus != .deleted }
                            .map(\.presetId)
                    )
                    if let nextUnused = genderPresets.first(where: { !used.contains($0.presetId) }) {
                        newTechPresetId = nextUnused.presetId
                    }
                    FairQKeyboardDismiss.dismiss()
                    triggerCreatedDoneToast()
                }
            } label: {
                HStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "person.badge.plus")
                    Text(localization.string(for: "settings.tech.action.add"))
                        .font(.subheadline.bold())
                    Spacer()
                }
                .foregroundColor(.white)
                .frame(minHeight: 46)
                .background(canAddTech ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                .cornerRadius(10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canAddTech)
            .padding(.top, 4)
        }

        let rightAvatarCarousel = VStack(alignment: .center, spacing: 12) {
            HStack(spacing: 6) {
                fieldTitle(localization.string(for: "settings.tech.field.avatar"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Text(
                    localization.string(
                        for: "settings.tech.avatar.counter",
                        params: ["current": "\(currentAvatarIndex + 1)", "total": "\(max(1, genderPresets.count))"]
                    )
                )
                .font(.caption.weight(.semibold))
                .foregroundColor(FairQTheme.espressoSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }

            // Close-up portrait preview
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(FairQTheme.ivoryBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                    )

                BustAvatarView(
                    presetId: activePresetId,
                    displayName: newTechName.isEmpty ? "Tech" : newTechName,
                    size: 164,
                    cache: viewModel.liveQueue.characterCache
                )
            }
            .frame(maxWidth: .infinity, minHeight: 190, maxHeight: 220)

            // Navigation bar under the avatar preview
            HStack(spacing: 4) {
                Button {
                    activeSectionId = "tech.add"
                    guard !genderPresets.isEmpty else { return }
                    let prevIndex = (currentAvatarIndex - 1 + genderPresets.count) % genderPresets.count
                    newTechPresetId = genderPresets[prevIndex].presetId
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(9)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 2)

                HStack(spacing: 2) {
                    ForEach(Array(genderPresets.enumerated()), id: \.element.id) { idx, preset in
                        let isSelected = (idx == currentAvatarIndex)
                        Button {
                            activeSectionId = "tech.add"
                            newTechPresetId = preset.presetId
                        } label: {
                            Circle()
                                .fill(isSelected ? FairQTheme.sageTeal : FairQTheme.borderWarm)
                                .frame(width: isSelected ? 9 : 7, height: isSelected ? 9 : 7)
                                .padding(3)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer(minLength: 2)

                Button {
                    activeSectionId = "tech.add"
                    guard !genderPresets.isEmpty else { return }
                    let nextIndex = (currentAvatarIndex + 1) % genderPresets.count
                    newTechPresetId = genderPresets[nextIndex].presetId
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(9)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(FairQTheme.ivoryBackground)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                if techs.isEmpty {
                    FairQGlowingNoticeBanner(
                        systemImage: "person.badge.plus",
                        text: localization.string(for: "settings.tech.empty_notice"),
                        reduceMotion: reduceMotion
                    )
                }

                SalonSettingsSectionCard(
                    id: "tech.add",
                    title: localization.string(for: "settings.tech.section.add"),
                    activeSection: $activeSectionId
                ) {
                    Group {
                        if horizontalSizeClass == .regular {
                            HStack(alignment: .top, spacing: 20) {
                                leftInputs
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if isTabletLandscape {
                                    rightAvatarCarousel
                                        .frame(width: avatarColumnWidth, alignment: .top)
                                } else {
                                    rightAvatarCarousel
                                        .frame(maxWidth: .infinity, alignment: .top)
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 16) {
                                leftInputs
                                rightAvatarCarousel
                            }
                        }
                    }

                    if viewModel.lastErrorTab == .technicians, let err = viewModel.lastErrorMessage {
                        Text(err)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.red)
                    }
                }

                if !techs.isEmpty {
                    SalonSettingsSectionCard(
                        id: "tech.list",
                        title: localization.string(
                            for: "settings.tech.section.list",
                            params: ["count": "\(techs.count)"]
                        ),
                        activeSection: $activeSectionId
                    ) {
                        VStack(spacing: 0) {
                            ForEach(Array(techs.enumerated()), id: \.element.id) { idx, tech in
                                HStack(spacing: 12) {
                                    BustAvatarView(
                                        presetId: tech.presetId,
                                        displayName: tech.displayName,
                                        size: 40,
                                        cache: viewModel.liveQueue.characterCache
                                    )
                                    .accessibilityHidden(true)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tech.displayName)
                                            .font(.subheadline.bold())
                                            .foregroundColor(FairQTheme.espresso)
                                        if tech.activeStatus == .pausedDowngrade {
                                            Text(localization.string(for: "portal.picker.paused_badge"))
                                                .font(.caption2.bold())
                                                .foregroundColor(FairQTheme.lateAmberText)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(FairQTheme.lateAmberBg)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    Spacer()

                                    if tech.activeStatus == .pausedDowngrade {
                                        Button {
                                            activeSectionId = "tech.list"
                                            _ = viewModel.reactivatePausedTechnician(techId: tech.id)
                                        } label: {
                                            Text(localization.string(for: "settings.tech.action.reactivate"))
                                                .font(.caption.bold())
                                                .foregroundColor(FairQTheme.sageTeal)
                                                .frame(minWidth: 44, minHeight: 40)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    Button {
                                        activeSectionId = "tech.list"
                                        activeSheet = .editTech(tech)
                                    } label: {
                                        Text(localization.string(for: "settings.tech.action.edit"))
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(FairQTheme.sageTeal)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(FairQTheme.sageTeal.opacity(0.12))
                                            .cornerRadius(7)
                                            .frame(minWidth: 44, minHeight: 38)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    Button(role: .destructive) {
                                        activeSectionId = "tech.list"
                                        activeAlert = .deleteTech(tech)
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

                                if idx < techs.count - 1 {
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
