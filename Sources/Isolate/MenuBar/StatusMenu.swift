import AppKit

@MainActor
final class StatusMenu: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let loginItem: LaunchAtLogin
    private let permission: PermissionCompatibility
    private let onToggle: () -> Void
    private let onSettings: () -> Void
    private let onCheckForUpdates: () -> Void
    private let canCheckForUpdates: () -> Bool
    private let onLoginChange: () -> Void
    private let onQuit: () -> Void
    private var toggleItem: NSMenuItem!
    private var loginMenuItem: NSMenuItem!
    private var aboutItem: NSMenuItem!
    private var checkForUpdatesItem: NSMenuItem!

    var isActive = false { didSet { updatePresentation() } }
    var isBusy = false { didSet { updatePresentation() } }
    var needsPermission = false { didSet { updatePresentation() } }
    var needsRestoreRetry = false { didSet { updatePresentation() } }

    init(loginItem: LaunchAtLogin, permission: PermissionCompatibility, onToggle: @escaping () -> Void,
         onSettings: @escaping () -> Void, onLoginChange: @escaping () -> Void,
         onCheckForUpdates: @escaping () -> Void, canCheckForUpdates: @escaping () -> Bool, onQuit: @escaping () -> Void) {
        self.loginItem = loginItem
        self.permission = permission
        self.onToggle = onToggle
        self.onSettings = onSettings
        self.onLoginChange = onLoginChange
        self.onCheckForUpdates = onCheckForUpdates
        self.canCheckForUpdates = canCheckForUpdates
        self.onQuit = onQuit
        super.init()

        menu.autoenablesItems = false
        toggleItem = addItem("Activate Isolate", action: #selector(toggleFromMenu))
        menu.addItem(.separator())
        loginMenuItem = addItem("Launch at Login", action: #selector(toggleLogin))
        menu.addItem(.separator())
        addItem("Settings…", action: #selector(showSettings)).keyEquivalent = ","
        checkForUpdatesItem = addItem("Check for Updates…", action: #selector(checkForUpdates))
        aboutItem = addItem("About Isolate", action: #selector(showAbout))
        _ = addItem("Quit Isolate", action: #selector(quit))

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updatePresentation()
    }

    private func addItem(_ title: String, action: Selector) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func updatePresentation() {
        toggleItem.title = isActive ? "Deactivate Isolate" : "Activate Isolate"
        toggleItem.isEnabled = !isBusy
        loginMenuItem.isEnabled = !isBusy
        aboutItem.isEnabled = !isBusy

        guard let button = statusItem.button else { return }
        let label = isActive ? "Isolate active" : "Isolate inactive"
        let symbol = isActive ? "dot.viewfinder" : "viewfinder"
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label) {
            image.isTemplate = true
            button.image = image
        }
        button.setAccessibilityLabel(label)
        if needsPermission {
            let help = permission.missingHelp
            button.setAccessibilityHelp(help)
            button.toolTip = help
        } else if needsRestoreRetry {
            let help = "Some windows are still minimised. \(permission.restoreHelp)"
            button.setAccessibilityHelp(help)
            button.toolTip = help
        } else {
            button.setAccessibilityHelp("Click to toggle window isolation. Right-click for more options.")
            button.toolTip = label
        }
    }

    @objc private func statusItemClicked() {
        guard let button = statusItem.button else { return }
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            loginMenuItem.state = loginItem.menuState
            checkForUpdatesItem.isEnabled = canCheckForUpdates()
            let y = button.isFlipped ? button.bounds.maxY : button.bounds.minY
            button.highlight(true)
            menu.popUp(positioning: nil, at: NSPoint(x: button.bounds.minX, y: y), in: button)
            button.highlight(false)
        } else if !isBusy {
            onToggle()
        }
    }

    @objc private func toggleFromMenu() { onToggle() }
    @objc private func toggleLogin() {
        loginItem.toggle()
        onLoginChange()
    }
    @objc private func showSettings() { onSettings() }
    @objc private func checkForUpdates() { onCheckForUpdates() }
    @objc private func showAbout() { AboutPanel.show() }
    @objc private func quit() { onQuit() }
}
