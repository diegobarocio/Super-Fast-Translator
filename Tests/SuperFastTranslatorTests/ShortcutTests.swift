import AppKit
import Carbon
import Testing
@testable import SuperFastTranslator

@MainActor
struct ShortcutTests {
    @Test func recordsAndPersistsACustomCombination() throws {
        let event = try makeEvent(modifiers: [.command, .shift], characters: "K", key: kVK_ANSI_K)
        let shortcut = try #require(Shortcut(event: event))
        #expect(shortcut.keyCode == UInt32(kVK_ANSI_K))
        #expect(shortcut.modifiers == UInt32(cmdKey | shiftKey))
        #expect(shortcut.label == "⌘⇧K")
        let encoded = try JSONEncoder().encode(shortcut)
        #expect(try JSONDecoder().decode(Shortcut.self, from: encoded) == shortcut)
        #expect(Shortcut.standard.label == "⌘⌥T")
    }

    @Test func doesNotClaimOrdinaryTyping() throws {
        let plain = try makeEvent(modifiers: [], characters: "t", key: kVK_ANSI_T)
        let uppercase = try makeEvent(modifiers: .shift, characters: "T", key: kVK_ANSI_T)
        #expect(Shortcut(event: plain) == nil)
        #expect(Shortcut(event: uppercase) == nil)
    }

    private func makeEvent(modifiers: NSEvent.ModifierFlags, characters: String, key: Int) throws -> NSEvent {
        try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                                     timestamp: 0, windowNumber: 0, context: nil, characters: characters,
                                     charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(key)))
    }
}
