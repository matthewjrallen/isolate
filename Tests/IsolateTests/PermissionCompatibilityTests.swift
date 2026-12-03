import Foundation
import Testing
@testable import Isolate

struct PermissionCompatibilityTests {
    @Test(arguments: [15, 16, 26])
    func olderVersionsUseAccessibility(major: Int) {
        let permission = compatibility(major, 0)
        #expect(permission.title == "Accessibility")
        #expect(permission.openButtonTitle == "Open Accessibility Settings")
        #expect(permission.dragInstructions == "Drag Isolate into the Accessibility list in System Settings.")
        #expect(permission.allowsBundleDrop)
    }

    @Test(arguments: [0, 1, 2])
    func earlyMacOS27UsesDeviceControl(minor: Int) {
        let permission = compatibility(27, minor, 1)
        #expect(permission.title == "Device Control and Data Access")
        #expect(permission.openButtonTitle == "Open Device Control and Data Access Settings")
        #expect(permission.dragInstructions == "Drag Isolate into the Device Control and Data Access list in System Settings.")
        #expect(permission.allowsBundleDrop)
    }

    @Test func thePermissionSplitUsesAppProtectionOverrideAndTheRequestingAppList() {
        for permission in [compatibility(27, 3), compatibility(27, 4), compatibility(28, 0)] {
            #expect(permission.title == "System & App Protection Override")
            #expect(permission.openButtonTitle == "Open System & App Protection Override Settings")
            #expect(permission.setupInstructions.contains("list of requesting apps"))
            #expect(!permission.allowsBundleDrop)
        }
    }

    @Test func navigationAlwaysOffersThePrivacyAndSecurityFallback() {
        let older = compatibility(26, 0)
        let early27 = compatibility(27, 2)
        let split = compatibility(27, 3)
        #expect(older.settingsURLs == early27.settingsURLs)
        #expect(older.settingsURLs.first?.query == "Privacy_Accessibility")
        #expect(older.settingsURLs.count == 2)
        #expect(split.settingsURLs == Array(older.settingsURLs.suffix(1)))
        #expect(split.settingsURLs.first?.query == nil)
    }

    private func compatibility(_ major: Int, _ minor: Int, _ patch: Int = 0) -> PermissionCompatibility {
        PermissionCompatibility(version: .init(majorVersion: major, minorVersion: minor, patchVersion: patch))
    }
}
