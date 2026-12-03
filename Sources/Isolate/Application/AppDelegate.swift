import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let windowManager = WindowManager()
    private let permissions = AccessibilityPermission(preferences: Preferences())
    private var menuBar: StatusMenu?
    private var operation: Task<Void, Never>?
    private var isActive = false
    private var isTerminating = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = StatusMenu(
            onToggle: { [weak self] fromMenu in self?.toggle(fromMenu: fromMenu) },
            onQuit: { NSApp.terminate(nil) }
        )
    }

    private var frontmostPID: pid_t? {
        NSWorkspace.shared.frontmostApplication?.processIdentifier
    }

    private func toggle(fromMenu: Bool) {
        guard operation == nil, !isTerminating else { return }

        let pid = frontmostPID
        let wasRestoring = isActive
        menuBar?.isBusy = true
        operation = Task {
            let result = await windowManager.toggle(frontmostPID: pid)
            isActive = result.isActive
            menuBar?.isActive = result.isActive
            menuBar?.needsRestoreRetry = wasRestoring && result.pendingCount > 0
            defer {
                operation = nil
                menuBar?.isBusy = false
            }
            guard !isTerminating else { return }

            permissions.update(trusted: !result.permissionRequired)
            menuBar?.needsPermission = result.permissionRequired
            if result.permissionRequired {
                permissions.explain(fromMenu: fromMenu, pendingRestoration: result.pendingCount > 0)
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !isTerminating else { return .terminateLater }
        guard isActive || operation != nil else { return .terminateNow }

        isTerminating = true
        let inFlight = operation
        Task {
            await inFlight?.value
            menuBar?.isBusy = true
            let result = await windowManager.restore(frontmostPID: frontmostPID)
            isActive = result.isActive
            menuBar?.isActive = result.isActive
            menuBar?.needsPermission = result.permissionRequired
            menuBar?.needsRestoreRetry = result.pendingCount > 0

            let shouldQuit = result.pendingCount == 0 || confirmQuit(with: result)
            if !shouldQuit {
                isTerminating = false
                menuBar?.isBusy = false
            }
            sender.reply(toApplicationShouldTerminate: shouldQuit)
        }
        return .terminateLater
    }

    private func confirmQuit(with result: WindowManager.Report) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Quit with windows still minimised?"
        alert.informativeText = result.permissionRequired
            ? "Keep Isolate open, allow Accessibility access in System Settings, then retry."
            : "Keep Isolate open and show any apps you’ve hidden, then retry."
        alert.addButton(withTitle: "Keep Isolate Open")
        alert.addButton(withTitle: "Quit Anyway")
        NSApp.activate()
        return alert.runModal() == .alertSecondButtonReturn
    }
}
