import AppKit

final class ServiceProvider: NSObject {
    @objc func removeMetadata(_ pasteboard: NSPasteboard,
                              userData: String?,
                              error: AutoreleasingUnsafeMutablePointer<NSString>) {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let items = pasteboard.readObjects(forClasses: [NSURL.self],
                                                 options: options) as? [URL] else {
            error.pointee = "RMD could not read the selected files." as NSString
            return
        }
        let supportedURLs = items.filter { SupportedFileType(fileExtension: $0.pathExtension) != nil }
        guard !supportedURLs.isEmpty else {
            error.pointee = "RMD supports jpeg, png, pdf and mp4 files." as NSString
            return
        }
        DispatchQueue.main.async {
            CleanCoordinator.shared.cleanFiles(supportedURLs)
        }
    }
}

// ServiceProvider is the handler behind the Finder right click "Remove metadata"
// item. The method name matches the NSMessage value declared in Info.plist so
// macOS routes the selected files here. It reads the file URLs from the service
// pasteboard, keeps only the four supported types, and hands them to the
// CleanCoordinator on the main thread. This mirrors iTerm2's service provider,
// which reads the same file URLs and opens a terminal instead of cleaning them.
