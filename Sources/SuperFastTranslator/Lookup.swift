import Foundation
import Observation
import OSLog
@preconcurrency import Translation

@MainActor
@Observable
final class Lookup {
    private static let log = Logger(subsystem: "com.alvuelo.translator", category: "translation")

    private(set) var query = ""
    private(set) var result: String?
    private(set) var suggestion: String?
    private(set) var status: Status = .idle
    private(set) var pair = TranslationPair()
    var languages = LanguageGroup.initial

    @ObservationIgnored var resize: () -> Void = {}
    @ObservationIgnored var pairChanged: (TranslationPair) -> Void = { _ in }
    @ObservationIgnored private var context: String?
    @ObservationIgnored private var cache: [Query: String] = [:]
    @ObservationIgnored private var translation: Task<Void, Never>?
    @ObservationIgnored private var refinement: Task<Void, Never>?

    enum Status: Equatable {
        case idle, searching, install, retry, unsupported
    }

    private struct Query: Hashable {
        let text: String
        let pair: TranslationPair
    }

    var height: CGFloat {
        46 + (result == nil ? (status == .idle ? 0 : 34) : 42) + (suggestion == nil ? 0 : 42)
    }

    func reset() {
        context = nil
        update("")
    }

    func setContext(_ value: String?) {
        context = value
        refine(query.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func select(_ language: TranslationLanguage, as role: TranslationPair.Role) {
        var next = pair
        next.select(language, as: role)
        changePair(next, input: query)
    }

    func swapLanguages() {
        var next = pair
        next.swap()
        changePair(next, input: suggestion ?? result ?? query)
    }

    func restorePair(sourceID: String, targetID: String) {
        let choices = languages.flatMap { [$0.general] + $0.variants }
        guard let source = choices.first(where: { $0.id == sourceID }),
              let target = choices.first(where: { $0.id == targetID }), source.family != target.family else { return }
        changePair(TranslationPair(source: source, target: target), input: query)
    }

    private func changePair(_ next: TranslationPair, input: String) {
        guard next != pair else { return }
        pair = next
        pairChanged(next)
        update(input)
    }

    func update(_ input: String) {
        translation?.cancel()
        refinement?.cancel()
        query = String(input.prefix(240))
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        result = nil
        suggestion = nil
        status = .idle
        defer { resize() }
        guard !term.isEmpty else { return }

        let request = Query(text: term, pair: pair)
        let glossaryResult = pair == TranslationPair() ? Self.glossary[term.lowercased()] : nil
        if let immediate = glossaryResult ?? cache[request] {
            result = immediate
            refine(term)
            return
        }

        status = .searching
        translation = Task {
            do {
                try await Task.sleep(for: .milliseconds(120))
                let text = try await LocalTranslation.translate(term, pair: request.pair)
                try Task.checkCancellation()
                if cache.count >= 128 { cache.removeAll(keepingCapacity: true) }
                cache[request] = text
                result = text
                status = .idle
                refine(term)
            } catch {
                guard !Task.isCancelled else { return }
                switch error {
                case TranslationError.notInstalled: status = .install
                case TranslationError.unsupportedLanguagePairing,
                     TranslationError.unsupportedSourceLanguage,
                     TranslationError.unsupportedTargetLanguage: status = .unsupported
                default: status = .retry
                }
                let failure = error as NSError
                Self.log.error("Translation failed (\(failure.domain, privacy: .public): \(failure.code))")
            }
            resize()
        }
    }

    private func refine(_ term: String) {
        refinement?.cancel()
        let context = self.context
        let pair = self.pair
        guard context != nil || pair.target.sharesModel, let result, !term.isEmpty else { return }
        refinement = Task {
            do {
                try await Task.sleep(for: .milliseconds(180))
                guard let phrase = try await refinedTranslation(of: term, base: result, pair: pair, context: context),
                      !Task.isCancelled,
                      phrase.caseInsensitiveCompare(result) != .orderedSame else { return }
                suggestion = phrase
                resize()
            } catch {
                // A missing or busy model leaves the base translation usable.
            }
        }
    }

    private static let glossary = [
        "aclarar": "clarify", "acordar": "agree on", "actualizar": "update",
        "adjuntar": "attach", "agradecer": "thank", "alcance": "scope",
        "ampliar": "expand", "anticipar": "anticipate", "aplazar": "postpone",
        "apoyar": "support", "aprobación": "approval", "aprobar": "approve",
        "asunto": "subject", "avisar": "let someone know", "borrador": "draft",
        "brindar": "provide", "cerrar": "close", "confirmar": "confirm",
        "coordinar": "coordinate", "corregir": "correct", "cotización": "quote",
        "cumplir": "meet", "dar seguimiento": "follow up", "descartar": "rule out",
        "desglosar": "break down", "disponibilidad": "availability",
        "en cuanto a": "regarding", "entregable": "deliverable", "entregar": "deliver",
        "enviar": "send", "especificar": "specify", "estimación": "estimate",
        "factura": "invoice", "fecha límite": "deadline", "firmar": "sign",
        "hallazgo": "finding", "hito": "milestone", "incorporar": "include",
        "inquietud": "concern", "modificar": "modify", "negociar": "negotiate",
        "notificar": "notify", "pendiente": "pending", "plazo": "time frame",
        "posponer": "postpone", "presupuesto": "budget", "priorizar": "prioritize",
        "propuesta": "proposal", "prórroga": "extension", "recopilar": "gather",
        "reembolsar": "refund", "reenviar": "forward", "reprogramar": "reschedule",
        "respaldo": "backup", "retrasar": "delay", "revisar": "review",
        "seguimiento": "follow-up", "solicitar": "request", "subrayar": "underline",
        "vencimiento": "due date", "vigente": "current"
    ]
}
