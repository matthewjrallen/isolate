import KeyboardShortcuts
import Observation

@Observable
@MainActor
final class ToggleShortcut {
    static let name = KeyboardShortcuts.Name("toggleIsolate")

    private let name: KeyboardShortcuts.Name
    private let onToggle: () -> Void
    private var isListening = false
    private var hasPressed = false
    private(set) var configured: KeyboardShortcuts.Shortcut?
    private(set) var registered: KeyboardShortcuts.Shortcut?

    init(name: KeyboardShortcuts.Name = ToggleShortcut.name, onToggle: @escaping () -> Void) {
        self.name = name
        self.onToggle = onToggle
    }

    func start() {
        guard !isListening else { return }
        isListening = true
        KeyboardShortcuts.disable(name)
        KeyboardShortcuts.onKeyDown(for: name) { [weak self] in self?.handle(.keyDown) }
        KeyboardShortcuts.onKeyUp(for: name) { [weak self] in self?.handle(.keyUp) }
        registerIfAllowed()
        refresh()
    }

    func stop() {
        isListening = false
        hasPressed = false
        KeyboardShortcuts.removeHandler(for: name)
        refresh()
    }

    func assign(_ shortcut: KeyboardShortcuts.Shortcut?) {
        hasPressed = false
        KeyboardShortcuts.disable(name)
        KeyboardShortcuts.setShortcut(shortcut, for: name)
        registerIfAllowed()
        refresh()
    }

    private func registerIfAllowed() {
        if isListening, let shortcut = KeyboardShortcuts.getShortcut(for: name), !Self.isReserved(shortcut) {
            KeyboardShortcuts.enable(name)
        }
    }

    func refresh() {
        configured = KeyboardShortcuts.getShortcut(for: name)
        registered = KeyboardShortcuts.isEnabled(for: name) ? configured : nil
    }

    func handle(_ event: KeyboardShortcuts.EventType) {
        guard isListening else { return }
        switch event {
        case .keyDown:
            hasPressed = true
        case .keyUp:
            // The recorder consumes key-down. A release after recording or rebinding must not toggle.
            guard hasPressed else { return }
            hasPressed = false
            onToggle()
        }
    }

    static func isSettingsShortcut(_ shortcut: KeyboardShortcuts.Shortcut) -> Bool {
        shortcut == .init(.comma, modifiers: .command)
    }

    private static func isReserved(_ shortcut: KeyboardShortcuts.Shortcut) -> Bool {
        !(0...Int(UInt16.max)).contains(shortcut.carbonKeyCode) ||
            !(0...Int(UInt32.max)).contains(shortcut.carbonModifiers) ||
            isSettingsShortcut(shortcut) || shortcut.isTakenBySystem
    }
}
