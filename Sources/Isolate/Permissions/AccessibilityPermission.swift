import AppKit
import ApplicationServices

@MainActor
final class AccessibilityPermission {
    private let preferences: Preferences
    private var explained = false

    init(preferences: Preferences) {
        self.preferences = preferences
    }

    func update(trusted: Bool) {
        if trusted { explained = false }
    }

    func explain(fromMenu: Bool, pendingRestoration: Bool) {
        guard !explained || fromMenu else { return }
        explained = true

        let alert = NSAlert()
        alert.messageText = "Allow Isolate to manage windows"
        alert.informativeText = pendingRestoration
            ? "Isolate needs Accessibility access to restore the windows it minimised. Turn on Isolate under Privacy & Security → Accessibility, then click the menu bar icon to retry."
            : "Isolate uses Accessibility to minimise and restore windows in other apps. Turn on Isolate under Privacy & Security → Accessibility, then click the menu bar icon to retry."
        let firstRequest = !preferences.hasRequestedAccessibility
        alert.addButton(withTitle: firstRequest ? "Request Access" : "Open System Settings")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        if firstRequest {
            preferences.hasRequestedAccessibility = true
            // The SDK imports kAXTrustedCheckOptionPrompt as a mutable C global in Swift 6.
            let prompt = ["AXTrustedCheckOptionPrompt": true]
            AXIsProcessTrustedWithOptions(prompt as CFDictionary)
        } else if let settings = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.systempreferences") {
            NSWorkspace.shared.openApplication(at: settings, configuration: .init())
        }
    }
}
