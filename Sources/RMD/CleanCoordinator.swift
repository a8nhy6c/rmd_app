import AppKit

final class CleanCoordinator {
    static let shared = CleanCoordinator()

    var onActivityChange: ((Bool) -> Void)?

    private let engine = MetadataEngine()
    private let workQueue = DispatchQueue(label: "com.rmd.clean", qos: .userInitiated)
    private var activeBatchCount = 0

    func cleanFiles(_ fileURLs: [URL]) {
        let supportedURLs = fileURLs.filter { SupportedFileType(fileExtension: $0.pathExtension) != nil }
        guard !supportedURLs.isEmpty else { return }

        setActive(true)
        for fileURL in supportedURLs {
            HistoryStore.shared.enqueue(fileName: fileURL.lastPathComponent)
        }

        workQueue.async { [weak self] in
            guard let self else { return }
            for fileURL in supportedURLs {
                DispatchQueue.main.async {
                    HistoryStore.shared.markProcessing(fileName: fileURL.lastPathComponent)
                }
                let result = self.engine.clean(fileURL: fileURL)
                DispatchQueue.main.async {
                    HistoryStore.shared.finish(fileName: fileURL.lastPathComponent, result: result)
                }
            }
            DispatchQueue.main.async {
                self.setActive(false)
            }
        }
    }

    private func setActive(_ isStarting: Bool) {
        if isStarting {
            activeBatchCount += 1
        } else {
            activeBatchCount = max(0, activeBatchCount - 1)
        }
        onActivityChange?(activeBatchCount > 0)
    }
}

// CleanCoordinator is the single entry point every trigger uses: the Finder
// service, the drag and drop target, and the Choose files menu item all call
// cleanFiles. It filters to the supported types, records each file as queued in
// the history, then runs the engine on a background queue so the menu bar stays
// responsive, flipping each file from queued to processing as it reaches it. It reports back on the main thread and toggles
// onActivityChange so the status bar controller can start and stop the blinking
// green state while any batch is running.
