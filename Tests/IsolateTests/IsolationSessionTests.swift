import Testing
@testable import Isolate

struct IsolationSessionTests {
    @Test func restoresOnlySuccessfulChangesBackToFront() {
        var session = IsolationSession<Int>()
        session.activate([1, 2, 3, 4]) { $0 != 2 }
        #expect(session.isActive)
        #expect(session.pendingCount == 3)

        var restored: [Int] = []
        session.restore { window in
            restored.append(window)
            return true
        }
        #expect(restored == [4, 3, 1])
        #expect(!session.isActive)
        #expect(session.pendingCount == 0)
    }

    @Test func retriesOnlyUnresolvedWindows() {
        var session = IsolationSession<Int>()
        session.activate([1, 2, 3, 4]) { _ in true }

        // 3 restored successfully. 2 was closed before restoration.
        session.restore { $0 == 2 || $0 == 3 }
        #expect(session.isActive)
        #expect(session.pendingCount == 2)

        var retried: [Int] = []
        session.restore { window in
            retried.append(window)
            return true
        }
        #expect(retried == [4, 1])
        #expect(!session.isActive)
    }

    @Test func anActiveSessionIgnoresNewWindowsAndDuplicateActivation() {
        var session = IsolationSession<Int>()
        session.activate([1]) { _ in true }
        session.activate([2]) { window in
            Issue.record("Attempted to minimise newly opened window \(window)")
            return true
        }

        var restored: [Int] = []
        session.restore { window in
            restored.append(window)
            return true
        }
        #expect(restored == [1])
    }

    @Test func anEmptySessionCanToggleOffAndStartAgain() {
        var session = IsolationSession<Int>()
        session.activate([]) { _ in true }
        #expect(session.isActive)
        #expect(session.pendingCount == 0)

        session.restore { window in
            Issue.record("Attempted to restore untracked window \(window)")
            return false
        }
        #expect(!session.isActive)

        session.activate([42]) { _ in true }
        #expect(session.isActive)
        #expect(session.pendingCount == 1)
    }
}
