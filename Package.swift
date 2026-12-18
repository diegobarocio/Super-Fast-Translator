// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SuperFastTranslator",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "SuperFastTranslator"),
        .testTarget(name: "SuperFastTranslatorTests", dependencies: ["SuperFastTranslator"])
    ]
)
