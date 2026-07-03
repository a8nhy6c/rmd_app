import AppKit

if CommandLine.arguments.contains("--clean") {
    runHeadlessClean()
} else {
    let application = NSApplication.shared
    let appDelegate = AppDelegate()
    application.delegate = appDelegate
    application.run()
}

func runHeadlessClean() {
    let filePaths = Array(CommandLine.arguments.dropFirst()).filter { $0 != "--clean" }
    let engine = MetadataEngine()
    var allSucceeded = true
    for filePath in filePaths {
        let fileURL = URL(fileURLWithPath: filePath)
        let result = engine.clean(fileURL: fileURL)
        let status = result.isFullySucceeded ? "OK" : (result.didStrip ? "PARTIAL" : "FAIL")
        print("[\(status)] \(fileURL.lastPathComponent): \(result.detail)")
        if !result.isFullySucceeded { allSucceeded = false }
    }
    exit(allSucceeded ? 0 : 1)
}

// main.swift is the entry point. It is a plain top level program (not @main)
// so the executable can live in a SwiftPM target while still driving a full
// AppKit application. It creates the shared NSApplication, installs the
// AppDelegate, and starts the run loop.
//
// As a development and testing aid it also supports a headless mode: when run
// with "--clean" followed by file paths, it runs the MetadataEngine directly
// and prints a result line per file instead of showing the menu bar app. This
// lets the exact engine used by the GUI be exercised from scripts and tests.
