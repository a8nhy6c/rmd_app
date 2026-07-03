import Foundation

struct CommandResult {
    let exitStatus: Int32
    let standardOutput: String
    let standardError: String
    var succeeded: Bool { exitStatus == 0 }
}

enum Shell {
    @discardableResult
    static func run(_ executablePath: String, _ arguments: [String]) -> CommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments

        let standardOutputPipe = Pipe()
        let standardErrorPipe = Pipe()
        process.standardOutput = standardOutputPipe
        process.standardError = standardErrorPipe

        do {
            try process.run()
        } catch {
            return CommandResult(exitStatus: -1, standardOutput: "",
                                 standardError: "failed to launch \(executablePath): \(error)")
        }

        let outputData = standardOutputPipe.fileHandleForReading.readDataToEndOfFile()
        let errorData = standardErrorPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        return CommandResult(
            exitStatus: process.terminationStatus,
            standardOutput: String(decoding: outputData, as: UTF8.self),
            standardError: String(decoding: errorData, as: UTF8.self)
        )
    }
}

// Shell runs a single command line program to completion and captures its exit
// status together with stdout and stderr. Every metadata tool RMD drives
// (exiftool, ffmpeg, qpdf, pngcrush, python) is invoked through here. Reading
// both pipes to end before waitUntilExit avoids a deadlock when a tool fills a
// pipe buffer.
