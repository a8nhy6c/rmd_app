import AppKit

final class StatusItemView: NSView {
    var onClick: (() -> Void)?
    var onDropFiles: (([URL]) -> Void)?

    var isActive = false {
        didSet { needsDisplay = true }
    }
    var blinkVisible = true {
        didSet { needsDisplay = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.fileURL])
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let letterColor: NSColor
        if isActive && blinkVisible {
            letterColor = NSColor.systemGreen
        } else if isActive {
            letterColor = NSColor.systemGreen.withAlphaComponent(0.25)
        } else {
            letterColor = NSColor.labelColor
        }
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .bold),
            .foregroundColor: letterColor,
            .paragraphStyle: paragraphStyle
        ]
        let letter = NSAttributedString(string: "R", attributes: attributes)
        let letterSize = letter.size()
        let drawPoint = NSPoint(x: (bounds.width - letterSize.width) / 2,
                                y: (bounds.height - letterSize.height) / 2)
        letter.draw(at: drawPoint)
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        return containsSupportedFiles(sender) ? .copy : []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let droppedURLs = fileURLs(from: sender)
        guard !droppedURLs.isEmpty else { return false }
        onDropFiles?(droppedURLs)
        return true
    }

    private func containsSupportedFiles(_ sender: NSDraggingInfo) -> Bool {
        return !fileURLs(from: sender).isEmpty
    }

    private func fileURLs(from sender: NSDraggingInfo) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let items = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                                                options: options) as? [URL] else {
            return []
        }
        return items.filter { SupportedFileType(fileExtension: $0.pathExtension) != nil }
    }
}

// StatusItemView is the clickable, drop-enabled view that lives inside the menu
// bar status item and draws the letter "R". It draws the R green and toggles
// visibility while a batch runs so the icon appears to blink green, matching the
// product spec. A single click calls onClick, which the controller uses to pop
// up the history menu. It also accepts file drops directly onto the icon as a
// quick way to clean files without going through the Finder right click, filter
// ing dropped items to the four supported types.
