import AppKit

@MainActor
enum AboutPanel {
    static func show() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Isolate",
            .credits: NSAttributedString(string: "Focus on one window. Restore everything with a click."),
        ])
    }
}
