import SwiftUI

// MARK: - Edit Technician Sheet

struct EditTechnicianSheet: View {
    let technician: QueuedTechnician
    let cache: CharacterSpriteSheetCache?
    let onSave: (String, String, String?) -> Bool

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String
    @State private var selectedGender: CharacterPresetGender
    @State private var selectedPresetId: String
    @State private var newPin: String = ""
    @State private var activeSectionId: String? = "edit.tech.details"
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 12)]

    init(
        technician: QueuedTechnician,
        cache: CharacterSpriteSheetCache?,
        onSave: @escaping (String, String, String?) -> Bool
    ) {
        self.technician = technician
        self.cache = cache
        self.onSave = onSave
        _displayName = State(initialValue: technician.displayName)
        let initialGender: CharacterPresetGender = technician.presetId.hasPrefix("tech_m_") ? .male : .female
        _selectedGender = State(initialValue: initialGender)
        _selectedPresetId = State(initialValue: technician.presetId)
    }

    private var canSave: Bool {
        TextNormalizer.normalizeSingleLine(displayName) != nil &&
        (newPin.isEmpty || AuthService.validateTechPin(newPin))
    }

    var body: some View {
        let presets = CuratedCharacterPreset.allPresets.filter { $0.gender == selectedGender }
        let numericPinBinding = Binding<String>(
            get: { newPin },
            set: { raw in
                let digits = raw.filter { $0.isNumber }
                newPin = String(digits.prefix(4))
            }
        )

        FairQModalScaffold(
            title: localization.string(for: "settings.tech.action.edit"),
            headerLeading: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            },
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.save"), style: .primary, isEnabled: canSave) {
                    let pinToApply = newPin.isEmpty ? nil : newPin
                    if onSave(displayName, selectedPresetId, pinToApply) {
                        dismiss()
                    } else {
                        errorMessage = localization.string(for: "settings.tech.edit_error")
                    }
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "edit.tech.details",
                        title: technician.displayName,
                        activeSection: $activeSectionId
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(localization.string(for: "settings.tech.field.name"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                TextField(localization.string(for: "settings.tech.field.name_placeholder"), text: $displayName)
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

                            VStack(alignment: .leading, spacing: 5) {
                                Text(localization.string(for: "settings.tech.field.pin"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                TextField(localization.string(for: "settings.tech.field.pin_placeholder"), text: numericPinBinding)
                                    .font(.system(.title3, design: .monospaced).bold())
                                    .foregroundColor(FairQTheme.espresso)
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
                                    .shadow(color: FairQTheme.highlightGlow.opacity(0.45), radius: 6, x: 0, y: 0)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(localization.string(for: "settings.tech.field.gender"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                FairQSegmentedControl(
                                    selection: $selectedGender,
                                    options: [
                                        (.female, localization.string(for: "portal.character.female")),
                                        (.male, localization.string(for: "portal.character.male"))
                                    ],
                                    onSelect: { activeSectionId = "edit.tech.details" }
                                )
                            }
                            .onChange(of: selectedGender) { gender in
                                let matching = CuratedCharacterPreset.allPresets.filter { $0.gender == gender }
                                if !matching.contains(where: { $0.presetId == selectedPresetId }),
                                   let first = matching.first {
                                    selectedPresetId = first.presetId
                                }
                            }
                        }
                    }

                    SalonSettingsSectionCard(
                        id: "edit.tech.avatar",
                        title: localization.string(for: "settings.tech.field.avatar"),
                        activeSection: $activeSectionId
                    ) {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(presets) { preset in
                                let isSelected = (selectedPresetId == preset.presetId)
                                Button {
                                    activeSectionId = "edit.tech.avatar"
                                    selectedPresetId = preset.presetId
                                } label: {
                                    ZStack(alignment: .bottomTrailing) {
                                        BustAvatarView(
                                            presetId: preset.presetId,
                                            displayName: displayName.isEmpty ? technician.displayName : displayName,
                                            size: 60,
                                            cache: cache
                                        )
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption)
                                                .foregroundColor(FairQTheme.sageTeal)
                                                .background(Circle().fill(Color.white))
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(10)
                                    .background(isSelected ? FairQTheme.sageTeal.opacity(0.16) : FairQTheme.ivoryBackground)
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(isSelected ? FairQTheme.sageTeal : FairQTheme.borderWarm, lineWidth: isSelected ? 2 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.red)
                    }
                }
                .padding(16)
            }
        }
    }
}

// MARK: - Edit Service Sheet

struct EditServiceSheet: View {
    let service: CatalogServiceOption
    let furnitureStore: FurnitureSpriteStore?
    let onSave: (String, Int, StationType, String) -> Bool

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var priceDollars: Double
    @State private var didChangePriceSlider: Bool = false
    @State private var stationType: StationType
    @State private var categoryName: String
    @State private var activeSectionId: String? = "edit.service"
    @State private var errorMessage: String?

    init(
        service: CatalogServiceOption,
        furnitureStore: FurnitureSpriteStore?,
        onSave: @escaping (String, Int, StationType, String) -> Bool
    ) {
        self.service = service
        self.furnitureStore = furnitureStore
        self.onSave = onSave
        _name = State(initialValue: service.name)
        let clampedDollars = min(250.0, max(1.0, (Double(service.priceCents) / 100.0).rounded()))
        _priceDollars = State(initialValue: clampedDollars)
        _stationType = State(initialValue: service.stationType)
        _categoryName = State(initialValue: service.categoryName)
    }

    private var canSave: Bool {
        TextNormalizer.normalizeSingleLine(name) != nil
    }

    private var displayedPriceLabel: String {
        if didChangePriceSlider {
            return "$\(Int(priceDollars.rounded()))"
        }
        return FairQCurrencyFormat.dollars(cents: service.priceCents)
    }

    var body: some View {
        FairQModalScaffold(
            title: localization.string(for: "settings.tech.action.edit"),
            headerLeading: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            },
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.save"), style: .primary, isEnabled: canSave) {
                    let cents = didChangePriceSlider ? Int(priceDollars.rounded()) * 100 : service.priceCents
                    let resolvedCategory = TextNormalizer.normalizeSingleLine(categoryName) ?? SalonConstants.protectedCategoryCanonicalName
                    if onSave(name, cents, stationType, resolvedCategory) {
                        dismiss()
                    } else {
                        errorMessage = localization.string(for: "settings.services.edit_error")
                    }
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "edit.service",
                        title: service.name,
                        activeSection: $activeSectionId
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(localization.string(for: "settings.services.field.name"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                TextField(localization.string(for: "settings.services.field.name"), text: $name)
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

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(localization.string(for: "settings.services.field.price"))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(FairQTheme.espresso)
                                    Spacer()
                                    Text(displayedPriceLabel)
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
                                Slider(
                                    value: Binding(
                                        get: { priceDollars },
                                        set: {
                                            priceDollars = $0.rounded()
                                            didChangePriceSlider = true
                                        }
                                    ),
                                    in: 1...250,
                                    label: {
                                        Text(localization.string(for: "settings.services.field.price"))
                                    },
                                    minimumValueLabel: {
                                        Text("$1")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                    },
                                    maximumValueLabel: {
                                        Text("$250")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                    },
                                    onEditingChanged: { editing in
                                        if editing {
                                            didChangePriceSlider = true
                                        }
                                    }
                                )
                                .tint(FairQTheme.sageTeal)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(localization.string(for: "settings.services.field.station"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                StationPhotoSegmentedControl(
                                    selection: $stationType,
                                    furnitureStore: furnitureStore,
                                    onSelect: { activeSectionId = "edit.service" }
                                )
                            }

                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.red)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
    }
}
