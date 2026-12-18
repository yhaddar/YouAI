// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "YouAI",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "YouAICore", targets: ["YouAICore"]),
        .executable(name: "YouAI", targets: ["YouAIApp"])
    ],
    targets: [
        .target(name: "YouAICore"),
        .executableTarget(name: "YouAIApp", dependencies: ["YouAICore"], exclude: ["Assets.xcassets"]),
        .testTarget(name: "YouAICoreTests", dependencies: ["YouAICore"])
    ]
)
