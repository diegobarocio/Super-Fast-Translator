import AppKit
@preconcurrency import ApplicationServices
import FoundationModels
import SwiftUI

@MainActor
final class PalettePanel: NSPanel {
    static let width: CGFloat = 300
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var dismiss: () -> Void = {}

    override var acceptsFirstResponder: Bool { true }
    override func cancelOperation(_ sender: Any?) { dismiss() }

    static func frame(near pointer: NSPoint, within screen: NSRect, height: CGFloat) -> NSRect {
        let gap: CGFloat = 9
        let safe = screen.insetBy(dx: 7, dy: 7)
        let x = min(max(pointer.x + gap, safe.minX), safe.maxX - width)
        let below = pointer.y - gap
        let maxPaletteHeight: CGFloat = 130
        let top = below - maxPaletteHeight >= safe.minY ? below : pointer.y + gap + height
        let y = min(max(top - height, safe.minY), safe.maxY - height)
        return NSRect(x: x, y: y, width: width, height: height)
    }
}

@main
@MainActor
final class SuperFastTranslator: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private static let name = "Super Fast Translator"
    private let lookup = Lookup()
    private let shortcut = GlobalShortcut()
    private var panel: PalettePanel!
    private var host: NSHostingView<PaletteView>!
    private var glass: NSGlassEffectView!
    private var statusItem: NSStatusItem!
    private var contextMenuItem: NSMenuItem!
    private var translateMenuItem: NSMenuItem!
    private var shortcutWindow: NSWindow?
    private var installWindow: NSWindow?
    private var installPair: TranslationPair?
    private var pointer = NSPoint.zero
    private var visibleScreen = NSRect.zero
    private var presentation = 0
    private var isPresented = false
    private var contextTask: Task<Void, Never>?
    private let contextPreference = "useFocusedContext"

    static func main() {
        let app = NSApplication.shared
        let delegate = SuperFastTranslator()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        configurePalette()
        configureMenu()
        shortcut.didChange = { [weak self] in self?.updateShortcutMenu() }
        shortcut.start { [weak self] in
            guard let self else { return }
            if shortcut.isRecording && shortcutWindow?.isKeyWindow == true { return }
            toggle()
        }
        updateShortcutMenu()
        let defaults = UserDefaults.standard
        let savedSource = defaults.string(forKey: "translationSource")
        let savedTarget = defaults.string(forKey: "translationTarget")
        lookup.pairChanged = { pair in
            defaults.set(pair.source.id, forKey: "translationSource")
            defaults.set(pair.target.id, forKey: "translationTarget")
        }
        Task {
            let catalog = await LocalTranslation.languageCatalog()
            if !catalog.isEmpty { lookup.languages = catalog }
            if lookup.pair == TranslationPair(), let savedSource, let savedTarget {
                lookup.restorePair(sourceID: savedSource, targetID: savedTarget)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        shortcut.stop()
    }

    func windowDidResignKey(_ notification: Notification) {
        if notification.object as? NSWindow === panel { hide() }
    }

    private var view: PaletteView {
        PaletteView(lookup: lookup, presentation: presentation, copy: { [weak self] in self?.copy($0) },
                    install: { [weak self] in self?.installLanguages() }, dismiss: { [weak self] in self?.hide() })
    }

    private func configurePalette() {
        panel = PalettePanel(contentRect: NSRect(x: 0, y: 0, width: PalettePanel.width, height: lookup.height),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.setAccessibilityLabel(Self.name)

        host = NSHostingView(rootView: view)
        host.sizingOptions = []
        let surface = NSView(frame: NSRect(origin: .zero, size: panel.frame.size))
        host.frame = surface.bounds
        host.autoresizingMask = [.width, .height]
        glass = NSGlassEffectView(frame: surface.bounds)
        glass.autoresizingMask = [.width, .height]
        glass.cornerRadius = 22
        glass.style = .clear
        glass.contentView = NSView(frame: glass.bounds)
        surface.addSubview(glass)
        surface.addSubview(host)
        panel.contentView = surface
        panel.dismiss = { [weak self] in self?.hide() }
        lookup.resize = { [weak self] in self?.resize() }
    }

    private func configureMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "character.bubble", accessibilityDescription: Self.name)
        let menu = NSMenu()
        func item(_ title: String, _ action: Selector) -> NSMenuItem {
            let row = NSMenuItem(title: title, action: action, keyEquivalent: "")
            row.target = self
            menu.addItem(row)
            return row
        }
        translateMenuItem = item("Traducir", #selector(openFromMenu))
        let settings = item("Configuración…", #selector(openShortcutSettings))
        settings.keyEquivalent = ","
        _ = item("Instalar idiomas…", #selector(installLanguages))
        contextMenuItem = item("Usar contexto del campo activo", #selector(toggleContext))
        updateContextMenu()
        menu.addItem(.separator())
        _ = item("Salir de \(Self.name)", #selector(quit))
        statusItem.menu = menu
    }

    private func updateShortcutMenu() {
        let label = shortcut.current.label
        statusItem.button?.toolTip = shortcut.isRegistered ? "\(Self.name) · \(label)" : Self.name
        translateMenuItem.title = shortcut.isRegistered ? "Traducir    \(label)" : "Traducir"
    }

    @objc private func openShortcutSettings() {
        hide()
        if let shortcutWindow, shortcutWindow.isVisible {
            NSApp.activate()
            shortcutWindow.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 390, height: 132),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Configuración de \(Self.name)"
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: ShortcutSettings(shortcut: shortcut))
        shortcutWindow = window
        window.center()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func toggle() {
        if isPresented { hide() } else { show() }
    }

    @objc private func openFromMenu() { show() }

    private func show() {
        guard !isPresented else { return }
        pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return }
        visibleScreen = screen.visibleFrame
        let sourcePID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        lookup.reset()
        presentation += 1
        host.rootView = view
        glass.alphaValue = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : 0.86
        panel.setFrame(PalettePanel.frame(near: pointer, within: visibleScreen, height: lookup.height), display: false)
        isPresented = true
        panel.makeKeyAndOrderFront(nil)

        if UserDefaults.standard.bool(forKey: contextPreference), AXIsProcessTrusted(),
           SystemLanguageModel.default.isAvailable, let sourcePID, sourcePID != ProcessInfo.processInfo.processIdentifier {
            let read = Task.detached(priority: .userInitiated) { FocusedContext.read(from: sourcePID) }
            contextTask = Task {
                let context = await read.value
                guard !Task.isCancelled, isPresented else { return }
                lookup.setContext(context)
            }
        }
    }

    private func resize() {
        guard isPresented else { return }
        panel.setFrame(PalettePanel.frame(near: pointer, within: visibleScreen, height: lookup.height), display: true)
    }

    private func hide() {
        guard isPresented else { return }
        isPresented = false
        contextTask?.cancel()
        contextTask = nil
        // Order out first so the previous app regains keyboard focus immediately.
        panel.orderOut(nil)
        lookup.reset()
        panel.makeFirstResponder(nil)
    }

    private func copy(_ phrase: String) {
        guard isPresented, phrase == lookup.result || phrase == lookup.suggestion else { return }
        let clipboard = NSPasteboard.general
        clipboard.clearContents()
        if clipboard.setString(phrase, forType: .string) { hide() }
    }

    @objc private func installLanguages() {
        let pair = lookup.pair
        hide()
        if let installWindow, installWindow.isVisible, installPair == pair {
            NSApp.activate()
            installWindow.makeKeyAndOrderFront(nil)
            return
        }
        installWindow?.close()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = Self.name
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: InstallView(pair: pair, shortcut: shortcut, close: { [weak window] in window?.close() }))
        installWindow = window
        installPair = pair
        window.center()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleContext() {
        let enabled = !UserDefaults.standard.bool(forKey: contextPreference)
        UserDefaults.standard.set(enabled, forKey: contextPreference)
        if enabled && !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        }
        updateContextMenu()
    }

    private func updateContextMenu() {
        contextMenuItem.state = UserDefaults.standard.bool(forKey: contextPreference) ? .on : .off
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
