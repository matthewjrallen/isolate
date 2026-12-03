import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var state: SettingsState
    let permission: WindowPermission
    let updates: SoftwareUpdates
    let shortcut: ToggleShortcut
    let onRestart: () -> Void
    let updateWindowLevel: () -> Void

    private var compatibility: PermissionCompatibility { permission.compatibility }
    private var shouldMonitor: Bool { state.isOpen && state.tab == .permissions }

    var body: some View {
        TabView(selection: $state.tab) {
            Tab("General", systemImage: "gear", value: .general) { general }
            Tab("Permissions", systemImage: "lock.shield", value: .permissions) { permissions }
            Tab("Shortcuts", systemImage: "keyboard", value: .shortcuts) { ShortcutsSettingsView(shortcut: shortcut) }
            Tab("Updates", systemImage: "arrow.clockwise", value: .updates) { UpdatesSettingsView(updates: updates) }
        }
        .padding(12)
        .onChange(of: state.tab) { updateWindowLevel() }
        .onChange(of: permission.isGranted) { updateWindowLevel() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)) { _ in
            guard shouldMonitor else { return }
            permission.refresh()
            updateWindowLevel()
        }
        .task(id: shouldMonitor) {
            guard shouldMonitor else { return }
            while !Task.isCancelled {
                permission.refresh()
                do { try await Task.sleep(for: .seconds(1)) } catch { break }
            }
        }
    }

    private var general: some View {
        Form {
            Toggle("Launch at Login", isOn: $state.launchesAtLogin)
            if state.loginState == .mixed {
                LabeledContent("Approval required") {
                    Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var permissions: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Label(compatibility.title, systemImage: "lock.shield")
                        .font(.headline)
                    Spacer()
                    if permission.isGranted {
                        Label("Granted", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Label("Not granted", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                Text(compatibility.reason)
                if permission.isGranted {
                    Text("Isolate has all the permissions it needs.")
                    if !compatibility.allowsBundleDrop {
                        Text("Isolate can manage only the apps you allow in System Settings.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    setup
                }
                if state.pendingRestore {
                    Text("Click the menu bar icon again to retry restoring your windows.")
                }
                Divider()
                Text(compatibility.privacyNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(compatibility.openButtonTitle, action: permission.openSettings)
                .buttonStyle(.borderedProminent)

            Text(permission.navigationError ?? compatibility.setupInstructions)
                .foregroundStyle(.secondary)

            if compatibility.allowsBundleDrop {
                HStack(spacing: 12) {
                    DraggableApplicationIcon(instructions: compatibility.dragInstructions)
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Isolate").fontWeight(.semibold)
                        Text(compatibility.dragInstructions).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(.secondary.opacity(0.5), style: StrokeStyle(dash: [4, 3]))
                        .allowsHitTesting(false)
                }
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                }
            } else if permission.didRequestAccess {
                Button("Request Access Again", action: permission.requestAccess)
                    .help("Request access if Isolate is missing from the list.")
            }

            HStack {
                Text("Already allowed Isolate? Restart it if the status doesn’t update.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button("Restart Isolate", action: onRestart)
                    .controlSize(.small)
            }
        }
    }
}
