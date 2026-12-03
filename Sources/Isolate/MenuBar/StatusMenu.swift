import AppKit

@MainActor
final class StatusMenu: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let loginItem = LaunchAtLogin()
    private let onToggle: (Bool) -> Void
    private let onQuit: () -> Void
    private var toggleItem: NSMenuItem!
    private var loginMenuItem: NSMenuItem!
    private var aboutItem: NSMenuItem!

    var isActive = false { didSet { updatePresentation() } }
    var isBusy = false { didSet { updatePresentation() } }
    var needsPermission = false { didSet { updatePresentation() } }
    var needsRestoreRetry = false { didSet { updatePresentation() } }

    init(onToggle: @escaping (Bool) -> Void, onQuit: @escaping () -> Void) {
        self.onToggle = onToggle
        self.onQuit = onQuit
        super.init()

        menu.autoenablesItems = false
        toggleItem = addItem("Activate Isolate", action: #selector(toggleFromMenu))
        menu.addItem(.separator())
        loginMenuItem = addItem("Launch at Login", action: #selector(toggleLogin))
        menu.addItem(.separator())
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
            let help = "Isolate needs Accessibility access. Use the right-click menu for details."
            button.setAccessibilityHelp(help)
            button.toolTip = help
        } else if needsRestoreRetry {
            let help = "Some windows are still minimised. Show any hidden apps and click to retry."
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
            let y = button.isFlipped ? button.bounds.maxY : button.bounds.minY
            button.highlight(true)
            menu.popUp(positioning: nil, at: NSPoint(x: button.bounds.minX, y: y), in: button)
            button.highlight(false)
        } else if !isBusy {
            onToggle(false)
        }
    }

    @objc private func toggleFromMenu() { onToggle(true) }
    @objc private func toggleLogin() { loginItem.toggle() }
    @objc private func showAbout() { AboutPanel.show() }
    @objc private func quit() { onQuit() }
}
