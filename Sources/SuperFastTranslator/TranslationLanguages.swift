import Foundation

struct TranslationLanguage: Identifiable, Hashable, Sendable {
    let id: String
    let engineID: String
    let sharesModel: Bool

    private static let displayLocale = Locale(identifier: "es-MX")

    var name: String {
        (Self.displayLocale.localizedString(forIdentifier: id) ?? id).localizedCapitalized
    }

    var code: String {
        let components = Locale.Language.Components(identifier: id)
        let qualifier = components.region?.identifier ?? components.script?.identifier
        return [components.languageCode?.identifier, qualifier]
            .compactMap { $0 }.joined(separator: "-").uppercased()
    }

    var family: String { Self.family(for: engineID) }

    static let spanish = Self(id: "es", engineID: "es", sharesModel: false)
    static let english = Self(id: "en", engineID: "en", sharesModel: false)
    static let mexicanSpanish = Self(id: "es-MX", engineID: "es", sharesModel: true)

    static func family(for id: String) -> String {
        Locale.Language(identifier: id).maximalIdentifier.split(separator: "-").prefix(2).joined(separator: "-")
    }
}

struct TranslationPair: Hashable, Sendable {
    var source = TranslationLanguage.spanish
    var target = TranslationLanguage.english

    mutating func swap() {
        self = Self(source: target, target: source)
    }

    mutating func select(_ language: TranslationLanguage, as role: Role) {
        switch role {
        case .source:
            if language.family == target.family { swap() }
            source = language
        case .target:
            if language.family == source.family { swap() }
            target = language
        }
    }

    enum Role { case source, target }
}

struct LanguageGroup: Identifiable, Sendable {
    let general: TranslationLanguage
    let variants: [TranslationLanguage]
    var id: String { general.id }

    static let initial = [
        Self(general: .spanish, variants: [.mexicanSpanish]),
        Self(general: .english, variants: [])
    ]

    static func catalog(from nativeLanguages: [Locale.Language]) -> [Self] {
        let nativeIDs = nativeLanguages.map(\.maximalIdentifier)
        let groups = Dictionary(grouping: nativeIDs, by: baseCode)
        let locales = Dictionary(grouping: Locale.availableIdentifiers, by: baseCode)

        return groups.map { code, models in
            let general = TranslationLanguage(id: code, engineID: code, sharesModel: false)
            var variants: [String: TranslationLanguage] = [:]
            for model in models {
                let id = regionalID(for: model)
                variants[id] = TranslationLanguage(id: id, engineID: model, sharesModel: false)
            }
            for locale in (locales[code] ?? []) + (code == "es" ? ["es-MX"] : []) {
                let family = TranslationLanguage.family(for: locale)
                guard let model = models.sorted().first(where: { TranslationLanguage.family(for: $0) == family }) else { continue }
                let id = regionalID(for: locale)
                guard id != code, variants[id] == nil else { continue }
                let engine = family == general.family ? code : model
                variants[id] = TranslationLanguage(id: id, engineID: engine, sharesModel: true)
            }
            return Self(general: general, variants: variants.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
        }.sorted { $0.general.name.localizedStandardCompare($1.general.name) == .orderedAscending }
    }

    private static func baseCode(_ identifier: String) -> String {
        Locale.Language.Components(identifier: identifier).languageCode?.identifier ?? identifier
    }

    private static func regionalID(for identifier: String) -> String {
        let parts = Locale.Language.Components(identifier: identifier)
        let code = parts.languageCode?.identifier ?? identifier
        let script = code == "zh" ? Locale.Language(identifier: identifier).maximalIdentifier.split(separator: "-").dropFirst().first.map(String.init) : nil
        return [code, script, parts.region?.identifier].compactMap { $0 }.joined(separator: "-")
    }
}
