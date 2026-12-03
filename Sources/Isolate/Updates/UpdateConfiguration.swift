import Foundation

struct UpdateConfiguration {
    static let releaseHistory = URL(string: "https://github.com/matthewjrallen/isolate/releases")!

    let feedURL: URL

    init?(info: [String: Any]) {
        guard let key = info["SUPublicEDKey"] as? String,
              Data(base64Encoded: key)?.count == 32,
              let feed = info["SUFeedURL"] as? String,
              let url = URL(string: feed),
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              info["SUVerifyUpdateBeforeExtraction"] as? Bool == true,
              info["SURequireSignedFeed"] as? Bool == true,
              info["SUSignedFeedFailureExpirationInterval"] as? Int == 0 else { return nil }

        let isLoopbackTest = info["IsolateLoopbackUpdateTest"] as? Bool == true &&
            url.scheme == "http" && host == "127.0.0.1"
        guard url.scheme == "https" || isLoopbackTest else { return nil }
        feedURL = url
    }
}

enum UpdateTerminationPolicy {
    static func defersTermination(pendingWindows: Int, updateMayInstall: Bool) -> Bool {
        pendingWindows > 0 && updateMayInstall
    }
}
