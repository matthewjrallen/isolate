import CoreGraphics
import Testing
@testable import Isolate

struct WindowSnapshotTests {
    private let bounds = CGRect(x: -780, y: 360, width: 500, height: 320)
    private let pid: pid_t = 12

    @Test func matchesByOwnerAndHandlesFractionalBoundsAcrossDisplays() {
        let snapshots = [
            WindowSnapshot(id: 1, pid: 34, bounds: bounds, rank: 0),
            WindowSnapshot(id: 2, pid: pid, bounds: bounds, rank: 1),
        ]
        let windows = [(window: "visible", bounds: bounds.offsetBy(dx: -0.5, dy: 1))]
        let matched = WindowSnapshot.matches(windows, to: snapshots, ownerPID: pid)
        #expect(matched.map(\.window) == ["visible"])
        #expect(matched.map(\.snapshot.id) == [2])
        #expect(matched.map(\.snapshot.rank) == [1])
    }

    @Test func omitsWindowsMissingFromTheOnscreenSnapshot() {
        let snapshot = WindowSnapshot(id: 1, pid: pid, bounds: bounds, rank: 0)
        let windows = [(window: 2, bounds: bounds.offsetBy(dx: 20, dy: 20))]
        #expect(WindowSnapshot.matches(windows, to: [snapshot], ownerPID: pid).isEmpty)
    }

    @Test func rejectsAnAccessibilityWindowWithTwoPlausibleQuartzMatches() {
        let snapshots = [
            WindowSnapshot(id: 1, pid: pid, bounds: bounds, rank: 0),
            WindowSnapshot(id: 2, pid: pid, bounds: bounds, rank: 1),
        ]
        #expect(WindowSnapshot.matches([(1, bounds)], to: snapshots, ownerPID: pid).isEmpty)
    }

    @Test func rejectsAQuartzWindowWithTwoPlausibleAccessibilityMatches() {
        let snapshot = WindowSnapshot(id: 1, pid: pid, bounds: bounds, rank: 0)
        let windows = [(1, bounds), (2, bounds.offsetBy(dx: 1, dy: 1))]
        #expect(WindowSnapshot.matches(windows, to: [snapshot], ownerPID: pid).isEmpty)
    }
}
