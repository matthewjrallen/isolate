import AppKit
import ApplicationServices
import Observation

@Observable
@MainActor
final class WindowPermission {
    let compatibility = PermissionCompatibility()
    private(set) var isGranted = AXIsProcessTrusted()
    private(set) var didRequestAccess = Preferences().hasRequestedAppProtection
    private(set) var navigationError: String?

    var onTrustChanged: ((Bool) -> Void)?

    @discardableResult
    func refresh() -> Bool {
        let trusted = AXIsProcessTrusted()
        if isGranted != trusted {
            isGranted = trusted
            if trusted { navigationError = nil }
            onTrustChanged?(trusted)
        }
        return trusted
    }

    func openSettings() {
        guard !refresh() else { return }
        if !compatibility.allowsBundleDrop && !didRequestAccess { requestAccess() }

        navigationError = compatibility.openSystemSettings() ? nil :
            "Open System Settings manually and go to Privacy & Security → \(compatibility.title)."
    }

    func requestAccess() {
        guard !compatibility.allowsBundleDrop, !refresh() else { return }
        Preferences().hasRequestedAppProtection = true
        didRequestAccess = true
        // kAXTrustedCheckOptionPrompt is exposed as a mutable C global in Swift 6.
        let options = ["AXTrustedCheckOptionPrompt": true]
        AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
}
