import AppKit
import SwiftUI

enum SettingsTab: Hashable {
    case general, permissions
}

@Observable
@MainActor
final class SettingsState {
    var tab = SettingsTab.general
    var isOpen = false
    var pendingRestore = false
    private(set) var loginState: NSControl.StateValue = .off
    private let loginItem: LaunchAtLogin

    init(loginItem: LaunchAtLogin) {
        self.loginItem = loginItem
    }

    func refreshLoginItem() { loginState = loginItem.menuState }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard enabled != (loginItem.menuState != .off) else {
            refreshLoginItem()
            return
        }
        loginItem.toggle()
        refreshLoginItem()
    }
}

@MainActor
final class SettingsWindow: NSWindowController, NSWindowDelegate {
    private let permission: WindowPermission
    private let state: SettingsState

    init(permission: WindowPermission, loginItem: LaunchAtLogin, onRestart: @escaping () -> Void) {
        self.permission = permission
        state = SettingsState(loginItem: loginItem)
        super.init(window: nil)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 490, height: 430),
            styleMask: [.titled, .closable], backing: .buffered, defer: false
        )
        panel.title = "Isolate Settings"
        panel.identifier = NSUserInterfaceItemIdentifier("IsolateSettings")
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.delegate = self
        panel.contentViewController = NSHostingController(rootView: SettingsView(
            state: state, permission: permission, onRestart: onRestart,
            updateWindowLevel: { [weak self] in self?.updateWindowLevel() }
        ))
        panel.setContentSize(NSSize(width: 490, height: 430))
        panel.center()
        window = panel
    }

    required init?(coder: NSCoder) { nil }

    func present(tab: SettingsTab?, pendingRestore: Bool) {
        if let tab { state.tab = tab }
        state.pendingRestore = pendingRestore
        state.isOpen = true
        refresh()
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func refresh() {
        guard state.isOpen else { return }
        permission.refresh()
        state.refreshLoginItem()
        updateWindowLevel()
    }

    func updatePendingRestore(_ pending: Bool) { state.pendingRestore = pending }

    func windowWillClose(_ notification: Notification) {
        state.isOpen = false
        updateWindowLevel()
    }

    private func updateWindowLevel() {
        let needsDrag = state.isOpen && state.tab == .permissions &&
            permission.compatibility.allowsBundleDrop && !permission.isGranted
        let settingsIsActive = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ==
            PermissionCompatibility.settingsBundleIdentifier
        window?.level = needsDrag && settingsIsActive ? .floating : .normal
    }
}
