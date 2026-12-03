import CoreGraphics

struct WindowSnapshot {
    let id: CGWindowID
    let pid: pid_t
    let bounds: CGRect
    let rank: Int

    static func onScreen() -> [Self] {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
        ) as? [[String: Any]] else { return [] }

        return rows.enumerated().compactMap { rank, row in
            Self(row: row, rank: rank)
        }
    }

    private init?(row: [String: Any], rank: Int) {
        guard row[kCGWindowIsOnscreen as String] as? Bool == true,
              row[kCGWindowLayer as String] as? Int == 0,
              let alpha = row[kCGWindowAlpha as String] as? Double, alpha > 0,
              let id = row[kCGWindowNumber as String] as? CGWindowID,
              let pid = row[kCGWindowOwnerPID as String] as? pid_t,
              let dictionary = row[kCGWindowBounds as String] as? [String: Any],
              let bounds = CGRect(dictionaryRepresentation: dictionary as CFDictionary),
              !bounds.isEmpty else { return nil }

        self.init(id: id, pid: pid, bounds: bounds, rank: rank)
    }

    init(id: CGWindowID, pid: pid_t, bounds: CGRect, rank: Int) {
        self.id = id
        self.pid = pid
        self.bounds = bounds
        self.rank = rank
    }

    func isStillVisible(at bounds: CGRect) -> Bool {
        guard let rows = CGWindowListCopyWindowInfo(
            .optionIncludingWindow, id
        ) as? [[String: Any]],
              let row = rows.first,
              let current = Self(row: row, rank: rank) else { return false }

        return current.id == id && current.pid == pid && Self.sameBounds(current.bounds, bounds)
    }

    static func displayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }

        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return displays.prefix(Int(count)).map(CGDisplayBounds)
    }

    static func matches<Window>(
        _ windows: [(window: Window, bounds: CGRect)],
        to snapshots: [Self],
        ownerPID: pid_t
    ) -> [(window: Window, snapshot: Self)] {
        let ownedSnapshots = snapshots.filter { $0.pid == ownerPID }
        return windows.compactMap { window, bounds in
            let possible = ownedSnapshots.filter { sameBounds($0.bounds, bounds) }
            guard possible.count == 1, let snapshot = possible.first,
                  windows.lazy.filter({ sameBounds($0.bounds, snapshot.bounds) }).prefix(2).count == 1
            else { return nil }

            return (window, snapshot)
        }
    }

    static func sameBounds(_ first: CGRect, _ second: CGRect) -> Bool {
        // Quartz can round fractional AX positions and sizes to integral points.
        abs(first.minX - second.minX) <= 1 && abs(first.minY - second.minY) <= 1 &&
            abs(first.width - second.width) <= 1 && abs(first.height - second.height) <= 1
    }
}
