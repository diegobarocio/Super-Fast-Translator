import AppKit
import Carbon
import SwiftUI

struct ShortcutSettings: View {
    let shortcut: GlobalShortcut
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Abrir traductor")
                Spacer()
                ShortcutRecorder(title: shortcut.isRegistered ? shortcut.current.label : "Grabar atajo…", submit: save, recordingChanged: { shortcut.isRecording = $0 }) {
                    message = "Usa ⌘, ⌥ o ⌃ junto con una tecla."
                }
                .frame(width: 158, height: 26)
            }
            Text(message ?? (shortcut.isRegistered
                ? "Haz clic en el atajo y presiona una nueva combinación."
                : "\(shortcut.current.label) no está disponible. Graba otra combinación."))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Restaurar predeterminado") { save(.standard) }
                    .disabled(shortcut.isRegistered && shortcut.current == .standard)
            }
        }
        .padding(20)
        .frame(width: 390)
    }

    private func save(_ value: Shortcut) {
        if shortcut.change(to: value) {
            message = nil
        } else {
            message = "\(value.label) no está disponible. Prueba otra combinación."
        }
    }
}

private struct ShortcutRecorder: NSViewRepresentable {
    let title: String
    let submit: (Shortcut) -> Void
    let recordingChanged: (Bool) -> Void
    let reject: () -> Void

    func makeNSView(context: Context) -> RecorderButton {
        let button = RecorderButton()
        button.bezelStyle = .rounded
        button.target = button
        button.action = #selector(RecorderButton.begin)
        return button
    }

    func updateNSView(_ button: RecorderButton, context: Context) {
        button.idleTitle = title
        button.submit = submit
        button.recordingChanged = recordingChanged
        button.reject = reject
    }

    final class RecorderButton: NSButton {
        var idleTitle = "" { didSet { updateTitle() } }
        var submit: (Shortcut) -> Void = { _ in }
        var recordingChanged: (Bool) -> Void = { _ in }
        var reject: () -> Void = {}
        private var recording = false

        @objc func begin() {
            if recording { finish(); return }
            guard window?.makeFirstResponder(self) == true else { return }
            recording = true
            recordingChanged(true)
            updateTitle()
        }

        override func keyDown(with event: NSEvent) {
            guard recording else { super.keyDown(with: event); return }
            if event.isARepeat { return }
            if event.keyCode == UInt16(kVK_Escape) && event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty {
                finish()
            } else if let shortcut = Shortcut(event: event) {
                finish()
                submit(shortcut)
            } else {
                reject()
            }
        }

        override func resignFirstResponder() -> Bool {
            finish()
            return super.resignFirstResponder()
        }

        private func finish() {
            guard recording else { return }
            recording = false
            recordingChanged(false)
            updateTitle()
        }

        private func updateTitle() {
            title = recording ? "Presiona el nuevo atajo…" : idleTitle
            setAccessibilityLabel(recording ? "Presiona el nuevo atajo o Esc para cancelar" : "Cambiar atajo, \(idleTitle)")
        }
    }
}
