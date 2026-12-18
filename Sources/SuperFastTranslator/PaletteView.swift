import SwiftUI
@preconcurrency import Translation

struct PaletteView: View {
    let lookup: Lookup
    let presentation: Int
    let copy: (String) -> Void
    let install: () -> Void
    let dismiss: () -> Void
    @FocusState private var queryFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    languageMenu(lookup.pair.source, role: .source)
                    Button {
                        lookup.swapLanguages()
                        queryFocused = true
                    } label: {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 30)
                            .contentShape(.rect(cornerRadius: 8))
                    }
                    .buttonStyle(ResultButtonStyle())
                    .help("Intercambiar idiomas")
                    .accessibilityLabel("Intercambiar idiomas")
                    languageMenu(lookup.pair.target, role: .target)
                }
                Divider().frame(height: 15)
                TextField("Palabra o frase", text: Binding(get: { lookup.query }, set: lookup.update))
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($queryFocused)
                    .accessibilityLabel("Idioma de entrada: \(lookup.pair.source.name)")
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cerrar")
            }
            .padding(.leading, 11)
            .padding(.trailing, 5)
            .frame(height: 46)

            if let result = lookup.result {
                row(result, badge: lookup.pair.target.sharesModel ? "General" : nil)
                if let suggestion = lookup.suggestion {
                    row(suggestion, badge: lookup.pair.target.sharesModel ? lookup.pair.target.code : "Contexto")
                }
            } else {
                switch lookup.status {
                case .idle:
                    EmptyView()
                case .searching:
                    status("Traduciendo…")
                case .install:
                    action("Instalar o verificar idiomas", icon: "arrow.down.circle", perform: install)
                case .retry:
                    action("Reintentar traducción", icon: "arrow.clockwise") { lookup.update(lookup.query) }
                case .unsupported:
                    status("macOS no admite este par de idiomas")
                }
            }
        }
        .frame(width: PalettePanel.width, height: lookup.height, alignment: .top)
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(.linearGradient(colors: [.white.opacity(0.45), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onChange(of: presentation, initial: true) { _, _ in queryFocused = true }
        .onExitCommand(perform: dismiss)
    }

    private func languageMenu(_ language: TranslationLanguage, role: TranslationPair.Role) -> some View {
        let title = role == .source ? "Idioma de origen" : "Idioma de destino"
        return Menu {
            ForEach(lookup.languages) { group in
                if group.variants.isEmpty {
                    languageOption(group.general, selected: language, role: role)
                } else {
                    Menu(group.general.name) {
                        languageOption(group.general, selected: language, role: role)
                        Divider()
                        ForEach(group.variants) { variant in
                            languageOption(variant, selected: language, role: role)
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text(language.code)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                Image(systemName: "chevron.down")
                    .font(.system(size: 6, weight: .semibold))
            }
            .fixedSize()
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("\(title): \(language.name)")
        .accessibilityLabel(title)
        .accessibilityValue(language.name)
    }

    private func languageOption(_ option: TranslationLanguage, selected: TranslationLanguage, role: TranslationPair.Role) -> some View {
        Button {
            lookup.select(option, as: role)
            queryFocused = true
        } label: {
            if option.id == selected.id { Label(option.name, systemImage: "checkmark") }
            else { Text(option.name) }
        }
    }

    private func action(_ title: String, icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                .padding(.horizontal, 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }

    private func status(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            .padding(.horizontal, 14)
    }

    private func row(_ phrase: String, badge: String? = nil) -> some View {
        Button { copy(phrase) } label: {
            HStack(spacing: 8) {
                Text(phrase)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let badge {
                    Text(badge)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "document.on.document")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .contentShape(.rect(cornerRadius: 11))
        }
        .buttonStyle(ResultButtonStyle())
        .help("Copiar \(phrase)")
        .accessibilityLabel(badge.map { "Copiar \(phrase), \($0)" } ?? "Copiar \(phrase)")
        .padding(.horizontal, 5)
        .frame(height: 42, alignment: .top)
    }
}

private struct ResultButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 11)
                    .fill(.primary.opacity(configuration.isPressed ? 0.16 : hovering ? 0.10 : 0.05))
            }
            .onHover { hovering = $0 }
    }
}

struct InstallView: View {
    let pair: TranslationPair
    let shortcut: GlobalShortcut
    let close: () -> Void
    @State private var configuration: TranslationSession.Configuration
    @State private var ready = false
    @State private var failed = false

    init(pair: TranslationPair, shortcut: GlobalShortcut, close: @escaping () -> Void) {
        self.pair = pair
        self.shortcut = shortcut
        self.close = close
        _configuration = State(initialValue: LocalTranslation.configuration(for: pair))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(pair.source.name) → \(pair.target.name)")
                .font(.headline)
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                if failed {
                    Button("Reintentar") {
                        failed = false
                        configuration.invalidate()
                    }
                }
                Button(ready ? "Listo" : "Cerrar", action: close)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 320)
        .translationTask(configuration) { session in
            do {
                // Translating waits for the model and verifies that it actually works.
                let source = Locale(identifier: pair.source.id)
                let code = source.language.languageCode?.identifier ?? pair.source.id
                let sample = source.localizedString(forLanguageCode: code) ?? pair.source.name
                _ = try await session.translate(sample)
                try Task.checkCancellation()
                ready = true
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    private var message: String {
        if ready {
            return shortcut.isRegistered ? "Ya puedes traducir sin conexión con \(shortcut.current.label)."
                : "Ya puedes traducir sin conexión desde la barra de menú."
        }
        if failed { return "macOS aún no pudo traducir. Puedes volver a comprobar los idiomas." }
        return "Verificando los idiomas. Si faltan, macOS te pedirá descargarlos."
    }
}
