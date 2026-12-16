// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "YouAI",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "YouAICore", targets: ["YouAICore"])
    ],
    targets: [
        .target(name: "YouAICore"),
        .testTarget(name: "YouAICoreTests", dependencies: ["YouAICore"])
    ]
)
