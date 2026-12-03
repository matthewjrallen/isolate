import AppKit
import SwiftUI

struct DraggableApplicationIcon: NSViewRepresentable {
    let instructions: String

    func makeNSView(context: Context) -> AppIconView {
        let view = AppIconView()
        view.setAccessibilityHelp(instructions)
        return view
    }

    func updateNSView(_ view: AppIconView, context: Context) {}
}

final class AppIconView: NSImageView, NSDraggingSource {
    private let bundleURL = Bundle.main.bundleURL

    init() {
        super.init(frame: .zero)
        image = NSWorkspace.shared.icon(forFile: bundleURL.path)
        imageScaling = .scaleProportionallyUpOrDown
        setAccessibilityLabel("Isolate application icon")
    }

    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        // Keep the icon available as the source of the subsequent mouseDragged event.
    }

    override func mouseDragged(with event: NSEvent) {
        guard let image, bundleURL.isFileURL, bundleURL.pathExtension == "app" else { return }
        let item = NSDraggingItem(pasteboardWriter: bundleURL as NSURL)
        item.setDraggingFrame(bounds, contents: image)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? .copy : []
    }
}
