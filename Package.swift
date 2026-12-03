// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Isolate",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "Isolate"),
        .testTarget(name: "IsolateTests", dependencies: ["Isolate"]),
    ]
)
