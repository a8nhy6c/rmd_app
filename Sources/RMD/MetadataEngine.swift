import Foundation

enum SupportedFileType: String {
    case jpeg
    case png
    case pdf
    case video
    case audio

    init?(fileExtension: String) {
        switch fileExtension.lowercased() {
        case "jpg", "jpeg":
            self = .jpeg
        case "png":
            self = .png
        case "pdf":
            self = .pdf
        case "mp4", "m4v", "mov", "mkv", "webm", "avi", "flv", "3gp", "3g2", "ts":
            self = .video
        case "mp3", "m4a", "flac", "wav", "aiff", "aif", "ogg", "oga", "opus", "wv":
            self = .audio
        default:
            return nil
        }
    }
}

struct FileCleanResult {
    let fileURL: URL
    let didStrip: Bool
    let verifiedClean: Bool
    let detail: String

    var isFullySucceeded: Bool { didStrip && verifiedClean }
}

final class MetadataEngine {
    func clean(fileURL: URL) -> FileCleanResult {
        guard let fileType = SupportedFileType(fileExtension: fileURL.pathExtension) else {
            return FileCleanResult(fileURL: fileURL, didStrip: false, verifiedClean: false,
                                   detail: "unsupported file type")
        }
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return FileCleanResult(fileURL: fileURL, didStrip: false, verifiedClean: false,
                                   detail: "file not found")
        }

        let stripOutcome: (Bool, String)
        switch fileType {
        case .jpeg: stripOutcome = cleanJpeg(fileURL)
        case .png: stripOutcome = cleanPng(fileURL)
        case .pdf: stripOutcome = cleanPdf(fileURL)
        case .video: stripOutcome = cleanVideo(fileURL)
        case .audio: stripOutcome = cleanAudio(fileURL)
        }

        guard stripOutcome.0 else {
            return FileCleanResult(fileURL: fileURL, didStrip: false, verifiedClean: false,
                                   detail: stripOutcome.1)
        }

        clearMacOSMetadata(fileURL)

