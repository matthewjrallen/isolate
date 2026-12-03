import ApplicationServices
import Foundation

enum AXAccess {
    static func read<T>(_ attribute: String, from element: AXUIElement) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? T
    }

    static func bounds(of element: AXUIElement) -> CGRect? {
        guard let position: AXValue = read(kAXPositionAttribute, from: element),
              let size: AXValue = read(kAXSizeAttribute, from: element) else { return nil }

        var origin = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &origin),
              AXValueGetValue(size, .cgSize, &dimensions) else { return nil }

        return CGRect(origin: origin, size: dimensions)
    }

    static func isStandardWindow(_ element: AXUIElement) -> Bool {
        let role: String? = read(kAXRoleAttribute, from: element)
        let subrole: String? = read(kAXSubroleAttribute, from: element)
        let isModal: Bool? = read(kAXModalAttribute, from: element)
        return role == kAXWindowRole && subrole == kAXStandardWindowSubrole && isModal != true
    }

    static func isMinimized(_ element: AXUIElement) -> Bool? {
        read(kAXMinimizedAttribute, from: element)
    }

    static func setMinimized(_ minimized: Bool, on element: AXUIElement) -> AXError {
        AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, minimized ? kCFBooleanTrue : kCFBooleanFalse)
    }
}
