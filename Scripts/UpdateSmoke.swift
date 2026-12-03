// The shipping app uses Sparkle's native UI. This driver makes choices only for
// a temporary test bundle and reports whether Sparkle actually replaced it.
import AppKit
import Carbon.HIToolbox
import Sparkle

@MainActor
final class TestDriver: NSObject, SPUUserDriver {
    enum Outcome {
        case available, current, installed(relaunched: Bool), failed(NSError)
    }

    let install: Bool
    var outcome: Outcome?
    var sawReleaseNotes = false

    init(install: Bool) { self.install = install }

    func show(_ request: SPUUpdatePermissionRequest) async -> SUUpdatePermissionResponse {
        SUUpdatePermissionResponse(automaticUpdateChecks: false, sendSystemProfile: false)
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {}

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState) async -> SPUUserUpdateChoice {
        sawReleaseNotes = appcastItem.itemDescription?.contains("Isolated update fixture") == true
        if !install { outcome = .available }
        return install ? .install : .dismiss
    }

    func showUpdateNotFoundWithError(_ error: any Error) async { outcome = .current }
    func showUpdaterError(_ error: any Error) async { outcome = .failed(error as NSError) }
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}
    func showDownloadInitiated(cancellation: @escaping () -> Void) {}
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {}
    func showDownloadDidReceiveData(ofLength length: UInt64) {}
    func showDownloadDidStartExtractingUpdate() {}
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showReadyToInstallAndRelaunch() async -> SPUUserUpdateChoice { .install }
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {}
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool) async { outcome = .installed(relaunched: relaunched) }
    func dismissUpdateInstallation() {}
}

@main
@MainActor
struct Smoke {
    static func main() async {
        let arguments = CommandLine.arguments
        guard arguments.count == 3,
              let bundle = Bundle(path: arguments[1]),
              let identifier = bundle.bundleIdentifier, identifier.hasPrefix("com.isolate.macos.sparkle-test."),
              bundle.object(forInfoDictionaryKey: "IsolateLoopbackUpdateTest") as? Bool == true,
              let defaults = UserDefaults(suiteName: identifier) else { fail("Expected an isolated update fixture.") }

        let scenario = arguments[2]
        // Seed the KeyboardShortcuts preferences for the fixture's temporary bundle identifier.
        let shortcutKey = "KeyboardShortcuts_toggleIsolate"
        let shortcut = "{\"carbonKeyCode\":\(kVK_F18),\"carbonModifiers\":\(controlKey | optionKey | shiftKey | cmdKey)}"
        let originalBuild = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        let driver = TestDriver(install: scenario == "install" || scenario == "invalid-archive")
        let updater = SPUUpdater(hostBundle: bundle, applicationBundle: bundle, userDriver: driver, delegate: nil)
        let workspace = NSWorkspace.shared
        _ = NSApplication.shared
        var original: NSRunningApplication?
        defer {
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: identifier) {
                _ = app.terminate()
            }
        }

        do {
            if scenario == "install" {
                defaults.set("retained", forKey: "IsolateUpdateTestPreference")
                defaults.set(shortcut, forKey: shortcutKey)
                defaults.set(true, forKey: "hasSeenPermissionSetup")
                defaults.set(false, forKey: "SUEnableAutomaticChecks")
                let options = NSWorkspace.OpenConfiguration()
                options.activates = false
                original = try await workspace.openApplication(at: bundle.bundleURL, configuration: options)
                for _ in 0..<30 where original?.isFinishedLaunching != true {
                    try await Task.sleep(for: .milliseconds(100))
                }
                guard original?.isFinishedLaunching == true, original?.activationPolicy == .accessory else {
                    fail("The old Isolate bundle did not launch as a menu bar app.")
                }
            }

            try updater.start()
            updater.checkForUpdates()
            for _ in 0..<450 where driver.outcome == nil { try await Task.sleep(for: .milliseconds(100)) }

            switch (scenario, driver.outcome) {
            case ("probe", .available) where driver.sawReleaseNotes:
                print("Sparkle found the newer version and its signed embedded release notes.")
            case ("current", .current) where defaults.string(forKey: shortcutKey) == shortcut:
                print("Sparkle reported that the installed build is current. The shortcut preference survived in the updated bundle’s domain.")
            case ("invalid-archive", .failed(let error)) where error.domain == SUSparkleErrorDomain && error.code == 4005:
                print("Sparkle rejected the modified archive before extraction.")
            case ("network", .failed(let error)) where error.domain == SUSparkleErrorDomain && error.code == 2001:
                print("Sparkle reported a feed download error.")
            case ("install", .installed(let relaunched)):
                for _ in 0..<50 where NSRunningApplication.runningApplications(withBundleIdentifier: identifier).isEmpty {
                    try await Task.sleep(for: .milliseconds(100))
                }
                let new = NSRunningApplication.runningApplications(withBundleIdentifier: identifier).first
                let plistURL = bundle.bundleURL.appendingPathComponent("Contents/Info.plist")
                let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: plistURL), format: nil) as? [String: Any]
                guard relaunched, original?.isTerminated == true, new != nil,
                      new?.processIdentifier != original?.processIdentifier,
                      let originalNumber = originalBuild.flatMap(Int.init),
                      let updatedBuild = plist?["CFBundleVersion"] as? String, Int(updatedBuild) == originalNumber + 1,
                      defaults.string(forKey: "IsolateUpdateTestPreference") == "retained",
                      UserDefaults(suiteName: identifier)?.string(forKey: shortcutKey) == shortcut else {
                    fail("Sparkle did not replace and relaunch the test bundle with its preferences intact.")
                }
                if let new {
                    _ = new.terminate()
                    for _ in 0..<30 where !new.isTerminated { try await Task.sleep(for: .milliseconds(100)) }
                }
                print("Sparkle installed build \(updatedBuild) over build \(originalNumber), relaunched Isolate, and preserved its shortcut preferences.")
            case (_, .failed(let error)):
                fail("\(scenario) failed: \(error.domain) \(error.code) \(error.localizedDescription) \(error.localizedFailureReason ?? "")")
            default:
                fail("Unexpected Sparkle result for \(scenario): \(String(describing: driver.outcome))")
            }
        } catch { fail(error.localizedDescription) }
    }

    private static func fail(_ reason: String) -> Never {
        FileHandle.standardError.write(Data("Isolate update test: \(reason)\n".utf8))
        exit(1)
    }
}