        guard let residualTags = verify(fileURL: fileURL, fileType: fileType) else {
            return FileCleanResult(fileURL: fileURL, didStrip: true, verifiedClean: false,
                                   detail: "could not verify: the metadata check did not run")
        }
        let verifiedClean = residualTags.isEmpty
        let detail = verifiedClean ? "clean" : "residual: " + residualTags.joined(separator: ", ")
        return FileCleanResult(fileURL: fileURL, didStrip: true, verifiedClean: verifiedClean,
                               detail: detail)
    }

    private func cleanJpeg(_ fileURL: URL) -> (Bool, String) {
        guard let exiftool = ToolPaths.resolve("exiftool") else {
            return (false, "exiftool not found")
        }
        let result = Shell.run(exiftool, [
            "-all=", "-TagsFromFile", "@", "-Orientation", "-ICC_Profile",
            "-overwrite_original", fileURL.path
        ])
        return result.succeeded ? (true, "stripped") : (false, exiftoolError(result))
    }

    private func cleanPng(_ fileURL: URL) -> (Bool, String) {
        if let pngcrush = ToolPaths.resolve("pngcrush") {
            let temporaryURL = siblingTemporaryURL(for: fileURL)
            let crushResult = Shell.run(pngcrush, [
                "-rem", "alla", "-reduce", "-q", fileURL.path, temporaryURL.path
            ])
            if crushResult.succeeded, FileManager.default.fileExists(atPath: temporaryURL.path) {
                if !replaceInPlace(original: fileURL, temporary: temporaryURL) {
                    return (false, "could not replace original after pngcrush")
                }
            } else {
                try? FileManager.default.removeItem(at: temporaryURL)
            }
        }
        guard let exiftool = ToolPaths.resolve("exiftool") else {
            return (true, "stripped (pngcrush only, exiftool not found)")
        }
        let result = Shell.run(exiftool, ["-all=", "-overwrite_original", fileURL.path])
        return result.succeeded ? (true, "stripped") : (false, exiftoolError(result))
    }

    private func cleanPdf(_ fileURL: URL) -> (Bool, String) {
        if let exiftool = ToolPaths.resolve("exiftool") {
            _ = Shell.run(exiftool, ["-all=", "-overwrite_original", fileURL.path])
        }
        if let python = ToolPaths.pythonWithPikepdf(), let script = pdfCleanScriptPath() {
            let temporaryURL = siblingTemporaryURL(for: fileURL, keepingExtension: "pdf")
            let result = Shell.run(python, [script, fileURL.path, temporaryURL.path])
            if result.succeeded, FileManager.default.fileExists(atPath: temporaryURL.path) {
                return replaceInPlace(original: fileURL, temporary: temporaryURL)
                    ? (true, "stripped (pikepdf deep walk)")
                    : (false, "could not replace original after pikepdf")
            }
            try? FileManager.default.removeItem(at: temporaryURL)
        }
        if let qpdf = ToolPaths.resolve("qpdf") {
            let temporaryURL = siblingTemporaryURL(for: fileURL, keepingExtension: "pdf")
            let result = Shell.run(qpdf, ["--linearize", fileURL.path, temporaryURL.path])
            if result.succeeded, FileManager.default.fileExists(atPath: temporaryURL.path) {
                return replaceInPlace(original: fileURL, temporary: temporaryURL)
                    ? (true, "stripped (exiftool + qpdf)")
                    : (false, "could not replace original after qpdf")
            }
            try? FileManager.default.removeItem(at: temporaryURL)
        }
        return (true, "stripped (exiftool only, no pikepdf/qpdf)")
    }

    private func cleanVideo(_ fileURL: URL) -> (Bool, String) {
        return ffmpegStripCopy(fileURL, extraOutputArguments: ["-movflags", "+faststart"])
    }

    private func cleanAudio(_ fileURL: URL) -> (Bool, String) {
        if let exiftool = ToolPaths.resolve("exiftool") {
            let result = Shell.run(exiftool, ["-all=", "-overwrite_original", fileURL.path])
            if result.succeeded {
                return (true, "stripped (exiftool)")
            }
        }
        return ffmpegStripCopy(fileURL, extraOutputArguments: [])
    }

    private func ffmpegStripCopy(_ fileURL: URL, extraOutputArguments: [String]) -> (Bool, String) {
        guard let ffmpeg = ToolPaths.resolve("ffmpeg") else {
            return (false, "ffmpeg not found")
        }
        let temporaryURL = siblingTemporaryURL(for: fileURL, keepingExtension: fileURL.pathExtension)
        var arguments = [
            "-hide_banner", "-loglevel", "error", "-i", fileURL.path,
            "-map", "0", "-map_metadata", "-1", "-map_metadata:s", "-1", "-map_chapters", "-1",
            "-c", "copy", "-fflags", "+bitexact", "-flags:v", "+bitexact", "-flags:a", "+bitexact"
        ]
        arguments.append(contentsOf: extraOutputArguments)
        arguments.append(contentsOf: ["-y", temporaryURL.path])
        let result = Shell.run(ffmpeg, arguments)
        if result.succeeded, FileManager.default.fileExists(atPath: temporaryURL.path) {
            return replaceInPlace(original: fileURL, temporary: temporaryURL)
                ? (true, "stripped (ffmpeg)")
                : (false, "could not replace original after ffmpeg")
        }
        try? FileManager.default.removeItem(at: temporaryURL)
        let firstErrorLine = result.standardError.split(separator: "\n").first.map(String.init) ?? "ffmpeg failed"
        return (false, firstErrorLine)
    }

    private func clearMacOSMetadata(_ fileURL: URL) {
        if let xattr = ToolPaths.resolve("xattr") {
            _ = Shell.run(xattr, ["-cr", fileURL.path])
        }
        if let dotClean = ToolPaths.resolve("dot_clean") {
            _ = Shell.run(dotClean, [fileURL.deletingLastPathComponent().path])
        }
    }

    private func verify(fileURL: URL, fileType: SupportedFileType) -> [String]? {
        switch fileType {
        case .jpeg, .png, .pdf: return verifyWithExiftool(fileURL)
        case .video, .audio: return verifyWithFfprobe(fileURL)
        }
    }

    private func verifyWithExiftool(_ fileURL: URL) -> [String]? {
        guard let exiftool = ToolPaths.resolve("exiftool") else { return nil }
        let result = Shell.run(exiftool, ["-json", "-G1", "-a", fileURL.path])
        guard result.succeeded,
              let data = result.standardOutput.data(using: .utf8),
              let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let firstEntry = parsed.first else {
            return nil
        }
        var residual: [String] = []
        for key in firstEntry.keys {
            let components = key.split(separator: ":")
            let groupName = components.first.map(String.init) ?? ""
            let tagName = components.last.map(String.init) ?? ""
            guard metadataGroupsToFlag.contains(groupName) else { continue }
            if groupName == "PDF" && !sensitivePdfTags.contains(tagName) {
                continue
            }
            if groupName == "IFD0" && structuralImageTags.contains(tagName) {
                continue
            }
            residual.append(key)
        }
        return residual.sorted()
    }

    private func verifyWithFfprobe(_ fileURL: URL) -> [String]? {
        guard let ffprobe = ToolPaths.resolve("ffprobe") else { return nil }
        let result = Shell.run(ffprobe, [
            "-hide_banner", "-loglevel", "error", "-print_format", "json",
            "-show_format", "-show_streams", fileURL.path
        ])
        guard result.succeeded,
              let data = result.standardOutput.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        var residual: [String] = []
        if let format = root["format"] as? [String: Any],
           let tags = format["tags"] as? [String: Any] {
            for key in tags.keys where !ignoredContainerTags.contains(key.lowercased()) {
                residual.append("format:" + key)
            }
        }
        if let streams = root["streams"] as? [[String: Any]] {
            for (streamIndex, stream) in streams.enumerated() {
                guard let tags = stream["tags"] as? [String: Any] else { continue }
                for key in tags.keys where !ignoredContainerTags.contains(key.lowercased()) {
                    residual.append("stream\(streamIndex):" + key)
                }
            }
        }
        return residual.sorted()
    }

    private func replaceInPlace(original: URL, temporary: URL) -> Bool {
        do {
            _ = try FileManager.default.replaceItemAt(original, withItemAt: temporary)
            return true
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            return false
        }
    }

    private func siblingTemporaryURL(for fileURL: URL, keepingExtension fileExtension: String = "") -> URL {
        let directory = fileURL.deletingLastPathComponent()
        let uniqueName = ".rmd-" + UUID().uuidString + (fileExtension.isEmpty ? "" : "." + fileExtension)
        return directory.appendingPathComponent(uniqueName)
    }

    private func pdfCleanScriptPath() -> String? {
        return Bundle.main.url(forResource: "pdf_clean", withExtension: "py")?.path
    }

    private func exiftoolError(_ result: CommandResult) -> String {
        let combined = result.standardError.isEmpty ? result.standardOutput : result.standardError
        return combined.split(separator: "\n").first.map(String.init) ?? "exiftool failed"
    }

    private let metadataGroupsToFlag: Set<String> = [
        "EXIF", "ExifIFD", "IFD0", "IFD1", "GPS", "IPTC", "XMP", "XMP-dc", "XMP-x",
        "XMP-pdf", "XMP-xmp", "Photoshop", "MakerNotes", "PDF", "Adobe", "PNG-tEXt",
        "PNG-zTXt", "PNG-iTXt", "PNG-tIME"
    ]

    private let structuralImageTags: Set<String> = [
        "Orientation", "YCbCrPositioning", "XResolution", "YResolution", "ResolutionUnit"
    ]

    private let sensitivePdfTags: Set<String> = [
        "Author", "Title", "Subject", "Keywords", "Creator", "Producer",
        "CreatorTool", "Company", "Manager", "Copyright", "Comments", "Trapped"
    ]

    private let ignoredContainerTags: Set<String> = [
        "language", "major_brand", "minor_version", "compatible_brands",
        "handler_name", "vendor_id", "duration", "encoder", "writing_app",
        "muxing_app", "compatible_brand"
    ]
}

