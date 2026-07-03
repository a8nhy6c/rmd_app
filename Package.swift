// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "RMD",
    platforms: [
        .macOS(.v12)
    ],
    targets: [
        .executableTarget(
            name: "RMD",
            path: "Sources/RMD",
            exclude: ["Resources"]
        )
    ]
)
