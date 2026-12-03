import AppKit

enum PermissionCompatibility: String, Sendable {
    case accessibility = "Accessibility"
    case deviceControl = "Device Control and Data Access"
    case appProtectionOverride = "System & App Protection Override"

    init(version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) {
        if version.majorVersion < 27 {
            self = .accessibility
        } else if version.majorVersion == 27 && version.minorVersion < 3 {
            self = .deviceControl
        } else {
            self = .appProtectionOverride
        }
    }

    static let settingsBundleIdentifier = "com.apple.systempreferences"
    private static let privacyPane = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"

    var title: String { rawValue }
    var allowsBundleDrop: Bool { self != .appProtectionOverride }
    var openButtonTitle: String { "Open \(title) Settings" }
    var reason: String { "Isolate requires \(title) access to minimise and restore application windows." }
    var privacyNote: String { "Isolate only uses \(title) access to manage your application windows. No personal data is collected or transmitted." }
    var missingHelp: String { "Isolate needs \(title) access. Open Isolate’s Settings to grant it." }
    var recoveryHelp: String { "Keep Isolate open and allow it in Privacy & Security → \(title), then retry." }
    var restoreHelp: String {
        if self == .appProtectionOverride {
            return "Show any hidden apps and check that Isolate is allowed to manage them in Privacy & Security → \(title), then retry."
        }
        return "Show any apps you’ve hidden, then retry."
    }

    var setupInstructions: String {
        if allowsBundleDrop {
            return "In Privacy & Security → \(title), turn on Isolate if it’s listed. Otherwise, drag it in or use the Add (+) button."
        }
        return "In Privacy & Security → \(title), select Isolate from the list of requesting apps. If asked which apps to allow, choose only the ones you want Isolate to manage."
    }

    var dragInstructions: String { "Drag Isolate into the \(title) list in System Settings." }

    var settingsURLs: [URL] {
        let privacyURL = URL(string: Self.privacyPane)!
        // On the split flow, the system request owns navigation to the app approval.
        // The parent pane is the reliable fallback when the request doesn't open it.
        guard allowsBundleDrop else { return [privacyURL] }
        return [URL(string: Self.privacyPane + "?Privacy_Accessibility")!, privacyURL]
    }

    @MainActor
    func openSystemSettings() -> Bool {
        let workspace = NSWorkspace.shared
        for url in settingsURLs where workspace.open(url) { return true }
        guard let settings = workspace.urlForApplication(withBundleIdentifier: Self.settingsBundleIdentifier) else {
            return false
        }
        return workspace.open(settings)
    }
}