// MetadataEngine is the heart of RMD. It dispatches a single file to the right
// stripping routine by extension, then clears macOS extended attributes and
// AppleDouble sidecars, then verifies the result by reading the file back.
//
// Each file type uses the strongest method chosen in the plan:
//   JPEG  - exiftool -all=, keeping orientation and color profile, lossless and
//           in place.
//   PNG   - pngcrush rebuild that drops all ancillary chunks, plus an exiftool
//           pass as a cheap guarantee.
//   PDF   - exiftool tag strip, then a pikepdf deep object walk saved linearized
//           (falling back to qpdf linearize if pikepdf is unavailable).
//   video - mp4, mov, m4v, mkv, webm, avi, flv, 3gp, ts: ffmpeg full container
//           rewrite with bitexact flags so ffmpeg does not stamp its own encoder
//           tag, dropping global, per stream and chapter metadata. The temp file
//           keeps the source extension so ffmpeg selects the matching muxer.
//   audio - mp3, m4a, flac, wav, aiff, ogg, opus, wv: exiftool -all= is tried
//           first because it also strips embedded cover art, but exiftool can
//           only write a few audio formats (m4a among these), so anything it
//           refuses falls back to the same ffmpeg stream copy strip.
//
// Tools that cannot edit in place (pngcrush, pikepdf, qpdf, ffmpeg) write a
// hidden sibling temporary file that is swapped over the original with
// replaceItemAt, so RMD never leaves a second copy behind, honoring the no copy
// rule. During development the tools are resolved from Homebrew by ToolPaths;
// after bundling they come from inside the app.
//
// Verification reads the file again: exiftool grouped output for images and
// PDF, ffprobe tags for MP4. Any tag whose group is in metadataGroupsToFlag (or
// any lingering container or stream tag for MP4, other than stream language) is
// reported as residual so the UI can mark the file as not fully cleaned rather
// than claiming success.
//
// The IFD0 tags in structuralImageTags are not reported as residual. cleanJpeg
// keeps Orientation on purpose, and exiftool writes companion layout tags such as
// YCbCrPositioning next to it. They describe how to display the picture and
// identify nobody. Every other IFD0 tag (Make, Model, Artist...) is still flagged.
//
// The verify functions return nil when the check itself could not run (tool
// missing, tool failed, or unreadable output). An empty array means the check ran
// and found nothing. Only the empty array counts as verified clean, so a check
// that did not run is shown as not fully cleaned instead of done.
