import Foundation
import Combine

public enum AppLanguage: String, CaseIterable, Codable, Sendable {
    case en
    case vi
}

public enum StructuredEventType: String, Codable, CaseIterable, Sendable {
    case serviceCompleted = "service_completed"
    case serviceCompletedNoPrice = "service_completed_no_price"
    case serviceStarted = "service_started"
    case techClockIn = "tech_clock_in"
    case techClockOut = "tech_clock_out"
    case techBreakStart = "tech_break_start"
    case techBreakEnd = "tech_break_end"
    case lateRuleApplied = "late_rule_applied"
    case midnightReset = "midnight_reset"
}

/// Immutable event payload stored in SQLite/history and rendered dynamically in the active language
/// so live language switching never mixes English and Vietnamese log entries.
public struct StructuredEventPayload: Codable, Equatable, Sendable {
    public let type: StructuredEventType
    public let parameters: [String: String]

    public init(type: StructuredEventType, parameters: [String: String] = [:]) {
        self.type = type
        self.parameters = parameters
    }
}

@MainActor
public final class LocalizationManager: ObservableObject {
    @Published public private(set) var language: AppLanguage

    private var packs: [AppLanguage: [String: String]] = [:]

    public init(initialLanguage: AppLanguage = .en, bundle: Bundle = .main) {
        self.language = initialLanguage
        self.packs[.en] = Self.loadPack(for: .en, bundle: bundle)
        self.packs[.vi] = Self.loadPack(for: .vi, bundle: bundle)
    }

    /// Testing initializer allowing in-memory language packs without bundle lookups.
    public init(initialLanguage: AppLanguage = .en, packs: [AppLanguage: [String: String]]) {
        self.language = initialLanguage
        self.packs = packs
    }

    public func setLanguage(_ newLanguage: AppLanguage) {
        guard language != newLanguage else { return }
        language = newLanguage
    }

    public func string(for key: String, params: [String: String] = [:]) -> String {
        let template = packs[language]?[key]
            ?? packs[.en]?[key]
            ?? key

        guard !params.isEmpty else { return template }

        var rendered = template
        for (paramKey, value) in params {
            rendered = rendered.replacingOccurrences(of: "{\(paramKey)}", with: value)
        }
        return rendered
    }

    public func renderEvent(_ event: StructuredEventPayload) -> String {
        string(for: "event.\(event.type.rawValue)", params: event.parameters)
    }

    public static func loadPack(for language: AppLanguage, bundle: Bundle = .main) -> [String: String] {
        let url = bundle.url(forResource: language.rawValue, withExtension: "json", subdirectory: "Localization")
            ?? bundle.url(forResource: language.rawValue, withExtension: "json")

        guard let fileURL = url,
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return decoded
    }

    /// Returns any keys present in one language pack but missing in the other.
    public static func missingKeysBetweenPacks(in bundle: Bundle = .main) -> (missingInVi: [String], missingInEn: [String]) {
        let enKeys = Set(loadPack(for: .en, bundle: bundle).keys)
        let viKeys = Set(loadPack(for: .vi, bundle: bundle).keys)
        return (
            missingInVi: enKeys.subtracting(viKeys).sorted(),
            missingInEn: viKeys.subtracting(enKeys).sorted()
        )
    }
}
