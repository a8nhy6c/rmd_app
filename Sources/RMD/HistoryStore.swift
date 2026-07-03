import Foundation

enum HistoryEntryState {
    case queued
    case processing
    case cleaned
    case notFullyCleaned
    case failed
}

struct HistoryEntry {
    let fileName: String
    var state: HistoryEntryState
    var detail: String
    let timestamp: Date
}

final class HistoryStore {
    static let shared = HistoryStore()

    private(set) var entries: [HistoryEntry] = []
    var onChange: (() -> Void)?

    func enqueue(fileName: String) {
        entries.insert(HistoryEntry(fileName: fileName, state: .queued,
                                    detail: "waiting in queue", timestamp: Date()), at: 0)
        trimAndNotify()
    }

    func markProcessing(fileName: String) {
        if let existingIndex = entries.firstIndex(where: { $0.fileName == fileName && $0.state == .queued }) {
            entries[existingIndex].state = .processing
            entries[existingIndex].detail = "processing"
            trimAndNotify()
        }
    }

    func finish(fileName: String, result: FileCleanResult) {
        let state: HistoryEntryState
        if !result.didStrip {
            state = .failed
        } else if result.verifiedClean {
            state = .cleaned
        } else {
            state = .notFullyCleaned
        }
        if let existingIndex = entries.firstIndex(where: {
            $0.fileName == fileName && ($0.state == .processing || $0.state == .queued)
        }) {
            entries[existingIndex].state = state
            entries[existingIndex].detail = result.detail
        } else {
            entries.insert(HistoryEntry(fileName: fileName, state: state,
                                        detail: result.detail, timestamp: Date()), at: 0)
        }
        trimAndNotify()
    }

    func clear() {
        entries.removeAll()
        onChange?()
    }

    private func trimAndNotify() {
        if entries.count > maximumEntries {
            entries.removeLast(entries.count - maximumEntries)
        }
        onChange?()
    }

    private let maximumEntries = 200
}

// HistoryStore keeps the recent list of files RMD has processed so the menu bar
// popover can show status. It holds entries in memory only for this first draft
// (a persistent store comes in a later phase). Each file moves from queued (a
// batch may hold several files waiting their turn) to processing when the engine
// reaches it, then to cleaned, notFullyCleaned, or failed. onChange lets the
// status bar controller refresh its menu whenever the list changes. Access is
// expected on the main thread, which the engine coordinator guarantees.
