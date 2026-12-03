import KeyboardShortcuts
import SwiftUI

struct ShortcutsSettingsView: View {
    let shortcut: ToggleShortcut

    var body: some View {
        Form {
            Section("Keyboard Shortcuts") {
                KeyboardShortcuts.Recorder("Toggle Isolate", shortcut: Binding(
                    get: { shortcut.configured },
                    set: { selection in
                        // The recorder releases its temporary hotkey pause after this callback returns.
                        Task { @MainActor in shortcut.assign(selection) }
                    }
                ))
                .shortcutValidation { candidate in
                    ToggleShortcut.isSettingsShortcut(candidate)
                        ? .disallow(reason: "This shortcut opens Isolate Settings.")
                        : .allow
                }
                .keyboardShortcutsConflictPolicy(.init(systemShortcut: .block))
                Text("Isolate or restore windows from any application.")
                    .foregroundStyle(.secondary)
                if shortcut.configured != nil && shortcut.registered == nil {
                    Label("This shortcut couldn’t be registered. It may be in use. Choose another shortcut.",
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                Text("Hyperkey is supported. Click the shortcut field and press your preferred key combination. To disable the shortcut, clear the field.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
