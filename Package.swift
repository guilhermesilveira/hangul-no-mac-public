// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HangulNoMac",
    defaultLocalization: "pt-BR",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "HangulMac", targets: ["HangulMac"])],
    targets: [
        .target(name: "HangulCore"),
        .executableTarget(name: "HangulMac", dependencies: ["HangulCore"]),
        .testTarget(name: "HangulCoreTests", dependencies: ["HangulCore"])
    ],
    swiftLanguageModes: [.v5]
)
