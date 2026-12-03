import AppKit
import Observation
import Sparkle

@Observable
@MainActor
final class SoftwareUpdates: NSObject, SPUUpdaterDelegate {
    private(set) var isConfigured = false
    private(set) var canCheckForUpdates = false

    private var automaticChecks = false
    private var automaticInstallation = false
    private var installationPending = false
    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []

    var installedVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    }

    var automaticallyChecks: Bool {
        get { automaticChecks }
        set {
            controller?.updater.automaticallyChecksForUpdates = newValue
            refresh()
        }
    }

    var automaticallyInstalls: Bool {
        get { automaticInstallation }
        set {
            guard automaticChecks else { return }
            controller?.updater.automaticallyDownloadsUpdates = newValue
            refresh()
        }
    }

    var updateMayInstall: Bool {
        installationPending || controller?.updater.sessionInProgress == true
    }

    var canRequestUpdateCheck: Bool {
        controller?.updater.canCheckForUpdates ?? true
    }

    func start() {
        guard controller == nil, UpdateConfiguration(info: Bundle.main.infoDictionary ?? [:]) != nil else { return }

        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
        self.controller = controller
        isConfigured = true
        let updater = controller.updater
        observations = [
            observe(updater, \.canCheckForUpdates),
            observe(updater, \.automaticallyChecksForUpdates),
            observe(updater, \.automaticallyDownloadsUpdates),
        ]
        controller.startUpdater()
        refresh()
    }

    func checkForUpdates() {
        guard canRequestUpdateCheck else { return }
        NSApp.activate()
        if let controller {
            controller.checkForUpdates(nil)
        } else {
            let alert = NSAlert()
            alert.messageText = "Updates are unavailable in this build"
            alert.informativeText = "Visit Isolate’s GitHub Releases page to check for a newer version."
            alert.addButton(withTitle: "View Release History")
            alert.addButton(withTitle: "Close")
            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(UpdateConfiguration.releaseHistory)
            }
        }
    }

    func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) {
        installationPending = true
    }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock: @escaping () -> Void) -> Bool {
        installationPending = true
        return false
    }

    func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice,
                 forUpdate item: SUAppcastItem, state: SPUUserUpdateState) {
        if choice == .skip && state.stage == .installing { installationPending = false }
    }

    private func observe<Value>(_ updater: SPUUpdater, _ keyPath: KeyPath<SPUUpdater, Value>) -> NSKeyValueObservation {
        updater.observe(keyPath, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
    }

    private func refresh() {
        guard let updater = controller?.updater else { return }
        canCheckForUpdates = updater.canCheckForUpdates
        automaticChecks = updater.automaticallyChecksForUpdates
        automaticInstallation = updater.automaticallyDownloadsUpdates
    }
}
