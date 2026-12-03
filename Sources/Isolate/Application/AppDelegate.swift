import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let windowManager = WindowManager()
    private let permission = WindowPermission()
    private let loginItem = LaunchAtLogin()
    private let updates = SoftwareUpdates()
    private lazy var shortcut = ToggleShortcut { [weak self] in
        guard let self, !updates.updateMayInstall else { return }
        toggle()
    }
    private var menuBar: StatusMenu?
    private var settings: SettingsWindow?
    private var settingsShortcut: Any?
    private var operation: Task<Void, Never>?
    private var isActive = false
    private var isTerminating = false
    private var restartRequested = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = StatusMenu(
            loginItem: loginItem,
            permission: permission.compatibility,
            shortcut: shortcut,
            onToggle: { [weak self] in self?.toggle() },
            onSettings: { [weak self] in self?.showSettings() },
            onLoginChange: { [weak self] in self?.settings?.refresh() },
            onCheckForUpdates: { [weak self] in self?.updates.checkForUpdates() },
            canCheckForUpdates: { [weak self] in self?.updates.canRequestUpdateCheck ?? false },
            onQuit: { NSApp.terminate(nil) }
        )
        menuBar?.needsPermission = !permission.refresh()
        permission.onTrustChanged = { [weak self] granted in self?.menuBar?.needsPermission = !granted }

        settingsShortcut = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
            guard NSApp.isActive, modifiers == .command, event.charactersIgnoringModifiers == "," else { return event }
            self?.showSettings()
            return nil
        }

        let preferences = Preferences()
        if !preferences.hasSeenPermissionSetup {
            preferences.hasSeenPermissionSetup = true
            if !permission.isGranted { showSettings(.permissions) }
        }
        updates.start()
        shortcut.start()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        permission.refresh()
        shortcut.refresh()
        settings?.refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        shortcut.stop()
        if let settingsShortcut { NSEvent.removeMonitor(settingsShortcut) }
    }

    private func showSettings(_ tab: SettingsTab? = nil) {
        guard !isTerminating else { return }
        shortcut.refresh()
        if settings == nil {
            settings = SettingsWindow(permission: permission, loginItem: loginItem, updates: updates, shortcut: shortcut) { [weak self] in
                guard let self, !isTerminating else { return }
                if updates.updateMayInstall {
                    let alert = NSAlert()
                    alert.messageText = "An update is in progress"
                    alert.informativeText = "Finish the update before restarting Isolate from Permissions settings."
                    alert.runModal()
                    return
                }
                restartRequested = true
                NSApp.terminate(nil)
            }
        }
        settings?.present(tab: tab, pendingRestore: isActive && !permission.refresh())
    }

    private var frontmostPID: pid_t? {
        NSWorkspace.shared.frontmostApplication?.processIdentifier
    }

    private func toggle() {
        guard operation == nil, !isTerminating else { return }
        guard permission.refresh() else {
            showSettings(.permissions)
            return
        }

        let pid = frontmostPID
        let wasRestoring = isActive
        menuBar?.isBusy = true
        operation = Task {
            let result = await windowManager.toggle(frontmostPID: pid)
            isActive = result.isActive
            menuBar?.isActive = result.isActive
            menuBar?.minimisedCount = result.pendingCount
            menuBar?.needsRestoreRetry = wasRestoring && result.pendingCount > 0
            settings?.updatePendingRestore(wasRestoring && result.pendingCount > 0)
            defer {
                operation = nil
                menuBar?.isBusy = false
            }
            guard !isTerminating else { return }

            permission.refresh()
            if result.permissionRequired {
                showSettings(.permissions)
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !isTerminating else { return .terminateLater }
        isTerminating = true
        guard isActive || operation != nil || restartRequested else { return .terminateNow }

        let inFlight = operation
        Task {
            await inFlight?.value
            menuBar?.isBusy = true
            let result = await windowManager.restore(frontmostPID: frontmostPID)
            isActive = result.isActive
            menuBar?.isActive = result.isActive
            menuBar?.minimisedCount = result.pendingCount
            permission.refresh()
            menuBar?.needsRestoreRetry = result.pendingCount > 0

            let shouldQuit: Bool
            if UpdateTerminationPolicy.defersTermination(pendingWindows: result.pendingCount, updateMayInstall: updates.updateMayInstall) {
                deferUpdate(with: result)
                shouldQuit = false
            } else if restartRequested && !updates.updateMayInstall {
                shouldQuit = await restart(afterRestoring: result)
            } else {
                shouldQuit = result.pendingCount == 0 || confirmQuit(with: result)
            }
            if !shouldQuit {
                isTerminating = false
                restartRequested = false
                menuBar?.isBusy = false
                if result.permissionRequired { showSettings(.permissions) }
            }
            sender.reply(toApplicationShouldTerminate: shouldQuit)
        }
        return .terminateLater
    }

    private func deferUpdate(with result: WindowManager.Report) {
        let alert = NSAlert()
        alert.messageText = "Restore your windows before updating"
        alert.informativeText = recoveryHelp(for: result)
        NSApp.activate()
        alert.runModal()
    }

    private func restart(afterRestoring result: WindowManager.Report) async -> Bool {
        if result.pendingCount > 0 {
            let alert = NSAlert()
            alert.messageText = "Restore your windows before restarting"
            alert.informativeText = recoveryHelp(for: result)
            alert.runModal()
            return false
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = false
        do {
            _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
            return true
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn’t restart Isolate"
            alert.runModal()
            return false
        }
    }

    private func recoveryHelp(for result: WindowManager.Report) -> String {
        result.permissionRequired ? permission.compatibility.recoveryHelp : permission.compatibility.restoreHelp
    }

    private func confirmQuit(with result: WindowManager.Report) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Quit with windows still minimised?"
        alert.informativeText = recoveryHelp(for: result)
        alert.addButton(withTitle: "Keep Isolate Open")
        alert.addButton(withTitle: "Quit Anyway")
        NSApp.activate()
        return alert.runModal() == .alertSecondButtonReturn
    }
}
