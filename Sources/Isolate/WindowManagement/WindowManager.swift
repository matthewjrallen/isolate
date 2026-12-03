import AppKit
import ApplicationServices

actor WindowManager {
    struct Report {
        let isActive: Bool
        let pendingCount: Int
        let permissionRequired: Bool
    }

    private struct Window {
        let element: AXUIElement
        let owner: NSRunningApplication
        let snapshot: WindowSnapshot
    }

    private struct Focus {
        let pid: pid_t
        let window: AXUIElement

        func matches(_ other: Focus?) -> Bool {
            guard let other, pid == other.pid else { return false }
            return CFEqual(window, other.window)
        }
    }

    private let queue = DispatchSerialQueue(label: "com.isolate.macos.window-management", qos: .userInitiated)
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private lazy var system: AXUIElement = {
        let element = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(element, 0.5)
        return element
    }()
    private var session = IsolationSession<Window>()

    func toggle(frontmostPID: pid_t?) -> Report {
        if session.isActive {
            return restore(frontmostPID: frontmostPID)
        }

        if let frontmostPID, let focus = focusedWindow(expectedPID: frontmostPID) {
            activate(keeping: focus)
        }
        return report()
    }

    func restore(frontmostPID: pid_t?) -> Report {
        guard session.pendingCount > 0 else {
            session.restore { _ in true }
            return report()
        }
        let focus = frontmostPID.flatMap { focusedWindow(expectedPID: $0) }
        var restored = [AXUIElement]()
        var currentSession = session
        currentSession.restore { window in
            guard !window.owner.isTerminated else { return true }
            guard AXIsProcessTrusted() else { return false }

            var value: CFTypeRef?
            let error = AXUIElementCopyAttributeValue(window.element, kAXMinimizedAttribute as CFString, &value)
            if error == .invalidUIElement { return true }
            guard error == .success, let minimized = value as? Bool else { return false }
            guard minimized else { return true }

            // Defer until the app is unhidden so a manual Hide stays in effect.
            guard !window.owner.isHidden else { return false }
            switch AXAccess.setMinimized(false, on: window.element) {
            case .success:
                restored.append(window.element)
                return true
            case .invalidUIElement:
                return true
            default:
                return false
            }
        }
        session = currentSession

        if let focus, !restored.isEmpty {
            restoreFocus(focus, afterRestoring: restored)
        }

        return report()
    }

    private func restoreFocus(_ focus: Focus, afterRestoring restored: [AXUIElement]) {
        guard let current = focusedWindow(expectedPID: focus.pid),
              focus.matches(current) || restored.contains(where: { CFEqual($0, current.window) }),
              let original = matchingWindows(WindowSnapshot.onScreen(), ownerPID: focus.pid).first(where: {
                  CFEqual($0.element, focus.window)
              }),
              let bounds = AXAccess.bounds(of: original.element),
              original.snapshot.isStillVisible(at: bounds),
              current.matches(focusedWindow(expectedPID: focus.pid)), AXIsProcessTrusted() else { return }

        AXUIElementPerformAction(original.element, kAXRaiseAction as CFString)
    }

    private func activate(keeping focus: Focus) {
        let snapshots = WindowSnapshot.onScreen()
        let byOwner = Dictionary(grouping: snapshots, by: \.pid)
        let displays = WindowSnapshot.displayBounds()
        guard !displays.isEmpty, let foreground = byOwner[focus.pid] else { return }

        let frontWindows = matchingWindows(foreground, ownerPID: focus.pid)
        guard let kept = frontWindows.first(where: { CFEqual($0.element, focus.window) }),
              AXAccess.isStandardWindow(kept.element),
              AXAccess.isMinimized(kept.element) != true,
              isEligibleBounds(kept.snapshot.bounds, displays: displays) else { return }

        var candidates = frontWindows.filter { !CFEqual($0.element, focus.window) }
        for (pid, snapshots) in byOwner where pid != focus.pid {
            guard AXIsProcessTrusted(), focus.matches(focusedWindow(expectedPID: focus.pid)) else { return }
            candidates += matchingWindows(snapshots, ownerPID: pid)
        }
        guard AXIsProcessTrusted(), focus.matches(focusedWindow(expectedPID: focus.pid)),
              let keptBounds = AXAccess.bounds(of: kept.element),
              isEligibleBounds(keptBounds, displays: displays),
              kept.snapshot.isStillVisible(at: keptBounds) else { return }

        let visibleCandidates = candidates.filter { isEligibleBounds($0.snapshot.bounds, displays: displays) }
        var currentSession = session
        var mayContinue = true
        currentSession.activate(visibleCandidates.sorted { $0.snapshot.rank < $1.snapshot.rank }) { window in
            guard mayContinue, AXIsProcessTrusted() else { return false }
            guard !window.owner.isTerminated, !window.owner.isHidden,
                  AXAccess.isStandardWindow(window.element),
                  AXAccess.isMinimized(window.element) == false,
                  let bounds = AXAccess.bounds(of: window.element),
                  WindowSnapshot.sameBounds(bounds, window.snapshot.bounds),
                  window.snapshot.isStillVisible(at: bounds) else { return false }

            var settable = DarwinBoolean(false)
            guard AXUIElementIsAttributeSettable(window.element, kAXMinimizedAttribute as CFString, &settable) == .success,
                  settable.boolValue else { return false }

            // Focus can change while another app is answering AX requests.
            mayContinue = focus.matches(focusedWindow(expectedPID: focus.pid)) && AXIsProcessTrusted()
            guard mayContinue else { return false }

            switch AXAccess.setMinimized(true, on: window.element) {
            case .success:
                return true
            case .cannotComplete:
                // The receiver may perform the change even if its reply times out.
                return AXIsProcessTrusted() && AXAccess.isMinimized(window.element) == true
            default:
                return false
            }
        }
        if currentSession.pendingCount == 0 && (!mayContinue || !AXIsProcessTrusted()) { return }
        session = currentSession
    }

    private func matchingWindows(_ snapshots: [WindowSnapshot], ownerPID: pid_t) -> [Window] {
        guard AXIsProcessTrusted(), ownerPID != ProcessInfo.processInfo.processIdentifier,
              let owner = NSRunningApplication(processIdentifier: ownerPID),
              owner.activationPolicy == .regular, !owner.isTerminated, !owner.isHidden,
              let elements: [AXUIElement] = AXAccess.read(kAXWindowsAttribute, from: AXUIElementCreateApplication(ownerPID))
        else { return [] }

        let positioned = elements.compactMap { element -> (AXUIElement, CGRect)? in
            // A minimized AX window cannot account for a visible Quartz window.
            guard AXIsProcessTrusted(), AXAccess.isMinimized(element) != true,
                  let bounds = AXAccess.bounds(of: element) else { return nil }
            return (element, bounds)
        }
        return WindowSnapshot.matches(positioned, to: snapshots, ownerPID: ownerPID).map {
            Window(element: $0.window, owner: owner, snapshot: $0.snapshot)
        }
    }

    private func focusedWindow(expectedPID: pid_t) -> Focus? {
        guard AXIsProcessTrusted(), expectedPID != ProcessInfo.processInfo.processIdentifier,
              let app: AXUIElement = AXAccess.read(kAXFocusedApplicationAttribute, from: system) else { return nil }

        var pid: pid_t = 0
        guard AXUIElementGetPid(app, &pid) == .success, pid == expectedPID,
              let window: AXUIElement = AXAccess.read(kAXFocusedWindowAttribute, from: app) else { return nil }

        return Focus(pid: pid, window: window)
    }

    private func isEligibleBounds(_ bounds: CGRect, displays: [CGRect]) -> Bool {
        // A display-filling window may be in a dedicated full-screen Space.
        displays.contains { bounds.intersects($0) } && !displays.contains { WindowSnapshot.sameBounds(bounds, $0) }
    }

    private func report() -> Report {
        Report(isActive: session.isActive, pendingCount: session.pendingCount, permissionRequired: !AXIsProcessTrusted())
    }
}
