import Foundation
import Testing
@testable import Isolate

struct SoftwareUpdateTests {
    private var signedUpdateInfo: [String: Any] {
        [
            "SUFeedURL": "https://updates.example.org/appcast.xml",
            "SUPublicEDKey": Data(repeating: 7, count: 32).base64EncodedString(),
            "SUVerifyUpdateBeforeExtraction": true,
            "SURequireSignedFeed": true,
            "SUSignedFeedFailureExpirationInterval": 0,
        ]
    }

    @Test func startsOnlyWithAKeyAndRequiredSignatureChecks() {
        #expect(UpdateConfiguration(info: signedUpdateInfo) != nil)
        for key in signedUpdateInfo.keys {
            var incomplete = signedUpdateInfo
            incomplete.removeValue(forKey: key)
            #expect(UpdateConfiguration(info: incomplete) == nil)
        }
        var expiring = signedUpdateInfo
        expiring["SUSignedFeedFailureExpirationInterval"] = 1_728_000
        #expect(UpdateConfiguration(info: expiring) == nil)
    }

    @Test func onlyExplicitLoopbackFixturesCanUseHTTP() {
        var fixture = signedUpdateInfo
        fixture["SUFeedURL"] = "http://127.0.0.1:8750/appcast.xml"
        #expect(UpdateConfiguration(info: fixture) == nil)
        fixture["IsolateLoopbackUpdateTest"] = true
        #expect(UpdateConfiguration(info: fixture) != nil)
        fixture["SUFeedURL"] = "http://updates.example.org/appcast.xml"
        #expect(UpdateConfiguration(info: fixture) == nil)
    }

    @Test func quitsForAStagedUpdateOnlyAfterWindowsAreRestored() {
        #expect(UpdateTerminationPolicy.defersTermination(pendingWindows: 2, updateMayInstall: true))
        #expect(!UpdateTerminationPolicy.defersTermination(pendingWindows: 0, updateMayInstall: true))
        #expect(!UpdateTerminationPolicy.defersTermination(pendingWindows: 2, updateMayInstall: false))
    }
}
