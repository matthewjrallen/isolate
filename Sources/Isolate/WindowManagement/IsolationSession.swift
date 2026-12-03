struct IsolationSession<Window> {
    private(set) var isActive = false
    private var minimizedWindows: [Window] = []

    var pendingCount: Int { minimizedWindows.count }

    mutating func activate(_ windowsFrontToBack: [Window], minimize: (Window) -> Bool) {
        guard !isActive else { return }

        minimizedWindows = windowsFrontToBack.filter(minimize)
        isActive = true
    }

    mutating func restore(_ resolve: (Window) -> Bool) {
        guard isActive else { return }

        // Put the nearest windows back last. Keep unresolved entries in their original order.
        let unresolved = minimizedWindows.reversed().filter { !resolve($0) }
        minimizedWindows = Array(unresolved.reversed())
        isActive = !minimizedWindows.isEmpty
    }
}
