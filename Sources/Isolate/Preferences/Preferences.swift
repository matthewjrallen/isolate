import Foundation

struct Preferences {
    var hasRequestedAccessibility: Bool {
        get { UserDefaults.standard.bool(forKey: "hasRequestedAccessibility") }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: "hasRequestedAccessibility") }
    }
}
