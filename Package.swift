// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ChessgroundSwift",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.library(name: "ChessgroundSwift", targets: ["ChessgroundSwift"])],
    dependencies: [.package(url: "https://github.com/swhitty/SwiftDraw.git", exact: "0.30.0")],
    targets: [
        .target(name: "ChessgroundSwift", dependencies: [.product(name: "SwiftDraw", package: "SwiftDraw")], resources: [.process("Resources")]),
        .testTarget(name: "ChessgroundSwiftTests", dependencies: ["ChessgroundSwift"]),
    ],
    swiftLanguageModes: [.v5]
)
