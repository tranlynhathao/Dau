// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Dau",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DauApp", targets: ["DauApp"]),
        .executable(name: "dau", targets: ["dau"]),
    ],
    targets: [
        // Telex rules and key handling: no AppKit, fully unit-tested.
        .target(name: "DauEngine"),
        // The menu bar app that types: packed into Dau.app by scripts/install.sh.
        .executableTarget(
            name: "DauApp",
            dependencies: ["DauEngine"],
            linkerSettings: [.linkedFramework("Carbon"), .linkedFramework("ServiceManagement")]
        ),
        // Command line: switch modes from Neovim, tmux or scripts.
        .executableTarget(name: "dau", dependencies: ["DauEngine"]),
        .testTarget(name: "DauEngineTests", dependencies: ["DauEngine"]),
    ]
)
