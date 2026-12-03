import AppKit
import ServiceManagement

@MainActor
struct LaunchAtLogin {
    private let service = SMAppService.mainApp

    var menuState: NSControl.StateValue {
        switch service.status {
        case .enabled: .on
        case .requiresApproval: .mixed
        default: .off
        }
    }

    func toggle() {
        do {
            switch service.status {
            case .enabled, .requiresApproval:
                try service.unregister()
            default:
                try service.register()
                if service.status == .requiresApproval {
                    showApproval()
                }
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn’t change Launch at Login"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: "OK")
            NSApp.activate()
            alert.runModal()
        }
    }

    private func showApproval() {
        let alert = NSAlert()
        alert.messageText = "Approve Isolate as a login item"
        alert.informativeText = "Allow Isolate in Login Items to start it automatically when you sign in."
        alert.addButton(withTitle: "Open Login Items")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}
