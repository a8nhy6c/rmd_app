import Foundation

enum ToolPaths {
    static func resolve(_ toolName: String) -> String? {
        if let bundledPath = bundledToolPath(toolName) {
            return bundledPath
        }
        for searchDirectory in developmentSearchDirectories {
            let candidatePath = searchDirectory + "/" + toolName
            if FileManager.default.isExecutableFile(atPath: candidatePath) {
                return candidatePath
            }
        }
        return nil
    }

    static func pythonWithPikepdf() -> String? {
        for candidatePython in pythonCandidates {
            guard FileManager.default.isExecutableFile(atPath: candidatePython) else {
                continue
            }
            let checkProcess = Process()
            checkProcess.executableURL = URL(fileURLWithPath: candidatePython)
            checkProcess.arguments = ["-c", "import pikepdf"]
            checkProcess.standardOutput = FileHandle.nullDevice
            checkProcess.standardError = FileHandle.nullDevice
            do {
                try checkProcess.run()
                checkProcess.waitUntilExit()
                if checkProcess.terminationStatus == 0 {
                    return candidatePython
                }
            } catch {
                continue
            }
        }
        return nil
    }

    private static func bundledToolPath(_ toolName: String) -> String? {
        let resources = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Resources", isDirectory: true)
        let candidatePaths: [String]
        if toolName == "exiftool" {
            candidatePaths = [resources.appendingPathComponent("exiftool/exiftool").path]
        } else {
            candidatePaths = [resources.appendingPathComponent("bin/" + toolName).path]
        }
        for candidatePath in candidatePaths where FileManager.default.isExecutableFile(atPath: candidatePath) {
            return candidatePath
        }
        return nil
    }

    private static let developmentSearchDirectories: [String] = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/usr/bin"
    ]

    private static let pythonCandidates: [String] = [
        "/opt/homebrew/opt/pikepdf/libexec/bin/python3",
        "/opt/homebrew/bin/python3",
        "/usr/local/bin/python3",
        "/usr/bin/python3"
    ]
}

// ToolPaths finds the command line programs the metadata engine drives.
//
// During development (Phase 1) the tools come from Homebrew, so we look in the
// standard Homebrew and system bin directories. Once the app is bundled
// (Phase 2) the same tools ship inside RMD.app/Contents/Resources/bin, and
// bundledToolPath returns them first so behavior is deterministic and offline.
//
// pythonWithPikepdf locates a Python interpreter that can import pikepdf, which
// is used for the PDF deep object walk. The Homebrew pikepdf formula installs
// the module into its own libexec virtual environment, so that interpreter is
// tried before the plain python3 interpreters.
