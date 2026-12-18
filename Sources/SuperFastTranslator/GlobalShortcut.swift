import AppKit
import Carbon
import Observation

struct Shortcut: Codable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let key: String

    static let standard = Self(keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(cmdKey | optionKey), key: "T")

    var label: String {
        [(controlKey, "⌃"), (cmdKey, "⌘"), (optionKey, "⌥"), (shiftKey, "⇧")]
            .filter { modifiers & UInt32($0.0) != 0 }.map(\.1).joined() + key
    }

    init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags
        guard !flags.intersection([.command, .option, .control]).isEmpty else { return nil }
        let mapping: [(NSEvent.ModifierFlags, Int)] = [
            (.command, cmdKey), (.option, optionKey), (.control, controlKey), (.shift, shiftKey)
        ]
        let mask = mapping.reduce(UInt32(0)) { mask, pair in
            flags.contains(pair.0) ? mask | UInt32(pair.1) : mask
        }
        let code = UInt32(event.keyCode)
        let special: [Int: String] = [
            kVK_Space: "Espacio", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Escape: "⎋",
            kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_LeftArrow: "←",
            kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓"
        ]
        if let name = special[Int(code)] {
            self.init(keyCode: code, modifiers: mask, key: name)
        } else if let index = Self.functionKeys.firstIndex(of: Int(code)) {
            self.init(keyCode: code, modifiers: mask, key: "F\(index + 1)")
        } else if let value = event.characters(byApplyingModifiers: []), value.count == 1,
                  value.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) && $0.properties.generalCategory != .privateUse }) {
            self.init(keyCode: code, modifiers: mask, key: value.uppercased())
        } else {
            return nil
        }
    }

    private static let functionKeys = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20
    ]
}

@MainActor
@Observable
final class GlobalShortcut {
    private(set) var current: Shortcut
    private(set) var isRegistered = false
    @ObservationIgnored var isRecording = false
    @ObservationIgnored var didChange: () -> Void = {}

    private static let signature: OSType = 0x414C5655
    private let preference = "globalShortcut"
    @ObservationIgnored private var reference: EventHotKeyRef?
    @ObservationIgnored private var handler: EventHandlerRef?
    @ObservationIgnored private var activeID: UInt32 = 0
    @ObservationIgnored private var onPress: () -> Void = {}

    init() {
        let data = UserDefaults.standard.data(forKey: preference)
        current = data.flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? .standard
    }

    func start(onPress: @escaping () -> Void) {
        self.onPress = onPress
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let event, let data else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard status == noErr else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(data).takeUnretainedValue()
            return MainActor.assumeIsolated { shortcut.handle(key) }
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        if status == noErr { _ = change(to: current) }
    }

    func change(to candidate: Shortcut) -> Bool {
        guard handler != nil else { return false }
        if reference == nil || candidate.keyCode != current.keyCode || candidate.modifiers != current.modifiers {
            let nextID = activeID &+ 1
            var replacement: EventHotKeyRef?
            let status = RegisterEventHotKey(candidate.keyCode, candidate.modifiers,
                                             EventHotKeyID(signature: Self.signature, id: nextID),
                                             GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &replacement)
            guard status == noErr, let replacement else { return false }
            if let reference { UnregisterEventHotKey(reference) }
            reference = replacement
            activeID = nextID
        }

        current = candidate
        isRegistered = true
        if let data = try? JSONEncoder().encode(candidate) { UserDefaults.standard.set(data, forKey: preference) }
        didChange()
        return true
    }

    func stop() {
        if let reference { UnregisterEventHotKey(reference) }
        if let handler { RemoveEventHandler(handler) }
        reference = nil
        handler = nil
        isRegistered = false
    }

    private func handle(_ key: EventHotKeyID) -> OSStatus {
        guard isRegistered, key.signature == Self.signature, key.id == activeID else { return OSStatus(eventNotHandledErr) }
        onPress()
        return noErr
    }
}
