import AppKit

@MainActor
enum AboutPanel {
    private struct Acknowledgement {
        let name: String
        let project: String
        let developer: String
        let developerURL: String?
        let role: String
        let licence: String
    }

    private static let acknowledgements = [
        Acknowledgement(
            name: "KeyboardShortcuts", project: "https://github.com/sindresorhus/KeyboardShortcuts",
            developer: "Sindre Sorhus", developerURL: "https://sindresorhus.com",
            role: "Provides global keyboard shortcut registration and recording.", licence: "KeyboardShortcuts-LICENSE"
        ),
        Acknowledgement(
            name: "Sparkle", project: "https://sparkle-project.org",
            developer: "the Sparkle Project", developerURL: nil,
            role: "Provides signed software updates.", licence: "Sparkle-LICENSE"
        ),
    ]

    static func show() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Isolate",
            .credits: credits(),
        ])
    }

    private static func credits() -> NSAttributedString {
        let credits = NSMutableAttributedString()
        let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        func append(_ text: String, link: URL? = nil, bold: Bool = false) {
            var attributes: [NSAttributedString.Key: Any] = [
                .font: bold ? NSFont.boldSystemFont(ofSize: font.pointSize) : font,
            ]
            if let link { attributes[.link] = link }
            credits.append(NSAttributedString(string: text, attributes: attributes))
        }

        append("Focus on one window. Restore everything with a click.\n\n")
        append("Acknowledgements", bold: true)
        for dependency in acknowledgements {
            append("\n\n")
            append(dependency.name, link: URL(string: dependency.project), bold: true)
            append("\nDeveloped by ")
            append(dependency.developer, link: dependency.developerURL.flatMap(URL.init(string:)))
            append(".\n\(dependency.role)")
            if let licence = Bundle.main.url(forResource: dependency.licence, withExtension: "txt") {
                append("\n")
                append("View licence", link: licence)
            }
        }
        return credits
    }
}
