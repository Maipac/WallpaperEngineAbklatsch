// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Tapete",
    platforms: [
        // MenuBarExtra (SwiftUI) und SMAppService (Autostart) gibt es ab macOS 13 Ventura
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "Tapete",
            path: "Sources/Tapete"
        )
    ]
)
