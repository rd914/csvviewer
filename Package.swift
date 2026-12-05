// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CSVViewer",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "CSVCore"),
        .executableTarget(name: "CSVViewer", dependencies: ["CSVCore"]),
        .testTarget(name: "CSVCoreTests", dependencies: ["CSVCore"]),
    ]
)
