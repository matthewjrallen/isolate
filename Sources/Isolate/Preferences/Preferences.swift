import Foundation

struct Preferences {
    var hasSeenPermissionSetup: Bool {
        get { UserDefaults.standard.bool(forKey: "hasSeenPermissionSetup") }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: "hasSeenPermissionSetup") }
    }

    var hasRequestedAppProtection: Bool {
        get { UserDefaults.standard.bool(forKey: "hasRequestedAppProtection") }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: "hasRequestedAppProtection") }
    }
}
