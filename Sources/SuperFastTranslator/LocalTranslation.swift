import Foundation
@preconcurrency import Translation

enum LocalTranslation {
    static func languageCatalog() async -> [LanguageGroup] {
        let availability: LanguageAvailability
        if #available(macOS 26.4, *) {
            availability = LanguageAvailability(preferredStrategy: .lowLatency)
        } else {
            availability = LanguageAvailability()
        }
        return LanguageGroup.catalog(from: await availability.supportedLanguages)
    }

    private static func session(for pair: TranslationPair) -> TranslationSession {
        let source = Locale.Language(identifier: pair.source.engineID)
        let target = Locale.Language(identifier: pair.target.engineID)
        if #available(macOS 26.4, *) {
            return TranslationSession(installedSource: source, target: target, preferredStrategy: .lowLatency)
        }
        return TranslationSession(installedSource: source, target: target)
    }

    static func configuration(for pair: TranslationPair) -> TranslationSession.Configuration {
        let source = Locale.Language(identifier: pair.source.engineID)
        let target = Locale.Language(identifier: pair.target.engineID)
        if #available(macOS 26.4, *) {
            return .init(source: source, target: target, preferredStrategy: .lowLatency)
        }
        return .init(source: source, target: target)
    }

    static func translate(_ term: String, pair: TranslationPair) async throws -> String {
        let response = try await session(for: pair).translate(term)
        let result = response.targetText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty else { throw TranslationError.nothingToTranslate }
        return result
    }
}
