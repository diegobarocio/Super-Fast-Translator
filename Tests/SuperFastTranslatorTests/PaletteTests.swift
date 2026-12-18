import Foundation
import Testing
@testable import SuperFastTranslator

@MainActor
struct PaletteTests {
    @Test func panelStaysOnThePointersDisplay() {
        let screen = CGRect(x: -1440, y: 24, width: 1440, height: 876)
        for pointer in [CGPoint(x: -1439, y: 32), CGPoint(x: -1, y: 899), CGPoint(x: -600, y: 500)] {
            let open = PalettePanel.frame(near: pointer, within: screen, height: 46)
            let expanded = PalettePanel.frame(near: pointer, within: screen, height: 130)
            #expect(screen.contains(open))
            #expect(screen.contains(expanded))
            #expect(open.minX == expanded.minX)
            #expect(open.maxY == expanded.maxY || open.minY == expanded.minY)
        }
    }

    @Test func typingOrClosingClearsThePreviousResultImmediately() {
        let lookup = Lookup()
        lookup.update("  Aplazar  ")
        #expect(lookup.result == "postpone")

        lookup.update("aplaz")
        #expect(lookup.result == nil)
        lookup.reset()
        #expect(lookup.query.isEmpty)
        #expect(lookup.height == 46)
    }

    @Test func catalogDistinguishesNativeAndSharedRegionalModels() throws {
        let catalog = LanguageGroup.catalog(from: ["es-ES", "en-US", "en-GB", "zh-Hant-TW", "zh-Hans-CN"].map {
            Locale.Language(identifier: $0)
        })
        let spanish = try #require(catalog.first { $0.id == "es" })
        let mexico = try #require(spanish.variants.first { $0.id == "es-MX" })
        #expect(mexico.name == "Español (México)")
        #expect(mexico.engineID == "es")
        #expect(mexico.sharesModel)
        let english = try #require(catalog.first { $0.id == "en" })
        let british = try #require(english.variants.first { $0.id == "en-GB" })
        #expect(!british.sharesModel)
        let chinese = try #require(catalog.first { $0.id == "zh" })
        let taiwan = try #require(chinese.variants.first { $0.id == "zh-Hant-TW" })
        #expect(taiwan.family != chinese.general.family)
    }

    @Test func choosingTheOtherLanguageSwapsThePair() {
        let lookup = Lookup()
        lookup.update("aplazar")
        lookup.select(.mexicanSpanish, as: .target)
        #expect(lookup.pair.source == .english)
        #expect(lookup.pair.target == .mexicanSpanish)
        #expect(lookup.result == nil)
        lookup.reset()
        #expect(lookup.pair.target == .mexicanSpanish)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SFT_TEST_INSTALLED_LANGUAGES"] == "1"))
    func latestQueryUsesTheInstalledEngine() async throws {
        let lookup = Lookup()
        lookup.update("estoy revisando los cambios")
        try await Task.sleep(for: .milliseconds(130))
        lookup.update("manzana")

        let deadline = ContinuousClock.now + .seconds(10)
        while lookup.status == .searching && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(25))
        }

        #expect(lookup.result?.lowercased() == "apple")
        #expect(lookup.status == .idle)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SFT_TEST_INSTALLED_LANGUAGES"] == "1"))
    func reverseDirectionTranslatesIntoSpanish() async throws {
        let lookup = Lookup()
        lookup.select(.mexicanSpanish, as: .source)
        lookup.swapLanguages()
        #expect(lookup.pair.source == .english)
        #expect(lookup.pair.target == .mexicanSpanish)
        lookup.update("hello")
        let deadline = ContinuousClock.now + .seconds(10)
        while lookup.status == .searching && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(25))
        }
        #expect(lookup.result?.lowercased().contains("hola") == true)
        #expect(lookup.status == .idle)
    }
}
