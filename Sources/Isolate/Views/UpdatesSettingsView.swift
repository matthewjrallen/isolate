import SwiftUI

struct UpdatesSettingsView: View {
    @Bindable var updates: SoftwareUpdates

    var body: some View {
        Form {
            Section {
                LabeledContent("Installed version", value: updates.installedVersion)
                Button("Check for Updates…", action: updates.checkForUpdates)
                    .disabled(updates.isConfigured && !updates.canCheckForUpdates)
            }
            Section("Automatic updates") {
                Toggle("Automatically check for updates", isOn: $updates.automaticallyChecks)
                    .disabled(!updates.isConfigured)
                Toggle("Automatically download and install updates", isOn: $updates.automaticallyInstalls)
                    .disabled(!updates.isConfigured || !updates.automaticallyChecks)
            }
            Section {
                Link("View Release History", destination: UpdateConfiguration.releaseHistory)
                Text(updates.isConfigured
                     ? "Isolate securely downloads software updates from GitHub."
                     : "An update feed isn’t configured for this build.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
