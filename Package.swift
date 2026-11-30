// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ChessgroundSwift",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.library(name: "ChessgroundSwift", targets: ["ChessgroundSwift"])],
    targets: [
        .target(name: "ChessgroundSwift", resources: [.process("Resources")]),
        .testTarget(name: "ChessgroundSwiftTests", dependencies: ["ChessgroundSwift"]),
    ],
    swiftLanguageModes: [.v5]
)
