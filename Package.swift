// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Isolate",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(path: "Vendor/KeyboardShortcuts"),
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
    ],
    targets: [
        .executableTarget(
            name: "Isolate",
            dependencies: [
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .testTarget(name: "IsolateTests", dependencies: [
            "Isolate",
            .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
        ]),
    ]
)
